from datetime import datetime, timezone
from fastapi import APIRouter, HTTPException, status
from pydantic import BaseModel, Field
from typing import Dict, Any, Optional
from app.database.store import EMERGENCY_VEHICLES, ALERTS, TRUST_SCORES
from app.services.emergency.emergency_detector import EmergencyDetector
from app.services.emergency.vehicle_authentication import (
    VehicleAuthenticator,
    ALLOWED_EMERGENCY_CATEGORIES,
)
from app.services.emergency.schemas import EmergencyVerificationRequest

router = APIRouter()


class EmergencyVehicleRegisterSchema(BaseModel):
    vehicle_id: str
    vehicle_type: str = Field(..., description="Ambulance, Police, Fire Brigade, Rescue")
    authorization_id: str = ""
    registration_number: str
    operator_name: str
    status: str = "Active"
    location: Dict[str, float] = Field({"x": 73.1114, "y": 30.6682})


class IssueTokenPayload(BaseModel):
    vehicle_id: str
    emergency_type: str
    ttl_seconds: int = Field(default=3600, ge=-300, le=86400)


class VerifyClaimPayload(BaseModel):
    vehicle_id: str
    authorization_id: str
    emergency_type: str
    digital_identity: str = "DEFAULT_DIGITAL_SIG_VAL"


class AlertRequestPayload(BaseModel):
    vehicle_id: str
    emergency_type: str
    authorization_id: str
    digital_identity: str = "DEFAULT_DIGITAL_SIG_VAL"
    distance_km: float
    traffic_condition: str = "Medium"
    road_availability: bool = True
    accident_severity: str = "NONE"


@router.post("/register", status_code=status.HTTP_201_CREATED)
def register_emergency_vehicle(payload: EmergencyVehicleRegisterSchema):
    if payload.vehicle_id in EMERGENCY_VEHICLES:
        raise HTTPException(status_code=400, detail="Emergency vehicle already registered.")
    if payload.vehicle_type.lower() not in ALLOWED_EMERGENCY_CATEGORIES:
        raise HTTPException(
            status_code=422,
            detail=f"Unsupported emergency vehicle category '{payload.vehicle_type}'.",
        )

    signed_token, claims = VehicleAuthenticator.issue_signed_token(
        vehicle_id=payload.vehicle_id,
        emergency_type=payload.vehicle_type,
        ttl_seconds=3600,
    )
    record = payload.model_dump()
    record["authorization_id"] = signed_token
    record["credential_issuer"] = claims["iss"]
    record["credential_expires_at"] = datetime.fromtimestamp(claims["exp"], timezone.utc).isoformat()
    EMERGENCY_VEHICLES[payload.vehicle_id] = record
    return {
        "message": "Emergency vehicle registered and cryptographic credential issued.",
        "vehicle": record,
        "signed_token": signed_token,
        "expires_at": record["credential_expires_at"],
    }


@router.post("/issue-token")
def issue_emergency_token(payload: IssueTokenPayload) -> Dict[str, Any]:
    """Issues an HMAC-SHA256 signed emergency credential for a registered active emergency vehicle."""
    if payload.vehicle_id not in EMERGENCY_VEHICLES:
        raise HTTPException(
            status_code=403,
            detail=f"Vehicle '{payload.vehicle_id}' is not registered in the Sahiwal Authorized Emergency Registry.",
        )
    reg = EMERGENCY_VEHICLES[payload.vehicle_id]
    if reg.get("status") != "Active":
        raise HTTPException(status_code=403, detail="Emergency vehicle registration is not Active.")

    token, claims = VehicleAuthenticator.issue_signed_token(
        vehicle_id=payload.vehicle_id,
        emergency_type=payload.emergency_type,
        ttl_seconds=payload.ttl_seconds,
    )
    reg["authorization_id"] = token
    return {
        "vehicle_id": payload.vehicle_id,
        "emergency_type": payload.emergency_type,
        "signed_token": token,
        "issuer": claims["iss"],
        "issued_at": datetime.fromtimestamp(claims["iat"], timezone.utc).isoformat(),
        "expires_at": datetime.fromtimestamp(claims["exp"], timezone.utc).isoformat(),
    }


