import sys
from pathlib import Path
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field
from typing import Dict, List, Optional

_PROJECT_ROOT = str(Path(__file__).resolve().parents[3])
if _PROJECT_ROOT not in sys.path:
    sys.path.insert(0, _PROJECT_ROOT)

from ai.xai.explanation_generator import XAI_DISCLAIMER
from app.database.store import PREDICTIONS

router = APIRouter()


class XAIExplanationResponse(BaseModel):
    prediction_id: str
    vehicle_id: str = "VEH_TEST"
    license_plate: str = ""
    prediction: str
    risk_class: str = "Normal"
    attack_type: str = "None"
    confidence: float
    timestamp: str = ""
    is_ood: bool = False
    ood_features: List[str] = Field(default_factory=list)
    shap_features: Dict[str, float]
    lime_features: Dict[str, float]
    human_explanation: str
    disclaimer: str = XAI_DISCLAIMER


def _to_xai_response(prediction_id: str, pred: Dict) -> XAIExplanationResponse:
    return XAIExplanationResponse(
        prediction_id=prediction_id,
        vehicle_id=pred.get("vehicle_id", "VEH_TEST"),
        license_plate=pred.get("license_plate", ""),
        prediction=pred.get("prediction", "Normal Vehicle"),
        risk_class=pred.get("risk_class", "Normal"),
        attack_type=pred.get("attack_type", "None"),
        confidence=float(pred.get("confidence", 0.0)),
        timestamp=pred.get("timestamp", ""),
        is_ood=bool(pred.get("is_ood", False)),
        ood_features=list(pred.get("ood_features", [])),
        shap_features=pred.get("shap_values", {}),
        lime_features=pred.get("lime_values", {}),
        human_explanation=pred.get("generated_reason", "Vehicle behavior evaluated."),
        disclaimer=pred.get("disclaimer", XAI_DISCLAIMER),
    )


@router.get("/history", response_model=List[XAIExplanationResponse])
def get_explanation_history(
    vehicle_id: Optional[str] = None,
    limit: int = 30,
):
    """Returns historical detection explanations (SHAP + LIME + timestamp + plate)."""
    entries = list(PREDICTIONS.items())
    if vehicle_id:
        entries = [(pid, p) for pid, p in entries if p.get("vehicle_id") == vehicle_id]
    entries.sort(key=lambda kv: kv[1].get("timestamp", ""), reverse=True)
    return [_to_xai_response(pid, p) for pid, p in entries[: max(1, min(limit, 100))]]


@router.get("/explanation/{prediction_id}", response_model=XAIExplanationResponse)
def get_explanation(prediction_id: str):
    if prediction_id not in PREDICTIONS:
        raise HTTPException(
            status_code=404,
            detail=f"Explanation for prediction ID '{prediction_id}' not found. Please analyze telemetry via '/prediction/analyze' first.",
        )

    return _to_xai_response(prediction_id, PREDICTIONS[prediction_id])
