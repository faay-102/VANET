import json
import math
import os
import sys
import uuid
from pathlib import Path
import joblib
import numpy as np
import pandas as pd
from datetime import datetime, timezone
from fastapi import APIRouter, HTTPException, status
from pydantic import BaseModel, Field
from typing import Dict, Any, List, Optional

_PROJECT_ROOT = str(Path(__file__).resolve().parents[3])
if _PROJECT_ROOT not in sys.path:
    sys.path.insert(0, _PROJECT_ROOT)

from ai.config import EVAL_METRICS_PATH, MODEL_PATH, SCALER_PATH, resolve_artifact_path
from ai.dataset_pipeline import (
    DATASET_CSV_PATH,
    FEATURE_COLUMNS,
    check_metrics_freshness,
    get_dataset_samples,
    get_dataset_summary,
    train_and_evaluate_local,
)
from ai.xai.explanation_generator import ExplanationGenerator, XAI_DISCLAIMER
from app.database.store import ALERTS, MESSAGES, PREDICTIONS, TRUST_SCORES, VEHICLES
from app.services.event_listener import VANETEventListener
from app.services.trust_engine import TrustEngine
from app.routes.websocket import schedule_broadcast

router = APIRouter()


class PredictionRequestSchema(BaseModel):
    vehicle_id: Optional[str] = "VEH_TEST"
    license_plate: Optional[str] = None
    features: Dict[str, float] = Field(
        ...,
        description="Dictionary of 21 kinematic features extracted from consecutive BSM messages",
    )


class PredictionResponseSchema(BaseModel):
    prediction_id: str
    vehicle_id: str
    license_plate: str = ""
    prediction: str  # Normal Vehicle / Suspicious Vehicle / Malicious Vehicle
    risk_class: str  # Normal / Suspicious / Malicious
    attack_type: str
    confidence: float
    malicious_probability: float
    model_used: str
    timestamp: str
    explanation: Optional[str] = None
    disclaimer: str = XAI_DISCLAIMER
    trust_score_before: Optional[float] = None
    trust_score: Optional[float] = None
    trust_delta: Optional[float] = None
    trust_status: Optional[str] = None
    is_ood: bool = False
    ood_features: List[str] = Field(default_factory=list)
    shap_features: Dict[str, float] = Field(default_factory=dict)
    lime_features: Dict[str, float] = Field(default_factory=dict)


model_cache = None
scaler_cache = None
tree_explainer_cache = None
explainer_gen = ExplanationGenerator()
trust_engine_inst = TrustEngine()


def get_artifacts():
    global model_cache, scaler_cache, tree_explainer_cache
    active_model_path = resolve_artifact_path("best_model.joblib")
    active_scaler_path = resolve_artifact_path("scaler.pkl")

    if model_cache is None:
        if not os.path.exists(active_model_path):
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail=f"Trained model not found at '{active_model_path}'. Run `python ai/preprocess.py`.",
            )
        try:
            model_cache = joblib.load(active_model_path)
        except Exception as e:
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail=f"Failed loading model binary: {str(e)}",
            )

    if scaler_cache is None and os.path.exists(active_scaler_path):
        try:
            scaler_cache = joblib.load(active_scaler_path)
        except Exception as e:
            print(f"[WARN] Failed loading scaler from '{active_scaler_path}': {str(e)}")

    if tree_explainer_cache is None and model_cache is not None:
        try:
            import shap
            tree_explainer_cache = shap.TreeExplainer(model_cache)
        except Exception as e:
            print(f"[INFO] shap.TreeExplainer unavailable: {str(e)}")
            tree_explainer_cache = None

    return model_cache, scaler_cache, tree_explainer_cache


def reload_artifacts():
    """Clears cached model/scaler/TreeSHAP handles so freshly trained artifacts reload immediately."""
    global model_cache, scaler_cache, tree_explainer_cache
    model_cache = None
    scaler_cache = None
    tree_explainer_cache = None
    return get_artifacts()


def get_model():
    """Convenience alias for legacy callers."""
    model, _, _ = get_artifacts()
    return model


class DatasetTrainRequest(BaseModel):
    force_download: bool = False
    max_rows: int = Field(default=100000, ge=0, le=5000000)


