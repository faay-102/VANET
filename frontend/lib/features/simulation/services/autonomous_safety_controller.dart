import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:vanet_mobile/features/simulation/models/simulation_models.dart';

/// Kinematic pair-wise approaching & Closest Point of Approach (CPA) analysis
/// using actual X/Y coordinates, speeds, and heading vectors.
class PairApproachAnalysis {
  final double distanceMeters;
  final double closingSpeedMs;
  final bool isApproaching;
  final double? ttcSeconds;
  final double cpaDistanceMeters;
  final SafetyRiskStatus riskLevel;

  const PairApproachAnalysis({
    required this.distanceMeters,
    required this.closingSpeedMs,
    required this.isApproaching,
    required this.ttcSeconds,
    required this.cpaDistanceMeters,
    required this.riskLevel,
  });
}

/// Output of the physics-based Autonomous Collision Avoidance Safety Controller.
class SafetyEvaluationResult {
  final SafetyDecision decision;
  final SafetyRiskStatus riskStatus;
  final String riskType; // NONE, REAR_END, INTERSECTION, UNSAFE_FOLLOWING, SUSPICIOUS_VEHICLE, ROAD_GEOMETRY
  final double targetSpeedKmh;
  final double maxRateKmhPerSec; // Bounded safe accel or braking limit
  final double? ttcSeconds;
  final double stoppingDistanceMeters;
  final double? nearestHazardDistanceMeters;
  final String speedStatusLabel;
  final String reason;

  const SafetyEvaluationResult({
    required this.decision,
    required this.riskStatus,
    required this.riskType,
    required this.targetSpeedKmh,
    required this.maxRateKmhPerSec,
    this.ttcSeconds,
    required this.stoppingDistanceMeters,
    this.nearestHazardDistanceMeters,
    required this.speedStatusLabel,
    required this.reason,
  });
}

/// Physics-constrained Autonomous Safety Controller (Section 9).
///
/// Evaluates relative distance, relative speed, heading alignment, TTC,
/// kinematic stopping distance, road geometry (turns & signals), and
/// suspicious/rogue vehicle proximity.
///
/// Strict Safety Rule: NEVER blindly accelerates to avoid a collision. Every
/// acceleration decision must pass all forward clearance, stopping distance,
/// signal, road geometry, and speed-limit constraints.
class AutonomousSafetyController {
  // Kinematic safety constants
  static const double reactionTimeSec = 0.60;
  static const double comfortDecelMs2 = 3.5; // ~12.6 km/h/s
  static const double emergencyBrakeMs2 = 6.8; // ~24.5 km/h/s
  static const double maxSafeAccelMs2 = 2.6; // ~9.4 km/h/s
  static const double vehicleLengthMeters = 7.0;
  static const double minHeadwaySec = 2.0; // 2-second safe following rule
  static const double urbanSpeedLimitKmh = 80.0;
  static const double emergencySpeedLimitKmh = 92.0;

  /// Kinematic stopping distance in meters: d = v*t_r + v^2 / (2*a).
  static double computeStoppingDistanceMeters(
    double speedKmh, {
    double decelMs2 = comfortDecelMs2,
  }) {
    final vMs = math.max(0.0, speedKmh / 3.6);
    if (vMs <= 0.05) return 0.0;
    return (vMs * reactionTimeSec) + ((vMs * vMs) / (2.0 * decelMs2));
  }

