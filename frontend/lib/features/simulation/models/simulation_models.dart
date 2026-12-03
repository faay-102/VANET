import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Geodesic & heading math utilities for accurate 50-meter V2V calculations.
class SimGeoMath {
  static const double earthRadiusMeters = 6371000.0;

  /// Computes great-circle geodesic distance in meters using the Haversine formula.
  static double haversineMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final dLat = _degToRad(lat2 - lat1);
    final dLng = _degToRad(lng2 - lng1);
    final rLat1 = _degToRad(lat1);
    final rLat2 = _degToRad(lat2);

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rLat1) *
            math.cos(rLat2) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  /// Converts canvas heading (radians, 0 = East, pi/2 = South) into compass bearing (0..359 deg, 0 = North).
  static double headingRadToCompassDeg(double rad) {
    final deg = (rad * 180.0 / math.pi + 90.0) % 360.0;
    return deg < 0 ? deg + 360.0 : deg;
  }

  static String compassLabel(double bearingDeg) {
    const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    final idx = ((bearingDeg + 22.5) / 45.0).floor() % 8;
    return dirs[idx];
  }

  /// Shortest-arc angular interpolation (radians) for smooth corner turning.
  static double lerpAngle(double from, double to, double t) {
    double diff = (to - from) % (2 * math.pi);
    if (diff > math.pi) diff -= 2 * math.pi;
    if (diff < -math.pi) diff += 2 * math.pi;
    return from + diff * t.clamp(0.0, 1.0).toDouble();
  }

  static double _degToRad(double deg) => deg * math.pi / 180.0;
}

/// Simulation-space 2D Oriented Bounding Box (OBB) collision geometry using
/// the Separating Axis Theorem (SAT) so collisions depend strictly on real
/// metric vehicle footprints (4.6m × 2.0m), never visual icon rendering scale.
class SimCollisionMath {
  static const double vehicleHalfLengthMeters = 2.3; // 4.6 m length
  static const double vehicleHalfWidthMeters = 1.0; // 2.0 m width

  static List<Offset> _obbCorners(Offset center, double headingRad) {
    final cosH = math.cos(headingRad);
    final sinH = math.sin(headingRad);
    final fx = cosH * vehicleHalfLengthMeters;
    final fy = sinH * vehicleHalfLengthMeters;
    final rx = -sinH * vehicleHalfWidthMeters;
    final ry = cosH * vehicleHalfWidthMeters;
    return [
      Offset(center.dx + fx + rx, center.dy + fy + ry),
      Offset(center.dx + fx - rx, center.dy + fy - ry),
      Offset(center.dx - fx - rx, center.dy - fy - ry),
      Offset(center.dx - fx + rx, center.dy - fy + ry),
    ];
  }

  /// Returns true ONLY when the two vehicles' metric footprints genuinely overlap.
  static bool obbIntersects(
    Offset posA,
    double headingA,
    Offset posB,
    double headingB,
  ) {
    // Fast broad-phase check: max diagonal sum of two 4.6m × 2.0m vehicles is ~5.02m
    final dx = posA.dx - posB.dx;
    final dy = posA.dy - posB.dy;
    if ((dx * dx + dy * dy) > 26.0) return false;

    final cornersA = _obbCorners(posA, headingA);
    final cornersB = _obbCorners(posB, headingB);

    final axes = <Offset>[
      Offset(math.cos(headingA), math.sin(headingA)),
      Offset(-math.sin(headingA), math.cos(headingA)),
      Offset(math.cos(headingB), math.sin(headingB)),
      Offset(-math.sin(headingB), math.cos(headingB)),
    ];

    for (final axis in axes) {
      double minA = double.infinity;
      double maxA = -double.infinity;
      for (final c in cornersA) {
        final p = c.dx * axis.dx + c.dy * axis.dy;
        if (p < minA) minA = p;
        if (p > maxA) maxA = p;
      }

      double minB = double.infinity;
      double maxB = -double.infinity;
      for (final c in cornersB) {
        final p = c.dx * axis.dx + c.dy * axis.dy;
        if (p < minB) minB = p;
        if (p > maxB) maxB = p;
      }

      if (maxA < minB || maxB < minA) {
        return false; // Separating axis found -> no simulation-space collision
      }
    }
    return true;
  }
}

/// Road segment in world meters on a city simulation map.
class SimRoadSegment {
  final String id;
  final String name;
  final Offset start; // meters
  final Offset end; // meters
  final double widthMeters;

  const SimRoadSegment({
    required this.id,
    required this.name,
    required this.start,
    required this.end,
    this.widthMeters = 24.0,
  });
}

/// Railway line & station infrastructure (e.g., Sahiwal ML-1 Main Line & Sahiwal Railway Station).
class SimRailwayTrack {
  final String name;
  final Offset start;
  final Offset end;
  final Offset stationPos;
  final String stationName;
  final String geoReference;
  final List<Offset> levelCrossings;

  const SimRailwayTrack({
    required this.name,
    required this.start,
    required this.end,
    required this.stationPos,
    required this.stationName,
    required this.geoReference,
    this.levelCrossings = const [],
  });
}

/// Named city landmark distinguishing real geographic references from simulated VANET nodes.
class SimLandmark {
  final String id;
  final String name;
  final String subtitle;
  final String kind; // 'police_hq', 'hospital', 'park', 'building', 'railway'
  final Rect boundsMeters;
  final bool isSimulated;
  final String geoSource; // e.g. 'OSM / Sahiwal Ref' vs 'Simulated VANET'

  const SimLandmark({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.kind,
    required this.boundsMeters,
    this.isSimulated = false,
    this.geoSource = 'OSM / Sahiwal Ref',
  });
}

/// Named intersection junction on the simulation map.
class SimIntersection {
  final String id;
  final String name;
  final Offset center; // meters
  final bool hasRoundabout;

  const SimIntersection({
    required this.id,
    required this.name,
    required this.center,
    this.hasRoundabout = false,
  });
}

/// Particular real-world city map definition with reproducible metric-to-GPS projection.
class SimMapPreset {
  final String id;
  final String name;
  final String citySubtitle;
  final String coordinateNote;
  final double worldWidthMeters;
  final double worldHeightMeters;
  final double originLat;
  final double originLng;
  final double v2vRangeMeters;
  final List<SimRoadSegment> roads;
  final List<SimIntersection> intersections;
  final List<SimLandmark> landmarks;
  final SimRailwayTrack? railway;
  final List<Offset> rsuPositions; // Explicitly simulated V2I infrastructure
  final Offset policeHqPosition;
  final List<List<Offset>> vehicleLoops;

  const SimMapPreset({
    required this.id,
    required this.name,
    required this.citySubtitle,
    this.coordinateNote = 'OSM Anchor · RSUs Simulated',
    required this.worldWidthMeters,
    required this.worldHeightMeters,
    required this.originLat,
    required this.originLng,
    this.v2vRangeMeters = 50.0,
    required this.roads,
    required this.intersections,
    required this.landmarks,
    this.railway,
    required this.rsuPositions,
    required this.policeHqPosition,
    required this.vehicleLoops,
  });

  /// Reproducible projection converting local metric position (meters) to WGS84 GPS (lat, lng).
  (double, double) metersToGps(Offset posMeters) {
    final latOffset = (worldHeightMeters - posMeters.dy) / 111320.0;
    final lngScale = 111320.0 * math.cos(originLat * math.pi / 180.0);
    final lngOffset = posMeters.dx / lngScale;
    return (originLat + latOffset, originLng + lngOffset);
  }

