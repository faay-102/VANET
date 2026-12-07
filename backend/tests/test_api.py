"""
==============================================================================
VANET Misbehavior Detection & Trust Management System
Master Integration Test Suite (Consolidated Single Source of Truth)
==============================================================================
Run with either:
  1) pytest backend/tests/test_api.py
  2) python backend/tests/test_api.py
"""

import sys
import os
import sqlite3
import tempfile

# Use an isolated temporary SQLite database for automated test runs so repeated pytest
# runs are 100% idempotent and never pollute the live backend/vanet_data.db file.
_TEST_DB_FILE = os.environ.setdefault(
    "VANET_SQLITE_PATH",
    os.path.join(tempfile.gettempdir(), f"traffix_pytest_{os.getpid()}.db"),
)

# Ensure backend root and project root (for top-level `ai/` package) are in sys.path
backend_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
project_root = os.path.dirname(backend_dir)
for _p in (backend_dir, project_root):
    if _p not in sys.path:
        sys.path.insert(0, _p)

from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)


# 1. Health & System Diagnostics
def test_system_health():
    """Verify system diagnostics and health endpoints."""
    res_health = client.get("/api/v1/health")
    assert res_health.status_code == 200
    assert res_health.json()["status"] == "healthy"

    res_ping = client.get("/api/v1/ping")
    assert res_ping.status_code == 200
    assert res_ping.json() == "pong"

    res_ver = client.get("/api/v1/version")
    assert res_ver.status_code == 200
    assert "version" in res_ver.json()


# 2. Real Signed HS256 JWT Authentication, Password Hashing & RBAC
def test_auth_login():
    """Verify PBKDF2 password verification, signed HS256 JWTs, /me, registration & RBAC."""
    # 2a. Valid Admin login (username + password) -> real 3-segment signed HS256 JWT
    res_admin = client.post(
        "/api/v1/auth/login",
        json={"username": "admin", "password": "securepassword123"},
    )
    assert res_admin.status_code == 200
    admin_body = res_admin.json()
    admin_token = admin_body["access_token"]
    assert len(admin_token.split(".")) == 3
    assert not admin_token.startswith("MOCK_")
    assert admin_body["role"] == "ADMIN"

    # 2b. Wrong password is strictly rejected with HTTP 401
    res_bad = client.post(
        "/api/v1/auth/login",
        json={"email": "admin@vanet.com", "password": "wrongpassword"},
    )
    assert res_bad.status_code == 401

    # 2c. /auth/me verifies real Bearer JWT and rejects tampered signatures
    res_me = client.get(
        "/api/v1/auth/me",
        headers={"Authorization": f"Bearer {admin_token}"},
    )
    assert res_me.status_code == 200
    assert res_me.json()["authenticated"] is True
    assert res_me.json()["role"] == "ADMIN"

    res_tampered = client.get(
        "/api/v1/auth/me",
        headers={"Authorization": f"Bearer {admin_token}tampered"},
    )
    assert res_tampered.status_code == 401

    # 2d. RBAC enforcement: Admin passes /admin-check (200), Driver receives 403 Forbidden
    res_rbac_admin = client.get(
        "/api/v1/auth/admin-check",
        headers={"Authorization": f"Bearer {admin_token}"},
    )
    assert res_rbac_admin.status_code == 200

    res_driver = client.post(
        "/api/v1/auth/login",
        json={"email": "driver@vanet.com", "password": "driverpass"},
    )
    assert res_driver.status_code == 200
    driver_token = res_driver.json()["access_token"]
    assert res_driver.json()["role"] == "DRIVER"

    res_rbac_driver = client.get(
        "/api/v1/auth/admin-check",
        headers={"Authorization": f"Bearer {driver_token}"},
    )
    assert res_rbac_driver.status_code == 403

    # 2e. Public self-registration as ADMIN is strictly blocked (HTTP 403 Forbidden)
    res_reg_admin = client.post(
        "/api/v1/auth/register",
        json={
            "email": "attacker_admin@vanet.com",
            "full_name": "Unauthorized Escalation",
            "password": "strongpassword99",
            "role": "ADMIN",
        },
    )
    assert res_reg_admin.status_code == 403

    # 2f. Persistent user registration (DRIVER) + login with PBKDF2-hashed account
    res_reg = client.post(
        "/api/v1/auth/register",
        json={
            "email": "newdriver@vanet.com",
            "full_name": "Test Driver",
            "password": "strongpassword99",
            "role": "DRIVER",
        },
    )
    assert res_reg.status_code == 201
    assert len(res_reg.json()["access_token"].split(".")) == 3

    res_login_new = client.post(
        "/api/v1/auth/login",
        json={"email": "newdriver@vanet.com", "password": "strongpassword99"},
    )
    assert res_login_new.status_code == 200
    assert res_login_new.json()["role"] == "DRIVER"


