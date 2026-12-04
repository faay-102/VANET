# TRAFFIX: AI-Enabled VANET Cybersecurity, Dynamic Trust Management, Explainable Misbehavior Detection & Smart Traffic Simulation System

[![Python](https://img.shields.io/badge/Python-3.12-3776AB?style=flat&logo=python&logoColor=white)](https://www.python.org/)
[![FastAPI](https://img.shields.io/badge/FastAPI-0.109+-009688?style=flat&logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com/)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat&logo=flutter&logoColor=white)](https://flutter.dev/)
[![XGBoost](https://img.shields.io/badge/XGBoost-2.0+-EB5424?style=flat&logoColor=white)](https://xgboost.readthedocs.io/)
[![SHAP](https://img.shields.io/badge/SHAP-TreeExplainer-FF6F00?style=flat&logoColor=white)](https://shap.readthedocs.io/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

---

## Project Overview

**TRAFFIX** is an end-to-end **AI-Enabled Vehicular Ad Hoc Network (VANET)** platform combining a **Python FastAPI + XGBoost/XAI backend** with a **cross-platform Flutter 3 frontend** (Windows Desktop, Chrome Web, and Android). It integrates machine-learning misbehavior detection, TreeSHAP/LIME explainability, dynamic trust management, cryptographic emergency authentication, A\*/Dijkstra detour routing, and an interactive 4-way VANET traffic & emergency response simulator.

> **Simulation Scope Note:** All vehicle-to-vehicle (V2V) messaging, BSM exchanges, traffic signals, and emergency dispatches run in a **software-simulated Ad-Hoc VANET environment** driven by dynamic X/Y distance, speed, heading, and Time-to-Collision (TTC) math—**not** physical DSRC/C-V2X radio hardware. Live FastAPI ML/XAI/Trust predictions (`LIVE FASTAPI`) are always visually distinguished from the offline fallback (`LOCAL SURROGATE`).

---

## Core System Modules

TRAFFIX is organized into **7 modular subsystems**:

### 1. ML Misbehavior Detection Engine (XGBoost + OOD Guard)
- Evaluates 21 consecutive-BSM kinematic features with a trained histogram **XGBoost (`tree_method="hist"`)** classifier and `StandardScaler`.
- Validates telemetry (`delta_t > 0`, finite values), flags **Out-of-Distribution (OOD)** inputs when $|z| > 6.0$, guards `/model-info` against stale evaluation metrics via timestamp freshness checks, and classifies vehicles into **Normal**, **Suspicious**, or **Malicious**.

### 2. Explainable AI (XAI) Engine (TreeSHAP & Local LIME)
- Computes exact **TreeSHAP** signed feature attributions and **Local Perturbation LIME** sensitivity weights per prediction alongside plain-English diagnostic reasons, vehicle license plates, prediction history, and an interpretability disclaimer.

### 3. Configurable Dynamic Trust Management Engine (0–100 & Exact $\Delta\text{Trust}$)
- Runtime-configurable composite trust formula (`PUT /api/v1/trust/config`):
  $$T = 0.40\,D + 0.30\,H + 0.20\,C + 0.10\,X$$
  combining Direct Observation ($D$), Historical Behavior with exponential time decay ($H$, $w(t) = 0.5^{\Delta t / t_{1/2}}$), Communication Consistency ($C$), and XAI Severity ($X$), with legitimate compliance rewards, uncertainty penalty caps, and an auditable trust history.
- Every live `/api/v1/prediction/analyze` response returns the exact backend `trust_score_before`, `trust_score`, and $\Delta\text{Trust} = \text{Trust}_{\text{after}} - \text{Trust}_{\text{before}}$ (`trust_delta`), displayed as **`BEFORE · ΔTRUST · AFTER · STATUS`** in the AI Model Lab.

### 4. Cryptographic Emergency Authentication (HMAC-SHA256) & Police Command
- Issues and verifies expiring **HMAC-SHA256** emergency tokens (`VNT1.<payload>.<hmac_sha256>`) using constant-time `hmac.compare_digest`. Rejects unverified sirens and logs security/violation reports to `/police-command`.

### 5. Emergency Corridor & Detour Routing Solver (A\* & Dijkstra)
- NetworkX graph solver supporting **A\* Heuristic** and **Dijkstra** routing with ranked alternative corridors, distance/ETA estimates, and congestion weights around road blockages.

### 6. Software-Simulated Ad-Hoc V2V & Autonomous Safety Controller
- **Dynamic Short-Range V2V Mesh:** Connects nearby same-lane vehicles (`headingDot >= 0.72`, lateral offset `<= 4.5m`) and converging chowk hazard pairs inside a configurable short-range V2V radius (default **`50m`**, selectable **`35m / 50m / 75m / 100m`**).
- **Vector CPA & TTC Math (`AutonomousSafetyController`):** Computes closing velocity, Closest Point of Approach (`cpaDistanceMeters`), and Time-to-Collision (`ttcSeconds`) to classify threats into **`LOW RISK` / `MEDIUM RISK` / `HIGH RISK`**, triggering live `"Car VEH-... is coming closer"` V2V alerts, autonomous speed reduction, emergency braking with deadlock-free acyclic yielding, and dynamic alternative-route diversion.

### 7. Cross-Platform Admin & Driver UI (White & Orange Flutter 3)
- Responsive, overflow-safe Flutter 3 application across Windows Desktop, Chrome Web, and Android phones (360dp+), combining the **Admin Smart-City Command Hub** (Dashboard, AI Model Lab, XAI Center, Dynamic Trust Configurator, Police Command, Emergency Routing) and the **Live V2V Driver Simulation Cockpit** with configurable backend URL (`--dart-define=API_BASE_URL=...`) and USB `adb reverse` support.

---

## System Architecture

```text
┌────────────────────────────────────────────────────────────────────────────┐
│               FLUTTER 3 CROSS-PLATFORM FRONTEND (White & Orange)           │
│  ┌────────────────────────────────┐  ┌──────────────────────────────────┐  │
│  │ Admin Smart-City Command Hub   │  │ Driver / Live V2V Simulation UI  │  │
│  │ • Command Center Dashboard     │  │ • 4-Way Accident Prevention Mode │  │
│  │ • AI Model Lab (XGBoost + XAI) │  │ • 4-Way Accident & Emergency Mode│  │
│  │ • TreeSHAP & LIME XAI Center   │  │ • Pinch-to-Zoom & Wheel Zoom Map │  │
│  │ • Dynamic Trust Configurator   │  │ • Newest-First V2V / Alerts /    │  │
│  │ • Police Command (POL-601)     │  │   Actions / Vehicles / Logs Feed │  │
│  │ • Emergency Fleet & Routing    │  │ • Mobile Map-First Pull-Up Sheet │  │
│  │                                │  │ • Interactive V2V Radius KPI     │  │
│  └──────────────┬─────────────────┘  └────────────────┬─────────────────┘  │
│                 └──────────────────┬──────────────────┘                    │
│   Riverpod · Same-Lane V2V Mesh · AutonomousSafetyController · OBB-SAT     │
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

## VANET Traffic Simulation (4-Way Lanes, Same-Lane V2V & 10-Stage Emergency Response)

Switch effortlessly between the two primary simulation modes from the **top header mode switcher** (Desktop) or the **`···` Simulation menu** (Mobile)—the active mode stays highlighted in **TRAFFIX Orange (`#E45D3F`)**, and clicking **Reset (`↻`)** restarts whichever mode is currently active while preserving your chosen V2V radius.

### 1. 4-Way Chowk — Accident Prevention Mode (Proactive Same-Lane V2V & Alternative Routes)

- **4-Way Multi-Lane Road Network:** Signalized 4-way chowk (`240m × 170m`) with North–South and East–West two-way divided lanes (`13m` lane separation), live cycling overhead gantry traffic lights (`6.5s` cycle + dilemma-zone safe-clear extension), zebra crosswalks, stop bars, 4 outer Alternative Bypass lanes (North, South, East, West), **Police Station (NW)**, and **Rescue 1122 Hospital (SE)**.
- **Active Fleet (12 Moving Cars + 2 Stationed Emergency Units = 14 Vehicles):**
  - **North & South Main Lanes:** `VEH-101` (N→S corridor) & `VEH-205` (S→N opposite lane)
  - **East & West Main Lanes:** `VEH-102` (E→W corridor) & `VEH-206` (W→E opposite lane)
  - **All 4 Quadrant Loops (keeping every road continuously active):** `VEH-201` (NW), `VEH-202` (NE), `VEH-203` (SE), `VEH-204` (SW)
  - **Outer Bypasses & Dynamic Alternative Route Planners:** `VEH-103` (diverts to **North Alt Route**), `VEH-104` (diverts to **South Alt Route**), `VEH-207` (West Bypass), `VEH-208` (East Bypass)
  - **Standing in Station Bays:** `POL-601` at Police Station (NW) & `AMB-701` at Rescue 1122 (SE)
- **Live Same-Lane V2V & Coming-Closer Alerts:** Nearby same-lane cars within `50m` (and converging chowk approaches) dynamically connect (`V2V CONNECTED`), stream live proximity BSMs every `900ms` (`Car VEH-... is coming closer (24.3m, TTC 2.1s)`), trigger bidirectional `LOW → MEDIUM → HIGH RISK` warnings and emergency braking with wide visible spacing (`6.8m × 3.3m` vehicles, overlap-free & deadlock-free), log `ACCIDENT PREVENTED` and `V2V DISCONNECTED`, and divert `VEH-103` & `VEH-104` onto glowing animated emerald alternative routes (`↪ ALT ROUTE CHOSEN`).

### 2. 4-Way Intersection — Accident & Emergency Mode (Reactive 10-Stage Emergency Dispatch)

Clearly separated from proactive prevention, this mode runs the complete **10-stage smart intersection accident lifecycle** with **10 moving road vehicles** (`VEH-101`, `VIO-901`, `VEH-102`, `VEH-201..207`) + `POL-601` (Police Station) + `AMB-701` (Rescue 1122):

1. **Normal Signal Operation:** N→S is **GREEN** (`VEH-101` passes); E→W is **RED** (`VEH-102` stops cleanly behind the stop bar); `POL-601` & `AMB-701` stand by in NW & SE bays.
2. **Red-Light Violation Detection (ANPR):** `VIO-901` (`LEA-9019`) crosses the E→W red stop bar at `64 km/h`; simulated ANPR captures its plate and alerts Police Station.
3. **Automatic Accident Detection (OBB-SAT):** Deterministic collision between `VIO-901` and `VEH-101`; both freeze with impact flash and hazard boundary.
4. **Automatic Police Station Dispatch (NW):** Police Station roof LED updates (`REPORT RECEIVED` → `LEA-9019 – POLICE CUSTODY` → `FIR FILED – IN CUSTODY`); `POL-601` dispatches from NW bay.
5. **Rescue 1122 SOS Dispatch (SE):** Rescue 1122 roof LED updates (`SOS ALERT RECEIVED` → `ASSISTING VEH-101` → `RESCUE COMPLETE`); `AMB-701` dispatches from SE bay along a separate non-crossing route.
6. **Emergency Green Wave Signal Control:** Grants GREEN priority to dispatched emergency vehicles while holding conflicting axes RED.
7. **5-Minute Road Blockage Alert & Bypass Rerouting:** Starts live `05:00` countdown and diverts `VEH-201` & `VEH-202` clockwise onto the outer bypass ring (`Road Blocked 5m · Alt Route ↪`).
8. **Speed Reduction Warnings:** Approaching cars on all 4 main approaches (`VEH-203..206`) display `⚠ Incident Occurred · Slow Down ↓`, illuminate brake lights, and stop cleanly before the intersection.
9. **Overlap-Free Escort & Dual-Bay Parking:** `POL-601` escorts `VIO-901` into Police Station Bay 2; `AMB-701` transports `VEH-101` into Rescue 1122 Bay 2.
10. **Road Clearance & Traffic Restoration:** Warnings lift, blockage timer clears, normal traffic signals resume, and logs confirm **`ACCIDENT CLEARED – NORMAL TRAFFIC RESUMED`**.

### 3. White & Orange Desktop / Mobile UI & Multi-Touch Zoom Controls

- **Signature White + Warm Orange (`#E45D3F`) Theme:** Clean light dashboard across both Desktop (`>= 900px`) and Mobile (`< 900px`).
- **Desktop Workspace:**
  - **Top Header:** `TRAFFIX` brand mark, live **`V2V network active`** status pill, highlighted **`Accident Prevention Mode | Accident & Emergency Mode`** switcher, Pause/Reset, and `Simulation ▾` dropdown.
  - **Unobstructed Map Canvas:** Clean 4-way road map with compact top-right camera buttons (`Follow/Fit`, `+`, `-`).
  - **Right-Side 3-Tab Panel (`Live status | Vehicles | Logs`):** Newest-first chronological message feeds with **`V2V | Alerts | Actions`** filters (including approaching, collision warning, emergency braking, and accident prevented events right inside `V2V`), expandable vehicle telemetry/peer cards, and full System Timeline + `OBU` packet inspector.
  - **Bottom KPI Footer Bar:** `Total vehicles`, `V2V connections`, `Collision risk`, `Simulation time`, clickable **`V2V radius`** (`35m / 50m / 75m / 100m`), and live status banner.
- **Mobile Map-First Layout:** Minimal header (`← Intersection · TRAFFIX · V2V N · ···`), unobstructed map canvas, overflow-safe `DraggableScrollableSheet` summary card (`Risk`, `TTC`, `Vehicles · V2V links · Time`, `Messages | Vehicles | Logs` pills), and rounded `···` Simulation bottom sheet.
- **Multi-Touch & Pointer Zoom:** **Two-finger pinch-to-zoom** + 1/2-finger drag panning, **double-tap zoom** (`1.0× ↔ 2.0×`), and **mouse-wheel / trackpad scroll zoom**.

### 4. Additional Guided Security Demo Scenarios

Also available under **`Simulation ▾`** (Desktop) or **`··· → Scenarios`** (Mobile):
- **Calm Smart Traffic Corridor** (4-Road Smart Circle Hub)
- **Rear-Risk Autonomous Speed-Up (`↑`)**
- **Fake-Msg Roamer + Police Dispatch (`ROG-901`)**
- **Verified Ambulance Green Corridor (HMAC-SHA256 + A\*)**
- **Fake Emergency Siren Rejection**

---

## Key Files — What Happens in Each File

| Layer | File Path | What Happens Inside |
| :--- | :--- | :--- |
| **AI Modeling & XAI** | `ai/dataset_pipeline.py`<br>`ai/preprocess.py`<br>`ai/verify_ml_model.py`<br>`ai/xai/` | Preprocessing, 21-feature engineering, histogram XGBoost + `StandardScaler` training (`ai/models/`), freshness guard, and TreeSHAP/LIME explanation generators. |
| **Backend ML & XAI API** | `backend/app/routes/predictions.py`<br>`backend/app/routes/explanations.py` | Serves `/analyze` (21-feature XGBoost, OOD `\|z\| > 6`, exact `trust_score_before` & `trust_delta`), `/model-info` (freshness-checked), `/history`, and TreeSHAP + Local LIME explanations. |
| **Backend Trust, Crypto & Routing** | `backend/app/routes/trust.py`<br>`backend/app/routes/emergency.py`<br>`backend/app/routes/routing.py` | Configurable 40/30/20/10 trust scoring + time decay, HMAC-SHA256 `VNT1` emergency token issuance/verification, and NetworkX A\*/Dijkstra detour routing. |
| **Simulation Models** | `frontend/lib/features/simulation/models/simulation_models.dart` | Defines `SimMapPreset` (`smart_traffic_intersection`, `four_way_v2v_chowk`, `four_road_circle`), `SimVehicle`, `ActiveV2VLink`, `SimCollisionMath.obbIntersects`, `LifecycleEventEntry`, `PoliceReport`, and `Rescue1122Alert`. |
| **Autonomous Physics & Risk** | `frontend/lib/features/simulation/services/autonomous_safety_controller.dart` | 20 Hz kinematic collision avoidance (`evaluate`) and vector CPA/TTC pair analysis (`analyzePairApproach`) with `LOW / MEDIUM / HIGH RISK`, acyclic right-of-way yielding, and wide visible stopping margins. |
| **Simulation Engine** | `frontend/lib/features/simulation/providers/simulation_provider.dart` | Drives 20 Hz simulation loop: same-lane nearby-only `50m` V2V connect/disconnect, live `"coming closer"` BSMs, 12-car 4-way chowk Accident Prevention + dynamic Alternative Route replanning, 10-stage Accident & Emergency Mode, and mode-aware Reset. |
| **2D Map & V2V Painter** | `frontend/lib/features/simulation/widgets/city_map_painter.dart` | Dual `RepaintBoundary` painter rendering roads, 4-way chowk signals, crosswalks, corner RSUs, building roof LEDs, glowing animated emerald alternative routes, V2V radius rings, risk-coded V2V links, proportional vehicles (`6.8m × 3.3m`), and callout pills. |
| **Right Panel & Mobile Views** | `frontend/lib/features/simulation/widgets/incident_notification_popup.dart` | White & Orange 3-tab panel (`Live status \| Vehicles \| Logs`) with newest-first timestamp sorting, multi-category `V2V \| Alerts \| Actions` filters, expandable vehicle rows, and compact mobile sheet views. |
| **Map Screen & Zoom Controls** | `frontend/lib/features/driver/presentation/driver_map_screen.dart` | Responsive Desktop/Mobile screen with top-header mode switcher, bottom interactive `V2V radius` KPI, mobile pull-up `DraggableScrollableSheet` & `···` menu, plus two-finger pinch, double-tap, and scroll-wheel zoom. |
| **AI Model Lab & API Client** | `frontend/lib/features/admin/vehicles/presentation/ai_model_lab_screen.dart`<br>`frontend/lib/services/vanet_api_service.dart`<br>`frontend/lib/core/constants/api_endpoints.dart` | Connects Flutter directly to FastAPI for live XGBoost + TreeSHAP/LIME inference, freshness-verified metrics, and exact `BEFORE / ΔTRUST / AFTER` updates. |
| **Automated Tests** | `frontend/test/vanet_simulation_test.dart`<br>`backend/tests/test_api.py` | Unit tests for OBB-SAT, cross-direction risk detection, autonomous braking, dynamic peer links, and FastAPI integration tests (including exact `trust_delta` and `metrics_fresh` assertions). |

---

## Technology Stack

| Domain | Technologies |
| :--- | :--- |
| **Backend & API** | Python 3.12, FastAPI, Pydantic v2, Uvicorn, WebSockets |
| **Machine Learning & XAI** | XGBoost (`hist`), Scikit-Learn (`StandardScaler`), TreeSHAP, Local LIME, Joblib, Pandas, NumPy |
| **Graph & Pathfinding** | NetworkX (A\* Heuristic & Dijkstra with ranked alternatives) |
| **Frontend & Simulation** | Flutter 3, Dart 3, Riverpod, GoRouter, CustomPainter (Dual `RepaintBoundary`), FL Chart |
| **Testing & Verification** | Pytest, HTTPX, Flutter Analyzer, Flutter Unit Tests |

---

## REST & WebSocket API Reference

All REST endpoints are served under `/api/v1` (interactive Swagger UI at `http://127.0.0.1:8000/docs`):

| Category | Method | Endpoint | Description |
| :--- | :---: | :--- | :--- |
| **Diagnostics** | `GET` | `/api/v1/health` | Service health and runtime status |
| **Diagnostics** | `GET` | `/api/v1/analytics/overview` | Live fleet, alert, and incident metrics |
| **Fleet** | `GET` / `POST` | `/api/v1/vehicles/` | List connected fleet or register a vehicle |
| **ML Inference** | `POST` | `/api/v1/prediction/analyze` | 21-feature XGBoost + OOD (`\|z\| > 6`) + exact `trust_score_before` & `trust_delta` |
| **ML Metadata** | `GET` | `/api/v1/prediction/model-info` | Model inspection & freshness-checked held-out evaluation metrics |
| **ML History** | `GET` | `/api/v1/prediction/history` | Prediction audit history |
| **Explainable AI** | `GET` | `/api/v1/xai/explanation/{id}` | TreeSHAP + Local LIME feature attributions & diagnostic rationale |
| **XAI History** | `GET` | `/api/v1/xai/history` | Historical XAI explanation logs |
| **Trust Engine** | `GET` / `PUT` | `/api/v1/trust/config` | View or update trust weights, decay half-life, and thresholds |
| **Trust Engine** | `GET` / `POST` | `/api/v1/trust/{id}` · `/update` | Vehicle trust score, 4-factor breakdown, and audit trail |
| **Emergency Auth** | `POST` | `/api/v1/emergency/register` · `/issue-token` · `/verify` | HMAC-SHA256 emergency credential registration & verification |
| **Routing** | `GET` / `POST` | `/api/v1/routing/recommend` · `/accidents/` | A\* / Dijkstra route recommendations & blockage detours |
| **Live Telemetry** | `WS` | `/ws/live` | Real-time simulation events broadcast |

---

## Complete Commands — Backend, Frontend, Mobile & Testing

### Prerequisites
- **Python 3.10+** (with `pip`)
- **Flutter 3.x SDK**

### Step 1 — Install Backend Dependencies & Run Tests
```powershell
cd c:\Users\Hp\OneDrive\Desktop\VANET\backend
pip install -r requirements.txt
pytest tests/test_api.py -v
```

### Step 2 — Start the FastAPI Backend Server
```powershell
cd c:\Users\Hp\OneDrive\Desktop\VANET\backend
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```
- Swagger API Docs: `http://127.0.0.1:8000/docs`
- Health Check: `http://127.0.0.1:8000/api/v1/health`

### Step 3 — Run the Flutter Frontend (Desktop, Web, or Android Phone)
```powershell
cd c:\Users\Hp\OneDrive\Desktop\VANET\frontend
flutter pub get

# Windows Desktop
flutter run -d windows

# Chrome Web
flutter run -d chrome

# Physical Android Phone over USB (forwards phone 127.0.0.1:8000 -> PC FastAPI)
adb reverse tcp:8000 tcp:8000
flutter run

# Physical Android Phone over Wi-Fi (or Android Emulator via 10.0.2.2)
flutter run --dart-define=API_BASE_URL=http://<YOUR_PC_LAN_IP>:8000/api/v1
```

### Step 4 — Frontend Static Analysis & Simulation Unit Tests
```powershell
cd c:\Users\Hp\OneDrive\Desktop\VANET\frontend
flutter analyze
flutter test test/vanet_simulation_test.dart
```

---

## Project Directory Structure

```text
VANET/
├── ai/                        # Dedicated AI modeling, training & XAI module
│   ├── config.py              # Central model & XAI configuration
│   ├── dataset_pipeline.py    # 21-feature engineering, XGBoost trainer & freshness guard
│   ├── preprocess.py          # Local preprocessing & training CLI (`python ai/preprocess.py`)
│   ├── verify_ml_model.py     # Model, scaler & TreeSHAP verifier (`python ai/verify_ml_model.py`)
│   ├── models/                # Trained XGBoost (best_model.joblib), StandardScaler (scaler.pkl) & evaluation_metrics.json
│   ├── xai/                   # TreeSHAP & Local LIME semantic interpretation & reason generator
│   └── README.md              # AI modeling & training documentation
├── backend/
│   ├── app/
│   │   ├── routes/            # FastAPI endpoints (predictions, xai, trust, emergency, routing, simulation, ws)
│   │   ├── services/          # Dynamic trust engine, routing solver (A*/Dijkstra) & event services
│   │   └── security/          # HMAC-SHA256 VNT1 emergency authentication
│   └── tests/                 # Pytest backend integration test suite
├── frontend/
│   ├── lib/
│   │   ├── core/              # White & Orange theme, GoRouter, responsive utils, API endpoints
│   │   ├── features/
│   │   │   ├── admin/         # Dashboard, AI Model Lab, XAI, Trust, Emergency, Police Command, Reports
│   │   │   ├── driver/        # Driver OBU cockpit & White-Orange Desktop/Mobile Simulation Map Screen
│   │   │   └── simulation/    # Models, V2V + 10-Stage Provider, AutonomousSafetyController, Painter & 3-Tab Panel
│   │   └── services/          # FastAPI REST client (VanetApiService)
│   └── test/                  # Simulation, V2V & physics unit tests (vanet_simulation_test.dart)
└── README.md
```

---

## License

This project is licensed under the MIT License — see [LICENSE](LICENSE) for details.
