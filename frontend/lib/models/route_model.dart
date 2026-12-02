class RouteAlternativeOption {
  final List<String> path;
  final List<String> pathNames;
  final double distanceKm;
  final double etaMin;
  final double avgCongestion;
  final String note;

  const RouteAlternativeOption({
    required this.path,
    required this.pathNames,
    required this.distanceKm,
    required this.etaMin,
    this.avgCongestion = 25.0,
    this.note = 'Alternative corridor',
  });

  factory RouteAlternativeOption.fromJson(Map<String, dynamic> json) {
    final p = json['path'] is List
        ? List<String>.from(json['path'] as List)
        : <String>[];
    final names = json['path_names'] is List
        ? List<String>.from(json['path_names'] as List)
        : p.map((n) => RouteModel.sahiwalNodeLabels[n] ?? n).toList();
    return RouteAlternativeOption(
      path: p,
      pathNames: names,
      distanceKm: (json['distance_km'] as num?)?.toDouble() ?? 0.0,
      etaMin: (json['eta_min'] as num?)?.toDouble() ?? 0.0,
      avgCongestion: (json['avg_congestion'] as num?)?.toDouble() ?? 25.0,
      note: json['note']?.toString() ?? 'Alternative detour',
    );
  }
}

class RouteModel {
  final String vehicleId;
  final String type; // 'Ambulance', 'Police', 'Fire Brigade', 'Rescue'
  final String city;
  final String algorithmUsed;
  final String distance;
  final String eta;
  final String traffic;
  final String incidentStatus;
  final String recommendationReason;
  final List<String> recommendedPath;
  final List<String> recommendedPathNames;
  final List<String> alternativePath;
  final List<String> alternativePathNames;
  final String alternativeDistance;
  final List<RouteAlternativeOption> alternatives;
  final List<String> blockedRoads;
  final String priority; // 'Critical', 'High', 'Standard'
  final bool isAuthenticated;

  const RouteModel({
    required this.vehicleId,
    required this.type,
    this.city = 'Sahiwal, Punjab, Pakistan',
    this.algorithmUsed = 'A*',
    required this.distance,
    required this.eta,
    required this.traffic,
    required this.incidentStatus,
    required this.recommendationReason,
    required this.recommendedPath,
    this.recommendedPathNames = const [],
    required this.alternativePath,
    this.alternativePathNames = const [],
    this.alternativeDistance = '15.0 km',
    this.alternatives = const [],
    this.blockedRoads = const [],
    required this.priority,
    required this.isAuthenticated,
  });

  static const Map<String, String> sahiwalNodeLabels = {
    'A': 'Police Lines',
    'B': 'Farid Town',
    'C': 'Mission Chowk',
    'D': 'Stadium Chowk',
    'E': 'Pull Bazar',
    'F': 'DHQ Hospital',
  };

  List<String> get displayRecommendedNames => recommendedPathNames.isNotEmpty
      ? recommendedPathNames
      : recommendedPath.map((n) => sahiwalNodeLabels[n] ?? n).toList();

  List<String> get displayAlternativeNames => alternativePathNames.isNotEmpty
      ? alternativePathNames
      : alternativePath.map((n) => sahiwalNodeLabels[n] ?? n).toList();

  factory RouteModel.fromJson(Map<String, dynamic> json) {
    List<String> recPath = [];
    if (json['recommended_route'] is List) {
      recPath = List<String>.from(json['recommended_route']);
    } else if (json['recommendedPath'] is List) {
      recPath = List<String>.from(json['recommendedPath']);
    } else {
      recPath = ['A', 'D', 'C', 'F'];
    }

    List<String> altPath = [];
    if (json['alternative_route'] is List) {
      altPath = List<String>.from(json['alternative_route']);
    } else if (json['alternativePath'] is List) {
      altPath = List<String>.from(json['alternativePath']);
    } else {
      altPath = ['A', 'B', 'C', 'F'];
    }

    final recNames = json['recommended_route_names'] is List
        ? List<String>.from(json['recommended_route_names'])
        : recPath.map((n) => sahiwalNodeLabels[n] ?? n).toList();
    final altNames = json['alternative_route_names'] is List
        ? List<String>.from(json['alternative_route_names'])
        : altPath.map((n) => sahiwalNodeLabels[n] ?? n).toList();
    final blocked = json['blocked_roads'] is List
        ? List<String>.from(json['blocked_roads'])
        : <String>[];

    // Extract distance from primary or comparison payload
    String distStr = json['distance']?.toString() ?? '12.6 km';
    if (json['distance_km'] is num) {
      distStr = '${(json['distance_km'] as num).toStringAsFixed(1)} km';
    } else if (json['comparison'] is Map &&
        (json['comparison'] as Map)['dijkstra'] is Map) {
      final lenKm = ((json['comparison'] as Map)['dijkstra'] as Map)['length_km'];
      if (lenKm is num) {
        distStr = '${lenKm.toStringAsFixed(1)} km';
      }
    }

    final altDistStr = json['alternative_distance_km'] is num
        ? '${(json['alternative_distance_km'] as num).toStringAsFixed(1)} km'
        : '15.0 km';

    final altOptions = json['alternatives'] is List
        ? (json['alternatives'] as List)
            .whereType<Map>()
            .map((e) => RouteAlternativeOption.fromJson(
                Map<String, dynamic>.from(e)))
            .toList()
        : const <RouteAlternativeOption>[];

    String etaStr = '8 mins';
    if (json['eta'] is num) {
      etaStr = '${(json['eta'] as num).toStringAsFixed(1)} mins';
    } else if (json['eta'] != null) {
      etaStr = json['eta'].toString();
    }

    return RouteModel(
      vehicleId: json['vehicleId'] as String? ??
          json['vehicle_id'] as String? ??
          'AMB_404',
      type: json['type'] as String? ??
          json['vehicle_type'] as String? ??
          'Ambulance',
      city: json['city'] as String? ?? 'Sahiwal, Punjab, Pakistan',
      algorithmUsed: json['algorithm_used']?.toString() ?? 'A*',
      distance: distStr,
      eta: etaStr,
      traffic: json['traffic'] as String? ?? 'Moderate',
      incidentStatus: blocked.isNotEmpty
          ? 'Blocked: ${blocked.join(", ")}'
          : (json['incidentStatus'] as String? ?? 'Farid Town Rd Congestion'),
      recommendationReason: json['reason'] as String? ??
          json['recommendationReason'] as String? ??
          'Optimal Sahiwal Dijkstra/A* detour calculated.',
      recommendedPath: recPath,
      recommendedPathNames: recNames,
      alternativePath: altPath,
      alternativePathNames: altNames,
      alternativeDistance: altDistStr,
      alternatives: altOptions,
      blockedRoads: blocked,
      priority: json['priority'] as String? ?? 'Critical',
      isAuthenticated: json['isAuthenticated'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'vehicleId': vehicleId,
      'type': type,
      'city': city,
      'distance': distance,
      'eta': eta,
      'traffic': traffic,
      'incidentStatus': incidentStatus,
      'recommendationReason': recommendationReason,
      'recommendedPath': recommendedPath,
      'recommendedPathNames': recommendedPathNames,
      'alternativePath': alternativePath,
      'alternativePathNames': alternativePathNames,
      'blockedRoads': blockedRoads,
      'priority': priority,
      'isAuthenticated': isAuthenticated,
    };
  }
}
