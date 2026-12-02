from typing import Dict, Optional
from app.services.xai.feature_interpreter import FeatureInterpreter
from app.services.xai.config import LIME_MIN_WEIGHT_THRESHOLD

XAI_DISCLAIMER = (
    "Note: TreeSHAP and LIME explanations describe how kinematic features influenced "
    "the XGBoost model's output; they explain model behavior, not proof of malicious intent."
)


class ExplanationGenerator:
    """
    Translates numeric SHAP/LIME contribution vectors and prediction statuses
    into clear, operator-friendly explanatory sentences naming the vehicle & plate.
    """

    def __init__(self, interpreter: FeatureInterpreter = None):
        self.interpreter = interpreter or FeatureInterpreter()

    def generate_local_reason(
        self,
        prediction: int,
        confidence: float,
        shap_values: Dict[str, float],
        lime_values: Dict[str, float],
        vehicle_id: Optional[str] = None,
        license_plate: Optional[str] = None,
        risk_class: str = "Normal",
    ) -> str:
        subject = f"Vehicle {vehicle_id}" if vehicle_id else "The vehicle"
        if license_plate:
            subject = f"{subject} (Plate {license_plate})"

        if risk_class == "Normal" and prediction == 0:
            return (
                f"{subject} showed kinematics consistent with its previous BSM messages. "
                "No significant anomalies detected by the model."
            )

        # Rank positive contributors pushing the model toward Suspicious / Malicious
        contributing_factors = []
        for feature, val in shap_values.items():
            if val > 0.0:
                contributing_factors.append((feature, val))
        contributing_factors.sort(key=lambda x: x[1], reverse=True)

        if not contributing_factors:
            for feature, val in lime_values.items():
                if val > LIME_MIN_WEIGHT_THRESHOLD:
                    contributing_factors.append((feature, val))
            contributing_factors.sort(key=lambda x: x[1], reverse=True)

        top_factors = contributing_factors[:3]
        verb = "was flagged as suspicious" if risk_class == "Suspicious" else "was flagged"

        if not top_factors:
            return (
                f"{subject} {verb} (model confidence {confidence * 100:.1f}%) "
                "due to combined minor kinematic deviations across multiple features."
            )

        phrases = []
        for feat_name, _ in top_factors:
            if feat_name in ["pos_residual", "position_anomaly_score", "GPS_consistency"]:
                phrases.append(
                    "its reported GPS position differs significantly from the movement predicted from its previous messages"
                )
            elif feat_name in ["delta_pos_magnitude", "distance_difference"]:
                phrases.append(
                    "its physical displacement appeared frozen despite reporting non-zero speed"
                )
            elif feat_name in ["speed_mag1", "speed_mag2", "speed_anomaly_score", "speed_change_rate"]:
                phrases.append("its reported velocity profile deviated sharply from normal road kinematics")
            elif feat_name in ["acceleration_magnitude", "acceleration_anomaly", "acceleration"]:
                phrases.append("it reported physically improbable acceleration")
            elif feat_name in ["delta_spd_magnitude", "delta_spd_x", "delta_spd_y"]:
                phrases.append("sharp speed fluctuations occurred between consecutive BSM messages")
            elif feat_name in ["pos_x1", "pos_y1", "pos_x2", "pos_y2"]:
                phrases.append("unusual spatial coordinate jumps appeared in its BSM trajectory")
            elif feat_name in ["spd_x1", "spd_y1", "spd_x2", "spd_y2"]:
                phrases.append("inconsistent directional velocity vectors were broadcast")
            elif feat_name in ["heading_angle1", "heading_angle2"]:
                phrases.append("an abrupt heading angle shift was detected")
            elif feat_name in ["delta_t"]:
                phrases.append("irregular inter-packet broadcast timing occurred")
            else:
                phrases.append(self.interpreter.interpret(feat_name).lower())

        if len(phrases) == 1:
            reasons_str = phrases[0]
        elif len(phrases) == 2:
            reasons_str = f"{phrases[0]} and {phrases[1]}"
        else:
            reasons_str = f"{phrases[0]}, {phrases[1]}, and {phrases[2]}"

        return f"{subject} {verb} because {reasons_str}."
