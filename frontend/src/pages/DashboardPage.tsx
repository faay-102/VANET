import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import {
  Activity,
  AlertCircle,
  ArrowRight,
  Brain,
  Car,
  Radio,
  RefreshCw,
  Route as RouteIcon,
  ShieldAlert,
  ShieldCheck,
  Sparkles,
} from 'lucide-react';
import {
  Bar,
  BarChart,
  CartesianGrid,
  Cell,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import { vanetApi } from '../api/client';
import { useSimulation } from '../context/SimulationContext';
import type {
  DashboardAnalytics,
  SecurityReportResponse,
  TrustRankingItem,
} from '../types/vanet';

export const DashboardPage: React.FC = () => {
  const { vehicles, activeLinks, mode } = useSimulation();

  const [analytics, setAnalytics] = useState<DashboardAnalytics | null>(null);
  const [report, setReport] = useState<SecurityReportResponse | null>(null);
  const [trustRanking, setTrustRanking] = useState<TrustRankingItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const load = async () => {
    setLoading(true);
    setError(null);
    try {
      const [a, r, rank] = await Promise.all([
        vanetApi.getDashboardAnalytics(),
        vanetApi.getSecurityReport(),
        vanetApi.getTrustRanking(),
      ]);
      setAnalytics(a);
      setReport(r);
      setTrustRanking(rank);
    } catch (err) {
      setAnalytics(null);
      setReport(null);
      setTrustRanking([]);
      setError(
        err instanceof Error
          ? err.message
          : 'Unable to reach FastAPI backend on port 8000.'
      );
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load();
  }, []);

  const attackEntries = Object.entries(report?.attack_distribution ?? {}).map(([name, count]) => ({
    name: name.length > 16 ? `${name.slice(0, 14)}…` : name,
    value: count,
    color: '#F97316',
  }));

  const backendTrustChart = trustRanking.slice(0, 10).map((t) => ({
    name: t.vehicle_id,
    value: Number(t.trust_score.toFixed(1)),
    color: t.trust_score >= 80 ? '#10B981' : t.trust_score >= 40 ? '#F97316' : '#EF4444',
  }));

  const showingAttacks = attackEntries.length > 0;
  const chartData = showingAttacks ? attackEntries : backendTrustChart;

  const kpis = [
    {
      label: 'Registered Fleet',
      value: analytics ? analytics.total_vehicles : '—',
      sub: analytics ? `${analytics.emergency_vehicles} emergency units registered` : 'Awaiting backend',
      icon: Car,
      accent: 'border-t-[#F97316]',
      iconBg: 'bg-orange-50 text-[#EA580C]',
    },
    {
      label: 'Trusted Vehicles',
      value: analytics ? analytics.trusted_vehicles : '—',
      sub: report
        ? `Avg backend trust ${report.trust_statistics.average_trust_score}%`
        : 'Awaiting backend',
      icon: ShieldCheck,
      accent: 'border-t-emerald-500',
      iconBg: 'bg-emerald-50 text-emerald-600',
    },
    {
      label: 'Malicious / Flagged',
      value: analytics ? analytics.malicious_vehicles : '—',
      sub: analytics ? `${analytics.active_alerts} security alerts logged` : 'Awaiting backend',
      icon: ShieldAlert,
      accent: 'border-t-rose-500',
      iconBg: 'bg-rose-50 text-rose-600',
    },
    {
      label: 'Police Dispatches',
      value: analytics ? analytics.police_dispatches : '—',
      sub: analytics
        ? `${analytics.v2v_exchanges_logged} V2V logs persisted`
        : 'Awaiting backend',
      icon: Radio,
      accent: 'border-t-blue-500',
      iconBg: 'bg-blue-50 text-blue-600',
    },
  ];

  return (
    <div className="space-y-6">
      {/* Clean White Page Header */}
      <div className="card flex flex-wrap items-center justify-between gap-4 p-6">
        <div>
          <div className="inline-flex items-center gap-1.5 rounded-full bg-orange-50 px-3 py-1 text-xs font-bold text-[#EA580C] ring-1 ring-orange-200/80">
            <Activity className="h-3.5 w-3.5" />
            {mode === 'prevention' ? 'Autonomous Prevention Active' : '10-Stage Emergency Active'}
          </div>
          <h1 className="mt-2.5 text-3xl font-extrabold tracking-tight text-slate-900">
            TRAFFIX Command Hub
          </h1>
          <p className="mt-1 max-w-xl text-sm text-slate-500">
            Real-time metrics fetched directly from the FastAPI backend, SQLite database, and
            XGBoost security pipeline.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2.5">
          <Link to="/simulation" className="btn-primary py-2.5">
            <Radio className="h-4 w-4" />
            Open V2V Simulator
            <ArrowRight className="h-4 w-4" />
          </Link>
          <button onClick={load} disabled={loading} className="btn-secondary py-2.5">
            <RefreshCw className={`h-4 w-4 ${loading ? 'animate-spin' : ''}`} />
            Refresh
          </button>
        </div>
      </div>

      {error && (
        <div className="flex items-start gap-2.5 rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-xs font-semibold text-red-700">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{error}</span>
        </div>
      )}

      {/* 4 Backend-Driven KPI Cards */}
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
        {kpis.map((k) => {
          const Icon = k.icon;
          return (
            <div key={k.label} className={`card border-t-4 p-5 ${k.accent}`}>
              <div className="flex items-start justify-between">
                <div>
                  <div className="text-xs font-bold uppercase tracking-wider text-slate-500">
                    {k.label}
                  </div>
                  <div className="mt-1.5 font-['Outfit'] text-3xl font-extrabold text-slate-900">
                    {k.value}
                  </div>
                  <div className="mt-1 text-xs font-medium text-slate-500">{k.sub}</div>
                </div>
                <div className={`rounded-2xl p-3 ${k.iconBg}`}>
                  <Icon className="h-5 w-5" />
                </div>
              </div>
            </div>
          );
        })}
      </div>

      {/* Center Showcase: Live Simulator Preview + Real Backend Trust/Attack Chart */}
      <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
        <div className="card p-5 lg:col-span-7">
          <div className="mb-3.5 flex items-center justify-between">
            <div>
              <h2 className="text-lg font-extrabold text-slate-900">Live Network Preview</h2>
              <p className="text-xs text-slate-500">
                Real-time 20 Hz V2V simulator &amp; outer ring road network
              </p>
            </div>
            <Link
              to="/simulation"
              className="inline-flex items-center gap-1 text-xs font-bold text-[#EA580C] hover:underline"
            >
              Full Screen <ArrowRight className="h-3.5 w-3.5" />
            </Link>
          </div>

          <div className="overflow-hidden rounded-2xl border border-slate-200 bg-[#DCEFD8]">
            <svg viewBox="0 0 240 170" className="h-64 w-full">
              <polyline
                points="40,46 40,26 198,26 198,118"
                fill="none"
                stroke="#475569"
                strokeWidth="7"
                strokeLinecap="round"
                strokeLinejoin="round"
              />
              <polyline
                points="40,46 40,144 170,144"
                fill="none"
                stroke="#475569"
                strokeWidth="7"
                strokeLinecap="round"
                strokeLinejoin="round"
              />
              <polyline
                points="74,91.5 74,26 166,26 166,91.5"
                fill="none"
                stroke="#10B981"
                strokeWidth="4"
                strokeDasharray="5 4"
                strokeOpacity="0.65"
              />
              <polyline
                points="166,78.5 166,144 74,144 74,78.5"
                fill="none"
                stroke="#10B981"
                strokeWidth="4"
                strokeDasharray="5 4"
                strokeOpacity="0.65"
              />
              <rect x="0" y="67.5" width="240" height="35" fill="#E2E8F0" />
              <rect x="102.5" y="0" width="35" height="170" fill="#E2E8F0" />
              <rect x="0" y="70.5" width="240" height="29" fill="#2C3545" />
              <rect x="105.5" y="0" width="29" height="170" fill="#2C3545" />
              <line x1="0" y1="85" x2="101" y2="85" stroke="#F59E0B" strokeWidth="1" />
              <line x1="139" y1="85" x2="240" y2="85" stroke="#F59E0B" strokeWidth="1" />
              <line x1="120" y1="0" x2="120" y2="66" stroke="#F59E0B" strokeWidth="1" />
              <line x1="120" y1="104" x2="120" y2="170" stroke="#F59E0B" strokeWidth="1" />
              <rect x="12" y="10" width="56" height="34" rx="5" fill="#EFF6FF" stroke="#1D4ED8" strokeWidth="1.2" />
              <text x="40" y="29" textAnchor="middle" fontSize="5.8" fontWeight="bold" fill="#1D4ED8">
                POLICE HQ (A)
              </text>
              <rect x="170" y="120" width="58" height="36" rx="5" fill="#ECFDF5" stroke="#059669" strokeWidth="1.2" />
              <text x="199" y="140" textAnchor="middle" fontSize="5.2" fontWeight="bold" fill="#059669">
                HOSPITAL (F)
              </text>
              {activeLinks.slice(0, 12).map((l) => (
                <line
                  key={`${l.fromId}-${l.toId}`}
                  x1={l.fromX}
                  y1={l.fromY}
                  x2={l.toX}
                  y2={l.toY}
                  stroke={
                    l.riskLevel === 'HIGH'
                      ? '#EF4444'
                      : l.riskLevel === 'MEDIUM'
                      ? '#F59E0B'
                      : '#F97316'
                  }
                  strokeWidth={l.riskLevel === 'HIGH' ? '1.8' : '1.1'}
                  strokeOpacity="0.85"
                />
              ))}
              {vehicles.map((v) => (
                <g key={v.id}>
                  <circle
                    cx={v.x}
                    cy={v.y}
                    r={v.isCrashed ? 4.5 : 3.5}
                    fill={v.isCrashed ? '#EF4444' : v.color}
                    stroke="#FFFFFF"
                    strokeWidth="0.9"
                  />
                  <text x={v.x + 4.5} y={v.y + 1.5} fontSize="4.6" fontWeight="bold" fill="#0F172A">
                    {v.id}
                  </text>
                </g>
              ))}
            </svg>
          </div>
        </div>

        <div className="card flex flex-col p-5 lg:col-span-5">
          <div className="mb-3">
            <h2 className="text-lg font-extrabold text-slate-900">
              {showingAttacks ? 'Detected Misbehavior Summary' : 'Backend Fleet Trust Scores'}
            </h2>
            <p className="text-xs text-slate-500">
              {showingAttacks
                ? 'Live attack counts from FastAPI security reports'
                : 'Live trust scores fetched from FastAPI trust ranking'}
            </p>
          </div>

          {chartData.length > 0 ? (
            <div className="h-56 flex-1">
              <ResponsiveContainer width="100%" height="100%">
                <BarChart data={chartData} margin={{ top: 8, right: 12, left: -16, bottom: 0 }}>
                  <CartesianGrid strokeDasharray="3 3" stroke="#E2E8F0" />
                  <XAxis dataKey="name" tick={{ fontSize: 10 }} />
                  <YAxis domain={showingAttacks ? [0, 'auto'] : [0, 100]} tick={{ fontSize: 10 }} />
                  <Tooltip />
                  <Bar dataKey="value" radius={[6, 6, 0, 0]}>
                    {chartData.map((entry, idx) => (
                      <Cell key={idx} fill={entry.color} />
                    ))}
                  </Bar>
                </BarChart>
              </ResponsiveContainer>
            </div>
          ) : (
            <div className="flex h-56 flex-1 items-center justify-center rounded-xl border border-dashed border-slate-200 p-6 text-center text-xs text-slate-400">
              {loading
                ? 'Loading live backend trust & security data...'
                : 'No backend records available yet. Ensure FastAPI is running on port 8000.'}
            </div>
          )}
        </div>
      </div>

      {/* Quick-Access Core Modules */}
      <div>
        <h2 className="mb-3 text-lg font-extrabold text-slate-900">Explore TRAFFIX Modules</h2>
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
          {[
            {
              to: '/ai-lab',
              title: 'AI Model Lab',
              desc: 'Run 21-feature XGBoost inference, OOD screening & dual TreeSHAP/LIME',
              icon: Brain,
            },
            {
              to: '/xai',
              title: 'XAI Explanations',
              desc: 'Inspect feature attribution charts & plain-English diagnostic reasons',
              icon: Sparkles,
            },
            {
              to: '/trust',
              title: 'Dynamic Trust Engine',
              desc: 'Tune 4-factor weights (40/30/20/10), decay half-life & audit history',
              icon: ShieldCheck,
            },
            {
              to: '/emergency-routing',
              title: 'Emergency & Routing',
              desc: 'Verify HMAC-SHA256 VNT1 sirens & compute A*/Dijkstra detours',
              icon: RouteIcon,
            },
          ].map((m) => {
            const Icon = m.icon;
            return (
              <Link
                key={m.to}
                to={m.to}
                className="card group p-5 transition hover:-translate-y-0.5 hover:border-orange-300"
              >
                <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-orange-50 text-[#EA580C] transition group-hover:bg-[#F97316] group-hover:text-white">
                  <Icon className="h-5 w-5" />
                </div>
                <div className="mt-3.5 flex items-center justify-between">
                  <span className="font-['Outfit'] text-base font-bold text-slate-900">
                    {m.title}
                  </span>
                  <ArrowRight className="h-4 w-4 text-slate-400 transition group-hover:translate-x-0.5 group-hover:text-[#EA580C]" />
                </div>
                <p className="mt-1 text-xs leading-relaxed text-slate-500">{m.desc}</p>
              </Link>
            );
          })}
        </div>
      </div>
    </div>
  );
};
