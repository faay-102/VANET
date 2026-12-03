import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vanet_mobile/features/driver/presentation/driver_provider.dart';
import 'package:vanet_mobile/features/simulation/models/simulation_models.dart';
import 'package:vanet_mobile/features/simulation/services/autonomous_safety_controller.dart';
import 'package:vanet_mobile/models/alert_model.dart';
import 'package:vanet_mobile/models/explanation_model.dart';
import 'package:vanet_mobile/services/vanet_api_service.dart';

class SimulationState {
  final SimMapPreset mapPreset;
  final List<SimVehicle> vehicles;
  final List<V2VMessageLog> v2vLogs; // Ordinary 50m V2V BSM & packet delivery logs
  final List<V2VMessageLog> v2iSecurityAlerts; // Controlled multi-hop / V2I network-wide alerts
  final List<ActiveV2VLink> activeLinks;
  final List<AccidentReport> accidentReports;
  final List<PoliceReport> policeReports;
  final List<Rescue1122Alert> rescueAlerts;
  final SmartTrafficIncidentPopupState? incidentPopup;
  final List<SecurityIncident> securityIncidents;
  final List<NetworkBroadcastWave> broadcastWaves;
  final Map<String, ExplanationModel> vehicleExplanations;
  final List<ExplanationModel> explanationHistory;
  final String selectedVehicleId;
  final bool isRunning;
  final bool autonomousSpeedControl;
  final bool showAllV2VRings;
  final bool isNightMode;
  final bool followSelectedCar;
  final Offset? smoothCameraFocus; // Smoothly interpolated follow-cam world center
  final Offset panOffsetMeters; // Manual interactive pan offset in world meters
  final bool showPerceptionSensors; // Autonomous perception cones & safety boxes
  final bool show300mRadar; // 300m situational awareness range (distinct from 50m V2V)
  final bool showMapLabels; // Optional text plates/road names (clean cinematic view when false)
  final bool cleanRoadView; // Unobstructed clear road mode showing vehicles & signals only
  final bool smartTrafficScenarioActive;
  final bool signalLockedForScenario;
  final bool redLightViolationDetected;
  final String? signalPreemptedBy; // Emergency unit ID or 'SAFE-CLEAR' when Smart Signal holds GREEN
  final double impactFlashAgeSec; // 0..3s timer driving collision impact flash animation
  final double simulationElapsedSec; // Elapsed simulation clock (seconds) for [02.5s] event logs
  final double zoomLevel; // 1.0..3.0
  final double playbackSpeed; // 0.5, 1.0, 1.5
  final bool nsSignalGreen;
  final int totalV2VExchanges;
  final int totalNetworkBroadcasts;
  final int acceptedCount;
  final int rejectedCount;
  final int rejectedUnverifiedAlertsCount;
  final int droppedCount;
  final int invalidCount;
  final int expiredCount;
  final String? bannerTitle;
  final String? bannerSubtitle;
  final Color bannerColor;
  final DateTime? bannerExpiresAt;

  const SimulationState({
    required this.mapPreset,
    required this.vehicles,
    this.v2vLogs = const [],
    this.v2iSecurityAlerts = const [],
    this.activeLinks = const [],
    this.accidentReports = const [],
    this.policeReports = const [],
    this.rescueAlerts = const [],
    this.incidentPopup,
    this.securityIncidents = const [],
    this.broadcastWaves = const [],
    this.vehicleExplanations = const {},
    this.explanationHistory = const [],
    this.selectedVehicleId = 'VEH-101',
    this.isRunning = true,
    this.autonomousSpeedControl = true,
    this.showAllV2VRings = false,
    this.isNightMode = true,
    this.followSelectedCar = false,
    this.smoothCameraFocus,
    this.panOffsetMeters = Offset.zero,
    this.showPerceptionSensors = false,
    this.show300mRadar = false,
    this.showMapLabels = false,
    this.cleanRoadView = true,
    this.smartTrafficScenarioActive = false,
    this.signalLockedForScenario = false,
    this.redLightViolationDetected = false,
    this.signalPreemptedBy,
    this.impactFlashAgeSec = 99.0,
    this.simulationElapsedSec = 0.0,
    this.zoomLevel = 1.0,
    this.playbackSpeed = 1.0,
    this.nsSignalGreen = true,
    this.totalV2VExchanges = 0,
    this.totalNetworkBroadcasts = 0,
    this.acceptedCount = 0,
    this.rejectedCount = 0,
    this.rejectedUnverifiedAlertsCount = 0,
    this.droppedCount = 0,
    this.invalidCount = 0,
    this.expiredCount = 0,
    this.bannerTitle,
    this.bannerSubtitle,
    this.bannerColor = const Color(0xFF059669),
    this.bannerExpiresAt,
  });

  SimVehicle get selectedVehicle {
    return vehicles.firstWhere(
      (v) => v.id == selectedVehicleId,
      orElse: () => vehicles.first,
    );
  }

  bool get hasActiveBanner =>
      bannerTitle != null &&
      (bannerExpiresAt == null || DateTime.now().isBefore(bannerExpiresAt!));

  SimulationState copyWith({
    SimMapPreset? mapPreset,
    List<SimVehicle>? vehicles,
    List<V2VMessageLog>? v2vLogs,
    List<V2VMessageLog>? v2iSecurityAlerts,
    List<ActiveV2VLink>? activeLinks,
    List<AccidentReport>? accidentReports,
    List<PoliceReport>? policeReports,
    List<Rescue1122Alert>? rescueAlerts,
    SmartTrafficIncidentPopupState? incidentPopup,
    bool clearIncidentPopup = false,
    List<SecurityIncident>? securityIncidents,
    List<NetworkBroadcastWave>? broadcastWaves,
    Map<String, ExplanationModel>? vehicleExplanations,
    List<ExplanationModel>? explanationHistory,
    String? selectedVehicleId,
    bool? isRunning,
    bool? autonomousSpeedControl,
    bool? showAllV2VRings,
    bool? isNightMode,
    bool? followSelectedCar,
    Offset? smoothCameraFocus,
    bool clearSmoothCamera = false,
    Offset? panOffsetMeters,
    bool? showPerceptionSensors,
    bool? show300mRadar,
    bool? showMapLabels,
    bool? cleanRoadView,
    bool? smartTrafficScenarioActive,
    bool? signalLockedForScenario,
    bool? redLightViolationDetected,
    String? signalPreemptedBy,
    bool clearSignalPreemption = false,
    double? impactFlashAgeSec,
    double? simulationElapsedSec,
    double? zoomLevel,
    double? playbackSpeed,
    bool? nsSignalGreen,
    int? totalV2VExchanges,
    int? totalNetworkBroadcasts,
    int? acceptedCount,
    int? rejectedCount,
    int? rejectedUnverifiedAlertsCount,
    int? droppedCount,
    int? invalidCount,
    int? expiredCount,
    String? bannerTitle,
    String? bannerSubtitle,
    Color? bannerColor,
    DateTime? bannerExpiresAt,
    bool clearBanner = false,
  }) {
    return SimulationState(
      mapPreset: mapPreset ?? this.mapPreset,
      vehicles: vehicles ?? this.vehicles,
      v2vLogs: v2vLogs ?? this.v2vLogs,
      v2iSecurityAlerts: v2iSecurityAlerts ?? this.v2iSecurityAlerts,
      activeLinks: activeLinks ?? this.activeLinks,
      accidentReports: accidentReports ?? this.accidentReports,
      policeReports: policeReports ?? this.policeReports,
      rescueAlerts: rescueAlerts ?? this.rescueAlerts,
      incidentPopup:
          clearIncidentPopup ? null : (incidentPopup ?? this.incidentPopup),
      securityIncidents: securityIncidents ?? this.securityIncidents,
      broadcastWaves: broadcastWaves ?? this.broadcastWaves,
      vehicleExplanations: vehicleExplanations ?? this.vehicleExplanations,
      explanationHistory: explanationHistory ?? this.explanationHistory,
      selectedVehicleId: selectedVehicleId ?? this.selectedVehicleId,
      isRunning: isRunning ?? this.isRunning,
      autonomousSpeedControl:
          autonomousSpeedControl ?? this.autonomousSpeedControl,
      showAllV2VRings: showAllV2VRings ?? this.showAllV2VRings,
      isNightMode: isNightMode ?? this.isNightMode,
      followSelectedCar: followSelectedCar ?? this.followSelectedCar,
      smoothCameraFocus: clearSmoothCamera
          ? null
          : (smoothCameraFocus ?? this.smoothCameraFocus),
      panOffsetMeters: panOffsetMeters ?? this.panOffsetMeters,
      showPerceptionSensors:
          showPerceptionSensors ?? this.showPerceptionSensors,
      show300mRadar: show300mRadar ?? this.show300mRadar,
      showMapLabels: showMapLabels ?? this.showMapLabels,
      cleanRoadView: cleanRoadView ?? this.cleanRoadView,
      smartTrafficScenarioActive:
          smartTrafficScenarioActive ?? this.smartTrafficScenarioActive,
      signalLockedForScenario:
          signalLockedForScenario ?? this.signalLockedForScenario,
      redLightViolationDetected:
          redLightViolationDetected ?? this.redLightViolationDetected,
      signalPreemptedBy: clearSignalPreemption
          ? null
          : (signalPreemptedBy ?? this.signalPreemptedBy),
      impactFlashAgeSec: impactFlashAgeSec ?? this.impactFlashAgeSec,
      simulationElapsedSec: simulationElapsedSec ?? this.simulationElapsedSec,
      zoomLevel: zoomLevel ?? this.zoomLevel,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      nsSignalGreen: nsSignalGreen ?? this.nsSignalGreen,
      totalV2VExchanges: totalV2VExchanges ?? this.totalV2VExchanges,
      totalNetworkBroadcasts:
          totalNetworkBroadcasts ?? this.totalNetworkBroadcasts,
      acceptedCount: acceptedCount ?? this.acceptedCount,
      rejectedCount: rejectedCount ?? this.rejectedCount,
      rejectedUnverifiedAlertsCount:
          rejectedUnverifiedAlertsCount ?? this.rejectedUnverifiedAlertsCount,
      droppedCount: droppedCount ?? this.droppedCount,
      invalidCount: invalidCount ?? this.invalidCount,
      expiredCount: expiredCount ?? this.expiredCount,
      bannerTitle: clearBanner ? null : (bannerTitle ?? this.bannerTitle),
      bannerSubtitle:
          clearBanner ? null : (bannerSubtitle ?? this.bannerSubtitle),
      bannerColor: bannerColor ?? this.bannerColor,
      bannerExpiresAt:
          clearBanner ? null : (bannerExpiresAt ?? this.bannerExpiresAt),
    );
  }
}

class SimulationNotifier extends StateNotifier<SimulationState> {
  final Ref _ref;
  final VanetApiService _apiService;
  Timer? _tickTimer;
  double _elapsedSinceLastBsmLog = 0.0;
  double _elapsedSinceTrustReward = 0.0;
  double _elapsedBlockageCountdown = 0.0;
  double _policeOnSceneElapsed = 0.0;
  double _rescueOnSceneElapsed = 0.0;
  double _roadRestoreElapsed = 0.0;
  double _signalElapsed = 0.0;
  DateTime? _violationDetectedAt;
  double _violationElapsedSec = 0.0;
  final Set<String> _recordedMilestones = {};
  int _spawnCounter = 9;
  int _logSeq = 1;
  int _accidentSeq = 101;
  int _policeSeq = 501;
  int _rescueSeq = 1122;
  final Map<String, DateTime> _pairLastLogged = {};
  final Map<String, DateTime> _pairLastDropped = {};
  final Map<String, DateTime> _lastSafetyActionLogged = {};
  final Map<String, String> _attackerLastArea = {};
  final Set<String> _activeCrashPairs = {};

  static const double _dtSeconds = 0.05; // 20 Hz physics loop
  static const double _visualSpeedScale = 1.0;

  SimulationNotifier(this._ref, this._apiService)
      : super(_buildInitialState(SimMapPreset.presets.first)) {
    _startLoop();
  }

  /// Smart Traffic Management & Accident Detection initial layout:
  /// - N->S Signal: GREEN (VEH-101 passes through intersection)
  /// - E->W Signal: RED (VEH-102 stops lawfully; VIO-901 attempts to break RED)
  /// - VEH-201 & VEH-202 approach bypass turnoffs (will reroute onto Alternative Bypass)
  /// - VEH-203 & VEH-204 are past bypass turnoffs (cannot reroute -> receive Speed Reduction Alert)
  /// - POL-601 (Police) & AMB-701 (Rescue 1122) standby at stations for automatic dispatch.
  static SimulationState _buildSmartTrafficInitialState(SimMapPreset map) {
    final initialVehicles = <SimVehicle>[
      // 1. North -> South Lawful Car (passes on GREEN light)
      SimVehicle(
        id: 'VEH-101',
        licensePlate: 'SLW-4821',
        name: 'North-South Sedan',
        role: 'host',
        category: 'N→S Vehicle',
        securityStatus: 'TRUSTED',
        color: const Color(0xFFF8FAFC),
        position: const Offset(113.5, 24.0),
        headingRad: math.pi / 2,
        routeWaypoints: const [
          Offset(113.5, 8.0),
          Offset(113.5, 22.0),
          Offset(113.5, 85.0),
          Offset(113.5, 148.0),
          Offset(113.5, 162.0),
          Offset(126.5, 162.0),
          Offset(126.5, 148.0),
          Offset(126.5, 85.0),
          Offset(126.5, 22.0),
          Offset(126.5, 8.0),
        ],
        waypointIndex: 2,
        currentSpeedKmh: 48.0,
        targetCruiseSpeedKmh: 48.0,
        previousSpeedKmh: 48.0,
        speedStatus: 'N→S GREEN · PASSING',
        trustScore: 97.0,
        isAutonomous: true,
      ),
      // 2. East -> West Red-Light Violator (breaks RED signal -> causes intersection accident)
      SimVehicle(
        id: 'VIO-901',
        licensePlate: 'LEA-9019',
        name: 'Red-Light Violator',
        role: 'rogue',
        category: 'Violator',
        securityStatus: 'SUSPICIOUS',
        color: const Color(0xFFDC2626),
        position: const Offset(186.0, 78.5),
        headingRad: math.pi,
        routeWaypoints: const [
          Offset(230.0, 78.5),
          Offset(214.0, 78.5),
          Offset(120.0, 78.5),
          Offset(26.0, 78.5),
          Offset(10.0, 78.5),
          Offset(10.0, 91.5),
          Offset(26.0, 91.5),
          Offset(120.0, 91.5),
          Offset(214.0, 91.5),
          Offset(230.0, 91.5),
        ],
        waypointIndex: 2,
        currentSpeedKmh: 64.0,
        targetCruiseSpeedKmh: 64.0,
        previousSpeedKmh: 64.0,
        speedStatus: 'APPROACHING E→W RED',
        trustScore: 36.0,
        isAutonomous: false,
        isRedLightViolator: true,
      ),
      // 3. West -> East Lawful Car stopped obediently at RED signal
      SimVehicle(
        id: 'VEH-102',
        licensePlate: 'SLW-3318',
        name: 'Lawful E↔W Sedan',
        role: 'civilian',
        category: 'Civilian',
        securityStatus: 'TRUSTED',
        color: const Color(0xFFCBD5E1),
        position: const Offset(94.0, 91.5),
        headingRad: 0.0,
        routeWaypoints: const [
          Offset(10.0, 91.5),
          Offset(26.0, 91.5),
          Offset(120.0, 91.5),
          Offset(214.0, 91.5),
          Offset(230.0, 91.5),
          Offset(230.0, 78.5),
          Offset(214.0, 78.5),
          Offset(120.0, 78.5),
          Offset(26.0, 78.5),
          Offset(10.0, 78.5),
        ],
        waypointIndex: 2,
        currentSpeedKmh: 0.0,
        targetCruiseSpeedKmh: 46.0,
        previousSpeedKmh: 0.0,
        speedStatus: 'STOPPED (E↔W RED)',
        trustScore: 95.0,
        isAutonomous: true,
      ),
      // 4. Approaching Car A (can reroute onto North -> East -> South Alternative Bypass)
      SimVehicle(
        id: 'VEH-201',
        licensePlate: 'SLW-7124',
        name: 'Approaching EV (North)',
        role: 'autonomous',
        category: 'Autonomous',
        securityStatus: 'TRUSTED',
        color: const Color(0xFF0EA5E9),
        position: const Offset(54.0, 22.0),
        headingRad: 0.0,
        routeWaypoints: const [
          Offset(26.0, 22.0),
          Offset(113.5, 22.0),
          Offset(113.5, 85.0),
          Offset(113.5, 148.0),
          Offset(26.0, 148.0),
        ],
        waypointIndex: 1,
        currentSpeedKmh: 40.0,
        targetCruiseSpeedKmh: 42.0,
        previousSpeedKmh: 40.0,
        speedStatus: 'APPROACHING N→S',
        trustScore: 95.0,
        isAutonomous: true,
      ),
      // 5. Approaching Car B (clockwise East Bypass -> South Bypass -> West Bypass, NEVER conflicts with VEH-201!)
      SimVehicle(
        id: 'VEH-202',
        licensePlate: 'SLW-6450',
        name: 'Approaching Sedan (East)',
        role: 'autonomous',
        category: 'Autonomous',
        securityStatus: 'TRUSTED',
        color: const Color(0xFF10B981),
        position: const Offset(214.0, 34.0),
        headingRad: math.pi / 2,
        routeWaypoints: const [
          Offset(214.0, 22.0),
          Offset(214.0, 78.5),
          Offset(120.0, 78.5),
          Offset(26.0, 78.5),
          Offset(26.0, 22.0),
        ],
        waypointIndex: 1,
        currentSpeedKmh: 32.0,
        targetCruiseSpeedKmh: 38.0,
        previousSpeedKmh: 32.0,
        speedStatus: 'APPROACHING E→W',
        trustScore: 94.0,
        isAutonomous: true,
      ),
      // 6. Approaching Car C (SOUTH road -> CANNOT reroute -> Traffic Incident Occurred · Slow Down, stops safely South of SE Rescue 1122 gate!)
      SimVehicle(
        id: 'VEH-203',
        licensePlate: 'SLW-5509',
        name: 'South Road Car',
        role: 'civilian',
        category: 'South Approach',
        securityStatus: 'TRUSTED',
        color: const Color(0xFFF59E0B),
        position: const Offset(126.5, 165.0),
        headingRad: -math.pi / 2,
        routeWaypoints: const [
          Offset(126.5, 165.0),
          Offset(126.5, 85.0),
          Offset(126.5, 22.0),
          Offset(26.0, 22.0),
          Offset(26.0, 148.0),
          Offset(126.5, 148.0),
        ],
        waypointIndex: 1,
        currentSpeedKmh: 16.0,
        targetCruiseSpeedKmh: 16.0,
        previousSpeedKmh: 16.0,
        speedStatus: 'APPROACHING S→N',
        trustScore: 92.0,
        isAutonomous: true,
      ),
      // 7. Approaching Car D (EAST road behind violator -> Traffic Incident Occurred · Slow Down)
      SimVehicle(
        id: 'VEH-204',
        licensePlate: 'SLW-2891',
        name: 'East Road Car',
        role: 'civilian',
        category: 'East Approach',
        securityStatus: 'TRUSTED',
        color: const Color(0xFF8B5CF6),
        position: const Offset(230.0, 78.5),
        headingRad: math.pi,
        routeWaypoints: const [
          Offset(230.0, 78.5),
          Offset(120.0, 78.5),
          Offset(26.0, 78.5),
          Offset(26.0, 148.0),
          Offset(214.0, 148.0),
          Offset(214.0, 78.5),
        ],
        waypointIndex: 1,
        currentSpeedKmh: 30.0,
        targetCruiseSpeedKmh: 30.0,
        previousSpeedKmh: 30.0,
        speedStatus: 'APPROACHING E→W',
        trustScore: 93.0,
        isAutonomous: true,
      ),
      // 7b. Approaching Car E (NORTH road behind VEH-101 -> Traffic Incident Occurred · Slow Down)
      SimVehicle(
        id: 'VEH-205',
        licensePlate: 'SLW-8812',
        name: 'North Road Car',
        role: 'civilian',
        category: 'North Approach',
        securityStatus: 'TRUSTED',
        color: const Color(0xFF14B8A6),
        position: const Offset(113.5, 4.0),
        headingRad: math.pi / 2,
        routeWaypoints: const [
          Offset(113.5, 4.0),
          Offset(113.5, 85.0),
          Offset(113.5, 148.0),
          Offset(214.0, 148.0),
          Offset(214.0, 22.0),
          Offset(113.5, 22.0),
        ],
        waypointIndex: 1,
        currentSpeedKmh: 24.0,
        targetCruiseSpeedKmh: 24.0,
        previousSpeedKmh: 24.0,
        speedStatus: 'APPROACHING N→S',
        trustScore: 94.0,
        isAutonomous: true,
      ),
      // 7c. Approaching Car F (WEST road behind VEH-102 -> Traffic Incident Occurred · Slow Down)
      SimVehicle(
        id: 'VEH-206',
        licensePlate: 'SLW-4190',
        name: 'West Road Car',
        role: 'civilian',
        category: 'West Approach',
        securityStatus: 'TRUSTED',
        color: const Color(0xFF6366F1),
        position: const Offset(14.0, 91.5),
        headingRad: 0.0,
        routeWaypoints: const [
          Offset(14.0, 91.5),
          Offset(120.0, 91.5),
          Offset(214.0, 91.5),
          Offset(214.0, 22.0),
          Offset(26.0, 22.0),
          Offset(26.0, 91.5),
        ],
        waypointIndex: 1,
        currentSpeedKmh: 24.0,
        targetCruiseSpeedKmh: 24.0,
        previousSpeedKmh: 24.0,
        speedStatus: 'APPROACHING W→E',
        trustScore: 93.0,
        isAutonomous: true,
      ),
      // 8. Rescue 1122 Ambulance (DIAGONALLY OPPOSITE SE Corner — Bay 1 at Rescue 1122 Hospital!)
      SimVehicle(
        id: 'AMB-701',
        licensePlate: 'RESCUE-1122',
        name: 'Rescue 1122 Ambulance',
        role: 'ambulance',
        category: 'Rescue 1122',
        securityStatus: 'EMERGENCY_VERIFIED',
        color: const Color(0xFFDC2626),
        position: const Offset(141.5, 126.0),
        headingRad: math.pi,
        routeWaypoints: const [
          Offset(141.5, 126.0),
          Offset(126.5, 126.0),
          Offset(126.5, 22.0),
          Offset(214.0, 22.0),
          Offset(214.0, 148.0),
        ],
        waypointIndex: 1,
        currentSpeedKmh: 0.0,
        targetCruiseSpeedKmh: 76.0,
        previousSpeedKmh: 0.0,
        speedStatus: 'RESCUE 1122 STANDBY',
        interceptionStatus: 'STANDBY',
        trustScore: 99.0,
        isAutonomous: true,
        emergencyCredentialVerified: true,
        emergencyCredentialToken: 'VNT1.VANET-CA.AMB-701.HMAC-SHA256',
      ),
      // 9. Police Patrol Unit (DIAGONALLY OPPOSITE NW Corner — Bay 1 at Police Station Thana!)
      SimVehicle(
        id: 'POL-601',
        licensePlate: 'POL-601',
        name: 'Police Patrol Unit',
        role: 'police',
        category: 'Police',
        securityStatus: 'EMERGENCY_VERIFIED',
        color: const Color(0xFF1D4ED8),
        position: const Offset(98.5, 44.0),
        headingRad: 0.0,
        routeWaypoints: const [
          Offset(98.5, 44.0),
          Offset(113.5, 44.0),
          Offset(113.5, 148.0),
          Offset(26.0, 148.0),
          Offset(26.0, 22.0),
        ],
        waypointIndex: 1,
        currentSpeedKmh: 0.0,
        targetCruiseSpeedKmh: 74.0,
        previousSpeedKmh: 0.0,
        speedStatus: 'POLICE STANDBY',
        interceptionStatus: 'STANDBY',
        patrolRouteLabels: const ['Police Station (NW) Standby'],
        trustScore: 98.0,
        isAutonomous: true,
        emergencyCredentialVerified: true,
        emergencyCredentialToken: 'VNT1.VANET-CA.POL-601.HMAC-SHA256',
      ),
    ];

    return SimulationState(
      mapPreset: map,
      vehicles: initialVehicles,
      selectedVehicleId: 'VEH-101',
      isRunning: true,
      autonomousSpeedControl: true,
      isNightMode: true,
      followSelectedCar: false,
      showPerceptionSensors: false,
      show300mRadar: false,
      showMapLabels: false,
      cleanRoadView: true,
      smartTrafficScenarioActive: true,
      signalLockedForScenario: true,
      redLightViolationDetected: false,
      nsSignalGreen: true, // Step 1: N->S GREEN, Step 2: E->W RED
      zoomLevel: 1.0,
    );
  }

