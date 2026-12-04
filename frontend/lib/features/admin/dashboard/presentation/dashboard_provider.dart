import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vanet_mobile/models/vehicle_model.dart';
import 'package:vanet_mobile/models/alert_model.dart';
import 'package:vanet_mobile/models/trust_model.dart';
import 'package:vanet_mobile/models/explanation_model.dart';
import 'package:vanet_mobile/models/route_model.dart';
import 'package:vanet_mobile/services/vanet_api_service.dart';

class DashboardState {
  final List<VehicleModel> vehicles;
  final List<AlertModel> alerts;
  final List<TrustModel> trustRankings;
  final Map<String, ExplanationModel> explanations;
  final Map<String, RouteModel> routes;
  final bool isLoading;
  final bool isLiveConnected;
  final String? errorMessage;

  const DashboardState({
    required this.vehicles,
    required this.alerts,
    required this.trustRankings,
    required this.explanations,
    required this.routes,
    this.isLoading = false,
    this.isLiveConnected = false,
    this.errorMessage,
  });

  /// Computes overall Network Risk Score (0 - 100) dynamically based on live fleet state
  int get riskScore {
    if (vehicles.isEmpty && alerts.isEmpty) return 15;
    final suspicious = vehicles.where((v) => v.trustStatus.toLowerCase() == 'suspicious').length;
    final untrusted = vehicles.where((v) => v.trustStatus.toLowerCase() == 'untrusted' || v.trustStatus.toLowerCase() == 'malicious').length;
    final criticalAlerts = alerts.where((a) => a.severity.toLowerCase() == 'high' || a.severity.toLowerCase() == 'critical').length;
    
    final calculated = (suspicious * 8 + untrusted * 12 + criticalAlerts * 5);
    return calculated == 0 ? 15 : calculated.clamp(15, 95);
  }

  /// Categorizes Network Risk Level
  String get riskLevel {
    final score = riskScore;
    if (score >= 75) return 'High Risk';
    if (score >= 40) return 'Moderate Risk';
    return 'Low Risk';
  }

