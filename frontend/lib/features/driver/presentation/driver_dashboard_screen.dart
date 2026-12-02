import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/core/utils/responsive.dart';
import 'package:vanet_mobile/features/driver/presentation/driver_provider.dart';
import 'package:vanet_mobile/features/simulation/models/simulation_models.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';

class DriverDashboardScreen extends ConsumerWidget {
  const DriverDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final driverState = ref.watch(driverProvider);
    final driverNotifier = ref.read(driverProvider.notifier);
    final simState = ref.watch(simulationProvider);
    final simNotifier = ref.read(simulationProvider.notifier);
    final hostCar = simState.selectedVehicle;
    final (lat, lng) = simState.mapPreset.metersToGps(hostCar.position);
    final roadName = simState.mapPreset.nearestRoadName(hostCar.position);
    final areaName = simState.mapPreset.nearestAreaName(hostCar.position);

    final trustCategory = hostCar.trustScore >= 80
        ? 'Trusted'
        : (hostCar.trustScore >= 40 ? 'Suspicious' : 'Untrusted');
    final trustColor = hostCar.trustScore >= 80
        ? AppTheme.safe
        : (hostCar.trustScore >= 40 ? AppTheme.warning : AppTheme.error);

    // Nearby vehicles within 300m situational awareness radar (and 50m V2V subset)
    final nearby300 = <(SimVehicle, double)>[];
    for (final other in simState.vehicles) {
      if (other.id == hostCar.id) continue;
      final d = simState.mapPreset
          .geodesicDistanceMeters(hostCar.position, other.position);
      if (d <= 300.0) {
        nearby300.add((other, d));
      }
    }
    nearby300.sort((a, b) => a.$2.compareTo(b.$2));
    final v2v50Count = nearby300.where((e) => e.$2 <= 50.0).length;

    // Filter messages strictly applicable to THIS vehicle (accepted 50m V2V or verified alerts)
    final vehicleMessages = hostCar.receivedMessages
        .where((m) =>
            m.accepted ||
            m.messageType == 'ATTACK_ALERT' ||
            m.messageType == 'ACCIDENT_ALERT')
        .toList();