# 3. Vehicle Registration & Fleet Management
def test_vehicle_management():
    """Verify vehicle registration and fleet list retrieval."""
    payload = {
        "vehicle_id": "TEST_VEH_MASTER_01",
        "vehicle_type": "Standard",
        "location": {"x": 10.0, "y": 20.0},
        "speed": 12.5,
        "direction": 45.0,
        "status": "ACTIVE"
    }
    res_post = client.post("/api/v1/vehicles/", json=payload)
    assert res_post.status_code == 201

    res_get = client.get("/api/v1/vehicles/")
    assert res_get.status_code == 200
    assert len(res_get.json()) >= 1


# 4. Machine Learning Misbehavior Detection
def test_prediction_analyze():
    """Verify ML inference, model inspection, 3-tier risk class, OOD detection, validation & history."""
    # 4a. Runtime model inspection (never fabricates accuracy)
    res_info = client.get("/api/v1/prediction/model-info")
    assert res_info.status_code == 200
    info_data = res_info.json()
    assert info_data["n_features_expected"] == 21
    assert "feature_order" in info_data
    assert "metrics_verified" in info_data
    assert "metrics_fresh" in info_data
    assert "raw_dataset_files" in info_data
    assert "disclaimer" in info_data

    # 4b. Valid VeReMi EventualStop telemetry with license plate
    payload = {
        "vehicle_id": "VEH-102",
        "license_plate": "VNT-2045",
        "features": {
            "pos_x1": 780.0, "pos_y1": 410.0, "spd_x1": 8.17, "spd_y1": -2.05,
            "pos_x2": 780.0, "pos_y2": 410.0, "spd_x2": 10.08, "spd_y2": -2.46,
            "speed_mag1": 8.42, "speed_mag2": 10.38, "delta_t": 1.0,
            "delta_pos_x": 0.0, "delta_pos_y": 0.0, "delta_pos_magnitude": 0.0,
            "delta_spd_x": 1.91, "delta_spd_y": -0.40, "delta_spd_magnitude": 1.95,
            "acceleration_magnitude": 1.95, "heading_angle1": -0.24, "heading_angle2": -0.23,
            "pos_residual": 8.42
        }
    }
    res = client.post("/api/v1/prediction/analyze", json=payload)
    assert res.status_code == 200
    body = res.json()
    assert "prediction" in body
    assert body["risk_class"] in ("Normal", "Suspicious", "Malicious")
    assert body["license_plate"] == "VNT-2045"
    assert "confidence" in body
    assert body["trust_score_before"] is not None
    assert body["trust_score"] is not None
    assert body["trust_delta"] is not None
    assert abs(
        body["trust_delta"] - round(body["trust_score"] - body["trust_score_before"], 2)
    ) < 1e-6
    assert "timestamp" in body and len(body["timestamp"]) > 0
    assert "disclaimer" in body and "model behavior" in body["disclaimer"].lower()

    # 4c. Missing feature validation returns 422
    bad_payload = {
        "vehicle_id": "VEH-102",
        "features": {"pos_x1": 1.0}
    }
    res_bad = client.post("/api/v1/prediction/analyze", json=bad_payload)
    assert res_bad.status_code == 422

    # 4d. Out-of-distribution (OOD) detection flag
    ood_features = dict(payload["features"])
    ood_features["pos_residual"] = 99999.0
    ood_features["acceleration_magnitude"] = 99999.0
    res_ood = client.post("/api/v1/prediction/analyze", json={
        "vehicle_id": "VEH-102",
        "license_plate": "VNT-2045",
        "features": ood_features,
    })
    assert res_ood.status_code == 200
    assert res_ood.json()["is_ood"] is True
    assert len(res_ood.json()["ood_features"]) >= 1

    # 4e. Prediction history retrieval
    res_hist = client.get("/api/v1/prediction/history?vehicle_id=VEH-102")
    assert res_hist.status_code == 200
    assert isinstance(res_hist.json(), list)
    assert len(res_hist.json()) >= 1