@router.get("/vehicles")
def get_active_emergency_vehicles():
    return [v for v in EMERGENCY_VEHICLES.values() if v.get("status") == "Active"]


@router.post("/verify")
def verify_emergency_claim(payload: VerifyClaimPayload):
    detector = EmergencyDetector()

    # Check trust score
    trust_record = TRUST_SCORES.get(payload.vehicle_id, {"current_score": 100.0})
    trust_score = float(trust_record.get("current_score", 100.0))

    # Must also exist in active registry (prevents rogue claims with claimed type/siren)
    reg = EMERGENCY_VEHICLES.get(payload.vehicle_id)
    if reg is None or reg.get("status") != "Active":
        is_registered = False
    else:
        is_registered = True

    auth_req = EmergencyVerificationRequest(
        vehicle_id=payload.vehicle_id,
        emergency_type=payload.emergency_type,
        authorization_token=payload.authorization_id,
        digital_identity=payload.digital_identity,
    )

    res = detector.process_emergency_request(
        auth_request=auth_req,
        trust_score=trust_score,
        ml_prediction=0,
        attack_history=[],
        comm_anomaly_detected=not is_registered,
        distance_km=1.0,
        traffic_condition="Light",
        road_availability=True,
    )

    if res["status"] == "REJECTED" and res["verification_result"] == "Fake Emergency Claim":
        from app.services.event_listener import VANETEventListener
        listener = VANETEventListener()
        listener.on_fake_emergency_detected(
            vehicle_id=payload.vehicle_id,
            reason=res["reason"],
            trust_reduction=50.0,
        )

        from app.services.trust_engine import TrustEngine
        engine = TrustEngine()
        db_trust = engine.process_telemetry_event(
            vehicle_id=payload.vehicle_id,
            prediction=1,
            attack_type="fake_emergency",
            confidence=0.95,
            risk_class="Malicious",
            xai_lime_values={"fake_emergency_claim": 0.85},
            message_features={"communication_behavior_score": 5.0},
        )
        TRUST_SCORES[payload.vehicle_id] = db_trust

    return {
        "status": res["verification_result"],
        "is_authenticated": (res["status"] == "ACCEPTED"),
        "credential_verified": (res["status"] == "ACCEPTED"),
        "priority_level": res.get("priority_level", "Low"),
        "reason": res["reason"],
    }


@router.post("/alert")
def generate_emergency_alert(payload: AlertRequestPayload):
    """Dispatches verified emergency approach alert ONLY after cryptographic token verification."""
    detector = EmergencyDetector()
    trust_record = TRUST_SCORES.get(payload.vehicle_id, {"current_score": 100.0})
    trust_score = float(trust_record.get("current_score", 100.0))

    auth_req = EmergencyVerificationRequest(
        vehicle_id=payload.vehicle_id,
        emergency_type=payload.emergency_type,
        authorization_token=payload.authorization_id,
        digital_identity=payload.digital_identity,
    )

    res = detector.process_emergency_request(
        auth_request=auth_req,
        trust_score=trust_score,
        ml_prediction=0,
        attack_history=[],
        comm_anomaly_detected=(payload.vehicle_id not in EMERGENCY_VEHICLES),
        distance_km=payload.distance_km,
        traffic_condition=payload.traffic_condition,
        road_availability=payload.road_availability,
        accident_severity=payload.accident_severity,
    )

    if res["status"] == "REJECTED":
        raise HTTPException(status_code=403, detail=res["reason"])

    alert_info = res["alert"]
    ALERTS.append(alert_info)

    from app.services.event_listener import VANETEventListener
    listener = VANETEventListener()
    listener.on_emergency_approaching(
        vehicle_type=payload.emergency_type,
        distance_km=payload.distance_km,
        direction="Northbound",
        eta_minutes=alert_info["eta_minutes"],
    )

    return {
        "emergency_type": alert_info["emergency_type"],
        "verified": True,
        "location": {"lat": 30.6682, "lng": 73.1114},
        "distance": alert_info["distance"],
        "eta": alert_info["eta_minutes"],
        "priority_level": alert_info["priority_level"],
    }
