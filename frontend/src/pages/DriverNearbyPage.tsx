import React from 'react';
import { Link } from 'react-router-dom';
import { Radio, ShieldCheck, Sparkles } from 'lucide-react';
import { useSimulation } from '../context/SimulationContext';

export const DriverNearbyPage: React.FC = () => {
  const {
    vehicles,
    selectedVehicle,
    selectedVehicleId,
    setSelectedVehicleId,
    v2vRadiusMeters,
    activeLinks,
  } = useSimulation();

  const peers = vehicles
    .filter((v) => v.id !== selectedVehicle.id)
    .map((v) => {
      const dx = v.x - selectedVehicle.x;
      const dy = v.y - selectedVehicle.y;
      const dist = Math.hypot(dx, dy);
      const link = activeLinks.find(
        (l) =>
          (l.fromId === selectedVehicle.id && l.toId === v.id) ||
          (l.toId === selectedVehicle.id && l.fromId === v.id)
      );
      return {
        vehicle: v,
        dx,
        dy,
        dist,
        connected: dist <= v2vRadiusMeters,
        link,
      };
    })
    .sort((a, b) => a.dist - b.dist);

  const radarRange = 140; // visual radar scope in meters

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-extrabold text-slate-900">
            Nearby Vehicles &amp; 300m Situational Radar
          </h1>
          <p className="text-sm text-slate-500">
            Live relative positions around {selectedVehicle.id} ({selectedVehicle.plate}) · Active V2V range: {v2vRadiusMeters}m
          </p>
        </div>

        <div className="flex items-center gap-2">
          <label className="text-xs font-semibold text-slate-600">Ego Vehicle:</label>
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
        </div>
      </div>

      <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
        {/* Live Circular Radar */}
        <div className="card flex flex-col items-center justify-center p-5 lg:col-span-5">
          <div className="mb-2 flex w-full items-center justify-between text-xs font-bold text-slate-600">
            <span className="flex items-center gap-1.5">
              <Radio className="h-4 w-4 text-[#F97316]" /> Live Radar Scope
            </span>
            <span className="badge-emerald">
              {peers.filter((p) => p.connected).length} V2V Connected
            </span>
          </div>

          <svg viewBox="-150 -150 300 300" className="h-72 w-72 rounded-full bg-[#0F172A] shadow-inner">
            {/* Concentric range rings */}
            {[45, 90, 135].map((r) => (
              <circle
                key={r}
                cx={0}
                cy={0}
                r={r}
                fill="none"
                stroke="#1E293B"
                strokeWidth="1.2"
              />
            ))}
            {/* Active V2V radius ring */}
            <circle
              cx={0}
              cy={0}
              r={(v2vRadiusMeters / radarRange) * 135}
              fill="rgba(249, 115, 22, 0.08)"
              stroke="#F97316"
              strokeWidth="1.5"
              strokeDasharray="5 4"
            />
            <line x1={-140} y1={0} x2={140} y2={0} stroke="#1E293B" strokeWidth="1" />
            <line x1={0} y1={-140} x2={0} y2={140} stroke="#1E293B" strokeWidth="1" />

            {/* Ego Vehicle at Center */}
            <circle cx={0} cy={0} r={7} fill="#F97316" stroke="#FFFFFF" strokeWidth="2" />
            <text x={0} y={17} textAnchor="middle" fontSize="9" fontWeight="bold" fill="#FED7AA">
              {selectedVehicle.id}
            </text>

            {/* Peer Blips */}
            {peers.map((p) => {
              if (p.dist > radarRange) return null;
              const px = (p.dx / radarRange) * 135;
              const py = (p.dy / radarRange) * 135;
              return (
                <g key={p.vehicle.id}>
                  {p.connected && (
                    <line
                      x1={0}
                      y1={0}
                      x2={px}
                      y2={py}
                      stroke={p.link?.riskLevel === 'HIGH' ? '#EF4444' : '#38BDF8'}
                      strokeWidth="1.2"
                      strokeOpacity="0.65"
                    />
                  )}
                  <circle
                    cx={px}
                    cy={py}
                    r={p.connected ? 5.5 : 4}
                    fill={
                      p.vehicle.isAttacking || p.vehicle.isCrashed
                        ? '#EF4444'
                        : p.connected
                        ? '#10B981'
                        : '#94A3B8'
                    }
                    stroke="#FFFFFF"
                    strokeWidth="1"
                  />
                  <text
                    x={px}
                    y={py - 8}
                    textAnchor="middle"
                    fontSize="8"
                    fontWeight="bold"
                    fill="#E2E8F0"
                  >
                    {p.vehicle.id}
                  </text>
                </g>
              );
            })}
          </svg>

          <div className="mt-3 flex flex-wrap justify-center gap-3 text-[11px] font-semibold text-slate-600">
            <span className="flex items-center gap-1">
              <span className="h-2.5 w-2.5 rounded-full bg-[#F97316]" /> You ({selectedVehicle.id})
            </span>
            <span className="flex items-center gap-1">
              <span className="h-2.5 w-2.5 rounded-full bg-emerald-500" /> Connected (&le; {v2vRadiusMeters}m)
            </span>
            <span className="flex items-center gap-1">
              <span className="h-2.5 w-2.5 rounded-full bg-slate-400" /> Radar Only
            </span>
          </div>
        </div>

        {/* Closest-First Peer Table */}
        <div className="card p-5 lg:col-span-7">
          <div className="mb-3 flex items-center justify-between">
            <h2 className="text-base font-bold text-slate-900">
              All Nearby Vehicles (Sorted Closest-First)
            </h2>
            <Link to="/driver/xai" className="btn-secondary py-1 text-xs">
              <Sparkles className="h-3.5 w-3.5 text-[#F97316]" /> Explain Peer AI
            </Link>
          </div>

          <div className="max-h-[420px] space-y-2 overflow-y-auto pr-1">
            {peers.map(({ vehicle: v, dist, connected, link }) => (
              <div
                key={v.id}
                className={`flex flex-wrap items-center justify-between gap-2 rounded-xl border px-3.5 py-2.5 text-xs ${
                  connected
                    ? 'border-emerald-200 bg-emerald-50/40'
                    : 'border-slate-200 bg-white'
                }`}
              >
                <div className="flex items-center gap-2.5">
                  <span
                    className="h-3 w-3 rounded-full"
                    style={{ backgroundColor: v.isCrashed ? '#DC2626' : v.color }}
                  />
                  <div>
                    <div className="font-extrabold text-slate-900">
                      {v.id} <span className="font-normal text-slate-500">({v.plate})</span>
                    </div>
                    <div className="text-[11px] text-slate-500">
                      {v.speedKmh.toFixed(0)} km/h · {v.safetyAction}
                    </div>
                  </div>
                </div>

                <div className="flex items-center gap-2">
                  <span className="flex items-center gap-1 text-[11px] font-semibold text-slate-600">
                    <ShieldCheck className="h-3.5 w-3.5 text-emerald-600" />
                    {v.trustScore.toFixed(0)}
                  </span>
                  <span className={connected ? 'badge-emerald font-mono' : 'badge-slate font-mono'}>
                    {dist.toFixed(1)} m
                  </span>
                  {link && link.riskLevel !== 'SAFE' && (
                    <span className={link.riskLevel === 'HIGH' ? 'badge-red' : 'badge-amber'}>
                      {link.riskLevel}
                    </span>
                  )}
                </div>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
};
