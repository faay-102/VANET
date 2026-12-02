# SMART VANET — Misbehavior Detection, Dynamic Trust & Autonomous Traffic Safety Platform

### *Explainable AI (TreeSHAP & LIME) · 50m Geodesic V2V · Smart Traffic & Accident Detection · Cryptographic Emergency Preemption*

[![Python](https://img.shields.io/badge/Python-3.12-3776AB?style=flat&logo=python&logoColor=white)](https://www.python.org/)
[![FastAPI](https://img.shields.io/badge/FastAPI-0.109+-009688?style=flat&logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com/)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat&logo=flutter&logoColor=white)](https://flutter.dev/)
[![XGBoost](https://img.shields.io/badge/XGBoost-2.0+-EB5424?style=flat&logoColor=white)](https://xgboost.readthedocs.io/)
[![SHAP](https://img.shields.io/badge/SHAP-TreeExplainer-FF6F00?style=flat&logoColor=white)](https://shap.readthedocs.io/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

An end-to-end vehicular cybersecurity, dynamic trust management, and **Smart Traffic Management & Accident Detection** platform for **Vehicular Ad Hoc Networks (VANETs)**. The Flutter simulation features an unobstructed **Clear Road View** paired with a structured 3-tab right-side command dashboard (`LIVE STATUS | VEHICLES | LOGS`), demonstrating the complete 10-stage automated red-light violation, OBB-SAT accident detection, Police Thana & Rescue 1122 emergency dispatch, Green Wave signal preemption, road blockage notifications, bypass rerouting, and speed-reduction safety lifecycle—alongside the 4-Road Smart Circle V2V security arena.

---

## Key Capabilities

- **10-Stage Smart Traffic Management & Accident Detection System (`Smart Traffic Intersection`):**
  - **Synchronized Signal Control:** Single source of truth for **North → South (GREEN)** and **East → West (RED)** signals with zebra crossings, white stop lines, directional lane arrows, `NORTH / SOUTH / EAST / WEST` markers, and automatic **Green Wave** preemption / safe-clear hold for emergency units.
  - **Red-Light Violation & OBB-SAT Collision Detection:** Detects red-light signal violators (`VIO-901`) via ANPR, triggers a single deterministic metric-footprint OBB-SAT impact with collision flash, red detection boundary, and exact timestamp, and freezes both involved vehicles (`VIO-901` & `VEH-101`).
  - **Diagonally Opposite Emergency Stations & Dual-Bay Escort:** **Police Thana (NW corner)** dispatches `POL-601` to intercept and escort the violator (`VIO-901`) into side-by-side station bays (filing an FIR), while **Rescue 1122 (SE corner)** dispatches `AMB-701` to assist and escort the affected vehicle (`VEH-101`) into dual rescue bays—with live LED message boards inside all 4 corner buildings and zero vehicle overlap during turns or parking.
  - **Road Blockage Alerts, Bypass Rerouting & Speed Reduction:** Broadcasts a ~5-minute road blockage alert (`"Traffic Incident Occurred · Slow Down"`) to approaching vehicles on all 4 roads, diverts reroutable traffic onto the dashed-yellow outer bypass ring (`VEH-201`, `VEH-202`), and immediately releases speed restrictions once the intersection clears.
  - **Clear Road View + 3-Tab Side Dashboard:** Keeps the road canvas 100% uncluttered while displaying live signal sync, 10-stage progress, 5-minute countdown timer, Police/Rescue 1122 status, vehicle notifications, live vehicle tracker, and V2V/V2I packet logs in `IncidentNotificationPopup` (`LIVE STATUS | VEHICLES | LOGS`).
- **4-Road Smart Circle Digital Twin (Day & Night Perception Modes):**
  - Clean 4-road multi-lane arena (`220m × 160m`) around a central smart circle (plus the 4-road Smart Traffic Intersection preset) with dual `RepaintBoundary` rendering layers, curved corner fillets, gantry traffic signals, autonomous perception sensor fans, 3D color-coded safety bounding boxes, and concentric cyan V2V signal ripples.
  - All 7 vehicle categories: **Host EV (`VEH-101`)**, **Civilian (`VEH-102`)**, **Suspicious (`VEH-103`)**, **Autonomous (`AUTO-204`)**, **Verified Ambulance (`AMB-701`)**, **Police Patrol (`POL-601`)**, and **Rogue Suspect (`ROG-901`)**.
- **50m Geodesic Haversine V2V vs. Multi-Hop V2I Security Mesh:**
  - Ordinary Basic Safety Messages (BSMs: ID, plate, GPS, speed, compass heading, timestamp) are delivered strictly within **50m geodesic Haversine distance**, separately tracking `ACCEPTED`, `REJECTED`, `DROPPED`, `INVALID`, and `EXPIRED` packets.
  - Controlled multi-hop `V2I_MULTIHOP` alerts propagate verified security incidents, roaming-area updates, and accident reports without blindly trusting unverified allegations.
- **21-Feature VeReMi XGBoost Misbehavior Detection + OOD Guard:**
  - Uses trained `backend/models/best_model.joblib` + `backend/models/scaler.pkl` in exact training feature order (`pos_x1..pos_residual`).
  - Rejects missing, non-finite, or invalid (`delta_t <= 0`) telemetry with HTTP `422`, flags Out-of-Distribution (OOD) inputs when standardized $|z| > 6.0$, and classifies vehicles into **Normal**, **Suspicious**, or **Malicious**.
  - Evaluation metrics are served dynamically from `backend/models/evaluation_metrics.json` via `/api/v1/prediction/model-info` (no fabricated hard-coded UI accuracy numbers).
- **Explainable AI (TreeSHAP & LIME):**
  - Computes exact TreeSHAP feature contributions and local perturbation LIME sensitivity weights alongside human-readable explanations, vehicle plates, prediction history, and an interpretability disclaimer clarifying that XAI explains model behavior rather than proof of malicious intent.
- **Configurable Dynamic Trust Management (0–100):**
  - Composite trust formula (runtime configurable via `PUT /api/v1/trust/config`):
    $$T = 0.40\,D + 0.30\,H + 0.20\,C + 0.10\,X$$
  - Includes exponential time decay ($w(t) = 0.5^{\Delta t / t_{1/2}}$), legitimate behavior rewards, single-prediction uncertainty penalty caps, and an auditable trust history.
- **Physics-Constrained Autonomous Collision Avoidance (`AutonomousSafetyController`):**
  - Evaluates relative distance, closing speed, heading, TTC, kinematic stopping distance ($d = v t_r + v^2 / 2a$), road geometry, traffic signals, suspicious vehicle proximity, and verified emergency yields (`MAINTAIN`, `SAFE ACCELERATE`, `DECELERATE`, `BRAKE`, `STOP`)—never blindly accelerating when forward clearance is unsafe.
- **Simulation-Space Collision Detection (`SimCollisionMath.obbIntersects`):**
  - Uses 2D Separating Axis Theorem (SAT) on rotated metric footprints (`4.6m × 2.0m`), independent of visual icon scale. Auto-stops colliding vehicles and reports accident ID, plates, pre-impact speeds, location, and timestamp to nearby vehicles, Admin, and Police Command.
- **Cryptographic Emergency Preemption & Police Command (`POL-601`):**
  - Emergency vehicles require HMAC-SHA256 signed expiring tokens (`VNT1.<payload>.<hmac_sha256>`) verified with constant-time `hmac.compare_digest`. Fake emergency siren claims are rejected and reported.
  - Dedicated Police Command Dashboard (`/police-command`) + road-network routing for `POL-601` interception and `AMB-701` Trauma Hospital corridors, plus backend A\* / Dijkstra detour routing.

---

## System Architecture

```text
┌───────────────────────────────────────────────────────────────────────────┐
│                      FLUTTER CROSS-PLATFORM FRONTEND                      │
│  ┌──────────────────────────────┐  ┌───────────────────────────────────┐  │
│  │ Admin Command Center         │  │ Driver / In-Vehicle OBU Cockpit   │  │
│  │ - Command Center Hub         │  │ - Per-Vehicle Telemetry & Plate   │  │
│  │ - 4-Road Circle Live Map     │  │ - 300m Radar + 50m V2V Feed       │  │
│  │ - Police Command (POL-601)   │  │ - Autonomous Safety Decisions     │  │
│  │ - AI Model Lab & XAI Center  │  │ - Safe Route & XAI Inspector      │  │
│  │ - Dynamic Trust Management   │  │ - Verified Emergency Approach     │  │
│  └──────────────┬───────────────┘  └──────────────────┬────────────────┘  │
│                 └──────────────┬──────────────────────┘                   │
│             Riverpod State + AutonomousSafetyController + OBB-SAT         │
└────────────────────────────────┼──────────────────────────────────────────┘
                                 │ REST (/api/v1/*) + WebSocket (/ws/live)
┌────────────────────────────────▼──────────────────────────────────────────┐
│                         PYTHON FASTAPI BACKEND                            │
│  - ML Misbehavior Detection (/prediction/analyze, /model-info, /history)  │
│  - Explainable AI (/xai/explanation/{id}, /xai/history) — TreeSHAP & LIME │
│  - Configurable Trust Engine (/trust/config, /ranking, /{id}, /update)    │
│  - Cryptographic Emergency Auth (/emergency/register, /issue-token,/verify│
│  - Detour Routing (/routing/network, /recommend, /accidents) — A*/Dijkstra│
│  - V2V / Attack / Police / Accident Telemetry (/simulation/*)             │
└───────────────────────────────────────────────────────────────────────────┘
```

---

## Technology Stack

| Domain | Technologies |
| :--- | :--- |
| **Backend & Core Engine** | Python 3.12, FastAPI, Pydantic v2, Uvicorn, WebSockets |
| **Machine Learning & XAI** | XGBoost, Scikit-Learn (`StandardScaler`), TreeSHAP, Local LIME, Joblib, NumPy |
| **Graph & Routing** | NetworkX (A\* & Dijkstra with ranked detour alternatives) |
| **Frontend & Simulation** | Flutter 3, Dart, Riverpod, GoRouter, CustomPainter (Dual `RepaintBoundary`), FL Chart |
| **Testing & Verification** | Pytest, HTTPX, Flutter Analyzer, Flutter Unit Tests (`vanet_simulation_test.dart`) |

---

## REST & WebSocket API Reference

All REST endpoints are served under `/api/v1` (interactive docs at `http://127.0.0.1:8000/docs`):

| Category | Method | Endpoint | Description |
| :--- | :---: | :--- | :--- |
| **Diagnostics** | `GET` | `/api/v1/health` | Service health and runtime status |
| **Diagnostics** | `GET` | `/api/v1/analytics/overview` | Live fleet, alert, and incident metrics |
| **Fleet** | `GET` / `POST` | `/api/v1/vehicles/` | List connected fleet or register a vehicle |
| **ML Inference** | `POST` | `/api/v1/prediction/analyze` | 21-feature VeReMi XGBoost + OOD classification |
| **ML Metadata** | `GET` | `/api/v1/prediction/model-info` | Model inspection & verified evaluation metrics |
| **ML History** | `GET` | `/api/v1/prediction/history` | Prediction audit history |
| **Explainable AI** | `GET` | `/api/v1/xai/explanation/{id}` | TreeSHAP + LIME feature attributions & rationale |
| **XAI History** | `GET` | `/api/v1/xai/history` | Historical XAI explanation logs |
| **Trust Engine** | `GET` / `PUT` | `/api/v1/trust/config` | View or update trust weights, decay, and thresholds |
| **Trust Engine** | `GET` / `POST` | `/api/v1/trust/{id}` · `/update` | Vehicle trust score, 4-factor breakdown, and audit trail |
| **Emergency Auth** | `POST` | `/api/v1/emergency/register` · `/issue-token` · `/verify` | HMAC-SHA256 emergency credential registration & verification |
| **Routing** | `GET` / `POST` | `/api/v1/routing/recommend` · `/accidents/` | A\* / Dijkstra route recommendations & road blockages |
| **Live Telemetry** | `WS` | `/ws/live` | Real-time simulation events broadcast |

---

## Quick Start & Testing

### Prerequisites
- **Python 3.10+** (`pip install -r backend/requirements.txt`)
- **Flutter 3.x SDK**

### 1. Start the FastAPI Backend
```bash
cd backend
pip install -r requirements.txt
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

### 2. Run Backend & Frontend Checks
```bash
# Backend model verification & pytest integration suite
cd backend
python scripts/verify_ml_model.py
pytest tests/test_api.py -v

# Frontend static analysis & simulation unit tests
cd ../frontend
flutter pub get
flutter analyze
flutter test test/vanet_simulation_test.dart
```

### 3. Launch the Flutter App
```bash
cd frontend

# Windows Desktop or Chrome Web
flutter run -d windows
flutter run -d chrome

# Physical Android Device over USB (forwards phone's 127.0.0.1:8000 -> PC's FastAPI)
adb reverse tcp:8000 tcp:8000
flutter run

# Physical Android Device over Wi-Fi (or Android Emulator using 10.0.2.2)
flutter run --dart-define=API_BASE_URL=http://<YOUR_PC_LAN_IP>:8000/api/v1
```

---

## Guided One-Click Demo Scenarios

Accessible directly from the **Smart Traffic Demo** button and **Demo Scenarios** menu on the live simulation map:
1. **Smart Traffic & Accident (N→S Green / E→W Red + Police Thana & Rescue 1122):** Full 10-stage automated flow—red-light violation (`VIO-901`), ANPR + OBB-SAT collision with `VEH-101`, NW Police Thana (`POL-601`) & SE Rescue 1122 (`AMB-701`) dispatch with Green Wave preemption, 5-minute road blockage alert to all 4 approaches, outer bypass rerouting, overlap-free dual-bay parking, and automatic speed recovery.
2. **Calm Smart Traffic Corridor:** All vehicle categories smoothly navigating signals and intersections exchanging 50m Haversine V2V BSMs.
3. **Rear-Risk Autonomous Speed-Up (`↑`):** Reckless speeder closes from behind; `VEH-101` validates forward clearance and safely accelerates to avoid impact.
4. **Fake-Msg Roamer + Police Dispatch:** `ROG-901` broadcasts spoofed GPS/speed; RSU V2I mesh alerts all vehicles with offender plate & roaming zone while `POL-601` intercepts along the road network.
5. **Reckless Collision → OBB-SAT Auto-Stop:** Disables autonomous speed avoidance to demonstrate true metric footprint collision detection, automatic vehicle stop, and accident/police reporting.
6. **Verified Ambulance Green Corridor:** HMAC-SHA256 verified `AMB-701` activates priority routing to Trauma Hospital while nearby autonomous vehicles safely yield.
7. **Fake Emergency Claim Rejection:** Rogue vehicle sends an unverified emergency siren claim; cryptographic gate rejects it and flags the offender.

---

## Feature Verification Summary

| Area | Implementation | Key Files |
| :--- | :--- | :--- |
| **Smart Traffic & Accident 10-Stage Simulation** | Implemented | `simulation_models.dart`, `simulation_provider.dart`, `city_map_painter.dart` |
| **Clear Road View & 3-Tab Command Dashboard** | Implemented | `driver_map_screen.dart`, `incident_notification_popup.dart`, `simulation_panels.dart` |
| **50m Haversine V2V & V2I Multi-Hop Alerts** | Implemented | `simulation_provider.dart`, `simulation_panels.dart` |
| **XGBoost 21-Feature ML + OOD + Model Verification** | Implemented | `backend/app/routes/predictions.py`, `backend/scripts/verify_ml_model.py` |
| **TreeSHAP & LIME Explainable AI** | Implemented | `backend/app/routes/explanations.py`, `explanation_generator.py` |
| **Dynamic Trust (40/30/20/10, Decay, Audit Log)** | Implemented | `backend/app/trust/`, `backend/app/routes/trust.py` |
| **Autonomous Safety Controller & OBB-SAT Collisions** | Implemented | `autonomous_safety_controller.dart`, `simulation_models.dart` |
| **Police Command Dashboard & Cryptographic Emergency** | Implemented | `police_command_screen.dart`, `vehicle_authentication.py`, `emergency.py` |
| **Responsive Mobile & Desktop UI + Configurable API** | Implemented | `api_endpoints.dart`, `vanet_api_service.dart`, `admin/*` screens |
| **Unit & API Test Suites** | Implemented | `backend/tests/test_api.py`, `frontend/test/vanet_simulation_test.dart` |

---

## Machine Learning Pipeline & Dataset

- **Dataset:** VeReMi (Vehicular Reference Misbehavior Dataset) 21 kinematic BSM features.
- **Training Notebook:** `colab/VANET_Misbehavior_Detection_Colab.ipynb`.
- **Model Artifacts:** `backend/models/best_model.joblib` (XGBoost) and `backend/models/scaler.pkl` (`StandardScaler`).
- **Verification Script:** Run `python backend/scripts/verify_ml_model.py` to inspect feature ordering, scaling parity, and live inference sanity.

---

## License

This project is licensed under the MIT License — see [LICENSE](LICENSE) for details.
