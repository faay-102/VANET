import React, { createContext, useCallback, useContext, useEffect, useRef, useState } from 'react';
import { vanetApi } from '../api/client';
import type {
  ActiveV2VLink,
  BroadcastWave,
  EmergencyLifecycleState,
  SimAccident,
  SimLogEntry,
  SimMode,
  SimVehicle,
} from '../types/vanet';

export const WORLD_W = 240;
export const WORLD_H = 170;
export const HUB_X = 120;
export const HUB_Y = 85;
export const V2V_RADII = [35, 50, 75, 100] as const;

const CAR_LENGTH_M = 6.8;
const SAFE_CENTER_GAP_M = 8.4; // guarantees visible clearance between 6.8m vehicles

/** Exact 2D Oriented Bounding Box (4.6m x 2.0m) Separating Axis Theorem check. */
export function obbIntersects(a: SimVehicle, b: SimVehicle): boolean {
  const halfL = 2.3;
  const halfW = 1.0;

  const corners = (v: SimVehicle) => {
    const c = Math.cos(v.headingRad);
    const s = Math.sin(v.headingRad);
    const dxL = c * halfL;
    const dyL = s * halfL;
    const dxW = -s * halfW;
    const dyW = c * halfW;
    return [
      { x: v.x + dxL + dxW, y: v.y + dyL + dyW },
      { x: v.x + dxL - dxW, y: v.y + dyL - dyW },
      { x: v.x - dxL - dxW, y: v.y - dyL - dyW },
      { x: v.x - dxL + dxW, y: v.y - dyL + dyW },
    ];
  };

  const ca = corners(a);
  const cb = corners(b);
  const axes = [
    { x: Math.cos(a.headingRad), y: Math.sin(a.headingRad) },
    { x: -Math.sin(a.headingRad), y: Math.cos(a.headingRad) },
    { x: Math.cos(b.headingRad), y: Math.sin(b.headingRad) },
    { x: -Math.sin(b.headingRad), y: Math.cos(b.headingRad) },
  ];

  for (const axis of axes) {
    let minA = Infinity;
    let maxA = -Infinity;
    for (const p of ca) {
      const proj = p.x * axis.x + p.y * axis.y;
      if (proj < minA) minA = proj;
      if (proj > maxA) maxA = proj;
    }
    let minB = Infinity;
    let maxB = -Infinity;
    for (const p of cb) {
      const proj = p.x * axis.x + p.y * axis.y;
      if (proj < minB) minB = proj;
      if (proj > maxB) maxB = proj;
    }
    if (maxA < minB || maxB < minA) return false;
  }
  return true;
}

// Strictly clockwise one-way outer ring (zero head-on stalemates with bypasses or main lanes!)
const OUTER_CITY_RING_NORTH = [
  { x: 40, y: 120 },
  { x: 40, y: 26 },
  { x: 198, y: 26 },
  { x: 198, y: 78.5 },
  { x: 166, y: 78.5 },
  { x: 166, y: 144 },
  { x: 40, y: 144 },
];

const OUTER_CITY_RING_SOUTH = [
  { x: 166, y: 144 },
  { x: 40, y: 144 },
  { x: 40, y: 26 },
  { x: 198, y: 26 },
  { x: 198, y: 78.5 },
  { x: 166, y: 78.5 },
  { x: 166, y: 144 },
];

const NORTH_ALT_ROUTE = [
  { x: 10, y: 91.5 },
  { x: 74, y: 91.5 },
  { x: 74, y: 26 },
  { x: 166, y: 26 },
  { x: 166, y: 91.5 },
  { x: 232, y: 91.5 },
];

const SOUTH_ALT_ROUTE = [
  { x: 230, y: 78.5 },
  { x: 166, y: 78.5 },
  { x: 166, y: 144 },
  { x: 74, y: 144 },
  { x: 74, y: 78.5 },
  { x: 8, y: 78.5 },
];

function makeVehicle(
  id: string,
  plate: string,
  role: SimVehicle['role'],
  waypoints: Array<{ x: number; y: number }>,
  cruiseKmh: number,
  color: string,
  trust = 94,
  startWpIdx = 0
): SimVehicle {
  const start = waypoints[startWpIdx];
  const next = waypoints[(startWpIdx + 1) % waypoints.length] ?? start;
  const headingRad = Math.atan2(next.y - start.y, next.x - start.x);
  const speedMs = cruiseKmh / 3.6;
  return {
    id,
    plate,
    role,
    x: start.x,
    y: start.y,
    vx: Math.cos(headingRad) * speedMs,
    vy: Math.sin(headingRad) * speedMs,
    headingRad,
    speedKmh: cruiseKmh,
    cruiseKmh,
    trustScore: trust,
    trustFactors: {
      direct_observation: trust,
      historical_behavior: trust,
      communication_consistency: Math.min(100, trust + 2),
      xai_confidence: trust >= 80 ? 98 : 42,
    },
    riskLevel: 'SAFE',
    safetyAction: 'CRUISE',
    ttcSec: null,
    connectedPeerIds: [],
    peerDistances: {},
    isCrashed: false,
    isAttacking: role === 'rogue',
    attackType: role === 'rogue' ? 'Position & Speed Spoofing' : null,
    isRerouting: false,
    routeWaypoints: waypoints,
    waypointIdx: (startWpIdx + 1) % waypoints.length,
    sentCount: 0,
    receivedCount: 0,
    color,
    isBraking: false,
    trail: [{ x: start.x, y: start.y }],
  };
}