  /// Analyzes two vehicles' X/Y coordinates, speeds, and headings to compute exact
  /// Euclidean distance, closing velocity, Time-to-Collision (CPA), and dynamic risk level
  /// (SAFE / LOW RISK / MEDIUM RISK / HIGH RISK) with zero hardcoded vehicle IDs.
  static PairApproachAnalysis analyzePairApproach(SimVehicle a, SimVehicle b) {
    final double rx = b.position.dx - a.position.dx;
    final double ry = b.position.dy - a.position.dy;
    final double dist = math.sqrt(rx * rx + ry * ry);

    final double aSpd = math.max(0.0, a.currentSpeedKmh / 3.6);
    final double bSpd = math.max(0.0, b.currentSpeedKmh / 3.6);
    final double avx = aSpd * math.cos(a.headingRad);
    final double avy = aSpd * math.sin(a.headingRad);
    final double bvx = bSpd * math.cos(b.headingRad);
    final double bvy = bSpd * math.sin(b.headingRad);

    final double rvx = bvx - avx;
    final double rvy = bvy - avy;
    final double rvSq = rvx * rvx + rvy * rvy;
    final double closingMs = dist > 0.05 ? -(rx * rvx + ry * rvy) / dist : 0.0;
    final bool isApproaching = closingMs > 0.40;

    if (!isApproaching || rvSq < 0.05) {
      return PairApproachAnalysis(
        distanceMeters: dist,
        closingSpeedMs: closingMs,
        isApproaching: false,
        ttcSeconds: null,
        cpaDistanceMeters: dist,
        riskLevel: SafetyRiskStatus.safe,
      );
    }

    final double tCpa = math.max(0.0, -(rx * rvx + ry * rvy) / rvSq);
    final double cpaDx = rx + rvx * tCpa;
    final double cpaDy = ry + rvy * tCpa;
    final double cpaDist = math.sqrt(cpaDx * cpaDx + cpaDy * cpaDy);

    // Only flag genuine converging paths (avoid false alarms for parallel lanes or distant vehicles)
    SafetyRiskStatus risk = SafetyRiskStatus.safe;
    if (cpaDist < 10.5 && tCpa <= 7.5 && dist <= 95.0) {
      if ((tCpa < 2.2 && dist < 34.0) || (dist < 20.0 && cpaDist < 7.5)) {
        risk = SafetyRiskStatus.critical; // HIGH RISK -> emergency braking
      } else if (tCpa < 4.2 && dist < 56.0) {
        risk = SafetyRiskStatus.warning; // MEDIUM RISK -> warning + reduce speed
      } else {
        risk = SafetyRiskStatus.caution; // LOW RISK -> approaching detected
      }
    }

    return PairApproachAnalysis(
      distanceMeters: dist,
      closingSpeedMs: closingMs,
      isApproaching: true,
      ttcSeconds: tCpa,
      cpaDistanceMeters: cpaDist,
      riskLevel: risk,
    );
  }

