from datetime import datetime, timezone
from typing import Any, Dict, List, Optional
import uuid

from fastapi import APIRouter, HTTPException, status
from pydantic import BaseModel, Field

from app.database.store import (
    ACCIDENTS,
    ALERTS,
    ATTACK_BROADCASTS,
    POLICE_REPORTS,
    V2V_LOGS,
)
from app.services.event_listener import VANETEventListener
from app.routes.websocket import schedule_broadcast

router = APIRouter()


class V2VLogPayload(BaseModel):
    sender_id: str
    sender_plate: str = ""
    receiver_id: str
    distance_meters: float = Field(..., ge=0.0)
    sender_speed_kmh: float
    heading_deg: float = 0.0
    gps_lat: float
    gps_lng: float
    area_name: str = ""
    message_type: str = "BSM_TELEMETRY"
    channel: str = "V2V_50M"
    delivery_status: str = "ACCEPTED"
    payload_text: str = ""
    accepted: bool = True
    is_network_wide: bool = False


class AttackBroadcastPayload(BaseModel):
    attacker_id: str
    license_plate: str = ""
    attack_type: str
    gps_lat: float
    gps_lng: float
    road_name: str = "North Arterial Blvd"
    area_name: str = "Central Hub Zone"
    trust_score: float = 18.0
    confidence: float = 95.0
    verification_status: str = "VERIFIED_AUTHORITY"
    roaming_area_history: List[Dict[str, Any]] = Field(default_factory=list)
    notified_vehicles: List[str] = Field(default_factory=list)
    evidence: str = ""


class PoliceReportPayload(BaseModel):
    report_id: Optional[str] = None
    offender_id: str
    offender_plate: str = ""
    misbehavior_type: str
    gps_lat: float
    gps_lng: float
    road_name: str = "North Arterial Blvd"
    area_name: str = "Central Hub Zone"
    evidence: str = ""
    assigned_unit: str = "POL-601"
    dispatch_status: str = "DISPATCHED"
    roaming_area_history: List[Dict[str, Any]] = Field(default_factory=list)


class SimulationAccidentPayload(BaseModel):
    accident_id: Optional[str] = None
    involved_vehicles: List[str]
    involved_plates: List[str] = Field(default_factory=list)
    involved_speeds_kmh: Dict[str, float] = Field(default_factory=dict)
    collision_model: str = "OBB_SAT_SIM_SPACE"
    gps_lat: float
    gps_lng: float
    road_name: str = "East Central Ave"
    area_name: str = "Central Hub Zone"
    severity: str = "Critical"
    notified_vehicles_count: int = 0
    police_notified: bool = True


@router.post("/v2v-log", status_code=status.HTTP_201_CREATED)
def log_v2v_broadcast(payload: V2VLogPayload):
    record = {
        "id": f"V2V-{uuid.uuid4().hex[:8].upper()}",
        **payload.model_dump(),
        "timestamp": datetime.now(timezone.utc).isoformat(),
    }
    V2V_LOGS.insert(0, record)
    if len(V2V_LOGS) > 500:
        del V2V_LOGS[500:]
    return {"message": "V2V broadcast logged", "log": record}


@router.get("/v2v-logs")
def get_v2v_logs(limit: int = 100) -> List[Dict[str, Any]]:
    return V2V_LOGS[: max(1, min(limit, 500))]


