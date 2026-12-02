import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/dashboard_provider.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';

final activeAlertFilterProvider = StateProvider<String>((ref) => 'All');

class AlertsScreen extends ConsumerWidget {
  const AlertsScreen({super.key});

  String _fmtTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeFilter = ref.watch(activeAlertFilterProvider);
    final simState = ref.watch(simulationProvider);
    final dashState = ref.watch(dashboardProvider);

    // 1. Live alerts from Sahiwal Simulation (Police Dispatches & Overlap Accidents)
    final liveSimAlerts = <Map<String, dynamic>>[
      ...simState.policeReports.map((r) => {
            'id': r.id,
            'title':
                'Police Informed: Plate ${r.offenderPlate.isNotEmpty ? r.offenderPlate : r.offenderId} (${r.misbehaviorType})',
            'time': _fmtTime(r.timestamp),
            'subtitle':
                'Roaming in ${r.areaName.isNotEmpty ? r.areaName : r.roadName} · Unit ${r.assignedUnit} (${r.status})',
            'category': 'Police',
            'type': 'police_dispatch',
            'color': const Color(0xFF1D4ED8),
            'icon': Icons.local_police_rounded,
            'route': '/simulation',
          }),
      ...simState.accidentReports.map((a) => {
            'id': a.id,
            'title':
                'Accident in ${a.areaName.isNotEmpty ? a.areaName : a.roadName}: Plates ${a.involvedPlates.isNotEmpty ? a.involvedPlates.join(" & ") : a.involvedVehicleIds.join(" & ")}',
            'time': _fmtTime(a.timestamp),
            'subtitle':
                'Vehicles stopped on ${a.roadName} · GPS (${a.gpsLat.toStringAsFixed(4)}, ${a.gpsLng.toStringAsFixed(4)})',
            'category': 'Traffic',
            'type': 'accident',
            'color': AppTheme.error,
            'icon': Icons.car_crash_rounded,
            'route': '/simulation',
          }),
    ];

    // 2. Live alerts synced from FastAPI Backend via DashboardProvider
    final liveBackendAlerts = dashState.alerts.map((a) {
      final isEmerg = a.category == 'Emergency';
      final isSec = a.category == 'Security';
      return {
        'id': a.id,
        'title': a.title,
        'time': _fmtTime(a.timestamp),
        'subtitle': a.description,
        'category': a.category,
        'type': a.category.toLowerCase(),
        'color': isSec
            ? AppTheme.error
            : (isEmerg ? const Color(0xFF2563EB) : AppTheme.primary),
        'icon': isSec
            ? Icons.shield_outlined
            : (isEmerg
                ? Icons.local_hospital_outlined
                : Icons.traffic_rounded),
        'route': isSec && a.vehicleId != null
            ? '/driver/xai/${a.vehicleId}'
            : '/emergency/route',
      };
    }).toList();

    // Combined live Sahiwal stream (with baseline Sahiwal items if offline)
    final defaultAlerts = [
      ...liveSimAlerts,
      ...liveBackendAlerts,
      if (liveBackendAlerts.isEmpty) ...[
        {
          'id': 'SLW-101',
          'title': 'Malicious vehicle roaming (Plate SLW-7745)',
          'time': '10:24 AM',
          'subtitle': 'Vehicle VEH_305 · COMSATS / Stadium Chowk, Sahiwal',
          'category': 'Security',
          'type': 'malicious',
          'color': AppTheme.error,
          'icon': Icons.shield_outlined,
          'route': '/driver/xai/VEH-404',
        },
        {
          'id': 'SLW-102',
          'title': 'Rescue 1122 Ambulance Corridor Active',
          'time': '10:20 AM',
          'subtitle': 'AMB-SLW-1122 · High Street → DHQ Hospital Sahiwal',
          'category': 'Emergency',
          'type': 'emergency_approaching',
          'color': const Color(0xFF2563EB),
          'icon': Icons.local_hospital_outlined,
          'route': '/emergency/route',
        },
        {
          'id': 'SLW-103',
          'title': 'Accident Blockage on Farid Town Road',
          'time': '10:18 AM',
          'subtitle': 'Sahiwal Corridor · Dijkstra detour via Stadium Chowk',
          'category': 'Traffic',
          'type': 'accident',
          'color': AppTheme.primary,
          'icon': Icons.warning_amber_rounded,
          'route': '/emergency/route',
        },
      ],
    ];

    // Filter alerts based on chip selection
    final filteredList = defaultAlerts.where((item) {
      if (activeFilter == 'All') return true;
      return item['category'] == activeFilter;
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.secondarySurface,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          'Live Alerts',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list_rounded, color: AppTheme.textPrimary, size: 22),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Filtering active stream by severity and incident type',
                    style: GoogleFonts.outfit(color: Colors.white, fontSize: 12),
                  ),
                  backgroundColor: AppTheme.primary,
                ),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // 🔹 Full-Width Responsive Filter Tab Bar
          Container(
            width: double.infinity,
            color: AppTheme.surface,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                _buildFilterChip(ref, 'All', activeFilter),
                const SizedBox(width: 6),
                _buildFilterChip(ref, 'Security', activeFilter),
                const SizedBox(width: 6),
                _buildFilterChip(ref, 'Police', activeFilter),
                const SizedBox(width: 6),
                _buildFilterChip(ref, 'Emergency', activeFilter),
                const SizedBox(width: 6),
                _buildFilterChip(ref, 'Traffic', activeFilter),
              ],
            ),
          ),
          const Divider(color: AppTheme.border, height: 1),

          // 🔹 Alerts List
          Expanded(
            child: ListView.separated(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              itemCount: filteredList.length,
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final alert = filteredList[index];
                return _buildAlertCard(context, alert);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(WidgetRef ref, String label, String activeFilter) {
    final isSelected = activeFilter == label;

    return Expanded(
      child: InkWell(
        onTap: () => ref.read(activeAlertFilterProvider.notifier).state = label,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.primary : AppTheme.secondarySurface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              color: isSelected ? Colors.white : AppTheme.textSecondary,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAlertCard(BuildContext context, Map<String, dynamic> alert) {
    final Color iconColor = alert['color'] as Color;
    final IconData iconData = alert['icon'] as IconData;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.02),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            final route = alert['route'] as String?;
            if (route != null) {
              context.push(route);
            }
          },
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(14.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Icon Box
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(iconData, color: iconColor, size: 20),
                ),
                const SizedBox(width: 14),

                // Title & Subtitle
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        alert['title'] as String,
                        style: GoogleFonts.outfit(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        alert['subtitle'] as String,
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Timestamp
                Text(
                  alert['time'] as String,
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    color: AppTheme.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