  /// Pre-seeds vehicles appropriate for the selected arena.
  static SimulationState _buildInitialState(SimMapPreset map) {
    if (map.id == 'smart_traffic_intersection') {
      return _buildSmartTrafficInitialState(map);
    }
    final loops = map.vehicleLoops;
    final initialVehicles = <SimVehicle>[
      SimVehicle(
        id: 'VEH-101',
        licensePlate: 'VAN-4821',
        name: 'Host Autonomous EV',
        role: 'host',
        category: 'Host',
        securityStatus: 'TRUSTED',
        color: const Color(0xFFF8FAFC),
        position: const Offset(62, 86.5),
        headingRad: 0.0,
        routeWaypoints: loops[0],
        waypointIndex: 1,
        currentSpeedKmh: 50.0,
        targetCruiseSpeedKmh: 56.0,
        previousSpeedKmh: 50.0,
        speedStatus: 'CRUISING',
        trustScore: 96.0,
        isAutonomous: true,
      ),
      SimVehicle(
        id: 'VEH-102',
        licensePlate: 'VAN-9034',
        name: 'Civilian Sedan',
        role: 'civilian',
        category: 'Civilian',
        securityStatus: 'TRUSTED',
        color: const Color(0xFFCBD5E1),
        position: const Offset(122.0, 80.0),
        headingRad: math.pi / 2,
        routeWaypoints: loops[2],
        waypointIndex: 1,
        currentSpeedKmh: 44.0,
        targetCruiseSpeedKmh: 44.0,
        previousSpeedKmh: 44.0,
        speedStatus: 'CRUISING',
        trustScore: 93.0,
        isAutonomous: false,
      ),
      SimVehicle(
        id: 'VEH-103',
        licensePlate: 'VAN-3318',
        name: 'Erratic Van (Suspicious)',
        role: 'suspicious',
        category: 'Suspicious',
        securityStatus: 'SUSPICIOUS',
        color: const Color(0xFFEAB308),
        position: const Offset(164, 73.5),
        headingRad: math.pi,
        routeWaypoints: loops[3],
        waypointIndex: 1,
        currentSpeedKmh: 58.0,
        targetCruiseSpeedKmh: 58.0,
        previousSpeedKmh: 58.0,
        speedStatus: 'JITTERY TELEMETRY',
        trustScore: 58.0,
        isAutonomous: false,
      ),
      SimVehicle(
        id: 'AUTO-204',
        licensePlate: 'VAN-1127',
        name: 'Autonomous Smart Shuttle',
        role: 'autonomous',
        category: 'Autonomous',
        securityStatus: 'TRUSTED',
        color: const Color(0xFF0EA5E9),
        position: const Offset(103.5, 40),
        headingRad: math.pi / 2,
        routeWaypoints: loops[1],
        waypointIndex: 1,
        currentSpeedKmh: 52.0,
        targetCruiseSpeedKmh: 54.0,
        previousSpeedKmh: 52.0,
        speedStatus: 'CRUISING',
        trustScore: 95.0,
        isAutonomous: true,
      ),
      SimVehicle(
        id: 'AMB-701',
        licensePlate: 'AMB-701',
        name: 'Rescue 1122 Ambulance',
        role: 'ambulance',
        category: 'Ambulance',
        securityStatus: 'EMERGENCY_VERIFIED',
        color: const Color(0xFFDC2626),
        position: const Offset(116.5, 134),
        headingRad: -math.pi / 2,
        routeWaypoints: loops[5],
        waypointIndex: 1,
        currentSpeedKmh: 66.0,
        targetCruiseSpeedKmh: 66.0,
        previousSpeedKmh: 66.0,
        speedStatus: 'EMERGENCY CORRIDOR',
        trustScore: 99.0,
        isAutonomous: true,
        emergencyCredentialVerified: true,
        emergencyCredentialToken: 'VNT1.VANET-CA.AMB-701.HMAC-SHA256',
      ),
      SimVehicle(
        id: 'POL-601',
        licensePlate: 'POL-601',
        name: 'Police Patrol Unit',
        role: 'police',
        category: 'Police',
        securityStatus: 'EMERGENCY_VERIFIED',
        color: const Color(0xFF1D4ED8),
        position: const Offset(103.5, 16),
        headingRad: math.pi / 2,
        routeWaypoints: loops[4],
        waypointIndex: 1,
        currentSpeedKmh: 58.0,
        targetCruiseSpeedKmh: 62.0,
        previousSpeedKmh: 58.0,
        speedStatus: 'PATROLLING',
        interceptionStatus: 'PATROLLING',
        patrolRouteLabels: const ['North – South Road'],
        trustScore: 98.0,
        isAutonomous: true,
        emergencyCredentialVerified: true,
        emergencyCredentialToken: 'VNT1.VANET-CA.POL-601.HMAC-SHA256',
      ),
      SimVehicle(
        id: 'ROG-901',
        licensePlate: 'VAN-9019',
        name: 'Rogue Suspect Sedan',
        role: 'rogue',
        category: 'Rogue',
        securityStatus: 'MALICIOUS',
        color: const Color(0xFFB91C1C),
        position: const Offset(164, 86.5),
        headingRad: 0.0,
        routeWaypoints: loops[0],
        waypointIndex: 4,
        currentSpeedKmh: 64.0,
        targetCruiseSpeedKmh: 64.0,
        previousSpeedKmh: 64.0,
        speedStatus: 'ROGUE MONITORED',
        trustScore: 32.0,
        isAutonomous: false,
      ),
    ];

    return SimulationState(
      mapPreset: map,
      vehicles: initialVehicles,
      selectedVehicleId: 'VEH-101',
      isRunning: true,
      autonomousSpeedControl: true,
      isNightMode: true,
      followSelectedCar: false,
      showPerceptionSensors: false,
      show300mRadar: false,
      showMapLabels: false,
      cleanRoadView: true,
      zoomLevel: 1.0,
    );
  }

  void _startLoop() {
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(
      const Duration(milliseconds: 50),
      (_) => _tick(),
    );
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    super.dispose();
  }

  // ===========================================================================
  // PUBLIC CONTROLS (Pure Autonomous Simulation — No Manual Vehicle Movement)
  // ===========================================================================

  void switchMap(SimMapPreset preset) {
    _pairLastLogged.clear();
    _pairLastDropped.clear();
    _lastSafetyActionLogged.clear();
    _attackerLastArea.clear();
    _activeCrashPairs.clear();
    _elapsedBlockageCountdown = 0.0;
    _policeOnSceneElapsed = 0.0;
    _rescueOnSceneElapsed = 0.0;
    _roadRestoreElapsed = 0.0;
    _violationDetectedAt = null;
    _violationElapsedSec = 0.0;
    _recordedMilestones.clear();
    _signalElapsed = 0.0;
    _spawnCounter = 9;
    state = _buildInitialState(preset);
  }

  /// Launches the complete 10-step Smart Traffic Management & Accident Detection simulation:
  /// N->S GREEN, E->W RED, Red-Light Violation, Auto Accident Detection, Police Report,
  /// Rescue 1122 SOS, 5-min Road Blockage Notification, Alternative Route Suggestion & Speed Warning.
  void runSmartTrafficAccidentScenario() {
    final smartMap = SimMapPreset.presets.firstWhere(
      (m) => m.id == 'smart_traffic_intersection',
      orElse: () => SimMapPreset.presets.first,
    );
    switchMap(smartMap);
  }

  void toggleCleanRoadView() {
    final next = !state.cleanRoadView;
    state = state.copyWith(
      cleanRoadView: next,
      showPerceptionSensors: next ? false : state.showPerceptionSensors,
      showMapLabels: next ? false : state.showMapLabels,
      showAllV2VRings: next ? false : state.showAllV2VRings,
      show300mRadar: next ? false : state.show300mRadar,
    );
  }

  void dismissIncidentPopup() {
    if (state.incidentPopup != null) {
      state = state.copyWith(
        incidentPopup: state.incidentPopup!.copyWith(isActive: false),
      );
    }
  }

  void reopenIncidentPopup() {
    if (state.incidentPopup != null) {
      state = state.copyWith(
        incidentPopup: state.incidentPopup!.copyWith(isActive: true),
      );
    }
  }

  void togglePlayPause() {
    state = state.copyWith(isRunning: !state.isRunning);
  }

  void toggleAutonomousSpeedControl() {
    final next = !state.autonomousSpeedControl;
    state = state.copyWith(
      autonomousSpeedControl: next,
      bannerTitle: next
          ? 'Autonomous Speed Variation ENABLED (Speed-Up ↑ & Brake ↓)'
          : 'Autonomous Speed Variation DISABLED',
      bannerSubtitle: next
          ? 'Autonomous cars dynamically speed up or brake using 50m Haversine V2V telemetry.'
          : 'Autonomous cars holding fixed speed — organic collisions can occur.',
      bannerColor: next ? const Color(0xFF059669) : const Color(0xFFD97706),
      bannerExpiresAt: DateTime.now().add(const Duration(seconds: 4)),
    );
  }

  void toggleShowAllRings() {
    final next = !state.showAllV2VRings;
    state = state.copyWith(
      showAllV2VRings: next,
      cleanRoadView: next ? false : state.cleanRoadView,
    );
  }

  void toggleNightMode() {
    state = state.copyWith(isNightMode: !state.isNightMode);
  }

  void toggleFollowCar() {
    final next = !state.followSelectedCar;
    state = state.copyWith(
      followSelectedCar: next,
      panOffsetMeters: next ? Offset.zero : state.panOffsetMeters,
      zoomLevel: next && state.zoomLevel < 1.5 ? 1.65 : state.zoomLevel,
    );
  }

  void togglePerceptionSensors() {
    final next = !state.showPerceptionSensors;
    state = state.copyWith(
      showPerceptionSensors: next,
      cleanRoadView: next ? false : state.cleanRoadView,
    );
  }

  void toggle300mRadar() {
    final next = !state.show300mRadar;
    state = state.copyWith(
      show300mRadar: next,
      cleanRoadView: next ? false : state.cleanRoadView,
    );
  }

  void toggleMapLabels() {
    final next = !state.showMapLabels;
    state = state.copyWith(
      showMapLabels: next,
      cleanRoadView: next ? false : state.cleanRoadView,
    );
  }

  void setZoomLevel(double zoom) {
    final clamped = zoom.clamp(1.0, 3.0).toDouble();
    state = state.copyWith(
      zoomLevel: clamped,
      followSelectedCar: clamped <= 1.05 ? false : state.followSelectedCar,
      panOffsetMeters: clamped <= 1.05 ? Offset.zero : state.panOffsetMeters,
    );
  }

  void panCameraBy(Offset deltaWorldMeters) {
    final maxPanX = state.mapPreset.worldWidthMeters * 0.45;
    final maxPanY = state.mapPreset.worldHeightMeters * 0.45;
    final nextPan = Offset(
      (state.panOffsetMeters.dx + deltaWorldMeters.dx)
          .clamp(-maxPanX, maxPanX)
          .toDouble(),
      (state.panOffsetMeters.dy + deltaWorldMeters.dy)
          .clamp(-maxPanY, maxPanY)
          .toDouble(),
    );
    state = state.copyWith(
      followSelectedCar: false,
      clearSmoothCamera: true,
      panOffsetMeters: nextPan,
    );
  }

  void zoomIn() {
    final next = (state.zoomLevel + 0.35).clamp(1.0, 3.0).toDouble();
    state = state.copyWith(zoomLevel: next);
  }

  void zoomOut() {
    final next = (state.zoomLevel - 0.35).clamp(1.0, 3.0).toDouble();
    state = state.copyWith(
      zoomLevel: next,
      followSelectedCar: next <= 1.05 ? false : state.followSelectedCar,
      panOffsetMeters: next <= 1.05 ? Offset.zero : state.panOffsetMeters,
    );
  }

  void resetCamera() {
    state = state.copyWith(
      zoomLevel: 1.0,
      followSelectedCar: false,
      clearSmoothCamera: true,
      panOffsetMeters: Offset.zero,
    );
  }

  void cyclePlaybackSpeed() {
    final next = state.playbackSpeed == 1.0
        ? 0.5
        : (state.playbackSpeed == 0.5 ? 1.5 : 1.0);
    state = state.copyWith(playbackSpeed: next);
  }

  void runDemoScenario(String scenarioKey) {
    switch (scenarioKey) {
      case 'smart_traffic_accident':
        runSmartTrafficAccidentScenario();
        break;
      case 'normal':
        final circleMap = SimMapPreset.presets.firstWhere(
          (m) => m.id == 'four_road_circle',
          orElse: () => SimMapPreset.presets.last,
        );
        switchMap(circleMap);
        state = state.copyWith(
          bannerTitle: 'Scenario: Calm Smart Traffic Corridor',
          bannerSubtitle:
              '7 vehicle categories exchanging 50m geodesic Haversine V2V telemetry.',
          bannerColor: const Color(0xFF059669),
          bannerExpiresAt: DateTime.now().add(const Duration(seconds: 4)),
        );
        break;
      case 'rear_speedup':
        if (!state.autonomousSpeedControl) {
          state = state.copyWith(autonomousSpeedControl: true);
        }
        spawnRecklessDriverScenario();
        state = state.copyWith(followSelectedCar: true, zoomLevel: 1.65);
        break;
      case 'fake_roamer':
        triggerAttack(
          attackerId: 'ROG-901',
          attackType: 'Fake GPS / Position Spoofing',
        );
        break;
      case 'organic_crash':
        final circleMap = SimMapPreset.presets.firstWhere(
          (m) => m.id == 'four_road_circle',
          orElse: () => SimMapPreset.presets.last,
        );
        switchMap(circleMap);
        state = state.copyWith(autonomousSpeedControl: false);
        spawnRecklessDriverScenario();
        break;
      case 'verified_ambulance':
        final circleMap = SimMapPreset.presets.firstWhere(
          (m) => m.id == 'four_road_circle',
          orElse: () => SimMapPreset.presets.last,
        );
        switchMap(circleMap);
        _runVerifiedAmbulanceScenario();
        break;
      case 'fake_emergency_reject':
        final circleMap = SimMapPreset.presets.firstWhere(
          (m) => m.id == 'four_road_circle',
          orElse: () => SimMapPreset.presets.last,
        );
        switchMap(circleMap);
        selectVehicle('ROG-901');
        triggerFakeEmergencyClaimDemo();
        state = state.copyWith(followSelectedCar: true, zoomLevel: 1.5);
        break;
    }
  }

  /// Section 16 Scenario 5: Verified Ambulance Emergency Route (HMAC-SHA256 verified AMB-701
  /// + live A* / Dijkstra backend routing + autonomous yielding by nearby vehicles).
  Future<void> _runVerifiedAmbulanceScenario() async {
    final now = DateTime.now();
    final amb = state.vehicles.firstWhere(
      (v) => v.id == 'AMB-701' || v.role == 'ambulance',
      orElse: () => state.vehicles.first,
    );
    final (lat, lng) = state.mapPreset.metersToGps(amb.position);
    final area = state.mapPreset.nearestAreaName(amb.position);

    final route = await _apiService.getRecommendedRoute(
      vehicleId: amb.id,
      source: 'A',
      destination: 'F',
      vehicleType: 'Ambulance',
      algorithm: 'astar',
    );
    if (!mounted) return;

    final routeDesc = route != null
        ? '${route.displayRecommendedNames.join(" → ")} (${route.distance}, ETA ${route.eta})'
        : 'Police Lines → Stadium Chowk → Mission Chowk → DHQ Hospital';

    final emgMsg = V2VMessageLog(
      id: 'V2I-EMG-${_logSeq++}',
      senderId: amb.id,
      senderPlate: amb.licensePlate,
      receiverId: 'ALL (${state.vehicles.length} VEHICLES)',
      distanceMeters: 0.0,
      senderSpeedKmh: 82.0,
      headingDeg: amb.headingDeg,
      gpsLat: lat,
      gpsLng: lng,
      areaName: area,
      messageType: 'EMERGENCY_APPROACH',
      channel: 'V2I_MULTIHOP',
      payloadText:
          '🚑 VERIFIED EMERGENCY [${amb.id} · HMAC-SHA256 VALID]: Priority corridor $routeDesc. Nearby autonomous cars safely yielding!',
      accepted: true,
      deliveryStatus: V2VDeliveryStatus.accepted,
      statusReason: 'Cryptographic emergency credential verified (Sahiwal-Emergency-CA)',
      isNetworkWide: true,
      timestamp: now,
    );

    // Compute true road-network emergency corridor via Central Circle to Trauma Hospital
    const traumaRoadEntry = Offset(116.5, 24);
    final (ambWaypoints, ambRouteLabels) = _computePoliceNetworkRoute(
      state.mapPreset,
      amb.position,
      traumaRoadEntry,
    );

    final updatedVehicles = state.vehicles.map((v) {
      if (v.id == amb.id) {
        return v.copyWith(
          targetCruiseSpeedKmh: 84.0,
          currentSpeedKmh: 80.0,
          speedStatus: 'VERIFIED EMERGENCY CORRIDOR',
          emergencyCredentialVerified: true,
          activeDispatchRoute: ambWaypoints,
          patrolRouteLabels: ambRouteLabels,
          destinationLabel: 'Trauma Hospital',
        );
      }
      final inbox = [emgMsg, ...v.receivedMessages];
      return v.copyWith(
        receivedMessages: inbox.length > 40 ? inbox.sublist(0, 40) : inbox,
      );
    }).toList();

    final wave = NetworkBroadcastWave(
      id: 'EMG-WAVE-${now.millisecondsSinceEpoch}',
      origin: amb.position,
      radiusMeters: 12.0,
      color: const Color(0xFF2563EB),
      label: 'VERIFIED AMBULANCE ${amb.id} · GREEN CORRIDOR',
    );

    state = state.copyWith(
      vehicles: updatedVehicles,
      selectedVehicleId: amb.id,
      followSelectedCar: true,
      zoomLevel: 1.5,
      v2iSecurityAlerts: [emgMsg, ...state.v2iSecurityAlerts],
      broadcastWaves: [...state.broadcastWaves, wave],
      totalNetworkBroadcasts: state.totalNetworkBroadcasts + 1,
      bannerTitle: '🚑 VERIFIED AMBULANCE (${amb.id}) — A* PRIORITY CORRIDOR',
      bannerSubtitle: 'HMAC-SHA256 verified · Route: $routeDesc',
      bannerColor: const Color(0xFF2563EB),
      bannerExpiresAt: now.add(const Duration(seconds: 8)),
    );
  }

