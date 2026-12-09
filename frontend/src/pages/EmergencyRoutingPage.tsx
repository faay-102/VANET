import React, { useEffect, useState } from 'react';
import { AlertTriangle, CheckCircle2, KeyRound, Navigation, ShieldAlert, XCircle } from 'lucide-react';
import { vanetApi } from '../api/client';
import { useAuth } from '../context/AuthContext';
import { useSimulation } from '../context/SimulationContext';
import type {
  EmergencyVehicleRecord,
  EmergencyVerifyResponse,
  RouteRecommendResponse,
  RoutingNetworkResponse,
} from '../types/vanet';

const NODE_POS: Record<string, { x: number; y: number; labelDy: number }> = {
  A: { x: 80, y: 185, labelDy: 40 },
  B: { x: 255, y: 78, labelDy: -34 },
  C: { x: 430, y: 185, labelDy: 40 },
  D: { x: 255, y: 292, labelDy: 40 },
  E: { x: 575, y: 78, labelDy: -34 },
  F: { x: 685, y: 185, labelDy: 40 },
};

const EDGE_LABEL_OFFSET: Record<string, { dx: number; dy: number }> = {
  ROAD_AB: { dx: -34, dy: -18 },
  ROAD_BC: { dx: 12, dy: -22 },
  ROAD_AD: { dx: -34, dy: 20 },
  ROAD_DC: { dx: 34, dy: 20 },
  ROAD_CE: { dx: -6, dy: 14 },
  ROAD_EF: { dx: 34, dy: -18 },
  ROAD_CF: { dx: 0, dy: 24 },
};

function mapSimRoadToGraphIds(roadName: string): string[] {
  const lower = roadName.toLowerCase();
  if (lower.includes('central hub')) return ['ROAD_BC', 'ROAD_CE'];
  if (lower.includes('north main')) return ['ROAD_BC'];
  if (lower.includes('south main')) return ['ROAD_DC'];
  if (lower.includes('west central')) return ['ROAD_AD'];
  if (lower.includes('east central')) return ['ROAD_CE'];
  if (lower.includes('north arterial') || lower.includes('north bypass')) return ['ROAD_AB'];
  if (lower.includes('south arterial') || lower.includes('south bypass')) return ['ROAD_CF'];
  if (lower.includes('east arterial')) return ['ROAD_EF'];
  return ['ROAD_BC'];
}

