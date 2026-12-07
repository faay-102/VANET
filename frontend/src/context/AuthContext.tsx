import React, { createContext, useCallback, useContext, useEffect, useState } from 'react';
import { ApiError, getStoredToken, setStoredToken, vanetApi } from '../api/client';
import type { AuthUser, HealthResponse } from '../types/vanet';

interface AuthContextValue {
  user: AuthUser | null;
  loading: boolean;
  backendOnline: boolean;
  health: HealthResponse | null;
  login: (identifier: string, password: string) => Promise<void>;
  registerDriver: (email: string, fullName: string, password: string) => Promise<void>;
  logout: () => void;
  refreshHealth: () => Promise<void>;
}

const AuthContext = createContext<AuthContextValue | null>(null);

export const AuthProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [user, setUser] = useState<AuthUser | null>(null);
  const [loading, setLoading] = useState(true);
  const [backendOnline, setBackendOnline] = useState(false);
  const [health, setHealth] = useState<HealthResponse | null>(null);

  const refreshHealth = useCallback(async () => {
    try {
      const h = await vanetApi.getHealth();
      setHealth(h);
      setBackendOnline(true);
    } catch {
      setHealth(null);
      setBackendOnline(false);
    }
  }, []);

  useEffect(() => {
    let active = true;
    (async () => {
      await refreshHealth();
      const token = getStoredToken();
      if (token) {
        try {
          const me = await vanetApi.getMe();
          if (active && me.authenticated) {
            setUser({
              username: me.username,
              email: me.email,
              full_name: me.full_name,
              role: me.role,
              access_token: token,
            });
          }
        } catch {
          setStoredToken(null);
        }
      }
      if (active) setLoading(false);
    })();
    const id = window.setInterval(refreshHealth, 15000);
    return () => {
      active = false;
      window.clearInterval(id);
    };
  }, [refreshHealth]);

  const login = useCallback(async (identifier: string, password: string) => {
    try {
      const res = await vanetApi.login(identifier, password);
      setStoredToken(res.access_token);
      setUser({
        username: res.username,
        email: res.email,
        full_name: res.full_name,
        role: res.role,
        access_token: res.access_token,
      });
      setBackendOnline(true);
    } catch (err) {
      if (err instanceof ApiError) {
        throw err;
      }
      setBackendOnline(false);
      throw new Error(
        'Cannot reach FastAPI backend at http://127.0.0.1:8000. Please start the FastAPI server first.'
      );
    }
  }, []);

  const registerDriver = useCallback(
    async (email: string, fullName: string, password: string) => {
      const res = await vanetApi.register({
        email,
        full_name: fullName,
        password,
        role: 'DRIVER',
      });
      setStoredToken(res.access_token);
      setUser({
        username: res.username,
        email: res.email,
        full_name: res.full_name,
        role: res.role,
        access_token: res.access_token,
      });
      setBackendOnline(true);
    },
    []
  );

  const logout = useCallback(() => {
    setStoredToken(null);
    setUser(null);
  }, []);

  return (
    <AuthContext.Provider
      value={{
        user,
        loading,
        backendOnline,
        health,
        login,
        registerDriver,
        logout,
        refreshHealth,
      }}
    >
      {children}
    </AuthContext.Provider>
  );
};

export function useAuth(): AuthContextValue {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth must be used inside AuthProvider');
  return ctx;
}

