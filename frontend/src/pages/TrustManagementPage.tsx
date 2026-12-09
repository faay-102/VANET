import React, { useEffect, useState } from 'react';
import { RefreshCw, Save, ShieldCheck, Sliders } from 'lucide-react';
import { vanetApi } from '../api/client';
import type { TrustConfig, TrustRankingItem, VehicleTrustDetail } from '../types/vanet';

export const TrustManagementPage: React.FC = () => {
  const [config, setConfig] = useState<TrustConfig | null>(null);
  const [loadErr, setLoadErr] = useState<string | null>(null);
  const [ranking, setRanking] = useState<TrustRankingItem[]>([]);
  const [detail, setDetail] = useState<VehicleTrustDetail | null>(null);
  const [saving, setSaving] = useState(false);
  const [msg, setMsg] = useState<{ type: 'ok' | 'err'; text: string } | null>(null);

  const load = async () => {
    setLoadErr(null);
    try {
      const [cfg, rank] = await Promise.all([
        vanetApi.getTrustConfig(),
        vanetApi.getTrustRanking(),
      ]);
      setConfig(cfg);
      setRanking(rank);
      if (rank.length > 0 && !detail) {
        try {
          const d = await vanetApi.getVehicleTrust(rank[0].vehicle_id);
          setDetail(d);
        } catch {
          // ignore
        }
      }
    } catch (err) {
      setLoadErr(
        err instanceof Error
          ? err.message
          : 'FastAPI backend unreachable (/api/v1/trust/config & /trust/ranking).'
      );
    }
  };

  useEffect(() => {
    load();
  }, []);

  const weightSum = config
    ? Number(
        (
          config.weight_direct +
          config.weight_history +
          config.weight_communication +
          config.weight_xai
        ).toFixed(2)
      )
    : 0;
  const sumValid = config !== null && Math.abs(weightSum - 1.0) <= 0.011;

  const handleSave = async () => {
    if (!config) return;
    setSaving(true);
    setMsg(null);
    try {
      const res = await vanetApi.updateTrustConfig(config);
      setConfig(res.config);
      setMsg({ type: 'ok', text: 'Trust configuration saved to backend.' });
      await load();
    } catch (err) {
      setMsg({
        type: 'err',
        text: err instanceof Error ? err.message : 'Failed to update trust configuration.',
      });
    } finally {
      setSaving(false);
    }
  };

  const inspectVehicle = async (vid: string) => {
    try {
      const d = await vanetApi.getVehicleTrust(vid);
      setDetail(d);
    } catch {
      // ignore
    }
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-extrabold text-[#EA580C]">Dynamic 4-Factor Trust Engine</h1>
          <p className="text-sm text-slate-500">
            Configure composite weights (T = wD·D + wH·H + wC·C + wX·X), time decay &amp; inspect audit logs
          </p>
        </div>
        <button onClick={load} className="btn-secondary">
          <RefreshCw className="h-4 w-4" /> Refresh Fleet
        </button>
      </div>

      <div className="grid grid-cols-1 gap-6 xl:grid-cols-3">
        <div className="card space-y-4 p-5">
          <div className="flex items-center justify-between">
            <h2 className="flex items-center gap-2 text-base font-bold text-slate-900">
              <Sliders className="h-4 w-4 text-[#EA580C]" />
              Trust Weights &amp; Decay
            </h2>
            {config && (
              <span className={sumValid ? 'badge-emerald' : 'badge-red'}>
                Sum = {weightSum.toFixed(2)}
              </span>
            )}
          </div>

          {config ? (
            <>
              {[
                { key: 'weight_direct' as const, label: 'Direct Observation (wD)' },
                { key: 'weight_history' as const, label: 'Historical Behavior (wH)' },
                { key: 'weight_communication' as const, label: 'Comm Consistency (wC)' },
                { key: 'weight_xai' as const, label: 'XAI Severity (wX)' },
              ].map((w) => (
                <div key={w.key}>
                  <div className="flex justify-between text-xs font-semibold text-slate-700">
                    <span>{w.label}</span>
                    <span className="text-[#EA580C]">{config[w.key].toFixed(2)}</span>
                  </div>
                  <input
                    type="range"
                    min={0}
                    max={1}
                    step={0.05}
                    value={config[w.key]}
                    onChange={(e) =>
                      setConfig((c) => (c ? { ...c, [w.key]: parseFloat(e.target.value) } : c))
                    }
                    className="mt-1 w-full accent-[#EA580C]"
                  />
                </div>
              ))}

              <div className="grid grid-cols-2 gap-3 pt-2">
                <div>
                  <label className="text-xs font-semibold text-slate-600">Decay Half-Life (s)</label>
                  <input
                    type="number"
                    value={config.decay_half_life_seconds}
                    onChange={(e) =>
                      setConfig((c) =>
                        c ? { ...c, decay_half_life_seconds: Number(e.target.value) || 60 } : c
                      )
                    }
                    className="mt-1 w-full rounded-lg border border-slate-200 px-2.5 py-1.5 text-sm"
                  />
                </div>
                <div>
                  <label className="text-xs font-semibold text-slate-600">Max Uncertain Drop</label>
                  <input
                    type="number"
                    value={config.max_single_uncertain_drop}
                    onChange={(e) =>
                      setConfig((c) =>
                        c ? { ...c, max_single_uncertain_drop: Number(e.target.value) || 5 } : c
                      )
                    }
                    className="mt-1 w-full rounded-lg border border-slate-200 px-2.5 py-1.5 text-sm"
                  />
                </div>
              </div>

              {msg && (
                <div
                  className={`rounded-lg px-3 py-2 text-xs font-medium ${
                    msg.type === 'ok'
                      ? 'bg-emerald-50 text-emerald-800 border border-emerald-200'
                      : 'bg-red-50 text-red-700 border border-red-200'
                  }`}
                >
                  {msg.text}
                </div>
              )}

              <button onClick={handleSave} disabled={saving || !sumValid} className="btn-primary w-full">
                <Save className="h-4 w-4" />
                {saving ? 'Saving...' : 'Apply Trust Config'}
              </button>
            </>
          ) : (
            <div className="rounded-lg border border-dashed border-slate-200 p-6 text-center text-xs text-slate-500">
              {loadErr ?? 'Loading live trust configuration from FastAPI backend...'}
            </div>
          )}
        </div>

        <div className="card p-5 xl:col-span-2">
          <h2 className="mb-3 flex items-center gap-2 text-base font-bold text-slate-900">
            <ShieldCheck className="h-4 w-4 text-emerald-600" />
            Fleet Trust Ranking ({ranking.length} Vehicles)
          </h2>

          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-slate-200 text-slate-500">
                <tr>
                  <th className="py-2 pr-3">Vehicle</th>
                  <th className="py-2 pr-3">Score</th>
                  <th className="py-2 pr-3">ΔTrust</th>
                  <th className="py-2 pr-3">Status</th>
                  <th className="py-2">4-Factor Breakdown (D / H / C / X)</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {ranking.map((r) => (
                  <tr
                    key={r.vehicle_id}
                    onClick={() => inspectVehicle(r.vehicle_id)}
                    className={`cursor-pointer transition hover:bg-[#FFF7ED]/50 ${
                      detail?.vehicle_id === r.vehicle_id ? 'bg-[#FFF7ED]/70' : ''
                    }`}
                  >
                    <td className="py-2.5 pr-3 font-bold text-slate-900">{r.vehicle_id}</td>
                    <td className="py-2.5 pr-3 font-extrabold text-slate-900">
                      {r.trust_score.toFixed(1)}
                    </td>
                    <td
                      className={`py-2.5 pr-3 font-bold ${
                        r.delta < 0
                          ? 'text-red-600'
                          : r.delta > 0
                          ? 'text-emerald-600'
                          : 'text-slate-400'
                      }`}
                    >
                      {r.delta >= 0 ? '+' : ''}
                      {r.delta.toFixed(2)}
                    </td>
                    <td className="py-2.5 pr-3">
                      <span
                        className={
                          r.trust_status === 'Trusted'
                            ? 'badge-emerald'
                            : r.trust_status === 'Suspicious'
                            ? 'badge-amber'
                            : 'badge-red'
                        }
                      >
                        {r.trust_status}
                      </span>
                    </td>
                    <td className="py-2.5 text-slate-600">
                      {r.factors.direct_observation.toFixed(0)} /{' '}
                      {r.factors.historical_behavior.toFixed(0)} /{' '}
                      {r.factors.communication_consistency.toFixed(0)} /{' '}
                      {r.factors.xai_confidence.toFixed(0)}
                    </td>
                  </tr>
                ))}
                {ranking.length === 0 && (
                  <tr>
                    <td colSpan={5} className="py-8 text-center text-slate-400">
                      Start FastAPI backend to load persistent fleet trust rankings.
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>

          {detail && (
            <div className="mt-5 rounded-xl border border-slate-200 bg-slate-50 p-4">
              <div className="flex items-center justify-between">
                <div className="text-sm font-bold text-slate-900">
                  Audit Detail — {detail.vehicle_id}
                </div>
                <span className="text-xs text-slate-500">
                  Decay Factor: {detail.time_decay_factor.toFixed(3)}
                </span>
              </div>
              <p className="mt-1 text-xs text-slate-600">{detail.reason}</p>
              {detail.audit_log && detail.audit_log.length > 0 && (
                <div className="mt-3 max-h-36 space-y-1.5 overflow-y-auto text-xs">
                  {detail.audit_log.slice(-6).reverse().map((entry, idx) => (
                    <div
                      key={idx}
                      className="flex items-center justify-between rounded bg-white px-2.5 py-1.5"
                    >
                      <span className="text-slate-700">{entry.reason}</span>
                      <span className="font-bold text-slate-900">
                        {entry.previous_score?.toFixed(1)} → {entry.current_score?.toFixed(1)}
                      </span>
                    </div>
                  ))}
                </div>
              )}
            </div>
          )}
        </div>
      </div>
    </div>
  );
};
