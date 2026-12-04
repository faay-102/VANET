import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vanet_mobile/features/simulation/models/simulation_models.dart';
import 'package:vanet_mobile/features/simulation/services/autonomous_safety_controller.dart';
import 'package:vanet_mobile/features/simulation/widgets/city_map_painter.dart';
import 'package:vanet_mobile/models/explanation_model.dart';
import 'package:vanet_mobile/models/route_model.dart';
import 'package:vanet_mobile/models/trust_model.dart';

void main() {
  final sahiwalMap = SimMapPreset.presets.first;

  SimVehicle makeCar({
    required String id,
    required Offset pos,
    double headingRad = 0.0,
    double speedKmh = 54.0,
    double cruiseKmh = 54.0,
    String role = 'autonomous',
    String category = 'Autonomous',
    double trust = 95.0,
    bool isAttacking = false,
    bool isCrashed = false,
    bool emergencyVerified = false,
  }) {
    return SimVehicle(
      id: id,
      licensePlate: 'SLW-$id',
      name: id,
      role: role,
      category: category,
      color: Colors.blue,
      position: pos,
      headingRad: headingRad,
      routeWaypoints: const [Offset(30, 84), Offset(330, 84)],
      waypointIndex: 1,
      currentSpeedKmh: speedKmh,
      targetCruiseSpeedKmh: cruiseKmh,
      previousSpeedKmh: speedKmh,
      trustScore: trust,
      isAutonomous: true,
      isAttacking: isAttacking,
      isCrashed: isCrashed,
      emergencyCredentialVerified: emergencyVerified,
    );
  }

  group('Section 5: 50m Haversine Geodesic V2V Boundary', () {
    test('Vehicles 35m apart are strictly within 50m V2V radius', () {
      final d = sahiwalMap.geodesicDistanceMeters(
        const Offset(100, 84),
        const Offset(135, 84),
      );
      expect(d, closeTo(35.0, 1.0));
      expect(d <= sahiwalMap.v2vRangeMeters, isTrue);
    });

    test('Vehicles 62m apart are strictly outside 50m V2V radius', () {
      final d = sahiwalMap.geodesicDistanceMeters(
        const Offset(100, 84),
        const Offset(162, 84),
      );
      expect(d, closeTo(62.0, 1.5));
      expect(d > sahiwalMap.v2vRangeMeters, isTrue);
    });
  });

  group('Section 10: Simulation-Space OBB-SAT Collision Geometry', () {
    test('Detects true metric footprint overlap (2.0m apart same lane)', () {
      final collided = SimCollisionMath.obbIntersects(
        const Offset(100, 84),
        0.0,
        const Offset(102, 84),
        0.0,
      );
      expect(collided, isTrue);
    });

    test('Does NOT false-trigger on parallel adjacent lane (6m lateral separation)', () {
      final collided = SimCollisionMath.obbIntersects(
        const Offset(100, 84),
        0.0,
        const Offset(100, 78),
        0.0,
      );
      expect(collided, isFalse);
    });
  });

  group('Section 9 & 13: Physics-Constrained Autonomous Safety Controller', () {
    test('Commands emergency STOP for crashed vehicle blocking lane ahead', () {
      final ego = makeCar(id: 'VEH-101', pos: const Offset(100, 84), speedKmh: 58);
      final crashed = makeCar(
        id: 'VEH-102',
        pos: const Offset(116, 84),
        speedKmh: 0,
        isCrashed: true,
      );

      final res = AutonomousSafetyController.evaluate(
        ego: ego,
        allVehicles: [ego, crashed],
        map: sahiwalMap,
        nsSignalGreen: false,
      );
      expect(res.decision, SafetyDecision.stop);
      expect(res.riskStatus, SafetyRiskStatus.critical);
      expect(res.targetSpeedKmh, 0.0);
    });

    test('Commands defensive DECELERATE/BRAKE near low-trust suspicious/rogue vehicle', () {
      final ego = makeCar(id: 'VEH-101', pos: const Offset(100, 84), speedKmh: 60);
      final rogue = makeCar(
        id: 'ROG-901',
        pos: const Offset(118, 92),
        role: 'rogue',
        trust: 25.0,
        isAttacking: true,
      );

      final res = AutonomousSafetyController.evaluate(
        ego: ego,
        allVehicles: [ego, rogue],
        map: sahiwalMap,
        nsSignalGreen: false,
      );
      expect(
        res.decision == SafetyDecision.brake ||
            res.decision == SafetyDecision.decelerate,
        isTrue,
      );
      expect(res.riskType, 'SUSPICIOUS_VEHICLE');
    });

    test('Yields ONLY to cryptographically verified emergency vehicle, NOT unverified claim', () {
      final ego = makeCar(id: 'VEH-101', pos: const Offset(120, 84), speedKmh: 60);

      final verifiedAmb = makeCar(
        id: 'AMB-701',
        pos: const Offset(145, 92),
        role: 'ambulance',
        category: 'Ambulance',
        emergencyVerified: true,
      );
      final resVerified = AutonomousSafetyController.evaluate(
        ego: ego,
        allVehicles: [ego, verifiedAmb],
        map: sahiwalMap,
        nsSignalGreen: false,
      );
      expect(resVerified.riskType, 'VERIFIED_EMERGENCY');
      expect(
        resVerified.decision == SafetyDecision.decelerate ||
            resVerified.decision == SafetyDecision.brake,
        isTrue,
      );

      final unverifiedFakeAmb = makeCar(
        id: 'FAKE-AMB',
        pos: const Offset(145, 92),
        role: 'ambulance',
        category: 'Ambulance',
        trust: 90.0,
        emergencyVerified: false,
      );
      final resUnverified = AutonomousSafetyController.evaluate(
        ego: ego,
        allVehicles: [ego, unverifiedFakeAmb],
        map: sahiwalMap,
        nsSignalGreen: false,
      );
      expect(resUnverified.riskType, isNot('VERIFIED_EMERGENCY'));
    });

    test('NEVER blindly accelerates when rear car approaches if forward corridor is blocked', () {
      final ego = makeCar(id: 'VEH-101', pos: const Offset(140, 84), speedKmh: 48);
      final rearSpeeder =
          makeCar(id: 'RECKLESS', pos: const Offset(120, 84), speedKmh: 92);
      final leadCar =
          makeCar(id: 'LEAD', pos: const Offset(158, 84), speedKmh: 40);

      final res = AutonomousSafetyController.evaluate(
        ego: ego,
        allVehicles: [ego, rearSpeeder, leadCar],
        map: sahiwalMap,
        nsSignalGreen: false,
      );
      expect(res.decision, isNot(SafetyDecision.safeAccelerate));
    });
  });

  group('Sections 6, 7, 8 & 13: Model Serialization & Classification Contracts', () {
    test('ExplanationModel preserves 3-tier riskClass, plate, OOD, and disclaimer', () {
      final exp = ExplanationModel.fromJson({
        'prediction_id': 'PRED-1',
        'vehicle_id': 'VEH-102',
        'license_plate': 'SLW-2045',
        'prediction': 'Suspicious Vehicle',
        'risk_class': 'Suspicious',
        'confidence': 64.5,
        'attack_type': 'Inconsistent Movement',
        'is_ood': true,
        'ood_features': ['pos_residual'],
        'shap_features': {'pos_residual': 1.25},
        'lime_features': {'pos_residual': 0.31},
      });
      expect(exp.effectiveRiskClass, 'Suspicious');
      expect(exp.licensePlate, 'SLW-2045');
      expect(exp.isOod, isTrue);
      expect(exp.disclaimer.toLowerCase(), contains('model behavior'));
    });

    test('TrustModel parses 4-factor breakdown and category thresholds', () {
      final trust = TrustModel.fromJson({
        'vehicle_id': 'VEH-102',
        'trust_score': 62.5,
        'previous_score': 70.0,
        'time_decay_factor': 0.85,
        'factors': {
          'direct_observation': 55.0,
          'historical_behavior': 68.0,
          'communication_consistency': 72.0,
          'xai_confidence': 58.0,
        },
      });
      expect(trust.category, 'Suspicious');
      expect(trust.directObservation, 55.0);
      expect(trust.timeDecayFactor, 0.85);
    });

    test('RouteModel parses A* alternatives with distances and ETAs', () {
      final route = RouteModel.fromJson({
        'algorithm_used': 'A*',
        'recommended_route': ['A', 'D', 'C', 'F'],
        'distance_km': 13.3,
        'eta': 9.4,
        'alternatives': [
          {
            'path': ['A', 'D', 'C', 'E', 'F'],
            'distance_km': 15.0,
            'eta_min': 11.2,
            'avg_congestion': 21.5,
          }
        ],
      });
      expect(route.algorithmUsed, 'A*');
      expect(route.distance, '13.3 km');
      expect(route.alternatives.length, 1);
      expect(route.alternatives.first.distanceKm, 15.0);
    });
  });

  group('Map Simulation Upgrade: Smooth Turning & Viewport Pan/Zoom Transform', () {
    test('SimGeoMath.lerpAngle interpolates shortest arc across +/- pi boundary', () {
      final a = SimGeoMath.lerpAngle(math.pi - 0.1, -math.pi + 0.1, 0.5);
      // Shortest arc between 174° and -174° passes through ±180° (pi), NOT 0°!
      expect(a.abs(), closeTo(math.pi, 0.05));
    });

    test('MapViewportTransform shifts worldToScreen consistently with panOffsetMeters', () {
      const size = Size(720, 520);
      final baseTx = MapViewportTransform(
        canvasSize: size,
        map: sahiwalMap,
        zoomLevel: 1.5,
      );
      final pannedTx = MapViewportTransform(
        canvasSize: size,
        map: sahiwalMap,
        zoomLevel: 1.5,
        panOffsetMeters: const Offset(20.0, 10.0),
      );

      final basePt = baseTx.worldToScreen(const Offset(180, 130));
      final pannedPt = pannedTx.worldToScreen(const Offset(180, 130));
      expect(basePt.dx - pannedPt.dx, closeTo(20.0 * baseTx.scale, 0.01));
      expect(basePt.dy - pannedPt.dy, closeTo(10.0 * baseTx.scale, 0.01));

      final worldDelta = baseTx.screenDeltaToWorldDelta(Offset(baseTx.scale * 15, 0));
      expect(worldDelta.dx, closeTo(-15.0, 0.01));
    });
  });

  group('Smart Traffic Management & Accident Detection System', () {
    test('Default map preset places Police (NW) and Rescue 1122 (SE) in opposite corners with bypass ring', () {
      final preset = SimMapPreset.presets.first;
      expect(preset.id, 'smart_traffic_intersection');
      expect(preset.intersections.length, 1);
      expect(preset.intersections.first.hasRoundabout, isFalse);
      expect(preset.roads.length, 6); // N-S, E-W + 4 outer bypass roads
      final police = preset.landmarks.firstWhere((l) => l.kind == 'police_hq');
      final rescue = preset.landmarks.firstWhere((l) => l.kind == 'hospital');
      // Diagonally opposite: Police is NW (left, top), Rescue 1122 is SE (right, bottom)
      expect(police.boundsMeters.left < preset.worldWidthMeters * 0.5, isTrue);
      expect(police.boundsMeters.top < preset.worldHeightMeters * 0.5, isTrue);
      expect(rescue.boundsMeters.left > preset.worldWidthMeters * 0.5, isTrue);
      expect(rescue.boundsMeters.top > preset.worldHeightMeters * 0.5, isTrue);
    });

    test('SimVehicle supports dynamic alternative route switching and speed-reduction flags', () {
      final car = makeCar(id: 'VEH-201', pos: const Offset(54, 22));
      const bypassRoute = [Offset(214, 22), Offset(214, 148), Offset(26, 148)];
      final rerouted = car.copyWith(
        routeWaypoints: bypassRoute,
        waypointIndex: 0,
        isRerouting: true,
        activeDriverAlert: 'Rerouting via North Bypass → East Bypass',
      );
      expect(rerouted.routeWaypoints, bypassRoute);
      expect(rerouted.isRerouting, isTrue);
      expect(rerouted.activeDriverAlert, contains('Bypass'));

      final slowed = car.copyWith(
        isSpeedReducedForAccident: true,
        activeDriverAlert: 'Cannot change route — Reduce speed!',
      );
      expect(slowed.isSpeedReducedForAccident, isTrue);

      final escorted = car.copyWith(escortedByVehicleId: 'POL-601');
      expect(escorted.escortedByVehicleId, 'POL-601');
      expect(escorted.copyWith(clearEscort: true).escortedByVehicleId, isNull);
    });

    test('SmartTrafficIncidentPopupState carries Police, Rescue 1122, 5-min blockage & vehicle notices', () {
      final now = DateTime.now();
      final popup = SmartTrafficIncidentPopupState(
        isActive: true,
        phase: 'ACCIDENT',
        title: 'ACCIDENT HAPPENED',
        subtitle: 'Red-light violation collision',
        intersectionName: 'Central Signal Intersection',
        gpsLat: 30.665,
        gpsLng: 73.100,
        violatorId: 'VIO-901',
        violatorPlate: 'LEA-9019',
        affectedVehicleId: 'VEH-101',
        affectedPlate: 'SLW-4821',
        policeReportId: 'POL-501',
        rescueAlertId: 'R1122-1122',
        blockageMinutes: 5,
        blockageRemainingSeconds: 300,
        lifecycleStage: 7,
        lifecycleStageName: 'Alternative Routing & Speed Control Active',
        accidentTimestamp: now,
        eventHistory: [
          LifecycleEventEntry(
            stageNumber: 4,
            stageTitle: 'OBB-SAT Collision Detected',
            detail: 'LEA-9019 × SLW-4821',
            tag: 'ACCIDENT',
            timestamp: now,
          ),
        ],
        vehicleNotifications: [
          VehicleNotificationNotice(
            vehicleId: 'VEH-201',
            licensePlate: 'SLW-7124',
            vehicleLabel: 'Approaching EV',
            actionType: 'REROUTE',
            headline: 'Alternative Route',
            message: 'Road blocked ~5 min. Take North Bypass.',
            suggestedRoute: 'North Bypass → East Bypass',
            timestamp: now,
          ),
          VehicleNotificationNotice(
            vehicleId: 'VEH-203',
            licensePlate: 'SLW-5509',
            vehicleLabel: 'South Approach',
            actionType: 'SPEED_REDUCE',
            headline: 'Reduce Speed',
            message: 'Cannot reroute — reduce speed!',
            speedBeforeKmh: 36,
            targetSpeedKmh: 14,
            timestamp: now,
          ),
        ],
        timestamp: now,
      );
      expect(popup.blockageMinutes, 5);
      expect(popup.blockageRemainingSeconds, 300);
      expect(popup.lifecycleStage, 7);
      expect(popup.eventHistory.length, 1);
      expect(popup.vehicleNotifications.length, 2);
      final cleared = popup.copyWith(
        phase: 'CLEARED',
        lifecycleStage: 10,
        roadCleared: true,
        blockageRemainingSeconds: 0,
      );
      expect(cleared.roadCleared, isTrue);
      expect(cleared.lifecycleStage, 10);
      expect(cleared.blockageRemainingSeconds, 0);
    });
  });

  group('Dynamic V2V Ad-Hoc Communication & Autonomous Accident Prevention', () {
    test('Detects cross-direction approaching VEH-101 (N->S) & VEH-102 (E->W) across LOW/MEDIUM/HIGH risk', () {
      // HIGH RISK: converging at (113.5, 78.5) in ~1.2s
      final v1High = makeCar(
        id: 'VEH-101',
        pos: const Offset(113.5, 60.0),
        headingRad: math.pi / 2,
        speedKmh: 54.0,
      );
      final v2High = makeCar(
        id: 'VEH-102',
        pos: const Offset(132.0, 78.5),
        headingRad: math.pi,
        speedKmh: 54.0,
      );
      final high = AutonomousSafetyController.analyzePairApproach(v1High, v2High);
      expect(high.isApproaching, isTrue);
      expect(high.riskLevel, SafetyRiskStatus.critical);
      expect(high.riskLevel.label, 'HIGH RISK');
      expect(high.ttcSeconds, isNotNull);

      // MEDIUM RISK: converging at ~3.0s
      final v1Med = makeCar(
        id: 'VEH-101',
        pos: const Offset(113.5, 42.0),
        headingRad: math.pi / 2,
        speedKmh: 54.0,
      );
      final v2Med = makeCar(
        id: 'VEH-102',
        pos: const Offset(150.0, 78.5),
        headingRad: math.pi,
        speedKmh: 54.0,
      );
      final med = AutonomousSafetyController.analyzePairApproach(v1Med, v2Med);
      expect(med.isApproaching, isTrue);
      expect(med.riskLevel, SafetyRiskStatus.warning);
      expect(med.riskLevel.label, 'MEDIUM RISK');

      // MOVING AWAY: zero false-positive risk!
      final v1Away = makeCar(
        id: 'VEH-101',
        pos: const Offset(113.5, 110.0),
        headingRad: math.pi / 2,
        speedKmh: 54.0,
      );
      final v2Away = makeCar(
        id: 'VEH-102',
        pos: const Offset(80.0, 78.5),
        headingRad: math.pi,
        speedKmh: 54.0,
      );
      final away = AutonomousSafetyController.analyzePairApproach(v1Away, v2Away);
      expect(away.isApproaching, isFalse);
      expect(away.riskLevel, SafetyRiskStatus.safe);
    });

    test('Autonomous emergency braking triggers on yielding cross-direction car without signals', () {
      // Both cars are equally 19.14m from hub (120, 85) on converging cross paths;
      // the asymmetric tie-breaker makes VEH-102 yield/stop while VEH-101 clears safely (no deadlock).
      final v101 = makeCar(
        id: 'VEH-101',
        pos: const Offset(113.5, 67.0),
        headingRad: math.pi / 2,
        speedKmh: 54.0,
      );
      final v102 = makeCar(
        id: 'VEH-102',
        pos: const Offset(138.0, 78.5),
        headingRad: math.pi,
        speedKmh: 54.0,
      );
      final res102 = AutonomousSafetyController.evaluate(
        ego: v102,
        allVehicles: [v101, v102],
        map: sahiwalMap,
        nsSignalGreen: true,
        ignoreTrafficSignals: true,
      );
      expect(res102.decision, SafetyDecision.stop);
      expect(res102.riskStatus, SafetyRiskStatus.critical);
      expect(res102.targetSpeedKmh, 0.0);

      final res101 = AutonomousSafetyController.evaluate(
        ego: v101,
        allVehicles: [v101, v102],
        map: sahiwalMap,
        nsSignalGreen: true,
        ignoreTrafficSignals: true,
      );
      expect(res101.decision, SafetyDecision.decelerate);
    });

    test('ActiveV2VLink and SimVehicle track connected peers and dynamic risk metadata', () {
      final link = ActiveV2VLink(
        fromId: 'VEH-101',
        toId: 'VEH-102',
        fromPos: const Offset(113.5, 50),
        toPos: const Offset(145, 78.5),
        distanceMeters: 42.5,
        isAlert: true,
        riskLevel: SafetyRiskStatus.warning,
        isApproaching: true,
        ttcSeconds: 2.9,
      );
      expect(link.riskLevel, SafetyRiskStatus.warning);
      expect(link.isApproaching, isTrue);

      final car = makeCar(id: 'VEH-101', pos: const Offset(113.5, 50))
          .copyWith(connectedPeerIds: const ['VEH-102', 'VEH-201']);
      expect(car.connectedPeerIds, containsAll(['VEH-102', 'VEH-201']));
    });
  });
}
