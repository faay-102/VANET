import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vanet_mobile/models/vehicle_model.dart';
import 'package:vanet_mobile/models/alert_model.dart';

class DriverState {
  final String vehicleId;
  final String licensePlate;
  final String vehicleType;
  final double currentSpeed;
  final double trustScore;
  final String trustStatus;
  final bool isOBUOnline;
  final bool isEmergencyModeActive;
  final List<VehicleModel> nearbyVehicles;
  final List<AlertModel> activeAlerts;
  final List<Map<String, dynamic>> safetyHistory;

  const DriverState({
    this.vehicleId = 'VEH-101',
    this.licensePlate = 'SLW-4821',
    this.vehicleType = 'Sahiwal Autonomous EV',
    this.currentSpeed = 62.0,
    this.trustScore = 0.96,
    this.trustStatus = 'Trusted',
    this.isOBUOnline = true,
    this.isEmergencyModeActive = false,
    this.nearbyVehicles = const [],
    this.activeAlerts = const [],
    this.safetyHistory = const [],
  });

  DriverState copyWith({
    String? vehicleId,
    String? licensePlate,
    String? vehicleType,
    double? currentSpeed,
    double? trustScore,
    String? trustStatus,
    bool? isOBUOnline,
    bool? isEmergencyModeActive,
    List<VehicleModel>? nearbyVehicles,
    List<AlertModel>? activeAlerts,
    List<Map<String, dynamic>>? safetyHistory,
  }) {
    return DriverState(
      vehicleId: vehicleId ?? this.vehicleId,
      licensePlate: licensePlate ?? this.licensePlate,
      vehicleType: vehicleType ?? this.vehicleType,
      currentSpeed: currentSpeed ?? this.currentSpeed,
      trustScore: trustScore ?? this.trustScore,
      trustStatus: trustStatus ?? this.trustStatus,
      isOBUOnline: isOBUOnline ?? this.isOBUOnline,
      isEmergencyModeActive: isEmergencyModeActive ?? this.isEmergencyModeActive,
      nearbyVehicles: nearbyVehicles ?? this.nearbyVehicles,
      activeAlerts: activeAlerts ?? this.activeAlerts,
      safetyHistory: safetyHistory ?? this.safetyHistory,
    );
  }
}

class DriverNotifier extends StateNotifier<DriverState> {
  DriverNotifier()
      : super(
          DriverState(
            nearbyVehicles: [
              VehicleModel(
                id: 'VEH-404',
                speed: 98.4,
                acceleration: 4.2,
                direction: 'West',
                latitude: 30.6752,
                longitude: 73.1120,
                trustScore: 0.22,
                trustStatus: 'Untrusted',
                lastActivity: DateTime.now().subtract(const Duration(seconds: 4)),
                attackType: 'False Speed Injection',
                isEmergency: false,
              ),
              VehicleModel(
                id: 'VEH-202',
                speed: 48.0,
                acceleration: 0.5,
                direction: 'East',
                latitude: 30.6682,
                longitude: 73.1114,
                trustScore: 0.93,
                trustStatus: 'Trusted',
                lastActivity: DateTime.now().subtract(const Duration(seconds: 2)),
                attackType: 'None',
                isEmergency: false,
              ),
              VehicleModel(
                id: 'AMB-911',
                speed: 72.0,
                acceleration: 2.4,
                direction: 'East',
                latitude: 30.6645,
                longitude: 73.1255,
                trustScore: 0.99,
                trustStatus: 'Trusted',
                lastActivity: DateTime.now().subtract(const Duration(seconds: 1)),
                attackType: 'None',
                isEmergency: true,
              ),
              VehicleModel(
                id: 'POL-601',
                speed: 64.0,
                acceleration: 1.2,
                direction: 'South',
                latitude: 30.6745,
                longitude: 73.0990,
                trustScore: 0.98,
                trustStatus: 'Trusted',
                lastActivity: DateTime.now().subtract(const Duration(seconds: 3)),
                attackType: 'None',
                isEmergency: true,
              ),
            ],
            activeAlerts: [
              AlertModel(
                id: 'ALT-SLW-01',
                category: 'Emergency',
                title: 'Rescue 1122 Ambulance Approaching (DHQ Sahiwal)',
                description:
                    'Ambulance AMB-SLW-1122 is heading toward DHQ Hospital via High Street. Please clear lane.',
                severity: 'High',
                timestamp: DateTime.now().subtract(const Duration(minutes: 1)),
                vehicleId: 'AMB-911',
              ),
              AlertModel(
                id: 'ALT-SLW-02',
                category: 'Security',
                title: 'Suspicious Car Near Farid Town Chowk (SLW-7745)',
                description:
                    'Vehicle VEH-404 (Plate SLW-7745) flagged for speed anomaly on GT Road (N-5).',
                severity: 'High',
                timestamp: DateTime.now().subtract(const Duration(minutes: 3)),
                vehicleId: 'VEH-404',
              ),
              AlertModel(
                id: 'ALT-SLW-03',
                category: 'Traffic',
                title: 'Congestion Near Mission Chowk, Sahiwal',
                description:
                    'RSU-02 warns of Farid Town Rd blockage. Safe detour via Stadium Chowk → High Street.',
                severity: 'Medium',
                timestamp: DateTime.now().subtract(const Duration(minutes: 9)),
                vehicleId: 'RSU-02',
              ),
            ],
            safetyHistory: [
              {
                'title': 'Gave Way to Rescue 1122 Ambulance',
                'detail': 'Cleared High Street lane for AMB-SLW-1122 heading to DHQ Hospital Sahiwal.',
                'time': '10 mins ago',
                'type': 'safe',
              },
              {
                'title': 'Fake GPS Roamer Flagged (Plate SLW-7745)',
                'detail': 'Blocked spoofed BSM near Mission Chowk; Sahiwal DPO Patrol informed.',
                'time': '35 mins ago',
                'type': 'warning',
              },
              {
                'title': 'Safe Sahiwal Detour Taken',
                'detail': 'Took Police Lines → Stadium Chowk → Mission Chowk → DHQ Hospital.',
                'time': '2 hours ago',
                'type': 'info',
              },
              {
                'title': 'Trust Score Verified (SLW-4821)',
                'detail': 'Your Sahiwal OBU trust health is 96% (Trusted Vehicle).',
                'time': 'Today, 08:30 AM',
                'type': 'safe',
              },
            ],
          ),
        );

  void toggleEmergencyMode() {
    state = state.copyWith(isEmergencyModeActive: !state.isEmergencyModeActive);
  }

  void updateSpeed(double newSpeed) {
    state = state.copyWith(currentSpeed: newSpeed);
  }

  void dismissAlert(String alertId) {
    state = state.copyWith(
      activeAlerts: state.activeAlerts.where((a) => a.id != alertId).toList(),
    );
  }

  void addLiveAlert(AlertModel alert) {
    final updated = [alert, ...state.activeAlerts];
    // Keep most recent 25 alerts
    state = state.copyWith(
      activeAlerts: updated.length > 25 ? updated.sublist(0, 25) : updated,
    );
  }
}

final driverProvider = StateNotifierProvider<DriverNotifier, DriverState>((ref) {
  return DriverNotifier();
});