@router.post("/attack-broadcast", status_code=status.HTTP_201_CREATED)
def broadcast_attack_network_wide(payload: AttackBroadcastPayload):
    broadcast_id = f"ATK-{uuid.uuid4().hex[:8].upper()}"
    record = {
        "broadcast_id": broadcast_id,
        **payload.model_dump(),
        "timestamp": datetime.now(timezone.utc).isoformat(),
    }
    ATTACK_BROADCASTS.insert(0, record)
    if len(ATTACK_BROADCASTS) > 200:
        del ATTACK_BROADCASTS[200:]

    ALERTS.insert(
        0,
        {
            "id": broadcast_id,
            "category": "Security",
            "title": f"Rogue Car Roaming ({payload.license_plate or payload.attacker_id}): {payload.attack_type}",
            "subtitle": (
                f"Plate {payload.license_plate or payload.attacker_id} sending fake messages in "
                f"{payload.area_name} ({payload.road_name}) — "
                f"Warned {len(payload.notified_vehicles)} vehicles"
            ),
            "vehicle_id": payload.attacker_id,
            "severity": "Critical",
            "timestamp": record["timestamp"],
            "is_read": False,
            "metadata": record,
        },
    )

    listener = VANETEventListener()
    listener.on_malicious_detected(
        vehicle_id=payload.attacker_id,
        attack_type=payload.attack_type,
        confidence=payload.confidence,
        trust_score=payload.trust_score,
    )

    schedule_broadcast("ATTACK_BROADCAST", record)
    return {"message": "Attack broadcast transmitted to all network vehicles", "record": record}


@router.get("/attack-broadcasts")
def get_attack_broadcasts() -> List[Dict[str, Any]]:
    return ATTACK_BROADCASTS


@router.post("/police-report", status_code=status.HTTP_201_CREATED)
def report_misbehavior_to_police(payload: PoliceReportPayload):
    report_id = payload.report_id or f"POL-{uuid.uuid4().hex[:6].upper()}"
    record = {
        "report_id": report_id,
        "offender_id": payload.offender_id,
        "offender_plate": payload.offender_plate,
        "misbehavior_type": payload.misbehavior_type,
        "gps_lat": payload.gps_lat,
        "gps_lng": payload.gps_lng,
        "road_name": payload.road_name,
        "area_name": payload.area_name,
        "evidence": payload.evidence,
        "assigned_unit": payload.assigned_unit,
        "dispatch_status": payload.dispatch_status,
        "timestamp": datetime.now(timezone.utc).isoformat(),
    }
    POLICE_REPORTS.insert(0, record)
    if len(POLICE_REPORTS) > 200:
        del POLICE_REPORTS[200:]

    plate_info = f" [Plate {payload.offender_plate}]" if payload.offender_plate else ""
    ALERTS.insert(
        0,
        {
            "id": report_id,
            "category": "Police",
            "title": f"Police Informed: {payload.misbehavior_type}",
            "subtitle": (
                f"Unit {payload.assigned_unit} dispatched for {payload.offender_id}{plate_info} "
                f"roaming in {payload.area_name} ({payload.road_name})"
            ),
            "vehicle_id": payload.offender_id,
            "severity": "Critical",
            "timestamp": record["timestamp"],
            "is_read": False,
            "metadata": record,
        },
    )

    listener = VANETEventListener()
    listener.on_police_notified(
        report_id=report_id,
        offender_id=f"{payload.offender_id}{plate_info}",
        misbehavior_type=payload.misbehavior_type,
        location_desc=f"{payload.area_name} / {payload.road_name} ({payload.gps_lat:.4f}, {payload.gps_lng:.4f})",
        assigned_unit=payload.assigned_unit,
    )

    schedule_broadcast("POLICE_DISPATCH", record)
    return {"message": "Police command informed and patrol dispatched", "report": record}


class PoliceStatusUpdatePayload(BaseModel):
    dispatch_status: str = Field(
        ...,
        description="DISPATCHED | INVESTIGATING | FIR_FILED | RESOLVED",
    )
    notes: Optional[str] = None


def _map_road_name_to_graph_ids(road_name: str) -> List[str]:
    lower = road_name.lower()
    if "central hub" in lower:
        return ["ROAD_BC", "ROAD_CE"]
    if "north main" in lower:
        return ["ROAD_BC"]
    if "south main" in lower:
        return ["ROAD_DC"]
    if "west central" in lower:
        return ["ROAD_AD"]
    if "east central" in lower:
        return ["ROAD_CE"]
    if "north arterial" in lower or "north bypass" in lower:
        return ["ROAD_AB"]
    if "south arterial" in lower or "south bypass" in lower:
        return ["ROAD_CF"]
    if "east arterial" in lower:
        return ["ROAD_EF"]
    return ["ROAD_BC"]


