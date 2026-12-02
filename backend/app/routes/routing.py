from fastapi import APIRouter, HTTPException, status
from pydantic import BaseModel, Field
from typing import Dict, Any, List
from app.database.store import ACCIDENTS, ROUTES
from app.services.routing.route_config import SAHIWAL_NODE_ALIASES, SAHIWAL_NODE_METADATA
from app.services.routing.route_optimizer import RouteOptimizer

router = APIRouter()


class RouteRecommendPayload(BaseModel):
    vehicle_id: str = "AMB_404"
    source: str = "A"
    destination: str = "F"
    vehicle_type: str = "Standard"
    traffic_condition: str = "Medium"
    algorithm: str = Field(default="astar", description="dijkstra or astar")
    blocked_roads: List[str] = Field(default_factory=list)
    congestion_overrides: Dict[str, float] = Field(default_factory=dict)


class AccidentPayload(BaseModel):
    accident_id: str
    location: Dict[str, float] = Field({"x": 73.1114, "y": 30.6682})
    severity: str = Field("Medium", description="Low, Medium, High, Critical")
    affected_roads: List[str] = Field(..., description="e.g. ['ROAD_BC']")


def _resolve_node(raw: str) -> str:
    key = raw.strip().upper().replace(" ", "_")
    return SAHIWAL_NODE_ALIASES.get(key, key)


@router.get("/network")
def get_sahiwal_routing_network() -> Dict[str, Any]:
    """Returns the live Sahiwal city routing graph with current accident blockages."""
    optimizer = RouteOptimizer()
    blocked_roads = set()
    for acc in ACCIDENTS.values():
        blocked_roads.update(acc.get("affected_roads", []))

    nodes = list(SAHIWAL_NODE_METADATA.values())
    edges = []
    for u, v, attrs in optimizer.graph.edges(data=True):
        road_id = attrs.get("road_id", f"ROAD_{u}{v}")
        edges.append({
            "from": u,
            "to": v,
            "road_id": road_id,
            "road_name": attrs.get("road_name", road_id),
            "distance_km": attrs.get("distance", 0.0),
            "speed_limit": attrs.get("speed_limit", 60.0),
            "traffic_density": attrs.get("traffic_density", 20.0),
            "is_blocked": road_id in blocked_roads,
        })

    return {
        "city": "Sahiwal, Punjab, Pakistan",
        "center_gps": {"lat": 30.6682, "lng": 73.1114},
        "nodes": nodes,
        "edges": edges,
        "active_accidents": list(ACCIDENTS.values()),
    }


@router.post("/recommend")
def recommend_route(payload: RouteRecommendPayload):
    optimizer = RouteOptimizer()
    source = _resolve_node(payload.source)
    destination = _resolve_node(payload.destination)

    if source not in optimizer.graph.nodes or destination not in optimizer.graph.nodes:
        raise HTTPException(
            status_code=400,
            detail=f"Invalid Sahiwal routing node(s): {payload.source} -> {payload.destination}.",
        )

    # Identify blocked road segments due to active accidents + optional simulation overrides
    blocked_roads = list(payload.blocked_roads)
    for acc in ACCIDENTS.values():
        for r in acc.get("affected_roads", []):
            if r not in blocked_roads:
                blocked_roads.append(r)

    res = optimizer.optimize_route(
        vehicle_id=payload.vehicle_id,
        source=source,
        destination=destination,
        accident_roads=blocked_roads,
        vehicle_type=payload.vehicle_type,
        algorithm=payload.algorithm,
        congestion_overrides=payload.congestion_overrides,
    )

    if not res.get("recommended_route"):
        raise HTTPException(status_code=400, detail=res["reason"])

    ROUTES.append(res)

    if not blocked_roads and "traffic" in res["reason"].lower():
        from app.services.event_listener import VANETEventListener
        listener = VANETEventListener()
        congested_road = None
        for u, v, attrs in optimizer.graph.edges(data=True):
            if attrs.get("traffic_density", 0.0) >= 70.0:
                congested_road = attrs.get("road_name", attrs.get("road_id", f"ROAD_{u}{v}"))
                break
        if congested_road:
            listener.on_congestion_detected(
                road_id=congested_road,
                detour_road=" -> ".join(res["recommended_route"]),
            )

    recommended_names = [
        SAHIWAL_NODE_METADATA.get(n, {}).get("short_name", n)
        for n in res["recommended_route"]
    ]
    alternative_names = [
        SAHIWAL_NODE_METADATA.get(n, {}).get("short_name", n)
        for n in res["alternative_route"]
    ]

    return {
        "city": "Sahiwal, Punjab, Pakistan",
        "algorithm_used": res.get("algorithm_used", "A*"),
        "recommended_route": res["recommended_route"],
        "recommended_route_names": recommended_names,
        "distance_km": res.get("distance_km", 0.0),
        "alternative_route": res["alternative_route"],
        "alternative_route_names": alternative_names,
        "alternative_distance_km": res.get("alternative_distance_km", 0.0),
        "alternative_eta": res.get("alternative_eta", 0.0),
        "alternatives": res.get("alternatives", []),
        "eta": res["eta"],
        "reason": res["reason"],
        "blocked_roads": blocked_roads,
        "comparison": res.get("comparison", {}),
    }


@router.post("/accidents/", status_code=status.HTTP_201_CREATED)
def create_accident(payload: AccidentPayload):
    if payload.accident_id in ACCIDENTS:
        raise HTTPException(status_code=400, detail="Accident event already exists.")

    ACCIDENTS[payload.accident_id] = payload.model_dump()

    from app.services.event_listener import VANETEventListener
    listener = VANETEventListener()
    listener.on_accident_reported(
        accident_id=payload.accident_id,
        location_desc=f"Sahiwal segments {payload.affected_roads}",
        severity=payload.severity,
        affected_area=150.0,
    )

    return {"message": "Accident event logged successfully", "accident": ACCIDENTS[payload.accident_id]}


@router.delete("/accidents/{accident_id}")
def clear_accident(accident_id: str):
    if accident_id not in ACCIDENTS:
        raise HTTPException(status_code=404, detail="Accident ID not found.")
    removed = ACCIDENTS.pop(accident_id)
    return {"message": "Accident cleared", "accident": removed}


@router.get("/accidents/")
def get_active_accidents():
    return list(ACCIDENTS.values())