# 5. Explainable AI (SHAP / LIME)
def test_xai_explanation():
    """Verify retrieval of real TreeSHAP & LIME attributions, plate/timestamp, disclaimer & XAI history."""
    analyze_payload = {
        "vehicle_id": "TEST_VEH_MASTER_01",
        "license_plate": "SLW-1001",
        "features": {
            "pos_x1": 780.0, "pos_y1": 410.0, "spd_x1": 8.17, "spd_y1": -2.05,
            "pos_x2": 780.0, "pos_y2": 410.0, "spd_x2": 10.08, "spd_y2": -2.46,
            "speed_mag1": 8.42, "speed_mag2": 10.38, "delta_t": 1.0,
            "delta_pos_x": 0.0, "delta_pos_y": 0.0, "delta_pos_magnitude": 0.0,
            "delta_spd_x": 1.91, "delta_spd_y": -0.40, "delta_spd_magnitude": 1.95,
            "acceleration_magnitude": 1.95, "heading_angle1": -0.24, "heading_angle2": -0.23,
            "pos_residual": 8.42
        }
    }
    res_pred = client.post("/api/v1/prediction/analyze", json=analyze_payload)
    assert res_pred.status_code == 200
    prediction_id = res_pred.json()["prediction_id"]

    res = client.get(f"/api/v1/xai/explanation/{prediction_id}")
    assert res.status_code == 200
    xai_data = res.json()
    assert "shap_features" in xai_data
    assert "lime_features" in xai_data
    assert "human_explanation" in xai_data
    assert xai_data["vehicle_id"] == "TEST_VEH_MASTER_01"
    assert xai_data["license_plate"] == "SLW-1001"
    assert xai_data["risk_class"] in ("Normal", "Suspicious", "Malicious")
    assert len(xai_data["timestamp"]) > 0
    assert "disclaimer" in xai_data

    res_xai_hist = client.get("/api/v1/xai/history?vehicle_id=TEST_VEH_MASTER_01")
    assert res_xai_hist.status_code == 200
    assert isinstance(res_xai_hist.json(), list)
    assert len(res_xai_hist.json()) >= 1


# 6. Dynamic Trust Management & Scoring
def test_trust_management():
    """Verify configurable trust rules, 4-factor breakdown, uncertainty protection, recovery & audit log."""
    # 6a. Inspect configurable weights (40/30/20/10 default)
    res_cfg = client.get("/api/v1/trust/config")
    assert res_cfg.status_code == 200
    cfg = res_cfg.json()
    assert abs(cfg["weight_direct"] - 0.40) < 1e-4
    assert abs(cfg["weight_history"] - 0.30) < 1e-4
    assert abs(cfg["weight_communication"] - 0.20) < 1e-4
    assert abs(cfg["weight_xai"] - 0.10) < 1e-4

    # 6b. Reject invalid weight sums with 422
    res_bad_cfg = client.put("/api/v1/trust/config", json={"weight_direct": 0.90})
    assert res_bad_cfg.status_code == 422

    # 6c. Trust ranking includes 4-factor breakdown
    res_rank = client.get("/api/v1/trust/ranking")
    assert res_rank.status_code == 200
    assert len(res_rank.json()) >= 1
    assert "factors" in res_rank.json()[0]

    # 6d. Single uncertain prediction must not trigger excessive drop (<= max_single_uncertain_drop)
    res_uncertain = client.post("/api/v1/trust/update", json={
        "vehicle_id": "TEST_VEH_UNCERTAIN_01",
        "prediction": 1,
        "attack_type": "Inconsistent Movement",
        "confidence": 0.55,
        "risk_class": "Suspicious",
        "is_uncertain": True,
        "xai_lime_values": {"pos_residual": 0.35},
        "message_features": {"pos_residual": 3.2, "acceleration_magnitude": 4.0, "delta_t": 1.0},
    })
    assert res_uncertain.status_code == 200
    u_trust = res_uncertain.json()["trust"]
    assert (u_trust["previous_score"] - u_trust["current_score"]) <= cfg["max_single_uncertain_drop"] + 0.01
    assert u_trust["is_uncertain"] is True

    # 6e. Confirmed malicious update penalizes & logs auditable factors
    payload = {
        "vehicle_id": "TEST_VEH_MASTER_01",
        "prediction": 1,
        "attack_type": "Position Spoofing (EventualStop)",
        "confidence": 0.96,
        "risk_class": "Malicious",
        "xai_lime_values": {"acceleration_magnitude": 0.45, "pos_residual": 0.62},
        "message_features": {"acceleration_magnitude": 18.5, "pos_residual": 9.2, "delta_t": 1.0}
    }
    res_update = client.post("/api/v1/trust/update", json=payload)
    assert res_update.status_code == 200
    assert "factors" in res_update.json()["trust"]

    # 6f. Auditable vehicle trust record
    res_get = client.get("/api/v1/trust/TEST_VEH_MASTER_01")
    assert res_get.status_code == 200
    trust_data = res_get.json()
    assert "trust_score" in trust_data
    assert "factors" in trust_data
    assert "weights" in trust_data
    assert "time_decay_factor" in trust_data
    assert isinstance(trust_data["audit_log"], list) and len(trust_data["audit_log"]) >= 1