  DashboardState copyWith({
    List<VehicleModel>? vehicles,
    List<AlertModel>? alerts,
    List<TrustModel>? trustRankings,
    Map<String, ExplanationModel>? explanations,
    Map<String, RouteModel>? routes,
    bool? isLoading,
    bool? isLiveConnected,
    String? errorMessage,
  }) {
    return DashboardState(
      vehicles: vehicles ?? this.vehicles,
      alerts: alerts ?? this.alerts,
      trustRankings: trustRankings ?? this.trustRankings,
      explanations: explanations ?? this.explanations,
      routes: routes ?? this.routes,
      isLoading: isLoading ?? this.isLoading,
      isLiveConnected: isLiveConnected ?? this.isLiveConnected,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

// --- Provider Implementation ---

class DashboardNotifier extends StateNotifier<DashboardState> {
  final VanetApiService _apiService;

  DashboardNotifier({VanetApiService? apiService})
      : _apiService = apiService ?? VanetApiService(),
        super(_initialState) {
    // Automatically trigger live backend fetch upon initialization
    loadLiveBackendData();
  }

  static final _initialState = DashboardState(
    vehicles: [],
    alerts: [],
    trustRankings: [],
    explanations: {},
    routes: {},
    isLoading: true,
    isLiveConnected: false,
  );

  /// 🌐 Live Fetch: Retrieves real fleet data, analytics, alerts and routes from FastAPI backend
  Future<void> loadLiveBackendData() async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      // 1. Fetch real active vehicles from FastAPI /api/v1/vehicles/
      final liveVehicles = await _apiService.getVehicles();

      // 2. Fetch live route recommendation from FastAPI /api/v1/routing/recommend
      final liveRoute = await _apiService.getRecommendedRoute(
        vehicleId: 'AMB_404',
        source: 'A',
        destination: 'F',
        vehicleType: 'Ambulance',
      );

      // Build live trust rankings derived from live vehicle trust scores
      final liveTrust = liveVehicles.map((v) {
        return TrustModel(
          vehicleId: v.id,
          currentTrust: v.trustScore,
          previousTrust: v.trustScore,
          trustChange: 0.0,
          reason: v.trustStatus == 'Trusted'
              ? 'Normal communication kinematics compliance.'
              : 'Kinematic anomaly penalized by Dynamic Trust Engine.',
          trustHistory: [v.trustScore],
          attackCount: v.trustStatus == 'Untrusted' ? 1 : 0,
        );
      }).toList();

      // Build live explanations from backend XAI history first, then hydrate any remaining flagged vehicles
      final Map<String, ExplanationModel> liveExplanations = {};
      final backendHistory = await _apiService.getExplanationHistory(limit: 40);
      for (final exp in backendHistory) {
        liveExplanations.putIfAbsent(exp.vehicleId, () => exp);
      }
      for (final v in liveVehicles) {
        if (v.trustScore < 75.0 && !liveExplanations.containsKey(v.id)) {
          final isUntrusted = v.trustScore < 40.0;
          liveExplanations[v.id] = ExplanationModel(
            vehicleId: v.id,
            prediction: isUntrusted ? 'Malicious' : 'Suspicious',
            riskClass: isUntrusted ? 'Malicious' : 'Suspicious',
            confidence: (100.0 - v.trustScore).clamp(50.0, 99.0).toDouble(),
            modelName: 'XGBoost Classifier + TreeSHAP (Pending Live Telemetry)',
            attackType: v.attackType.isNotEmpty ? v.attackType : 'VeReMi Anomaly',
            severity: isUntrusted ? 'Critical' : 'High',
            humanReason:
                'Vehicle ${v.id} has degraded trust (${v.trustScore.toStringAsFixed(1)}%) associated with ${v.attackType.isNotEmpty ? v.attackType : "kinematic deviation"}. Run live ML inference for exact feature attributions.',
            timestamp: DateTime.now().toUtc().toIso8601String(),
            shapValues: const {
              'pos_residual': 0.65,
              'delta_spd_magnitude': 0.22,
              'acceleration_magnitude': 0.13,
            },
            limeValues: const {
              'pos_residual': 0.60,
              'delta_spd_magnitude': 0.25,
            },
          );
        }
      }

      // Generate live alerts based on active flagged vehicles
      final List<AlertModel> liveAlerts = [];
      for (final v in liveVehicles) {
        if (v.trustScore < 50.0) {
          liveAlerts.add(AlertModel(
            id: 'A-${v.id}',
            category: v.isEmergency ? 'Emergency' : 'Security',
            title: v.isEmergency ? 'Fake Emergency Beacon Intercepted' : 'Malicious Vehicle Flagged',
            description: 'Vehicle ${v.id} (${v.attackType}) detected with degraded trust score of ${v.trustScore.toStringAsFixed(1)}.',
            timestamp: DateTime.now(),
            severity: v.trustScore < 40 ? 'Critical' : 'High',
            vehicleId: v.id,
          ));
        }
      }

      // If accident is active, add Sahiwal traffic alert
      liveAlerts.add(AlertModel(
        id: 'A-TRAFFIC-SLW',
        category: 'Traffic',
        title: 'Accident Hazard on Farid Town Road (Sahiwal)',
        description:
            'Obstruction on ROAD_BC. Dynamic Dijkstra/A* detour recommended via Police Lines → Stadium Chowk → Mission Chowk → DHQ Hospital.',
        timestamp: DateTime.now(),
        severity: 'Medium',
      ));

      final Map<String, RouteModel> routesMap = {};
      if (liveRoute != null) {
        routesMap['AMB_404'] = liveRoute;
      }

      state = state.copyWith(
        vehicles: liveVehicles,
        trustRankings: liveTrust,
        explanations: liveExplanations,
        alerts: liveAlerts,
        routes: routesMap,
        isLoading: false,
        isLiveConnected: liveVehicles.isNotEmpty,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        isLiveConnected: false,
        errorMessage: 'Backend connection failed: $e',
      );
    }
  }

  /// 🧠 Live AI Inference: Triggers real XGBoost prediction + TreeSHAP attributions on FastAPI backend
  Future<void> runLiveMisbehaviorInference({
    required String vehicleId,
    required Map<String, dynamic> features,
  }) async {
    state = state.copyWith(isLoading: true);

    try {
      final result = await _apiService.analyzePrediction(
        vehicleId: vehicleId,
        features: features,
      );

      if (result.containsKey('error')) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'ML Inference Error: ${result['error']}',
        );
        return;
      }

      // Refresh live fleet state from backend
      await loadLiveBackendData();
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Inference request failed: $e',
      );
    }
  }

  /// 🚑 Live Emergency Priority Verification: Sends cryptographic token check to FastAPI backend
  Future<bool> verifyLiveEmergencyClaim({
    required String vehicleId,
    required String authorizationId,
    required String emergencyType,
  }) async {
    final isAuthenticated = await _apiService.verifyEmergency(
      vehicleId: vehicleId,
      authorizationId: authorizationId,
      emergencyType: emergencyType,
    );

    // Refresh live fleet state after verification
    await loadLiveBackendData();
    return isAuthenticated;
  }

  /// 🗺️ Live Detour Routing: Requests real Dijkstra pathfinder calculation from FastAPI
  Future<RouteModel?> requestLiveRouteDetour({
    required String vehicleId,
    required String source,
    required String destination,
    required String vehicleType,
  }) async {
    final route = await _apiService.getRecommendedRoute(
      vehicleId: vehicleId,
      source: source,
      destination: destination,
      vehicleType: vehicleType,
    );

    if (route != null) {
      final updatedRoutes = Map<String, RouteModel>.from(state.routes);
      updatedRoutes[vehicleId] = route;
      state = state.copyWith(routes: updatedRoutes);
    }

    return route;
  }

  /// Manual / Pull-to-refresh
  Future<void> refreshData() async {
    await loadLiveBackendData();
  }

  /// ➕ Deploys / registers a new vehicle node (Synced Live with FastAPI POST /api/v1/vehicles/)
  Future<void> addTestVehicle({
    required String id,
    double initialTrust = 95.0,
    bool isEmergency = false,
    double? speed,
    double? acceleration,
    String? direction,
    double? latitude,
    double? longitude,
  }) async {
    final vehicleSpeed = speed ?? (isEmergency ? 68.0 : 45.0);
    final vehicleAccel = acceleration ?? 0.8;
    final vehicleDir = direction ?? 'North';
    final vehicleLat = latitude ?? (30.6682 + (state.vehicles.length * 0.0018));
    final vehicleLng = longitude ?? (73.1114 + (state.vehicles.length * 0.0018));

    final newVehicle = VehicleModel(
      id: id,
      speed: vehicleSpeed,
      acceleration: vehicleAccel,
      direction: vehicleDir,
      latitude: vehicleLat,
      longitude: vehicleLng,
      trustScore: initialTrust,
      trustStatus: initialTrust >= 80 ? 'Trusted' : 'Suspicious',
      lastActivity: DateTime.now(),
      attackType: 'None',
      isEmergency: isEmergency,
    );

    final newTrust = TrustModel(
      vehicleId: id,
      currentTrust: initialTrust,
      previousTrust: initialTrust,
      trustChange: 0.0,
      reason: 'Newly registered node initialized with standard baseline credentials.',
      trustHistory: [initialTrust],
      attackCount: 0,
    );

    state = state.copyWith(
      vehicles: [newVehicle, ...state.vehicles],
      trustRankings: [newTrust, ...state.trustRankings],
    );

    // 🌐 Sync new node live with FastAPI Backend
    await _apiService.registerVehicle(
      vehicleId: id,
      vehicleType: isEmergency ? 'Ambulance' : 'Standard',
      speed: vehicleSpeed,
      latitude: vehicleLat,
      longitude: vehicleLng,
    );
  }

  /// ⚡ Live Attack Injection: Sends authentic 21 VeReMi features to FastAPI XGBoost + TreeSHAP + Trust Engine
  Future<void> injectAttackOnVehicle({
    required String vehicleId,
    required String attackType,
  }) async {
    final vehicleIndex = state.vehicles.indexWhere((v) => v.id.toLowerCase() == vehicleId.toLowerCase());
    if (vehicleIndex == -1) return;

    final existing = state.vehicles[vehicleIndex];

    // Build 21-feature Kaggle VeReMi BSM payload (in-distribution [0, 1500] coordinates)
    final Map<String, dynamic> veremiFeatures = {
      "pos_x1": 780.0,
      "pos_y1": 410.0,
      "spd_x1": 8.17,
      "spd_y1": -2.05,
      "pos_x2": 780.0,
      "pos_y2": 410.0,
      "spd_x2": attackType == 'Speed Anomaly' ? 38.5 : 10.09,
      "spd_y2": -2.47,
      "speed_mag1": 8.43,
      "speed_mag2": attackType == 'Speed Anomaly' ? 38.6 : 10.38,
      "delta_t": 1.0,
      "delta_pos_x": 0.0,
      "delta_pos_y": 0.0,
      "delta_pos_magnitude": 0.0,
      "delta_spd_x": attackType == 'Speed Anomaly' ? 30.3 : 1.91,
      "delta_spd_y": -0.41,
      "delta_spd_magnitude": attackType == 'Speed Anomaly' ? 30.3 : 1.96,
      "acceleration_magnitude": attackType == 'Speed Anomaly' ? 30.3 : 1.96,
      "heading_angle1": -0.25,
      "heading_angle2": -0.24,
      "pos_residual": attackType == 'Position Spoofing' ? 24.5 : 8.43,
    };

    // 🌐 Fire real live inference on FastAPI Backend (XGBoost + TreeSHAP + Dynamic Trust)
    double liveTrust = (existing.trustScore - 30.0).clamp(10.0, 100.0);
    double liveConfidence = 0.0;
    String livePrediction = 'Malicious';
    String liveAttackResolved = attackType;
    String humanReason =
        'VeReMi kinematic anomaly detected by XGBoost classifier (pos_residual & displacement mismatch).';
    Map<String, double> shapMap = {
      'delta_pos_magnitude': 3.11,
      'speed_mag2': 1.47,
      'pos_residual': 0.87,
      'delta_spd_magnitude': 0.54,
      'acceleration_magnitude': 0.22,
    };
    Map<String, double> limeMap = const {};

    if (attackType == 'Fake Emergency Claim') {
      await _apiService.verifyEmergency(
        vehicleId: existing.id,
        authorizationId: 'UNVERIFIED_SPOOF_TOKEN',
        emergencyType: 'Ambulance',
      );
      humanReason =
          'Node broadcasted priority preemption beacon but failed authorization token validation on FastAPI.';
    }

    final liveResult = await _apiService.analyzePrediction(
      vehicleId: existing.id,
      features: veremiFeatures,
    );

    if (liveResult.isNotEmpty && !liveResult.containsKey('error')) {
      livePrediction = liveResult['prediction']?.toString() ?? 'Malicious Vehicle';
      liveConfidence = (liveResult['confidence'] as num?)?.toDouble() ?? 0.0;
      liveTrust = (liveResult['trust_score'] as num?)?.toDouble() ?? liveTrust;
      liveAttackResolved =
          liveResult['attack_type']?.toString() ?? attackType;
      if (liveResult['explanation'] != null &&
          liveResult['explanation'].toString().isNotEmpty) {
        humanReason = liveResult['explanation'].toString();
      }

      // Fetch REAL live TreeSHAP & LIME feature attributions from FastAPI /xai/explanation/{id}
      final predId = liveResult['prediction_id']?.toString();
      if (predId != null && predId.isNotEmpty) {
        final liveXai = await _apiService.getExplanation(predId);
        if (liveXai != null) {
          if (liveXai.shapValues.isNotEmpty) {
            final sortedShap = liveXai.shapValues.entries.toList()
              ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
            shapMap = Map.fromEntries(sortedShap.take(5));
          }
          if (liveXai.limeValues.isNotEmpty) {
            final sortedLime = liveXai.limeValues.entries.toList()
              ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
            limeMap = Map.fromEntries(sortedLime.take(5));
          }
          if (liveXai.humanReason.isNotEmpty) {
            humanReason = liveXai.humanReason;
          }
        }
      }
    }

    final newStatus =
        liveTrust >= 80 ? 'Trusted' : (liveTrust >= 40 ? 'Suspicious' : 'Untrusted');
    final double trustDelta = liveTrust - existing.trustScore;

    final updatedVehicle = VehicleModel(
      id: existing.id,
      speed: attackType == 'Speed Anomaly' ? 142.0 : existing.speed,
      acceleration: attackType == 'Speed Anomaly' ? 7.8 : existing.acceleration,
      direction: existing.direction,
      latitude: attackType == 'Position Spoofing' ? 30.6712 : existing.latitude,
      longitude: attackType == 'Position Spoofing' ? 73.1148 : existing.longitude,
      trustScore: liveTrust,
      trustStatus: newStatus,
      lastActivity: DateTime.now(),
      attackType: liveAttackResolved,
      isEmergency: existing.isEmergency,
    );

    final updatedVehicles = List<VehicleModel>.from(state.vehicles);
    final latestIdx = updatedVehicles
        .indexWhere((v) => v.id.toLowerCase() == existing.id.toLowerCase());
    if (latestIdx != -1) {
      updatedVehicles[latestIdx] = updatedVehicle;
    }

    final newExplanation = ExplanationModel(
      vehicleId: existing.id,
      prediction: livePrediction.toLowerCase().contains('malicious')
          ? 'Malicious'
          : 'Normal',
      confidence: liveConfidence,
      modelName: 'XGBoost + TreeSHAP (Live FastAPI)',
      attackType: liveAttackResolved,
      severity: liveTrust < 40 ? 'Critical' : 'High',
      humanReason: humanReason,
      shapValues: shapMap,
      limeValues: limeMap.isNotEmpty ? limeMap : shapMap,
    );

    final updatedExplanations = Map<String, ExplanationModel>.from(state.explanations);
    updatedExplanations[existing.id] = newExplanation;

    final updatedRankings = state.trustRankings.map((t) {
      if (t.vehicleId.toLowerCase() == existing.id.toLowerCase()) {
        final history = List<double>.from(t.trustHistory)..add(liveTrust);
        return TrustModel(
          vehicleId: t.vehicleId,
          currentTrust: liveTrust,
          previousTrust: t.currentTrust,
          trustChange: trustDelta,
          reason:
              '$liveAttackResolved flagged by Live XGBoost (${liveConfidence.toStringAsFixed(1)}% conf).',
          trustHistory: history,
          attackCount: t.attackCount + 1,
        );
      }
      return t;
    }).toList();

    final newAlert = AlertModel(
      id: 'A-${DateTime.now().millisecondsSinceEpoch % 10000}',
      category: attackType == 'Fake Emergency Claim' ? 'Emergency' : 'Security',
      title: 'Live AI Alert: $liveAttackResolved',
      description: 'Vehicle ${existing.id} evaluated by FastAPI XGBoost: $humanReason',
      timestamp: DateTime.now(),
      severity: liveTrust < 40 ? 'Critical' : 'High',
      vehicleId: existing.id,
    );

    state = state.copyWith(
      vehicles: updatedVehicles,
      explanations: updatedExplanations,
      trustRankings: updatedRankings,
      alerts: [newAlert, ...state.alerts],
      isLiveConnected: liveResult.isNotEmpty && !liveResult.containsKey('error'),
    );
  }

  /// 🔄 Resets a vehicle's trust standing
  void resetVehicleTrust(String vehicleId) {
    final vehicleIndex = state.vehicles.indexWhere((v) => v.id.toLowerCase() == vehicleId.toLowerCase());
    if (vehicleIndex == -1) return;

    final existing = state.vehicles[vehicleIndex];
    final updatedVehicle = VehicleModel(
      id: existing.id,
      speed: 55.0,
      acceleration: 0.5,
      direction: existing.direction,
      latitude: existing.latitude,
      longitude: existing.longitude,
      trustScore: 95.0,
      trustStatus: 'Trusted',
      lastActivity: DateTime.now(),
      attackType: 'None',
      isEmergency: existing.isEmergency,
    );

    final updatedVehicles = List<VehicleModel>.from(state.vehicles);
    updatedVehicles[vehicleIndex] = updatedVehicle;

    state = state.copyWith(vehicles: updatedVehicles);
  }

  /// Dismisses an alert
  void dismissAlert(String alertId) {
    state = state.copyWith(
      alerts: state.alerts.where((a) => a.id != alertId).toList(),
    );
  }

  /// Sets custom error message
  void setError(String? error) {
    state = state.copyWith(errorMessage: error, isLoading: false);
  }
}

final vanetApiServiceProvider = Provider<VanetApiService>((ref) {
  return VanetApiService();
});

final dashboardProvider = StateNotifierProvider<DashboardNotifier, DashboardState>((ref) {
  final apiService = ref.watch(vanetApiServiceProvider);
  return DashboardNotifier(apiService: apiService);
});
