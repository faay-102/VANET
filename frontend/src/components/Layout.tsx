import React, { useEffect, useRef, useState } from 'react';
import { Link, Outlet, useLocation } from 'react-router-dom';
import { ArrowLeft, Bell, LogOut, X } from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { useSimulation } from '../context/SimulationContext';
import { TraffixLogo } from './TraffixLogo';

const ROUTE_TITLES: Record<string, string> = {
  '/dashboard': 'Dashboard',
  '/simulation': 'V2V Simulator',
  '/ai-lab': 'AI Model Lab',
  '/xai': 'XAI Explanations',
  '/trust': 'Dynamic Trust',
  '/emergency-routing': 'Emergency & Routing',
  '/police': 'Police & Reports',
  '/driver': 'My Vehicle OBU',
  '/driver/nearby': 'Nearby Vehicles & Radar',
  '/driver/hazards': 'Hazards & Accidents',
  '/driver/xai': 'Driver AI & XAI',
  '/driver/history': 'Trip & Event History',
};

function getInitials(name: string): string {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return 'U';
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return `${parts[0][0]}${parts[parts.length - 1][0]}`.toUpperCase();
}

export const Layout: React.FC = () => {
  const { user, logout } = useAuth();
  const { notifications, unreadCount, markAllNotificationsRead } = useSimulation();
  const location = useLocation();

  const [menuOpen, setMenuOpen] = useState(false);
  const [notifOpen, setNotifOpen] = useState(false);
  const menuRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    const onDocClick = (e: MouseEvent) => {
      if (menuRef.current && !menuRef.current.contains(e.target as Node)) {
        setMenuOpen(false);
        setNotifOpen(false);
      }
    };
    document.addEventListener('mousedown', onDocClick);
    return () => document.removeEventListener('mousedown', onDocClick);
  }, []);

  const isDashboard = location.pathname === '/dashboard';
  const currentTitle =
    location.pathname === '/emergency-routing' && user?.role === 'DRIVER'
      ? 'Safe Route Planner'
      : location.pathname === '/driver' && user?.role === 'ADMIN'
      ? 'Driver OBU View'
      : ROUTE_TITLES[location.pathname] ?? 'TRAFFIX';

  const displayName = user?.full_name || user?.username || 'User';
  const initials = getInitials(displayName);

  return (
    <div className="flex min-h-screen flex-col text-slate-900">
      {/* Light Website Header — Shown Only on Dashboard */}
      {isDashboard && (
        <header className="relative z-40 w-full border-b border-slate-200/80 bg-white/95 shadow-sm backdrop-blur-md">
          <div className="mx-auto flex w-full max-w-[1440px] flex-wrap items-center justify-between gap-x-4 gap-y-2.5 px-4 py-3.5 sm:px-6 lg:grid lg:grid-cols-[1fr_auto_1fr] lg:px-8">
            {/* Left Corner: Custom SVG Logo */}
            <div className="flex items-center">
              <Link
                to="/dashboard"
                className="group inline-flex items-center rounded-2xl transition hover:opacity-95"
                title="TRAFFIX Dashboard"
              >
                <TraffixLogo className="h-10 w-10 shrink-0 drop-shadow-sm transition-transform duration-200 group-hover:scale-105 sm:h-11 sm:w-11" />
              </Link>
            </div>

            {/* Center: Prominent 2-Color Website Name */}
            <div className="flex min-w-0 justify-center text-center">
              <Link to="/dashboard" className="leading-none">
                <div className="font-['Outfit'] text-2xl font-black tracking-tight text-slate-900 sm:text-3xl">
                  TRAFF<span className="text-[#F97316]">IX</span>
                </div>
                <div className="mt-1 hidden text-[11px] font-medium tracking-wide text-slate-500 md:block">
                  AI-Enabled VANET &amp; Smart Traffic Platform
                </div>
              </Link>
            </div>

            {/* Right Corner: Notifications Bell + Profile Avatar */}
            <div ref={menuRef} className="relative flex items-center justify-end gap-2.5">
              <button
                type="button"
                onClick={() => {
                  setMenuOpen(false);
                  setNotifOpen((o) => {
                    if (!o && unreadCount > 0) markAllNotificationsRead();
                    return !o;
                  });
                }}
                title="Notifications"
                aria-label="Notifications"
                className="relative inline-flex h-10 w-10 items-center justify-center rounded-full border border-slate-200/90 bg-white text-slate-600 shadow-sm transition hover:border-orange-300 hover:bg-orange-50 hover:text-[#EA580C]"
              >
                <Bell className="h-4 w-4" />
                {unreadCount > 0 && (
                  <span className="absolute -right-0.5 -top-0.5 flex h-4 min-w-[16px] items-center justify-center rounded-full bg-red-600 px-1 text-[10px] font-extrabold text-white ring-2 ring-white">
                    {unreadCount > 9 ? '9+' : unreadCount}
                  </span>
                )}
              </button>

              <button
                type="button"
                onClick={() => {
                  setNotifOpen(false);
                  setMenuOpen((o) => !o);
                }}
                title={displayName}
                aria-label="Open account menu"
                className="group relative flex h-11 w-11 items-center justify-center overflow-hidden rounded-full bg-gradient-to-br from-[#1E293B] to-[#0F172A] text-sm font-extrabold text-white shadow-sm ring-2 ring-slate-200 transition-all hover:ring-[#F97316] focus:outline-none focus:ring-2 focus:ring-[#F97316]"
              >
                <span className="font-['Outfit'] tracking-wide">{initials}</span>
              </button>

              {notifOpen && (
                <div className="absolute right-0 top-14 z-50 w-[min(22rem,calc(100vw-2rem))] rounded-2xl border border-slate-200 bg-white p-3.5 shadow-2xl">
                  <div className="mb-2.5 flex items-center justify-between border-b border-slate-100 pb-2">
                    <span className="text-xs font-extrabold uppercase tracking-wide text-slate-800">
                      Live Alerts ({notifications.length})
                    </span>
                    <button
                      type="button"
                      onClick={() => setNotifOpen(false)}
                      className="rounded-lg p-1 text-slate-400 hover:bg-slate-100 hover:text-slate-700"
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

              {menuOpen && (
                <div className="absolute right-0 top-14 z-50 w-60 overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-2xl">
                  <div className="flex items-center gap-3 border-b border-slate-100 bg-slate-50/70 px-4 py-3">
                    <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-gradient-to-br from-[#1E293B] to-[#0F172A] text-xs font-extrabold text-white ring-2 ring-white shadow-sm">
                      <span>{initials}</span>
                    </div>
                    <div className="min-w-0">
                      <div className="truncate text-sm font-bold text-slate-900">{displayName}</div>
                      <div className="truncate text-[11px] text-slate-500">{user?.email || user?.username}</div>
                      <span className="mt-1 inline-block rounded bg-orange-50 px-1.5 py-0.5 text-[10px] font-bold uppercase tracking-wide text-[#EA580C] ring-1 ring-orange-200">
                        {user?.role}
                      </span>
                    </div>
                  </div>

                  <div className="p-1.5">
                    <button
                      type="button"
                      onClick={() => {
                        setMenuOpen(false);
                        logout();
                      }}
                      className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2.5 text-left text-xs font-bold text-rose-600 transition hover:bg-rose-50"
                    >
                      <LogOut className="h-4 w-4" />
                      Sign Out
                    </button>
                  </div>
                </div>
              )}
            </div>
          </div>
        </header>
      )}

      {/* Responsive Main Content Container */}
      <main className="mx-auto w-full max-w-[1440px] flex-1 px-4 py-5 sm:px-6 lg:px-8 lg:py-7">
        {!isDashboard && (
          <div className="mb-5 flex items-center gap-3">
            <Link
              to="/dashboard"
              aria-label="Back to Dashboard"
              title="Back to Dashboard"
              className="inline-flex h-10 w-10 shrink-0 items-center justify-center rounded-full border border-slate-200 bg-white text-slate-700 shadow-sm transition-all hover:-translate-x-0.5 hover:border-[#F97316] hover:bg-orange-50 hover:text-[#EA580C]"
            >
              <ArrowLeft className="h-5 w-5" />
            </Link>
            <span className="text-xs font-semibold text-slate-400">
              Dashboard <span className="mx-1.5 text-slate-300">/</span>
              <span className="font-bold text-slate-700">{currentTitle}</span>
            </span>
          </div>
        )}

        <Outlet />
      </main>
    </div>
  );
};
