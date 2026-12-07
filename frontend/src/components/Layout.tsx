import React, { useState } from 'react';
import { NavLink, Outlet } from 'react-router-dom';
import {
  Activity,
  AlertTriangle,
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
  X,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';

export const Layout: React.FC = () => {
  const { user, logout } = useAuth();
  const [mobileOpen, setMobileOpen] = useState(false);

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
                  : 'text-slate-300 hover:bg-slate-800/90 hover:text-white'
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
      {/* Executive Dark Slate Charcoal Sidebar (Desktop) */}
      <aside className="hidden w-64 shrink-0 flex-col border-r border-slate-800 bg-gradient-to-b from-[#1E293B] to-[#0F172A] text-white shadow-xl lg:flex">
        <div className="flex h-16 items-center gap-3 border-b border-slate-800 px-5">
          <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-[#F97316] text-white shadow-sm shadow-orange-500/30">
            <Activity className="h-5 w-5" />
          </div>
          <div>
            <div className="font-['Outfit'] text-lg font-extrabold tracking-tight text-white">
              TRAFFIX
            </div>
            <div className="text-[11px] font-medium text-slate-400">Smart VANET Platform</div>
          </div>
        </div>

        {renderLinks()}

        {/* Clean Dark Slate User Footer */}
        <div className="border-t border-slate-800 p-4">
          <div className="flex items-center justify-between gap-2 rounded-xl border border-slate-700/60 bg-slate-800/70 px-3 py-2.5">
            <div className="min-w-0">
              <div className="truncate text-sm font-bold text-white">
                {user?.full_name || user?.username}
              </div>
              <div className="mt-0.5 flex items-center gap-1.5 text-[10px] font-semibold">
                <span className="rounded bg-orange-500/20 px-1.5 py-0.5 uppercase tracking-wide text-orange-300 ring-1 ring-orange-500/30">
                  {user?.role}
                </span>
              </div>
            </div>
            <button
              onClick={logout}
              title="Sign out"
              className="rounded-lg p-2 text-slate-400 transition hover:bg-slate-700 hover:text-white"
            >
              <LogOut className="h-4 w-4" />
            </button>
          </div>
        </div>
      </aside>

      {/* Mobile Drawer */}
      {mobileOpen && (
        <div className="fixed inset-0 z-50 flex lg:hidden">
          <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm" onClick={() => setMobileOpen(false)} />
          <aside className="relative z-10 flex w-64 flex-col bg-gradient-to-b from-[#1E293B] to-[#0F172A] text-white shadow-2xl">
            <div className="flex h-16 items-center justify-between border-b border-slate-800 px-4">
              <span className="font-['Outfit'] text-lg font-extrabold text-white">TRAFFIX</span>
              <button onClick={() => setMobileOpen(false)} className="rounded-lg p-1 text-slate-400 hover:bg-slate-800 hover:text-white">
                <X className="h-5 w-5" />
              </button>
            </div>
            {renderLinks()}
            <div className="border-t border-slate-800 p-4">
              <button
                onClick={logout}
                className="flex w-full items-center justify-center gap-2 rounded-xl bg-slate-800 py-2 text-sm font-bold text-white hover:bg-slate-700"
              >
                <LogOut className="h-4 w-4" /> Sign Out
              </button>
            </div>
          </aside>
        </div>
      )}

      {/* Main Content Area */}
      <div className="flex min-w-0 flex-1 flex-col">
        {/* Clean White Mobile-Only Top Bar */}
        <div className="sticky top-0 z-30 flex h-14 items-center justify-between border-b border-slate-200 bg-white px-4 shadow-sm lg:hidden">
          <button
            onClick={() => setMobileOpen(true)}
            className="rounded-lg p-1.5 text-slate-700 hover:bg-slate-100"
          >
            <Menu className="h-5 w-5" />
          </button>
          <span className="font-['Outfit'] text-base font-extrabold tracking-tight text-slate-900">
            TRAFFIX
          </span>
          <button onClick={logout} className="rounded-lg p-1.5 text-slate-500 hover:bg-slate-100">
            <LogOut className="h-4 w-4" />
          </button>
        </div>

        <main className="flex-1 p-4 lg:p-7">
          <Outlet />
        </main>
      </div>
    </div>
  );
};
