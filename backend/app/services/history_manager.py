import os
import json
import numpy as np
from datetime import datetime, timezone
from typing import Dict, Any, Optional
from app.core.logging import logger
from app.services.trust_config import TRUST_HISTORY_DIR


class VehicleHistoryManager:
    """
    Manages loading, updating, and saving auditable vehicle trust & behavior logs
    with timestamps for exponential time decay.
    """

    def __init__(self, history_dir=TRUST_HISTORY_DIR):
        self.history_dir = history_dir

    def _get_file_path(self, vehicle_id: str) -> str:
        safe_id = "".join(c if c.isalnum() or c in ("-", "_") else "_" for c in vehicle_id)
        return os.path.join(self.history_dir, f"{safe_id}.json")

    def load_history(self, vehicle_id: str) -> Dict[str, Any]:
        """Loads behavior & auditable trust history, returning a default schema if missing."""
        path = self._get_file_path(vehicle_id)
        if os.path.exists(path):
            try:
                with open(path, "r", encoding="utf-8") as f:
                    data = json.load(f)
                    data.setdefault("prediction_history", [])
                    data.setdefault("attack_history", [])
                    data.setdefault("attack_events", [])
                    data.setdefault("trust_history", [])
                    data.setdefault("audit_log", [])
                    data.setdefault("message_history", [])
                    data.setdefault("normal_run_duration", 0)
                    return data
            except Exception as e:
                logger.error(f"Failed to read history JSON for {vehicle_id}: {str(e)}")

        return {
            "vehicle_id": vehicle_id,
            "prediction_history": [],
            "attack_history": [],
            "attack_events": [],
            "trust_history": [],
            "audit_log": [],
            "message_history": [],
            "normal_run_duration": 0,
        }

    def save_history(self, history: Dict[str, Any]) -> None:
        """Saves current vehicle behavioral & audit state back to disk."""
        vehicle_id = history["vehicle_id"]
        path = self._get_file_path(vehicle_id)
        try:
            with open(path, "w", encoding="utf-8") as f:
                json.dump(history, f, indent=2)
        except Exception as e:
            logger.error(f"Failed writing behavior history for {vehicle_id}: {str(e)}")

    def record_event(
        self,
        vehicle_id: str,
        prediction: int,
        attack_type: str,
        trust_score: float,
        message_features: Dict[str, Any],
        audit_entry: Optional[Dict[str, Any]] = None,
    ) -> Dict[str, Any]:
        """
        Appends a new timestamped telemetry & auditable trust record to the history log.
        """
        history = self.load_history(vehicle_id)
        now_iso = datetime.now(timezone.utc).isoformat()

        history["prediction_history"].append(prediction)
        history["attack_history"].append(attack_type)
        history["trust_history"].append(round(float(trust_score), 2))

        if prediction == 1 and attack_type not in ("NONE", "None", ""):
            history["attack_events"].append({
                "attack_type": attack_type,
                "timestamp": now_iso,
            })

        if audit_entry is not None:
            history["audit_log"].append(audit_entry)
            if len(history["audit_log"]) > 100:
                history["audit_log"] = history["audit_log"][-100:]

        clean_features = {
            k: float(v) if isinstance(v, (np.float32, np.float64, int, float)) else v
            for k, v in message_features.items()
        }
        history["message_history"].append(clean_features)
        if len(history["message_history"]) > 100:
            history["message_history"] = history["message_history"][-100:]

        if prediction == 0:
            history["normal_run_duration"] += 1
        else:
            history["normal_run_duration"] = 0

        self.save_history(history)
        return history
