import base64
import hashlib
import hmac
import json
import os
import time
from typing import Dict, Any, Optional, Tuple
from app.services.emergency.schemas import (
    EmergencyVerificationRequest,
    EmergencyVerificationResponse,
)

# Server signing secret for Sahiwal Emergency Authority HMAC-SHA256 credentials
_AUTHORITY_SECRET = os.environ.get(
    "VANET_EMERGENCY_HMAC_SECRET",
    "SAHIWAL-SMART-VANET-PKI-AUTHORITY-SECRET-2026",
).encode("utf-8")

ALLOWED_EMERGENCY_CATEGORIES = {
    "ambulance",
    "police",
    "fire brigade",
    "rescue",
    "civil defense",
}


class VehicleAuthenticator:
    """
    Cryptographically verifies emergency vehicle credentials using HMAC-SHA256
    signed expiring tokens. Never grants priority based solely on claimed vehicle
    type, siren status, or unverified plaintext IDs.
    """

    @staticmethod
    def issue_signed_token(
        vehicle_id: str,
        emergency_type: str,
        ttl_seconds: int = 3600,
        issuer: str = "Sahiwal-Emergency-CA",
    ) -> Tuple[str, Dict[str, Any]]:
        """Issues an HMAC-SHA256 signed expiring emergency credential token."""
        now_ts = int(time.time())
        exp_ts = now_ts + int(ttl_seconds)
        payload = {
            "vid": vehicle_id,
            "etype": emergency_type,
            "iss": issuer,
            "iat": now_ts,
            "exp": exp_ts,
        }
        payload_bytes = json.dumps(payload, separators=(",", ":"), sort_keys=True).encode("utf-8")
        payload_b64 = base64.urlsafe_b64encode(payload_bytes).decode("ascii").rstrip("=")
        sig_hex = hmac.new(_AUTHORITY_SECRET, payload_b64.encode("ascii"), hashlib.sha256).hexdigest()
        token = f"VNT1.{payload_b64}.{sig_hex}"
        return token, payload

    @staticmethod
    def verify_signed_token(
        token: str,
        expected_vehicle_id: str,
        expected_emergency_type: str,
    ) -> Tuple[bool, str, Optional[Dict[str, Any]]]:
        """Validates token format, HMAC-SHA256 signature, expiration, and subject bindings."""
        if not token or not isinstance(token, str) or not token.startswith("VNT1."):
            return (
                False,
                "Missing or non-cryptographic emergency credential. Priority is never granted on claimed vehicle type or siren alone.",
                None,
            )

        parts = token.split(".")
        if len(parts) != 3:
            return False, "Malformed emergency credential token structure.", None

        _, payload_b64, provided_sig = parts
        expected_sig = hmac.new(
            _AUTHORITY_SECRET, payload_b64.encode("ascii"), hashlib.sha256
        ).hexdigest()

        if not hmac.compare_digest(provided_sig, expected_sig):
            return (
                False,
                "Cryptographic HMAC-SHA256 signature verification failed (tampered or forged token).",
                None,
            )

        try:
            padded = payload_b64 + "=" * (-len(payload_b64) % 4)
            payload = json.loads(base64.urlsafe_b64decode(padded.encode("ascii")).decode("utf-8"))
        except Exception:
            return False, "Failed to decode signed emergency credential payload.", None

        now_ts = int(time.time())
        exp_ts = int(payload.get("exp", 0))
        if now_ts > exp_ts:
            return (
                False,
                f"Emergency credential expired at epoch {exp_ts}. Expired tokens are strictly rejected.",
                payload,
            )

        if payload.get("vid") != expected_vehicle_id:
            return (
                False,
                f"Credential bound to '{payload.get('vid')}', not '{expected_vehicle_id}' (token replay rejected).",
                payload,
            )

        if str(payload.get("etype", "")).lower() != expected_emergency_type.lower():
            return (
                False,
                f"Credential category '{payload.get('etype')}' does not match claimed '{expected_emergency_type}'.",
                payload,
            )

        if expected_emergency_type.lower() not in ALLOWED_EMERGENCY_CATEGORIES:
            return (
                False,
                f"Emergency category '{expected_emergency_type}' is not an authorized emergency class.",
                payload,
            )

        return (
            True,
            f"Cryptographic HMAC-SHA256 credential verified by {payload.get('iss', 'Sahiwal-Emergency-CA')}.",
            payload,
        )

    def verify_credentials(
        self, request: EmergencyVerificationRequest
    ) -> EmergencyVerificationResponse:
        """
        Strictly verifies HMAC-SHA256 signed emergency tokens and digital identity.
        """
        if not request.digital_identity or len(request.digital_identity.strip()) < 10:
            return EmergencyVerificationResponse(
                is_valid=False,
                status="Fake Emergency Claim",
                reason="Missing or invalid digital identity certificate. Authentication rejected.",
            )

        is_valid, reason, _ = self.verify_signed_token(
            token=request.authorization_token,
            expected_vehicle_id=request.vehicle_id,
            expected_emergency_type=request.emergency_type,
        )

        if not is_valid:
            return EmergencyVerificationResponse(
                is_valid=False,
                status="Fake Emergency Claim",
                reason=reason,
            )

        return EmergencyVerificationResponse(
            is_valid=True,
            status="Authenticated Emergency Vehicle",
            reason=reason,
        )
