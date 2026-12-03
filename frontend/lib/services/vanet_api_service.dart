import 'dart:convert';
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

  /// Resolves the FastAPI backend URL safely across Desktop, Web, and physical Android phones.
  /// - Supports `--dart-define=API_BASE_URL=http://<PC_LAN_IP>:8000/api/v1` (Wi-Fi) or
  ///   `--dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1` (Android Emulator).
  /// - Defaults to `http://127.0.0.1:8000/api/v1`, which works directly on USB physical Android
  ///   devices via `adb reverse tcp:8000 tcp:8000` and avoids 5-second black-hole timeouts to
  ///   emulator-only `10.0.2.2` on real phones.
  String get baseUrl {
    if (ApiEndpoints.envBaseUrl.isNotEmpty) {
      return ApiEndpoints.envBaseUrl;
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

  /// 3. Run Live Machine Learning Telemetry Classification (XGBoost + TreeSHAP + LIME)
  Future<Map<String, dynamic>> analyzePrediction({
    required String vehicleId,
    String licensePlate = '',
    required Map<String, dynamic> features,
  }) async {
    try {
      final payload = jsonEncode({
        "vehicle_id": vehicleId,
        "license_plate": licensePlate,
        "features": features,
      });

      final response = await client
          .post(
            Uri.parse('$baseUrl${ApiEndpoints.checkTelemetry}'),
            headers: {'Content-Type': 'application/json'},
            body: payload,
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return {'error': 'Failed with status ${response.statusCode}: ${response.body}'};
    } catch (e) {
      debugPrint('VanetApiService.analyzePrediction error: $e');
      return {'error': e.toString()};
    }
  }

  /// 3b. Inspect Loaded ML Model Artifact, Feature Order & Verified Evaluation Status
  Future<Map<String, dynamic>> getModelInfo() async {
    try {
      final response = await client
          .get(Uri.parse('$baseUrl${ApiEndpoints.modelInfo}'))
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return {};
    } catch (e) {
      debugPrint('VanetApiService.getModelInfo error: $e');
      return {};
    }
  }

  /// 3b-i. Load Actual Local VeReMi Dataset Summary (auto-downloads into backend/data/veremi_dataset.csv)
  Future<Map<String, dynamic>> getDatasetSummary({bool autoLoad = true}) async {
    try {
      final response = await client
          .get(Uri.parse(
              '$baseUrl${ApiEndpoints.datasetSummary}?auto_load=$autoLoad'))
          .timeout(const Duration(seconds: 90));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return {'error': 'Status ${response.statusCode}: ${response.body}'};
    } catch (e) {
      debugPrint('VanetApiService.getDatasetSummary error: $e');
      return {'error': e.toString()};
    }
  }

  /// 3b-ii. Fetch Actual Rows from `backend/data/veremi_dataset.csv` for Live Inference
  Future<Map<String, dynamic>> getDatasetSamples({
    int limit = 12,
    String label = 'all',
    int offset = 0,
  }) async {
    try {
      final response = await client
          .get(Uri.parse(
              '$baseUrl${ApiEndpoints.datasetSamples}?limit=$limit&label=${Uri.encodeQueryComponent(label)}&offset=$offset'))
          .timeout(const Duration(seconds: 25));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return {'error': 'Status ${response.statusCode}: ${response.body}'};
    } catch (e) {
      debugPrint('VanetApiService.getDatasetSamples error: $e');
      return {'error': e.toString()};
    }
  }

  /// 3b-iii. Train & Evaluate XGBoost Directly Inside Backend on Actual VeReMi Dataset (100k+ rows!)
  Future<Map<String, dynamic>> trainOnDataset({
    bool forceDownload = false,
    int maxRows = 100000,
  }) async {
    try {
      final response = await client
          .post(
            Uri.parse('$baseUrl${ApiEndpoints.datasetTrain}'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'force_download': forceDownload,
              'max_rows': maxRows,
            }),
          )
          .timeout(const Duration(seconds: 120));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return {'error': 'Status ${response.statusCode}: ${response.body}'};
    } catch (e) {
      debugPrint('VanetApiService.trainOnDataset error: $e');
      return {'error': e.toString()};
    }
  }

  /// 3c. Fetch Historical ML Predictions (optionally filtered by vehicleId)
  Future<List<Map<String, dynamic>>> getPredictionHistory({
    String? vehicleId,
    int limit = 40,
  }) async {
    try {
      final query = vehicleId != null && vehicleId.isNotEmpty
          ? '?vehicle_id=${Uri.encodeQueryComponent(vehicleId)}&limit=$limit'
          : '?limit=$limit';
      final response = await client
          .get(Uri.parse('$baseUrl${ApiEndpoints.predictionHistory}$query'))
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
        if (decoded is Map && decoded['items'] is List) {
          return (decoded['items'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      debugPrint('VanetApiService.getPredictionHistory error: $e');
      return [];
    }
  }

  /// 4. Fetch Live TreeSHAP & LIME Feature Attributions and Explanation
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

  /// 4b. Fetch Historical XAI Explanations (optionally filtered by vehicleId)
  Future<List<ExplanationModel>> getExplanationHistory({
    String? vehicleId,
    int limit = 40,
  }) async {
    try {
      final query = vehicleId != null && vehicleId.isNotEmpty
          ? '?vehicle_id=${Uri.encodeQueryComponent(vehicleId)}&limit=$limit'
          : '?limit=$limit';
      final response = await client
          .get(Uri.parse('$baseUrl${ApiEndpoints.xaiHistory}$query'))
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((e) =>
                  ExplanationModel.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
        if (decoded is Map && decoded['items'] is List) {
          return (decoded['items'] as List)
              .whereType<Map>()
              .map((e) =>
                  ExplanationModel.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
      }
      return [];
    } catch (e) {
      debugPrint('VanetApiService.getExplanationHistory error: $e');
      return [];
    }
  }

  /// 5. Fetch Dynamic Trust Score, Weighted Factors & Auditable History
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

  /// 5b. Fetch All Vehicle Trust Rankings with 4-Factor Breakdown
  Future<List<TrustModel>> getTrustRanking() async {
    try {
      final response = await client
          .get(Uri.parse('$baseUrl${ApiEndpoints.trustRanking}'))
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((e) => TrustModel.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
      }
      return [];
    } catch (e) {
      debugPrint('VanetApiService.getTrustRanking error: $e');
      return [];
    }
  }

  /// 5c. Fetch Configurable Trust Scoring Weights & Decay Rules
  Future<Map<String, dynamic>> getTrustConfig() async {
    try {
      final response = await client
          .get(Uri.parse('$baseUrl${ApiEndpoints.trustConfig}'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return {};
    } catch (e) {
      debugPrint('VanetApiService.getTrustConfig error: $e');
      return {};
    }
  }

  /// 5d. Update Configurable Trust Scoring Weights & Rules
  Future<Map<String, dynamic>> updateTrustConfig(
      Map<String, dynamic> config) async {
    try {
      final response = await client
          .put(
            Uri.parse('$baseUrl${ApiEndpoints.trustConfig}'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(config),
          )
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return {'error': 'Status ${response.statusCode}: ${response.body}'};
    } catch (e) {
      debugPrint('VanetApiService.updateTrustConfig error: $e');
      return {'error': e.toString()};
    }
  }

  /// 6. Request Live Sahiwal Detour Path via Dijkstra or A* Routing Solver
  Future<RouteModel?> getRecommendedRoute({
    String vehicleId = 'AMB_404',
    String source = 'A',
    String destination = 'F',
    String vehicleType = 'Ambulance',
    String algorithm = 'astar',
    List<String> blockedRoads = const [],
    Map<String, double> congestionOverrides = const {},
  }) async {
    try {
      final payload = jsonEncode({
        "vehicle_id": vehicleId,
        "source": source,
        "destination": destination,
        "vehicle_type": vehicleType,
        "traffic_condition": "Medium",
        "algorithm": algorithm,
        "blocked_roads": blockedRoads,
        "congestion_overrides": congestionOverrides,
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

  /// 7. Verify Emergency Vehicle Authorization Token (HMAC-SHA256)
  Future<bool> verifyEmergency({
    required String vehicleId,
    required String authorizationId,
    required String emergencyType,
  }) async {
    final details = await verifyEmergencyDetailed(
      vehicleId: vehicleId,
      authorizationId: authorizationId,
      emergencyType: emergencyType,
    );
    return details['is_authenticated'] == true;
  }

  /// 7b. Detailed Cryptographic Emergency Verification returning status & reason
  Future<Map<String, dynamic>> verifyEmergencyDetailed({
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
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return {
        'is_authenticated': false,
        'reason': 'Backend returned status ${response.statusCode}',
      };
    } catch (e) {
      debugPrint('VanetApiService.verifyEmergencyDetailed error: $e');
      return {'is_authenticated': false, 'error': e.toString()};
    }
  }

  /// 7c. Issue HMAC-SHA256 Signed Emergency Token for Registered Active Unit
  Future<Map<String, dynamic>> issueEmergencyToken({
    required String vehicleId,
    required String emergencyType,
    int ttlSeconds = 3600,
  }) async {
    try {
      final response = await client
          .post(
            Uri.parse('$baseUrl/emergency/issue-token'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'vehicle_id': vehicleId,
              'emergency_type': emergencyType,
              'ttl_seconds': ttlSeconds,
            }),
          )
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return {'error': 'Status ${response.statusCode}: ${response.body}'};
    } catch (e) {
      debugPrint('VanetApiService.issueEmergencyToken error: $e');
      return {'error': e.toString()};
    }
  }

  /// 7d. Fetch Active Registered Emergency Vehicles from Backend
  Future<List<Map<String, dynamic>>> getEmergencyVehicles() async {
    try {
      final response = await client
          .get(Uri.parse('$baseUrl/emergency/vehicles'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      debugPrint('VanetApiService.getEmergencyVehicles error: $e');
      return [];
    }
  }

  /// 7e. Fetch Aggregated Security Report from Backend
  Future<Map<String, dynamic>> getSecurityReport() async {
    try {
      final response = await client
          .get(Uri.parse('$baseUrl${ApiEndpoints.reports}/security'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return {};
    } catch (e) {
      debugPrint('VanetApiService.getSecurityReport error: $e');
      return {};
    }
  }

  /// 8. Log V2V Broadcast Exchange (<= 50m Haversine radius) to FastAPI Backend
  Future<void> logV2vBroadcast({
    required String senderId,
    String senderPlate = '',
    required String receiverId,
    required double distanceMeters,
    required double senderSpeedKmh,
    double headingDeg = 0.0,
    required double gpsLat,
    required double gpsLng,
    String areaName = '',
    required String messageType,
    String channel = 'V2V_50M',
    String deliveryStatus = 'ACCEPTED',
    required String payloadText,
    bool accepted = true,
    bool isNetworkWide = false,
  }) async {
    try {
      await client
          .post(
            Uri.parse('$baseUrl${ApiEndpoints.simV2vLog}'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              "sender_id": senderId,
              "sender_plate": senderPlate,
              "receiver_id": receiverId,
              "distance_meters": distanceMeters,
              "sender_speed_kmh": senderSpeedKmh,
              "heading_deg": headingDeg,
              "gps_lat": gpsLat,
              "gps_lng": gpsLng,
              "area_name": areaName,
              "message_type": messageType,
              "channel": channel,
              "delivery_status": deliveryStatus,
              "payload_text": payloadText,
              "accepted": accepted,
              "is_network_wide": isNetworkWide,
            }),
          )
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      // Simulation stays responsive offline even if FastAPI server isn't running
    }
  }

  /// 9. Broadcast Network-Wide Attack Alert to Backend Store
  Future<void> postAttackBroadcast({
    required String attackerId,
    String licensePlate = '',
    required String attackType,
    required double gpsLat,
    required double gpsLng,
    required String roadName,
    String areaName = '',
    required double trustScore,
    required List<String> notifiedVehicles,
    required String evidence,
  }) async {
    try {
      await client
          .post(
            Uri.parse('$baseUrl${ApiEndpoints.simAttackBroadcast}'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              "attacker_id": attackerId,
              "license_plate": licensePlate,
              "attack_type": attackType,
              "gps_lat": gpsLat,
              "gps_lng": gpsLng,
              "road_name": roadName,
              "area_name": areaName,
              "trust_score": trustScore,
              "notified_vehicles": notifiedVehicles,
              "evidence": evidence,
            }),
          )
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  /// 10. Notify Police Command about Vehicle Misbehavior
  Future<void> postPoliceReport({
    required String reportId,
    required String offenderId,
    String offenderPlate = '',
    required String misbehaviorType,
    required double gpsLat,
    required double gpsLng,
    required String roadName,
    String areaName = '',
    required String evidence,
    required String assignedUnit,
    String dispatchStatus = 'DISPATCHED',
  }) async {
    try {
      await client
          .post(
            Uri.parse('$baseUrl${ApiEndpoints.simPoliceReport}'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              "report_id": reportId,
              "offender_id": offenderId,
              "offender_plate": offenderPlate,
              "misbehavior_type": misbehaviorType,
              "gps_lat": gpsLat,
              "gps_lng": gpsLng,
              "road_name": roadName,
              "area_name": areaName,
              "evidence": evidence,
              "assigned_unit": assignedUnit,
              "dispatch_status": dispatchStatus,
            }),
          )
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  /// 11. Report Collision / Overlap Accident to Backend (with OBB-SAT pre-impact speeds)
  Future<void> postAccidentReport({
    required String accidentId,
    required List<String> involvedVehicles,
    List<String> involvedPlates = const [],
    Map<String, double> involvedSpeedsKmh = const {},
    String collisionModel = 'OBB_SAT_SIM_SPACE',
    required double gpsLat,
    required double gpsLng,
    required String roadName,
    String areaName = '',
    String severity = 'Critical',
    required int notifiedVehiclesCount,
    bool policeNotified = true,
  }) async {
    try {
      await client
          .post(
            Uri.parse('$baseUrl${ApiEndpoints.simAccidentReport}'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              "accident_id": accidentId,
              "involved_vehicles": involvedVehicles,
              "involved_plates": involvedPlates,
              "involved_speeds_kmh": involvedSpeedsKmh,
              "collision_model": collisionModel,
              "gps_lat": gpsLat,
              "gps_lng": gpsLng,
              "road_name": roadName,
              "area_name": areaName,
              "severity": severity,
              "notified_vehicles_count": notifiedVehiclesCount,
              "police_notified": policeNotified,
            }),
          )
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
  }
}
