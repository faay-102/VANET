"""
Direct In-Project VeReMi Dataset Loader, Multi-Format Feature Engineer & Local Trainer.

Supports 50,000+ to 3,000,000+ authentic VeReMi records directly inside `dataset/`:
  - Auto-detects ANY CSV dropped into `dataset/`:
      1. Kaggle VeReMi Extension Simple (`veremi_extension_simple.csv`, 3.19M rows:
         posx, posy, spdx, spdy, sendTime, sender, class / Attack_type)
      2. Zenodo Preprocessed VeReMi (`balanced_veremi_dataset.csv`:
         pos_0, pos_1, spd_0, spd_1, rcvTime/sendTime, sender, AttackerType)
      3. GitHub 2-Consecutive BSM CSV (`modifiedat16.csv` / `at*.csv`:
         pos-x1..2, spd-x1..2, sendtime_1..2, AttackerType)
      4. Pre-engineered 21-feature CSV (`dataset/veremi_dataset.csv`)
  - Outputs:
      - Processed CSV:  dataset/processed_dataset.csv
      - Trained Model:  backend/models/best_model.joblib
      - Scaler:         backend/models/scaler.pkl
      - Metrics JSON:   backend/models/evaluation_metrics.json
"""

from __future__ import annotations

import json
import os
import time
import zipfile
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional

import joblib
import numpy as np
import pandas as pd
from sklearn.metrics import (
    accuracy_score,
    confusion_matrix,
    f1_score,
    precision_score,
    recall_score,
    roc_auc_score,
)
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler

from app.services.xai.config import BACKEND_DIR, MODEL_PATH

PROJECT_ROOT = BACKEND_DIR.parent
DATA_DIR = PROJECT_ROOT / "dataset"
RAW_DATASET_CSV_PATH = DATA_DIR / "raw_dataset.csv"
DATASET_CSV_PATH = DATA_DIR / "processed_dataset.csv"
PROCESSED_CSV_NAMES = {"processed_dataset.csv", "veremi_dataset.csv"}
SCALER_PATH = BACKEND_DIR / "models" / "scaler.pkl"
EVAL_METRICS_PATH = BACKEND_DIR / "models" / "evaluation_metrics.json"

ONLINE_VEREMI_URLS = (
    "https://raw.githubusercontent.com/aektasharma/"
    "Veremi-dataset-classification/main/Dataset/modifiedat16.csv",
    "https://raw.githubusercontent.com/aektasharma/"
    "Veremi-dataset-classification/master/Dataset/modifiedat16.csv",
)

# Default 100,000 rows (well above 50,000+ FYP requirement, fast ~3s CPU training).
# Set max_rows=0 to train on 100% of all rows in the CSV with no cap.
DEFAULT_MAX_ROWS = 100000

# Exact 21 Kinematic Features matching the deployed XGBoost + StandardScaler pipeline
FEATURE_COLUMNS: List[str] = [
    "pos_x1", "pos_y1", "spd_x1", "spd_y1",
    "pos_x2", "pos_y2", "spd_x2", "spd_y2",
    "speed_mag1", "speed_mag2",
    "delta_t",
    "delta_pos_x", "delta_pos_y", "delta_pos_magnitude",
    "delta_spd_x", "delta_spd_y", "delta_spd_magnitude",
    "acceleration_magnitude",
    "heading_angle1", "heading_angle2",
    "pos_residual",
]

_dataset_df_cache: Optional[pd.DataFrame] = None


