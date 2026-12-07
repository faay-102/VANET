import React, { useEffect, useState } from 'react';
import { AlertTriangle, RefreshCw, ShieldAlert } from 'lucide-react';
import { vanetApi } from '../api/client';
import { useSimulation } from '../context/SimulationContext';
import type { PoliceReportRecord, SecurityReportResponse } from '../types/vanet';

export const PoliceCommandPage: React.FC = () => {
  const { accidents, logs, triggerFakeRoamer } = useSimulation();
  const [reports, setReports] = useState<PoliceReportRecord[]>([]);
  const [security, setSecurity] = useState<SecurityReportResponse | null>(null);
  const [loading, setLoading] = useState(true);

  const load = async () => {
    setLoading(true);
    try {
      const [p, s] = await Promise.all([
        vanetApi.getPoliceReports(),
        vanetApi.getSecurityReport(),
      ]);
      setReports(p);
      setSecurity(s);
    } catch {
      // offline
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load();
  }, []);

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-extrabold text-slate-900">
            Police Command (POL-601) &amp; Security Reports
          </h1>
          <p className="text-sm text-slate-500">
            Automated misbehavior dossiers, ANPR violations, OBB-SAT accident dispatches, and fleet audits
          </p>
        </div>
        <div className="flex gap-2">
          <button onClick={triggerFakeRoamer} className="btn-primary">
            <ShieldAlert className="h-4 w-4" /> Dispatch POL-601 (Test Roamer)
          </button>
          <button onClick={load} disabled={loading} className="btn-secondary">
            <RefreshCw className={`h-4 w-4 ${loading ? 'animate-spin' : ''}`} /> Refresh
          </button>
        </div>
      </div>

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <div className="card p-4">
          <div className="text-xs font-semibold text-slate-500">Persisted Police Reports</div>
          <div className="mt-1 text-2xl font-extrabold text-slate-900">{reports.length}</div>
        </div>
        <div className="card p-4">
          <div className="text-xs font-semibold text-slate-500">Average Fleet Trust</div>
          <div className="mt-1 text-2xl font-extrabold text-emerald-600">
            {security ? `${security.trust_statistics.average_trust_score}%` : '—'}
          </div>
        </div>
        <div className="card p-4">
          <div className="text-xs font-semibold text-slate-500">Live Simulation Accidents</div>
          <div className="mt-1 text-2xl font-extrabold text-red-600">{accidents.length}</div>
        </div>
      </div>

      <div className="card p-5">
        <h2 className="mb-3 text-base font-bold text-slate-900">
          Police Violation &amp; Misbehavior Dossiers (Backend SQLite)
        </h2>
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-200 text-slate-500">
              <tr>
                <th className="py-2 pr-3">Report ID</th>
                <th className="py-2 pr-3">Offender</th>
                <th className="py-2 pr-3">Violation / Attack</th>
                <th className="py-2 pr-3">Corridor</th>
                <th className="py-2 pr-3">Unit</th>
                <th className="py-2">Status</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {reports.map((r) => (
                <tr key={r.report_id} className="hover:bg-slate-50">
                  <td className="py-2.5 pr-3 font-mono font-semibold text-slate-700">
                    {r.report_id}
                  </td>
                  <td className="py-2.5 pr-3 font-bold text-slate-900">
                    {r.offender_id} ({r.offender_plate || 'N/A'})
                  </td>
                  <td className="py-2.5 pr-3 text-slate-700">{r.misbehavior_type}</td>
                  <td className="py-2.5 pr-3 text-slate-600">{r.road_name}</td>
                  <td className="py-2.5 pr-3 font-semibold text-blue-700">{r.assigned_unit}</td>
                  <td className="py-2.5">
                    <span className="badge-amber">{r.dispatch_status}</span>
                  </td>
                </tr>
              ))}
              {reports.length === 0 && (
                <tr>
                  <td colSpan={6} className="py-6 text-center text-slate-400">
                    No backend police dossiers recorded yet. Trigger a Rogue Car or run 10-Stage Emergency Mode.
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </div>

      <div className="card p-5">
        <h2 className="mb-3 flex items-center gap-2 text-base font-bold text-slate-900">
          <AlertTriangle className="h-4 w-4 text-[#EA580C]" />
          Live Dispatch &amp; Security Events
        </h2>
        <div className="max-h-72 space-y-2 overflow-y-auto">
          {logs
            .filter((l) => l.category === 'POLICE' || l.category === 'RESCUE' || l.category === 'ALERT')
            .slice(0, 20)
            .map((l) => (
              <div
                key={l.id}
                className="flex items-start justify-between rounded-lg border border-slate-200 bg-slate-50 px-3.5 py-2.5 text-xs"
              >
                <div>
                  <div className="font-bold text-slate-900">{l.title}</div>
                  <div className="mt-0.5 text-slate-600">{l.detail}</div>
                </div>
                <span className="shrink-0 font-mono text-[11px] text-slate-400">
                  {l.elapsedSec.toFixed(1)}s
                </span>
              </div>
            ))}
        </div>
      </div>
    </div>
  );
};