function buildInitialFleet(mode: SimMode): SimVehicle[] {
  const nsDown = [
    { x: 113.5, y: 8 },
    { x: 113.5, y: 162 },
  ];
  const nsUp = [
    { x: 126.5, y: 162 },
    { x: 126.5, y: 8 },
  ];
  const ewLeft = [
    { x: 232, y: 78.5 },
    { x: 8, y: 78.5 },
  ];
  const ewRight = [
    { x: 8, y: 91.5 },
    { x: 232, y: 91.5 },
  ];

  const policeStandby = makeVehicle('POL-601', 'POL-601', 'police', [{ x: 25, y: 37 }], 0, '#1D4ED8', 99);
  const ambStandby = makeVehicle('AMB-701', 'AMB-701', 'ambulance', [{ x: 183, y: 147 }], 0, '#059669', 99);

  if (mode === 'emergency') {
    const v201 = makeVehicle('VEH-201', 'VNT-2011', 'civilian', NORTH_ALT_ROUTE, 46, '#0D9488', 93, 2);
    v201.isRerouting = true;
    const v202 = makeVehicle('VEH-202', 'VNT-2025', 'civilian', SOUTH_ALT_ROUTE, 44, '#0891B2', 92, 2);
    v202.isRerouting = true;

    return [
      makeVehicle('VEH-101', 'VNT-1014', 'civilian', [{ x: 113.5, y: 42 }, { x: 113.5, y: 162 }], 48, '#2563EB', 95),
      makeVehicle('VIO-901', 'VNT-9019', 'violator', [{ x: 170, y: 78.5 }, { x: 8, y: 78.5 }], 64, '#DC2626', 62),
      makeVehicle('VEH-102', 'VNT-1028', 'autonomous', [{ x: 204, y: 78.5 }, { x: 8, y: 78.5 }], 44, '#0284C7', 96),
      v201,
      v202,
      makeVehicle('VEH-203', 'VNT-2039', 'civilian', [{ x: 126.5, y: 148 }, { x: 126.5, y: 8 }], 42, '#475569', 94),
      makeVehicle('VEH-204', 'VNT-2045', 'civilian', [{ x: 30, y: 91.5 }, { x: 232, y: 91.5 }], 45, '#64748B', 91),
      makeVehicle('VEH-205', 'VNT-2052', 'civilian', [{ x: 113.5, y: 12 }, { x: 113.5, y: 162 }], 40, '#334155', 93),
      makeVehicle('VEH-206', 'VNT-2066', 'civilian', [{ x: 228, y: 78.5 }, { x: 8, y: 78.5 }], 40, '#475569', 90),
      makeVehicle('VEH-207', 'VNT-2073', 'civilian', [{ x: 126.5, y: 118 }, { x: 126.5, y: 8 }], 42, '#3B82F6', 94),
      policeStandby,
      ambStandby,
    ];
  }

  // Accident Prevention Mode: well-spaced vehicles across all 4 avenues + 2 emerald bypasses
  const v103 = makeVehicle('VEH-103', 'VNT-1032', 'autonomous', NORTH_ALT_ROUTE, 46, '#059669', 94, 2);
  v103.isRerouting = true;
  const v104 = makeVehicle('VEH-104', 'VNT-1047', 'autonomous', SOUTH_ALT_ROUTE, 46, '#0D9488', 93, 2);
  v104.isRerouting = true;
  const v113 = makeVehicle('VEH-113', 'VNT-1134', 'civilian', OUTER_CITY_RING_NORTH, 46, '#0EA5E9', 94, 1);
  const v114 = makeVehicle('VEH-114', 'VNT-1148', 'civilian', OUTER_CITY_RING_SOUTH, 46, '#6366F1', 93, 0);

  return [
    makeVehicle('VEH-101', 'VNT-1014', 'autonomous', [{ x: 113.5, y: 20 }, ...nsDown.slice(1)], 50, '#2563EB', 96),
    makeVehicle('VEH-105', 'VNT-1055', 'civilian', [{ x: 113.5, y: 54 }, ...nsDown.slice(1)], 46, '#3B82F6', 92),
    makeVehicle('VEH-112', 'VNT-1120', 'civilian', [{ x: 113.5, y: 128 }, ...nsDown.slice(1)], 45, '#1D4ED8', 95),

    makeVehicle('VEH-106', 'VNT-1061', 'civilian', [{ x: 126.5, y: 150 }, ...nsUp.slice(1)], 48, '#0284C7', 95),
    makeVehicle('VEH-107', 'VNT-1079', 'civilian', [{ x: 126.5, y: 112 }, ...nsUp.slice(1)], 46, '#6366F1', 91),

    makeVehicle('VEH-102', 'VNT-1028', 'autonomous', [{ x: 186, y: 78.5 }, ...ewLeft.slice(1)], 50, '#F97316', 95),
    makeVehicle('VEH-110', 'VNT-1106', 'civilian', [{ x: 222, y: 78.5 }, ...ewLeft.slice(1)], 46, '#334155', 90),
    makeVehicle('VEH-111', 'VNT-1113', 'civilian', [{ x: 148, y: 78.5 }, ...ewLeft.slice(1)], 44, '#0EA5E9', 92),

    makeVehicle('VEH-108', 'VNT-1084', 'autonomous', [{ x: 38, y: 91.5 }, ...ewRight.slice(1)], 48, '#475569', 93),
    makeVehicle('VEH-109', 'VNT-1090', 'civilian', [{ x: 84, y: 91.5 }, ...ewRight.slice(1)], 46, '#64748B', 94),

    v103,
    v104,
    v113,
    v114,
    policeStandby,
    ambStandby,
  ];
}

interface SimulationContextValue {
  mode: SimMode;
  isRunning: boolean;
  elapsedSec: number;
  nsSignalGreen: boolean;
  v2vRadiusMeters: number;
  playbackSpeed: number;
  isNightMode: boolean;
  followSelected: boolean;
  showAllRings: boolean;
  showSensors: boolean;
  vehicles: SimVehicle[];
  activeLinks: ActiveV2VLink[];
  waves: BroadcastWave[];
  logs: SimLogEntry[];
  accidents: SimAccident[];
  selectedVehicleId: string;
  selectedVehicle: SimVehicle;
  preventedCount: number;
  lifecycle: EmergencyLifecycleState | null;
  setMode: (mode: SimMode) => void;
  toggleRunning: () => void;
  cycleV2VRadius: () => void;
  cyclePlaybackSpeed: () => void;
  toggleNightMode: () => void;
  toggleFollowSelected: () => void;
  toggleAllRings: () => void;
  toggleSensors: () => void;
  setSelectedVehicleId: (id: string) => void;
  resetSimulation: (nextMode?: SimMode) => void;
  triggerFakeRoamer: () => void;
  triggerFakeSiren: () => void;
  triggerUnverifiedRumor: () => void;
}

const SimulationContext = createContext<SimulationContextValue | null>(null);