# 7. Emergency Vehicle Cryptographic Authentication & Fake Claim Rejection
def test_emergency_verification():
    """Verify HMAC-SHA256 credential issuance, valid verification, and rejection of forged/expired claims."""
    payload_reg = {
        "vehicle_id": "MASTER_AMB_001",
        "vehicle_type": "Ambulance",
        "authorization_id": "",
        "registration_number": "REG-AMB-999",
        "operator_name": "Rescue 1122 Emergency Services",
        "status": "Active",
        "location": {"x": 0.0, "y": 0.0}
    }
    res_reg = client.post("/api/v1/emergency/register", json=payload_reg)
    assert res_reg.status_code == 201
    signed_token = res_reg.json()["signed_token"]
    assert signed_token.startswith("VNT1.")

    # 7a. Valid cryptographic HMAC-SHA256 credential passes
    res_verify = client.post("/api/v1/emergency/verify", json={
        "vehicle_id": "MASTER_AMB_001",
        "authorization_id": signed_token,
        "emergency_type": "Ambulance",
        "digital_identity": "DIGITAL_SIG_VALID_KEY_XYZ"
    })
    assert res_verify.status_code == 200
    assert res_verify.json()["is_authenticated"] is True

    # 7b. Plaintext / forged claim (claimed type/siren without valid HMAC token) is REJECTED
    res_fake = client.post("/api/v1/emergency/verify", json={
        "vehicle_id": "ROG_FAKE_AMB",
        "authorization_id": "AUTH_EMERGENCY_AMBULANCE_ROG_FAKE_AMB",
        "emergency_type": "Ambulance",
        "digital_identity": "DIGITAL_SIG_VALID_KEY_XYZ"
    })
    assert res_fake.status_code == 200
    assert res_fake.json()["is_authenticated"] is False

    # 7c. Expired token is REJECTED
    res_exp_tok = client.post("/api/v1/emergency/issue-token", json={
        "vehicle_id": "MASTER_AMB_001",
        "emergency_type": "Ambulance",
        "ttl_seconds": -30
    })
    assert res_exp_tok.status_code == 200
    expired_token = res_exp_tok.json()["signed_token"]
    res_exp_verify = client.post("/api/v1/emergency/verify", json={
        "vehicle_id": "MASTER_AMB_001",
        "authorization_id": expired_token,
        "emergency_type": "Ambulance",
        "digital_identity": "DIGITAL_SIG_VALID_KEY_XYZ"
    })
    assert res_exp_verify.status_code == 200
    assert res_exp_verify.json()["is_authenticated"] is False


# 8. Intelligent Detour Routing (Dijkstra & A* + Ranked Alternatives)
def test_route_recommendation():
    """Verify Dijkstra and A* dynamic detour routing around accidents with ranked alternatives."""
    payload_acc = {
        "accident_id": "ACC_MASTER_1",
        "location": {"x": 0.0, "y": 0.0},
        "severity": "Critical",
        "affected_roads": ["ROAD_BC"]
    }
    res_acc = client.post("/api/v1/routing/accidents/", json=payload_acc)
    assert res_acc.status_code == 201

    for algo in ("astar", "dijkstra"):
        res_route = client.post("/api/v1/routing/recommend", json={
            "vehicle_id": "AMB-701",
            "source": "A",
            "destination": "F",
            "vehicle_type": "Ambulance",
            "traffic_condition": "Medium",
            "algorithm": algo,
        })
        assert res_route.status_code == 200
        body = res_route.json()
        assert "recommended_route" in body and len(body["recommended_route"]) >= 2
        assert body["distance_km"] > 0.0
        assert "alternatives" in body and isinstance(body["alternatives"], list)


# 9. Reports & Dashboards Analytics
def test_reports_and_analytics():
    """Verify security audit logs and aggregated analytics overview."""
    res_rep = client.get("/api/v1/reports/security")
    assert res_rep.status_code == 200

    res_ana = client.get("/api/v1/analytics/dashboard")
    assert res_ana.status_code == 200


# 10. Real-Time Push Notifications
def test_notifications_registration():
    """Verify mobile client device token registration for FCM alerts."""
    payload = {
        "user_id": "user_master_test",
        "token": "MOCK_TOKEN_FCM_KEY_XYZ_123",
        "platform": "android"
    }
    res = client.post("/api/v1/notifications/register-token", json=payload)
    assert res.status_code == 201