  void selectVehicle(String vehicleId) {
    if (state.vehicles.any((v) => v.id == vehicleId)) {
      state = state.copyWith(selectedVehicleId: vehicleId);
    }
  }

  void toggleVehicleAutonomous(String vehicleId) {
    final updated = state.vehicles.map((v) {
      if (v.id == vehicleId) {
        return v.copyWith(isAutonomous: !v.isAutonomous);
      }
      return v;
    }).toList();
    state = state.copyWith(vehicles: updated);
  }

  /// Adds any of the 7 vehicle categories onto the active Sahiwal corridor.
  void addVehicle({String role = 'civilian'}) {
    _spawnCounter++;
    final loops = state.mapPreset.vehicleLoops;
    final loop = loops[_spawnCounter % loops.length];
    final startPos = loop.first;
    final nextWp = loop[1 % loop.length];
    final heading = math.atan2(nextWp.dy - startPos.dy, nextWp.dx - startPos.dx);

    final String id;
    final String plate;
    final String name;
    final String category;
    final String secStatus;
    final Color color;
    final double cruise;
    final double trust;
    final bool auto;

    switch (role) {
      case 'autonomous':
        id = 'AUTO-${200 + _spawnCounter}';
        plate = 'SLW-${3100 + _spawnCounter * 37}';
        name = 'Autonomous EV #$_spawnCounter';
        category = 'Autonomous';
        secStatus = 'TRUSTED';
        color = const Color(0xFF6366F1);
        cruise = 64.0;
        trust = 95.0;
        auto = true;
        break;
      case 'ambulance':
        id = 'AMB-${700 + _spawnCounter}';
        plate = 'AMB-SLW-${700 + _spawnCounter}';
        name = 'Rescue 1122 #$_spawnCounter';
        category = 'Ambulance';
        secStatus = 'EMERGENCY_VERIFIED';
        color = const Color(0xFFDC2626);
        cruise = 74.0;
        trust = 99.0;
        auto = true;
        break;
      case 'police':
        id = 'POL-${600 + _spawnCounter}';
        plate = 'POL-SLW-${600 + _spawnCounter}';
        name = 'Sahiwal Police #$_spawnCounter';
        category = 'Police';
        secStatus = 'EMERGENCY_VERIFIED';
        color = const Color(0xFF1D4ED8);
        cruise = 70.0;
        trust = 98.0;
        auto = true;
        break;
      case 'suspicious':
        id = 'VEH-${100 + _spawnCounter}';
        plate = 'SLW-${4400 + _spawnCounter * 29}';
        name = 'Suspicious Car #$_spawnCounter';
        category = 'Suspicious';
        secStatus = 'SUSPICIOUS';
        color = const Color(0xFFD97706);
        cruise = 68.0;
        trust = 56.0;
        auto = false;
        break;
      case 'rogue':
        id = 'ROG-${900 + _spawnCounter}';
        plate = 'SLW-${9100 + _spawnCounter * 17}';
        name = 'Rogue Vehicle #$_spawnCounter';
        category = 'Rogue';
        secStatus = 'MALICIOUS';
        color = const Color(0xFF991B1B);
        cruise = 76.0;
        trust = 28.0;
        auto = false;
        break;
      default:
        id = 'VEH-${100 + _spawnCounter}';
        plate = 'SLW-${5200 + _spawnCounter * 43}';
        name = 'Sahiwal Civilian #$_spawnCounter';
        category = 'Civilian';
        secStatus = 'TRUSTED';
        color = const Color(0xFF0EA5E9);
        cruise = 56.0 + (_spawnCounter % 3) * 6.0;
        trust = 92.0;
        auto = false;
    }

    final newCar = SimVehicle(
      id: id,
      licensePlate: plate,
      name: name,
      role: role,
      category: category,
      securityStatus: secStatus,
      color: color,
      position: startPos,
      headingRad: heading,
      routeWaypoints: loop,
      waypointIndex: 1 % loop.length,
      currentSpeedKmh: cruise,
      targetCruiseSpeedKmh: cruise,
      previousSpeedKmh: cruise,
      speedStatus: role == 'police' ? 'PATROLLING' : 'CRUISING',
      trustScore: trust,
      isAutonomous: auto,
    );

    state = state.copyWith(
      vehicles: [...state.vehicles, newCar],
      selectedVehicleId: newCar.id,
      bannerTitle: 'Added $id ($category · Plate $plate)',
      bannerSubtitle:
          'Active Sahiwal fleet: ${state.vehicles.length + 1} vehicles · Exchanging 50m Haversine V2V BSMs.',
      bannerColor: const Color(0xFF2563EB),
      bannerExpiresAt: DateTime.now().add(const Duration(seconds: 3)),
    );
  }

  void spawnRecklessDriverScenario() {
    _spawnCounter++;
    final host = state.vehicles.firstWhere(
      (v) => v.isAutonomous && !v.isCrashed && !v.isEmergency,
      orElse: () => state.vehicles.first,
    );
    final backDir = Offset(-math.cos(host.headingRad), -math.sin(host.headingRad));
    final spawnPos = Offset(
      (host.position.dx + backDir.dx * 34.0)
          .clamp(22.0, state.mapPreset.worldWidthMeters - 22.0),
      (host.position.dy + backDir.dy * 34.0)
          .clamp(22.0, state.mapPreset.worldHeightMeters - 22.0),
    );
    final plate = 'SLW-${8800 + _spawnCounter * 19}';
    final id = 'REC-${900 + _spawnCounter}';

    final reckless = SimVehicle(
      id: id,
      licensePlate: plate,
      name: 'Reckless Speeder',
      role: 'suspicious',
      category: 'Suspicious',
      securityStatus: 'SUSPICIOUS',
      color: const Color(0xFFB91C1C),
      position: spawnPos,
      headingRad: host.headingRad,
      routeWaypoints: host.routeWaypoints,
      waypointIndex: host.waypointIndex,
      currentSpeedKmh: 108.0,
      targetCruiseSpeedKmh: 108.0,
      previousSpeedKmh: 108.0,
      speedStatus: 'SPEEDING (RECKLESS)',
      trustScore: 42.0,
      isAutonomous: false,
    );

    state = state.copyWith(
      vehicles: [...state.vehicles, reckless],
      selectedVehicleId: host.id,
      bannerTitle:
          'Reckless Speeder [Plate $plate] Closing Behind ${host.id} (${host.licensePlate})!',
      bannerSubtitle: state.autonomousSpeedControl
          ? 'Watch ${host.id} detect via 50m V2V and SPEED UP ↑ to avoid rear collision!'
          : 'Auto Speed is OFF — vehicles may collide organically and stop!',
      bannerColor: const Color(0xFFEA580C),
      bannerExpiresAt: DateTime.now().add(const Duration(seconds: 5)),
    );
  }

  /// Launches a fake-message attack -> Multi-hop V2I network-wide alert to EVERY vehicle
  /// + Police DPO dispatch + live FastAPI XGBoost/TreeSHAP/LIME verification.
  void triggerAttack({
    String? attackerId,
    String attackType = 'Fake GPS / Position Spoofing',
  }) {
    final targetId = attackerId ??
        state.vehicles
            .firstWhere(
              (v) => v.role == 'rogue' && !v.isAttacking,
              orElse: () => state.vehicles.firstWhere(
                (v) => !v.isEmergency && !v.isAttacking && v.id != 'VEH-101',
                orElse: () => state.vehicles.first,
              ),
            )
            .id;

    final attacker = state.vehicles.firstWhere(
      (v) => v.id == targetId,
      orElse: () => state.vehicles.first,
    );

    final (lat, lng) = state.mapPreset.metersToGps(attacker.position);
    final roadName = state.mapPreset.nearestRoadName(attacker.position);
    final areaName = state.mapPreset.nearestAreaName(attacker.position);
    _attackerLastArea[attacker.id] = areaName;

    final now = DateTime.now();
    final isSpeedAttack = attackType.toLowerCase().contains('speed');
    final newTrust = isSpeedAttack ? 21.0 : 14.0;
    final newSpeed = isSpeedAttack ? 138.0 : attacker.currentSpeedKmh;

    final otherVehicles =
        state.vehicles.where((v) => v.id != attacker.id).toList();
    final policeUnit = state.vehicles.firstWhere(
      (v) => v.role == 'police',
      orElse: () => state.vehicles.last,
    );

    final reportId = 'POL-${_policeSeq++}';
    final evidence = isSpeedAttack
        ? 'Plate [${attacker.licensePlate}] (${attacker.id}) roaming in $areaName sending FAKE speed 138 km/h (Trust -> ${newTrust.toStringAsFixed(0)}%)'
        : 'Plate [${attacker.licensePlate}] (${attacker.id}) roaming in $areaName sending FAKE GPS messages on $roadName (VeReMi-16 · Trust -> ${newTrust.toStringAsFixed(0)}%)';

    // Controlled V2I / Multi-Hop Network-Wide Security Alert (kept strictly separate from 50m V2V BSMs!)
    final networkAlertMsg = V2VMessageLog(
      id: 'V2I-ATK-${_logSeq++}',
      senderId: 'RSU-V2I-MESH',
      senderPlate: attacker.licensePlate,
      receiverId: 'ALL (${otherVehicles.length}/${otherVehicles.length})',
      distanceMeters: 0.0,
      senderSpeedKmh: newSpeed,
      headingDeg: attacker.headingDeg,
      gpsLat: lat,
      gpsLng: lng,
      areaName: areaName,
      messageType: 'ATTACK_ALERT',
      channel: 'V2I_MULTIHOP',
      payloadText:
          '⚠ V2I MULTI-HOP ALERT: Rogue Plate [${attacker.licensePlate}] (${attacker.id}) roaming in $areaName ($roadName) sending $attackType! Stay safe & ignore its signals.',
      accepted: true,
      deliveryStatus: V2VDeliveryStatus.accepted,
      statusReason: 'Propagated via RSU-01..04 V2I multi-hop security mesh',
      isNetworkWide: true,
      timestamp: now,
    );

    final policeDispatchMsg = V2VMessageLog(
      id: 'V2I-POL-${_logSeq++}',
      senderId: 'VANET-IDS',
      senderPlate: attacker.licensePlate,
      receiverId: policeUnit.id,
      distanceMeters:
          state.mapPreset.geodesicDistanceMeters(policeUnit.position, attacker.position),
      senderSpeedKmh: newSpeed,
      headingDeg: attacker.headingDeg,
      gpsLat: lat,
      gpsLng: lng,
      areaName: areaName,
      messageType: 'POLICE_DISPATCH',
      channel: 'V2I_MULTIHOP',
      payloadText:
          'POLICE DISPATCH [$reportId]: Intercept Plate [${attacker.licensePlate}] (${attacker.id}) roaming in $areaName ($roadName) — $attackType.',
      accepted: true,
      deliveryStatus: V2VDeliveryStatus.accepted,
      statusReason: 'Direct encrypted V2I dispatch to Sahiwal Police DPO',
      isNetworkWide: true,
      timestamp: now,
    );

    final initialSighting = RoamingAreaPoint(
      areaName: areaName,
      roadName: roadName,
      gpsLat: lat,
      gpsLng: lng,
      timestamp: now,
    );

    final (dispatchWaypoints, dispatchLabels) = _computePoliceNetworkRoute(
      state.mapPreset,
      policeUnit.position,
      attacker.position,
    );

    final incidentId = 'INC-${_policeSeq}';
    final securityIncident = SecurityIncident(
      incidentId: incidentId,
      offenderId: attacker.id,
      offenderPlate: attacker.licensePlate,
      detectedBehavior: attackType,
      detectionLat: lat,
      detectionLng: lng,
      detectionRoad: roadName,
      detectionArea: areaName,
      lastKnownLat: lat,
      lastKnownLng: lng,
      lastKnownArea: areaName,
      roamingAreaHistory: [initialSighting],
      detectionTime: now,
      evidence: evidence,
      confidence: 95.8,
      verificationStatus: 'VERIFIED_AUTHORITY',
      signatureValid: true,
      notifiedVehiclesCount: otherVehicles.length,
      responseLogs: [
        'RSU-V2I-MESH signed & verified security alert (HMAC-SHA256 valid)',
        'All ${otherVehicles.length} vehicles validated signature & quarantined ${attacker.id}',
        'Police ${policeUnit.id} dispatched via ${dispatchLabels.join(" → ")}',
      ],
    );

    final policeReport = PoliceReport(
      id: reportId,
      offenderId: attacker.id,
      offenderPlate: attacker.licensePlate,
      misbehaviorType: attackType,
      roadName: roadName,
      areaName: areaName,
      gpsLat: lat,
      gpsLng: lng,
      evidence: evidence,
      assignedUnit: policeUnit.id,
      status: 'EN_ROUTE',
      roamingAreaHistory: [initialSighting],
      patrolRoute: dispatchLabels,
      distanceToTargetMeters: state.mapPreset
          .geodesicDistanceMeters(policeUnit.position, attacker.position),
      timestamp: now,
    );

    final updatedVehicles = state.vehicles.map((v) {
      if (v.id == attacker.id) {
        final spoofSent = V2VMessageLog(
          id: 'TX-ATK-${_logSeq++}',
          senderId: attacker.id,
          senderPlate: attacker.licensePlate,
          receiverId: 'NEARBY_PEERS',
          distanceMeters: 0.0,
          senderSpeedKmh: newSpeed,
          headingDeg: attacker.headingDeg,
          gpsLat: lat,
          gpsLng: lng,
          areaName: areaName,
          messageType: 'ATTACK_ALERT',
          channel: 'V2V_50M',
          payloadText: 'TX SPOOFED BSM: $attackType on $roadName',
          accepted: false,
          deliveryStatus: V2VDeliveryStatus.rejected,
          statusReason: 'Flagged & rejected by IDS',
          isNetworkWide: false,
          timestamp: now,
        );
        final sent = [spoofSent, ...v.sentMessages];
        return v.copyWith(
          securityStatus: 'MALICIOUS',
          isAttacking: true,
          attackType: attackType,
          detectionPosition: attacker.position,
          trustScore: newTrust,
          currentSpeedKmh: newSpeed,
          targetCruiseSpeedKmh: isSpeedAttack ? 98.0 : v.targetCruiseSpeedKmh,
          speedStatus: 'FAKE MSGS · ${attacker.licensePlate}',
          sentMessages: sent.length > 40 ? sent.sublist(0, 40) : sent,
        );
      }

      final inbox = <V2VMessageLog>[
        networkAlertMsg,
        if (v.role == 'police') policeDispatchMsg,
        ...v.receivedMessages,
      ];
      return v.copyWith(
        policeTargetId: v.role == 'police' ? attacker.id : v.policeTargetId,
        interceptionStatus:
            v.role == 'police' ? 'EN_ROUTE' : v.interceptionStatus,
        activeDispatchRoute: v.role == 'police'
            ? dispatchWaypoints
            : v.activeDispatchRoute,
        patrolRouteLabels:
            v.role == 'police' ? dispatchLabels : v.patrolRouteLabels,
        destinationLabel: v.role == 'police'
            ? 'Intercept ${attacker.licensePlate}'
            : v.destinationLabel,
        speedStatus: v.role == 'police'
            ? 'EN ROUTE → ${attacker.licensePlate}'
            : v.speedStatus,
        receivedMessages: inbox.length > 40 ? inbox.sublist(0, 40) : inbox,
      );
    }).toList();

    final wave = NetworkBroadcastWave(
      id: 'WAVE-${now.millisecondsSinceEpoch}',
      origin: attacker.position,
      radiusMeters: 12.0,
      color: const Color(0xFFDC2626),
      label: 'VERIFIED ALERT · PLATE ${attacker.licensePlate} IN $areaName',
    );

    final updatedV2i = [
      policeDispatchMsg,
      networkAlertMsg,
      ...state.v2iSecurityAlerts,
    ];

    state = state.copyWith(
      vehicles: updatedVehicles,
      v2iSecurityAlerts:
          updatedV2i.length > 150 ? updatedV2i.sublist(0, 150) : updatedV2i,
      policeReports: [policeReport, ...state.policeReports],
      securityIncidents: [securityIncident, ...state.securityIncidents],
      broadcastWaves: [...state.broadcastWaves, wave],
      totalNetworkBroadcasts: state.totalNetworkBroadcasts + 1,
      bannerTitle:
          '⚠ VERIFIED ROGUE ALERT · $areaName · PLATE [${attacker.licensePlate}]',
      bannerSubtitle:
          '${attacker.id} ($attackType) on $roadName · POL-601 navigating via ${dispatchLabels.join(" → ")}!',
      bannerColor: const Color(0xFFDC2626),
      bannerExpiresAt: now.add(const Duration(seconds: 8)),
    );

    _ref.read(driverProvider.notifier).addLiveAlert(
          AlertModel(
            id: reportId,
            category: 'Security',
            title:
                'Rogue Car Plate [${attacker.licensePlate}] Roaming in $areaName',
            description:
                '${attacker.id} (Plate ${attacker.licensePlate}) is sending $attackType on $roadName. All ${state.vehicles.length} vehicles warned via V2I & Police ${policeUnit.id} dispatched.',
            timestamp: now,
            severity: 'Critical',
            vehicleId: attacker.id,
          ),
        );

    _apiService.postAttackBroadcast(
      attackerId: attacker.id,
      licensePlate: attacker.licensePlate,
      attackType: attackType,
      gpsLat: lat,
      gpsLng: lng,
      roadName: roadName,
      areaName: areaName,
      trustScore: newTrust,
      notifiedVehicles: otherVehicles.map((v) => v.id).toList(),
      evidence: evidence,
    );
    _apiService.postPoliceReport(
      reportId: reportId,
      offenderId: attacker.id,
      offenderPlate: attacker.licensePlate,
      misbehaviorType: attackType,
      gpsLat: lat,
      gpsLng: lng,
      roadName: roadName,
      areaName: areaName,
      evidence: evidence,
      assignedUnit: policeUnit.id,
    );

    _runLiveMlVerificationForAttack(
      attacker: attacker,
      attackType: attackType,
      isSpeedAttack: isSpeedAttack,
      areaName: areaName,
      roadName: roadName,
    );
  }