    final verifiedEmergencyNear = nearby300
        .where((e) => e.$1.isEmergency && e.$1.emergencyCredentialVerified && e.$2 <= 100.0)
        .toList();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        title: Text(
          'In-Vehicle OBU Cockpit',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        child: ResponsiveContainer(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Vehicle Switcher (Each vehicle has its own individual cockpit!)
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: simState.vehicles.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (context, idx) {
                    final v = simState.vehicles[idx];
                    final sel = v.id == hostCar.id;
                    return InkWell(
                      onTap: () => simNotifier.selectVehicle(v.id),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: sel
                              ? const Color(0xFF0F172A)
                              : AppTheme.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: sel ? const Color(0xFF0F172A) : AppTheme.border),
                        ),
                        child: Text(
                          '${v.id} · ${v.licensePlate}',
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: sel ? Colors.white : AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),

              // 1. Live In-Vehicle Cockpit Telemetry Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.border, width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: hostCar.isAutonomous
                                    ? AppTheme.safe
                                    : AppTheme.warning,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              hostCar.isAutonomous
                                  ? 'AUTO: ${hostCar.safetyDecision.label}'
                                  : 'MANUAL / ROGUE',
                              style: GoogleFonts.outfit(
                                color: hostCar.isAutonomous
                                    ? AppTheme.safe
                                    : AppTheme.warning,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${hostCar.id} · ${hostCar.licensePlate}',
                            style: GoogleFonts.outfit(
                              color: AppTheme.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(
                          children: [
                            Text(
                              '${hostCar.currentSpeedKmh.round()}',
                              style: GoogleFonts.outfit(
                                color: AppTheme.textPrimary,
                                fontSize: 44,
                                fontWeight: FontWeight.w900,
                                height: 1.0,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'KM/H (TGT ${hostCar.targetSpeedKmh.round()})',
                              style: GoogleFonts.outfit(
                                color: AppTheme.textSecondary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        Container(height: 46, width: 1, color: AppTheme.border),
                        Column(
                          children: [
                            Text(
                              '${hostCar.trustScore.toStringAsFixed(0)}%',
                              style: GoogleFonts.outfit(
                                color: trustColor,
                                fontSize: 42,
                                fontWeight: FontWeight.w900,
                                height: 1.0,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              trustCategory.toUpperCase(),
                              style: GoogleFonts.outfit(
                                color: trustColor,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        _telemetryChip(Icons.location_on_outlined,
                            '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}'),
                        _telemetryChip(Icons.explore_outlined,
                            '${hostCar.headingDeg.round()}° ${hostCar.compassDir}'),
                        _telemetryChip(Icons.signpost_outlined, '$areaName ($roadName)'),
                        _telemetryChip(Icons.radar_rounded,
                            '50m V2V: $v2v50Count · 300m: ${nearby300.length}'),
                      ],
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () => driverNotifier.toggleEmergencyMode(),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          color: driverState.isEmergencyModeActive
                              ? AppTheme.error
                              : AppTheme.primary.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: driverState.isEmergencyModeActive
                                ? AppTheme.error
                                : AppTheme.primary.withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              driverState.isEmergencyModeActive
                                  ? Icons.warning_amber_rounded
                                  : Icons.emergency_rounded,
                              color: driverState.isEmergencyModeActive
                                  ? Colors.white
                                  : AppTheme.primary,
                              size: 17,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                driverState.isEmergencyModeActive
                                    ? 'EMERGENCY BEACON ACTIVE (REQUIRES CRYPTO TOKEN)'
                                    : 'EMERGENCY CORRIDOR REQUEST',
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  color: driverState.isEmergencyModeActive
                                      ? Colors.white
                                      : AppTheme.primary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // 1b. Verified Emergency Approach Notification (if applicable to this vehicle)
              if (verifiedEmergencyNear.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFDC2626)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.emergency_share_rounded,
                          color: Color(0xFFDC2626), size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'VERIFIED EMERGENCY APPROACHING: ${verifiedEmergencyNear.first.$1.category} (${verifiedEmergencyNear.first.$1.id}) at ${verifiedEmergencyNear.first.$2.toStringAsFixed(0)}m — safely yielding corridor.',
                          style: GoogleFonts.outfit(
                            fontSize: 11.8,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF991B1B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // 2. Embedded 300m Situational-Awareness Radar + 50m V2V Inner Ring
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 110,
                      height: 110,
                      child: CustomPaint(
                        painter: _CockpitRadarPainter(
                          ego: hostCar,
                          peers: nearby300,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '300m Situational Radar',
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            'Inner green ring = 50m V2V · Outer ring = 300m awareness',
                            style: GoogleFonts.outfit(
                              color: Colors.white70,
                              fontSize: 10,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (nearby300.isEmpty)
                            Text(
                              'No vehicles within 300m.',
                              style: GoogleFonts.outfit(
                                  color: Colors.white60, fontSize: 11),
                            )
                          else
                            ...nearby300.take(3).map((e) {
                              final peer = e.$1;
                              final dist = e.$2;
                              final c = peer.isAttacking || peer.role == 'rogue'
                                  ? const Color(0xFFF87171)
                                  : (peer.isEmergency
                                      ? const Color(0xFF60A5FA)
                                      : const Color(0xFF34D399));
                              return Text(
                                '• ${peer.id} (${peer.licensePlate}) · ${dist.toStringAsFixed(0)}m${dist <= 50 ? " [V2V]" : ""}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  color: c,
                                  fontSize: 10.8,
                                  fontWeight: FontWeight.w600,
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // 3. Live Accepted 50m V2V Messages & Verified Alerts for THIS Vehicle
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.cell_tower_rounded,
                            size: 16, color: AppTheme.safe),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '50m V2V & Alerts (${hostCar.id} · ${vehicleMessages.length})',
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go('/driver/map'),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            'Open Live Map',
                            style: GoogleFonts.outfit(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (vehicleMessages.isEmpty)
                      Text(
                        'Listening for 50m V2V BSM broadcasts and verified V2I alerts on ${simState.mapPreset.name}...',
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                        ),
                      )
                    else
                      ...vehicleMessages.take(4).map((msg) {
                        final isAlert = msg.messageType == 'ATTACK_ALERT' ||
                            msg.messageType == 'ACCIDENT_ALERT';
                        return Container(
                          margin: const EdgeInsets.only(top: 6),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isAlert
                                ? const Color(0xFFFEF2F2)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isAlert
                                  ? const Color(0xFFFCA5A5)
                                  : AppTheme.border,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                isAlert
                                    ? Icons.warning_amber_rounded
                                    : Icons.check_circle_outline_rounded,
                                size: 14,
                                color: isAlert ? AppTheme.error : AppTheme.safe,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${msg.senderId} (${msg.isNetworkWide ? "V2I ALERT" : "${msg.distanceMeters.toStringAsFixed(0)}m"}): ${msg.payloadText}',
                                  style: GoogleFonts.outfit(
                                    fontSize: 11,
                                    color: AppTheme.textPrimary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 4. Driver Tools Grid
              Text(
                'Driver Cockpit Tools',
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 10),

              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: Responsive.getGridColumnCount(context,
                    mobile: 2, tablet: 3, desktop: 3),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: Responsive.isMobile(context) ? 1.45 : 1.6,
                children: [
                  _buildActionCard(
                    context,
                    title: 'Safe Route',
                    subtitle: 'A* / Dijkstra detours',
                    icon: Icons.alt_route_rounded,
                    color: const Color(0xFF059669),
                    onTap: () => context.push('/driver/safe-route'),
                  ),
                  _buildActionCard(
                    context,
                    title: 'AI Explanation',
                    subtitle: 'SHAP & LIME (${hostCar.id})',
                    icon: Icons.psychology_rounded,
                    color: const Color(0xFF7C3AED),
                    onTap: () => context.push('/driver/xai/${hostCar.id}'),
                  ),
                  _buildActionCard(
                    context,
                    title: 'Emergency Siren',
                    subtitle: 'Verified corridors',
                    icon: Icons.emergency_rounded,
                    color: const Color(0xFFDC2626),
                    onTap: () => context.push('/driver/emergency'),
                  ),
                  _buildActionCard(
                    context,
                    title: 'Road Hazards',
                    subtitle: 'OBB-SAT crash feed',
                    icon: Icons.car_crash_rounded,
                    color: const Color(0xFFD97706),
                    onTap: () => context.push('/driver/hazards'),
                  ),
                  _buildActionCard(
                    context,
                    title: 'Trust History',
                    subtitle: '4-factor audit log',
                    icon: Icons.verified_user_rounded,
                    color: const Color(0xFF2563EB),
                    onTap: () => context.push('/trust/history/${hostCar.id}'),
                  ),
                  _buildActionCard(
                    context,
                    title: 'My Vehicle Info',
                    subtitle: 'OBU & telemetry',
                    icon: Icons.directions_car_rounded,
                    color: const Color(0xFF475569),
                    onTap: () => context.push('/driver/my-vehicle'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _telemetryChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.secondarySurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppTheme.textSecondary),
          const SizedBox(width: 4),
          Text(
            text,
            style: GoogleFonts.outfit(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 18),
                ),
                const Icon(Icons.arrow_forward_rounded,
                    size: 14, color: AppTheme.textSecondary),
              ],
            ),
            const Spacer(),
            Text(
              title,
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: AppTheme.textPrimary,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontSize: 10.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Embedded 300m Situational-Awareness Radar with 50m V2V inner threshold ring.
class _CockpitRadarPainter extends CustomPainter {
  final SimVehicle ego;
  final List<(SimVehicle, double)> peers;

  _CockpitRadarPainter({required this.ego, required this.peers});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = math.min(size.width, size.height) * 0.46;

    // 300m outer ring & 150m mid ring
    final ringPaint = Paint()
      ..color = const Color(0xFF38BDF8).withOpacity(0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(center, maxR, ringPaint);
    canvas.drawCircle(center, maxR * 0.5, ringPaint);

    // 50m V2V inner ring (50/300 = 1/6, visually boosted slightly to 0.25 for clarity)
    canvas.drawCircle(
      center,
      maxR * 0.28,
      Paint()
        ..color = const Color(0xFF10B981).withOpacity(0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Crosshairs
    canvas.drawLine(Offset(center.dx - maxR, center.dy),
        Offset(center.dx + maxR, center.dy), ringPaint);
    canvas.drawLine(Offset(center.dx, center.dy - maxR),
        Offset(center.dx, center.dy + maxR), ringPaint);

    // Ego center blip
    canvas.drawCircle(center, 4.0, Paint()..color = const Color(0xFF38BDF8));

    // Plot peers scaled to 300m
    for (final entry in peers) {
      final peer = entry.$1;
      final dx = peer.position.dx - ego.position.dx;
      final dy = peer.position.dy - ego.position.dy;
      final scaled = Offset(
        center.dx + (dx / 300.0) * maxR,
        center.dy + (dy / 300.0) * maxR,
      );
      final blipColor = peer.isAttacking || peer.role == 'rogue'
          ? const Color(0xFFEF4444)
          : (peer.isEmergency
              ? const Color(0xFF60A5FA)
              : const Color(0xFF34D399));
      canvas.drawCircle(scaled, 3.6, Paint()..color = blipColor);
    }
  }

  @override
  bool shouldRepaint(covariant _CockpitRadarPainter oldDelegate) => true;
}
