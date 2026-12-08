import React, { useEffect, useRef, useState } from 'react';
import {
  Crosshair,
  Eye,
  Gauge,
  Maximize2,
  Radio,
  Volume2,
  VolumeX,
  ZoomIn,
  ZoomOut,
} from 'lucide-react';
import {
  HUB_X,
  HUB_Y,
  useSimulation,
  WORLD_H,
  WORLD_W,
} from '../context/SimulationContext';
import type { SimVehicle } from '../types/vanet';

const TREES: Array<{ x: number; y: number; r: number }> = [
  { x: 10, y: 54, r: 4.2 }, { x: 24, y: 58, r: 3.6 }, { x: 56, y: 56, r: 4.0 },
  { x: 92, y: 56, r: 3.5 }, { x: 92, y: 14, r: 4.0 }, { x: 148, y: 14, r: 3.8 },
  { x: 186, y: 56, r: 4.2 }, { x: 214, y: 56, r: 3.6 }, { x: 228, y: 16, r: 4.0 },
  { x: 12, y: 112, r: 3.8 }, { x: 56, y: 112, r: 4.0 }, { x: 92, y: 114, r: 3.5 },
  { x: 92, y: 158, r: 4.0 }, { x: 148, y: 158, r: 3.8 }, { x: 188, y: 112, r: 3.6 },
  { x: 226, y: 112, r: 4.2 },
];

const BUILDINGS: Array<{ x: number; y: number; w: number; h: number; accent: string }> = [
  // NE urban blocks (placed neatly outside the new East Bypass x=198 & North Arterial y=26)
  { x: 208, y: 10, w: 22, h: 16, accent: '#64748B' },
  { x: 208, y: 32, w: 22, h: 20, accent: '#475569' },
  // SW urban blocks (placed neatly west of West Ring x=40)
  { x: 10, y: 114, w: 22, h: 18, accent: '#475569' },
  { x: 10, y: 138, w: 22, h: 20, accent: '#334155' },
  // Inner quadrant RSU & commercial kiosks
  { x: 84, y: 40, w: 14, h: 11, accent: '#F97316' },
  { x: 142, y: 40, w: 14, h: 11, accent: '#0EA5E9' },
  { x: 84, y: 118, w: 14, h: 11, accent: '#64748B' },
  { x: 142, y: 118, w: 14, h: 11, accent: '#64748B' },
];