  Future<void> _runLiveMlVerificationForAttack({
    required SimVehicle attacker,
    required String attackType,
    required bool isSpeedAttack,
    required String areaName,
    required String roadName,
  }) async {
    final spd1Ms = (attacker.currentSpeedKmh / 3.6).clamp(1.0, 45.0);
    final spd2Ms = isSpeedAttack ? 38.4 : spd1Ms;
    final cosH = math.cos(attacker.headingRad);
    final sinH = math.sin(attacker.headingRad);

    final Map<String, dynamic> veremiFeatures = {
      "pos_x1": attacker.position.dx,
      "pos_y1": attacker.position.dy,
      "spd_x1": spd1Ms * cosH,
      "spd_y1": spd1Ms * sinH,
      "pos_x2": isSpeedAttack
          ? attacker.position.dx + spd2Ms * cosH
          : attacker.position.dx,
      "pos_y2": isSpeedAttack
          ? attacker.position.dy + spd2Ms * sinH
          : attacker.position.dy,
      "spd_x2": spd2Ms * cosH,
      "spd_y2": spd2Ms * sinH,
      "speed_mag1": spd1Ms,
      "speed_mag2": spd2Ms,
      "delta_t": 1.0,
      "delta_pos_x": isSpeedAttack ? spd2Ms * cosH : 0.0,
      "delta_pos_y": isSpeedAttack ? spd2Ms * sinH : 0.0,
      "delta_pos_magnitude": isSpeedAttack ? spd2Ms : 0.0,
      "delta_spd_x": (spd2Ms - spd1Ms) * cosH,
      "delta_spd_y": (spd2Ms - spd1Ms) * sinH,
      "delta_spd_magnitude": (spd2Ms - spd1Ms).abs(),
      "acceleration_magnitude": (spd2Ms - spd1Ms).abs(),
      "heading_angle1": attacker.headingRad,
      "heading_angle2": attacker.headingRad,
      "pos_residual": isSpeedAttack ? 6.5 : math.max(spd1Ms, 12.4),
    };

    final nowIso = DateTime.now().toUtc().toIso8601String();
    ExplanationModel resolvedExp = ExplanationModel(
      predictionId: 'SIM-${DateTime.now().millisecondsSinceEpoch % 100000}',
      vehicleId: attacker.id,
      licensePlate: attacker.licensePlate,
      prediction: 'Malicious',
      riskClass: 'Malicious',
      confidence: 95.8,
      modelName: 'XGBoost + TreeSHAP/LIME (Local Surrogate)',
      attackType: attackType,
      severity: 'Critical',
      humanReason:
          'Vehicle ${attacker.id} (Plate ${attacker.licensePlate}) was flagged in $areaName ($roadName) because its reported telemetry deviated significantly from dead-reckoning predictions.',
      timestamp: nowIso,
      shapValues: isSpeedAttack
          ? const {
              'acceleration_magnitude': 2.65,
              'delta_spd_magnitude': 1.82,
              'speed_mag2': 1.35,
              'pos_residual': 0.54,
            }
          : const {
              'delta_pos_magnitude': 3.11,
              'pos_residual': 1.48,
              'speed_mag2': 0.94,
              'delta_spd_magnitude': 0.42,
            },
      limeValues: isSpeedAttack
          ? const {
              'acceleration_magnitude': 0.48,
              'delta_spd_magnitude': 0.34,
              'speed_mag2': 0.22,
            }
          : const {
              'pos_residual': 0.52,
              'delta_pos_magnitude': 0.44,
              'speed_mag2': 0.19,
            },
    );

    double? liveTrust;
    String? livePredId;

    final result = await _apiService.analyzePrediction(
      vehicleId: attacker.id,
      licensePlate: attacker.licensePlate,
      features: veremiFeatures,
    );

    if (result.isNotEmpty && !result.containsKey('error')) {
      livePredId = result['prediction_id']?.toString();
      liveTrust = (result['trust_score'] as num?)?.toDouble();
      final liveConf = (result['confidence'] as num?)?.toDouble() ?? 96.0;
      final liveReason =
          result['explanation']?.toString() ?? resolvedExp.humanReason;
      final liveRisk = result['risk_class']?.toString() ?? 'Malicious';
      final liveTs = result['timestamp']?.toString() ?? nowIso;
      final liveOod = result['is_ood'] == true;
      final liveOodFeats = (result['ood_features'] is List)
          ? (result['ood_features'] as List).map((e) => e.toString()).toList()
          : const <String>[];
      final liveDisclaimer = result['disclaimer']?.toString() ??
          ExplanationModel.defaultDisclaimer;

      Map<String, double> shapMap = resolvedExp.shapValues;
      Map<String, double> limeMap = resolvedExp.limeValues;

      if (result['shap_features'] is Map &&
          (result['shap_features'] as Map).isNotEmpty) {
        final raw = (result['shap_features'] as Map)
            .map((k, v) => MapEntry(k.toString(), (v as num).toDouble()));
        final sorted = raw.entries.toList()
          ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
        shapMap = Map.fromEntries(sorted.take(6));
      }
      if (result['lime_features'] is Map &&
          (result['lime_features'] as Map).isNotEmpty) {
        final raw = (result['lime_features'] as Map)
            .map((k, v) => MapEntry(k.toString(), (v as num).toDouble()));
        final sorted = raw.entries.toList()
          ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
        limeMap = Map.fromEntries(sorted.take(6));
      }

      resolvedExp = ExplanationModel(
        predictionId: livePredId ?? resolvedExp.predictionId,
        vehicleId: attacker.id,
        licensePlate: result['license_plate']?.toString().isNotEmpty == true
            ? result['license_plate'].toString()
            : attacker.licensePlate,
        prediction: result['prediction']?.toString() ?? liveRisk,
        riskClass: liveRisk,
        confidence: liveConf,
        modelName: 'Live FastAPI XGBoost + TreeSHAP & LIME',
        attackType: result['attack_type']?.toString() ?? attackType,
        severity: liveRisk == 'Malicious'
            ? 'Critical'
            : (liveRisk == 'Suspicious' ? 'High' : 'Low'),
        humanReason: liveReason,
        shapValues: shapMap,
        limeValues: limeMap,
        timestamp: liveTs,
        isOod: liveOod,
        oodFeatures: liveOodFeats,
        disclaimer: liveDisclaimer,
      );
    }

    if (!mounted) return;
    final updatedExps =
        Map<String, ExplanationModel>.from(state.vehicleExplanations);
    updatedExps[attacker.id] = resolvedExp;
    final updatedHistory = [resolvedExp, ...state.explanationHistory];

    final updatedVehicles = state.vehicles.map((v) {
      if (v.id == attacker.id) {
        return v.copyWith(
          trustScore: liveTrust ?? v.trustScore,
          lastPredictionId: livePredId ?? v.lastPredictionId,
        );
      }
      return v;
    }).toList();

    state = state.copyWith(
      vehicles: updatedVehicles,
      vehicleExplanations: updatedExps,
      explanationHistory: updatedHistory.length > 50
          ? updatedHistory.sublist(0, 50)
          : updatedHistory,
    );
  }

  /// Computes a road-network path along Sahiwal intersections from start to target
  /// so Police unit POL-601 navigates along actual road corridors, never cutting across blocks.
  (List<Offset>, List<String>) _computePoliceNetworkRoute(
    SimMapPreset map,
    Offset start,
    Offset target,
  ) {
    final junctions = map.intersections;
    if (junctions.length < 4) {
      // Single central 4-road circle hub: ALWAYS route via Central Circle so police/ambulance
      // follow the 4 roads and NEVER cut diagonally across corner buildings!
      final hub = junctions.first.center;
      final sameAxis = (start.dx - target.dx).abs() < 16.0 ||
          (start.dy - target.dy).abs() < 16.0;
      if (sameAxis) {
        return ([target], [map.nearestAreaName(target)]);
      }
      return (
        [hub, target],
        [junctions.first.name, map.nearestAreaName(target)],
      );
    }

    int nearestIdx(Offset p) {
      int best = 0;
      double bestD = double.infinity;
      for (int i = 0; i < junctions.length; i++) {
        final d = (p - junctions[i].center).distance;
        if (d < bestD) {
          bestD = d;
          best = i;
        }
      }
      return best;
    }

    final startIdx = nearestIdx(start);
    final goalIdx = nearestIdx(target);

    // Sahiwal 2x2 arterial grid adjacency: 0(NW)-1(NE), 0(NW)-2(SW), 1(NE)-3(SE), 2(SW)-3(SE)
    const adj = {
      0: [1, 2],
      1: [0, 3],
      2: [0, 3],
      3: [1, 2],
    };

    // BFS shortest path on road intersections
    final queue = <List<int>>[
      [startIdx]
    ];
    final visited = <int>{startIdx};
    List<int> nodePath = [startIdx];

    while (queue.isNotEmpty) {
      final path = queue.removeAt(0);
      final curr = path.last;
      if (curr == goalIdx) {
        nodePath = path;
        break;
      }
      for (final next in adj[curr] ?? const <int>[]) {
        if (!visited.contains(next)) {
          visited.add(next);
          queue.add([...path, next]);
        }
      }
    }

    final waypoints = <Offset>[
      ...nodePath.map((idx) => junctions[idx].center),
      target,
    ];
    final labels = <String>[
      ...nodePath.map((idx) => junctions[idx].name),
      map.nearestRoadName(target),
    ];
    return (waypoints, labels);
  }

  /// Section 11 Demo: Broadcasts an UNVERIFIED allegation (unsigned/spoofed rumor).
  /// Every vehicle validates its cryptographic signature, REJECTS it, and refuses to retransmit it as fact!
  void injectUnverifiedAlertDemo() {
    final now = DateTime.now();
    final targetCar = state.vehicles.firstWhere(
      (v) => v.id == 'VEH-102',
      orElse: () => state.vehicles.first,
    );
    final (lat, lng) = state.mapPreset.metersToGps(targetCar.position);
    final road = state.mapPreset.nearestRoadName(targetCar.position);
    final area = state.mapPreset.nearestAreaName(targetCar.position);

    final unverifiedMsg = V2VMessageLog(
      id: 'V2I-UNVER-${_logSeq++}',
      senderId: 'UNKNOWN-NODE',
      senderPlate: targetCar.licensePlate,
      receiverId: 'ALL (VALIDATION CHECK)',
      distanceMeters: 0.0,
      senderSpeedKmh: targetCar.currentSpeedKmh,
      headingDeg: targetCar.headingDeg,
      gpsLat: lat,
      gpsLng: lng,
      areaName: area,
      messageType: 'ATTACK_ALERT',
      channel: 'V2I_MULTIHOP',
      payloadText:
          'REJECTED UNVERIFIED ALLEGATION: Unsigned rumor accused ${targetCar.id} (${targetCar.licensePlate}) in $area — signature invalid, NOT retransmitted as confirmed fact!',
      accepted: false,
      deliveryStatus: V2VDeliveryStatus.rejected,
      statusReason: 'Alert validation failed: missing RSU authority signature',
      isNetworkWide: true,
      timestamp: now,
    );

    final incident = SecurityIncident(
      incidentId: 'UNVER-${_policeSeq++}',
      offenderId: targetCar.id,
      offenderPlate: targetCar.licensePlate,
      detectedBehavior: 'Unverified Rumor Allegation (Quarantined)',
      detectionLat: lat,
      detectionLng: lng,
      detectionRoad: road,
      detectionArea: area,
      lastKnownLat: lat,
      lastKnownLng: lng,
      lastKnownArea: area,
      detectionTime: now,
      evidence:
          'Unsigned alert lacked Sahiwal RSU-CA cryptographic signature (confidence 31%).',
      confidence: 31.0,
      verificationStatus: 'UNVERIFIED_ALLEGATION',
      signatureValid: false,
      notifiedVehiclesCount: 0,
      responseLogs: const [
        'All OBUs rejected unverified allegation during signature validation',
        'Retransmission blocked — vehicle trust & police dispatch unaffected',
      ],
    );

    final updatedVehicles = state.vehicles.map((v) {
      final inbox = [unverifiedMsg, ...v.receivedMessages];
      return v.copyWith(
        receivedMessages: inbox.length > 40 ? inbox.sublist(0, 40) : inbox,
      );
    }).toList();

    final updatedV2i = [unverifiedMsg, ...state.v2iSecurityAlerts];
    state = state.copyWith(
      vehicles: updatedVehicles,
      v2iSecurityAlerts:
          updatedV2i.length > 150 ? updatedV2i.sublist(0, 150) : updatedV2i,
      securityIncidents: [incident, ...state.securityIncidents],
      rejectedCount: state.rejectedCount + state.vehicles.length,
      rejectedUnverifiedAlertsCount: state.rejectedUnverifiedAlertsCount + 1,
      bannerTitle: '🛡 UNVERIFIED ALERT REJECTED BY ALL VEHICLES',
      bannerSubtitle:
          'Unsigned rumor against ${targetCar.id} failed signature check — blocked from retransmission.',
      bannerColor: const Color(0xFF0F766E),
      bannerExpiresAt: now.add(const Duration(seconds: 6)),
    );
  }

  /// Section 13 Demo: Rogue vehicle claims siren/emergency priority WITHOUT a valid HMAC-SHA256 token.
  /// Vehicles reject the fake claim, refuse to yield, and notify Police/Admin.
  void triggerFakeEmergencyClaimDemo() {
    final rogue = state.vehicles.firstWhere(
      (v) => v.role == 'rogue',
      orElse: () => state.vehicles.last,
    );
    _apiService.verifyEmergency(
      vehicleId: rogue.id,
      authorizationId: 'FAKE_SIREN_UNVERIFIED_TOKEN',
      emergencyType: 'Ambulance',
    );
    triggerAttack(
      attackerId: rogue.id,
      attackType: 'Fake Emergency Claim (Invalid Token)',
    );
  }

  void clearAttacks() {
    _attackerLastArea.clear();
    final updated = state.vehicles.map((v) {
      if (v.isAttacking) {
        return v.copyWith(
          securityStatus: v.role == 'rogue' ? 'SUSPICIOUS' : 'TRUSTED',
          isAttacking: false,
          attackType: 'None',
          clearDetectionPosition: true,
          trustScore: v.role == 'rogue' ? 52.0 : 90.0,
          targetCruiseSpeedKmh: 58.0,
          currentSpeedKmh: 58.0,
          speedStatus: 'CRUISING',
        );
      }
      if (v.role == 'police') {
        return v.copyWith(
          clearPoliceTarget: true,
          activeDispatchRoute: const [],
          interceptionStatus: 'PATROLLING',
          clearDestinationLabel: true,
          speedStatus: 'PATROLLING',
        );
      }
      return v;
    }).toList();

    final resolvedPolice = state.policeReports
        .map((r) => r.copyWith(status: 'RESOLVED'))
        .toList();

    state = state.copyWith(
      vehicles: updated,
      policeReports: resolvedPolice,
      bannerTitle: 'Rogue Vehicle Intercepted & Threats Resolved',
      bannerSubtitle: 'Sahiwal V2V network returned to normal monitoring.',
      bannerColor: const Color(0xFF059669),
      bannerExpiresAt: DateTime.now().add(const Duration(seconds: 3)),
    );
  }

  void clearAccidents() {
    _activeCrashPairs.clear();
    final loops = state.mapPreset.vehicleLoops;
    int idx = 0;
    final updated = state.vehicles.map((v) {
      if (v.isCrashed || v.isStopped) {
        final loop = loops[idx % loops.length];
        idx++;
        return v.copyWith(
          position: loop[idx % loop.length],
          waypointIndex: (idx + 1) % loop.length,
          currentSpeedKmh: v.targetCruiseSpeedKmh,
          isStopped: false,
          isCrashed: false,
          clearCrash: true,
          isRedLightViolator: false,
          isRerouting: false,
          isSpeedReducedForAccident: false,
          clearDriverAlert: true,
          clearEscort: true,
          speedStatus: v.role == 'police' ? 'PATROLLING' : 'CRUISING',
        );
      }
      return v.copyWith(
        isRerouting: false,
        isSpeedReducedForAccident: false,
        clearDriverAlert: true,
        clearEscort: true,
        interceptionStatus: v.isEmergency ? 'PATROLLING' : v.interceptionStatus,
        activeDispatchRoute: v.isEmergency ? const [] : v.activeDispatchRoute,
      );
    }).toList();

    final resolvedRescue =
        state.rescueAlerts.map((r) => r.copyWith(status: 'RESOLVED')).toList();
    final resolvedPolice =
        state.policeReports.map((r) => r.copyWith(status: 'RESOLVED')).toList();

    _policeOnSceneElapsed = 0.0;
    _rescueOnSceneElapsed = 0.0;
    _roadRestoreElapsed = 0.0;
    _violationDetectedAt = null;
    _recordedMilestones.clear();

    state = state.copyWith(
      vehicles: updated,
      rescueAlerts: resolvedRescue,
      policeReports: resolvedPolice,
      clearIncidentPopup: true,
      signalLockedForScenario: false,
      redLightViolationDetected: false,
      impactFlashAgeSec: 99.0,
      bannerTitle: 'Accident Area Cleared — Traffic Resumed',
      bannerSubtitle: 'Stopped vehicles cleared and normal traffic signal flow resumed.',
      bannerColor: const Color(0xFF059669),
      bannerExpiresAt: DateTime.now().add(const Duration(seconds: 3)),
    );
  }

  void resetSimulation() {
    _pairLastLogged.clear();
    _pairLastDropped.clear();
    _lastSafetyActionLogged.clear();
    _attackerLastArea.clear();
    _activeCrashPairs.clear();
    _elapsedBlockageCountdown = 0.0;
    _policeOnSceneElapsed = 0.0;
    _rescueOnSceneElapsed = 0.0;
    _roadRestoreElapsed = 0.0;
    _violationDetectedAt = null;
    _violationElapsedSec = 0.0;
    _recordedMilestones.clear();
    _signalElapsed = 0.0;
    _spawnCounter = 9;
    state = _buildInitialState(state.mapPreset);
  }

  // ===========================================================================
  // CORE PHYSICS + HAVERSINE 50M V2V + PACKET STATUS TRACKING + OVERLAP LOOP
  // ===========================================================================

