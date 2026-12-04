import os
from pathlib import Path

# Top-level AI & project directories
AI_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = AI_DIR.parent
BACKEND_DIR = PROJECT_ROOT / "backend"
DATASET_DIR = PROJECT_ROOT / "dataset"

# Dataset CSV paths
RAW_DATASET_CSV_PATH = DATASET_DIR / "raw_dataset.csv"
PROCESSED_DATASET_CSV_PATH = DATASET_DIR / "processed_dataset.csv"

# Trained model artifact paths (ai/models/ is primary; falls back to legacy backend/models/ if not moved yet)
MODELS_DIR = AI_DIR / "models"
LEGACY_MODELS_DIR = BACKEND_DIR / "models"


def resolve_artifact_path(filename: str) -> Path:
    primary = MODELS_DIR / filename
    if primary.exists():
        return primary
    legacy = LEGACY_MODELS_DIR / filename
    if legacy.exists():
        return legacy
    return primary


MODEL_PATH = MODELS_DIR / "best_model.joblib"
SCALER_PATH = MODELS_DIR / "scaler.pkl"
EVAL_METRICS_PATH = MODELS_DIR / "evaluation_metrics.json"

# XAI artifact export targets
XAI_REPORTS_DIR = AI_DIR / "reports" / "xai"
SHAP_PLOTS_DIR = XAI_REPORTS_DIR / "shap"
LIME_PLOTS_DIR = XAI_REPORTS_DIR / "lime"
SAVED_EXPLANATIONS_DIR = XAI_REPORTS_DIR / "saved_explanations"

# Ensure primary models directory exists
os.makedirs(MODELS_DIR, exist_ok=True)

# Feature importance filtering configurations
FEATURE_IMPORTANCE_LIMIT = 5
LIME_MIN_WEIGHT_THRESHOLD = 0.01