def _build_21_from_pairs(
    pos_x1: pd.Series,
    pos_y1: pd.Series,
    spd_x1: pd.Series,
    spd_y1: pd.Series,
    pos_x2: pd.Series,
    pos_y2: pd.Series,
    spd_x2: pd.Series,
    spd_y2: pd.Series,
    delta_t: pd.Series,
    is_malicious: pd.Series,
) -> pd.DataFrame:
    df = pd.DataFrame()
    df["pos_x1"] = pd.to_numeric(pos_x1, errors="coerce")
    df["pos_y1"] = pd.to_numeric(pos_y1, errors="coerce")
    df["spd_x1"] = pd.to_numeric(spd_x1, errors="coerce")
    df["spd_y1"] = pd.to_numeric(spd_y1, errors="coerce")

    df["pos_x2"] = pd.to_numeric(pos_x2, errors="coerce")
    df["pos_y2"] = pd.to_numeric(pos_y2, errors="coerce")
    df["spd_x2"] = pd.to_numeric(spd_x2, errors="coerce")
    df["spd_y2"] = pd.to_numeric(spd_y2, errors="coerce")

    df["speed_mag1"] = np.sqrt(df["spd_x1"] ** 2 + df["spd_y1"] ** 2)
    df["speed_mag2"] = np.sqrt(df["spd_x2"] ** 2 + df["spd_y2"] ** 2)
    df["delta_t"] = np.maximum(pd.to_numeric(delta_t, errors="coerce"), 1e-4)

    df["delta_pos_x"] = df["pos_x2"] - df["pos_x1"]
    df["delta_pos_y"] = df["pos_y2"] - df["pos_y1"]
    df["delta_pos_magnitude"] = np.sqrt(df["delta_pos_x"] ** 2 + df["delta_pos_y"] ** 2)

    df["delta_spd_x"] = df["spd_x2"] - df["spd_x1"]
    df["delta_spd_y"] = df["spd_y2"] - df["spd_y1"]
    df["delta_spd_magnitude"] = np.sqrt(df["delta_spd_x"] ** 2 + df["delta_spd_y"] ** 2)

    df["acceleration_magnitude"] = df["delta_spd_magnitude"] / df["delta_t"]
    df["heading_angle1"] = np.arctan2(df["spd_y1"], df["spd_x1"] + 1e-6)
    df["heading_angle2"] = np.arctan2(df["spd_y2"], df["spd_x2"] + 1e-6)

    pred_pos_x2 = df["pos_x1"] + df["spd_x1"] * df["delta_t"]
    pred_pos_y2 = df["pos_y1"] + df["spd_y1"] * df["delta_t"]
    df["pos_residual"] = np.sqrt(
        (df["pos_x2"] - pred_pos_x2) ** 2 + (df["pos_y2"] - pred_pos_y2) ** 2
    )

    df["is_malicious"] = pd.to_numeric(is_malicious, errors="coerce").fillna(0).astype(int)
    df = df.replace([np.inf, -np.inf], np.nan).dropna().reset_index(drop=True)
    return df


def _extract_binary_label(raw_df: pd.DataFrame) -> pd.Series:
    cols_lower = {c.lower(): c for c in raw_df.columns}
    for key in ("is_malicious", "class", "label", "attack", "attackertype", "attack_type"):
        if key in cols_lower:
            col_name = cols_lower[key]
            series = raw_df[col_name]
            if pd.api.types.is_numeric_dtype(series):
                return (series.fillna(0) != 0).astype(int)
            norm = series.fillna("0").astype(str).str.strip().str.lower()
            is_normal = norm.isin(
                {"0", "0.0", "nan", "normal", "benign", "genuine", "none", "false", ""}
            )
            return (~is_normal).astype(int)
    raise ValueError(
        f"Could not locate target label column in CSV columns: {list(raw_df.columns)}"
    )