  /// Computes geodesic Haversine distance in meters between two vehicle positions on this map.
  double geodesicDistanceMeters(Offset aMeters, Offset bMeters) {
    final (lat1, lng1) = metersToGps(aMeters);
    final (lat2, lng2) = metersToGps(bMeters);
    return SimGeoMath.haversineMeters(lat1, lng1, lat2, lng2);
  }

  /// Returns the closest named road segment for reporting locations cleanly.
  String nearestRoadName(Offset pos) {
    String best = roads.first.name;
    double bestDist = double.infinity;
    for (final r in roads) {
      final d = _pointToSegmentDistance(pos, r.start, r.end);
      if (d < bestDist) {
        bestDist = d;
        best = r.name;
      }
    }
    return best;
  }

  /// Returns the nearest named zone / road quadrant for roaming, police & hazard warnings.
  String nearestAreaName(Offset pos) {
    if (intersections.length == 1) {
      final c = intersections.first.center;
      final dx = pos.dx - c.dx;
      final dy = pos.dy - c.dy;
      if (dx * dx + dy * dy <= 24.0 * 24.0) {
        return intersections.first.name;
      }
      if (dx.abs() >= dy.abs()) {
        return dx >= 0 ? 'East Road Zone' : 'West Road Zone';
      }
      return dy >= 0 ? 'South Road Zone' : 'North Road Zone';
    }
    String bestZone = intersections.first.name;
    double bestDist = double.infinity;
    for (final j in intersections) {
      final d = (pos - j.center).distance;
      if (d < bestDist) {
        bestDist = d;
        bestZone = j.name;
      }
    }
    return '$bestZone Area';
  }

