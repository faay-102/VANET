"""
TRAFFIX — Local Kaggle VeReMi Dataset Loader, Feature Engineering & XGBoost Trainer.

Reads `dataset/veremi_extension_simple.csv` (3.19M-row Kaggle VeReMi Extension Simple),
engineers all 21 kinematic features into `dataset/veremi_dataset.csv`, trains fast
histogram XGBoost + StandardScaler on a stratified 80/20 split, and saves:
  - dataset/veremi_dataset.csv
  - backend/models/best_model.joblib
  - backend/models/scaler.pkl
  - backend/models/evaluation_metrics.json

Usage:
  python backend/scripts/preprocess.py
  python backend/scripts/preprocess.py --max-rows 200000
  python backend/scripts/preprocess.py --max-rows 0
  python backend/scripts/preprocess.py --dataset dataset/veremi_extension_simple.csv
"""

import argparse
import sys
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parents[1]
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from app.services.ml.dataset_pipeline import train_and_evaluate_local


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Load actual VeReMi dataset locally, train XGBoost, and save verified metrics."
    )
    parser.add_argument(
        "--dataset",
        type=str,
        default=None,
        help="Optional local CSV path (raw Kaggle veremi_extension_simple.csv or pre-engineered 21-feature dataset/veremi_dataset.csv).",
    )
    parser.add_argument(
        "--force-download",
        action="store_true",
        help="Force rebuilding dataset/veremi_dataset.csv from the raw CSV in dataset/.",
    )
    parser.add_argument(
        "--max-rows",
        type=int,
        default=100000,
        help="Maximum rows to sample from huge multi-million CSVs (default 100000; pass 0 to use 100%% of all rows).",
    )
    args = parser.parse_args()

    print("\n" + "=" * 72)
    print("TRAFFIX — LOCAL VEREMI DATASET & XGBOOST TRAINING PIPELINE")
    print("=" * 72)
    result = train_and_evaluate_local(
        source_path=args.dataset,
        force_download=args.force_download,
        max_rows=args.max_rows,
    )
    ds = result["dataset"]
    m = result["metrics"]
    cm = m["confusion_matrix"]

    print(f"[OK] Dataset Saved:   {ds['dataset_path']}")
    print(f"[OK] Total Records:   {ds['total_rows']} ({ds['normal_rows']} Normal, {ds['malicious_rows']} Malicious / {ds['attack_ratio_pct']}%)")
    print(f"[OK] Train / Test:    {m['train_samples']} / {m['test_samples']} (80/20 stratified)")
    print(f"[OK] Accuracy:        {m['Accuracy']} | Precision: {m['Precision']} | Recall: {m['Recall']} | F1: {m['F1-Score']} | ROC-AUC: {m['ROC-AUC']}")
    print(f"[OK] Confusion Matrix: TN={cm['tn']}  FP={cm['fp']}  FN={cm['fn']}  TP={cm['tp']}")
    print(f"[OK] Model Exported:  {result['artifacts']['model_path']}")
    print(f"[OK] Scaler Exported: {result['artifacts']['scaler_path']}")
    print(f"[OK] Metrics Saved:   {result['artifacts']['metrics_path']}")
    print("=" * 72 + "\n")


if __name__ == "__main__":
    main()
