import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:vanet_mobile/features/simulation/models/simulation_models.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';

/// Shared metric-to-screen coordinate transformer with zoom, follow-car focus,
/// and manual pan support so painter layers and tap hit-testing align identically.
class MapViewportTransform {
  final Size canvasSize;
  final SimMapPreset map;
  final double zoomLevel;
  final Offset? focusWorldMeters;
  final Offset panOffsetMeters;
  late final double scale;
  late final double offsetX;
  late final double offsetY;

  MapViewportTransform({
    required this.canvasSize,
    required this.map,
    this.zoomLevel = 1.0,
    this.focusWorldMeters,
    this.panOffsetMeters = Offset.zero,
  }) {
    final safeW = math.max(canvasSize.width, 1.0);
    final safeH = math.max(canvasSize.height, 1.0);
    final baseScaleX = (safeW - 12) / map.worldWidthMeters;
    final baseScaleY = (safeH - 12) / map.worldHeightMeters;
    final baseScale = math.min(baseScaleX, baseScaleY);

    scale = baseScale * zoomLevel.clamp(1.0, 3.0).toDouble();

    final baseCenterWorld = Offset(
      map.worldWidthMeters * 0.5,
      map.worldHeightMeters * 0.5,
    );
    final centerWorld = (focusWorldMeters ?? baseCenterWorld) + panOffsetMeters;

    offsetX = (safeW * 0.5) - (centerWorld.dx * scale);
    offsetY = (safeH * 0.5) - (centerWorld.dy * scale);
  }

  Offset worldToScreen(Offset worldMeters) => Offset(
        offsetX + worldMeters.dx * scale,
        offsetY + worldMeters.dy * scale,
      );

  Rect worldRectToScreen(Rect worldRect) => Rect.fromLTWH(
        offsetX + worldRect.left * scale,
        offsetY + worldRect.top * scale,
        worldRect.width * scale,
        worldRect.height * scale,
      );

  double metersToPx(double meters) => meters * scale;

  /// Converts a screen drag delta (px) into a world-meter pan delta.
  Offset screenDeltaToWorldDelta(Offset screenDelta) {
    if (scale <= 0.0001) return Offset.zero;
    return Offset(-screenDelta.dx / scale, -screenDelta.dy / scale);
  }
}

// =============================================================================
// LAYER 1: STATIC SAHIWAL DIGITAL TWIN PAINTER (Cached via RepaintBoundary!)
// Repaints ONLY when mapPreset, day/night theme, zoom, pan, or camera focus changes.
// =============================================================================
class StaticSahiwalMapPainter extends CustomPainter {
  final SimMapPreset map;
  final bool isNightMode;
  final double zoomLevel;
  final Offset? focusWorldMeters;
  final Offset panOffsetMeters;
  final bool showMapLabels;

  const StaticSahiwalMapPainter({
    required this.map,
    required this.isNightMode,
    required this.zoomLevel,
    this.focusWorldMeters,
    this.panOffsetMeters = Offset.zero,
    this.showMapLabels = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final tx = MapViewportTransform(
      canvasSize: size,
      map: map,
      zoomLevel: zoomLevel,
      focusWorldMeters: focusWorldMeters,
      panOffsetMeters: panOffsetMeters,
    );

    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
    );

    _drawBaseTerrain(canvas, size, tx);
    _drawSidewalksAndCurbs(canvas, tx);
    _drawMultiLaneRoadsAndFillets(canvas, tx);
    _drawLaneMarkingsAndCrosswalks(canvas, tx);
    _drawRoundabouts(canvas, tx);
    if (map.railway != null) {
      _drawRailwayInfrastructure(canvas, tx, map.railway!);
    }
    _drawArchitecturalLandmarks(canvas, tx);
    _drawStreetSideFoliage(canvas, tx);
    _drawSidewalkStreetFurnitureAndPedestrians(canvas, tx);
    if (showMapLabels) {
      _drawRoadLabels(canvas, tx);
    }
    _drawScaleBarAndCompass(canvas, size, tx);

    canvas.restore();
  }

  void _drawBaseTerrain(Canvas canvas, Size size, MapViewportTransform tx) {
    // Ref Image 2 (Night): Cool architectural slate-blue concrete plazas (#7C93AE)
    // Ref Image 1 (Day): Warm sunlit sandstone/limestone stone plazas (#E8E2D5)
    final bgColor =
        isNightMode ? const Color(0xFF5D738E) : const Color(0xFFDAD3C5);
    canvas.drawRect(Offset.zero & size, Paint()..color = bgColor);

    final worldRect = tx.worldRectToScreen(
      Rect.fromLTWH(0, 0, map.worldWidthMeters, map.worldHeightMeters),
    );
    final terrainFill = isNightMode
        ? const Color(0xFF7B93AF)
        : const Color(0xFFEBE5D8);
    canvas.drawRect(worldRect, Paint()..color = terrainFill);

    // Crisp tiled architectural concrete slab grid (matches Ref Image 2 sidewalks!)
    final gridPaint = Paint()
      ..color = isNightMode
          ? const Color(0xFF5E7693).withOpacity(0.55)
          : const Color(0xFFCFC6B4).withOpacity(0.65)
      ..strokeWidth = 0.7;

    const double tileStep = 6.0;
    for (double x = 0; x <= map.worldWidthMeters; x += tileStep) {
      final p1 = tx.worldToScreen(Offset(x, 0));
      final p2 = tx.worldToScreen(Offset(x, map.worldHeightMeters));
      canvas.drawLine(p1, p2, gridPaint);
    }
    for (double y = 0; y <= map.worldHeightMeters; y += tileStep) {
      final p1 = tx.worldToScreen(Offset(0, y));
      final p2 = tx.worldToScreen(Offset(map.worldWidthMeters, y));
      canvas.drawLine(p1, p2, gridPaint);
    }
  }

  /// Renders crisp tiled pedestrian sidewalks & bright stone curbs along every road corridor
  /// (DITTO Reference Image 2 cool slate-blue tiles in Night Mode, Reference Image 1 warm stone in Day Mode).
  void _drawSidewalksAndCurbs(Canvas canvas, MapViewportTransform tx) {
    final sidewalkBaseColor =
        isNightMode ? const Color(0xFF8CA3BE) : const Color(0xFFF3EEE3);
    final curbColor =
        isNightMode ? const Color(0xFFB3C6DB) : const Color(0xFFD6CEBE);
    final tileLineColor = isNightMode
        ? const Color(0xFF6B839F).withOpacity(0.75)
        : const Color(0xFFD4CBB8).withOpacity(0.85);

    for (final r in map.roads) {
      final p1 = tx.worldToScreen(r.start);
      final p2 = tx.worldToScreen(r.end);
      final sidewalkWidthPx = tx.metersToPx(r.widthMeters + 10.0);

      // Outer raised curb highlight
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = curbColor
          ..strokeWidth = sidewalkWidthPx + 2.6
          ..strokeCap = StrokeCap.square,
      );
      // Raised sidewalk slab
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = sidewalkBaseColor
          ..strokeWidth = sidewalkWidthPx
          ..strokeCap = StrokeCap.square,
      );

      // Crisp tiled paving joints along sidewalk edges
      final horizontal = (r.end.dy - r.start.dy).abs() < 1.0;
      const double tileStep = 4.0;
      final tilePaint = Paint()
        ..color = tileLineColor
        ..strokeWidth = 0.75;

