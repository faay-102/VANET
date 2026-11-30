"""
Generates the authentic StandardScaler artifact (scaler.pkl) from the VeReMi benchmark dataset.
Run this directly in PowerShell inside the backend folder:
    python generate_scaler.py
"""
import os
import sys
import io
import urllib.request
from pathlib import Path
import joblib
import numpy as np
import pandas as pd
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler

BACKEND_DIR = Path(__file__).resolve().parent
MODELS_DIR = BACKEND_DIR / "models"
SCALER_PATH = MODELS_DIR / "scaler.pkl"
DATASET_URL = "https://raw.githubusercontent.com/aektasharma/Veremi-dataset-classification/main/Dataset/modifiedat16.csv"

FEATURE_COLUMNS = [
    "pos_x1", "pos_y1", "spd_x1", "spd_y1",
    "pos_x2", "pos_y2", "spd_x2", "spd_y2",
    "speed_mag1", "speed_mag2",
    "delta_t",
    "delta_pos_x", "delta_pos_y", "delta_pos_magnitude",
    "delta_spd_x", "delta_spd_y", "delta_spd_magnitude",
    "acceleration_magnitude",
    "heading_angle1", "heading_angle2",
    "pos_residual"
]

def generate():
    print("=" * 70)
    print("VANET Misbehavior Detection - StandardScaler Generator")
    print("=" * 70)
    os.makedirs(MODELS_DIR, exist_ok=True)
    
    print(f"[1/3] Downloading VeReMi Attack 16 traces from:\n      {DATASET_URL}")
    req = urllib.request.Request(DATASET_URL, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            content = resp.read()
        print(f"[SUCCESS] Downloaded {len(content) / (1024*1024):.2f} MB.")
    except Exception as e:
        print(f"[ERROR] Failed downloading dataset: {e}")
        sys.exit(1)

    print("[2/3] Parsing telemetry & computing 21 kinematic features...")
    raw_online = pd.read_csv(io.BytesIO(content))
    if len(raw_online) > 4000:
        raw_online = raw_online.sample(n=4000, random_state=42).reset_index(drop=True)

    df_raw = pd.DataFrame()
    df_raw["pos_x1"] = raw_online["pos-x1"]
    df_raw["pos_y1"] = raw_online["pos-y1"]
    df_raw["spd_x1"] = raw_online["spd-x1"]
    df_raw["spd_y1"] = raw_online["spd-y1"]
    df_raw["pos_x2"] = raw_online["pos-x2"]
    df_raw["pos_y2"] = raw_online["pos-y2"]
    df_raw["spd_x2"] = raw_online["spd-x2"]
    df_raw["spd_y2"] = raw_online["spd-y2"]
    df_raw["speed_mag1"] = np.sqrt(df_raw["spd_x1"]**2 + df_raw["spd_y1"]**2)
    df_raw["speed_mag2"] = np.sqrt(df_raw["spd_x2"]**2 + df_raw["spd_y2"]**2)
    df_raw["delta_t"] = np.maximum(raw_online["sendtime_2"] - raw_online["sendtime_1"], 1e-4)
    df_raw["delta_pos_x"] = df_raw["pos_x2"] - df_raw["pos_x1"]
    df_raw["delta_pos_y"] = df_raw["pos_y2"] - df_raw["pos_y1"]
    df_raw["delta_pos_magnitude"] = np.sqrt(df_raw["delta_pos_x"]**2 + df_raw["delta_pos_y"]**2)
    df_raw["delta_spd_x"] = df_raw["spd_x2"] - df_raw["spd_x1"]
    df_raw["delta_spd_y"] = df_raw["spd_y2"] - df_raw["spd_y1"]
    df_raw["delta_spd_magnitude"] = np.sqrt(df_raw["delta_spd_x"]**2 + df_raw["delta_spd_y"]**2)
    df_raw["acceleration_magnitude"] = df_raw["delta_spd_magnitude"] / df_raw["delta_t"]
    df_raw["heading_angle1"] = np.arctan2(df_raw["spd_y1"], df_raw["spd_x1"] + 1e-6)
    df_raw["heading_angle2"] = np.arctan2(df_raw["spd_y2"], df_raw["spd_x2"] + 1e-6)
    pred_pos_x2 = df_raw["pos_x1"] + df_raw["spd_x1"] * df_raw["delta_t"]
    pred_pos_y2 = df_raw["pos_y1"] + df_raw["spd_y1"] * df_raw["delta_t"]
    df_raw["pos_residual"] = np.sqrt((df_raw["pos_x2"] - pred_pos_x2)**2 + (df_raw["pos_y2"] - pred_pos_y2)**2)
    df_raw["is_malicious"] = (raw_online["AttackerType"] != 0).astype(int)

    X = df_raw[FEATURE_COLUMNS]
    y = df_raw["is_malicious"]
    X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.20, random_state=42, stratify=y)

    print(f"[3/3] Fitting StandardScaler on {X_train.shape[0]} training samples...")
    scaler = StandardScaler()
    scaler.fit(X_train)

    joblib.dump(scaler, SCALER_PATH)
    print(f"\n[SUCCESS] Scaler successfully exported to:\n  {SCALER_PATH}")
    print("=" * 70)

if __name__ == "__main__":
    generate()
