"""
TRAFFIX AI — Local Dataset Preprocessing & XGBoost Training CLI.

Reads `dataset/raw_dataset.csv`, engineers all 21 kinematic features into
`dataset/processed_dataset.csv`, trains fast histogram XGBoost + StandardScaler
on an 80/20 stratified split, and saves artifacts to `ai/models/`:
  - ai/models/best_model.joblib
  - ai/models/scaler.pkl
  - ai/models/evaluation_metrics.json

Usage:
  python ai/preprocess.py
  python ai/preprocess.py --max-rows 200000
  python ai/preprocess.py --max-rows 0
  python ai/preprocess.py --dataset dataset/raw_dataset.csv
"""

import argparse
import sys
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parents[1]
if str(PROJECT_ROOT) not in sys.path:
    sys.path.insert(0, str(PROJECT_ROOT))

from ai.dataset_pipeline import train_and_evaluate_local


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Process raw dataset, train XGBoost + StandardScaler, and save verified metrics to ai/models/."
    )
    parser.add_argument(
        "--dataset",
        type=str,
        default=None,
        help="Optional local CSV path (dataset/raw_dataset.csv or dataset/processed_dataset.csv).",
    )
    parser.add_argument(
        "--force-download",
        action="store_true",
        help="Force rebuilding dataset/processed_dataset.csv from dataset/raw_dataset.csv.",
    )
    parser.add_argument(
        "--max-rows",
        type=int,
        default=100000,
        help="Maximum rows to sample from huge multi-million CSVs (default 100000; pass 0 to use 100%% of all rows).",
    )
    args = parser.parse_args()

    print("\n" + "=" * 72)
    print("TRAFFIX AI — LOCAL PREPROCESSING & XGBOOST TRAINING PIPELINE")
    print("=" * 72)
    result = train_and_evaluate_local(
        source_path=args.dataset,
        force_download=args.force_download,
        max_rows=args.max_rows,
    )
    ds = result["dataset"]
    m = result["metrics"]
    cm = m["confusion_matrix"]

    print(f"[OK] Processed CSV:   {ds['dataset_path']}")
    print(f"[OK] Total Records:   {ds['total_rows']} ({ds['normal_rows']} Normal, {ds['malicious_rows']} Malicious / {ds['attack_ratio_pct']}%)")
    print(f"[OK] Train / Test:    {m['train_samples']} / {m['test_samples']} (80/20 stratified)")
    print(f"[OK] Accuracy:        {m['Accuracy']}")
    print(f"[OK] Precision:       {m['Precision']}")
    print(f"[OK] Recall:          {m['Recall']}")
    print(f"[OK] F1-Score:        {m['F1-Score']}")
    print(f"[OK] ROC-AUC:         {m['ROC-AUC']}")
    print(f"[OK] Confusion Mat:   TN={cm['tn']}, FP={cm['fp']}, FN={cm['fn']}, TP={cm['tp']}")
    print(f"[OK] Training Time:   {m['train_time_sec']}s | Inference: {m['inference_ms_per_sample']} ms/sample")
    print(f"[OK] Model Saved:     {result['artifacts']['model_path']}")
    print(f"[OK] Scaler Saved:    {result['artifacts']['scaler_path']}")
    print(f"[OK] Metrics Saved:   {result['artifacts']['metrics_path']}")
    print("=" * 72 + "\n")


if __name__ == "__main__":
    main()