def engineer_veremi_features(raw_df: pd.DataFrame) -> pd.DataFrame:
    """
    Auto-detects VeReMi CSV format and outputs the exact 21 kinematic features + `is_malicious`:
      - Format 1: Pre-engineered 21-feature CSV (`veremi_dataset.csv`)
      - Format 2: 2-consecutive BSM pair CSV (`modifiedat16.csv`: pos-x1..2, spd-x1..2, sendtime_1..2)
      - Format 3: Kaggle `veremi_extension_simple.csv` (posx, posy, spdx, spdy, sendTime, sender, class)
      - Format 4: Zenodo `balanced_veremi_dataset.csv` (pos_0, pos_1, spd_0, spd_1, rcvTime/sendTime, sender)
    """
    cols = set(raw_df.columns)
    cols_lower = {c.lower(): c for c in raw_df.columns}

    # Format 1: Already engineered 21-feature dataset
    if set(FEATURE_COLUMNS + ["is_malicious"]).issubset(cols):
        clean = raw_df[FEATURE_COLUMNS + ["is_malicious"]].copy()
        for col in FEATURE_COLUMNS:
            clean[col] = pd.to_numeric(clean[col], errors="coerce")
        clean["is_malicious"] = (
            pd.to_numeric(clean["is_malicious"], errors="coerce").fillna(0).astype(int)
        )
        return clean.replace([np.inf, -np.inf], np.nan).dropna().reset_index(drop=True)

    # Format 2: Pre-paired 2-consecutive BSM CSV (`modifiedat16.csv`)
    if {"pos-x1", "pos-y1", "spd-x1", "spd-y1", "pos-x2", "pos-y2", "spd-x2", "spd-y2"}.issubset(cols):
        t1_col = cols_lower.get("sendtime_1") or cols_lower.get("sendtime1")
        t2_col = cols_lower.get("sendtime_2") or cols_lower.get("sendtime2")
        if t1_col and t2_col:
            dt_series = pd.to_numeric(raw_df[t2_col], errors="coerce") - pd.to_numeric(
                raw_df[t1_col], errors="coerce"
            )
        else:
            dt_series = pd.Series(1.0, index=raw_df.index)
        return _build_21_from_pairs(
            pos_x1=raw_df["pos-x1"],
            pos_y1=raw_df["pos-y1"],
            spd_x1=raw_df["spd-x1"],
            spd_y1=raw_df["spd-y1"],
            pos_x2=raw_df["pos-x2"],
            pos_y2=raw_df["pos-y2"],
            spd_x2=raw_df["spd-x2"],
            spd_y2=raw_df["spd-y2"],
            delta_t=dt_series,
            is_malicious=_extract_binary_label(raw_df),
        )

    # Format 3 & 4: Single-BSM VeReMi Extension (Kaggle 3.19M rows) or Zenodo CSV
    px_col = cols_lower.get("posx") or cols_lower.get("pos_0") or cols_lower.get("pos_x")
    py_col = cols_lower.get("posy") or cols_lower.get("pos_1") or cols_lower.get("pos_y")
    sx_col = cols_lower.get("spdx") or cols_lower.get("spd_0") or cols_lower.get("spd_x")
    sy_col = cols_lower.get("spdy") or cols_lower.get("spd_1") or cols_lower.get("spd_y")
    time_col = (
        cols_lower.get("sendtime")
        or cols_lower.get("rcvtime")
        or cols_lower.get("timestamp")
        or cols_lower.get("time")
    )
    sender_col = (
        cols_lower.get("sender")
        or cols_lower.get("senderpseudo")
        or cols_lower.get("vehicle_id")
    )

    if px_col and py_col and sx_col and sy_col:
        work = raw_df.copy()
        work["_label"] = _extract_binary_label(work)
        work["_t"] = (
            pd.to_numeric(work[time_col], errors="coerce")
            if time_col
            else pd.Series(np.arange(len(work), dtype=float), index=work.index)
        )

        if sender_col:
            work = work.sort_values([sender_col, "_t"]).reset_index(drop=True)
            grp = work.groupby(sender_col, sort=False)
            px1 = grp[px_col].shift(1)
            py1 = grp[py_col].shift(1)
            sx1 = grp[sx_col].shift(1)
            sy1 = grp[sy_col].shift(1)
            t1 = grp["_t"].shift(1)
        else:
            work = work.sort_values("_t").reset_index(drop=True)
            px1 = work[px_col].shift(1)
            py1 = work[py_col].shift(1)
            sx1 = work[sx_col].shift(1)
            sy1 = work[sy_col].shift(1)
            t1 = work["_t"].shift(1)

        dt = (work["_t"] - t1).clip(lower=1e-4, upper=10.0)
        paired = _build_21_from_pairs(
            pos_x1=px1,
            pos_y1=py1,
            spd_x1=sx1,
            spd_y1=sy1,
            pos_x2=work[px_col],
            pos_y2=work[py_col],
            spd_x2=work[sx_col],
            spd_y2=work[sy_col],
            delta_t=dt,
            is_malicious=work["_label"],
        )
        return paired

    raise ValueError(
        f"Unsupported VeReMi CSV schema. Found columns: {list(raw_df.columns)}. "
        "Supported schemas: veremi_extension_simple.csv (Kaggle), balanced_veremi_dataset.csv (Zenodo), "
        "modifiedat16.csv (GitHub), or pre-engineered 21-feature veremi_dataset.csv."
    )


