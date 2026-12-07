import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { Activity, AlertCircle, Lock, Mail, ShieldCheck, User } from 'lucide-react';
import { useAuth } from '../context/AuthContext';

export const LoginPage: React.FC = () => {
  const { login, registerDriver } = useAuth();
  const navigate = useNavigate();

  const [isSignUp, setIsSignUp] = useState(false);
  const [identifier, setIdentifier] = useState('admin@vanet.com');
  const [fullName, setFullName] = useState('');
  const [password, setPassword] = useState('securepassword123');
  const [error, setError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setSubmitting(true);
    try {
      if (isSignUp) {
        await registerDriver(identifier.trim(), fullName.trim() || 'Connected Driver', password);
        navigate('/simulation');
      } else {
        await login(identifier.trim(), password);
        navigate(identifier.toLowerCase().includes('driver') ? '/simulation' : '/dashboard');
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Authentication failed.');
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="flex min-h-screen items-center justify-center bg-gradient-to-br from-slate-50 via-white to-[#FFF7ED] p-4">
      <div className="w-full max-w-md space-y-6">
        <div className="text-center">
          <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-2xl bg-[#F97316] text-white shadow-md">
            <Activity className="h-6 w-6" />
          </div>
          <h1 className="mt-4 text-2xl font-extrabold tracking-tight text-slate-900">
            TRAFFIX VANET Platform
          </h1>
          <p className="mt-1 text-sm text-slate-500">
            AI-Enabled Misbehavior Detection, Dynamic Trust &amp; Smart Traffic Simulation
          </p>
        </div>

        <div className="card p-6">
          <div className="mb-5 grid grid-cols-2 rounded-lg bg-slate-100 p-1 text-sm font-semibold">
            <button
              type="button"
              onClick={() => {
                setIsSignUp(false);
                setError(null);
              }}
              className={`rounded-md py-2 transition ${
                !isSignUp ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-500'
              }`}
            >
              Sign In
            </button>
            <button
              type="button"
              onClick={() => {
                setIsSignUp(true);
                setIdentifier('');
                setPassword('');
                setError(null);
              }}
              className={`rounded-md py-2 transition ${
                isSignUp ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-500'
              }`}
            >
              Driver Sign Up
            </button>
          </div>

          {error && (
            <div className="mb-4 flex items-start gap-2 rounded-lg border border-red-200 bg-red-50 p-3 text-xs font-medium text-red-700">
              <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
              <span>{error}</span>
            </div>
          )}

          <form onSubmit={handleSubmit} className="space-y-4">
            {isSignUp && (
              <div>
                <label className="mb-1 block text-xs font-semibold text-slate-700">Full Name</label>
                <div className="relative">
                  <User className="pointer-events-none absolute left-3 top-2.5 h-4 w-4 text-slate-400" />
                  <input
                    type="text"
                    required
                    value={fullName}
                    onChange={(e) => setFullName(e.target.value)}
                    placeholder="e.g. Ali Khan"
                    className="w-full rounded-lg border border-slate-200 py-2 pl-9 pr-3 text-sm focus:border-[#F97316] focus:outline-none"
                  />
                </div>
              </div>
            )}

            <div>
              <label className="mb-1 block text-xs font-semibold text-slate-700">
                {isSignUp ? 'Email Address' : 'Username or Email'}
              </label>
              <div className="relative">
                <Mail className="pointer-events-none absolute left-3 top-2.5 h-4 w-4 text-slate-400" />
                <input
                  type={isSignUp ? 'email' : 'text'}
                  required
                  value={identifier}
                  onChange={(e) => setIdentifier(e.target.value)}
                  placeholder="admin@vanet.com"
                  className="w-full rounded-lg border border-slate-200 py-2 pl-9 pr-3 text-sm focus:border-[#F97316] focus:outline-none"
                />
              </div>
            </div>

            <div>
              <label className="mb-1 block text-xs font-semibold text-slate-700">Password</label>
              <div className="relative">
                <Lock className="pointer-events-none absolute left-3 top-2.5 h-4 w-4 text-slate-400" />
                <input
                  type="password"
                  required
                  minLength={isSignUp ? 6 : 1}
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  placeholder="••••••••"
                  className="w-full rounded-lg border border-slate-200 py-2 pl-9 pr-3 text-sm focus:border-[#F97316] focus:outline-none"
                />
              </div>
            </div>

            {isSignUp && (
              <div className="rounded-lg bg-slate-50 px-3 py-2 text-[11px] text-slate-600">
                Creates a <strong>Driver</strong> account with access to the V2V Simulator, Vehicle
                OBU, Nearby Radar, Hazard Alerts, Safe Route Planner, and Driver XAI.
              </div>
            )}

            <button type="submit" disabled={submitting} className="btn-primary w-full py-2.5">
              <ShieldCheck className="h-4 w-4" />
              {submitting
                ? 'Signing in...'
                : isSignUp
                ? 'Create Driver Account'
                : 'Sign In'}
            </button>
          </form>

          {!isSignUp && (
            <div className="mt-4 flex gap-2">
              <button
                type="button"
                onClick={() => {
                  setIdentifier('admin@vanet.com');
                  setPassword('securepassword123');
                }}
                className="btn-secondary flex-1 py-1.5 text-xs"
              >
                Fill Admin Demo
              </button>
              <button
                type="button"
                onClick={() => {
                  setIdentifier('driver@vanet.com');
                  setPassword('driverpass');
                }}
                className="btn-secondary flex-1 py-1.5 text-xs"
              >
                Fill Driver Demo
              </button>
            </div>
          )}

        </div>
      </div>
    </div>
  );
};
