import React, { useEffect, useState } from 'react';
import {
  AlertTriangle,
  Brain,
  CheckCircle2,
  Cpu,
  Database,
  Play,
  RefreshCw,
  ShieldAlert,
} from 'lucide-react';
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
import type {
  DatasetSampleRow,
  DatasetSummaryResponse,
  ModelInfoResponse,
  PredictionResponse,
} from '../types/vanet';

const CALIBRATED_PRESETS: Record<
  string,
  { label: string; vehicleId: string; plate: string; features: Record<string, number> }
> = {
  normal: {
    label: 'Normal Steady Cruise',
    vehicleId: 'VEH-101',
    plate: 'VNT-1014',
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
  eventualStop: {
    label: 'EventualStop Attack',
    vehicleId: 'VEH-102',
    plate: 'VNT-2045',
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
  randomPos: {
    label: 'Random Position Spoof',
    vehicleId: 'ROG-901',
    plate: 'VNT-9901',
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
  speedSpike: {
    label: 'Impossible Speed Injection',
    vehicleId: 'ROG-902',
    plate: 'VNT-9902',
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
  oodExtreme: {
    label: 'Extreme OOD Telemetry',
    vehicleId: 'VEH-OOD',
    plate: 'VNT-8888',
    features: {
      pos_x1: 780.0, pos_y1: 410.0, spd_x1: 8.17, spd_y1: -2.05,
      pos_x2: 780.0, pos_y2: 410.0, spd_x2: 10.08, spd_y2: -2.46,
      speed_mag1: 8.42, speed_mag2: 10.38, delta_t: 1.0,
      delta_pos_x: 0.0, delta_pos_y: 0.0, delta_pos_magnitude: 0.0,
      delta_spd_x: 1.91, delta_spd_y: -0.4, delta_spd_magnitude: 1.95,
      acceleration_magnitude: 9999.0, heading_angle1: -0.24, heading_angle2: -0.23,
      pos_residual: 9999.0,
    },
  },
};

export const AiModelLabPage: React.FC = () => {
  const [modelInfo, setModelInfo] = useState<ModelInfoResponse | null>(null);
  const [summary, setSummary] = useState<DatasetSummaryResponse | null>(null);
  const [samples, setSamples] = useState<DatasetSampleRow[]>([]);
  const [labelFilter, setLabelFilter] = useState<'all' | 'malicious' | 'normal'>('all');
  const [history, setHistory] = useState<PredictionResponse[]>([]);

  const [vehicleId, setVehicleId] = useState('VEH-102');
  const [plate, setPlate] = useState('VNT-2045');
  const [features, setFeatures] = useState<Record<string, number>>(
    CALIBRATED_PRESETS.eventualStop.features
  );
  const [result, setResult] = useState<PredictionResponse | null>(null);
  const [inferError, setInferError] = useState<string | null>(null);
  const [running, setRunning] = useState(false);
  const [training, setTraining] = useState(false);
  const [trainMsg, setTrainMsg] = useState<string | null>(null);

  const loadMetadata = async () => {
    try {
      const [info, sum, hist] = await Promise.all([
        vanetApi.getModelInfo(),
        vanetApi.getDatasetSummary(),
        vanetApi.getPredictionHistory(undefined, 15),
      ]);
      setModelInfo(info);
      setSummary(sum);
      setHistory(hist);
    } catch {
      // Offline mode allowed
    }
  };

  const loadSamples = async (lbl: 'all' | 'malicious' | 'normal') => {
    try {
      const res = await vanetApi.getDatasetSamples(10, lbl, 0);
      setSamples(res.samples);
    } catch {
      setSamples([]);
    }
  };

  useEffect(() => {
    loadMetadata();
  }, []);

  useEffect(() => {
    loadSamples(labelFilter);
  }, [labelFilter]);

  const handleAnalyze = async () => {
    setRunning(true);
    setInferError(null);
    try {
      const res = await vanetApi.analyzePrediction({
        vehicle_id: vehicleId,
        license_plate: plate,
        features,
      });
      setResult(res);
      setHistory((prev) => [res, ...prev.slice(0, 14)]);
    } catch (err) {
      setResult(null);
      setInferError(
        err instanceof Error
          ? err.message
          : 'FastAPI backend unreachable. Start uvicorn on port 8000 for live XGBoost + TreeSHAP/LIME inference.'
      );
    } finally {
      setRunning(false);
    }
  };

  const handleTrain = async () => {
    setTraining(true);
    setTrainMsg(null);
    try {
      await vanetApi.trainLocalModel(100000);
      await loadMetadata();
      setTrainMsg('Local XGBoost + StandardScaler retrained and hot-reloaded.');
    } catch (err) {
      setTrainMsg(err instanceof Error ? err.message : 'Local training failed.');
    } finally {
      setTraining(false);
    }
  };

  const shapChart = Object.entries(result?.shap_features ?? {})
    .map(([name, value]) => ({ name, value: Number(value.toFixed(4)) }))
    .sort((a, b) => Math.abs(b.value) - Math.abs(a.value))
    .slice(0, 8);

  const limeChart = Object.entries(result?.lime_features ?? {})
    .map(([name, value]) => ({ name, value: Number(value.toFixed(4)) }))
    .sort((a, b) => Math.abs(b.value) - Math.abs(a.value))
    .slice(0, 8);

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-extrabold text-slate-900">AI Model Lab &amp; XAI Verifier</h1>
          <p className="text-sm text-slate-500">
            Live 21-feature XGBoost inference, OOD screening, exact ΔTrust, TreeSHAP &amp; Local LIME
          </p>
        </div>
        <button onClick={handleTrain} disabled={training} className="btn-secondary">
          <Cpu className={`h-4 w-4 ${training ? 'animate-spin' : ''}`} />
          {training ? 'Training XGBoost...' : 'Load Dataset & Train Locally'}
        </button>
      </div>

      {trainMsg && (
        <div className="rounded-lg border border-emerald-200 bg-emerald-50 px-4 py-2.5 text-sm font-medium text-emerald-800">
          {trainMsg}
        </div>
      )}

      <div className="card p-5">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div className="flex items-center gap-2">
            <Brain className="h-5 w-5 text-[#EA580C]" />
            <h2 className="text-base font-bold text-slate-900">Runtime Model Inspection</h2>
          </div>
          {modelInfo?.metrics_verified ? (
            <span className="badge-emerald">
              <CheckCircle2 className="h-3.5 w-3.5" /> LIVE INSPECTED (FRESH)
            </span>
          ) : (
            <span className="badge-amber">UNVERIFIED / OFFLINE</span>
          )}
        </div>

        {modelInfo?.verified_metrics ? (
          <div className="mt-4 grid grid-cols-2 gap-3 sm:grid-cols-5">
            {[
              ['Accuracy', modelInfo.verified_metrics.Accuracy],
              ['Precision', modelInfo.verified_metrics.Precision],
              ['Recall', modelInfo.verified_metrics.Recall],
              ['F1-Score', modelInfo.verified_metrics['F1-Score']],
              ['ROC-AUC', modelInfo.verified_metrics['ROC-AUC']],
            ].map(([k, v]) => (
              <div key={k} className="rounded-lg bg-slate-50 p-3 text-center">
                <div className="text-xs font-medium text-slate-500">{k}</div>
                <div className="mt-1 text-lg font-extrabold text-slate-900">{v}</div>
              </div>
            ))}
          </div>
        ) : (
          <p className="mt-2 text-xs text-slate-500">
            {modelInfo?.metrics_note ||
              'Connect FastAPI backend to inspect live XGBoost, StandardScaler, and verified VeReMi metrics.'}
          </p>
        )}
      </div>

      <div className="grid grid-cols-1 gap-6 xl:grid-cols-2">
        <div className="card p-5">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div className="flex items-center gap-2">
              <Database className="h-4 w-4 text-[#EA580C]" />
              <h2 className="text-base font-bold text-slate-900">Kaggle VeReMi Sample Browser</h2>
            </div>
            <div className="flex gap-1 rounded-lg bg-slate-100 p-1 text-xs font-semibold">
              {(['all', 'malicious', 'normal'] as const).map((f) => (
                <button
                  key={f}
                  onClick={() => setLabelFilter(f)}
                  className={`rounded px-2.5 py-1 capitalize transition ${
                    labelFilter === f ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-500'
                  }`}
                >
                  {f}
                </button>
              ))}
            </div>
          </div>

          {summary && (
            <div className="mt-2 text-xs text-slate-500">
              {summary.total_rows.toLocaleString()} stratified rows ·{' '}
              {summary.normal_rows.toLocaleString()} Normal ·{' '}
              {summary.malicious_rows.toLocaleString()} Malicious ({summary.attack_ratio_pct}%)
            </div>
          )}

          <div className="mt-3 max-h-72 space-y-2 overflow-y-auto pr-1">
            {samples.length > 0 ? (
              samples.map((row) => (
                <button
                  key={row.row_index}
                  onClick={() => {
                    setVehicleId(row.vehicle_id);
                    setPlate(`VNT-${String(row.row_index).slice(-4).padStart(4, '0')}`);
                    setFeatures(row.features);
                  }}
                  className="flex w-full items-center justify-between rounded-lg border border-slate-200 px-3 py-2 text-left text-xs transition hover:border-[#EA580C] hover:bg-[#FFF7ED]/40"
                >
                  <div>
                    <div className="font-bold text-slate-800">{row.vehicle_id}</div>
                    <div className="text-slate-500">{row.summary}</div>
                  </div>
                  <span className={row.is_malicious ? 'badge-red' : 'badge-emerald'}>
                    {row.ground_truth}
                  </span>
                </button>
              ))
            ) : (
              <div className="rounded-lg border border-dashed border-slate-200 p-6 text-center text-xs text-slate-500">
                Start FastAPI backend to load live rows from the processed Kaggle VeReMi dataset.
              </div>
            )}
          </div>
        </div>

        <div className="card p-5">
          <h2 className="text-base font-bold text-slate-900">Calibrated Presets &amp; Telemetry</h2>
          <div className="mt-3 flex flex-wrap gap-2">
            {Object.entries(CALIBRATED_PRESETS).map(([key, p]) => (
              <button
                key={key}
                type="button"
                onClick={() => {
                  setVehicleId(p.vehicleId);
                  setPlate(p.plate);
                  setFeatures({ ...p.features });
                }}
                className="btn-secondary py-1.5 text-xs"
              >
                {p.label}
              </button>
            ))}
          </div>

          <div className="mt-4 grid grid-cols-2 gap-3">
            <div>
              <label className="text-xs font-semibold text-slate-600">Vehicle ID</label>
              <input
                value={vehicleId}
                onChange={(e) => setVehicleId(e.target.value)}
                className="mt-1 w-full rounded-lg border border-slate-200 px-3 py-1.5 text-sm"
              />
            </div>
            <div>
              <label className="text-xs font-semibold text-slate-600">License Plate</label>
              <input
                value={plate}
                onChange={(e) => setPlate(e.target.value)}
                className="mt-1 w-full rounded-lg border border-slate-200 px-3 py-1.5 text-sm"
              />
            </div>
          </div>

          <div className="mt-4 space-y-3">
            {[
              { key: 'pos_residual', label: 'Dead-Reckoning Residual (m)', min: 0, max: 50, step: 0.1 },
              { key: 'acceleration_magnitude', label: 'Acceleration Magnitude (m/s²)', min: 0, max: 60, step: 0.2 },
              { key: 'delta_pos_magnitude', label: 'Displacement Δpos (m)', min: 0, max: 60, step: 0.2 },
              { key: 'speed_mag2', label: 'Reported Speed (m/s)', min: 0, max: 70, step: 0.5 },
              { key: 'delta_t', label: 'Inter-Packet Δt (s)', min: 0.01, max: 5, step: 0.05 },
            ].map((s) => (
              <div key={s.key}>
                <div className="flex justify-between text-xs font-medium text-slate-700">
                  <span>{s.label}</span>
                  <span className="font-bold text-[#EA580C]">
                    {(features[s.key] ?? 0).toFixed(2)}
                  </span>
                </div>
                <input
                  type="range"
                  min={s.min}
                  max={s.max}
                  step={s.step}
                  value={Math.min(s.max, Math.max(s.min, features[s.key] ?? 0))}
                  onChange={(e) =>
                    setFeatures((prev) => ({ ...prev, [s.key]: parseFloat(e.target.value) }))
                  }
                  className="mt-1 w-full accent-[#EA580C]"
                />
              </div>
            ))}
          </div>

          <button
            onClick={handleAnalyze}
            disabled={running}
            className="btn-primary mt-5 w-full py-2.5"
          >
            <Play className="h-4 w-4" />
            {running ? 'Running XGBoost + TreeSHAP/LIME...' : 'Run Live Inference'}
          </button>
          {inferError && (
            <div className="mt-3 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-xs font-medium text-red-700">
              {inferError}
            </div>
          )}
        </div>
      </div>

      {result && (
        <div className="card space-y-5 p-6">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div className="flex items-center gap-3">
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
              <span className="text-sm font-semibold text-slate-700">
                Attack: {result.attack_type}
              </span>
            </div>
            <span className="badge-emerald">LIVE FASTAPI</span>
          </div>

          {result.is_ood && (
            <div className="flex items-start gap-2 rounded-lg border border-amber-300 bg-amber-50 p-3 text-xs font-medium text-amber-900">
              <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0 text-amber-600" />
              <div>
                <strong>Out-of-Distribution (OOD |z| &gt; 6.0) Detected:</strong> Features{' '}
                {result.ood_features.join(', ')} fall outside the Kaggle VeReMi training distribution.
                Trust drop capped by uncertainty protection.
              </div>
            </div>
          )}

          {result.trust_score !== null && result.trust_score_before !== null && (
            <div className="grid grid-cols-2 gap-3 rounded-xl bg-slate-50 p-4 text-center sm:grid-cols-4">
              <div>
                <div className="text-xs text-slate-500">Trust Before</div>
                <div className="text-lg font-extrabold text-slate-800">
                  {result.trust_score_before.toFixed(2)}
                </div>
              </div>
              <div>
                <div className="text-xs text-slate-500">Exact Backend ΔTrust</div>
                <div
                  className={`text-lg font-extrabold ${
                    (result.trust_delta ?? 0) < 0 ? 'text-red-600' : 'text-emerald-600'
                  }`}
                >
                  {(result.trust_delta ?? 0) >= 0 ? '+' : ''}
                  {(result.trust_delta ?? 0).toFixed(2)}
                </div>
              </div>
              <div>
                <div className="text-xs text-slate-500">Trust After</div>
                <div className="text-lg font-extrabold text-slate-900">
                  {result.trust_score.toFixed(2)}
                </div>
              </div>
              <div>
                <div className="text-xs text-slate-500">Status</div>
                <div className="text-lg font-extrabold text-[#EA580C]">
                  {result.trust_status || 'Evaluated'}
                </div>
              </div>
            </div>
          )}

          {result.explanation && (
            <div className="rounded-lg border border-slate-200 bg-white p-3.5 text-sm text-slate-700">
              <strong className="text-slate-900">Diagnostic Rationale: </strong>
              {result.explanation}
            </div>
          )}

          <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
            <div>
              <h3 className="mb-2 text-sm font-bold text-slate-900">
                Exact TreeSHAP Feature Attributions
              </h3>
              <div className="h-60">
                <ResponsiveContainer width="100%" height="100%">
                  <BarChart data={shapChart} layout="vertical" margin={{ left: 30, right: 16 }}>
                    <CartesianGrid strokeDasharray="3 3" stroke="#E2E8F0" />
                    <XAxis type="number" tick={{ fontSize: 11 }} />
                    <YAxis dataKey="name" type="category" width={120} tick={{ fontSize: 11 }} />
                    <Tooltip />
                    <ReferenceLine x={0} stroke="#64748B" />
                    <Bar dataKey="value" radius={[4, 4, 4, 4]}>
                      {shapChart.map((entry) => (
                        <Cell key={entry.name} fill={entry.value >= 0 ? '#DC2626' : '#059669'} />
                      ))}
                    </Bar>
                  </BarChart>
                </ResponsiveContainer>
              </div>
            </div>

            <div>
              <h3 className="mb-2 text-sm font-bold text-slate-900">
                Local Perturbation LIME Sensitivity (+0.1σ)
              </h3>
              <div className="h-60">
                <ResponsiveContainer width="100%" height="100%">
                  <BarChart data={limeChart} layout="vertical" margin={{ left: 30, right: 16 }}>
                    <CartesianGrid strokeDasharray="3 3" stroke="#E2E8F0" />
                    <XAxis type="number" tick={{ fontSize: 11 }} />
                    <YAxis dataKey="name" type="category" width={120} tick={{ fontSize: 11 }} />
                    <Tooltip />
                    <ReferenceLine x={0} stroke="#64748B" />
                    <Bar dataKey="value" radius={[4, 4, 4, 4]}>
                      {limeChart.map((entry) => (
                        <Cell key={entry.name} fill={entry.value >= 0 ? '#EA580C' : '#2563EB'} />
                      ))}
                    </Bar>
                  </BarChart>
                </ResponsiveContainer>
              </div>
            </div>
          </div>

          <div className="flex items-start gap-2 rounded-lg bg-slate-50 p-3 text-xs text-slate-600">
            <ShieldAlert className="mt-0.5 h-4 w-4 shrink-0 text-slate-400" />
            <span>{result.disclaimer}</span>
          </div>
        </div>
      )}

      <div className="card p-5">
        <div className="mb-3 flex items-center justify-between">
          <h2 className="text-base font-bold text-slate-900">Recent Prediction History</h2>
          <button onClick={loadMetadata} className="btn-secondary py-1 text-xs">
            <RefreshCw className="h-3.5 w-3.5" /> Refresh
          </button>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-200 text-slate-500">
              <tr>
                <th className="py-2 pr-4">Vehicle</th>
                <th className="py-2 pr-4">Verdict</th>
                <th className="py-2 pr-4">Attack Type</th>
                <th className="py-2 pr-4">Confidence</th>
                <th className="py-2">ΔTrust</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {history.map((h) => (
                <tr key={h.prediction_id} className="hover:bg-slate-50">
                  <td className="py-2 pr-4 font-semibold text-slate-800">
                    {h.vehicle_id} {h.license_plate ? `(${h.license_plate})` : ''}
                  </td>
                  <td className="py-2 pr-4">
                    <span
                      className={
                        h.risk_class === 'Malicious'
                          ? 'badge-red'
                          : h.risk_class === 'Suspicious'
                          ? 'badge-amber'
                          : 'badge-emerald'
                      }
                    >
                      {h.risk_class}
                    </span>
                  </td>
                  <td className="py-2 pr-4 text-slate-600">{h.attack_type}</td>
                  <td className="py-2 pr-4 font-medium">{(h.confidence * 100).toFixed(1)}%</td>
                  <td className="py-2 font-bold text-slate-800">
                    {h.trust_delta !== null ? `${h.trust_delta >= 0 ? '+' : ''}${h.trust_delta}` : '—'}
                  </td>
                </tr>
              ))}
              {history.length === 0 && (
                <tr>
                  <td colSpan={5} className="py-6 text-center text-slate-400">
                    No predictions recorded yet. Run Live Inference above.
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
};