@router.get("/police-reports")
def get_police_reports() -> List[Dict[str, Any]]:
    return POLICE_REPORTS


@router.patch("/police-reports/{report_id}/status")
def update_police_report_status(report_id: str, payload: PoliceStatusUpdatePayload):
    allowed = {"DISPATCHED", "INVESTIGATING", "FIR_FILED", "RESOLVED"}
    normalized = payload.dispatch_status.strip().upper().replace(" ", "_")
    if normalized not in allowed:
        raise HTTPException(
            status_code=400,
            detail=f"Invalid status '{payload.dispatch_status}'. Must be one of {sorted(allowed)}.",
        )
    for idx, rep in enumerate(POLICE_REPORTS):
        if rep.get("report_id") == report_id:
            updated = {
                **rep,
                "dispatch_status": normalized,
                "updated_at": datetime.now(timezone.utc).isoformat(),
            }
            if payload.notes:
                updated["evidence"] = f"{rep.get('evidence', '')} | Note: {payload.notes}".strip(" |")
            POLICE_REPORTS[idx] = updated
            schedule_broadcast("POLICE_STATUS_UPDATED", updated)
            return {"message": f"Report {report_id} updated to {normalized}", "report": updated}
    raise HTTPException(status_code=404, detail=f"Police report '{report_id}' not found.")


@router.post("/accident-report", status_code=status.HTTP_201_CREATED)
def report_simulation_accident(payload: SimulationAccidentPayload):
    accident_id = payload.accident_id or f"ACC-{uuid.uuid4().hex[:6].upper()}"
    graph_roads = _map_road_name_to_graph_ids(payload.road_name)
    record = {
        "accident_id": accident_id,
        "involved_vehicles": payload.involved_vehicles,
        "involved_plates": payload.involved_plates,
        "involved_speeds_kmh": payload.involved_speeds_kmh,
        "collision_model": payload.collision_model,
        "location": {"x": payload.gps_lng, "y": payload.gps_lat},
        "gps_lat": payload.gps_lat,
        "gps_lng": payload.gps_lng,
        "road_name": payload.road_name,
        "area_name": payload.area_name,
        "severity": payload.severity,
        "affected_roads": graph_roads,
        "notified_vehicles_count": payload.notified_vehicles_count,
        "police_notified": payload.police_notified,
        "timestamp": datetime.now(timezone.utc).isoformat(),
    }
    ACCIDENTS[accident_id] = record

    plates_text = ", ".join(payload.involved_plates) if payload.involved_plates else ", ".join(payload.involved_vehicles)
    ALERTS.insert(
        0,
        {
            "id": accident_id,
            "category": "Traffic",
            "title": f"Accident in {payload.area_name}: Plates {plates_text}",
            "subtitle": (
                f"Vehicles ({plates_text}) stopped after overlap on {payload.road_name} "
                f"({payload.gps_lat:.4f}, {payload.gps_lng:.4f})"
            ),
            "vehicle_id": payload.involved_vehicles[0] if payload.involved_vehicles else "GLOBAL",
            "severity": payload.severity,
            "timestamp": record["timestamp"],
            "is_read": False,
            "metadata": record,
        },
    )

    listener = VANETEventListener()
    listener.on_accident_reported(
        accident_id=accident_id,
        location_desc=f"{payload.road_name} ({payload.gps_lat:.4f}, {payload.gps_lng:.4f})",
        severity=payload.severity,
        affected_area=50.0,
    )

    schedule_broadcast("ACCIDENT_REPORT", record)
    return {"message": "Accident reported and broadcasted to VANET", "accident": record}


@router.get("/accident-reports")
def get_simulation_accidents() -> List[Dict[str, Any]]:
    return list(ACCIDENTS.values())
