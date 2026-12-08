export type UserRole = 'ADMIN' | 'DRIVER';

export interface AuthUser {
  username: string;
  email: string;
  full_name: string;
  role: UserRole;
  access_token?: string;
}

export interface HealthResponse {
  status: string;
  database: string;
  persisted_counts: Record<string, number>;
}

export interface DashboardAnalytics {
  city: string;
  total_vehicles: number;
  malicious_vehicles: number;
  suspicious_vehicles: number;
  trusted_vehicles: number;
  emergency_vehicles: number;
  active_alerts: number;
  police_dispatches: number;
  network_attack_broadcasts: number;
  v2v_exchanges_logged: number;
}

export interface VehicleRecord {
  vehicle_id: string;
  vehicle_type: string;
  location: { x: number; y: number };
  speed: number;
  direction: number;
  status: string;
  trust_score?: number;
  license_plate?: string;
}

export interface VerifiedMetrics {
  Accuracy: string;
  Precision: string;
  Recall: string;
  'F1-Score': string;
  'ROC-AUC': string;
  train_samples: number;
  test_samples: number;
  total_dataset_rows: number;
  train_time_sec: number;
  inference_ms_per_sample: number;
  confusion_matrix: { tn: number; fp: number; fn: number; tp: number };
}

export interface ModelInfoResponse {
  model_class: string;
  n_features_expected: number;
  feature_order: string[];
  preprocessing: string;
  scaler_loaded: boolean;
  treeshap_ready: boolean;
  lime_ready: boolean;
  dataset_loaded: boolean;
  metrics_verified: boolean;
  metrics_fresh: boolean;
  metrics_stale_reason: string | null;
  verified_metrics: VerifiedMetrics | null;
  metrics_note: string;
  disclaimer: string;
}

export interface DatasetSummaryResponse {
  loaded: boolean;
  dataset_name: string;
  total_rows: number;
  normal_rows: number;
  malicious_rows: number;
  attack_ratio_pct: number;
  feature_count: number;
  feature_columns: string[];
}

export interface DatasetSampleRow {
  row_index: number;
  ground_truth: 'Normal' | 'Malicious';
  is_malicious: number;
  vehicle_id: string;
  summary: string;
  features: Record<string, number>;
}

export interface DatasetSamplesResponse {
  total_rows: number;
  matching_rows: number;
  offset: number;
  limit: number;
  label_filter: string;
  samples: DatasetSampleRow[];
}

export interface PredictionResponse {
  prediction_id: string;
  vehicle_id: string;
  license_plate: string;
  prediction: string;
  risk_class: 'Normal' | 'Suspicious' | 'Malicious';
  attack_type: string;
  confidence: number;
  malicious_probability: number;
  model_used: string;
  timestamp: string;
  explanation: string | null;
  disclaimer: string;
  trust_score_before: number | null;
  trust_score: number | null;
  trust_delta: number | null;
  trust_status: string | null;
  is_ood: boolean;
  ood_features: string[];
  shap_features: Record<string, number>;
  lime_features: Record<string, number>;
}

export interface XaiExplanationResponse {
  prediction_id: string;
  vehicle_id: string;
  license_plate: string;
  prediction: string;
  risk_class: string;
  attack_type: string;
  confidence: number;
  timestamp: string;
  is_ood: boolean;
  ood_features: string[];
  shap_features: Record<string, number>;
  lime_features: Record<string, number>;
  human_explanation: string;
  disclaimer: string;
}

export interface TrustFactors {
  direct_observation: number;
  historical_behavior: number;
  communication_consistency: number;
  xai_confidence: number;
}

export interface TrustConfig {
  weight_direct: number;
  weight_history: number;
  weight_communication: number;
  weight_xai: number;
  trusted_threshold: number;
  suspicious_threshold: number;
  decay_half_life_seconds: number;
  recovery_rate: number;
  max_single_uncertain_drop: number;
}

export interface TrustRankingItem {
  vehicle_id: string;
  trust_score: number;
  previous_score: number;
  delta: number;
  trust_status: 'Trusted' | 'Suspicious' | 'Untrusted';
  reason: string;
  factors: TrustFactors;
  weights: TrustFactors;
  time_decay_factor: number;
}

export interface VehicleTrustDetail extends TrustRankingItem {
  history?: number[];
  trust_history?: number[];
  audit_log?: Array<{
    timestamp: string;
    previous_score: number;
    current_score: number;
    delta: number;
    reason: string;
    attack_type?: string;
    risk_class?: string;
  }>;
}

export interface EmergencyVehicleRecord {
  vehicle_id: string;
  vehicle_type: string;
  authorization_id: string;
  registration_number: string;
  operator_name: string;
  status: string;
  credential_issuer?: string;
  credential_expires_at?: string;
}

export interface EmergencyVerifyResponse {
  vehicle_id: string;
  emergency_type?: string;
  is_authenticated: boolean;
  status: string;
  verification_result?: string;
  reason: string;
  priority_granted?: boolean;
  trust_score?: number;
}

