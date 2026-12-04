"""
Centralized in-memory simulation store for SAHIWAL SMART VANET (Sahiwal, Punjab, Pakistan).
Provides live backing data for REST API endpoints, routing, police dispatch, and Flutter dashboard.
Origin Reference: Mission Chowk, Sahiwal (30.6682 N, 73.1114 E)
"""

from datetime import datetime, timezone

# Centralized in-memory fleet store (Sahiwal, Punjab, Pakistan)
VEHICLES = {
    "VEH_101": {
        "vehicle_id": "VEH_101",
        "license_plate": "SLW-4821",
        "vehicle_type": "Autonomous",
        "speed": 52.0,
        "acceleration": 1.1,
        "direction": "East",
        "location": {"x": 73.1114, "y": 30.6682},
        "latitude": 30.6682,
        "longitude": 73.1114,
        "road_name": "High Street",
        "area_name": "Mission Chowk Area",
        "trust_score": 95.0,
        "trust_status": "Trusted",
        "status": "ACTIVE",
        "attack_type": "None",
        "is_emergency": False,
        "last_activity": datetime.now(timezone.utc).isoformat()
    },
    "VEH_203": {
        "vehicle_id": "VEH_203",
        "license_plate": "SLW-9034",
        "vehicle_type": "Standard",
        "speed": 124.5,
        "acceleration": 8.5,
        "direction": "West",
        "location": {"x": 73.1120, "y": 30.6752},
        "latitude": 30.6752,
        "longitude": 73.1120,
        "road_name": "GT Road (N-5)",
        "area_name": "Farid Town Chowk Area",
        "trust_score": 54.0,
        "trust_status": "Suspicious",
        "status": "FLAGGED",
        "attack_type": "Speed Anomaly",
        "is_emergency": False,
        "last_activity": datetime.now(timezone.utc).isoformat()
    },
    "VEH_305": {
        "vehicle_id": "VEH_305",
        "license_plate": "SLW-7745",
        "vehicle_type": "Standard",
        "speed": 25.0,
        "acceleration": -0.5,
        "direction": "East",
        "location": {"x": 73.1030, "y": 30.6605},
        "latitude": 30.6605,
        "longitude": 73.1030,
        "road_name": "Stadium Road",
        "area_name": "COMSATS / Stadium Chowk Area",
        "trust_score": 28.0,
        "trust_status": "Untrusted",
        "status": "PENALIZED",
        "attack_type": "False Position Telemetry",
        "is_emergency": False,
        "last_activity": datetime.now(timezone.utc).isoformat()
    },
    "AMB_404": {
        "vehicle_id": "AMB_404",
        "license_plate": "AMB-SLW-1122",
        "vehicle_type": "Ambulance",
        "speed": 68.0,
        "acceleration": 1.4,
        "direction": "East",
        "location": {"x": 73.1255, "y": 30.6645},
        "latitude": 30.6645,
        "longitude": 73.1255,
        "road_name": "DHQ Hospital Road",
        "area_name": "DHQ Teaching Hospital Sahiwal",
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
        "license_plate": "SLW-5099",
        "vehicle_type": "Standard",
        "speed": 98.0,
        "acceleration": 4.2,
        "direction": "North-East",
        "location": {"x": 73.1235, "y": 30.6730},
        "latitude": 30.6730,
        "longitude": 73.1235,
        "road_name": "Jail Road",
        "area_name": "Pull Bazar Crossing Area",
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
        "license_plate": "POL-SLW-601",
        "vehicle_type": "Police",
        "speed": 72.0,
        "acceleration": 2.1,
        "direction": "South-East",
        "location": {"x": 73.0990, "y": 30.6745},
        "latitude": 30.6745,
        "longitude": 73.0990,
        "road_name": "GT Road (N-5)",
        "area_name": "Police Lines / DPO Sahiwal",
        "trust_score": 97.5,
        "trust_status": "Trusted",
        "status": "ACTIVE",
        "attack_type": "None",
        "is_emergency": True,
        "authorization_id": "AUTH_EMERGENCY_POLICE_601",
        "last_activity": datetime.now(timezone.utc).isoformat()
    }
}

