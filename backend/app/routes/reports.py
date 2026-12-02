from fastapi import APIRouter, HTTPException
from app.database.store import (
    ATTACK_BROADCASTS,
    EMERGENCY_VEHICLES,
    MESSAGES,
    POLICE_REPORTS,
    PREDICTIONS,
    TRUST_SCORES,
    V2V_LOGS,
    VEHICLES,
)
from app.services.trust_engine import TrustEngine

router = APIRouter()


@router.get("/security")
def get_security_report():
    malicious_count = sum(1 for v in TRUST_SCORES.values() if v.get("current_score", 100.0) < 40.0)

    # Aggregate attack distribution from live ML predictions + network-wide simulation attacks
    attack_dist = {}
    for pred in PREDICTIONS.values():
        attack = pred.get("attack_type", "NONE")
        if attack and attack != "NONE":
            attack_dist[attack] = attack_dist.get(attack, 0) + 1
    for atk in ATTACK_BROADCASTS:
        attack = atk.get("attack_type", "Unknown Attack")
        attack_dist[attack] = attack_dist.get(attack, 0) + 1

    scores = [v.get("current_score", 100.0) for v in TRUST_SCORES.values()]
    avg_trust = sum(scores) / len(scores) if scores else 100.0

    return {
        "city": "Sahiwal, Punjab, Pakistan",
        "malicious_vehicle_count": malicious_count,
        "attack_distribution": attack_dist,
        "trust_statistics": {
            "average_trust_score": round(avg_trust, 2),
            "total_evaluated_vehicles": len(TRUST_SCORES),
        },
        "emergency_events": list(EMERGENCY_VEHICLES.values()),
        "police_reports_count": len(POLICE_REPORTS),
        "v2v_logs_count": len(V2V_LOGS),
    }


@router.get("/vehicle/{vehicle_id}")
def get_vehicle_report(vehicle_id: str):
    if vehicle_id not in VEHICLES:
        raise HTTPException(status_code=404, detail="Vehicle not found in registered records.")

    vehicle_msgs = [m for m in MESSAGES if m.get("vehicle_id") == vehicle_id]

    engine = TrustEngine()
    history = engine.history_manager.load_history(vehicle_id)

    return {
        "vehicle_id": vehicle_id,
        "details": VEHICLES[vehicle_id],
        "message_logs": vehicle_msgs,
        "trust_history": history.get("trust_history", [100.0]),
        "attack_history": history.get("attack_history", []),
    }