@router.get("/dataset/summary")
def dataset_summary(auto_load: bool = True) -> Dict[str, Any]:
    """
    Loads the local VeReMi dataset (`dataset/raw_dataset.csv` ->
    `dataset/processed_dataset.csv`) and returns row counts, class balance, and feature metadata.
    """
    try:
        return get_dataset_summary(auto_load=auto_load)
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Failed loading VeReMi dataset: {str(e)}",
        )


@router.get("/dataset/samples")
def dataset_samples(
    limit: int = 20,
    label: str = "all",
    offset: int = 0,
) -> Dict[str, Any]:
    """
    Returns actual vehicle telemetry rows (21 kinematic features + ground truth) from
    `dataset/veremi_dataset.csv` for live XGBoost + TreeSHAP/LIME testing in the app.
    """
    try:
        return get_dataset_samples(limit=limit, label_filter=label, offset=offset)
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Failed reading VeReMi dataset samples: {str(e)}",
        )


@router.post("/dataset/train")
def train_on_local_dataset(payload: Optional[DatasetTrainRequest] = None) -> Dict[str, Any]:
    """
    Loads the actual VeReMi dataset directly from `dataset/`, trains XGBoost + StandardScaler
    on a stratified 80/20 split, saves `best_model.joblib`, `scaler.pkl`, and verified
    `evaluation_metrics.json`, and hot-reloads the live inference artifacts.
    """
    req = payload or DatasetTrainRequest()
    try:
        result = train_and_evaluate_local(
            force_download=req.force_download,
            max_rows=req.max_rows,
        )
        reload_artifacts()
        return result
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Local VeReMi dataset training failed: {str(e)}",
        )


@router.get("/model-info")
def get_model_info() -> Dict[str, Any]:
    """
    Inspects the deployed XGBoost model & StandardScaler at runtime.
    Never fabricates accuracy/ROC-AUC: returns verified metrics ONLY if an evaluation JSON exists.
    """
    model, scaler, tree_explainer = get_artifacts()
    expected_cols = (
        list(model.feature_names_in_)
        if hasattr(model, "feature_names_in_")
        else FEATURE_COLUMNS
    )

    freshness = check_metrics_freshness()
    verified_metrics = freshness["metrics"]
    is_verified = bool(
        freshness["exists"] and freshness["fresh"] and verified_metrics is not None
    )

    return {
        "model_class": model.__class__.__name__,
        "n_features_expected": len(expected_cols),
        "feature_order": expected_cols,
        "preprocessing": scaler.__class__.__name__ if scaler is not None else "MISSING",
        "scaler_loaded": scaler is not None,
        "treeshap_ready": tree_explainer is not None,
        "lime_ready": True,
        "dataset_loaded": bool(freshness["engineered_dataset_exists"]),
        "dataset_path": str(DATASET_CSV_PATH),
        "raw_dataset_files": freshness["raw_dataset_files"],
        "metrics_verified": is_verified,
        "metrics_fresh": bool(freshness["fresh"]),
        "metrics_stale_reason": freshness["stale_reason"],
        "verified_metrics": verified_metrics if is_verified else None,
        "metrics_note": (
            "Loaded from fresh verified local evaluation artifact (ai/models/evaluation_metrics.json)."
            if is_verified
            else (
                freshness["stale_reason"]
                or "No runtime evaluation artifact yet; click 'Load Dataset & Train Locally' or run `python ai/preprocess.py` to train and verify."
            )
        ),
        "disclaimer": XAI_DISCLAIMER,
    }


@router.get("/history")
def get_prediction_history(
    vehicle_id: Optional[str] = None,
    limit: int = 50,
) -> List[Dict[str, Any]]:
    """Returns chronological ML prediction history (optionally filtered by vehicle_id)."""
    items = list(PREDICTIONS.values())
    if vehicle_id:
        items = [p for p in items if p.get("vehicle_id") == vehicle_id]
    items.sort(key=lambda x: x.get("timestamp", ""), reverse=True)
    return items[: max(1, min(limit, 200))]


