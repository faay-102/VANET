import React from 'react';
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { Layout } from './components/Layout';
import { AuthProvider, useAuth } from './context/AuthContext';
import { SimulationProvider } from './context/SimulationContext';
import { AiModelLabPage } from './pages/AiModelLabPage';
import { DashboardPage } from './pages/DashboardPage';
import { DriverCockpitPage } from './pages/DriverCockpitPage';
import { DriverHazardsPage } from './pages/DriverHazardsPage';
import { DriverHistoryPage } from './pages/DriverHistoryPage';
import { DriverNearbyPage } from './pages/DriverNearbyPage';
import { DriverXaiPage } from './pages/DriverXaiPage';
import { EmergencyRoutingPage } from './pages/EmergencyRoutingPage';
import { LoginPage } from './pages/LoginPage';
import { PoliceCommandPage } from './pages/PoliceCommandPage';
import { SimulationPage } from './pages/SimulationPage';
import { TrustManagementPage } from './pages/TrustManagementPage';
import { XaiCenterPage } from './pages/XaiCenterPage';

const RequireAuth: React.FC<{ children: React.ReactNode; adminOnly?: boolean }> = ({
  children,
  adminOnly = false,
}) => {
  const { user, loading } = useAuth();
  if (loading) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-slate-50 text-sm font-semibold text-slate-500">
        Verifying session...
      </div>
    );
  }
  if (!user) return <Navigate to="/login" replace />;
  if (adminOnly && user.role !== 'ADMIN') return <Navigate to="/simulation" replace />;
  return <>{children}</>;
};

const HomeRedirect: React.FC = () => {
  const { user } = useAuth();
  if (!user) return <Navigate to="/login" replace />;
  return <Navigate to={user.role === 'ADMIN' ? '/dashboard' : '/simulation'} replace />;
};

export const App: React.FC = () => {
  return (
    <BrowserRouter>
      <AuthProvider>
        <SimulationProvider>
          <Routes>
            <Route path="/login" element={<LoginPage />} />
            <Route
              element={
                <RequireAuth>
                  <Layout />
                </RequireAuth>
              }
            >
              <Route path="/" element={<HomeRedirect />} />
              <Route
                path="/dashboard"
                element={
                  <RequireAuth adminOnly>
                    <DashboardPage />
                  </RequireAuth>
                }
              />
              <Route
                path="/ai-lab"
                element={
                  <RequireAuth adminOnly>
                    <AiModelLabPage />
                  </RequireAuth>
                }
              />
              <Route
                path="/xai"
                element={
                  <RequireAuth adminOnly>
                    <XaiCenterPage />
                  </RequireAuth>
                }
              />
              <Route
                path="/trust"
                element={
                  <RequireAuth adminOnly>
                    <TrustManagementPage />
                  </RequireAuth>
                }
              />
              <Route path="/emergency-routing" element={<EmergencyRoutingPage />} />
              <Route
                path="/police"
                element={
                  <RequireAuth adminOnly>
                    <PoliceCommandPage />
                  </RequireAuth>
                }
              />
              <Route path="/simulation" element={<SimulationPage />} />
              <Route path="/driver" element={<DriverCockpitPage />} />
              <Route path="/driver/nearby" element={<DriverNearbyPage />} />
              <Route path="/driver/hazards" element={<DriverHazardsPage />} />
              <Route path="/driver/xai" element={<DriverXaiPage />} />
              <Route path="/driver/history" element={<DriverHistoryPage />} />
            </Route>
            <Route path="*" element={<Navigate to="/" replace />} />
          </Routes>
        </SimulationProvider>
      </AuthProvider>
    </BrowserRouter>
  );
};

export default App;

