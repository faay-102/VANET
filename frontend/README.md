# TRAFFIX Web Frontend (React + TypeScript + Vite)

Modern React 18 + TypeScript + Tailwind CSS web frontend for **TRAFFIX: AI-Enabled VANET & Smart Traffic Platform**, connected directly to the Python FastAPI backend on port `8000`.

## Quick Start

1. **Start FastAPI Backend** (Terminal 1):
   ```powershell
   cd C:\Users\Hp\OneDrive\Desktop\VANET\backend
   uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
   ```

2. **Install & Run React + Vite Frontend** (Terminal 2):
   ```powershell
   cd C:\Users\Hp\OneDrive\Desktop\VANET\frontend
   npm install
   npm run dev
   ```
   Open **http://localhost:5173** in your browser.

3. **Type-Check & Production Build**:
   ```powershell
   npm run typecheck
   npm run build
   ```

## Architecture
- `src/api/client.ts` — Strictly typed REST client for all `/api/v1/*` endpoints (proxied to `http://127.0.0.1:8000` in dev; override via `VITE_API_BASE_URL`). All analytics, AI/XAI, benchmarks, trust, routing, emergency auth, and police report views render real FastAPI data exclusively with zero hardcoded fallbacks.
- `src/context/AuthContext.tsx` — FastAPI PBKDF2 + HS256 JWT login, `/auth/me` session restore, and Admin/Driver RBAC.
- `src/context/SimulationContext.tsx` — 20 Hz VANET simulation engine with dynamic radio-range V2V (`35m / 50m / 75m / 100m`, sorted closest-first), CPA/TTC deadlock-free headway braking, metric `4.6m × 2.0m` OBB-SAT collision detection, outer arterial ring roads, 10-Stage Emergency Response, WebSocket `/ws/live` sync, and audio alerts (`src/utils/soundEffects.ts`).
- `src/components/Layout.tsx` — Sidebar-free hub-and-spoke layout with a Dashboard-only light header (custom SVG logo left, 2-color **TRAFFIX** title center, notifications bell & account menu right) and an automatic icon-only `←` Back arrow on every inner screen.
- `src/components/TraffixLogo.tsx` & `public/logo.svg` — Custom scalable vector TRAFFIX logo and browser favicon.
- `src/components/IntersectionCanvas.tsx` — High-DPI HTML5 2D Day/Night V2V Simulator canvas aligned with Road Graph nodes (`A` Police HQ – `F` General Hospital), pan/zoom, click-to-inspect, V2V distance labels, and live Police/Hospital LED banners.
- `src/utils/exportReports.ts` — CSV and printable PDF/FIR report exporter for XAI Audits and Police Command dossiers.
- `src/pages/` —
  - **Hub:** `DashboardPage.tsx` (Role-aware Admin/Driver Dashboard with 4 live KPIs + unified 7-module Bento grid) & `LoginPage.tsx`.
  - **Admin Modules (7 screens):** V2V Simulator, AI Model Lab (with benchmarks & batch CSV), XAI Explanations (auto-audit & SHAP/LIME agreement), Dynamic Trust, Emergency & Routing, Police & Reports (workflow + FIR export), Driver OBU View.
  - **Driver Modules (7 screens):** V2V Simulator, My Vehicle OBU, Nearby Vehicles & Radar, Hazards & Accidents, Safe Route Planner, Driver AI & XAI, Trip & Event History.
