# TRAFFIX Local VeReMi Dataset Directory (`dataset/`)

This folder holds both the **raw downloaded VeReMi CSV/ZIP** and the **derived 21-feature engineered cache** used consistently across training, evaluation, and the Flutter AI Model Lab dataset browser.

## File Flow (Two Files — Clear Role Separation)

| File | Role | Produced By | Consumed By |
| :--- | :--- | :--- | :--- |
| `dataset/veremi_extension_simple.csv` *(or any other raw VeReMi `.csv`/`.zip`)* | **Raw Kaggle VeReMi input** (3,194,808 single-BSM rows: `posx`, `posy`, `spdx`, `spdy`, `sendTime`, `sender`, `class`/`Attack_type`) | Downloaded by user from [Kaggle: VeReMi Extension Simple](https://www.kaggle.com/datasets/shilpasayura/veremi-extension-simple) | `backend/app/services/ml/dataset_pipeline.py` (chunked `120k`-row pairing & feature engineering) |
| `dataset/veremi_dataset.csv` | **Derived 21-feature engineered cache** (default `100,000` stratified rows, or full dataset with `--max-rows 0`) | Auto-generated when running `python backend/scripts/preprocess.py` or clicking **Load Dataset & Train Locally** in the AI Model Lab | Training (`preprocess.py`, `/dataset/train`), held-out verification (`verify_ml_model.py`), and sample browsing (`/dataset/summary`, `/dataset/samples`) |

## Consistency & Freshness Rules

1. **Auto-Rebuild on Newer Raw CSV:** Whenever a raw CSV/ZIP inside `dataset/` is newer than `dataset/veremi_dataset.csv`, `dataset_pipeline.py` automatically rebuilds `dataset/veremi_dataset.csv` from the raw source.
2. **Stale-Metrics Guard:** `/api/v1/prediction/model-info` checks the timestamps of `backend/models/evaluation_metrics.json` against `best_model.joblib`, `scaler.pkl`, `dataset/veremi_dataset.csv`, and all raw files in `dataset/`. If any model or dataset file is newer than `evaluation_metrics.json`, stale metrics are **hidden** (`metrics_verified: false`, `metrics_fresh: false`) until you re-run training.
3. **Git Safety:** `dataset/*.csv` and `dataset/*.zip` are ignored via `.gitignore` so multi-hundred-MB datasets never block `git push`.

## Train & Verify Commands

```powershell
# Default: 100,000 stratified rows (80,000 train / 20,000 test)
python backend/scripts/preprocess.py

# Or train on 100% of all rows in dataset/veremi_extension_simple.csv
python backend/scripts/preprocess.py --max-rows 0

# Independent held-out model verification
python backend/scripts/verify_ml_model.py --dataset dataset/veremi_dataset.csv
```
