import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/dashboard_provider.dart';
import 'package:vanet_mobile/features/driver/presentation/driver_provider.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';
import 'package:vanet_mobile/models/alert_model.dart';

/// Live Sahiwal Accident & Road Hazards Feed wired to OBB-SAT collisions & V2I alerts.
class DriverHazardsScreen extends ConsumerStatefulWidget {
  const DriverHazardsScreen({super.key});

  @override
  ConsumerState<DriverHazardsScreen> createState() =>
      _DriverHazardsScreenState();
}

class _DriverHazardsScreenState extends ConsumerState<DriverHazardsScreen> {
  String _selectedFilter = 'ALL';
  final Set<String> _dismissedIds = {};
  final List<Map<String, dynamic>> _driverReported = [];

  Future<void> _reportLiveHazard() async {
    final sim = ref.read(simulationProvider);
    final ego = sim.selectedVehicle;
    final (lat, lng) = sim.mapPreset.metersToGps(ego.position);
    final road = sim.mapPreset.nearestRoadName(ego.position);
    final area = sim.mapPreset.nearestAreaName(ego.position);
    final id = 'HAZ-${DateTime.now().millisecondsSinceEpoch % 10000}';

    final api = ref.read(vanetApiServiceProvider);
    await api.postAccidentReport(
      accidentId: id,
      involvedVehicles: [ego.id],
      involvedPlates: [ego.licensePlate],
      involvedSpeedsKmh: {ego.id: ego.currentSpeedKmh},
      gpsLat: lat,
      gpsLng: lng,
      roadName: road,
      areaName: area,
      severity: 'High',
      notifiedVehiclesCount: sim.vehicles.length,
      policeNotified: true,
    );

    ref.read(driverProvider.notifier).addLiveAlert(
          AlertModel(
            id: id,
            category: 'Traffic',
            title: 'Driver-Reported Hazard on $road',
            description:
                '${ego.id} (${ego.licensePlate}) reported road obstruction in $area (${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}).',
            timestamp: DateTime.now(),
            severity: 'High',
            vehicleId: ego.id,
          ),
        );

    if (!mounted) return;
    setState(() {
      _driverReported.insert(0, {
        'id': id,
        'title': 'Driver-Reported Hazard ($road)',
        'location':
            '$area · GPS ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
        'severity': 'WARNING',
        'color': const Color(0xFFD97706),
        'icon': Icons.warning_amber_rounded,
        'description':
            'Reported by ${ego.id} [${ego.licensePlate}] and synced to FastAPI /api/v1/simulation/accident-report.',
        'time': 'Just now',
        'hasDetour': true,
      });
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.primary,
        content: Text(
          'Hazard $id synced to Sahiwal V2I backend & nearby vehicles!',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  String _fmtTime(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}:${dt.second.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final sim = ref.watch(simulationProvider);

    final List<Map<String, dynamic>> liveHazards = [
      ..._driverReported,
      ...sim.accidentReports.map((a) {
        final speeds = a.involvedSpeedsKmh.entries
            .map((e) => '${e.key} ${e.value.round()} km/h')
            .join(', ');
        return {
          'id': a.id,
          'title':
              'Confirmed OBB-SAT Collision (${a.involvedPlates.join(" & ")})',
          'location':
              '${a.areaName} (${a.roadName}) · ${a.gpsLat.toStringAsFixed(4)}, ${a.gpsLng.toStringAsFixed(4)}',
          'severity': 'CRITICAL',
          'color': AppTheme.error,
          'icon': Icons.car_crash_rounded,
          'description':
              'Vehicles ${a.involvedVehicleIds.join(" & ")} stopped automatically. Pre-impact: ${speeds.isNotEmpty ? speeds : "recorded"}. V2I alerted ${a.notifiedVehiclesCount} nodes.',
          'time': _fmtTime(a.timestamp),
          'hasDetour': true,
        };
      }),
      ...sim.securityIncidents
          .where((inc) => inc.verificationStatus == 'VERIFIED_AUTHORITY')
          .map((inc) => {
                'id': inc.incidentId,
                'title':
                    'Verified Rogue Alert: ${inc.offenderId} [${inc.offenderPlate}]',
                'location':
                    '${inc.lastKnownArea} (${inc.detectionRoad}) · ${inc.lastKnownLat.toStringAsFixed(4)}, ${inc.lastKnownLng.toStringAsFixed(4)}',
                'severity': 'CRITICAL',
                'color': AppTheme.error,
                'icon': Icons.gpp_bad_rounded,
                'description': '${inc.detectedBehavior}. ${inc.evidence}',
                'time': _fmtTime(inc.detectionTime),
                'hasDetour': false,
              }),
    ].where((h) => !_dismissedIds.contains(h['id'])).toList();

    final filtered = _selectedFilter == 'ALL'
        ? liveHazards
        : liveHazards.where((h) => h['severity'] == _selectedFilter).toList();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          'Live Sahiwal Road Hazards',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        onPressed: _reportLiveHazard,
        icon: const Icon(Icons.campaign_rounded, size: 20),
        label: Text(
          'Report Hazard',
          style:
              GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 12.5),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                _filterChip('ALL', 'All (${liveHazards.length})'),
                const SizedBox(width: 8),
                _filterChip('CRITICAL', 'Critical'),
                const SizedBox(width: 8),
                _filterChip('WARNING', 'Warning'),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.check_circle_outline_rounded,
                              size: 48, color: AppTheme.safe),
                          const SizedBox(height: 10),
                          Text(
                            'All Sahiwal Corridors Clear',
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Trigger a Collision or Rogue Demo in the live map, or tap "Report Hazard" to broadcast a live V2I obstruction.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) =>
                        _hazardCard(filtered[index]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String key, String label) {
    final selected = _selectedFilter == key;
    return InkWell(
      onTap: () => setState(() => _selectedFilter = key),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppTheme.primary : AppTheme.border,
          ),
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

  Widget _hazardCard(Map<String, dynamic> h) {
    final Color severityColor = h['color'] as Color;
    final bool hasDetour = h['hasDetour'] as bool;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: severityColor.withOpacity(0.35), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: severityColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(h['icon'] as IconData,
                    color: severityColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      h['title'] as String,
                      style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold, fontSize: 13.5),
                    ),
                    Text(
                      h['location'] as String,
                      style: GoogleFonts.outfit(
                          color: AppTheme.textSecondary, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: severityColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  h['severity'] as String,
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            h['description'] as String,
            style: GoogleFonts.outfit(
                fontSize: 12, height: 1.35, color: AppTheme.textPrimary),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                h['time'] as String,
                style: GoogleFonts.outfit(
                    fontSize: 11, color: AppTheme.textSecondary),
              ),
              Row(
                children: [
                  if (hasDetour)
                    TextButton.icon(
                      onPressed: () => context.push('/driver/safe-route'),
                      icon: const Icon(Icons.alt_route_rounded,
                          size: 15, color: AppTheme.primary),
                      label: Text(
                        'View Detour',
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                  TextButton.icon(
                    onPressed: () {
                      setState(() => _dismissedIds.add(h['id'] as String));
                    },
                    icon: const Icon(Icons.check_rounded,
                        size: 15, color: AppTheme.safe),
                    label: Text(
                      'Acknowledge',
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.safe,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