  static double _pointToSegmentDistance(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final lenSq = ab.dx * ab.dx + ab.dy * ab.dy;
    if (lenSq == 0) return (p - a).distance;
    final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lenSq)
        .clamp(0.0, 1.0);
    final proj = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
    return (p - proj).distance;
  }

  /// Smart Traffic Management 4-road signalized intersection + outer alternative bypass ring (240m × 170m).
  /// Main intersection at (120, 85); Outer bypass ring at x=26, x=214, y=22, y=148.
  static const List<List<Offset>> _smartTrafficLoops = [
    // Loop 0: North -> South corridor (right-hand lane x=113.5 Southbound, x=126.5 Northbound)
    [
      Offset(113.5, 8),
      Offset(113.5, 22),
      Offset(113.5, 85),
      Offset(113.5, 148),
      Offset(113.5, 162),
      Offset(126.5, 162),
      Offset(126.5, 148),
      Offset(126.5, 85),
      Offset(126.5, 22),
      Offset(126.5, 8),
    ],
    // Loop 1: East -> West corridor (y=78.5 Westbound, y=91.5 Eastbound)
    [
      Offset(230, 78.5),
      Offset(214, 78.5),
      Offset(120, 78.5),
      Offset(26, 78.5),
      Offset(10, 78.5),
      Offset(10, 91.5),
      Offset(26, 91.5),
      Offset(120, 91.5),
      Offset(214, 91.5),
      Offset(230, 91.5),
    ],
    // Loop 2: Alternative Bypass Route A (North Bypass -> East Bypass -> South Bypass -> West Bypass)
    [
      Offset(113.5, 22),
      Offset(214, 22),
      Offset(214, 148),
      Offset(113.5, 148),
      Offset(26, 148),
      Offset(26, 22),
    ],
    // Loop 3: Alternative Bypass Route B (East Bypass -> South Bypass -> West Bypass -> North Bypass)
    [
      Offset(214, 78.5),
      Offset(214, 148),
      Offset(26, 148),
      Offset(26, 78.5),
      Offset(26, 22),
      Offset(214, 22),
    ],
    // Loop 4: South -> North corridor
    [
      Offset(126.5, 162),
      Offset(126.5, 148),
      Offset(126.5, 85),
      Offset(126.5, 22),
      Offset(126.5, 8),
      Offset(113.5, 8),
      Offset(113.5, 22),
      Offset(113.5, 85),
      Offset(113.5, 148),
      Offset(113.5, 162),
    ],
    // Loop 5: West -> East corridor
    [
      Offset(10, 91.5),
      Offset(26, 91.5),
      Offset(120, 91.5),
      Offset(214, 91.5),
      Offset(230, 91.5),
      Offset(230, 78.5),
      Offset(214, 78.5),
      Offset(120, 78.5),
      Offset(26, 78.5),
      Offset(10, 78.5),
    ],
  ];

  /// Spacious 4-road loops radiating around a clean central circle (110, 80).
  /// Road width = 28m; right-hand lanes at ±6.5m from axis; smooth 12m circle orbit.
  static const List<List<Offset>> _fourRoadCircleLoops = [
    // Loop 0: West <-> East corridor curving cleanly around the Central Circle
    [
      Offset(16, 86.5),
      Offset(92, 86.5),
      Offset(110, 92.0),
      Offset(128, 86.5),
      Offset(204, 86.5),
      Offset(204, 73.5),
      Offset(128, 73.5),
      Offset(110, 68.0),
      Offset(92, 73.5),
      Offset(16, 73.5),
    ],
    // Loop 1: North <-> South corridor curving cleanly around the Central Circle
    [
      Offset(103.5, 12),
      Offset(103.5, 62),
      Offset(98.0, 80),
      Offset(103.5, 98),
      Offset(103.5, 148),
      Offset(116.5, 148),
      Offset(116.5, 98),
      Offset(122.0, 80),
      Offset(116.5, 62),
      Offset(116.5, 12),
    ],
    // Loop 2: Smooth continuous Central Circle orbit (8-point smooth ring)
    [
      Offset(122.0, 80.0),
      Offset(118.5, 88.5),
      Offset(110.0, 92.0),
      Offset(101.5, 88.5),
      Offset(98.0, 80.0),
      Offset(101.5, 71.5),
      Offset(110.0, 68.0),
      Offset(118.5, 71.5),
    ],
    // Loop 3: Full 4-road clover patrol (East -> North -> West -> South)
    [
      Offset(200, 73.5),
      Offset(128, 73.5),
      Offset(116.5, 62),
      Offset(116.5, 14),
      Offset(103.5, 14),
      Offset(103.5, 62),
      Offset(92, 73.5),
      Offset(20, 73.5),
      Offset(20, 86.5),
      Offset(92, 86.5),
      Offset(103.5, 98),
      Offset(103.5, 146),
      Offset(116.5, 146),
      Offset(116.5, 98),
      Offset(128, 86.5),
      Offset(200, 86.5),
    ],
    // Loop 4: Police patrol loop (North -> Circle -> East -> North)
    [
      Offset(103.5, 16),
      Offset(103.5, 62),
      Offset(98.0, 80),
      Offset(110.0, 92.0),
      Offset(128, 86.5),
      Offset(200, 86.5),
      Offset(200, 73.5),
      Offset(128, 73.5),
      Offset(116.5, 62),
      Offset(116.5, 16),
    ],
    // Loop 5: South -> Circle -> West -> South loop (Ambulance & Rogue)
    [
      Offset(116.5, 144),
      Offset(116.5, 98),
      Offset(122.0, 80),
      Offset(110.0, 68.0),
      Offset(92, 73.5),
      Offset(20, 73.5),
      Offset(20, 86.5),
      Offset(92, 86.5),
      Offset(103.5, 98),
      Offset(103.5, 144),
    ],
  ];

  /// Clean, uncongested 4-road simulation maps around a central circle / junction.
  /// Supports all 7 vehicle categories, 50m Haversine V2V, OBB-SAT collision detection,
  /// Police interception, Verified Ambulance routing, and all 6 guided demo scenarios.
  static List<SimMapPreset> get presets => [
        // 1. PRIMARY DEFAULT: Smart Traffic Management & Accident Detection Intersection (240m × 170m)
        const SimMapPreset(
          id: 'smart_traffic_intersection',
          name: 'Smart Traffic & Accident Intersection',
          citySubtitle:
              'N→S Green / E→W Red · Bypass Alternative Routes · Police & Rescue 1122',
          coordinateNote:
              'Signalized 4-Road Intersection + Outer Alternative Bypass Ring (240m × 170m)',
          worldWidthMeters: 240.0,
          worldHeightMeters: 170.0,
          originLat: 30.6650,
          originLng: 73.1000,
          v2vRangeMeters: 50.0,
          roads: [
            SimRoadSegment(
              id: 'R_NS_MAIN',
              name: 'North – South Road',
              start: Offset(120, 4),
              end: Offset(120, 166),
              widthMeters: 26.0,
            ),
            SimRoadSegment(
              id: 'R_EW_MAIN',
              name: 'East – West Road',
              start: Offset(4, 85),
              end: Offset(236, 85),
              widthMeters: 26.0,
            ),
            SimRoadSegment(
              id: 'R_BYPASS_N',
              name: 'North Alternative Bypass',
              start: Offset(26, 22),
              end: Offset(214, 22),
              widthMeters: 14.0,
            ),
            SimRoadSegment(
              id: 'R_BYPASS_S',
              name: 'South Alternative Bypass',
              start: Offset(26, 148),
              end: Offset(214, 148),
              widthMeters: 14.0,
            ),
            SimRoadSegment(
              id: 'R_BYPASS_W',
              name: 'West Alternative Bypass',
              start: Offset(26, 22),
              end: Offset(26, 148),
              widthMeters: 14.0,
            ),
            SimRoadSegment(
              id: 'R_BYPASS_E',
              name: 'East Alternative Bypass',
              start: Offset(214, 22),
              end: Offset(214, 148),
              widthMeters: 14.0,
            ),
          ],
          intersections: [
            SimIntersection(
              id: 'SIG-1',
              name: 'Central Signal Intersection',
              center: Offset(120, 85),
              hasRoundabout: false,
            ),
          ],
          landmarks: [
            // Diagonally Opposite Corner 1 (NW): Police Station
            SimLandmark(
              id: 'LM_ST_POLICE',
              name: 'Police Station',
              subtitle: 'Patrol POL-601',
              kind: 'police_hq',
              boundsMeters: Rect.fromLTWH(42, 36, 54, 28),
              isSimulated: true,
              geoSource: 'Smart Traffic Arena',
            ),
            // NE Corner: Traffic Control & Signal Preemption Hub
            SimLandmark(
              id: 'LM_ST_CTRL',
              name: 'Traffic Control',
              subtitle: 'AI Sensors',
              kind: 'building',
              boundsMeters: Rect.fromLTWH(144, 36, 54, 28),
              isSimulated: true,
              geoSource: 'Smart Traffic Arena',
            ),
            // SW Corner: Road Advisory V2V Hub
            SimLandmark(
              id: 'LM_ST_PARK',
              name: 'Road Advisory',
              subtitle: 'V2V Broadcast',
              kind: 'building',
              boundsMeters: Rect.fromLTWH(42, 106, 54, 28),
              isSimulated: true,
              geoSource: 'Smart Traffic Arena',
            ),
            // Diagonally Opposite Corner 2 (SE): Rescue 1122 Hospital
            SimLandmark(
              id: 'LM_ST_RESCUE',
              name: 'Rescue 1122',
              subtitle: 'Emergency SOS',
              kind: 'hospital',
              boundsMeters: Rect.fromLTWH(144, 106, 54, 28),
              isSimulated: true,
              geoSource: 'Smart Traffic Arena',
            ),
          ],
          rsuPositions: [
            Offset(98, 63),
            Offset(142, 63),
            Offset(98, 107),
            Offset(142, 107),
          ],
          policeHqPosition: Offset(69, 50),
          vehicleLoops: _smartTrafficLoops,
        ),

        // 1b. ACCIDENT PREVENTION MODE: 4-Way Unsignalized Chowk + North/South/East/West Alternative Routes (240m × 170m)
        const SimMapPreset(
          id: 'four_way_v2v_chowk',
          name: '4-Way Chowk & Alternative Routes',
          citySubtitle:
              'Same-Lane V2V Communication · 4-Way Collision Prevention · Dynamic Route Planning',
          coordinateNote:
              '4-Way Unsignalized Chowk + Outer Alternative Bypass Ring (240m × 170m)',
          worldWidthMeters: 240.0,
          worldHeightMeters: 170.0,
          originLat: 30.6710,
          originLng: 73.1080,
          v2vRangeMeters: 50.0,
          roads: [
            SimRoadSegment(
              id: 'R_CHOWK_NS',
              name: 'North – South Road',
              start: Offset(120, 4),
              end: Offset(120, 166),
              widthMeters: 26.0,
            ),
            SimRoadSegment(
              id: 'R_CHOWK_EW',
              name: 'East – West Road',
              start: Offset(4, 85),
              end: Offset(236, 85),
              widthMeters: 26.0,
            ),
            SimRoadSegment(
              id: 'R_ALT_NORTH',
              name: 'North Alternative Route',
              start: Offset(26, 22),
              end: Offset(214, 22),
              widthMeters: 15.0,
            ),
            SimRoadSegment(
              id: 'R_ALT_SOUTH',
              name: 'South Alternative Route',
              start: Offset(26, 148),
              end: Offset(214, 148),
              widthMeters: 15.0,
            ),
            SimRoadSegment(
              id: 'R_ALT_WEST',
              name: 'West Alternative Route',
              start: Offset(26, 22),
              end: Offset(26, 148),
              widthMeters: 15.0,
            ),
            SimRoadSegment(
              id: 'R_ALT_EAST',
              name: 'East Alternative Route',
              start: Offset(214, 22),
              end: Offset(214, 148),
              widthMeters: 15.0,
            ),
          ],
          intersections: [
            SimIntersection(
              id: 'CHOWK-4WAY',
              name: '4-Way Central Chowk',
              center: Offset(120, 85),
              hasRoundabout: false,
            ),
          ],
          landmarks: [
            SimLandmark(
              id: 'LM_4W_POLICE',
              name: 'Police Station',
              subtitle: 'Patrol POL-601',
              kind: 'police_hq',
              boundsMeters: Rect.fromLTWH(42, 36, 54, 28),
              isSimulated: true,
              geoSource: '4-Way Chowk Arena',
            ),
            SimLandmark(
              id: 'LM_4W_HUB',
              name: 'V2V Route Hub',
              subtitle: 'Dynamic Rerouting',
              kind: 'building',
              boundsMeters: Rect.fromLTWH(144, 36, 54, 28),
              isSimulated: true,
              geoSource: '4-Way Chowk Arena',
            ),
            SimLandmark(
              id: 'LM_4W_ALT',
              name: 'Alt Route Zone',
              subtitle: 'Bypass Advisory',
              kind: 'building',
              boundsMeters: Rect.fromLTWH(42, 106, 54, 28),
              isSimulated: true,
              geoSource: '4-Way Chowk Arena',
            ),
            SimLandmark(
              id: 'LM_4W_RESCUE',
              name: 'Rescue 1122',
              subtitle: 'Emergency Standby',
              kind: 'hospital',
              boundsMeters: Rect.fromLTWH(144, 106, 54, 28),
              isSimulated: true,
              geoSource: '4-Way Chowk Arena',
            ),
          ],
          rsuPositions: [
            Offset(98, 63),
            Offset(142, 63),
            Offset(98, 107),
            Offset(142, 107),
          ],
          policeHqPosition: Offset(69, 50),
          vehicleLoops: _smartTrafficLoops,
        ),

        // 2. 4 Roads Around Central Smart Circle (220m × 160m)
        const SimMapPreset(
          id: 'four_road_circle',
          name: '4-Road Smart Circle Hub',
          citySubtitle: '4-Road Roundabout Arena · 50m Haversine V2V · Autonomous VANET',
          coordinateNote: 'Spacious 4-road circle simulation (220m × 160m)',
          worldWidthMeters: 220.0,
          worldHeightMeters: 160.0,
          originLat: 30.6650,
          originLng: 73.1000,
          v2vRangeMeters: 50.0,
          roads: [
            SimRoadSegment(
              id: 'R_EW_AVENUE',
              name: 'West – East Road',
              start: Offset(4, 80),
              end: Offset(216, 80),
              widthMeters: 28.0,
            ),
            SimRoadSegment(
              id: 'R_NS_AVENUE',
              name: 'North – South Road',
              start: Offset(110, 4),
              end: Offset(110, 156),
              widthMeters: 28.0,
            ),
          ],
          intersections: [
            SimIntersection(
              id: 'C1',
              name: 'Central Circle',
              center: Offset(110, 80),
              hasRoundabout: true,
            ),
          ],
          landmarks: [
            SimLandmark(
              id: 'LM_POLICE',
              name: 'Police Command',
              subtitle: 'Patrol Base',
              kind: 'police_hq',
              boundsMeters: Rect.fromLTWH(8, 8, 66, 38),
              isSimulated: true,
              geoSource: '4-Road Arena',
            ),
            SimLandmark(
              id: 'LM_HOSPITAL',
              name: 'Trauma Hospital',
              subtitle: 'Emergency Bay',
              kind: 'hospital',
              boundsMeters: Rect.fromLTWH(146, 8, 66, 38),
              isSimulated: true,
              geoSource: '4-Road Arena',
            ),
            SimLandmark(
              id: 'LM_PLAZA_SW',
              name: 'Civic Plaza',
              subtitle: 'Smart Block',
              kind: 'building',
              boundsMeters: Rect.fromLTWH(8, 114, 66, 38),
              isSimulated: true,
              geoSource: '4-Road Arena',
            ),
            SimLandmark(
              id: 'LM_TOWER_SE',
              name: 'Tech Hub Tower',
              subtitle: 'V2I Control',
              kind: 'building',
              boundsMeters: Rect.fromLTWH(146, 114, 66, 38),
              isSimulated: true,
              geoSource: '4-Road Arena',
            ),
          ],
          rsuPositions: [
            Offset(88, 58),
            Offset(132, 58),
            Offset(88, 102),
            Offset(132, 102),
          ],
          policeHqPosition: Offset(41, 27),
          vehicleLoops: _fourRoadCircleLoops,
        ),

        // 2. ALTERNATIVE: Open 4-Road Signalized Crossroad (Ref Image 2 Open Junction)
        const SimMapPreset(
          id: 'four_road_crossroad',
          name: '4-Road Signalized Intersection',
          citySubtitle: '4-Road Smart Crossroad · Gantry Signals · 50m Haversine V2V',
          coordinateNote: 'Open 4-road signalized intersection (220m × 160m)',
          worldWidthMeters: 220.0,
          worldHeightMeters: 160.0,
          originLat: 30.6650,
          originLng: 73.1000,
          v2vRangeMeters: 50.0,
          roads: [
            SimRoadSegment(
              id: 'R_EW_CROSS',
              name: 'West – East Road',
              start: Offset(4, 80),
              end: Offset(216, 80),
              widthMeters: 28.0,
            ),
            SimRoadSegment(
              id: 'R_NS_CROSS',
              name: 'North – South Road',
              start: Offset(110, 4),
              end: Offset(110, 156),
              widthMeters: 28.0,
            ),
          ],
          intersections: [
            SimIntersection(
              id: 'X1',
              name: 'Central Junction',
              center: Offset(110, 80),
              hasRoundabout: false,
            ),
          ],
          landmarks: [
            SimLandmark(
              id: 'LM_POLICE_X',
              name: 'Police Command',
              subtitle: 'Patrol Base',
              kind: 'police_hq',
              boundsMeters: Rect.fromLTWH(8, 8, 66, 38),
              isSimulated: true,
              geoSource: '4-Road Arena',
            ),
            SimLandmark(
              id: 'LM_HOSPITAL_X',
              name: 'Trauma Hospital',
              subtitle: 'Emergency Bay',
              kind: 'hospital',
              boundsMeters: Rect.fromLTWH(146, 8, 66, 38),
              isSimulated: true,
              geoSource: '4-Road Arena',
            ),
            SimLandmark(
              id: 'LM_PLAZA_SW_X',
              name: 'Civic Plaza',
              subtitle: 'Smart Block',
              kind: 'building',
              boundsMeters: Rect.fromLTWH(8, 114, 66, 38),
              isSimulated: true,
              geoSource: '4-Road Arena',
            ),
            SimLandmark(
              id: 'LM_TOWER_SE_X',
              name: 'Tech Hub Tower',
              subtitle: 'V2I Control',
              kind: 'building',
              boundsMeters: Rect.fromLTWH(146, 114, 66, 38),
              isSimulated: true,
              geoSource: '4-Road Arena',
            ),
          ],
          rsuPositions: [
            Offset(88, 58),
            Offset(132, 58),
            Offset(88, 102),
            Offset(132, 102),
          ],
          policeHqPosition: Offset(41, 27),
          vehicleLoops: _fourRoadCircleLoops,
        ),
      ];
}