def _classify_misbehavior_type(feats: Dict[str, float], risk_class: str) -> str:
    if risk_class == "Normal":
        return "None"

    pos_res = abs(float(feats.get("pos_residual", 0.0)))
    delta_pos = abs(float(feats.get("delta_pos_magnitude", 0.0)))
    spd2 = abs(float(feats.get("speed_mag2", 0.0)))
    accel_mag = abs(float(feats.get("acceleration_magnitude", 0.0)))
    delta_spd = abs(float(feats.get("delta_spd_magnitude", 0.0)))
    h1 = float(feats.get("heading_angle1", 0.0))
    h2 = float(feats.get("heading_angle2", 0.0))
    heading_jump = abs((h2 - h1 + math.pi) % (2.0 * math.pi) - math.pi)

    if spd2 > 3.0 and delta_pos < 0.5:
        return "Position Spoofing (EventualStop)"
    if pos_res > 3.0:
        return "Position Spoofing (GPS Residual Mismatch)"
    if accel_mag > 12.0:
        return "Impossible Acceleration"
    if delta_spd > 10.0 or spd2 > 38.0:
        return "Speed Manipulation"
    if heading_jump > 1.5:
        return "Inconsistent Movement"
    return "Fake Telemetry (VeReMi Anomaly)"


@router.post("/analyze", response_model=PredictionResponseSchema)
def analyze_misbehavior(payload: PredictionRequestSchema):
    model, scaler, tree_explainer = get_artifacts()

    expected_cols = (
        list(model.feature_names_in_)
        if hasattr(model, "feature_names_in_")
        else FEATURE_COLUMNS
    )

    if scaler is None:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=f"Scaler artifact not found at '{SCALER_PATH}'. Both 'best_model.joblib' and 'scaler.pkl' are required.",
        )

    feats = payload.features
    missing_feats = [col for col in expected_cols if col not in feats]
    if missing_feats:
        raise HTTPException(
            status_code=422,
            detail=f"Missing required feature(s): {missing_feats}. Exactly {len(expected_cols)} features expected.",
        )

    for col in expected_cols:
        val = float(feats[col])
        if not np.isfinite(val):
            raise HTTPException(
                status_code=422,
                detail=f"Feature '{col}' contains non-finite value: {val}.",
            )

    delta_t_val = float(feats.get("delta_t", 0.0))
    if delta_t_val <= 0.0:
        raise HTTPException(
            status_code=422,
            detail=f"Feature 'delta_t' must be strictly positive (> 0). Provided: {delta_t_val}.",
        )

    # Exact feature ordering & StandardScaler preprocessing matching training pipeline
    row = {col: float(feats[col]) for col in expected_cols}
    df = pd.DataFrame([row], columns=expected_cols)

    try:
        X_input = scaler.transform(df)
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Scaler transformation failed: {str(e)}",
        )

    # Out-of-Distribution (OOD) detection via standardized z-score magnitude
    z_vec = np.array(X_input).flatten()
    ood_features = [
        col for col, z in zip(expected_cols, z_vec) if abs(float(z)) > 6.0
    ]
    is_ood = len(ood_features) > 0

    try:
        proba_vec = model.predict_proba(X_input)[0]
        malicious_prob = float(proba_vec[1])
        pred_val = int(model.predict(X_input)[0])
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Prediction inference failed: {str(e)}",
        )

    # 3-tier distinction: Normal (<0.35), Suspicious (0.35..0.70 or OOD), Malicious (>=0.70)
    if malicious_prob >= 0.70:
        risk_class = "Malicious"
        pred_label = "Malicious Vehicle"
        binary_flag = 1
        conf_pct = round(malicious_prob * 100.0, 1)
    elif malicious_prob >= 0.35 or (is_ood and malicious_prob >= 0.20):
        risk_class = "Suspicious"
        pred_label = "Suspicious Vehicle"
        binary_flag = 1 if pred_val == 1 else 0
        conf_pct = round(max(malicious_prob, 1.0 - malicious_prob) * 100.0, 1)
    else:
        risk_class = "Normal"
        pred_label = "Normal Vehicle"
        binary_flag = 0
        conf_pct = round((1.0 - malicious_prob) * 100.0, 1)

    attack_type = _classify_misbehavior_type(row, risk_class)

    prediction_id = str(uuid.uuid4())
    vehicle_id = payload.vehicle_id or "VEH_TEST"
    license_plate = (
        payload.license_plate
        or VEHICLES.get(vehicle_id, {}).get("license_plate", "")
    )
    now_iso = datetime.now(timezone.utc).isoformat()

    # TreeSHAP attributions
    calculated_shap: Dict[str, float] = {}
    if tree_explainer is not None:
        try:
            raw_shap = tree_explainer.shap_values(X_input)
            if isinstance(raw_shap, list):
                raw_shap = raw_shap[1] if len(raw_shap) > 1 else raw_shap[0]
            elif hasattr(raw_shap, "shape") and len(raw_shap.shape) == 3:
                raw_shap = raw_shap[:, :, 1]
            flat_shap = np.array(raw_shap).flatten()
            for col, val in zip(expected_cols, flat_shap):
                calculated_shap[col] = round(float(val), 4)
        except Exception as e:
            print(f"[WARN] TreeSHAP inference error: {e}")

    # Local Perturbation LIME sensitivity weights (dP/dX)
    calculated_lime: Dict[str, float] = {}
    try:
        for idx, col in enumerate(expected_cols):
            X_pert = X_input.copy()
            X_pert[0, idx] += 0.1
            prob_pert = float(model.predict_proba(X_pert)[0][1])
            calculated_lime[col] = round(float((prob_pert - malicious_prob) / 0.1), 4)
    except Exception as e:
        print(f"[WARN] Local LIME perturbation error: {e}")

    explanation_text = explainer_gen.generate_local_reason(
        prediction=binary_flag,
        confidence=conf_pct / 100.0,
        shap_values=calculated_shap,
        lime_values=calculated_lime,
        vehicle_id=vehicle_id,
        license_plate=license_plate,
        risk_class=risk_class,
    )
    if is_ood:
        explanation_text += f" [OOD Warning: extreme values on {', '.join(ood_features[:3])}.]"

    record = {
        "prediction_id": prediction_id,
        "vehicle_id": vehicle_id,
        "license_plate": license_plate,
        "prediction": pred_label,
        "risk_class": risk_class,
        "confidence": conf_pct,
        "malicious_probability": round(malicious_prob * 100.0, 2),
        "attack_type": attack_type,
        "model_used": model.__class__.__name__,
        "is_ood": is_ood,
        "ood_features": ood_features,
        "shap_values": calculated_shap,
        "lime_values": calculated_lime,
        "generated_reason": explanation_text,
        "disclaimer": XAI_DISCLAIMER,
        "timestamp": now_iso,
    }
    PREDICTIONS[prediction_id] = record

    # Update Dynamic Trust Engine (confidence-aware + OOD uncertainty protection + time decay)
    db_trust = trust_engine_inst.process_telemetry_event(
        vehicle_id=vehicle_id,
        prediction=1 if risk_class == "Malicious" else 0,
        attack_type=attack_type if risk_class != "Normal" else "NONE",
        xai_lime_values=calculated_lime,
        message_features=row,
        confidence=conf_pct / 100.0,
        risk_class=risk_class,
        is_uncertain=is_ood or (risk_class == "Suspicious"),
    )
    TRUST_SCORES[vehicle_id] = db_trust

    MESSAGES.append({
        "prediction_id": prediction_id,
        "vehicle_id": vehicle_id,
        "license_plate": license_plate,
        "risk_class": risk_class,
        "attack_type": attack_type,
        "prediction": pred_label,
        "confidence": conf_pct,
        "timestamp": now_iso,
    })

    trust_before_val = float(db_trust.get("previous_score", 100.0))
    new_trust_val = float(db_trust.get("current_score", 100.0))
    trust_delta_val = float(
        db_trust.get("delta", round(new_trust_val - trust_before_val, 2))
    )
    resolved_trust_status = str(db_trust.get("trust_status", "Trusted Vehicle"))

    PREDICTIONS[prediction_id]["trust_score_before"] = trust_before_val
    PREDICTIONS[prediction_id]["trust_score"] = new_trust_val
    PREDICTIONS[prediction_id]["trust_delta"] = trust_delta_val
    PREDICTIONS[prediction_id]["trust_status"] = resolved_trust_status

    if vehicle_id in VEHICLES:
        VEHICLES[vehicle_id]["trust_score"] = new_trust_val
        VEHICLES[vehicle_id]["trust_status"] = resolved_trust_status
        VEHICLES[vehicle_id]["last_activity"] = now_iso
        if risk_class != "Normal":
            VEHICLES[vehicle_id]["attack_type"] = attack_type
            VEHICLES[vehicle_id]["status"] = (
                "PENALIZED" if risk_class == "Malicious" else "FLAGGED"
            )

    if risk_class == "Malicious":
        ALERTS.insert(0, {
            "id": f"ML-{prediction_id[:8].upper()}",
            "category": "Security",
            "title": f"XGBoost Detection: {attack_type}",
            "subtitle": f"{vehicle_id} ({license_plate}) — {explanation_text}",
            "vehicle_id": vehicle_id,
            "severity": "Critical" if new_trust_val < 50.0 else "High",
            "timestamp": now_iso,
            "is_read": False,
            "metadata": {"prediction_id": prediction_id, "attack_type": attack_type},
        })
        VANETEventListener().on_malicious_detected(
            vehicle_id=vehicle_id,
            attack_type=attack_type,
            confidence=conf_pct,
            trust_score=new_trust_val,
        )
        schedule_broadcast("ML_DETECTION", {
            "prediction_id": prediction_id,
            "vehicle_id": vehicle_id,
            "license_plate": license_plate,
            "risk_class": risk_class,
            "attack_type": attack_type,
            "confidence": conf_pct,
            "trust_score": new_trust_val,
        })

    return PredictionResponseSchema(
        prediction_id=prediction_id,
        vehicle_id=vehicle_id,
        license_plate=license_plate,
        prediction=pred_label,
        risk_class=risk_class,
        attack_type=attack_type,
        confidence=conf_pct,
        malicious_probability=round(malicious_prob * 100.0, 2),
        model_used=model.__class__.__name__,
        timestamp=now_iso,
        explanation=explanation_text,
        disclaimer=XAI_DISCLAIMER,
        trust_score_before=trust_before_val,
        trust_score=new_trust_val,
        trust_delta=trust_delta_val,
        trust_status=resolved_trust_status,
        is_ood=is_ood,
        ood_features=ood_features,
        shap_features=calculated_shap,
        lime_features=calculated_lime,
    )