export const EmergencyRoutingPage: React.FC = () => {
  const { user } = useAuth();
  const { accidents } = useSimulation();
  const isAdmin = user?.role === 'ADMIN';
  const [tab, setTab] = useState<'routing' | 'emergency'>('routing');
  const activeSimAccident = accidents.find((a) => !a.cleared) ?? null;

  const [network, setNetwork] = useState<RoutingNetworkResponse | null>(null);
  const [networkErr, setNetworkErr] = useState<string | null>(null);
  const [source, setSource] = useState('A');
  const [destination, setDestination] = useState('F');
  const [algorithm, setAlgorithm] = useState<'astar' | 'dijkstra'>('astar');
  const [vehicleType, setVehicleType] = useState('Ambulance');
  const [blockedRoads, setBlockedRoads] = useState<string[]>([]);
  const [routeRes, setRouteRes] = useState<RouteRecommendResponse | null>(null);
  const [routingErr, setRoutingErr] = useState<string | null>(null);

  const [emVehicles, setEmVehicles] = useState<EmergencyVehicleRecord[]>([]);
  const [regId, setRegId] = useState('');
  const [regType, setRegType] = useState('Ambulance');
  const [regPlate, setRegPlate] = useState('');
  const [regOp, setRegOp] = useState('');
  const [verifyVehId, setVerifyVehId] = useState('');
  const [verifyType, setVerifyType] = useState('');
  const [verifyToken, setVerifyToken] = useState('');
  const [verifyRes, setVerifyRes] = useState<EmergencyVerifyResponse | null>(null);
  const [emMsg, setEmMsg] = useState<string | null>(null);

  const loadAll = async () => {
    setNetworkErr(null);
    try {
      const net = await vanetApi.getRoutingNetwork();
      setNetwork(net);
      const backendBlocked = net.edges.filter((e) => e.is_blocked).map((e) => e.road_id);
      setBlockedRoads((prev) => (prev.length > 0 ? prev : backendBlocked));
      if (isAdmin) {
        const ems = await vanetApi.getEmergencyVehicles();
        setEmVehicles(ems);
        if (ems.length > 0 && !verifyToken) {
          setVerifyVehId(ems[0].vehicle_id);
          setVerifyType(ems[0].vehicle_type);
          setVerifyToken(ems[0].authorization_id);
        }
      }
    } catch (err) {
      setNetwork(null);
      setNetworkErr(
        err instanceof Error
          ? err.message
          : 'Unable to fetch road graph from FastAPI (/api/v1/routing/network).'
      );
    }
  };

  useEffect(() => {
    loadAll();
  }, []);

  // Auto-sync active V2V Simulator accidents onto the A-F routing graph & recompute detour
  useEffect(() => {
    if (!activeSimAccident) return;
    const syncedRoads = mapSimRoadToGraphIds(activeSimAccident.roadName);
    setBlockedRoads(syncedRoads);
    vanetApi
      .recommendRoute({
        vehicle_id: 'AMB-701',
        source,
        destination,
        vehicle_type: vehicleType,
        algorithm,
        blocked_roads: syncedRoads,
      })
      .then((res) => setRouteRes(res))
      .catch(() => {});
    loadAll();
  }, [activeSimAccident?.id]);

  const toggleBlocked = (roadId: string) => {
    setBlockedRoads((prev) =>
      prev.includes(roadId) ? prev.filter((r) => r !== roadId) : [...prev, roadId]
    );
  };

  const runRouting = async () => {
    setRoutingErr(null);
    try {
      const res = await vanetApi.recommendRoute({
        vehicle_id: 'AMB-701',
        source,
        destination,
        vehicle_type: vehicleType,
        algorithm,
        blocked_roads: blockedRoads,
      });
      setRouteRes(res);
    } catch (err) {
      setRouteRes(null);
      setRoutingErr(err instanceof Error ? err.message : 'Route computation failed.');
    }
  };

  const handleRegisterEmergency = async (e: React.FormEvent) => {
    e.preventDefault();
    setEmMsg(null);
    try {
      const res = await vanetApi.registerEmergencyVehicle({
        vehicle_id: regId,
        vehicle_type: regType,
        registration_number: regPlate,
        operator_name: regOp,
      });
      setVerifyVehId(res.vehicle.vehicle_id);
      setVerifyType(res.vehicle.vehicle_type);
      setVerifyToken(res.signed_token);
      setEmMsg(`Registered ${res.vehicle.vehicle_id} & issued signed HMAC-SHA256 VNT1 token.`);
      await loadAll();
    } catch (err) {
      setEmMsg(err instanceof Error ? err.message : 'Registration failed.');
    }
  };

  const handleVerify = async (overrideToken?: string, overrideVeh?: string) => {
    try {
      const res = await vanetApi.verifyEmergencyClaim({
        vehicle_id: overrideVeh ?? verifyVehId,
        emergency_type: verifyType,
        authorization_id: overrideToken ?? verifyToken,
      });
      setVerifyRes(res);
    } catch (err) {
      setEmMsg(err instanceof Error ? err.message : 'Verification failed.');
    }
  };

  const isEdgeOnPrimary = (u: string, v: string) => {
    const path = routeRes?.recommended_route ?? [];
    for (let i = 0; i < path.length - 1; i++) {
      if ((path[i] === u && path[i + 1] === v) || (path[i] === v && path[i + 1] === u)) {
        return true;
      }
    }
    return false;
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-extrabold text-[#EA580C]">
            {isAdmin ? 'Emergency Authentication & Detour Routing' : 'Safe Route Planner'}
          </h1>
          <p className="text-sm text-slate-500">
            {isAdmin
              ? 'FastAPI Urban Road Network (A–F) A*/Dijkstra solver & HMAC-SHA256 VNT1 credential verification'
              : 'Live FastAPI A*/Dijkstra detour planner avoiding blocked roads and accident zones'}
          </p>
        </div>

        {isAdmin && (
          <div className="flex rounded-lg bg-slate-200/70 p-1 text-sm font-semibold">
            <button
              onClick={() => setTab('routing')}
              className={`rounded-md px-4 py-1.5 transition ${
                tab === 'routing' ? 'bg-white text-[#EA580C] shadow-sm' : 'text-slate-600'
              }`}
            >
              A* &amp; Dijkstra Routing
            </button>
            <button
              onClick={() => setTab('emergency')}
              className={`rounded-md px-4 py-1.5 transition ${
                tab === 'emergency' ? 'bg-white text-[#EA580C] shadow-sm' : 'text-slate-600'
              }`}
            >
              HMAC-SHA256 Emergency Auth
            </button>
          </div>
        )}
      </div>

      {activeSimAccident && (
        <div className="card flex flex-wrap items-center justify-between gap-2 border-l-4 border-l-red-600 bg-red-50/70 px-4 py-3 text-xs">
          <div className="flex items-center gap-2 font-bold text-red-900">
            <AlertTriangle className="h-4 w-4 shrink-0 text-red-600" />
            Live V2V Simulator Sync: {activeSimAccident.roadName} blocked ({mapSimRoadToGraphIds(activeSimAccident.roadName).join(', ')}) — detour auto-computed!
          </div>
          <span className="badge-red">{activeSimAccident.involvedIds.join(' × ')}</span>
        </div>
      )}

      {(!isAdmin || tab === 'routing') ? (
        <div className="grid grid-cols-1 gap-6 xl:grid-cols-3">
          <div className="card space-y-4 p-5">
            <h2 className="flex items-center gap-2 text-base font-bold text-slate-900">
              <Navigation className="h-4 w-4 text-[#EA580C]" />
              Route Parameters
            </h2>

            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="text-xs font-semibold text-slate-600">Source Node</label>
                <select
                  value={source}
                  onChange={(e) => setSource(e.target.value)}
                  disabled={!network}
                  className="mt-1 w-full rounded-lg border border-slate-200 px-2.5 py-2 text-sm disabled:bg-slate-100"
                >
                  {(network?.nodes ?? []).map((n) => (
                    <option key={n.id} value={n.id}>
                      {n.id} — {n.short_name}
                    </option>
                  ))}
                </select>
              </div>
              <div>
                <label className="text-xs font-semibold text-slate-600">Destination</label>
                <select
                  value={destination}
                  onChange={(e) => setDestination(e.target.value)}
                  disabled={!network}
                  className="mt-1 w-full rounded-lg border border-slate-200 px-2.5 py-2 text-sm disabled:bg-slate-100"
                >
                  {(network?.nodes ?? []).map((n) => (
                    <option key={n.id} value={n.id}>
                      {n.id} — {n.short_name}
                    </option>
                  ))}
                </select>
              </div>
            </div>

            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="text-xs font-semibold text-slate-600">Algorithm</label>
                <select
                  value={algorithm}
                  onChange={(e) => setAlgorithm(e.target.value as 'astar' | 'dijkstra')}
                  className="mt-1 w-full rounded-lg border border-slate-200 px-2.5 py-2 text-sm"
                >
                  <option value="astar">A* Heuristic</option>
                  <option value="dijkstra">Dijkstra Shortest-Path</option>
                </select>
              </div>
              <div>
                <label className="text-xs font-semibold text-slate-600">Vehicle Type</label>
                <select
                  value={vehicleType}
                  onChange={(e) => setVehicleType(e.target.value)}
                  className="mt-1 w-full rounded-lg border border-slate-200 px-2.5 py-2 text-sm"
                >
                  <option value="Ambulance">Ambulance (Priority)</option>
                  <option value="Police">Police (Priority)</option>
                  <option value="Standard">Standard Civilian</option>
                </select>
              </div>
            </div>

            <div>
              <label className="text-xs font-semibold text-slate-600">
                Road Segment Blockages (click to toggle)
              </label>
              <div className="mt-2 flex flex-wrap gap-1.5">
                {network?.edges && network.edges.length > 0 ? (
                  network.edges.map((edge) => {
                    const active = blockedRoads.includes(edge.road_id);
                    return (
                      <button
                        key={edge.road_id}
                        type="button"
                        onClick={() => toggleBlocked(edge.road_id)}
                        className={`rounded-md px-2.5 py-1 text-xs font-semibold transition ${
                          active
                            ? 'bg-red-600 text-white'
                            : 'bg-slate-100 text-slate-700 hover:bg-slate-200'
                        }`}
                      >
                        {edge.road_id}
                      </button>
                    );
                  })
                ) : (
                  <span className="text-xs text-slate-400">
                    Waiting for road segments from FastAPI backend...
                  </span>
                )}
              </div>
            </div>

            {routingErr && (
              <div className="rounded-lg bg-red-50 p-2.5 text-xs font-medium text-red-700">
                {routingErr}
              </div>
            )}

            <button onClick={runRouting} className="btn-primary w-full py-2.5">
              Compute Optimal Route &amp; Alternatives
            </button>
          </div>

          <div className="card space-y-4 p-5 xl:col-span-2">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <div>
                <h2 className="text-base font-bold text-slate-900">
                  Simulated Urban Road Graph
                </h2>
                <p className="text-xs text-slate-500">
                  Weighted cost: 40% Distance · 40% Congestion · 20% Risk — click any road to block/unblock
                </p>
              </div>
              <div className="flex items-center gap-3 text-[11px] font-semibold">
                <span className="flex items-center gap-1.5 text-emerald-700">
                  <span className="h-2.5 w-2.5 rounded-full bg-emerald-500" /> Primary
                </span>
                <span className="flex items-center gap-1.5 text-red-600">
                  <span className="h-2.5 w-2.5 rounded-full bg-red-500" /> Blocked
                </span>
                <span className="flex items-center gap-1.5 text-orange-600">
                  <span className="h-2.5 w-2.5 rounded-full bg-[#F97316]" /> Start / End
                </span>
              </div>
            </div>

            <div className="overflow-hidden rounded-2xl border border-slate-800 bg-[#0F172A] p-3 shadow-inner">
              {network ? (
              <svg viewBox="0 0 765 360" className="h-80 w-full">
                <defs>
                  <pattern id="route-grid" width="24" height="24" patternUnits="userSpaceOnUse">
                    <circle cx="2" cy="2" r="1" fill="#1E293B" />
                  </pattern>
                </defs>
                <rect width="765" height="360" fill="url(#route-grid)" />

                {network.edges.map((e) => {
                  const p1 = NODE_POS[e.from];
                  const p2 = NODE_POS[e.to];
                  if (!p1 || !p2) return null;
                  const blocked = blockedRoads.includes(e.road_id);
                  const primary = isEdgeOnPrimary(e.from, e.to);
                  const off = EDGE_LABEL_OFFSET[e.road_id] ?? { dx: 0, dy: -14 };
                  const lx = (p1.x + p2.x) / 2 + off.dx;
                  const ly = (p1.y + p2.y) / 2 + off.dy;
                  const pillLabel = blocked
                    ? `${e.road_id} · BLOCKED`
                    : `${e.road_id} (${e.distance_km} km)`;
                  const pillW = pillLabel.length * 6.3 + 16;

                  return (
                    <g
                      key={e.road_id}
                      onClick={() => toggleBlocked(e.road_id)}
                      className="cursor-pointer group"
                    >
                      {/* Wide invisible click hitbox */}
                      <line
                        x1={p1.x}
                        y1={p1.y}
                        x2={p2.x}
                        y2={p2.y}
                        stroke="transparent"
                        strokeWidth={18}
                      />
                      {/* Soft emerald glow behind primary route */}
                      {primary && !blocked && (
                        <line
                          x1={p1.x}
                          y1={p1.y}
                          x2={p2.x}
                          y2={p2.y}
                          stroke="#10B981"
                          strokeWidth={11}
                          strokeOpacity={0.22}
                          strokeLinecap="round"
                        />
                      )}
                      <line
                        x1={p1.x}
                        y1={p1.y}
                        x2={p2.x}
                        y2={p2.y}
                        stroke={blocked ? '#EF4444' : primary ? '#10B981' : '#475569'}
                        strokeWidth={primary ? 4.8 : blocked ? 3.8 : 3}
                        strokeDasharray={blocked ? '8 6' : undefined}
                        strokeLinecap="round"
                      />
                      {/* Clean Rounded Pill Badge (Zero Overlap) */}
                      <rect
                        x={lx - pillW / 2}
                        y={ly - 11}
                        width={pillW}
                        height={22}
                        rx={11}
                        fill={blocked ? '#450A0A' : primary ? '#064E3B' : '#1E293B'}
                        stroke={blocked ? '#EF4444' : primary ? '#10B981' : '#334155'}
                        strokeWidth={1.1}
                      />
                      <text
                        x={lx}
                        y={ly + 3.5}
                        textAnchor="middle"
                        fontSize="10.5"
                        fontWeight="700"
                        fill={blocked ? '#FCA5A5' : primary ? '#6EE7B7' : '#CBD5E1'}
                      >
                        {pillLabel}
                      </text>
                    </g>
                  );
                })}

                {network.nodes.map((meta) => {
                  const pos = NODE_POS[meta.id];
                  if (!pos) return null;
                  const isEnd = meta.id === source || meta.id === destination;
                  return (
                    <g key={meta.id}>
                      {isEnd && (
                        <circle
                          cx={pos.x}
                          cy={pos.y}
                          r={27}
                          fill="#F97316"
                          fillOpacity={0.22}
                        />
                      )}
                      <circle
                        cx={pos.x}
                        cy={pos.y}
                        r={21}
                        fill={isEnd ? '#F97316' : '#1E293B'}
                        stroke={isEnd ? '#FFEDD5' : '#94A3B8'}
                        strokeWidth="2.4"
                      />
                      <text
                        x={pos.x}
                        y={pos.y + 5}
                        textAnchor="middle"
                        fontSize="14"
                        fontWeight="800"
                        fill="#FFFFFF"
                      >
                        {meta.id}
                      </text>
                      <text
                        x={pos.x}
                        y={pos.y + pos.labelDy}
                        textAnchor="middle"
                        fontSize="11.5"
                        fontWeight="600"
                        fill={isEnd ? '#FED7AA' : '#E2E8F0'}
                      >
                        {meta.short_name}
                      </text>
                    </g>
                  );
                })}
              </svg>
              ) : (
                <div className="flex h-80 items-center justify-center px-6 text-center text-xs font-medium text-slate-300">
                  {networkErr ?? 'Loading live road topology from FastAPI backend...'}
                </div>
              )}
            </div>

            {routeRes && (
              <div className="space-y-3">
                <div className="rounded-xl border border-emerald-200 bg-emerald-50 p-4">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <div className="text-sm font-extrabold text-emerald-900">
                      Primary ({routeRes.algorithm_used}): {routeRes.recommended_route.join(' → ')}
                    </div>
                    <div className="text-xs font-bold text-emerald-800">
                      {routeRes.distance_km} km · ETA {routeRes.eta} min
                    </div>
                  </div>
                  <div className="mt-1 text-xs text-emerald-800">
                    {routeRes.recommended_route_names.join(' → ')}
                  </div>
                  <div className="mt-1 text-xs text-emerald-700">{routeRes.reason}</div>
                </div>

                {routeRes.alternatives.length > 0 && (
                  <div className="space-y-2">
                    <div className="text-xs font-bold uppercase tracking-wide text-slate-500">
                      Ranked Backup Corridors (Iterative Segment Removal + Dijkstra)
                    </div>
                    {routeRes.alternatives.map((alt, i) => (
                      <div
                        key={i}
                        className="flex flex-wrap items-center justify-between rounded-lg border border-slate-200 bg-slate-50 px-3.5 py-2.5 text-xs"
                      >
                        <div>
                          <span className="font-bold text-slate-900">
                            Alt #{i + 1}: {alt.path.join(' → ')}
                          </span>
                          <span className="ml-2 text-slate-500">({alt.path_names.join(' → ')})</span>
                        </div>
                        <div className="font-semibold text-slate-700">
                          {alt.distance_km} km · {alt.eta_min} min · cost {alt.cost}
                        </div>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            )}
          </div>
        </div>
      ) : (
        <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
          <div className="card space-y-4 p-5">
            <h2 className="flex items-center gap-2 text-base font-bold text-slate-900">
              <KeyRound className="h-4 w-4 text-[#EA580C]" />
              Register Authorized Emergency Unit &amp; Issue VNT1 Token
            </h2>
            <form onSubmit={handleRegisterEmergency} className="space-y-3">
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="text-xs font-semibold text-slate-600">Vehicle ID</label>
                  <input
                    value={regId}
                    onChange={(e) => setRegId(e.target.value)}
                    placeholder="e.g. AMB-709"
                    required
                    className="mt-1 w-full rounded-lg border border-slate-200 px-3 py-1.5 text-sm"
                  />
                </div>
                <div>
                  <label className="text-xs font-semibold text-slate-600">Category</label>
                  <select
                    value={regType}
                    onChange={(e) => setRegType(e.target.value)}
                    className="mt-1 w-full rounded-lg border border-slate-200 px-3 py-1.5 text-sm"
                  >
                    <option value="Ambulance">Ambulance</option>
                    <option value="Police">Police</option>
                    <option value="Fire Brigade">Fire Brigade</option>
                    <option value="Rescue">Rescue</option>
                  </select>
                </div>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="text-xs font-semibold text-slate-600">Registration Plate</label>
                  <input
                    value={regPlate}
                    onChange={(e) => setRegPlate(e.target.value)}
                    placeholder="e.g. VNT-AMB-709"
                    required
                    className="mt-1 w-full rounded-lg border border-slate-200 px-3 py-1.5 text-sm"
                  />
                </div>
                <div>
                  <label className="text-xs font-semibold text-slate-600">Operator</label>
                  <input
                    value={regOp}
                    onChange={(e) => setRegOp(e.target.value)}
                    placeholder="e.g. Rescue 1122"
                    required
                    className="mt-1 w-full rounded-lg border border-slate-200 px-3 py-1.5 text-sm"
                  />
                </div>
              </div>
              <button type="submit" className="btn-primary w-full">
                Register &amp; Sign HMAC-SHA256 Token
              </button>
            </form>

            {emMsg && (
              <div className="rounded-lg bg-slate-100 p-3 text-xs font-medium text-slate-700">
                {emMsg}
              </div>
            )}

            <div className="pt-2">
              <div className="mb-2 text-xs font-bold uppercase text-slate-500">
                Active Authorized Emergency Fleet ({emVehicles.length})
              </div>
              <div className="max-h-48 space-y-2 overflow-y-auto">
                {emVehicles.map((ev) => (
                  <button
                    key={ev.vehicle_id}
                    type="button"
                    onClick={() => {
                      setVerifyVehId(ev.vehicle_id);
                      setVerifyType(ev.vehicle_type);
                      setVerifyToken(ev.authorization_id);
                    }}
                    className="flex w-full items-center justify-between rounded-lg border border-slate-200 px-3 py-2 text-left text-xs hover:bg-slate-50"
                  >
                    <div>
                      <span className="font-bold text-slate-900">{ev.vehicle_id}</span> ·{' '}
                      {ev.vehicle_type} ({ev.operator_name})
                    </div>
                    <span className="badge-emerald">VNT1 Signed</span>
                  </button>
                ))}
              </div>
            </div>
          </div>

          <div className="card space-y-4 p-5">
            <h2 className="flex items-center gap-2 text-base font-bold text-slate-900">
              <ShieldAlert className="h-4 w-4 text-blue-600" />
              Cryptographic Siren Verification (Constant-Time HMAC)
            </h2>

            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="text-xs font-semibold text-slate-600">Vehicle ID</label>
                <input
                  value={verifyVehId}
                  onChange={(e) => setVerifyVehId(e.target.value)}
                  className="mt-1 w-full rounded-lg border border-slate-200 px-3 py-1.5 text-sm"
                />
              </div>
              <div>
                <label className="text-xs font-semibold text-slate-600">Claimed Category</label>
                <input
                  value={verifyType}
                  onChange={(e) => setVerifyType(e.target.value)}
                  className="mt-1 w-full rounded-lg border border-slate-200 px-3 py-1.5 text-sm"
                />
              </div>
            </div>

            <div>
              <label className="text-xs font-semibold text-slate-600">
                HMAC-SHA256 Token (VNT1.&lt;payload&gt;.&lt;sig&gt;)
              </label>
              <textarea
                rows={3}
                value={verifyToken}
                onChange={(e) => setVerifyToken(e.target.value)}
                className="mt-1 w-full rounded-lg border border-slate-200 p-2.5 font-mono text-xs"
              />
            </div>

            <div className="flex flex-wrap gap-2">
              <button onClick={() => handleVerify()} className="btn-primary flex-1">
                Verify Token
              </button>
              <button
                onClick={() => handleVerify('AUTH_EMERGENCY_FAKE_PLAINTEXT', 'ROG_FAKE_AMB')}
                className="btn-secondary flex-1 text-red-600"
              >
                Test Forged Siren Rejection
              </button>
            </div>

            {verifyRes && (
              <div
                className={`rounded-xl border p-4 text-sm ${
                  verifyRes.is_authenticated
                    ? 'border-emerald-200 bg-emerald-50 text-emerald-900'
                    : 'border-red-200 bg-red-50 text-red-900'
                }`}
              >
                <div className="flex items-center gap-2 font-extrabold">
                  {verifyRes.is_authenticated ? (
                    <CheckCircle2 className="h-5 w-5 text-emerald-600" />
                  ) : (
                    <XCircle className="h-5 w-5 text-red-600" />
                  )}
                  {verifyRes.is_authenticated
                    ? 'VERIFIED — Emergency Green Wave Authorized'
                    : 'REJECTED — Fake / Unverified Siren Blocked'}
                </div>
                <p className="mt-1.5 text-xs">{verifyRes.reason}</p>
              </div>
            )}
          </div>
        </div>
      )}
    </div>
  );
};
