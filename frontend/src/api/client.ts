import type {
  AuthUser,
  DashboardAnalytics,
  DatasetSamplesResponse,
  DatasetSummaryResponse,
  EmergencyVehicleRecord,
  EmergencyVerifyResponse,
  EvaluationBenchmarksResponse,
  HealthResponse,
  ModelInfoResponse,
  PoliceReportRecord,
  PredictionResponse,
  RouteRecommendResponse,
  RoutingNetworkResponse,
  SecurityReportResponse,
  TrustConfig,
  TrustRankingItem,
  VehicleRecord,
  VehicleTrustDetail,
  XaiExplanationResponse,
} from '../types/vanet';

const API_BASE =
  (import.meta.env.VITE_API_BASE_URL as string | undefined)?.replace(/\/+$/, '') ||
  '/api/v1';

const TOKEN_STORAGE_KEY = 'traffix_jwt_token';

export function getStoredToken(): string | null {
  return localStorage.getItem(TOKEN_STORAGE_KEY);
}

export function setStoredToken(token: string | null): void {
  if (token) {
    localStorage.setItem(TOKEN_STORAGE_KEY, token);
  } else {
    localStorage.removeItem(TOKEN_STORAGE_KEY);
  }
}

export class ApiError extends Error {
  status: number;
  detail: string;

  constructor(status: number, detail: string) {
    super(detail);
    this.status = status;
    this.detail = detail;
  }
}

async function request<T>(
  path: string,
  options: RequestInit = {},
  timeoutMs = 15000
): Promise<T> {
  const controller = new AbortController();
  const timer = window.setTimeout(() => controller.abort(), timeoutMs);

  const token = getStoredToken();
  const headers: Record<string, string> = {
    'Content-Type': 'application/json',
    ...(options.headers as Record<string, string> | undefined),
  };
  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }

  try {
    const res = await fetch(`${API_BASE}${path}`, {
      ...options,
      headers,
      signal: controller.signal,
    });
    if (!res.ok) {
      let detail = `Request failed (${res.status})`;
      try {
        const errBody = await res.json();
        if (typeof errBody?.detail === 'string') {
          detail = errBody.detail;
        } else if (Array.isArray(errBody?.detail)) {
          detail = errBody.detail
            .map((e: { msg?: string }) => e.msg || JSON.stringify(e))
            .join('; ');
        }
      } catch {
        // Keep status message
      }
      throw new ApiError(res.status, detail);
    }
    return (await res.json()) as T;
  } finally {
    window.clearTimeout(timer);
  }
}

