import React from 'react';
import { Link } from 'react-router-dom';
import { AlertTriangle, Navigation, Radio, ShieldAlert, ShieldCheck } from 'lucide-react';
import { useSimulation } from '../context/SimulationContext';

export const DriverHazardsPage: React.FC = () => {
  const { accidents, logs, vehicles, lifecycle, setMode } = useSimulation();

  const hazardLogs = logs.filter(
    (l) => l.category === 'ALERT' || l.category === 'POLICE' || l.category === 'RESCUE'
  );
  const rogueVehicles = vehicles.filter((v) => v.isAttacking || v.trustScore < 40);

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-extrabold text-slate-900">
            Active Hazards &amp; Accident Alerts
          </h1>
          <p className="text-sm text-slate-500">
            Live road blockages, OBB-SAT collision warnings, emergency approaches, and rogue vehicle alerts
          </p>
        </div>
        <div className="flex gap-2">
          <Link to="/emergency-routing" className="btn-primary text-xs">
            <Navigation className="h-4 w-4" /> Plan Safe Detour
          </Link>
          <Link
            to="/simulation"
            onClick={() => setMode('emergency')}
            className="btn-secondary text-xs"
          >
            <Radio className="h-4 w-4" /> View Live Scene
          </Link>
        </div>
      </div>

      {/* Live Collision Alert Cards */}
      {accidents.length > 0 ? (
        <div className="space-y-3">
          {accidents.map((acc) => (
            <div
              key={acc.id}
              className={`card border-l-4 p-5 ${
                acc.cleared
                  ? 'border-l-emerald-500 bg-emerald-50/40'
                  : 'border-l-red-600 bg-red-50/60'
              }`}
            >
              <div className="flex flex-wrap items-start justify-between gap-3">
                <div className="flex items-start gap-3">
                  <AlertTriangle
                    className={`mt-0.5 h-5 w-5 shrink-0 ${
                      acc.cleared ? 'text-emerald-600' : 'text-red-600'
                    }`}
                  />
                  <div>
                    <div className="text-base font-extrabold text-slate-900">
                      {acc.cleared ? 'CLEARED: ' : 'ACTIVE COLLISION: '}
                      {acc.roadName} ({acc.severity})
                    </div>
                    <p className="mt-1 text-xs text-slate-700">
                      Involved Vehicles: <strong>{acc.involvedIds.join(' & ')}</strong> (Plates:{' '}
                      {acc.involvedPlates.join(', ')}) · Coordinates ({acc.x.toFixed(1)}m,{' '}
                      {acc.y.toFixed(1)}m)
                    </p>
                    <div className="mt-2 flex flex-wrap gap-2 text-[11px] font-semibold">
                      <span className="badge-emerald">Police POL-601 Dispatched</span>
                      <span className="badge-emerald">Rescue 1122 AMB-701 Notified</span>
                      {!acc.cleared && (
                        <span className="badge-red font-mono">
                          Blockage Timer: {acc.blockageRemainingSec}s
                        </span>
                      )}
                    </div>
                  </div>
                </div>
                <Link to="/emergency-routing" className="btn-primary py-1.5 text-xs">
                  Reroute Now
                </Link>
              </div>
            </div>
          ))}
        </div>
      ) : (
        <div className="card flex items-center gap-3 border-emerald-200 bg-emerald-50/60 p-5">
          <ShieldCheck className="h-6 w-6 shrink-0 text-emerald-600" />
          <div>
            <div className="text-sm font-extrabold text-emerald-900">
              All Urban Corridors Clear
            </div>
            <p className="text-xs text-emerald-800">
              No active road collisions detected. Switch the V2V Simulator to{' '}
              <strong>Emergency Mode</strong> to test live accident detection and automatic detour alerts.
            </p>
          </div>
        </div>
      )}

      {/* Active Emergency Green Wave / Rogue Threat Warnings */}
      {(lifecycle?.greenWaveActive || rogueVehicles.length > 0) && (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
          {lifecycle?.greenWaveActive && (
            <div className="card border-l-4 border-l-emerald-500 p-4">
              <div className="text-sm font-extrabold text-emerald-800">
                Verified Emergency Vehicle Approaching
              </div>
              <p className="mt-1 text-xs text-slate-600">
                HMAC-SHA256 authenticated units (POL-601 &amp; AMB-701) hold Emergency Green Wave
                priority. Yield lane immediately.
              </p>
            </div>
          )}
          {rogueVehicles.map((rv) => (
            <div key={rv.id} className="card border-l-4 border-l-red-500 p-4">
              <div className="flex items-center gap-2 text-sm font-extrabold text-red-700">
                <ShieldAlert className="h-4 w-4" />
                Rogue Vehicle Warning: {rv.id} ({rv.plate})
              </div>
              <p className="mt-1 text-xs text-slate-600">
                {rv.attackType || 'Spoofed telemetry detected'} · Trust Score {rv.trustScore.toFixed(0)}/100 ·
                Do not rely on BSMs from this sender.
              </p>
            </div>
          ))}
        </div>
      )}

      {/* Live Hazard Broadcast Stream */}
      <div className="card p-5">
        <h2 className="mb-3 text-base font-bold text-slate-900">
          Live Hazard &amp; Security Broadcasts ({hazardLogs.length})
        </h2>
        <div className="max-h-80 space-y-2 overflow-y-auto">
          {hazardLogs.map((h) => (
            <div
              key={h.id}
              className="flex items-start justify-between rounded-xl border border-slate-200 bg-slate-50 px-3.5 py-2.5 text-xs"
            >
              <div>
                <div className="font-bold text-slate-900">{h.title}</div>
                <div className="mt-0.5 text-slate-600">{h.detail}</div>
              </div>
              <span className="shrink-0 font-mono text-[11px] text-slate-400">
                {h.elapsedSec.toFixed(1)}s
              </span>
            </div>
          ))}
          {hazardLogs.length === 0 && (
            <div className="py-6 text-center text-xs text-slate-400">
              No active hazard alerts broadcast yet.
            </div>
          )}
        </div>
      </div>
    </div>
  );
};
