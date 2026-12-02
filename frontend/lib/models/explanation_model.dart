class ExplanationModel {
  static const String defaultDisclaimer =
      'Interpretability Notice: TreeSHAP and LIME explain how the XGBoost model weighted kinematic features for this prediction. They explain model behavior—not proof of malicious intent or ground truth.';

  final String predictionId;
  final String vehicleId;
  final String licensePlate;
  final String prediction; // 'Normal', 'Suspicious', or 'Malicious'
  final String riskClass; // 3-tier: 'Normal', 'Suspicious', 'Malicious'
  final double confidence;
  final String modelName;
  final String attackType;
  final String severity;
  final String humanReason;
  final Map<String, double> shapValues;
  final Map<String, double> limeValues;
  final String timestamp;
  final bool isOod;
  final List<String> oodFeatures;
  final String disclaimer;

  const ExplanationModel({
    this.predictionId = '',
    required this.vehicleId,
    this.licensePlate = '',
    required this.prediction,
    this.riskClass = '',
    required this.confidence,
    required this.modelName,
    required this.attackType,
    required this.severity,
    required this.humanReason,
    required this.shapValues,
    required this.limeValues,
    this.timestamp = '',
    this.isOod = false,
    this.oodFeatures = const [],
    this.disclaimer = defaultDisclaimer,
  });

  /// Normalized 3-tier classification: 'Normal', 'Suspicious', or 'Malicious'.
  String get effectiveRiskClass {
    if (riskClass.isNotEmpty) return riskClass;
    final lower = prediction.toLowerCase();
    if (lower.contains('malicious')) return 'Malicious';
    if (lower.contains('suspicious') || isOod) return 'Suspicious';
    return 'Normal';
  }

  /// Human-friendly timestamp string (local HH:mm:ss or fallback).
  String get formattedTimestamp {
    if (timestamp.isEmpty) {
      final now = DateTime.now();
      return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    }
    final parsed = DateTime.tryParse(timestamp);
    if (parsed != null) {
      final local = parsed.toLocal();
      return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
          '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}:${local.second.toString().padLeft(2, '0')}';
    }
    return timestamp;
  }

  factory ExplanationModel.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> rawShap = (json['shap_features'] is Map)
        ? Map<String, dynamic>.from(json['shap_features'] as Map)
        : (json['shapValues'] is Map
            ? Map<String, dynamic>.from(json['shapValues'] as Map)
            : {});
    final Map<String, dynamic> rawLime = (json['lime_features'] is Map)
        ? Map<String, dynamic>.from(json['lime_features'] as Map)
        : (json['limeValues'] is Map
            ? Map<String, dynamic>.from(json['limeValues'] as Map)
            : {});
    final List<String> rawOod = (json['ood_features'] is List)
        ? (json['ood_features'] as List).map((e) => e.toString()).toList()
        : const [];

    final pred = json['prediction']?.toString() ?? 'Normal';
    final rClass = json['risk_class']?.toString() ??
        json['riskClass']?.toString() ??
        (pred.toLowerCase().contains('malicious')
            ? 'Malicious'
            : (pred.toLowerCase().contains('suspicious')
                ? 'Suspicious'
                : 'Normal'));

    return ExplanationModel(
      predictionId: json['prediction_id']?.toString() ??
          json['predictionId']?.toString() ??
          '',
      vehicleId: json['vehicle_id']?.toString() ??
          json['vehicleId']?.toString() ??
          json['prediction_id']?.toString() ??
          'VEH_PRED',
      licensePlate: json['license_plate']?.toString() ??
          json['licensePlate']?.toString() ??
          '',
      prediction: pred,
      riskClass: rClass,
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
      modelName:
          json['modelName']?.toString() ?? 'XGBoost + TreeSHAP & LIME',
      attackType: json['attackType']?.toString() ??
          json['attack_type']?.toString() ??
          'None',
      severity: json['severity']?.toString() ??
          (rClass == 'Malicious'
              ? 'Critical'
              : (rClass == 'Suspicious' ? 'High' : 'Low')),
      humanReason: json['humanReason']?.toString() ??
          json['human_explanation']?.toString() ??
          json['explanation']?.toString() ??
          'Kinematic metrics evaluated within expected envelope.',
      shapValues: rawShap.map((k, v) => MapEntry(k, (v as num).toDouble())),
      limeValues: rawLime.map((k, v) => MapEntry(k, (v as num).toDouble())),
      timestamp: json['timestamp']?.toString() ?? '',
      isOod: json['is_ood'] == true || json['isOod'] == true,
      oodFeatures: rawOod,
      disclaimer: json['disclaimer']?.toString() ?? defaultDisclaimer,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'prediction_id': predictionId,
      'vehicleId': vehicleId,
      'licensePlate': licensePlate,
      'prediction': prediction,
      'riskClass': effectiveRiskClass,
      'confidence': confidence,
      'modelName': modelName,
      'attackType': attackType,
      'severity': severity,
      'humanReason': humanReason,
      'shapValues': shapValues,
      'limeValues': limeValues,
      'timestamp': timestamp,
      'is_ood': isOod,
      'ood_features': oodFeatures,
      'disclaimer': disclaimer,
    };
  }
}