def _stratified_cap(df: pd.DataFrame, max_rows: int) -> pd.DataFrame:
    if max_rows <= 0 or len(df) <= max_rows:
        return df.reset_index(drop=True)
    counts = df["is_malicious"].value_counts()
    can_stratify = (
        len(counts) >= 2
        and int(counts.min()) >= 2
        and (len(df) - max_rows) >= len(counts)
        and max_rows >= len(counts)
    )
    if can_stratify:
        try:
            sampled, _ = train_test_split(
                df,
                train_size=max_rows,
                random_state=42,
                stratify=df["is_malicious"],
            )
            return sampled.reset_index(drop=True)
        except ValueError:
            pass
    return df.sample(n=max_rows, random_state=42).reset_index(drop=True)


def _discover_raw_dataset_sources() -> List[Path]:
    """
    Finds raw VeReMi CSV or ZIP files placed in `dataset/` (preferring `raw_dataset.csv`,
    excluding derived `processed_dataset.csv` / legacy `veremi_dataset.csv`).
    """
    if not DATA_DIR.exists():
        return []
    if RAW_DATASET_CSV_PATH.exists():
        return [RAW_DATASET_CSV_PATH]
    csvs = sorted(
        p for p in DATA_DIR.rglob("*.csv") if p.name.lower() not in PROCESSED_CSV_NAMES
    )
    if csvs:
        return csvs
    return sorted(DATA_DIR.rglob("*.zip"))


