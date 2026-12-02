import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/dashboard_provider.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';

/// Live Sahiwal Emergency Fleet & Cryptographic Credential Registry Screen.
class EmergencyVehiclesScreen extends ConsumerStatefulWidget {
  const EmergencyVehiclesScreen({super.key});

  @override
  ConsumerState<EmergencyVehiclesScreen> createState() =>
      _EmergencyVehiclesScreenState();
}

class _EmergencyVehiclesScreenState
    extends ConsumerState<EmergencyVehiclesScreen> {
  List<Map<String, dynamic>> _backendUnits = const [];
  bool _loading = true;
  bool _isLiveBackend = false;

  @override
  void initState() {
    super.initState();
    _fetchUnits();
  }

  Future<void> _fetchUnits() async {
    final api = ref.read(vanetApiServiceProvider);
    final units = await api.getEmergencyVehicles();
    if (!mounted) return;
    setState(() {
      _backendUnits = units;
      _isLiveBackend = units.isNotEmpty;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sim = ref.watch(simulationProvider);
    final simEmergency = sim.vehicles.where((v) => v.isEmergency).toList();

    return Scaffold(
      backgroundColor: AppTheme.secondarySurface,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          'Verified Emergency Fleet',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Registry',
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: _fetchUnits,
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'LIVE SAHIWAL EMERGENCY UNITS (${simEmergency.length})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.7,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (_isLiveBackend ? AppTheme.safe : AppTheme.warning)
                        .withOpacity(0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _loading
                        ? 'SYNCING...'
                        : (_isLiveBackend ? 'LIVE REGISTRY' : 'SIMULATION SYNC'),
                    style: GoogleFonts.outfit(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color:
                          _isLiveBackend ? AppTheme.safe : AppTheme.warning,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Live simulation emergency vehicles (AMB-701, POL-601, etc.)
            ...simEmergency.map((v) {
              final (lat, lng) = sim.mapPreset.metersToGps(v.position);
              final road = sim.mapPreset.nearestRoadName(v.position);
              final area = sim.mapPreset.nearestAreaName(v.position);
              final isPolice = v.role == 'police';

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: v.emergencyCredentialVerified
                        ? AppTheme.safe.withOpacity(0.45)
                        : AppTheme.error.withOpacity(0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: (isPolice
                                    ? const Color(0xFF1D4ED8)
                                    : const Color(0xFFDC2626))
                                .withOpacity(0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            isPolice
                                ? Icons.local_police_rounded
                                : Icons.local_hospital_rounded,
                            color: isPolice
                                ? const Color(0xFF1D4ED8)
                                : const Color(0xFFDC2626),
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${v.category} · ${v.id} [${v.licensePlate}]',
                                style: GoogleFonts.outfit(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              Text(
                                v.name,
                                style: GoogleFonts.outfit(
                                  fontSize: 11.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: (v.emergencyCredentialVerified
                                    ? AppTheme.safe
                                    : AppTheme.error)
                                .withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            v.emergencyCredentialVerified
                                ? 'HMAC-SHA256 OK'
                                : 'UNVERIFIED',
                            style: GoogleFonts.outfit(
                              color: v.emergencyCredentialVerified
                                  ? AppTheme.safe
                                  : AppTheme.error,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(color: AppTheme.border, height: 18),
                    _buildMetaRow(Icons.speed_rounded, 'Live Speed & State',
                        '${v.currentSpeedKmh.round()} km/h · ${v.speedStatus}'),
                    const SizedBox(height: 6),
                    _buildMetaRow(Icons.location_on_outlined, 'Live Location',
                        '$area ($road) · ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}'),
                    const SizedBox(height: 6),
                    _buildMetaRow(Icons.explore_outlined, 'Heading & Trust',
                        '${v.headingDeg.round()}° ${v.compassDir} · Trust ${v.trustScore.toStringAsFixed(0)}%'),
                  ],
                ),
              );
            }),

            if (_backendUnits.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'FASTAPI AUTHORIZED EMERGENCY REGISTRY (${_backendUnits.length})',
                style: GoogleFonts.outfit(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.7,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              ..._backendUnits.map((u) {
                final tok = u['authorization_id']?.toString() ?? '';
                final hasSigned = tok.startsWith('VNT1.');
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${u['vehicle_id']} · ${u['vehicle_type']}',
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              '${u['operator_name'] ?? "Sahiwal Emergency Authority"} · Reg ${u['registration_number'] ?? ""}',
                              style: GoogleFonts.outfit(
                                fontSize: 11,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        hasSigned ? 'SIGNED VNT1' : 'ACTIVE',
                        style: GoogleFonts.outfit(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: hasSigned ? AppTheme.safe : AppTheme.warning,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],

            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => context.push('/emergency/route'),
                    icon: const Icon(Icons.alt_route_rounded, size: 17),
                    label: Text(
                      'A* / Dijkstra',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                          fontSize: 12.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E3A8A),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => context.push('/police-command'),
                    icon: const Icon(Icons.local_police_rounded, size: 17),
                    label: Text(
                      'Police Command',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                          fontSize: 12.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildMetaRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.textSecondary),
        const SizedBox(width: 8),
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 11.5,
            color: AppTheme.textSecondary,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
