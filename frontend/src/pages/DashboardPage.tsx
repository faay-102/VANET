import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import {
  AlertCircle,
  AlertTriangle,
  ArrowRight,
  Brain,
  Car,
  Clock,
  Gauge,
  Map as MapIcon,
  Radar,
  Radio,
  Route as RouteIcon,
  ShieldAlert,
  ShieldCheck,
  Sparkles,
} from 'lucide-react';
import { vanetApi } from '../api/client';
import { useAuth } from '../context/AuthContext';
import { useSimulation } from '../context/SimulationContext';
import type { DashboardAnalytics, SecurityReportResponse } from '../types/vanet';

interface ModuleCardSpec {
  to: string;
  title: string;
  desc: string;
  tag: string;
  icon: React.ComponentType<{ className?: string }>;
}

interface KpiSpec {
  label: string;
  value: string | number;
  sub: string;
  icon: React.ComponentType<{ className?: string }>;
  iconBg: string;
  dot: string;
}

export const DashboardPage: React.FC = () => {
  const { user } = useAuth();
  const isAdmin = user?.role === 'ADMIN';
  const { vehicles, activeLinks, selectedVehicle, accidents, v2vRadiusMeters } =
    useSimulation();

  const [analytics, setAnalytics] = useState<DashboardAnalytics | null>(null);
  const [report, setReport] = useState<SecurityReportResponse | null>(null);
  const [error, setError] = useState<string | null>(null);

  const load = async () => {
    if (!isAdmin) return;
    setError(null);
    try {
      const [a, r] = await Promise.all([
        vanetApi.getDashboardAnalytics(),
        vanetApi.getSecurityReport(),
      ]);
      setAnalytics(a);
      setReport(r);
    } catch (err) {
      setAnalytics(null);
      setReport(null);
      setError(
        err instanceof Error
          ? err.message
          : 'Unable to reach FastAPI backend on port 8000.'
      );
    }
  };

  useEffect(() => {
    if (isAdmin) load();
  }, [isAdmin]);

  const adminModules: ModuleCardSpec[] = [
    {
      to: '/simulation',
      title: 'V2V Simulator',
      desc: 'Interactive 20 Hz urban intersection & outer arterial ring network with dynamic short-range V2V mesh, Accident Prevention, and 10-Stage Emergency Response.',
      tag: `${vehicles.length} Vehicles · ${activeLinks.length} Links`,
      icon: Radio,
    },
    {
      to: '/ai-lab',
      title: 'AI Model Lab',
      desc: '21-feature XGBoost misbehavior inference, OOD screening, benchmarks & Kaggle VeReMi browser.',
      tag: 'XGBoost + OOD',
      icon: Brain,
    },
    {
      to: '/xai',
      title: 'XAI Explanations',
      desc: 'Exact TreeSHAP & Local LIME feature attributions, live auto-audit & diagnostic rationales.',
      tag: 'SHAP & LIME',
      icon: Sparkles,
    },
    {
      to: '/trust',
      title: 'Dynamic Trust',
      desc: 'Configure 4-factor trust weights (40/30/20/10), decay half-life & fleet trust rankings.',
      tag: '4-Factor Engine',
      icon: ShieldCheck,
    },
    {
      to: '/emergency-routing',
      title: 'Emergency & Routing',
      desc: 'HMAC-SHA256 VNT1 siren verification & weighted A*/Dijkstra detour planner (A–F).',
      tag: 'A* · HMAC',
      icon: RouteIcon,
    },
    {
      to: '/police',
      title: 'Police & Reports',
      desc: 'Automated violation dossiers, ANPR capture alerts, FIR export & POL-601 dispatch logs.',
      tag: 'POL-601',
      icon: ShieldAlert,
    },
    {
      to: '/driver',
      title: 'Driver OBU View',
      desc: 'Inspect live in-vehicle OBU telemetry, speed, 4-factor trust & connected V2V peers.',
      tag: 'OBU Telemetry',
      icon: Car,
    },
  ];

  const driverModules: ModuleCardSpec[] = [
    {
      to: '/simulation',
      title: 'V2V Simulator',
      desc: 'Live 20 Hz urban road map showing surrounding vehicles, dynamic V2V communication links, autonomous collision avoidance, and emergency green waves.',
      tag: `${vehicles.length} Vehicles · ${v2vRadiusMeters}m Radio`,
      icon: Radio,
    },
    {
      to: '/driver',
      title: 'My Vehicle OBU',
      desc: 'Live vehicle speed, safety status, 4-factor trust breakdown & OBU packet counters.',
      tag: selectedVehicle.id,
      icon: Car,
    },
    {
      to: '/driver/nearby',
      title: 'Nearby Vehicles & Radar',
      desc: 'Live circular situational radar & closest-first table of surrounding V2V peers.',
      tag: `${selectedVehicle.connectedPeerIds.length} Connected`,
      icon: Radar,
    },
    {
      to: '/driver/hazards',
      title: 'Hazards & Accidents',
      desc: 'Real-time collision warnings, road blockages, emergency approaches & rogue vehicle alerts.',
      tag: 'Safety Alerts',
      icon: AlertTriangle,
    },
    {
      to: '/emergency-routing',
      title: 'Safe Route Planner',
      desc: 'Compute optimal A*/Dijkstra detours around blocked roads & active incident corridors.',
      tag: 'A* / Dijkstra',
      icon: MapIcon,
    },
    {
      to: '/driver/xai',
      title: 'Driver AI & XAI',
      desc: 'Plain-English TreeSHAP & LIME explanations of why peer telemetry is trusted or flagged.',
      tag: 'SHAP & LIME',
      icon: Sparkles,
    },
    {
      to: '/driver/history',
      title: 'Trip & Event History',
      desc: 'Searchable chronological feed of V2V exchanges, safety alerts & braking actions.',
      tag: 'Live Timeline',
      icon: Clock,
    },
  ];

  const modules = isAdmin ? adminModules : driverModules;

  const adminKpis: KpiSpec[] = [
    {
      label: 'Registered Fleet',
      value: analytics ? analytics.total_vehicles : '—',
      sub: analytics ? `${analytics.emergency_vehicles} emergency units registered` : 'Awaiting backend',
      icon: Car,
      iconBg: 'bg-orange-50 text-[#EA580C] ring-orange-100',
      dot: 'bg-[#F97316]',
    },
    {
      label: 'Trusted Vehicles',
      value: analytics ? analytics.trusted_vehicles : '—',
      sub: report
        ? `Avg fleet trust ${report.trust_statistics.average_trust_score}%`
        : 'Awaiting backend',
      icon: ShieldCheck,
      iconBg: 'bg-emerald-50 text-emerald-600 ring-emerald-100',
      dot: 'bg-emerald-500',
    },
    {
      label: 'Malicious / Flagged',
      value: analytics ? analytics.malicious_vehicles : '—',
      sub: analytics ? `${analytics.active_alerts} security alerts logged` : 'Awaiting backend',
      icon: ShieldAlert,
      iconBg: 'bg-rose-50 text-rose-600 ring-rose-100',
      dot: 'bg-rose-500',
    },
    {
      label: 'Police Dispatches',
      value: analytics ? analytics.police_dispatches : '—',
      sub: analytics
        ? `${analytics.v2v_exchanges_logged} V2V exchanges persisted`
        : 'Awaiting backend',
      icon: Radio,
      iconBg: 'bg-sky-50 text-sky-600 ring-sky-100',
      dot: 'bg-sky-500',
    },
  ];

  const activeCollisions = accidents.filter((a) => !a.cleared).length;
  const driverKpis: KpiSpec[] = [
    {
      label: 'Active Vehicle',
      value: selectedVehicle.id,
      sub: `${selectedVehicle.plate} · ${selectedVehicle.safetyAction}`,
      icon: Car,
      iconBg: 'bg-orange-50 text-[#EA580C] ring-orange-100',
      dot: 'bg-[#F97316]',
    },
    {
      label: 'Live Speed',
      value: `${selectedVehicle.speedKmh.toFixed(0)} km/h`,
      sub: selectedVehicle.isBraking ? 'Braking active' : `Cruise ${selectedVehicle.cruiseKmh} km/h`,
      icon: Gauge,
      iconBg: 'bg-sky-50 text-sky-600 ring-sky-100',
      dot: 'bg-sky-500',
    },
    {
      label: 'OBU Trust Score',
      value: `${selectedVehicle.trustScore.toFixed(0)}%`,
      sub: `${selectedVehicle.connectedPeerIds.length} peers within ${v2vRadiusMeters}m`,
      icon: ShieldCheck,
      iconBg: 'bg-emerald-50 text-emerald-600 ring-emerald-100',
      dot: 'bg-emerald-500',
    },
    {
      label: 'Active Road Hazards',
      value: activeCollisions,
      sub: activeCollisions > 0 ? 'Detour recommended' : 'All corridors clear',
      icon: AlertTriangle,
      iconBg:
        activeCollisions > 0
          ? 'bg-rose-50 text-rose-600 ring-rose-100'
          : 'bg-emerald-50 text-emerald-600 ring-emerald-100',
      dot: activeCollisions > 0 ? 'bg-rose-500' : 'bg-emerald-500',
    },
  ];

  const kpis = isAdmin ? adminKpis : driverKpis;

  return (
    <div className="space-y-8">
      {/* Flagship Executive Hero Banner with Dot-Grid Texture & Glass Status Panel */}
      <section className="relative overflow-hidden rounded-3xl border border-slate-800/90 bg-gradient-to-br from-[#0B1120] via-[#172136] to-[#0F172A] p-6 text-white shadow-2xl shadow-slate-900/15 sm:p-8 lg:p-9">
        {/* Subtle Architectural Dot Matrix + Ambient Glows */}
        <div
          className="pointer-events-none absolute inset-0 opacity-25"
          style={{
            backgroundImage: 'radial-gradient(rgba(255,255,255,0.22) 1px, transparent 1px)',
            backgroundSize: '22px 22px',
          }}
        />
        <div className="pointer-events-none absolute -right-20 -top-24 h-80 w-80 rounded-full bg-[#F97316]/20 blur-3xl" />
        <div className="pointer-events-none absolute -bottom-28 left-1/4 h-72 w-72 rounded-full bg-teal-500/15 blur-3xl" />

        <div className="relative flex flex-col justify-between gap-7 xl:flex-row xl:items-center">
          <div className="max-w-2xl">
            <h1 className="font-['Outfit'] text-2xl font-black tracking-tight text-[#FB923C] sm:text-4xl">
              {isAdmin ? 'Smart Traffic & Security Dashboard' : 'Connected Driver Dashboard'}
            </h1>
            <p className="mt-2.5 max-w-xl text-sm leading-relaxed text-slate-300">
              {isAdmin
                ? 'Unified control hub for real-time VANET misbehavior detection, TreeSHAP & LIME explainability, 4-factor dynamic trust scoring, and emergency detour routing.'
                : `Welcome back, ${user?.full_name || user?.username}. Monitor your vehicle's live V2V mesh, nearby radar, hazard alerts, and AI safety explanations.`}
            </p>
          </div>

          {/* Right Frosted Glass Live Telemetry Strip */}
          <div className="grid grid-cols-3 gap-2.5 rounded-2xl border border-white/10 bg-white/[0.06] p-3.5 backdrop-blur-md sm:gap-3.5 sm:p-4 xl:w-[370px] xl:shrink-0">
            <div className="rounded-xl bg-slate-950/40 px-3 py-3 text-center ring-1 ring-white/5">
              <div className="text-[10px] font-bold uppercase tracking-wider text-slate-400">
                {isAdmin ? 'Fleet Trust' : 'OBU Trust'}
              </div>
              <div className="mt-1 font-['Outfit'] text-xl font-black text-emerald-400 sm:text-2xl">
                {isAdmin
                  ? report
                    ? `${report.trust_statistics.average_trust_score}%`
                    : '—'
                  : `${selectedVehicle.trustScore.toFixed(0)}%`}
              </div>
            </div>

            <div className="rounded-xl bg-slate-950/40 px-3 py-3 text-center ring-1 ring-white/5">
              <div className="text-[10px] font-bold uppercase tracking-wider text-slate-400">
                V2V Links
              </div>
              <div className="mt-1 font-['Outfit'] text-xl font-black text-teal-300 sm:text-2xl">
                {activeLinks.length}
              </div>
            </div>

            <div className="rounded-xl bg-slate-950/40 px-3 py-3 text-center ring-1 ring-white/5">
              <div className="text-[10px] font-bold uppercase tracking-wider text-slate-400">
                Radio Mesh
              </div>
              <div className="mt-1 font-['Outfit'] text-xl font-black text-sky-300 sm:text-2xl">
                {v2vRadiusMeters}m
              </div>
            </div>
          </div>
        </div>
      </section>

      {isAdmin && error && (
        <div className="flex items-start gap-2.5 rounded-2xl border border-red-200 bg-red-50 px-4 py-3 text-xs font-semibold text-red-700">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{error}</span>
        </div>
      )}

      {/* 4 Clean Elevated KPI Cards */}
      <section className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
        {kpis.map((k) => {
          const Icon = k.icon;
          return (
            <div
              key={k.label}
              className="card group relative overflow-hidden p-5 hover:-translate-y-0.5"
            >
              <div className="flex items-start justify-between gap-3">
                <div className="min-w-0 flex-1">
                  <div className="flex items-center gap-2 text-[11px] font-bold uppercase tracking-wider text-slate-500">
                    <span className={`h-2 w-2 rounded-full ${k.dot}`} />
                    {k.label}
                  </div>
                  <div className="mt-2 font-['Outfit'] text-3xl font-black tabular-nums text-slate-900">
                    {k.value}
                  </div>
                  <div className="mt-1 truncate text-xs font-medium text-slate-500">{k.sub}</div>
                </div>
                <div
                  className={`flex h-11 w-11 shrink-0 items-center justify-center rounded-2xl ring-1 transition-transform duration-200 group-hover:scale-105 ${k.iconBg}`}
                >
                  <Icon className="h-5 w-5" />
                </div>
              </div>
            </div>
          );
        })}
      </section>

      {/* Symmetrical 8-Slot Designer Bento Grid (7 Modules) */}
      <section>
        <div className="mb-4">
          <h2 className="text-xl font-extrabold text-slate-900">
            {isAdmin ? 'Platform Modules' : 'Driver Workspace'}
          </h2>
          <p className="text-xs text-slate-500">
            Choose any module below to explore live simulations, AI inference, trust, and routing
          </p>
        </div>

        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
          {modules.map((m) => {
            const Icon = m.icon;
            return (
              <Link
                key={m.to}
                to={m.to}
                className="card group relative flex flex-col justify-between overflow-hidden p-5 hover:-translate-y-1 hover:border-orange-300 sm:p-6"
              >
                {/* Unified TRAFFIX Orange Top Hairline Accent Bar */}
                <div className="absolute inset-x-0 top-0 h-1 bg-gradient-to-r from-[#F97316] to-[#EA580C]" />

                {/* Soft Orange Ambient Corner Glow on Hover */}
                <div className="pointer-events-none absolute -right-10 -top-10 h-32 w-32 rounded-full bg-orange-400/15 opacity-0 blur-2xl transition-opacity duration-300 group-hover:opacity-100" />

                <div className="relative">
                  <div className="flex items-start justify-between gap-3">
                    <div className="flex h-12 w-12 items-center justify-center rounded-2xl bg-orange-50 text-[#EA580C] ring-1 ring-orange-200/70 transition-all duration-200 group-hover:bg-[#F97316] group-hover:text-white group-hover:ring-[#F97316]">
                      <Icon className="h-5 w-5" />
                    </div>
                    <span className="rounded-full bg-slate-100 px-2.5 py-1 text-[10px] font-bold text-slate-600 ring-1 ring-slate-200/80">
                      {m.tag}
                    </span>
                  </div>

                  <h3 className="mt-4 font-['Outfit'] text-lg font-extrabold text-slate-900">
                    {m.title}
                  </h3>
                  <p className="mt-1.5 text-xs leading-relaxed text-slate-600">{m.desc}</p>
                </div>

                <div className="relative mt-5 flex items-center justify-between border-t border-slate-100 pt-3.5">
                  <span className="text-xs font-bold text-slate-500 transition-colors group-hover:text-slate-900">
                    Open module
                  </span>
                  <span className="inline-flex h-7 w-7 items-center justify-center rounded-full border border-slate-200 bg-slate-50 text-slate-500 transition-all duration-200 group-hover:translate-x-0.5 group-hover:border-[#F97316] group-hover:bg-[#F97316] group-hover:text-white">
                    <ArrowRight className="h-3.5 w-3.5" />
                  </span>
                </div>
              </Link>
            );
          })}
        </div>
      </section>
    </div>
  );
};
