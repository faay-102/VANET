import os
from dataclasses import dataclass, asdict
from pathlib import Path
from typing import Dict, Any

# Paths
SERVICES_DIR = Path(__file__).resolve().parent
APP_DIR = SERVICES_DIR.parent
BACKEND_DIR = APP_DIR.parent
REPORTS_DIR = BACKEND_DIR / "reports"
TRUST_HISTORY_DIR = BACKEND_DIR / "trust_history"
TRUST_PLOTS_DIR = REPORTS_DIR / "trust"

# Ensure directories exist
os.makedirs(TRUST_HISTORY_DIR, exist_ok=True)
os.makedirs(TRUST_PLOTS_DIR, exist_ok=True)

# Trust Limits
INITIAL_TRUST = 100.0
TRUST_MIN = 0.0
TRUST_MAX = 100.0

# Default Trust Categories
TRUSTED_THRESHOLD = 80.0
SUSPICIOUS_THRESHOLD = 40.0

# Default Formula Weights (40% Direct, 30% History, 20% Comm, 10% XAI)
WEIGHT_DIRECT = 0.40
WEIGHT_HISTORY = 0.30
WEIGHT_COMMUNICATION = 0.20
WEIGHT_XAI = 0.10

# Default Time Decay & Uncertainty Protection
DEFAULT_DECAY_HALF_LIFE_SECONDS = 300.0  # Older evidence decays by 50% every 5 minutes
DEFAULT_RECOVERY_RATE = 2.5              # Legitimate behavior reward per valid epoch
DEFAULT_STREAK_BONUS_CAP = 5.0           # Max additional recovery reward for long normal streaks
DEFAULT_UNCERTAIN_CONFIDENCE_THRESHOLD = 0.70
DEFAULT_MAX_SINGLE_UNCERTAIN_DROP = 10.0  # Prevents excessive drop from 1 uncertain prediction

assert abs((WEIGHT_DIRECT + WEIGHT_HISTORY + WEIGHT_COMMUNICATION + WEIGHT_XAI) - 1.0) < 1e-6, (
    "Weights must sum to 1.0"
)


@dataclass
class TrustScoringConfig:
    """Runtime-configurable trust scoring rules, weights, thresholds, and decay parameters."""
    weight_direct: float = WEIGHT_DIRECT
    weight_history: float = WEIGHT_HISTORY
    weight_communication: float = WEIGHT_COMMUNICATION
    weight_xai: float = WEIGHT_XAI
    trusted_threshold: float = TRUSTED_THRESHOLD
    suspicious_threshold: float = SUSPICIOUS_THRESHOLD
    decay_half_life_seconds: float = DEFAULT_DECAY_HALF_LIFE_SECONDS
    recovery_rate: float = DEFAULT_RECOVERY_RATE
    streak_bonus_cap: float = DEFAULT_STREAK_BONUS_CAP
    uncertain_confidence_threshold: float = DEFAULT_UNCERTAIN_CONFIDENCE_THRESHOLD
    max_single_uncertain_drop: float = DEFAULT_MAX_SINGLE_UNCERTAIN_DROP

    def validate(self) -> None:
        total = (
            self.weight_direct
            + self.weight_history
            + self.weight_communication
            + self.weight_xai
        )
        if abs(total - 1.0) > 1e-4:
            raise ValueError(
                f"Trust weights must sum to 1.0 (got {total:.4f})."
            )
        if not (0.0 <= self.suspicious_threshold < self.trusted_threshold <= 100.0):
            raise ValueError(
                "Thresholds must satisfy 0 <= suspicious_threshold < trusted_threshold <= 100."
            )
        if self.decay_half_life_seconds <= 0.0:
            raise ValueError("decay_half_life_seconds must be strictly positive.")

    def to_dict(self) -> Dict[str, Any]:
        return asdict(self)


# Active singleton config mutated via /api/v1/trust/config
ACTIVE_TRUST_CONFIG = TrustScoringConfig()


def get_trust_config() -> TrustScoringConfig:
    return ACTIVE_TRUST_CONFIG


def update_trust_config(updates: Dict[str, Any]) -> TrustScoringConfig:
    global ACTIVE_TRUST_CONFIG
    current = ACTIVE_TRUST_CONFIG.to_dict()
    for key, val in updates.items():
        if key in current and val is not None:
            current[key] = float(val)
    candidate = TrustScoringConfig(**current)
    candidate.validate()
    ACTIVE_TRUST_CONFIG = candidate
    return ACTIVE_TRUST_CONFIG