/// Delivery outcome for V2V/V2I packets (Section 5 tracking).
enum V2VDeliveryStatus {
  accepted,
  rejected,
  dropped,
  invalid,
  expired,
}

extension V2VDeliveryStatusX on V2VDeliveryStatus {
  String get label {
    switch (this) {
      case V2VDeliveryStatus.accepted:
        return 'ACCEPTED';
      case V2VDeliveryStatus.rejected:
        return 'REJECTED';
      case V2VDeliveryStatus.dropped:
        return 'DROPPED';
      case V2VDeliveryStatus.invalid:
        return 'INVALID';
      case V2VDeliveryStatus.expired:
        return 'EXPIRED';
    }
  }
}

/// Complete Basic Safety Message (BSM) / Security Alert log entry.
class V2VMessageLog {
  final String id;
  final String senderId;
  final String senderPlate;
  final String receiverId; // specific vehicle ID or 'ALL NETWORK'
  final double distanceMeters; // Geodesic Haversine distance
  final double senderSpeedKmh;
  final double headingDeg; // Compass heading 0..359 degrees
  final double gpsLat;
  final double gpsLng;
  final String areaName;
  final String messageType; // 'BSM_TELEMETRY', 'ATTACK_ALERT', 'ACCIDENT_ALERT', 'POLICE_DISPATCH'
  final String channel; // 'V2V_50M' vs 'V2I_MULTIHOP'
  final String payloadText;
  final bool accepted;
  final V2VDeliveryStatus deliveryStatus;
  final String statusReason;
  final bool isNetworkWide;
  final DateTime timestamp;

