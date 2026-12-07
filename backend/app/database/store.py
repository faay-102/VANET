"""
Centralized persistent SQLite-backed store for TRAFFIX (Synthetic Simulated Urban VANET Map).
Provides live backing data for REST API endpoints, routing, police dispatch, and Flutter dashboard,
writing every state change through to `backend/vanet_data.db` so data persists across restarts.
Origin Reference: Simulated Central Hub (0.0000, 0.0000)
"""

from datetime import datetime, timezone
from app.database.persistence import PersistentDict, PersistentList

# Initial seed records (inserted ONLY on first boot if SQLite tables are empty)
_SEED_VEHICLES = {
    "VEH_101": {
        "vehicle_id": "VEH_101",
        "license_plate": "VNT-4821",
        "vehicle_type": "Autonomous",
        "speed": 52.0,
        "acceleration": 1.1,
        "direction": "East",
        "location": {"x": 0.0000, "y": 0.0000},
        "latitude": 0.0000,
        "longitude": 0.0000,
        "road_name": "East Central Ave",
        "area_name": "Central Hub Zone",
        "trust_score": 95.0,
        "trust_status": "Trusted",
        "status": "ACTIVE",
        "attack_type": "None",
        "is_emergency": False,
        "last_activity": datetime.now(timezone.utc).isoformat()
    },
    "VEH_203": {
        "vehicle_id": "VEH_203",
        "license_plate": "VNT-9034",
        "vehicle_type": "Standard",
        "speed": 124.5,
        "acceleration": 8.5,
        "direction": "West",
        "location": {"x": 0.0006, "y": 0.0078},
        "latitude": 0.0078,
        "longitude": 0.0006,
        "road_name": "North Arterial Blvd",
        "area_name": "North Junction Zone",
        "trust_score": 54.0,
        "trust_status": "Suspicious",
        "status": "FLAGGED",
        "attack_type": "Speed Anomaly",
        "is_emergency": False,
        "last_activity": datetime.now(timezone.utc).isoformat()
    },
    "VEH_305": {
        "vehicle_id": "VEH_305",
        "license_plate": "VNT-7745",
        "vehicle_type": "Standard",
        "speed": 25.0,
        "acceleration": -0.5,
        "direction": "East",
        "location": {"x": -0.0084, "y": -0.0077},
        "latitude": -0.0077,
        "longitude": -0.0084,
        "road_name": "South Ring Road",
        "area_name": "South Junction Zone",
        "trust_score": 28.0,
        "trust_status": "Untrusted",
        "status": "PENALIZED",
        "attack_type": "False Position Telemetry",
        "is_emergency": False,
        "last_activity": datetime.now(timezone.utc).isoformat()
    },
    "AMB_404": {
        "vehicle_id": "AMB_404",
        "license_plate": "AMB-1122",
        "vehicle_type": "Ambulance",
        "speed": 68.0,
        "acceleration": 1.4,
        "direction": "East",
        "location": {"x": 0.0146, "y": -0.0037},
        "latitude": -0.0037,
        "longitude": 0.0146,
        "road_name": "Hospital Corridor",
        "area_name": "City General Hospital Zone",
        "trust_score": 99.0,
        "trust_status": "Trusted",
        "status": "ACTIVE",
        "attack_type": "None",
        "is_emergency": True,
        "authorization_id": "AUTH_EMERGENCY_AMBULANCE_AMB_404",
        "last_activity": datetime.now(timezone.utc).isoformat()
    },
    "VEH_509": {
        "vehicle_id": "VEH_509",
        "license_plate": "VNT-5099",
        "vehicle_type": "Standard",
        "speed": 98.0,
        "acceleration": 4.2,
        "direction": "North-East",
        "location": {"x": 0.0121, "y": 0.0048},
        "latitude": 0.0048,
        "longitude": 0.0121,
        "road_name": "East Bypass Link",
        "area_name": "East Interchange Zone",
        "trust_score": 35.0,
        "trust_status": "Untrusted",
        "status": "REJECTED",
        "attack_type": "Fake Emergency Claim",
        "is_emergency": True,
        "authorization_id": "INVALID_UNVERIFIED_TOKEN",
        "last_activity": datetime.now(timezone.utc).isoformat()
    },
    "POLICE_601": {
        "vehicle_id": "POLICE_601",
        "license_plate": "POL-601",
        "vehicle_type": "Police",
        "speed": 72.0,
        "acceleration": 2.1,
        "direction": "South-East",
        "location": {"x": -0.0124, "y": 0.0045},
        "latitude": 0.0045,
        "longitude": -0.0124,
        "road_name": "North Arterial Blvd",
        "area_name": "West Gate / Police HQ",
        "trust_score": 97.5,
        "trust_status": "Trusted",
        "status": "ACTIVE",
        "attack_type": "None",
        "is_emergency": True,
        "authorization_id": "AUTH_EMERGENCY_POLICE_601",
        "last_activity": datetime.now(timezone.utc).isoformat()
    }
}