  /// Evaluates all safety constraints for a single autonomous vehicle.
  static SafetyEvaluationResult evaluate({
    required SimVehicle ego,
    required List<SimVehicle> allVehicles,
    required SimMapPreset map,
    required bool nsSignalGreen,
    bool ignoreTrafficSignals = false,
  }) {
    final double egoSpeedMs = math.max(0.0, ego.currentSpeedKmh / 3.6);
    final double comfortStopDist =
        computeStoppingDistanceMeters(ego.currentSpeedKmh, decelMs2: comfortDecelMs2);
    final double emergencyStopDist =
        computeStoppingDistanceMeters(ego.currentSpeedKmh, decelMs2: emergencyBrakeMs2);
    final double speedLimitKmh =
        ego.isEmergency ? emergencySpeedLimitKmh : urbanSpeedLimitKmh;

    final double fwdX = math.cos(ego.headingRad);
    final double fwdY = math.sin(ego.headingRad);
    final bool movingNorthSouth = fwdY.abs() > fwdX.abs();

    // -------------------------------------------------------------------------
    // 1. Road Geometry Evaluation: Upcoming corner / waypoint & signal check
    // -------------------------------------------------------------------------
    final waypoints = ego.routeWaypoints;
    final wpIdx = ego.waypointIndex % waypoints.length;
    final nextWp = waypoints[wpIdx];
    final distToCorner = (nextWp - ego.position).distance;
    final bool approachingCorner = distToCorner < math.max(26.0, comfortStopDist + 8.0);

    // Check upcoming intersection traffic signal (unless emergency vehicle or unguarded V2V demo)
    bool redSignalAhead = false;
    double distToRedIntersection = 999.0;
    String redIntersectionName = '';
    if (!ego.isEmergency && !ignoreTrafficSignals) {
      final bool egoHasGreen = movingNorthSouth ? nsSignalGreen : !nsSignalGreen;
      if (!egoHasGreen) {
        for (final j in map.intersections) {
          final dx = j.center.dx - ego.position.dx;
          final dy = j.center.dy - ego.position.dy;
          final fDist = dx * fwdX + dy * fwdY;
          final lDist = (dx * -fwdY + dy * fwdX).abs();
          if (fDist > 6.0 && fDist < math.max(30.0, comfortStopDist + 10.0) && lDist < 16.0) {
            if (fDist < distToRedIntersection) {
              redSignalAhead = true;
              distToRedIntersection = fDist;
              redIntersectionName = j.name;
            }
          }
        }
      }
    }

    // -------------------------------------------------------------------------
    // 2. Scan All Surrounding Vehicles for the 4 Collision Risk Categories
    // -------------------------------------------------------------------------
    SimVehicle? leadVehicle;
    double leadForwardDist = 999.0;
    double leadClosingMs = 0.0;
    double? leadTtc;

    SimVehicle? crossingVehicle;
    double crossingDist = 999.0;
    double? crossingTtc;
    String crossingJunction = '';

    SimVehicle? suspiciousThreat;
    double suspiciousDist = 999.0;
    bool suspiciousAhead = false;

    SimVehicle? fastRearVehicle;
    double rearGapMeters = 999.0;
    double rearClosingMs = 0.0;

    SimVehicle? verifiedEmergencyApproaching;
    double emergencyDist = 999.0;

    for (final other in allVehicles) {
      if (other.id == ego.id) continue;
      // Ignore vehicles parked off-road inside Police Thana / Rescue 1122 station bays!
      if ((other.isEmergency &&
              (other.interceptionStatus == 'STANDBY' ||
                  other.interceptionStatus == 'AT_STATION')) ||
          (other.escortedByVehicleId != null && other.isStopped)) {
        continue;
      }

      final dx = other.position.dx - ego.position.dx;
      final dy = other.position.dy - ego.position.dy;
      final euclidDist = math.sqrt(dx * dx + dy * dy);
      if (euclidDist > 95.0) continue;

      final forwardDist = dx * fwdX + dy * fwdY;
      final lateralDist = (dx * -fwdY + dy * fwdX).abs();

      final otherFwdX = math.cos(other.headingRad);
      final otherFwdY = math.sin(other.headingRad);
      final headingDot = (fwdX * otherFwdX) + (fwdY * otherFwdY);
      final otherSpeedMs = math.max(0.0, other.currentSpeedKmh / 3.6);

      // (A0) Verified Emergency Vehicle Approach (Section 13: ONLY if cryptographic credential verified & actively moving/dispatched!)
      if (!ego.isEmergency &&
          other.isEmergency &&
          other.emergencyCredentialVerified &&
          (other.currentSpeedKmh > 2.0 || other.activeDispatchRoute.isNotEmpty) &&
          euclidDist < 48.0 &&
          euclidDist < emergencyDist) {
        verifiedEmergencyApproaching = other;
        emergencyDist = euclidDist;
      }

      // (A) Suspicious / Rogue / Malicious vehicle detection (skip parked/in-custody vehicles!)
      final bool otherIsRisky = (other.isAttacking ||
              other.role == 'rogue' ||
              other.isSuspicious ||
              other.trustScore < 65.0) &&
          !other.isStopped;
      if (otherIsRisky && euclidDist < 48.0 && euclidDist < suspiciousDist) {
        suspiciousThreat = other;
        suspiciousDist = euclidDist;
        suspiciousAhead = forwardDist > -6.0;
      }

      // (B) Same-lane Forward Vehicle OR Perpendicular Obstacle directly ahead (strictly acyclic via ID!)
      final bool directlyInPath =
          forwardDist > 1.0 &&
          forwardDist < 12.5 &&
          lateralDist < 3.2 &&
          (headingDot > 0.45 ||
              (headingDot.abs() <= 0.45 && ego.id.compareTo(other.id) > 0));
      if ((forwardDist > 0.0 &&
              forwardDist < 42.0 &&
              lateralDist < 4.8 &&
              headingDot > 0.55) ||
          directlyInPath) {
        final double netGap = math.max(0.1, forwardDist - vehicleLengthMeters);
        final double otherAlongEgo = otherSpeedMs * math.max(0.0, headingDot);
        final double closing = egoSpeedMs - otherAlongEgo;
        if (forwardDist < leadForwardDist) {
          leadVehicle = other;
          leadForwardDist = forwardDist;
          leadClosingMs = closing;
          leadTtc = closing > 0.25 ? (netGap / closing) : null;
        }
      }

      // (C) Moving Cross-traffic Vehicle -> Intersection / Multi-Direction Approaching Risk (CPA + TTC)
      // Never brake for a perpendicular car safely stopped at its RED signal or already stopped!
      if (headingDot.abs() < 0.45 &&
          other.currentSpeedKmh >= 6.0 &&
          euclidDist < 75.0) {
        final pair = analyzePairApproach(ego, other);
        if (pair.isApproaching &&
            pair.riskLevel != SafetyRiskStatus.safe &&
            pair.ttcSeconds != null) {
          if (euclidDist < crossingDist) {
            crossingVehicle = other;
            crossingDist = euclidDist;
            crossingTtc = pair.ttcSeconds;
            crossingJunction = map.intersections.isNotEmpty
                ? map.intersections.first.name
                : 'Intersection';
          }
        } else if (euclidDist < 48.0) {
          for (final j in map.intersections) {
            final egoToJ =
                (j.center.dx - ego.position.dx) * fwdX + (j.center.dy - ego.position.dy) * fwdY;
            final egoLatJ = ((j.center.dx - ego.position.dx) * -fwdY +
                    (j.center.dy - ego.position.dy) * fwdX)
                .abs();
            final othToJ = (j.center.dx - other.position.dx) * otherFwdX +
                (j.center.dy - other.position.dy) * otherFwdY;
            final othLatJ = ((j.center.dx - other.position.dx) * -otherFwdY +
                    (j.center.dy - other.position.dy) * otherFwdX)
                .abs();

            if (egoToJ > 2.0 &&
                egoToJ < 42.0 &&
                egoLatJ < 15.0 &&
                othToJ > -4.0 &&
                othToJ < 42.0 &&
                othLatJ < 15.0) {
              final tEgo = egoSpeedMs > 0.5 ? (egoToJ / egoSpeedMs) : 9.9;
              final tOth = otherSpeedMs > 0.5 ? (math.max(0.0, othToJ) / otherSpeedMs) : 9.9;
              if ((tEgo - tOth).abs() < 2.6 && math.min(tEgo, tOth) < 4.5) {
                final conflictTime = math.min(tEgo, tOth);
                if (euclidDist < crossingDist) {
                  crossingVehicle = other;
                  crossingDist = euclidDist;
                  crossingTtc = conflictTime;
                  crossingJunction = j.name;
                }
              }
            }
          }
        }
      }

      // (D) Rear-Approaching Vehicle -> Candidate for Safe Acceleration ONLY if forward is clear
      if (forwardDist < -3.0 &&
          forwardDist > -42.0 &&
          lateralDist < 11.0 &&
          headingDot > 0.55) {
        final double gap = (-forwardDist) - vehicleLengthMeters;
        final double closingBehind = otherSpeedMs - egoSpeedMs;
        if (closingBehind > 1.5 && gap < rearGapMeters) {
          fastRearVehicle = other;
          rearGapMeters = math.max(1.0, gap);
          rearClosingMs = closingBehind;
        }
      }
    }

    // -------------------------------------------------------------------------
    // 3. Prioritize Safety Decisions (STOP > BRAKE > DECELERATE > SAFE_ACCEL > MAINTAIN)
    // -------------------------------------------------------------------------

    // PRIORITY 1: Imminent Rear-End or Crashed Obstacle -> STOP
    if (leadVehicle != null) {
      final double netGap = math.max(0.0, leadForwardDist - vehicleLengthMeters);
      if (leadVehicle.isCrashed && leadForwardDist < math.max(24.0, emergencyStopDist + 10.0)) {
        return SafetyEvaluationResult(
          decision: SafetyDecision.stop,
          riskStatus: SafetyRiskStatus.critical,
          riskType: 'REAR_END',
          targetSpeedKmh: 0.0,
          maxRateKmhPerSec: emergencyBrakeMs2 * 3.6,
          ttcSeconds: leadTtc,
          stoppingDistanceMeters: emergencyStopDist,
          nearestHazardDistanceMeters: leadForwardDist,
          speedStatusLabel: 'STOPPING (CRASH AHEAD)',
          reason:
              'Emergency STOP: crashed vehicle ${leadVehicle.id} (${leadVehicle.licensePlate}) blocking lane at ${leadForwardDist.toStringAsFixed(1)}m (stop dist ${emergencyStopDist.toStringAsFixed(1)}m).',
        );
      }

      if (netGap < 5.5 || (leadTtc != null && leadTtc < 1.4)) {
        return SafetyEvaluationResult(
          decision: SafetyDecision.stop,
          riskStatus: SafetyRiskStatus.critical,
          riskType: 'REAR_END',
          targetSpeedKmh: 0.0,
          maxRateKmhPerSec: emergencyBrakeMs2 * 5.8,
          ttcSeconds: leadTtc,
          stoppingDistanceMeters: emergencyStopDist,
          nearestHazardDistanceMeters: leadForwardDist,
          speedStatusLabel: 'STOP (SAFE GAP)',
          reason:
              'Safe-gap STOP: ${leadVehicle.id} ahead at ${leadForwardDist.toStringAsFixed(1)}m. Holding clean visible clearance.',
        );
      }

      // PRIORITY 2: High Rear-End Collision Risk -> Match speed & brake smoothly early
      if (netGap < emergencyStopDist + 8.0 || (leadTtc != null && leadTtc < 2.6)) {
        final safeTarget =
            math.max(6.0, math.min(leadVehicle.currentSpeedKmh - 2.0, 28.0));
        return SafetyEvaluationResult(
          decision: SafetyDecision.brake,
          riskStatus: SafetyRiskStatus.warning,
          riskType: 'REAR_END',
          targetSpeedKmh: safeTarget,
          maxRateKmhPerSec: emergencyBrakeMs2 * 3.6,
          ttcSeconds: leadTtc,
          stoppingDistanceMeters: comfortStopDist,
          nearestHazardDistanceMeters: leadForwardDist,
          speedStatusLabel: 'BRAKING ↓ (${leadVehicle.licensePlate})',
          reason:
              'Rear-end risk: ${leadVehicle.id} ahead at ${leadForwardDist.toStringAsFixed(1)}m (closing ${(leadClosingMs * 3.6).toStringAsFixed(0)} km/h, TTC ${leadTtc?.toStringAsFixed(1) ?? "2.5"}s). Braking to ${safeTarget.round()} km/h.',
        );
      }
    }

    // PRIORITY 3: Multi-Direction Approaching / Intersection Collision Risk (LOW / MEDIUM / HIGH RISK)
    if (crossingVehicle != null && crossingTtc != null) {
      // Deterministic V2V right-of-way: North-South arterial (or closer car) clears while
      // the yielding vehicle applies full emergency braking so BOTH avoid collision with ZERO deadlock!
      final Offset hub = map.intersections.isNotEmpty
          ? map.intersections.first.center
          : const Offset(120, 85);
      final double egoDistHub = (ego.position - hub).distance;
      final double othDistHub = (crossingVehicle.position - hub).distance;
      // Strict asymmetric tie-breaker (distance + ID) so two cars NEVER both stop and deadlock!
      final bool egoShouldYield = (egoDistHub > othDistHub + 2.5) ||
          ((egoDistHub - othDistHub).abs() <= 2.5 &&
              ego.id.compareTo(crossingVehicle.id) > 0);

      if ((crossingTtc < 3.4 && crossingDist < 52.0) || crossingDist < 34.0) {
        if (egoShouldYield) {
          return SafetyEvaluationResult(
            decision: SafetyDecision.stop,
            riskStatus: SafetyRiskStatus.critical,
            riskType: 'INTERSECTION',
            targetSpeedKmh: 0.0,
            maxRateKmhPerSec: emergencyBrakeMs2 * 6.5,
            ttcSeconds: crossingTtc,
            stoppingDistanceMeters: emergencyStopDist,
            nearestHazardDistanceMeters: crossingDist,
            speedStatusLabel: 'EMERGENCY BRAKE (HIGH RISK)',
            reason:
                'HIGH RISK at $crossingJunction: ${crossingVehicle.id} approaching cross-direction at ${crossingDist.toStringAsFixed(1)}m (TTC ${crossingTtc.toStringAsFixed(1)}s). Stopping well ahead of chowk to maintain wide safety margin.',
          );
        }
        final clearSpeed = math.min(ego.targetCruiseSpeedKmh * 0.65, 34.0);
        return SafetyEvaluationResult(
          decision: SafetyDecision.decelerate,
          riskStatus: SafetyRiskStatus.warning,
          riskType: 'INTERSECTION',
          targetSpeedKmh: clearSpeed,
          maxRateKmhPerSec: comfortDecelMs2 * 3.6,
          ttcSeconds: crossingTtc,
          stoppingDistanceMeters: comfortStopDist,
          nearestHazardDistanceMeters: crossingDist,
          speedStatusLabel: 'CAUTION CLEAR (${crossingVehicle.id})',
          reason:
              'MEDIUM RISK at $crossingJunction: ${crossingVehicle.id} yielding via V2V (TTC ${crossingTtc.toStringAsFixed(1)}s). Reducing speed to ${clearSpeed.round()} km/h to clear intersection safely.',
        );
      }
      if (crossingTtc < 4.2 && crossingDist < 56.0) {
        final yieldSpeed = egoShouldYield
            ? math.min(ego.targetCruiseSpeedKmh * 0.35, 18.0)
            : math.min(ego.targetCruiseSpeedKmh * 0.72, 38.0);
        return SafetyEvaluationResult(
          decision: egoShouldYield ? SafetyDecision.brake : SafetyDecision.decelerate,
          riskStatus: SafetyRiskStatus.warning,
          riskType: 'INTERSECTION',
          targetSpeedKmh: yieldSpeed,
          maxRateKmhPerSec: (egoShouldYield ? emergencyBrakeMs2 : comfortDecelMs2) * 3.6,
          ttcSeconds: crossingTtc,
          stoppingDistanceMeters: comfortStopDist,
          nearestHazardDistanceMeters: crossingDist,
          speedStatusLabel: 'MEDIUM RISK ↓ (${crossingVehicle.id})',
          reason:
              'MEDIUM RISK at $crossingJunction: ${crossingVehicle.id} approaching at ${crossingDist.toStringAsFixed(1)}m (TTC ${crossingTtc.toStringAsFixed(1)}s). Automatically reducing speed to ${yieldSpeed.round()} km/h.',
        );
      }
      return SafetyEvaluationResult(
        decision: SafetyDecision.decelerate,
        riskStatus: SafetyRiskStatus.caution,
        riskType: 'INTERSECTION',
        targetSpeedKmh: math.min(ego.targetCruiseSpeedKmh * 0.88, 46.0),
        maxRateKmhPerSec: comfortDecelMs2 * 2.5,
        ttcSeconds: crossingTtc,
        stoppingDistanceMeters: comfortStopDist,
        nearestHazardDistanceMeters: crossingDist,
        speedStatusLabel: 'LOW RISK (${crossingVehicle.id})',
        reason:
            'LOW RISK at $crossingJunction: ${crossingVehicle.id} detected approaching at ${crossingDist.toStringAsFixed(1)}m (TTC ${crossingTtc.toStringAsFixed(1)}s). Monitoring via V2V.',
      );
    }

    // PRIORITY 4: Red Traffic Signal Ahead -> BRAKE / STOP cleanly behind stop bar
    if (redSignalAhead) {
      if (distToRedIntersection < 22.0) {
        return SafetyEvaluationResult(
          decision: SafetyDecision.stop,
          riskStatus: SafetyRiskStatus.caution,
          riskType: 'INTERSECTION',
          targetSpeedKmh: 0.0,
          maxRateKmhPerSec: emergencyBrakeMs2 * 3.6,
          ttcSeconds: null,
          stoppingDistanceMeters: comfortStopDist,
          nearestHazardDistanceMeters: distToRedIntersection,
          speedStatusLabel: 'STOP (RED SIGNAL)',
          reason:
              'Red signal at $redIntersectionName (${distToRedIntersection.toStringAsFixed(1)}m ahead; stop dist ${comfortStopDist.toStringAsFixed(1)}m). Holding behind stop line.',
        );
      }
      return SafetyEvaluationResult(
        decision: SafetyDecision.decelerate,
        riskStatus: SafetyRiskStatus.caution,
        riskType: 'INTERSECTION',
        targetSpeedKmh: 16.0,
        maxRateKmhPerSec: comfortDecelMs2 * 3.6,
        ttcSeconds: null,
        stoppingDistanceMeters: comfortStopDist,
        nearestHazardDistanceMeters: distToRedIntersection,
        speedStatusLabel: 'SLOWING ↓ (SIGNAL)',
        reason:
            'Approaching red signal at $redIntersectionName (${distToRedIntersection.toStringAsFixed(1)}m). Decelerating smoothly within stopping envelope.',
      );
    }

    // PRIORITY 4b: Verified Emergency Vehicle Approach -> Safe Yield (Section 13)
    // Strictly requires other.emergencyCredentialVerified == true (never yields to unverified siren claims!)
    if (verifiedEmergencyApproaching != null) {
      final double yieldTarget = emergencyDist < 22.0 ? 12.0 : 24.0;
      return SafetyEvaluationResult(
        decision: emergencyDist < 22.0
            ? SafetyDecision.brake
            : SafetyDecision.decelerate,
        riskStatus: SafetyRiskStatus.caution,
        riskType: 'VERIFIED_EMERGENCY',
        targetSpeedKmh: yieldTarget,
        maxRateKmhPerSec: comfortDecelMs2 * 3.6,
        ttcSeconds: null,
        stoppingDistanceMeters: comfortStopDist,
        nearestHazardDistanceMeters: emergencyDist,
        speedStatusLabel:
            'YIELD ↓ (${verifiedEmergencyApproaching.id} VERIFIED)',
        reason:
            'Cryptographically verified ${verifiedEmergencyApproaching.category} (${verifiedEmergencyApproaching.id}) approaching at ${emergencyDist.toStringAsFixed(1)}m. Safely yielding to ${yieldTarget.round()} km/h.',
      );
    }

    // PRIORITY 5: Suspicious / Malicious Vehicle Proximity -> Defensive BRAKE / DECELERATE
    if (suspiciousThreat != null && ego.role != 'police') {
      final bool veryClose = suspiciousDist < 24.0;
      final double defensiveTarget = veryClose
          ? math.min(ego.targetCruiseSpeedKmh * 0.45, 26.0)
          : math.min(ego.targetCruiseSpeedKmh * 0.72, 42.0);
      return SafetyEvaluationResult(
        decision: veryClose ? SafetyDecision.brake : SafetyDecision.decelerate,
        riskStatus:
            veryClose ? SafetyRiskStatus.warning : SafetyRiskStatus.caution,
        riskType: 'SUSPICIOUS_VEHICLE',
        targetSpeedKmh: defensiveTarget,
        maxRateKmhPerSec: (veryClose ? emergencyBrakeMs2 : comfortDecelMs2) * 3.6,
        ttcSeconds: null,
        stoppingDistanceMeters: comfortStopDist,
        nearestHazardDistanceMeters: suspiciousDist,
        speedStatusLabel: veryClose
            ? 'BRAKE ↓ (ROGUE NEAR)'
            : 'DEFENSIVE ↓ (SUSPICIOUS)',
        reason:
            'Defensive caution: low-trust vehicle ${suspiciousThreat.id} (${suspiciousThreat.licensePlate}, trust ${suspiciousThreat.trustScore.round()}%) at ${suspiciousDist.toStringAsFixed(1)}m. Widening safety margin to ${defensiveTarget.round()} km/h.',
      );
    }

    // PRIORITY 6: Unsafe Following Distance (2-Second Headway Rule) -> DECELERATE
    if (leadVehicle != null) {
      final double requiredHeadwayMeters =
          math.max(14.0, (egoSpeedMs * minHeadwaySec) + vehicleLengthMeters);
      if (leadForwardDist < requiredHeadwayMeters) {
        final matchTarget = math.max(
          16.0,
          math.min(leadVehicle.currentSpeedKmh - 4.0, ego.targetCruiseSpeedKmh),
        );
        return SafetyEvaluationResult(
          decision: SafetyDecision.decelerate,
          riskStatus: SafetyRiskStatus.caution,
          riskType: 'UNSAFE_FOLLOWING',
          targetSpeedKmh: matchTarget,
          maxRateKmhPerSec: comfortDecelMs2 * 3.6,
          ttcSeconds: leadTtc,
          stoppingDistanceMeters: comfortStopDist,
          nearestHazardDistanceMeters: leadForwardDist,
          speedStatusLabel: 'DECEL ↓ (2s HEADWAY)',
          reason:
              'Unsafe following gap (${leadForwardDist.toStringAsFixed(1)}m < ${requiredHeadwayMeters.toStringAsFixed(1)}m 2s headway behind ${leadVehicle.id}). Decelerating to ${matchTarget.round()} km/h.',
        );
      }
    }

    // PRIORITY 7: Road Geometry (Approaching Sharp Corner) -> DECELERATE
    if (approachingCorner && ego.currentSpeedKmh > 46.0) {
      return SafetyEvaluationResult(
        decision: SafetyDecision.decelerate,
        riskStatus: SafetyRiskStatus.safe,
        riskType: 'ROAD_GEOMETRY',
        targetSpeedKmh: 42.0,
        maxRateKmhPerSec: comfortDecelMs2 * 3.6,
        ttcSeconds: null,
        stoppingDistanceMeters: comfortStopDist,
        nearestHazardDistanceMeters: distToCorner,
        speedStatusLabel: 'DECEL ↓ (CORNER)',
        reason:
            'Road geometry constraint: turn waypoint ${distToCorner.toStringAsFixed(1)}m ahead. Capping corner speed to 42 km/h.',
      );
    }

    // -------------------------------------------------------------------------
    // PRIORITY 8: SAFE ACCELERATION (Strictly Constrained — NEVER Blind!)
    // Only permitted if ALL forward safety constraints pass.
    // -------------------------------------------------------------------------
    final double baseDesired =
        (ego.role == 'police' && ego.policeTargetId != null)
            ? math.min(86.0, speedLimitKmh)
            : math.min(ego.targetCruiseSpeedKmh, speedLimitKmh);

    double candidateTarget = baseDesired;
    String? accelReason;

    // Case A: Fast rear vehicle closing from behind -> FASTLY move away if forward path is clear!
    bool isFastEvade = false;
    if (fastRearVehicle != null) {
      final double proposedBoost = math.min(
        speedLimitKmh,
        math.max(ego.currentSpeedKmh, baseDesired) + 22.0,
      );
      final double stopDistAtProposed =
          computeStoppingDistanceMeters(proposedBoost, decelMs2: emergencyBrakeMs2);
      final bool forwardClear =
          leadForwardDist > math.max(26.0, stopDistAtProposed + 8.0);
      final bool geometrySafe = !redSignalAhead;
      final bool noSuspiciousAhead = !suspiciousAhead;

      if (forwardClear &&
          geometrySafe &&
          noSuspiciousAhead &&
          proposedBoost > ego.currentSpeedKmh + 3.0) {
        candidateTarget = proposedBoost;
        isFastEvade = true;
        accelReason =
            'Fast evasive acceleration: ${fastRearVehicle.id} approaching quickly from behind (${rearGapMeters.toStringAsFixed(1)}m, closing ${(rearClosingMs * 3.6).round()} km/h). Moving rapidly ahead to prevent accident!';
      }
    }

    // Case B: Smooth recovery back up to cruise speed when corridor & geometry are clear
    if (accelReason == null && candidateTarget > ego.currentSpeedKmh + 4.0) {
      final double stopDistAtCruise =
          computeStoppingDistanceMeters(candidateTarget, decelMs2: comfortDecelMs2);
      final bool forwardClear = leadForwardDist > math.max(30.0, stopDistAtCruise + 10.0);
      final bool geometrySafe = !approachingCorner && !redSignalAhead;

      if (forwardClear && geometrySafe) {
        accelReason =
            'Safe acceleration to cruise ${candidateTarget.round()} km/h: forward path verified clear (stop dist ${stopDistAtCruise.toStringAsFixed(1)}m, within ${speedLimitKmh.round()} km/h limit).';
      } else {
        // Safety constraint blocks acceleration -> maintain current speed
        candidateTarget = ego.currentSpeedKmh;
      }
    }

    if (accelReason != null) {
      return SafetyEvaluationResult(
        decision: SafetyDecision.safeAccelerate,
        riskStatus: isFastEvade
            ? SafetyRiskStatus.warning
            : (fastRearVehicle != null
                ? SafetyRiskStatus.caution
                : SafetyRiskStatus.safe),
        riskType: fastRearVehicle != null ? 'REAR_END' : 'NONE',
        targetSpeedKmh: candidateTarget,
        maxRateKmhPerSec: isFastEvade ? 38.0 : maxSafeAccelMs2 * 3.6,
        ttcSeconds: fastRearVehicle != null && rearClosingMs > 0.2
            ? (rearGapMeters / rearClosingMs)
            : null,
        stoppingDistanceMeters: comfortStopDist,
        nearestHazardDistanceMeters:
            fastRearVehicle != null ? rearGapMeters : null,
        speedStatusLabel: isFastEvade
            ? 'FAST EVADE ↑ (AVOIDING)'
            : (fastRearVehicle != null
                ? 'SAFE ACCEL ↑ (REAR GAP)'
                : 'SAFE ACCEL ↑'),
        reason: accelReason,
      );
    }

    // PRIORITY 9: MAINTAIN SPEED
    return SafetyEvaluationResult(
      decision: SafetyDecision.maintain,
      riskStatus: SafetyRiskStatus.safe,
      riskType: 'NONE',
      targetSpeedKmh: math.min(baseDesired, speedLimitKmh),
      maxRateKmhPerSec: maxSafeAccelMs2 * 3.6,
      ttcSeconds: null,
      stoppingDistanceMeters: comfortStopDist,
      nearestHazardDistanceMeters:
          leadVehicle != null ? leadForwardDist : null,
      speedStatusLabel: ego.role == 'police'
          ? (ego.policeTargetId != null ? 'INTERCEPTING' : 'PATROLLING')
          : 'MAINTAINING',
      reason:
          'All safety checks nominal (stop dist ${comfortStopDist.toStringAsFixed(1)}m, corridor clear). Maintaining ${ego.currentSpeedKmh.round()} km/h.',
    );
  }
}
