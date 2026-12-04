from datetime import datetime, timezone
from typing import Dict, Any, List, Optional, Tuple
from app.services.trust_config import (
    TRUST_MIN,
    TRUST_MAX,
    INITIAL_TRUST,
    TrustScoringConfig,
    get_trust_config,
)
from app.services.trust_rules import TrustRulesEngine


class TrustCalculator:
    """
    Computes dynamic vehicle trust scores (0..100) combining:
      - Direct Observation (default 40%)
      - Historical Behavior with exponential time decay (default 30%)
      - Communication Consistency (default 20%)
      - XAI Confidence / Attribution Severity (default 10%)
    """

    def calculate_direct_trust(
        self,
        prediction: int,
        speed_score: float,
        position_score: float,
        confidence: float = 1.0,
        risk_class: str = "Normal",
        is_uncertain: bool = False,
    ) -> float:
        """
        Calculates Direct Observation trust (0..100).
        Uses continuous confidence scaling so a single uncertain prediction
        does not slam direct observation to 0.
        """
        conf = max(0.0, min(float(confidence), 1.0))
        if risk_class == "Normal" and prediction == 0:
            prediction_score = 100.0
        elif risk_class == "Suspicious" or is_uncertain or conf < 0.70:
            # Moderate observation reduction for borderline/uncertain evidence
            prediction_score = max(45.0, 100.0 - (conf * 55.0))
        else:
            # Confirmed high-confidence malicious observation
            prediction_score = max(0.0, 100.0 - (conf * 100.0))

        direct = (prediction_score * 0.50) + (speed_score * 0.25) + (position_score * 0.25)
        return round(max(TRUST_MIN, min(direct, TRUST_MAX)), 2)

    def calculate_historical_trust(
        self,
        previous_trust: Optional[float],
        normal_duration: int,
        attack_history: List[str],
        attack_events: Optional[List[Dict[str, Any]]] = None,
        current_attack_type: str = "NONE",
        prediction: int = 0,
        confidence: float = 1.0,
        is_uncertain: bool = False,
        config: Optional[TrustScoringConfig] = None,
    ) -> Tuple[float, float]:
        """
        Calculates Historical Behavior trust (0..100) with exponential time decay
        and consistent legitimate behavior rewards.
        Returns (historical_score, effective_decay_factor).
        """
        cfg = config or get_trust_config()
        if previous_trust is None:
            return INITIAL_TRUST, 1.0

        now = datetime.now(timezone.utc)

        # Compute time-decayed weight of past attack events
        decayed_attack_sum = 0.0
        avg_decay = 1.0
        if attack_events:
            weights = []
            for evt in attack_events:
                if evt.get("attack_type", "NONE") == "NONE":
                    continue
                age_sec = 0.0
                ts_str = evt.get("timestamp")
                if ts_str:
                    try:
                        parsed_ts = datetime.fromisoformat(ts_str)
                        if parsed_ts.tzinfo is None:
                            parsed_ts = parsed_ts.replace(tzinfo=timezone.utc)
                        age_sec = max(0.0, (now - parsed_ts).total_seconds())
                    except Exception:
                        age_sec = 0.0
                w = TrustRulesEngine.calculate_time_decay_weight(
                    age_sec, cfg.decay_half_life_seconds
                )
                weights.append(w)
                decayed_attack_sum += w
            if weights:
                avg_decay = round(sum(weights) / len(weights), 3)

        # Legitimate observation: reward consistent normal behavior + natural time-decay recovery
        if prediction == 0 and current_attack_type in ("NONE", "None", ""):
            streak_bonus = min(normal_duration * 0.5, cfg.streak_bonus_cap)
            # Faster recovery when older attacks have decayed away
            decay_bonus = 1.5 if decayed_attack_sum < 0.5 else 0.0
            recovered = previous_trust + cfg.recovery_rate + streak_bonus + decay_bonus
            return round(min(recovered, TRUST_MAX), 2), avg_decay

        # Anomalous observation: apply confidence-scaled & time-decayed penalty
        effective_repeats = max(1.0, decayed_attack_sum + 1.0)
        severity = TrustRulesEngine.get_severity(current_attack_type)
        penalty = TrustRulesEngine.calculate_penalty(
            severity=severity,
            effective_repeat_count=effective_repeats,
            confidence=confidence,
            is_uncertain=is_uncertain,
            max_single_uncertain_drop=cfg.max_single_uncertain_drop,
        )

        deducted = max(previous_trust - penalty, TRUST_MIN)
        return round(deducted, 2), avg_decay

    def calculate_communication_trust(self, comm_score: float) -> float:
        """Calculates Communication Consistency trust (0..100)."""
        return round(max(TRUST_MIN, min(float(comm_score), TRUST_MAX)), 2)

    def calculate_xai_severity_score(
        self,
        prediction: int,
        lime_values: Dict[str, float],
        confidence: float = 1.0,
        is_uncertain: bool = False,
    ) -> float:
        """
        Calculates XAI Confidence factor (0..100).
        High positive LIME attribution under confirmed malicious predictions lowers score;
        uncertain predictions apply damped reduction.
        """
        if prediction == 0 or not lime_values:
            return 100.0

        max_contrib = max([float(val) for val in lime_values.values() if val > 0], default=0.0)
        conf_scale = 0.45 if is_uncertain else max(0.4, min(float(confidence), 1.0))
        penalty = min(max_contrib * 100.0 * conf_scale, 100.0)
        return round(max(100.0 - penalty, 0.0), 2)

    def compute_composite_trust(
        self,
        direct: float,
        history: float,
        comm: float,
        xai: float,
        config: Optional[TrustScoringConfig] = None,
    ) -> float:
        """Applies the configurable weighted trust score equation (default 0.4D + 0.3H + 0.2C + 0.1X)."""
        cfg = config or get_trust_config()
        composite = (
            (direct * cfg.weight_direct)
            + (history * cfg.weight_history)
            + (comm * cfg.weight_communication)
            + (xai * cfg.weight_xai)
        )
        return round(max(TRUST_MIN, min(float(composite), TRUST_MAX)), 2)
