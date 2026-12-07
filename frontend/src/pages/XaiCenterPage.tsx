import React, { useEffect, useState } from 'react';
import { RefreshCw, Sparkles } from 'lucide-react';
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
import type { XaiExplanationResponse } from '../types/vanet';

export const XaiCenterPage: React.FC = () => {
  const [items, setItems] = useState<XaiExplanationResponse[]>([]);
  const [selected, setSelected] = useState<XaiExplanationResponse | null>(null);
  const [loading, setLoading] = useState(true);

  const load = async () => {
    setLoading(true);
    try {
      const list = await vanetApi.getXaiHistory(undefined, 30);
      setItems(list);
      if (list.length > 0 && !selected) setSelected(list[0]);
    } catch {
      setItems([]);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load();
  }, []);

  const shapBars = Object.entries(selected?.shap_features ?? {})
    .map(([name, value]) => ({ name, value: Number(value.toFixed(4)) }))
    .sort((a, b) => Math.abs(b.value) - Math.abs(a.value))
    .slice(0, 8);

  const limeBars = Object.entries(selected?.lime_features ?? {})
    .map(([name, value]) => ({ name, value: Number(value.toFixed(4)) }))
    .sort((a, b) => Math.abs(b.value) - Math.abs(a.value))
    .slice(0, 8);

  return (
    <div className="space-y-6">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-extrabold text-slate-900">Explainable AI Center</h1>
          <p className="text-sm text-slate-500">
            Audit per-prediction TreeSHAP &amp; Local LIME attributions stored in SQLite
          </p>
        </div>
        <button onClick={load} disabled={loading} className="btn-secondary">
          <RefreshCw className={`h-4 w-4 ${loading ? 'animate-spin' : ''}`} /> Refresh
        </button>
      </div>

      <div className="grid grid-cols-1 gap-6 lg:grid-cols-3">
        <div className="card p-4">
          <h2 className="mb-3 text-sm font-bold text-slate-900">Audited Predictions ({items.length})</h2>
          <div className="max-h-[520px] space-y-2 overflow-y-auto pr-1">
            {items.map((item) => (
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
            {items.length === 0 && (
              <div className="rounded-lg border border-dashed border-slate-200 p-6 text-center text-xs text-slate-500">
                No XAI explanations yet. Run an analysis in AI Model Lab first.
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
                <span className="badge-slate">ID: {selected.prediction_id.slice(0, 12)}</span>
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

