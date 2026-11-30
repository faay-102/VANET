class RouteModel {
  final String vehicleId;
  final String type; // 'Ambulance', 'Police', 'Fire Brigade', 'Rescue'
  final String distance;
  final String eta;
  final String traffic;
  final String incidentStatus;
  final String recommendationReason;
  final List<String> recommendedPath;
  final List<String> alternativePath;
  final String priority; // 'Critical', 'High', 'Standard'
  final bool isAuthenticated;

  const RouteModel({
    required this.vehicleId,
    required this.type,
    required this.distance,
    required this.eta,
    required this.traffic,
    required this.incidentStatus,
    required this.recommendationReason,
    required this.recommendedPath,
    required this.alternativePath,
    required this.priority,
    required this.isAuthenticated,
  });

  factory RouteModel.fromJson(Map<String, dynamic> json) {
    List<String> recPath = [];
    if (json['recommended_route'] is List) {
      recPath = List<String>.from(json['recommended_route']);
    } else if (json['recommendedPath'] is List) {
      recPath = List<String>.from(json['recommendedPath']);
    } else {
      recPath = ['A', 'B', 'C', 'F'];
    }

    List<String> altPath = [];
    if (json['alternative_route'] is List) {
      altPath = List<String>.from(json['alternative_route']);
    } else if (json['alternativePath'] is List) {
      altPath = List<String>.from(json['alternativePath']);
    } else {
      altPath = ['A', 'D', 'C', 'F'];
    }

    return RouteModel(
      vehicleId: json['vehicleId'] as String? ?? json['vehicle_id'] as String? ?? 'AMB_404',
      type: json['type'] as String? ?? json['vehicle_type'] as String? ?? 'Ambulance',
      distance: json['distance']?.toString() ?? '4.2 km',
      eta: json['eta']?.toString() ?? '3 mins',
      traffic: json['traffic'] as String? ?? 'Light',
      incidentStatus: json['incidentStatus'] as String? ?? 'Accident on ROAD_BC',
      recommendationReason: json['reason'] as String? ??
          json['recommendationReason'] as String? ??
          'Detour via Road A-B-C-F avoids blocked road segment.',
      recommendedPath: recPath,
      alternativePath: altPath,
      priority: json['priority'] as String? ?? 'Critical',
      isAuthenticated: json['isAuthenticated'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'vehicleId': vehicleId,
      'type': type,
      'distance': distance,
      'eta': eta,
      'traffic': traffic,
      'incidentStatus': incidentStatus,
      'recommendationReason': recommendationReason,
      'recommendedPath': recommendedPath,
      'alternativePath': alternativePath,
      'priority': priority,
      'isAuthenticated': isAuthenticated,
    };
  }
}
