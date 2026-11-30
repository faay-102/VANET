class ExplanationModel {
  final String vehicleId;
  final String prediction; // 'Normal' or 'Malicious'
  final double confidence;
  final String modelName;
  final String attackType;
  final String severity;
  final String humanReason;
  final Map<String, double> shapValues;
  final Map<String, double> limeValues;

  const ExplanationModel({
    required this.vehicleId,
    required this.prediction,
    required this.confidence,
    required this.modelName,
    required this.attackType,
    required this.severity,
    required this.humanReason,
    required this.shapValues,
    required this.limeValues,
  });

  factory ExplanationModel.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> rawShap = (json['shap_features'] is Map)
        ? json['shap_features'] as Map<String, dynamic>
        : (json['shapValues'] is Map ? json['shapValues'] as Map<String, dynamic> : {});
    Map<String, dynamic> rawLime = (json['lime_features'] is Map)
        ? json['lime_features'] as Map<String, dynamic>
        : (json['limeValues'] is Map ? json['limeValues'] as Map<String, dynamic> : {});

    return ExplanationModel(
      vehicleId: json['vehicleId'] as String? ?? json['prediction_id'] as String? ?? 'VEH_PRED',
      prediction: json['prediction'] as String? ?? 'Normal',
      confidence: (json['confidence'] as num?)?.toDouble() ?? 99.0,
      modelName: json['modelName'] as String? ?? 'XGBoost + TreeSHAP',
      attackType: json['attackType'] as String? ?? json['attack_type'] as String? ?? 'None',
      severity: json['severity'] as String? ?? 'Medium',
      humanReason: json['humanReason'] as String? ??
          json['human_explanation'] as String? ??
          'Kinematic metrics evaluated within expected envelope.',
      shapValues: rawShap.map((k, v) => MapEntry(k, (v as num).toDouble())),
      limeValues: rawLime.map((k, v) => MapEntry(k, (v as num).toDouble())),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'vehicleId': vehicleId,
      'prediction': prediction,
      'confidence': confidence,
      'modelName': modelName,
      'attackType': attackType,
      'severity': severity,
      'humanReason': humanReason,
      'shapValues': shapValues,
      'limeValues': limeValues,
    };
  }
}