  void _tick() {
    if (!state.isRunning) return;

    final dt = _dtSeconds * state.playbackSpeed;
    final double nextSimElapsed = state.simulationElapsedSec + dt;
    _signalElapsed += dt;
    _elapsedSinceTrustReward += dt;
    bool nextNsGreen = state.nsSignalGreen;
    String? nextSignalPreemptedBy;

    final now = DateTime.now();
    final map = state.mapPreset;
    final currentVehicles = List<SimVehicle>.from(state.vehicles);

    // SMART SIGNAL PREEMPTION (1): Emergency Green Wave — keep the emergency vehicle's
    // actual arterial corridor GREEN (never let brief driveway gate exits falsely flip E->W GREEN!).
    if (map.intersections.isNotEmpty) {
      final hub = map.intersections.first.center;
      for (final emg in currentVehicles) {
        if (!emg.isEmergency || emg.activeDispatchRoute.isEmpty) continue;
        final distToHub = (emg.position - hub).distance;
        if (distToHub < 60.0) {
          final bool onEastWestRoad = (emg.position.dy - hub.dy).abs() <= 16.0 &&
              math.cos(emg.headingRad).abs() > math.sin(emg.headingRad).abs();
          nextNsGreen = !onEastWestRoad;
          nextSignalPreemptedBy = emg.id;
          break;
        }
      }
    }

    // SMART SIGNAL PREEMPTION (2): Dilemma-Zone "Can't Stop" Green Extension —
    // before flipping GREEN->RED during normal cycling, if any compliant moving car
    // cannot stop safely before the stop bar, KEEP its signal GREEN so it clears safely!
    if (nextSignalPreemptedBy == null &&
        !state.signalLockedForScenario &&
        _signalElapsed >= 6.5) {
      bool carCannotStopOnGreen = false;
      if (map.intersections.isNotEmpty) {
        final hub = map.intersections.first.center;
        for (final car in currentVehicles) {
          if (car.isCrashed ||
              car.isStopped ||
              car.isRedLightViolator ||
              car.currentSpeedKmh < 12.0) {
            continue;
          }
          final fx = math.cos(car.headingRad);
          final fy = math.sin(car.headingRad);
          final movingNs = fy.abs() > fx.abs();
          final onCurrentGreenAxis = movingNs == nextNsGreen;
          if (!onCurrentGreenAxis) continue;

          final dx = hub.dx - car.position.dx;
          final dy = hub.dy - car.position.dy;
          final fDist = dx * fx + dy * fy;
          final lDist = (dx * -fy + dy * fx).abs();
          final stopDist = AutonomousSafetyController.computeStoppingDistanceMeters(
            car.currentSpeedKmh,
          );
          if (lDist < 16.0 && fDist > 2.0 && fDist < stopDist + 14.0) {
            carCannotStopOnGreen = true;
            break;
          }
        }
      }

      if (carCannotStopOnGreen) {
        nextSignalPreemptedBy = 'SAFE-CLEAR';
      } else {
        _signalElapsed = 0.0;
        nextNsGreen = !nextNsGreen;
      }
    }

    final bool applyLegitimateTrustReward = _elapsedSinceTrustReward >= 5.0;
    if (applyLegitimateTrustReward) {
      _elapsedSinceTrustReward = 0.0;
    }

    final bool smartPreCrash =
        state.smartTrafficScenarioActive && state.accidentReports.isEmpty;
    final Offset? activeCrashPos = state.accidentReports.isNotEmpty
        ? state.accidentReports.first.worldPosition
        : null;

    // 1. Physics-Based Autonomous Collision Avoidance & Bounded Speed Control (Section 9)
    final nextVehicles = <SimVehicle>[];
    bool policeJustStartedReturn = false;
    bool rescueJustStartedReturn = false;

    for (int i = 0; i < currentVehicles.length; i++) {
      final v = currentVehicles[i];

      // Escorted vehicle being brought back to Police Thana (VIO-901) or Rescue 1122 Hospital (VEH-101)!
      if (v.escortedByVehicleId != null) {
        SimVehicle? escort;
        for (final cand in currentVehicles) {
          if (cand.id == v.escortedByVehicleId) {
            escort = cand;
            break;
          }
        }
        if (escort != null) {
          final bool isPoliceEscort = escort.role == 'police';
          // Explicit, independent, zero-overlap lane waypoints for escorted vehicles!
          // Police Thana (NW): POL-601 takes (113.5, 44) -> Bay 1 (98.5, 44);
          //   VIO-901 waits until POL-601 moves ahead (y <= 57.5), then takes (113.5, 56) -> Bay 2 (98.5, 56).
          // Rescue 1122 (SE): AMB-701 takes (126.5, 126) -> Bay 1 (141.5, 126);
          //   VEH-101 waits until AMB-701 moves ahead (y >= 99.0), then takes (126.5, 114) -> Bay 2 (141.5, 114).
          final bool escortClearedStart = escort.interceptionStatus == 'AT_STATION' ||
              (isPoliceEscort ? escort.position.dy <= 57.5 : escort.position.dy >= 99.0);

          if (!escortClearedStart) {
            // Brief head-start pause so the escort unit pulls cleanly ahead first (ZERO turn-around overlap!)
            nextVehicles.add(
              v.copyWith(
                previousSpeedKmh: v.currentSpeedKmh,
                currentSpeedKmh: 0.0,
                targetSpeedKmh: 0.0,
                isStopped: false,
                isCrashed: false,
                speedStatus: isPoliceEscort
                    ? 'FOLLOWING POLICE → THANA'
                    : 'FOLLOWING RESCUE 1122',
              ),
            );
            continue;
          }

          final Offset turnCorner = isPoliceEscort
              ? const Offset(113.5, 56.0)
              : const Offset(126.5, 114.0);
          final Offset bay2Pos = isPoliceEscort
              ? const Offset(98.5, 56.0)
              : const Offset(141.5, 114.0);
          final double bay2Heading = isPoliceEscort ? math.pi : 0.0;

          final bool reachedTurnY = isPoliceEscort
              ? v.position.dy <= turnCorner.dy + 1.5
              : v.position.dy >= turnCorner.dy - 1.5;
          final Offset activeTarget = reachedTurnY ? bay2Pos : turnCorner;
          final toTarget = activeTarget - v.position;
          final distTarget = toTarget.distance;
          final stepM = (44.0 / 3.6) * dt;
          final bool arrivedBay = reachedTurnY && distTarget <= math.max(stepM, 1.2);

          final Offset nextPos = arrivedBay
              ? bay2Pos
              : (distTarget <= stepM
                  ? activeTarget
                  : v.position + (toTarget / math.max(distTarget, 0.001)) * stepM);
          final double targetHdg = arrivedBay
              ? bay2Heading
              : (distTarget > 0.5 ? math.atan2(toTarget.dy, toTarget.dx) : bay2Heading);
          final double nextHdg = SimGeoMath.lerpAngle(v.headingRad, targetHdg, 0.30);

          nextVehicles.add(
            v.copyWith(
              position: nextPos,
              headingRad: nextHdg,
              previousSpeedKmh: v.currentSpeedKmh,
              currentSpeedKmh: arrivedBay ? 0.0 : 44.0,
              targetSpeedKmh: arrivedBay ? 0.0 : 44.0,
              isStopped: arrivedBay,
              isCrashed: false,
              speedStatus: arrivedBay
                  ? (isPoliceEscort
                      ? 'PARKED AT THANA (FIR FILED)'
                      : 'PARKED AT RESCUE 1122')
                  : (isPoliceEscort
                      ? 'ESCORTED → POLICE THANA'
                      : 'WITH RESCUE 1122 → HOSPITAL'),
              activeDriverAlert: arrivedBay
                  ? (isPoliceEscort
                      ? 'Safely parked in Bay 2 at Police Thana · FIR Filed'
                      : 'Safely parked in Bay 2 at Rescue 1122 Hospital')
                  : (isPoliceEscort
                      ? 'POL-601 escorting violator to Police Thana Bay 2'
                      : 'AMB-701 bringing affected vehicle to Rescue 1122 Bay 2'),
            ),
          );
          continue;
        }
      }

      if (v.isCrashed || v.isStopped) {
        nextVehicles.add(
          v.copyWith(
            previousSpeedKmh: v.currentSpeedKmh,
            currentSpeedKmh: 0.0,
            targetSpeedKmh: 0.0,
            speedStatus: v.isCrashed ? 'STOPPED (ACCIDENT)' : v.speedStatus,
            riskStatus: SafetyRiskStatus.critical,
            safetyDecision: SafetyDecision.stop,
            safetyReason: 'Vehicle stopped following collision/overlap event.',
          ),
        );
        continue;
      }

      // Smart Traffic emergency staging: STANDBY -> EN_ROUTE -> ON_SCENE (1.6s) -> RETURNING -> AT_STATION
      if (state.smartTrafficScenarioActive &&
          v.isEmergency &&
          v.activeDispatchRoute.isEmpty) {
        if (v.interceptionStatus == 'STANDBY' ||
            v.interceptionStatus == 'AT_STATION') {
          nextVehicles.add(
            v.copyWith(
              previousSpeedKmh: v.currentSpeedKmh,
              currentSpeedKmh: 0.0,
              targetSpeedKmh: 0.0,
              speedStatus: v.interceptionStatus == 'AT_STATION'
                  ? (v.role == 'ambulance'
                      ? 'AT RESCUE 1122 HOSPITAL'
                      : 'AT POLICE THANA · FIR FILED')
                  : (v.role == 'ambulance'
                      ? 'RESCUE 1122 STANDBY'
                      : 'POLICE STANDBY'),
            ),
          );
          continue;
        }
        if (v.interceptionStatus == 'ON_SCENE' &&
            state.accidentReports.isNotEmpty) {
          if (v.role == 'police') {
            _policeOnSceneElapsed += dt;
            if (_policeOnSceneElapsed >= 1.6) {
              policeJustStartedReturn = true;
              nextVehicles.add(
                v.copyWith(
                  headingRad: -math.pi / 2, // Cleanly face North immediately (no slow 180 spin!)
                  interceptionStatus: 'RETURNING',
                  activeDispatchRoute: const [
                    Offset(113.5, 44.0),
                    Offset(98.5, 44.0),
                  ],
                  patrolRouteLabels: const [
                    'Accident Scene',
                    'North – South Road',
                    'Police Thana Bay 1 (NW)',
                  ],
                  destinationLabel: 'Police Thana Bay 1',
                  speedStatus: 'ESCORTING VIOLATOR → THANA',
                ),
              );
              continue;
            }
          } else if (v.role == 'ambulance') {
            _rescueOnSceneElapsed += dt;
            if (_rescueOnSceneElapsed >= 1.6) {
              rescueJustStartedReturn = true;
              nextVehicles.add(
                v.copyWith(
                  headingRad: math.pi / 2, // Cleanly face South immediately (no slow 180 spin!)
                  interceptionStatus: 'RETURNING',
                  activeDispatchRoute: const [
                    Offset(126.5, 126.0),
                    Offset(141.5, 126.0),
                  ],
                  patrolRouteLabels: const [
                    'Accident Scene',
                    'North – South Road',
                    'Rescue 1122 Bay 1 (SE)',
                  ],
                  destinationLabel: 'Rescue 1122 Bay 1',
                  speedStatus: 'BRINGING AFFECTED → 1122',
                ),
              );
              continue;
            }
          }
          nextVehicles.add(
            v.copyWith(
              previousSpeedKmh: v.currentSpeedKmh,
              currentSpeedKmh: 0.0,
              targetSpeedKmh: 0.0,
              speedStatus: v.role == 'ambulance'
                  ? 'RESCUE 1122 ON SCENE'
                  : 'POLICE ON SCENE',
            ),
          );
          continue;
        }
      }

      double desiredSpeed = v.targetCruiseSpeedKmh;
      double maxRateKmhPerSec = 24.0;
      String status = v.isAttacking
          ? 'FAKE MSGS · ${v.licensePlate}'
          : (v.isRedLightViolator
              ? 'BREAKING E→W RED LIGHT'
              : (v.isRerouting
                  ? 'ALT ROUTE (BYPASS)'
                  : (v.isSpeedReducedForAccident
                      ? 'SPEED REDUCED ↓'
                      : (v.role == 'police' && v.policeTargetId != null
                          ? 'INTERCEPTING'
                          : (v.role == 'police'
                              ? 'PATROLLING'
                              : (v.role == 'suspicious'
                                  ? 'JITTERY TELEMETRY'
                                  : (v.role == 'rogue'
                                      ? 'ROGUE MONITORED'
                                      : 'CRUISING')))))));
      SafetyRiskStatus riskStatus = SafetyRiskStatus.safe;
      String riskType = 'NONE';
      SafetyDecision decision = SafetyDecision.maintain;
      String safetyReason =
          'Standard corridor cruise (autonomous controller paused or manual override).';
      double? ttcSec;
      double stopDistMeters =
          AutonomousSafetyController.computeStoppingDistanceMeters(
              v.currentSpeedKmh);
      List<AutonomousActionLog> updatedActions = v.actionHistory;

      if (v.role == 'police' &&
          (v.policeTargetId != null || v.activeDispatchRoute.isNotEmpty)) {
        desiredSpeed = 76.0;
        maxRateKmhPerSec = 36.0;
        status = 'POLICE EN ROUTE';
      } else if (v.role == 'ambulance' && v.activeDispatchRoute.isNotEmpty) {
        desiredSpeed = 78.0;
        maxRateKmhPerSec = 38.0;
        status = 'RESCUE 1122 EN ROUTE';
      }

      // Step 1 & 3 choreography: VEH-101 passes lawfully on N->S GREEN while VIO-901 breaks E->W RED
      final bool isLawfulNsGreenPass =
          smartPreCrash && v.id == 'VEH-101' && nextNsGreen;

      if (isLawfulNsGreenPass) {
        desiredSpeed = 48.0;
        status = 'N→S GREEN · PASSING';
        decision = SafetyDecision.maintain;
        riskStatus = SafetyRiskStatus.safe;
        safetyReason = 'Proceeding lawfully through intersection on N→S GREEN signal.';
      } else if (v.isSpeedReducedForAccident && activeCrashPos != null) {
        // Step 9: All 4 main road approaches receive "Traffic Incident Occurred" & slow safely!
        // Stop positions keep Police Thana (NW y=50) & Rescue 1122 (SE y=120) gates 100% open!
        final distToCrash = (v.position - activeCrashPos).distance;
        final bool mustStopNow =
            (v.id == 'VEH-203' && v.position.dy <= 138.0) ||
                (v.id == 'VEH-205' && v.position.dy >= 36.0) ||
                (v.id == 'VEH-206' && v.position.dx >= 74.0) ||
                (v.id == 'VEH-204' && v.position.dx <= 156.0) ||
                distToCrash <= 36.0;
        if (mustStopNow) {
          desiredSpeed = 0.0;
          maxRateKmhPerSec = 32.0;
          status = 'STOPPED (TRAFFIC INCIDENT)';
          decision = SafetyDecision.stop;
          riskStatus = SafetyRiskStatus.warning;
          riskType = 'ACCIDENT_AHEAD';
          safetyReason =
              'Traffic Incident Occurred: Road blocked ~5 min ahead. Stopped safely with emergency lanes clear.';
        } else {
          desiredSpeed = 10.0;
          maxRateKmhPerSec = 24.0;
          status = 'SLOWING ↓ (INCIDENT AHEAD)';
          decision = SafetyDecision.decelerate;
          riskStatus = SafetyRiskStatus.caution;
          riskType = 'ACCIDENT_AHEAD';
          safetyReason =
              'Traffic Incident Occurred ahead — reducing vehicle speed to prevent secondary collision.';
        }
      } else if (v.isAutonomous &&
          state.autonomousSpeedControl &&
          !v.isAttacking &&
          !v.isRedLightViolator) {
        final eval = AutonomousSafetyController.evaluate(
          ego: v,
          allVehicles: currentVehicles,
          map: map,
          nsSignalGreen: nextNsGreen,
        );
        desiredSpeed = eval.targetSpeedKmh;
        maxRateKmhPerSec = eval.maxRateKmhPerSec;
        status = v.isRerouting ? 'ALT ROUTE · BYPASS' : eval.speedStatusLabel;
        riskStatus = eval.riskStatus;
        riskType = eval.riskType;
        decision = eval.decision;
        safetyReason = v.isRerouting
            ? 'Following suggested Alternative Bypass Route to avoid blocked intersection.'
            : eval.reason;
        ttcSec = eval.ttcSeconds;
        stopDistMeters = eval.stoppingDistanceMeters;
      }

      // Emergency units en route should never stall behind distant signals
      if (v.isEmergency && v.activeDispatchRoute.isNotEmpty) {
        desiredSpeed = v.role == 'ambulance' ? 76.0 : 74.0;
        maxRateKmhPerSec = 36.0;
        status = v.role == 'ambulance' ? 'RESCUE 1122 EN ROUTE' : 'POLICE EN ROUTE';
      }

      final maxDelta = maxRateKmhPerSec * dt;
      final diff = desiredSpeed - v.currentSpeedKmh;
      final nextSpeed = (v.currentSpeedKmh + diff.clamp(-maxDelta, maxDelta))
          .clamp(0.0, 110.0)
          .toDouble();

      // Record timestamped Autonomous Action History when decision or risk changes
      if (v.isAutonomous && state.autonomousSpeedControl && !v.isAttacking) {
        final lastLog = _lastSafetyActionLogged[v.id];
        final decisionChanged = decision != v.safetyDecision ||
            riskStatus != v.riskStatus ||
            riskType != v.collisionRiskType;
        final cooledDown = lastLog == null ||
            now.difference(lastLog).inMilliseconds >= 1200;
        if (decisionChanged && cooledDown) {
          _lastSafetyActionLogged[v.id] = now;
          final entry = AutonomousActionLog(
            timestamp: now,
            decision: decision,
            riskStatus: riskStatus,
            riskType: riskType,
            previousSpeedKmh: v.previousSpeedKmh,
            currentSpeedKmh: nextSpeed,
            targetSpeedKmh: desiredSpeed,
            ttcSeconds: ttcSec,
            stoppingDistanceMeters: stopDistMeters,
            reason: safetyReason,
          );
          final list = [entry, ...v.actionHistory];
          updatedActions = list.length > 25 ? list.sublist(0, 25) : list;
        }
      }

      // Dynamic Trust Update: reward consistent legitimate behavior & maintain 4-factor breakdown
      double nextTrust = v.trustScore;
      Map<String, double> nextFactors = v.trustFactors;
      List<double> nextTrustHistory = v.trustHistory;
      String nextSecStatus = v.securityStatus;

      if (applyLegitimateTrustReward) {
        if (!v.isAttacking && v.role != 'rogue' && v.role != 'suspicious') {
          nextTrust = (v.trustScore + 0.6).clamp(0.0, 100.0).toDouble();
          nextFactors = {
            'direct': (nextTrust + 1.0).clamp(0.0, 100.0).toDouble(),
            'historical': nextTrust,
            'communication': (nextTrust + 2.0).clamp(0.0, 100.0).toDouble(),
            'xai': 100.0,
          };
        } else if (v.isAttacking) {
          nextFactors = {
            'direct': 12.0,
            'historical': (v.trustScore).clamp(0.0, 100.0).toDouble(),
            'communication': 35.0,
            'xai': 18.0,
          };
        } else if (v.role == 'suspicious') {
          nextFactors = {
            'direct': 58.0,
            'historical': v.trustScore,
            'communication': 62.0,
            'xai': 55.0,
          };
        }
        nextSecStatus = v.isEmergency
            ? 'EMERGENCY_VERIFIED'
            : (nextTrust >= 80.0
                ? 'TRUSTED'
                : (nextTrust >= 40.0 ? 'SUSPICIOUS' : 'MALICIOUS'));
        final hist = [...v.trustHistory, nextTrust];
        nextTrustHistory = hist.length > 20 ? hist.sublist(hist.length - 20) : hist;
      }

      // Section 12 & 13: Autonomous Police & Verified Ambulance Road-Network Navigation
      List<Offset> nextDispatchRoute = v.activeDispatchRoute;
      String nextInterceptStatus = v.interceptionStatus;
      String? nextDestinationLabel = v.destinationLabel;

      // Refresh police road-network route cleanly if pursuing a moving rogue target
      if (v.role == 'police' &&
          v.policeTargetId != null &&
          nextDispatchRoute.isEmpty) {
        final targetList =
            currentVehicles.where((x) => x.id == v.policeTargetId);
        if (targetList.isNotEmpty &&
            targetList.first.isAttacking &&
            (targetList.first.position - v.position).distance > 22.0) {
          final (reRouted, _) = _computePoliceNetworkRoute(
            map,
            v.position,
            targetList.first.position,
          );
          nextDispatchRoute = reRouted;
          nextInterceptStatus = 'INTERCEPTING';
        }
      }

      final bool followingDispatchRoute =
          (v.role == 'police' || v.role == 'ambulance') &&
              nextDispatchRoute.isNotEmpty;

      final waypoints = v.routeWaypoints;
      int wpIdx = v.waypointIndex % waypoints.length;
      final Offset targetWp =
          followingDispatchRoute ? nextDispatchRoute.first : waypoints[wpIdx];

      final toTarget = targetWp - v.position;
      final distToWp = toTarget.distance;
      final stepMeters = (nextSpeed / 3.6) * dt * _visualSpeedScale;

      Offset nextPos = v.position;
      double desiredHeading = v.headingRad;

      if (distToWp <= math.max(stepMeters, 3.0)) {
        nextPos = targetWp;
        if (followingDispatchRoute) {
          nextDispatchRoute = nextDispatchRoute.length > 1
              ? nextDispatchRoute.sublist(1)
              : const [];
          if (nextDispatchRoute.isEmpty) {
            if (v.role == 'police' || v.role == 'ambulance') {
              nextInterceptStatus =
                  v.interceptionStatus == 'RETURNING' ? 'AT_STATION' : 'ON_SCENE';
              nextDestinationLabel = null;
            }
          } else {
            final nextPt = nextDispatchRoute.first;
            desiredHeading =
                math.atan2(nextPt.dy - nextPos.dy, nextPt.dx - nextPos.dx);
          }
        } else {
          wpIdx = (wpIdx + 1) % waypoints.length;
          final nextWp = waypoints[wpIdx];
          desiredHeading =
              math.atan2(nextWp.dy - nextPos.dy, nextWp.dx - nextPos.dx);
        }
      } else if (stepMeters > 0.001) {
        final dir = toTarget / distToWp;
        nextPos = v.position + dir * stepMeters;
        desiredHeading = math.atan2(dir.dy, dir.dx);
      }

      // Smooth angular turning interpolation (prevents abrupt 90° snapping at corners)
      final turnRate = (0.30 * state.playbackSpeed).clamp(0.14, 0.48).toDouble();
      final double nextHeading =
          SimGeoMath.lerpAngle(v.headingRad, desiredHeading, turnRate);

      // HARD ANTI-OVERLAP GUARD: Never let compliant vehicles ghost/pass over another vehicle!
      // (Intentionally skipped for primary red-light crash, active emergency dispatch routes, & Auto-Speed-OFF.)
      double committedSpeed = nextSpeed;
      final bool allowRealCollision =
          (smartPreCrash && (v.id == 'VEH-101' || v.id == 'VIO-901')) ||
              v.isRedLightViolator ||
              !state.autonomousSpeedControl ||
              v.id.startsWith('REC-') ||
              followingDispatchRoute;
      if (!allowRealCollision && stepMeters > 0.001) {
        bool wouldOverlapOther = false;
        for (final other in currentVehicles) {
          if (other.id == v.id) continue;
          // Ignore parked off-road station units & vehicles being escorted
          if (other.escortedByVehicleId != null) continue;
          if (other.isEmergency &&
              (other.interceptionStatus == 'STANDBY' ||
                  other.interceptionStatus == 'AT_STATION')) {
            continue;
          }
          final distAfter = (nextPos - other.position).distance;
          if (distAfter < 7.2 ||
              SimCollisionMath.obbIntersects(
                nextPos,
                nextHeading,
                other.position,
                other.headingRad,
              )) {
            final distBefore = (v.position - other.position).distance;
            if (distAfter <= distBefore + 0.1) {
              wouldOverlapOther = true;
              break;
            }
          }
        }
        if (wouldOverlapOther) {
          nextPos = v.position;
          committedSpeed = 0.0;
          status = 'HOLDING (CLEARANCE)';
        }
      }

      final nextTrail = <Offset>[
        ...v.trailPoints,
        if (v.trailPoints.isEmpty || (nextPos - v.trailPoints.last).distance >= 2.5)
          nextPos,
      ];
      final maxTrailLen = v.isAttacking ? 26 : 10;
      final trimmedTrail = nextTrail.length > maxTrailLen
          ? nextTrail.sublist(nextTrail.length - maxTrailLen)
          : nextTrail;

      nextVehicles.add(
        v.copyWith(
          securityStatus: nextSecStatus,
          position: nextPos,
          headingRad: nextHeading,
          waypointIndex: wpIdx,
          previousSpeedKmh: v.currentSpeedKmh,
          currentSpeedKmh: committedSpeed,
          targetSpeedKmh: desiredSpeed,
          speedStatus: status,
          riskStatus: riskStatus,
          collisionRiskType: riskType,
          safetyDecision: decision,
          safetyReason: safetyReason,
          ttcSeconds: ttcSec,
          clearTtc: ttcSec == null,
          stoppingDistanceMeters: stopDistMeters,
          trustScore: nextTrust,
          trustFactors: nextFactors,
          trustHistory: nextTrustHistory,
          actionHistory: updatedActions,
          activeDispatchRoute: nextDispatchRoute,
          interceptionStatus: nextInterceptStatus,
          destinationLabel: nextDestinationLabel,
          clearDestinationLabel: nextDestinationLabel == null,
          trailPoints: trimmedTrail,
        ),
      );
    }

    // Attach crashed vehicles to their escorting Police (violator -> Thana) & Rescue 1122 (affected -> Hospital)
    if (policeJustStartedReturn || rescueJustStartedReturn) {
      for (int i = 0; i < nextVehicles.length; i++) {
        final car = nextVehicles[i];
        if (policeJustStartedReturn &&
            (car.id == 'VIO-901' || car.isRedLightViolator)) {
          nextVehicles[i] = car.copyWith(
            escortedByVehicleId: 'POL-601',
            isStopped: false,
            isCrashed: false,
            speedStatus: 'ESCORTED → POLICE THANA',
          );
        } else if (rescueJustStartedReturn && car.id == 'VEH-101') {
          nextVehicles[i] = car.copyWith(
            escortedByVehicleId: 'AMB-701',
            isStopped: false,
            isCrashed: false,
            speedStatus: 'WITH RESCUE 1122 → HOSPITAL',
          );
        }
      }
    }

    // 2. Live Area Roaming Updates (V2I multi-hop channel)
    final areaRoamingAlerts = <V2VMessageLog>[];
    String? liveRoamingBannerTitle;
    String? liveRoamingBannerSub;
    for (final v in nextVehicles) {
      if (!v.isAttacking || v.isCrashed) continue;
      final newArea = map.nearestAreaName(v.position);
      final prevArea = _attackerLastArea[v.id];
      if (prevArea != null && prevArea != newArea) {
        _attackerLastArea[v.id] = newArea;
        final (lat, lng) = map.metersToGps(v.position);
        final road = map.nearestRoadName(v.position);
        final roamMsg = V2VMessageLog(
          id: 'V2I-ROAM-${_logSeq++}',
          senderId: 'RSU-V2I-MESH',
          senderPlate: v.licensePlate,
          receiverId: 'ALL (${nextVehicles.length} VEHICLES)',
          distanceMeters: 0.0,
          senderSpeedKmh: v.currentSpeedKmh,
          headingDeg: v.headingDeg,
          gpsLat: lat,
          gpsLng: lng,
          areaName: newArea,
          messageType: 'ATTACK_ALERT',
          channel: 'V2I_MULTIHOP',
          payloadText:
              '⚠ ROAMING UPDATE: Plate [${v.licensePlate}] (${v.id}) sending fake msgs entered $newArea ($road). Nearby drivers stay safe!',
          accepted: true,
          deliveryStatus: V2VDeliveryStatus.accepted,
          statusReason: 'RSU multi-hop corridor update',
          isNetworkWide: true,
          timestamp: now,
        );
        areaRoamingAlerts.add(roamMsg);
        liveRoamingBannerTitle =
            '⚠ PLATE [${v.licensePlate}] NOW ROAMING IN $newArea!';
        liveRoamingBannerSub =
            'Sending ${v.attackType} on $road · V2I warned all vehicles.';
      }
    }

    // 3. Ordinary 50m Haversine Geodesic V2V Communication + Delivery Status Tracking
    _elapsedSinceLastBsmLog += _dtSeconds;
    final shouldLogBsm = _elapsedSinceLastBsmLog >= 0.9;
    if (shouldLogBsm) {
      _elapsedSinceLastBsmLog = 0.0;
    }

    final activeLinks = <ActiveV2VLink>[];
    final newV2vLogs = <V2VMessageLog>[];
    int newExchangeCount = 0;
    int dAcc = 0, dRej = 0, dDrop = 0, dInv = 0, dExp = 0;

    final sentAdded = <String, List<V2VMessageLog>>{};
    final recvAdded = <String, List<V2VMessageLog>>{};

    if (areaRoamingAlerts.isNotEmpty) {
      for (final v in nextVehicles) {
        if (!v.isAttacking) {
          recvAdded.putIfAbsent(v.id, () => []).addAll(areaRoamingAlerts);
        }
      }
    }

    for (int i = 0; i < nextVehicles.length; i++) {
      for (int j = i + 1; j < nextVehicles.length; j++) {
        final a = nextVehicles[i];
        final b = nextVehicles[j];
        // True Haversine geodesic distance in meters!
        final distGeo = map.geodesicDistanceMeters(a.position, b.position);

        if (distGeo <= map.v2vRangeMeters) {
          final isRogueLink = a.isAttacking ||
              b.isAttacking ||
              a.role == 'rogue' ||
              b.role == 'rogue';
          final isAlertLink = isRogueLink || a.isCrashed || b.isCrashed;
          activeLinks.add(
            ActiveV2VLink(
              fromId: a.id,
              toId: b.id,
              fromPos: a.position,
              toPos: b.position,
              distanceMeters: distGeo,
              isAlert: isAlertLink,
              accepted: !isRogueLink,
              messageType: isRogueLink
                  ? 'REJECTED_BSM'
                  : (a.isCrashed || b.isCrashed
                      ? 'ACCIDENT_WARN'
                      : 'BSM_TELEMETRY'),
            ),
          );

          if (shouldLogBsm) {
            final pairKey = '${a.id}_${b.id}';
            final lastTime = _pairLastLogged[pairKey];
            if (lastTime == null ||
                now.difference(lastTime).inMilliseconds >= 1600) {
              _pairLastLogged[pairKey] = now;

              final msgAB = _buildOrdinaryBsm(a, b, distGeo, map, now);
              final msgBA = _buildOrdinaryBsm(b, a, distGeo, map, now);

              for (final m in [msgAB, msgBA]) {
                newV2vLogs.add(m);
                newExchangeCount++;
                switch (m.deliveryStatus) {
                  case V2VDeliveryStatus.accepted:
                    dAcc++;
                    break;
                  case V2VDeliveryStatus.rejected:
                    dRej++;
                    break;
                  case V2VDeliveryStatus.dropped:
                    dDrop++;
                    break;
                  case V2VDeliveryStatus.invalid:
                    dInv++;
                    break;
                  case V2VDeliveryStatus.expired:
                    dExp++;
                    break;
                }
              }

              // Track Sent and Received separately for BOTH vehicles!
              sentAdded.putIfAbsent(a.id, () => []).add(msgAB);
              recvAdded.putIfAbsent(b.id, () => []).add(msgAB);
              sentAdded.putIfAbsent(b.id, () => []).add(msgBA);
              recvAdded.putIfAbsent(a.id, () => []).add(msgBA);

              if (_logSeq % 4 == 0) {
                _apiService.logV2vBroadcast(
                  senderId: msgAB.senderId,
                  senderPlate: msgAB.senderPlate,
                  receiverId: msgAB.receiverId,
                  distanceMeters: msgAB.distanceMeters,
                  senderSpeedKmh: msgAB.senderSpeedKmh,
                  headingDeg: msgAB.headingDeg,
                  gpsLat: msgAB.gpsLat,
                  gpsLng: msgAB.gpsLng,
                  areaName: msgAB.areaName,
                  messageType: msgAB.messageType,
                  channel: msgAB.channel,
                  deliveryStatus: msgAB.deliveryStatus.label,
                  payloadText: msgAB.payloadText,
                  accepted: msgAB.accepted,
                );
              }
            }
          }
        } else if (shouldLogBsm &&
            distGeo > map.v2vRangeMeters &&
            distGeo <= 65.0) {
          // Track DROPPED packets just outside the 50m radio horizon (throttled cleanly)
          final dropKey = '${a.id}_${b.id}';
          final lastDrop = _pairLastDropped[dropKey];
          if (lastDrop == null || now.difference(lastDrop).inSeconds >= 6) {
            _pairLastDropped[dropKey] = now;
            final (aLat, aLng) = map.metersToGps(a.position);
            final aArea = map.nearestAreaName(a.position);
            final droppedMsg = V2VMessageLog(
              id: 'BSM-${_logSeq++}',
              senderId: a.id,
              senderPlate: a.licensePlate,
              receiverId: b.id,
              distanceMeters: distGeo,
              senderSpeedKmh: a.currentSpeedKmh,
              headingDeg: a.headingDeg,
              gpsLat: aLat,
              gpsLng: aLng,
              areaName: aArea,
              messageType: 'BSM_TELEMETRY',
              channel: 'V2V_50M',
              payloadText:
                  'DROPPED BSM [${a.licensePlate}]: ${distGeo.toStringAsFixed(1)}m exceeds 50m Haversine V2V range (Heading ${a.headingDeg.toStringAsFixed(0)}° ${a.compassDir})',
              accepted: false,
              deliveryStatus: V2VDeliveryStatus.dropped,
              statusReason: 'Out of 50m geodesic radio range',
              isNetworkWide: false,
              timestamp: now,
            );
            newV2vLogs.add(droppedMsg);
            sentAdded.putIfAbsent(a.id, () => []).add(droppedMsg);
            dDrop++;
          }
        }
      }
    }

    // 4. Update each vehicle's Sent & Received histories separately
    final vehiclesWithHistory = nextVehicles.map((v) {
      final newSent = sentAdded[v.id];
      final newRecv = recvAdded[v.id];
      if ((newSent == null || newSent.isEmpty) &&
          (newRecv == null || newRecv.isEmpty)) {
        return v;
      }
      final mergedSent = newSent != null ? [...newSent, ...v.sentMessages] : v.sentMessages;
      final mergedRecv = newRecv != null ? [...newRecv, ...v.receivedMessages] : v.receivedMessages;
      return v.copyWith(
        sentMessages:
            mergedSent.length > 40 ? mergedSent.sublist(0, 40) : mergedSent,
        receivedMessages:
            mergedRecv.length > 40 ? mergedRecv.sublist(0, 40) : mergedRecv,
      );
    }).toList();

    final nextWaves = state.broadcastWaves
        .map((w) => w.copyWith(radiusMeters: w.radiusMeters + 14.0))
        .where((w) => w.radiusMeters < 380.0)
        .toList();

    final policeCar = vehiclesWithHistory.firstWhere(
      (v) => v.role == 'police',
      orElse: () => vehiclesWithHistory.first,
    );
    final updatedPoliceReports = state.policeReports.map((rpt) {
      if (rpt.status != 'RESOLVED') {
        final offender =
            vehiclesWithHistory.where((v) => v.id == rpt.offenderId);
        if (offender.isNotEmpty) {
          final off = offender.first;
          final liveArea = map.nearestAreaName(off.position);
          final liveRoad = map.nearestRoadName(off.position);
          final (offLat, offLng) = map.metersToGps(off.position);
          final d = map.geodesicDistanceMeters(policeCar.position, off.position);
          final String nextStatus;
          if (policeCar.interceptionStatus == 'AT_STATION') {
            nextStatus = 'FIR FILED (AT THANA)';
          } else if (policeCar.interceptionStatus == 'RETURNING') {
            nextStatus = 'ESCORT → THANA';
          } else if (policeCar.interceptionStatus == 'ON_SCENE' || d < 22.0) {
            nextStatus = 'ON_SCENE';
          } else {
            nextStatus = d < 75.0 ? 'INTERCEPTING' : 'EN_ROUTE';
          }

          List<RoamingAreaPoint> roamHist = rpt.roamingAreaHistory;
          if (roamHist.isEmpty || roamHist.first.areaName != liveArea) {
            roamHist = [
              RoamingAreaPoint(
                areaName: liveArea,
                roadName: liveRoad,
                gpsLat: offLat,
                gpsLng: offLng,
                timestamp: now,
              ),
              ...roamHist,
            ].take(12).toList();
          }

          return rpt.copyWith(
            status: nextStatus,
            areaName: liveArea,
            roadName: liveRoad,
            gpsLat: offLat,
            gpsLng: offLng,
            roamingAreaHistory: roamHist,
            distanceToTargetMeters: d,
          );
        }
      }
      return rpt;
    }).toList();

    final updatedSecurityIncidents = state.securityIncidents.map((inc) {
      if (inc.verificationStatus != 'VERIFIED_AUTHORITY') return inc;
      final offender =
          vehiclesWithHistory.where((v) => v.id == inc.offenderId);
      if (offender.isNotEmpty && offender.first.isAttacking) {
        final off = offender.first;
        final liveArea = map.nearestAreaName(off.position);
        final liveRoad = map.nearestRoadName(off.position);
        final (offLat, offLng) = map.metersToGps(off.position);
        List<RoamingAreaPoint> roamHist = inc.roamingAreaHistory;
        if (roamHist.isEmpty || roamHist.first.areaName != liveArea) {
          roamHist = [
            RoamingAreaPoint(
              areaName: liveArea,
              roadName: liveRoad,
              gpsLat: offLat,
              gpsLng: offLng,
              timestamp: now,
            ),
            ...roamHist,
          ].take(15).toList();
        }
        return inc.copyWith(
          lastKnownLat: offLat,
          lastKnownLng: offLng,
          lastKnownArea: liveArea,
          roamingAreaHistory: roamHist,
        );
      }
      return inc;
    }).toList();

    // 4b. Step 3: Automatic Red Light Violation Detection (E->W violator crossing RED stop bar!)
    bool nextRedViolationDetected = state.redLightViolationDetected;
    SmartTrafficIncidentPopupState? nextPopup = state.incidentPopup;
    final violationAlerts = <V2VMessageLog>[];
    if (state.smartTrafficScenarioActive &&
        !nextRedViolationDetected &&
        nextNsGreen) {
      final violators = vehiclesWithHistory
          .where((v) => v.isRedLightViolator && !v.isCrashed)
          .toList();
      if (violators.isNotEmpty) {
        final violator = violators.first;
        // East stop bar sits at x = 142.0 for Central Signal Intersection (120, 85)
        if (violator.position.dx <= 142.0) {
          nextRedViolationDetected = true;
          _violationDetectedAt = now;
          _violationElapsedSec = nextSimElapsed;
          final (vLat, vLng) = map.metersToGps(violator.position);
          final jName = map.intersections.isNotEmpty
              ? map.intersections.first.name
              : 'Central Signal Intersection';
          final vioLog = V2VMessageLog(
            id: 'V2I-RLV-${_logSeq++}',
            senderId: 'SMART-CAM-01',
            senderPlate: violator.licensePlate,
            receiverId: 'TRAFFIC CONTROL & POLICE',
            distanceMeters: 0.0,
            senderSpeedKmh: violator.currentSpeedKmh,
            headingDeg: violator.headingDeg,
            gpsLat: vLat,
            gpsLng: vLng,
            areaName: jName,
            messageType: 'RED_LIGHT_VIOLATION',
            channel: 'V2I_MULTIHOP',
            payloadText:
                '[${nextSimElapsed.toStringAsFixed(1).padLeft(4, "0")}s] ANPR: ${violator.licensePlate} (${violator.id}) red-light violation detected at ${violator.currentSpeedKmh.round()} km/h.',
            accepted: true,
            deliveryStatus: V2VDeliveryStatus.accepted,
            statusReason: 'AI Intersection Camera + ANPR Plate Recognition',
            isNetworkWide: true,
            timestamp: now,
          );
          violationAlerts.add(vioLog);
          nextPopup = SmartTrafficIncidentPopupState(
            isActive: true,
            phase: 'VIOLATION',
            lifecycleStage: 2,
            lifecycleStageName: 'Red Light Violation & ANPR Recognition',
            title: 'RED LIGHT VIOLATION DETECTED',
            subtitle:
                'ANPR identified ${violator.id} [${violator.licensePlate}] crossing East→West RED light at $jName!',
            intersectionName: jName,
            gpsLat: vLat,
            gpsLng: vLng,
            nsSignalState: nextNsGreen ? 'GREEN' : 'RED',
            ewSignalState: nextNsGreen ? 'RED' : 'GREEN',
            violatorId: violator.id,
            violatorPlate: violator.licensePlate,
            violatorSpeedKmh: violator.currentSpeedKmh,
            policeStatus: 'ANPR ALERTED',
            policeStageDetail: 'Violation detected · Number plate ${violator.licensePlate} identified',
            detectionSource: 'AI Camera + ANPR Plate Reader',
            eventHistory: [
              LifecycleEventEntry(
                stageNumber: 2,
                stageTitle: 'ANPR: ${violator.licensePlate} red-light violation detected',
                detail: 'Crossed East→West RED signal at ${violator.currentSpeedKmh.round()} km/h',
                tag: 'ANPR',
                elapsedSec: nextSimElapsed,
                timestamp: now,
              ),
            ],
            timestamp: now,
          );
        }
      }
    }

    // 4c. Live Rescue 1122 Tracking + Granular Lifecycle Progression + Stage 10 Auto Road Clearance
    final ambCar = vehiclesWithHistory.firstWhere(
      (v) => v.role == 'ambulance',
      orElse: () => vehiclesWithHistory.first,
    );
    final updatedRescueAlerts = state.rescueAlerts.map((ra) {
      if (ra.status != 'RESOLVED' && state.accidentReports.isNotEmpty) {
        final crashPos = state.accidentReports.first.worldPosition;
        final d = map.geodesicDistanceMeters(ambCar.position, crashPos);
        final String nextStatus;
        if (ambCar.interceptionStatus == 'AT_STATION') {
          nextStatus = 'RESCUE COMPLETE';
        } else if (ambCar.interceptionStatus == 'RETURNING') {
          nextStatus = 'TO HOSPITAL';
        } else if (ambCar.interceptionStatus == 'ON_SCENE' || d < 24.0) {
          nextStatus = 'ON_SCENE';
        } else {
          nextStatus = 'EN_ROUTE';
        }
        return ra.copyWith(status: nextStatus, distanceToSceneMeters: d);
      }
      return ra;
    }).toList();

    List<SimVehicle> finalVehicles = vehiclesWithHistory;
    bool nextSignalLocked = state.signalLockedForScenario;
    final roadClearAlerts = <V2VMessageLog>[];

    if (nextPopup != null) {
      // ALWAYS sync signal state from single source of truth (nextNsGreen)!
      nextPopup = nextPopup.copyWith(
        nsSignalState: nextNsGreen ? 'GREEN' : 'RED',
        ewSignalState: nextNsGreen ? 'RED' : 'GREEN',
      );
    }

    if (nextPopup != null &&
        nextPopup.phase != 'VIOLATION' &&
        !nextPopup.roadCleared) {
      _elapsedBlockageCountdown += dt;
      int remSec = nextPopup.blockageRemainingSeconds;
      if (_elapsedBlockageCountdown >= 1.0) {
        final dec = _elapsedBlockageCountdown.floor();
        _elapsedBlockageCountdown -= dec;
        remSec = math.max(0, remSec - dec);
      }

      final latestPolStatus = updatedPoliceReports.isNotEmpty
          ? updatedPoliceReports.first.status
          : nextPopup.policeStatus;
      final latestResStatus = updatedRescueAlerts.isNotEmpty
          ? updatedRescueAlerts.first.status
          : nextPopup.rescueStatus;

      // Build granular Police Thana & Rescue 1122 stage descriptions
      final String polDetail;
      if (latestPolStatus == 'FIR FILED (AT THANA)') {
        polDetail = 'FIR FILED – IN CUSTODY at NW Police Thana';
      } else if (latestPolStatus == 'ESCORT → THANA') {
        polDetail = '${nextPopup.violatorPlate ?? "LEA-9019"} – POLICE CUSTODY · Escorting to Thana';
      } else if (latestPolStatus == 'ON_SCENE') {
        polDetail = '${nextPopup.violatorPlate ?? "LEA-9019"} – POLICE CUSTODY · Securing violator';
      } else {
        polDetail = 'REPORT RECEIVED · POL-601 dispatched from NW Thana (Green Wave)';
      }

      final String resDetail;
      if (latestResStatus == 'RESCUE COMPLETE') {
        resDetail = 'RESCUE COMPLETE · ${nextPopup.affectedPlate ?? "SLW-4821"} admitted at SE Hospital';
      } else if (latestResStatus == 'TO HOSPITAL') {
        resDetail = 'Transporting ${nextPopup.affectedPlate ?? "SLW-4821"} to SE Rescue 1122 Hospital';
      } else if (latestResStatus == 'ON_SCENE') {
        resDetail = 'Ambulance on scene · Assisting affected vehicle VEH-101';
      } else {
        resDetail = 'SOS ALERT RECEIVED · AMB-701 dispatched from SE Hospital (Green Wave)';
      }

      final events = List<LifecycleEventEntry>.from(nextPopup.eventHistory);
      void recordOnce(String key, int stageNum, String title, String detail, String tag) {
        if (!_recordedMilestones.contains(key)) {
          _recordedMilestones.add(key);
          events.insert(
            0,
            LifecycleEventEntry(
              stageNumber: stageNum,
              stageTitle: title,
              detail: detail,
              tag: tag,
              elapsedSec: nextSimElapsed,
              timestamp: now,
            ),
          );
        }
      }

      int stageNum = nextPopup.lifecycleStage;
      String stageName = nextPopup.lifecycleStageName;

      if (nextSignalPreemptedBy != null && nextSignalPreemptedBy != 'SAFE-CLEAR') {
        recordOnce(
          'green_wave',
          6,
          'TRAFFIC: Emergency Green Wave activated',
          'Priority GREEN granted for $nextSignalPreemptedBy while conflicting axes stay RED',
          'TRAFFIC',
        );
      }

      if (latestPolStatus == 'ON_SCENE') {
        recordOnce('pol_on_scene', 9, 'POLICE: ${nextPopup.violatorPlate} – POLICE CUSTODY',
            'POL-601 reached intersection and secured violator ${nextPopup.violatorId}', 'POLICE');
        stageNum = math.max(stageNum, 9);
        stageName = 'Police Custody & Rescue Operation';
      }
      if (latestPolStatus == 'ESCORT → THANA') {
        recordOnce('pol_escort', 9, 'POLICE: Violator escorted to Police Thana',
            'POL-601 escorting ${nextPopup.violatorPlate} to NW Police Thana Bay 2', 'POLICE');
        stageNum = math.max(stageNum, 9);
        stageName = 'Police Escort & Rescue Transport';
      }
      if (latestPolStatus == 'FIR FILED (AT THANA)') {
        recordOnce('pol_fir', 9, 'POLICE: FIR FILED – IN CUSTODY',
            '${nextPopup.violatorPlate} parked in Bay 2 at NW Police Thana', 'POLICE');
        stageNum = math.max(stageNum, 9);
        stageName = 'FIR Filed · Rescue Operation';
      }
      if (latestResStatus == 'ON_SCENE') {
        recordOnce('res_on_scene', 9, 'RESCUE: Emergency assistance on scene',
            'AMB-701 assisting affected vehicle ${nextPopup.affectedVehicleId} (${nextPopup.affectedPlate})', 'RESCUE');
        stageNum = math.max(stageNum, 9);
        stageName = 'Rescue 1122 Emergency Assistance';
      }
      if (latestResStatus == 'TO HOSPITAL') {
        recordOnce('res_transport', 9, 'RESCUE: Affected vehicle transported to hospital',
            'AMB-701 transporting ${nextPopup.affectedVehicleId} (${nextPopup.affectedPlate}) to SE Rescue 1122 Hospital', 'RESCUE');
        stageNum = math.max(stageNum, 9);
        stageName = 'Rescue 1122 Hospital Transport';
      }
      if (latestResStatus == 'RESCUE COMPLETE') {
        recordOnce('res_complete', 9, 'RESCUE: RESCUE COMPLETE',
            '${nextPopup.affectedPlate} safely parked in Bay 2 at SE Rescue 1122 Hospital', 'RESCUE');
        stageNum = math.max(stageNum, 9);
        stageName = 'Rescue Complete · Verifying Road Safety';
      }

      final bool bothAtStation =
          policeCar.interceptionStatus == 'AT_STATION' &&
              ambCar.interceptionStatus == 'AT_STATION';
      final bool bothHandled =
          (latestPolStatus == 'ON_SCENE' ||
              latestPolStatus == 'ESCORT → THANA' ||
              latestPolStatus == 'FIR FILED (AT THANA)') &&
          (latestResStatus == 'ON_SCENE' ||
              latestResStatus == 'TO HOSPITAL' ||
              latestResStatus == 'RESCUE COMPLETE');

      // IMMEDIATE SLOWDOWN RELEASE as soon as the accident cars physically leave the intersection!
      final vioList = vehiclesWithHistory.where((x) => x.id == 'VIO-901');
      final affList = vehiclesWithHistory.where((x) => x.id == 'VEH-101');
      final bool vioLeftJunction = vioList.isNotEmpty &&
          !vioList.first.isCrashed &&
          vioList.first.position.dy < 66.0;
      final bool affLeftJunction = affList.isNotEmpty &&
          !affList.first.isCrashed &&
          affList.first.position.dy > 96.0;
      final bool vioOffNsRoad =
          vioList.isNotEmpty && vioList.first.position.dx < 107.0;
      final bool affOffNsRoad =
          affList.isNotEmpty && affList.first.position.dx > 133.0;
      final bool intersectionClearedNow = vioLeftJunction && affLeftJunction;

      if (intersectionClearedNow) {
        finalVehicles = finalVehicles.map((v) {
          final bool canRelease =
              (v.id == 'VEH-204' ||
                  v.id == 'VEH-206' ||
                  v.id == 'VEH-102' ||
                  v.id == 'VEH-201' ||
                  v.id == 'VEH-202') ||
              (v.id == 'VEH-205' && vioOffNsRoad) ||
              (v.id == 'VEH-203' && affOffNsRoad);
          if (canRelease && (v.isSpeedReducedForAccident || v.isRerouting)) {
            return v.copyWith(
              isSpeedReducedForAccident: false,
              isRerouting: false,
              speedStatus: 'TRAFFIC RESTORED',
              activeDriverAlert: 'Accident cleared — Resuming normal speed',
            );
          }
          return v;
        }).toList();
      }

      // STAGE 10: Automatic Road Clearance & Traffic Restoration as soon as BOTH units park at stations!
      if (bothAtStation) {
        _roadRestoreElapsed += dt;
        if (_roadRestoreElapsed >= 0.25) {
          recordOnce(
            'road_cleared',
            10,
            'SYSTEM: Accident cleared. Normal traffic resumed.',
            'ACCIDENT CLEARED – NORMAL TRAFFIC RESUMED at ${nextPopup.intersectionName}',
            'CLEARED',
          );
          final clearMsg = V2VMessageLog(
            id: 'V2I-CLR-${_logSeq++}',
            senderId: 'RSU-TRAFFIC-HUB',
            senderPlate: 'ROAD-CLEAR',
            receiverId: 'ALL VEHICLES',
            distanceMeters: 0.0,
            senderSpeedKmh: 0.0,
            headingDeg: 0.0,
            gpsLat: nextPopup.gpsLat,
            gpsLng: nextPopup.gpsLng,
            areaName: nextPopup.intersectionName,
            messageType: 'ROAD_CLEARED',
            channel: 'V2I_MULTIHOP',
            payloadText:
                '[${nextSimElapsed.toStringAsFixed(1).padLeft(4, "0")}s] SYSTEM: ACCIDENT CLEARED – NORMAL TRAFFIC RESUMED at ${nextPopup.intersectionName}.',
            accepted: true,
            deliveryStatus: V2VDeliveryStatus.accepted,
            statusReason: 'Stage 10: Automated Traffic Restoration',
            isNetworkWide: true,
            timestamp: now,
          );
          roadClearAlerts.add(clearMsg);
          nextSignalLocked = false;
          // Ensure all remaining vehicles resume normal speed cleanly!
          finalVehicles = finalVehicles.map((v) {
            if (v.isSpeedReducedForAccident || v.isRerouting || v.id == 'VEH-102') {
              return v.copyWith(
                isSpeedReducedForAccident: false,
                isRerouting: false,
                speedStatus: 'TRAFFIC RESTORED',
                activeDriverAlert: 'ACCIDENT CLEARED – NORMAL TRAFFIC RESUMED',
              );
            }
            return v;
          }).toList();

          nextPopup = nextPopup.copyWith(
            phase: 'CLEARED',
            lifecycleStage: 10,
            lifecycleStageName: 'Road Clearance & Traffic Restoration',
            title: 'ACCIDENT CLEARED – NORMAL TRAFFIC RESUMED',
            subtitle:
                'Both Police Thana FIR & Rescue 1122 transport completed. Intersection reopened safely.',
            policeStatus: latestPolStatus,
            policeStageDetail: polDetail,
            rescueStatus: latestResStatus,
            rescueStageDetail: resDetail,
            blockageRemainingSeconds: 0,
            roadCleared: true,
            eventHistory: events,
          );
        } else {
          nextPopup = nextPopup.copyWith(
            phase: 'MANAGED',
            lifecycleStage: stageNum,
            lifecycleStageName: stageName,
            policeStatus: latestPolStatus,
            policeStageDetail: polDetail,
            rescueStatus: latestResStatus,
            rescueStageDetail: resDetail,
            blockageRemainingSeconds: remSec,
            eventHistory: events,
          );
        }
      } else {
        nextPopup = nextPopup.copyWith(
          phase: bothHandled ? 'MANAGED' : nextPopup.phase,
          lifecycleStage: stageNum,
          lifecycleStageName: stageName,
          policeStatus: latestPolStatus,
          policeStageDetail: polDetail,
          rescueStatus: latestResStatus,
          rescueStageDetail: resDetail,
          blockageRemainingSeconds: remSec,
          eventHistory: events,
        );
      }
    }

    final mergedLogs = newV2vLogs.isNotEmpty
        ? [...newV2vLogs, ...state.v2vLogs]
        : state.v2vLogs;
    final mergedV2i = (areaRoamingAlerts.isNotEmpty ||
            violationAlerts.isNotEmpty ||
            roadClearAlerts.isNotEmpty)
        ? [
            ...roadClearAlerts,
            ...violationAlerts,
            ...areaRoamingAlerts,
            ...state.v2iSecurityAlerts,
          ]
        : state.v2iSecurityAlerts;

    final double nextImpactAge =
        state.impactFlashAgeSec < 5.0 ? state.impactFlashAgeSec + dt : 99.0;

    final hostCar = finalVehicles.firstWhere(
      (v) => v.id == 'VEH-101',
      orElse: () => finalVehicles.first,
    );
    if ((hostCar.currentSpeedKmh - _ref.read(driverProvider).currentSpeed).abs() >= 2.0) {
      _ref.read(driverProvider.notifier).updateSpeed(hostCar.currentSpeedKmh);
    }

    // Smooth interpolated camera target when Follow-Car is enabled (Section 15)
    final selectedAfterTick = finalVehicles.firstWhere(
      (v) => v.id == state.selectedVehicleId,
      orElse: () => finalVehicles.first,
    );
    final Offset? nextSmoothCam = state.followSelectedCar
        ? Offset.lerp(
            state.smoothCameraFocus ?? selectedAfterTick.position,
            selectedAfterTick.position,
            0.18,
          )
        : null;

    state = state.copyWith(
      vehicles: finalVehicles,
      smoothCameraFocus: nextSmoothCam,
      clearSmoothCamera: !state.followSelectedCar,
      activeLinks: activeLinks,
      v2vLogs: mergedLogs.length > 220 ? mergedLogs.sublist(0, 220) : mergedLogs,
      v2iSecurityAlerts:
          mergedV2i.length > 150 ? mergedV2i.sublist(0, 150) : mergedV2i,
      policeReports: updatedPoliceReports,
      rescueAlerts: updatedRescueAlerts,
      incidentPopup: nextPopup,
      redLightViolationDetected: nextRedViolationDetected,
      signalLockedForScenario: nextSignalLocked,
      impactFlashAgeSec: nextImpactAge,
      simulationElapsedSec: nextSimElapsed,
      securityIncidents: updatedSecurityIncidents,
      broadcastWaves: nextWaves,
      nsSignalGreen: nextNsGreen,
      signalPreemptedBy: nextSignalPreemptedBy,
      clearSignalPreemption: nextSignalPreemptedBy == null,
      totalV2VExchanges: state.totalV2VExchanges + newExchangeCount,
      acceptedCount: state.acceptedCount + dAcc,
      rejectedCount: state.rejectedCount + dRej,
      droppedCount: state.droppedCount + dDrop,
      invalidCount: state.invalidCount + dInv,
      expiredCount: state.expiredCount + dExp,
      bannerTitle: liveRoamingBannerTitle ?? state.bannerTitle,
      bannerSubtitle: liveRoamingBannerSub ?? state.bannerSubtitle,
      bannerColor: liveRoamingBannerTitle != null
          ? const Color(0xFFDC2626)
          : state.bannerColor,
      bannerExpiresAt: liveRoamingBannerTitle != null
          ? now.add(const Duration(seconds: 6))
          : state.bannerExpiresAt,
      clearBanner: liveRoamingBannerTitle == null &&
          state.bannerExpiresAt != null &&
          now.isAfter(state.bannerExpiresAt!),
    );

    _checkOverlapsAndReport();
  }

