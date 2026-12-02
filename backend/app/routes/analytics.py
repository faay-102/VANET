from fastapi import APIRouter
from app.database.store import (
    ALERTS,
    ATTACK_BROADCASTS,
    EMERGENCY_VEHICLES,
    POLICE_REPORTS,
    TRUST_SCORES,
    V2V_LOGS,
    VEHICLES,
)

router = APIRouter()


@router.get("/dashboard")
@router.get("/overview")
def get_dashboard_analytics():
    total_vehicles = len(VEHICLES)

    malicious = 0
    trusted = 0
    suspicious = 0
    for v in TRUST_SCORES.values():
        score = float(v.get("current_score", 100.0))
        if score < 40.0:
            malicious += 1
        elif score >= 80.0:
            trusted += 1
        else:
            suspicious += 1

    return {
        "city": "Sahiwal, Punjab, Pakistan",
        "total_vehicles": total_vehicles,
        "malicious_vehicles": malicious,
        "suspicious_vehicles": suspicious,
        "trusted_vehicles": trusted,
        "emergency_vehicles": len(EMERGENCY_VEHICLES),
        "active_alerts": len(ALERTS),
        "police_dispatches": len(POLICE_REPORTS),
        "network_attack_broadcasts": len(ATTACK_BROADCASTS),
        "v2v_exchanges_logged": len(V2V_LOGS),
    }