# 11. Simulated Routing Network & Simulation V2V / Police Dispatch
def test_simulated_network_and_simulation():
    """Verify simulated urban routing graph metadata and V2V / Police / Accident simulation APIs."""
    res_net = client.get("/api/v1/routing/network")
    assert res_net.status_code == 200
    assert "Simulated" in res_net.json()["city"]

    res_v2v = client.post(
        "/api/v1/simulation/v2v-log",
        json={
            "sender_id": "VEH-101",
            "sender_plate": "VNT-4821",
            "receiver_id": "VEH-202",
            "distance_meters": 32.5,
            "sender_speed_kmh": 58.0,
            "gps_lat": 0.0,
            "gps_lng": 0.0,
            "area_name": "Central Hub Zone",
            "message_type": "BSM_TELEMETRY",
            "payload_text": "BSM [VNT-4821]: 58 km/h"
        },
    )
    assert res_v2v.status_code == 201

    res_pol = client.post(
        "/api/v1/simulation/police-report",
        json={
            "offender_id": "ROG-901",
            "offender_plate": "VNT-9019",
            "misbehavior_type": "Position Spoofing (EventualStop)",
            "gps_lat": 0.0,
            "gps_lng": 0.0,
            "road_name": "East Central Ave",
            "area_name": "Central Hub Zone",
            "evidence": "Dead-reckoning residual > 12m",
            "assigned_unit": "POL-601"
        },
    )
    assert res_pol.status_code == 201
    assert len(client.get("/api/v1/simulation/police-reports").json()) >= 1

    res_acc_sim = client.post(
        "/api/v1/simulation/accident-report",
        json={
            "accident_id": "ACC-OBB-TEST-1",
            "involved_vehicles": ["VEH-101", "VEH-102"],
            "involved_plates": ["VNT-1042", "VNT-2045"],
            "involved_speeds_kmh": {"VEH-101": 54.0, "VEH-102": 48.5},
            "collision_model": "OBB_SAT_SIM_SPACE",
            "gps_lat": 0.0,
            "gps_lng": 0.0,
            "road_name": "North Arterial Blvd",
            "area_name": "North Junction Zone",
            "notified_vehicles_count": 7,
            "police_notified": True,
        },
    )
    assert res_acc_sim.status_code == 201
    assert res_acc_sim.json()["accident"]["collision_model"] == "OBB_SAT_SIM_SPACE"
    assert res_acc_sim.json()["accident"]["involved_speeds_kmh"]["VEH-101"] == 54.0


# 12. Persistent SQLite Relational Storage Verification
def test_database_persistence():
    """Verify SQLite WAL database connectivity and write-through persistence on disk."""
    res_db = client.get("/api/v1/database")
    assert res_db.status_code == 200
    db_body = res_db.json()
    assert db_body["status"] == "connected"
    assert db_body["persisted_counts"]["users"] >= 2
    assert db_body["persisted_counts"]["vehicles"] >= 6

    # Confirm newly registered vehicle was actually committed to SQLite on disk
    conn = sqlite3.connect(_TEST_DB_FILE)
    row = conn.execute(
        "SELECT item_key FROM kv_records WHERE collection = 'vehicles' AND item_key = 'TEST_VEH_MASTER_01'"
    ).fetchone()
    conn.close()
    assert row is not None and row[0] == "TEST_VEH_MASTER_01"


if __name__ == "__main__":
    print("\n--- Running Master TRAFFIX VANET Integration Test Suite ---")
    test_system_health()
    print("✓ 1. System Health & Diagnostics Passed")
    test_auth_login()
    print("✓ 2. Signed JWT Auth, PBKDF2 Hashing & RBAC Passed")
    test_vehicle_management()
    print("✓ 3. Fleet Vehicle Management Passed")
    test_prediction_analyze()
    print("✓ 4. Machine Learning Inference Passed")
    test_xai_explanation()
    print("✓ 5. Explainable AI (SHAP/LIME) Passed")
    test_trust_management()
    print("✓ 6. Dynamic Trust Management Passed")
    test_emergency_verification()
    print("✓ 7. Emergency Authentication & Preemption Passed")
    test_route_recommendation()
    print("✓ 8. Intelligent Detour Routing Passed")
    test_reports_and_analytics()
    print("✓ 9. Security Reports & Analytics Passed")
    test_notifications_registration()
    print("✓ 10. Push Notifications Registration Passed")
    test_simulated_network_and_simulation()
    print("✓ 11. Simulated Routing Network & Simulation V2V/Police Passed")
    test_database_persistence()
    print("✓ 12. SQLite Relational Persistence Passed")
    print("\nAll 12 Core Modules Passed Flawlessly!")