@router.get("/benchmarks")
def get_evaluation_benchmarks() -> Dict[str, Any]:
    """Returns baseline model comparison, confusion matrix, and per-attack recall from extra_evaluation.json."""
    extra_path = resolve_artifact_path("extra_evaluation.json")
    if not os.path.exists(extra_path):
        return {
            "available": False,
            "baselines": [],
            "confusion_matrix": None,
            "per_class_recall": [],
        }

    with open(extra_path, "r", encoding="utf-8") as f:
        raw = json.load(f)

    baselines = []
    for key, label in [
        ("baseline|XGBoost (report model)", "XGBoost (Active)"),
        ("baseline|Random Forest", "Random Forest"),
        ("baseline|LightGBM", "LightGBM"),
        ("baseline|Logistic Regression", "Logistic Regression"),
    ]:
        if key in raw:
            m = raw[key]
            baselines.append({
                "model": label,
                "accuracy": round(float(m.get("accuracy", 0)) * 100, 2),
                "precision": round(float(m.get("precision", 0)) * 100, 2),
                "recall": round(float(m.get("recall", 0)) * 100, 2),
                "f1": round(float(m.get("f1", 0)) * 100, 2),
                "roc_auc": round(float(m.get("roc_auc", 0)) * 100, 2),
                "fpr": round(float(m.get("fpr", 0)) * 100, 3),
                "fit_eval_sec": float(m.get("fit_eval_sec", 0)),
            })

    primary = raw.get("xgb|Sender-grouped split|21 features") or raw.get("baseline|XGBoost (report model)") or {}
    cm = {
        "tp": int(primary.get("tp", 0)),
        "tn": int(primary.get("tn", 0)),
        "fp": int(primary.get("fp", 0)),
        "fn": int(primary.get("fn", 0)),
        "accuracy": round(float(primary.get("accuracy", 0)) * 100, 2),
        "precision": round(float(primary.get("precision", 0)) * 100, 2),
        "recall": round(float(primary.get("recall", 0)) * 100, 2),
        "f1": round(float(primary.get("f1", 0)) * 100, 2),
        "roc_auc": round(float(primary.get("roc_auc", 0)) * 100, 2),
    }

    per_class = []
    for cid, info in (raw.get("per_class_recall") or {}).items():
        name = str(info.get("name", f"Class {cid}"))
        if name.lower() == "unknown":
            continue
        per_class.append({
            "class_id": str(cid),
            "name": name,
            "samples": int(info.get("n", 0)),
            "recall": round(float(info.get("recall", 0)) * 100, 1),
        })
    per_class.sort(key=lambda x: x["recall"], reverse=True)

    return {
        "available": True,
        "baselines": baselines,
        "confusion_matrix": cm,
        "per_class_recall": per_class,
    }
