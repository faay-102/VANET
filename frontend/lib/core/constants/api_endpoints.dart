class ApiEndpoints {
  /// Optional compile-time override for Wi-Fi / LAN / Emulator debugging:
  ///   flutter run --dart-define=API_BASE_URL=http://<PC_LAN_IP>:8000/api/v1
  static const String envBaseUrl =
      String.fromEnvironment('API_BASE_URL', defaultValue: '');

  static const String baseUrl = "http://127.0.0.1:8000/api/v1";

  // Auth Endpoints
  static const String register = "/auth/register";
  static const String login = "/auth/login";

  // Vehicles Endpoints
  static const String vehicles = "/vehicles";

  // Predictions & XAI Endpoints
  static const String checkTelemetry = "/prediction/analyze";
  static const String modelInfo = "/prediction/model-info";
  static const String predictionHistory = "/prediction/history";
  static const String datasetSummary = "/prediction/dataset/summary";
  static const String datasetSamples = "/prediction/dataset/samples";
  static const String datasetTrain = "/prediction/dataset/train";
  static const String getExplanation = "/xai/explanation"; // Append: /{id}
  static const String xaiHistory = "/xai/history";

  // Trust Endpoints
  static const String trustScore = "/trust"; // Append: /{id}
  static const String trustRanking = "/trust/ranking";
  static const String trustConfig = "/trust/config";

  // Emergency Priority Endpoints
  static const String authorizeEmergency = "/emergency/register";
  static const String requestPriority = "/emergency/verify";

  // Routes Endpoints
  static const String routes = "/routing/recommend";

  // Reports Endpoints
  static const String reports = "/reports";

  // Notifications Endpoints
  static const String registerToken = "/notifications/register-token";

  // Analytics Endpoints
  static const String overview = "/analytics/overview";

  // Multi-Vehicle V2V Simulation & Police Dispatch Endpoints
  static const String simV2vLog = "/simulation/v2v-log";
  static const String simV2vLogs = "/simulation/v2v-logs";
  static const String simAttackBroadcast = "/simulation/attack-broadcast";
  static const String simPoliceReport = "/simulation/police-report";
  static const String simPoliceReports = "/simulation/police-reports";
  static const String simAccidentReport = "/simulation/accident-report";
}
