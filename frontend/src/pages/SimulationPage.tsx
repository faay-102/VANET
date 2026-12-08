import React, { useEffect, useState } from 'react';
import {
  AlertOctagon,
  AlertTriangle,
  ArrowLeft,
  Car,
  Compass,
  Crosshair,
  Flame,
  Gauge,
  Link2,
  Pause,
  Play,
  Radio,
  RotateCcw,
  ShieldAlert,
  ShieldCheck,
  Sparkles,
  Wifi,
  WifiOff,
  X,
  Zap,
} from 'lucide-react';
import { IntersectionCanvas } from '../components/IntersectionCanvas';
import { useSimulation, type AccidentZone } from '../context/SimulationContext';

function fmtClock(sec: number): string {
  const m = Math.floor(sec / 60).toString().padStart(2, '0');
  const s = Math.floor(sec % 60).toString().padStart(2, '0');
  return `${m}:${s}`;
}

function compassLabel(headingRad: number): string {
  const deg = ((headingRad * 180) / Math.PI + 90 + 360) % 360;
  const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
  return `${dirs[Math.floor(((deg + 22.5) / 45) % 8)]} (${Math.round(deg)}°)`;
}

export const SimulationPage: React.FC = () => {
  const {
    mode,
    isRunning,
    elapsedSec,
    v2vRadiusMeters,
    followSelected,
    vehicles,
    activeLinks,
    logs,
    accidents,
    selectedVehicleId,
    selectedVehicle,
    preventedCount,
    lifecycle,
    wsConnected,
    trafficDensity,
    setMode,
    toggleRunning,
    cycleV2VRadius,
    toggleFollowSelected,
    setTrafficDensity,
    setSelectedVehicleId,
    resetSimulation,
    triggerFakeRoamer,
    triggerFakeSiren,
    triggerUnverifiedRumor,
    triggerSybilAttack,
    triggerGpsJamming,
    triggerManualAccident,
  } = useSimulation();

  const [tab, setTab] = useState<'status' | 'vehicles' | 'logs'>('status');
  const [filter, setFilter] = useState<'V2V' | 'ALERTS' | 'ACTIONS'>('V2V');
  const [carDetailOpen, setCarDetailOpen] = useState(false);
  const [accidentZone, setAccidentZone] = useState<AccidentZone>('hub');

  const activeAccident = accidents.find((a) => !a.cleared) ?? null;

  useEffect(() => {
    if (activeAccident) {
      setFilter('ALERTS');
    }
  }, [activeAccident?.id]);

  const openVehicleDetail = (vid: string) => {
    setSelectedVehicleId(vid);
    setCarDetailOpen(true);
  };

  const highestRisk = activeLinks.some((l) => l.riskLevel === 'HIGH')
    ? 'HIGH'
    : activeLinks.some((l) => l.riskLevel === 'MEDIUM')
    ? 'MEDIUM'
    : activeLinks.some((l) => l.riskLevel === 'LOW')
    ? 'LOW'
    : 'SAFE';

  const filteredLogs = logs.filter((l) => {
    if (filter === 'V2V') return l.category === 'V2V';
    if (filter === 'ALERTS')
      return l.category === 'ALERT' || l.category === 'POLICE' || l.category === 'RESCUE';
    return l.category === 'ACTION';
  });

  // Live V2V connections specifically for the clicked/selected vehicle (closest-first)
  const selectedLinks = activeLinks
    .filter((l) => l.fromId === selectedVehicle?.id || l.toId === selectedVehicle?.id)
    .sort((a, b) => a.distanceMeters - b.distanceMeters);

  const selectedVehicleLogs = logs.filter(
    (l) => l.senderId === selectedVehicle?.id || l.receiverId === selectedVehicle?.id
  );

  return (
    <div className="space-y-4">
      {/* TRAFFIX Single-Row Control Header */}
      <div className="card flex items-center justify-between gap-2 overflow-x-auto px-3.5 py-2.5">
        <div className="flex shrink-0 items-center gap-2">
          <span className="inline-flex items-center gap-1.5 whitespace-nowrap rounded-full bg-emerald-50 px-2.5 py-1 text-[11px] font-bold text-emerald-700 ring-1 ring-emerald-200">
            <span className="h-1.5 w-1.5 animate-pulse rounded-full bg-emerald-500" />
            V2V · {fmtClock(elapsedSec)}
          </span>
          <span
            title={wsConnected ? 'WebSocket /ws/live connected (multi-tab sync active)' : 'WebSocket reconnecting'}
            className={`inline-flex items-center gap-1 whitespace-nowrap rounded-full px-2 py-1 text-[10px] font-bold ring-1 ${
              wsConnected
                ? 'bg-blue-50 text-blue-700 ring-blue-200'
                : 'bg-slate-100 text-slate-500 ring-slate-200'
            }`}
          >
            {wsConnected ? <Wifi className="h-3 w-3" /> : <WifiOff className="h-3 w-3" />}
            {wsConnected ? 'WS LIVE' : 'WS'}
          </span>

          <div className="flex shrink-0 rounded-lg bg-slate-100 p-0.5 text-[11px] font-bold">
            <button
              onClick={() => setMode('prevention')}
              className={`whitespace-nowrap rounded-md px-2.5 py-1.5 transition ${
                mode === 'prevention'
                  ? 'bg-[#F97316] text-white shadow-sm'
                  : 'text-slate-600 hover:text-slate-900'
              }`}
            >
              Accident Prevention
            </button>
            <button
              onClick={() => setMode('emergency')}
              className={`whitespace-nowrap rounded-md px-2.5 py-1.5 transition ${
                mode === 'emergency'
                  ? 'bg-[#F97316] text-white shadow-sm'
                  : 'text-slate-600 hover:text-slate-900'
              }`}
            >
              Emergency Mode
            </button>
          </div>
        </div>

        <div className="flex shrink-0 items-center gap-1.5">
          <button
            onClick={toggleRunning}
            className="btn-secondary whitespace-nowrap px-2.5 py-1.5 text-[11px]"
          >
            {isRunning ? <Pause className="h-3.5 w-3.5" /> : <Play className="h-3.5 w-3.5" />}
            {isRunning ? 'Pause' : 'Resume'}
          </button>
          <button
            onClick={() => resetSimulation()}
            className="btn-secondary whitespace-nowrap px-2.5 py-1.5 text-[11px]"
          >
            <RotateCcw className="h-3.5 w-3.5" /> Reset
          </button>
          <button
            onClick={triggerFakeRoamer}
            className="btn-secondary whitespace-nowrap px-2.5 py-1.5 text-[11px] text-red-600"
          >
            <ShieldAlert className="h-3.5 w-3.5" /> Fake Roamer
          </button>
          <button
            onClick={triggerSybilAttack}
            className="btn-secondary whitespace-nowrap px-2.5 py-1.5 text-[11px] text-purple-700"
          >
            <Zap className="h-3.5 w-3.5" /> Sybil
          </button>
          <button
            onClick={triggerGpsJamming}
            className="btn-secondary whitespace-nowrap px-2.5 py-1.5 text-[11px] text-orange-700"
          >
            <Radio className="h-3.5 w-3.5" /> GPS Jam
          </button>
          <button
            onClick={triggerFakeSiren}
            className="btn-secondary whitespace-nowrap px-2.5 py-1.5 text-[11px] text-amber-700"
          >
            <AlertOctagon className="h-3.5 w-3.5" /> Fake Siren
          </button>
          <button
            onClick={triggerUnverifiedRumor}
            className="btn-secondary whitespace-nowrap px-2.5 py-1.5 text-[11px] text-violet-700"
          >
            <Sparkles className="h-3.5 w-3.5" /> Rumor
          </button>
        </div>
      </div>

      {/* Scenario Controls: Manual Trigger Accident on Chosen Road + Traffic Density Slider */}
      <div className="card flex flex-wrap items-center justify-between gap-3 px-4 py-2.5 text-xs">
        <div className="flex flex-wrap items-center gap-2">
          <span className="font-bold text-slate-700">Trigger Road Accident:</span>
          <select
            value={accidentZone}
            onChange={(e) => setAccidentZone(e.target.value as AccidentZone)}
            className="rounded-lg border border-slate-200 bg-white px-2.5 py-1.5 text-xs font-semibold text-slate-800"
          >
            <option value="hub">Central Hub Intersection</option>
            <option value="north">North Main Avenue</option>
            <option value="south">South Main Avenue</option>
            <option value="east">East Central Avenue</option>
            <option value="west">West Central Avenue</option>
          </select>
          <button
            onClick={() => triggerManualAccident(accidentZone)}
            className="inline-flex items-center gap-1.5 rounded-lg bg-red-600 px-3 py-1.5 text-xs font-bold text-white shadow-sm transition hover:bg-red-700"
          >
            <Flame className="h-3.5 w-3.5" /> Trigger Accident &amp; Dispatch
          </button>
        </div>

        <div className="flex items-center gap-2.5">
          <span className="font-bold text-slate-700">Traffic Density:</span>
          <input
            type="range"
            min={8}
            max={24}
            value={trafficDensity}
            onChange={(e) => setTrafficDensity(Number(e.target.value))}
            className="w-28 accent-[#F97316]"
          />
          <span className="w-16 rounded-md bg-slate-100 px-2 py-0.5 text-center font-mono text-[11px] font-bold text-slate-700">
            {vehicles.length} cars
          </span>
        </div>
      </div>

      {/* Live Critical Accident Alert Banner (Appears Immediately on Collision) */}
      {activeAccident && (
        <div className="card animate-pulse border-2 border-red-500 bg-gradient-to-r from-red-600 via-red-600 to-orange-600 px-4 py-3 text-white shadow-lg">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div className="flex items-start gap-3">
              <div className="mt-0.5 flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-white/20">
                <AlertTriangle className="h-5 w-5 text-white" />
              </div>
              <div>
                <div className="text-sm font-extrabold uppercase tracking-wide">
                  ACCIDENT ALERT — COLLISION DETECTED ON {activeAccident.roadName}
                </div>
                <div className="mt-0.5 text-xs text-red-50">
                  Vehicles: <strong>{activeAccident.involvedIds.join(' × ')}</strong> (Plates:{' '}
                  {activeAccident.involvedPlates.join(', ')}) · Coordinates (
                  {activeAccident.x.toFixed(1)}m, {activeAccident.y.toFixed(1)}m)
                </div>
              </div>
            </div>
            <div className="flex flex-wrap items-center gap-2 text-[11px] font-bold">
              <span className="rounded-full bg-blue-700 px-2.5 py-1 text-white ring-1 ring-white/40">
                POL-601 DISPATCHED TO ROAD
              </span>
              <span className="rounded-full bg-emerald-700 px-2.5 py-1 text-white ring-1 ring-white/40">
                AMB-701 DISPATCHED TO ROAD
              </span>
            </div>
          </div>
        </div>
      )}

      {/* 10-Stage Emergency Progress Stepper */}
      {lifecycle && (
        <div className="card border-l-4 border-l-[#F97316] bg-gradient-to-r from-[#FFF7ED] via-white to-white px-4 py-3">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div>
              <div className="text-xs font-extrabold uppercase tracking-wide text-[#EA580C]">
                Stage {lifecycle.stage} of 10 · {lifecycle.label}
              </div>
              <div className="mt-1 flex flex-wrap items-center gap-3 text-xs text-slate-600">
                <span>
                  NW Police: <strong className="text-blue-700">{lifecycle.policeStatus}</strong>
                </span>
                <span>
                  SE Rescue 1122:{' '}
                  <strong className="text-emerald-700">{lifecycle.rescueStatus}</strong>
                </span>
                {lifecycle.greenWaveActive && (
                  <span className="badge-emerald">GREEN WAVE ACTIVE</span>
                )}
              </div>
            </div>
            {lifecycle.blockageRemainingSec > 0 && (
              <span className="badge-red font-mono text-xs">
                Blockage Timer: {fmtClock(lifecycle.blockageRemainingSec)}
              </span>
            )}
          </div>
          <div className="mt-2.5 grid grid-cols-10 gap-1">
            {Array.from({ length: 10 }, (_, idx) => {
              const s = idx + 1;
              return (
                <div
                  key={s}
                  className={`h-1.5 rounded-full transition-all ${
                    s <= lifecycle.stage ? 'bg-[#F97316]' : 'bg-slate-200'
                  }`}
                />
              );
            })}
          </div>
        </div>
      )}

      {/* Main Split: 68% Cinematic Unobstructed Canvas + 32% Right Telemetry / Car Connection Inspector */}
      <div className="grid grid-cols-1 gap-4 xl:grid-cols-12">
        <div className="xl:col-span-8">
          <IntersectionCanvas onVehicleClick={openVehicleDetail} />
        </div>

        {/* Right Panel: Clean 3-Tab Bar Always Visible + Click-to-Open Car Detail Screen Below */}
        <div className="card flex h-[490px] flex-col overflow-hidden lg:h-[580px] xl:col-span-4">
          <div className="grid grid-cols-3 border-b border-slate-200 bg-slate-50/90 text-xs font-bold">
            {(
              [
                ['status', 'Live status'],
                ['vehicles', `Vehicles (${vehicles.length})`],
                ['logs', `Logs (${logs.length})`],
              ] as const
            ).map(([k, lbl]) => (
              <button
                key={k}
                onClick={() => {
                  setTab(k);
                  setCarDetailOpen(false);
                }}
                className={`py-3 transition ${
                  !carDetailOpen && tab === k
                    ? 'border-b-2 border-[#F97316] bg-white text-[#F97316]'
                    : 'text-slate-500 hover:text-slate-800'
                }`}
              >
                {lbl}
              </button>
            ))}
          </div>

          <div className="flex-1 overflow-y-auto p-3.5 text-xs">
            {carDetailOpen && selectedVehicle ? (
              <div className="space-y-3.5">
                {/* Vehicle Inspector Subheader */}
                <div className="flex items-center justify-between rounded-xl border border-[#F97316]/25 bg-gradient-to-r from-[#FFF7ED] to-white px-3 py-2.5">
                  <div className="flex items-center gap-2">
                    <button
                      onClick={() => setCarDetailOpen(false)}
                      title="Back"
                      className="rounded-lg p-1 text-slate-500 hover:bg-white hover:text-slate-900"
                    >
                      <ArrowLeft className="h-4 w-4" />
                    </button>
                    <span
                      className="h-3 w-3 rounded-full ring-2 ring-white shadow-sm"
                      style={{
                        backgroundColor: selectedVehicle.isCrashed
                          ? '#DC2626'
                          : selectedVehicle.color,
                      }}
                    />
                    <div>
                      <div className="flex items-center gap-1.5 text-sm font-extrabold text-slate-900">
                        {selectedVehicle.id}
                        <span className="rounded bg-white px-1.5 py-0.5 font-mono text-[10px] font-bold text-slate-600 ring-1 ring-slate-200">
                          {selectedVehicle.plate}
                        </span>
                      </div>
                      <div className="text-[11px] font-semibold capitalize text-[#EA580C]">
                        {selectedVehicle.role} · {selectedVehicle.safetyAction}
                      </div>
                    </div>
                  </div>
                  <div className="flex items-center gap-1">
                    <button
                      onClick={toggleFollowSelected}
                      title="Follow this vehicle"
                      className={`rounded-lg p-1.5 transition ${
                        followSelected
                          ? 'bg-[#F97316] text-white'
                          : 'bg-white text-slate-500 ring-1 ring-slate-200 hover:text-slate-900'
                      }`}
                    >
                      <Crosshair className="h-4 w-4" />
                    </button>
                    <button
                      onClick={() => setCarDetailOpen(false)}
                      title="Close"
                      className="rounded-lg p-1.5 text-slate-400 hover:bg-white hover:text-slate-700"
                    >
                      <X className="h-4 w-4" />
                    </button>
                  </div>
                </div>

                {/* Live Kinematics & OBU Summary */}
                <div className="grid grid-cols-2 gap-2">
                  <div className="rounded-xl border border-slate-200 bg-slate-50 p-2.5">
                    <div className="flex items-center gap-1 text-[10px] font-semibold uppercase text-slate-500">
                      <Gauge className="h-3 w-3 text-[#F97316]" /> Live Speed
                    </div>
                    <div className="mt-0.5 text-base font-extrabold text-slate-900">
                      {selectedVehicle.speedKmh.toFixed(1)} km/h
                    </div>
                    <div className="text-[10px] text-slate-500">
                      {selectedVehicle.isBraking ? 'Brake lights ON' : `Cruise ${selectedVehicle.cruiseKmh} km/h`}
                    </div>
                  </div>

                  <div className="rounded-xl border border-slate-200 bg-slate-50 p-2.5">
                    <div className="flex items-center gap-1 text-[10px] font-semibold uppercase text-slate-500">
                      <Compass className="h-3 w-3 text-blue-600" /> Position &amp; Heading
                    </div>
                    <div className="mt-0.5 text-sm font-extrabold text-slate-900">
                      {compassLabel(selectedVehicle.headingRad)}
                    </div>
                    <div className="font-mono text-[10px] text-slate-500">
                      ({selectedVehicle.x.toFixed(1)}m, {selectedVehicle.y.toFixed(1)}m)
                    </div>
                  </div>
                </div>

                {/* Trust Score & 4-Factor Strip */}
                <div className="rounded-xl border border-slate-200 bg-white p-3">
                  <div className="flex items-center justify-between">
                    <span className="flex items-center gap-1.5 font-bold text-slate-900">
                      <ShieldCheck className="h-3.5 w-3.5 text-emerald-600" />
                      Dynamic Trust &amp; OBU Telemetry
                    </span>
                    <span
                      className={
                        selectedVehicle.trustScore >= 80
                          ? 'badge-emerald'
                          : selectedVehicle.trustScore >= 40
                          ? 'badge-amber'
                          : 'badge-red'
                      }
                    >
                      {selectedVehicle.trustScore.toFixed(0)} / 100
                    </span>
                  </div>
                  <div className="mt-2 grid grid-cols-4 gap-1.5 text-center text-[10px]">
                    {[
                      ['Direct', selectedVehicle.trustFactors.direct_observation],
                      ['History', selectedVehicle.trustFactors.historical_behavior],
                      ['Comm', selectedVehicle.trustFactors.communication_consistency],
                      ['XAI', selectedVehicle.trustFactors.xai_confidence],
                    ].map(([lbl, val]) => (
                      <div key={lbl as string} className="rounded-lg bg-slate-50 py-1.5">
                        <div className="text-slate-500">{lbl}</div>
                        <div className="font-extrabold text-slate-800">
                          {(val as number).toFixed(0)}%
                        </div>
                      </div>
                    ))}
                  </div>
                  <div className="mt-2 flex items-center justify-between border-t border-slate-100 pt-2 text-[11px] text-slate-500">
                    <span>V2V Radio Range: {v2vRadiusMeters} m</span>
                    <span className="font-mono font-semibold text-slate-700">
                      Tx {selectedVehicle.sentCount} · Rx {selectedVehicle.receivedCount}
                    </span>
                  </div>
                </div>

                {/* Live V2V Connections With Other Cars */}
                <div className="rounded-xl border border-blue-200 bg-gradient-to-br from-blue-50/80 to-white p-3">
                  <div className="flex items-center justify-between">
                    <span className="flex items-center gap-1.5 font-extrabold text-blue-950">
                      <Link2 className="h-3.5 w-3.5 text-blue-600" />
                      Active V2V Connections ({selectedLinks.length})
                    </span>
                    <span className="text-[10px] font-semibold text-blue-700">
                      Sorted closest-first
                    </span>
                  </div>

                  {selectedLinks.length > 0 ? (
                    <div className="mt-2 space-y-2">
                      {selectedLinks.map((lk) => {
                        const peerId =
                          lk.fromId === selectedVehicle.id ? lk.toId : lk.fromId;
                        const peer = vehicles.find((v) => v.id === peerId);
                        return (
                          <button
                            key={`${lk.fromId}-${lk.toId}`}
                            onClick={() => openVehicleDetail(peerId)}
                            className="w-full rounded-lg border border-blue-100 bg-white p-2.5 text-left shadow-sm transition hover:border-[#F97316]"
                          >
                            <div className="flex items-center justify-between">
                              <div className="flex items-center gap-1.5">
                                <span
                                  className="h-2.5 w-2.5 rounded-full"
                                  style={{ backgroundColor: peer?.color ?? '#3B82F6' }}
                                />
                                <span className="font-extrabold text-slate-900">
                                  {selectedVehicle.id} ↔ {peerId}
                                </span>
                                <span className="text-[10px] text-slate-400">
                                  ({peer?.plate})
                                </span>
                              </div>
                              <span
                                className={
                                  lk.riskLevel === 'HIGH'
                                    ? 'badge-red'
                                    : lk.riskLevel === 'MEDIUM'
                                    ? 'badge-amber'
                                    : 'badge-emerald'
                                }
                              >
                                {lk.riskLevel}
                              </span>
                            </div>

                            <div className="mt-1.5 flex flex-wrap items-center justify-between gap-1 text-[11px]">
                              <span className="font-mono font-bold text-blue-700">
                                Distance: {lk.distanceMeters.toFixed(1)} m
                                {lk.ttcSec !== null ? ` · TTC ${lk.ttcSec}s` : ''}
                              </span>
                              <span className="text-slate-500">
                                {lk.isApproaching ? 'Approaching' : 'Stable / Separating'}
                              </span>
                            </div>

                            {peer && (
                              <div className="mt-1 flex items-center justify-between text-[10px] text-slate-500">
                                <span>
                                  Peer: {peer.speedKmh.toFixed(0)} km/h · {peer.safetyAction}
                                </span>
                                <span className="font-semibold text-[#F97316]">Inspect →</span>
                              </div>
                            )}
                          </button>
                        );
                      })}
                    </div>
                  ) : (
                    <div className="mt-2 rounded-lg border border-dashed border-blue-200 bg-white/80 p-3 text-center text-[11px] text-slate-500">
                      No other cars currently within {v2vRadiusMeters}m of {selectedVehicle.id}.
                    </div>
                  )}
                </div>

                {/* Recent Messages Involving This Vehicle */}
                <div>
                  <div className="mb-1.5 font-bold text-slate-700">
                    Recent Messages ({selectedVehicle.id})
                  </div>
                  <div className="space-y-1.5">
                    {selectedVehicleLogs.slice(0, 6).map((entry) => (
                      <div
                        key={entry.id}
                        className="rounded-lg border border-slate-200 bg-slate-50 px-2.5 py-2"
                      >
                        <div className="flex items-center justify-between">
                          <span className="font-bold text-slate-800">{entry.title}</span>
                          <span className="font-mono text-[10px] text-slate-400">
                            {fmtClock(entry.elapsedSec)}
                          </span>
                        </div>
                        <div className="mt-0.5 text-[11px] text-slate-600">{entry.detail}</div>
                      </div>
                    ))}
                    {selectedVehicleLogs.length === 0 && (
                      <div className="rounded-lg border border-dashed border-slate-200 p-3 text-center text-[11px] text-slate-400">
                        No direct V2V messages logged for {selectedVehicle.id} yet.
                      </div>
                    )}
                  </div>
                </div>
              </div>
            ) : (
              <>
                {tab === 'status' && (
              <div className="space-y-3">
                <div className="rounded-xl border border-blue-200/80 bg-gradient-to-br from-blue-50 to-white p-3">
                  <div className="flex items-center justify-between">
                    <span className="flex items-center gap-1.5 font-extrabold text-blue-950">
                      <Radio className="h-3.5 w-3.5 text-blue-600" />
                      Nearest V2V pairs now (&le; {v2vRadiusMeters}m)
                    </span>
                    <span className="rounded-full bg-blue-100 px-2 py-0.5 text-[10px] font-bold text-blue-700">
                      {activeLinks.length} links
                    </span>
                  </div>
                  <div className="mt-2 space-y-1.5">
                    {activeLinks.slice(0, 5).map((l) => (
                      <button
                        key={`${l.fromId}-${l.toId}`}
                        onClick={() => openVehicleDetail(l.fromId)}
                        className="flex w-full items-center justify-between rounded-lg border border-blue-100 bg-white px-2.5 py-1.5 text-[11px] shadow-sm transition hover:border-[#F97316]"
                      >
                        <span className="font-bold text-slate-800">
                          {l.fromId} ↔ {l.toId}
                        </span>
                        <span
                          className={`font-mono font-bold ${
                            l.riskLevel === 'HIGH'
                              ? 'text-red-600'
                              : l.riskLevel === 'MEDIUM'
                              ? 'text-amber-600'
                              : 'text-blue-700'
                          }`}
                        >
                          {l.distanceMeters.toFixed(1)}m
                          {l.ttcSec !== null ? ` · TTC ${l.ttcSec}s` : ''}
                        </span>
                      </button>
                    ))}
                    {activeLinks.length === 0 && (
                      <div className="text-[11px] text-slate-500">
                        No vehicle pairs currently within {v2vRadiusMeters}m.
                      </div>
                    )}
                  </div>
                </div>

                <div className="flex gap-1.5">
                  {(['V2V', 'ALERTS', 'ACTIONS'] as const).map((f) => (
                    <button
                      key={f}
                      onClick={() => setFilter(f)}
                      className={`rounded-full px-3 py-1 text-[11px] font-bold transition ${
                        filter === f
                          ? 'bg-[#F97316] text-white shadow-sm'
                          : 'bg-slate-100 text-slate-600 hover:bg-slate-200'
                      }`}
                    >
                      {f}
                    </button>
                  ))}
                </div>

                <div className="space-y-2">
                  {filteredLogs.slice(0, 22).map((entry) => (
                    <div
                      key={entry.id}
                      className={`rounded-xl border p-2.5 transition ${
                        entry.severity === 'critical'
                          ? 'border-red-200 bg-red-50/60'
                          : entry.severity === 'warning'
                          ? 'border-amber-200 bg-amber-50/50'
                          : entry.severity === 'success'
                          ? 'border-emerald-200 bg-emerald-50/50'
                          : 'border-slate-200 bg-white'
                      }`}
                    >
                      <div className="flex items-center justify-between gap-2">
                        <span className="font-bold text-slate-900">{entry.title}</span>
                        <span className="shrink-0 font-mono text-[10px] font-semibold text-slate-400">
                          {fmtClock(entry.elapsedSec)}
                        </span>
                      </div>
                      <p className="mt-0.5 text-[11px] leading-relaxed text-slate-600">
                        {entry.detail}
                      </p>
                    </div>
                  ))}
                  {filteredLogs.length === 0 && (
                    <div className="py-8 text-center text-slate-400">
                      Monitoring live {filter} channel...
                    </div>
                  )}
                </div>
              </div>
            )}

            {tab === 'vehicles' && (
              <div className="space-y-2">
                {vehicles.map((v) => {
                  const isSel = v.id === selectedVehicleId;
                  return (
                    <button
                      key={v.id}
                      onClick={() => openVehicleDetail(v.id)}
                      className={`w-full rounded-xl border p-2.5 text-left transition ${
                        isSel
                          ? 'border-[#F97316] bg-[#FFF7ED] shadow-sm'
                          : 'border-slate-200 bg-white hover:bg-slate-50'
                      }`}
                    >
                      <div className="flex items-center justify-between">
                        <div className="flex items-center gap-2">
                          <span
                            className="h-2.5 w-2.5 rounded-full"
                            style={{ backgroundColor: v.isCrashed ? '#DC2626' : v.color }}
                          />
                          <span className="font-extrabold text-slate-900">{v.id}</span>
                          <span className="text-[11px] text-slate-500">{v.plate}</span>
                        </div>
                        <span className="font-mono font-bold text-slate-800">
                          {v.speedKmh.toFixed(0)} km/h
                        </span>
                      </div>
                      <div className="mt-1 flex items-center justify-between text-[11px] text-slate-600">
                        <span className="font-medium">{v.safetyAction}</span>
                        <span className="flex items-center gap-1 font-semibold text-emerald-700">
                          <ShieldCheck className="h-3 w-3" /> {v.trustScore.toFixed(0)}
                        </span>
                      </div>
                      {v.connectedPeerIds.length > 0 && (
                        <div className="mt-1.5 flex flex-wrap gap-1">
                          {v.connectedPeerIds.slice(0, 4).map((pid) => (
                            <span
                              key={pid}
                              className="rounded-md bg-blue-50 px-1.5 py-0.5 font-mono text-[10px] font-semibold text-blue-700 ring-1 ring-blue-200/70"
                            >
                              {pid} · {v.peerDistances[pid]?.toFixed(1)}m
                            </span>
                          ))}
                        </div>
                      )}
                    </button>
                  );
                })}
              </div>
            )}

                {tab === 'logs' && (
                  <div className="space-y-3">
                    {selectedVehicle && (
                      <button
                        onClick={() => setCarDetailOpen(true)}
                        className="w-full rounded-xl border border-slate-200 bg-slate-50 p-3 text-left transition hover:border-[#F97316]"
                      >
                    <div className="flex items-center justify-between font-bold text-slate-900">
                      <span className="flex items-center gap-1.5">
                        <Car className="h-3.5 w-3.5 text-[#F97316]" />
                        Inspect {selectedVehicle.id} ({selectedVehicle.plate})
                      </span>
                      <span className="text-[11px] font-bold text-[#F97316]">Open →</span>
                    </div>
                    <div className="mt-1 text-[11px] text-slate-600">
                      {selectedVehicle.connectedPeerIds.length} V2V peers · Tx{' '}
                      {selectedVehicle.sentCount} / Rx {selectedVehicle.receivedCount}
                    </div>
                  </button>
                )}

                <div className="space-y-1.5">
                  {logs.map((entry) => (
                    <div
                      key={entry.id}
                      className="rounded-lg border border-slate-100 bg-white px-2.5 py-2"
                    >
                      <div className="flex items-center justify-between">
                        <span className="font-bold text-slate-800">{entry.title}</span>
                        <span className="font-mono text-[10px] text-slate-400">
                          {fmtClock(entry.elapsedSec)}
                        </span>
                      </div>
                      <div className="mt-0.5 text-[11px] text-slate-600">{entry.detail}</div>
                    </div>
                  ))}
                    </div>
                  </div>
                )}
              </>
            )}
          </div>
        </div>
      </div>

      {/* Bottom 5-Card Interactive KPI Strip */}
      <div className="grid grid-cols-2 gap-3 sm:grid-cols-5">
        <div className="card p-3.5 text-center">
          <div className="text-[11px] font-semibold uppercase tracking-wide text-slate-500">
            Total Vehicles
          </div>
          <div className="mt-0.5 text-xl font-extrabold text-slate-900">{vehicles.length}</div>
        </div>
        <div className="card p-3.5 text-center">
          <div className="text-[11px] font-semibold uppercase tracking-wide text-slate-500">
            Active V2V Links
          </div>
          <div className="mt-0.5 text-xl font-extrabold text-blue-600">{activeLinks.length}</div>
        </div>
        <div className="card p-3.5 text-center">
          <div className="text-[11px] font-semibold uppercase tracking-wide text-slate-500">
            Collision Risk
          </div>
          <div
            className={`mt-0.5 text-xl font-extrabold ${
              highestRisk === 'HIGH'
                ? 'text-red-600'
                : highestRisk === 'MEDIUM'
                ? 'text-amber-600'
                : 'text-emerald-600'
            }`}
          >
            {highestRisk}
          </div>
        </div>
        <button
          onClick={cycleV2VRadius}
          className="card border-[#F97316]/40 bg-gradient-to-br from-[#FFF7ED] to-white p-3.5 text-center transition hover:shadow-md"
        >
          <div className="text-[11px] font-bold uppercase tracking-wide text-[#EA580C]">
            V2V Radius (Click)
          </div>
          <div className="mt-0.5 text-xl font-extrabold text-[#F97316]">{v2vRadiusMeters} m</div>
        </button>
        <div className="card p-3.5 text-center">
          <div className="text-[11px] font-semibold uppercase tracking-wide text-slate-500">
            {mode === 'prevention' ? 'Collisions Prevented' : 'Emergency Stage'}
          </div>
          <div className="mt-0.5 text-xl font-extrabold text-emerald-600">
            {mode === 'prevention' ? preventedCount : `${lifecycle?.stage ?? 1} / 10`}
          </div>
        </div>
      </div>
    </div>
  );
};
