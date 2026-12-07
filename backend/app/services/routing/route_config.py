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

# Simulated Urban Grid Junction Coordinates (km grid for admissible A* Euclidean heuristic)
NODE_COORDINATES = {
    "A": (0.0, 0.0),   # West Gate / Police HQ
    "B": (3.0, 4.0),   # North Junction
    "C": (6.0, 0.0),   # Central Hub
    "D": (3.0, -4.0),  # South Junction
    "E": (9.0, 4.0),   # East Interchange
    "F": (12.0, 0.0),  # City General Hospital
}

# Synthetic simulated urban map node metadata (arbitrary local simulation coordinate frame)
SIM_NODE_METADATA = {
    "A": {
        "id": "A",
        "name": "West Gate / Police HQ",
        "short_name": "Police HQ",
        "lat": 0.0045,
        "lng": -0.0124,
        "kind": "police_hq",
    },
    "B": {
        "id": "B",
        "name": "North Junction",
        "short_name": "North Junction",
        "lat": 0.0078,
        "lng": 0.0006,
        "kind": "junction",
    },
    "C": {
        "id": "C",
        "name": "Central Hub",
        "short_name": "Central Hub",
        "lat": 0.0000,
        "lng": 0.0000,
        "kind": "central_hub",
    },
    "D": {
        "id": "D",
        "name": "South Junction",
        "short_name": "South Junction",
        "lat": -0.0077,
        "lng": -0.0084,
        "kind": "junction",
    },
    "E": {
        "id": "E",
        "name": "East Interchange",
        "short_name": "East Interchange",
        "lat": 0.0048,
        "lng": 0.0121,
        "kind": "junction",
    },
    "F": {
        "id": "F",
        "name": "City General Hospital",
        "short_name": "General Hospital",
        "lat": -0.0037,
        "lng": 0.0146,
        "kind": "hospital",
    },
}

# Aliases so API clients can pass either canonical IDs ("A".."F") or simulated junction keys
SIM_NODE_ALIASES = {
    "WEST_GATE": "A",
    "POLICE_HQ": "A",
    "NORTH_JUNCTION": "B",
    "CENTRAL_HUB": "C",
    "SOUTH_JUNCTION": "D",
    "EAST_INTERCHANGE": "E",
    "GENERAL_HOSPITAL": "F",
    "HOSPITAL": "F",
}

# Dynamic Route Cost Formula weights (Must sum to 1.0)
WEIGHT_DISTANCE = 0.40
WEIGHT_CONGESTION = 0.40
WEIGHT_ACCIDENT_RISK = 0.20

assert abs((WEIGHT_DISTANCE + WEIGHT_CONGESTION + WEIGHT_ACCIDENT_RISK) - 1.0) < 1e-6, "Weights must sum to 1.0"