export interface RoutingNode {
  id: string;
  name: string;
  short_name: string;
  lat: number;
  lng: number;
  kind: string;
}

export interface RoutingEdge {
  from: string;
  to: string;
  road_id: string;
  road_name: string;
  distance_km: number;
  speed_limit: number;
  traffic_density: number;
  is_blocked: boolean;
}

export interface RoutingNetworkResponse {
  city: string;
  nodes: RoutingNode[];
  edges: RoutingEdge[];
  active_accidents: Array<{
    accident_id: string;
    severity: string;
    affected_roads: string[];
  }>;
}

export interface RouteAlternative {
  path: string[];
  path_names: string[];
  distance_km: number;
  eta_min: number;
  cost: number;
  avg_congestion: number;
  note: string;
}

export interface RouteRecommendResponse {
  city: string;
  algorithm_used: string;
  recommended_route: string[];
  recommended_route_names: string[];
  distance_km: number;
  alternative_route: string[];
  alternative_route_names: string[];
  alternative_distance_km: number;
  alternative_eta: number;
  alternatives: RouteAlternative[];
  eta: number;
  reason: string;
  blocked_roads: string[];
  comparison?: Record<string, unknown>;
}

export interface SecurityReportResponse {
  city: string;
  malicious_vehicle_count: number;
  attack_distribution: Record<string, number>;
  trust_statistics: {
    average_trust_score: number;
    total_evaluated_vehicles: number;
  };
  emergency_events: EmergencyVehicleRecord[];
  police_reports_count: number;
  v2v_logs_count: number;
}

export interface PoliceReportRecord {
  report_id: string;
  offender_id: string;
  offender_plate: string;
  misbehavior_type: string;
  road_name: string;
  area_name: string;
  evidence: string;
  assigned_unit: string;
  dispatch_status: string;
  timestamp: string;
}

export type SimMode = 'prevention' | 'emergency';
export type VehicleRole = 'civilian' | 'autonomous' | 'rogue' | 'violator' | 'police' | 'ambulance';

export interface SimVehicle {
  id: string;
  plate: string;
  role: VehicleRole;
  x: number;
  y: number;
  vx: number;
  vy: number;
  headingRad: number;
  speedKmh: number;
  cruiseKmh: number;
  trustScore: number;
  trustFactors: TrustFactors;
  riskLevel: 'SAFE' | 'LOW' | 'MEDIUM' | 'HIGH';
  safetyAction: string;
  ttcSec: number | null;
  connectedPeerIds: string[];
  peerDistances: Record<string, number>;
  isCrashed: boolean;
  isAttacking: boolean;
  attackType: string | null;
  isRerouting: boolean;
  routeWaypoints: Array<{ x: number; y: number }>;
  waypointIdx: number;
  sentCount: number;
  receivedCount: number;
  color: string;
  isBraking: boolean;
  trail: Array<{ x: number; y: number }>;
}

export interface BroadcastWave {
  id: string;
  x: number;
  y: number;
  radius: number;
  maxRadius: number;
  color: string;
  label: string;
}

export interface ActiveV2VLink {
  fromId: string;
  toId: string;
  fromX: number;
  fromY: number;
  toX: number;
  toY: number;
  distanceMeters: number;
  riskLevel: 'SAFE' | 'LOW' | 'MEDIUM' | 'HIGH';
  ttcSec: number | null;
  isApproaching: boolean;
}

export interface SimLogEntry {
  id: string;
  elapsedSec: number;
  category: 'V2V' | 'ALERT' | 'ACTION' | 'POLICE' | 'RESCUE';
  severity: 'info' | 'warning' | 'critical' | 'success';
  title: string;
  detail: string;
  senderId?: string;
  receiverId?: string;
  distanceMeters?: number;
}

export interface SimAccident {
  id: string;
  elapsedSec: number;
  involvedIds: string[];
  involvedPlates: string[];
  roadName: string;
  x: number;
  y: number;
  severity: string;
  policeDispatched: boolean;
  rescueDispatched: boolean;
  blockageRemainingSec: number;
  cleared: boolean;
}

export interface EvaluationBenchmarkModel {
  model: string;
  accuracy: number;
  precision: number;
  recall: number;
  f1: number;
  roc_auc: number;
  fpr: number;
  fit_eval_sec: number;
}

export interface EvaluationBenchmarksResponse {
  available: boolean;
  baselines: EvaluationBenchmarkModel[];
  confusion_matrix: {
    tp: number;
    tn: number;
    fp: number;
    fn: number;
    accuracy: number;
    precision: number;
    recall: number;
    f1: number;
    roc_auc: number;
  } | null;
  per_class_recall: Array<{
    class_id: string;
    name: string;
    samples: number;
    recall: number;
  }>;
}

export interface EmergencyLifecycleState {
  stage: number;
  label: string;
  violatorPlate: string;
  affectedPlate: string;
  policeStatus: string;
  rescueStatus: string;
  blockageRemainingSec: number;
  greenWaveActive: boolean;
  roadCleared: boolean;
}