def _read_and_engineer_source(path: Path, max_rows: int) -> pd.DataFrame:
    """
    Reads either a `.csv` or a Kaggle `.zip` archive in memory-safe chunks across the
    ENTIRE file so even if a 3.19M-row CSV is grouped by attack type, every attack class
    is captured proportionally without running out of RAM!
    """
    def _process_stream(stream_or_path: Any) -> pd.DataFrame:
        # Small/medium files (<= 40 MB) read in one shot for fastest exact per-sender pairing
        if isinstance(stream_or_path, Path) and stream_or_path.stat().st_size <= 40 * 1024 * 1024:
            raw_df = pd.read_csv(stream_or_path, low_memory=False)
            return _stratified_cap(engineer_veremi_features(raw_df), max_rows)

        # Large multi-million-row CSVs (e.g., Kaggle 3.19M-row VeReMi): chunked full-file scan!
        per_chunk_cap = max(int(max_rows // 12), 8000) if max_rows > 0 else 0
        collected: List[pd.DataFrame] = []

        for chunk in pd.read_csv(stream_or_path, chunksize=120000, low_memory=False):
            eng_chunk = engineer_veremi_features(chunk)
            if eng_chunk.empty:
                continue
            if per_chunk_cap > 0 and len(eng_chunk) > per_chunk_cap:
                eng_chunk = _stratified_cap(eng_chunk, per_chunk_cap)
            collected.append(eng_chunk)

        if not collected:
            return pd.DataFrame(columns=FEATURE_COLUMNS + ["is_malicious"])
        combined = pd.concat(collected, ignore_index=True)
        return _stratified_cap(combined, max_rows)

    if path.suffix.lower() == ".zip":
        with zipfile.ZipFile(path, "r") as zf:
            csv_members = [
                n
                for n in zf.namelist()
                if n.lower().endswith(".csv")
                and not n.startswith("__MACOSX/")
                and not Path(n).name.startswith("._")
            ]
            if not csv_members:
                raise ValueError(f"No .csv file found inside archive '{path.name}'.")
            with zf.open(csv_members[0]) as f:
                return _process_stream(f)

    return _process_stream(path)


def load_veremi_dataset(
    source_path: Optional[str] = None,
    force_download: bool = False,
    max_rows: int = DEFAULT_MAX_ROWS,
) -> pd.DataFrame:
    """
    Loads the actual VeReMi dataset directly from `dataset/` (50,000–100,000+ rows by default!).
    Search order:
      1. Explicit `source_path` CSV/ZIP (if provided)
      2. Cached `dataset/veremi_dataset.csv` (rebuilt automatically if a newer raw CSV/ZIP is placed in `dataset/`)
      3. Any raw `.csv` or `.zip` file(s) inside `dataset/` (Kaggle `veremi_extension_simple.csv`,
         Zenodo `balanced_veremi_dataset.csv`, or GitHub `modifiedat16.csv` / `at*.csv`)
      4. Online fallback mirror (`modifiedat16.csv`)
    """
    global _dataset_df_cache
    DATA_DIR.mkdir(parents=True, exist_ok=True)

    if source_path and os.path.exists(source_path):
        engineered = _read_and_engineer_source(Path(source_path), max_rows)
        engineered.to_csv(DATASET_CSV_PATH, index=False)
        _dataset_df_cache = engineered
        return engineered

    raw_local_files = _discover_raw_dataset_sources()

    # Use existing engineered cache if up to date (and no newer raw file or larger max_rows requested)
    if not force_download and DATASET_CSV_PATH.exists():
        cache_mtime = DATASET_CSV_PATH.stat().st_mtime
        has_newer_raw = any(p.stat().st_mtime > cache_mtime for p in raw_local_files)
        if not has_newer_raw:
            df_cached = (
                _dataset_df_cache
                if _dataset_df_cache is not None
                else engineer_veremi_features(pd.read_csv(DATASET_CSV_PATH, low_memory=False))
            )
            _dataset_df_cache = df_cached
            # If user asked for a larger max_rows (or 0 = full CSV) and raw files exist, rebuild!
            need_rebuild = bool(raw_local_files) and (
                max_rows == 0 or (max_rows > len(df_cached) + 1000)
            )
            if not need_rebuild:
                return _stratified_cap(df_cached, max_rows)

    # Build from any local raw CSV/ZIP file(s) placed in `dataset/`
    if raw_local_files:
        frames: List[pd.DataFrame] = []
        per_file_cap = (
            max_rows
            if len(raw_local_files) == 1
            else (max(max_rows // len(raw_local_files), 25000) if max_rows > 0 else 0)
        )
        for src_path in raw_local_files:
            frames.append(_read_and_engineer_source(src_path, per_file_cap))
        combined = pd.concat(frames, ignore_index=True)
        engineered = _stratified_cap(combined, max_rows)
        engineered.to_csv(DATASET_CSV_PATH, index=False)
        _dataset_df_cache = engineered
        return engineered

    # Online fallback stream if `dataset/` has no CSV yet
    raw_online = None
    last_err: Optional[Exception] = None
    for url in ONLINE_VEREMI_URLS:
        try:
            raw_online = pd.read_csv(url, low_memory=False)
            break
        except Exception as exc:
            last_err = exc
    if raw_online is None:
        raise RuntimeError(
            f"Could not download VeReMi CSV automatically ({last_err}). "
            f"Please download Kaggle 'veremi_extension_simple.csv' (3.19M rows) or "
            f"'modifiedat16.csv' and place it inside '{DATA_DIR}'."
        )

    engineered = _stratified_cap(engineer_veremi_features(raw_online), max_rows)
    engineered.to_csv(DATASET_CSV_PATH, index=False)
    _dataset_df_cache = engineered
    return engineered


def check_metrics_freshness() -> Dict[str, Any]:
    """
    Verifies whether `backend/models/evaluation_metrics.json` exists and is strictly
    newer than `best_model.joblib`, `scaler.pkl`, `dataset/veremi_dataset.csv`,
    and any raw CSV/ZIP source placed inside `dataset/`.
    Ensures stale evaluation metrics are NEVER reported as current verified results.
    """
    raw_sources = _discover_raw_dataset_sources()
    raw_names = [p.name for p in raw_sources]
    engineered_exists = DATASET_CSV_PATH.exists()

    if not EVAL_METRICS_PATH.exists():
        return {
            "exists": False,
            "fresh": False,
            "stale_reason": (
                "No runtime evaluation artifact yet; click 'Load Dataset & Train' or run "
                "`python backend/scripts/preprocess.py` to train and verify on the local VeReMi dataset."
            ),
            "metrics": None,
            "raw_dataset_files": raw_names,
            "engineered_dataset_exists": engineered_exists,
        }

    try:
        with open(EVAL_METRICS_PATH, "r", encoding="utf-8") as f:
            metrics = json.load(f)
    except Exception as exc:
        return {
            "exists": True,
            "fresh": False,
            "stale_reason": f"Could not parse evaluation_metrics.json ({exc}); re-run local training.",
            "metrics": None,
            "raw_dataset_files": raw_names,
            "engineered_dataset_exists": engineered_exists,
        }

    metrics_mtime = EVAL_METRICS_PATH.stat().st_mtime
    # 1.0s tolerance for same-second filesystem timestamp granularity
    tolerance_sec = 1.0
    stale_reasons: List[str] = []

    if MODEL_PATH.exists() and MODEL_PATH.stat().st_mtime > metrics_mtime + tolerance_sec:
        stale_reasons.append("best_model.joblib was modified after evaluation_metrics.json")
    if SCALER_PATH.exists() and SCALER_PATH.stat().st_mtime > metrics_mtime + tolerance_sec:
        stale_reasons.append("scaler.pkl was modified after evaluation_metrics.json")
    if engineered_exists and DATASET_CSV_PATH.stat().st_mtime > metrics_mtime + tolerance_sec:
        stale_reasons.append("dataset/processed_dataset.csv was updated after evaluation_metrics.json")

    for src in raw_sources:
        if src.stat().st_mtime > metrics_mtime + tolerance_sec:
            stale_reasons.append(f"raw dataset '{src.name}' is newer than evaluation_metrics.json")

    recorded_raw = metrics.get("raw_source_files")
    if isinstance(recorded_raw, list) and sorted(recorded_raw) != sorted(raw_names):
        stale_reasons.append(
            f"raw dataset files changed ({recorded_raw} -> {raw_names})"
        )

    is_fresh = len(stale_reasons) == 0
    return {
        "exists": True,
        "fresh": is_fresh,
        "stale_reason": (
            None
            if is_fresh
            else (
                "Stale evaluation artifact hidden ("
                + "; ".join(stale_reasons)
                + "). Re-run `python backend/scripts/preprocess.py` or click 'Load Dataset & Train Locally' to refresh metrics."
            )
        ),
        "metrics": metrics if is_fresh else None,
        "raw_dataset_files": raw_names,
        "engineered_dataset_exists": engineered_exists,
    }


def get_dataset_summary(auto_load: bool = True) -> Dict[str, Any]:
    """Returns metadata and class statistics for the locally stored VeReMi dataset."""
    raw_files = [p.name for p in _discover_raw_dataset_sources()]
    if not DATASET_CSV_PATH.exists() and not auto_load:
        return {
            "loaded": False,
            "dataset_path": str(DATASET_CSV_PATH),
            "raw_source_files": raw_files,
            "total_rows": 0,
            "normal_rows": 0,
            "malicious_rows": 0,
            "attack_ratio_pct": 0.0,
            "feature_columns": FEATURE_COLUMNS,
        }

    df = load_veremi_dataset()
    total = int(len(df))
    malicious = int((df["is_malicious"] == 1).sum())
    normal = total - malicious
    return {
        "loaded": True,
        "dataset_name": "VeReMi Benchmark Dataset (21 Kinematic Features)",
        "dataset_path": str(DATASET_CSV_PATH),
        "raw_source_files": raw_files,
        "total_rows": total,
        "normal_rows": normal,
        "malicious_rows": malicious,
        "attack_ratio_pct": round((malicious / total) * 100.0, 2) if total > 0 else 0.0,
        "feature_count": len(FEATURE_COLUMNS),
        "feature_columns": FEATURE_COLUMNS,
    }


def get_dataset_samples(
    limit: int = 20,
    label_filter: str = "all",
    offset: int = 0,
) -> Dict[str, Any]:
    """Returns actual rows from the local VeReMi dataset ready for live XGBoost + XAI testing."""
    df = load_veremi_dataset()
    filtered = df
    lf = (label_filter or "all").strip().lower()
    if lf == "malicious":
        filtered = df[df["is_malicious"] == 1]
    elif lf == "normal":
        filtered = df[df["is_malicious"] == 0]

    total_matching = int(len(filtered))
    safe_offset = max(0, min(offset, max(total_matching - 1, 0)))
    safe_limit = max(1, min(limit, 100))
    page = filtered.iloc[safe_offset : safe_offset + safe_limit]

    rows: List[Dict[str, Any]] = []
    for idx, row in page.iterrows():
        is_mal = int(row["is_malicious"])
        feats = {col: round(float(row[col]), 4) for col in FEATURE_COLUMNS}
        rows.append(
            {
                "row_index": int(idx),
                "ground_truth": "Malicious" if is_mal == 1 else "Normal",
                "is_malicious": is_mal,
                "vehicle_id": f"VEREMI-{int(idx):05d}",
                "summary": (
                    f"Δpos={feats['delta_pos_magnitude']:.2f}m · "
                    f"spd={feats['speed_mag2']:.1f}m/s · "
                    f"res={feats['pos_residual']:.2f}m"
                ),
                "features": feats,
            }
        )

    return {
        "dataset_path": str(DATASET_CSV_PATH),
        "total_rows": int(len(df)),
        "matching_rows": total_matching,
        "offset": safe_offset,
        "limit": safe_limit,
        "label_filter": lf,
        "samples": rows,
    }


def train_and_evaluate_local(
    source_path: Optional[str] = None,
    force_download: bool = False,
    max_rows: int = DEFAULT_MAX_ROWS,
) -> Dict[str, Any]:
    """
    Loads 50,000–100,000+ VeReMi records locally, trains fast histogram XGBoost + StandardScaler
    on an 80/20 stratified split, saves `best_model.joblib`, `scaler.pkl`, and verified
    `evaluation_metrics.json`, and returns real held-out performance metrics.
    """
    import xgboost as xgb

    df = load_veremi_dataset(
        source_path=source_path,
        force_download=force_download,
        max_rows=max_rows,
    )

    X = df[FEATURE_COLUMNS]
    y = df["is_malicious"]
    strat = y if (y.nunique() >= 2 and int(y.value_counts().min()) >= 2) else None
    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.20, random_state=42, stratify=strat
    )

    scaler = StandardScaler()
    X_train_scaled = scaler.fit_transform(X_train)
    X_test_scaled = scaler.transform(X_test)

    t0 = time.time()
    model = xgb.XGBClassifier(
        n_estimators=150,
        max_depth=6,
        learning_rate=0.08,
        tree_method="hist",
        n_jobs=-1,
        eval_metric="logloss",
        random_state=42,
    )
    model.fit(X_train_scaled, y_train)
    train_sec = round(time.time() - t0, 3)

    t1 = time.time()
    preds = model.predict(X_test_scaled)
    probs = model.predict_proba(X_test_scaled)[:, 1]
    inf_ms_per_sample = round(((time.time() - t1) / max(len(X_test), 1)) * 1000.0, 4)

    acc = float(accuracy_score(y_test, preds))
    prec = float(precision_score(y_test, preds, zero_division=0))
    rec = float(recall_score(y_test, preds, zero_division=0))
    f1 = float(f1_score(y_test, preds, zero_division=0))
    roc_auc = float(roc_auc_score(y_test, probs)) if y_test.nunique() >= 2 else 0.0
    tn, fp, fn, tp = confusion_matrix(y_test, preds, labels=[0, 1]).ravel()

    (BACKEND_DIR / "models").mkdir(parents=True, exist_ok=True)
    joblib.dump(model, MODEL_PATH)
    joblib.dump(scaler, SCALER_PATH)

    metrics = {
        "Accuracy": f"{acc * 100:.2f}%",
        "Precision": f"{prec * 100:.2f}%",
        "Recall": f"{rec * 100:.2f}%",
        "F1-Score": f"{f1 * 100:.2f}%",
        "ROC-AUC": f"{roc_auc:.4f}",
        "train_samples": int(len(X_train)),
        "test_samples": int(len(X_test)),
        "total_dataset_rows": int(len(df)),
        "train_time_sec": train_sec,
        "inference_ms_per_sample": inf_ms_per_sample,
        "confusion_matrix": {
            "tn": int(tn),
            "fp": int(fp),
            "fn": int(fn),
            "tp": int(tp),
        },
        "dataset_source": str(DATASET_CSV_PATH),
        "engineered_dataset_path": str(DATASET_CSV_PATH),
        "raw_source_files": [p.name for p in _discover_raw_dataset_sources()],
        "trained_at_utc": datetime.now(timezone.utc).isoformat(),
    }

    with open(EVAL_METRICS_PATH, "w", encoding="utf-8") as f:
        json.dump(metrics, f, indent=2)

    return {
        "status": "trained",
        "dataset": get_dataset_summary(auto_load=False),
        "metrics": metrics,
        "artifacts": {
            "dataset_csv": str(DATASET_CSV_PATH),
            "model_path": str(MODEL_PATH),
            "scaler_path": str(SCALER_PATH),
            "metrics_path": str(EVAL_METRICS_PATH),
        },
    }
