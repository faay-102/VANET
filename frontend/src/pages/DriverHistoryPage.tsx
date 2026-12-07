import React, { useState } from 'react';
import { Clock, Search } from 'lucide-react';
import { useSimulation } from '../context/SimulationContext';

function fmtClock(sec: number): string {
  const m = Math.floor(sec / 60).toString().padStart(2, '0');
  const s = Math.floor(sec % 60).toString().padStart(2, '0');
  return `${m}:${s}`;
}

export const DriverHistoryPage: React.FC = () => {
  const { logs, selectedVehicle, vehicles, selectedVehicleId, setSelectedVehicleId } =
    useSimulation();
  const [category, setCategory] = useState<'ALL' | 'V2V' | 'ALERT' | 'ACTION'>('ALL');
  const [query, setQuery] = useState('');
  const [onlySelected, setOnlySelected] = useState(false);

  const filtered = logs.filter((l) => {
    if (onlySelected && l.senderId !== selectedVehicle.id && l.receiverId !== selectedVehicle.id) {
      return false;
    }
    if (category === 'V2V' && l.category !== 'V2V') return false;
    if (
      category === 'ALERT' &&
      l.category !== 'ALERT' &&
      l.category !== 'POLICE' &&
      l.category !== 'RESCUE'
    ) {
      return false;
    }
    if (category === 'ACTION' && l.category !== 'ACTION') return false;
    if (query.trim()) {
      const q = query.toLowerCase();
      return (
        l.title.toLowerCase().includes(q) || l.detail.toLowerCase().includes(q)
      );
    }
    return true;
  });

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-extrabold text-slate-900">
            Trip &amp; V2V Event History
          </h1>
          <p className="text-sm text-slate-500">
            Dynamically populated from live 20 Hz simulation events (zero static demo entries)
          </p>
        </div>

        <select
          value={selectedVehicleId}
          onChange={(e) => setSelectedVehicleId(e.target.value)}
          className="rounded-lg border border-slate-200 bg-white px-3 py-1.5 text-sm font-semibold"
        >
          {vehicles.map((v) => (
            <option key={v.id} value={v.id}>
              {v.id} ({v.plate})
            </option>
          ))}
        </select>
      </div>

      <div className="card space-y-4 p-5">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex flex-wrap items-center gap-1.5">
            {(['ALL', 'V2V', 'ALERT', 'ACTION'] as const).map((cat) => (
              <button
                key={cat}
                onClick={() => setCategory(cat)}
                className={`rounded-full px-3 py-1 text-xs font-bold transition ${
                  category === cat
                    ? 'bg-[#F97316] text-white'
                    : 'bg-slate-100 text-slate-600 hover:bg-slate-200'
                }`}
              >
                {cat}
              </button>
            ))}
            <label className="ml-2 flex items-center gap-1.5 text-xs font-semibold text-slate-600">
              <input
                type="checkbox"
                checked={onlySelected}
                onChange={(e) => setOnlySelected(e.target.checked)}
                className="accent-[#F97316]"
              />
              Only {selectedVehicle.id}
            </label>
          </div>

          <div className="relative w-full sm:w-64">
            <Search className="pointer-events-none absolute left-3 top-2.5 h-4 w-4 text-slate-400" />
            <input
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Search events..."
              className="w-full rounded-lg border border-slate-200 py-1.5 pl-9 pr-3 text-xs focus:border-[#F97316] focus:outline-none"
            />
          </div>
        </div>

        <div className="max-h-[500px] space-y-2 overflow-y-auto pr-1">
          {filtered.map((entry) => (
            <div
              key={entry.id}
              className="flex items-start justify-between gap-3 rounded-xl border border-slate-200 bg-slate-50/70 px-4 py-3 text-xs"
            >
              <div>
                <div className="flex items-center gap-2">
                  <span
                    className={
                      entry.severity === 'critical'
                        ? 'badge-red'
                        : entry.severity === 'warning'
                        ? 'badge-amber'
                        : entry.severity === 'success'
                        ? 'badge-emerald'
                        : 'badge-slate'
                    }
                  >
                    {entry.category}
                  </span>
                  <span className="font-bold text-slate-900">{entry.title}</span>
                </div>
                <p className="mt-1 text-slate-600">{entry.detail}</p>
              </div>
              <span className="flex shrink-0 items-center gap-1 font-mono text-[11px] text-slate-400">
                <Clock className="h-3 w-3" /> {fmtClock(entry.elapsedSec)}
              </span>
            </div>
          ))}
          {filtered.length === 0 && (
            <div className="py-10 text-center text-xs text-slate-400">
              No matching simulation events yet. Let the live simulator run to populate your trip log.
            </div>
          )}
        </div>
      </div>
    </div>
  );
};
