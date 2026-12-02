import math
from typing import Dict

# Attack severity mapping configurations (covers VeReMi & Section 6 classes)
ATTACK_SEVERITY_LEVELS: Dict[str, str] = {
    "NONE": "NONE",
    "None": "NONE",
    "message_frequency_anomaly": "LOW",
    "Inconsistent Movement": "LOW",
    "speed_anomaly": "MEDIUM",
    "Speed Manipulation": "MEDIUM",
    "position_anomaly": "MEDIUM",
    "Position Spoofing (EventualStop)": "HIGH",
    "Position Spoofing (GPS Residual Mismatch)": "HIGH",
    "EventualStop (Position Falsification)": "HIGH",
    "Impossible Acceleration": "HIGH",
    "Kinematic Anomaly (Abnormal Acceleration)": "MEDIUM",
    "Fake Telemetry (VeReMi Anomaly)": "MEDIUM",
    "VeReMi Attack 16": "HIGH",
    "DoS": "HIGH",
    "Sybil": "HIGH",
    "fake_emergency": "CRITICAL",
}

# Base penalty scores per severity (before confidence scaling & repetition multiplier)
SEVERITY_PENALTIES: Dict[str, float] = {
    "NONE": 0.0,
    "LOW": 12.0,
    "MEDIUM": 24.0,
    "HIGH": 38.0,
    "CRITICAL": 55.0,
}

# Normal recovery increment per valid epoch (kept for backward imports)
TRUST_RECOVERY_RATE = 2.5


class TrustRulesEngine:
    """
    Evaluates rule criteria based on ML prediction flags, confidence certainty,
    time-decayed attack counts, and consistent legitimate behavior rewards.
    """

    @staticmethod
    def get_severity(attack_type: str) -> str:
        """Resolves severity rating for a specific attack type."""
        if not attack_type or attack_type.upper() == "NONE":
            return "NONE"
        if attack_type in ATTACK_SEVERITY_LEVELS:
            return ATTACK_SEVERITY_LEVELS[attack_type]
        lower = attack_type.lower()
        if "fake_emergency" in lower or "emergency" in lower:
            return "CRITICAL"
        if "spoof" in lower or "eventualstop" in lower or "impossible" in lower:
            return "HIGH"
        if "inconsistent" in lower or "frequency" in lower:
            return "LOW"
        return "MEDIUM"

    @staticmethod
    def calculate_time_decay_weight(age_seconds: float, half_life_seconds: float) -> float:
        """Exponential decay factor in (0, 1]: w(t) = 0.5 ^ (age / half_life)."""
        if age_seconds <= 0.0:
            return 1.0
        hl = max(half_life_seconds, 1.0)
        return math.pow(0.5, age_seconds / hl)

    @staticmethod
    def calculate_penalty(
        severity: str,
        effective_repeat_count: float,
        confidence: float = 1.0,
        is_uncertain: bool = False,
        max_single_uncertain_drop: float = 10.0,
    ) -> float:
        """
        Calculates penalty value with:
        1) Confidence scaling so uncertain predictions do not trigger excessive drops.
        2) Progressive multipliers based on time-decayed effective repeat count.
        """
        base_penalty = SEVERITY_PENALTIES.get(severity, 0.0)
        if base_penalty <= 0.0:
            return 0.0

        conf_clamped = max(0.25, min(float(confidence), 1.0))

        # Scale smoothly by confidence; damp strongly if flagged uncertain/borderline
        if is_uncertain or conf_clamped < 0.70:
            damped = base_penalty * (conf_clamped * 0.45)
            return round(min(damped, max_single_uncertain_drop), 2)

        # Confirmed malicious behavior scales with time-decayed repeat evidence
        multiplier = 1.0 + max(0.0, effective_repeat_count - 1.0) * 0.35
        raw_penalty = base_penalty * conf_clamped * multiplier
        return round(min(raw_penalty, 75.0), 2)
