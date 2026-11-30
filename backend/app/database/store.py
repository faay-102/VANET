"""
Centralized in-memory simulation store with realistic active VANET fleet state.
Provides live backing data for REST API endpoints and Flutter dashboard.
"""

from datetime import datetime

# Centralized in-memory database store
VEHICLES = {
    "VEH_101": {
        "vehicle_id": "VEH_101",
        "vehicle_type": "Standard",
        "speed": 48.5,
        "acceleration": 1.2,
        "direction": "North",
        "location": {"x": 73.0479, "y": 33.6844},
        "latitude": 33.6844,
        "longitude": 73.0479,
        "trust_score": 92.5,
        "trust_status": "Trusted",
        "status": "ACTIVE",
        "attack_type": "None",
        "is_emergency": False,
        "last_activity": datetime.utcnow().isoformat()
    },
    "VEH_203": {
        "vehicle_id": "VEH_203",
        "vehicle_type": "Standard",
        "speed": 120.2,
        "acceleration": 8.5,
        "direction": "West",
        "location": {"x": 73.0589, "y": 33.6934},
        "latitude": 33.6934,
        "longitude": 73.0589,
        "trust_score": 54.0,
        "trust_status": "Suspicious",
        "status": "FLAGGED",
        "attack_type": "Speed Anomaly",
        "is_emergency": False,
        "last_activity": datetime.utcnow().isoformat()
    },
    "VEH_305": {
        "vehicle_id": "VEH_305",
        "vehicle_type": "Standard",
        "speed": 25.0,
        "acceleration": -0.5,
        "direction": "East",
        "location": {"x": 73.0645, "y": 33.7012},
        "latitude": 33.7012,
        "longitude": 73.0645,
        "trust_score": 28.0,
        "trust_status": "Untrusted",
        "status": "PENALIZED",
        "attack_type": "False Position Telemetry",
        "is_emergency": False,
        "last_activity": datetime.utcnow().isoformat()
    },
    "AMB_404": {
        "vehicle_id": "AMB_404",
        "vehicle_type": "Ambulance",
        "speed": 65.0,
        "acceleration": 0.0,
        "direction": "South",
        "location": {"x": 73.0379, "y": 33.6744},
        "latitude": 33.6744,
        "longitude": 73.0379,
        "trust_score": 99.0,
        "trust_status": "Trusted",
        "status": "ACTIVE",
        "attack_type": "None",
        "is_emergency": True,
        "authorization_id": "AUTH_EMERGENCY_AMBULANCE_AMB_404",
        "last_activity": datetime.utcnow().isoformat()
    },
    "VEH_509": {
        "vehicle_id": "VEH_509",
        "vehicle_type": "Standard",
        "speed": 98.0,
        "acceleration": 4.2,
        "direction": "North-East",
        "location": {"x": 73.0789, "y": 33.7122},
        "latitude": 33.7122,
        "longitude": 73.0789,
        "trust_score": 35.0,
        "trust_status": "Untrusted",
        "status": "REJECTED",
        "attack_type": "Fake Emergency Claim",
        "is_emergency": True,
        "authorization_id": "INVALID_UNVERIFIED_TOKEN",
        "last_activity": datetime.utcnow().isoformat()
    },
    "POLICE_601": {
        "vehicle_id": "POLICE_601",
        "vehicle_type": "Police",
        "speed": 72.0,
        "acceleration": 2.1,
        "direction": "North-West",
        "location": {"x": 73.0512, "y": 33.6890},
        "latitude": 33.6890,
        "longitude": 73.0512,
        "trust_score": 96.5,
        "trust_status": "Trusted",
        "status": "ACTIVE",
        "attack_type": "None",
        "is_emergency": True,
        "authorization_id": "AUTH_EMERGENCY_POLICE_601",
        "last_activity": datetime.utcnow().isoformat()
    }
}

EMERGENCY_VEHICLES = {
    "AMB_404": {
        "vehicle_id": "AMB_404",
        "vehicle_type": "Ambulance",
        "authorization_id": "AUTH_EMERGENCY_AMBULANCE_AMB_404",
        "registration_number": "REG-AMB-404",
        "operator_name": "Metro Emergency Services",
        "status": "Active",
        "location": {"x": 73.0379, "y": 33.6744}
    },
    "POLICE_601": {
        "vehicle_id": "POLICE_601",
        "vehicle_type": "Police",
        "authorization_id": "AUTH_EMERGENCY_POLICE_601",
        "registration_number": "REG-POL-601",
        "operator_name": "Highway Patrol Command",
        "status": "Active",
        "location": {"x": 73.0512, "y": 33.6890}
    }
}

TRUST_SCORES = {
    "VEH_101": {"current_score": 92.5, "status": "Trusted", "history": [95.0, 93.0, 92.5]},
    "VEH_203": {"current_score": 54.0, "status": "Suspicious", "history": [85.0, 70.0, 54.0]},
    "VEH_305": {"current_score": 28.0, "status": "Untrusted", "history": [65.0, 45.0, 28.0]},
    "AMB_404": {"current_score": 99.0, "status": "Trusted", "history": [100.0, 99.5, 99.0]},
    "VEH_509": {"current_score": 35.0, "status": "Untrusted", "history": [70.0, 50.0, 35.0]},
    "POLICE_601": {"current_score": 96.5, "status": "Trusted", "history": [98.0, 97.0, 96.5]}
}

MESSAGES = []
PREDICTIONS = {}
EXPLANATIONS = {}

ALERTS = [
    {
        "id": "A-001",
        "category": "Security",
        "title": "Malicious Vehicle Detected",
        "subtitle": "VeReMi Attack 16 Signature matched",
        "vehicle_id": "VEH_305",
        "severity": "High",
        "timestamp": datetime.utcnow().isoformat(),
        "is_read": False,
        "metadata": {"attack_type": "False Position Telemetry"}
    },
    {
        "id": "A-002",
        "category": "Traffic",
        "title": "Accident Blockage on Road BC",
        "subtitle": "Dijkstra detour recommended via Road D-C-F",
        "vehicle_id": "GLOBAL",
        "severity": "Medium",
        "timestamp": datetime.utcnow().isoformat(),
        "is_read": False,
        "metadata": {"affected_roads": ["ROAD_BC"]}
    },
    {
        "id": "A-003",
        "category": "Emergency",
        "title": "Fake Emergency Beacon Intercepted",
        "subtitle": "Unverified token broadcast rejected",
        "vehicle_id": "VEH_509",
        "severity": "Critical",
        "timestamp": datetime.utcnow().isoformat(),
        "is_read": False,
        "metadata": {"token": "INVALID_UNVERIFIED_TOKEN"}
    }
]

ACCIDENTS = {
    "ACC_MASTER_1": {
        "accident_id": "ACC_MASTER_1",
        "location": {"x": 500.0, "y": 500.0},
        "severity": "Critical",
        "affected_roads": ["ROAD_BC"]
    }
}

ROUTES = []
DEVICE_TOKENS = []
NOTIFICATION_HISTORY = []
