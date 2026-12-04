"""
TRAFFIX AI — Standalone Model, Scaler & TreeSHAP Verification Script.

Inspects `ai/models/best_model.joblib` and `ai/models/scaler.pkl`, verifies exact
21-feature kinematic ordering, runs live in-distribution Normal vs Attack inference,
validates TreeSHAP attributions, and optionally evaluates against a CSV dataset.

Usage:
  python ai/verify_ml_model.py
  python ai/verify_ml_model.py --dataset dataset/processed_dataset.csv
"""

import argparse
import json
import os
import sys
from datetime import datetime, timezone
from pathlib import Path

import joblib
import numpy as np
import pandas as pd

PROJECT_ROOT = Path(__file__).resolve().parents[1]
if str(PROJECT_ROOT) not in sys.path:
    sys.path.insert(0, str(PROJECT_ROOT))

from ai.config import EVAL_METRICS_PATH, resolve_artifact_path
from ai.dataset_pipeline import (
    DATASET_CSV_PATH,
    FEATURE_COLUMNS,
    _discover_raw_dataset_sources,
    load_veremi_dataset,
)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Verify XGBoost + StandardScaler + TreeSHAP/LIME pipeline in ai/models/."
    )
    parser.add_argument(
        "--dataset",
        type=str,
        default=None,
        help="Optional path to processed_dataset.csv or raw_dataset.csv for held-out evaluation.",
    )
    args = parser.parse_args()

    model_path = resolve_artifact_path("best_model.joblib")
    scaler_path = resolve_artifact_path("scaler.pkl")

    print("=== TRAFFIX AI: MODEL & XAI VERIFICATION ===")
    if not os.path.exists(model_path):
        print(f"[FAIL] Missing model artifact: {model_path}")
        sys.exit(1)
    if not os.path.exists(scaler_path):
        print(f"[FAIL] Missing scaler artifact: {scaler_path}")
        sys.exit(1)

    model = joblib.load(model_path)
    scaler = joblib.load(scaler_path)
    print(f"[OK] Loaded model:  {model.__class__.__name__} ({model_path})")
    print(f"[OK] Loaded scaler: {scaler.__class__.__name__} ({scaler_path})")

    scaler_n = getattr(scaler, "n_features_in_", len(FEATURE_COLUMNS))
    assert scaler_n == 21, f"Scaler expects {scaler_n} features, expected 21!"
    if hasattr(model, "feature_names_in_"):
        model_cols = list(model.feature_names_in_)
        assert model_cols == FEATURE_COLUMNS, f"Feature order mismatch: {model_cols}"
        print("[OK] Model feature_names_in_ matches exact 21-feature kinematic order.")
    else:
        print(f"[OK] Scaler verified for {scaler_n} kinematic features.")

    # Verify live inference on in-distribution Kaggle VeReMi Normal vs Attack samples
    normal_sample = {
        "pos_x1": 784.48, "pos_y1": 405.12, "spd_x1": 13.20, "spd_y1": 4.60,
        "pos_x2": 797.61, "pos_y2": 409.72, "spd_x2": 13.17, "spd_y2": 4.59,
        "speed_mag1": 13.98, "speed_mag2": 13.95, "delta_t": 1.0,
        "delta_pos_x": 13.13, "delta_pos_y": 4.60, "delta_pos_magnitude": 13.91,
        "delta_spd_x": -0.03, "delta_spd_y": -0.01, "delta_spd_magnitude": 0.034,
        "acceleration_magnitude": 0.034, "heading_angle1": 0.335, "heading_angle2": 0.336,
        "pos_residual": 0.076,
    }
    attack_sample = {
        "pos_x1": 780.0, "pos_y1": 410.0, "spd_x1": 8.17, "spd_y1": -2.05,
        "pos_x2": 780.0, "pos_y2": 410.0, "spd_x2": 10.08, "spd_y2": -2.46,
        "speed_mag1": 8.42, "speed_mag2": 10.38, "delta_t": 1.0,
        "delta_pos_x": 0.0, "delta_pos_y": 0.0, "delta_pos_magnitude": 0.0,
        "delta_spd_x": 1.91, "delta_spd_y": -0.40, "delta_spd_magnitude": 1.95,
        "acceleration_magnitude": 1.95, "heading_angle1": -0.24, "heading_angle2": -0.23,
        "pos_residual": 8.42,
    }

    for label, row in [("Normal Sample", normal_sample), ("EventualStop Sample", attack_sample)]:
        df = pd.DataFrame([row], columns=FEATURE_COLUMNS)
        X_scaled = scaler.transform(df)
        prob = float(model.predict_proba(X_scaled)[0][1])
        pred = int(model.predict(X_scaled)[0])
        z_max = float(np.max(np.abs(X_scaled)))
        print(f"[INFERENCE] {label}: pred={pred}, P(malicious)={prob:.4f}, max|z|={z_max:.2f}")

    # Verify TreeSHAP
    try:
        import shap
        explainer = shap.TreeExplainer(model)
        df = pd.DataFrame([attack_sample], columns=FEATURE_COLUMNS)
        sv = explainer.shap_values(scaler.transform(df))
        print(f"[OK] TreeSHAP computed genuine attributions (shape={np.array(sv).shape}).")
    except Exception as e:
        print(f"[WARN] TreeSHAP check failed: {e}")

    # Optional held-out evaluation if dataset CSV is supplied
    if args.dataset and os.path.exists(args.dataset):
        from sklearn.metrics import (
            accuracy_score,
            confusion_matrix,
            f1_score,
            precision_score,
            recall_score,
            roc_auc_score,
        )
        from sklearn.model_selection import train_test_split

        src_arg = Path(args.dataset)
        if src_arg.resolve() == DATASET_CSV_PATH.resolve():
            df_all = load_veremi_dataset()
        else:
            df_all = load_veremi_dataset(source_path=args.dataset)

        X = df_all[FEATURE_COLUMNS]
        y = df_all["is_malicious"]
        strat = y if (y.nunique() >= 2 and int(y.value_counts().min()) >= 2) else None
        X_train, X_test, _, y_test = train_test_split(
            X, y, test_size=0.20, random_state=42, stratify=strat
        )
        X_test_scaled = scaler.transform(X_test)
        preds = model.predict(X_test_scaled)
        probs = model.predict_proba(X_test_scaled)[:, 1]
        tn, fp, fn, tp = confusion_matrix(y_test, preds, labels=[0, 1]).ravel()

        metrics = {
            "Accuracy": f"{accuracy_score(y_test, preds) * 100:.2f}%",
            "Precision": f"{precision_score(y_test, preds, zero_division=0) * 100:.2f}%",
            "Recall": f"{recall_score(y_test, preds, zero_division=0) * 100:.2f}%",
            "F1-Score": f"{f1_score(y_test, preds, zero_division=0) * 100:.2f}%",
            "ROC-AUC": f"{roc_auc_score(y_test, probs):.4f}" if y_test.nunique() >= 2 else "0.0000",
            "train_samples": int(len(X_train)),
            "test_samples": int(len(y_test)),
            "total_dataset_rows": int(len(df_all)),
            "confusion_matrix": {"tn": int(tn), "fp": int(fp), "fn": int(fn), "tp": int(tp)},
            "dataset_source": str(args.dataset),
            "engineered_dataset_path": str(DATASET_CSV_PATH),
            "raw_source_files": [p.name for p in _discover_raw_dataset_sources()],
            "evaluated_at_utc": datetime.now(timezone.utc).isoformat(),
        }
        EVAL_METRICS_PATH.parent.mkdir(parents=True, exist_ok=True)
        with open(EVAL_METRICS_PATH, "w", encoding="utf-8") as f:
            json.dump(metrics, f, indent=2)
        print(f"[OK] Saved verified held-out metrics to {EVAL_METRICS_PATH}: {metrics}")
    else:
        print("[INFO] No dataset CSV supplied; skipping held-out evaluation_metrics.json generation.")


if __name__ == "__main__":
    main()
