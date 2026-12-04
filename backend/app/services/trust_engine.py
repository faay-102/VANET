import uuid
from datetime import datetime, timezone
from typing import Dict, Any, Optional
from app.core.logging import logger
from app.services.history_manager import VehicleHistoryManager
from app.services.behavior_analyzer import BehaviorAnalyzer
from app.services.trust_calculator import TrustCalculator
from app.services.trust_updater import TrustUpdater
from app.services.trust_rules import TrustRulesEngine
from app.services.trust_config import get_trust_config, TrustScoringConfig, TRUST_MIN


class TrustEngine:
    """
    Dynamic Vehicle Trust Management Engine (0..100) integrating:
      - Direct Observation (40%)
      - Historical Behavior with Time Decay (30%)
      - Communication Consistency (20%)
      - XAI Confidence / Severity (10%)
      - Configurable scoring rules & uncertainty-protected penalties
      - Full auditable trust history
    """

    def __init__(
        self,
        history_manager: Optional[VehicleHistoryManager] = None,
        analyzer: Optional[BehaviorAnalyzer] = None,
        calculator: Optional[TrustCalculator] = None,
        updater: Optional[TrustUpdater] = None,
    ):
        self.history_manager = history_manager or VehicleHistoryManager()
        self.analyzer = analyzer or BehaviorAnalyzer()
        self.calculator = calculator or TrustCalculator()
        self.updater = updater or TrustUpdater()

    def process_telemetry_event(
        self,
        vehicle_id: str,
        prediction: int,
        attack_type: str,
        xai_lime_values: Dict[str, float],
        message_features: Dict[str, Any],
        confidence: float = 0.95,
        risk_class: Optional[str] = None,
        is_uncertain: bool = False,
        config: Optional[TrustScoringConfig] = None,
    ) -> Dict[str, Any]:
        """
        Executes a single dynamic trust updating iteration for a vehicle,
        records an auditable history entry, and returns the full factor breakdown.
        """
        cfg = config or get_trust_config()
        logger.info(f"Trust Engine processing event for vehicle: {vehicle_id}...")

        # Normalize confidence to 0..1 if passed as percentage (e.g. 95.0)
        conf_norm = float(confidence) / 100.0 if float(confidence) > 1.0 else float(confidence)
        conf_norm = max(0.0, min(conf_norm, 1.0))

        resolved_risk = risk_class or ("Malicious" if prediction == 1 else "Normal")
        uncertain_flag = (
            is_uncertain
            or resolved_risk == "Suspicious"
            or (prediction == 1 and conf_norm < cfg.uncertain_confidence_threshold)
        )

        # 1. Load auditable history
        history = self.history_manager.load_history(vehicle_id)
        previous_trust = (
            float(history["trust_history"][-1]) if history["trust_history"] else 100.0
        )

        # 2. Execute direct behavioral checks
        speed_score = self.analyzer.analyze_speed_consistency(message_features)
        position_score = self.analyzer.analyze_position_consistency(message_features)
        comm_score = self.analyzer.analyze_communication_behavior(message_features)

        # 3. Compute 4 weighted contributing factors
        direct_trust = self.calculator.calculate_direct_trust(
            prediction=prediction,
            speed_score=speed_score,
            position_score=position_score,
            confidence=conf_norm,
            risk_class=resolved_risk,
            is_uncertain=uncertain_flag,
        )

        historical_trust, time_decay_factor = self.calculator.calculate_historical_trust(
            previous_trust=previous_trust,
            normal_duration=int(history.get("normal_run_duration", 0)),
            attack_history=list(history.get("attack_history", [])),
            attack_events=list(history.get("attack_events", [])),
            current_attack_type=attack_type,
            prediction=prediction,
            confidence=conf_norm,
            is_uncertain=uncertain_flag,
            config=cfg,
        )

        communication_trust = self.calculator.calculate_communication_trust(comm_score)
        xai_score = self.calculator.calculate_xai_severity_score(
            prediction=prediction,
            lime_values=xai_lime_values,
            confidence=conf_norm,
            is_uncertain=uncertain_flag,
        )

        # 4. Compute composite trust score
        current_trust = self.calculator.compute_composite_trust(
            direct=direct_trust,
            history=historical_trust,
            comm=communication_trust,
            xai=xai_score,
            config=cfg,
        )

        # Guardrail: avoid excessive drop from a single uncertain prediction
        if uncertain_flag and (previous_trust - current_trust) > cfg.max_single_uncertain_drop:
            current_trust = round(
                max(TRUST_MIN, previous_trust - cfg.max_single_uncertain_drop), 2
            )

        delta = round(current_trust - previous_trust, 2)
        trust_status = self.updater.resolve_status(current_trust, config=cfg)

        # 5. Build clear justification sentence
        attack_detected = prediction == 1
        severity = (
            TrustRulesEngine.get_severity(attack_type)
            if (attack_detected or resolved_risk == "Suspicious")
            else "NONE"
        )

        if attack_detected and not uncertain_flag:
            reason = (
                f"Confirmed malicious behavior ({attack_type}, {severity} severity, "
                f"{conf_norm * 100:.1f}% conf). Trust delta {delta:+.1f}."
            )
        elif uncertain_flag and (attack_detected or resolved_risk == "Suspicious"):
            reason = (
                f"Uncertain/borderline anomaly ({attack_type}, {conf_norm * 100:.1f}% conf). "
                f"Capped cautious penalty applied ({delta:+.1f}) to avoid over-penalization."
            )
        else:
            streak = int(history.get("normal_run_duration", 0)) + 1
            reason = (
                f"Consistent legitimate BSM telemetry (normal streak: {streak}). "
                f"Time-decayed trust reward applied ({delta:+.1f})."
            )

        now_iso = datetime.now(timezone.utc).isoformat()
        factors = {
            "direct_observation": direct_trust,
            "historical_behavior": historical_trust,
            "communication_consistency": communication_trust,
            "xai_confidence": xai_score,
        }
        weights = {
            "direct_observation": cfg.weight_direct,
            "historical_behavior": cfg.weight_history,
            "communication_consistency": cfg.weight_communication,
            "xai_confidence": cfg.weight_xai,
        }

        audit_entry = {
            "id": str(uuid.uuid4()),
            "timestamp": now_iso,
            "previous_score": previous_trust,
            "current_score": current_trust,
            "delta": delta,
            "trust_status": trust_status,
            "risk_class": resolved_risk,
            "attack_type": attack_type,
            "confidence": round(conf_norm * 100.0, 1),
            "is_uncertain": uncertain_flag,
            "time_decay_factor": time_decay_factor,
            "factors": factors,
            "weights": weights,
            "reason": reason,
        }

        # 6. Persist auditable history
        self.history_manager.record_event(
            vehicle_id=vehicle_id,
            prediction=prediction,
            attack_type=attack_type,
            trust_score=current_trust,
            message_features=message_features,
            audit_entry=audit_entry,
        )

        db_record = {
            "id": audit_entry["id"],
            "vehicle_id": vehicle_id,
            "previous_score": previous_trust,
            "current_score": current_trust,
            "delta": delta,
            "status": trust_status,
            "trust_status": trust_status,
            "reason": reason,
            "attack_detected": attack_detected,
            "severity": severity,
            "is_uncertain": uncertain_flag,
            "time_decay_factor": time_decay_factor,
            "factors": factors,
            "weights": weights,
            "timestamp": now_iso,
        }

        logger.info(
            f"Trust update completed. Vehicle: {vehicle_id} | Score: {current_trust} | Status: {trust_status}"
        )
        return db_record
