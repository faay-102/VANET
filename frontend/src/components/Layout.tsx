import React, { useState } from 'react';
import { Link, NavLink, Outlet } from 'react-router-dom';
import {
  Activity,
  AlertTriangle,
  Bell,
  Brain,
  Car,
  Clock,
  LayoutDashboard,
  LogOut,
  Map as MapIcon,
  Menu,
  Radar,
  Radio,
  Route as RouteIcon,
  ShieldAlert,
  ShieldCheck,
  Sparkles,
  Wifi,
  X,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { useSimulation } from '../context/SimulationContext';

export const Layout: React.FC = () => {
  const { user, logout } = useAuth();
  const { accidents, notifications, unreadCount, markAllNotificationsRead, wsConnected } = useSimulation();
  const [mobileOpen, setMobileOpen] = useState(false);
  const [notifOpen, setNotifOpen] = useState(false);

  const activeAccident = accidents.find((a) => !a.cleared) ?? null;

  const isAdmin = user?.role === 'ADMIN';

  const navItems = isAdmin
    ? [
        { to: '/dashboard', label: 'Command Hub', icon: LayoutDashboard },
        { to: '/simulation', label: 'V2V Simulator', icon: Radio },
        { to: '/ai-lab', label: 'AI Model Lab', icon: Brain },
        { to: '/xai', label: 'XAI Explanations', icon: Sparkles },
        { to: '/trust', label: 'Dynamic Trust', icon: ShieldCheck },
        { to: '/emergency-routing', label: 'Emergency & Routing', icon: RouteIcon },
        { to: '/police', label: 'Police & Reports', icon: ShieldAlert },
        { to: '/driver', label: 'Driver OBU View', icon: Car },
      ]
    : [
        { to: '/simulation', label: 'V2V Simulator', icon: Radio },
        { to: '/driver', label: 'My Vehicle OBU', icon: Car },
        { to: '/driver/nearby', label: 'Nearby Vehicles & Radar', icon: Radar },
        { to: '/driver/hazards', label: 'Hazards & Accidents', icon: AlertTriangle },
        { to: '/emergency-routing', label: 'Safe Route Planner', icon: MapIcon },
        { to: '/driver/xai', label: 'Driver AI & XAI', icon: Sparkles },
        { to: '/driver/history', label: 'Trip & Event History', icon: Clock },
      ];

  const renderLinks = () => (
    <nav className="flex-1 space-y-1 px-3 py-5">
      {navItems.map((item) => {
        const Icon = item.icon;
        return (
          <NavLink
            key={item.to}
            to={item.to}
            end
            onClick={() => setMobileOpen(false)}
            className={({ isActive }) =>
              `flex items-center gap-3 rounded-xl px-3.5 py-2.5 text-sm font-semibold transition-all ${
                isActive
                  ? 'bg-[#F97316] text-white shadow-md shadow-orange-500/20'
                  : 'text-slate-600 hover:bg-slate-100 hover:text-slate-900'
              }`
            }
          >
            <Icon className="h-4 w-4 shrink-0" />
            <span>{item.label}</span>
          </NavLink>
        );
      })}
    </nav>
  );

  return (
    <div className="flex min-h-screen bg-slate-50 text-slate-900">
      {/* Clean White Light-Mode Sidebar (Desktop) */}
      <aside className="hidden w-64 shrink-0 flex-col border-r border-slate-200 bg-white text-slate-900 shadow-sm lg:flex">
        <div className="flex h-16 items-center gap-3 border-b border-slate-200 px-5">
          <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-[#F97316] text-white shadow-sm shadow-orange-500/30">
            <Activity className="h-5 w-5" />
          </div>
          <div>
            <div className="font-['Outfit'] text-lg font-extrabold tracking-tight text-slate-900">
              TRAFFIX
            </div>
            <div className="text-[11px] font-medium text-slate-500">Smart VANET Platform</div>
          </div>
        </div>

        {renderLinks()}

        {/* Clean White User Footer */}
        <div className="border-t border-slate-200 p-4">
          <div className="flex items-center justify-between gap-2 rounded-xl border border-slate-200 bg-slate-50 px-3 py-2.5">
            <div className="min-w-0">
              <div className="truncate text-sm font-bold text-slate-900">
                {user?.full_name || user?.username}
              </div>
              <div className="mt-0.5 flex items-center gap-1.5 text-[10px] font-semibold">
                <span className="rounded bg-orange-50 px-1.5 py-0.5 uppercase tracking-wide text-[#EA580C] ring-1 ring-orange-200">
                  {user?.role}
                </span>
              </div>
            </div>
            <button
              onClick={logout}
              title="Sign out"
              className="rounded-lg p-2 text-slate-500 transition hover:bg-slate-200 hover:text-slate-900"
            >
              <LogOut className="h-4 w-4" />
            </button>
          </div>
        </div>
      </aside>

      {/* Mobile Drawer */}
      {mobileOpen && (
        <div className="fixed inset-0 z-50 flex lg:hidden">
          <div className="fixed inset-0 bg-slate-900/40 backdrop-blur-sm" onClick={() => setMobileOpen(false)} />
          <aside className="relative z-10 flex w-64 flex-col border-r border-slate-200 bg-white text-slate-900 shadow-2xl">
            <div className="flex h-16 items-center justify-between border-b border-slate-200 px-4">
              <div className="flex items-center gap-2.5">
                <div className="flex h-8 w-8 items-center justify-center rounded-xl bg-[#F97316] text-white">
                  <Activity className="h-4 w-4" />
                </div>
                <span className="font-['Outfit'] text-lg font-extrabold text-slate-900">TRAFFIX</span>
              </div>
              <button onClick={() => setMobileOpen(false)} className="rounded-lg p-1 text-slate-500 hover:bg-slate-100 hover:text-slate-900">
                <X className="h-5 w-5" />
              </button>
            </div>
            {renderLinks()}
            <div className="border-t border-slate-200 p-4">
              <button
                onClick={logout}
                className="flex w-full items-center justify-center gap-2 rounded-xl border border-slate-200 bg-slate-50 py-2 text-sm font-bold text-slate-800 hover:bg-slate-100"
              >
                <LogOut className="h-4 w-4" /> Sign Out
              </button>
            </div>
          </aside>
        </div>
      )}

      {/* Main Content Area */}
      <div className="flex min-w-0 flex-1 flex-col">
        {/* Clean White Top Status & Live Notification Header */}
        <header className="sticky top-0 z-30 flex h-14 items-center justify-between border-b border-slate-200 bg-white px-4 shadow-sm lg:px-7">
          <div className="flex items-center gap-3">
            <button
              onClick={() => setMobileOpen(true)}
              className="rounded-lg p-1.5 text-slate-700 hover:bg-slate-100 lg:hidden"
            >
              <Menu className="h-5 w-5" />
            </button>
            <span className="font-['Outfit'] text-base font-extrabold tracking-tight text-slate-900 lg:hidden">
              TRAFFIX
            </span>
            <span
              className={`hidden items-center gap-1.5 rounded-full px-2.5 py-1 text-[11px] font-bold ring-1 sm:inline-flex ${
                wsConnected
                  ? 'bg-emerald-50 text-emerald-700 ring-emerald-200'
                  : 'bg-slate-100 text-slate-500 ring-slate-200'
              }`}
            >
              <Wifi className="h-3 w-3" />
              {wsConnected ? 'Real-Time VANET Stream Connected' : 'Connecting Stream...'}
            </span>
            {activeAccident && (
              <Link
                to="/simulation"
                className="inline-flex items-center gap-1.5 rounded-full bg-red-600 px-3 py-1 text-[11px] font-extrabold text-white shadow-sm hover:bg-red-700"
              >
                <AlertTriangle className="h-3.5 w-3.5" />
                LIVE ACCIDENT: {activeAccident.roadName}
              </Link>
            )}
          </div>

          <div className="relative flex items-center gap-2">
            <button
              onClick={() => {
                setNotifOpen((o) => !o);
                if (!notifOpen && unreadCount > 0) markAllNotificationsRead();
              }}
              title="Live VANET Notifications"
              className="relative rounded-xl border border-slate-200 bg-white p-2 text-slate-600 transition hover:border-orange-300 hover:bg-orange-50 hover:text-[#EA580C]"
            >
              <Bell className="h-4 w-4" />
              {unreadCount > 0 && (
                <span className="absolute -right-1 -top-1 flex h-4 min-w-[16px] items-center justify-center rounded-full bg-red-600 px-1 text-[10px] font-extrabold text-white">
                  {unreadCount > 9 ? '9+' : unreadCount}
                </span>
              )}
            </button>

            <button
              onClick={logout}
              title="Sign out"
              className="rounded-lg p-1.5 text-slate-500 hover:bg-slate-100 lg:hidden"
            >
              <LogOut className="h-4 w-4" />
            </button>

            {notifOpen && (
              <div className="absolute right-0 top-12 z-50 w-80 rounded-2xl border border-slate-200 bg-white p-3 shadow-xl sm:w-96">
                <div className="mb-2 flex items-center justify-between border-b border-slate-100 pb-2">
                  <span className="text-xs font-extrabold uppercase tracking-wide text-slate-800">
                    Live Alerts ({notifications.length})
                  </span>
                  <button
                    onClick={() => setNotifOpen(false)}
                    className="rounded p-0.5 text-slate-400 hover:bg-slate-100 hover:text-slate-700"
                  >
                    <X className="h-3.5 w-3.5" />
                  </button>
                </div>
                <div className="max-h-72 space-y-1.5 overflow-y-auto">
                  {notifications.map((n) => (
                    <div
                      key={n.id}
                      className={`rounded-xl border px-3 py-2 text-xs ${
                        n.severity === 'critical'
                          ? 'border-red-200 bg-red-50/70'
                          : n.severity === 'warning'
                          ? 'border-amber-200 bg-amber-50/70'
                          : n.severity === 'success'
                          ? 'border-emerald-200 bg-emerald-50/70'
                          : 'border-slate-200 bg-slate-50'
                      }`}
                    >
                      <div className="flex items-center justify-between gap-2">
                        <span className="font-bold text-slate-900">{n.title}</span>
                        <span className="shrink-0 font-mono text-[10px] text-slate-400">
                          {n.timestamp}
                        </span>
                      </div>
                      <div className="mt-0.5 text-[11px] text-slate-600">{n.detail}</div>
                    </div>
                  ))}
                  {notifications.length === 0 && (
                    <div className="py-6 text-center text-xs text-slate-400">
                      No live alerts yet. Trigger an accident or security scenario in the V2V Simulator.
                    </div>
                  )}
                </div>
              </div>
            )}
          </div>
        </header>

        <main className="flex-1 p-4 lg:p-7">
          <Outlet />
        </main>
      </div>
    </div>
  );
};