EMERGENCY_VEHICLES = {
    "AMB_404": {
        "vehicle_id": "AMB_404",
        "license_plate": "AMB-SLW-1122",
        "vehicle_type": "Ambulance",
        "authorization_id": "AUTH_EMERGENCY_AMBULANCE_AMB_404",
        "registration_number": "RESCUE-1122-SLW",
        "operator_name": "Rescue 1122 & DHQ Teaching Hospital Sahiwal",
        "status": "Active",
        "location": {"x": 73.1255, "y": 30.6645}
    },
    "POLICE_601": {
        "vehicle_id": "POLICE_601",
        "license_plate": "POL-SLW-601",
        "vehicle_type": "Police",
        "authorization_id": "AUTH_EMERGENCY_POLICE_601",
        "registration_number": "DPO-SLW-PATROL-01",
        "operator_name": "Sahiwal District Police / DPO Patrol Command",
        "status": "Active",
        "location": {"x": 73.0990, "y": 30.6745}
    },
    "POL-601": {
        "vehicle_id": "POL-601",
        "license_plate": "POL-SLW-601",
        "vehicle_type": "Police",
        "authorization_id": "",
        "registration_number": "DPO-SLW-PATROL-601",
        "operator_name": "Sahiwal District Police Patrol Unit POL-601",
        "status": "Active",
        "location": {"x": 73.1000, "y": 30.6700}
    },
    "AMB-701": {
        "vehicle_id": "AMB-701",
        "license_plate": "AMB-SLW-1122",
        "vehicle_type": "Ambulance",
        "authorization_id": "",
        "registration_number": "RESCUE-1122-SLW-701",
        "operator_name": "Rescue 1122 DHQ Teaching Hospital Sahiwal",
        "status": "Active",
        "location": {"x": 73.1032, "y": 30.6829}
    },
    "FIRE-801": {
        "vehicle_id": "FIRE-801",
        "license_plate": "FIR-SLW-801",
        "vehicle_type": "Fire Brigade",
        "authorization_id": "",
        "registration_number": "RESCUE-FIRE-SLW-801",
        "operator_name": "Sahiwal Municipal Fire & Rescue",
        "status": "Active",
        "location": {"x": 73.1050, "y": 30.6690}
    }
}

# Issue valid HMAC-SHA256 cryptographic emergency tokens for all active registered units
try:
    from app.services.emergency.vehicle_authentication import VehicleAuthenticator as _VA
    for _eid, _erec in EMERGENCY_VEHICLES.items():
        _tok, _claims = _VA.issue_signed_token(_eid, _erec["vehicle_type"], ttl_seconds=86400)
        _erec["authorization_id"] = _tok
        _erec["credential_issuer"] = _claims["iss"]
except Exception:
    pass

TRUST_SCORES = {
    "VEH_101": {"current_score": 95.0, "status": "Trusted", "trust_status": "Trusted Vehicle", "history": [96.0, 95.5, 95.0]},
    "VEH_203": {"current_score": 54.0, "status": "Suspicious", "trust_status": "Suspicious Vehicle", "history": [85.0, 70.0, 54.0]},
    "VEH_305": {"current_score": 28.0, "status": "Untrusted", "trust_status": "Malicious / Untrusted Vehicle", "history": [65.0, 45.0, 28.0]},
    "AMB_404": {"current_score": 99.0, "status": "Trusted", "trust_status": "Trusted Vehicle", "history": [100.0, 99.5, 99.0]},
    "VEH_509": {"current_score": 35.0, "status": "Untrusted", "trust_status": "Malicious / Untrusted Vehicle", "history": [70.0, 50.0, 35.0]},
    "POLICE_601": {"current_score": 97.5, "status": "Trusted", "trust_status": "Trusted Vehicle", "history": [98.0, 97.8, 97.5]}
}

MESSAGES = []
PREDICTIONS = {}
EXPLANATIONS = {}

ALERTS = [
    {
        "id": "A-001",
        "category": "Security",
        "title": "Malicious Vehicle Roaming in Sahiwal (Plate SLW-7745)",
        "subtitle": "VeReMi kinematic anomaly signature matched near COMSATS / Stadium Chowk",
        "vehicle_id": "VEH_305",
        "severity": "High",
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "is_read": False,
        "metadata": {"attack_type": "False Position Telemetry", "license_plate": "SLW-7745", "area": "COMSATS / Stadium Chowk"}
    },
    {
        "id": "A-002",
        "category": "Traffic",
        "title": "Accident Blockage on Farid Town Road (ROAD_BC)",
        "subtitle": "Dijkstra/A* Sahiwal detour recommended via Stadium Rd → High Street → DHQ Hospital",
        "vehicle_id": "GLOBAL",
        "severity": "Medium",
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "is_read": False,
        "metadata": {"affected_roads": ["ROAD_BC"], "road_name": "Farid Town Road"}
    },
    {
        "id": "A-003",
        "category": "Emergency",
        "title": "Fake Emergency Beacon Intercepted (Plate SLW-5099)",
        "subtitle": "Unverified siren token rejected near Pull Bazar Crossing, Sahiwal",
        "vehicle_id": "VEH_509",
        "severity": "Critical",
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "is_read": False,
        "metadata": {"token": "INVALID_UNVERIFIED_TOKEN", "license_plate": "SLW-5099"}
    }
]

ACCIDENTS = {
    "ACC_SLW_DEFAULT": {
        "accident_id": "ACC_SLW_DEFAULT",
        "location": {"x": 73.1117, "y": 30.6716},
        "gps_lat": 30.6716,
        "gps_lng": 73.1117,
        "road_name": "Farid Town Road",
        "area_name": "Farid Town – Mission Chowk Corridor",
        "severity": "High",
        "affected_roads": ["ROAD_BC"]
    }
}

ROUTES = []
DEVICE_TOKENS = []
NOTIFICATION_HISTORY = []

# Multi-vehicle Sahiwal V2V simulation stores (50m BSM logs, network-wide attack broadcasts, police dispatch)
V2V_LOGS = []
ATTACK_BROADCASTS = []
POLICE_REPORTS = []
