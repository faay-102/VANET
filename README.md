# TRAFFIX: An AI-Enabled VANET-Based Smart Traffic Management, Automatic Accident Detection and Emergency Response System

### *Explainable AI (TreeSHAP & LIME) · 50m Geodesic V2V · 10-Stage Smart Traffic & Accident Simulation · Cryptographic Emergency Preemption*

[![Python](https://img.shields.io/badge/Python-3.12-3776AB?style=flat&logo=python&logoColor=white)](https://www.python.org/)
[![FastAPI](https://img.shields.io/badge/FastAPI-0.109+-009688?style=flat&logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com/)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat&logo=flutter&logoColor=white)](https://flutter.dev/)
[![XGBoost](https://img.shields.io/badge/XGBoost-2.0+-EB5424?style=flat&logoColor=white)](https://xgboost.readthedocs.io/)
[![SHAP](https://img.shields.io/badge/SHAP-TreeExplainer-FF6F00?style=flat&logoColor=white)](https://shap.readthedocs.io/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

---

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [System Architecture](#2-system-architecture)
3. [Core System Modules](#3-core-system-modules)
4. [Smart Traffic & Accident Detection Simulation](#4-smart-traffic--accident-detection-simulation)
5. [Additional Guided Security Demo Scenarios](#5-additional-guided-security-demo-scenarios)
6. [Technology Stack](#6-technology-stack)
7. [REST & WebSocket API Reference](#7-rest--websocket-api-reference)
8. [Quick Start & Testing](#8-quick-start--testing)
9. [Project Structure](#9-project-structure)
10. [License](#10-license)

---

## 1. Project Overview

**TRAFFIX** is an end-to-end **AI-Enabled Vehicular Ad Hoc Network (VANET)** cybersecurity, dynamic trust management, smart traffic control, and automatic emergency response platform. It integrates a **Python FastAPI + XGBoost/XAI backend** with a **cross-platform Flutter 3 frontend** (Windows, Web, Android) to solve two tightly linked smart-city challenges:

1. **Vehicular Cybersecurity & Trust:** Detecting spoofed or malicious Basic Safety Messages (BSMs) using a 21-feature VeReMi XGBoost classifier, explaining every prediction transparently with **TreeSHAP & LIME**, enforcing a configurable **Dynamic Trust Score (0–100)**, and authenticating emergency vehicles cryptographically with **HMAC-SHA256**.
2. **Automated Smart Traffic & Accident Response:** Running a real-time, top-down **10-stage Smart Traffic Management & Accident Detection simulation** featuring synchronized traffic signals, ANPR red-light violation detection, OBB-SAT collision detection, automated Police Thana & Rescue 1122 dispatch, Green Wave preemption, V2V/V2I road-blockage broadcasting, outer-bypass rerouting, and safe speed reduction.

---

## 2. System Architecture

```text
┌────────────────────────────────────────────────────────────────────────────┐
│                      FLUTTER CROSS-PLATFORM FRONTEND                       │
│  ┌────────────────────────────────┐  ┌──────────────────────────────────┐  │
│  │ Admin Smart-City Command Hub   │  │ Driver / In-Vehicle OBU Cockpit  │  │
│  │ • Command Center Dashboard     │  │ • Per-Vehicle Telemetry & Plate  │  │
│  │ • Clear-Road Simulation Arena  │  │ • 300m Radar + 50m V2V Inbox     │  │
│  │ • Fixed 3-Tab Right Dashboard  │  │ • Autonomous Safety Decisions    │  │
│  │ • Police Command (POL-601)     │  │ • Safe Route & XAI Inspector     │  │
│  │ • AI Model Lab & XAI Center    │  │ • Verified Emergency Approach    │  │
│  │ • Dynamic Trust Configurator   │  │ • Road Blockage & Bypass Alerts  │  │
│  └──────────────┬─────────────────┘  └────────────────┬─────────────────┘  │
│                 └──────────────────┬──────────────────┘                    │
│        Riverpod State · AutonomousSafetyController · OBB-SAT Engine        │
└────────────────────────────────────┼───────────────────────────────────────┘
                                     │ REST (/api/v1/*) + WebSocket (/ws/live)
┌────────────────────────────────────▼───────────────────────────────────────┐
│                          PYTHON FASTAPI BACKEND                            │
│  • ML Misbehavior Detection (/prediction/analyze, /model-info, /history)   │
│  • Explainable AI (/xai/explanation/{id}, /xai/history) — TreeSHAP & LIME  │
│  • Dynamic Trust Engine (/trust/config, /ranking, /{id}, /update)          │
│  • Cryptographic Emergency Auth (/emergency/register, /issue-token,/verify)│
│  • Detour Routing (/routing/network, /recommend, /accidents) — A*/Dijkstra │
│  • V2V / Attack / Police / Accident Telemetry (/simulation/*)              │
└────────────────────────────────────────────────────────────────────────────┘
```

---

## 3. Core System Modules

The platform is architected into **7 independent, modular subsystems** separating ML inference, explainability, trust computation, cryptographic authentication, graph routing, vehicle physics, and user interfaces.

### Module 1 — ML Misbehavior Detection Engine (XGBoost + OOD Guard)
- **Purpose:** Classifies vehicle kinematic BSM telemetry into **Normal**, **Suspicious**, or **Malicious** tiers in real time.
- **Model & Dataset:** Trained on the **VeReMi (Vehicular Reference Misbehavior)** 21-feature kinematic dataset (`pos_x1..pos_residual`) using `backend/models/best_model.joblib` (XGBoost) and `backend/models/scaler.pkl` (`StandardScaler`) in exact training feature order.
- **Safety Validation:** Rejects missing, NaN/infinite, or invalid (`delta_t <= 0`) telemetry with HTTP `422` and flags **Out-of-Distribution (OOD)** samples when standardized $|z| > 6.0$.
- **Authentic Metrics:** Serves verified evaluation metrics dynamically from `backend/models/evaluation_metrics.json` via `/api/v1/prediction/model-info` without fabricated UI numbers.
- **Key Files:** `backend/app/routes/predictions.py`, `backend/scripts/verify_ml_model.py`, `frontend/lib/features/admin/vehicles/presentation/ai_model_lab_screen.dart`.

### Module 2 — Explainable AI (XAI) Engine (TreeSHAP & Local LIME)
- **Purpose:** Provides human-interpretable justifications for every misbehavior classification so operators and researchers can audit *why* a vehicle was flagged.
- **Dual Explainability:** Computes exact **TreeSHAP** signed feature attributions alongside **Local Perturbation LIME** sensitivity weights, paired with plain-language diagnostic narratives, vehicle license plates, and persistent explanation history.
- **Scientific Disclaimer:** Explicitly clarifies that XAI attributions explain *model decision behavior* rather than absolute legal proof of malicious intent.
- **Key Files:** `backend/app/routes/explanations.py`, `backend/app/explainability/explanation_generator.py`, `frontend/lib/features/admin/vehicles/presentation/ai_explanation_screen.dart`.

### Module 3 — Configurable Dynamic Trust Management Engine (0–100)
- **Purpose:** Continuously scores every vehicle's network reliability and isolates rogue nodes from propagating false alerts.
- **Composite Formula (runtime configurable via `PUT /api/v1/trust/config`):**
  $$T = 0.40\,D + 0.30\,H + 0.20\,C + 0.10\,X$$
  where $D$ = Direct Observation, $H$ = Historical Behavior, $C$ = Communication Consistency, and $X$ = XAI Confidence.
- **Temporal Dynamics:** Incorporates exponential time decay ($w(t) = 0.5^{\Delta t / t_{1/2}}$), legitimate compliance rewards, uncertainty penalty caps, and an auditable trust history log.
- **Key Files:** `backend/app/trust/`, `backend/app/routes/trust.py`, `frontend/lib/features/admin/trust/presentation/trust_management_screen.dart`.

### Module 4 — Cryptographic Emergency Authentication & Police Command
- **Purpose:** Prevents fake siren / rogue priority spoofing while enabling verified Police and Rescue 1122 emergency preemption.
- **Token Protocol:** Authorized emergency units receive expiring **HMAC-SHA256** tokens (`VNT1.<payload>.<hmac_sha256>`) verified with constant-time `hmac.compare_digest`. Unverified siren claims are rejected and logged as security incidents.
- **Police Command Dashboard:** Dedicated `/police-command` interface tracking `POL-601`, suspicious watchlists, roaming-area histories, verified vs. rejected alerts, and OBB-SAT accident reports.
- **Key Files:** `backend/app/routes/emergency.py`, `backend/app/security/vehicle_authentication.py`, `frontend/lib/features/admin/police/presentation/police_command_screen.dart`.

### Module 5 — Emergency Corridor & Detour Routing Solver (A\* & Dijkstra)
- **Purpose:** Computes optimal emergency paths and safe alternative detours around blocked or congested road segments.
- **Graph Engine:** Built with **NetworkX**, supporting both **A\* Heuristic** and **Dijkstra** pathfinding with ranked alternative corridors, distance/ETA estimates, and congestion weights.
- **Key Files:** `backend/app/routes/routing.py`, `frontend/lib/features/admin/emergency/presentation/route_recommendation_screen.dart`.

### Module 6 — Autonomous Collision Avoidance & OBB-SAT Physics Engine
- **Purpose:** Ensures realistic, overlap-free lane driving, proactive braking/evasion, and physically accurate crash detection.
- **Safety Controller (`AutonomousSafetyController`):** Evaluates headway distance, closing speed, Time-to-Collision (TTC), kinematic stopping distance ($d = v t_r + v^2 / 2a$), signal phases, and emergency yields (`MAINTAIN`, `SAFE ACCELERATE`, `DECELERATE`, `BRAKE`, `STOP`)—never blindly accelerating into an occupied lane.
- **OBB-SAT Collision Detection (`SimCollisionMath.obbIntersects`):** Uses the 2D Separating Axis Theorem on rotated metric vehicle footprints (`4.6m × 2.0m`), independent of screen icon scale.
- **Key Files:** `frontend/lib/features/simulation/services/autonomous_safety_controller.dart`, `frontend/lib/features/simulation/models/simulation_models.dart`.

### Module 7 — Cross-Platform Admin & Driver UI
- **Admin Command Center:** Network risk overview, fleet monitor, emergency registry, dynamic trust leaderboard, AI Model Lab, XAI Center, security audit CSV exports, and live simulation control.
- **Driver OBU Cockpit:** Per-vehicle telemetry, 50m V2V inbox, road-blockage warnings, and safety decision indicators.
- **Responsive Design:** Overflow-safe layouts across Desktop, Web, and narrow Android phones (360dp+), with compile-time configurable backend URLs (`--dart-define=API_BASE_URL=...`).
- **Key Files:** `frontend/lib/features/admin/`, `frontend/lib/features/driver/`, `frontend/lib/core/constants/api_endpoints.dart`, `frontend/lib/services/vanet_api_service.dart`.

---

## 4. Smart Traffic & Accident Detection Simulation

The flagship simulation runs automatically from start to finish inside the **Smart Traffic & Accident Intersection** arena (`240m × 170m`), showcasing synchronized traffic control, V2V/V2I communication, automated accident response, and full traffic restoration.

### 4.1 Arena Layout & Four Corner Infrastructure Buildings

- **Central 4-Road Signalized Intersection:** North–South and East–West dual-lane roads with white stop lines, zebra crossings, directional lane arrows, `NORTH / SOUTH / EAST / WEST` markers, and overhead gantry traffic signals.
- **Outer Alternative Bypass Ring:** Dedicated dashed-yellow perimeter bypass road connecting North, East, South, and West so diverted vehicles travel smoothly clockwise without touching the blocked central intersection.
- **Four Corner Buildings (positioned outside all asphalt lanes with live roof LED screens):**
  1. **Top-Left (NW) — Police Thana:** Houses `POL-601` with dual side-by-side parking bays (`Bay 1` & `Bay 2`) and live LED status (`REPORT RECEIVED` → `LEA-9019 – POLICE CUSTODY` → `FIR FILED – IN CUSTODY`).
  2. **Top-Right (NE) — Traffic Control Center:** Hosts AI Cameras, ANPR Plate Reader, centralized signal controller, RSU hub, and Green Wave preemption display.
  3. **Bottom-Left (SW) — Road Advisory Center:** Broadcasts the live 5-minute road-blockage countdown (`ROAD BLOCKED · 05:00`) and outer-bypass / speed-reduction advisories via V2V/V2I.
  4. **Bottom-Right (SE) — Rescue 1122 Hospital:** Diagonally opposite Police Thana; houses `AMB-701` with dual rescue bays (`Bay 1` & `Bay 2`) and live LED status (`SOS ALERT RECEIVED` → `ASSISTING VEH-101` → `RESCUE COMPLETE`).

### 4.2 Simulation Vehicle Fleet

| Vehicle ID | Registration Plate | Classification | Simulation Role |
| :--- | :--- | :--- | :--- |
| `VEH-101` | `SLW-4821` | Normal (Autonomous) | Lawful North → South vehicle passing on GREEN |
| `VEH-102` | `SLW-3318` | Normal | Lawful East ↔ West sedan waiting behind RED stop line |
| `VIO-901` | `LEA-9019` | Violator | Crosses East → West RED signal at `64 km/h`, triggers collision |
| `VEH-201` | `SLW-7124` | Normal (Autonomous) | Receives blockage alert; diverts clockwise onto outer bypass |
| `VEH-202` | `SLW-6450` | Normal (Autonomous) | Receives blockage alert; diverts clockwise onto outer bypass |
| `VEH-203` | `SLW-5509` | Normal | South approach; receives `SLOW DOWN` alert, brakes smoothly |
| `VEH-204` | `SLW-2891` | Normal | East approach; receives `SLOW DOWN` alert, brakes smoothly |
| `VEH-205` / `VEH-206` | `SLW-8812` / `SLW-4190` | Normal | North & West approaches; receive `SLOW DOWN` alert, stop safely |
| `POL-601` | `POL-601` | Emergency (Verified) | NW Police Thana unit; intercepts & escorts `VIO-901` to Bay 2 |
| `AMB-701` | `RESCUE-1122` | Emergency (Verified) | SE Rescue 1122 unit; assists & transports `VEH-101` to Bay 2 |

### 4.3 Complete 10-Step Automatic Simulation Flow

1. **Step 1 — Normal Traffic Signal Operation (`0.0s–2.4s`):** North → South shows **GREEN** (`VEH-101` moves smoothly through); East → West shows **RED** (`VEH-102` waits behind the stop line). `POL-601` and `AMB-701` stand by inside their NW and SE stations.
2. **Step 2 — Red-Light Violation Detection (ANPR):** `VIO-901` (`LEA-9019`) approaches from East → West at `64 km/h` and crosses the red stop line. The AI Camera & ANPR immediately capture plate `LEA-9019`, alert Police Thana, and log the breach.
3. **Step 3 — Automatic Accident Detection (OBB-SAT):** `VIO-901` collides with `VEH-101` inside the intersection. **Exactly one** OBB-SAT collision is triggered: both cars freeze immediately in clear T-bone separation with an impact flash, red hazard boundary, distinct highlight rings, and exact timestamp.
4. **Step 4 — Automatic Police Reporting (NW Corner):** Police Thana receives the automatic accident report containing `VIO-901` (`LEA-9019`), GPS coordinates, and violation evidence. Its LED screen switches to **`REPORT RECEIVED`**, and `POL-601` exits NW Police Thana toward the scene.
5. **Step 5 — Rescue 1122 Emergency SOS (SE Corner):** Simultaneously, Rescue 1122 receives an SOS alert identifying affected vehicle `VEH-101` (`SLW-4821`) and exact GPS location. Its LED screen switches to **`SOS ALERT RECEIVED`**, and `AMB-701` dispatches from the SE corner along a separate non-crossing southern approach.
6. **Step 6 — Emergency Green Wave Signal Control:** The Traffic Control Center detects `POL-601` and `AMB-701` and grants **GREEN** priority along their corridor while keeping conflicting axes **RED** (never turning all four directions green simultaneously).
7. **Step 7 — 5-Minute Road Blockage Alert & Alternative Bypass Routing:** A live **`05:00`** countdown starts (`ROAD BLOCKED (5 MIN)`). V2V/V2I messages broadcast to nearby vehicles; `VEH-201` and `VEH-202` receive **`ROAD BLOCKED 5 MIN – ALTERNATIVE ROUTE`** and divert clockwise onto the outer bypass ring.
8. **Step 8 — Speed Reduction Warning:** Approaching vehicles that cannot divert (`VEH-203`, `VEH-204`, `VEH-205`, `VEH-206`) receive **`SLOW DOWN`** warnings, illuminate glowing red brake lights, decelerate smoothly, and stop safely before the intersection while keeping station entrances clear.
9. **Step 9 — Overlap-Free Police Escort & Rescue Operation:**
   - `POL-601` secures `VIO-901` (**`LEA-9019 – POLICE CUSTODY`**), pulls out cleanly first, and escorts `VIO-901` into **Police Thana Bay 2** side-by-side with `POL-601` in Bay 1 (**`FIR FILED – IN CUSTODY`**).
   - `AMB-701` assists `VEH-101`, pulls out cleanly first, and transports `VEH-101` into **Rescue 1122 Bay 2** side-by-side with `AMB-701` in Bay 1 (**`RESCUE COMPLETE`**).
10. **Step 10 — Road Clearance & Normal Traffic Restoration:** As soon as both accident vehicles exit the intersection and park in their respective bays, the red hazard boundary disappears, the 5-minute blockage timer stops, temporary slow-down warnings clear, normal signal cycling resumes, and the dashboard displays **`ACCIDENT CLEARED – NORMAL TRAFFIC RESUMED`**.

### 4.4 VANET Communication Architecture (V2V, V2I, OBU, RSU)

- **V2V (Vehicle-to-Vehicle, 50m Geodesic Haversine):** Vehicles exchange Basic Safety Messages (ID, plate, GPS, speed, heading, timestamp) strictly within `50m` Haversine range, separately accounting for `ACCEPTED`, `REJECTED`, `DROPPED`, `INVALID`, and `EXPIRED` packets.
- **V2I (Vehicle-to-Infrastructure Multi-Hop):** AI cameras, traffic signals, and 4 corner **RSUs (`RSU-01..04`)** distribute verified ANPR violations, OBB-SAT accident reports, Police/Rescue 1122 dispatches, Green Wave preemption updates, and road-blockage/clearance notifications.
- **OBU (On-Board Unit):** Every vehicle maintains its own logical OBU inbox/outbox (`sentMessages`, `receivedMessages`) inspectable per vehicle in real time.

### 4.5 Clear Road View & Fixed 3-Tab Right-Side Command Panel

- **Main Simulation Canvas (Left — Clear Road View ON by default):** Displays only the 4-road intersection, outer bypass, traffic signals, corner RSUs, 4 corner buildings with roof LED screens, realistic moving vehicles with compact ID/plate tags, glowing brake lights, and the accident/emergency animation—**zero floating log walls or text popups covering the asphalt**.
- **Fixed Right-Side Dashboard (3 Tabs — switching tabs never interrupts the simulation):**
  - **`LIVE STATUS`:** Synchronized `N→S` / `E→W` signal state, Green Wave badge, 10-stage progress bar, live `05:00` road-blockage countdown, Police Thana & Rescue 1122 stage cards, individualized vehicle notifications, and `[XX.Xs]` timestamped event history.
  - **`VEHICLES`:** Live roster showing Vehicle ID, Registration Plate, `EMERGENCY` / `NORMAL` classification, Status, Direction + Speed (`km/h`), and Current Route.
  - **`LOGS`:** All system logs strictly inside the right-side panel—offering a scrollable **`SYSTEM TIMELINE`** console (`[02.5s] ANPR`, `[04.1s] OBB-SAT`, `POLICE`, `RESCUE`, `TRAFFIC`, `V2V`, `RSU/V2I`, `SYSTEM` with filter chips) plus a one-tap **`OBU / V2V INSPECTOR`** view.

---

## 5. Additional Guided Security Demo Scenarios

In addition to the default **Smart Traffic & Accident Detection** scenario, the **Demo Scenarios** menu includes 6 one-click VANET security demonstrations on the 4-Road Smart Circle Hub:

1. **Calm Smart Traffic Corridor:** All 7 vehicle categories exchanging 50m geodesic Haversine V2V BSMs smoothly.
2. **Rear-Risk Autonomous Speed-Up (`↑`):** A reckless vehicle closes from behind; `VEH-101` verifies forward clearance and safely accelerates to avoid impact.
3. **Fake-Msg Roamer + Police Dispatch:** `ROG-901` broadcasts spoofed GPS/speed telemetry; RSU V2I alerts all vehicles while `POL-601` intercepts along the road network.
4. **Reckless Collision → OBB-SAT Auto-Stop:** Disables autonomous speed evasion to demonstrate true metric footprint OBB-SAT collision detection and reporting.
5. **Verified Ambulance Green Corridor:** HMAC-SHA256 verified `AMB-701` activates priority A\* routing while surrounding autonomous vehicles safely yield.
6. **Fake Emergency Claim Rejection:** A rogue vehicle broadcasts an unverified siren claim; the cryptographic gate rejects it and flags the offender.

---

## 6. Technology Stack

| Domain | Technologies |
| :--- | :--- |
| **Backend & API** | Python 3.12, FastAPI, Pydantic v2, Uvicorn, WebSockets |
| **Machine Learning & XAI** | XGBoost, Scikit-Learn (`StandardScaler`), TreeSHAP, Local LIME, Joblib, NumPy |
| **Graph & Pathfinding** | NetworkX (A\* Heuristic & Dijkstra with ranked alternatives) |
| **Frontend & Simulation** | Flutter 3, Dart 3, Riverpod, GoRouter, CustomPainter (Dual `RepaintBoundary`), FL Chart |
| **Testing & Verification** | Pytest, HTTPX, Flutter Analyzer, Flutter Unit Tests (`vanet_simulation_test.dart`) |

---

## 7. REST & WebSocket API Reference

All REST endpoints are served under `/api/v1` (Swagger UI at `http://127.0.0.1:8000/docs`):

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

## 8. Quick Start & Testing

### Prerequisites
- **Python 3.10+** (`pip install -r backend/requirements.txt`)
- **Flutter 3.x SDK**

### 1. Start the FastAPI Backend
```bash
cd backend
pip install -r requirements.txt
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

### 2. Run Backend & Frontend Verification Checks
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

## 9. Project Structure

```text
VANET/
├── backend/
│   ├── app/
│   │   ├── routes/            # FastAPI endpoints (predictions, xai, trust, emergency, routing, simulation, ws)
│   │   ├── explainability/    # TreeSHAP & Local LIME explanation generator
│   │   ├── trust/             # Configurable dynamic trust & exponential time-decay engine
│   │   └── security/          # HMAC-SHA256 VNT1 emergency authentication
│   ├── models/                # Trained XGBoost (best_model.joblib) & StandardScaler (scaler.pkl)
│   ├── scripts/               # ML model & feature parity verification script
│   └── tests/                 # Pytest backend integration test suite
├── frontend/
│   ├── lib/
│   │   ├── core/              # Theme, routes, responsive utilities, configurable API endpoints
│   │   ├── features/
│   │   │   ├── admin/         # Dashboard, AI Model Lab, XAI, Trust, Emergency, Police Command, Reports
│   │   │   ├── driver/        # Driver OBU cockpit & Clear-Road simulation map screen
│   │   │   └── simulation/    # Models, 10-stage provider, AutonomousSafetyController, Painter & 3-Tab Panel
│   │   └── services/          # FastAPI REST client (VanetApiService)
│   └── test/                  # Simulation & physics unit tests (vanet_simulation_test.dart)
├── colab/                     # VeReMi XGBoost training notebook
├── docs/                      # Architecture & verification documentation
└── README.md
```

---

## 10. License

This project is licensed under the MIT License — see [LICENSE](LICENSE) for details.
