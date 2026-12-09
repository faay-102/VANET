import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { AlertCircle, Lock, Mail, ShieldCheck } from 'lucide-react';
import { TraffixLogo } from '../components/TraffixLogo';
import { useAuth } from '../context/AuthContext';

export const LoginPage: React.FC = () => {
  const { login } = useAuth();
  const navigate = useNavigate();

  const [identifier, setIdentifier] = useState('admin@vanet.com');
  const [password, setPassword] = useState('securepassword123');
  const [error, setError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setSubmitting(true);
    try {
      await login(identifier.trim(), password);
      navigate('/dashboard');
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
          <TraffixLogo className="mx-auto h-16 w-16 drop-shadow-md" />
          <h1 className="mt-4 font-['Outfit'] text-3xl font-black tracking-tight text-slate-900">
            TRAFF<span className="text-[#F97316]">IX</span>
          </h1>
        </div>

        <div className="card p-6">
          <h2 className="mb-5 text-center font-['Outfit'] text-lg font-extrabold text-[#EA580C]">
            Sign In
          </h2>

          {error && (
            <div className="mb-4 flex items-start gap-2 rounded-lg border border-red-200 bg-red-50 p-3 text-xs font-medium text-red-700">
              <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
              <span>{error}</span>
            </div>
          )}

          <form onSubmit={handleSubmit} className="space-y-4">
            <div>
              <label className="mb-1 block text-xs font-semibold text-slate-700">
                Username or Email
              </label>
              <div className="relative">
                <Mail className="pointer-events-none absolute left-3 top-2.5 h-4 w-4 text-slate-400" />
                <input
                  type="text"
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
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  placeholder="••••••••"
                  className="w-full rounded-lg border border-slate-200 py-2 pl-9 pr-3 text-sm focus:border-[#F97316] focus:outline-none"
                />
              </div>
            </div>

            <button type="submit" disabled={submitting} className="btn-primary w-full py-2.5">
              <ShieldCheck className="h-4 w-4" />
              {submitting ? 'Signing in...' : 'Sign In'}
            </button>
          </form>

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
        </div>
      </div>
    </div>
  );
};
