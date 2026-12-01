import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:vanet_mobile/core/constants/api_endpoints.dart';
import 'package:vanet_mobile/models/vehicle_model.dart';
import 'package:vanet_mobile/models/trust_model.dart';
import 'package:vanet_mobile/models/explanation_model.dart';
import 'package:vanet_mobile/models/route_model.dart';

class VanetApiService {
  final http.Client client;

  VanetApiService({http.Client? client}) : client = client ?? http.Client();

  /// Automatically resolves correct host for Web, Desktop (localhost) vs Android Emulator (10.0.2.2)
  String get baseUrl {
    if (!kIsWeb && Platform.isAndroid) {
      return "http://10.0.2.2:8000/api/v1";
    }
    return ApiEndpoints.baseUrl;
  }

  /// 1. Fetch Real Live Fleet Vehicles from FastAPI Backend
  Future<List<VehicleModel>> getVehicles() async {
    try {
      final response = await client
          .get(Uri.parse('$baseUrl${ApiEndpoints.vehicles}/'))
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data
            .map((json) => VehicleModel.fromJson(json as Map<String, dynamic>))
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('VanetApiService.getVehicles error: $e');
      return [];
    }
  }

  /// 1b. Register / Deploy a New Vehicle Node Live on FastAPI Backend
  Future<bool> registerVehicle({
    required String vehicleId,
    required String vehicleType,
    required double speed,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final payload = jsonEncode({
        "vehicle_id": vehicleId,
        "vehicle_type": vehicleType,
        "location": {"x": longitude, "y": latitude},
        "speed": speed,
        "direction": 0.0,
        "status": "ACTIVE",
      });

      final response = await client
          .post(
            Uri.parse('$baseUrl${ApiEndpoints.vehicles}/'),
            headers: {'Content-Type': 'application/json'},
            body: payload,
          )
          .timeout(const Duration(seconds: 5));

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('VanetApiService.registerVehicle error: $e');
      return false;
    }
  }

  /// 2. Fetch Live Dashboard Metrics and Threat Counters
  Future<Map<String, dynamic>> getAnalytics() async {
    try {
      final response = await client
          .get(Uri.parse('$baseUrl${ApiEndpoints.overview}'))
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return {};
    } catch (e) {
      debugPrint('VanetApiService.getAnalytics error: $e');
      return {};
    }
  }

  /// 3. Run Live Machine Learning Telemetry Classification (XGBoost)
  Future<Map<String, dynamic>> analyzePrediction({
    required String vehicleId,
    required Map<String, dynamic> features,
  }) async {
    try {
      final payload = jsonEncode({
        "vehicle_id": vehicleId,
        "features": features,
      });

      final response = await client
          .post(
            Uri.parse('$baseUrl${ApiEndpoints.checkTelemetry}'),
            headers: {'Content-Type': 'application/json'},
            body: payload,
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return {'error': 'Failed with status ${response.statusCode}'};
    } catch (e) {
      debugPrint('VanetApiService.analyzePrediction error: $e');
      return {'error': e.toString()};
    }
  }

  /// 4. Fetch Live TreeSHAP Feature Attributions and Explanation
  Future<ExplanationModel?> getExplanation(String predictionId) async {
    try {
      final response = await client
          .get(
              Uri.parse('$baseUrl${ApiEndpoints.getExplanation}/$predictionId'))
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return ExplanationModel.fromJson(data);
      }
      return null;
    } catch (e) {
      debugPrint('VanetApiService.getExplanation error: $e');
      return null;
    }
  }

  /// 5. Fetch Dynamic Trust Score and Historical Penalty Records
  Future<TrustModel?> getTrustScore(String vehicleId) async {
    try {
      final response = await client
          .get(Uri.parse('$baseUrl${ApiEndpoints.trustScore}/$vehicleId'))
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return TrustModel.fromJson(data);
      }
      return null;
    } catch (e) {
      debugPrint('VanetApiService.getTrustScore error: $e');
      return null;
    }
  }

  /// 6. Request Live Detour Path via Dijkstra/A* Routing Solver
  Future<RouteModel?> getRecommendedRoute({
    String vehicleId = 'AMB_404',
    String source = 'A',
    String destination = 'F',
    String vehicleType = 'Ambulance',
  }) async {
    try {
      final payload = jsonEncode({
        "vehicle_id": vehicleId,
        "source": source,
        "destination": destination,
        "vehicle_type": vehicleType,
        "traffic_condition": "Medium",
      });

      final response = await client
          .post(
            Uri.parse('$baseUrl${ApiEndpoints.routes}'),
            headers: {'Content-Type': 'application/json'},
            body: payload,
          )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return RouteModel.fromJson(data);
      }
      return null;
    } catch (e) {
      debugPrint('VanetApiService.getRecommendedRoute error: $e');
      return null;
    }
  }

  /// 7. Verify Emergency Vehicle Authorization Token
  Future<bool> verifyEmergency({
    required String vehicleId,
    required String authorizationId,
    required String emergencyType,
  }) async {
    try {
      final payload = jsonEncode({
        "vehicle_id": vehicleId,
        "authorization_id": authorizationId,
        "emergency_type": emergencyType,
        "digital_identity": "DEFAULT_DIGITAL_SIG_VAL",
      });

      final response = await client
          .post(
            Uri.parse('$baseUrl${ApiEndpoints.requestPriority}'),
            headers: {'Content-Type': 'application/json'},
            body: payload,
          )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['is_authenticated'] == true;
      }
      return false;
    } catch (e) {
      debugPrint('VanetApiService.verifyEmergency error: $e');
      return false;
    }
  }
}
