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

# Ensure backend root directory is in sys.path
backend_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if backend_dir not in sys.path:
    sys.path.insert(0, backend_dir)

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


# 2. Authentication
def test_auth_login():
    """Verify administrator authentication and JWT token generation."""
    payload = {
        "username": "admin",
        "password": "securepassword123"
    }
    res = client.post("/api/v1/auth/login", json=payload)
    assert res.status_code == 200
    assert "access_token" in res.json()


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
    """Verify ML inference using trained XGBoost classifier."""
    payload = {
        "vehicle_id": "TEST_VEH_MASTER_01",
        "features": {
            "pos_x1": 2328.19, "pos_y1": 5564.23, "spd_x1": 8.17, "spd_y1": -2.05,
            "pos_x2": 2328.19, "pos_y2": 5564.23, "spd_x2": 10.08, "spd_y2": -2.46,
            "speed_mag1": 8.42, "speed_mag2": 10.38, "delta_t": 1.0,
            "delta_pos_x": 0.0, "delta_pos_y": 0.0, "delta_pos_magnitude": 0.0,
            "delta_spd_x": 1.91, "delta_spd_y": -0.40, "delta_spd_magnitude": 1.95,
            "acceleration_magnitude": 1.95, "heading_angle1": -0.24, "heading_angle2": -0.23,
            "pos_residual": 8.42
        }
    }
    res = client.post("/api/v1/prediction/analyze", json=payload)
    assert res.status_code == 200
    assert "prediction" in res.json()
    assert "confidence" in res.json()


# 5. Explainable AI (SHAP / LIME)
def test_xai_explanation():
    """Verify retrieval of SHAP feature attribution and explanations."""
    prediction_id = "mock_pred_123"
    res = client.get(f"/api/v1/xai/explanation/{prediction_id}")
    assert res.status_code == 200
    assert "shap_features" in res.json()
    assert "human_explanation" in res.json()


# 6. Dynamic Trust Management & Scoring
def test_trust_management():
    """Verify dynamic trust score computation and penalties."""
    payload = {
        "vehicle_id": "TEST_VEH_MASTER_01",
        "prediction": 1,
        "attack_type": "speed_anomaly",
        "xai_lime_values": {"speed_anomaly_score": 0.45},
        "message_features": {"speed_anomaly_score": 4.5}
    }
    res_update = client.post("/api/v1/trust/update", json=payload)
    assert res_update.status_code == 200

    res_get = client.get("/api/v1/trust/TEST_VEH_MASTER_01")
    assert res_get.status_code == 200
    assert "trust_score" in res_get.json()


# 7. Emergency Vehicle Priority & Fake Claim Verification
def test_emergency_verification():
    """Verify authentic emergency registration and authorization check."""
    payload_reg = {
        "vehicle_id": "MASTER_AMB_001",
        "vehicle_type": "Ambulance",
        "authorization_id": "AUTH_EMERGENCY_AMBULANCE_MASTER_AMB_001",
        "registration_number": "REG-AMB-999",
        "operator_name": "Emergency Services",
        "status": "Active",
        "location": {"x": 0.0, "y": 0.0}
    }
    res_reg = client.post("/api/v1/emergency/register", json=payload_reg)
    assert res_reg.status_code == 201

    payload_verify = {
        "vehicle_id": "MASTER_AMB_001",
        "authorization_id": "AUTH_EMERGENCY_AMBULANCE_MASTER_AMB_001",
        "emergency_type": "Ambulance",
        "digital_identity": "DIGITAL_SIG_VALID_KEY_XYZ"
    }
    res_verify = client.post("/api/v1/emergency/verify", json=payload_verify)
    assert res_verify.status_code == 200
    assert res_verify.json()["is_authenticated"] is True


# 8. Intelligent Detour Routing (Dijkstra)
def test_route_recommendation():
    """Verify dynamic detour route computation around accident blockages."""
    payload_acc = {
        "accident_id": "ACC_MASTER_1",
        "location": {"x": 500.0, "y": 500.0},
        "severity": "Critical",
        "affected_roads": ["ROAD_BC"]
    }
    res_acc = client.post("/api/v1/routing/accidents/", json=payload_acc)
    assert res_acc.status_code == 201

    payload_route = {
        "vehicle_id": "MASTER_AMB_001",
        "source": "A",
        "destination": "F",
        "vehicle_type": "Ambulance",
        "traffic_condition": "Medium"
    }
    res_route = client.post("/api/v1/routing/recommend", json=payload_route)
    assert res_route.status_code == 200
    assert "recommended_route" in res_route.json()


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


if __name__ == "__main__":
    print("\n--- Running Master VANET Integration Test Suite ---")
    test_system_health()
    print("✓ 1. System Health & Diagnostics Passed")
    test_auth_login()
    print("✓ 2. Admin Authentication Passed")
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
    print("\nAll 10 Core Modules Passed Flawlessly (0 Failures, 0 Redundancy)!")