  /// Builds an ordinary 50m V2V BSM and evaluates delivery outcome:
  /// ACCEPTED, REJECTED (rogue/malicious), INVALID (corrupt/spoofed kinematics), or EXPIRED (stale TTL).
  V2VMessageLog _buildOrdinaryBsm(
    SimVehicle sender,
    SimVehicle receiver,
    double distGeo,
    SimMapPreset map,
    DateTime now,
  ) {
    final (lat, lng) = map.metersToGps(sender.position);
    final area = map.nearestAreaName(sender.position);
    final heading = sender.headingDeg;
    final dir = sender.compassDir;
    final seq = _logSeq++;

    V2VDeliveryStatus status = V2VDeliveryStatus.accepted;
    String reason = 'Verified BSM within 50m Haversine range';
    String payload =
        'BSM [${sender.licensePlate}]: ${sender.currentSpeedKmh.toStringAsFixed(0)} km/h · Hdg ${heading.toStringAsFixed(0)}° $dir | GPS (${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)})';

    if (sender.isAttacking || sender.role == 'rogue') {
      if (seq % 2 == 0) {
        status = V2VDeliveryStatus.rejected;
        reason = 'Rejected: Untrusted Rogue trust (${sender.trustScore.toStringAsFixed(0)}%)';
        payload =
            'REJECTED BSM [${sender.licensePlate}]: Trust ${sender.trustScore.toStringAsFixed(0)}% too low · GPS (${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}) · Hdg ${heading.toStringAsFixed(0)}° $dir';
      } else {
        status = V2VDeliveryStatus.invalid;
        reason = 'Invalid: Dead-reckoning GPS residual check failed';
        payload =
            'INVALID BSM [${sender.licensePlate}]: Forged coordinates/speed checksum mismatch in $area';
      }
    } else if (sender.role == 'suspicious' && seq % 3 == 0) {
      status = V2VDeliveryStatus.expired;
      reason = 'Expired: BSM timestamp TTL > 2.0s (replay/stale risk)';
      payload =
          'EXPIRED BSM [${sender.licensePlate}]: Stale timestamp (>2s TTL) discarded in $area · Hdg ${heading.toStringAsFixed(0)}° $dir';
    }

    return V2VMessageLog(
      id: 'BSM-$seq',
      senderId: sender.id,
      senderPlate: sender.licensePlate,
      receiverId: receiver.id,
      distanceMeters: distGeo,
      senderSpeedKmh: sender.currentSpeedKmh,
      headingDeg: heading,
      gpsLat: lat,
      gpsLng: lng,
      areaName: area,
      messageType: 'BSM_TELEMETRY',
      channel: 'V2V_50M',
      payloadText: payload,
      accepted: status == V2VDeliveryStatus.accepted,
      deliveryStatus: status,
      statusReason: reason,
      isNetworkWide: false,
      timestamp: now,
    );
  }

