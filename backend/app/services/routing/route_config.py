import os
from pathlib import Path

# Paths
ROUTING_DIR = Path(__file__).resolve().parent
SERVICES_DIR = ROUTING_DIR.parent
APP_DIR = SERVICES_DIR.parent
BACKEND_DIR = APP_DIR.parent
REPORTS_DIR = BACKEND_DIR / "reports"
ROUTING_PLOTS_DIR = REPORTS_DIR / "routes"

# Ensure plot directories exist
os.makedirs(ROUTING_PLOTS_DIR, exist_ok=True)

# Sahiwal, Punjab, Pakistan City Junction Coordinates (km grid for admissible A* Euclidean heuristic)
NODE_COORDINATES = {
    "A": (0.0, 0.0),   # Police Lines / GT Road Gate
    "B": (3.0, 4.0),   # Farid Town Chowk
    "C": (6.0, 0.0),   # Mission Chowk (Central Sahiwal Hub)
    "D": (3.0, -4.0),  # COMSATS / Stadium Chowk
    "E": (9.0, 4.0),   # Pull Bazar / Railway Crossing
    "F": (12.0, 0.0),  # DHQ Teaching Hospital Sahiwal
}

# Authentic Sahiwal, Punjab, Pakistan landmark metadata for each graph node
SAHIWAL_NODE_METADATA = {
    "A": {
        "id": "A",
        "name": "Police Lines / GT Road Gate",
        "short_name": "Police Lines",
        "lat": 30.6745,
        "lng": 73.0990,
        "kind": "police_hq",
    },
    "B": {
        "id": "B",
        "name": "Farid Town Chowk",
        "short_name": "Farid Town",
        "lat": 30.6760,
        "lng": 73.1120,
        "kind": "junction",
    },
    "C": {
        "id": "C",
        "name": "Mission Chowk",
        "short_name": "Mission Chowk",
        "lat": 30.6682,
        "lng": 73.1114,
        "kind": "central_hub",
    },
    "D": {
        "id": "D",
        "name": "COMSATS / Stadium Chowk",
        "short_name": "Stadium Chowk",
        "lat": 30.6605,
        "lng": 73.1030,
        "kind": "junction",
    },
    "E": {
        "id": "E",
        "name": "Pull Bazar / Railway Crossing",
        "short_name": "Pull Bazar",
        "lat": 30.6730,
        "lng": 73.1235,
        "kind": "junction",
    },
    "F": {
        "id": "F",
        "name": "DHQ Teaching Hospital Sahiwal",
        "short_name": "DHQ Hospital",
        "lat": 30.6645,
        "lng": 73.1260,
        "kind": "hospital",
    },
}

# Aliases so API clients can pass either canonical IDs ("A".."F") or Sahiwal landmark keys
SAHIWAL_NODE_ALIASES = {
    "POLICE_LINES": "A",
    "GT_ROAD_GATE": "A",
    "FARID_TOWN": "B",
    "FARID_TOWN_CHOWK": "B",
    "MISSION_CHOWK": "C",
    "STADIUM_CHOWK": "D",
    "COMSATS": "D",
    "PULL_BAZAR": "E",
    "DHQ_HOSPITAL": "F",
}

# Dynamic Route Cost Formula weights (Must sum to 1.0)
WEIGHT_DISTANCE = 0.40
WEIGHT_CONGESTION = 0.40
WEIGHT_ACCIDENT_RISK = 0.20

assert abs((WEIGHT_DISTANCE + WEIGHT_CONGESTION + WEIGHT_ACCIDENT_RISK) - 1.0) < 1e-6, "Weights must sum to 1.0"