  const V2VMessageLog({
    required this.id,
    required this.senderId,
    this.senderPlate = '',
    required this.receiverId,
    required this.distanceMeters,
    required this.senderSpeedKmh,
    this.headingDeg = 0.0,
    required this.gpsLat,
    required this.gpsLng,
    this.areaName = '',
    required this.messageType,
    this.channel = 'V2V_50M',
    required this.payloadText,
    this.accepted = true,
    this.deliveryStatus = V2VDeliveryStatus.accepted,
    this.statusReason = 'Verified within 50m Haversine V2V range',
    this.isNetworkWide = false,
    required this.timestamp,
  });
}

/// Active V2V link drawn live on the map between two vehicles within configurable V2V range.
class ActiveV2VLink {
  final String fromId;
  final String toId;
  final Offset fromPos;
  final Offset toPos;
  final double distanceMeters;
  final bool isAlert;
  final bool accepted;
  final String messageType;
  final SafetyRiskStatus riskLevel; // safe | caution (LOW) | warning (MEDIUM) | critical (HIGH)
  final bool isApproaching;
  final double? ttcSeconds;

  const ActiveV2VLink({
    required this.fromId,
    required this.toId,
    required this.fromPos,
    required this.toPos,
    required this.distanceMeters,
    this.isAlert = false,
    this.accepted = true,
    this.messageType = 'BSM_TELEMETRY',
    this.riskLevel = SafetyRiskStatus.safe,
    this.isApproaching = false,
    this.ttcSeconds,
  });
}

/// Roaming-area sighting timestamped for offender tracking (Section 11 & 12).
class RoamingAreaPoint {
  final String areaName;
  final String roadName;
  final double gpsLat;
  final double gpsLng;
  final DateTime timestamp;

  const RoamingAreaPoint({
    required this.areaName,
    required this.roadName,
    required this.gpsLat,
    required this.gpsLng,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'area_name': areaName,
        'road_name': roadName,
        'gps_lat': gpsLat,
        'gps_lng': gpsLng,
        'timestamp': timestamp.toUtc().toIso8601String(),
      };
}

/// Verified or unverified security incident tracked across Admin, Police & Vehicles (Section 11).
class SecurityIncident {
  final String incidentId;
  final String offenderId;
  final String offenderPlate;
  final String detectedBehavior;
  final double detectionLat;
  final double detectionLng;
  final String detectionRoad;
  final String detectionArea;
  final double lastKnownLat;
  final double lastKnownLng;
  final String lastKnownArea;
  final List<RoamingAreaPoint> roamingAreaHistory;
  final DateTime detectionTime;
  final String evidence;
  final double confidence;
  final String verificationStatus; // 'VERIFIED_AUTHORITY' | 'UNVERIFIED_ALLEGATION'
  final bool signatureValid;
  final int notifiedVehiclesCount;
  final List<String> responseLogs;

  const SecurityIncident({
    required this.incidentId,
    required this.offenderId,
    required this.offenderPlate,
    required this.detectedBehavior,
    required this.detectionLat,
    required this.detectionLng,
    required this.detectionRoad,
    required this.detectionArea,
    required this.lastKnownLat,
    required this.lastKnownLng,
    required this.lastKnownArea,
    this.roamingAreaHistory = const [],
    required this.detectionTime,
    required this.evidence,
    required this.confidence,
    this.verificationStatus = 'VERIFIED_AUTHORITY',
    this.signatureValid = true,
    this.notifiedVehiclesCount = 0,
    this.responseLogs = const [],
  });

  SecurityIncident copyWith({
    double? lastKnownLat,
    double? lastKnownLng,
    String? lastKnownArea,
    List<RoamingAreaPoint>? roamingAreaHistory,
    List<String>? responseLogs,
  }) {
    return SecurityIncident(
      incidentId: incidentId,
      offenderId: offenderId,
      offenderPlate: offenderPlate,
      detectedBehavior: detectedBehavior,
      detectionLat: detectionLat,
      detectionLng: detectionLng,
      detectionRoad: detectionRoad,
      detectionArea: detectionArea,
      lastKnownLat: lastKnownLat ?? this.lastKnownLat,
      lastKnownLng: lastKnownLng ?? this.lastKnownLng,
      lastKnownArea: lastKnownArea ?? this.lastKnownArea,
      roamingAreaHistory: roamingAreaHistory ?? this.roamingAreaHistory,
      detectionTime: detectionTime,
      evidence: evidence,
      confidence: confidence,
      verificationStatus: verificationStatus,
      signatureValid: signatureValid,
      notifiedVehiclesCount: notifiedVehiclesCount,
      responseLogs: responseLogs ?? this.responseLogs,
    );
  }
}

/// Accident report triggered automatically when two vehicles collide in simulation space (OBB-SAT).
class AccidentReport {
  final String id;
  final List<String> involvedVehicleIds;
  final List<String> involvedPlates;
  final Map<String, double> involvedSpeedsKmh;
  final String collisionModel;
  final String roadName;
  final String areaName;
  final Offset worldPosition;
  final double gpsLat;
  final double gpsLng;
  final String severity;
  final int notifiedVehiclesCount;
  final bool policeNotified;
  final DateTime timestamp;

  const AccidentReport({
    required this.id,
    required this.involvedVehicleIds,
    this.involvedPlates = const [],
    this.involvedSpeedsKmh = const {},
    this.collisionModel = 'OBB-SAT (4.6m × 2.0m)',
    required this.roadName,
    this.areaName = '',
    required this.worldPosition,
    required this.gpsLat,
    required this.gpsLng,
    this.severity = 'Critical',
    required this.notifiedVehiclesCount,
    this.policeNotified = true,
    required this.timestamp,
  });
}

/// Police misbehavior / incident notification dispatched to Police Command & Patrol Unit POL-601.
class PoliceReport {
  final String id;
  final String offenderId;
  final String offenderPlate;
  final String misbehaviorType;
  final String roadName;
  final String areaName;
  final double gpsLat;
  final double gpsLng;
  final String evidence;
  final String assignedUnit;
  final String status; // 'DISPATCHED', 'EN_ROUTE', 'INTERCEPTING', 'ON_SCENE', 'RESOLVED'
  final List<RoamingAreaPoint> roamingAreaHistory;
  final List<String> patrolRoute;
  final double? distanceToTargetMeters;
  final DateTime timestamp;

  const PoliceReport({
    required this.id,
    required this.offenderId,
    this.offenderPlate = '',
    required this.misbehaviorType,
    required this.roadName,
    this.areaName = '',
    required this.gpsLat,
    required this.gpsLng,
    required this.evidence,
    this.assignedUnit = 'POL-601',
    this.status = 'DISPATCHED',
    this.roamingAreaHistory = const [],
    this.patrolRoute = const [],
    this.distanceToTargetMeters,
    required this.timestamp,
  });

