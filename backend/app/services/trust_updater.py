from typing import Optional
from app.services.trust_config import TrustScoringConfig, get_trust_config


class TrustUpdater:
    """
    Maps composite trust scores (0..100) into configurable trust categories:
    Trusted, Suspicious, or Untrusted.
    """

    @staticmethod
    def resolve_status(score: float, config: Optional[TrustScoringConfig] = None) -> str:
        """Maps trust scores into canonical vehicle status categories."""
        cfg = config or get_trust_config()
        if score >= cfg.trusted_threshold:
            return "Trusted"
        if score >= cfg.suspicious_threshold:
            return "Suspicious"
        return "Untrusted"
