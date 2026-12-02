import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/features/simulation/models/simulation_models.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';

/// Live 300m Situational Awareness Radar & Geodesic Peer List synced to Sahiwal Simulation.
class NearbyVehiclesScreen extends ConsumerStatefulWidget {
  const NearbyVehiclesScreen({super.key});

  @override
  ConsumerState<NearbyVehiclesScreen> createState() =>
      _NearbyVehiclesScreenState();
}

class _NearbyVehiclesScreenState extends ConsumerState<NearbyVehiclesScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _radarController;
  String _filter = 'ALL'; // ALL, V2V_50M, THREATS, EMERGENCY, TRUSTED

  @override
  void initState() {
    super.initState();
    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _radarController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sim = ref.watch(simulationProvider);
    final ego = sim.selectedVehicle;

    final List<(SimVehicle, double)> peersWithDist = [];
    for (final v in sim.vehicles) {
      if (v.id == ego.id) continue;
      final d = sim.mapPreset.geodesicDistanceMeters(ego.position, v.position);
      if (d <= 300.0) {
        peersWithDist.add((v, d));
      }
    }
    peersWithDist.sort((a, b) => a.$2.compareTo(b.$2));

    final v2v50Count = peersWithDist.where((p) => p.$2 <= 50.0).length;

    final filtered = peersWithDist.where((entry) {
      final v = entry.$1;
      final d = entry.$2;
      if (_filter == 'V2V_50M') return d <= 50.0;
      if (_filter == 'THREATS') {
        return v.isAttacking || v.role == 'rogue' || v.trustScore < 80.0;
      }
      if (_filter == 'EMERGENCY') return v.isEmergency;
      if (_filter == 'TRUSTED') {
        return v.trustScore >= 80.0 && !v.isEmergency && !v.isAttacking;
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        title: Text(
          'Nearby Vehicles (${ego.id})',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Live Geodesic 300m / 50m V2V Radar Scope
          Container(
            height: 205,
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFF1E293B), width: 1.5),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  AnimatedBuilder(
                    animation: _radarController,
                    builder: (_, __) => CustomPaint(
                      size: const Size(double.infinity, 205),
                      painter: _LiveGeodesicRadarPainter(
                        sweep: _radarController.value,
                        ego: ego,
                        peers: peersWithDist,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 12,
                    left: 14,
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFF10B981),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '300m Radar · $v2v50Count in 50m V2V · ${peersWithDist.length} Total',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    bottom: 10,
                    left: 14,
                    right: 14,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _legendDot('Trusted', const Color(0xFF10B981)),
                        const SizedBox(width: 12),
                        _legendDot('Suspicious', const Color(0xFFF59E0B)),
                        const SizedBox(width: 12),
                        _legendDot('Malicious', const Color(0xFFEF4444)),
                        const SizedBox(width: 12),
                        _legendDot('Emergency', const Color(0xFF38BDF8)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip('ALL', 'All 300m (${peersWithDist.length})'),
                const SizedBox(width: 8),
                _filterChip('V2V_50M', '50m V2V ($v2v50Count)'),
                const SizedBox(width: 8),
                _filterChip('THREATS', 'Threats'),
                const SizedBox(width: 8),
                _filterChip('EMERGENCY', 'Emergency'),
                const SizedBox(width: 8),
                _filterChip('TRUSTED', 'Trusted'),
              ],
            ),
          ),

          const SizedBox(height: 14),

          Text(
            'Live Geodesic Peers Around ${ego.id} [${ego.licensePlate}]',
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.bold,
              fontSize: 14.5,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 10),

          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              child: Text(
                'No matching vehicles in range right now.',
                style: GoogleFonts.outfit(
                    fontSize: 12, color: AppTheme.textSecondary),
              ),
            )
          else
            ...filtered.map((entry) =>
                _buildVehicleCard(context, entry.$1, entry.$2)),
        ],
      ),
    );
  }

  Widget _buildVehicleCard(
      BuildContext context, SimVehicle vehicle, double distanceMeters) {
    final isMalicious = vehicle.isAttacking || vehicle.trustScore < 40.0;
    final isSuspicious = !isMalicious && vehicle.trustScore < 80.0;
    final isEmergency = vehicle.isEmergency;
    final in50m = distanceMeters <= 50.0;

    final Color statusColor = isEmergency
        ? const Color(0xFF0284C7)
        : (isMalicious
            ? AppTheme.error
            : (isSuspicious ? const Color(0xFFD97706) : AppTheme.safe));

    final String statusLabel = isEmergency
        ? (vehicle.emergencyCredentialVerified ? 'VERIFIED EMG' : 'UNVERIFIED')
        : (isMalicious
            ? 'MALICIOUS'
            : (isSuspicious ? 'SUSPICIOUS' : 'TRUSTED'));

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: statusColor.withOpacity(0.38),
          width: (isMalicious || isEmergency) ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isEmergency
                      ? (vehicle.role == 'police'
                          ? Icons.local_police_rounded
                          : Icons.local_hospital_rounded)
                      : (isMalicious || isSuspicious
                          ? Icons.warning_amber_rounded
                          : Icons.directions_car_rounded),
                  color: statusColor,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${vehicle.id} [${vehicle.licensePlate}]',
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            statusLabel,
                            style: GoogleFonts.outfit(
                              color: statusColor,
                              fontSize: 9.2,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (in50m)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withOpacity(0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '50m V2V LINK',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF047857),
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${distanceMeters.toStringAsFixed(1)}m · ${vehicle.currentSpeedKmh.round()} km/h · Hdg ${vehicle.headingDeg.round()}° ${vehicle.compassDir}${vehicle.attackType != "None" ? " · ${vehicle.attackType}" : ""}',
                      style: GoogleFonts.outfit(
                        color: AppTheme.textSecondary,
                        fontSize: 11.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Dynamic Trust',
                          style: GoogleFonts.outfit(
                              fontSize: 11, color: AppTheme.textSecondary),
                        ),
                        Text(
                          '${vehicle.trustScore.toStringAsFixed(0)}%',
                          style: GoogleFonts.outfit(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: statusColor),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: (vehicle.trustScore / 100.0)
                            .clamp(0.0, 1.0)
                            .toDouble(),
                        minHeight: 6,
                        backgroundColor: AppTheme.border.withOpacity(0.5),
                        valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: statusColor,
                  side: BorderSide(color: statusColor.withOpacity(0.6)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.psychology_rounded, size: 15),
                label: Text(
                  'Explain AI',
                  style: GoogleFonts.outfit(
                      fontSize: 11.2, fontWeight: FontWeight.bold),
                ),
                onPressed: () => context.push('/driver/xai/${vehicle.id}'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String key, String label) {
    final selected = _filter == key;
    return InkWell(
      onTap: () => setState(() => _filter = key),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: selected ? AppTheme.primary : AppTheme.border),
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 11.5,
            fontWeight: FontWeight.bold,
            color: selected ? Colors.white : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _legendDot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.outfit(
            color: Colors.white70,
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _LiveGeodesicRadarPainter extends CustomPainter {
  final double sweep;
  final SimVehicle ego;
  final List<(SimVehicle, double)> peers;

  _LiveGeodesicRadarPainter({
    required this.sweep,
    required this.ego,
    required this.peers,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.50);
    final maxR = math.min(size.width, size.height) * 0.39;

    final ringPaint = Paint()
      ..color = const Color(0xFF38BDF8).withOpacity(0.20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    for (final factor in [0.55, 1.0]) {
      canvas.drawCircle(center, maxR * factor, ringPaint);
    }

    // 50m V2V inner boundary ring
    canvas.drawCircle(
      center,
      maxR * 0.28,
      Paint()
        ..color = const Color(0xFF10B981).withOpacity(0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    canvas.drawLine(Offset(center.dx - maxR, center.dy),
        Offset(center.dx + maxR, center.dy), ringPaint);
    canvas.drawLine(Offset(center.dx, center.dy - maxR),
        Offset(center.dx, center.dy + maxR), ringPaint);

    final angle = sweep * 2.0 * math.pi;
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 0.45,
        colors: [
          const Color(0xFF10B981).withOpacity(0.0),
          const Color(0xFF10B981).withOpacity(0.30),
        ],
        transform: GradientRotation(angle),
      ).createShader(Rect.fromCircle(center: center, radius: maxR));
    canvas.drawCircle(center, maxR, sweepPaint);

    // Ego center blip
    canvas.drawCircle(center, 5.5, Paint()..color = const Color(0xFF7C3AED));
    canvas.drawCircle(
      center,
      5.5,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Plot ACTUAL relative positions scaled to 300m!
    for (final entry in peers) {
      final v = entry.$1;
      final dx = (v.position.dx - ego.position.dx).clamp(-290.0, 290.0).toDouble();
      final dy = (v.position.dy - ego.position.dy).clamp(-290.0, 290.0).toDouble();
      final pos = Offset(
        center.dx + (dx / 300.0) * maxR,
        center.dy + (dy / 300.0) * maxR,
      );
      final color = v.isEmergency
          ? const Color(0xFF38BDF8)
          : (v.isAttacking || v.trustScore < 40
              ? const Color(0xFFEF4444)
              : (v.trustScore < 80
                  ? const Color(0xFFF59E0B)
                  : const Color(0xFF10B981)));

      canvas.drawCircle(
        pos,
        8.5,
        Paint()
          ..color = color.withOpacity(0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawCircle(pos, 4.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _LiveGeodesicRadarPainter oldDelegate) => true;
}
