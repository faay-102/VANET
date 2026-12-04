# TRAFFIX AI & Explainable Modeling (`ai/`)

Dedicated top-level module for VANET misbehavior data preprocessing, XGBoost model training, held-out verification, and Explainable AI (TreeSHAP & Local LIME).

---

## Directory Layout

```text
ai/
├── config.py                  # Central paths for models, dataset CSVs & XAI thresholds
├── dataset_pipeline.py        # Chunked raw->processed 21-feature engineer, XGBoost trainer & freshness guard
├── preprocess.py              # CLI entrypoint to process raw CSV & train XGBoost + StandardScaler
├── verify_ml_model.py         # Standalone model, scaler, OOD & TreeSHAP verification script
├── models/
│   ├── best_model.joblib      # Trained histogram XGBoost classifier
│   ├── scaler.pkl             # Fitted 21-feature StandardScaler
│   └── evaluation_metrics.json# Timestamp-checked held-out evaluation metrics
└── xai/
    ├── feature_interpreter.py # Semantic mapping of all 21 kinematic features
    └── explanation_generator.py # Natural-language reason generator + XAI disclaimer
```

---

## Commands

Run directly from the project root (`c:\Users\Hp\OneDrive\Desktop\VANET`):

```powershell
# Train XGBoost + StandardScaler on 100,000 stratified rows (80/20 split)
python ai/preprocess.py

# Optional — train on 200,000 rows or 100% of all rows
python ai/preprocess.py --max-rows 200000
python ai/preprocess.py --max-rows 0

# Verify trained model, StandardScaler 21-feature alignment & TreeSHAP
python ai/verify_ml_model.py
python ai/verify_ml_model.py --dataset dataset/processed_dataset.csv
```