export const SimulationProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [mode, setModeState] = useState<SimMode>('prevention');
  const [isRunning, setIsRunning] = useState(true);
  const [elapsedSec, setElapsedSec] = useState(0);
  const [nsSignalGreen, setNsSignalGreen] = useState(true);
  const [v2vRadiusMeters, setV2vRadiusMeters] = useState<number>(50);
  const [playbackSpeed, setPlaybackSpeed] = useState<number>(1.0);
  const [isNightMode, setIsNightMode] = useState<boolean>(false);
  const [followSelected, setFollowSelected] = useState<boolean>(false);
  const [showAllRings, setShowAllRings] = useState<boolean>(false);
  const [showSensors, setShowSensors] = useState<boolean>(true);

  const [vehicles, setVehicles] = useState<SimVehicle[]>(() => buildInitialFleet('prevention'));
  const [activeLinks, setActiveLinks] = useState<ActiveV2VLink[]>([]);
  const [waves, setWaves] = useState<BroadcastWave[]>([]);
  const [logs, setLogs] = useState<SimLogEntry[]>([]);
  const [accidents, setAccidents] = useState<SimAccident[]>([]);
  const [selectedVehicleId, setSelectedVehicleId] = useState<string>('VEH-101');
  const [preventedCount, setPreventedCount] = useState(0);
  const [lifecycle, setLifecycle] = useState<EmergencyLifecycleState | null>(null);

  const stateRef = useRef({
    mode,
    isRunning,
    elapsedSec,
    nsSignalGreen,
    v2vRadiusMeters,
    playbackSpeed,
    vehicles,
    waves,
    lifecycle,
    lastPairLogAt: new Map<string, number>(),
    crashTriggeredAt: null as number | null,
    preventedSet: new Set<string>(),
    reroutedAt: new Map<string, number>(),
    holdTimeByVeh: new Map<string, number>(),
  });

  stateRef.current.mode = mode;
  stateRef.current.isRunning = isRunning;
  stateRef.current.v2vRadiusMeters = v2vRadiusMeters;
  stateRef.current.playbackSpeed = playbackSpeed;

  const pushLog = useCallback((entry: Omit<SimLogEntry, 'id'>) => {
    setLogs((prev) => [
      { ...entry, id: `LOG-${Date.now()}-${Math.random().toString(36).slice(2, 6)}` },
      ...prev.slice(0, 149),
    ]);
  }, []);

  const emitWave = useCallback((x: number, y: number, color: string, label: string, maxRadius = 85) => {
    const w: BroadcastWave = {
      id: `W-${Date.now()}-${Math.random().toString(36).slice(2, 5)}`,
      x,
      y,
      radius: 4,
      maxRadius,
      color,
      label,
    };
    stateRef.current.waves = [...stateRef.current.waves, w];
    setWaves(stateRef.current.waves);
  }, []);

  const resetSimulation = useCallback((nextMode?: SimMode) => {
    const targetMode = nextMode ?? stateRef.current.mode;
    const fleet = buildInitialFleet(targetMode);
    stateRef.current.mode = targetMode;
    stateRef.current.elapsedSec = 0;
    stateRef.current.nsSignalGreen = true;
    stateRef.current.vehicles = fleet;
    stateRef.current.waves = [];
    stateRef.current.lastPairLogAt.clear();
    stateRef.current.crashTriggeredAt = null;
    stateRef.current.preventedSet.clear();
    stateRef.current.reroutedAt.clear();
    stateRef.current.holdTimeByVeh.clear();

    const initLifecycle: EmergencyLifecycleState | null =
      targetMode === 'emergency'
        ? {
            stage: 1,
            label: 'Normal Signal Operation (N→S GREEN · E→W RED)',
            violatorPlate: 'VNT-9019',
            affectedPlate: 'VNT-1014',
            policeStatus: 'STANDBY (BAY 1)',
            rescueStatus: 'STANDBY (BAY 1)',
            blockageRemainingSec: 0,
            greenWaveActive: false,
            roadCleared: false,
          }
        : null;
    stateRef.current.lifecycle = initLifecycle;

    setModeState(targetMode);
    setElapsedSec(0);
    setNsSignalGreen(true);
    setVehicles(fleet);
    setActiveLinks([]);
    setWaves([]);
    setAccidents([]);
    setPreventedCount(0);
    setLifecycle(initLifecycle);
    setSelectedVehicleId('VEH-101');
    setLogs([
      {
        id: `INIT-${Date.now()}`,
        elapsedSec: 0,
        category: 'ACTION',
        severity: 'info',
        title:
          targetMode === 'prevention'
            ? 'Autonomous Accident Prevention Active'
            : '10-Stage Emergency Response Mode Active',
        detail:
          targetMode === 'prevention'
            ? 'Vehicles autonomously brake, accelerate to clear intersections, keep safe headway, and divert to emerald alt routes.'
            : 'VIO-901 runs RED signal (autonomous brakes disabled) triggering OBB-SAT crash & Police/Rescue 1122 response while peers protect themselves.',
      },
    ]);
  }, []);

  const setMode = useCallback((nextMode: SimMode) => resetSimulation(nextMode), [resetSimulation]);
  const toggleRunning = useCallback(() => setIsRunning((r) => !r), []);
  const toggleNightMode = useCallback(() => setIsNightMode((n) => !n), []);
  const toggleFollowSelected = useCallback(() => setFollowSelected((f) => !f), []);
  const toggleAllRings = useCallback(() => setShowAllRings((r) => !r), []);
  const toggleSensors = useCallback(() => setShowSensors((s) => !s), []);

  const cycleV2VRadius = useCallback(() => {
    setV2vRadiusMeters((curr) => {
      const idx = V2V_RADII.indexOf(curr as (typeof V2V_RADII)[number]);
      return V2V_RADII[(idx + 1) % V2V_RADII.length];
    });
  }, []);

  const cyclePlaybackSpeed = useCallback(() => {
    setPlaybackSpeed((s) => (s === 1.0 ? 1.5 : s === 1.5 ? 0.5 : 1.0));
  }, []);

  const triggerFakeRoamer = useCallback(() => {
    const t = stateRef.current.elapsedSec;
    const rogue = makeVehicle(
      'ROG-901',
      'VNT-9901',
      'rogue',
      [
        { x: 16, y: 91.5 },
        { x: 120, y: 91.5 },
        { x: 228, y: 91.5 },
      ],
      66,
      '#DC2626',
      18
    );
    rogue.isAttacking = true;
    rogue.attackType = 'Position & Speed Spoofing';

    const nextFleet = [
      ...stateRef.current.vehicles.filter((v) => v.id !== 'ROG-901'),
      rogue,
    ].map((v) =>
      v.id === 'POL-601'
        ? {
            ...v,
            cruiseKmh: 62,
            speedKmh: 54,
            safetyAction: 'INTERCEPTING ROG-901',
            routeWaypoints: [
              { x: v.x, y: v.y },
              { x: 113.5, y: 38 },
              { x: 113.5, y: 91.5 },
              { x: 196, y: 91.5 },
            ],
            waypointIdx: 1,
          }
        : v
    );
    stateRef.current.vehicles = nextFleet;
    setVehicles(nextFleet);
    setSelectedVehicleId('ROG-901');
    emitWave(rogue.x, rogue.y, '#DC2626', 'V2I ATTACK ALERT', 110);

    pushLog({
      elapsedSec: t,
      category: 'ALERT',
      severity: 'critical',
      title: 'Rogue Roamer ROG-901 (VNT-9901) Flagged',
      detail: 'Spoofed BSM rejected by V2V peers. RSU broadcast V2I ATTACK_ALERT & dispatched POL-601.',
      senderId: 'ROG-901',
    });

    vanetApi
      .postPoliceReport({
        offender_id: 'ROG-901',
        offender_plate: 'VNT-9901',
        misbehavior_type: 'Position & Speed Spoofing',
        gps_lat: 0.0,
        gps_lng: 0.0,
        road_name: 'East Central Ave',
        area_name: 'Central Hub Zone',
        evidence: 'Repeated kinematic pos_residual > 8.4m detected by XGBoost + V2I RSU mesh.',
        dispatch_status: 'DISPATCHED',
      })
      .catch(() => {});
  }, [emitWave, pushLog]);

  const triggerFakeSiren = useCallback(() => {
    const t = stateRef.current.elapsedSec;
    emitWave(HUB_X, HUB_Y, '#D97706', 'FAKE SIREN REJECTED', 80);
    pushLog({
      elapsedSec: t,
      category: 'ALERT',
      severity: 'critical',
      title: 'Fake Emergency Siren Rejected (HMAC-SHA256)',
      detail: 'Unregistered vehicle claimed Ambulance priority without a valid VNT1 token. Priority denied & trust penalized.',
      senderId: 'ROG-FAKE-SIREN',
    });
    vanetApi
      .verifyEmergencyClaim({
        vehicle_id: 'ROG-FAKE-SIREN',
        authorization_id: 'PLAINTEXT_FAKE_SIREN_CLAIM',
        emergency_type: 'Ambulance',
      })
      .catch(() => {});
  }, [emitWave, pushLog]);

  const triggerUnverifiedRumor = useCallback(() => {
    const t = stateRef.current.elapsedSec;
    emitWave(HUB_X - 24, HUB_Y + 8, '#7C3AED', 'UNVERIFIED RUMOR DROPPED', 65);
    pushLog({
      elapsedSec: t,
      category: 'ALERT',
      severity: 'warning',
      title: 'Unverified Rumor Dropped by RSU Guard',
      detail: 'Low-trust sender claimed fake road blockage without authority signature or peer corroboration. Ignored cleanly.',
    });
  }, [emitWave, pushLog]);

  // 20 Hz Autonomous Physics, Safe-Headway, Brake/Boost/Alt-Route & OBB-SAT Loop
  useEffect(() => {
    const baseDt = 0.05;
    const timer = window.setInterval(() => {
      if (!stateRef.current.isRunning) return;

      const dt = baseDt * stateRef.current.playbackSpeed;
      const curMode = stateRef.current.mode;
      const radius = stateRef.current.v2vRadiusMeters;
      const nextTime = Number((stateRef.current.elapsedSec + dt).toFixed(2));
      stateRef.current.elapsedSec = nextTime;

      let nsGreen = stateRef.current.nsSignalGreen;
      if (curMode === 'prevention') {
        nsGreen = Math.floor(nextTime / 6) % 2 === 0;
      } else {
        const stg = stateRef.current.lifecycle?.stage ?? 1;
        nsGreen = stg < 10 ? true : Math.floor(nextTime / 6) % 2 === 0;
      }
      stateRef.current.nsSignalGreen = nsGreen;

      const nextWaves = stateRef.current.waves
        .map((w) => ({ ...w, radius: w.radius + 58 * dt }))
        .filter((w) => w.radius < w.maxRadius);
      stateRef.current.waves = nextWaves;

      const list = stateRef.current.vehicles.map((v) => ({
        ...v,
        connectedPeerIds: [] as string[],
        peerDistances: {} as Record<string, number>,
        riskLevel: 'SAFE' as SimVehicle['riskLevel'],
        ttcSec: null as number | null,
      }));

      // 1) Dynamic Radio-Range V2V Mesh (TRUE distance <= radius, sorted closest-first)
      const links: ActiveV2VLink[] = [];
      const pairRisks = new Map<string, ActiveV2VLink[]>();

      for (let i = 0; i < list.length; i++) {
        for (let j = i + 1; j < list.length; j++) {
          const a = list[i];
          const b = list[j];
          const dx = b.x - a.x;
          const dy = b.y - a.y;
          const dist = Math.hypot(dx, dy);
          if (dist > radius) continue;

          const rvx = b.vx - a.vx;
          const rvy = b.vy - a.vy;
          const closingSpeed = dist > 0.01 ? -(dx * rvx + dy * rvy) / dist : 0;
          const relSpeedSq = rvx * rvx + rvy * rvy;

          let risk: ActiveV2VLink['riskLevel'] = 'SAFE';
          let ttc: number | null = null;
          const isApproaching = closingSpeed > 0.35;

          if (isApproaching && relSpeedSq > 0.01) {
            const tCpa = Math.max(0, -(dx * rvx + dy * rvy) / relSpeedSq);
            const dCpa = Math.hypot(dx + rvx * tCpa, dy + rvy * tCpa);
            if (dCpa < 11.0 && tCpa <= 7.5) {
              ttc = Number(tCpa.toFixed(1));
              if ((tCpa < 2.6 && dist < 38) || (dist < 22 && dCpa < 8.5)) {
                risk = 'HIGH';
              } else if (tCpa < 4.5 && dist < 58) {
                risk = 'MEDIUM';
              } else {
                risk = 'LOW';
              }
            }
          }

          const linkObj: ActiveV2VLink = {
            fromId: a.id,
            toId: b.id,
            fromX: a.x,
            fromY: a.y,
            toX: b.x,
            toY: b.y,
            distanceMeters: Number(dist.toFixed(1)),
            riskLevel: risk,
            ttcSec: ttc,
            isApproaching,
          };
          links.push(linkObj);

          if (!pairRisks.has(a.id)) pairRisks.set(a.id, []);
          if (!pairRisks.has(b.id)) pairRisks.set(b.id, []);
          pairRisks.get(a.id)!.push(linkObj);
          pairRisks.get(b.id)!.push(linkObj);

          a.peerDistances[b.id] = Number(dist.toFixed(1));
          b.peerDistances[a.id] = Number(dist.toFixed(1));
          a.sentCount += 1;
          b.receivedCount += 1;

          const rank = { SAFE: 0, LOW: 1, MEDIUM: 2, HIGH: 3 };
          if (rank[risk] > rank[a.riskLevel]) {
            a.riskLevel = risk;
            a.ttcSec = ttc;
          }
          if (rank[risk] > rank[b.riskLevel]) {
            b.riskLevel = risk;
            b.ttcSec = ttc;
          }

          const pairKey = `${a.id}|${b.id}`;
          const lastAt = stateRef.current.lastPairLogAt.get(pairKey) ?? -99;
          if (isApproaching && nextTime - lastAt >= 2.2) {
            stateRef.current.lastPairLogAt.set(pairKey, nextTime);
            pushLog({
              elapsedSec: nextTime,
              category: risk === 'HIGH' ? 'ALERT' : 'V2V',
              severity: risk === 'HIGH' ? 'critical' : risk === 'MEDIUM' ? 'warning' : 'info',
              title: `${a.id} ↔ ${b.id} (${dist.toFixed(1)}m)`,
              detail:
                ttc !== null
                  ? `Approaching (TTC ${ttc.toFixed(1)}s) — autonomous ${risk === 'HIGH' ? 'brake/boost conflict resolution' : 'V2V warning'}`
                  : `V2V BSM telemetry exchanged within ${radius}m radius.`,
              senderId: a.id,
              receiverId: b.id,
              distanceMeters: Number(dist.toFixed(1)),
            });
          }
        }
      }

      links.sort((x, y) => x.distanceMeters - y.distanceMeters);
      for (const v of list) {
        v.connectedPeerIds = Object.entries(v.peerDistances)
          .sort((a, b) => a[1] - b[1])
          .map(([id]) => id);
      }

      let nextLifecycle = stateRef.current.lifecycle ? { ...stateRef.current.lifecycle } : null;

      // 2) Full Autonomous Safety Controller (Safe-Headway Brake + Speed Boost Clear + Alt-Route Divert)
      for (const v of list) {
        if (v.isCrashed) {
          v.speedKmh = 0;
          v.vx = 0;
          v.vy = 0;
          v.isBraking = true;
          v.safetyAction = 'CRASHED / HAZARD';
          continue;
        }
        if (v.routeWaypoints.length < 2) {
          v.speedKmh = 0;
          v.vx = 0;
          v.vy = 0;
          v.isBraking = false;
          continue;
        }

        // Advance waypoint or safely respawn ONLY when spawn corridor is unoccupied
        const target = v.routeWaypoints[v.waypointIdx];
        const distToWp = Math.hypot(target.x - v.x, target.y - v.y);
        if (distToWp < 2.4) {
          if (v.role === 'police' || v.role === 'ambulance') {
            if (v.waypointIdx < v.routeWaypoints.length - 1) {
              v.waypointIdx += 1;
            } else {
              v.speedKmh = 0;
              v.vx = 0;
              v.vy = 0;
              v.isBraking = true;
              v.safetyAction = v.role === 'police' ? 'STATION BAY 2 (FIR)' : 'HOSPITAL BAY 2';
              continue;
            }
          } else if (v.waypointIdx < v.routeWaypoints.length - 1) {
            v.waypointIdx += 1;
          } else {
            // Smoothly recycle off the map edge without ever freezing/piling up at exits!
            const startPt = v.routeWaypoints[0];
            const nextPt = v.routeWaypoints[1] ?? startPt;
            const dirLen = Math.max(0.01, Math.hypot(nextPt.x - startPt.x, nextPt.y - startPt.y));
            const ux = (nextPt.x - startPt.x) / dirLen;
            const uy = (nextPt.y - startPt.y) / dirLen;

            let spawnX = startPt.x;
            let spawnY = startPt.y;
            for (let step = 0; step < 3; step++) {
              const crowded = list.some(
                (o) => o.id !== v.id && Math.hypot(o.x - spawnX, o.y - spawnY) < 12
              );
              if (!crowded) break;
              spawnX -= ux * 11;
              spawnY -= uy * 11;
            }
            v.x = spawnX;
            v.y = spawnY;
            v.waypointIdx = 1;
            v.trail = [{ x: v.x, y: v.y }];
            if (
              v.isRerouting &&
              v.id !== 'VEH-103' &&
              v.id !== 'VEH-104' &&
              v.id !== 'VEH-201' &&
              v.id !== 'VEH-202'
            ) {
              v.isRerouting = false;
            }
          }
        }

        const wp = v.routeWaypoints[v.waypointIdx];
        v.headingRad = Math.atan2(wp.y - v.y, wp.x - v.x);
        const fx = Math.cos(v.headingRad);
        const fy = Math.sin(v.headingRad);

        let desiredKmh = v.cruiseKmh;
        let action = v.isRerouting ? 'ALT ROUTE BYPASS' : 'CRUISE';
        let urgentBrake = false;

        // VIO-901 in emergency mode intentionally ignores red light & brakes so real crash demo occurs
        const isIntentionalViolator = curMode === 'emergency' && v.role === 'violator';

        // 2a) Traffic Signal Stop Bars (respect RED signals unless already past stop bar)
        if (!isIntentionalViolator && v.role !== 'police' && v.role !== 'ambulance') {
          const movingEW = Math.abs(fx) > 0.7;
          const movingNS = Math.abs(fy) > 0.7;
          if (movingEW && nsGreen) {
            if (fx < 0 && v.x > 139 && v.x < 154 && Math.abs(v.y - 78.5) < 4.5) {
              desiredKmh = 0;
              action = 'RED SIGNAL STOP';
            } else if (fx > 0 && v.x < 101 && v.x > 86 && Math.abs(v.y - 91.5) < 4.5) {
              desiredKmh = 0;
              action = 'RED SIGNAL STOP';
            }
          }
          if (movingNS && !nsGreen) {
            if (fy > 0 && v.y < 66 && v.y > 51 && Math.abs(v.x - 113.5) < 4.5) {
              desiredKmh = 0;
              action = 'RED SIGNAL STOP';
            } else if (fy < 0 && v.y > 104 && v.y < 119 && Math.abs(v.x - 126.5) < 4.5) {
              desiredKmh = 0;
              action = 'RED SIGNAL STOP';
            }
          }
        }

        // 2b) Dynamic Autonomous Alt-Route Diversion (before turnoff if intersection ahead is busy/risky)
        if (!isIntentionalViolator && !v.isRerouting && v.role !== 'police' && v.role !== 'ambulance') {
          const lastDivert = stateRef.current.reroutedAt.get(v.id) ?? -99;
          const hubBusy =
            list.filter((o) => o.id !== v.id && Math.hypot(o.x - HUB_X, o.y - HUB_Y) < 26).length >= 2 ||
            (curMode === 'emergency' && Boolean(nextLifecycle && nextLifecycle.stage >= 3 && nextLifecycle.stage < 10));

          if (hubBusy && nextTime - lastDivert > 12) {
            // Eastbound car approaching West bypass turnoff (x in 52..72, y ≈ 91.5) -> take North Alt Route!
            if (fx > 0.8 && Math.abs(v.y - 91.5) < 3 && v.x >= 50 && v.x <= 72) {
              v.routeWaypoints = [...NORTH_ALT_ROUTE];
              v.waypointIdx = 1;
              v.isRerouting = true;
              stateRef.current.reroutedAt.set(v.id, nextTime);
              action = 'AUTO DIVERT → NORTH ALT ROUTE';
              emitWave(v.x, v.y, '#10B981', 'ALT ROUTE DIVERT', 45);
              pushLog({
                elapsedSec: nextTime,
                category: 'ACTION',
                severity: 'success',
                title: `${v.id} Autonomously Diverted to North Alt Route`,
                detail: 'Detected high traffic/risk at Central Hub via V2V and switched to emerald bypass.',
                senderId: v.id,
              });
            }
            // Westbound car approaching East bypass turnoff (x in 168..190, y ≈ 78.5) -> take South Alt Route!
            else if (fx < -0.8 && Math.abs(v.y - 78.5) < 3 && v.x >= 168 && v.x <= 190) {
              v.routeWaypoints = [...SOUTH_ALT_ROUTE];
              v.waypointIdx = 1;
              v.isRerouting = true;
              stateRef.current.reroutedAt.set(v.id, nextTime);
              action = 'AUTO DIVERT → SOUTH ALT ROUTE';
              emitWave(v.x, v.y, '#10B981', 'ALT ROUTE DIVERT', 45);
              pushLog({
                elapsedSec: nextTime,
                category: 'ACTION',
                severity: 'success',
                title: `${v.id} Autonomously Diverted to South Alt Route`,
                detail: 'Detected high traffic/risk at Central Hub via V2V and switched to emerald bypass.',
                senderId: v.id,
              });
            }
          }
        }

        // 2c) Same-Lane Forward Headway Braking (ONLY same-direction lead cars or crashed obstacles — NEVER perpendicular crossers!)
        let sameLaneLeadStopped = false;
        if (!isIntentionalViolator) {
          const vMs = v.speedKmh / 3.6;
          const stopDist = vMs * 0.4 + (vMs * vMs) / (2 * 7.2);
          let minAheadGap = Infinity;
          let leadVehicle: SimVehicle | null = null;

          for (const o of list) {
            if (o.id === v.id) continue;
            const dx = o.x - v.x;
            const dy = o.y - v.y;
            const forward = dx * fx + dy * fy;
            if (forward <= 0 || forward > 30) continue;
            const lateral = Math.abs(-dx * fy + dy * fx);
            if (lateral > 3.2) continue;

            const hDot = fx * Math.cos(o.headingRad) + fy * Math.sin(o.headingRad);
            // Strictly same-direction lead car (hDot > 0.65) or crashed wreck in lane
            if (hDot > 0.65 || o.isCrashed) {
              const bumperGap = forward - CAR_LENGTH_M;
              if (bumperGap < minAheadGap) {
                minAheadGap = bumperGap;
                leadVehicle = o;
              }
            }
          }

          if (leadVehicle !== null) {
            if (minAheadGap <= 3.0) {
              desiredKmh = 0;
              urgentBrake = true;
              sameLaneLeadStopped = leadVehicle.speedKmh < 3;
              action = `AUTO STOP · SAFE GAP (${leadVehicle.id})`;
            } else if (minAheadGap <= Math.max(10, stopDist + 4.0)) {
              const safeFollow = Math.max(
                0,
                Math.min(leadVehicle.speedKmh * 0.92, ((minAheadGap - 2.2) / 13) * v.cruiseKmh)
              );
              if (safeFollow < desiredKmh) {
                desiredKmh = safeFollow;
                urgentBrake = minAheadGap < 7.0;
                action = `AUTO BRAKE · FOLLOWING ${leadVehicle.id}`;
              }
            }
          }
        }

        // 2d) Cross-Traffic & Merge Autonomous Conflict Resolution (BRAKE OR FASTEN SPEED TO CLEAR!)
        if (!isIntentionalViolator) {
          const myLinks = pairRisks.get(v.id) ?? [];
          for (const lk of myLinks) {
            if (!lk.isApproaching || (lk.riskLevel !== 'HIGH' && lk.riskLevel !== 'MEDIUM')) continue;
            const peerId = lk.fromId === v.id ? lk.toId : lk.fromId;
            const peer = list.find((p) => p.id === peerId);
            if (!peer) continue;

            // Ignore opposite-direction parallel lanes safely separated
            const hDot = fx * Math.cos(peer.headingRad) + fy * Math.sin(peer.headingRad);
            const perpDist = Math.abs(-(peer.x - v.x) * fy + (peer.y - v.y) * fx);
            if (hDot < -0.7 && perpDist > 5.0) continue;

            // Determine priority: closer to conflict point (or already inside hub, or emergency) FASTENS SPEED; farther car BRAKES!
            const egoHub = Math.hypot(v.x - HUB_X, v.y - HUB_Y);
            const peerHub = Math.hypot(peer.x - HUB_X, peer.y - HUB_Y);
            const egoEmergency = v.role === 'police' || v.role === 'ambulance';
            const peerEmergency = peer.role === 'police' || peer.role === 'ambulance';

            const egoHasPriority =
              (egoEmergency && !peerEmergency) ||
              (!peerEmergency &&
                (egoHub < peerHub - 2.0 || (Math.abs(egoHub - peerHub) <= 2.0 && v.id < peer.id)));

            if (lk.riskLevel === 'HIGH') {
              if (!egoHasPriority) {
                desiredKmh = 0;
                urgentBrake = true;
                action = `EMERGENCY BRAKE (YIELD ${peer.id})`;
                const pKey = `${v.id}-${peer.id}-${Math.floor(nextTime / 5)}`;
                if (!stateRef.current.preventedSet.has(pKey)) {
                  stateRef.current.preventedSet.add(pKey);
                  setPreventedCount((c) => c + 1);
                  emitWave(v.x, v.y, '#10B981', 'ACCIDENT PREVENTED', 42);
                  pushLog({
                    elapsedSec: nextTime,
                    category: 'ACTION',
                    severity: 'success',
                    title: `Collision Prevented: ${v.id} braked · ${peer.id} cleared`,
                    detail: 'Autonomous V2V CPA/TTC resolved cross-traffic conflict (yield + speed boost clear).',
                    senderId: v.id,
                    receiverId: peer.id,
                  });
                }
              } else if (desiredKmh > 0) {
                // Priority car FASTENS SPEED (only if path directly ahead is clear!) to clear intersection fast
                desiredKmh = Math.min(v.cruiseKmh + 14, 66);
                action = `AUTO BOOST · CLEARING (${peer.id})`;
              }
            } else if (lk.riskLevel === 'MEDIUM' && !egoHasPriority) {
              desiredKmh = Math.min(desiredKmh, 24);
              action = `V2V SLOWDOWN (${peer.id})`;
            }
          }
        }

        // 2e) Emergency Mode Slowdown Perimeter for Approaching Vehicles
        if (curMode === 'emergency' && nextLifecycle && nextLifecycle.stage >= 3 && nextLifecycle.stage < 10) {
          if (v.id === 'VEH-203' || v.id === 'VEH-204' || v.id === 'VEH-205' || v.id === 'VEH-206') {
            const dHub = Math.hypot(v.x - HUB_X, v.y - HUB_Y);
            if (dHub < 48) {
              desiredKmh = 0;
              urgentBrake = true;
              action = 'INCIDENT AHEAD · STOPPED';
            } else {
              desiredKmh = Math.min(desiredKmh, 22);
              action = 'SLOW DOWN WARNING';
            }
          }
        }

        // 2f) Smooth Acceleration / High-Authority Autonomous Braking
        const prevSpeed = v.speedKmh;
        const maxDecelKmh = (urgentBrake ? 11.5 : 6.8) * 3.6 * dt;
        const maxAccelKmh = 4.2 * 3.6 * dt;
        if (v.speedKmh > desiredKmh) {
          v.speedKmh = Math.max(desiredKmh, v.speedKmh - maxDecelKmh);
        } else {
          v.speedKmh = Math.min(desiredKmh, v.speedKmh + maxAccelKmh);
        }

        // 2g) Hard Physical Separation Guard with Strict Main-Road Priority & 1.2s Anti-Stall Release
        const speedMs = v.speedKmh / 3.6;
        const candX = v.x + fx * speedMs * dt;
        const candY = v.y + fy * speedMs * dt;

        const prevHold = stateRef.current.holdTimeByVeh.get(v.id) ?? 0;
        let blockedPhysically = false;
        let blockingBySameLane = false;
        if (!isIntentionalViolator) {
          const egoOnMain =
            Math.abs(v.x - 113.5) < 4 ||
            Math.abs(v.x - 126.5) < 4 ||
            Math.abs(v.y - 78.5) < 4 ||
            Math.abs(v.y - 91.5) < 4;

          for (const o of list) {
            if (o.id === v.id) continue;
            const dx = o.x - v.x;
            const dy = o.y - v.y;
            const forward = dx * fx + dy * fy;
            if (forward <= 0.4) continue;
            const lateral = Math.abs(-dx * fy + dy * fx);
            if (lateral > 4.6) continue;
            const curDist = Math.hypot(dx, dy);
            const nextDist = Math.hypot(o.x - candX, o.y - candY);
            if (nextDist < SAFE_CENTER_GAP_M && nextDist < curDist) {
              const hDot = fx * Math.cos(o.headingRad) + fy * Math.sin(o.headingRad);
              const peerOnMain =
                Math.abs(o.x - 113.5) < 4 ||
                Math.abs(o.x - 126.5) < 4 ||
                Math.abs(o.y - 78.5) < 4 ||
                Math.abs(o.y - 91.5) < 4;

              // Same-direction lead car always holds; for perpendicular crossings, main-avenue traffic
              // gets priority over bypass/ring cars (or lower ID if both are equal), so one ALWAYS clears!
              const isSameDir = hDot >= 0.65;
              const iYield =
                isSameDir ||
                o.isCrashed ||
                (!egoOnMain && peerOnMain) ||
                (egoOnMain === peerOnMain && v.id > o.id);

              if (iYield) {
                blockedPhysically = true;
                blockingBySameLane = isSameDir;
                action = isSameDir
                  ? `AUTO STOP · SAFE GAP (${o.id})`
                  : `YIELDING TO ${o.id}`;
                break;
              }
            }
          }
        }

        // Fast 1.2s Anti-Stall Release for any non-red-light, non-same-lane hold
        const isAtRedLight = action === 'RED SIGNAL STOP';
        if (blockedPhysically && !isAtRedLight && !blockingBySameLane && !sameLaneLeadStopped && prevHold > 1.2) {
          blockedPhysically = false;
          v.speedKmh = Math.max(v.speedKmh, 26);
          action = 'AUTO BOOST · CLEARING';
          stateRef.current.holdTimeByVeh.set(v.id, 0);
        }

        if (blockedPhysically) {
          v.speedKmh = 0;
          v.vx = 0;
          v.vy = 0;
          v.isBraking = true;
          stateRef.current.holdTimeByVeh.set(v.id, isAtRedLight ? 0 : prevHold + dt);
        } else {
          const finalSpeedMs = v.speedKmh / 3.6;
          v.vx = fx * finalSpeedMs;
          v.vy = fy * finalSpeedMs;
          v.x = v.x + v.vx * dt;
          v.y = v.y + v.vy * dt;
          v.isBraking = v.speedKmh < prevSpeed - 0.15 || desiredKmh === 0;
          stateRef.current.holdTimeByVeh.set(v.id, v.speedKmh < 1.0 && !isAtRedLight ? prevHold + dt : 0);
        }
        v.safetyAction = action;

        const lastPt = v.trail[v.trail.length - 1];
        if (!lastPt || Math.hypot(v.x - lastPt.x, v.y - lastPt.y) >= 1.5) {
          v.trail = [...v.trail.slice(-13), { x: v.x, y: v.y }];
        }
      }

      // 3) 10-Stage Emergency Lifecycle & Real OBB-SAT Accident Detection
      if (curMode === 'emergency' && nextLifecycle) {
        const vio = list.find((v) => v.id === 'VIO-901');
        const vic = list.find((v) => v.id === 'VEH-101');
        const pol = list.find((v) => v.id === 'POL-601');
        const amb = list.find((v) => v.id === 'AMB-701');

        if (nextLifecycle.stage === 1 && vio && vio.x <= 142) {
          nextLifecycle.stage = 2;
          nextLifecycle.label = 'Red-Light Violation Detected — ANPR Captured VNT-9019';
          emitWave(vio.x, vio.y, '#F59E0B', 'ANPR RED-LIGHT VIOLATION', 55);
          pushLog({
            elapsedSec: nextTime,
            category: 'ALERT',
            severity: 'warning',
            title: 'Red-Light Violation (ANPR: VNT-9019)',
            detail: 'VIO-901 crossed E→W stop line on RED signal at 64 km/h.',
            senderId: 'VIO-901',
          });
        }

        if (
          nextLifecycle.stage === 2 &&
          vio &&
          vic &&
          (obbIntersects(vio, vic) || Math.hypot(vio.x - vic.x, vio.y - vic.y) < 7.2)
        ) {
          vio.isCrashed = true;
          vic.isCrashed = true;
          vio.speedKmh = 0;
          vic.speedKmh = 0;
          stateRef.current.crashTriggeredAt = nextTime;

          nextLifecycle.stage = 3;
          nextLifecycle.label = 'OBB-SAT Collision Detected — Alerting Police & Rescue 1122';
          nextLifecycle.blockageRemainingSec = 300;
          emitWave((vio.x + vic.x) / 2, (vio.y + vic.y) / 2, '#DC2626', 'ACCIDENT DETECTED', 120);

          const acc: SimAccident = {
            id: `ACC-${Date.now().toString().slice(-4)}`,
            elapsedSec: nextTime,
            involvedIds: ['VIO-901', 'VEH-101'],
            involvedPlates: ['VNT-9019', 'VNT-1014'],
            roadName: 'Central Hub Intersection',
            x: (vio.x + vic.x) / 2,
            y: (vio.y + vic.y) / 2,
            severity: 'Critical',
            policeDispatched: true,
            rescueDispatched: true,
            blockageRemainingSec: 300,
            cleared: false,
          };
          setAccidents((prev) => [acc, ...prev]);

          pushLog({
            elapsedSec: nextTime,
            category: 'ALERT',
            severity: 'critical',
            title: 'ACCIDENT DETECTED (OBB-SAT 4.6m × 2.0m)',
            detail: 'VIO-901 (VNT-9019) collided with VEH-101 (VNT-1014) at Central Hub.',
          });

          vanetApi
            .postSimulationAccident({
              involved_vehicles: ['VIO-901', 'VEH-101'],
              involved_plates: ['VNT-9019', 'VNT-1014'],
              gps_lat: 0.0,
              gps_lng: 0.0,
              road_name: 'Central Hub Intersection',
              area_name: 'Central Hub',
              severity: 'Critical',
              notified_vehicles_count: list.length - 2,
            })
            .catch(() => {});
        }

        if (stateRef.current.crashTriggeredAt !== null) {
          const sinceCrash = nextTime - stateRef.current.crashTriggeredAt;
          if (nextLifecycle.stage < 10) {
            nextLifecycle.blockageRemainingSec = Math.max(0, Math.round(300 - sinceCrash * 10));
          }

          if (nextLifecycle.stage === 3 && sinceCrash >= 1.2 && pol) {
            nextLifecycle.stage = 4;
            nextLifecycle.label = 'NW Police Station Dispatched POL-601';
            nextLifecycle.policeStatus = 'REPORT RECEIVED · DISPATCHED';
            pol.cruiseKmh = 64;
            pol.routeWaypoints = [
              { x: pol.x, y: pol.y },
              { x: 108, y: 38 },
              { x: 108, y: 74 },
              { x: 54, y: 38 },
            ];
            pol.waypointIdx = 1;
            emitWave(40, 28, '#2563EB', 'POLICE DISPATCHED', 75);
            pushLog({
              elapsedSec: nextTime,
              category: 'POLICE',
              severity: 'warning',
              title: 'NW Police Station: POL-601 Dispatched',
              detail: 'Automated ANPR & crash report filed (Offender: VNT-9019).',
            });
          } else if (nextLifecycle.stage === 4 && sinceCrash >= 2.4 && amb) {
            nextLifecycle.stage = 5;
            nextLifecycle.label = 'SE Rescue 1122 Dispatched AMB-701 (SOS)';
            nextLifecycle.rescueStatus = 'SOS RECEIVED · DISPATCHED';
            amb.cruiseKmh = 66;
            amb.routeWaypoints = [
              { x: amb.x, y: amb.y },
              { x: 132, y: 132 },
              { x: 132, y: 92 },
              { x: 184, y: 132 },
            ];
            amb.waypointIdx = 1;
            emitWave(198, 138, '#059669', 'RESCUE 1122 SOS', 75);
            pushLog({
              elapsedSec: nextTime,
              category: 'RESCUE',
              severity: 'warning',
              title: 'Rescue 1122 SOS: AMB-701 Dispatched',
              detail: 'Authenticated HMAC ambulance en route to Central Hub.',
            });
          } else if (nextLifecycle.stage === 5 && sinceCrash >= 3.8) {
            nextLifecycle.stage = 6;
            nextLifecycle.greenWaveActive = true;
            nextLifecycle.label = 'Emergency Green Wave Signal Preemption Active';
            pushLog({
              elapsedSec: nextTime,
              category: 'ACTION',
              severity: 'info',
              title: 'Emergency Green Wave Active',
              detail: 'Cross-corridor signals locked RED; POL-601 & AMB-701 hold uninterrupted GREEN priority.',
            });
          } else if (nextLifecycle.stage === 6 && sinceCrash >= 5.5) {
            nextLifecycle.stage = 7;
            nextLifecycle.label = '5-Minute Blockage Alert & Bypass Rerouting Active';
            emitWave(HUB_X, HUB_Y, '#E45D3F', 'ROAD BLOCKED · REROUTE', 105);
            pushLog({
              elapsedSec: nextTime,
              category: 'V2V',
              severity: 'warning',
              title: 'Road Blockage Broadcast (5 min)',
              detail: 'Approaching vehicles diverted onto outer emerald bypass routes.',
            });
          } else if (nextLifecycle.stage === 7 && sinceCrash >= 7.2) {
            nextLifecycle.stage = 8;
            nextLifecycle.label = 'Slow-Down Alerts Broadcast to Approaching Lanes';
            pushLog({
              elapsedSec: nextTime,
              category: 'V2V',
              severity: 'warning',
              title: 'Approaching Traffic Warned',
              detail: 'VEH-203..VEH-206 slowing down safely before Central Hub incident perimeter.',
            });
          } else if (nextLifecycle.stage === 8 && sinceCrash >= 10.0) {
            nextLifecycle.stage = 9;
            nextLifecycle.label = 'Dual-Bay Escort — FIR Filed & Hospital Admission';
            nextLifecycle.policeStatus = 'FIR FILED · BAY 2';
            nextLifecycle.rescueStatus = 'PATIENT CARE · BAY 2';
            if (vio) {
              vio.isCrashed = false;
              vio.x = 58;
              vio.y = 38;
              vio.speedKmh = 0;
              vio.safetyAction = 'CUSTODY · BAY 2';
            }
            if (vic) {
              vic.isCrashed = false;
              vic.x = 178;
              vic.y = 132;
              vic.speedKmh = 0;
              vic.safetyAction = 'RESCUE 1122 · BAY 2';
            }
            pushLog({
              elapsedSec: nextTime,
              category: 'POLICE',
              severity: 'success',
              title: 'Dual-Bay Escort Completed',
              detail: 'VIO-901 escorted to Police Bay 2 (FIR Filed); VEH-101 admitted to Hospital Bay 2.',
            });
          } else if (nextLifecycle.stage === 9 && sinceCrash >= 14.5) {
            nextLifecycle.stage = 10;
            nextLifecycle.label = 'Road Cleared & Normal Traffic Signals Restored';
            nextLifecycle.policeStatus = 'CASE LOGGED';
            nextLifecycle.rescueStatus = 'PATIENT ADMITTED';
            nextLifecycle.blockageRemainingSec = 0;
            nextLifecycle.greenWaveActive = false;
            nextLifecycle.roadCleared = true;
            emitWave(HUB_X, HUB_Y, '#10B981', 'ROAD CLEARED', 95);
            setAccidents((prev) =>
              prev.map((a, idx) => (idx === 0 ? { ...a, blockageRemainingSec: 0, cleared: true } : a))
            );
            pushLog({
              elapsedSec: nextTime,
              category: 'ACTION',
              severity: 'success',
              title: 'ACCIDENT CLEARED — Traffic Restored',
              detail: 'Blockage timer cleared, slowdown alerts lifted, and normal signals resumed.',
            });
          }
        }
      }

      stateRef.current.vehicles = list;
      stateRef.current.lifecycle = nextLifecycle;
      setElapsedSec(nextTime);
      setNsSignalGreen(nsGreen);
      setVehicles(list);
      setActiveLinks(links);
      setWaves(nextWaves);
      setLifecycle(nextLifecycle);
    }, 50);

    return () => window.clearInterval(timer);
  }, [emitWave, pushLog]);

  const selectedVehicle = vehicles.find((v) => v.id === selectedVehicleId) ?? vehicles[0];

  return (
    <SimulationContext.Provider
      value={{
        mode,
        isRunning,
        elapsedSec,
        nsSignalGreen,
        v2vRadiusMeters,
        playbackSpeed,
        isNightMode,
        followSelected,
        showAllRings,
        showSensors,
        vehicles,
        activeLinks,
        waves,
        logs,
        accidents,
        selectedVehicleId,
        selectedVehicle,
        preventedCount,
        lifecycle,
        setMode,
        toggleRunning,
        cycleV2VRadius,
        cyclePlaybackSpeed,
        toggleNightMode,
        toggleFollowSelected,
        toggleAllRings,
        toggleSensors,
        setSelectedVehicleId,
        resetSimulation,
        triggerFakeRoamer,
        triggerFakeSiren,
        triggerUnverifiedRumor,
      }}
    >
      {children}
    </SimulationContext.Provider>
  );
};

export function useSimulation(): SimulationContextValue {
  const ctx = useContext(SimulationContext);
  if (!ctx) throw new Error('useSimulation must be used inside SimulationProvider');
  return ctx;
}