_SEED_EMERGENCY_VEHICLES = {
    "AMB_404": {
        "vehicle_id": "AMB_404",
        "license_plate": "AMB-1122",
        "vehicle_type": "Ambulance",
        "authorization_id": "AUTH_EMERGENCY_AMBULANCE_AMB_404",
        "registration_number": "RESCUE-1122-SIM",
        "operator_name": "Rescue 1122 & City General Hospital",
        "status": "Active",
        "location": {"x": 0.0146, "y": -0.0037}
    },
    "POLICE_601": {
        "vehicle_id": "POLICE_601",
        "license_plate": "POL-601",
        "vehicle_type": "Police",
        "authorization_id": "AUTH_EMERGENCY_POLICE_601",
        "registration_number": "METRO-PATROL-01",
        "operator_name": "Metro Traffic Police Patrol Command",
        "status": "Active",
        "location": {"x": -0.0124, "y": 0.0045}
    },
    "POL-601": {
        "vehicle_id": "POL-601",
        "license_plate": "POL-601",
        "vehicle_type": "Police",
        "authorization_id": "",
        "registration_number": "METRO-PATROL-601",
        "operator_name": "Metro Traffic Police Patrol Unit POL-601",
        "status": "Active",
        "location": {"x": -0.0110, "y": 0.0020}
    },
    "AMB-701": {
        "vehicle_id": "AMB-701",
        "license_plate": "AMB-1122",
        "vehicle_type": "Ambulance",
        "authorization_id": "",
        "registration_number": "RESCUE-1122-701",
        "operator_name": "Rescue 1122 Emergency Medical Services",
        "status": "Active",
        "location": {"x": 0.0120, "y": -0.0030}
    },
    "FIRE-801": {
        "vehicle_id": "FIRE-801",
        "license_plate": "FIR-801",
        "vehicle_type": "Fire Brigade",
        "authorization_id": "",
        "registration_number": "RESCUE-FIRE-801",
        "operator_name": "Municipal Fire & Rescue Command",
        "status": "Active",
        "location": {"x": 0.0050, "y": -0.0010}
    }
}

# Issue valid HMAC-SHA256 cryptographic emergency tokens for seed emergency units
try:
    from app.services.emergency.vehicle_authentication import VehicleAuthenticator as _VA
    for _eid, _erec in _SEED_EMERGENCY_VEHICLES.items():
        _tok, _claims = _VA.issue_signed_token(_eid, _erec["vehicle_type"], ttl_seconds=86400)
        _erec["authorization_id"] = _tok
        _erec["credential_issuer"] = _claims["iss"]
except Exception:
    pass

_SEED_TRUST_SCORES = {
    "VEH_101": {"current_score": 95.0, "status": "Trusted", "trust_status": "Trusted Vehicle", "history": [96.0, 95.5, 95.0]},
    "VEH_203": {"current_score": 54.0, "status": "Suspicious", "trust_status": "Suspicious Vehicle", "history": [85.0, 70.0, 54.0]},
    "VEH_305": {"current_score": 28.0, "status": "Untrusted", "trust_status": "Malicious / Untrusted Vehicle", "history": [65.0, 45.0, 28.0]},
    "AMB_404": {"current_score": 99.0, "status": "Trusted", "trust_status": "Trusted Vehicle", "history": [100.0, 99.5, 99.0]},
    "VEH_509": {"current_score": 35.0, "status": "Untrusted", "trust_status": "Malicious / Untrusted Vehicle", "history": [70.0, 50.0, 35.0]},
    "POLICE_601": {"current_score": 97.5, "status": "Trusted", "trust_status": "Trusted Vehicle", "history": [98.0, 97.8, 97.5]}
}

