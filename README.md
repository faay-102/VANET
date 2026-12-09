# TRAFFIX: AI-Enabled VANET Security, Dynamic Trust Management, Explainable Misbehavior Detection & Smart Traffic Simulation System

[![Python](https://img.shields.io/badge/Python-3.12-3776AB?style=flat&logo=python&logoColor=white)](https://www.python.org/)
[![FastAPI](https://img.shields.io/badge/FastAPI-0.109+-009688?style=flat&logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com/)
[![React](https://img.shields.io/badge/React-18-61DAFB?style=flat&logo=react&logoColor=black)](https://react.dev/)
[![TypeScript](https://img.shields.io/badge/TypeScript-5.x-3178C6?style=flat&logo=typescript&logoColor=white)](https://www.typescriptlang.org/)
[![XGBoost](https://img.shields.io/badge/XGBoost-2.0+-EB5424?style=flat&logoColor=white)](https://xgboost.readthedocs.io/)
[![SHAP](https://img.shields.io/badge/SHAP-TreeExplainer-FF6F00?style=flat&logoColor=white)](https://shap.readthedocs.io/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

---

## Project Overview

**TRAFFIX** is an end-to-end **AI-Enabled Vehicular Ad Hoc Network (VANET)** security and traffic intelligence platform combining a **Python FastAPI + SQLite + XGBoost/XAI backend** with a **React 18 + TypeScript + Vite + Tailwind CSS web frontend**. It integrates machine-learning misbehavior detection, TreeSHAP & Local LIME explainability, configurable 4-factor dynamic trust management, HMAC-SHA256 cryptographic emergency authentication, A\*/Dijkstra detour routing with strict blocked-road exclusion, and an interactive 20 Hz **V2V Simulator** with autonomous collision prevention, 10-stage emergency response, live WebSocket synchronization, and printable FIR/XAI reporting.

> **Backend & Simulation Scope Note:** All authentication, analytics KPIs, XGBoost misbehavior predictions, holdout benchmarks, TreeSHAP/LIME explanations, dynamic trust scores/configs, road network topology, A\*/Dijkstra routing, emergency tokens, and police dossiers are served **exclusively from the live FastAPI backend** with zero hardcoded/mock fallback values. Vehicle movement, radio-range V2V exchanges, traffic signals, and OBB-SAT crash detection run in a **20 Hz software-simulated VANET environment** that syncs live accidents, police dispatches, and alerts to FastAPI.

---

## Core System Modules

TRAFFIX is organized into **7 modular subsystems**:

### 1. ML Misbehavior Detection Engine (XGBoost + OOD Guard + Benchmarks)
- Evaluates 21 consecutive-BSM kinematic features with a trained histogram **XGBoost (`tree_method="hist"`)** classifier and `StandardScaler` trained on the Kaggle VeReMi dataset.
- Validates telemetry (`delta_t > 0`, finite values), flags **Out-of-Distribution (OOD)** inputs when $|z| > 6.0$, verifies `/model-info` evaluation metrics freshness, serves baseline holdout comparisons & confusion matrices (`/prediction/benchmarks`), and supports up to 20-row **Batch CSV Telemetry Screening**.

### 2. Explainable AI (XAI) Engine (TreeSHAP & Local LIME)
- Computes exact **TreeSHAP** signed feature attributions and **Local Perturbation LIME** (`+0.1σ`) sensitivity weights per prediction alongside plain-English diagnostic rationales, SHAP ↔ LIME top-5 agreement scores, one-click live XAI audit, and CSV/PDF export.

### 3. Configurable Dynamic Trust Management Engine (0–100 & Exact ΔTrust)
- Runtime-configurable composite trust formula (`PUT /api/v1/trust/config`):
  $$T = 0.40\,D + 0.30\,H + 0.20\,C + 0.10\,X$$
  combining Direct Observation ($D$), Historical Behavior with exponential time decay ($H$, $w(t) = 0.5^{\Delta t / t_{1/2}}$), Communication Consistency ($C$), and XAI Severity ($X$), with compliance recovery, uncertainty penalty caps, and an auditable trust history.
- Every live `/api/v1/prediction/analyze` response returns exact `trust_score_before`, `trust_score`, and `trust_delta`.

### 4. Cryptographic Emergency Authentication (HMAC-SHA256) & Police Command
- Issues and verifies expiring **HMAC-SHA256** emergency credentials (`VNT1.<payload>.<hmac_sha256>`) using constant-time `hmac.compare_digest`. Rejects forged sirens, logs violation dossiers to Police Command, supports live case-status workflows (`DISPATCHED → INVESTIGATING → FIR_FILED → RESOLVED`), and generates printable single-case FIR & fleet CSV/PDF reports.

### 5. Emergency Corridor & Detour Routing Solver (A\* & Dijkstra)
- NetworkX weighted urban road graph (`A` Police HQ through `F` General Hospital, weighted `40%` distance / `40%` congestion / `20%` risk) supporting **A\* Heuristic** and **Dijkstra** shortest-path routing with iterative single-edge removal for ranked backup corridors.
- Physically removes all `BLOCKED` road segments prior to graph traversal (`_build_open_graph`), guaranteeing routes never cross closed roads and cleanly reporting when all paths between source and destination are blocked.

### 6. Software-Simulated 20 Hz V2V Simulator & Autonomous Safety Controller
- **Dynamic Short-Range V2V Mesh:** Dynamically links vehicles within a selectable radio radius (`35m / 50m / 75m / 100m`, sorted closest-first) with animated broadcast waves, audio alerts, live WebSocket `/ws/live` telemetry sync, and distance/TTC labels.
- **Collision-Free Traffic Physics:** Vector CPA/TTC threat scoring (`LOW / MEDIUM / HIGH RISK`), same-lane IDM headway braking, main-avenue priority over bypass crossers, 1.2s anti-stall clearance, one-way clockwise outer arterial ring roads, emerald inner bypasses, and metric `4.6m × 2.0m` OBB-SAT collision detection.
- **Two Modes:** **Accident Prevention Mode** (16 vehicles + attack triggers: `Fake Roamer`, `Fake Siren`, `Rumor`) and **Accident & Emergency Mode** (selectable accident zones, ANPR capture, automatic `POL-601` & `AMB-701` dispatch, Emergency Green Wave, 5-minute blockage rerouting, escort & road clearance).

### 7. Sidebar-Free Hub-and-Spoke React + TypeScript Web Platform
- Clean, zoom-safe responsive web UI featuring a **custom vector SVG TRAFFIX logo**, a **Dashboard-only top header** (logo left, 2-color **`TRAFFIX`** center, notifications bell & account menu right), unified **White + Slate + Sunset Orange (`#F97316`)** Bento module cards, and an automatic circular **`←`** Back arrow on every inner screen:
  - **Admin Dashboard (7 Modules):** `V2V Simulator`, `AI Model Lab`, `XAI Explanations`, `Dynamic Trust`, `Emergency & Routing`, `Police & Reports`, `Driver OBU View`.
  - **Driver Dashboard (7 Modules):** `V2V Simulator`, `My Vehicle OBU`, `Nearby Vehicles & Radar`, `Hazards & Accidents`, `Safe Route Planner`, `Driver AI & XAI`, `Trip & Event History`.

---

## System Architecture

```text
┌────────────────────────────────────────────────────────────────────────────┐
│             REACT 18 + TYPESCRIPT + VITE + TAILWIND WEB APP                │
│  ┌────────────────────────────────┐  ┌──────────────────────────────────┐  │
│  │ Admin Dashboard Hub (7 Cards)  │  │ Driver Dashboard Hub (7 Cards)   │  │
│  │ • V2V Simulator (Prev / Emerg) │  │ • V2V Simulator (20 Hz Canvas)   │  │
│  │ • AI Model Lab & Benchmarks    │  │ • My Vehicle OBU Telemetry       │  │
│  │ • TreeSHAP & LIME XAI Center   │  │ • Nearby Vehicles & Live Radar   │  │
│  │ • Dynamic Trust Configurator   │  │ • Hazards & Accident Alerts      │  │
│  │ • Emergency Auth & Routing     │  │ • Safe Route Planner (A*/Dijk.)  │  │
│  │ • Police Command & FIR Export  │  │ • Driver AI & XAI Inspector      │  │
│  │ • Driver OBU View              │  │ • Trip & V2V Event History       │  │
│  └──────────────┬─────────────────┘  └────────────────┬─────────────────┘  │
│                 └──────────────────┬──────────────────┘                    │
│   Dashboard-Only Header · Back Navigation · HTML5 Canvas · Recharts · WS   │
└────────────────────────────────────┼───────────────────────────────────────┘
                                     │ REST (/api/v1/*) + WebSocket (/ws/live)
┌────────────────────────────────────▼───────────────────────────────────────┐
│                      PYTHON FASTAPI + SQLITE BACKEND                       │
│  • PBKDF2 + HS256 JWT Auth & RBAC (/auth/login, /register, /me)            │
│  • ML Misbehavior & Benchmarks (/prediction/analyze, /model-info, /dataset)│
│  • Explainable AI (/xai/explanation/{id}, /xai/history) — TreeSHAP & LIME  │
│  • Dynamic Trust Engine (/trust/config, /ranking, /{id})                   │
│  • Cryptographic Emergency Auth (/emergency/register, /issue-token,/verify)│
│  • Detour Routing (/routing/network, /recommend, /accidents) — A*/Dijkstra │
│  • Analytics, Security Reports & Police Case Sync (/analytics, /simulation)│
└────────────────────────────────────────────────────────────────────────────┘
```

---

## Key Files — What Happens in Each File

| Layer | File Path | What Happens Inside |
| :--- | :--- | :--- |
| **AI Modeling & XAI** | `ai/dataset_pipeline.py`<br>`ai/preprocess.py`<br>`ai/verify_ml_model.py`<br>`ai/xai/` | VeReMi 21-feature engineering, histogram XGBoost + `StandardScaler` training (`ai/models/`), holdout benchmark metrics (`extra_evaluation.json`), and TreeSHAP/LIME explanation generators. |
| **Backend Auth & Core API** | `backend/app/routes/auth.py`<br>`backend/app/routes/analytics.py`<br>`backend/app/routes/reports.py` | PBKDF2 + HS256 JWT authentication, Admin/Driver RBAC, SQLite persistence, dashboard KPIs, and fleet security reports. |
| **Backend ML & XAI API** | `backend/app/routes/predictions.py`<br>`backend/app/routes/explanations.py` | Serves `/analyze` (21-feature XGBoost, OOD `\|z\| > 6`, exact `trust_score_before` & `trust_delta`), `/benchmarks`, Kaggle VeReMi sample browsing, `/model-info`, and TreeSHAP + Local LIME explanations. |
| **Backend Trust, Crypto & Routing** | `backend/app/routes/trust.py`<br>`backend/app/routes/emergency.py`<br>`backend/app/routes/routing.py`<br>`backend/app/services/routing/route_optimizer.py`<br>`backend/app/routes/simulation.py` | Configurable 40/30/20/10 trust scoring + decay, HMAC-SHA256 `VNT1` emergency token signing/verification, NetworkX A\*/Dijkstra detour routing with strict blocked-edge removal (`_build_open_graph`), and police case workflow updates. |
| **Frontend API & Auth** | `frontend/src/api/client.ts`<br>`frontend/src/context/AuthContext.tsx`<br>`frontend/src/types/vanet.ts` | Typed REST client for all `/api/v1/*` endpoints, JWT session management, RBAC guards, and strict TypeScript schemas. |
| **Frontend Layout & Branding** | `frontend/src/components/Layout.tsx`<br>`frontend/src/components/TraffixLogo.tsx`<br>`frontend/public/logo.svg` | Sidebar-free hub layout with Dashboard-only header (custom SVG logo, 2-color TRAFFIX wordmark, notifications bell & account menu) and icon-only `←` Back arrow on every inner page. |
| **Frontend V2V Simulator** | `frontend/src/context/SimulationContext.tsx`<br>`frontend/src/components/IntersectionCanvas.tsx`<br>`frontend/src/pages/SimulationPage.tsx`<br>`frontend/src/utils/soundEffects.ts` | 20 Hz simulation loop (CPA/TTC braking, OBB-SAT collisions, outer arterial rings, 10-stage emergency lifecycle, WS sync & sound alerts), Day/Night HTML5 2D canvas, pan/zoom, click-to-inspect, and 3-tab telemetry panel. |
| **Dashboard & Admin Pages** | `frontend/src/pages/DashboardPage.tsx`<br>`frontend/src/pages/AiModelLabPage.tsx`<br>`frontend/src/pages/XaiCenterPage.tsx`<br>`frontend/src/pages/TrustManagementPage.tsx`<br>`frontend/src/pages/EmergencyRoutingPage.tsx`<br>`frontend/src/pages/PoliceCommandPage.tsx`<br>`frontend/src/utils/exportReports.ts` | Role-aware Dashboard Hub, XGBoost + benchmarks + batch CSV lab, TreeSHAP/LIME audit center, 4-factor trust configurator, clickable `A`–`F` SVG road graph, and Police Command with FIR CSV/PDF export. |
| **Driver Pages** | `frontend/src/pages/DriverCockpitPage.tsx`<br>`frontend/src/pages/DriverNearbyPage.tsx`<br>`frontend/src/pages/DriverHazardsPage.tsx`<br>`frontend/src/pages/DriverXaiPage.tsx`<br>`frontend/src/pages/DriverHistoryPage.tsx` | Complete Driver OBU suite: live kinematics & 4-factor trust trend, circular situational radar, active collision & rogue alerts, Driver SHAP/LIME inspector, Safe Route Planner, and searchable event history. |
| **Automated Tests** | `backend/tests/test_api.py` | Pytest FastAPI integration suite covering auth, XGBoost + OOD, TreeSHAP/LIME, dynamic trust deltas, HMAC-SHA256 verification, and A\*/Dijkstra routing. |

---

## Technology Stack

| Domain | Technologies |
| :--- | :--- |
| **Backend & API** | Python 3.12, FastAPI, Pydantic v2, SQLite, Uvicorn, WebSockets |
| **Machine Learning & XAI** | XGBoost (`hist`), Scikit-Learn (`StandardScaler`), TreeSHAP, Local LIME, Joblib, Pandas, NumPy |
| **Graph & Pathfinding** | NetworkX (A\* Heuristic & Dijkstra with ranked backup corridors & strict blockage filtering) |
| **Frontend & Simulation** | React 18, TypeScript 5, Vite 5, Tailwind CSS, React Router 6, Recharts, Lucide Icons, HTML5 2D Canvas |
| **Testing & Verification** | Pytest, HTTPX, TypeScript Compiler (`tsc --noEmit`), Vite Build |

---

## REST & WebSocket API Reference

All REST endpoints are served under `/api/v1` (interactive Swagger UI at `http://127.0.0.1:8000/docs`):

| Category | Method | Endpoint | Description |
| :--- | :---: | :--- | :--- |
| **Auth** | `POST` / `GET` | `/api/v1/auth/login` · `/register` · `/me` | PBKDF2 + HS256 JWT authentication & RBAC session check |
| **Diagnostics** | `GET` | `/api/v1/health` · `/analytics/dashboard` | Service health and live fleet/alert/dispatch KPIs |
| **Reports** | `GET` | `/api/v1/reports/security` | Attack distribution & fleet trust statistics |
| **Fleet** | `GET` / `POST` | `/api/v1/vehicles/` | List connected fleet or register a vehicle |
| **ML Inference** | `POST` | `/api/v1/prediction/analyze` | 21-feature XGBoost + OOD (`\|z\| > 6`) + exact `trust_score_before` & `trust_delta` |
| **ML Metadata** | `GET` / `POST` | `/api/v1/prediction/model-info` · `/benchmarks` · `/dataset/samples` · `/dataset/train` | Model inspection, baseline benchmarks, Kaggle VeReMi browser & local retraining |
| **Explainable AI** | `GET` | `/api/v1/xai/explanation/{id}` · `/xai/history` | TreeSHAP + Local LIME feature attributions & diagnostic rationale |
| **Trust Engine** | `GET` / `PUT` | `/api/v1/trust/config` · `/ranking` · `/{id}` | Configure trust weights/decay, view rankings & vehicle audit trail |
| **Emergency Auth** | `GET` / `POST` | `/api/v1/emergency/vehicles` · `/register` · `/issue-token` · `/verify` | HMAC-SHA256 emergency credential registration & verification |
| **Routing** | `GET` / `POST` | `/api/v1/routing/network` · `/recommend` · `/accidents/` | Road graph topology (`A`–`F`), A\*/Dijkstra routing & blockage detours |
| **Simulation Sync** | `GET` / `POST` / `PATCH` | `/api/v1/simulation/police-reports` · `/police-report` · `/police-report/{id}/status` · `/accident-report` | Persist & update police dossiers and accident alerts |
| **Live Telemetry** | `WS` | `/ws/live` | Real-time simulation event stream |

---

## Complete Setup & Run Commands

### Prerequisites
- **Python 3.10+** (with `pip`)
- **Node.js 18+** (with `npm`)

### Step 1 — Install Backend Dependencies & Run Tests
```powershell
cd C:\Users\Hp\OneDrive\Desktop\VANET\backend
pip install -r requirements.txt
pytest tests/test_api.py -v
```

### Step 2 — Start the FastAPI Backend Server (Terminal 1)
```powershell
cd C:\Users\Hp\OneDrive\Desktop\VANET\backend
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```
- Swagger API Docs: `http://127.0.0.1:8000/docs`
- Health Check: `http://127.0.0.1:8000/api/v1/health`

### Step 3 — Start the React + Vite Frontend (Terminal 2)
```powershell
cd C:\Users\Hp\OneDrive\Desktop\VANET\frontend
npm install
npm run dev
```
- Web App: `http://localhost:5173` (Vite proxies `/api` and `/ws` directly to `http://127.0.0.1:8000`).

### Step 4 — Frontend Type-Check & Production Build
```powershell
cd C:\Users\Hp\OneDrive\Desktop\VANET\frontend
npm run typecheck
npm run build
```

---

## Project Directory Structure

```text
VANET/
├── ai/                            # AI modeling, training & XAI module
│   ├── config.py                  # Central model & XAI configuration
│   ├── dataset_pipeline.py        # 21-feature engineering, XGBoost trainer & freshness guard
│   ├── preprocess.py              # Local preprocessing & training CLI
│   ├── verify_ml_model.py         # Model, scaler & TreeSHAP verifier
│   ├── models/                    # Trained XGBoost, StandardScaler, evaluation_metrics.json & extra_evaluation.json
│   └── xai/                       # TreeSHAP & Local LIME semantic interpretation
├── backend/
│   ├── app/
│   │   ├── routes/                # FastAPI endpoints (auth, predictions, xai, trust, emergency, routing, simulation, reports, analytics)
│   │   ├── services/              # Dynamic trust engine, A*/Dijkstra routing solver & event services
│   │   └── core/                  # Config, PBKDF2/JWT auth & HMAC-SHA256 VNT1 security
│   └── tests/                     # Pytest backend integration test suite
├── frontend/
│   ├── public/                    # Custom SVG favicon (logo.svg)
│   ├── src/
│   │   ├── api/                   # Typed FastAPI REST client (client.ts)
│   │   ├── components/            # Layout (Dashboard-only header & Back arrow), TraffixLogo & IntersectionCanvas
│   │   ├── context/               # AuthContext (JWT + RBAC) & SimulationContext (V2V physics, WS sync & 10-stage emergency)
│   │   ├── pages/                 # Dashboard Hub, LoginPage, Admin (7 modules) & Driver (7 modules)
│   │   ├── utils/                 # CSV/PDF FIR report exporter & Web Audio alert sounds
│   │   └── types/                 # Shared TypeScript interfaces matching FastAPI schemas
│   ├── package.json
│   ├── vite.config.ts
│   └── README.md
└── README.md
```

---

## License

This project is licensed under the MIT License — see [LICENSE](LICENSE) for details.