export const IntersectionCanvas: React.FC<{ onVehicleClick?: (vehicleId: string) => void }> = ({
  onVehicleClick,
}) => {
  const {
    elapsedSec,
    nsSignalGreen,
    v2vRadiusMeters,
    playbackSpeed,
    followSelected,
    showAllRings,
    showSensors,
    vehicles,
    activeLinks,
    waves,
    accidents,
    selectedVehicleId,
    selectedVehicle,
    lifecycle,
    soundEnabled,
    setSelectedVehicleId,
    cyclePlaybackSpeed,
    toggleFollowSelected,
    toggleAllRings,
    toggleSensors,
    toggleSound,
  } = useSimulation();
  const isNightMode = false;

  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const [zoom, setZoom] = useState(1.0);
  const [pan, setPan] = useState({ x: 0, y: 0 });
  const dragRef = useRef<{ active: boolean; sx: number; sy: number; px: number; py: number; moved: boolean }>({
    active: false,
    sx: 0,
    sy: 0,
    px: 0,
    py: 0,
    moved: false,
  });
  const camFocusRef = useRef({ x: HUB_X, y: HUB_Y });

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    const dpr = window.devicePixelRatio || 1;
    const rect = canvas.getBoundingClientRect();
    const cw = Math.max(360, rect.width);
    const ch = Math.max(320, rect.height);
    if (canvas.width !== Math.round(cw * dpr) || canvas.height !== Math.round(ch * dpr)) {
      canvas.width = Math.round(cw * dpr);
      canvas.height = Math.round(ch * dpr);
    }

    // Smooth follow-cam interpolation
    const targetX = followSelected && selectedVehicle ? selectedVehicle.x : HUB_X;
    const targetY = followSelected && selectedVehicle ? selectedVehicle.y : HUB_Y;
    camFocusRef.current.x += (targetX - camFocusRef.current.x) * 0.14;
    camFocusRef.current.y += (targetY - camFocusRef.current.y) * 0.14;

    const baseScale = Math.min(cw / WORLD_W, ch / WORLD_H);
    const effZoom = followSelected ? Math.max(zoom, 1.45) : zoom;
    const scale = baseScale * effZoom;
    const ox = cw / 2 - camFocusRef.current.x * scale + (followSelected ? 0 : pan.x);
    const oy = ch / 2 - camFocusRef.current.y * scale + (followSelected ? 0 : pan.y);

    const wx = (x: number) => ox + x * scale;
    const wy = (y: number) => oy + y * scale;
    const pulse = 0.5 + 0.5 * Math.sin(elapsedSec * 7.5);
    const strobe = Math.floor(elapsedSec * 8) % 2 === 0;

    ctx.save();
    ctx.scale(dpr, dpr);

    // 1) Grass / Urban Ground Backdrop
    ctx.fillStyle = isNightMode ? '#0B1324' : '#DCEFD8';
    ctx.fillRect(0, 0, cw, ch);

    // Subtle urban lawn grid texture
    ctx.strokeStyle = isNightMode ? 'rgba(148,163,184,0.05)' : 'rgba(22,101,52,0.06)';
    ctx.lineWidth = 1;
    for (let gx = 0; gx <= WORLD_W; gx += 15) {
      ctx.beginPath();
      ctx.moveTo(wx(gx), wy(0));
      ctx.lineTo(wx(gx), wy(WORLD_H));
      ctx.stroke();
    }
    for (let gy = 0; gy <= WORLD_H; gy += 15) {
      ctx.beginPath();
      ctx.moveTo(wx(0), wy(gy));
      ctx.lineTo(wx(WORLD_W), wy(gy));
      ctx.stroke();
    }

    // 2) Expanded Outer Arterial Ring Roads (Matching Road Graph A..F: ROAD_AB, ROAD_AD, ROAD_EF)
    const drawOuterRoad = (pts: Array<[number, number]>) => {
      ctx.save();
      ctx.lineCap = 'round';
      ctx.lineJoin = 'round';
      // Sidewalk shoulder
      ctx.strokeStyle = isNightMode ? '#1E293B' : '#E2E8F0';
      ctx.lineWidth = 10.6 * scale;
      ctx.beginPath();
      pts.forEach(([x, y], i) => (i === 0 ? ctx.moveTo(wx(x), wy(y)) : ctx.lineTo(wx(x), wy(y))));
      ctx.stroke();
      // Asphalt road
      ctx.strokeStyle = isNightMode ? '#182234' : '#3B4759';
      ctx.lineWidth = 8.0 * scale;
      ctx.stroke();
      // Subtle center dash
      ctx.strokeStyle = isNightMode ? 'rgba(203,213,225,0.28)' : 'rgba(255,255,255,0.45)';
      ctx.lineWidth = Math.max(1, 0.75 * scale);
      ctx.setLineDash([5, 5]);
      ctx.stroke();
      ctx.restore();
    };

    // North Arterial Blvd (ROAD_AB -> B -> E) & East Bypass Link (ROAD_EF -> F)
    drawOuterRoad([
      [40, 46],
      [40, 26],
      [198, 26],
      [198, 118],
    ]);
    // West Ring Connector & South Ring Road (A -> ROAD_AD -> D -> F)
    drawOuterRoad([
      [40, 46],
      [40, 144],
      [170, 144],
    ]);

    // 2b) Animated Glowing Emerald Bypass Corridors (Inner North B & South D Detours)
    const drawBypass = (pts: Array<[number, number]>) => {
      ctx.save();
      ctx.strokeStyle = isNightMode ? '#1F2A3C' : '#475569';
      ctx.lineWidth = 7.4 * scale;
      ctx.lineCap = 'round';
      ctx.lineJoin = 'round';
      ctx.beginPath();
      pts.forEach(([x, y], i) => (i === 0 ? ctx.moveTo(wx(x), wy(y)) : ctx.lineTo(wx(x), wy(y))));
      ctx.stroke();

      ctx.strokeStyle = isNightMode ? 'rgba(16, 185, 129, 0.30)' : 'rgba(16, 185, 129, 0.24)';
      ctx.lineWidth = 9.4 * scale;
      ctx.stroke();

      ctx.strokeStyle = '#10B981';
      ctx.lineWidth = Math.max(1.5, 1.3 * scale);
      ctx.setLineDash([7, 6]);
      ctx.lineDashOffset = -(elapsedSec * 28);
      ctx.stroke();
      ctx.restore();
    };

    drawBypass([
      [74, 91.5],
      [74, 26],
      [166, 26],
      [166, 91.5],
    ]);
    drawBypass([
      [166, 78.5],
      [166, 144],
      [74, 144],
      [74, 78.5],
    ]);

    // 3) Sidewalks & Curbs flanking the Main 4-Way Roads
    ctx.fillStyle = isNightMode ? '#1E293B' : '#E2E8F0';
    ctx.fillRect(wx(0), wy(67.5), WORLD_W * scale, 35 * scale);
    ctx.fillRect(wx(102.5), wy(0), 35 * scale, WORLD_H * scale);

    // 4) Main 4-Way Asphalt Avenues
    ctx.fillStyle = isNightMode ? '#141D2E' : '#2C3545';
    ctx.fillRect(wx(0), wy(70.5), WORLD_W * scale, 29 * scale);
    ctx.fillRect(wx(105.5), wy(0), 29 * scale, WORLD_H * scale);

    // Intersection central asphalt pad highlight
    ctx.fillStyle = isNightMode ? '#1A263A' : '#333F52';
    ctx.fillRect(wx(105.5), wy(70.5), 29 * scale, 29 * scale);

    // Double yellow median lines
    ctx.strokeStyle = isNightMode ? '#CA8A04' : '#F59E0B';
    ctx.lineWidth = Math.max(1.2, 0.7 * scale);
    const drawDoubleMedian = (x1: number, y1: number, x2: number, y2: number, horiz: boolean) => {
      const off = 0.7 * scale;
      ctx.beginPath();
      if (horiz) {
        ctx.moveTo(wx(x1), wy(y1) - off);
        ctx.lineTo(wx(x2), wy(y2) - off);
        ctx.moveTo(wx(x1), wy(y1) + off);
        ctx.lineTo(wx(x2), wy(y2) + off);
      } else {
        ctx.moveTo(wx(x1) - off, wy(y1));
        ctx.lineTo(wx(x2) - off, wy(y2));
        ctx.moveTo(wx(x1) + off, wy(y1));
        ctx.lineTo(wx(x2) + off, wy(y2));
      }
      ctx.stroke();
    };
    drawDoubleMedian(0, HUB_Y, 101, HUB_Y, true);
    drawDoubleMedian(139, HUB_Y, WORLD_W, HUB_Y, true);
    drawDoubleMedian(HUB_X, 0, HUB_X, 66, false);
    drawDoubleMedian(HUB_X, 104, HUB_X, WORLD_H, false);

    // Zebra Crosswalks on all 4 approaches
    ctx.fillStyle = isNightMode ? 'rgba(226,232,240,0.45)' : 'rgba(255,255,255,0.85)';
    for (let s = 0; s < 7; s++) {
      const stripeX = 107.2 + s * 3.8;
      ctx.fillRect(wx(stripeX), wy(66.5), 2.1 * scale, 3.4 * scale);
      ctx.fillRect(wx(stripeX), wy(100.1), 2.1 * scale, 3.4 * scale);
      const stripeY = 72.2 + s * 3.8;
      ctx.fillRect(wx(101.5), wy(stripeY), 3.4 * scale, 2.1 * scale);
      ctx.fillRect(wx(135.1), wy(stripeY), 3.4 * scale, 2.1 * scale);
    }

    // White Stop Bars
    ctx.fillStyle = '#FFFFFF';
    ctx.fillRect(wx(106.5), wy(65.2), 12.5 * scale, 1.0 * scale);
    ctx.fillRect(wx(121.0), wy(103.8), 12.5 * scale, 1.0 * scale);
    ctx.fillRect(wx(100.2), wy(86.0), 1.0 * scale, 12.5 * scale);
    ctx.fillRect(wx(138.8), wy(71.5), 1.0 * scale, 12.5 * scale);

    // Painted Lane Direction Arrows
    ctx.save();
    ctx.fillStyle = isNightMode ? 'rgba(226,232,240,0.32)' : 'rgba(255,255,255,0.42)';
    ctx.font = `700 ${Math.max(10, 4.8 * scale)}px Inter, sans-serif`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('↓', wx(113.5), wy(50));
    ctx.fillText('↑', wx(126.5), wy(120));
    ctx.fillText('←', wx(158), wy(78.5));
    ctx.fillText('→', wx(82), wy(91.5));
    ctx.restore();

    // 5) Urban Buildings & Trees
    for (const b of BUILDINGS) {
      // Drop shadow
      ctx.fillStyle = isNightMode ? 'rgba(0,0,0,0.45)' : 'rgba(15,23,42,0.14)';
      ctx.beginPath();
      ctx.roundRect(wx(b.x + 1.4), wy(b.y + 1.6), b.w * scale, b.h * scale, 4);
      ctx.fill();

      // Main roof
      ctx.fillStyle = isNightMode ? '#1E293B' : '#F8FAFC';
      ctx.strokeStyle = isNightMode ? '#334155' : '#CBD5E1';
      ctx.lineWidth = 1.2;
      ctx.beginPath();
      ctx.roundRect(wx(b.x), wy(b.y), b.w * scale, b.h * scale, 4);
      ctx.fill();
      ctx.stroke();

      // Rooftop detail / accent bar
      ctx.fillStyle = b.accent;
      ctx.fillRect(wx(b.x + 1.8), wy(b.y + 1.8), (b.w - 3.6) * scale, 2.2 * scale);

      // Lit warm windows in Night mode
      if (isNightMode) {
        ctx.fillStyle = 'rgba(251, 191, 36, 0.55)';
        for (let ix = b.x + 3; ix < b.x + b.w - 3; ix += 5) {
          ctx.fillRect(wx(ix), wy(b.y + 6.5), 2.2 * scale, 2.2 * scale);
        }
      }
    }

    for (const t of TREES) {
      ctx.fillStyle = isNightMode ? 'rgba(0,0,0,0.35)' : 'rgba(15,23,42,0.14)';
      ctx.beginPath();
      ctx.arc(wx(t.x + 0.9), wy(t.y + 1.1), t.r * scale, 0, Math.PI * 2);
      ctx.fill();

      ctx.fillStyle = isNightMode ? '#14532D' : '#22C55E';
      ctx.beginPath();
      ctx.arc(wx(t.x), wy(t.y), t.r * scale, 0, Math.PI * 2);
      ctx.fill();

      ctx.fillStyle = isNightMode ? '#166534' : '#4ADE80';
      ctx.beginPath();
      ctx.arc(wx(t.x - 0.8), wy(t.y - 0.8), t.r * 0.55 * scale, 0, Math.PI * 2);
      ctx.fill();
    }

    // 6) NW Police Station & SE Rescue 1122 Hospital Compounds with Live Roof LED Banners
    const drawCompound = (
      x: number,
      y: number,
      w: number,
      h: number,
      primary: string,
      bgDay: string,
      bgNight: string,
      title: string,
      ledText: string,
      isActiveAlert: boolean,
      badgeSymbol: string
    ) => {
      // Compound shadow
      ctx.fillStyle = 'rgba(15, 23, 42, 0.20)';
      ctx.beginPath();
      ctx.roundRect(wx(x + 1.5), wy(y + 1.8), w * scale, h * scale, 7);
      ctx.fill();

      // Compound courtyard
      ctx.fillStyle = isNightMode ? bgNight : bgDay;
      ctx.strokeStyle = isActiveAlert && strobe ? '#EF4444' : primary;
      ctx.lineWidth = isActiveAlert ? 2.4 : 1.6;
      ctx.beginPath();
      ctx.roundRect(wx(x), wy(y), w * scale, h * scale, 7);
      ctx.fill();
      ctx.stroke();

      // Bay 1 & Bay 2 parking stalls
      ctx.strokeStyle = isNightMode ? 'rgba(255,255,255,0.22)' : 'rgba(15,23,42,0.16)';
      ctx.lineWidth = 1;
      ctx.setLineDash([3, 3]);
      ctx.strokeRect(wx(x + 4), wy(y + h - 14), 18 * scale, 11 * scale);
      ctx.strokeRect(wx(x + 26), wy(y + h - 14), 18 * scale, 11 * scale);
      ctx.setLineDash([]);

      ctx.fillStyle = isNightMode ? '#94A3B8' : '#64748B';
      ctx.font = `700 ${Math.max(7, 2.2 * scale)}px Inter, sans-serif`;
      ctx.textAlign = 'center';
      ctx.fillText('BAY 1', wx(x + 13), wy(y + h - 4.5));
      ctx.fillText('BAY 2', wx(x + 35), wy(y + h - 4.5));

      // Header title
      ctx.fillStyle = isNightMode ? '#F8FAFC' : primary;
      ctx.font = `800 ${Math.max(9, 3.2 * scale)}px Outfit, Inter, sans-serif`;
      ctx.fillText(`${badgeSymbol} ${title}`, wx(x + w / 2), wy(y + 6.5));

      // Glowing Roof LED Display Strip
      const ledBg = isActiveAlert ? (strobe ? '#DC2626' : primary) : '#0F172A';
      ctx.fillStyle = ledBg;
      ctx.beginPath();
      ctx.roundRect(wx(x + 3.5), wy(y + 10.5), (w - 7) * scale, 7.2 * scale, 4);
      ctx.fill();

      ctx.fillStyle = isActiveAlert ? '#FFFFFF' : '#38BDF8';
      ctx.font = `800 ${Math.max(7.5, 2.35 * scale)}px monospace`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(ledText, wx(x + w / 2), wy(y + 14.1));
      ctx.textBaseline = 'alphabetic';
    };

    const activeAccidents = accidents.filter((a) => !a.cleared);
    const hasActiveAccident = activeAccidents.length > 0;
    const policeAlert = Boolean(hasActiveAccident || (lifecycle && lifecycle.stage >= 3 && lifecycle.stage < 10));
    const rescueAlert = Boolean(hasActiveAccident || (lifecycle && lifecycle.stage >= 3 && lifecycle.stage < 10));

    drawCompound(
      12,
      10,
      56,
      36,
      '#1D4ED8',
      '#EFF6FF',
      '#172554',
      'POLICE HQ (A)',
      lifecycle?.policeStatus || 'POL-601 STANDBY',
      policeAlert,
      '★'
    );
    drawCompound(
      170,
      118,
      58,
      38,
      '#059669',
      '#ECFDF5',
      '#064E3B',
      'GENERAL HOSPITAL (F)',
      lifecycle?.rescueStatus || 'AMB-701 READY',
      rescueAlert,
      '+'
    );

    // Matching Road Graph Junction Badges drawn cleanly ABOVE roads (never clipped by asphalt or toolbar!)
    const drawNodeBadge = (x: number, y: number, label: string, emerald = false) => {
      ctx.save();
      const bx = wx(x);
      const by = wy(y);
      ctx.font = `700 ${Math.max(8, 2.25 * scale)}px Outfit, Inter, sans-serif`;
      const tw = ctx.measureText(label).width + 12;
      ctx.fillStyle = emerald
        ? isNightMode
          ? 'rgba(6, 78, 59, 0.94)'
          : 'rgba(236, 253, 245, 0.96)'
        : isNightMode
        ? 'rgba(15, 23, 42, 0.92)'
        : 'rgba(255, 255, 255, 0.95)';
      ctx.strokeStyle = emerald ? '#10B981' : '#F97316';
      ctx.lineWidth = 1.1;
      ctx.beginPath();
      ctx.roundRect(bx - tw / 2, by - 7.5, tw, 15, 7.5);
      ctx.fill();
      ctx.stroke();
      ctx.fillStyle = emerald
        ? isNightMode
          ? '#6EE7B7'
          : '#047857'
        : isNightMode
        ? '#FED7AA'
        : '#C2410C';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(label, bx, by);
      ctx.restore();
    };
    drawNodeBadge(84, 14, 'B · NORTH JUNCTION', true);
    drawNodeBadge(152, 60, 'C · CENTRAL HUB');
    drawNodeBadge(84, 156, 'D · SOUTH JUNCTION', true);
    drawNodeBadge(184, 60, 'E · EAST INTERCHANGE');

    // 7) Signal Gantries with Radial Optical Bloom
    const drawSignal = (x: number, y: number, isGreen: boolean) => {
      const sx = wx(x);
      const sy = wy(y);
      const col = isGreen ? '#10B981' : '#EF4444';
      const glow = ctx.createRadialGradient(sx, sy, 1, sx, sy, 16);
      glow.addColorStop(0, isGreen ? 'rgba(16,185,129,0.65)' : 'rgba(239,68,68,0.65)');
      glow.addColorStop(1, 'rgba(0,0,0,0)');
      ctx.fillStyle = glow;
      ctx.beginPath();
      ctx.arc(sx, sy, 16, 0, Math.PI * 2);
      ctx.fill();

      ctx.fillStyle = '#0F172A';
      ctx.strokeStyle = '#64748B';
      ctx.lineWidth = 1;
      ctx.beginPath();
      ctx.roundRect(sx - 6.5, sy - 6.5, 13, 13, 3.5);
      ctx.fill();
      ctx.stroke();

      ctx.fillStyle = col;
      ctx.beginPath();
      ctx.arc(sx, sy, 3.8, 0, Math.PI * 2);
      ctx.fill();
    };
    drawSignal(102, 66.5, nsSignalGreen);
    drawSignal(138, 103.5, nsSignalGreen);
    drawSignal(138, 66.5, !nsSignalGreen);
    drawSignal(102, 103.5, !nsSignalGreen);

    // 8) Expanding Animated V2V / V2I Broadcast Waves + Labels
    for (const w of waves) {
      const alpha = Math.max(0, 1 - w.radius / w.maxRadius);
      ctx.save();
      ctx.strokeStyle = w.color;
      ctx.globalAlpha = alpha * 0.78;
      ctx.lineWidth = 2.4;
      ctx.beginPath();
      ctx.arc(wx(w.x), wy(w.y), w.radius * scale, 0, Math.PI * 2);
      ctx.stroke();

      ctx.fillStyle = w.color;
      ctx.globalAlpha = alpha * 0.12;
      ctx.fill();

      if (w.label && alpha > 0.25) {
        ctx.globalAlpha = Math.min(1, alpha * 1.25);
        ctx.font = `800 ${Math.max(8, 2.35 * scale)}px Inter, sans-serif`;
        const tw = ctx.measureText(w.label).width + 10;
        const lx = wx(w.x);
        const ly = wy(w.y) - w.radius * scale - 8;
        ctx.fillStyle = w.color;
        ctx.beginPath();
        ctx.roundRect(lx - tw / 2, ly - 7, tw, 14, 7);
        ctx.fill();
        ctx.fillStyle = '#FFFFFF';
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText(w.label, lx, ly);
      }
      ctx.restore();
    }

    // 8b) Active Emergency Dispatch Corridors + Live ETA Badges (Police & Ambulance routes onto accident road)
    for (const ev of vehicles) {
      if (
        (ev.role === 'police' || ev.role === 'ambulance') &&
        ev.routeWaypoints.length > 1 &&
        ev.speedKmh > 1
      ) {
        ctx.save();
        ctx.strokeStyle = ev.role === 'police' ? 'rgba(37, 99, 235, 0.85)' : 'rgba(5, 150, 105, 0.85)';
        ctx.lineWidth = Math.max(2.2, 1.5 * scale);
        ctx.setLineDash([8, 6]);
        ctx.lineDashOffset = -(elapsedSec * 36);
        let remDist = 0;
        let prevX = ev.x;
        let prevY = ev.y;
        ctx.beginPath();
        ctx.moveTo(wx(ev.x), wy(ev.y));
        for (let idx = ev.waypointIdx; idx < ev.routeWaypoints.length; idx++) {
          const pt = ev.routeWaypoints[idx];
          remDist += Math.hypot(pt.x - prevX, pt.y - prevY);
          prevX = pt.x;
          prevY = pt.y;
          ctx.lineTo(wx(pt.x), wy(pt.y));
        }
        ctx.stroke();

        // Live ETA pill right below the rushing Police / Ambulance vehicle
        const etaSec = remDist / Math.max(6, ev.speedKmh / 3.6);
        const etaTxt = `${ev.role === 'police' ? 'POL' : 'AMB'} ETA ${etaSec.toFixed(1)}s`;
        ctx.setLineDash([]);
        ctx.font = `800 ${Math.max(8, 2.25 * scale)}px monospace`;
        const ew = ctx.measureText(etaTxt).width + 10;
        const ex = wx(ev.x);
        const ey = wy(ev.y) + Math.max(12, 4.8 * scale);
        ctx.fillStyle = ev.role === 'police' ? '#1D4ED8' : '#059669';
        ctx.beginPath();
        ctx.roundRect(ex - ew / 2, ey - 6.5, ew, 13, 6);
        ctx.fill();
        ctx.fillStyle = '#FFFFFF';
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText(etaTxt, ex, ey);
        ctx.restore();
      }
    }

    // 9) V2V Radio Horizon Rings
    const ringVehicles = showAllRings ? vehicles : selectedVehicle ? [selectedVehicle] : [];
    for (const rv of ringVehicles) {
      ctx.save();
      const isSel = rv.id === selectedVehicleId;
      ctx.strokeStyle = isSel ? 'rgba(249, 115, 22, 0.65)' : 'rgba(56, 189, 248, 0.25)';
      ctx.fillStyle = isSel ? 'rgba(249, 115, 22, 0.06)' : 'rgba(56, 189, 248, 0.02)';
      ctx.lineWidth = isSel ? 1.6 : 1;
      ctx.setLineDash([6, 4]);
      ctx.beginPath();
      ctx.arc(wx(rv.x), wy(rv.y), v2vRadiusMeters * scale, 0, Math.PI * 2);
      ctx.fill();
      ctx.stroke();
      ctx.restore();
    }

    // 10) Active Closest-First V2V Connection Beams (emphasize selected car's connections with live distance tags)
    for (const link of activeLinks) {
      const involvesSelected =
        link.fromId === selectedVehicleId || link.toId === selectedVehicleId;
      ctx.save();
      const isHigh = link.riskLevel === 'HIGH';
      const isMed = link.riskLevel === 'MEDIUM';
      ctx.strokeStyle = isHigh
        ? `rgba(239, 68, 68, ${0.7 + pulse * 0.3})`
        : isMed
        ? 'rgba(245, 158, 11, 0.88)'
        : involvesSelected
        ? 'rgba(249, 115, 22, 0.90)'
        : isNightMode
        ? 'rgba(56, 189, 248, 0.38)'
        : 'rgba(37, 99, 235, 0.32)';
      ctx.lineWidth = isHigh
        ? 2.8
        : involvesSelected
        ? 2.2
        : isMed
        ? 1.8
        : 1.0;
      if (!isHigh && !involvesSelected) ctx.setLineDash([5, 4]);
      ctx.beginPath();
      ctx.moveTo(wx(link.fromX), wy(link.fromY));
      ctx.lineTo(wx(link.toX), wy(link.toY));
      ctx.stroke();

      // Draw crisp distance pill on selected vehicle's direct V2V links
      if (involvesSelected) {
        const mx = (wx(link.fromX) + wx(link.toX)) / 2;
        const my = (wy(link.fromY) + wy(link.toY)) / 2;
        const txt = `${link.distanceMeters.toFixed(1)}m`;
        ctx.font = `700 ${Math.max(8, 2.3 * scale)}px monospace`;
        const tw = ctx.measureText(txt).width + 8;
        ctx.fillStyle = isHigh
          ? '#DC2626'
          : isMed
          ? '#D97706'
          : '#F97316';
        ctx.beginPath();
        ctx.roundRect(mx - tw / 2, my - 6.5, tw, 13, 6);
        ctx.fill();
        ctx.fillStyle = '#FFFFFF';
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText(txt, mx, my);
      }
      ctx.restore();
    }

    // 11) Motion Trails + Detailed Top-Down Vehicles
    const drawVehicle = (v: SimVehicle) => {
      // Motion trail
      if (v.trail.length > 2 && v.speedKmh > 2) {
        ctx.save();
        for (let i = 1; i < v.trail.length; i++) {
          const tAlpha = (i / v.trail.length) * (isNightMode ? 0.42 : 0.24);
          ctx.strokeStyle = v.isAttacking
            ? `rgba(220,38,38,${tAlpha})`
            : v.isRerouting
            ? `rgba(16,185,129,${tAlpha * 1.4})`
            : `rgba(56,189,248,${tAlpha})`;
          ctx.lineWidth = Math.max(1.5, 1.5 * scale);
          ctx.beginPath();
          ctx.moveTo(wx(v.trail[i - 1].x), wy(v.trail[i - 1].y));
          ctx.lineTo(wx(v.trail[i].x), wy(v.trail[i].y));
          ctx.stroke();
        }
        ctx.restore();
      }

      ctx.save();
      ctx.translate(wx(v.x), wy(v.y));
      ctx.rotate(v.headingRad);

      const len = Math.max(15, 6.8 * scale);
      const wid = Math.max(8, 3.4 * scale);

      // Forward Autonomous Perception Sensor Cone
      if (showSensors && (v.id === selectedVehicleId || v.role === 'autonomous') && v.speedKmh > 1) {
        const coneLen = len * 2.6;
        const grad = ctx.createLinearGradient(len / 2, 0, len / 2 + coneLen, 0);
        grad.addColorStop(
          0,
          v.riskLevel === 'HIGH'
            ? 'rgba(239,68,68,0.34)'
            : v.riskLevel === 'MEDIUM'
            ? 'rgba(245,158,11,0.28)'
            : 'rgba(16,185,129,0.20)'
        );
        grad.addColorStop(1, 'rgba(16,185,129,0)');
        ctx.fillStyle = grad;
        ctx.beginPath();
        ctx.moveTo(len / 2, 0);
        ctx.arc(len / 2, 0, coneLen, -0.34, 0.34);
        ctx.closePath();
        ctx.fill();
      }

      // Headlight beams (especially dramatic in Night Mode!)
      if (v.speedKmh > 0.5 || isNightMode) {
        const beamLen = isNightMode ? len * 2.8 : len * 1.1;
        const hGrad = ctx.createLinearGradient(len / 2, 0, len / 2 + beamLen, 0);
        hGrad.addColorStop(0, isNightMode ? 'rgba(254,249,195,0.48)' : 'rgba(254,249,195,0.16)');
        hGrad.addColorStop(1, 'rgba(254,249,195,0)');
        ctx.fillStyle = hGrad;
        ctx.beginPath();
        ctx.moveTo(len / 2, -wid * 0.32);
        ctx.lineTo(len / 2 + beamLen, -wid * 1.15);
        ctx.lineTo(len / 2 + beamLen, wid * 1.15);
        ctx.lineTo(len / 2, wid * 0.32);
        ctx.closePath();
        ctx.fill();
      }

      // Selection halo
      if (v.id === selectedVehicleId) {
        ctx.strokeStyle = '#F97316';
        ctx.lineWidth = 2.2;
        ctx.beginPath();
        ctx.arc(0, 0, len * 0.78, 0, Math.PI * 2);
        ctx.stroke();
      }

      // Crash impact starburst
      if (v.isCrashed) {
        ctx.fillStyle = `rgba(239, 68, 68, ${0.24 + pulse * 0.28})`;
        ctx.beginPath();
        ctx.arc(0, 0, len * (1.05 + pulse * 0.25), 0, Math.PI * 2);
        ctx.fill();
      }

      // Soft ground drop shadow
      ctx.fillStyle = 'rgba(0,0,0,0.32)';
      ctx.beginPath();
      ctx.roundRect(-len / 2 + 1.8, -wid / 2 + 2.0, len, wid, 3.5);
      ctx.fill();

      // Main chassis body
      const bodyColor = v.isCrashed ? '#DC2626' : v.color;
      ctx.fillStyle = bodyColor;
      ctx.strokeStyle = '#FFFFFF';
      ctx.lineWidth = 1.15;
      ctx.beginPath();
      ctx.roundRect(-len / 2, -wid / 2, len, wid, 3.5);
      ctx.fill();
      ctx.stroke();

      // Cabin roof highlight
      ctx.fillStyle = 'rgba(255,255,255,0.22)';
      ctx.beginPath();
      ctx.roundRect(-len * 0.26, -wid * 0.36, len * 0.44, wid * 0.72, 2);
      ctx.fill();

      // Tinted front windshield & rear glass
      ctx.fillStyle = '#0F172A';
      ctx.beginPath();
      ctx.roundRect(len * 0.14, -wid * 0.35, len * 0.19, wid * 0.70, 1.5);
      ctx.fill();
      ctx.fillStyle = 'rgba(15,23,42,0.75)';
      ctx.beginPath();
      ctx.roundRect(-len * 0.38, -wid * 0.32, len * 0.12, wid * 0.64, 1);
      ctx.fill();

      // Bright red brake lights when braking/stopped
      if (v.isBraking) {
        ctx.fillStyle = '#FF2D2D';
        ctx.shadowColor = '#EF4444';
        ctx.shadowBlur = 8;
        ctx.fillRect(-len / 2 - 1, -wid * 0.40, 2.2, wid * 0.26);
        ctx.fillRect(-len / 2 - 1, wid * 0.14, 2.2, wid * 0.26);
        ctx.shadowBlur = 0;
      }

      // Flashing Emergency Roof Lightbar (POL-601 & AMB-701)
      if (v.role === 'police' || v.role === 'ambulance') {
        const leftCol = v.role === 'police' ? (strobe ? '#EF4444' : '#3B82F6') : strobe ? '#10B981' : '#EF4444';
        const rightCol = v.role === 'police' ? (strobe ? '#3B82F6' : '#EF4444') : strobe ? '#EF4444' : '#10B981';
        ctx.fillStyle = leftCol;
        ctx.shadowColor = leftCol;
        ctx.shadowBlur = 10;
        ctx.fillRect(-1.5, -wid * 0.35, 3, wid * 0.33);
        ctx.fillStyle = rightCol;
        ctx.shadowColor = rightCol;
        ctx.fillRect(-1.5, wid * 0.02, 3, wid * 0.33);
        ctx.shadowBlur = 0;
      }

      ctx.restore();

      // Crisp floating pill label above vehicle
      const lx = wx(v.x);
      const ly = wy(v.y) - Math.max(10, 4.1 * scale);
      ctx.save();
      ctx.font = `700 ${Math.max(8, 2.45 * scale)}px Inter, sans-serif`;
      const tw = ctx.measureText(v.id).width + 8;
      ctx.fillStyle =
        v.id === selectedVehicleId
          ? '#F97316'
          : v.isCrashed || v.isAttacking
          ? '#DC2626'
          : isNightMode
          ? 'rgba(15, 23, 42, 0.88)'
          : 'rgba(255, 255, 255, 0.92)';
      ctx.strokeStyle =
        v.id === selectedVehicleId ? '#FFFFFF' : isNightMode ? '#334155' : '#CBD5E1';
      ctx.lineWidth = 0.9;
      ctx.beginPath();
      ctx.roundRect(lx - tw / 2, ly - 6.5, tw, 13, 6);
      ctx.fill();
      ctx.stroke();

      ctx.fillStyle =
        v.id === selectedVehicleId || v.isCrashed || v.isAttacking || isNightMode
          ? '#FFFFFF'
          : '#0F172A';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(v.id, lx, ly);
      ctx.restore();
    };

    for (const v of vehicles) {
      drawVehicle(v);
    }

    // 12) Flashing Red Accident Alert Beacons + Roadblock Barrier Cones on Active Collisions
    for (const acc of activeAccidents) {
      const ax = wx(acc.x);
      const ay = wy(acc.y);
      ctx.save();
      // Roadblock hazard perimeter barrier cones
      const coneOffsets: Array<[number, number]> = [
        [-9, -6],
        [9, -6],
        [-9, 6],
        [9, 6],
      ];
      for (const [cdx, cdy] of coneOffsets) {
        const cx = wx(acc.x + cdx);
        const cy = wy(acc.y + cdy);
        ctx.fillStyle = '#F97316';
        ctx.strokeStyle = '#FFFFFF';
        ctx.lineWidth = 1.2;
        ctx.beginPath();
        ctx.arc(cx, cy, Math.max(3.2, 1.45 * scale), 0, Math.PI * 2);
        ctx.fill();
        ctx.stroke();
      }

      // Red/white striped roadblock bar below crash
      const barW = Math.max(24, 12 * scale);
      ctx.fillStyle = '#FFFFFF';
      ctx.fillRect(ax - barW / 2, ay + Math.max(10, 4.5 * scale), barW, 4);
      ctx.fillStyle = '#DC2626';
      for (let sx = 0; sx < barW; sx += 6) {
        ctx.fillRect(ax - barW / 2 + sx, ay + Math.max(10, 4.5 * scale), 3, 4);
      }

      // Pulsing hazard ring
      ctx.strokeStyle = strobe ? '#DC2626' : '#F97316';
      ctx.lineWidth = 2.8;
      ctx.beginPath();
      ctx.arc(ax, ay, (7.5 + pulse * 4.5) * scale, 0, Math.PI * 2);
      ctx.stroke();

      // Flashing alert banner directly over crash spot
      const bannerTxt = `⚠ ACCIDENT ALERT · ${acc.involvedIds.join(' × ')}`;
      ctx.font = `800 ${Math.max(9.5, 2.75 * scale)}px Inter, sans-serif`;
      const bw = ctx.measureText(bannerTxt).width + 14;
      const by = ay - Math.max(22, 10 * scale);
      ctx.fillStyle = strobe ? '#DC2626' : '#991B1B';
      ctx.strokeStyle = '#FFFFFF';
      ctx.lineWidth = 1.6;
      ctx.beginPath();
      ctx.roundRect(ax - bw / 2, by - 9, bw, 18, 9);
      ctx.fill();
      ctx.stroke();

      ctx.fillStyle = '#FFFFFF';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(bannerTxt, ax, by);
      ctx.restore();
    }

    ctx.restore();
  }, [
    vehicles,
    activeLinks,
    waves,
    accidents,
    nsSignalGreen,
    v2vRadiusMeters,
    selectedVehicleId,
    selectedVehicle,
    zoom,
    pan,
    isNightMode,
    followSelected,
    showAllRings,
    showSensors,
    elapsedSec,
    lifecycle,
  ]);

  const handleWheel = (e: React.WheelEvent<HTMLCanvasElement>) => {
    e.preventDefault();
    const delta = e.deltaY < 0 ? 0.15 : -0.15;
    setZoom((z) => Math.max(0.75, Math.min(2.6, Number((z + delta).toFixed(2)))));
  };

  const handleMouseDown = (e: React.MouseEvent<HTMLCanvasElement>) => {
    dragRef.current = {
      active: true,
      sx: e.clientX,
      sy: e.clientY,
      px: pan.x,
      py: pan.y,
      moved: false,
    };
  };

  const handleMouseMove = (e: React.MouseEvent<HTMLCanvasElement>) => {
    if (!dragRef.current.active || followSelected) return;
    const dx = e.clientX - dragRef.current.sx;
    const dy = e.clientY - dragRef.current.sy;
    if (Math.abs(dx) > 4 || Math.abs(dy) > 4) dragRef.current.moved = true;
    setPan({ x: dragRef.current.px + dx, y: dragRef.current.py + dy });
  };

  const handleMouseUp = (e: React.MouseEvent<HTMLCanvasElement>) => {
    const wasMoved = dragRef.current.moved;
    dragRef.current.active = false;
    if (wasMoved) return;

    const canvas = canvasRef.current;
    if (!canvas) return;
    const rect = canvas.getBoundingClientRect();
    const baseScale = Math.min(rect.width / WORLD_W, rect.height / WORLD_H);
    const effZoom = followSelected ? Math.max(zoom, 1.45) : zoom;
    const scale = baseScale * effZoom;
    const ox = rect.width / 2 - camFocusRef.current.x * scale + (followSelected ? 0 : pan.x);
    const oy = rect.height / 2 - camFocusRef.current.y * scale + (followSelected ? 0 : pan.y);
    const clickX = (e.clientX - rect.left - ox) / scale;
    const clickY = (e.clientY - rect.top - oy) / scale;

    let closest: string | null = null;
    let bestD = 15;
    for (const v of vehicles) {
      const d = Math.hypot(v.x - clickX, v.y - clickY);
      if (d < bestD) {
        bestD = d;
        closest = v.id;
      }
    }
    if (closest) {
      setSelectedVehicleId(closest);
      onVehicleClick?.(closest);
    }
  };

  const handleDoubleClick = () => {
    setZoom((z) => (z > 1.3 ? 1.0 : 1.8));
    if (zoom > 1.3) setPan({ x: 0, y: 0 });
  };

  const toolBtn = (active: boolean) =>
    `rounded-md p-1.5 transition ${
      active
        ? 'bg-[#F97316] text-white shadow-sm'
        : isNightMode
        ? 'text-slate-200 hover:bg-slate-700'
        : 'text-slate-700 hover:bg-slate-100'
    }`;

  return (
    <div className="relative h-full w-full select-none overflow-hidden rounded-xl border border-slate-200/90 shadow-sm">
      <canvas
        ref={canvasRef}
        onWheel={handleWheel}
        onMouseDown={handleMouseDown}
        onMouseMove={handleMouseMove}
        onMouseUp={handleMouseUp}
        onMouseLeave={() => (dragRef.current.active = false)}
        onDoubleClick={handleDoubleClick}
        className="h-[490px] w-full cursor-grab active:cursor-grabbing lg:h-[580px]"
      />

      {/* Sleek Floating Glassmorphic Camera & Visual Controls */}
      <div
        className={`absolute right-3 top-3 flex flex-wrap items-center gap-1 rounded-xl border p-1.5 shadow-md backdrop-blur ${
          isNightMode
            ? 'border-slate-700 bg-slate-900/90'
            : 'border-slate-200 bg-white/95'
        }`}
      >
        <button
          onClick={toggleFollowSelected}
          title="Smooth Follow-Cam"
          className={toolBtn(followSelected)}
        >
          <Crosshair className="h-4 w-4" />
        </button>
        <button
          onClick={toggleAllRings}
          title="Show All V2V Radio Rings"
          className={toolBtn(showAllRings)}
        >
          <Radio className="h-4 w-4" />
        </button>
        <button
          onClick={toggleSensors}
          title="Toggle Autonomous Perception Cones"
          className={toolBtn(showSensors)}
        >
          <Eye className="h-4 w-4" />
        </button>
        <button
          onClick={toggleSound}
          title={soundEnabled ? 'Mute Alert Audio' : 'Enable Alert Audio'}
          className={toolBtn(soundEnabled)}
        >
          {soundEnabled ? <Volume2 className="h-4 w-4" /> : <VolumeX className="h-4 w-4" />}
        </button>
        <button
          onClick={cyclePlaybackSpeed}
          title="Playback Speed"
          className={`flex items-center gap-1 rounded-md px-2 py-1 text-[11px] font-bold ${
            isNightMode ? 'text-slate-200 hover:bg-slate-700' : 'text-slate-700 hover:bg-slate-100'
          }`}
        >
          <Gauge className="h-3.5 w-3.5 text-[#F97316]" />
          {playbackSpeed}x
        </button>
        <div className="mx-0.5 h-4 w-px bg-slate-300/60" />
        <button
          onClick={() => setZoom((z) => Math.min(2.6, Number((z + 0.2).toFixed(2))))}
          title="Zoom In"
          className={toolBtn(false)}
        >
          <ZoomIn className="h-4 w-4" />
        </button>
        <button
          onClick={() => setZoom((z) => Math.max(0.75, Number((z - 0.2).toFixed(2))))}
          title="Zoom Out"
          className={toolBtn(false)}
        >
          <ZoomOut className="h-4 w-4" />
        </button>
        <button
          onClick={() => {
            setZoom(1.0);
            setPan({ x: 0, y: 0 });
          }}
          title="Fit Full Map"
          className={toolBtn(false)}
        >
          <Maximize2 className="h-4 w-4" />
        </button>
      </div>

      {/* Subtle Bottom-Left Map Hint */}
      <div
        className={`pointer-events-none absolute bottom-3 left-3 rounded-lg px-2.5 py-1 text-[11px] font-medium backdrop-blur ${
          isNightMode
            ? 'bg-slate-900/75 text-slate-300'
            : 'bg-white/85 text-slate-600'
        }`}
      >
        Scroll to zoom · Drag to pan · Click any vehicle to inspect ({selectedVehicle?.id})
      </div>
    </div>
  );
};
