import React, { createContext, useCallback, useContext, useEffect, useRef, useState } from 'react';
import { vanetApi } from '../api/client';
import {
  playAccidentAlertBeep,
  playEmergencySirenPulse,
  playSecurityAlertTone,
} from '../utils/soundEffects';
import type {
  ActiveV2VLink,
  BroadcastWave,
  EmergencyLifecycleState,
  SimAccident,
  SimLogEntry,
  SimMode,
  SimVehicle,
} from '../types/vanet';

export type AccidentZone = 'hub' | 'north' | 'south' | 'east' | 'west';

export interface GlobalNotification {
  id: string;
  title: string;
  detail: string;
  severity: 'critical' | 'warning' | 'info' | 'success';
  timestamp: string;
  read: boolean;
}

export const WORLD_W = 240;
export const WORLD_H = 170;
export const HUB_X = 120;
export const HUB_Y = 85;
export const V2V_RADII = [35, 50, 75, 100] as const;

const CAR_LENGTH_M = 6.8;
const SAFE_CENTER_GAP_M = 8.4; // guarantees visible clearance between 6.8m vehicles

/** Exact 2D Oriented Bounding Box Separating Axis Theorem check (aligned with rendered vehicle chassis). */
export function obbIntersects(a: SimVehicle, b: SimVehicle): boolean {
  const halfL = 3.2;
  const halfW = 1.6;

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

function resolveRoadName(x: number, y: number): string {
  if (Math.abs(x - HUB_X) <= 22 && Math.abs(y - HUB_Y) <= 22) {
    return 'Central Hub Intersection';
  }
  if (Math.abs(x - 113.5) <= 10 || Math.abs(x - 126.5) <= 10) {
    return y < HUB_Y ? 'North Main Avenue' : 'South Main Avenue';
  }
  if (Math.abs(y - 78.5) <= 10 || Math.abs(y - 91.5) <= 10) {
    return x < HUB_X ? 'West Central Avenue' : 'East Central Avenue';
  }
  if (y < 52) return 'North Arterial & Bypass Corridor';
  if (y > 120) return 'South Arterial & Bypass Corridor';
  if (x < 60) return 'West Arterial Ring Road';
  return 'East Arterial Ring Road';
}

/** Build an on-road waypoint route from Police HQ or General Hospital straight onto the accident road. */
function buildEmergencyRoadRoute(
  unit: 'police' | 'ambulance',
  startX: number,
  startY: number,
  accX: number,
  accY: number
): Array<{ x: number; y: number }> {
  const start = { x: startX, y: startY };
  const isHubOrNS =
    (Math.abs(accX - HUB_X) <= 22 && Math.abs(accY - HUB_Y) <= 22) ||
    Math.abs(accX - HUB_X) <= 16;
  const isEWWest = !isHubOrNS && Math.abs(accY - HUB_Y) <= 16 && accX < HUB_X;
  const isEWEast = !isHubOrNS && Math.abs(accY - HUB_Y) <= 16 && accX > HUB_X;

  if (unit === 'police') {
    if (isHubOrNS) {
      const stopY = accY >= 40 ? Math.max(32, accY - 9) : Math.min(138, accY + 9);
      return [start, { x: 40, y: 37 }, { x: 40, y: 26 }, { x: 113.5, y: 26 }, { x: 113.5, y: stopY }];
    }
    if (isEWWest) {
      const laneY = accY < HUB_Y ? 78.5 : 91.5;
      return [start, { x: 40, y: 37 }, { x: 40, y: laneY }, { x: Math.max(48, accX - 9), y: laneY }];
    }
    if (isEWEast) {
      const laneY = accY < HUB_Y ? 78.5 : 91.5;
      return [
        start,
        { x: 40, y: 37 },
        { x: 40, y: 26 },
        { x: 113.5, y: 26 },
        { x: 113.5, y: laneY },
        { x: Math.max(136, accX - 9), y: laneY },
      ];
    }
    if (accY < HUB_Y) {
      return [start, { x: 40, y: 37 }, { x: 40, y: 26 }, { x: Math.max(48, accX - 9), y: 26 }];
    }
    return [start, { x: 40, y: 37 }, { x: 40, y: 144 }, { x: Math.max(48, accX - 9), y: 144 }];
  }

  // Ambulance (SE General Hospital Bay 1 at 183, 147)
  if (isHubOrNS) {
    const stopY = accY <= 130 ? Math.min(138, accY + 9) : Math.max(32, accY - 9);
    return [start, { x: 170, y: 144 }, { x: 126.5, y: 144 }, { x: 126.5, y: stopY }];
  }
  if (isEWEast) {
    const laneY = accY < HUB_Y ? 78.5 : 91.5;
    return [start, { x: 198, y: 118 }, { x: 198, y: laneY }, { x: Math.min(190, accX + 9), y: laneY }];
  }
  if (isEWWest) {
    const laneY = accY < HUB_Y ? 78.5 : 91.5;
    return [
      start,
      { x: 170, y: 144 },
      { x: 126.5, y: 144 },
      { x: 126.5, y: laneY },
      { x: Math.min(104, accX + 9), y: laneY },
    ];
  }
  if (accY > HUB_Y) {
    return [start, { x: 170, y: 144 }, { x: Math.min(164, accX + 9), y: 144 }];
  }
  return [start, { x: 198, y: 118 }, { x: 198, y: 26 }, { x: Math.min(190, accX + 9), y: 26 }];
}

function buildEmergencyReturnRoute(
  unit: 'police' | 'ambulance',
  curX: number,
  curY: number
): Array<{ x: number; y: number }> {
  const start = { x: curX, y: curY };
  if (unit === 'police') {
    return [start, { x: 113.5, y: 26 }, { x: 40, y: 26 }, { x: 40, y: 37 }, { x: 47, y: 37 }];
  }
  return [start, { x: 126.5, y: 144 }, { x: 170, y: 144 }, { x: 205, y: 147 }];
}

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
      makeVehicle('VEH-101', 'VNT-1014', 'civilian', [{ x: 113.5, y: 36 }, { x: 113.5, y: 162 }], 48, '#2563EB', 95),
      makeVehicle('VIO-901', 'VNT-9019', 'violator', [{ x: 170, y: 78.5 }, { x: 8, y: 78.5 }], 64, '#DC2626', 62),
      makeVehicle('VEH-102', 'VNT-1028', 'autonomous', [{ x: 204, y: 78.5 }, { x: 8, y: 78.5 }], 44, '#0284C7', 96),
      v201,
      v202,
      makeVehicle('VEH-203', 'VNT-2039', 'civilian', [{ x: 126.5, y: 152 }, { x: 126.5, y: 8 }], 42, '#475569', 94),
      makeVehicle('VEH-204', 'VNT-2045', 'civilian', [{ x: 30, y: 91.5 }, { x: 232, y: 91.5 }], 45, '#64748B', 91),
      makeVehicle('VEH-205', 'VNT-2052', 'civilian', [{ x: 113.5, y: 8 }, { x: 113.5, y: 162 }], 40, '#334155', 93),
      makeVehicle('VEH-206', 'VNT-2066', 'civilian', [{ x: 228, y: 78.5 }, { x: 8, y: 78.5 }], 40, '#475569', 90),
      makeVehicle('VEH-207', 'VNT-2073', 'civilian', [{ x: 126.5, y: 128 }, { x: 126.5, y: 8 }], 42, '#3B82F6', 94),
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
  soundEnabled: boolean;
  wsConnected: boolean;
  notifications: GlobalNotification[];
  unreadCount: number;
  trustHistory: Record<string, Array<{ t: number; score: number }>>;
  trafficDensity: number;
  setMode: (mode: SimMode) => void;
  toggleRunning: () => void;
  cycleV2VRadius: () => void;
  cyclePlaybackSpeed: () => void;
  toggleNightMode: () => void;
  toggleFollowSelected: () => void;
  toggleAllRings: () => void;
  toggleSensors: () => void;
  toggleSound: () => void;
  markAllNotificationsRead: () => void;
  setTrafficDensity: (count: number) => void;
  setSelectedVehicleId: (id: string) => void;
  resetSimulation: (nextMode?: SimMode) => void;
  triggerFakeRoamer: () => void;
  triggerFakeSiren: () => void;
  triggerUnverifiedRumor: () => void;
  triggerSybilAttack: () => void;
  triggerGpsJamming: () => void;
  triggerManualAccident: (zone: AccidentZone) => void;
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
  const [soundEnabled, setSoundEnabled] = useState<boolean>(true);
  const [wsConnected, setWsConnected] = useState<boolean>(false);
  const [notifications, setNotifications] = useState<GlobalNotification[]>([]);
  const [trafficDensity, setTrafficDensityState] = useState<number>(16);
  const [trustHistory, setTrustHistory] = useState<Record<string, Array<{ t: number; score: number }>>>(() => {
    const init: Record<string, Array<{ t: number; score: number }>> = {};
    for (const v of buildInitialFleet('prevention')) {
      init[v.id] = [{ t: 0, score: v.trustScore }];
    }
    return init;
  });

  const stateRef = useRef({
    mode,
    isRunning,
    elapsedSec,
    nsSignalGreen,
    v2vRadiusMeters,
    playbackSpeed,
    soundEnabled,
    vehicles,
    waves,
    lifecycle,
    lastPairLogAt: new Map<string, number>(),
    lastTrustSampleAt: 0,
    crashTriggeredAt: null as number | null,
    activeCrash: null as {
      id: string;
      x: number;
      y: number;
      roadName: string;
      involvedIds: [string, string];
      involvedPlates: [string, string];
    } | null,
    preventedSet: new Set<string>(),
    reroutedAt: new Map<string, number>(),
    holdTimeByVeh: new Map<string, number>(),
  });

  stateRef.current.mode = mode;
  stateRef.current.isRunning = isRunning;
  stateRef.current.v2vRadiusMeters = v2vRadiusMeters;
  stateRef.current.playbackSpeed = playbackSpeed;
  stateRef.current.soundEnabled = soundEnabled;

  const pushNotification = useCallback(
    (title: string, detail: string, severity: GlobalNotification['severity'] = 'info') => {
      setNotifications((prev) => [
        {
          id: `NOTIF-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
          title,
          detail,
          severity,
          timestamp: new Date().toLocaleTimeString(),
          read: false,
        },
        ...prev.slice(0, 39),
      ]);
    },
    []
  );

  const markAllNotificationsRead = useCallback(() => {
    setNotifications((prev) => prev.map((n) => ({ ...n, read: true })));
  }, []);

  const unreadCount = notifications.filter((n) => !n.read).length;

  // Live WebSocket client (/ws/live) for real-time cross-tab Admin/Driver sync
  useEffect(() => {
    if (typeof window === 'undefined') return;
    let ws: WebSocket | null = null;
    let reconnectTimer: number | null = null;
    let closed = false;

    const connect = () => {
      if (closed) return;
      const proto = window.location.protocol === 'https:' ? 'wss:' : 'ws:';
      const wsUrl = `${proto}//${window.location.host}/ws/live`;
      try {
        ws = new WebSocket(wsUrl);
        ws.onopen = () => setWsConnected(true);
        ws.onclose = () => {
          setWsConnected(false);
          if (!closed) {
            reconnectTimer = window.setTimeout(connect, 4000);
          }
        };
        ws.onerror = () => {
          setWsConnected(false);
        };
        ws.onmessage = (ev) => {
          try {
            const msg = JSON.parse(ev.data) as { event?: string; data?: Record<string, unknown> };
            if (!msg.event || msg.event === 'CONNECTED' || msg.event === 'ACK') return;
            const d = msg.data ?? {};
            if (msg.event === 'ACCIDENT_REPORT') {
              pushNotification(
                `WS Sync: Accident on ${String(d.road_name ?? 'Urban Corridor')}`,
                `Vehicles: ${Array.isArray(d.involved_vehicles) ? d.involved_vehicles.join(' × ') : 'Active collision'}`,
                'critical'
              );
            } else if (msg.event === 'POLICE_DISPATCH') {
              pushNotification(
                `WS Sync: Police ${String(d.assigned_unit ?? 'POL-601')} Dispatched`,
                `${String(d.offender_id ?? 'Offender')} — ${String(d.misbehavior_type ?? 'Violation')}`,
                'warning'
              );
            } else if (msg.event === 'ML_DETECTION') {
              pushNotification(
                `XGBoost Detection: ${String(d.attack_type ?? 'Anomaly')}`,
                `${String(d.vehicle_id ?? 'Vehicle')} flagged (${String(d.confidence ?? '')}% conf · Trust ${String(d.trust_score ?? '')})`,
                'critical'
              );
            } else if (msg.event === 'POLICE_STATUS_UPDATED') {
              pushNotification(
                `Case ${String(d.report_id ?? '')} → ${String(d.dispatch_status ?? '')}`,
                `Updated for ${String(d.offender_id ?? 'Vehicle')}`,
                'success'
              );
            }
          } catch {
            // ignore non-JSON frames
          }
        };
      } catch {
        setWsConnected(false);
      }
    };

    connect();
    return () => {
      closed = true;
      if (reconnectTimer) window.clearTimeout(reconnectTimer);
      ws?.close();
    };
  }, [pushNotification]);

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
    stateRef.current.activeCrash = null;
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
  const toggleSound = useCallback(() => setSoundEnabled((s) => !s), []);

  const setTrafficDensity = useCallback((desiredCount: number) => {
    const clamped = Math.max(8, Math.min(24, Math.round(desiredCount)));
    setTrafficDensityState(clamped);
    const current = [...stateRef.current.vehicles];
    const nonEmergency = current.filter(
      (v) => v.role !== 'police' && v.role !== 'ambulance' && v.role !== 'violator' && v.role !== 'rogue'
    );
    const desiredCivilians = Math.max(6, clamped - 2);

    if (nonEmergency.length < desiredCivilians) {
      const toAdd = desiredCivilians - nonEmergency.length;
      const ringRoutes = [OUTER_CITY_RING_NORTH, OUTER_CITY_RING_SOUTH, NORTH_ALT_ROUTE, SOUTH_ALT_ROUTE];
      const colors = ['#0284C7', '#0D9488', '#6366F1', '#475569', '#0EA5E9', '#3B82F6'];
      for (let k = 0; k < toAdd; k++) {
        const num = 300 + Math.floor(Math.random() * 500);
        const id = `VEH-${num}`;
        if (current.some((v) => v.id === id)) continue;
        const route = ringRoutes[(nonEmergency.length + k) % ringRoutes.length];
        const startIdx = (k + 1) % Math.max(1, route.length - 1);
        const spawned = makeVehicle(
          id,
          `VNT-${num}9`,
          'civilian',
          route,
          42 + (k % 4) * 3,
          colors[k % colors.length],
          92,
          startIdx
        );
        current.push(spawned);
      }
    } else if (nonEmergency.length > desiredCivilians) {
      let removeCount = nonEmergency.length - desiredCivilians;
      for (let idx = current.length - 1; idx >= 0 && removeCount > 0; idx--) {
        const v = current[idx];
        if (
          v.role === 'civilian' &&
          !v.isCrashed &&
          v.id !== 'VEH-101' &&
          v.id !== 'VEH-102' &&
          v.id !== stateRef.current.vehicles[0]?.id
        ) {
          current.splice(idx, 1);
          removeCount--;
        }
      }
    }

    stateRef.current.vehicles = current;
    setVehicles(current);
  }, []);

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

    if (stateRef.current.soundEnabled) playSecurityAlertTone();
    pushNotification(
      'Rogue Roamer ROG-901 Flagged',
      'Position & Speed Spoofing detected. POL-601 dispatched & live XGBoost/XAI audit triggered.',
      'critical'
    );

    // Live Simulator → XGBoost + TreeSHAP/LIME + Dynamic Trust Backend Pipeline
    vanetApi
      .analyzePrediction({
        vehicle_id: 'ROG-901',
        license_plate: 'VNT-9901',
        features: {
          pos_x1: 752.8, pos_y1: 148.9, spd_x1: 11.2, spd_y1: 1.5,
          pos_x2: 1380.4, pos_y2: 912.6, spd_x2: 12.1, spd_y2: 1.4,
          speed_mag1: 11.3, speed_mag2: 12.18, delta_t: 0.25,
          delta_pos_x: 627.6, delta_pos_y: 763.7, delta_pos_magnitude: 988.5,
          delta_spd_x: 0.9, delta_spd_y: -0.1, delta_spd_magnitude: 0.91,
          acceleration_magnitude: 3.64, heading_angle1: 0.13, heading_angle2: 0.12,
          pos_residual: 985.7,
        },
      })
      .catch(() => {});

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
  }, [emitWave, pushLog, pushNotification]);

  const triggerFakeSiren = useCallback(() => {
    const t = stateRef.current.elapsedSec;
    if (stateRef.current.soundEnabled) playSecurityAlertTone();
    emitWave(HUB_X, HUB_Y, '#D97706', 'FAKE SIREN REJECTED', 80);
    pushNotification(
      'Fake Emergency Siren Rejected',
      'HMAC-SHA256 verification failed for ROG-FAKE-SIREN. Priority denied.',
      'warning'
    );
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
  }, [emitWave, pushLog, pushNotification]);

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

  const triggerSybilAttack = useCallback(() => {
    const t = stateRef.current.elapsedSec;
    if (stateRef.current.soundEnabled) playSecurityAlertTone();
    const ghosts: SimVehicle[] = [
      makeVehicle('SYB-801', 'VNT-SYB1', 'rogue', [{ x: 113.5, y: 58 }, { x: 113.5, y: 158 }], 58, '#9333EA', 14),
      makeVehicle('SYB-802', 'VNT-SYB2', 'rogue', [{ x: 156, y: 78.5 }, { x: 18, y: 78.5 }], 60, '#9333EA', 12),
    ].map((g) => ({ ...g, isAttacking: true, attackType: 'Sybil Ghost Identity Spoofing' }));

    const nextFleet = [
      ...stateRef.current.vehicles.filter((v) => !v.id.startsWith('SYB-')),
      ...ghosts,
    ];
    stateRef.current.vehicles = nextFleet;
    setVehicles(nextFleet);
    setSelectedVehicleId('SYB-801');
    emitWave(HUB_X, HUB_Y, '#9333EA', 'SYBIL ATTACK DETECTED', 115);

    pushNotification(
      'Sybil Attack Blocked (SYB-801 / SYB-802)',
      '2 spoofed ghost identities detected & sent to live XGBoost + TreeSHAP pipeline.',
      'critical'
    );
    pushLog({
      elapsedSec: t,
      category: 'ALERT',
      severity: 'critical',
      title: 'Sybil Attack Detected — Ghost IDs SYB-801 & SYB-802',
      detail: 'Multiple fabricated BSM identities from same radio source flagged by XGBoost + RSU trust guard.',
      senderId: 'SYB-801',
    });

    vanetApi
      .analyzePrediction({
        vehicle_id: 'SYB-801',
        license_plate: 'VNT-SYB1',
        features: {
          pos_x1: 780.0, pos_y1: 410.0, spd_x1: 8.17, spd_y1: -2.05,
          pos_x2: 780.0, pos_y2: 410.0, spd_x2: 10.08, spd_y2: -2.46,
          speed_mag1: 8.42, speed_mag2: 10.38, delta_t: 1.0,
          delta_pos_x: 0.0, delta_pos_y: 0.0, delta_pos_magnitude: 0.0,
          delta_spd_x: 1.91, delta_spd_y: -0.4, delta_spd_magnitude: 1.95,
          acceleration_magnitude: 1.95, heading_angle1: -0.24, heading_angle2: -0.23,
          pos_residual: 8.42,
        },
      })
      .catch(() => {});

    vanetApi
      .postPoliceReport({
        offender_id: 'SYB-801',
        offender_plate: 'VNT-SYB1',
        misbehavior_type: 'Sybil Ghost Identity Attack',
        gps_lat: 0.0,
        gps_lng: 0.0,
        road_name: 'Central Hub Intersection',
        area_name: 'Central Hub Zone',
        evidence: 'Multiple forged V2V identities detected simultaneously with identical kinematic signatures.',
        dispatch_status: 'DISPATCHED',
      })
      .catch(() => {});
  }, [emitWave, pushLog, pushNotification]);

  const triggerGpsJamming = useCallback(() => {
    const t = stateRef.current.elapsedSec;
    if (stateRef.current.soundEnabled) playSecurityAlertTone();
    const target = stateRef.current.vehicles.find((v) => v.id === 'VEH-102') ?? stateRef.current.vehicles[0];
    if (target) {
      target.trustScore = Math.max(25, target.trustScore - 28);
      target.isAttacking = true;
      target.attackType = 'GPS Signal Jamming / Speed Spike';
    }
    emitWave(target?.x ?? HUB_X, target?.y ?? HUB_Y, '#EA580C', 'GPS JAMMING DETECTED', 105);
    pushNotification(
      'GPS Jamming & Speed Spike Detected',
      `Anomalous acceleration spike on ${target?.id ?? 'VEH-102'} sent to XGBoost + XAI.`,
      'warning'
    );
    pushLog({
      elapsedSec: t,
      category: 'ALERT',
      severity: 'critical',
      title: `GPS Jamming Anomaly — ${target?.id ?? 'VEH-102'}`,
      detail: 'Sudden 50 m/s² kinematic residual triggered XGBoost + TreeSHAP audit and trust score drop.',
      senderId: target?.id ?? 'VEH-102',
    });

    vanetApi
      .analyzePrediction({
        vehicle_id: target?.id ?? 'VEH-102',
        license_plate: target?.plate ?? 'VNT-1028',
        features: {
          pos_x1: 610.0, pos_y1: 520.0, spd_x1: 10.0, spd_y1: 0.0,
          pos_x2: 620.5, pos_y2: 520.0, spd_x2: 58.0, spd_y2: 14.0,
          speed_mag1: 10.0, speed_mag2: 59.67, delta_t: 1.0,
          delta_pos_x: 10.5, delta_pos_y: 0.0, delta_pos_magnitude: 10.5,
          delta_spd_x: 48.0, delta_spd_y: 14.0, delta_spd_magnitude: 50.0,
          acceleration_magnitude: 50.0, heading_angle1: 0.0, heading_angle2: 0.24,
          pos_residual: 0.5,
        },
      })
      .catch(() => {});
  }, [emitWave, pushLog, pushNotification]);

  const triggerManualAccident = useCallback(
    (zone: AccidentZone) => {
      const zoneCoords: Record<AccidentZone, { x: number; y: number; road: string }> = {
        hub: { x: 113.5, y: 78.5, road: 'Central Hub Intersection' },
        north: { x: 113.5, y: 46, road: 'North Main Avenue' },
        south: { x: 126.5, y: 122, road: 'South Main Avenue' },
        east: { x: 162, y: 78.5, road: 'East Central Avenue' },
        west: { x: 78, y: 91.5, road: 'West Central Avenue' },
      };
      const cfg = zoneCoords[zone];
      const nextTime = stateRef.current.elapsedSec;
      const fleet =
        stateRef.current.mode === 'emergency'
          ? stateRef.current.vehicles.map((v) => ({ ...v }))
          : buildInitialFleet('emergency');

      const carA = fleet.find((v) => v.role === 'violator') ?? fleet[0];
      const carB =
        fleet.find((v) => v.id !== carA.id && v.role !== 'police' && v.role !== 'ambulance') ??
        fleet[1];
      const pol = fleet.find((v) => v.id === 'POL-601');
      const amb = fleet.find((v) => v.id === 'AMB-701');

      carA.x = cfg.x - 1.2;
      carA.y = cfg.y;
      carA.isCrashed = true;
      carA.speedKmh = 0;
      carA.vx = 0;
      carA.vy = 0;
      carA.isBraking = true;
      carA.safetyAction = 'CRASHED / HAZARD';
      carA.trustScore = Math.max(15, carA.trustScore - 35);

      carB.x = cfg.x + 1.2;
      carB.y = cfg.y;
      carB.isCrashed = true;
      carB.speedKmh = 0;
      carB.vx = 0;
      carB.vy = 0;
      carB.isBraking = true;
      carB.safetyAction = 'CRASHED / HAZARD';

      if (pol) {
        pol.x = 25;
        pol.y = 37;
        pol.cruiseKmh = 84;
        pol.speedKmh = 62;
        pol.routeWaypoints = buildEmergencyRoadRoute('police', pol.x, pol.y, cfg.x, cfg.y);
        pol.waypointIdx = 1;
        pol.safetyAction = 'POLICE EN ROUTE TO ACCIDENT';
        pol.trail = [{ x: pol.x, y: pol.y }];
      }
      if (amb) {
        amb.x = 183;
        amb.y = 147;
        amb.cruiseKmh = 84;
        amb.speedKmh = 62;
        amb.routeWaypoints = buildEmergencyRoadRoute('ambulance', amb.x, amb.y, cfg.x, cfg.y);
        amb.waypointIdx = 1;
        amb.safetyAction = 'AMBULANCE EN ROUTE TO ACCIDENT';
        amb.trail = [{ x: amb.x, y: amb.y }];
      }

      const accId = `ACC-${Date.now().toString().slice(-4)}`;
      stateRef.current.mode = 'emergency';
      stateRef.current.vehicles = fleet;
      stateRef.current.crashTriggeredAt = nextTime;
      stateRef.current.activeCrash = {
        id: accId,
        x: cfg.x,
        y: cfg.y,
        roadName: cfg.road,
        involvedIds: [carA.id, carB.id],
        involvedPlates: [carA.plate, carB.plate],
      };

      const nextLife: EmergencyLifecycleState = {
        stage: 5,
        label: `ACCIDENT ALERT on ${cfg.road} — Police & Ambulance Dispatched Immediately`,
        violatorPlate: carA.plate,
        affectedPlate: carB.plate,
        policeStatus: 'DISPATCHED · EN ROUTE TO ROAD',
        rescueStatus: 'SOS DISPATCHED · EN ROUTE TO ROAD',
        blockageRemainingSec: 300,
        greenWaveActive: true,
        roadCleared: false,
      };
      stateRef.current.lifecycle = nextLife;
      setModeState('emergency');
      setVehicles(fleet);
      setLifecycle(nextLife);
      setIsRunning(true);

      if (stateRef.current.soundEnabled) {
        playAccidentAlertBeep();
        window.setTimeout(() => playEmergencySirenPulse(), 420);
      }

      emitWave(cfg.x, cfg.y, '#DC2626', 'ACCIDENT DETECTED', 130);
      emitWave(40, 28, '#2563EB', 'POLICE DISPATCHED', 80);
      emitWave(198, 138, '#059669', 'AMBULANCE DISPATCHED', 80);

      const acc: SimAccident = {
        id: accId,
        elapsedSec: nextTime,
        involvedIds: [carA.id, carB.id],
        involvedPlates: [carA.plate, carB.plate],
        roadName: cfg.road,
        x: cfg.x,
        y: cfg.y,
        severity: 'Critical',
        policeDispatched: true,
        rescueDispatched: true,
        blockageRemainingSec: 300,
        cleared: false,
      };
      setAccidents((prev) => [acc, ...prev]);
      pushNotification(
        `ACCIDENT ALERT — ${cfg.road}`,
        `${carA.id} × ${carB.id} collided. POL-601 & AMB-701 dispatched immediately onto ${cfg.road}.`,
        'critical'
      );
      pushLog({
        elapsedSec: nextTime,
        category: 'ALERT',
        severity: 'critical',
        title: `ACCIDENT ALERT — ${carA.id} × ${carB.id} on ${cfg.road}`,
        detail: `Collision detected on ${cfg.road}. POL-601 & AMB-701 dispatched immediately with Green Wave.`,
        senderId: carA.id,
        receiverId: carB.id,
      });

      vanetApi
        .postSimulationAccident({
          accident_id: accId,
          involved_vehicles: [carA.id, carB.id],
          involved_plates: [carA.plate, carB.plate],
          gps_lat: 0.0,
          gps_lng: 0.0,
          road_name: cfg.road,
          area_name: cfg.road,
          severity: 'Critical',
          notified_vehicles_count: Math.max(0, fleet.length - 2),
        })
        .catch(() => {});
    },
    [emitWave, pushLog, pushNotification]
  );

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
              const returningToBay = Boolean(nextLifecycle && nextLifecycle.stage >= 9);
              if (returningToBay) {
                v.safetyAction = v.role === 'police' ? 'STATION BAY 2 (FIR)' : 'HOSPITAL BAY 2';
              } else {
                v.safetyAction =
                  v.role === 'police' ? 'ON SCENE · SECURING ROAD' : 'ON SCENE · RESCUE 1122';
                if (nextLifecycle && nextLifecycle.stage >= 3 && nextLifecycle.stage < 9) {
                  if (v.role === 'police') nextLifecycle.policeStatus = 'ON SCENE · SECURING';
                  if (v.role === 'ambulance') nextLifecycle.rescueStatus = 'ON SCENE · TREATING';
                }
              }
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
        const isEmergencyVictim =
          curMode === 'emergency' &&
          v.id === 'VEH-101' &&
          (nextLifecycle?.stage ?? 1) < 3 &&
          stateRef.current.crashTriggeredAt === null;
        const isEmergencyResponder = v.role === 'police' || v.role === 'ambulance';

        if (isEmergencyResponder) {
          action =
            nextLifecycle && nextLifecycle.stage >= 9
              ? v.role === 'police'
                ? 'ESCORTING TO BAY 2'
                : 'TRANSPORTING TO HOSPITAL'
              : v.role === 'police'
              ? 'POLICE EN ROUTE TO ACCIDENT'
              : 'AMBULANCE EN ROUTE TO ACCIDENT';
        }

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
        if (!isIntentionalViolator && !isEmergencyResponder) {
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
        if (!isIntentionalViolator && !isEmergencyResponder) {
          const myLinks = pairRisks.get(v.id) ?? [];
          for (const lk of myLinks) {
            if (!lk.isApproaching || (lk.riskLevel !== 'HIGH' && lk.riskLevel !== 'MEDIUM')) continue;
            const peerId = lk.fromId === v.id ? lk.toId : lk.fromId;
            if (isEmergencyVictim && peerId === 'VIO-901') continue;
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

        // 2e) Emergency Mode Slowdown Perimeter for ALL Approaching Civilian Vehicles around active crash
        if (
          curMode === 'emergency' &&
          !isEmergencyResponder &&
          stateRef.current.activeCrash &&
          nextLifecycle &&
          nextLifecycle.stage >= 3 &&
          nextLifecycle.stage < 10
        ) {
          const crashPos = stateRef.current.activeCrash;
          const dxC = crashPos.x - v.x;
          const dyC = crashPos.y - v.y;
          const dCrash = Math.hypot(dxC, dyC);
          const headingTowardCrash = dxC * fx + dyC * fy > 0;
          if (headingTowardCrash && dCrash < 44 && !v.isRerouting) {
            if (dCrash < 26) {
              desiredKmh = 0;
              urgentBrake = true;
              action = 'ACCIDENT AHEAD · STOPPED';
            } else {
              desiredKmh = Math.min(desiredKmh, 18);
              action = 'ACCIDENT ALERT · SLOWING';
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
        let minPhysicalNextDist = Infinity;
        if (!isIntentionalViolator && !isEmergencyResponder) {
          const egoOnMain =
            Math.abs(v.x - 113.5) < 4 ||
            Math.abs(v.x - 126.5) < 4 ||
            Math.abs(v.y - 78.5) < 4 ||
            Math.abs(v.y - 91.5) < 4;

          for (const o of list) {
            if (o.id === v.id) continue;
            if (isEmergencyVictim && o.id === 'VIO-901') continue;
            if (o.role === 'police' || o.role === 'ambulance') continue;
            const dx = o.x - v.x;
            const dy = o.y - v.y;
            const forward = dx * fx + dy * fy;
            if (forward <= 0.4) continue;
            const lateral = Math.abs(-dx * fy + dy * fx);
            if (lateral > 4.6) continue;
            const curDist = Math.hypot(dx, dy);
            const nextDist = Math.hypot(o.x - candX, o.y - candY);
            if (nextDist < minPhysicalNextDist) minPhysicalNextDist = nextDist;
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

        // Fast 1.2s Anti-Stall Release ONLY when no vehicle is physically overlapping in front
        const isAtRedLight = action === 'RED SIGNAL STOP';
        if (
          blockedPhysically &&
          !isAtRedLight &&
          !blockingBySameLane &&
          !sameLaneLeadStopped &&
          minPhysicalNextDist >= 6.8 &&
          prevHold > 1.2
        ) {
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

      // 3) 10-Stage Emergency Lifecycle & Real OBB-SAT Overlap Accident Detection for ALL Vehicles
      if (curMode === 'emergency' && nextLifecycle) {
        const vio = list.find((v) => v.id === 'VIO-901');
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

        // Detect ANY real vehicle-to-vehicle OBB overlap in Emergency Mode (not just one hardcoded pair!)
        if (stateRef.current.crashTriggeredAt === null) {
          let collidedPair: [SimVehicle, SimVehicle] | null = null;
          for (let i = 0; i < list.length && !collidedPair; i++) {
            const a = list[i];
            if (a.role === 'police' || a.role === 'ambulance' || a.isCrashed) continue;
            if (a.routeWaypoints.length < 2) continue;
            for (let j = i + 1; j < list.length; j++) {
              const b = list[j];
              if (b.role === 'police' || b.role === 'ambulance' || b.isCrashed) continue;
              if (b.routeWaypoints.length < 2) continue;
              // Require at least one of them to be actively moving to avoid static bay false triggers
              if (a.speedKmh < 1 && b.speedKmh < 1) continue;
              if (obbIntersects(a, b)) {
                collidedPair = [a, b];
                break;
              }
            }
          }

          if (collidedPair) {
            const [carA, carB] = collidedPair;
            carA.isCrashed = true;
            carB.isCrashed = true;
            carA.speedKmh = 0;
            carB.speedKmh = 0;
            carA.vx = 0;
            carA.vy = 0;
            carB.vx = 0;
            carB.vy = 0;
            carA.isBraking = true;
            carB.isBraking = true;
            carA.safetyAction = 'CRASHED / HAZARD';
            carB.safetyAction = 'CRASHED / HAZARD';

            const accX = Number(((carA.x + carB.x) / 2).toFixed(1));
            const accY = Number(((carA.y + carB.y) / 2).toFixed(1));
            const roadName = resolveRoadName(accX, accY);

            const accId = `ACC-${Date.now().toString().slice(-4)}`;
            stateRef.current.crashTriggeredAt = nextTime;
            stateRef.current.activeCrash = {
              id: accId,
              x: accX,
              y: accY,
              roadName,
              involvedIds: [carA.id, carB.id],
              involvedPlates: [carA.plate, carB.plate],
            };

            carA.trustScore = Math.max(15, carA.trustScore - 30);
            if (stateRef.current.soundEnabled) {
              playAccidentAlertBeep();
              window.setTimeout(() => playEmergencySirenPulse(), 420);
            }

            // IMMEDIATE DUAL DISPATCH: Police (POL-601) & Ambulance (AMB-701) head straight onto the accident road!
            if (pol) {
              pol.cruiseKmh = 84;
              pol.speedKmh = 62;
              pol.routeWaypoints = buildEmergencyRoadRoute('police', pol.x, pol.y, accX, accY);
              pol.waypointIdx = 1;
              pol.safetyAction = 'POLICE EN ROUTE TO ACCIDENT';
              pol.trail = [{ x: pol.x, y: pol.y }];
            }
            if (amb) {
              amb.cruiseKmh = 84;
              amb.speedKmh = 62;
              amb.routeWaypoints = buildEmergencyRoadRoute('ambulance', amb.x, amb.y, accX, accY);
              amb.waypointIdx = 1;
              amb.safetyAction = 'AMBULANCE EN ROUTE TO ACCIDENT';
              amb.trail = [{ x: amb.x, y: amb.y }];
            }

            nextLifecycle.stage = 5;
            nextLifecycle.label = `ACCIDENT ALERT on ${roadName} — Police & Ambulance Dispatched Immediately`;
            nextLifecycle.violatorPlate = carA.plate;
            nextLifecycle.affectedPlate = carB.plate;
            nextLifecycle.policeStatus = 'DISPATCHED · EN ROUTE TO ROAD';
            nextLifecycle.rescueStatus = 'SOS DISPATCHED · EN ROUTE TO ROAD';
            nextLifecycle.blockageRemainingSec = 300;
            nextLifecycle.greenWaveActive = true;
            nextLifecycle.roadCleared = false;

            emitWave(accX, accY, '#DC2626', 'ACCIDENT DETECTED', 130);
            emitWave(40, 28, '#2563EB', 'POLICE DISPATCHED', 80);
            emitWave(198, 138, '#059669', 'AMBULANCE DISPATCHED', 80);

            const acc: SimAccident = {
              id: accId,
              elapsedSec: nextTime,
              involvedIds: [carA.id, carB.id],
              involvedPlates: [carA.plate, carB.plate],
              roadName,
              x: accX,
              y: accY,
              severity: 'Critical',
              policeDispatched: true,
              rescueDispatched: true,
              blockageRemainingSec: 300,
              cleared: false,
            };
            setAccidents((prev) => [acc, ...prev]);

            pushNotification(
              `ACCIDENT ALERT — ${roadName}`,
              `${carA.id} × ${carB.id} collided. POL-601 & AMB-701 dispatched immediately.`,
              'critical'
            );

            pushLog({
              elapsedSec: nextTime,
              category: 'ALERT',
              severity: 'critical',
              title: `ACCIDENT ALERT — ${carA.id} × ${carB.id} on ${roadName}`,
              detail: `OBB-SAT collision detected between ${carA.id} (${carA.plate}) and ${carB.id} (${carB.plate}) at (${accX}m, ${accY}m). Emergency alert broadcast to all nearby V2V vehicles.`,
              senderId: carA.id,
              receiverId: carB.id,
            });
            pushLog({
              elapsedSec: nextTime,
              category: 'POLICE',
              severity: 'critical',
              title: `NW Police Dispatched POL-601 → ${roadName}`,
              detail: `Immediate dispatch onto ${roadName} to secure accident scene (${carA.plate} & ${carB.plate}).`,
              senderId: 'POL-601',
            });
            pushLog({
              elapsedSec: nextTime,
              category: 'RESCUE',
              severity: 'critical',
              title: `Rescue 1122 Dispatched AMB-701 → ${roadName}`,
              detail: `Authenticated HMAC ambulance rushing onto ${roadName} with Green Wave priority.`,
              senderId: 'AMB-701',
            });

            // Live Simulator → XGBoost + XAI + Police + Routing Backend Sync
            vanetApi
              .postSimulationAccident({
                accident_id: accId,
                involved_vehicles: [carA.id, carB.id],
                involved_plates: [carA.plate, carB.plate],
                gps_lat: 0.0,
                gps_lng: 0.0,
                road_name: roadName,
                area_name: roadName,
                severity: 'Critical',
                notified_vehicles_count: Math.max(0, list.length - 2),
              })
              .catch(() => {});

            vanetApi
              .postPoliceReport({
                offender_id: carA.id,
                offender_plate: carA.plate,
                misbehavior_type: 'Red-Light Collision Violation',
                gps_lat: 0.0,
                gps_lng: 0.0,
                road_name: roadName,
                area_name: roadName,
                evidence: `OBB-SAT collision with ${carB.id} (${carB.plate}) at (${accX}m, ${accY}m).`,
                dispatch_status: 'DISPATCHED',
              })
              .catch(() => {});

            vanetApi
              .analyzePrediction({
                vehicle_id: carA.id,
                license_plate: carA.plate,
                features: {
                  pos_x1: 610.0, pos_y1: 520.0, spd_x1: 10.0, spd_y1: 0.0,
                  pos_x2: 620.5, pos_y2: 520.0, spd_x2: 58.0, spd_y2: 14.0,
                  speed_mag1: 10.0, speed_mag2: 59.67, delta_t: 1.0,
                  delta_pos_x: 10.5, delta_pos_y: 0.0, delta_pos_magnitude: 10.5,
                  delta_spd_x: 48.0, delta_spd_y: 14.0, delta_spd_magnitude: 50.0,
                  acceleration_magnitude: 50.0, heading_angle1: 0.0, heading_angle2: 0.24,
                  pos_residual: 0.5,
                },
              })
              .catch(() => {});
          }
        }

        if (stateRef.current.crashTriggeredAt !== null && stateRef.current.activeCrash) {
          const sinceCrash = nextTime - stateRef.current.crashTriggeredAt;
          const activeCrash = stateRef.current.activeCrash;
          if (nextLifecycle.stage < 10) {
            nextLifecycle.blockageRemainingSec = Math.max(0, Math.round(300 - sinceCrash * 10));
          }

          if (nextLifecycle.stage === 5 && sinceCrash >= 1.2) {
            nextLifecycle.stage = 6;
            nextLifecycle.greenWaveActive = true;
            nextLifecycle.label = `Emergency Green Wave Active — POL-601 & AMB-701 Rushing to ${activeCrash.roadName}`;
            pushLog({
              elapsedSec: nextTime,
              category: 'ACTION',
              severity: 'info',
              title: 'Emergency Green Wave Active',
              detail: 'Cross-corridor signals locked RED; POL-601 & AMB-701 hold uninterrupted GREEN priority.',
            });
          } else if (nextLifecycle.stage === 6 && sinceCrash >= 2.6) {
            nextLifecycle.stage = 7;
            nextLifecycle.label = '5-Minute Blockage Alert & Bypass Rerouting Active';
            emitWave(activeCrash.x, activeCrash.y, '#E45D3F', 'ROAD BLOCKED · REROUTE', 105);
            pushLog({
              elapsedSec: nextTime,
              category: 'V2V',
              severity: 'warning',
              title: `Road Blockage Broadcast — ${activeCrash.roadName}`,
              detail: 'Approaching vehicles alerted & diverted onto outer emerald bypass routes.',
            });
          } else if (nextLifecycle.stage === 7 && sinceCrash >= 4.5) {
            nextLifecycle.stage = 8;
            nextLifecycle.label = 'POL-601 & AMB-701 Securing Accident Road — Traffic Held';
            pushLog({
              elapsedSec: nextTime,
              category: 'V2V',
              severity: 'warning',
              title: 'Approaching Traffic Held Safely',
              detail: `Vehicles approaching ${activeCrash.roadName} stopped safely behind emergency perimeter.`,
            });
          } else if (nextLifecycle.stage === 8 && sinceCrash >= 10.5) {
            nextLifecycle.stage = 9;
            nextLifecycle.label = 'Dual-Bay Escort — Returning to Police Bay 2 & Hospital Bay 2';
            nextLifecycle.policeStatus = 'ESCORTING · BAY 2';
            nextLifecycle.rescueStatus = 'PATIENT CARE · BAY 2';
            const [idA, idB] = activeCrash.involvedIds;
            const cA = list.find((v) => v.id === idA);
            const cB = list.find((v) => v.id === idB);
            if (cA) {
              cA.isCrashed = false;
              cA.x = 58;
              cA.y = 38;
              cA.speedKmh = 0;
              cA.routeWaypoints = [{ x: 58, y: 38 }];
              cA.waypointIdx = 0;
              cA.safetyAction = 'CUSTODY · BAY 2';
            }
            if (cB) {
              cB.isCrashed = false;
              cB.x = 178;
              cB.y = 132;
              cB.speedKmh = 0;
              cB.routeWaypoints = [{ x: 178, y: 132 }];
              cB.waypointIdx = 0;
              cB.safetyAction = 'RESCUE 1122 · BAY 2';
            }
            if (pol) {
              pol.cruiseKmh = 72;
              pol.routeWaypoints = buildEmergencyReturnRoute('police', pol.x, pol.y);
              pol.waypointIdx = 1;
            }
            if (amb) {
              amb.cruiseKmh = 72;
              amb.routeWaypoints = buildEmergencyReturnRoute('ambulance', amb.x, amb.y);
              amb.waypointIdx = 1;
            }
            pushLog({
              elapsedSec: nextTime,
              category: 'POLICE',
              severity: 'success',
              title: 'Dual-Bay Escort Completed',
              detail: `${idA} escorted to Police Bay 2 (FIR Filed); ${idB} admitted to Hospital Bay 2.`,
            });
          } else if (nextLifecycle.stage === 9 && sinceCrash >= 16.0) {
            nextLifecycle.stage = 10;
            nextLifecycle.label = 'Road Cleared & Normal Traffic Signals Restored';
            nextLifecycle.policeStatus = 'CASE LOGGED';
            nextLifecycle.rescueStatus = 'PATIENT ADMITTED';
            nextLifecycle.blockageRemainingSec = 0;
            nextLifecycle.greenWaveActive = false;
            nextLifecycle.roadCleared = true;
            emitWave(activeCrash.x, activeCrash.y, '#10B981', 'ROAD CLEARED', 95);
            vanetApi.clearRoutingAccident(activeCrash.id).catch(() => {});
            stateRef.current.activeCrash = null;
            stateRef.current.crashTriggeredAt = null;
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

      // Sample live trust score trend every 1.5s for Driver Cockpit trend chart
      if (nextTime - stateRef.current.lastTrustSampleAt >= 1.5) {
        stateRef.current.lastTrustSampleAt = nextTime;
        setTrustHistory((prev) => {
          const next = { ...prev };
          for (const v of list) {
            const series = next[v.id] ?? [];
            const jitter = v.isAttacking ? -0.8 : v.isCrashed ? -0.4 : v.trustScore < 98 ? 0.15 : 0;
            v.trustScore = Math.max(10, Math.min(99, Number((v.trustScore + jitter).toFixed(1))));
            next[v.id] = [...series.slice(-24), { t: Number(nextTime.toFixed(1)), score: v.trustScore }];
          }
          return next;
        });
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
  }, [emitWave, pushLog, pushNotification]);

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
        soundEnabled,
        wsConnected,
        notifications,
        unreadCount,
        trustHistory,
        trafficDensity,
        setMode,
        toggleRunning,
        cycleV2VRadius,
        cyclePlaybackSpeed,
        toggleNightMode,
        toggleFollowSelected,
        toggleAllRings,
        toggleSensors,
        toggleSound,
        markAllNotificationsRead,
        setTrafficDensity,
        setSelectedVehicleId,
        resetSimulation,
        triggerFakeRoamer,
        triggerFakeSiren,
        triggerUnverifiedRumor,
        triggerSybilAttack,
        triggerGpsJamming,
        triggerManualAccident,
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
