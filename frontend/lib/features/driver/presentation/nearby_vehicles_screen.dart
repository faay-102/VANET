import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/features/driver/presentation/driver_provider.dart';
import 'package:vanet_mobile/models/vehicle_model.dart';

class NearbyVehiclesScreen extends ConsumerStatefulWidget {
  const NearbyVehiclesScreen({super.key});

  @override
  ConsumerState<NearbyVehiclesScreen> createState() =>
      _NearbyVehiclesScreenState();
}

class _NearbyVehiclesScreenState extends ConsumerState<NearbyVehiclesScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _radarController;
  String _filter = 'ALL'; // ALL, THREATS, EMERGENCY, TRUSTED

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
    final state = ref.watch(driverProvider);
    final allVehicles = state.nearbyVehicles;

    final filtered = allVehicles.where((v) {
      if (_filter == 'THREATS') {
        return v.trustStatus == 'Untrusted' || v.trustStatus == 'Suspicious';
      }
      if (_filter == 'EMERGENCY') return v.isEmergency;
      if (_filter == 'TRUSTED') {
        return v.trustStatus == 'Trusted' && !v.isEmergency;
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
          'Nearby Vehicles',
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
          // 🔹 Live Animated V2V Radar Scope Card
          Container(
            height: 195,
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFF1E293B), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.12),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  AnimatedBuilder(
                    animation: _radarController,
                    builder: (_, __) => CustomPaint(
                      size: const Size(double.infinity, 195),
                      painter: _V2VRadarScopePainter(
                        sweep: _radarController.value,
                        vehicles: allVehicles,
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
                          '300m V2V Radar · ${allVehicles.length} Nodes',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 12,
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
                        _legendDot('Safe', const Color(0xFF10B981)),
                        const SizedBox(width: 14),
                        _legendDot('Suspicious', const Color(0xFFF59E0B)),
                        const SizedBox(width: 14),
                        _legendDot('Malicious', const Color(0xFFEF4444)),
                        const SizedBox(width: 14),
                        _legendDot('Emergency', const Color(0xFF38BDF8)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // 🔹 Interactive Filter Pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip('ALL', 'All (${allVehicles.length})'),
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
            'Detected Vehicles',
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 10),

          ...filtered.map((vehicle) => _buildVehicleCard(context, vehicle)),
        ],
      ),
    );
  }

  Widget _buildVehicleCard(BuildContext context, VehicleModel vehicle) {
    final isUntrusted = vehicle.trustStatus == 'Untrusted';
    final isSuspicious = vehicle.trustStatus == 'Suspicious';
    final isEmergency = vehicle.isEmergency;

    final Color statusColor = isEmergency
        ? const Color(0xFF0284C7)
        : (isUntrusted
            ? AppTheme.error
            : (isSuspicious ? const Color(0xFFD97706) : AppTheme.safe));

    final String statusLabel = isEmergency
        ? 'EMERGENCY'
        : (isUntrusted
            ? 'MALICIOUS'
            : (isSuspicious ? 'SUSPICIOUS' : 'TRUSTED'));

    final double pct =
        vehicle.trustScore <= 1.0 ? vehicle.trustScore : vehicle.trustScore / 100.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: statusColor.withOpacity(0.35),
          width: (isUntrusted || isEmergency) ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  isEmergency
                      ? Icons.local_hospital_rounded
                      : (isUntrusted || isSuspicious
                          ? Icons.warning_amber_rounded
                          : Icons.directions_car_rounded),
                  color: statusColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          vehicle.id,
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            statusLabel,
                            style: GoogleFonts.outfit(
                              color: statusColor,
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${vehicle.speed.toInt()} km/h · Heading ${vehicle.direction}${vehicle.attackType != 'None' ? ' · ${vehicle.attackType}' : ''}',
                      style: GoogleFonts.outfit(
                        color: AppTheme.textSecondary,
                        fontSize: 11.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Trust Progress Bar + Action Row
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
                          'Trust Score',
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        Text(
                          '${(pct * 100).toInt()}%',
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: pct.clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: AppTheme.border.withOpacity(0.5),
                        valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              // View AI Reason available on EVERY vehicle!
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
                  'View AI Reason',
                  style: GoogleFonts.outfit(
                      fontSize: 11.5, fontWeight: FontWeight.bold),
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: selected ? AppTheme.primary : AppTheme.border),
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 12,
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

class _V2VRadarScopePainter extends CustomPainter {
  final double sweep;
  final List<VehicleModel> vehicles;

  _V2VRadarScopePainter({required this.sweep, required this.vehicles});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.50);
    final maxR = math.min(size.width, size.height) * 0.38;

    // Concentric range rings
    final ringPaint = Paint()
      ..color = const Color(0xFF38BDF8).withOpacity(0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    for (final factor in [0.35, 0.68, 1.0]) {
      canvas.drawCircle(center, maxR * factor, ringPaint);
    }

    // Crosshairs
    canvas.drawLine(Offset(center.dx - maxR, center.dy),
        Offset(center.dx + maxR, center.dy), ringPaint);
    canvas.drawLine(Offset(center.dx, center.dy - maxR),
        Offset(center.dx, center.dy + maxR), ringPaint);

    // Rotating Radar Sweep Beam
    final angle = sweep * 2.0 * math.pi;
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 0.45,
        colors: [
          const Color(0xFF10B981).withOpacity(0.0),
          const Color(0xFF10B981).withOpacity(0.32),
        ],
        transform: GradientRotation(angle),
      ).createShader(Rect.fromCircle(center: center, radius: maxR));
    canvas.drawCircle(center, maxR, sweepPaint);

    // Ego / Host Center Dot
    canvas.drawCircle(center, 6.0, Paint()..color = const Color(0xFF7C3AED));
    canvas.drawCircle(
      center,
      6.0,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Nearby Vehicle Blips
    final offsets = [
      Offset(-maxR * 0.62, -maxR * 0.42),
      Offset(maxR * 0.55, -maxR * 0.35),
      Offset(maxR * 0.30, maxR * 0.58),
      Offset(-maxR * 0.52, maxR * 0.38),
    ];

    for (int i = 0; i < vehicles.length && i < offsets.length; i++) {
      final v = vehicles[i];
      final pos = center + offsets[i];
      final color = v.isEmergency
          ? const Color(0xFF38BDF8)
          : (v.trustStatus == 'Untrusted'
              ? const Color(0xFFEF4444)
              : (v.trustStatus == 'Suspicious'
                  ? const Color(0xFFF59E0B)
                  : const Color(0xFF10B981)));

      canvas.drawCircle(
        pos,
        9.0,
        Paint()
          ..color = color.withOpacity(0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawCircle(pos, 4.8, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _V2VRadarScopePainter oldDelegate) => true;
}
