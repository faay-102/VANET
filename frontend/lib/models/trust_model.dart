class TrustAuditEntry {
  final String id;
  final String timestamp;
  final double previousScore;
  final double currentScore;
  final double delta;
  final String trustStatus;
  final String attackType;
  final double confidence;
  final bool isUncertain;
  final double timeDecayFactor;
  final Map<String, double> factors;
  final String reason;

  const TrustAuditEntry({
    required this.id,
    required this.timestamp,
    required this.previousScore,
    required this.currentScore,
    required this.delta,
    required this.trustStatus,
    required this.attackType,
    required this.confidence,
    this.isUncertain = false,
    this.timeDecayFactor = 1.0,
    this.factors = const {},
    required this.reason,
  });

  factory TrustAuditEntry.fromJson(Map<String, dynamic> json) {
    final rawFactors = json['factors'] is Map
        ? (json['factors'] as Map)
            .map((k, v) => MapEntry(k.toString(), (v as num).toDouble()))
        : <String, double>{};
    return TrustAuditEntry(
      id: json['id']?.toString() ?? '',
      timestamp: json['timestamp']?.toString() ?? '',
      previousScore: (json['previous_score'] as num?)?.toDouble() ?? 100.0,
      currentScore: (json['current_score'] as num?)?.toDouble() ?? 100.0,
      delta: (json['delta'] as num?)?.toDouble() ?? 0.0,
      trustStatus: json['trust_status']?.toString() ?? 'Trusted',
      attackType: json['attack_type']?.toString() ?? 'NONE',
      confidence: (json['confidence'] as num?)?.toDouble() ?? 100.0,
      isUncertain: json['is_uncertain'] == true,
      timeDecayFactor:
          (json['time_decay_factor'] as num?)?.toDouble() ?? 1.0,
      factors: rawFactors,
      reason: json['reason']?.toString() ?? 'Trust evaluated.',
    );
  }
}

class TrustModel {
  final String vehicleId;
  final double currentTrust;
  final double previousTrust;
  final double trustChange;
  final String reason;
  final List<double> trustHistory;
  final int attackCount;

  // Section 8: Weighted contributing factors (40% Direct, 30% Hist, 20% Comm, 10% XAI)
  final double directObservation;
  final double historicalBehavior;
  final double communicationConsistency;
  final double xaiConfidence;
  final Map<String, double> weights;
  final double timeDecayFactor;
  final List<TrustAuditEntry> auditLog;

  const TrustModel({
    required this.vehicleId,
    required this.currentTrust,
    required this.previousTrust,
    required this.trustChange,
    required this.reason,
    required this.trustHistory,
    required this.attackCount,
    this.directObservation = 95.0,
    this.historicalBehavior = 95.0,
    this.communicationConsistency = 95.0,
    this.xaiConfidence = 100.0,
    this.weights = const {
      'direct_observation': 0.40,
      'historical_behavior': 0.30,
      'communication_consistency': 0.20,
      'xai_confidence': 0.10,
    },
    this.timeDecayFactor = 1.0,
    this.auditLog = const [],
  });

  String get category {
    if (currentTrust >= 80.0) return 'Trusted';
    if (currentTrust >= 40.0) return 'Suspicious';
    return 'Untrusted';
  }

  factory TrustModel.fromJson(Map<String, dynamic> json) {
    final double cur = (json['currentTrust'] as num?)?.toDouble() ??
        (json['current_score'] as num?)?.toDouble() ??
        (json['trust_score'] as num?)?.toDouble() ??
        100.0;
    final double prev = (json['previousTrust'] as num?)?.toDouble() ??
        (json['previous_score'] as num?)?.toDouble() ??
        cur;
    final double change = (json['trustChange'] as num?)?.toDouble() ??
        (json['delta'] as num?)?.toDouble() ??
        (cur - prev);

    List<double> hist = [];
    if (json['trustHistory'] is List) {
      hist = (json['trustHistory'] as List)
          .map((e) => (e as num).toDouble())
          .toList();
    } else if (json['trust_trend'] is List) {
      hist = (json['trust_trend'] as List)
          .map((e) => (e as num).toDouble())
          .toList();
    } else if (json['history'] is List) {
      hist = (json['history'] as List)
          .map((e) => (e as num).toDouble())
          .toList();
    } else {
      hist = [prev, cur];
    }

    final factors = json['factors'] is Map
        ? Map<String, dynamic>.from(json['factors'] as Map)
        : <String, dynamic>{};
    final rawWeights = json['weights'] is Map
        ? (json['weights'] as Map)
            .map((k, v) => MapEntry(k.toString(), (v as num).toDouble()))
        : const {
            'direct_observation': 0.40,
            'historical_behavior': 0.30,
            'communication_consistency': 0.20,
            'xai_confidence': 0.10,
          };

    final rawAudit = json['audit_log'] is List
        ? (json['audit_log'] as List)
            .whereType<Map>()
            .map((e) => TrustAuditEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <TrustAuditEntry>[];

    return TrustModel(
      vehicleId: json['vehicleId']?.toString() ??
          json['vehicle_id']?.toString() ??
          'UNKNOWN',
      currentTrust: cur,
      previousTrust: prev,
      trustChange: change,
      reason: json['reason']?.toString() ??
          json['status']?.toString() ??
          'Normal evaluation',
      trustHistory: hist,
      attackCount: (json['attackCount'] as num?)?.toInt() ??
          (json['attack_count'] as num?)?.toInt() ??
          0,
      directObservation:
          (factors['direct_observation'] as num?)?.toDouble() ?? cur,
      historicalBehavior:
          (factors['historical_behavior'] as num?)?.toDouble() ?? cur,
      communicationConsistency:
          (factors['communication_consistency'] as num?)?.toDouble() ??
              (cur + 3.0).clamp(0.0, 100.0).toDouble(),
      xaiConfidence: (factors['xai_confidence'] as num?)?.toDouble() ??
          (cur >= 80.0 ? 100.0 : cur),
      weights: rawWeights,
      timeDecayFactor:
          (json['time_decay_factor'] as num?)?.toDouble() ?? 1.0,
      auditLog: rawAudit,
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
      'factors': {
        'direct_observation': directObservation,
        'historical_behavior': historicalBehavior,
        'communication_consistency': communicationConsistency,
        'xai_confidence': xaiConfidence,
      },
      'weights': weights,
      'time_decay_factor': timeDecayFactor,
    };
  }
}
