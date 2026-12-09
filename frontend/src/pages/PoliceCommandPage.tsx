import React, { useEffect, useState } from 'react';
import { AlertTriangle, Download, FileText, RefreshCw, ShieldAlert } from 'lucide-react';
import { vanetApi } from '../api/client';
import { useSimulation } from '../context/SimulationContext';
import { downloadCsv, printHtmlReport } from '../utils/exportReports';
import type { PoliceReportRecord, SecurityReportResponse } from '../types/vanet';

const CASE_STATUSES = ['DISPATCHED', 'INVESTIGATING', 'FIR_FILED', 'RESOLVED'] as const;

export const PoliceCommandPage: React.FC = () => {
  const { accidents, logs, triggerFakeRoamer } = useSimulation();
  const [reports, setReports] = useState<PoliceReportRecord[]>([]);
  const [security, setSecurity] = useState<SecurityReportResponse | null>(null);
  const [loading, setLoading] = useState(true);
  const [updatingId, setUpdatingId] = useState<string | null>(null);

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

  const handleStatusChange = async (reportId: string, nextStatus: string) => {
    setUpdatingId(reportId);
    try {
      const res = await vanetApi.updatePoliceReportStatus(reportId, nextStatus);
      setReports((prev) =>
        prev.map((r) => (r.report_id === reportId ? { ...r, dispatch_status: res.report.dispatch_status } : r))
      );
    } catch {
      // ignore if offline
    } finally {
      setUpdatingId(null);
    }
  };

  const handleExportCsv = () => {
    downloadCsv(
      `traffix-police-dossiers-${new Date().toISOString().slice(0, 10)}.csv`,
      ['Report ID', 'Offender ID', 'Plate', 'Violation / Attack', 'Road', 'Area', 'Unit', 'Status', 'Evidence', 'Timestamp'],
      reports.map((r) => [
        r.report_id,
        r.offender_id,
        r.offender_plate,
        r.misbehavior_type,
        r.road_name,
        r.area_name,
        r.assigned_unit,
        r.dispatch_status,
        r.evidence,
        r.timestamp,
      ])
    );
  };

  const handlePrintAllPdf = () => {
    const rowsHtml = reports
      .map(
        (r) =>
          `<tr><td>${r.report_id}</td><td>${r.offender_id} (${r.offender_plate || 'N/A'})</td><td>${r.misbehavior_type}</td><td>${r.road_name}</td><td>${r.assigned_unit}</td><td>${r.dispatch_status}</td></tr>`
      )
      .join('');
    printHtmlReport(
      'Police Command & Incident FIR Dossier',
      `Total Reports: ${reports.length} · Average Fleet Trust: ${security ? `${security.trust_statistics.average_trust_score}%` : 'N/A'}`,
      `
        <h2>Persisted Misbehavior &amp; Accident Dossiers</h2>
        <table>
          <thead><tr><th>Report ID</th><th>Offender</th><th>Violation</th><th>Corridor</th><th>Unit</th><th>Status</th></tr></thead>
          <tbody>${rowsHtml || '<tr><td colspan="6">No police reports recorded yet.</td></tr>'}</tbody>
        </table>
      `
    );
  };

  const handlePrintSingleFir = (r: PoliceReportRecord) => {
    printHtmlReport(
      `Official FIR Dossier — ${r.report_id}`,
      `Assigned Unit: ${r.assigned_unit} · Current Status: ${r.dispatch_status}`,
      `
        <div class="box">
          <strong>Report ID:</strong> ${r.report_id}<br/>
          <strong>Offender Vehicle:</strong> ${r.offender_id} (Plate: ${r.offender_plate || 'N/A'})<br/>
          <strong>Violation / Attack:</strong> ${r.misbehavior_type}<br/>
          <strong>Road / Area:</strong> ${r.road_name} (${r.area_name})<br/>
          <strong>Timestamp:</strong> ${r.timestamp || new Date().toISOString()}
        </div>
        <h2>Forensic VANET Evidence</h2>
        <div class="box">${r.evidence || 'Captured via ANPR, V2V OBB-SAT, and XGBoost RSU telemetry.'}</div>
      `
    );
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-extrabold text-[#EA580C]">
            Police Command (POL-601) &amp; Security Reports
          </h1>
          <p className="text-sm text-slate-500">
            Automated misbehavior dossiers, ANPR violations, OBB-SAT accident dispatches, and fleet audits
          </p>
        </div>
        <div className="flex flex-wrap gap-2">
          <button onClick={triggerFakeRoamer} className="btn-primary">
            <ShieldAlert className="h-4 w-4" /> Dispatch POL-601 (Test Roamer)
          </button>
          <button onClick={handleExportCsv} disabled={reports.length === 0} className="btn-secondary">
            <Download className="h-4 w-4" /> Export CSV
          </button>
          <button onClick={handlePrintAllPdf} disabled={reports.length === 0} className="btn-secondary">
            <FileText className="h-4 w-4" /> Export PDF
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
                <th className="py-2 pr-3">Case Workflow</th>
                <th className="py-2">FIR</th>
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
                  <td className="py-2.5 pr-3">
                    <select
                      value={r.dispatch_status}
                      disabled={updatingId === r.report_id}
                      onChange={(e) => handleStatusChange(r.report_id, e.target.value)}
                      className={`rounded-lg border px-2 py-1 text-[11px] font-bold ${
                        r.dispatch_status === 'RESOLVED'
                          ? 'border-emerald-200 bg-emerald-50 text-emerald-700'
                          : r.dispatch_status === 'FIR_FILED'
                          ? 'border-blue-200 bg-blue-50 text-blue-700'
                          : r.dispatch_status === 'INVESTIGATING'
                          ? 'border-amber-200 bg-amber-50 text-amber-700'
                          : 'border-orange-200 bg-orange-50 text-orange-700'
                      }`}
                    >
                      {CASE_STATUSES.map((st) => (
                        <option key={st} value={st}>
                          {st.replace('_', ' ')}
                        </option>
                      ))}
                    </select>
                  </td>
                  <td className="py-2.5">
                    <button
                      onClick={() => handlePrintSingleFir(r)}
                      className="inline-flex items-center gap-1 rounded-md border border-slate-200 bg-white px-2 py-1 text-[11px] font-semibold text-slate-700 hover:border-[#F97316] hover:text-[#EA580C]"
                    >
                      <FileText className="h-3 w-3" /> FIR
                    </button>
                  </td>
                </tr>
              ))}
              {reports.length === 0 && (
                <tr>
                  <td colSpan={7} className="py-6 text-center text-slate-400">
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