      if (horizontal) {
        final halfW = (r.widthMeters + 10.0) * 0.5;
        final innerHalfW = r.widthMeters * 0.5 + 0.5;
        for (double x = r.start.dx; x <= r.end.dx; x += tileStep) {
          canvas.drawLine(
            tx.worldToScreen(Offset(x, r.start.dy - halfW)),
            tx.worldToScreen(Offset(x, r.start.dy - innerHalfW)),
            tilePaint,
          );
          canvas.drawLine(
            tx.worldToScreen(Offset(x, r.start.dy + innerHalfW)),
            tx.worldToScreen(Offset(x, r.start.dy + halfW)),
            tilePaint,
          );
        }
      } else {
        final halfW = (r.widthMeters + 10.0) * 0.5;
        final innerHalfW = r.widthMeters * 0.5 + 0.5;
        for (double y = r.start.dy; y <= r.end.dy; y += tileStep) {
          canvas.drawLine(
            tx.worldToScreen(Offset(r.start.dx - halfW, y)),
            tx.worldToScreen(Offset(r.start.dx - innerHalfW, y)),
            tilePaint,
          );
          canvas.drawLine(
            tx.worldToScreen(Offset(r.start.dx + innerHalfW, y)),
            tx.worldToScreen(Offset(r.start.dx + halfW, y)),
            tilePaint,
          );
        }
      }
    }
  }

  /// Renders multi-lane asphalt roads with paved shoulders and smooth curved
  /// intersection corner fillets (DITTO Reference Image 2 navy-charcoal tarmac & Ref Image 1 sunlit tarmac).
  void _drawMultiLaneRoadsAndFillets(Canvas canvas, MapViewportTransform tx) {
    final shoulderColor =
        isNightMode ? const Color(0xFF475C75) : const Color(0xFFA6AEB8);
    final asphaltColor =
        isNightMode ? const Color(0xFF131F30) : const Color(0xFF7D8690);
    final innerDeckColor =
        isNightMode ? const Color(0xFF1C2C42) : const Color(0xFF8E97A1);
    final edgeLineColor = isNightMode
        ? const Color(0xFFE2E8F0).withOpacity(0.58)
        : Colors.white.withOpacity(0.85);

    // 1. Road shoulders & asphalt base
    for (final r in map.roads) {
      final p1 = tx.worldToScreen(r.start);
      final p2 = tx.worldToScreen(r.end);
      final roadW = tx.metersToPx(r.widthMeters);

      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = shoulderColor
          ..strokeWidth = roadW + tx.metersToPx(2.0)
          ..strokeCap = StrokeCap.square,
      );
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = asphaltColor
          ..strokeWidth = roadW
          ..strokeCap = StrokeCap.square,
      );
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = innerDeckColor
          ..strokeWidth = roadW * 0.84
          ..strokeCap = StrokeCap.square,
      );
    }

    // 2. Smooth curved intersection corner fillets & junction asphalt plazas (4-way chowk!)
    const double filletRadiusM = 8.0;
    final double halfRoadM =
        (map.roads.isNotEmpty ? map.roads.first.widthMeters * 0.5 : 14.0);
    for (final j in map.intersections) {
      final c = j.center;
      final flareM = halfRoadM + filletRadiusM;
      final padRect = tx.worldRectToScreen(
        Rect.fromCenter(center: c, width: flareM * 2, height: flareM * 2),
      );
      canvas.drawRect(padRect, Paint()..color = asphaltColor);
      // Subtle smooth light reflection at center of intersection
      canvas.drawCircle(
        tx.worldToScreen(c),
        tx.metersToPx(14.0),
        Paint()
          ..shader = RadialGradient(
            colors: [
              innerDeckColor.withOpacity(0.75),
              asphaltColor.withOpacity(0.0),
            ],
          ).createShader(
            Rect.fromCircle(
              center: tx.worldToScreen(c),
              radius: tx.metersToPx(14.0),
            ),
          ),
      );

      // Carve all 4 curved sidewalk corner quadrants back over the flared pad!
      final sidewalkFill =
          isNightMode ? const Color(0xFF8CA3BE) : const Color(0xFFF3EEE3);
      final curbStroke =
          isNightMode ? const Color(0xFFCBD9E8) : const Color(0xFFD1C9B8);
      final corners = [
        (Offset(c.dx - flareM, c.dy - flareM), 0.0), // NW corner
        (Offset(c.dx + flareM, c.dy - flareM), math.pi / 2), // NE corner
        (Offset(c.dx + flareM, c.dy + flareM), math.pi), // SE corner
        (Offset(c.dx - flareM, c.dy + flareM), -math.pi / 2), // SW corner
      ];
      final rPx = tx.metersToPx(filletRadiusM);
      for (final (cornerWorld, startAngle) in corners) {
        final cornerPx = tx.worldToScreen(cornerWorld);
        final arcRect = Rect.fromCircle(center: cornerPx, radius: rPx);
        final path = Path()
          ..moveTo(cornerPx.dx, cornerPx.dy)
          ..arcTo(arcRect, startAngle, math.pi / 2, false)
          ..close();
        canvas.drawPath(path, Paint()..color = sidewalkFill);
        canvas.drawArc(
          arcRect,
          startAngle,
          math.pi / 2,
          false,
          Paint()
            ..color = curbStroke
            ..style = PaintingStyle.stroke
            ..strokeWidth = (2.0 * zoomLevel).clamp(1.4, 3.4).toDouble(),
        );
      }
    }

    // 3. Subtle white edge lines along road corridors (excluding intersection boxes)
    final edgePaint = Paint()
      ..color = edgeLineColor
      ..strokeWidth = (1.0 * zoomLevel).clamp(0.8, 1.8).toDouble();

    for (final r in map.roads) {
      final horizontal = (r.end.dy - r.start.dy).abs() < 1.0;
      final halfW = r.widthMeters * 0.5 - 1.1;
      if (horizontal) {
        _drawSegmentedLineAvoidingJunctions(
          canvas,
          tx,
          isHorizontal: true,
          fixedCoord: r.start.dy - halfW,
          startCoord: r.start.dx,
          endCoord: r.end.dx,
          axisCoord: r.start.dy,
          clearanceM: 19.5,
          paint: edgePaint,
        );
        _drawSegmentedLineAvoidingJunctions(
          canvas,
          tx,
          isHorizontal: true,
          fixedCoord: r.start.dy + halfW,
          startCoord: r.start.dx,
          endCoord: r.end.dx,
          axisCoord: r.start.dy,
          clearanceM: 19.5,
          paint: edgePaint,
        );
      } else {
        _drawSegmentedLineAvoidingJunctions(
          canvas,
          tx,
          isHorizontal: false,
          fixedCoord: r.start.dx - halfW,
          startCoord: r.start.dy,
          endCoord: r.end.dy,
          axisCoord: r.start.dx,
          clearanceM: 19.5,
          paint: edgePaint,
        );
        _drawSegmentedLineAvoidingJunctions(
          canvas,
          tx,
          isHorizontal: false,
          fixedCoord: r.start.dx + halfW,
          startCoord: r.start.dy,
          endCoord: r.end.dy,
          axisCoord: r.start.dx,
          clearanceM: 19.5,
          paint: edgePaint,
        );
      }
    }
  }

  /// Draws solid double-yellow centerlines, white dashed lane dividers, stop bars,
  /// painted turn arrows, and crisp high-contrast zebra crosswalks.
  void _drawLaneMarkingsAndCrosswalks(Canvas canvas, MapViewportTransform tx) {
    // Glowing yellow in night mode (matching Reference Image 2)
    final doubleYellowColor =
        isNightMode ? const Color(0xFFFACC15) : const Color(0xFFEAB308);
    final yellowPaint = Paint()
      ..color = doubleYellowColor.withOpacity(isNightMode ? 0.92 : 0.90)
      ..strokeWidth = (1.15 * zoomLevel).clamp(0.9, 2.2).toDouble();

    final laneDashPaint = Paint()
      ..color = Colors.white.withOpacity(isNightMode ? 0.55 : 0.78)
      ..strokeWidth = (1.0 * zoomLevel).clamp(0.8, 1.8).toDouble();

    for (final r in map.roads) {
      final horizontal = (r.end.dy - r.start.dy).abs() < 1.0;
      const double sep = 0.85; // half-separation between double-yellow lines (m)
      const double subLane = 6.2; // dashed lane divider offset (m)

      if (horizontal) {
        if (r.widthMeters < 22.0) {
          // Outer Alternative Bypass Road: distinct dashed yellow centerline!
          _drawDashedLineAvoidingJunctions(
            canvas,
            tx,
            isHorizontal: true,
            fixedCoord: r.start.dy,
            startCoord: r.start.dx,
            endCoord: r.end.dx,
            axisCoord: r.start.dy,
            clearanceM: 12.0,
            paint: yellowPaint,
          );
        } else {
          // Main Arterial: Double yellow solid centerline
          _drawSegmentedLineAvoidingJunctions(
            canvas,
            tx,
            isHorizontal: true,
            fixedCoord: r.start.dy - sep,
            startCoord: r.start.dx,
            endCoord: r.end.dx,
            axisCoord: r.start.dy,
            clearanceM: 19.0,
            paint: yellowPaint,
          );
          _drawSegmentedLineAvoidingJunctions(
            canvas,
            tx,
            isHorizontal: true,
            fixedCoord: r.start.dy + sep,
            startCoord: r.start.dx,
            endCoord: r.end.dx,
            axisCoord: r.start.dy,
            clearanceM: 19.0,
            paint: yellowPaint,
          );
          if (isNightMode) {
            _drawSegmentedLineAvoidingJunctions(
              canvas,
              tx,
              isHorizontal: true,
              fixedCoord: r.start.dy,
              startCoord: r.start.dx,
              endCoord: r.end.dx,
              axisCoord: r.start.dy,
              clearanceM: 19.0,
              paint: Paint()
                ..color = const Color(0xFFFACC15).withOpacity(0.14)
                ..strokeWidth = (4.5 * zoomLevel).clamp(3.0, 7.0).toDouble(),
            );
          }
          // Dashed white multi-lane dividers
          _drawDashedLineAvoidingJunctions(
            canvas,
            tx,
            isHorizontal: true,
            fixedCoord: r.start.dy - subLane,
            startCoord: r.start.dx,
            endCoord: r.end.dx,
            axisCoord: r.start.dy,
            clearanceM: 21.0,
            paint: laneDashPaint,
          );
          _drawDashedLineAvoidingJunctions(
            canvas,
            tx,
            isHorizontal: true,
            fixedCoord: r.start.dy + subLane,
            startCoord: r.start.dx,
            endCoord: r.end.dx,
            axisCoord: r.start.dy,
            clearanceM: 21.0,
            paint: laneDashPaint,
          );
        }
      } else {
        if (r.widthMeters < 22.0) {
          // Outer Alternative Bypass Road: distinct dashed yellow centerline!
          _drawDashedLineAvoidingJunctions(
            canvas,
            tx,
            isHorizontal: false,
            fixedCoord: r.start.dx,
            startCoord: r.start.dy,
            endCoord: r.end.dy,
            axisCoord: r.start.dx,
            clearanceM: 12.0,
            paint: yellowPaint,
          );
        } else {
          // Main Arterial: Double yellow solid centerline
          _drawSegmentedLineAvoidingJunctions(
            canvas,
            tx,
            isHorizontal: false,
            fixedCoord: r.start.dx - sep,
            startCoord: r.start.dy,
            endCoord: r.end.dy,
            axisCoord: r.start.dx,
            clearanceM: 19.0,
            paint: yellowPaint,
          );
          _drawSegmentedLineAvoidingJunctions(
            canvas,
            tx,
            isHorizontal: false,
            fixedCoord: r.start.dx + sep,
            startCoord: r.start.dy,
            endCoord: r.end.dy,
            axisCoord: r.start.dx,
            clearanceM: 19.0,
            paint: yellowPaint,
          );
          if (isNightMode) {
            _drawSegmentedLineAvoidingJunctions(
              canvas,
              tx,
              isHorizontal: false,
              fixedCoord: r.start.dx,
              startCoord: r.start.dy,
              endCoord: r.end.dy,
              axisCoord: r.start.dx,
              clearanceM: 19.0,
              paint: Paint()
                ..color = const Color(0xFFFACC15).withOpacity(0.14)
                ..strokeWidth = (4.5 * zoomLevel).clamp(3.0, 7.0).toDouble(),
            );
          }
          // Dashed white multi-lane dividers
          _drawDashedLineAvoidingJunctions(
            canvas,
            tx,
            isHorizontal: false,
            fixedCoord: r.start.dx - subLane,
            startCoord: r.start.dy,
            endCoord: r.end.dy,
            axisCoord: r.start.dx,
            clearanceM: 21.0,
            paint: laneDashPaint,
          );
          _drawDashedLineAvoidingJunctions(
            canvas,
            tx,
            isHorizontal: false,
            fixedCoord: r.start.dx + subLane,
            startCoord: r.start.dy,
            endCoord: r.end.dy,
            axisCoord: r.start.dx,
            clearanceM: 21.0,
            paint: laneDashPaint,
          );
        }
      }
    }

    // Crisp high-contrast zebra crosswalks & full-width stop bars (DITTO Reference Image 2!)
    final zebraPaint = Paint()
      ..color = Colors.white.withOpacity(isNightMode ? 0.94 : 0.96)
      ..strokeCap = StrokeCap.butt;
    final stopBarPaint = Paint()
      ..color = Colors.white.withOpacity(isNightMode ? 0.94 : 0.96)
      ..strokeWidth = (2.6 * zoomLevel).clamp(1.6, 5.2).toDouble();

    for (final j in map.intersections) {
      final c = j.center;
      final stripeW = tx.metersToPx(1.25).clamp(1.3, 5.0).toDouble();
      zebraPaint.strokeWidth = stripeW;

      // Dense crisp zebra stripes spanning curb-to-curb on all 4 arms
      for (double offset = -11.0; offset <= 11.0; offset += 2.2) {
        // North & South crosswalks
        canvas.drawLine(
          tx.worldToScreen(Offset(c.dx + offset, c.dy - 20.5)),
          tx.worldToScreen(Offset(c.dx + offset, c.dy - 14.5)),
          zebraPaint,
        );
        canvas.drawLine(
          tx.worldToScreen(Offset(c.dx + offset, c.dy + 14.5)),
          tx.worldToScreen(Offset(c.dx + offset, c.dy + 20.5)),
          zebraPaint,
        );
        // West & East crosswalks
        canvas.drawLine(
          tx.worldToScreen(Offset(c.dx - 20.5, c.dy + offset)),
          tx.worldToScreen(Offset(c.dx - 14.5, c.dy + offset)),
          zebraPaint,
        );
        canvas.drawLine(
          tx.worldToScreen(Offset(c.dx + 14.5, c.dy + offset)),
          tx.worldToScreen(Offset(c.dx + 20.5, c.dy + offset)),
          zebraPaint,
        );
      }

      // Bold solid white stop bars spanning full width behind each crosswalk
      canvas.drawLine(
        tx.worldToScreen(Offset(c.dx - 12.2, c.dy - 22.0)),
        tx.worldToScreen(Offset(c.dx + 12.2, c.dy - 22.0)),
        stopBarPaint,
      );
      canvas.drawLine(
        tx.worldToScreen(Offset(c.dx - 12.2, c.dy + 22.0)),
        tx.worldToScreen(Offset(c.dx + 12.2, c.dy + 22.0)),
        stopBarPaint,
      );
      canvas.drawLine(
        tx.worldToScreen(Offset(c.dx - 22.0, c.dy - 12.2)),
        tx.worldToScreen(Offset(c.dx - 22.0, c.dy + 12.2)),
        stopBarPaint,
      );
      canvas.drawLine(
        tx.worldToScreen(Offset(c.dx + 22.0, c.dy - 12.2)),
        tx.worldToScreen(Offset(c.dx + 22.0, c.dy + 12.2)),
        stopBarPaint,
      );

      // Painted straight + left/right directional lane arrows at all 4 approaches
      _drawLaneArrow(canvas, tx, Offset(c.dx - 28.5, c.dy + 6.2), 0.0, showTurns: true);
      _drawLaneArrow(canvas, tx, Offset(c.dx + 28.5, c.dy - 6.2), math.pi, showTurns: true);
      _drawLaneArrow(canvas, tx, Offset(c.dx - 6.2, c.dy - 28.5), math.pi / 2, showTurns: true);
      _drawLaneArrow(canvas, tx, Offset(c.dx + 6.2, c.dy + 28.5), -math.pi / 2, showTurns: true);
    }

    // Crisp NORTH / SOUTH / EAST / WEST directional markers at road ends (off-lane!)
    if (map.id == 'smart_traffic_intersection') {
      final pillBg =
          (isNightMode ? const Color(0xFF0F172A) : Colors.white).withOpacity(0.88);
      final pillFg =
          isNightMode ? const Color(0xFFE2E8F0) : const Color(0xFF0F172A);
      final pillBorder =
          isNightMode ? const Color(0xFF38BDF8).withOpacity(0.55) : const Color(0xFF94A3B8);
      _drawPillText(canvas, 'NORTH', tx.worldToScreen(const Offset(120, 8.5)),
          bg: pillBg, fg: pillFg, borderColor: pillBorder, fontSize: 7.8, bold: true);
      _drawPillText(canvas, 'SOUTH', tx.worldToScreen(const Offset(120, 161.5)),
          bg: pillBg, fg: pillFg, borderColor: pillBorder, fontSize: 7.8, bold: true);
      _drawPillText(canvas, 'WEST', tx.worldToScreen(const Offset(12.5, 85)),
          bg: pillBg, fg: pillFg, borderColor: pillBorder, fontSize: 7.8, bold: true);
      _drawPillText(canvas, 'EAST', tx.worldToScreen(const Offset(227.5, 85)),
          bg: pillBg, fg: pillFg, borderColor: pillBorder, fontSize: 7.8, bold: true);

      // Dedicated side-by-side safe parking bays at NW Police Thana & SE Rescue 1122 Hospital
      _drawStationParkingBay(
        canvas,
        tx,
        centerWorld: const Offset(98.5, 44.0),
        color: const Color(0xFF3B82F6),
      );
      _drawStationParkingBay(
        canvas,
        tx,
        centerWorld: const Offset(98.5, 56.0),
        color: const Color(0xFF93C5FD),
      );
      _drawStationParkingBay(
        canvas,
        tx,
        centerWorld: const Offset(141.5, 114.0),
        color: const Color(0xFFFCA5A5),
      );
      _drawStationParkingBay(
        canvas,
        tx,
        centerWorld: const Offset(141.5, 126.0),
        color: const Color(0xFFEF4444),
      );
    } else if (map.id == 'four_way_v2v_chowk') {
      final pillBg =
          (isNightMode ? const Color(0xFF0F172A) : Colors.white).withOpacity(0.90);
      final pillFg =
          isNightMode ? const Color(0xFFE2E8F0) : const Color(0xFF0F172A);
      final pillBorder =
          isNightMode ? const Color(0xFF38BDF8).withOpacity(0.55) : const Color(0xFF94A3B8);
      _drawPillText(canvas, 'NORTH ALT ROUTE', tx.worldToScreen(const Offset(120, 10.5)),
          bg: pillBg, fg: const Color(0xFF047857), borderColor: const Color(0xFF6EE7B7), fontSize: 7.4, bold: true);
      _drawPillText(canvas, 'SOUTH ALT ROUTE', tx.worldToScreen(const Offset(120, 160.5)),
          bg: pillBg, fg: const Color(0xFF047857), borderColor: const Color(0xFF6EE7B7), fontSize: 7.4, bold: true);
      _drawPillText(canvas, 'WEST', tx.worldToScreen(const Offset(12.5, 85)),
          bg: pillBg, fg: pillFg, borderColor: pillBorder, fontSize: 7.4, bold: true);
      _drawPillText(canvas, 'EAST', tx.worldToScreen(const Offset(227.5, 85)),
          bg: pillBg, fg: pillFg, borderColor: pillBorder, fontSize: 7.4, bold: true);

      // Station parking bays for Police Station (NW) and Rescue 1122 (SE)
      _drawStationParkingBay(
        canvas,
        tx,
        centerWorld: const Offset(98.5, 44.0),
        color: const Color(0xFF3B82F6),
      );
      _drawStationParkingBay(
        canvas,
        tx,
        centerWorld: const Offset(141.5, 126.0),
        color: const Color(0xFFEF4444),
      );
    }
  }

  void _drawStationParkingBay(
    Canvas canvas,
    MapViewportTransform tx, {
    required Offset centerWorld,
    required Color color,
  }) {
    final rect = tx.worldRectToScreen(
      Rect.fromCenter(center: centerWorld, width: 10.0, height: 6.2),
    );
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(3));
    canvas.drawRRect(
      rr,
      Paint()
        ..color = (isNightMode ? const Color(0xFF1E293B) : const Color(0xFF94A3B8))
            .withOpacity(0.55),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..color = color.withOpacity(0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  void _drawLaneArrow(
    Canvas canvas,
    MapViewportTransform tx,
    Offset worldPos,
    double angleRad, {
    bool showTurns = false,
  }) {
    final p = tx.worldToScreen(worldPos);
    final len = tx.metersToPx(4.8).clamp(3.6, 11.5).toDouble();
    final paint = Paint()
      ..color = Colors.white.withOpacity(isNightMode ? 0.45 : 0.65)
      ..strokeWidth = (1.15 * zoomLevel).clamp(0.9, 2.0).toDouble()
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.save();
    canvas.translate(p.dx, p.dy);
    canvas.rotate(angleRad);
    // Straight arrow
    canvas.drawLine(Offset(-len * 0.5, 0), Offset(len * 0.5, 0), paint);
    canvas.drawLine(
      Offset(len * 0.14, -len * 0.30),
      Offset(len * 0.5, 0),
      paint,
    );
    canvas.drawLine(
      Offset(len * 0.14, len * 0.30),
      Offset(len * 0.5, 0),
      paint,
    );
    if (showTurns) {
      // Subtle left & right turn branch ticks
      canvas.drawLine(Offset(-len * 0.1, 0), Offset(len * 0.16, -len * 0.44), paint);
      canvas.drawLine(Offset(-len * 0.1, 0), Offset(len * 0.16, len * 0.44), paint);
    }
    canvas.restore();
  }

  /// Draws circular roundabout island with curb, lane ring, and greenery where configured.
  void _drawRoundabouts(Canvas canvas, MapViewportTransform tx) {
    for (final j in map.intersections) {
      if (!j.hasRoundabout) continue;
      final c = tx.worldToScreen(j.center);
      final ringR = tx.metersToPx(13.2);
      final islandR = tx.metersToPx(6.2);

      // Dashed circular yield lane ring
      canvas.drawCircle(
        c,
        ringR,
        Paint()
          ..color = Colors.white.withOpacity(isNightMode ? 0.42 : 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (1.3 * zoomLevel).clamp(1.0, 2.2).toDouble(),
      );

      // Raised stone curb
      canvas.drawCircle(
        c,
        islandR + 2.0,
        Paint()
          ..color =
              isNightMode ? const Color(0xFF94A3B8) : const Color(0xFFD6CEBE),
      );
      // Central manicured island
      canvas.drawCircle(
        c,
        islandR,
        Paint()
          ..color =
              isNightMode ? const Color(0xFF064E3B) : const Color(0xFF22C55E),
      );
      // Organic foliage crown at center of circle
      _drawRealisticTreeCanopy(canvas, c, islandR * 0.58);
      if (isNightMode) {
        canvas.drawCircle(
          c,
          islandR + 2.0,
          Paint()
            ..color = const Color(0xFF38BDF8).withOpacity(0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
      }
    }
  }

  /// Renders Pakistan Railways ML-1 ballast, wooden sleepers, steel rails,
  /// level-crossing barriers, and Sahiwal Railway Station platforms.
  void _drawRailwayInfrastructure(
    Canvas canvas,
    MapViewportTransform tx,
    SimRailwayTrack rail,
  ) {
    final p1 = tx.worldToScreen(rail.start);
    final p2 = tx.worldToScreen(rail.end);
    final ballastW = tx.metersToPx(11.5);
    final railGap = tx.metersToPx(2.3);

    // Ballast bed
    canvas.drawLine(
      p1,
      p2,
      Paint()
        ..color =
            isNightMode ? const Color(0xFF1E293B) : const Color(0xFFCBD5E1)
        ..strokeWidth = ballastW,
    );

    // Sleepers
    final sleeperPaint = Paint()
      ..color =
          isNightMode ? const Color(0xFF475569) : const Color(0xFF78716C)
      ..strokeWidth = (1.6 * zoomLevel).clamp(1.1, 3.0).toDouble();
    final sleeperHalf = tx.metersToPx(3.7);
    for (double x = rail.start.dx; x <= rail.end.dx; x += 3.6) {
      final pt = tx.worldToScreen(Offset(x, rail.start.dy));
      canvas.drawLine(
        Offset(pt.dx, pt.dy - sleeperHalf),
        Offset(pt.dx, pt.dy + sleeperHalf),
        sleeperPaint,
      );
    }

    // Dual steel rails
    final steelPaint = Paint()
      ..color =
          isNightMode ? const Color(0xFF94A3B8) : const Color(0xFF334155)
      ..strokeWidth = (1.8 * zoomLevel).clamp(1.2, 2.8).toDouble();
    canvas.drawLine(
      Offset(p1.dx, p1.dy - railGap),
      Offset(p2.dx, p2.dy - railGap),
      steelPaint,
    );
    canvas.drawLine(
      Offset(p1.dx, p1.dy + railGap),
      Offset(p2.dx, p2.dy + railGap),
      steelPaint,
    );

    // Yellow-black warning strips at level crossings
    for (final crossing in rail.levelCrossings) {
      final cp = tx.worldToScreen(crossing);
      final gateW = tx.metersToPx(26.0);
      final barPaint = Paint()
        ..color = const Color(0xFFF59E0B)
        ..strokeWidth = (2.4 * zoomLevel).clamp(1.6, 3.8).toDouble();
      canvas.drawLine(
        Offset(cp.dx - gateW * 0.5, cp.dy - tx.metersToPx(6.2)),
        Offset(cp.dx + gateW * 0.5, cp.dy - tx.metersToPx(6.2)),
        barPaint,
      );
      canvas.drawLine(
        Offset(cp.dx - gateW * 0.5, cp.dy + tx.metersToPx(6.2)),
        Offset(cp.dx + gateW * 0.5, cp.dy + tx.metersToPx(6.2)),
        barPaint,
      );
    }
  }

  /// Draws top-down architectural buildings, 3D drop shadows, rooftop details,
  /// DHQ Hospital helipad, Police Lines compound, and lush multi-layered Jinnah Park.
  void _drawArchitecturalLandmarks(Canvas canvas, MapViewportTransform tx) {
    for (final lm in map.landmarks) {
      final r = tx.worldRectToScreen(lm.boundsMeters);
      final rr = RRect.fromRectAndRadius(r, const Radius.circular(6));

      if (lm.kind == 'park') {
        _drawLushParkLandmark(canvas, r, rr, lm);
        continue;
      }

      // 3D top-down architectural drop shadow
      final shadowOffset = Offset(
        (3.5 * zoomLevel).clamp(2.5, 6.0).toDouble(),
        (4.5 * zoomLevel).clamp(3.0, 7.5).toDouble(),
      );
      canvas.drawRRect(
        rr.shift(shadowOffset),
        Paint()
          ..color = Colors.black.withOpacity(isNightMode ? 0.50 : 0.16),
      );

      // Category-specific architectural roof styling
      Color roofFill;
      Color roofInner;
      Color roofBorder;
      if (lm.kind == 'police_hq') {
        roofFill =
            isNightMode ? const Color(0xFF172554) : const Color(0xFFDCEAFE);
        roofInner =
            isNightMode ? const Color(0xFF1E3A8A) : const Color(0xFFEFF6FF);
        roofBorder =
            isNightMode ? const Color(0xFF3B82F6) : const Color(0xFF60A5FA);
      } else if (lm.kind == 'hospital') {
        roofFill =
            isNightMode ? const Color(0xFF2B141D) : const Color(0xFFFEF2F2);
        roofInner =
            isNightMode ? const Color(0xFF3F1D2B) : const Color(0xFFFFFFFF);
        roofBorder =
            isNightMode ? const Color(0xFFF43F5E) : const Color(0xFFFCA5A5);
      } else if (lm.kind == 'railway') {
        roofFill =
            isNightMode ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);
        roofInner =
            isNightMode ? const Color(0xFF283548) : const Color(0xFFFFFFFF);
        roofBorder =
            isNightMode ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
      } else {
        roofFill =
            isNightMode ? const Color(0xFF162033) : const Color(0xFFF2F5F9);
        roofInner =
            isNightMode ? const Color(0xFF1E2B42) : const Color(0xFFFFFFFF);
        roofBorder =
            isNightMode ? const Color(0xFF334155) : const Color(0xFFCBD5E1);
      }

      canvas.drawRRect(rr, Paint()..color = roofFill);

      // Inner recessed rooftop terrace / skylight deck
      final inset = (r.shortestSide * 0.11).clamp(2.5, 9.0).toDouble();
      final innerRect = r.deflate(inset);
      if (innerRect.width > 8 && innerRect.height > 8) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(innerRect, const Radius.circular(4)),
          Paint()..color = roofInner,
        );
      }

      // Architectural glass-and-steel rooftop mullions (DITTO Reference Image 2!)
      if (lm.kind == 'building' && r.width > 34) {
        final mullionPaint = Paint()
          ..color = isNightMode
              ? const Color(0xFF475569).withOpacity(0.55)
              : const Color(0xFFCBD5E1).withOpacity(0.85)
          ..strokeWidth = 1.0;
        final cols = 6;
        for (int cIdx = 1; cIdx < cols; cIdx++) {
          final gx = innerRect.left + (innerRect.width * cIdx / cols);
          canvas.drawLine(
            Offset(gx, innerRect.top),
            Offset(gx, innerRect.bottom),
            mullionPaint,
          );
        }
        canvas.drawLine(
          Offset(innerRect.left, innerRect.center.dy),
          Offset(innerRect.right, innerRect.center.dy),
          mullionPaint,
        );
        // Subtle warm architectural glass reflection rim in Night Mode
        if (isNightMode) {
          canvas.drawRRect(
            rr,
            Paint()
              ..color = const Color(0xFFF59E0B).withOpacity(0.22)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6,
          );
        }
      }

      // Hospital Helipad 'H' & Medical Cross
      if (lm.kind == 'hospital') {
        final padR = (r.shortestSide * 0.24).clamp(6.0, 16.0).toDouble();
        final padCenter = Offset(r.right - padR - 6, r.top + padR + 5);
        canvas.drawCircle(
          padCenter,
          padR,
          Paint()
            ..color = isNightMode
                ? const Color(0xFF450A0A)
                : const Color(0xFFFEE2E2),
        );
        canvas.drawCircle(
          padCenter,
          padR,
          Paint()
            ..color = const Color(0xFFEF4444)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        _drawText(
          canvas,
          'H',
          padCenter,
          color: const Color(0xFFEF4444),
          fontSize: (padR * 0.95).clamp(7.0, 12.0).toDouble(),
          bold: true,
        );
        // Red medical cross left side
        final crossC = Offset(r.left + padR + 6, r.top + padR + 5);
        final crossPaint = Paint()
          ..color = const Color(0xFFEF4444)
          ..strokeWidth = (2.2 * zoomLevel).clamp(1.8, 3.6).toDouble();
        final cr = (padR * 0.48).clamp(3.0, 7.0).toDouble();
        canvas.drawLine(
          Offset(crossC.dx - cr, crossC.dy),
          Offset(crossC.dx + cr, crossC.dy),
          crossPaint,
        );
        canvas.drawLine(
          Offset(crossC.dx, crossC.dy - cr),
          Offset(crossC.dx, crossC.dy + cr),
          crossPaint,
        );
      }

      // Police HQ Radar Emblem
      if (lm.kind == 'police_hq') {
        final radR = (r.shortestSide * 0.22).clamp(5.5, 14.0).toDouble();
        final radC = Offset(r.right - radR - 6, r.top + radR + 5);
        canvas.drawCircle(
          radC,
          radR,
          Paint()
            ..color = const Color(0xFF3B82F6).withOpacity(0.18),
        );
        canvas.drawCircle(
          radC,
          radR,
          Paint()
            ..color = const Color(0xFF3B82F6)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3,
        );
        canvas.drawCircle(
          radC,
          radR * 0.35,
          Paint()..color = const Color(0xFF60A5FA),
        );
      }

      // Crisp roof outline
      canvas.drawRRect(
        rr,
        Paint()
          ..color = roofBorder
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25,
      );

      // Show static landmark names on non-Smart-Traffic maps (Smart Traffic draws live message boards inside buildings!)
      if (map.id != 'smart_traffic_intersection' &&
          (showMapLabels || zoomLevel <= 1.35)) {
        final titleFont = (8.6 * zoomLevel).clamp(7.0, 11.5).toDouble();
        final showSub =
            zoomLevel >= 1.25 && r.height > 46 && lm.kind != 'railway';
        final labelCenter = lm.kind == 'hospital' || lm.kind == 'police_hq'
            ? Offset(
                r.center.dx,
                r.bottom - (showSub ? titleFont * 2.1 + 5 : titleFont + 5),
              )
            : Offset(
                r.center.dx,
                showSub ? r.center.dy - titleFont * 0.55 : r.center.dy,
              );
        _drawText(
          canvas,
          lm.name,
          labelCenter,
          color:
              isNightMode ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B),
          fontSize: titleFont,
          bold: true,
          maxWidth: math.max(r.width - 10, 24),
        );
        if (showSub) {
          _drawText(
            canvas,
            lm.subtitle,
            Offset(labelCenter.dx, labelCenter.dy + titleFont + 2.5),
            color: isNightMode
                ? const Color(0xFF94A3B8)
                : const Color(0xFF64748B),
            fontSize: (titleFont * 0.78).clamp(6.2, 9.2).toDouble(),
            maxWidth: math.max(r.width - 10, 24),
          );
        }
      }
    }
  }

  /// Lush multi-layered green park with walking paths, reflection pond, and rich foliage
  /// (directly inspired by Reference Image 1's top-down botanical detail).
  void _drawLushParkLandmark(
    Canvas canvas,
    Rect r,
    RRect rr,
    SimLandmark lm,
  ) {
    final meadowColor =
        isNightMode ? const Color(0xFF07261C) : const Color(0xFFBBF7D0);
    final meadowInner =
        isNightMode ? const Color(0xFF0A3325) : const Color(0xFF86EFAC);
    final borderColor =
        isNightMode ? const Color(0xFF15803D) : const Color(0xFF4ADE80);

    canvas.drawRRect(rr, Paint()..color = meadowColor);
    canvas.drawRRect(
      RRect.fromRectAndRadius(r.deflate(3.5), const Radius.circular(5)),
      Paint()..color = meadowInner.withOpacity(0.55),
    );

    // Winding pedestrian walking paths
    final pathPaint = Paint()
      ..color = isNightMode
          ? const Color(0xFF334155).withOpacity(0.70)
          : const Color(0xFFF5EFE6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (3.4 * zoomLevel).clamp(2.2, 6.0).toDouble()
      ..strokeCap = StrokeCap.round;

    final walkPath = Path()
      ..moveTo(r.left + 8, r.center.dy)
      ..quadraticBezierTo(
          r.center.dx, r.top + r.height * 0.25, r.right - 8, r.center.dy);
    canvas.drawPath(walkPath, pathPaint);
    canvas.drawLine(
      Offset(r.center.dx, r.top + 6),
      Offset(r.center.dx, r.bottom - 6),
      pathPaint,
    );

    // Serene central oval reflection pond
    final pondRect = Rect.fromCenter(
      center: Offset(r.center.dx + r.width * 0.16, r.center.dy + r.height * 0.12),
      width: (r.width * 0.20).clamp(12.0, 42.0).toDouble(),
      height: (r.height * 0.26).clamp(8.0, 26.0).toDouble(),
    );
    canvas.drawOval(
      pondRect,
      Paint()
        ..color =
            isNightMode ? const Color(0xFF0C4A6E) : const Color(0xFF7DD3FC),
    );
    canvas.drawOval(
      pondRect,
      Paint()
        ..color =
            isNightMode ? const Color(0xFF38BDF8) : const Color(0xFF38BDF8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Multi-layered foliage tree clusters
    final treeRadius = (r.shortestSide * 0.13).clamp(4.5, 13.0).toDouble();
    final treePositions = [
      Offset(r.left + r.width * 0.14, r.top + r.height * 0.24),
      Offset(r.left + r.width * 0.24, r.top + r.height * 0.18),
      Offset(r.left + r.width * 0.16, r.bottom - r.height * 0.24),
      Offset(r.left + r.width * 0.30, r.bottom - r.height * 0.20),
      Offset(r.right - r.width * 0.15, r.top + r.height * 0.22),
      Offset(r.right - r.width * 0.26, r.top + r.height * 0.26),
      Offset(r.right - r.width * 0.14, r.bottom - r.height * 0.22),
      Offset(r.center.dx - r.width * 0.14, r.top + r.height * 0.24),
    ];
    for (int i = 0; i < treePositions.length; i++) {
      _drawRealisticTreeCanopy(
        canvas,
        treePositions[i],
        treeRadius * (i.isEven ? 1.05 : 0.88),
      );
    }

    canvas.drawRRect(
      rr,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Park name badge only when labels enabled or city-wide zoom
    if (showMapLabels || zoomLevel <= 1.35) {
      final fontSize = (8.8 * zoomLevel).clamp(7.4, 12.0).toDouble();
      _drawPillText(
        canvas,
        lm.name,
        Offset(r.center.dx, r.center.dy - 2),
        bg: (isNightMode ? const Color(0xFF064E3B) : Colors.white)
            .withOpacity(0.86),
        fg: isNightMode ? const Color(0xFFA7F3D0) : const Color(0xFF14532D),
        borderColor: borderColor.withOpacity(0.6),
        fontSize: fontSize,
        bold: true,
      );
    }
  }

  /// Renders an organic multi-lobe botanical tree canopy with ground drop shadow,
  /// clustered foliage leaves, and sunlit crown (matching Reference Image 1).
  void _drawRealisticTreeCanopy(Canvas canvas, Offset center, double radius) {
    // Soft offset ground drop shadow
    canvas.drawCircle(
      center + Offset(radius * 0.28, radius * 0.34),
      radius * 1.02,
      Paint()..color = Colors.black.withOpacity(isNightMode ? 0.42 : 0.16),
    );

    final darkLeaf =
        isNightMode ? const Color(0xFF064E3B) : const Color(0xFF15803D);
    final midLeaf =
        isNightMode ? const Color(0xFF047857) : const Color(0xFF16A34A);
    final brightLeaf =
        isNightMode ? const Color(0xFF059669) : const Color(0xFF22C55E);
    final highlightLeaf = isNightMode
        ? const Color(0xFF34D399).withOpacity(0.45)
        : const Color(0xFF86EFAC).withOpacity(0.70);

    // Organic multi-lobe leaf cluster silhouette (not a plain ball)
    final lobes = [
      (Offset(-radius * 0.34, -radius * 0.18), radius * 0.64, darkLeaf),
      (Offset(radius * 0.36, -radius * 0.14), radius * 0.62, darkLeaf),
      (Offset(0, radius * 0.34), radius * 0.64, darkLeaf),
      (Offset(-radius * 0.24, radius * 0.24), radius * 0.56, midLeaf),
      (Offset(radius * 0.24, radius * 0.20), radius * 0.55, midLeaf),
      (Offset(0, -radius * 0.32), radius * 0.60, midLeaf),
      (Offset(-radius * 0.14, -radius * 0.12), radius * 0.58, brightLeaf),
      (Offset(radius * 0.14, -radius * 0.16), radius * 0.46, brightLeaf),
      (Offset(-radius * 0.20, -radius * 0.24), radius * 0.28, highlightLeaf),
    ];
    for (final (off, r, col) in lobes) {
      canvas.drawCircle(center + off, r, Paint()..color = col);
    }
  }

  /// Adds curated avenue trees in crisp square sidewalk planters around every intersection's
  /// 4 spacious corner plazas (works cleanly on the 4-road circle hub!).
  void _drawStreetSideFoliage(Canvas canvas, MapViewportTransform tx) {
    final treeR = tx.metersToPx(4.2).clamp(3.6, 12.0).toDouble();
    final planterSize = tx.metersToPx(7.0).clamp(6.0, 18.0).toDouble();
    final planterFill =
        isNightMode ? const Color(0xFF3F3025) : const Color(0xFFD6CEC2);
    final planterBorder =
        isNightMode ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    for (final j in map.intersections) {
      final c = j.center;
      final treeCoords = <Offset>[
        c + const Offset(-54, -27),
        c + const Offset(54, -27),
        c + const Offset(-54, 27),
        c + const Offset(54, 27),
        c + const Offset(-28, -50),
        c + const Offset(28, 50),
      ];
      for (final pt in treeCoords) {
        final p = tx.worldToScreen(pt);
        final box = Rect.fromCenter(
          center: p,
          width: planterSize,
          height: planterSize,
        );
        canvas.drawRect(box, Paint()..color = planterFill);
        canvas.drawRect(
          box,
          Paint()
            ..color = planterBorder
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.9,
        );
        _drawRealisticTreeCanopy(canvas, p, treeR);
      }
    }
  }

  /// DITTO Reference Image 2: Tall metallic corner streetlamps casting soft cool light
  /// pools + realistic top-down pedestrian silhouettes walking on the tiled sidewalks!
  void _drawSidewalkStreetFurnitureAndPedestrians(
    Canvas canvas,
    MapViewportTransform tx,
  ) {
    final lampPolePaint = Paint()
      ..color = isNightMode ? const Color(0xFFCBD5E1) : const Color(0xFF64748B)
      ..strokeWidth = (1.5 * zoomLevel).clamp(1.0, 3.0).toDouble()
      ..strokeCap = StrokeCap.round;

    for (final j in map.intersections) {
      final c = j.center;
      // 4 angled streetlamp posts around each intersection's tiled sidewalk corners
      final lamps = [
        (Offset(c.dx - 23.5, c.dy - 23.5), Offset(c.dx - 18.0, c.dy - 18.0)),
        (Offset(c.dx + 23.5, c.dy - 23.5), Offset(c.dx + 18.0, c.dy - 18.0)),
        (Offset(c.dx - 23.5, c.dy + 23.5), Offset(c.dx - 18.0, c.dy + 18.0)),
        (Offset(c.dx + 23.5, c.dy + 23.5), Offset(c.dx + 18.0, c.dy + 18.0)),
      ];
      for (final (baseW, headW) in lamps) {
        final b = tx.worldToScreen(baseW);
        final h = tx.worldToScreen(headW);
        if (isNightMode) {
          final glowR = tx.metersToPx(8.5).clamp(8.0, 34.0).toDouble();
          canvas.drawCircle(
            h,
            glowR,
            Paint()
              ..shader = RadialGradient(
                colors: [
                  const Color(0xFFE0F2FE).withOpacity(0.24),
                  const Color(0xFFE0F2FE).withOpacity(0.0),
                ],
              ).createShader(Rect.fromCircle(center: h, radius: glowR)),
          );
        }
        canvas.drawLine(b, h, lampPolePaint);
        canvas.drawCircle(
          h,
          (1.6 * zoomLevel).clamp(1.2, 3.2).toDouble(),
          Paint()..color = isNightMode ? const Color(0xFFF8FAFC) : const Color(0xFF94A3B8),
        );
      }

      // Small top-down pedestrian silhouettes near crosswalk corners (Ref Image 2!)
      const pedOffsets = <Offset>[
        Offset(-24.5, -15.5),
        Offset(-22.0, -17.5),
        Offset(-25.5, -13.0),
        Offset(23.5, -16.0),
        Offset(25.0, 15.5),
        Offset(22.0, 17.5),
        Offset(-23.0, 16.5),
      ];
      final pedR = tx.metersToPx(0.85).clamp(1.2, 3.4).toDouble();
      for (int idx = 0; idx < pedOffsets.length; idx++) {
        final p = tx.worldToScreen(c + pedOffsets[idx]);
        // Long diagonal twilight cast shadow
        canvas.drawLine(
          p,
          p + Offset(pedR * 2.2, pedR * 2.6),
          Paint()
            ..color = Colors.black.withOpacity(isNightMode ? 0.34 : 0.22)
            ..strokeWidth = pedR * 1.15
            ..strokeCap = StrokeCap.round,
        );
        // Shoulders + head
        canvas.drawOval(
          Rect.fromCenter(center: p, width: pedR * 2.2, height: pedR * 1.3),
          Paint()
            ..color = idx.isEven
                ? const Color(0xFF1E293B)
                : const Color(0xFF334155),
        );
        canvas.drawCircle(
          p,
          pedR * 0.72,
          Paint()..color = const Color(0xFF0F172A),
        );
      }
    }
  }

  /// Draws clean, non-colliding corridor road labels offset neatly along road medians
  /// or shoulders away from intersections.
  void _drawRoadLabels(Canvas canvas, MapViewportTransform tx) {
    final fontSize = (7.8 * zoomLevel).clamp(6.8, 10.5).toDouble();
    for (final r in map.roads) {
      final horizontal = (r.end.dy - r.start.dy).abs() < 1.0;
      if (horizontal) {
        final labelPos = tx.worldToScreen(
          Offset((r.start.dx + r.end.dx) * 0.5, r.start.dy - r.widthMeters * 0.5 - 3.6),
        );
        _drawPillText(
          canvas,
          r.name,
          labelPos,
          bg: (isNightMode ? const Color(0xFF0F172A) : Colors.white)
              .withOpacity(0.84),
          fg: isNightMode ? const Color(0xFF93C5FD) : const Color(0xFF334155),
          borderColor: (isNightMode
                  ? const Color(0xFF334155)
                  : const Color(0xFFCBD5E1))
              .withOpacity(0.75),
          fontSize: fontSize,
          bold: true,
        );
      } else if (zoomLevel >= 1.1) {
        final labelPos = tx.worldToScreen(
          Offset(r.start.dx, (r.start.dy + r.end.dy) * 0.5),
        );
        canvas.save();
        canvas.translate(labelPos.dx, labelPos.dy);
        canvas.rotate(-math.pi / 2);
        _drawPillText(
          canvas,
          r.name,
          Offset(0, -tx.metersToPx(r.widthMeters * 0.5 + 3.6)),
          bg: (isNightMode ? const Color(0xFF0F172A) : Colors.white)
              .withOpacity(0.84),
          fg: isNightMode ? const Color(0xFF93C5FD) : const Color(0xFF334155),
          borderColor: (isNightMode
                  ? const Color(0xFF334155)
                  : const Color(0xFFCBD5E1))
              .withOpacity(0.75),
          fontSize: fontSize,
          bold: true,
        );
        canvas.restore();
      }
    }
  }

  /// Subtle GIS Metric Scale Bar (50m) & North Arrow in the top-right corner of canvas.
  void _drawScaleBarAndCompass(
    Canvas canvas,
    Size size,
    MapViewportTransform tx,
  ) {
    final barPx = tx.metersToPx(50.0).clamp(28.0, 140.0).toDouble();
    final rightEdge = size.width - 14.0;
    final topY = 18.0;

    // Compact dark/light pill backing for scale + compass
    final pillW = barPx + 42.0;
    final pillRect = Rect.fromLTWH(rightEdge - pillW, topY - 10, pillW, 20);
    canvas.drawRRect(
      RRect.fromRectAndRadius(pillRect, const Radius.circular(8)),
      Paint()
        ..color = (isNightMode ? const Color(0xFF0F172A) : Colors.white)
            .withOpacity(0.85),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(pillRect, const Radius.circular(8)),
      Paint()
        ..color = isNightMode
            ? const Color(0xFF334155)
            : const Color(0xFFCBD5E1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    final fg =
        isNightMode ? const Color(0xFFE2E8F0) : const Color(0xFF334155);
    final linePaint = Paint()
      ..color = fg
      ..strokeWidth = 1.4;
    final x1 = pillRect.left + 8;
    final x2 = x1 + barPx;
    final y = pillRect.bottom - 5.5;
    canvas.drawLine(Offset(x1, y), Offset(x2, y), linePaint);
    canvas.drawLine(Offset(x1, y - 3.5), Offset(x1, y + 1), linePaint);
    canvas.drawLine(Offset(x2, y - 3.5), Offset(x2, y + 1), linePaint);
    _drawText(
      canvas,
      '50m',
      Offset((x1 + x2) * 0.5, pillRect.top + 6.5),
      color: fg,
      fontSize: 8.0,
      bold: true,
    );

    // North arrow 'N'
    final nCenter = Offset(pillRect.right - 14, pillRect.center.dy);
    _drawText(
      canvas,
      'N▲',
      nCenter,
      color: const Color(0xFFEF4444),
      fontSize: 8.2,
      bold: true,
    );
  }

  void _drawSegmentedLineAvoidingJunctions(
    Canvas canvas,
    MapViewportTransform tx, {
    required bool isHorizontal,
    required double fixedCoord,
    required double startCoord,
    required double endCoord,
    required double axisCoord,
    required double clearanceM,
    required Paint paint,
  }) {
    final cuts = <double>[];
    for (final j in map.intersections) {
      final matchesAxis = isHorizontal
          ? (j.center.dy - axisCoord).abs() < 2.0
          : (j.center.dx - axisCoord).abs() < 2.0;
      if (matchesAxis) {
        cuts.add(isHorizontal ? j.center.dx : j.center.dy);
      }
    }
    cuts.sort();

    double cursor = startCoord;
    for (final cut in cuts) {
      final segEnd = cut - clearanceM;
      if (segEnd > cursor) {
        final p1 = isHorizontal
            ? tx.worldToScreen(Offset(cursor, fixedCoord))
            : tx.worldToScreen(Offset(fixedCoord, cursor));
        final p2 = isHorizontal
            ? tx.worldToScreen(Offset(segEnd, fixedCoord))
            : tx.worldToScreen(Offset(fixedCoord, segEnd));
        canvas.drawLine(p1, p2, paint);
      }
      cursor = math.max(cursor, cut + clearanceM);
    }
    if (endCoord > cursor) {
      final p1 = isHorizontal
          ? tx.worldToScreen(Offset(cursor, fixedCoord))
          : tx.worldToScreen(Offset(fixedCoord, cursor));
      final p2 = isHorizontal
          ? tx.worldToScreen(Offset(endCoord, fixedCoord))
          : tx.worldToScreen(Offset(fixedCoord, endCoord));
      canvas.drawLine(p1, p2, paint);
    }
  }

  void _drawDashedLineAvoidingJunctions(
    Canvas canvas,
    MapViewportTransform tx, {
    required bool isHorizontal,
    required double fixedCoord,
    required double startCoord,
    required double endCoord,
    required double axisCoord,
    required double clearanceM,
    required Paint paint,
  }) {
    const dashLen = 6.0;
    const gapLen = 6.0;
    for (double t = startCoord; t < endCoord; t += dashLen + gapLen) {
      final segEnd = math.min(t + dashLen, endCoord);
      final mid = (t + segEnd) * 0.5;
      bool nearJunction = false;
      for (final j in map.intersections) {
        final matchesAxis = isHorizontal
            ? (j.center.dy - axisCoord).abs() < 2.0
            : (j.center.dx - axisCoord).abs() < 2.0;
        if (matchesAxis) {
          final jCoord = isHorizontal ? j.center.dx : j.center.dy;
          if ((mid - jCoord).abs() < clearanceM) {
            nearJunction = true;
            break;
          }
        }
      }
      if (nearJunction) continue;
      final p1 = isHorizontal
          ? tx.worldToScreen(Offset(t, fixedCoord))
          : tx.worldToScreen(Offset(fixedCoord, t));
      final p2 = isHorizontal
          ? tx.worldToScreen(Offset(segEnd, fixedCoord))
          : tx.worldToScreen(Offset(fixedCoord, segEnd));
      canvas.drawLine(p1, p2, paint);
    }
  }

  @override
  bool shouldRepaint(covariant StaticSahiwalMapPainter old) {
    return old.map.id != map.id ||
        old.isNightMode != isNightMode ||
        old.zoomLevel != zoomLevel ||
        old.focusWorldMeters != focusWorldMeters ||
        old.panOffsetMeters != panOffsetMeters ||
        old.showMapLabels != showMapLabels;
  }
}

// =============================================================================
// LAYER 2: DYNAMIC VANET OVERLAY PAINTER (60 FPS Interactive Simulation Layer)
// Renders radars, autonomous perception cones, 3D safety boxes, active road routes,
// traffic signals, RSU pulses, 50m V2V links/ripples, vehicles, accidents, and
// non-overlapping zoom-aware labels.
// =============================================================================
class DynamicVanetOverlayPainter extends CustomPainter {
  final SimulationState sim;
  final double pulsePhase; // 0..1 repeating animation clock

  const DynamicVanetOverlayPainter({
    required this.sim,
    required this.pulsePhase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final map = sim.mapPreset;
    final night = sim.isNightMode;
    final focus = sim.followSelectedCar
        ? (sim.smoothCameraFocus ?? sim.selectedVehicle.position)
        : null;
    final tx = MapViewportTransform(
      canvasSize: size,
      map: map,
      zoomLevel: sim.zoomLevel,
      focusWorldMeters: focus,
      panOffsetMeters: sim.panOffsetMeters,
    );

    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
    );

    final placedLabels = <Rect>[];
    final bool clean = sim.cleanRoadView;

    // 1. Subtle 300m Situational Awareness Radar & Dynamic Configurable V2V Radius Circles
    if (!clean && sim.show300mRadar) {
      _draw300mSituationalRadar(canvas, tx, night);
    }
    if (sim.showV2VNetwork || (!clean && (sim.showAllV2VRings || sim.showMapLabels))) {
      _draw50mV2VRings(canvas, tx, night, placedLabels, size);
    }

    // 2. Autonomous Perception Cones & 3D Safety Bounding Boxes (hidden in Clean Road View!)
    if (!clean && sim.showPerceptionSensors) {
      _drawAutonomousPerceptionAndBoxes(canvas, tx, night);
    }

    // 3. Brief expanding V2I Broadcast Wave when an accident/violation fires (fades out cleanly)
    _drawNetworkBroadcastWaves(canvas, tx);

    // 3b. Live Messages displayed directly INSIDE the 4 corner buildings (completely off the road!)
    if (sim.mapPreset.id == 'smart_traffic_intersection') {
      _drawBuildingLiveMessages(canvas, tx, night);
    }

    // 4. Clean Alternative Bypass Route & Emergency Dispatch Road Lines (no text clutter in Clean Road View)
    _drawAlternativeBypassIndicators(canvas, tx, night);
    _drawEmergencyRoadRoutes(canvas, tx, night, placedLabels, size);

    // 5. Overhead Gantry Traffic Signals (N->S Green / E->W Red) & Corner RSUs
    _drawGantryTrafficSignals(canvas, tx, night);
    _drawSimulatedRsus(canvas, tx, night);

    // 6. Dynamic Ad-Hoc V2V Connecting Lines & Signal Ripples
    if (sim.showV2VNetwork || !clean) {
      if (!clean) {
        _drawV2VSignalRipples(canvas, tx, night);
      }
      _drawActive50mV2VLinks(canvas, tx, night);
    }

    // 7. Vehicle Motion Trails & Confirmed Rogue Detection Trail (hidden in Clean Road View!)
    if (!clean) {
      _drawVehicleTrailsAndRoguePaths(canvas, tx, night, placedLabels, size);
    }

    // 8. Realistic Top-Down Vehicles (always crystal clear & unobstructed!)
    for (final v in sim.vehicles) {
      _drawRealisticTopDownVehicle(canvas, tx, v, night);
    }
    if (!clean && !night) {
      _drawDayModeV2VWifiBadges(canvas, tx);
    }

    // 9. Confirmed OBB-SAT Accident Hazard Ring (clears once cars are escorted off the road!)
    _drawConfirmedAccidents(canvas, tx, night, placedLabels, size);

    // 10. Crisp Driver-Message & Dynamic V2V Risk Callouts
    if (sim.smartTrafficScenarioActive || sim.v2vPreventionMode || sim.showV2VNetwork) {
      _drawSmartTrafficVehicleCallouts(canvas, tx, night, placedLabels, size);
    }

    // 11. Non-Overlapping Zoom-Aware Vehicle Plates (hidden in Clean Road View!)
    if (!clean) {
      _drawNonOverlappingVehicleLabels(canvas, tx, night, placedLabels, size);
    }

    canvas.restore();
  }

  /// 300m Situational Awareness Radar (visually distinct from 50m V2V range!).
  /// Shows subtle outer metric ring, slow tactical sweep, and edge threat indicators.
  void _draw300mSituationalRadar(
    Canvas canvas,
    MapViewportTransform tx,
    bool night,
  ) {
    final ego = sim.selectedVehicle;
    final center = tx.worldToScreen(ego.position);
    final r300 = tx.metersToPx(300.0);
    final radarColor =
        night ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);

    // Subtle ambient awareness field
    canvas.drawCircle(
      center,
      r300,
      Paint()..color = radarColor.withOpacity(night ? 0.05 : 0.035),
    );

    // Crisp outer dashed 300m boundary
    _drawDashedCircle(
      canvas,
      center,
      r300,
      Paint()
        ..color = radarColor.withOpacity(night ? 0.45 : 0.36)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
      dashRad: 0.05,
      gapRad: 0.04,
    );

    // Clear rotating radar sweep sector (clearly toggles with 300m Radar chip)
    final sweepAngle = pulsePhase * 2 * math.pi;
    final sweepRect = Rect.fromCircle(center: center, radius: r300);
    canvas.drawArc(
      sweepRect,
      sweepAngle,
      0.42,
      true,
      Paint()
        ..shader = RadialGradient(
          colors: [
            radarColor.withOpacity(night ? 0.22 : 0.14),
            radarColor.withOpacity(0.0),
          ],
        ).createShader(sweepRect),
    );
    // Leading sweep needle line
    canvas.drawLine(
      center,
      Offset(
        center.dx + math.cos(sweepAngle + 0.42) * r300,
        center.dy + math.sin(sweepAngle + 0.42) * r300,
      ),
      Paint()
        ..color = radarColor.withOpacity(night ? 0.55 : 0.42)
        ..strokeWidth = 1.3,
    );

    // Directional edge ticks pointing to hazards / emergency units inside 300m but outside 50m
    for (final other in sim.vehicles) {
      if (other.id == ego.id) continue;
      final isNotable = other.isAttacking ||
          other.isCrashed ||
          (other.isEmergency && other.emergencyCredentialVerified);
      if (!isNotable) continue;

      final distM =
          sim.mapPreset.geodesicDistanceMeters(ego.position, other.position);
      if (distM <= sim.mapPreset.v2vRangeMeters || distM > 300.0) continue;

      final dir = other.position - ego.position;
      final angle = math.atan2(dir.dy, dir.dx);
      final markerR = math.min(r300, tx.metersToPx(distM) * 0.55);
      final p = Offset(
        center.dx + math.cos(angle) * markerR,
        center.dy + math.sin(angle) * markerR,
      );
      final dotColor = other.isAttacking
          ? const Color(0xFFEF4444)
          : (other.isCrashed
              ? const Color(0xFFF97316)
              : const Color(0xFF3B82F6));
      canvas.drawCircle(p, 3.2, Paint()..color = dotColor.withOpacity(0.85));
    }
  }

  /// Configurable Dynamic V2V Communication Range Circles (`sim.v2vRadiusMeters`).
  void _draw50mV2VRings(
    Canvas canvas,
    MapViewportTransform tx,
    bool night,
    List<Rect> placedLabels,
    Size canvasSize,
  ) {
    final activeMoving = sim.vehicles
        .where((v) =>
            !(v.isEmergency &&
                (v.interceptionStatus == 'STANDBY' ||
                    v.interceptionStatus == 'AT_STATION')))
        .toList();
    final targets = sim.showAllV2VRings
        ? activeMoving
        : (sim.v2vPreventionMode
            ? activeMoving.where((v) => v.id == 'VEH-101' || v.id == 'VEH-102').toList()
            : [sim.selectedVehicle]);
    final rV2v = tx.metersToPx(sim.v2vRadiusMeters);

    for (final v in targets) {
      final center = tx.worldToScreen(v.position);
      final isSel = v.id == sim.selectedVehicleId;
      final bool isHighRisk = v.riskStatus == SafetyRiskStatus.critical;
      final bool isMedRisk = v.riskStatus == SafetyRiskStatus.warning;
      final color = v.isAttacking || isHighRisk
          ? const Color(0xFFEF4444)
          : (isMedRisk
              ? const Color(0xFFF59E0B)
              : (isSel
                  ? (night ? const Color(0xFF22D3EE) : const Color(0xFF059669))
                  : const Color(0xFF0EA5E9)));

      // Subtle translucent fill so roads & cars stay completely clear
      canvas.drawCircle(
        center,
        rV2v,
        Paint()..color = color.withOpacity(isHighRisk ? 0.08 : (isSel ? 0.05 : 0.022)),
      );
      _drawDashedCircle(
        canvas,
        center,
        rV2v,
        Paint()
          ..color = color.withOpacity(isHighRisk ? 0.85 : (isSel ? 0.65 : 0.28))
          ..style = PaintingStyle.stroke
          ..strokeWidth = isHighRisk ? 1.8 : (isSel ? 1.4 : 0.95),
        dashRad: 0.14,
        gapRad: 0.09,
      );

      if (isSel) {
        _drawCollisionFreePill(
          canvas,
          '${sim.v2vRadiusMeters.round()}m V2V (${v.connectedPeerIds.length} links)',
          Offset(center.dx, center.dy - rV2v - 8),
          anchorTarget: Offset(center.dx, center.dy - rV2v),
          placedLabels: placedLabels,
          canvasSize: canvasSize,
          bg: (night ? const Color(0xFF0F172A) : Colors.white).withOpacity(0.90),
          fg: color,
          borderColor: color.withOpacity(0.55),
          fontSize: (7.5 * sim.zoomLevel).clamp(6.8, 9.5).toDouble(),
          bold: true,
        );
      }
    }
  }

  /// Inspired by Reference Image 2: Autonomous Perception Sensor Cones around the
  /// selected vehicle + 3D-style color-coded Safety Bounding Boxes on nearby cars!
  void _drawAutonomousPerceptionAndBoxes(
    Canvas canvas,
    MapViewportTransform tx,
    bool night,
  ) {
    final ego = sim.selectedVehicle;
    final egoPx = tx.worldToScreen(ego.position);

    // 1. DITTO Reference Image 2: Layered Electric-Blue Lateral/Rear Radar Fans
    //    + Translucent Coral-Red Forward Proximity Dome + Red Forward Collision Cone
    //    + 3 Crisp Curved Bumper Sonar Waves around the selected autonomous vehicle!
    if (ego.isAutonomous || ego.role == 'host') {
      final sideOuterR = tx.metersToPx(29.0).clamp(32.0, 96.0).toDouble();
      final sideInnerR = sideOuterR * 0.68;
      final frontDomeR = sideOuterR * 0.62;
      final frontConeR = tx.metersToPx(38.0).clamp(44.0, 122.0).toDouble();

      final sideOuterRect = Rect.fromCircle(center: egoPx, radius: sideOuterR);
      final sideInnerRect = Rect.fromCircle(center: egoPx, radius: sideInnerR);
      final frontDomeRect = Rect.fromCircle(center: egoPx, radius: frontDomeR);
      final frontConeRect = Rect.fromCircle(center: egoPx, radius: frontConeR);

      // (a) Sweeping Electric-Blue Lateral & Rear Perception Wings
      canvas.drawArc(
        sideOuterRect,
        ego.headingRad + 0.30,
        2 * math.pi - 0.60,
        true,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFF0284C7).withOpacity(night ? 0.68 : 0.44),
              const Color(0xFF0EA5E9).withOpacity(night ? 0.48 : 0.28),
              const Color(0xFF38BDF8).withOpacity(night ? 0.30 : 0.16),
            ],
            stops: const [0.0, 0.62, 1.0],
          ).createShader(sideOuterRect),
      );
      // Deeper royal-blue core band + crisp white dividing arcs (DITTO Ref Image 2!)
      canvas.drawArc(
        sideInnerRect,
        ego.headingRad + 0.50,
        2 * math.pi - 1.00,
        true,
        Paint()
          ..color = const Color(0xFF0369A1).withOpacity(night ? 0.36 : 0.22),
      );
      // Crisp bright white outer perimeter arc + radial sector boundary lines
      canvas.drawArc(
        sideOuterRect,
        ego.headingRad + 0.30,
        2 * math.pi - 0.60,
        false,
        Paint()
          ..color = Colors.white.withOpacity(night ? 0.90 : 0.78)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9,
      );
      canvas.drawArc(
        sideInnerRect,
        ego.headingRad + 0.50,
        2 * math.pi - 1.00,
        false,
        Paint()
          ..color = Colors.white.withOpacity(night ? 0.55 : 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1,
      );
      // Subtle radial divider spokes separating left, right, and rear sensor cameras
      final spokePaint = Paint()
        ..color = Colors.white.withOpacity(night ? 0.45 : 0.35)
        ..strokeWidth = 1.0;
      for (final angOffset in [0.95, 2.35, -0.95, -2.35]) {
        final a = ego.headingRad + angOffset;
        canvas.drawLine(
          egoPx,
          Offset(
            egoPx.dx + math.cos(a) * sideOuterR,
            egoPx.dy + math.sin(a) * sideOuterR,
          ),
          spokePaint,
        );
      }

      // (b) Forward Coral-Red Proximity Semi-Dome (DITTO Ref Image 2!)
      final bool isHazard = ego.riskStatus == SafetyRiskStatus.warning ||
          ego.riskStatus == SafetyRiskStatus.critical ||
          ego.isSlowingToAvoid;
      final bool isCaution = ego.riskStatus == SafetyRiskStatus.caution;
      final domeColor = isHazard
          ? const Color(0xFFEF4444)
          : (isCaution ? const Color(0xFFF59E0B) : const Color(0xFFF43F5E));

      canvas.drawArc(
        frontDomeRect,
        ego.headingRad - 1.28,
        2.56,
        true,
        Paint()
          ..shader = RadialGradient(
            colors: [
              domeColor.withOpacity(night ? 0.44 : 0.30),
              domeColor.withOpacity(night ? 0.16 : 0.10),
            ],
          ).createShader(frontDomeRect),
      );
      canvas.drawArc(
        frontDomeRect,
        ego.headingRad - 1.28,
        2.56,
        false,
        Paint()
          ..color = const Color(0xFFFDA4AF).withOpacity(night ? 0.78 : 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3,
      );

      // (c) Tall Forward Red/Coral Collision Radar Wedge (DITTO Ref Image 2!)
      canvas.drawArc(
        frontConeRect,
        ego.headingRad - 0.36,
        0.72,
        true,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFF43F5E).withOpacity(night ? 0.60 : 0.42),
              const Color(0xFFFB7185).withOpacity(night ? 0.32 : 0.22),
            ],
          ).createShader(frontConeRect),
      );
      canvas.drawArc(
        frontConeRect,
        ego.headingRad - 0.36,
        0.72,
        false,
        Paint()
          ..color = const Color(0xFFFCA5A5).withOpacity(night ? 0.90 : 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );

      // (d) 3 Crisp Curved Bumper Sonar Waves right off the front nose!
      for (int i = 0; i < 3; i++) {
        final waveFrac = ((pulsePhase + i * 0.33) % 1.0);
        final arcR = frontConeR * (0.20 + 0.38 * waveFrac);
        final arcAlpha = ((1.0 - waveFrac) * 0.88).clamp(0.0, 1.0).toDouble();
        canvas.drawArc(
          Rect.fromCircle(center: egoPx, radius: arcR),
          ego.headingRad - 0.45,
          0.90,
          false,
          Paint()
            ..color = const Color(0xFFFECDD3).withOpacity(arcAlpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.7,
        );
      }
    }

    // 2. DITTO Reference Image 2: Luminous 3D Translucent Frosted-Glass Safety Boxes
    //    around ALL nearby vehicles within 140m (Green = Safe, Amber = Caution, Red = Critical)!
    for (final other in sim.vehicles) {
      if (other.id == ego.id) continue;
      final distM =
          sim.mapPreset.geodesicDistanceMeters(ego.position, other.position);
      if (distM > 140.0) continue;

      final Color boxColor;
      final Color edgeHighlight;
      if (other.isAttacking || other.isCrashed || other.role == 'rogue') {
        boxColor = const Color(0xFFEF4444); // Neon Red = Rogue / Critical
        edgeHighlight = const Color(0xFFFECACA);
      } else if (other.isSuspicious ||
          other.trustScore < 75.0 ||
          distM < 28.0) {
        boxColor = const Color(0xFFF59E0B); // Golden Amber = Caution / Close
        edgeHighlight = const Color(0xFFFEF08A);
      } else {
        boxColor = const Color(0xFF10B981); // Emerald Green = Safe / Trusted
        edgeHighlight = const Color(0xFFA7F3D0);
      }

      final pos = tx.worldToScreen(other.position);
      final carLen = tx.metersToPx(9.4).clamp(22.0, 62.0).toDouble();
      final carWid = tx.metersToPx(4.8).clamp(13.0, 32.0).toDouble();

      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(other.headingRad);

      final baseRect = Rect.fromCenter(
        center: Offset.zero,
        width: carLen + 8.0,
        height: carWid + 7.0,
      );
      // 3D top-face prism shifted slightly inward/upward to create authentic 3D cube depth!
      final topRect = baseRect.deflate(2.2).shift(const Offset(-1.6, -1.6));

      // Outer ambient luminous bloom
      canvas.drawRRect(
        RRect.fromRectAndRadius(baseRect.inflate(3.5), const Radius.circular(5.0)),
        Paint()..color = boxColor.withOpacity(night ? 0.24 : 0.16),
      );
      // Translucent glowing 3D prism volume
      canvas.drawRect(
        baseRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              edgeHighlight.withOpacity(night ? 0.36 : 0.26),
              boxColor.withOpacity(night ? 0.44 : 0.32),
            ],
          ).createShader(baseRect),
      );
      // Crisp glowing outer base frame
      canvas.drawRect(
        baseRect,
        Paint()
          ..color = boxColor.withOpacity(0.95)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      // Elevated 3D top prism frame + 4 vertical 3D corner struts (Ref Image 2!)
      final topStroke = Paint()
        ..color = edgeHighlight.withOpacity(0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3;
      canvas.drawRect(topRect, topStroke);
      canvas.drawLine(baseRect.topLeft, topRect.topLeft, topStroke);
      canvas.drawLine(baseRect.topRight, topRect.topRight, topStroke);
      canvas.drawLine(baseRect.bottomLeft, topRect.bottomLeft, topStroke);
      canvas.drawLine(baseRect.bottomRight, topRect.bottomRight, topStroke);

      canvas.restore();
    }
  }

  /// Expanding V2I Multi-Hop Broadcast Waves (distinct from 50m V2V links).
  void _drawNetworkBroadcastWaves(Canvas canvas, MapViewportTransform tx) {
    for (final w in sim.broadcastWaves) {
      final center = tx.worldToScreen(w.origin);
      final rPx = tx.metersToPx(w.radiusMeters);
      final fade = (1.0 - (w.radiusMeters / 380.0)).clamp(0.0, 1.0).toDouble();
      if (fade <= 0.02) continue;

      canvas.drawCircle(
        center,
        rPx,
        Paint()
          ..color = w.color.withOpacity((fade * 0.60).clamp(0.0, 1.0).toDouble())
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6,
      );
      canvas.drawCircle(
        center,
        rPx * 0.92,
        Paint()
          ..color = w.color.withOpacity((fade * 0.06).clamp(0.0, 1.0).toDouble()),
      );
    }
  }

  /// Renders live, high-contrast status messages directly INSIDE the 4 corner buildings
  /// (Police Station / Thana, Rescue 1122, Traffic Control, Road Advisory) — completely
  /// off the road so asphalt & vehicle clearance stay 100% unobstructed!
  void _drawBuildingLiveMessages(
    Canvas canvas,
    MapViewportTransform tx,
    bool night,
  ) {
    final popup = sim.incidentPopup;
    final bool hasAccident = sim.accidentReports.isNotEmpty;
    final bool hasViolation = sim.redLightViolationDetected;
    final polStatus =
        sim.policeReports.isNotEmpty ? sim.policeReports.first.status : null;
    final resStatus =
        sim.rescueAlerts.isNotEmpty ? sim.rescueAlerts.first.status : null;
    final violatorPlate = popup?.violatorPlate ?? 'LEA-9019';
    final affectedPlate = popup?.affectedPlate ?? 'SLW-4821';
    final pulse = 0.55 + 0.45 * (0.5 - (pulsePhase - 0.5).abs()) * 2.0;

    for (final lm in sim.mapPreset.landmarks) {
      final r = tx.worldRectToScreen(lm.boundsMeters);
      if (r.width < 40 || r.height < 26) continue;

      String header = lm.name.toUpperCase();
      String line1 = lm.subtitle;
      String line2 = '';
      Color accent = const Color(0xFF64748B);
      bool alertActive = false;

      final bool roadCleared = popup?.roadCleared == true;
      final int remSec = popup?.blockageRemainingSeconds ?? 300;
      final String countdownStr =
          '${(remSec ~/ 60).toString().padLeft(2, "0")}:${(remSec % 60).toString().padLeft(2, "0")}';

      if (lm.id == 'LM_ST_POLICE') {
        header = 'POLICE STATION (NW)';
        if (hasAccident) {
          alertActive = true;
          if (polStatus == 'FIR FILED (AT STATION)') {
            accent = const Color(0xFF10B981);
            line1 = 'FIR FILED – IN CUSTODY';
            line2 = 'Violator: $violatorPlate';
          } else if (polStatus == 'ESCORT → STATION') {
            accent = const Color(0xFF2563EB);
            line1 = '$violatorPlate – POLICE CUSTODY';
            line2 = 'Escorting → Police Station';
          } else if (polStatus == 'ON_SCENE') {
            accent = const Color(0xFF2563EB);
            line1 = '$violatorPlate – POLICE CUSTODY';
            line2 = 'POL-601 Securing Violator';
          } else {
            accent = const Color(0xFF2563EB);
            line1 = 'REPORT RECEIVED';
            line2 = 'ANPR: $violatorPlate · POL-601';
          }
        } else if (hasViolation) {
          alertActive = true;
          accent = const Color(0xFFD97706);
          line1 = 'ANPR PLATE IDENTIFIED';
          line2 = 'Violator: $violatorPlate';
        } else {
          accent = const Color(0xFF3B82F6);
          line1 = 'POL-601 Standing By';
          line2 = 'Auto-Report Ready';
        }
      } else if (lm.id == 'LM_ST_RESCUE') {
        header = 'RESCUE 1122 (SE)';
        if (hasAccident) {
          alertActive = true;
          if (resStatus == 'RESCUE COMPLETE' || resStatus == 'AT RESCUE 1122') {
            accent = const Color(0xFF10B981);
            line1 = 'RESCUE COMPLETE';
            line2 = 'Admitted: $affectedPlate';
          } else if (resStatus == 'TO HOSPITAL') {
            accent = const Color(0xFFDC2626);
            line1 = 'TRANSPORT → 1122 HOSP';
            line2 = 'Affected: $affectedPlate';
          } else if (resStatus == 'ON_SCENE') {
            accent = const Color(0xFFDC2626);
            line1 = 'ASSISTING VEH-101';
            line2 = 'Affected: $affectedPlate';
          } else {
            accent = const Color(0xFFDC2626);
            line1 = 'SOS ALERT RECEIVED';
            line2 = 'AMB-701 · $affectedPlate';
          }
        } else {
          accent = const Color(0xFFEF4444);
          line1 = 'AMB-701 Ready';
          line2 = 'SOS Auto-Dispatch';
        }
      } else if (lm.id == 'LM_ST_CTRL') {
        header = 'TRAFFIC CONTROL';
        if (roadCleared) {
          alertActive = true;
          accent = const Color(0xFF10B981);
          line1 = 'NORMAL TRAFFIC RESUMED';
          line2 = sim.nsSignalGreen ? 'N→S GREEN · E→W RED' : 'N→S RED · E→W GREEN';
        } else if (sim.signalPreemptedBy != null) {
          alertActive = true;
          accent = const Color(0xFF10B981);
          line1 = 'GREEN WAVE ACTIVE';
          line2 = sim.signalPreemptedBy == 'SAFE-CLEAR'
              ? 'Holding GREEN to Clear'
              : 'Priority → ${sim.signalPreemptedBy}';
        } else if (hasAccident) {
          alertActive = true;
          accent = const Color(0xFFEA580C);
          line1 = 'OBB-SAT CRASH ALERT';
          line2 = sim.nsSignalGreen ? 'N→S GREEN · E→W RED' : 'N→S RED · E→W GREEN';
        } else if (hasViolation) {
          alertActive = true;
          accent = const Color(0xFFD97706);
          line1 = 'RED LIGHT BREACH!';
          line2 = 'ANPR: $violatorPlate';
        } else {
          accent = const Color(0xFF0EA5E9);
          line1 = sim.nsSignalGreen ? 'N→S GREEN · E→W RED' : 'N→S RED · E→W GREEN';
          line2 = 'AI Cam · ANPR · RSU Hub';
        }
      } else if (lm.id == 'LM_ST_PARK') {
        header = 'ROAD ADVISORY';
        if (roadCleared) {
          alertActive = true;
          accent = const Color(0xFF10B981);
          line1 = 'ACCIDENT CLEARED';
          line2 = 'Normal Traffic Resumed';
        } else if (hasAccident) {
          alertActive = true;
          accent = const Color(0xFFF59E0B);
          line1 = 'ROAD BLOCKED · $countdownStr';
          line2 = 'V2V/V2I · Outer Bypass';
        } else {
          accent = const Color(0xFF10B981);
          line1 = 'All Lanes Clear';
          line2 = 'Outer Bypass Ready';
        }
      }

      final screenRect = r.deflate((r.shortestSide * 0.08).clamp(2.0, 5.0));
      final screenRRect =
          RRect.fromRectAndRadius(screenRect, const Radius.circular(5));

      // Crisp dark LED status panel fill inside building roof
      canvas.drawRRect(
        screenRRect,
        Paint()
          ..color = alertActive
              ? (night ? const Color(0xFF090F1E) : const Color(0xFF0F172A))
                  .withOpacity(0.95)
              : (night ? const Color(0xFF0F172A) : Colors.white)
                  .withOpacity(0.90),
      );
      canvas.drawRRect(
        screenRRect,
        Paint()
          ..color = accent.withOpacity(alertActive ? pulse : 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = alertActive ? 2.0 : 1.1,
      );

      // Colored top header bar inside building screen
      final headerH = (screenRect.height * 0.30).clamp(11.0, 17.0).toDouble();
      final headerRect = Rect.fromLTWH(
        screenRect.left,
        screenRect.top,
        screenRect.width,
        headerH,
      );
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          headerRect,
          topLeft: const Radius.circular(5),
          topRight: const Radius.circular(5),
        ),
        Paint()..color = accent.withOpacity(alertActive ? 0.95 : 0.80),
      );

      final maxW = math.max(screenRect.width - 8, 24.0);
      final hdrFont = (screenRect.height * 0.16).clamp(6.8, 9.5).toDouble();
      final bodyFont = (screenRect.height * 0.17).clamp(7.0, 10.0).toDouble();
      final subFont = (screenRect.height * 0.145).clamp(6.4, 8.8).toDouble();

      _drawText(
        canvas,
        header,
        headerRect.center,
        color: Colors.white,
        fontSize: hdrFont,
        bold: true,
        maxWidth: maxW - 10,
      );
      // Live pulsing status indicator dot on Police Thana & Rescue 1122 headers
      if (alertActive) {
        canvas.drawCircle(
          Offset(headerRect.left + 7, headerRect.center.dy),
          2.6,
          Paint()..color = Colors.white.withOpacity(pulse),
        );
      }

      final bodyTop = screenRect.top + headerH;
      final bodyH = math.max(screenRect.bottom - bodyTop, 10.0);

      _drawText(
        canvas,
        line1,
        Offset(screenRect.center.dx, bodyTop + bodyH * 0.34),
        color: alertActive
            ? Colors.white
            : (night ? Colors.white : const Color(0xFF0F172A)),
        fontSize: bodyFont,
        bold: true,
        maxWidth: maxW,
      );

      if (line2.isNotEmpty) {
        _drawText(
          canvas,
          line2,
          Offset(screenRect.center.dx, bodyTop + bodyH * 0.72),
          color: alertActive
              ? Color.lerp(accent, Colors.white, 0.55)!
              : (night ? Colors.white70 : const Color(0xFF475569)),
          fontSize: subFont,
          bold: alertActive,
          maxWidth: maxW,
        );
      }
    }
  }

  /// Compact, collision-free vehicle ID + live driver-message callouts on approaching cars
  /// receiving Road Blockage (~5 min) + Alternative Route / Incident Occurred · Slow Down
  /// instructions, and on Police / Rescue 1122 escorting vehicles to Police Station & Hospital!
  void _drawSmartTrafficVehicleCallouts(
    Canvas canvas,
    MapViewportTransform tx,
    bool night,
    List<Rect> placedLabels,
    Size canvasSize,
  ) {
    final bool hasAccident = sim.accidentReports.isNotEmpty;
    final bool showPlateToo = sim.zoomLevel >= 1.35;

    for (final v in sim.vehicles) {
      String label = showPlateToo && v.licensePlate != v.id
          ? '${v.id} · ${v.licensePlate}'
          : v.id;
      Color bg = (night ? const Color(0xFF0F172A) : const Color(0xFF1E293B))
          .withOpacity(0.86);
      Color border = Colors.white.withOpacity(0.40);
      bool priority = v.isCrashed || v.isEmergency || v.isRedLightViolator;

      if (v.isSpeedingUpToAvoid) {
        label = '${v.id} · ⚡ Fast Evade ↑';
        bg = const Color(0xFF0E7490).withOpacity(0.94);
        border = const Color(0xFF67E8F9);
        priority = true;
      } else if (!v.isCrashed && v.riskStatus == SafetyRiskStatus.critical) {
        label = '🛑 HIGH RISK · EMERG BRAKE (${v.id} · ${v.currentSpeedKmh.round()} km/h)';
        bg = const Color(0xFFDC2626).withOpacity(0.96);
        border = const Color(0xFFFECACA);
        priority = true;
      } else if (!v.isCrashed &&
          !v.isSpeedReducedForAccident &&
          v.riskStatus == SafetyRiskStatus.warning) {
        label = '⚠ MED RISK · SLOWING (${v.id} · ${v.currentSpeedKmh.round()} km/h)';
        bg = const Color(0xFFD97706).withOpacity(0.95);
        border = const Color(0xFFFDE68A);
        priority = true;
      } else if (!v.isCrashed &&
          !v.isSpeedReducedForAccident &&
          v.riskStatus == SafetyRiskStatus.caution &&
          sim.v2vPreventionMode) {
        label = '⚡ LOW RISK · APPROACHING (${v.id} · ${v.currentSpeedKmh.round()} km/h)';
        bg = const Color(0xFF0284C7).withOpacity(0.92);
        border = const Color(0xFFBAE6FD);
        priority = true;
      } else if (hasAccident && v.isRerouting) {
        label = '${v.id} · Road Blocked 5m · Alt Route ↪';
        bg = const Color(0xFF047857).withOpacity(0.94);
        border = const Color(0xFF6EE7B7);
        priority = true;
      } else if (sim.v2vPreventionMode && v.isRerouting) {
        label = '↪ ALT ROUTE CHOSEN (${v.id} · ${v.currentSpeedKmh.round()} km/h)';
        bg = const Color(0xFF047857).withOpacity(0.95);
        border = const Color(0xFF6EE7B7);
        priority = true;
      } else if (hasAccident && v.isSpeedReducedForAccident) {
        label = v.currentSpeedKmh < 3.0
            ? '⚠ Incident Occurred · Stopped (${v.id})'
            : '⚠ Incident Occurred · Slow Down ↓ (${v.id})';
        bg = const Color(0xFFB45309).withOpacity(0.94);
        border = const Color(0xFFFDE68A);
        priority = true;
      } else if (v.escortedByVehicleId == 'POL-601') {
        label = v.isStopped
            ? '🚓 ${v.licensePlate} · In Custody'
            : '🚓 ${v.licensePlate} → Police Station';
        bg = const Color(0xFF1D4ED8).withOpacity(0.95);
        border = const Color(0xFF93C5FD);
        priority = true;
      } else if (v.escortedByVehicleId == 'AMB-701') {
        label = v.isStopped
            ? '🚑 ${v.licensePlate} · At 1122'
            : '🚑 ${v.licensePlate} → Rescue 1122';
        bg = const Color(0xFFDC2626).withOpacity(0.95);
        border = const Color(0xFFFCA5A5);
        priority = true;
      } else if (hasAccident &&
          sim.incidentPopup?.roadCleared != true &&
          v.id == 'VEH-102') {
        label = '⚠ Incident Occurred · Hold (${v.id})';
        bg = const Color(0xFF334155).withOpacity(0.92);
        border = const Color(0xFFCBD5E1);
        priority = true;
      } else if (v.isCrashed || v.isRedLightViolator) {
        bg = const Color(0xFF991B1B).withOpacity(0.92);
        border = const Color(0xFFFCA5A5);
      } else if (v.role == 'police') {
        bg = const Color(0xFF1D4ED8).withOpacity(0.92);
        border = const Color(0xFF93C5FD);
      } else if (v.role == 'ambulance') {
        bg = const Color(0xFFDC2626).withOpacity(0.92);
        border = const Color(0xFFFCA5A5);
      }

      // Highlight vehicle with dynamic LOW / MEDIUM / HIGH RISK ring when approaching hazard
      final pos = tx.worldToScreen(v.position);
      if (!v.isCrashed &&
          !v.isSpeedReducedForAccident &&
          (v.riskStatus == SafetyRiskStatus.critical ||
              v.riskStatus == SafetyRiskStatus.warning ||
              (sim.v2vPreventionMode && v.riskStatus == SafetyRiskStatus.caution))) {
        final bool flashOn = (pulsePhase * 6).floor().isEven;
        final Color ringC = v.riskStatus == SafetyRiskStatus.critical
            ? const Color(0xFFEF4444)
            : (v.riskStatus == SafetyRiskStatus.warning
                ? const Color(0xFFF59E0B)
                : const Color(0xFF38BDF8));
        final double ringR =
            tx.metersToPx(4.8).clamp(11.0, 22.0).toDouble() + (flashOn ? 2.5 : 0.0);
        canvas.drawCircle(
          pos,
          ringR,
          Paint()
            ..color = ringC.withOpacity(
                v.riskStatus == SafetyRiskStatus.critical ? (flashOn ? 0.95 : 0.35) : 0.80)
            ..style = PaintingStyle.stroke
            ..strokeWidth = v.riskStatus == SafetyRiskStatus.critical ? 2.6 : 1.8,
        );
      }

      if (!priority && sim.showV2VNetwork && v.connectedPeerIds.isNotEmpty) {
        label = '${v.id} · ${v.currentSpeedKmh.round()} km/h · ${v.connectedPeerIds.length}⚡';
      }

      _drawCollisionFreePill(
        canvas,
        label,
        pos + const Offset(0, -16),
        anchorTarget: pos,
        placedLabels: placedLabels,
        canvasSize: canvasSize,
        bg: bg,
        fg: Colors.white,
        borderColor: border,
        fontSize: priority ? 7.6 : 7.1,
        bold: true,
        forceDraw: priority,
      );
    }
  }

  /// Glowing animated emerald alternative route path when vehicles divert to an Alternative Route
  /// so viewers clearly see the exact alternative road being chosen in real time!
  void _drawAlternativeBypassIndicators(
    Canvas canvas,
    MapViewportTransform tx,
    bool night,
  ) {
    final glowPaint = Paint()
      ..color = const Color(0xFF10B981).withOpacity(night ? 0.28 : 0.22)
      ..strokeWidth = (7.2 * sim.zoomLevel).clamp(4.5, 10.5).toDouble()
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final paint = Paint()
      ..color = const Color(0xFF059669).withOpacity(night ? 0.92 : 0.90)
      ..strokeWidth = (2.4 * sim.zoomLevel).clamp(1.8, 3.8).toDouble()
      ..strokeCap = StrokeCap.round;

    for (final v in sim.vehicles) {
      if (!v.isRerouting || v.routeWaypoints.length < 2) continue;
      final wpIdx = v.waypointIndex % v.routeWaypoints.length;
      final pts = <Offset>[
        tx.worldToScreen(v.position),
        tx.worldToScreen(v.routeWaypoints[wpIdx]),
        tx.worldToScreen(v.routeWaypoints[(wpIdx + 1) % v.routeWaypoints.length]),
        if (v.routeWaypoints.length >= 3)
          tx.worldToScreen(
            v.routeWaypoints[(wpIdx + 2) % v.routeWaypoints.length],
          ),
      ];
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (int i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].dx, pts[i].dy);
      }
      canvas.drawPath(path, glowPaint);

      for (int i = 0; i < pts.length - 1; i++) {
        _drawDashedSegment(canvas, pts[i], pts[i + 1], paint);
        final t = (pulsePhase + i * 0.28) % 1.0;
        final dot = Offset.lerp(pts[i], pts[i + 1], t)!;
        canvas.drawCircle(dot, 3.2, Paint()..color = Colors.white);
        canvas.drawCircle(
          dot,
          5.0,
          Paint()..color = const Color(0xFF10B981).withOpacity(0.55),
        );
      }
    }
  }

  /// Draws Police (`POL-601`) and Verified Ambulance (`AMB-701`) active road-network routes
  /// STRICTLY along road waypoints (NEVER cutting diagonally across buildings!).
  void _drawEmergencyRoadRoutes(
    Canvas canvas,
    MapViewportTransform tx,
    bool night,
    List<Rect> placedLabels,
    Size canvasSize,
  ) {
    for (final v in sim.vehicles) {
      if (v.activeDispatchRoute.isEmpty) continue;
      final isPolice = v.role == 'police';
      final isAmb = v.role == 'ambulance';
      if (!isPolice && !isAmb) continue;

      final routeColor =
          isPolice ? const Color(0xFF3B82F6) : const Color(0xFF10B981);
      final pts = <Offset>[
        tx.worldToScreen(v.position),
        ...v.activeDispatchRoute.map(tx.worldToScreen),
      ];
      if (pts.length < 2) continue;

      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (int i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].dx, pts[i].dy);
      }

      // Soft corridor glow underneath route polyline
      canvas.drawPath(
        path,
        Paint()
          ..color = routeColor.withOpacity(night ? 0.34 : 0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (7.0 * sim.zoomLevel).clamp(4.5, 11.0).toDouble()
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      // Crisp primary navigation line
      canvas.drawPath(
        path,
        Paint()
          ..color = routeColor.withOpacity(0.92)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (2.6 * sim.zoomLevel).clamp(2.0, 4.2).toDouble()
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

      // Animated directional progress pulses gliding along road segments
      for (int i = 0; i < pts.length - 1; i++) {
        final a = pts[i];
        final b = pts[i + 1];
        final t = (pulsePhase + i * 0.25) % 1.0;
        final dot = Offset.lerp(a, b, t)!;
        canvas.drawCircle(dot, 3.0, Paint()..color = Colors.white);
        canvas.drawCircle(
          dot,
          5.0,
          Paint()..color = routeColor.withOpacity(0.45),
        );
      }

      // Destination target beacon
      final dest = pts.last;
      final ringR = (6.0 + pulsePhase * 8.0).clamp(6.0, 15.0).toDouble();
      canvas.drawCircle(
        dest,
        ringR,
        Paint()
          ..color = routeColor.withOpacity((1.0 - pulsePhase) * 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
      canvas.drawCircle(dest, 4.5, Paint()..color = routeColor);
      canvas.drawCircle(dest, 2.0, Paint()..color = Colors.white);

      if (!sim.cleanRoadView &&
          v.destinationLabel != null &&
          v.destinationLabel!.isNotEmpty) {
        final badgeText = isPolice
            ? '🚓 ${v.destinationLabel}'
            : '🚑 ${v.destinationLabel}';
        _drawCollisionFreePill(
          canvas,
          badgeText,
          dest + const Offset(0, -16),
          placedLabels: placedLabels,
          canvasSize: canvasSize,
          bg: routeColor.withOpacity(0.94),
          fg: Colors.white,
          borderColor: Colors.white.withOpacity(0.6),
          fontSize: 8.2,
          bold: true,
        );
      }
    }
  }

  /// Overhead gantry traffic signal poles with realistic dual-lens (Red/Green) housings
  /// clearly showing North→South (GREEN) vs East→West (RED) signal states.
  void _drawGantryTrafficSignals(
    Canvas canvas,
    MapViewportTransform tx,
    bool night,
  ) {
    final armPaint = Paint()
      ..color = night ? const Color(0xFF94A3B8) : const Color(0xFF334155)
      ..strokeWidth = (1.8 * sim.zoomLevel).clamp(1.3, 3.0).toDouble()
      ..strokeCap = StrokeCap.round;

    for (final j in sim.mapPreset.intersections) {
      final c = j.center;

      // 4 cantilevered corner signal arms reaching over the 4 stop bars:
      // (poleWorld, headWorld, isGreen, isHorizontalHead)
      final arms = [
        (Offset(c.dx - 19.5, c.dy - 19.5), Offset(c.dx - 8.5, c.dy - 19.0), sim.nsSignalGreen, true), // N->S signal
        (Offset(c.dx + 19.5, c.dy + 19.5), Offset(c.dx + 8.5, c.dy + 19.0), sim.nsSignalGreen, true), // S->N signal
        (Offset(c.dx - 19.5, c.dy + 19.5), Offset(c.dx - 19.0, c.dy + 8.5), !sim.nsSignalGreen, false), // W->E signal
        (Offset(c.dx + 19.5, c.dy - 19.5), Offset(c.dx + 19.0, c.dy - 8.5), !sim.nsSignalGreen, false), // E->W signal
      ];

      for (final (poleW, headW, isGreen, isHorizontalHead) in arms) {
        final polePx = tx.worldToScreen(poleW);
        final headPx = tx.worldToScreen(headW);
        canvas.drawLine(polePx, headPx, armPaint);
        canvas.drawCircle(polePx, 2.4, Paint()..color = armPaint.color);

        final z = sim.zoomLevel.clamp(0.95, 1.5).toDouble();
        final housingW = (isHorizontalHead ? 15.0 : 8.2) * z;
        final housingH = (isHorizontalHead ? 8.2 : 15.0) * z;
        final housingRect = Rect.fromCenter(
          center: headPx,
          width: housingW,
          height: housingH,
        );
        final rrect = RRect.fromRectAndRadius(housingRect, Radius.circular(3.0 * z));
        canvas.drawRRect(rrect, Paint()..color = const Color(0xFF0F172A));
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = Colors.white.withOpacity(0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.9,
        );

        final offsetDelta = 3.2 * z;
        final redPos = isHorizontalHead
            ? headPx + Offset(-offsetDelta, 0)
            : headPx + Offset(0, -offsetDelta);
        final greenPos = isHorizontalHead
            ? headPx + Offset(offsetDelta, 0)
            : headPx + Offset(0, offsetDelta);

        final activePos = isGreen ? greenPos : redPos;
        final activeColor =
            isGreen ? const Color(0xFF22C55E) : const Color(0xFFEF4444);

        // Glowing halo around active lens (RED or GREEN)
        canvas.drawCircle(
          activePos,
          (night ? 8.5 : 6.0) * z,
          Paint()..color = activeColor.withOpacity(night ? 0.42 : 0.28),
        );

        // Red lens (bright when RED, dim dark-red when GREEN)
        canvas.drawCircle(
          redPos,
          2.6 * z,
          Paint()
            ..color = !isGreen
                ? const Color(0xFFEF4444)
                : const Color(0xFF450A0A),
        );
        // Green lens (bright when GREEN, dim dark-green when RED)
        canvas.drawCircle(
          greenPos,
          2.6 * z,
          Paint()
            ..color = isGreen
                ? const Color(0xFF22C55E)
                : const Color(0xFF052E16),
        );
        // Crisp bright core on active LED
        canvas.drawCircle(
          activePos,
          1.1 * z,
          Paint()..color = Colors.white.withOpacity(0.92),
        );
      }
    }
  }

  /// Simulated V2I Road-Side Units (`RSU-01..04 [SIM]`).
  void _drawSimulatedRsus(
    Canvas canvas,
    MapViewportTransform tx,
    bool night,
  ) {
    final rsuColor = const Color(0xFF06B6D4);
    for (int i = 0; i < sim.mapPreset.rsuPositions.length; i++) {
      final p = tx.worldToScreen(sim.mapPreset.rsuPositions[i]);
      final pulseR = (4.5 + pulsePhase * 8.0).clamp(4.5, 13.0).toDouble();
      canvas.drawCircle(
        p,
        pulseR,
        Paint()
          ..color = rsuColor.withOpacity((1.0 - pulsePhase) * 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      canvas.drawCircle(
        p,
        4.2,
        Paint()..color = night ? const Color(0xFF0F172A) : Colors.white,
      );
      canvas.drawCircle(
        p,
        4.2,
        Paint()
          ..color = rsuColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      canvas.drawCircle(p, 1.8, Paint()..color = rsuColor);

      if (sim.zoomLevel >= 1.25) {
        _drawText(
          canvas,
          'RSU-0${i + 1} [SIM]',
          p + const Offset(0, -10),
          color: night ? const Color(0xFF67E8F9) : const Color(0xFF0E7490),
          fontSize: 7.2,
          bold: true,
        );
      }
    }
  }

  /// Concentric cyan V2V signal wave ripples around vehicles currently participating
  /// in active 50m V2V links (4 crisp glowing rings — directly inspired by Reference Image 1!).
  void _drawV2VSignalRipples(
    Canvas canvas,
    MapViewportTransform tx,
    bool night,
  ) {
    final activeIds = <String>{};
    for (final l in sim.activeLinks) {
      if (l.accepted) {
        activeIds.add(l.fromId);
        activeIds.add(l.toId);
      }
    }

    for (final v in sim.vehicles) {
      final isLinked = activeIds.contains(v.id);
      final isSel = v.id == sim.selectedVehicleId;
      if (!isLinked && !isSel) continue;

      final center = tx.worldToScreen(v.position);
      final rippleColor =
          night ? const Color(0xFF22D3EE) : const Color(0xFF06B6D4);
      final baseR = tx.metersToPx(4.8).clamp(10.0, 22.0).toDouble();
      final ringCount = isLinked ? 4 : 2;

      for (int ring = 0; ring < ringCount; ring++) {
        final phase = (pulsePhase + ring / ringCount) % 1.0;
        final radius = baseR + phase * baseR * (isLinked ? 1.95 : 1.40);
        final alpha = ((1.0 - phase) * (isLinked ? (night ? 0.80 : 0.85) : 0.45))
            .clamp(0.0, 1.0)
            .toDouble();
        canvas.drawCircle(
          center,
          radius,
          Paint()
            ..color = rippleColor.withOpacity(alpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = (2.1 * sim.zoomLevel).clamp(1.5, 3.2).toDouble(),
        );
      }
    }
  }

  /// Day Mode (DITTO Reference Image 1): Crisp circular white/cyan Wi-Fi badge
  /// rendered directly on top of actively communicating vehicles inside the 4 cyan rings.
  void _drawDayModeV2VWifiBadges(Canvas canvas, MapViewportTransform tx) {
    final activeIds = <String>{};
    for (final l in sim.activeLinks) {
      if (l.accepted) {
        activeIds.add(l.fromId);
        activeIds.add(l.toId);
      }
    }
    for (final v in sim.vehicles) {
      if (!activeIds.contains(v.id)) continue;
      final center = tx.worldToScreen(v.position);
      final badgeR = (5.8 * sim.zoomLevel).clamp(4.8, 8.8).toDouble();
      canvas.drawCircle(
        center,
        badgeR,
        Paint()..color = Colors.white.withOpacity(0.94),
      );
      final wifiPaint = Paint()
        ..color = const Color(0xFF0891B2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(
          center: center + Offset(0, badgeR * 0.26),
          radius: badgeR * 0.62,
        ),
        -math.pi * 0.78,
        math.pi * 0.56,
        false,
        wifiPaint,
      );
      canvas.drawArc(
        Rect.fromCircle(
          center: center + Offset(0, badgeR * 0.26),
          radius: badgeR * 0.36,
        ),
        -math.pi * 0.78,
        math.pi * 0.56,
        false,
        wifiPaint,
      );
      canvas.drawCircle(
        center + Offset(0, badgeR * 0.32),
        1.1,
        Paint()..color = const Color(0xFF0891B2),
      );
    }
  }

  /// Actual 50m geodesic V2V links from `sim.activeLinks` with directional arrowheads,
  /// animated packets, and clear visual distinction between ACCEPTED and REJECTED links.
  void _drawActive50mV2VLinks(
    Canvas canvas,
    MapViewportTransform tx,
    bool night,
  ) {
    for (final link in sim.activeLinks) {
      final p1 = tx.worldToScreen(link.fromPos);
      final p2 = tx.worldToScreen(link.toPos);
      final isSelectedLink = link.fromId == sim.selectedVehicleId ||
          link.toId == sim.selectedVehicleId;

      final Color lineColor;
      final bool isHighRiskLink = link.riskLevel == SafetyRiskStatus.critical;
      final bool isMedRiskLink = link.riskLevel == SafetyRiskStatus.warning;
      final bool isLowRiskLink = link.riskLevel == SafetyRiskStatus.caution;
      final bool flashHigh = (pulsePhase * 6).floor().isEven;

      if (!link.accepted || isHighRiskLink) {
        lineColor = const Color(0xFFEF4444); // HIGH RISK emergency braking or rejected rogue link
      } else if (isMedRiskLink || link.isAlert) {
        lineColor = const Color(0xFFF97316); // MEDIUM RISK / warning link
      } else if (isLowRiskLink) {
        lineColor = const Color(0xFFFACC15); // LOW RISK approaching detected
      } else {
        lineColor =
            night ? const Color(0xFF22D3EE) : const Color(0xFF059669);
      }

      if (!link.accepted) {
        // Dashed crimson line for REJECTED V2V transmission
        _drawDashedSegment(
          canvas,
          p1,
          p2,
          Paint()
            ..color = lineColor.withOpacity(0.82)
            ..strokeWidth = isSelectedLink ? 2.0 : 1.4,
        );
      } else {
        final double riskAlpha = isHighRiskLink
            ? (flashHigh ? 0.98 : 0.45)
            : (isMedRiskLink ? 0.92 : (isSelectedLink ? 0.88 : 0.55));
        // Soft luminous glow + crisp accepted V2V line
        canvas.drawLine(
          p1,
          p2,
          Paint()
            ..color = lineColor.withOpacity(
                isHighRiskLink ? (flashHigh ? 0.48 : 0.18) : (night ? 0.24 : 0.15))
            ..strokeWidth = isHighRiskLink ? 7.5 : (isSelectedLink ? 5.0 : 3.2),
        );
        canvas.drawLine(
          p1,
          p2,
          Paint()
            ..color = lineColor.withOpacity(riskAlpha)
            ..strokeWidth = isHighRiskLink ? 2.6 : (isMedRiskLink ? 2.2 : (isSelectedLink ? 1.7 : 1.2)),
        );
      }

      // Animated directional BSM packets gliding along the link
      final tFwd = pulsePhase;
      final pktFwd = Offset.lerp(p1, p2, tFwd)!;
      canvas.drawCircle(
        pktFwd,
        isSelectedLink ? 3.2 : 2.3,
        Paint()..color = link.accepted ? Colors.white : const Color(0xFFFCA5A5),
      );
      canvas.drawCircle(
        pktFwd,
        isSelectedLink ? 5.2 : 3.8,
        Paint()..color = lineColor.withOpacity(0.45),
      );

      if (link.accepted) {
        // Reverse BSM packet showing bidirectional V2V exchange
        final tRev = (1.0 - pulsePhase);
        final pktRev = Offset.lerp(p1, p2, tRev)!;
        canvas.drawCircle(
          pktRev,
          isSelectedLink ? 2.4 : 1.8,
          Paint()..color = lineColor,
        );
      }

      // Show midpoint distance + risk tag for active risk links OR selected vehicle at zoom
      if (isHighRiskLink || isMedRiskLink || (isSelectedLink && sim.zoomLevel >= 1.20)) {
        final mid = Offset.lerp(p1, p2, 0.5)!;
        final String label;
        if (!link.accepted) {
          label = 'REJ ${link.distanceMeters.toStringAsFixed(0)}m';
        } else if (isHighRiskLink) {
          label = '🛑 HIGH ${link.distanceMeters.toStringAsFixed(0)}m'
              '${link.ttcSeconds != null ? " · ${link.ttcSeconds!.toStringAsFixed(1)}s" : ""}';
        } else if (isMedRiskLink) {
          label = '⚠ MED ${link.distanceMeters.toStringAsFixed(0)}m'
              '${link.ttcSeconds != null ? " · ${link.ttcSeconds!.toStringAsFixed(1)}s" : ""}';
        } else {
          label = '${link.distanceMeters.toStringAsFixed(0)}m';
        }
        _drawPillText(
          canvas,
          label,
          mid,
          bg: (night ? const Color(0xFF0F172A) : Colors.white).withOpacity(0.92),
          fg: lineColor,
          borderColor: lineColor.withOpacity(0.70),
          fontSize: isHighRiskLink || isMedRiskLink ? 7.6 : 7.2,
          bold: true,
        );
      }
    }
  }

  /// Renders smooth motion trails for moving vehicles + confirmed rogue detection pin
  /// & roaming path (NEVER draws unverified allegations as confirmed attacks!).
  void _drawVehicleTrailsAndRoguePaths(
    Canvas canvas,
    MapViewportTransform tx,
    bool night,
    List<Rect> placedLabels,
    Size canvasSize,
  ) {
    for (final v in sim.vehicles) {
      if (v.trailPoints.length >= 2) {
        for (int i = 1; i < v.trailPoints.length; i++) {
          final frac = i / v.trailPoints.length;
          final p1 = tx.worldToScreen(v.trailPoints[i - 1]);
          final p2 = tx.worldToScreen(v.trailPoints[i]);
          final trailColor = v.isAttacking
              ? const Color(0xFFEF4444)
              : (v.isSpeedingUpToAvoid ? const Color(0xFF06B6D4) : v.color);
          canvas.drawLine(
            p1,
            p2,
            Paint()
              ..color = trailColor
                  .withOpacity((frac * (v.isAttacking ? 0.65 : (night ? 0.36 : 0.24)))
                      .clamp(0.0, 1.0)
                      .toDouble())
              ..strokeWidth = (v.isAttacking ? 2.6 : 1.8) * frac + 0.5
              ..strokeCap = StrokeCap.round,
          );
        }
      }

      // Confirmed attacking rogue vehicle: Detection Location Pin & Roaming Area Ring
      if (v.isAttacking && v.detectionPosition != null) {
        final detPx = tx.worldToScreen(v.detectionPosition!);
        canvas.drawCircle(
          detPx,
          5.5,
          Paint()..color = const Color(0xFFDC2626).withOpacity(0.25),
        );
        canvas.drawCircle(
          detPx,
          3.4,
          Paint()..color = const Color(0xFFDC2626),
        );
        canvas.drawCircle(detPx, 1.4, Paint()..color = Colors.white);

        if (sim.zoomLevel >= 1.1) {
          _drawCollisionFreePill(
            canvas,
            'DETECTED ${v.licensePlate}',
            detPx + const Offset(0, -13),
            placedLabels: placedLabels,
            canvasSize: canvasSize,
            bg: const Color(0xFF991B1B).withOpacity(0.92),
            fg: Colors.white,
            borderColor: const Color(0xFFFCA5A5),
            fontSize: 7.4,
            bold: true,
          );
        }
      }
    }
  }

  /// Renders realistic top-down sculpted vehicles for all 7 categories with:
  /// - Soft ground shadow, tapered hood/trunk, front & rear tinted windshields,
  ///   side mirrors, wheels, headlights (+ Night headlight illumination cones!),
  ///   bright red brake lights, police red/blue lightbars & night light pools,
  ///   ambulance roof cross, and dynamic speed-variation chevrons.
  void _drawRealisticTopDownVehicle(
    Canvas canvas,
    MapViewportTransform tx,
    SimVehicle v,
    bool night,
  ) {
    final pos = tx.worldToScreen(v.position);
    final isSelected = v.id == sim.selectedVehicleId;
    final bool isVan = v.role == 'ambulance' || v.role == 'suspicious';
    final len = tx
        .metersToPx(isVan ? 7.4 : 6.8)
        .clamp(17.0, 48.0)
        .toDouble();
    final wid = tx
        .metersToPx(isVan ? 3.6 : 3.3)
        .clamp(9.5, 24.0)
        .toDouble();

    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(v.headingRad);

    // 1. Night Mode Headlight Illumination Cones (warm-white dual beams forward!)
    if (night && !v.isCrashed) {
      final beamLen = len * 2.35;
      final beamPath = Path()
        ..moveTo(len * 0.44, -wid * 0.28)
        ..lineTo(len * 0.44 + beamLen, -wid * 1.15)
        ..lineTo(len * 0.44 + beamLen, wid * 1.15)
        ..lineTo(len * 0.44, wid * 0.28)
        ..close();
      canvas.drawPath(
        beamPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              const Color(0xFFFEF9C3).withOpacity(0.42),
              const Color(0xFFFEF9C3).withOpacity(0.0),
            ],
          ).createShader(
            Rect.fromLTWH(len * 0.4, -wid * 1.2, beamLen, wid * 2.4),
          ),
      );
    }

    // 2. Police & Ambulance Emergency Light Pools on Asphalt (especially vivid at Night!)
    if (v.role == 'police') {
      final flashRed = (pulsePhase * 4).floor().isEven;
      final poolColor =
          flashRed ? const Color(0xFFEF4444) : const Color(0xFF3B82F6);
      canvas.drawCircle(
        Offset.zero,
        len * (night ? 1.15 : 0.72),
        Paint()..color = poolColor.withOpacity(night ? 0.28 : 0.14),
      );
    } else if (v.role == 'ambulance' && v.emergencyCredentialVerified) {
      final flash = (pulsePhase * 4).floor().isEven;
      canvas.drawCircle(
        Offset.zero,
        len * (night ? 1.05 : 0.65),
        Paint()
          ..color = (flash ? const Color(0xFFEF4444) : const Color(0xFF38BDF8))
              .withOpacity(night ? 0.24 : 0.12),
      );
    }

    // 3. Selected Car Halo OR Rogue Confirmed Attack Halo
    if (isSelected) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: len + 10, height: wid + 9),
        Paint()
          ..color = (night ? const Color(0xFF38BDF8) : const Color(0xFF7C3AED))
              .withOpacity(0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }
    if (v.isAttacking) {
      final pulseR = len * (0.78 + pulsePhase * 0.35);
      canvas.drawCircle(
        Offset.zero,
        pulseR,
        Paint()
          ..color = const Color(0xFFEF4444)
              .withOpacity((1.0 - pulsePhase) * 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    }

    // 4. Soft Ground Drop Shadow
    final bodyRect = Rect.fromCenter(center: Offset.zero, width: len, height: wid);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        bodyRect.shift(const Offset(1.8, 2.2)),
        Radius.circular(wid * 0.34),
      ),
      Paint()..color = Colors.black.withOpacity(night ? 0.55 : 0.26),
    );

    // 5. Four Wheels (subtle dark tires tucked along body edge)
    final wheelPaint = Paint()..color = const Color(0xFF0F172A);
    final wLen = len * 0.19;
    final wWid = wid * 0.12;
    for (final wx in [-len * 0.28, len * 0.26]) {
      for (final wy in [-wid * 0.48, wid * 0.48]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(wx, wy), width: wLen, height: wWid),
            const Radius.circular(1.2),
          ),
          wheelPaint,
        );
      }
    }

    // 6. Side Mirrors
    final mirrorColor = _vehicleBodyColor(v);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(len * 0.10, -wid * 0.55),
        width: len * 0.09,
        height: wid * 0.14,
      ),
      Paint()..color = mirrorColor,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(len * 0.10, wid * 0.55),
        width: len * 0.09,
        height: wid * 0.14,
      ),
      Paint()..color = mirrorColor,
    );

    // 7. Sculpted Car Body
    final bodyRRect = RRect.fromRectAndRadius(
      bodyRect,
      Radius.circular(wid * 0.34),
    );
    canvas.drawRRect(bodyRRect, Paint()..color = mirrorColor);

    // Subtle metallic roof highlight gradient
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        bodyRect.deflate(1.2),
        Radius.circular(wid * 0.28),
      ),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withOpacity(0.28),
            Colors.transparent,
            Colors.black.withOpacity(0.18),
          ],
        ).createShader(bodyRect),
    );

    // Body crisp border (red warning rim if attacking/crashed)
    canvas.drawRRect(
      bodyRRect,
      Paint()
        ..color = v.isAttacking || v.isCrashed
            ? const Color(0xFFEF4444)
            : Colors.black.withOpacity(0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = v.isAttacking || v.isCrashed ? 1.6 : 0.85,
    );

    // 8. Front & Rear Tinted Windshields + Glossy Glass Specular + Cabin Roof
    final glassColor = const Color(0xFF0F172A).withOpacity(0.86);
    // Front windshield
    final frontGlassRect = Rect.fromCenter(
      center: Offset(len * 0.16, 0),
      width: len * 0.20,
      height: wid * 0.74,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(frontGlassRect, Radius.circular(wid * 0.14)),
      Paint()..color = glassColor,
    );
    // Glossy diagonal glass reflection highlight
    canvas.drawLine(
      Offset(frontGlassRect.left + 1.5, frontGlassRect.top + 1.5),
      Offset(frontGlassRect.right - 1.5, frontGlassRect.top + frontGlassRect.height * 0.42),
      Paint()
        ..color = Colors.white.withOpacity(0.32)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
    // Rear windshield
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(-len * 0.25, 0),
          width: len * 0.14,
          height: wid * 0.68,
        ),
        Radius.circular(wid * 0.12),
      ),
      Paint()..color = glassColor,
    );
    // Cabin roof panel (Pearl-white hero EV with dark panoramic glass roof in Ref Image 2!)
    final bool isHero = v.role == 'host' || v.id == sim.selectedVehicleId;
    final roofColor = isHero
        ? const Color(0xFF1E293B) // Panoramic dark glass roof on pearl-white hero EV
        : (v.role == 'police'
            ? const Color(0xFFF8FAFC)
            : (v.role == 'ambulance'
                ? const Color(0xFFFFFFFF)
                : Color.lerp(mirrorColor, Colors.white, 0.18)!));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(-len * 0.04, 0),
          width: len * 0.30,
          height: wid * 0.66,
        ),
        Radius.circular(wid * 0.12),
      ),
      Paint()..color = roofColor,
    );

    // 9. Category-Specific Roof Signatures (Ref Image 2 green hood badge / Ref Image 1 Wi-Fi icon!)
    if (isHero && !v.isAttacking && v.role != 'police' && v.role != 'ambulance') {
      // Emerald autonomous hood emblem on pearl-white hero SUV (DITTO Ref Image 2!)
      canvas.drawCircle(
        Offset(len * 0.32, 0),
        (wid * 0.13).clamp(1.6, 3.0).toDouble(),
        Paint()..color = const Color(0xFF22C55E),
      );
    } else if (v.role == 'police') {
      final flashRed = (pulsePhase * 4).floor().isEven;
      // Red/Blue LED Lightbar
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(len * 0.02, -wid * 0.18),
            width: len * 0.08,
            height: wid * 0.30,
          ),
          const Radius.circular(1.2),
        ),
        Paint()
          ..color =
              flashRed ? const Color(0xFFEF4444) : const Color(0xFF7F1D1D),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(len * 0.02, wid * 0.18),
            width: len * 0.08,
            height: wid * 0.30,
          ),
          const Radius.circular(1.2),
        ),
        Paint()
          ..color =
              flashRed ? const Color(0xFF1E3A8A) : const Color(0xFF3B82F6),
      );
    } else if (v.role == 'ambulance') {
      // Red emergency stripe & medical roof cross
      final crossPaint = Paint()
        ..color = const Color(0xFFDC2626)
        ..strokeWidth = (wid * 0.14).clamp(1.4, 2.6).toDouble();
      final cr = (wid * 0.22).clamp(2.2, 4.4).toDouble();
      canvas.drawLine(Offset(-len * 0.05 - cr, 0), Offset(-len * 0.05 + cr, 0), crossPaint);
      canvas.drawLine(Offset(-len * 0.05, -cr), Offset(-len * 0.05, cr), crossPaint);
    } else if (v.isAutonomous && !v.isAttacking) {
      // Sleek LiDAR dome / autonomous cyan beacon on roof
      canvas.drawCircle(
        Offset(-len * 0.02, 0),
        (wid * 0.14).clamp(1.6, 3.0).toDouble(),
        Paint()..color = const Color(0xFF22D3EE),
      );
    }

    // 10. Crisp Front Headlights
    final hlPaint = Paint()
      ..color = night ? const Color(0xFFFEF08A) : const Color(0xFFFEF9C3);
    canvas.drawCircle(Offset(len * 0.46, -wid * 0.28), 1.4, hlPaint);
    canvas.drawCircle(Offset(len * 0.46, wid * 0.28), 1.4, hlPaint);

    // 11. Glowing Red Brake Lights (intensify dramatically when decelerating, slowing for accident, or stopped!)
    final braking = v.isSlowingToAvoid ||
        v.isSpeedReducedForAccident ||
        v.isStopped ||
        v.isCrashed ||
        v.currentSpeedKmh < v.previousSpeedKmh - 0.6;
    final brakeGlowR = braking ? (night ? 5.5 : 3.5) : 1.5;
    if (braking) {
      canvas.drawCircle(
        Offset(-len * 0.48, -wid * 0.28),
        brakeGlowR,
        Paint()..color = const Color(0xFFEF4444).withOpacity(0.55),
      );
      canvas.drawCircle(
        Offset(-len * 0.48, wid * 0.28),
        brakeGlowR,
        Paint()..color = const Color(0xFFEF4444).withOpacity(0.55),
      );
    }
    final tlPaint = Paint()
      ..color = braking ? const Color(0xFFFF2D2D) : const Color(0xFFB91C1C);
    canvas.drawCircle(Offset(-len * 0.46, -wid * 0.28), 1.35, tlPaint);
    canvas.drawCircle(Offset(-len * 0.46, wid * 0.28), 1.35, tlPaint);

    // 12. Subtle Autonomous Speed-Up (cyan ↑ ahead) / Brake (red ↓ behind) Chevrons
    if (v.isSpeedingUpToAvoid) {
      final chevPaint = Paint()
        ..color = const Color(0xFF22D3EE)
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      final tipX = len * 0.68 + pulsePhase * 4.0;
      canvas.drawLine(Offset(tipX - 3.5, -3.5), Offset(tipX, 0), chevPaint);
      canvas.drawLine(Offset(tipX - 3.5, 3.5), Offset(tipX, 0), chevPaint);
    } else if (v.isSlowingToAvoid && !v.isCrashed) {
      final brakeChev = Paint()
        ..color = const Color(0xFFEF4444)
        ..strokeWidth = 1.7
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      final rearX = -len * 0.68;
      canvas.drawLine(Offset(rearX + 3.0, -3.2), Offset(rearX, 0), brakeChev);
      canvas.drawLine(Offset(rearX + 3.0, 3.2), Offset(rearX, 0), brakeChev);
    }

    canvas.restore();
  }

  Color _vehicleBodyColor(SimVehicle v) {
    if (v.role == 'host' || v.id == sim.selectedVehicleId) {
      return const Color(0xFFF8FAFC); // Pearl-white autonomous hero SUV (Ref Image 2!)
    }
    if (v.role == 'police') return const Color(0xFF1E3A8A);
    if (v.role == 'ambulance') return const Color(0xFFF8FAFC);
    if (v.isAttacking) return const Color(0xFFB91C1C);
    return v.color;
  }

  /// Renders impact flash burst, red accident detection boundary, exact timestamp,
  /// and distinct color highlights for responsible vs affected vehicles!
  void _drawConfirmedAccidents(
    Canvas canvas,
    MapViewportTransform tx,
    bool night,
    List<Rect> placedLabels,
    Size canvasSize,
  ) {
    final bool hasCrashedCars = sim.vehicles.any((v) => v.isCrashed);
    if (sim.smartTrafficScenarioActive && !hasCrashedCars) {
      return;
    }

    // 1. Separate color-coded highlight rings around both crashed vehicles (Violator = Red, Affected = Cyan/Amber)
    for (final v in sim.vehicles) {
      if (!v.isCrashed) continue;
      final vp = tx.worldToScreen(v.position);
      final bool isViolator = v.isRedLightViolator || v.role == 'rogue';
      final ringColor =
          isViolator ? const Color(0xFFEF4444) : const Color(0xFF38BDF8);
      final ringR = tx.metersToPx(5.2).clamp(11.0, 22.0).toDouble();
      canvas.drawCircle(
        vp,
        ringR,
        Paint()..color = ringColor.withOpacity(0.18),
      );
      canvas.drawCircle(
        vp,
        ringR,
        Paint()
          ..color = ringColor.withOpacity(0.95)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    }

    final seenCenters = <Offset>[];
    for (final rpt in sim.accidentReports) {
      final p = tx.worldToScreen(rpt.worldPosition);
      if (seenCenters.any((c) => (c - p).distance < 18.0)) continue;
      seenCenters.add(p);

      // 2. Visible Collision Impact Flash Animation (first 1.8 seconds on impact!)
      if (sim.impactFlashAgeSec < 1.8) {
        final t = (sim.impactFlashAgeSec / 1.8).clamp(0.0, 1.0).toDouble();
        final flashR = tx.metersToPx(4.0 + t * 22.0);
        canvas.drawCircle(
          p,
          flashR,
          Paint()
            ..shader = RadialGradient(
              colors: [
                Colors.white.withOpacity(((1.0 - t) * 0.90).clamp(0.0, 1.0)),
                const Color(0xFFFACC15).withOpacity(((1.0 - t) * 0.65).clamp(0.0, 1.0)),
                const Color(0xFFEF4444).withOpacity(0.0),
              ],
            ).createShader(Rect.fromCircle(center: p, radius: flashR)),
        );
        canvas.drawCircle(
          p,
          flashR * 1.15,
          Paint()
            ..color = const Color(0xFFEF4444).withOpacity(((1.0 - t) * 0.90).clamp(0.0, 1.0))
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.0,
        );
      }

      // 3. Red Accident Detection Boundary enclosing the blocked intersection zone
      final boundaryRect = tx.worldRectToScreen(
        Rect.fromCenter(center: rpt.worldPosition, width: 22.0, height: 18.0),
      );
      final boundaryRRect =
          RRect.fromRectAndRadius(boundaryRect, const Radius.circular(6));
      canvas.drawRRect(
        boundaryRRect,
        Paint()..color = const Color(0xFFDC2626).withOpacity(0.10),
      );
      canvas.drawRRect(
        boundaryRRect,
        Paint()
          ..color = const Color(0xFFEF4444).withOpacity(0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );

      // 4. Pulsing hazard beacon + exact accident timestamp pill cleanly above boundary
      final outerR = (10.0 + pulsePhase * 12.0).clamp(10.0, 24.0).toDouble();
      canvas.drawCircle(
        p,
        outerR,
        Paint()
          ..color = const Color(0xFFEA580C)
              .withOpacity((1.0 - pulsePhase) * 0.80)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
      canvas.drawCircle(
        p,
        7.5,
        Paint()..color = const Color(0xFFDC2626).withOpacity(0.95),
      );
      _drawText(
        canvas,
        '!',
        p,
        color: Colors.white,
        fontSize: 10.0,
        bold: true,
      );

      final ts = rpt.timestamp;
      final tsStr =
          '${ts.hour.toString().padLeft(2, "0")}:${ts.minute.toString().padLeft(2, "0")}:${ts.second.toString().padLeft(2, "0")}';
      _drawCollisionFreePill(
        canvas,
        'ACCIDENT $tsStr · OBB-SAT',
        Offset(boundaryRect.center.dx, boundaryRect.top - 10),
        anchorTarget: p,
        placedLabels: placedLabels,
        canvasSize: canvasSize,
        bg: const Color(0xFF991B1B).withOpacity(0.95),
        fg: Colors.white,
        borderColor: const Color(0xFFFCA5A5),
        fontSize: 7.8,
        bold: true,
        forceDraw: true,
      );
    }
  }

  /// Zoom-aware, overlap-free license plate & status badges.
  /// Priority order: Selected vehicle -> Attacking/Crashed -> Emergency -> Others.
  void _drawNonOverlappingVehicleLabels(
    Canvas canvas,
    MapViewportTransform tx,
    bool night,
    List<Rect> placedLabels,
    Size canvasSize,
  ) {
    final ordered = List<SimVehicle>.from(sim.vehicles)
      ..sort((a, b) {
        int score(SimVehicle v) {
          if (v.id == sim.selectedVehicleId) return 0;
          if (v.isAttacking || v.isCrashed) return 1;
          if (v.isEmergency) return 2;
          return 3;
        }
        return score(a).compareTo(score(b));
      });

    final bool showDetail = sim.zoomLevel >= 1.25;

    for (final v in ordered) {
      // Clean cinematic view (DITTO Reference Image 2): hide routine plate pills unless Labels: ON!
      // Always display critical Rogue Attack & Crash Stop badges so security alerts stay visible.
      if (!sim.showMapLabels && !v.isAttacking && !v.isCrashed) {
        continue;
      }
      final pos = tx.worldToScreen(v.position);
      final isSel = v.id == sim.selectedVehicleId;

      String labelText = v.licensePlate;
      if (v.isAttacking) {
        labelText = '⚠ ${v.licensePlate} · ROGUE';
      } else if (v.isCrashed) {
        labelText = '✕ ${v.licensePlate} · STOP';
      } else if (showDetail || isSel) {
        final spd = '${v.currentSpeedKmh.round()} km/h';
        if (v.isSpeedingUpToAvoid) {
          labelText = '${v.licensePlate} · ↑ $spd';
        } else if (v.isSlowingToAvoid) {
          labelText = '${v.licensePlate} · ↓ $spd';
        } else if (v.role == 'police' && v.policeTargetId != null) {
          labelText = '${v.licensePlate} · INTERCEPT';
        } else {
          labelText = '${v.licensePlate} · $spd';
        }
      }

      final Color bg;
      final Color border;
      if (v.isAttacking) {
        bg = const Color(0xFFDC2626).withOpacity(0.94);
        border = const Color(0xFFFCA5A5);
      } else if (v.isCrashed) {
        bg = const Color(0xFFEA580C).withOpacity(0.94);
        border = const Color(0xFFFED7AA);
      } else if (v.isSpeedingUpToAvoid) {
        bg = const Color(0xFF0E7490).withOpacity(0.94);
        border = const Color(0xFF67E8F9);
      } else if (isSel) {
        bg = const Color(0xFF0F172A).withOpacity(0.94);
        border = const Color(0xFF38BDF8);
      } else {
        bg = (night ? const Color(0xFF0F172A) : const Color(0xFF1E293B))
            .withOpacity(0.86);
        border = v.color.withOpacity(0.75);
      }

      _drawCollisionFreePill(
        canvas,
        labelText,
        pos + const Offset(0, -18),
        anchorTarget: pos,
        placedLabels: placedLabels,
        canvasSize: canvasSize,
        bg: bg,
        fg: Colors.white,
        borderColor: border,
        fontSize: (isSel ? 8.4 : 7.6),
        bold: true,
        forceDraw: isSel || v.isAttacking || v.isCrashed,
      );
    }
  }

  /// Screen-space collision-avoiding pill placement: tests 4 offsets around the anchor
  /// so badges NEVER stack on top of each other or clip outside the map canvas.
  void _drawCollisionFreePill(
    Canvas canvas,
    String text,
    Offset preferredCenter, {
    Offset? anchorTarget,
    required List<Rect> placedLabels,
    required Size canvasSize,
    required Color bg,
    required Color fg,
    required Color borderColor,
    required double fontSize,
    bool bold = true,
    bool forceDraw = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: fg,
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          letterSpacing: 0.25,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    final padH = 5.5;
    final padV = 2.4;
    final w = tp.width + padH * 2;
    final h = tp.height + padV * 2;

    final base = anchorTarget ?? (preferredCenter + const Offset(0, 18));
    final candidates = <Offset>[
      preferredCenter,
      base + const Offset(0, 19),
      base + Offset(w * 0.5 + 14, 0),
      base + Offset(-w * 0.5 - 14, 0),
      preferredCenter + const Offset(0, -16),
    ];

    Rect? chosenRect;
    for (final c in candidates) {
      final clampedX = c.dx.clamp(w * 0.5 + 4, math.max(w * 0.5 + 4, canvasSize.width - w * 0.5 - 4)).toDouble();
      final clampedY = c.dy.clamp(h * 0.5 + 4, math.max(h * 0.5 + 4, canvasSize.height - h * 0.5 - 4)).toDouble();
      final rect = Rect.fromCenter(center: Offset(clampedX, clampedY), width: w, height: h);
      final overlaps = placedLabels.any((r) => r.inflate(2.0).overlaps(rect));
      if (!overlaps) {
        chosenRect = rect;
        break;
      }
    }

    if (chosenRect == null) {
      if (!forceDraw) return;
      final clampedX = preferredCenter.dx
          .clamp(w * 0.5 + 4, math.max(w * 0.5 + 4, canvasSize.width - w * 0.5 - 4))
          .toDouble();
      final clampedY = preferredCenter.dy
          .clamp(h * 0.5 + 4, math.max(h * 0.5 + 4, canvasSize.height - h * 0.5 - 4))
          .toDouble();
      chosenRect = Rect.fromCenter(
        center: Offset(clampedX, clampedY),
        width: w,
        height: h,
      );
    }

    placedLabels.add(chosenRect);

    final rrect = RRect.fromRectAndRadius(chosenRect, const Radius.circular(5));
    canvas.drawRRect(rrect, Paint()..color = bg);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.95,
    );
    tp.paint(
      canvas,
      Offset(
        chosenRect.center.dx - tp.width * 0.5,
        chosenRect.center.dy - tp.height * 0.5,
      ),
    );
  }

  void _drawDashedCircle(
    Canvas canvas,
    Offset center,
    double radius,
    Paint paint, {
    double dashRad = 0.12,
    double gapRad = 0.08,
  }) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    for (double a = 0; a < 2 * math.pi; a += dashRad + gapRad) {
      canvas.drawArc(rect, a, dashRad, false, paint);
    }
  }

  void _drawDashedSegment(
    Canvas canvas,
    Offset p1,
    Offset p2,
    Paint paint,
  ) {
    final total = (p2 - p1).distance;
    if (total < 1.0) return;
    const dash = 5.0;
    const gap = 4.0;
    final dir = (p2 - p1) / total;
    for (double d = 0; d < total; d += dash + gap) {
      final end = math.min(d + dash, total);
      canvas.drawLine(p1 + dir * d, p1 + dir * end, paint);
    }
  }

  @override
  bool shouldRepaint(covariant DynamicVanetOverlayPainter old) {
    return old.sim != sim || old.pulsePhase != pulsePhase;
  }
}

// =============================================================================
// SHARED TEXT HELPERS & BACKWARDS-COMPATIBLE SINGLE-PAINTER FACADE
// =============================================================================
void _drawText(
  Canvas canvas,
  String text,
  Offset center, {
  required Color color,
  required double fontSize,
  bool bold = false,
  double? maxWidth,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: color,
        fontSize: fontSize,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth ?? double.infinity);

  tp.paint(
    canvas,
    Offset(center.dx - tp.width * 0.5, center.dy - tp.height * 0.5),
  );
}

void _drawPillText(
  Canvas canvas,
  String text,
  Offset center, {
  required Color bg,
  required Color fg,
  required Color borderColor,
  required double fontSize,
  bool bold = false,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: fg,
        fontSize: fontSize,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();

  final rect = Rect.fromCenter(
    center: center,
    width: tp.width + 10,
    height: tp.height + 4.5,
  );
  final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(5));
  canvas.drawRRect(rrect, Paint()..color = bg);
  canvas.drawRRect(
    rrect,
    Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85,
  );
  tp.paint(
    canvas,
    Offset(center.dx - tp.width * 0.5, center.dy - tp.height * 0.5),
  );
}

/// Backwards-compatible combined painter delegating to the two-layer architecture.
/// Prefer stacking `StaticSahiwalMapPainter` + `DynamicVanetOverlayPainter` in
/// separate `RepaintBoundary` widgets for optimal 60 FPS performance.
class CityVanetMapPainter extends CustomPainter {
  final SimulationState sim;
  final double pulsePhase;

  const CityVanetMapPainter({
    required this.sim,
    required this.pulsePhase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final focus = sim.followSelectedCar
        ? (sim.smoothCameraFocus ?? sim.selectedVehicle.position)
        : null;
    StaticSahiwalMapPainter(
      map: sim.mapPreset,
      isNightMode: sim.isNightMode,
      zoomLevel: sim.zoomLevel,
      focusWorldMeters: focus,
      panOffsetMeters: sim.panOffsetMeters,
      showMapLabels: sim.showMapLabels,
    ).paint(canvas, size);
    DynamicVanetOverlayPainter(
      sim: sim,
      pulsePhase: pulsePhase,
    ).paint(canvas, size);
  }

  @override
  bool shouldRepaint(covariant CityVanetMapPainter old) =>
      old.sim != sim || old.pulsePhase != pulsePhase;
}