  PoliceReport copyWith({
    String? status,
    String? roadName,
    String? areaName,
    double? gpsLat,
    double? gpsLng,
    List<RoamingAreaPoint>? roamingAreaHistory,
    List<String>? patrolRoute,
    double? distanceToTargetMeters,
  }) {
    return PoliceReport(
      id: id,
      offenderId: offenderId,
      offenderPlate: offenderPlate,
      misbehaviorType: misbehaviorType,
      roadName: roadName ?? this.roadName,
      areaName: areaName ?? this.areaName,
      gpsLat: gpsLat ?? this.gpsLat,
      gpsLng: gpsLng ?? this.gpsLng,
      evidence: evidence,
      assignedUnit: assignedUnit,
      status: status ?? this.status,
      roamingAreaHistory: roamingAreaHistory ?? this.roamingAreaHistory,
      patrolRoute: patrolRoute ?? this.patrolRoute,
      distanceToTargetMeters:
          distanceToTargetMeters ?? this.distanceToTargetMeters,
      timestamp: timestamp,
    );
  }
}

/// Rescue 1122 automatic SOS emergency dispatch alert sent when an accident is detected.
class Rescue1122Alert {
  final String id;
  final String accidentId;
  final String affectedVehicleId;
  final String affectedPlate;
  final String locationName;
  final String roadName;
  final double gpsLat;
  final double gpsLng;
  final String assignedUnit;
  final String status; // 'SOS_SENT', 'EN_ROUTE', 'ON_SCENE', 'RESOLVED'
  final double? distanceToSceneMeters;
  final String details;
  final DateTime timestamp;

  const Rescue1122Alert({
    required this.id,
    required this.accidentId,
    required this.affectedVehicleId,
    required this.affectedPlate,
    required this.locationName,
    required this.roadName,
    required this.gpsLat,
    required this.gpsLng,
    this.assignedUnit = 'AMB-701',
    this.status = 'EN_ROUTE',
    this.distanceToSceneMeters,
    required this.details,
    required this.timestamp,
  });

  Rescue1122Alert copyWith({
    String? status,
    double? distanceToSceneMeters,
  }) {
    return Rescue1122Alert(
      id: id,
      accidentId: accidentId,
      affectedVehicleId: affectedVehicleId,
      affectedPlate: affectedPlate,
      locationName: locationName,
      roadName: roadName,
      gpsLat: gpsLat,
      gpsLng: gpsLng,
      assignedUnit: assignedUnit,
      status: status ?? this.status,
      distanceToSceneMeters:
          distanceToSceneMeters ?? this.distanceToSceneMeters,
      details: details,
      timestamp: timestamp,
    );
  }
}

/// Structured driver notification sent to approaching vehicles after an accident:
/// Road Blockage (~5 min), Alternative Route Suggestion, or Speed Reduction Warning.
class VehicleNotificationNotice {
  final String vehicleId;
  final String licensePlate;
  final String vehicleLabel;
  final String actionType; // 'REROUTE' | 'SPEED_REDUCE' | 'BLOCKAGE'
  final String headline;
  final String message;
  final String? suggestedRoute;
  final double? speedBeforeKmh;
  final double? targetSpeedKmh;
  final DateTime timestamp;

  const VehicleNotificationNotice({
    required this.vehicleId,
    required this.licensePlate,
    required this.vehicleLabel,
    required this.actionType,
    required this.headline,
    required this.message,
    this.suggestedRoute,
    this.speedBeforeKmh,
    this.targetSpeedKmh,
    required this.timestamp,
  });
}

/// Timestamped lifecycle event logged during the 10-stage Smart Traffic Accident workflow.
class LifecycleEventEntry {
  final int stageNumber;
  final String stageTitle;
  final String detail;
  final String tag; // 'SIGNAL', 'ANPR', 'ACCIDENT', 'POLICE', 'RESCUE', 'TRAFFIC', 'V2V', 'CLEARED'
  final double elapsedSec;
  final DateTime timestamp;

  const LifecycleEventEntry({
    required this.stageNumber,
    required this.stageTitle,
    required this.detail,
    required this.tag,
    this.elapsedSec = 0.0,
    required this.timestamp,
  });
}

/// Dedicated state for the Side Notification Dashboard showing the full 10-stage
/// Smart Traffic Management & Accident Detection lifecycle cleanly on the side.
class SmartTrafficIncidentPopupState {
  final bool isActive;
  final String phase; // 'VIOLATION', 'ACCIDENT', 'MANAGED', 'CLEARED'
  final int lifecycleStage; // 1..10
  final String lifecycleStageName;
  final String title;
  final String subtitle;
  final String intersectionName;
  final double gpsLat;
  final double gpsLng;
  final String nsSignalState;
  final String ewSignalState;
  final String? violatorId;
  final String? violatorPlate;
  final double? violatorSpeedKmh;
  final String? affectedVehicleId;
  final String? affectedPlate;
  final double? affectedSpeedKmh;
  final String detectionSource;
  final String? policeReportId;
  final String? policeStatus;
  final String? policeStageDetail;
  final String? policeSummary;
  final String? rescueAlertId;
  final String? rescueStatus;
  final String? rescueStageDetail;
  final String? rescueSummary;
  final int blockageMinutes;
  final int blockageRemainingSeconds;
  final bool roadCleared;
  final DateTime? accidentTimestamp;
  final List<VehicleNotificationNotice> vehicleNotifications;
  final List<LifecycleEventEntry> eventHistory;
  final DateTime timestamp;

  const SmartTrafficIncidentPopupState({
    required this.isActive,
    required this.phase,
    this.lifecycleStage = 1,
    this.lifecycleStageName = 'Normal Traffic Operation',
    required this.title,
    required this.subtitle,
    required this.intersectionName,
    required this.gpsLat,
    required this.gpsLng,
    this.nsSignalState = 'GREEN',
    this.ewSignalState = 'RED',
    this.violatorId,
    this.violatorPlate,
    this.violatorSpeedKmh,
    this.affectedVehicleId,
    this.affectedPlate,
    this.affectedSpeedKmh,
    this.detectionSource = 'AI Camera + ANPR + OBB-SAT Sensor',
    this.policeReportId,
    this.policeStatus,
    this.policeStageDetail,
    this.policeSummary,
    this.rescueAlertId,
    this.rescueStatus,
    this.rescueStageDetail,
    this.rescueSummary,
    this.blockageMinutes = 5,
    this.blockageRemainingSeconds = 300,
    this.roadCleared = false,
    this.accidentTimestamp,
    this.vehicleNotifications = const [],
    this.eventHistory = const [],
    required this.timestamp,
  });

