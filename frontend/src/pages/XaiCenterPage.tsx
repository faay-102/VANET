import React, { useEffect, useRef, useState } from 'react';
import { Download, FileText, Play, RefreshCw, Search, Sparkles } from 'lucide-react';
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
import { downloadCsv, printHtmlReport } from '../utils/exportReports';
import type { XaiExplanationResponse } from '../types/vanet';

const LIVE_AUDIT_TELEMETRY: Array<{
  vehicle_id: string;
  license_plate: string;
  features: Record<string, number>;
}> = [
  {
    vehicle_id: 'ROG-901',
    license_plate: 'VNT-9901',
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
    vehicle_id: 'VEH-102',
    license_plate: 'VNT-2045',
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
    vehicle_id: 'ROG-902',
    license_plate: 'VNT-9902',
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
  {
    vehicle_id: 'VEH-101',
    license_plate: 'VNT-1014',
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
];

export const XaiCenterPage: React.FC = () => {
  const [items, setItems] = useState<XaiExplanationResponse[]>([]);
  const [selected, setSelected] = useState<XaiExplanationResponse | null>(null);
  const [loading, setLoading] = useState(true);
  const [auditing, setAuditing] = useState(false);
  const [riskFilter, setRiskFilter] = useState<'ALL' | 'Malicious' | 'Suspicious' | 'Normal'>('ALL');
  const [searchQuery, setSearchQuery] = useState('');
  const autoSeededRef = useRef(false);

  const runLiveAudit = async () => {
    setAuditing(true);
    try {
      for (const sample of LIVE_AUDIT_TELEMETRY) {
        await vanetApi.analyzePrediction(sample);
      }
      const refreshed = await vanetApi.getXaiHistory(undefined, 30);
      setItems(refreshed);
      if (refreshed.length > 0) setSelected(refreshed[0]);
    } catch {
      // keep existing items if backend unavailable
    } finally {
      setAuditing(false);
    }
  };

  const load = async () => {
    setLoading(true);
    try {
      let list = await vanetApi.getXaiHistory(undefined, 30);
      if (list.length === 0 && !autoSeededRef.current) {
        autoSeededRef.current = true;
        setAuditing(true);
        try {
          for (const sample of LIVE_AUDIT_TELEMETRY) {
            await vanetApi.analyzePrediction(sample);
          }
          list = await vanetApi.getXaiHistory(undefined, 30);
        } finally {
          setAuditing(false);
        }
      }
      setItems(list);
      if (list.length > 0) {
        setSelected((prev) => prev ?? list[0]);
      }
    } catch {
      setItems([]);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load();
  }, []);

  const filteredItems = items.filter((it) => {
    if (riskFilter !== 'ALL' && it.risk_class !== riskFilter) return false;
    if (searchQuery.trim()) {
      const q = searchQuery.trim().toLowerCase();
      return (
        it.vehicle_id.toLowerCase().includes(q) ||
        (it.license_plate || '').toLowerCase().includes(q) ||
        it.attack_type.toLowerCase().includes(q)
      );
    }
    return true;
  });

  const shapBars = Object.entries(selected?.shap_features ?? {})
    .map(([name, value]) => ({ name, value: Number(value.toFixed(4)) }))
    .sort((a, b) => Math.abs(b.value) - Math.abs(a.value))
    .slice(0, 8);

  const limeBars = Object.entries(selected?.lime_features ?? {})
    .map(([name, value]) => ({ name, value: Number(value.toFixed(4)) }))
    .sort((a, b) => Math.abs(b.value) - Math.abs(a.value))
    .slice(0, 8);

  // Compute SHAP vs LIME Top-5 Feature Agreement Score
  const shapTop5 = new Set(shapBars.slice(0, 5).map((b) => b.name));
  const limeTop5 = limeBars.slice(0, 5).map((b) => b.name);
  const overlapCount = limeTop5.filter((name) => shapTop5.has(name)).length;
  const agreementPct = shapTop5.size > 0 ? Math.round((overlapCount / Math.min(5, shapTop5.size)) * 100) : 0;

  const handleExportCsv = () => {
    downloadCsv(
      `traffix-xai-audit-${new Date().toISOString().slice(0, 10)}.csv`,
      ['Prediction ID', 'Vehicle ID', 'Plate', 'Risk Class', 'Attack Type', 'Confidence %', 'Timestamp', 'Explanation'],
      filteredItems.map((i) => [
        i.prediction_id,
        i.vehicle_id,
        i.license_plate,
        i.risk_class,
        i.attack_type,
        (i.confidence * 100).toFixed(1),
        i.timestamp,
        i.human_explanation,
      ])
    );
  };

  const handleExportPdf = () => {
    if (!selected) return;
    const rowsHtml = shapBars
      .map(
        (s) =>
          `<tr><td>${s.name}</td><td>${s.value}</td><td>${(selected.lime_features?.[s.name] ?? 0).toFixed(4)}</td></tr>`
      )
      .join('');
    printHtmlReport(
      `Explainable AI Audit — ${selected.vehicle_id}`,
      `Prediction ${selected.prediction_id} · ${selected.risk_class} (${selected.attack_type})`,
      `
        <div class="box">
          <strong>Vehicle:</strong> ${selected.vehicle_id} (${selected.license_plate || 'N/A'}) &nbsp;|&nbsp;
          <strong>Risk Class:</strong> ${selected.risk_class} &nbsp;|&nbsp;
          <strong>Confidence:</strong> ${(selected.confidence * 100).toFixed(1)}% &nbsp;|&nbsp;
          <strong>SHAP/LIME Agreement:</strong> ${agreementPct}%
        </div>
        <h2>Diagnostic Explanation</h2>
        <div class="box">${selected.human_explanation}</div>
        <h2>Top TreeSHAP vs. Local LIME Feature Attributions</h2>
        <table>
          <thead><tr><th>Feature</th><th>TreeSHAP Value</th><th>Local LIME Weight</th></tr></thead>
          <tbody>${rowsHtml}</tbody>
        </table>
        <div class="box">${selected.disclaimer}</div>
      `
    );
  };

  return (
    <div className="space-y-6">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-extrabold text-[#EA580C]">Explainable AI Center</h1>
          <p className="text-sm text-slate-500">
            Audit per-prediction TreeSHAP &amp; Local LIME attributions stored in SQLite
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <button
            onClick={runLiveAudit}
            disabled={loading || auditing}
            className="btn-primary"
          >
            <Play className="h-4 w-4" /> {auditing ? 'Running Live Audit...' : 'Run Live XAI Audit'}
          </button>
          <button
            onClick={handleExportCsv}
            disabled={filteredItems.length === 0}
            className="btn-secondary"
          >
            <Download className="h-4 w-4" /> Export CSV
          </button>
          <button
            onClick={handleExportPdf}
            disabled={!selected}
            className="btn-secondary"
          >
            <FileText className="h-4 w-4" /> Print / PDF
          </button>
          <button onClick={load} disabled={loading || auditing} className="btn-secondary">
            <RefreshCw className={`h-4 w-4 ${loading ? 'animate-spin' : ''}`} /> Refresh
          </button>
        </div>
      </div>

      <div className="grid grid-cols-1 gap-6 lg:grid-cols-3">
        <div className="card p-4">
          <h2 className="mb-2.5 text-sm font-bold text-slate-900">
            Audited Predictions ({filteredItems.length} / {items.length})
          </h2>

          {/* Risk-Class Filter Pills & Vehicle Search */}
          <div className="mb-2.5 space-y-2">
            <div className="relative">
              <Search className="pointer-events-none absolute left-2.5 top-2 h-3.5 w-3.5 text-slate-400" />
              <input
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Search vehicle, plate, attack..."
                className="w-full rounded-lg border border-slate-200 py-1.5 pl-8 pr-2.5 text-xs focus:border-[#F97316] focus:outline-none"
              />
            </div>
            <div className="flex flex-wrap gap-1">
              {(['ALL', 'Malicious', 'Suspicious', 'Normal'] as const).map((r) => (
                <button
                  key={r}
                  onClick={() => setRiskFilter(r)}
                  className={`rounded-full px-2.5 py-0.5 text-[11px] font-bold transition ${
                    riskFilter === r
                      ? 'bg-[#F97316] text-white'
                      : 'bg-slate-100 text-slate-600 hover:bg-slate-200'
                  }`}
                >
                  {r}
                </button>
              ))}
            </div>
          </div>

          <div className="max-h-[470px] space-y-2 overflow-y-auto pr-1">
            {filteredItems.map((item) => (
              <button
                key={item.prediction_id}
                onClick={() => setSelected(item)}
                className={`w-full rounded-lg border p-3 text-left text-xs transition ${
                  selected?.prediction_id === item.prediction_id
                    ? 'border-[#EA580C] bg-[#FFF7ED]'
                    : 'border-slate-200 hover:bg-slate-50'
                }`}
              >
                <div className="flex items-center justify-between">
                  <span className="font-bold text-slate-900">{item.vehicle_id}</span>
                  <span
                    className={
                      item.risk_class === 'Malicious'
                        ? 'badge-red'
                        : item.risk_class === 'Suspicious'
                        ? 'badge-amber'
                        : 'badge-emerald'
                    }
                  >
                    {item.risk_class}
                  </span>
                </div>
                <div className="mt-1 text-slate-600">{item.attack_type}</div>
                <div className="mt-1 text-[11px] text-slate-400">
                  {(item.confidence * 100).toFixed(1)}% · {item.timestamp?.slice(0, 19)}
                </div>
              </button>
            ))}
            {filteredItems.length === 0 && (
              <div className="rounded-lg border border-dashed border-slate-200 p-6 text-center text-xs text-slate-500">
                {loading || auditing
                  ? 'Running live XGBoost + TreeSHAP & Local LIME analysis...'
                  : 'No predictions match the active filter. Click "Run Live XAI Audit" or clear filters.'}
              </div>
            )}
          </div>
        </div>

        <div className="card p-5 lg:col-span-2">
          {selected ? (
            <div className="space-y-5">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div className="flex items-center gap-2">
                  <Sparkles className="h-5 w-5 text-[#EA580C]" />
                  <h2 className="text-base font-bold text-slate-900">
                    {selected.vehicle_id}{' '}
                    {selected.license_plate ? `(${selected.license_plate})` : ''}
                  </h2>
                </div>
                <div className="flex flex-wrap items-center gap-2">
                  <span
                    className={
                      agreementPct >= 60
                        ? 'badge-emerald'
                        : agreementPct >= 40
                        ? 'badge-amber'
                        : 'badge-slate'
                    }
                  >
                    SHAP ↔ LIME Agreement: {agreementPct}% ({overlapCount}/5 Top Features)
                  </span>
                  <span className="badge-slate">ID: {selected.prediction_id.slice(0, 12)}</span>
                </div>
              </div>

              <div className="rounded-lg bg-slate-50 p-3.5 text-sm text-slate-700">
                {selected.human_explanation}
              </div>

              <div className="grid grid-cols-1 gap-6 md:grid-cols-2">
                <div>
                  <h3 className="mb-2 text-xs font-bold uppercase tracking-wide text-slate-600">
                    TreeSHAP Attributions
                  </h3>
                  <div className="h-64">
                    <ResponsiveContainer width="100%" height="100%">
                      <BarChart data={shapBars} layout="vertical" margin={{ left: 20, right: 12 }}>
                        <CartesianGrid strokeDasharray="3 3" stroke="#E2E8F0" />
                        <XAxis type="number" tick={{ fontSize: 10 }} />
                        <YAxis dataKey="name" type="category" width={115} tick={{ fontSize: 10 }} />
                        <Tooltip />
                        <ReferenceLine x={0} stroke="#64748B" />
                        <Bar dataKey="value" radius={[3, 3, 3, 3]}>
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
                    Local LIME Sensitivity
                  </h3>
                  <div className="h-64">
                    <ResponsiveContainer width="100%" height="100%">
                      <BarChart data={limeBars} layout="vertical" margin={{ left: 20, right: 12 }}>
                        <CartesianGrid strokeDasharray="3 3" stroke="#E2E8F0" />
                        <XAxis type="number" tick={{ fontSize: 10 }} />
                        <YAxis dataKey="name" type="category" width={115} tick={{ fontSize: 10 }} />
                        <Tooltip />
                        <ReferenceLine x={0} stroke="#64748B" />
                        <Bar dataKey="value" radius={[3, 3, 3, 3]}>
                          {limeBars.map((e) => (
                            <Cell key={e.name} fill={e.value >= 0 ? '#EA580C' : '#2563EB'} />
                          ))}
                        </Bar>
                      </BarChart>
                    </ResponsiveContainer>
                  </div>
                </div>
              </div>

              <p className="rounded-lg border border-slate-200 p-3 text-xs text-slate-500">
                {selected.disclaimer}
              </p>
            </div>
          ) : (
            <div className="flex h-full min-h-[320px] items-center justify-center text-sm text-slate-400">
              Select a prediction from the left to inspect its TreeSHAP &amp; Local LIME explanation.
            </div>
          )}
        </div>
      </div>
    </div>
  );
};