_SEED_ALERTS = [
    {
        "id": "A-001",
        "category": "Security",
        "title": "Malicious Vehicle Detected in Simulated Grid (Plate VNT-7745)",
        "subtitle": "VeReMi kinematic anomaly signature matched near South Junction",
        "vehicle_id": "VEH_305",
        "severity": "High",
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "is_read": False,
        "metadata": {"attack_type": "False Position Telemetry", "license_plate": "VNT-7745", "area": "South Junction"}
    },
    {
        "id": "A-002",
        "category": "Traffic",
        "title": "Accident Blockage on North Connector Ave (ROAD_BC)",
        "subtitle": "Dijkstra/A* detour recommended via South Ring Road → Central Hub → General Hospital",
        "vehicle_id": "GLOBAL",
        "severity": "Medium",
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "is_read": False,
        "metadata": {"affected_roads": ["ROAD_BC"], "road_name": "North Connector Ave"}
    },
    {
        "id": "A-003",
        "category": "Emergency",
        "title": "Fake Emergency Beacon Intercepted (Plate VNT-5099)",
        "subtitle": "Unverified siren token rejected near East Interchange",
        "vehicle_id": "VEH_509",
        "severity": "Critical",
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "is_read": False,
        "metadata": {"token": "INVALID_UNVERIFIED_TOKEN", "license_plate": "VNT-5099"}
    }
]

_SEED_ACCIDENTS = {
    "ACC_SIM_DEFAULT": {
        "accident_id": "ACC_SIM_DEFAULT",
        "location": {"x": 0.0003, "y": 0.0039},
        "gps_lat": 0.0039,
        "gps_lng": 0.0003,
        "road_name": "North Connector Ave",
        "area_name": "North Junction – Central Hub Corridor",
        "severity": "High",
        "affected_roads": ["ROAD_BC"]
    }
}

# -----------------------------------------------------------------------------
# Live Persistent SQLite-Backed Collections (Auto-loaded & Write-Through Saved)
# -----------------------------------------------------------------------------
VEHICLES = PersistentDict("vehicles", seed_data=_SEED_VEHICLES)
EMERGENCY_VEHICLES = PersistentDict("emergency_vehicles", seed_data=_SEED_EMERGENCY_VEHICLES)
TRUST_SCORES = PersistentDict("trust_scores", seed_data=_SEED_TRUST_SCORES)
PREDICTIONS = PersistentDict("predictions")
EXPLANATIONS = PersistentDict("explanations")
ACCIDENTS = PersistentDict("accidents", seed_data=_SEED_ACCIDENTS)

MESSAGES = PersistentList("messages", max_items=500)
ALERTS = PersistentList("alerts", seed_data=_SEED_ALERTS, max_items=300)
ROUTES = PersistentList("routes", max_items=200)
DEVICE_TOKENS = PersistentList("device_tokens", max_items=200)
NOTIFICATION_HISTORY = PersistentList("notification_history", max_items=300)

# Multi-vehicle simulated V2V stores (50m BSM logs, network-wide attack broadcasts, police dispatch)
V2V_LOGS = PersistentList("v2v_logs", max_items=500)
ATTACK_BROADCASTS = PersistentList("attack_broadcasts", max_items=200)
POLICE_REPORTS = PersistentList("police_reports", max_items=200)

# Refresh HMAC emergency tokens on boot if any persisted token has expired
try:
    from app.services.emergency.vehicle_authentication import VehicleAuthenticator as _VA2
    for _eid, _erec in list(EMERGENCY_VEHICLES.items()):
        _ok, _, _ = _VA2.verify_signed_token(
            str(_erec.get("authorization_id", "")),
            _eid,
            str(_erec.get("vehicle_type", "Ambulance")),
        )
        if not _ok:
            _tok, _claims = _VA2.issue_signed_token(_eid, str(_erec.get("vehicle_type", "Ambulance")), ttl_seconds=86400)
            _erec["authorization_id"] = _tok
            _erec["credential_issuer"] = _claims["iss"]
except Exception:
    pass