  SmartTrafficIncidentPopupState copyWith({
    bool? isActive,
    String? phase,
    int? lifecycleStage,
    String? lifecycleStageName,
    String? title,
    String? subtitle,
    String? nsSignalState,
    String? ewSignalState,
    String? policeStatus,
    String? policeStageDetail,
    String? rescueStatus,
    String? rescueStageDetail,
    int? blockageRemainingSeconds,
    bool? roadCleared,
    DateTime? accidentTimestamp,
    List<VehicleNotificationNotice>? vehicleNotifications,
    List<LifecycleEventEntry>? eventHistory,
  }) {
    return SmartTrafficIncidentPopupState(
      isActive: isActive ?? this.isActive,
      phase: phase ?? this.phase,
      lifecycleStage: lifecycleStage ?? this.lifecycleStage,
      lifecycleStageName: lifecycleStageName ?? this.lifecycleStageName,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      intersectionName: intersectionName,
      gpsLat: gpsLat,
      gpsLng: gpsLng,
      nsSignalState: nsSignalState ?? this.nsSignalState,
      ewSignalState: ewSignalState ?? this.ewSignalState,
      violatorId: violatorId,
      violatorPlate: violatorPlate,
      violatorSpeedKmh: violatorSpeedKmh,
      affectedVehicleId: affectedVehicleId,
      affectedPlate: affectedPlate,
      affectedSpeedKmh: affectedSpeedKmh,
      detectionSource: detectionSource,
      policeReportId: policeReportId,
      policeStatus: policeStatus ?? this.policeStatus,
      policeStageDetail: policeStageDetail ?? this.policeStageDetail,
      policeSummary: policeSummary,
      rescueAlertId: rescueAlertId,
      rescueStatus: rescueStatus ?? this.rescueStatus,
      rescueStageDetail: rescueStageDetail ?? this.rescueStageDetail,
      rescueSummary: rescueSummary,
      blockageMinutes: blockageMinutes,
      blockageRemainingSeconds:
          blockageRemainingSeconds ?? this.blockageRemainingSeconds,
      roadCleared: roadCleared ?? this.roadCleared,
      accidentTimestamp: accidentTimestamp ?? this.accidentTimestamp,
      vehicleNotifications: vehicleNotifications ?? this.vehicleNotifications,
      eventHistory: eventHistory ?? this.eventHistory,
      timestamp: timestamp,
    );
  }
}

/// Expanding visual network-wide broadcast wave when an attack or accident occurs.
class NetworkBroadcastWave {
  final String id;
  final Offset origin;
  final double radiusMeters;
  final Color color;
  final String label;

  const NetworkBroadcastWave({
    required this.id,
    required this.origin,
    required this.radiusMeters,
    required this.color,
    required this.label,
  });

  NetworkBroadcastWave copyWith({double? radiusMeters}) {
    return NetworkBroadcastWave(
      id: id,
      origin: origin,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      color: color,
      label: label,
    );
  }
}

/// Physics-constrained autonomous collision avoidance decision (Section 9).
enum SafetyDecision {
  maintain,
  safeAccelerate,
  decelerate,
  brake,
  stop,
}

extension SafetyDecisionX on SafetyDecision {
  String get label {
    switch (this) {
      case SafetyDecision.maintain:
        return 'MAINTAIN';
      case SafetyDecision.safeAccelerate:
        return 'SAFE ACCELERATE';
      case SafetyDecision.decelerate:
        return 'DECELERATE';
      case SafetyDecision.brake:
        return 'BRAKE';
      case SafetyDecision.stop:
        return 'STOP';
    }
  }
}

/// Real-time collision risk severity evaluated by the safety controller.
enum SafetyRiskStatus {
  safe,
  caution,
  warning,
  critical,
}

extension SafetyRiskStatusX on SafetyRiskStatus {
  String get label {
    switch (this) {
      case SafetyRiskStatus.safe:
        return 'SAFE';
      case SafetyRiskStatus.caution:
        return 'LOW RISK';
      case SafetyRiskStatus.warning:
        return 'MEDIUM RISK';
      case SafetyRiskStatus.critical:
        return 'HIGH RISK';
    }
  }
}

/// Timestamped autonomous collision avoidance decision log entry.
class AutonomousActionLog {
  final DateTime timestamp;
  final SafetyDecision decision;
  final SafetyRiskStatus riskStatus;
  final String riskType;
  final double previousSpeedKmh;
  final double currentSpeedKmh;
  final double targetSpeedKmh;
  final double? ttcSeconds;
  final double stoppingDistanceMeters;
  final String reason;

  const AutonomousActionLog({
    required this.timestamp,
    required this.decision,
    required this.riskStatus,
    required this.riskType,
    required this.previousSpeedKmh,
    required this.currentSpeedKmh,
    required this.targetSpeedKmh,
    this.ttcSeconds,
    required this.stoppingDistanceMeters,
    required this.reason,
  });
}

/// Individual vehicle participating in the multi-vehicle Sahiwal VANET simulation.
class SimVehicle {
  final String id;
  final String licensePlate;
  final String name;
  final String role; // 'host', 'civilian', 'autonomous', 'ambulance', 'police', 'suspicious', 'rogue'
  final String category; // Display category: Host, Civilian, Autonomous, Ambulance, Police, Suspicious, Rogue
  final String securityStatus; // 'TRUSTED', 'SUSPICIOUS', 'MALICIOUS', 'EMERGENCY_VERIFIED'
  final Color color;
  final Offset position; // world meters
  final double headingRad;
  final List<Offset> routeWaypoints;
  final int waypointIndex;
  final double currentSpeedKmh;
  final double targetCruiseSpeedKmh;
  final double previousSpeedKmh;
  final double targetSpeedKmh; // Active safety controller target speed
  final String speedStatus;
  final SafetyRiskStatus riskStatus;
  final String collisionRiskType;
  final SafetyDecision safetyDecision;
  final String safetyReason;
  final double? ttcSeconds;
  final double stoppingDistanceMeters;
  final double trustScore; // 0..100
  final Map<String, double> trustFactors; // direct, historical, communication, xai
  final List<double> trustHistory;
  final bool isAutonomous;
  final bool isAttacking;
  final String attackType;
  final bool isStopped;
  final bool isCrashed;
  final String? crashedWithId;
  final bool isRedLightViolator;
  final bool isRerouting;
  final bool isSpeedReducedForAccident;
  final String? activeDriverAlert;
  final String? escortedByVehicleId; // e.g. 'POL-601' taking violator to Police Thana or 'AMB-701' taking affected to Rescue 1122
  final String? policeTargetId;
  final String interceptionStatus; // 'PATROLLING', 'DISPATCHED', 'EN_ROUTE', 'INTERCEPTING', 'ON_SCENE'
  final List<Offset> activeDispatchRoute;
  final List<String> patrolRouteLabels;
  final Offset? detectionPosition; // World meters where confirmed attack was first detected
  final String? destinationLabel; // e.g. 'DHQ Teaching Hospital' or 'Intercept SLW-9019'
  final bool emergencyCredentialVerified;
  final String emergencyCredentialToken;
  final String? lastPredictionId;
  final List<V2VMessageLog> sentMessages; // Outgoing BSMs transmitted by this vehicle
  final List<V2VMessageLog> receivedMessages; // Incoming BSMs & Alerts received by this vehicle
  final List<String> connectedPeerIds; // Live Ad-Hoc V2V peer IDs currently inside communication radius
  final List<AutonomousActionLog> actionHistory; // Autonomous safety decision history
  final List<Offset> trailPoints; // Recent metric positions for cinematic motion trails

