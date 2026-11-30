class TrustModel {
  final String vehicleId;
  final double currentTrust;
  final double previousTrust;
  final double trustChange;
  final String reason;
  final List<double> trustHistory;
  final int attackCount;

  const TrustModel({
    required this.vehicleId,
    required this.currentTrust,
    required this.previousTrust,
    required this.trustChange,
    required this.reason,
    required this.trustHistory,
    required this.attackCount,
  });

  factory TrustModel.fromJson(Map<String, dynamic> json) {
    double cur = (json['currentTrust'] as num?)?.toDouble() ??
        (json['current_score'] as num?)?.toDouble() ??
        (json['trust_score'] as num?)?.toDouble() ??
        100.0;
    double prev = (json['previousTrust'] as num?)?.toDouble() ??
        (json['previous_score'] as num?)?.toDouble() ??
        cur;
    double change = (json['trustChange'] as num?)?.toDouble() ??
        (json['delta'] as num?)?.toDouble() ??
        (cur - prev);

    List<double> hist = [];
    if (json['trustHistory'] is List) {
      hist = (json['trustHistory'] as List).map((e) => (e as num).toDouble()).toList();
    } else if (json['history'] is List) {
      hist = (json['history'] as List).map((e) => (e as num).toDouble()).toList();
    } else {
      hist = [prev, cur];
    }

    return TrustModel(
      vehicleId: json['vehicleId'] as String? ?? json['vehicle_id'] as String? ?? 'UNKNOWN',
      currentTrust: cur,
      previousTrust: prev,
      trustChange: change,
      reason: json['reason'] as String? ?? json['status'] as String? ?? 'Normal evaluation',
      trustHistory: hist,
      attackCount: (json['attackCount'] as num?)?.toInt() ?? (json['attack_count'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'vehicleId': vehicleId,
      'currentTrust': currentTrust,
      'previousTrust': previousTrust,
      'trustChange': trustChange,
      'reason': reason,
      'trustHistory': trustHistory,
      'attackCount': attackCount,
    };
  }
}
