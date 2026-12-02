import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:vanet_mobile/core/theme/colors.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/dashboard_provider.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/widgets/network_risk_card.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/widgets/metric_card.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/widgets/live_network_preview.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/widgets/critical_alert_card.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/widgets/recent_activity_tile.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/widgets/dashboard_skeleton.dart';
import 'package:vanet_mobile/core/utils/responsive.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(dashboardProvider);
    final notifier = ref.read(dashboardProvider.notifier);

    // Real dynamic metrics bound directly to the live vehicle & alert state
    final totalVehicles = state.vehicles.length;
    final suspiciousCount = state.vehicles
        .where((v) =>
            v.trustStatus.toLowerCase() == 'suspicious' ||
            v.trustStatus.toLowerCase() == 'untrusted')
        .length;
    final emergencyCount = state.vehicles.where((v) => v.isEmergency).length;
    final activeThreatsCount = state.alerts
        .where((a) =>
            a.severity.toLowerCase() == 'high' ||
            a.severity.toLowerCase() == 'critical')
        .length;
    final anomalyCount = state.vehicles
        .where((v) =>
            v.attackType.isNotEmpty && v.attackType.toLowerCase() != 'none')
        .length;

    if (state.isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(child: DashboardSkeleton()),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: Color(0xFFE2E8F0)),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.shield_rounded,
                  color: AppColors.primary, size: 16),
            ),
            const SizedBox(width: 8),
            Text(
              'VANET Security Monitor',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => notifier.refreshData(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics()),
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
          child: ResponsiveContainer(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 🔹 Error State Banner (if data fails to load)
                if (state.errorMessage != null) ...[
                  _buildErrorCard(context, notifier, state.errorMessage!),
                  const SizedBox(height: 16),
                ],

                // 1. NETWORK RISK HERO CARD
                NetworkRiskCard(
                  riskScore: state.riskScore,
                  riskLevel: state.riskLevel,
                  suspiciousCount: suspiciousCount,
                  activeAttacksCount: activeThreatsCount,
                  emergencyCount: emergencyCount,
                  anomalyCount: anomalyCount,
                ),

                const SizedBox(height: 20),

                // 2. KEY STATISTICS (Adaptive Grid)
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: Responsive.getGridColumnCount(context,
                      mobile: 2, tablet: 4, desktop: 4),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: Responsive.isMobile(context) ? 1.25 : 1.3,
                  children: [
                    // Active Vehicles
                    MetricCard(
                      title: 'Active Vehicles',
                      value: totalVehicles < 10
                          ? '0$totalVehicles'
                          : '$totalVehicles',
                      icon: Icons.directions_car_rounded,
                      accentColor: AppColors.primary,
                      onTap: () => context.go('/vehicles'),
                    ),
                    // Suspicious Vehicles
                    MetricCard(
                      title: 'Suspicious Vehicles',
                      value: suspiciousCount < 10
                          ? '0$suspiciousCount'
                          : '$suspiciousCount',
                      icon: Icons.warning_amber_rounded,
                      accentColor: AppColors.warning,
                      onTap: () => context.go('/vehicles'),
                    ),
                    // Emergency Vehicles
                    MetricCard(
                      title: 'Emergency Vehicles',
                      value: emergencyCount < 10
                          ? '0$emergencyCount'
                          : '$emergencyCount',
                      icon: Icons.local_hospital_rounded,
                      accentColor: const Color(0xFFE45D3F),
                      onTap: () => context.go('/emergency'),
                    ),
                    // Active Threats
                    MetricCard(
                      title: 'Active Threats',
                      value: activeThreatsCount < 10
                          ? '0$activeThreatsCount'
                          : '$activeThreatsCount',
                      icon: Icons.gpp_bad_rounded,
                      accentColor: AppColors.error,
                      onTap: () => context.go('/alerts'),
                    ),
                  ],
                ),

                // 2b. SMART-CITY COMMAND MODULES HUB (Section 14A)
                const SizedBox(height: 18),
                Text(
                  'SAHIWAL SMART-CITY COMMAND MODULES',
                  style: GoogleFonts.outfit(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: Responsive.getGridColumnCount(context,
                      mobile: 2, tablet: 4, desktop: 4),
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: Responsive.isMobile(context) ? 2.15 : 2.35,
                  children: [
                    _commandModuleTile(
                      context,
                      title: 'Live Sahiwal Map',
                      subtitle: 'V2V · Scenarios · HUD',
                      icon: Icons.map_rounded,
                      color: const Color(0xFFE45D3F),
                      onTap: () => context.push('/simulation'),
                    ),
                    _commandModuleTile(
                      context,
                      title: 'Police Command',
                      subtitle: 'POL-601 · Incidents',
                      icon: Icons.local_police_rounded,
                      color: const Color(0xFF1D4ED8),
                      onTap: () => context.push('/police-command'),
                    ),
                    _commandModuleTile(
                      context,
                      title: 'AI Model Lab',
                      subtitle: 'XGBoost · OOD · Live',
                      icon: Icons.science_rounded,
                      color: const Color(0xFF7C3AED),
                      onTap: () => context.push('/model-lab'),
                    ),
                    _commandModuleTile(
                      context,
                      title: 'XAI Center',
                      subtitle: 'TreeSHAP & LIME',
                      icon: Icons.psychology_rounded,
                      color: const Color(0xFF6D28D9),
                      onTap: () => context.push('/xai'),
                    ),
                    _commandModuleTile(
                      context,
                      title: 'Dynamic Trust',
                      subtitle: '40/30/20/10 Rules',
                      icon: Icons.verified_user_rounded,
                      color: const Color(0xFF059669),
                      onTap: () => context.push('/trust'),
                    ),
                    _commandModuleTile(
                      context,
                      title: 'Emergency Routing',
                      subtitle: 'A* · Dijkstra · Crypto',
                      icon: Icons.alt_route_rounded,
                      color: const Color(0xFFDC2626),
                      onTap: () => context.push('/emergency/route'),
                    ),
                    _commandModuleTile(
                      context,
                      title: 'Fleet Monitor',
                      subtitle: 'All Vehicle Nodes',
                      icon: Icons.directions_car_rounded,
                      color: const Color(0xFF0F766E),
                      onTap: () => context.go('/vehicles'),
                    ),
                    _commandModuleTile(
                      context,
                      title: 'Security Reports',
                      subtitle: 'Audit & Incidents',
                      icon: Icons.assignment_rounded,
                      color: const Color(0xFF475569),
                      onTap: () => context.push('/reports'),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // 3. LIVE NETWORK PREVIEW
                LiveNetworkPreview(vehicles: state.vehicles),

                const SizedBox(height: 22),

                // 4. CRITICAL ALERTS
                CriticalAlertSection(alerts: state.alerts),

                const SizedBox(height: 22),

                // 5. RECENT ACTIVITY
                const RecentActivitySection(),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _commandModuleTile(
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 10,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorCard(
      BuildContext context, DashboardNotifier notifier, String message) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.error.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.error.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.error_outline_rounded,
                  color: AppColors.error, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Unable to load network data',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Please check your connection and try again.',
            style: GoogleFonts.outfit(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () => notifier.refreshData(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Retry',
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
