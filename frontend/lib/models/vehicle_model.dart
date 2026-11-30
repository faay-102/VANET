class VehicleModel {
  final String id;
  final double speed;
  final double acceleration;
  final String direction;
  final double latitude;
  final double longitude;
  final double trustScore;
  final String trustStatus; // 'Trusted', 'Suspicious', 'Untrusted'
  final DateTime lastActivity;
  final String attackType;
  final bool isEmergency;

  const VehicleModel({
    required this.id,
    required this.speed,
    required this.acceleration,
    required this.direction,
    required this.latitude,
    required this.longitude,
    required this.trustScore,
    required this.trustStatus,
    required this.lastActivity,
    this.attackType = 'None',
    this.isEmergency = false,
  });

  factory VehicleModel.fromJson(Map<String, dynamic> json) {
    // Resolve location object or lat/long
    double lat = 33.6844;
    double lng = 73.0479;
    if (json['latitude'] != null) {
      lat = (json['latitude'] as num).toDouble();
    } else if (json['location'] is Map) {
      lat = (json['location']['y'] as num?)?.toDouble() ?? 33.6844;
    }
    if (json['longitude'] != null) {
      lng = (json['longitude'] as num).toDouble();
    } else if (json['location'] is Map) {
      lng = (json['location']['x'] as num?)?.toDouble() ?? 73.0479;
    }

    double tScore = (json['trustScore'] as num?)?.toDouble() ??
        (json['trust_score'] as num?)?.toDouble() ??
        (json['current_score'] as num?)?.toDouble() ??
        95.0;

    String tStatus = json['trustStatus'] as String? ??
        json['trust_status'] as String? ??
        (tScore >= 80 ? 'Trusted' : (tScore >= 50 ? 'Suspicious' : 'Untrusted'));

    DateTime activity = DateTime.now();
    if (json['lastActivity'] != null) {
      activity = DateTime.tryParse(json['lastActivity'].toString()) ?? DateTime.now();
    } else if (json['last_activity'] != null) {
      activity = DateTime.tryParse(json['last_activity'].toString()) ?? DateTime.now();
    }

    return VehicleModel(
      id: json['id'] as String? ?? json['vehicle_id'] as String? ?? 'VEH_UNKNOWN',
      speed: (json['speed'] as num?)?.toDouble() ?? 0.0,
      acceleration: (json['acceleration'] as num?)?.toDouble() ?? 0.0,
      direction: json['direction']?.toString() ?? 'North',
      latitude: lat,
      longitude: lng,
      trustScore: tScore,
      trustStatus: tStatus,
      lastActivity: activity,
      attackType: json['attackType'] as String? ?? json['attack_type'] as String? ?? 'None',
      isEmergency: json['isEmergency'] as bool? ??
          (json['vehicle_type'] == 'Ambulance' || json['vehicle_type'] == 'Police'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'speed': speed,
      'acceleration': acceleration,
      'direction': direction,
      'latitude': latitude,
      'longitude': longitude,
      'trustScore': trustScore,
      'trustStatus': trustStatus,
      'lastActivity': lastActivity.toIso8601String(),
      'attackType': attackType,
      'isEmergency': isEmergency,
    };
  }
}