  const SimVehicle({
    required this.id,
    required this.licensePlate,
    required this.name,
    required this.role,
    required this.category,
    this.securityStatus = 'TRUSTED',
    required this.color,
    required this.position,
    required this.headingRad,
    required this.routeWaypoints,
    required this.waypointIndex,
    required this.currentSpeedKmh,
    required this.targetCruiseSpeedKmh,
    required this.previousSpeedKmh,
    double? targetSpeedKmh,
    this.speedStatus = 'CRUISING',
    this.riskStatus = SafetyRiskStatus.safe,
    this.collisionRiskType = 'NONE',
    this.safetyDecision = SafetyDecision.maintain,
    this.safetyReason = 'Nominal corridor travel within safe stopping envelope.',
    this.ttcSeconds,
    this.stoppingDistanceMeters = 0.0,
    this.trustScore = 94.0,
    this.trustFactors = const {
      'direct': 94.0,
      'historical': 94.0,
      'communication': 96.0,
      'xai': 100.0,
    },
    this.trustHistory = const [94.0],
    this.isAutonomous = false,
    this.isAttacking = false,
    this.attackType = 'None',
    this.isStopped = false,
    this.isCrashed = false,
    this.crashedWithId,
    this.isRedLightViolator = false,
    this.isRerouting = false,
    this.isSpeedReducedForAccident = false,
    this.activeDriverAlert,
    this.escortedByVehicleId,
    this.policeTargetId,
    this.interceptionStatus = 'PATROLLING',
    this.activeDispatchRoute = const [],
    this.patrolRouteLabels = const [],
    this.detectionPosition,
    this.destinationLabel,
    this.emergencyCredentialVerified = false,
    this.emergencyCredentialToken = '',
    this.lastPredictionId,
    this.sentMessages = const [],
    this.receivedMessages = const [],
    this.connectedPeerIds = const [],
    this.actionHistory = const [],
    this.trailPoints = const [],
  }) : targetSpeedKmh = targetSpeedKmh ?? targetCruiseSpeedKmh;

  bool get isEmergency => role == 'ambulance' || role == 'police';
  bool get isSuspicious => role == 'suspicious' || securityStatus == 'SUSPICIOUS';
  double get headingDeg => SimGeoMath.headingRadToCompassDeg(headingRad);
  String get compassDir => SimGeoMath.compassLabel(headingDeg);
  bool get isSpeedingUpToAvoid =>
      !isAttacking &&
      !isCrashed &&
      safetyDecision == SafetyDecision.safeAccelerate &&
      (targetSpeedKmh - currentSpeedKmh > 3.0 ||
          currentSpeedKmh - targetCruiseSpeedKmh > 5.0);
  bool get isSlowingToAvoid =>
      !isCrashed &&
      (safetyDecision == SafetyDecision.decelerate ||
          safetyDecision == SafetyDecision.brake ||
          safetyDecision == SafetyDecision.stop);

  SimVehicle copyWith({
    String? securityStatus,
    Offset? position,
    double? headingRad,
    List<Offset>? routeWaypoints,
    int? waypointIndex,
    double? currentSpeedKmh,
    double? targetCruiseSpeedKmh,
    double? previousSpeedKmh,
    double? targetSpeedKmh,
    String? speedStatus,
    SafetyRiskStatus? riskStatus,
    String? collisionRiskType,
    SafetyDecision? safetyDecision,
    String? safetyReason,
    double? ttcSeconds,
    bool clearTtc = false,
    double? stoppingDistanceMeters,
    double? trustScore,
    Map<String, double>? trustFactors,
    List<double>? trustHistory,
    bool? isAutonomous,
    bool? isAttacking,
    String? attackType,
    bool? isStopped,
    bool? isCrashed,
    String? crashedWithId,
    bool clearCrash = false,
    bool? isRedLightViolator,
    bool? isRerouting,
    bool? isSpeedReducedForAccident,
    String? activeDriverAlert,
    bool clearDriverAlert = false,
    String? escortedByVehicleId,
    bool clearEscort = false,
    String? policeTargetId,
    bool clearPoliceTarget = false,
    String? interceptionStatus,
    List<Offset>? activeDispatchRoute,
    List<String>? patrolRouteLabels,
    Offset? detectionPosition,
    bool clearDetectionPosition = false,
    String? destinationLabel,
    bool clearDestinationLabel = false,
    bool? emergencyCredentialVerified,
    String? emergencyCredentialToken,
    String? lastPredictionId,
    List<V2VMessageLog>? sentMessages,
    List<V2VMessageLog>? receivedMessages,
    List<String>? connectedPeerIds,
    List<AutonomousActionLog>? actionHistory,
    List<Offset>? trailPoints,
  }) {
    return SimVehicle(
      id: id,
      licensePlate: licensePlate,
      name: name,
      role: role,
      category: category,
      securityStatus: securityStatus ?? this.securityStatus,
      color: color,
      position: position ?? this.position,
      headingRad: headingRad ?? this.headingRad,
      routeWaypoints: routeWaypoints ?? this.routeWaypoints,
      waypointIndex: waypointIndex ?? this.waypointIndex,
      currentSpeedKmh: currentSpeedKmh ?? this.currentSpeedKmh,
      targetCruiseSpeedKmh: targetCruiseSpeedKmh ?? this.targetCruiseSpeedKmh,
      previousSpeedKmh: previousSpeedKmh ?? this.previousSpeedKmh,
      targetSpeedKmh: targetSpeedKmh ?? this.targetSpeedKmh,
      speedStatus: speedStatus ?? this.speedStatus,
      riskStatus: riskStatus ?? this.riskStatus,
      collisionRiskType: collisionRiskType ?? this.collisionRiskType,
      safetyDecision: safetyDecision ?? this.safetyDecision,
      safetyReason: safetyReason ?? this.safetyReason,
      ttcSeconds: clearTtc ? null : (ttcSeconds ?? this.ttcSeconds),
      stoppingDistanceMeters:
          stoppingDistanceMeters ?? this.stoppingDistanceMeters,
      trustScore: trustScore ?? this.trustScore,
      trustFactors: trustFactors ?? this.trustFactors,
      trustHistory: trustHistory ?? this.trustHistory,
      isAutonomous: isAutonomous ?? this.isAutonomous,
      isAttacking: isAttacking ?? this.isAttacking,
      attackType: attackType ?? this.attackType,
      isStopped: isStopped ?? this.isStopped,
      isCrashed: isCrashed ?? this.isCrashed,
      crashedWithId: clearCrash ? null : (crashedWithId ?? this.crashedWithId),
      isRedLightViolator: isRedLightViolator ?? this.isRedLightViolator,
      isRerouting: isRerouting ?? this.isRerouting,
      isSpeedReducedForAccident:
          isSpeedReducedForAccident ?? this.isSpeedReducedForAccident,
      activeDriverAlert: clearDriverAlert
          ? null
          : (activeDriverAlert ?? this.activeDriverAlert),
      escortedByVehicleId: clearEscort
          ? null
          : (escortedByVehicleId ?? this.escortedByVehicleId),
      policeTargetId:
          clearPoliceTarget ? null : (policeTargetId ?? this.policeTargetId),
      interceptionStatus: interceptionStatus ?? this.interceptionStatus,
      activeDispatchRoute: activeDispatchRoute ?? this.activeDispatchRoute,
      patrolRouteLabels: patrolRouteLabels ?? this.patrolRouteLabels,
      detectionPosition: clearDetectionPosition
          ? null
          : (detectionPosition ?? this.detectionPosition),
      destinationLabel: clearDestinationLabel
          ? null
          : (destinationLabel ?? this.destinationLabel),
      emergencyCredentialVerified:
          emergencyCredentialVerified ?? this.emergencyCredentialVerified,
      emergencyCredentialToken:
          emergencyCredentialToken ?? this.emergencyCredentialToken,
      lastPredictionId: lastPredictionId ?? this.lastPredictionId,
      sentMessages: sentMessages ?? this.sentMessages,
      receivedMessages: receivedMessages ?? this.receivedMessages,
      connectedPeerIds: connectedPeerIds ?? this.connectedPeerIds,
      actionHistory: actionHistory ?? this.actionHistory,
      trailPoints: trailPoints ?? this.trailPoints,
    );
  }
}
