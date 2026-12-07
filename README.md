# TRAFFIX: AI-Enabled VANET Cybersecurity, Dynamic Trust Management, Explainable Misbehavior Detection & Smart Traffic Simulation System

[![Python](https://img.shields.io/badge/Python-3.12-3776AB?style=flat&logo=python&logoColor=white)](https://www.python.org/)
[![FastAPI](https://img.shields.io/badge/FastAPI-0.109+-009688?style=flat&logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com/)
[![React](https://img.shields.io/badge/React-18-61DAFB?style=flat&logo=react&logoColor=black)](https://react.dev/)
[![TypeScript](https://img.shields.io/badge/TypeScript-5.x-3178C6?style=flat&logo=typescript&logoColor=white)](https://www.typescriptlang.org/)
[![XGBoost](https://img.shields.io/badge/XGBoost-2.0+-EB5424?style=flat&logoColor=white)](https://xgboost.readthedocs.io/)
[![SHAP](https://img.shields.io/badge/SHAP-TreeExplainer-FF6F00?style=flat&logoColor=white)](https://shap.readthedocs.io/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

---

## Project Overview

**TRAFFIX** is an end-to-end **AI-Enabled Vehicular Ad Hoc Network (VANET)** cybersecurity and traffic intelligence platform combining a **Python FastAPI + SQLite + XGBoost/XAI backend** with a **React 18 + TypeScript + Vite + Tailwind CSS web frontend**. It integrates machine-learning misbehavior detection, TreeSHAP & Local LIME explainability, configurable 4-factor dynamic trust management, HMAC-SHA256 cryptographic emergency authentication, A\*/Dijkstra detour routing, and an interactive 20 Hz **V2V Simulator** with autonomous collision prevention and 10-stage emergency response.

> **Backend & Simulation Scope Note:** All authentication, analytics KPIs, XGBoost misbehavior predictions, TreeSHAP/LIME explanations, dynamic trust scores/configs, road network topology, A\*/Dijkstra routing, emergency tokens, and police dossiers are served **exclusively from the live FastAPI backend** (no offline mock/surrogate data). Vehicle movement, radio-range V2V exchanges, traffic signals, and OBB-SAT crash detection run in a **20 Hz software-simulated VANET environment** and automatically persist accidents and police dispatches to FastAPI.

---

## Core System Modules

TRAFFIX is organized into **7 modular subsystems**:

### 1. ML Misbehavior Detection Engine (XGBoost + OOD Guard)
- Evaluates 21 consecutive-BSM kinematic features with a trained histogram **XGBoost (`tree_method="hist"`)** classifier and `StandardScaler` trained on the Kaggle VeReMi dataset.
- Validates telemetry (`delta_t > 0`, finite values), flags **Out-of-Distribution (OOD)** inputs when $|z| > 6.0$, verifies `/model-info` evaluation metrics freshness, and classifies vehicles into **Normal**, **Suspicious**, or **Malicious**.

### 2. Explainable AI (XAI) Engine (TreeSHAP & Local LIME)
- Computes exact **TreeSHAP** signed feature attributions and **Local Perturbation LIME** (`+0.1σ`) sensitivity weights per prediction alongside plain-English diagnostic rationales, vehicle plates, persisted history, and an interpretability disclaimer.

### 3. Configurable Dynamic Trust Management Engine (0–100 & Exact ΔTrust)
- Runtime-configurable composite trust formula (`PUT /api/v1/trust/config`):
  $$T = 0.40\,D + 0.30\,H + 0.20\,C + 0.10\,X$$
  combining Direct Observation ($D$), Historical Behavior with exponential time decay ($H$, $w(t) = 0.5^{\Delta t / t_{1/2}}$), Communication Consistency ($C$), and XAI Severity ($X$), with compliance recovery, uncertainty penalty caps, and a full audit log.
- Every live `/api/v1/prediction/analyze` response returns exact `trust_score_before`, `trust_score`, and `trust_delta`.

### 4. Cryptographic Emergency Authentication (HMAC-SHA256) & Police Command
- Issues and verifies expiring **HMAC-SHA256** emergency credentials (`VNT1.<payload>.<hmac_sha256>`) using constant-time `hmac.compare_digest`. Rejects forged sirens and logs violation dossiers to the Police Command center.

### 5. Emergency Corridor & Detour Routing Solver (A\* & Dijkstra)
- NetworkX weighted urban road graph (`A` Police HQ through `F` General Hospital, weighted `40%` distance / `40%` congestion / `20%` risk) supporting **A\* Heuristic** and **Dijkstra** shortest-path routing with iterative single-edge removal for ranked alternative detours around blocked roads.

### 6. Software-Simulated 20 Hz V2V Simulator & Autonomous Safety Controller
- **Dynamic Short-Range V2V Mesh:** Dynamically links vehicles within a selectable radio radius (`35m / 50m / 75m / 100m`, sorted closest-first) with animated broadcast waves and live distance/TTC indicators.
- **Collision-Free Traffic Physics:** Vector CPA/TTC threat scoring (`LOW / MEDIUM / HIGH RISK`), same-lane IDM headway braking, main-avenue priority over bypass crossers, 1.2s anti-stall clearance, one-way clockwise outer arterial ring roads, glowing emerald inner bypasses, and metric `4.6m × 2.0m` OBB-SAT collision detection.
- **Two Dedicated Modes:**
  1. **Accident Prevention Mode:** 16 active vehicles continuously flowing across main avenues, outer city rings, and emerald bypasses with live V2V warnings, autonomous braking, and attack injection (`Fake Roamer`, `Fake Siren`, `Rumor`).
  2. **Accident & Emergency Mode (10-Stage Lifecycle):** Red-light violation ANPR capture (`VIO-901`) → OBB-SAT collision with `VEH-101` → automatic Police (`POL-601`, NW Bay 1) & Rescue 1122 (`AMB-701`, SE Bay 1) dispatch → Emergency Green Wave → 5-minute road blockage rerouting → escort into Bay 2 → full road clearance.

### 7. Role-Based React + TypeScript Web Platform (Admin & Driver Portals)
- Clean **Dark Slate Charcoal Sidebar + White Workspace + Sunset Orange (`#F97316`)** UI with strict RBAC and single-active navigation:
  - **Admin Portal (8 Screens):** `Command Hub`, `V2V Simulator`, `AI Model Lab`, `XAI Explanations`, `Dynamic Trust`, `Emergency & Routing`, `Police & Reports`, `Driver OBU View`.
  - **Driver Portal (7 Screens):** `V2V Simulator`, `My Vehicle OBU`, `Nearby Vehicles & Radar`, `Hazards & Accidents`, `Safe Route Planner`, `Driver AI & XAI`, `Trip & Event History`.

---

## System Architecture

```text
┌────────────────────────────────────────────────────────────────────────────┐
│             REACT 18 + TYPESCRIPT + VITE + TAILWIND WEB APP                │
│  ┌────────────────────────────────┐  ┌──────────────────────────────────┐  │
│  │ Admin Smart-City Command Hub   │  │ Driver In-Vehicle OBU Portal     │  │
│  │ • Command Hub (Backend KPIs)   │  │ • V2V Simulator (20 Hz Canvas)   │  │
│  │ • V2V Simulator (Prev / Emerg) │  │ • My Vehicle OBU Telemetry       │  │
│  │ • AI Model Lab (XGBoost + XAI) │  │ • Nearby Vehicles & Live Radar   │  │
│  │ • TreeSHAP & LIME XAI Center   │  │ • Hazards & Accident Alerts      │  │
│  │ • Dynamic Trust Configurator   │  │ • Safe Route Planner (A*/Dijk.)  │  │
│  │ • Emergency Auth & Routing     │  │ • Driver AI & XAI Inspector      │  │
│  │ • Police Command & Reports     │  │ • Trip & V2V Event History       │  │
│  └──────────────┬─────────────────┘  └────────────────┬─────────────────┘  │
│                 └──────────────────┬──────────────────┘                    │
│     React Context · HTML5 2D Canvas · Recharts · CPA/TTC & OBB-SAT Engine  │
└────────────────────────────────────┼───────────────────────────────────────┘
                                     │ REST (/api/v1/*) + WebSocket (/ws/live)
┌────────────────────────────────────▼───────────────────────────────────────┐
│                      PYTHON FASTAPI + SQLITE BACKEND                       │
│  • PBKDF2 + HS256 JWT Auth & RBAC (/auth/login, /register, /me)            │
│  • ML Misbehavior Detection (/prediction/analyze, /model-info, /dataset/*) │
│  • Explainable AI (/xai/explanation/{id}, /xai/history) — TreeSHAP & LIME  │
│  • Dynamic Trust Engine (/trust/config, /ranking, /{id})                   │
│  • Cryptographic Emergency Auth (/emergency/register, /issue-token,/verify)│
│  • Detour Routing (/routing/network, /recommend, /accidents) — A*/Dijkstra │
│  • Analytics, Security Reports & Simulation Sync (/analytics, /simulation) │
└────────────────────────────────────────────────────────────────────────────┘
```

---

## Key Files — What Happens in Each File

| Layer | File Path | What Happens Inside |
| :--- | :--- | :--- |
| **AI Modeling & XAI** | `ai/dataset_pipeline.py`<br>`ai/preprocess.py`<br>`ai/verify_ml_model.py`<br>`ai/xai/` | VeReMi 21-feature engineering, histogram XGBoost + `StandardScaler` training (`ai/models/`), metric freshness guard, and TreeSHAP/LIME explanation generators. |
| **Backend Auth & Core API** | `backend/app/routes/auth.py`<br>`backend/app/routes/analytics.py`<br>`backend/app/routes/reports.py` | PBKDF2 + HS256 JWT authentication, Admin/Driver RBAC, SQLite persistence, dashboard KPIs, and fleet security reports. |
| **Backend ML & XAI API** | `backend/app/routes/predictions.py`<br>`backend/app/routes/explanations.py` | Serves `/analyze` (21-feature XGBoost, OOD `\|z\| > 6`, exact `trust_score_before` & `trust_delta`), Kaggle VeReMi sample browsing, `/model-info`, and TreeSHAP + Local LIME explanations. |
| **Backend Trust, Crypto & Routing** | `backend/app/routes/trust.py`<br>`backend/app/routes/emergency.py`<br>`backend/app/routes/routing.py`<br>`backend/app/routes/simulation.py` | Configurable 40/30/20/10 trust scoring + decay, HMAC-SHA256 `VNT1` emergency token signing/verification, NetworkX A\*/Dijkstra detour routing (`A`–`F`), and accident/police report persistence. |
| **Frontend API & Auth** | `frontend/src/api/client.ts`<br>`frontend/src/context/AuthContext.tsx`<br>`frontend/src/types/vanet.ts` | Typed REST client for all `/api/v1/*` endpoints, JWT session management, RBAC guards, and strict TypeScript schemas. |
| **Frontend V2V Simulator** | `frontend/src/context/SimulationContext.tsx`<br>`frontend/src/components/IntersectionCanvas.tsx`<br>`frontend/src/pages/SimulationPage.tsx` | 20 Hz simulation loop (CPA/TTC braking, OBB-SAT collisions, outer arterial rings, 10-stage emergency lifecycle), Day/Night HTML5 2D canvas, pan/zoom, click-to-inspect, and 3-tab telemetry panel. |
| **Admin Pages** | `frontend/src/pages/DashboardPage.tsx`<br>`frontend/src/pages/AiModelLabPage.tsx`<br>`frontend/src/pages/XaiCenterPage.tsx`<br>`frontend/src/pages/TrustManagementPage.tsx`<br>`frontend/src/pages/EmergencyRoutingPage.tsx`<br>`frontend/src/pages/PoliceCommandPage.tsx` | Full Admin suite backed by live FastAPI endpoints with interactive Recharts TreeSHAP/LIME charts, clickable `A`–`F` SVG road graph, trust weight sliders, and police violation tables. |
| **Driver Pages** | `frontend/src/pages/DriverCockpitPage.tsx`<br>`frontend/src/pages/DriverNearbyPage.tsx`<br>`frontend/src/pages/DriverHazardsPage.tsx`<br>`frontend/src/pages/DriverXaiPage.tsx`<br>`frontend/src/pages/DriverHistoryPage.tsx` | Complete Driver OBU suite: live kinematics & 4-factor trust, circular situational radar, active collision & rogue alerts, Driver SHAP/LIME inspector, Safe Route Planner, and searchable event history. |
| **Automated Tests** | `backend/tests/test_api.py` | Pytest FastAPI integration suite covering auth, XGBoost + OOD, TreeSHAP/LIME, dynamic trust deltas, HMAC-SHA256 verification, and A\*/Dijkstra routing. |

---

## Technology Stack

| Domain | Technologies |
| :--- | :--- |
| **Backend & API** | Python 3.12, FastAPI, Pydantic v2, SQLite, Uvicorn, WebSockets |
| **Machine Learning & XAI** | XGBoost (`hist`), Scikit-Learn (`StandardScaler`), TreeSHAP, Local LIME, Joblib, Pandas, NumPy |
| **Graph & Pathfinding** | NetworkX (A\* Heuristic & Dijkstra with ranked backup corridors) |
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
| **ML Dataset** | `GET` / `POST` | `/api/v1/prediction/model-info` · `/dataset/samples` · `/dataset/train` | Model inspection, Kaggle VeReMi sample browser & local retraining |
| **Explainable AI** | `GET` | `/api/v1/xai/explanation/{id}` · `/xai/history` | TreeSHAP + Local LIME feature attributions & diagnostic rationale |
| **Trust Engine** | `GET` / `PUT` | `/api/v1/trust/config` · `/ranking` · `/{id}` | Configure trust weights/decay, view rankings & vehicle audit trail |
| **Emergency Auth** | `GET` / `POST` | `/api/v1/emergency/vehicles` · `/register` · `/issue-token` · `/verify` | HMAC-SHA256 emergency credential registration & verification |
| **Routing** | `GET` / `POST` | `/api/v1/routing/network` · `/recommend` · `/accidents/` | Road graph topology (`A`–`F`), A\*/Dijkstra routing & blockage detours |
| **Simulation Sync** | `GET` / `POST` | `/api/v1/simulation/police-reports` · `/police-report` · `/accident-report` | Persist & retrieve police dispatches and accident alerts |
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
│   ├── models/                    # Trained XGBoost, StandardScaler & evaluation_metrics.json
│   └── xai/                       # TreeSHAP & Local LIME semantic interpretation
├── backend/
│   ├── app/
│   │   ├── routes/                # FastAPI endpoints (auth, predictions, xai, trust, emergency, routing, simulation, reports, analytics)
│   │   ├── services/              # Dynamic trust engine, A*/Dijkstra routing solver & event services
│   │   └── security/              # PBKDF2/JWT auth & HMAC-SHA256 VNT1 emergency credentials
│   └── tests/                     # Pytest backend integration test suite
├── frontend/
│   ├── src/
│   │   ├── api/                   # Typed FastAPI REST client (client.ts)
│   │   ├── components/            # Layout (RBAC sidebar) & IntersectionCanvas (20 Hz 2D V2V map)
│   │   ├── context/               # AuthContext (JWT + RBAC) & SimulationContext (V2V physics & 10-stage emergency)
│   │   ├── pages/                 # Admin (8 views) & Driver (7 views) pages + LoginPage
│   │   └── types/                 # Shared TypeScript interfaces matching FastAPI schemas
│   ├── package.json
│   ├── vite.config.ts
│   └── README.md
└── README.md
```

---

## License

This project is licensed under the MIT License — see [LICENSE](LICENSE) for details.
