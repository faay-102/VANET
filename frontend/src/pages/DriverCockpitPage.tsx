import React from 'react';
import { Link } from 'react-router-dom';
import { AlertTriangle, Car, Gauge, Radio, ShieldCheck, TrendingUp } from 'lucide-react';
import {
  Area,
  AreaChart,
  CartesianGrid,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import { useSimulation } from '../context/SimulationContext';

export const DriverCockpitPage: React.FC = () => {
  const {
    vehicles,
    selectedVehicle,
    selectedVehicleId,
    setSelectedVehicleId,
    accidents,
    logs,
    v2vRadiusMeters,
    trustHistory,
  } = useSimulation();

  const trustTrend = trustHistory[selectedVehicle.id] ?? [
    { t: 0, score: selectedVehicle.trustScore },
  ];

  const latestAccident = accidents[0] ?? null;
  const driverHistory = logs.filter(
    (l) =>
      l.senderId === selectedVehicle.id ||
      l.receiverId === selectedVehicle.id ||
      l.category === 'ALERT' ||
      l.category === 'ACTION'
  );

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-extrabold text-slate-900">Driver In-Vehicle OBU Cockpit</h1>
          <p className="text-sm text-slate-500">
            Live telemetry, 4-factor trust, connected V2V peers &amp; real-time hazard history (zero static demo data)
          </p>
        </div>

        <div className="flex items-center gap-2">
          <label className="text-xs font-semibold text-slate-600">Active Vehicle:</label>
          <select
            value={selectedVehicleId}
            onChange={(e) => setSelectedVehicleId(e.target.value)}
            className="rounded-lg border border-slate-200 bg-white px-3 py-1.5 text-sm font-semibold"
          >
            {vehicles.map((v) => (
              <option key={v.id} value={v.id}>
                {v.id} ({v.plate})
              </option>
            ))}
          </select>
          <Link to="/simulation" className="btn-primary py-1.5 text-xs">
            Live Map
          </Link>
        </div>
      </div>

      {latestAccident && !latestAccident.cleared ? (
        <div className="card flex flex-wrap items-center justify-between gap-3 border-red-300 bg-red-50 p-4">
          <div className="flex items-start gap-3">
            <AlertTriangle className="mt-0.5 h-5 w-5 shrink-0 text-red-600" />
            <div>
              <div className="text-sm font-extrabold text-red-900">
                Active Collision Alert — {latestAccident.roadName} ({latestAccident.severity})
              </div>
              <div className="mt-0.5 text-xs text-red-800">
                Involved: {latestAccident.involvedPlates.join(' & ')} · Police &amp; Rescue 1122
                dispatched · Blockage remaining: {latestAccident.blockageRemainingSec}s
              </div>
            </div>
          </div>
          <Link to="/emergency-routing" className="btn-primary bg-red-600 hover:bg-red-700 text-xs">
            View Detour Route
          </Link>
        </div>
      ) : (
        <div className="card flex items-center gap-2.5 border-emerald-200 bg-emerald-50/70 px-4 py-3 text-xs font-semibold text-emerald-800">
          <ShieldCheck className="h-4 w-4 text-emerald-600" />
          No active road collisions ahead. All corridors clear for {selectedVehicle.id} ({selectedVehicle.plate}).
        </div>
      )}

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <div className="card p-5">
          <div className="flex items-center justify-between text-xs font-semibold text-slate-500">
            <span>Live Speed</span>
            <Gauge className="h-4 w-4 text-[#EA580C]" />
          </div>
          <div className="mt-2 text-3xl font-extrabold text-slate-900">
            {selectedVehicle.speedKmh.toFixed(1)}{' '}
            <span className="text-sm font-semibold text-slate-500">km/h</span>
          </div>
          <div className="mt-1 text-xs text-slate-500">Action: {selectedVehicle.safetyAction}</div>
        </div>

        <div className="card p-5">
          <div className="flex items-center justify-between text-xs font-semibold text-slate-500">
            <span>Composite Trust</span>
            <ShieldCheck className="h-4 w-4 text-emerald-600" />
          </div>
          <div className="mt-2 text-3xl font-extrabold text-emerald-600">
            {selectedVehicle.trustScore.toFixed(1)}
          </div>
          <div className="mt-1 text-xs text-slate-500">
            Status:{' '}
            {selectedVehicle.trustScore >= 80
              ? 'Trusted'
              : selectedVehicle.trustScore >= 40
              ? 'Suspicious'
              : 'Untrusted'}
          </div>
        </div>

        <div className="card p-5">
          <div className="flex items-center justify-between text-xs font-semibold text-slate-500">
            <span>Connected V2V Peers</span>
            <Radio className="h-4 w-4 text-blue-600" />
          </div>
          <div className="mt-2 text-3xl font-extrabold text-blue-600">
            {selectedVehicle.connectedPeerIds.length}
          </div>
          <div className="mt-1 text-xs text-slate-500">
            Within {v2vRadiusMeters}m radio horizon
          </div>
        </div>

        <div className="card p-5">
          <div className="flex items-center justify-between text-xs font-semibold text-slate-500">
            <span>OBU Packets (Tx / Rx)</span>
            <Car className="h-4 w-4 text-slate-600" />
          </div>
          <div className="mt-2 text-2xl font-extrabold text-slate-900">
            {selectedVehicle.sentCount} / {selectedVehicle.receivedCount}
          </div>
          <div className="mt-1 text-xs text-slate-500">
            Coords: ({selectedVehicle.x.toFixed(1)}m, {selectedVehicle.y.toFixed(1)}m)
          </div>
        </div>
      </div>

      <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
        <div className="card p-5">
          <h2 className="mb-3 text-base font-bold text-slate-900">
            Live 4-Factor Trust Breakdown ({selectedVehicle.id})
          </h2>
          <div className="space-y-3">
            {[
              ['Direct Observation (40%)', selectedVehicle.trustFactors.direct_observation],
              ['Historical Behavior (30%)', selectedVehicle.trustFactors.historical_behavior],
              ['Communication Consistency (20%)', selectedVehicle.trustFactors.communication_consistency],
              ['XAI Confidence (10%)', selectedVehicle.trustFactors.xai_confidence],
            ].map(([label, val]) => (
              <div key={label as string}>
                <div className="flex justify-between text-xs font-semibold text-slate-700">
                  <span>{label}</span>
                  <span>{(val as number).toFixed(1)}%</span>
                </div>
                <div className="mt-1 h-2 overflow-hidden rounded-full bg-slate-100">
                  <div
                    className="h-full rounded-full bg-[#EA580C]"
                    style={{ width: `${Math.min(100, Math.max(0, val as number))}%` }}
                  />
                </div>
              </div>
            ))}
          </div>
        </div>

        <div className="card p-5">
          <h2 className="mb-3 text-base font-bold text-slate-900">
            Nearest Connected V2V Peers (Closest-First)
          </h2>
          {selectedVehicle.connectedPeerIds.length > 0 ? (
            <div className="space-y-2">
              {selectedVehicle.connectedPeerIds.map((pid) => {
                const peer = vehicles.find((v) => v.id === pid);
                return (
                  <div
                    key={pid}
                    className="flex items-center justify-between rounded-lg border border-slate-200 bg-slate-50 px-3.5 py-2.5 text-xs"
                  >
                    <div>
                      <span className="font-bold text-slate-900">{pid}</span>{' '}
                      <span className="text-slate-500">({peer?.plate})</span>
                      <div className="text-[11px] text-slate-500">
                        {peer?.speedKmh.toFixed(0)} km/h · {peer?.safetyAction}
                      </div>
                    </div>
                    <span className="badge-emerald font-mono">
                      {selectedVehicle.peerDistances[pid]?.toFixed(1)} m
                    </span>
                  </div>
                );
              })}
            </div>
          ) : (
            <div className="rounded-lg border border-dashed border-slate-200 p-6 text-center text-xs text-slate-400">
              No peer vehicles currently inside {v2vRadiusMeters}m radius.
            </div>
          )}
        </div>
      </div>

      <div className="card p-5">
        <div className="mb-3 flex items-center justify-between">
          <h2 className="flex items-center gap-2 text-base font-bold text-slate-900">
            <TrendingUp className="h-4 w-4 text-[#EA580C]" />
            Live Trust Score Trend ({selectedVehicle.id} · {selectedVehicle.plate})
          </h2>
          <span className="badge-emerald">Current: {selectedVehicle.trustScore.toFixed(1)} / 100</span>
        </div>
        <div className="h-48">
          <ResponsiveContainer width="100%" height="100%">
            <AreaChart data={trustTrend} margin={{ left: 0, right: 12, top: 8, bottom: 0 }}>
              <defs>
                <linearGradient id="trustGrad" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="5%" stopColor="#F97316" stopOpacity={0.35} />
                  <stop offset="95%" stopColor="#F97316" stopOpacity={0.02} />
                </linearGradient>
              </defs>
              <CartesianGrid strokeDasharray="3 3" stroke="#E2E8F0" />
              <XAxis dataKey="t" tick={{ fontSize: 10 }} unit="s" />
              <YAxis domain={[0, 100]} tick={{ fontSize: 10 }} />
              <Tooltip />
              <Area
                type="monotone"
                dataKey="score"
                name="Trust Score"
                stroke="#F97316"
                strokeWidth={2.2}
                fill="url(#trustGrad)"
              />
            </AreaChart>
          </ResponsiveContainer>
        </div>
      </div>

      <div className="card p-5">
        <h2 className="mb-3 text-base font-bold text-slate-900">
          Live Driver Event History ({driverHistory.length} Events)
        </h2>
        <div className="max-h-64 space-y-2 overflow-y-auto">
          {driverHistory.slice(0, 20).map((e) => (
            <div
              key={e.id}
              className="flex items-start justify-between rounded-lg border border-slate-100 bg-slate-50 px-3.5 py-2 text-xs"
            >
              <div>
                <div className="font-bold text-slate-900">{e.title}</div>
                <div className="text-slate-600">{e.detail}</div>
              </div>
              <span className="shrink-0 font-mono text-[11px] text-slate-400">
                {e.elapsedSec.toFixed(1)}s
              </span>
            </div>
          ))}
          {driverHistory.length === 0 && (
            <div className="py-6 text-center text-xs text-slate-400">
              No events recorded for {selectedVehicle.id} yet. Watch the live simulation to generate telemetry events.
            </div>
          )}
        </div>
      </div>
    </div>
  );
};