export const vanetApi = {
  getHealth: () => request<HealthResponse>('/health', { method: 'GET' }, 4000),

  login: (identifier: string, password: string) =>
    request<AuthUser & { access_token: string; token_type: string }>('/auth/login', {
      method: 'POST',
      body: JSON.stringify(
        identifier.includes('@')
          ? { email: identifier, password }
          : { username: identifier, password }
      ),
    }),

  register: (payload: {
    email: string;
    full_name: string;
    password: string;
    role?: string;
  }) =>
    request<AuthUser & { access_token: string }>('/auth/register', {
      method: 'POST',
      body: JSON.stringify({ ...payload, role: payload.role ?? 'DRIVER' }),
    }),

  getMe: () =>
    request<{
      authenticated: boolean;
      username: string;
      email: string;
      full_name: string;
      role: 'ADMIN' | 'DRIVER';
    }>('/auth/me'),

  checkAdminAccess: () =>
    request<{ authorized: boolean; role: string }>('/auth/admin-check'),

  getDashboardAnalytics: () => request<DashboardAnalytics>('/analytics/dashboard'),
  getSecurityReport: () => request<SecurityReportResponse>('/reports/security'),

  getVehicles: () => request<VehicleRecord[]>('/vehicles/'),
  registerVehicle: (payload: VehicleRecord) =>
    request<{ message: string; vehicle: VehicleRecord }>('/vehicles/', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),

  getModelInfo: () => request<ModelInfoResponse>('/prediction/model-info'),
  getEvaluationBenchmarks: () =>
    request<EvaluationBenchmarksResponse>('/prediction/benchmarks'),
  getDatasetSummary: () => request<DatasetSummaryResponse>('/prediction/dataset/summary'),
  getDatasetSamples: (limit = 15, label = 'all', offset = 0) =>
    request<DatasetSamplesResponse>(
      `/prediction/dataset/samples?limit=${limit}&label=${encodeURIComponent(label)}&offset=${offset}`
    ),
  trainLocalModel: (maxRows = 100000) =>
    request<Record<string, unknown>>(
      '/prediction/dataset/train',
      {
        method: 'POST',
        body: JSON.stringify({ max_rows: maxRows, force_download: false }),
      },
      120000
    ),
  analyzePrediction: (payload: {
    vehicle_id: string;
    license_plate?: string;
    features: Record<string, number>;
  }) =>
    request<PredictionResponse>('/prediction/analyze', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  getPredictionHistory: (vehicleId?: string, limit = 30) =>
    request<PredictionResponse[]>(
      `/prediction/history?limit=${limit}${vehicleId ? `&vehicle_id=${encodeURIComponent(vehicleId)}` : ''}`
    ),

  getXaiHistory: (vehicleId?: string, limit = 30) =>
    request<XaiExplanationResponse[]>(
      `/xai/history?limit=${limit}${vehicleId ? `&vehicle_id=${encodeURIComponent(vehicleId)}` : ''}`
    ),
  getXaiExplanation: (predictionId: string) =>
    request<XaiExplanationResponse>(`/xai/explanation/${encodeURIComponent(predictionId)}`),

  getTrustConfig: () => request<TrustConfig>('/trust/config'),
  updateTrustConfig: (payload: Partial<TrustConfig>) =>
    request<{ message: string; config: TrustConfig }>('/trust/config', {
      method: 'PUT',
      body: JSON.stringify(payload),
    }),
  getTrustRanking: () => request<TrustRankingItem[]>('/trust/ranking'),
  getVehicleTrust: (vehicleId: string) =>
    request<VehicleTrustDetail>(`/trust/${encodeURIComponent(vehicleId)}`),

  getEmergencyVehicles: () => request<EmergencyVehicleRecord[]>('/emergency/vehicles'),
  registerEmergencyVehicle: (payload: {
    vehicle_id: string;
    vehicle_type: string;
    registration_number: string;
    operator_name: string;
  }) =>
    request<{
      message: string;
      vehicle: EmergencyVehicleRecord;
      signed_token: string;
      expires_at: string;
    }>('/emergency/register', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  issueEmergencyToken: (payload: {
    vehicle_id: string;
    emergency_type: string;
    ttl_seconds: number;
  }) =>
    request<{
      vehicle_id: string;
      emergency_type: string;
      signed_token: string;
      issuer: string;
      expires_at: string;
    }>('/emergency/issue-token', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  verifyEmergencyClaim: (payload: {
    vehicle_id: string;
    authorization_id: string;
    emergency_type: string;
    digital_identity?: string;
  }) =>
    request<EmergencyVerifyResponse>('/emergency/verify', {
      method: 'POST',
      body: JSON.stringify({
        digital_identity: 'DIGITAL_SIG_WEB_CLIENT',
        ...payload,
      }),
    }),

  getRoutingNetwork: () => request<RoutingNetworkResponse>('/routing/network'),
  recommendRoute: (payload: {
    vehicle_id: string;
    source: string;
    destination: string;
    vehicle_type: string;
    algorithm: 'astar' | 'dijkstra';
    blocked_roads: string[];
  }) =>
    request<RouteRecommendResponse>('/routing/recommend', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  reportRoutingAccident: (payload: {
    accident_id: string;
    severity: string;
    affected_roads: string[];
  }) =>
    request<{ message: string }>('/routing/accidents/', {
      method: 'POST',
      body: JSON.stringify({ location: { x: 0, y: 0 }, ...payload }),
    }),
  clearRoutingAccident: (accidentId: string) =>
    request<{ message: string }>(`/routing/accidents/${encodeURIComponent(accidentId)}`, {
      method: 'DELETE',
    }),

  getPoliceReports: () => request<PoliceReportRecord[]>('/simulation/police-reports'),
  updatePoliceReportStatus: (reportId: string, dispatchStatus: string, notes?: string) =>
    request<{ message: string; report: PoliceReportRecord }>(
      `/simulation/police-reports/${encodeURIComponent(reportId)}/status`,
      {
        method: 'PATCH',
        body: JSON.stringify({ dispatch_status: dispatchStatus, notes }),
      }
    ),
  postPoliceReport: (payload: {
    offender_id: string;
    offender_plate: string;
    misbehavior_type: string;
    gps_lat: number;
    gps_lng: number;
    road_name: string;
    area_name: string;
    evidence: string;
    dispatch_status?: string;
  }) =>
    request<{ message: string; report: PoliceReportRecord }>('/simulation/police-report', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  postSimulationAccident: (payload: {
    accident_id?: string;
    involved_vehicles: string[];
    involved_plates: string[];
    gps_lat: number;
    gps_lng: number;
    road_name: string;
    area_name: string;
    severity: string;
    notified_vehicles_count: number;
  }) =>
    request<{ message: string; accident?: { accident_id: string; affected_roads?: string[] } }>(
      '/simulation/accident-report',
      {
        method: 'POST',
        body: JSON.stringify(payload),
      }
    ),
  postV2VLog: (payload: {
    sender_id: string;
    sender_plate: string;
    receiver_id: string;
    distance_meters: number;
    sender_speed_kmh: number;
    gps_lat: number;
    gps_lng: number;
    message_type: string;
    payload_text: string;
  }) =>
    request<{ message: string }>('/simulation/v2v-log', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
};