  void _checkOverlapsAndReport() {
    // Strictly enforce ONLY ONE accident in the Smart Traffic Management scenario!
    if (state.smartTrafficScenarioActive && state.accidentReports.isNotEmpty) {
      return;
    }

    final vehicles = List<SimVehicle>.from(state.vehicles);
    final map = state.mapPreset;
    final now = DateTime.now();

    for (int i = 0; i < vehicles.length; i++) {
      for (int j = i + 1; j < vehicles.length; j++) {
        final a = vehicles[i];
        final b = vehicles[j];

        // In Smart Traffic scenario, only the primary N->S car vs E->W Red-Light Violator can collide!
        if (state.smartTrafficScenarioActive) {
          final isPrimaryPair = (a.id == 'VEH-101' && b.id == 'VIO-901') ||
              (a.id == 'VIO-901' && b.id == 'VEH-101');
          if (!isPrimaryPair) continue;
        }

        final pairKey = ([a.id, b.id]..sort()).join('_');

        // Section 10: True simulation-space OBB-SAT footprint collision geometry (4.6m × 2.0m),
        // NEVER triggered by visual icon rendering scale!
        final bool realObbCollision = SimCollisionMath.obbIntersects(
          a.position,
          a.headingRad,
          b.position,
          b.headingRad,
        );

        if (realObbCollision && !_activeCrashPairs.contains(pairKey)) {
          _activeCrashPairs.add(pairKey);

          final crashPoint = Offset(
            (a.position.dx + b.position.dx) * 0.5,
            (a.position.dy + b.position.dy) * 0.5,
          );
          final (lat, lng) = map.metersToGps(crashPoint);
          final roadName = map.nearestRoadName(crashPoint);
          final areaName = map.intersections.isNotEmpty
              ? map.intersections.first.name
              : map.nearestAreaName(crashPoint);
          final accidentId = 'ACC-${_accidentSeq++}';
          final policeReportId = 'POL-${_policeSeq++}';
          final rescueAlertId = 'R1122-${_rescueSeq++}';
          final speedsBeforeImpact = <String, double>{
            a.id: double.parse(a.currentSpeedKmh.toStringAsFixed(1)),
            b.id: double.parse(b.currentSpeedKmh.toStringAsFixed(1)),
          };

          // Identify Responsible Vehicle (e.g. Red-Light Violator / Rogue) vs Affected Vehicle
          final SimVehicle responsible = (a.isRedLightViolator ||
                  a.role == 'rogue' ||
                  a.currentSpeedKmh > b.currentSpeedKmh)
              ? a
              : b;
          final SimVehicle affected = responsible.id == a.id ? b : a;
          final bool wasRedLightCrash =
              responsible.isRedLightViolator || state.redLightViolationDetected;

          final policeUnit = vehicles.firstWhere(
            (v) => v.role == 'police',
            orElse: () => vehicles.last,
          );
          final rescueUnit = vehicles.firstWhere(
            (v) => v.role == 'ambulance',
            orElse: () => vehicles.last,
          );

          // Compute clean road-following dispatch routes stopping safely beside the crash (no secondary overlap!)
          final List<Offset> policeWaypoints;
          final List<String> policeRouteLabels;
          final List<Offset> rescueWaypoints;
          final List<String> rescueRouteLabels;
          if (map.id == 'smart_traffic_intersection') {
            policeWaypoints = const [
              Offset(113.5, 44.0),
              Offset(113.5, 67.0),
            ];
            policeRouteLabels = const [
              'Police Station (NW Thana)',
              'North – South Road',
              'Central Signal Intersection',
            ];
            rescueWaypoints = const [
              Offset(126.5, 126.0),
              Offset(126.5, 89.0),
            ];
            rescueRouteLabels = const [
              'Rescue 1122 Hospital (SE)',
              'North – South Road',
              'Central Signal Intersection',
            ];
          } else {
            final (pw, pl) = _computePoliceNetworkRoute(
              map,
              policeUnit.position,
              crashPoint,
            );
            policeWaypoints = pw;
            policeRouteLabels = pl;
            final (rw, rl) = _computePoliceNetworkRoute(
              map,
              rescueUnit.position,
              crashPoint,
            );
            rescueWaypoints = rw;
            rescueRouteLabels = rl;
          }

          // Step 4: Automatic Accident Detection V2I Log
          final accidentAlertMsg = V2VMessageLog(
            id: 'V2I-ACC-${_logSeq++}',
            senderId: 'SMART-SENSOR-01',
            senderPlate: '${responsible.licensePlate} & ${affected.licensePlate}',
            receiverId: 'ALL (${vehicles.length} VEHICLES)',
            distanceMeters: 0.0,
            senderSpeedKmh: responsible.currentSpeedKmh,
            headingDeg: responsible.headingDeg,
            gpsLat: lat,
            gpsLng: lng,
            areaName: areaName,
            messageType: 'ACCIDENT_ALERT',
            channel: 'V2I_MULTIHOP',
            payloadText:
                '🚨 ACCIDENT DETECTED [$accidentId] at $areaName: Responsible [${responsible.licensePlate}] (${responsible.currentSpeedKmh.round()} km/h) collided with Affected [${affected.licensePlate}] (${affected.currentSpeedKmh.round()} km/h).',
            accepted: true,
            deliveryStatus: V2VDeliveryStatus.accepted,
            statusReason:
                'Automatic AI Camera & OBB-SAT Sensor Detection — Both vehicles stopped',
            isNetworkWide: true,
            timestamp: now,
          );

          // Step 5: Automatic Police Report V2I Log
          final policeMsg = V2VMessageLog(
            id: 'V2I-POL-${_logSeq++}',
            senderId: 'SMART-TRAFFIC-SYS',
            senderPlate: responsible.licensePlate,
            receiverId: 'POLICE (${policeUnit.id})',
            distanceMeters:
                map.geodesicDistanceMeters(policeUnit.position, crashPoint),
            senderSpeedKmh: responsible.currentSpeedKmh,
            headingDeg: responsible.headingDeg,
            gpsLat: lat,
            gpsLng: lng,
            areaName: areaName,
            messageType: 'POLICE_DISPATCH',
            channel: 'V2I_MULTIHOP',
            payloadText:
                '🚓 AUTO POLICE REPORT [$policeReportId]: Responsible Reg [${responsible.licensePlate}] (${responsible.id}) ${wasRedLightCrash ? "broke East→West RED light and caused accident" : "involved in collision"} at $areaName.',
            accepted: true,
            deliveryStatus: V2VDeliveryStatus.accepted,
            statusReason: 'Automatic Police Report transmitted with violator registration',
            isNetworkWide: true,
            timestamp: now,
          );

          // Step 6: Automatic Rescue 1122 SOS Emergency Alert Log
          final rescueMsg = V2VMessageLog(
            id: 'V2I-1122-${_logSeq++}',
            senderId: 'SMART-TRAFFIC-SYS',
            senderPlate: affected.licensePlate,
            receiverId: 'RESCUE 1122 (${rescueUnit.id})',
            distanceMeters:
                map.geodesicDistanceMeters(rescueUnit.position, crashPoint),
            senderSpeedKmh: affected.currentSpeedKmh,
            headingDeg: affected.headingDeg,
            gpsLat: lat,
            gpsLng: lng,
            areaName: areaName,
            messageType: 'RESCUE_1122_SOS',
            channel: 'V2I_MULTIHOP',
            payloadText:
                '🚑 RESCUE 1122 SOS [$rescueAlertId]: Affected vehicle [${affected.licensePlate}] (${affected.id}) hit at $areaName (GPS ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}). Immediate medical assistance dispatched!',
            accepted: true,
            deliveryStatus: V2VDeliveryStatus.accepted,
            statusReason: 'Automatic Rescue 1122 SOS Alert — Ambulance AMB-701 dispatched',
            isNetworkWide: true,
            timestamp: now,
          );

          // Step 7: Road Blockage (~5 min) Notification to Approaching Vehicles
          final blockageMsg = V2VMessageLog(
            id: 'V2I-BLK-${_logSeq++}',
            senderId: 'RSU-TRAFFIC-HUB',
            senderPlate: 'ROAD-BLOCKED',
            receiverId: 'APPROACHING VEHICLES',
            distanceMeters: 0.0,
            senderSpeedKmh: 0.0,
            headingDeg: 0.0,
            gpsLat: lat,
            gpsLng: lng,
            areaName: areaName,
            messageType: 'ROAD_BLOCKAGE',
            channel: 'V2I_MULTIHOP',
            payloadText:
                '⛔ ROAD BLOCKED (~5 MIN): $areaName blocked due to accident. Approaching vehicles advised to take Alternative Route or reduce speed.',
            accepted: true,
            deliveryStatus: V2VDeliveryStatus.accepted,
            statusReason: 'Smart Traffic Road Blockage Broadcast (Est. 5 minutes)',
            isNetworkWide: true,
            timestamp: now,
          );

          final accidentReport = AccidentReport(
            id: accidentId,
            involvedVehicleIds: [responsible.id, affected.id],
            involvedPlates: [responsible.licensePlate, affected.licensePlate],
            involvedSpeedsKmh: speedsBeforeImpact,
            collisionModel: 'AI Camera + OBB-SAT (4.6m × 2.0m)',
            roadName: roadName,
            areaName: areaName,
            worldPosition: crashPoint,
            gpsLat: lat,
            gpsLng: lng,
            severity: 'Critical',
            notifiedVehiclesCount: vehicles.length,
            policeNotified: true,
            timestamp: now,
          );

          final policeCrashReport = PoliceReport(
            id: policeReportId,
            offenderId: responsible.id,
            offenderPlate: responsible.licensePlate,
            misbehaviorType: wasRedLightCrash
                ? 'Red Light Violation + Accident ($accidentId)'
                : 'Confirmed Collision Accident ($accidentId)',
            roadName: roadName,
            areaName: areaName,
            gpsLat: lat,
            gpsLng: lng,
            evidence:
                'Responsible: ${responsible.id} [Reg ${responsible.licensePlate}] at ${responsible.currentSpeedKmh.round()} km/h. Affected: ${affected.id} [Reg ${affected.licensePlate}]. ${wasRedLightCrash ? "Violator crossed East→West RED light." : "OBB-SAT intersection collision."}',
            assignedUnit: policeUnit.id,
            status: 'EN_ROUTE',
            patrolRoute: policeRouteLabels,
            distanceToTargetMeters:
                map.geodesicDistanceMeters(policeUnit.position, crashPoint),
            timestamp: now,
          );

          final rescueAlert = Rescue1122Alert(
            id: rescueAlertId,
            accidentId: accidentId,
            affectedVehicleId: affected.id,
            affectedPlate: affected.licensePlate,
            locationName: areaName,
            roadName: roadName,
            gpsLat: lat,
            gpsLng: lng,
            assignedUnit: rescueUnit.id,
            status: 'EN_ROUTE',
            distanceToSceneMeters:
                map.geodesicDistanceMeters(rescueUnit.position, crashPoint),
            details:
                'Affected vehicle ${affected.id} [Reg ${affected.licensePlate}] impacted at $areaName. Rescue 1122 ${rescueUnit.id} dispatched via ${rescueRouteLabels.join(" → ")}.',
            timestamp: now,
          );

          // Step 8 & 9: Build individualized notifications & live route/speed actions for other vehicles
          final vehicleNotices = <VehicleNotificationNotice>[];
          final extraVehicleV2iLogs = <V2VMessageLog>[];

          final updatedVehicles = vehicles.map((v) {
            if (v.id == responsible.id) {
              final inbox = [accidentAlertMsg, policeMsg, ...v.receivedMessages];
              // Separate slightly into realistic T-bone posture so BOTH crashed cars stay clearly visible!
              final separatedPos = map.id == 'smart_traffic_intersection'
                  ? const Offset(119.0, 78.5)
                  : v.position;
              return v.copyWith(
                position: separatedPos,
                previousSpeedKmh: responsible.currentSpeedKmh,
                currentSpeedKmh: 0.0,
                targetSpeedKmh: 0.0,
                isStopped: true,
                isCrashed: true,
                crashedWithId: affected.id,
                securityStatus: 'MALICIOUS',
                trustScore: 15.0,
                speedStatus: 'STOPPED (VIOLATOR CRASH)',
                riskStatus: SafetyRiskStatus.critical,
                safetyDecision: SafetyDecision.stop,
                activeDriverAlert:
                    'Accident Detected · Automatic Police Report ($policeReportId) filed',
                receivedMessages: inbox.length > 40 ? inbox.sublist(0, 40) : inbox,
              );
            }
            if (v.id == affected.id) {
              final inbox = [accidentAlertMsg, rescueMsg, ...v.receivedMessages];
              final separatedPos = map.id == 'smart_traffic_intersection'
                  ? const Offset(113.5, 81.5)
                  : v.position;
              return v.copyWith(
                position: separatedPos,
                previousSpeedKmh: affected.currentSpeedKmh,
                currentSpeedKmh: 0.0,
                targetSpeedKmh: 0.0,
                isStopped: true,
                isCrashed: true,
                crashedWithId: responsible.id,
                speedStatus: 'STOPPED (RESCUE 1122 ALERTED)',
                riskStatus: SafetyRiskStatus.critical,
                safetyDecision: SafetyDecision.stop,
                activeDriverAlert:
                    'SOS Sent to Rescue 1122 ($rescueAlertId) — Ambulance en route',
                receivedMessages: inbox.length > 40 ? inbox.sublist(0, 40) : inbox,
              );
            }
            if (v.role == 'police') {
              final inbox = [policeMsg, accidentAlertMsg, ...v.receivedMessages];
              return v.copyWith(
                interceptionStatus: 'EN_ROUTE',
                activeDispatchRoute: policeWaypoints,
                patrolRouteLabels: policeRouteLabels,
                destinationLabel: 'Accident $accidentId',
                speedStatus: 'POLICE EN ROUTE → $accidentId',
                activeDriverAlert:
                    'Dispatched to $areaName · Responsible Reg ${responsible.licensePlate}',
                receivedMessages: inbox.length > 40 ? inbox.sublist(0, 40) : inbox,
              );
            }
            if (v.role == 'ambulance') {
              final inbox = [rescueMsg, accidentAlertMsg, ...v.receivedMessages];
              return v.copyWith(
                interceptionStatus: 'EN_ROUTE',
                activeDispatchRoute: rescueWaypoints,
                patrolRouteLabels: rescueRouteLabels,
                destinationLabel: 'Rescue 1122 → ${affected.licensePlate}',
                speedStatus: 'RESCUE 1122 EN ROUTE',
                activeDriverAlert:
                    'SOS Rescue 1122 to $areaName · Affected ${affected.licensePlate}',
                receivedMessages: inbox.length > 40 ? inbox.sublist(0, 40) : inbox,
              );
            }

            // Step 8: Approaching vehicles that CAN take Alternative Bypass Route!
            if (map.id == 'smart_traffic_intersection' &&
                (v.id == 'VEH-201' || v.id == 'VEH-202')) {
              final bool isNorthCar = v.id == 'VEH-201';
              final List<Offset> bypassRoute = isNorthCar
                  ? const [
                      Offset(214.0, 22.0),
                      Offset(214.0, 148.0),
                      Offset(113.5, 148.0),
                      Offset(26.0, 148.0),
                      Offset(26.0, 22.0),
                    ]
                  : const [
                      Offset(214.0, 148.0),
                      Offset(26.0, 148.0),
                      Offset(26.0, 22.0),
                      Offset(214.0, 22.0),
                    ];
              final routeLabel = isNorthCar
                  ? 'North Bypass → East Bypass → South Bypass'
                  : 'East Bypass → South Bypass → West Bypass';

              final altMsg = V2VMessageLog(
                id: 'V2I-ALT-${_logSeq++}',
                senderId: 'RSU-TRAFFIC-HUB',
                senderPlate: v.licensePlate,
                receiverId: '${v.id} [${v.licensePlate}]',
                distanceMeters: map.geodesicDistanceMeters(v.position, crashPoint),
                senderSpeedKmh: v.currentSpeedKmh,
                headingDeg: v.headingDeg,
                gpsLat: lat,
                gpsLng: lng,
                areaName: areaName,
                messageType: 'ALT_ROUTE_SUGGESTION',
                channel: 'V2I_MULTIHOP',
                payloadText:
                    '[${state.simulationElapsedSec.toStringAsFixed(1).padLeft(4, "0")}s] ${v.id}: ROAD BLOCKED 5 MIN – ALTERNATIVE ROUTE ($routeLabel).',
                accepted: true,
                deliveryStatus: V2VDeliveryStatus.accepted,
                statusReason: 'Alternative Route Suggestion accepted — avoiding congestion',
                isNetworkWide: true,
                timestamp: now,
              );
              extraVehicleV2iLogs.add(altMsg);
              vehicleNotices.add(
                VehicleNotificationNotice(
                  vehicleId: v.id,
                  licensePlate: v.licensePlate,
                  vehicleLabel: v.name,
                  actionType: 'REROUTE',
                  headline: 'ROAD BLOCKED 5 MIN – ALTERNATIVE ROUTE',
                  message:
                      'ROAD BLOCKED 5 MIN – ALTERNATIVE ROUTE · Diverting clockwise onto outer bypass.',
                  suggestedRoute: routeLabel,
                  timestamp: now,
                ),
              );

              final inbox = [altMsg, blockageMsg, ...v.receivedMessages];
              return v.copyWith(
                routeWaypoints: bypassRoute,
                waypointIndex: 0,
                isRerouting: true,
                targetCruiseSpeedKmh: 46.0,
                speedStatus: 'ALT ROUTE (BYPASS)',
                activeDriverAlert: 'ROAD BLOCKED 5 MIN – ALTERNATIVE ROUTE ($routeLabel)',
                receivedMessages: inbox.length > 40 ? inbox.sublist(0, 40) : inbox,
              );
            }

            // Step 8: Approaching vehicles that cannot reroute receive SLOW DOWN warning & reduce speed smoothly!
            if (map.id == 'smart_traffic_intersection' &&
                (v.id == 'VEH-203' ||
                    v.id == 'VEH-204' ||
                    v.id == 'VEH-205' ||
                    v.id == 'VEH-206')) {
              final spdMsg = V2VMessageLog(
                id: 'V2I-SPD-${_logSeq++}',
                senderId: 'RSU-TRAFFIC-HUB',
                senderPlate: v.licensePlate,
                receiverId: '${v.id} [${v.licensePlate}]',
                distanceMeters: map.geodesicDistanceMeters(v.position, crashPoint),
                senderSpeedKmh: v.currentSpeedKmh,
                headingDeg: v.headingDeg,
                gpsLat: lat,
                gpsLng: lng,
                areaName: areaName,
                messageType: 'SPEED_REDUCTION_ALERT',
                channel: 'V2I_MULTIHOP',
                payloadText:
                    '[${state.simulationElapsedSec.toStringAsFixed(1).padLeft(4, "0")}s] ${v.id}: Speed reduction warning received (SLOW DOWN from ${v.currentSpeedKmh.round()} km/h).',
                accepted: true,
                deliveryStatus: V2VDeliveryStatus.accepted,
                statusReason: 'Speed Reduction Alert — Decelerating safely before intersection',
                isNetworkWide: true,
                timestamp: now,
              );
              extraVehicleV2iLogs.add(spdMsg);
              vehicleNotices.add(
                VehicleNotificationNotice(
                  vehicleId: v.id,
                  licensePlate: v.licensePlate,
                  vehicleLabel: v.name,
                  actionType: 'SPEED_REDUCE',
                  headline: 'SLOW DOWN – ROAD BLOCKED AHEAD',
                  message:
                      'SLOW DOWN warning received (~5 min blockage ahead). Reducing speed & stopping safely.',
                  speedBeforeKmh: v.currentSpeedKmh,
                  targetSpeedKmh: 10.0,
                  timestamp: now,
                ),
              );

              final inbox = [spdMsg, blockageMsg, ...v.receivedMessages];
              return v.copyWith(
                isSpeedReducedForAccident: true,
                speedStatus: 'SLOW DOWN ↓ (BRAKING)',
                activeDriverAlert:
                    'SLOW DOWN warning received — decelerating safely before intersection',
                receivedMessages: inbox.length > 40 ? inbox.sublist(0, 40) : inbox,
              );
            }

            // Lawful waiting / other vehicles receive Road Blockage (~5 min) Notification
            vehicleNotices.add(
              VehicleNotificationNotice(
                vehicleId: v.id,
                licensePlate: v.licensePlate,
                vehicleLabel: v.name,
                actionType: 'BLOCKAGE',
                headline: 'Road Blocked (~5 min) Alert',
                message:
                    'Intersection blocked due to accident for ~5 minutes. Holding safely at signal.',
                timestamp: now,
              ),
            );
            final inbox = [blockageMsg, accidentAlertMsg, ...v.receivedMessages];
            return v.copyWith(
              activeDriverAlert: 'Road blocked (~5 min) at $areaName — hold position',
              receivedMessages: inbox.length > 40 ? inbox.sublist(0, 40) : inbox,
            );
          }).toList();

          final wave = NetworkBroadcastWave(
            id: 'ACC-WAVE-${now.millisecondsSinceEpoch}',
            origin: crashPoint,
            radiusMeters: 10.0,
            color: const Color(0xFFEA580C),
            label: 'ACCIDENT IN $areaName · CARS STOPPED',
          );

          final updatedV2i = [
            ...extraVehicleV2iLogs,
            blockageMsg,
            rescueMsg,
            policeMsg,
            accidentAlertMsg,
            ...state.v2iSecurityAlerts,
          ];

          _elapsedBlockageCountdown = 0.0;
          _roadRestoreElapsed = 0.0;
          final vioTime = _violationDetectedAt ?? now;
          final double crashSec = state.simulationElapsedSec;
          final initialLifecycleEvents = <LifecycleEventEntry>[
            LifecycleEventEntry(
              stageNumber: 8,
              stageTitle: 'VEH-203/204: Speed reduction warning received',
              detail:
                  'SLOW DOWN alert broadcast to approaching lanes — braking smoothly before intersection',
              tag: 'V2V',
              elapsedSec: crashSec + 0.3,
              timestamp: now,
            ),
            LifecycleEventEntry(
              stageNumber: 7,
              stageTitle: 'VEH-201/202: Alternative bypass route activated',
              detail:
                  'ROAD BLOCKED 5 MIN – ALTERNATIVE ROUTE · Clockwise outer bypass engaged',
              tag: 'V2V',
              elapsedSec: crashSec + 0.2,
              timestamp: now,
            ),
            LifecycleEventEntry(
              stageNumber: 7,
              stageTitle: 'V2V: Road blockage alert broadcast (05:00)',
              detail:
                  'ROAD BLOCKED (5 MIN) at $areaName · ${vehicleNotices.length} approaching OBUs notified',
              tag: 'V2V',
              elapsedSec: crashSec + 0.2,
              timestamp: now,
            ),
            LifecycleEventEntry(
              stageNumber: 5,
              stageTitle: 'RESCUE: SOS alert successfully transmitted',
              detail:
                  'SOS ALERT RECEIVED at SE Rescue 1122 · Affected ${affected.id} [${affected.licensePlate}] · AMB-701 dispatched',
              tag: 'RESCUE',
              elapsedSec: crashSec + 0.1,
              timestamp: now,
            ),
            LifecycleEventEntry(
              stageNumber: 4,
              stageTitle: 'POLICE: Accident report successfully transmitted',
              detail:
                  'REPORT RECEIVED at NW Police Thana · Violator ${responsible.id} [${responsible.licensePlate}] · POL-601 dispatched',
              tag: 'POLICE',
              elapsedSec: crashSec + 0.1,
              timestamp: now,
            ),
            LifecycleEventEntry(
              stageNumber: 3,
              stageTitle: 'OBB-SAT: Collision detected between ${responsible.id} and ${affected.id}',
              detail:
                  '${responsible.licensePlate} × ${affected.licensePlate} at GPS ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
              tag: 'ACCIDENT',
              elapsedSec: crashSec,
              timestamp: now,
            ),
            if (wasRedLightCrash)
              LifecycleEventEntry(
                stageNumber: 2,
                stageTitle: 'ANPR: ${responsible.licensePlate} red-light violation detected',
                detail:
                    '${responsible.id} [${responsible.licensePlate}] crossed East→West RED light',
                tag: 'ANPR',
                elapsedSec: _violationElapsedSec > 0.0 ? _violationElapsedSec : math.max(0.0, crashSec - 1.5),
                timestamp: vioTime,
              ),
          ];

          final incidentPopup = SmartTrafficIncidentPopupState(
            isActive: true,
            phase: 'ACCIDENT',
            lifecycleStage: 7,
            lifecycleStageName: 'Road Blocked (5 Min) · Emergency Dispatch Active',
            title: 'ROAD BLOCKED (5 MIN) · ACCIDENT',
            subtitle: wasRedLightCrash
                ? 'Red-light violator ${responsible.id} [${responsible.licensePlate}] collided with ${affected.id} [${affected.licensePlate}] at $areaName.'
                : 'Collision detected between ${responsible.id} [${responsible.licensePlate}] & ${affected.id} [${affected.licensePlate}] at $areaName.',
            intersectionName: areaName,
            gpsLat: lat,
            gpsLng: lng,
            nsSignalState: state.nsSignalGreen ? 'GREEN' : 'RED',
            ewSignalState: state.nsSignalGreen ? 'RED' : 'GREEN',
            violatorId: responsible.id,
            violatorPlate: responsible.licensePlate,
            violatorSpeedKmh: responsible.currentSpeedKmh,
            affectedVehicleId: affected.id,
            affectedPlate: affected.licensePlate,
            affectedSpeedKmh: affected.currentSpeedKmh,
            detectionSource: 'AI Camera + ANPR + OBB-SAT',
            policeReportId: policeReportId,
            policeStatus: 'REPORT RECEIVED',
            policeStageDetail:
                'REPORT RECEIVED · Plate ${responsible.licensePlate} · POL-601 dispatched',
            policeSummary:
                'Auto-report sent for Responsible Reg [${responsible.licensePlate}] (${responsible.id}) · Unit ${policeUnit.id} dispatched from NW Thana.',
            rescueAlertId: rescueAlertId,
            rescueStatus: 'SOS ALERT RECEIVED',
            rescueStageDetail:
                'SOS ALERT RECEIVED · Affected ${affected.licensePlate} · AMB-701 dispatched',
            rescueSummary:
                'SOS sent for Affected [${affected.licensePlate}] (${affected.id}) at GPS ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)} · Rescue 1122 ${rescueUnit.id} en route from SE Hospital.',
            blockageMinutes: 5,
            blockageRemainingSeconds: 300,
            roadCleared: false,
            accidentTimestamp: now,
            vehicleNotifications: vehicleNotices,
            eventHistory: initialLifecycleEvents,
            timestamp: now,
          );

          state = state.copyWith(
            vehicles: updatedVehicles,
            v2iSecurityAlerts:
                updatedV2i.length > 150 ? updatedV2i.sublist(0, 150) : updatedV2i,
            accidentReports: [accidentReport, ...state.accidentReports],
            policeReports: [policeCrashReport, ...state.policeReports],
            rescueAlerts: [rescueAlert, ...state.rescueAlerts],
            incidentPopup: incidentPopup,
            impactFlashAgeSec: 0.0,
            broadcastWaves: [...state.broadcastWaves, wave],
            totalNetworkBroadcasts: state.totalNetworkBroadcasts + 1,
            bannerTitle:
                '🚨 ACCIDENT IN $areaName: [${responsible.licensePlate}] & [${affected.licensePlate}] STOPPED',
            bannerSubtitle:
                'Police ($policeReportId) & Rescue 1122 ($rescueAlertId) alerted · Road blocked ~5 min.',
            bannerColor: const Color(0xFFDC2626),
            bannerExpiresAt: now.add(const Duration(seconds: 8)),
          );

          _ref.read(driverProvider.notifier).addLiveAlert(
                AlertModel(
                  id: accidentId,
                  category: 'Traffic',
                  title:
                      'Accident at $areaName: [${responsible.licensePlate}] & [${affected.licensePlate}]',
                  description:
                      'Collision detected (${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}). Police ${policeUnit.id} & Rescue 1122 ${rescueUnit.id} dispatched; road blocked ~5 min.',
                  timestamp: now,
                  severity: 'Critical',
                  vehicleId: responsible.id,
                ),
              );

          _apiService.postAccidentReport(
            accidentId: accidentId,
            involvedVehicles: [responsible.id, affected.id],
            involvedPlates: [responsible.licensePlate, affected.licensePlate],
            involvedSpeedsKmh: speedsBeforeImpact,
            gpsLat: lat,
            gpsLng: lng,
            roadName: roadName,
            areaName: areaName,
            notifiedVehiclesCount: vehicles.length,
            policeNotified: true,
          );
          _apiService.postPoliceReport(
            reportId: policeReportId,
            offenderId: responsible.id,
            offenderPlate: responsible.licensePlate,
            misbehaviorType: policeCrashReport.misbehaviorType,
            gpsLat: lat,
            gpsLng: lng,
            roadName: roadName,
            areaName: areaName,
            evidence: policeCrashReport.evidence,
            assignedUnit: policeUnit.id,
          );
          return;
        }
      }
    }
  }
}

final simulationProvider =
    StateNotifierProvider<SimulationNotifier, SimulationState>((ref) {
  return SimulationNotifier(ref, VanetApiService());
});
