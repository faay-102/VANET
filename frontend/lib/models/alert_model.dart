class AlertModel {
  final String id;
  final String category; // 'Security', 'Emergency', 'Traffic', 'Trust'
  final String title;
  final String description;
  final DateTime timestamp;
  final String severity; // 'High', 'Medium', 'Low'
  final String? vehicleId;

  const AlertModel({
    required this.id,
    required this.category,
    required this.title,
    required this.description,
    required this.timestamp,
    required this.severity,
    this.vehicleId,
  });

  factory AlertModel.fromJson(Map<String, dynamic> json) {
    return AlertModel(
      id: json['id'] as String? ?? 'A-00',
      category: json['category'] as String? ?? 'Security',
      title: json['title'] as String? ?? 'System Alert',
      description: json['description'] as String? ?? json['subtitle'] as String? ?? '',
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString()) ?? DateTime.now()
          : DateTime.now(),
      severity: json['severity'] as String? ?? 'Medium',
      vehicleId: json['vehicleId'] as String? ?? json['vehicle_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'category': category,
      'title': title,
      'description': description,
      'timestamp': timestamp.toIso8601String(),
      'severity': severity,
      'vehicleId': vehicleId,
    };
  }
}
