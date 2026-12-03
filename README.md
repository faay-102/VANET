# TRAFFIX: An AI-Enabled VANET-Based Smart Traffic Management, Automatic Accident Detection and Emergency Response System

### *Dynamic Same-Lane V2V Communication · Autonomous Accident Prevention · Local VeReMi Dataset (50k–100k+ Rows) · Explainable AI (TreeSHAP & LIME) · 10-Stage Smart Traffic & Emergency Response*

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
4. [VeReMi Dataset & Local ML Training Pipeline (50,000–100,000+ Rows)](#4-veremi-dataset--local-ml-training-pipeline-50000100000-rows)
5. [Simulation Deep Dive & User Interface](#5-simulation-deep-dive--user-interface)
   - [5.1 Accident Prevention Mode (4-Way Chowk, Same-Lane V2V & Alternative Routes)](#51-accident-prevention-mode-4-way-chowk-same-lane-v2v--alternative-routes)
   - [5.2 Accident & Emergency Mode (10-Stage Smart Traffic & Emergency Response)](#52-accident--emergency-mode-10-stage-smart-traffic--emergency-response)
   - [5.3 White & Orange Desktop / Mobile UI & Pinch-to-Zoom Controls](#53-white--orange-desktop--mobile-ui--pinch-to-zoom-controls)
   - [5.4 Additional Guided Security Demo Scenarios](#54-additional-guided-security-demo-scenarios)
6. [Key Files — What Happens in Each File](#6-key-files--what-happens-in-each-file)
7. [Technology Stack](#7-technology-stack)
8. [REST & WebSocket API Reference](#8-rest--websocket-api-reference)
9. [Complete Commands — Dataset Training, Backend, Frontend, Mobile & Testing](#9-complete-commands--dataset-training-backend-frontend-mobile--testing)
10. [Project Directory Structure](#10-project-directory-structure)
11. [License](#11-license)

---

## 1. Project Overview

**TRAFFIX** is an end-to-end **AI-Enabled Vehicular Ad Hoc Network (VANET)** cybersecurity, dynamic trust management, autonomous collision prevention, and smart emergency response platform. Built with a **Python FastAPI + local XGBoost/XAI backend** and a **cross-platform Flutter 3 frontend** (Windows Desktop, Chrome Web, and Android), TRAFFIX unifies three intelligent transportation pillars:

> **Simulation Scope Note:** All vehicle-to-vehicle (V2V) messaging, BSM exchanges, traffic signals, and emergency vehicle dispatches run in a **software-simulated Ad-Hoc VANET environment** driven by dynamic X/Y distance, speed, heading, and Time-to-Collision (TTC) math—**not** physical DSRC/C-V2X radio hardware. Live FastAPI ML/XAI/Trust predictions (`LIVE FASTAPI`) are always visually distinguished from the offline fallback (`LOCAL SURROGATE`).

1. **Accident Prevention Mode (Proactive Software-Simulated V2V, TTC Braking & Route Planning):** Vehicles continuously travel across all 8 roads and 4 quadrant corridors inside the simulated V2V environment, dynamically connecting only with nearby same-lane peers within a configurable short-range V2V radius (default **`50m`**, selectable **`35m / 50m / 75m / 100m`**) plus converging chowk hazard pairs. Vehicles compute real-time X/Y distances, velocity vectors, Closest Point of Approach (CPA), and Time-to-Collision (TTC), classify threats into **`LOW RISK` / `MEDIUM RISK` / `HIGH RISK`**, autonomously brake with wide visible spacing before any impact occurs, and dynamically divert onto illuminated **North / South Alternative Routes**.
2. **Accident & Emergency Mode (Reactive Detection & 10-Stage Emergency Dispatch):** Clearly separated from proactive prevention, this mode demonstrates reactive incident handling when a red-light violation causes an intersection crash: simulated AI Cameras + ANPR and OBB-SAT collision detection immediately alert **Police Station (NW)** and **Rescue 1122 Hospital (SE)**, trigger **Emergency Green Wave** signals, broadcast a **5-minute road blockage alert**, divert approaching traffic onto outer bypass roads, warn approaching cars to slow down, escort involved vehicles into side-by-side station bays, and automatically restore normal traffic flow.
3. **Local In-Project VeReMi Dataset Training (50,000–100,000+ Rows), Explainable AI & Dynamic Trust:** Ingests the raw **VeReMi Extension** CSV (`dataset/veremi_extension_simple.csv`) directly from the top-level `dataset/` folder (no external Colab notebook needed), engineers the consistent 21-feature cache (`dataset/veremi_dataset.csv`), trains fast histogram **XGBoost + `StandardScaler`** locally, guards `/model-info` against stale evaluation metrics via timestamp freshness checks, explains every prediction with **TreeSHAP & Local LIME**, computes exact backend trust deltas ($\Delta\text{Trust} = \text{Trust}_{\text{after}} - \text{Trust}_{\text{before}}$) on a configurable **0–100 Dynamic Trust Engine**, and verifies emergency units via **HMAC-SHA256** tokens.

---

## 2. System Architecture

```text
┌────────────────────────────────────────────────────────────────────────────┐
│               FLUTTER 3 CROSS-PLATFORM FRONTEND (White & Orange)           │
│  ┌────────────────────────────────┐  ┌──────────────────────────────────┐  │
│  │ Admin Smart-City Command Hub   │  │ Driver / Live V2V Simulation UI  │  │
│  │ • Command Center Dashboard     │  │ • Accident Prevention Mode       │  │
│  │ • AI Model Lab (Real VeReMi    │  │ • Accident & Emergency Mode      │  │
│  │   Dataset Loader + Local Train)│  │ • Pinch-to-Zoom & Wheel Zoom Map │  │
│  │ • TreeSHAP & LIME XAI Center   │  │ • Newest-First V2V / Alerts /    │  │
│  │ • Dynamic Trust Configurator   │  │   Actions / Vehicles / Logs Feed │  │
│  │ • Police Command (POL-601)     │  │ • Mobile Map-First Pull-Up Sheet │  │
│  │ • Emergency Fleet & Routing    │  │ • Interactive V2V Radius KPI     │  │
│  └──────────────┬─────────────────┘  └────────────────┬─────────────────┘  │
│                 └──────────────────┬──────────────────┘                    │
│   Riverpod · Same-Lane V2V Mesh · AutonomousSafetyController · OBB-SAT     │
└────────────────────────────────────┼───────────────────────────────────────┘
                                     │ REST (/api/v1/*) + WebSocket (/ws/live)
┌────────────────────────────────────▼───────────────────────────────────────┐
│                          PYTHON FASTAPI BACKEND                            │
│  • Direct Dataset & Trainer (/prediction/dataset/summary, /samples, /train)│
│  • ML Misbehavior Detection (/prediction/analyze, /model-info, /history)   │
│  • Explainable AI (/xai/explanation/{id}, /xai/history) — TreeSHAP & LIME  │
│  • Dynamic Trust Engine (/trust/config, /ranking, /{id}, /update)          │
│  • Cryptographic Emergency Auth (/emergency/register, /issue-token,/verify)│
│  • Detour Routing (/routing/network, /recommend, /accidents) — A*/Dijkstra │
│  • V2V / Attack / Police / Accident Telemetry (/simulation/*)              │
└────────────────────────────────────▲───────────────────────────────────────┘
                                     │ Reads raw CSV/ZIP & caches engineered CSV
┌────────────────────────────────────┴───────────────────────────────────────┐
│                 TOP-LEVEL `dataset/` FOLDER (50k–3.19M Rows)               │
│  • Raw Kaggle `veremi_extension_simple.csv` (3.19M rows) / Zenodo / GitHub │
│  • Engineered 21-feature `dataset/veremi_dataset.csv` (default 100k rows)  │
└────────────────────────────────────────────────────────────────────────────┘
```

---

## 3. Core System Modules

TRAFFIX is organized into **8 modular subsystems**:

### Module 1 — Software-Simulated Same-Lane Ad-Hoc V2V Communication Engine
- **Simulated V2V Environment (No Physical RF Hardware):** Simulates IEEE 802.11p / C-V2X Basic Safety Message (BSM) exchanges entirely in software using dynamically calculated vehicle states (X/Y position, speed, heading, and Euclidean distance) rather than physical DSRC/C-V2X transceivers.
- **Short-Range Configurable Radius:** Defaults to **`50m`** (clickable bottom KPI cycles **`35m / 50m / 75m / 100m`**) using real X/Y Euclidean distances so only genuinely nearby vehicles communicate.
- **Same-Lane & Chowk-Approach Filtering:** Normal V2V links connect nearby vehicles traveling in the **same lane** (`headingDot >= 0.72`, lateral offset `<= 4.5m`)—preventing unrealistic diagonal lines across buildings or opposite lanes—while cross-road collision-avoidance alerts still fire at the chowk whenever paths converge.
- **Automatic Connect / Disconnect & Live Proximity Updates:** Logs `V2V CONNECTED`, real-time distance/TTC BSM exchanges (`900ms` updates while approaching), bidirectional `COLLISION_WARNING` / `EMERGENCY_BRAKE`, `ACCIDENT PREVENTED`, and `V2V DISCONNECTED` in newest-first chronological order.

### Module 2 — Approaching Detection, Autonomous Braking & Dynamic Route Planning (`AutonomousSafetyController`)
- **Vector CPA & TTC Math (`analyzePairApproach`):** Evaluates X/Y positions, speeds, and heading vectors to compute closing velocity, Closest Point of Approach (`cpaDistanceMeters`), and Time-to-Collision (`ttcSeconds`) without false alarms for opposing or diverging lanes.
- **3-Tier Dynamic Risk Levels:**
  - **`LOW RISK`:** Approaching vehicle detected with safe margin → V2V monitoring.
  - **`MEDIUM RISK`:** Converging approach → bidirectional `COLLISION_WARNING`, amber flag, automatic speed reduction.
  - **`HIGH RISK`:** Critical approach → flashing crimson `EMERGENCY_BRAKE`, full stop with wide visible clearance, followed by `ACCIDENT PREVENTED` once clear.
- **Deadlock-Free, Overlap-Free Physics:** Realistic lane-proportional vehicles (`6.8m × 3.3m`), acyclic lower-ID-clears-first tie-breaking, opposing-lane immunity (`13m` lane spacing), and metric OBB-SAT collision detection (`SimCollisionMath.obbIntersects`).
- **Dynamic Alternative Route Planning:** Approaching cars (`VEH-103`, `VEH-104`) automatically divert onto the **North / South Alternative Routes** with animated glowing emerald paths and `↪ ALT ROUTE CHOSEN` callouts.

### Module 3 — Local VeReMi Dataset Pipeline & ML Misbehavior Detection (XGBoost + OOD Guard)
- Auto-discovers any VeReMi `.csv` or `.zip` inside `dataset/` (including Kaggle's **3.19M-row** `veremi_extension_simple.csv`, Zenodo `balanced_veremi_dataset.csv`, or GitHub `modifiedat16.csv`), scans large multi-million-row CSVs in memory-safe `120k`-row chunks across the entire file, engineers all **21 kinematic features**, and trains fast histogram **XGBoost (`tree_method="hist"`) + `StandardScaler`** locally on **100,000 stratified rows** (`80,000 train / 20,000 test`, or full dataset with `--max-rows 0`).
- Validates telemetry (`delta_t > 0`, finite values), flags **Out-of-Distribution (OOD)** inputs when $|z| > 6.0$, and classifies vehicles into **Normal**, **Suspicious**, or **Malicious**.

### Module 4 — Explainable AI (XAI) Engine (TreeSHAP & Local LIME)
- Computes exact **TreeSHAP** signed feature attributions and **Local Perturbation LIME** sensitivity weights alongside plain-English diagnostic reasons, vehicle plates, prediction history, and an interpretability disclaimer.

### Module 5 — Configurable Dynamic Trust Management Engine (0–100)
- Runtime-configurable composite trust formula (`PUT /api/v1/trust/config`):
  $$T = 0.40\,D + 0.30\,H + 0.20\,C + 0.10\,X$$
  with exponential time decay ($w(t) = 0.5^{\Delta t / t_{1/2}}$), legitimate compliance rewards, uncertainty penalty caps, and an auditable trust history.
- Every live `/api/v1/prediction/analyze` response returns the exact backend `trust_score_before`, `trust_score`, and $\Delta\text{Trust} = \text{Trust}_{\text{after}} - \text{Trust}_{\text{before}}$ (`trust_delta`) directly from `TrustEngine`, rendered alongside `BEFORE / ΔTRUST / AFTER / STATUS` in the AI Model Lab.

### Module 6 — Cryptographic Emergency Authentication & Police Command
- Issues and verifies expiring **HMAC-SHA256** emergency tokens (`VNT1.<payload>.<hmac_sha256>`) using constant-time `hmac.compare_digest`. Rejects unverified sirens and logs reports to `/police-command`.

### Module 7 — Emergency Corridor & Detour Routing Solver (A\* & Dijkstra)
- NetworkX graph solver supporting **A\* Heuristic** and **Dijkstra** routing with ranked alternative corridors, distance/ETA estimates, and congestion weights around road blockages.

### Module 8 — Cross-Platform White & Orange Admin & Driver UI
- Responsive, overflow-safe Flutter 3 UI across Windows Desktop, Chrome Web, and Android phones (360dp+), with configurable backend URL (`--dart-define=API_BASE_URL=...`) and USB `adb reverse` support.

---

## 4. VeReMi Dataset & Local ML Training Pipeline (50,000–100,000+ Rows)

All dataset ingestion, feature engineering, training, and held-out evaluation run **directly inside this project**—no external Google Colab notebook is required.

### Supported Real VeReMi Datasets (Drop Any Into `dataset/`)

| Dataset Source | Scale | Format Handled Automatically |
| :--- | :---: | :--- |
| **Kaggle: VeReMi Extension Simple** ([Download](https://www.kaggle.com/datasets/shilpasayura/veremi-extension-simple)) | **3,194,808 rows** | Single-BSM (`posx`, `posy`, `spdx`, `spdy`, `sendTime`, `sender`, `class`/`Attack_type`) — auto-paired per vehicle in memory-safe chunks |
| **Zenodo: Preprocessed VeReMi CSV** ([Download](https://doi.org/10.5281/zenodo.14903687)) | **50,000+ rows** | Single-BSM (`pos_0`, `pos_1`, `spd_0`, `spd_1`, `rcvTime`, `AttackerType`) — auto-paired per vehicle |
| **GitHub: VeReMi Attack CSVs** ([Repo](https://github.com/aektasharma/Veremi-dataset-classification)) | Multi-attack CSVs | Pre-paired 2-consecutive BSM (`pos-x1..2`, `spd-x1..2`, `sendtime_1..2`, `AttackerType`) |

### 21 Engineered Kinematic Features
1. **Message 1 & 2 Kinematics:** `pos_x1`, `pos_y1`, `spd_x1`, `spd_y1`, `pos_x2`, `pos_y2`, `spd_x2`, `spd_y2`
2. **Speed & Time Delta:** `speed_mag1`, `speed_mag2`, `delta_t`
3. **Displacement & Velocity Deltas:** `delta_pos_x`, `delta_pos_y`, `delta_pos_magnitude`, `delta_spd_x`, `delta_spd_y`, `delta_spd_magnitude`
4. **Acceleration, Heading & Physics Residual:** `acceleration_magnitude`, `heading_angle1`, `heading_angle2`, `pos_residual`
5. **Target Label:** `is_malicious` (`0 = Normal`, `1 = Malicious`)

### Dataset Consistency & Stale-Metrics Freshness Guard
- **Two-File Flow (No Ambiguity):**
  - `dataset/veremi_extension_simple.csv` *(raw Kaggle input, 3.19M rows)* — placed in `dataset/` by the user and read in memory-safe `120k`-row chunks.
  - `dataset/veremi_dataset.csv` *(derived 21-feature engineered cache, default 100k stratified rows or full CSV via `--max-rows 0`)* — auto-generated and auto-rebuilt whenever a newer raw CSV/ZIP appears, and consumed consistently by local training (`preprocess.py`, `/dataset/train`), verification (`verify_ml_model.py`), and the AI Model Lab sample browser (`/dataset/summary`, `/dataset/samples`).
- **Stale-Metrics Prevention:** `/api/v1/prediction/model-info` compares `evaluation_metrics.json` timestamps and recorded raw source files against `best_model.joblib`, `scaler.pkl`, `dataset/veremi_dataset.csv`, and all raw files in `dataset/`. If any model or dataset file is newer than `evaluation_metrics.json`, stale metrics are **automatically hidden** (`metrics_verified: false`, `metrics_fresh: false`) with a clear retrain notice—never displayed as current verified results.

### Artifacts Generated by Local Training
- `dataset/veremi_dataset.csv` — Stratified engineered 21-feature dataset (gitignored so large CSVs never block `git push`).
- `backend/models/best_model.joblib` — Trained histogram XGBoost classifier (`n_estimators=150`, `max_depth=6`, `learning_rate=0.08`).
- `backend/models/scaler.pkl` — Fitted `StandardScaler` aligned to the exact 21-feature order.
- `backend/models/evaluation_metrics.json` — Timestamp-checked held-out test metrics (`Accuracy`, `Precision`, `Recall`, `F1-Score`, `ROC-AUC`, Confusion Matrix, raw source files, train/test counts, latency) displayed live in the Flutter **AI Model Lab**.

---

## 5. Simulation Deep Dive & User Interface

Switch effortlessly between the two primary simulation modes from the **top header mode switcher** (Desktop) or the **`···` Simulation menu** (Mobile)—the active mode stays highlighted in **TRAFFIX Orange (`#E45D3F`)**, and clicking **Reset (`↻`)** restarts whichever mode is currently active while preserving your chosen V2V radius.

### 5.1 Accident Prevention Mode (4-Way Chowk, Same-Lane V2V & Alternative Routes)

- **Map:** 4-Way signalized chowk (`240m × 170m`) with live cycling overhead gantry traffic lights (`6.5s` cycle + dilemma-zone safe-clear extension), zebra crosswalks, stop bars, 4 outer Alternative Bypass roads, **Police Station (NW)**, and **Rescue 1122 (SE)**.
- **Active Fleet (12 Moving Cars + 2 Stationed Emergency Units = 14 Vehicles):**
  - **North & South Main Roads:** `VEH-101` (N→S full corridor) & `VEH-205` (S→N opposite phase)
  - **East & West Main Roads:** `VEH-102` (E→W full corridor) & `VEH-206` (W→E opposite phase)
  - **All 4 Quadrant Loops (keeping every single road populated continuously):** `VEH-201` (NW), `VEH-202` (NE), `VEH-203` (SE), `VEH-204` (SW)
  - **Outer Bypasses & Dynamic Alternative Route Planners:** `VEH-103` (diverts to **North Alt Route**), `VEH-104` (diverts to **South Alt Route**), `VEH-207` (West Bypass), `VEH-208` (East Bypass)
  - **Standing in Station Bays:** `POL-601` at Police Station (NW) & `AMB-701` at Rescue 1122 (SE)
- **Live Behavior:** Nearby same-lane cars within `50m` dynamically connect and stream live distance/TTC V2V telemetry; converging vehicles trigger `LOW → MEDIUM → HIGH RISK` warnings and autonomous braking with wide visible spacing; `VEH-103` & `VEH-104` illuminate glowing animated emerald alternative routes (`↪ ALT ROUTE CHOSEN`).

### 5.2 Accident & Emergency Mode (10-Stage Smart Traffic & Emergency Response)

Runs the complete **10-stage smart intersection accident lifecycle** with **10 moving road vehicles** (`VEH-101`, `VIO-901`, `VEH-102`, `VEH-201..207`) + `POL-601` (Police Station) + `AMB-701` (Rescue 1122):

1. **Normal Signal Operation:** N→S is **GREEN** (`VEH-101` passes); E→W is **RED** (`VEH-102` approaches and stops behind stop bar); `POL-601` & `AMB-701` stand by in NW & SE bays.
2. **Red-Light Violation Detection (ANPR):** `VIO-901` (`LEA-9019`) crosses the E→W red stop bar at `64 km/h`; ANPR captures its plate and alerts Police Station.
3. **Automatic Accident Detection (OBB-SAT):** Deterministic collision between `VIO-901` and `VEH-101`; both freeze with impact flash and hazard boundary.
4. **Automatic Police Station Dispatch (NW):** Police Station roof LED updates (`REPORT RECEIVED` → `LEA-9019 – POLICE CUSTODY` → `FIR FILED – IN CUSTODY`); `POL-601` dispatches from NW bay.
5. **Rescue 1122 SOS Dispatch (SE):** Rescue 1122 roof LED updates (`SOS ALERT RECEIVED` → `ASSISTING VEH-101` → `RESCUE COMPLETE`); `AMB-701` dispatches from SE bay along a separate non-crossing route.
6. **Emergency Green Wave Signal Control:** Grants GREEN priority to dispatched emergency vehicles while holding conflicting axes RED.
7. **5-Minute Road Blockage Alert & Bypass Rerouting:** Starts live `05:00` countdown and diverts `VEH-201` & `VEH-202` clockwise onto the outer bypass ring (`Road Blocked 5m · Alt Route ↪`).
8. **Speed Reduction Warnings:** Approaching cars on all 4 main approaches (`VEH-203..206`) display `⚠ Incident Occurred · Slow Down ↓`, illuminate brake lights, and stop cleanly before the intersection.
9. **Overlap-Free Escort & Dual-Bay Parking:** `POL-601` escorts `VIO-901` into Police Station Bay 2; `AMB-701` transports `VEH-101` into Rescue 1122 Bay 2.
10. **Road Clearance & Traffic Restoration:** Warnings lift, blockage timer clears, normal traffic signals resume, and logs confirm **`ACCIDENT CLEARED – NORMAL TRAFFIC RESUMED`**.

### 5.3 White & Orange Desktop / Mobile UI & Pinch-to-Zoom Controls

- **Signature White + Warm Orange (`#E45D3F`) Theme:** Clean light dashboard across both Desktop (`>= 900px`) and Mobile (`< 900px`).
- **Desktop Workspace:**
  - **Top Header:** `TRAFFIX` brand mark, live **`V2V network active`** status pill, highlighted **`Accident Prevention Mode | Accident & Emergency Mode`** switcher, Pause/Reset, and `Simulation ▾` dropdown.
  - **Unobstructed Map Canvas:** Clean road map with zero floating status/legend clutter—only compact top-right camera buttons (`Follow/Fit`, `+`, `-`).
  - **Right-Side 3-Tab Panel (`Live status | Vehicles | Logs`):** Newest-first chronological message feeds with **`V2V | Alerts | Actions`** filters (no redundant `All` clutter), expandable vehicle telemetry/peer cards, and full System Timeline + `OBU` packet inspector.
  - **Bottom KPI Footer Bar:** `Total vehicles`, `V2V connections`, `Collision risk`, `Simulation time`, clickable **`V2V radius`** (`35m / 50m / 75m / 100m`), and live status banner.
- **Mobile Map-First Layout:** Minimal header (`← Intersection · TRAFFIX · V2V N · ···`), unobstructed map canvas, overflow-safe `DraggableScrollableSheet` summary card (`Risk`, `TTC`, `Vehicles · V2V links · Time`, `Messages | Vehicles | Logs` pills), and rounded `···` Simulation bottom sheet.
- **Multi-Touch & Pointer Zoom:** **Two-finger pinch-to-zoom** + 1/2-finger drag panning, **double-tap zoom** (`1.0× ↔ 2.0×`), and **mouse-wheel / trackpad scroll zoom**.

### 5.4 Additional Guided Security Demo Scenarios

Also available under **`Simulation ▾`** (Desktop) or **`··· → Scenarios`** (Mobile):
- **Calm Smart Traffic Corridor** (4-Road Smart Circle Hub)
- **Rear-Risk Autonomous Speed-Up (`↑`)**
- **Fake-Msg Roamer + Police Dispatch (`ROG-901`)**
- **Verified Ambulance Green Corridor (HMAC-SHA256 + A\*)**
- **Fake Emergency Siren Rejection**

---

## 6. Key Files — What Happens in Each File

| Layer | File Path | What Happens Inside |
| :--- | :--- | :--- |
| **Dataset Folder** | `dataset/README.md`<br>`dataset/veremi_dataset.csv` | Dedicated top-level VeReMi dataset directory holding raw downloaded CSVs/ZIPs (Kaggle 3.19M-row / Zenodo / GitHub) and the engineered 21-feature CSV. |
| **Local Dataset & Trainer** | `backend/app/services/ml/dataset_pipeline.py`<br>`backend/scripts/preprocess.py`<br>`backend/scripts/verify_ml_model.py` | Auto-discovers `.csv`/`.zip` inside `dataset/` (including `dataset/veremi_extension_simple.csv`), scans multi-million-row CSVs in memory-safe 120k chunks with single-class stratification guards, pairs consecutive BSMs into 21 kinematic features, trains fast histogram XGBoost + `StandardScaler` on 100k+ rows (or full 3.19M rows via `--max-rows 0`), and exports `best_model.joblib`, `scaler.pkl`, and `evaluation_metrics.json`. |
| **Backend ML & XAI API** | `backend/app/routes/predictions.py`<br>`backend/app/routes/explanations.py` | Serves `/dataset/summary`, `/dataset/samples`, `/dataset/train` (up to 5M rows / `0` = full CSV with live model hot-reload), `/analyze` (21-feature XGBoost, `±π`-wrapped heading checks & OOD `\|z\| > 6`), `/model-info`, `/history`, and TreeSHAP + Local LIME explanations. |
| **Backend Trust, Crypto & Routing** | `backend/app/routes/trust.py`<br>`backend/app/routes/emergency.py`<br>`backend/app/routes/routing.py` | Configurable 40/30/20/10 trust scoring + time decay, HMAC-SHA256 `VNT1` emergency token issuance/verification, and NetworkX A\*/Dijkstra detour routing. |
| **Simulation Models** | `frontend/lib/features/simulation/models/simulation_models.dart` | Defines `SimMapPreset` (`smart_traffic_intersection`, `four_way_v2v_chowk`, `four_road_circle`), `SimVehicle`, `ActiveV2VLink`, `SimCollisionMath.obbIntersects`, `LifecycleEventEntry`, `PoliceReport`, and `Rescue1122Alert`. |
| **Autonomous Physics & Risk** | `frontend/lib/features/simulation/services/autonomous_safety_controller.dart` | 20 Hz kinematic collision avoidance (`evaluate`) and vector CPA/TTC pair analysis (`analyzePairApproach`) with `LOW / MEDIUM / HIGH RISK`, acyclic right-of-way yielding, and wide visible stopping margins. |
| **Simulation Engine** | `frontend/lib/features/simulation/providers/simulation_provider.dart` | Drives 20 Hz simulation loop: same-lane nearby-only `50m` V2V connect/disconnect, live proximity BSMs, 12-car 4-way chowk Accident Prevention + dynamic Alternative Route replanning, 10-stage Accident & Emergency Mode, and mode-aware Reset. |
| **2D Map & V2V Painter** | `frontend/lib/features/simulation/widgets/city_map_painter.dart` | Dual `RepaintBoundary` painter rendering roads, 4-way chowk signals, crosswalks, corner RSUs, building roof LEDs, glowing animated emerald alternative routes, V2V radius rings, risk-coded V2V links, proportional vehicles (`6.8m × 3.3m`), and callout pills. |
| **Right Panel & Mobile Views** | `frontend/lib/features/simulation/widgets/incident_notification_popup.dart` | White & Orange 3-tab panel (`Live status \| Vehicles \| Logs`) with newest-first timestamp sorting, `V2V \| Alerts \| Actions` filters, expandable vehicle rows, and compact mobile sheet views. |
| **Map Screen & Zoom Controls** | `frontend/lib/features/driver/presentation/driver_map_screen.dart` | Responsive Desktop/Mobile screen with top-header mode switcher, bottom interactive `V2V radius` KPI, mobile pull-up `DraggableScrollableSheet` & `···` menu, plus two-finger pinch, double-tap, and scroll-wheel zoom. |
| **AI Model Lab & API Client** | `frontend/lib/features/admin/vehicles/presentation/ai_model_lab_screen.dart`<br>`frontend/lib/services/vanet_api_service.dart`<br>`frontend/lib/core/constants/api_endpoints.dart` | Connects Flutter directly to FastAPI `/dataset/summary`, `/dataset/samples`, and `/dataset/train` so users can load real VeReMi rows, train locally, and run live XGBoost + TreeSHAP/LIME inference. |
| **Automated Tests** | `frontend/test/vanet_simulation_test.dart`<br>`backend/tests/test_api.py` | Unit tests for OBB-SAT, cross-direction risk detection, autonomous braking, dynamic peer links, and FastAPI integration tests. |

---

## 7. Technology Stack

| Domain | Technologies |
| :--- | :--- |
| **Backend & API** | Python 3.12, FastAPI, Pydantic v2, Uvicorn, WebSockets |
| **Machine Learning & XAI** | XGBoost (`hist`), Scikit-Learn (`StandardScaler`), TreeSHAP, Local LIME, Joblib, Pandas, NumPy |
| **Dataset** | VeReMi Extension Simple (Kaggle 3.19M rows) / Preprocessed VeReMi (Zenodo / GitHub) — local `dataset/` pipeline |
| **Graph & Pathfinding** | NetworkX (A\* Heuristic & Dijkstra with ranked alternatives) |
| **Frontend & Simulation** | Flutter 3, Dart 3, Riverpod, GoRouter, CustomPainter (Dual `RepaintBoundary`), FL Chart |
| **Testing & Verification** | Pytest, HTTPX, Flutter Analyzer, Flutter Unit Tests |

---

## 8. REST & WebSocket API Reference

All REST endpoints are served under `/api/v1` (interactive Swagger UI at `http://127.0.0.1:8000/docs`):

| Category | Method | Endpoint | Description |
| :--- | :---: | :--- | :--- |
| **Diagnostics** | `GET` | `/api/v1/health` | Service health and runtime status |
| **Diagnostics** | `GET` | `/api/v1/analytics/overview` | Live fleet, alert, and incident metrics |
| **Fleet** | `GET` / `POST` | `/api/v1/vehicles/` | List connected fleet or register a vehicle |
| **Local Dataset** | `GET` | `/api/v1/prediction/dataset/summary` | Load `dataset/veremi_dataset.csv` & return row counts / class balance |
| **Local Dataset** | `GET` | `/api/v1/prediction/dataset/samples` | Browse real 21-feature VeReMi rows (`?limit=20&label=all\|normal\|malicious`) |
| **Local Training** | `POST` | `/api/v1/prediction/dataset/train` | Train XGBoost + `StandardScaler` locally on 100k+ rows & hot-reload model |
| **ML Inference** | `POST` | `/api/v1/prediction/analyze` | 21-feature VeReMi XGBoost + OOD (`\|z\| > 6`) + exact `trust_score_before` & `trust_delta` |
| **ML Metadata** | `GET` | `/api/v1/prediction/model-info` | Model inspection & freshness-checked held-out evaluation metrics (hides stale metrics) |
| **ML History** | `GET` | `/api/v1/prediction/history` | Prediction audit history |
| **Explainable AI** | `GET` | `/api/v1/xai/explanation/{id}` | TreeSHAP + Local LIME feature attributions & diagnostic rationale |
| **XAI History** | `GET` | `/api/v1/xai/history` | Historical XAI explanation logs |
| **Trust Engine** | `GET` / `PUT` | `/api/v1/trust/config` | View or update trust weights, decay half-life, and thresholds |
| **Trust Engine** | `GET` / `POST` | `/api/v1/trust/{id}` · `/update` | Vehicle trust score, 4-factor breakdown, and audit trail |
| **Emergency Auth** | `POST` | `/api/v1/emergency/register` · `/issue-token` · `/verify` | HMAC-SHA256 emergency credential registration & verification |
| **Routing** | `GET` / `POST` | `/api/v1/routing/recommend` · `/accidents/` | A\* / Dijkstra route recommendations & blockage detours |
| **Live Telemetry** | `WS` | `/ws/live` | Real-time simulation events broadcast |

---

## 9. Complete Commands — Dataset Training, Backend, Frontend, Mobile & Testing

### Prerequisites
- **Python 3.10+** (with `pip`)
- **Flutter 3.x SDK**
- Your VeReMi CSV/ZIP placed inside `c:\Users\Hp\OneDrive\Desktop\VANET\dataset\` (e.g., Kaggle `veremi_extension_simple.csv` — 3.19M rows).

### Step 1 — Install Backend Dependencies
```powershell
cd c:\Users\Hp\OneDrive\Desktop\VANET\backend
pip install -r requirements.txt
```

### Step 2 — Process Actual VeReMi Dataset & Train XGBoost Locally (100,000+ Rows)
```powershell
cd c:\Users\Hp\OneDrive\Desktop\VANET\backend

# Standard FYP Training: 100,000 stratified rows (80,000 train / 20,000 test)
python scripts/preprocess.py

# Optional — Train on 200,000 rows:
python scripts/preprocess.py --max-rows 200000

# Optional — Train on 100% of ALL rows in your CSV (no row cap):
python scripts/preprocess.py --max-rows 0

# Optional — Point to a specific CSV/ZIP file path explicitly:
python scripts/preprocess.py --dataset ..\dataset\veremi_extension_simple.csv
```
*Output:* Saves `dataset/veremi_dataset.csv`, `backend/models/best_model.joblib`, `backend/models/scaler.pkl`, and verified `backend/models/evaluation_metrics.json`.

### Step 3 — Verify Trained Model & Run Backend Tests
```powershell
cd c:\Users\Hp\OneDrive\Desktop\VANET\backend
python scripts/verify_ml_model.py
# Optional — re-verify directly against raw Kaggle CSV (auto-engineers all 21 features):
python scripts/verify_ml_model.py --dataset ..\dataset\veremi_extension_simple.csv
pytest tests/test_api.py -v
```

### Step 4 — Start the FastAPI Backend Server
```powershell
cd c:\Users\Hp\OneDrive\Desktop\VANET\backend
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```
- Swagger API Docs: `http://127.0.0.1:8000/docs`
- Health Check: `http://127.0.0.1:8000/api/v1/health`

### Step 5 — Run the Flutter Frontend (Desktop, Web, or Android Phone)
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
*(Inside the running app: open **AI Model Lab** and tap **`Load Dataset & Train Locally`** anytime to inspect real `dataset/veremi_dataset.csv` rows, retrain live, and view verified Accuracy/ROC-AUC metrics + TreeSHAP & LIME attributions.)*

### Step 6 — Frontend Static Analysis & Simulation Unit Tests
```powershell
cd c:\Users\Hp\OneDrive\Desktop\VANET\frontend
flutter analyze
flutter test test/vanet_simulation_test.dart
```

### Step 7 — Clean Git Push (Safe with Large Local Kaggle CSVs)
*(Large `dataset/*.csv` and `*.zip` files are automatically excluded by `.gitignore` so GitHub never blocks your push.)*
```powershell
cd c:\Users\Hp\OneDrive\Desktop\VANET
git status
git add .
git commit -m "feat: local VeReMi 100k+ dataset pipeline, 4-way chowk V2V & white-orange UI"
git pull origin main --rebase
git push origin main
```

---

## 10. Project Directory Structure

```text
VANET/
├── dataset/                   # Dedicated top-level VeReMi dataset folder
│   ├── README.md              # Dataset sources, 21-feature schema & local training instructions
│   ├── veremi_extension_simple.csv  # Raw Kaggle VeReMi Extension dataset (3.19M rows, gitignored)
│   └── veremi_dataset.csv     # Auto-generated 21-feature engineered CSV (gitignored)
├── backend/
│   ├── app/
│   │   ├── routes/            # FastAPI endpoints (predictions + dataset, xai, trust, emergency, routing, simulation, ws)
│   │   ├── services/
│   │   │   ├── ml/            # Local VeReMi loader, 21-feature engineer & histogram XGBoost trainer (dataset_pipeline.py)
│   │   │   ├── xai/           # TreeSHAP & Local LIME explanation generator
│   │   │   └── trust_engine.py# Configurable dynamic trust & exponential time-decay engine
│   │   └── security/          # HMAC-SHA256 VNT1 emergency authentication
│   ├── models/                # Trained XGBoost (best_model.joblib), StandardScaler (scaler.pkl) & evaluation_metrics.json
│   ├── scripts/               # Local dataset trainer (preprocess.py) & model verifier (verify_ml_model.py)
│   └── tests/                 # Pytest backend integration test suite
├── frontend/
│   ├── lib/
│   │   ├── core/              # White & Orange theme, GoRouter, responsive utils, API endpoints
│   │   ├── features/
│   │   │   ├── admin/         # Dashboard, AI Model Lab (Real VeReMi Loader), XAI, Trust, Emergency, Police Command, Reports
│   │   │   ├── driver/        # Driver OBU cockpit & White-Orange Desktop/Mobile Simulation Map Screen
│   │   │   └── simulation/    # Models, V2V + 10-Stage Provider, AutonomousSafetyController, Painter & 3-Tab Panel
│   │   └── services/          # FastAPI REST client (VanetApiService)
│   └── test/                  # Simulation, V2V & physics unit tests (vanet_simulation_test.dart)
├── docs/                      # Architecture & verification documentation
└── README.md
```

---

## 11. License

This project is licensed under the MIT License — see [LICENSE](LICENSE) for details.
