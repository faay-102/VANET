import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/core/utils/responsive.dart';
import 'package:vanet_mobile/features/driver/presentation/driver_provider.dart';

class DriverDashboardScreen extends ConsumerWidget {
  const DriverDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final driverState = ref.watch(driverProvider);
    final driverNotifier = ref.read(driverProvider.notifier);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        title: Text(
          'Driver Dashboard',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
        child: ResponsiveContainer(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 🔹 1. In-Vehicle Cockpit Telemetry Card (Speed & OBU)
            Container(
              padding: const EdgeInsets.all(18),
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
                            decoration: const BoxDecoration(
                              color: AppTheme.safe,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'V2X BROADCASTING',
                            style: GoogleFonts.outfit(
                              color: AppTheme.safe,
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'ID: ${driverState.vehicleId}',
                          style: GoogleFonts.outfit(
                            color: AppTheme.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      // Speed Meter
                      Column(
                        children: [
                          Text(
                            '${driverState.currentSpeed.toInt()}',
                            style: GoogleFonts.outfit(
                              color: AppTheme.textPrimary,
                              fontSize: 46,
                              fontWeight: FontWeight.w900,
                              height: 1.0,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'KM / H',
                            style: GoogleFonts.outfit(
                              color: AppTheme.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ],
                      ),
                      Container(height: 48, width: 1, color: AppTheme.border),
                      // Trust Rating Gauge
                      Column(
                        children: [
                          Text(
                            '${(driverState.trustScore * 100).toInt()}%',
                            style: GoogleFonts.outfit(
                              color: AppTheme.primary,
                              fontSize: 44,
                              fontWeight: FontWeight.w900,
                              height: 1.0,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'TRUST HEALTH',
                            style: GoogleFonts.outfit(
                              color: AppTheme.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Emergency Mode Beacon Switch
                  InkWell(
                    onTap: () => driverNotifier.toggleEmergencyMode(),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                            color: driverState.isEmergencyModeActive ? Colors.white : AppTheme.primary,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                driverState.isEmergencyModeActive
                                    ? 'EMERGENCY PREEMPTION ACTIVE'
                                    : 'ACTIVATE EMERGENCY PRIORITY BEACON',
                                style: GoogleFonts.outfit(
                                  color: driverState.isEmergencyModeActive ? Colors.white : AppTheme.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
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

            const SizedBox(height: 16),

            // 🔹 2. Priority Safety Alert Banner (If Any)
            if (driverState.activeAlerts.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.primary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.shield_outlined, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            driverState.activeAlerts.first.title,
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            driverState.activeAlerts.first.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(fontSize: 11.5, color: AppTheme.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                      onPressed: () => context.push('/driver/alerts'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // 🔹 3. Driver Tools Grid (All Merged Sidebar Options)
            Text(
              'Driver Tools',
              style: GoogleFonts.outfit(
                fontSize: 15.5,
                fontWeight: FontWeight.bold,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 10),

            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: Responsive.getGridColumnCount(context, mobile: 2, tablet: 3, desktop: 3),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: Responsive.isMobile(context) ? 1.45 : 1.6,
              children: [
                _buildActionCard(
                  context,
                  title: 'Safe Route',
                  subtitle: 'Fast detour paths',
                  icon: Icons.alt_route_rounded,
                  color: const Color(0xFF059669),
                  onTap: () => context.push('/driver/safe-route'),
                ),
                _buildActionCard(
                  context,
                  title: 'AI Explanation',
                  subtitle: 'Why a car was flagged',
                  icon: Icons.psychology_rounded,
                  color: const Color(0xFF7C3AED),
                  onTap: () => context.push('/driver/xai/V1023'),
                ),
                _buildActionCard(
                  context,
                  title: 'Emergency Siren',
                  subtitle: 'Corridor & priority',
                  icon: Icons.emergency_rounded,
                  color: const Color(0xFFDC2626),
                  onTap: () => context.push('/driver/emergency'),
                ),
                _buildActionCard(
                  context,
                  title: 'Road Hazards',
                  subtitle: 'Accident & crash feed',
                  icon: Icons.car_crash_rounded,
                  color: const Color(0xFFD97706),
                  onTap: () => context.push('/driver/hazards'),
                ),
                _buildActionCard(
                  context,
                  title: 'My Vehicle Info',
                  subtitle: 'OBU & trust status',
                  icon: Icons.directions_car_rounded,
                  color: const Color(0xFF2563EB),
                  onTap: () => context.push('/driver/my-vehicle'),
                ),
                _buildActionCard(
                  context,
                  title: 'Trip History',
                  subtitle: 'Past alerts & routes',
                  icon: Icons.history_rounded,
                  color: const Color(0xFF475569),
                  onTap: () => context.push('/driver/history'),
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
                const Icon(Icons.arrow_forward_rounded, size: 14, color: AppTheme.textSecondary),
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
