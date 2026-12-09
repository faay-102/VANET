import React, { useState } from 'react';
import { AlertTriangle, Play, ShieldAlert, Sparkles } from 'lucide-react';
import {
  Bar,
  BarChart,
  CartesianGrid,
  Cell,
  ReferenceLine,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import { vanetApi } from '../api/client';
import { useSimulation } from '../context/SimulationContext';
import type { PredictionResponse } from '../types/vanet';

const DRIVER_SCENARIOS = [
  {
    key: 'normal',
    label: 'Normal Steady Cruise',
    desc: 'Honest neighbor maintaining smooth 50 km/h telemetry',
    features: {
      pos_x1: 784.48, pos_y1: 405.12, spd_x1: 13.8, spd_y1: 0.4,
      pos_x2: 798.28, pos_y2: 405.52, spd_x2: 13.83, spd_y2: 0.41,
      speed_mag1: 13.81, speed_mag2: 13.84, delta_t: 1.0,
      delta_pos_x: 13.8, delta_pos_y: 0.4, delta_pos_magnitude: 13.81,
      delta_spd_x: 0.03, delta_spd_y: 0.01, delta_spd_magnitude: 0.03,
      acceleration_magnitude: 0.03, heading_angle1: 0.03, heading_angle2: 0.03,
      pos_residual: 0.08,
    },
  },
  {
    key: 'eventualStop',
    label: 'Frozen GPS (EventualStop)',
    desc: 'Peer freezes coordinates while broadcasting 37 km/h speed',
    features: {
      pos_x1: 780.0, pos_y1: 410.0, spd_x1: 8.17, spd_y1: -2.05,
      pos_x2: 780.0, pos_y2: 410.0, spd_x2: 10.08, spd_y2: -2.46,
      speed_mag1: 8.42, speed_mag2: 10.38, delta_t: 1.0,
      delta_pos_x: 0.0, delta_pos_y: 0.0, delta_pos_magnitude: 0.0,
      delta_spd_x: 1.91, delta_spd_y: -0.4, delta_spd_magnitude: 1.95,
      acceleration_magnitude: 1.95, heading_angle1: -0.24, heading_angle2: -0.23,
      pos_residual: 8.42,
    },
  },
  {
    key: 'posJump',
    label: 'Sudden Position Spoof',
    desc: 'Neighbor jumps 988m in 0.25 seconds (physically impossible)',
    features: {
      pos_x1: 752.8, pos_y1: 148.9, spd_x1: 11.2, spd_y1: 1.5,
      pos_x2: 1380.4, pos_y2: 912.6, spd_x2: 12.1, spd_y2: 1.4,
      speed_mag1: 11.3, speed_mag2: 12.18, delta_t: 0.25,
      delta_pos_x: 627.6, delta_pos_y: 763.7, delta_pos_magnitude: 988.5,
      delta_spd_x: 0.9, delta_spd_y: -0.1, delta_spd_magnitude: 0.91,
      acceleration_magnitude: 3.64, heading_angle1: 0.13, heading_angle2: 0.12,
      pos_residual: 985.7,
    },
  },
  {
    key: 'speedSpike',
    label: 'Impossible Speed Injection',
    desc: 'Neighbor injects 50 m/s² acceleration spike into V2V BSM',
    features: {
      pos_x1: 610.0, pos_y1: 520.0, spd_x1: 10.0, spd_y1: 0.0,
      pos_x2: 620.5, pos_y2: 520.0, spd_x2: 58.0, spd_y2: 14.0,
      speed_mag1: 10.0, speed_mag2: 59.67, delta_t: 1.0,
      delta_pos_x: 10.5, delta_pos_y: 0.0, delta_pos_magnitude: 10.5,
      delta_spd_x: 48.0, delta_spd_y: 14.0, delta_spd_magnitude: 50.0,
      acceleration_magnitude: 50.0, heading_angle1: 0.0, heading_angle2: 0.24,
      pos_residual: 0.5,
    },
  },
];

export const DriverXaiPage: React.FC = () => {
  const { selectedVehicle } = useSimulation();
  const [activeKey, setActiveKey] = useState('eventualStop');
  const [result, setResult] = useState<PredictionResponse | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [running, setRunning] = useState(false);

  const runScenario = async (scenario = DRIVER_SCENARIOS.find((s) => s.key === activeKey)!) => {
    setActiveKey(scenario.key);
    setRunning(true);
    setError(null);
    try {
      const res = await vanetApi.analyzePrediction({
        vehicle_id: selectedVehicle.id,
        license_plate: selectedVehicle.plate,
        features: scenario.features,
      });
      setResult(res);
    } catch (err) {
      setResult(null);
      setError(
        err instanceof Error
          ? err.message
          : 'FastAPI backend unreachable. Start uvicorn on port 8000 to run real XGBoost + SHAP/LIME.'
      );
    } finally {
      setRunning(false);
    }
  };

  const shapBars = Object.entries(result?.shap_features ?? {})
    .map(([name, value]) => ({ name, value: Number(value.toFixed(4)) }))
    .sort((a, b) => Math.abs(b.value) - Math.abs(a.value))
    .slice(0, 6);

  const limeBars = Object.entries(result?.lime_features ?? {})
    .map(([name, value]) => ({ name, value: Number(value.toFixed(4)) }))
    .sort((a, b) => Math.abs(b.value) - Math.abs(a.value))
    .slice(0, 6);

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-extrabold text-[#EA580C]">
          Driver Explainable AI (SHAP &amp; LIME) Inspector
        </h1>
        <p className="text-sm text-slate-500">
          Understand why your OBU trusts or flags nearby peer telemetry using live XGBoost + TreeSHAP/LIME
        </p>
      </div>

      {/* 4 Calibrated Driver Scenarios */}
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
        {DRIVER_SCENARIOS.map((sc) => (
          <button
            key={sc.key}
            onClick={() => runScenario(sc)}
            disabled={running}
            className={`card p-4 text-left transition ${
              activeKey === sc.key ? 'border-[#F97316] bg-orange-50/40' : 'hover:border-slate-300'
            }`}
          >
            <div className="flex items-center justify-between">
              <Sparkles className="h-4 w-4 text-[#F97316]" />
              <Play className="h-3.5 w-3.5 text-slate-400" />
            </div>
            <div className="mt-2 text-sm font-bold text-slate-900">{sc.label}</div>
            <p className="mt-1 text-xs text-slate-500">{sc.desc}</p>
          </button>
        ))}
      </div>

      {error && (
        <div className="rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-xs font-semibold text-red-700">
          {error}
        </div>
      )}

      {result ? (
        <div className="card space-y-5 p-6">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div className="flex items-center gap-2.5">
              <span
                className={
                  result.risk_class === 'Malicious'
                    ? 'badge-red text-sm'
                    : result.risk_class === 'Suspicious'
                    ? 'badge-amber text-sm'
                    : 'badge-emerald text-sm'
                }
              >
                {result.prediction} ({(result.confidence * 100).toFixed(1)}%)
              </span>
              <span className="text-sm font-semibold text-slate-700">{result.attack_type}</span>
            </div>
            <span className="badge-emerald">LIVE FASTAPI</span>
          </div>

          {result.is_ood && (
            <div className="flex items-start gap-2 rounded-lg border border-amber-200 bg-amber-50 p-3 text-xs text-amber-900">
              <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0 text-amber-600" />
              Out-of-distribution kinematic values detected ({result.ood_features.join(', ')}).
            </div>
          )}

          {result.explanation && (
            <div className="rounded-xl bg-slate-50 p-4 text-sm text-slate-800">
              <strong>Plain-English OBU Explanation: </strong>
              {result.explanation}
            </div>
          )}

          <div className="grid grid-cols-1 gap-6 md:grid-cols-2">
            <div>
              <h3 className="mb-2 text-xs font-bold uppercase tracking-wide text-slate-600">
                TreeSHAP Feature Impact
              </h3>
              <div className="h-56">
                <ResponsiveContainer width="100%" height="100%">
                  <BarChart data={shapBars} layout="vertical" margin={{ left: 24, right: 12 }}>
                    <CartesianGrid strokeDasharray="3 3" stroke="#E2E8F0" />
                    <XAxis type="number" tick={{ fontSize: 10 }} />
                    <YAxis dataKey="name" type="category" width={115} tick={{ fontSize: 10 }} />
                    <Tooltip />
                    <ReferenceLine x={0} stroke="#64748B" />
                    <Bar dataKey="value" radius={[4, 4, 4, 4]}>
                      {shapBars.map((e) => (
                        <Cell key={e.name} fill={e.value >= 0 ? '#DC2626' : '#059669'} />
                      ))}
                    </Bar>
                  </BarChart>
                </ResponsiveContainer>
              </div>
            </div>

            <div>
              <h3 className="mb-2 text-xs font-bold uppercase tracking-wide text-slate-600">
                Local LIME Sensitivity (+0.1σ)
              </h3>
              <div className="h-56">
                <ResponsiveContainer width="100%" height="100%">
                  <BarChart data={limeBars} layout="vertical" margin={{ left: 24, right: 12 }}>
                    <CartesianGrid strokeDasharray="3 3" stroke="#E2E8F0" />
                    <XAxis type="number" tick={{ fontSize: 10 }} />
                    <YAxis dataKey="name" type="category" width={115} tick={{ fontSize: 10 }} />
                    <Tooltip />
                    <ReferenceLine x={0} stroke="#64748B" />
                    <Bar dataKey="value" radius={[4, 4, 4, 4]}>
                      {limeBars.map((e) => (
                        <Cell key={e.name} fill={e.value >= 0 ? '#F97316' : '#2563EB'} />
                      ))}
                    </Bar>
                  </BarChart>
                </ResponsiveContainer>
              </div>
            </div>
          </div>

          <div className="flex items-start gap-2 rounded-lg border border-slate-200 p-3 text-xs text-slate-500">
            <ShieldAlert className="mt-0.5 h-4 w-4 shrink-0 text-slate-400" />
            <span>{result.disclaimer}</span>
          </div>
        </div>
      ) : (
        <div className="card p-10 text-center text-sm text-slate-500">
          Click any of the 4 scenarios above to run live XGBoost + TreeSHAP/LIME explanation for{' '}
          <strong>{selectedVehicle.id}</strong>.
        </div>
      )}
    </div>
  );
};
