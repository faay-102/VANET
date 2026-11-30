# VANET Misbehavior Detection & Trust Management System
### *With Explainable AI (XAI) & Emergency Vehicle Corridor Preemption*

[![Python](https://img.shields.io/badge/Python-3.12-3776AB?style=flat&logo=python&logoColor=white)](https://www.python.org/)
[![FastAPI](https://img.shields.io/badge/FastAPI-0.109+-009688?style=flat&logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com/)
[![Flutter](https://img.shields.io/badge/Flutter-3.41+-02569B?style=flat&logo=flutter&logoColor=white)](https://flutter.dev/)
[![XGBoost](https://img.shields.io/badge/XGBoost-2.0+-EB5424?style=flat&logoColor=white)](https://xgboost.readthedocs.io/)
[![SHAP](https://img.shields.io/badge/SHAP-TreeExplainer-FF6F00?style=flat&logoColor=white)](https://shap.readthedocs.io/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

An enterprise-grade vehicular cybersecurity and traffic intelligence framework designed for **Vehicular Ad Hoc Networks (VANETs)**. The system integrates machine learning anomaly classification, Explainable AI (XAI) feature attributions, dynamic trust scoring, and intelligent detour pathfinding to safeguard Vehicle-to-Vehicle (V2V) and Vehicle-to-Infrastructure (V2I) communication against telemetry manipulation and unauthorized emergency preemption.

---

## Key Capabilities

* **Kinematic Telemetry Misbehavior Classification**: Real-time evaluation of 21 Basic Safety Message (BSM) kinematic features using an optimized **XGBoost Classifier** (97.2% Accuracy, 0.997 ROC-AUC) trained on the standardized VeReMi benchmark. Detects position falsification (EventualStop), sudden acceleration anomalies, and telemetry tampering.
* **Explainable AI (TreeSHAP & LIME)**: Transparent local feature attribution for security operators. Deconstructs each model inference into signed Shapley values and natural language rationales detailing exactly *why* a vehicle was flagged.
* **Dynamic Multi-Dimensional Trust Management**: Continuous vehicle credibility evaluation combining direct observation ($w_1=0.4$), historical attack decay ($w_2=0.3$), message consistency ($w_3=0.2$), and explanation confidence ($w_4=0.1$) with asymmetric penalty and recovery rates.
* **Emergency Priority & Spoofing Mitigation**: Cryptographic verification gate for emergency fleet units (Ambulance, Police, Fire, Rescue). Intercepts and rejects unauthenticated Sybil / Fake Emergency claims from rogue transmitters.
* **Intelligent Detour Pathfinder (Dijkstra / A\*)**: Graph-based topology solver that recalculates safe, congestion-free alternate corridors in real-time when accident hazards or road blockages are detected.
* **Cross-Platform Tactical Dashboard**: High-performance Flutter client supporting Windows Desktop, Web, and Mobile with real-time radar previews, interactive trust evolution charts, and AI explanation sheets.

---

## System Architecture

```mermaid
graph TD
    A[Connected Vehicles / Fleet] 
    -->|21-Feature BSM Kinematics| B[FastAPI Gateway Engine]
    -->|StandardScaler Transform| C[XGBoost Anomaly Classifier]
    
    C -->|Attribution Vectors| D[TreeSHAP & LIME Explainer]
    D -->|Feature Weights & Confidence| E[Dynamic Trust Management Engine]
    
    E -->|Trust Scores & Penalties| F[Emergency Preemption Gate]
    F -->|Traffic Hazard Signals| G[Dijkstra Detour Pathfinder]
    
    B <--->|REST & WebSockets| H[Flutter Mission Dashboard]
```

---

## Technology Stack

| Domain | Technologies |
| :--- | :--- |
| **Backend & Core Engine** | Python 3.12, FastAPI, Pydantic v2, Uvicorn, Asynchronous REST |
| **Machine Learning & XAI** | XGBoost, Scikit-Learn, TreeSHAP, LIME, Joblib, NumPy, Pandas |
| **Graph & Routing** | NetworkX (Dijkstra Pathfinder & A* Admissible Heuristic Engine) |
| **Frontend & Dashboard** | Flutter 3, Dart, Riverpod State Management, GoRouter, FL Chart |
| **Testing & CI** | Pytest, Pytest-Asyncio, HTTPX, Unified Integration Suite |

---

## REST API Specification

All backend endpoints are served under the `/api/v1` namespace with comprehensive interactive OpenAPI documentation:

| Category | Method | Endpoint | Description |
| :--- | :---: | :--- | :--- |
| **Diagnostics** | `GET` | `/api/v1/health` | Preflight system diagnostics, status, and service health |
| **Diagnostics** | `GET` | `/api/v1/analytics/overview` | Aggregated network metrics (threat counters, fleet volume) |
| **Fleet** | `GET` | `/api/v1/vehicles/` | Retrieves current connected fleet nodes with trust standings |
| **Fleet** | `POST` | `/api/v1/vehicles/` | Registers new vehicle node into the active telemetry mesh |
| **AI Inference** | `POST` | `/api/v1/prediction/analyze` | Evaluates 21 BSM features via StandardScaler + XGBoost |
| **Explainable AI** | `GET` | `/api/v1/xai/explanation/{id}` | Retrieves local SHAP feature weights and natural language explanation |
| **Trust Engine** | `GET` | `/api/v1/trust/{vehicle_id}` | Retrieves dynamic trust score, historical trend, and penalty standing |
| **Trust Engine** | `POST` | `/api/v1/trust/update` | Updates vehicle credibility score based on verified behavior |
| **Emergency** | `POST` | `/api/v1/emergency/register` | Registers verified emergency vehicle (Ambulance, Police, Rescue) |
| **Emergency** | `POST` | `/api/v1/emergency/verify` | Authenticates emergency claims and checks for Sybil spoofing |
| **Routing** | `POST` | `/api/v1/routing/accidents/` | Registers traffic hazard / physical road segment blockage |
| **Routing** | `POST` | `/api/v1/routing/recommend` | Computes congestion-avoiding detour path via Dijkstra algorithm |

---

## Quick Start Guide

### 1. Prerequisites
* **Python 3.12+**
* **Flutter SDK 3.24+**
* Git

### 2. Backend Setup
1. Open a terminal and navigate to the `backend/` directory:
   ```bash
   cd backend
   ```
2. Install dependencies:
   ```bash
   pip install -r requirements.txt
   ```
3. Launch the FastAPI server with live auto-reload:
   ```bash
   uvicorn app.main:app --host 127.0.0.1 --port 8000 --reload
   ```
4. Access the interactive API documentation:
   * **Swagger UI**: `http://127.0.0.1:8000/docs`
   * **ReDoc**: `http://127.0.0.1:8000/redoc`

### 3. Frontend Client Setup
1. In a separate terminal, navigate to the `frontend/` directory:
   ```bash
   cd frontend
   ```
2. Fetch Flutter packages:
   ```bash
   flutter pub get
   ```
3. Launch the client on your platform of choice:
   * **Windows Desktop**:
     ```bash
     flutter run -d windows
     ```
   * **Web Browser**:
     ```bash
     flutter run -d chrome
     ```
   * **Android Emulator / Device**:
     ```bash
     flutter run -d android
     ```

---

## Automated Verification & Test Suite

The repository includes a consolidated end-to-end integration test suite covering all 10 core subsystems:

```bash
# Run from the project root:
pytest backend/tests/test_api.py -v
```

Or execute as a direct standalone validation script:
```bash
python backend/tests/test_api.py
```

### Verified Integration Test Modules:
1. System Health & Diagnostics (`/health`, `/ping`, `/version`)
2. Administrator JWT Authentication (`/auth/login`)
3. Fleet Node Registration & Retrieval (`/vehicles/`)
4. Machine Learning Misbehavior Inference (`/prediction/analyze`)
5. Explainable AI SHAP / LIME Attributions (`/xai/explanation/{id}`)
6. Dynamic Trust Scoring & Penalty Calculations (`/trust/update`)
7. Emergency Fleet Authentication & Preemption Gate (`/emergency/verify`)
8. Intelligent Detour Routing under Accident Blockage (`/routing/recommend`)
9. Security Audit Reports & Dashboard Analytics (`/reports/security`)
10. Device Push Notification Tokens (`/notifications/register-token`)

---

## Machine Learning Pipeline & Dataset

Model training, comparative benchmarking (XGBoost, LightGBM, CatBoost, Random Forest, LSTM, GRU), and ROC-AUC validation were conducted using the standardized **VeReMi (Vehicular Reference Misbehavior Dataset)**:

* **Training Notebook**: Interactive Colab training and metric curves located in `colab/VANET_Misbehavior_Detection_Colab.ipynb`.
* **Model Artifact**: Serialized XGBoost model binary (`best_model.joblib`) and fitted feature matrix scaler (`scaler.pkl`) stored in `backend/models/`.
* **Input Kinematics**: 21 BSM features encompassing position coordinates, velocity vectors, speed magnitude delta, acceleration, heading angles, and dead-reckoning residuals.

---

## License

This project is licensed under the MIT License — see the [LICENSE](LICENSE) file for details.
