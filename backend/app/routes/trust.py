from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field
from typing import Dict, Any, Optional, List
from app.database.store import TRUST_SCORES, VEHICLES
from app.services.trust_engine import TrustEngine
from app.services.trust_config import get_trust_config, update_trust_config

router = APIRouter()


class TrustUpdatePayload(BaseModel):
    vehicle_id: str
    prediction: int
    attack_type: str = "NONE"
    confidence: float = 0.95
    risk_class: Optional[str] = None
    is_uncertain: bool = False
    xai_lime_values: Dict[str, float] = Field(default_factory=dict)
    message_features: Dict[str, Any] = Field(default_factory=dict)


class TrustConfigUpdatePayload(BaseModel):
    weight_direct: Optional[float] = None
    weight_history: Optional[float] = None
    weight_communication: Optional[float] = None
    weight_xai: Optional[float] = None
    trusted_threshold: Optional[float] = None
    suspicious_threshold: Optional[float] = None
    decay_half_life_seconds: Optional[float] = None
    recovery_rate: Optional[float] = None
    max_single_uncertain_drop: Optional[float] = None


def _resolve_trust_status(score_record: Dict[str, Any]) -> str:
    """Resolves canonical Trusted / Suspicious / Untrusted category using active thresholds."""
    cfg = get_trust_config()
    score = float(score_record.get("current_score", 100.0))
    if score >= cfg.trusted_threshold:
        return "Trusted"
    if score >= cfg.suspicious_threshold:
        return "Suspicious"
    return "Untrusted"


def _default_factors(score: float) -> Dict[str, float]:
    s = round(float(score), 2)
    return {
        "direct_observation": s,
        "historical_behavior": s,
        "communication_consistency": min(100.0, round(s + 3.0, 2)),
        "xai_confidence": 100.0 if s >= 80.0 else max(25.0, round(s - 5.0, 2)),
    }


def _ensure_all_vehicles_initialized() -> None:
    """Guarantees every registered vehicle has an initialized trust score record."""
    cfg = get_trust_config()
    weights = {
        "direct_observation": cfg.weight_direct,
        "historical_behavior": cfg.weight_history,
        "communication_consistency": cfg.weight_communication,
        "xai_confidence": cfg.weight_xai,
    }
    for vid, v in VEHICLES.items():
        if vid not in TRUST_SCORES:
            init_score = float(v.get("trust_score", 100.0))
            status_val = _resolve_trust_status({"current_score": init_score})
            TRUST_SCORES[vid] = {
                "vehicle_id": vid,
                "previous_score": init_score,
                "current_score": init_score,
                "delta": 0.0,
                "status": status_val,
                "trust_status": status_val,
                "reason": "Initialized baseline trust score.",
                "factors": _default_factors(init_score),
                "weights": weights,
                "time_decay_factor": 1.0,
                "history": [init_score],
            }


@router.get("/config")
def get_scoring_config() -> Dict[str, Any]:
    """Returns active configurable trust weights, thresholds, time decay, and uncertainty rules."""
    return get_trust_config().to_dict()


@router.put("/config")
def set_scoring_config(payload: TrustConfigUpdatePayload) -> Dict[str, Any]:
    """Updates configurable trust scoring rules and validates weight normalization (sum = 1.0)."""
    try:
        updated = update_trust_config(payload.model_dump(exclude_none=True))
    except ValueError as e:
        raise HTTPException(status_code=422, detail=str(e))
    return {"message": "Trust scoring configuration updated", "config": updated.to_dict()}


@router.get("/ranking")
def get_trust_ranking() -> List[Dict[str, Any]]:
    _ensure_all_vehicles_initialized()
    cfg = get_trust_config()
    active_weights = {
        "direct_observation": cfg.weight_direct,
        "historical_behavior": cfg.weight_history,
        "communication_consistency": cfg.weight_communication,
        "xai_confidence": cfg.weight_xai,
    }

    rankings = []
    for veh_id, score_record in TRUST_SCORES.items():
        cur = float(score_record.get("current_score", 100.0))
        prev = float(score_record.get("previous_score", cur))
        rankings.append({
            "vehicle_id": veh_id,
            "trust_score": cur,
            "previous_score": prev,
            "delta": round(cur - prev, 2),
            "trust_status": _resolve_trust_status(score_record),
            "reason": score_record.get("reason", "Baseline evaluation."),
            "factors": score_record.get("factors") or _default_factors(cur),
            "weights": score_record.get("weights") or active_weights,
            "time_decay_factor": float(score_record.get("time_decay_factor", 1.0)),
        })

    rankings.sort(key=lambda x: x["trust_score"], reverse=True)
    return rankings


@router.get("/{vehicle_id}")
def get_vehicle_trust(vehicle_id: str) -> Dict[str, Any]:
    _ensure_all_vehicles_initialized()
    cfg = get_trust_config()
    active_weights = {
        "direct_observation": cfg.weight_direct,
        "historical_behavior": cfg.weight_history,
        "communication_consistency": cfg.weight_communication,
        "xai_confidence": cfg.weight_xai,
    }

    if vehicle_id not in TRUST_SCORES:
        raise HTTPException(status_code=404, detail="Vehicle trust record not found.")

    score_record = TRUST_SCORES[vehicle_id]
    engine = TrustEngine()
    history = engine.history_manager.load_history(vehicle_id)
    cur = float(score_record.get("current_score", 100.0))
    prev = float(score_record.get("previous_score", cur))
    seeded_trend = score_record.get("history") or [cur]
    audit_log = history.get("audit_log", [])

    return {
        "vehicle_id": vehicle_id,
        "trust_score": cur,
        "previous_score": prev,
        "delta": round(cur - prev, 2),
        "status": _resolve_trust_status(score_record),
        "trust_status": _resolve_trust_status(score_record),
        "reason": score_record.get("reason", "Dynamic trust evaluation."),
        "factors": score_record.get("factors") or _default_factors(cur),
        "weights": score_record.get("weights") or active_weights,
        "time_decay_factor": float(score_record.get("time_decay_factor", 1.0)),
        "attack_history": history.get("attack_history", []),
        "attack_count": len([a for a in history.get("attack_history", []) if a not in ("NONE", "None", "")]),
        "trust_trend": history.get("trust_history") or seeded_trend,
        "audit_log": audit_log[-30:],
    }


@router.post("/update")
def update_trust_score(payload: TrustUpdatePayload):
    engine = TrustEngine()
    db_record = engine.process_telemetry_event(
        vehicle_id=payload.vehicle_id,
        prediction=payload.prediction,
        attack_type=payload.attack_type,
        xai_lime_values=payload.xai_lime_values,
        message_features=payload.message_features,
        confidence=payload.confidence,
        risk_class=payload.risk_class,
        is_uncertain=payload.is_uncertain,
    )

    TRUST_SCORES[payload.vehicle_id] = db_record
    if payload.vehicle_id in VEHICLES:
        VEHICLES[payload.vehicle_id]["trust_score"] = db_record["current_score"]
        VEHICLES[payload.vehicle_id]["trust_status"] = db_record["trust_status"]
        if payload.prediction == 1:
            VEHICLES[payload.vehicle_id]["attack_type"] = payload.attack_type
            VEHICLES[payload.vehicle_id]["status"] = "FLAGGED"

    return {"message": "Trust score updated successfully", "trust": db_record}
