import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';

/// Section 12: Dedicated Sahiwal Police Command & Incident Response Dashboard.
class PoliceCommandScreen extends ConsumerWidget {
  const PoliceCommandScreen({super.key});

  String _fmtTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sim = ref.watch(simulationProvider);
    final notifier = ref.read(simulationProvider.notifier);

    final polUnit = sim.vehicles.firstWhere(
      (v) => v.id == 'POL-601' || v.role == 'police',
      orElse: () => sim.vehicles.first,
    );
    final (polLat, polLng) = sim.mapPreset.metersToGps(polUnit.position);
    final polRoad = sim.mapPreset.nearestRoadName(polUnit.position);
    final polArea = sim.mapPreset.nearestAreaName(polUnit.position);

    final activeSuspects = sim.vehicles
        .where((v) =>
            v.isAttacking ||
            v.role == 'rogue' ||
            v.role == 'suspicious' ||
            v.trustScore < 65.0)
        .toList();

    return Scaffold(
      backgroundColor: AppTheme.secondarySurface,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: context.canPop()
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                onPressed: () => context.pop(),
              )
            : null,
        title: Text(
          'Sahiwal Police Command (POL-601)',
          style: GoogleFonts.outfit(
            fontSize: 16.5,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Open Live Simulation Map',
            icon: const Icon(Icons.map_rounded, size: 20),
            onPressed: () => context.push('/simulation'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. LIVE POL-601 PATROL UNIT TELEMETRY & INTERCEPTION STATUS
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.local_police_rounded,
                            color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${polUnit.id} [${polUnit.licensePlate}] · Sahiwal DPO Patrol',
                              style: GoogleFonts.outfit(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              '$polArea ($polRoad) · GPS ${polLat.toStringAsFixed(4)}, ${polLng.toStringAsFixed(4)}',
                              style: GoogleFonts.outfit(
                                fontSize: 11,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: polUnit.interceptionStatus == 'PATROLLING'
                              ? const Color(0xFF10B981).withOpacity(0.22)
                              : const Color(0xFFEF4444).withOpacity(0.28),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: polUnit.interceptionStatus == 'PATROLLING'
                                ? const Color(0xFF34D399)
                                : const Color(0xFFFCA5A5),
                          ),
                        ),
                        child: Text(
                          polUnit.interceptionStatus,
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      _polBadge('Speed',
                          '${polUnit.currentSpeedKmh.toStringAsFixed(0)} km/h'),
                      _polBadge('Heading',
                          '${polUnit.headingDeg.toStringAsFixed(0)}° ${polUnit.compassDir}'),
                      _polBadge(
                        'Credential',
                        polUnit.emergencyCredentialVerified
                            ? 'HMAC-SHA256 VERIFIED'
                            : 'UNVERIFIED',
                      ),
                      _polBadge(
                        'Target',
                        polUnit.policeTargetId ?? 'Active City Patrol',
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Patrol / Dispatch Route: ${polUnit.patrolRouteLabels.isNotEmpty ? polUnit.patrolRouteLabels.join(" → ") : "Civil Lines → Farid Town Chowk → Mission Chowk"}',
                      style: GoogleFonts.outfit(
                        fontSize: 11.2,
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _cmdActionBtn(
                        label: 'Trigger Rogue Demo',
                        color: const Color(0xFFDC2626),
                        onTap: () => notifier.triggerAttack(
                          attackerId: 'ROG-901',
                          attackType: 'Position Spoofing (EventualStop)',
                        ),
                      ),
                      _cmdActionBtn(
                        label: 'Test Unverified Rumor',
                        color: const Color(0xFF0F766E),
                        onTap: notifier.injectUnverifiedAlertDemo,
                      ),
                      _cmdActionBtn(
                        label: 'Test Fake Siren Claim',
                        color: const Color(0xFFD97706),
                        onTap: notifier.triggerFakeEmergencyClaimDemo,
                      ),
                      if (sim.vehicles.any((v) => v.isAttacking))
                        _cmdActionBtn(
                          label: 'Resolve Active Pursuit',
                          color: const Color(0xFF059669),
                          onTap: notifier.clearAttacks,
                        ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 2. SUSPICIOUS / ROGUE VEHICLE WATCHLIST
            _sectionHeader(
              Icons.visibility_rounded,
              'Suspicious & Rogue Vehicle Watchlist (${activeSuspects.length})',
              const Color(0xFF991B1B),
            ),
            const SizedBox(height: 8),
            if (activeSuspects.isEmpty)
              _emptyCard('No flagged suspicious or rogue vehicles currently detected.')
            else
              ...activeSuspects.map((v) {
                final (lat, lng) = sim.mapPreset.metersToGps(v.position);
                final area = sim.mapPreset.nearestAreaName(v.position);
                final road = sim.mapPreset.nearestRoadName(v.position);
                final distToPol = sim.mapPreset
                    .geodesicDistanceMeters(polUnit.position, v.position);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: v.isAttacking
                          ? AppTheme.error.withOpacity(0.5)
                          : AppTheme.warning.withOpacity(0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${v.id} · Plate [${v.licensePlate}] (${v.category})',
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            'Trust ${v.trustScore.toStringAsFixed(0)}%',
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: v.trustScore < 40
                                  ? AppTheme.error
                                  : AppTheme.warning,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Last Known: $area ($road) · GPS ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
                        style: GoogleFonts.outfit(
                            fontSize: 11, color: AppTheme.textSecondary),
                      ),
                      Text(
                        'Distance from POL-601: ${distToPol.toStringAsFixed(1)}m · Speed: ${v.currentSpeedKmh.round()} km/h · Behavior: ${v.attackType}',
                        style: GoogleFonts.outfit(
                            fontSize: 11,
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                );
              }),

            const SizedBox(height: 16),

            // 3. INCOMING SECURITY INCIDENTS & ROAMING-AREA HISTORY
            _sectionHeader(
              Icons.shield_rounded,
              'Security Incidents & Alert Validation (${sim.securityIncidents.length} · ${sim.rejectedUnverifiedAlertsCount} Unverified Rejected)',
              const Color(0xFF1E3A8A),
            ),
            const SizedBox(height: 8),
            if (sim.securityIncidents.isEmpty)
              _emptyCard(
                  'No security incidents logged yet. Trigger a Rogue Demo or Unverified Rumor test above.')
            else
              ...sim.securityIncidents.map((inc) {
                final verified = inc.verificationStatus == 'VERIFIED_AUTHORITY';
                final accent = verified ? AppTheme.error : const Color(0xFF0F766E);
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: accent.withOpacity(0.4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${inc.incidentId} · ${inc.offenderId} [${inc.offenderPlate}]',
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: accent.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              verified
                                  ? 'VERIFIED (${inc.confidence.toStringAsFixed(0)}%)'
                                  : 'REJECTED UNVERIFIED',
                              style: GoogleFonts.outfit(
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                color: accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Behavior: ${inc.detectedBehavior} · Detected ${_fmtTime(inc.detectionTime)}',
                        style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary),
                      ),
                      Text(
                        'Last Known Area: ${inc.lastKnownArea} · GPS (${inc.lastKnownLat.toStringAsFixed(4)}, ${inc.lastKnownLng.toStringAsFixed(4)})',
                        style: GoogleFonts.outfit(
                            fontSize: 11, color: AppTheme.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Evidence: ${inc.evidence}',
                        style: GoogleFonts.outfit(
                            fontSize: 11, color: AppTheme.textPrimary),
                      ),
                      if (inc.roamingAreaHistory.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Roaming-Area History (${inc.roamingAreaHistory.length} sightings):',
                          style: GoogleFonts.outfit(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF1E3A8A)),
                        ),
                        ...inc.roamingAreaHistory.take(4).map((pt) => Text(
                              '  • ${_fmtTime(pt.timestamp)} — ${pt.areaName} (${pt.roadName}) [${pt.gpsLat.toStringAsFixed(4)}, ${pt.gpsLng.toStringAsFixed(4)}]',
                              style: GoogleFonts.outfit(
                                  fontSize: 10.2,
                                  color: AppTheme.textSecondary),
                            )),
                      ],
                      if (inc.responseLogs.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        ...inc.responseLogs.map((log) => Text(
                              '  ✓ $log',
                              style: GoogleFonts.outfit(
                                  fontSize: 10.2,
                                  color: const Color(0xFF0F766E),
                                  fontWeight: FontWeight.w500),
                            )),
                      ],
                    ],
                  ),
                );
              }),

            const SizedBox(height: 16),

            // 4. CONFIRMED OBB-SAT ACCIDENT REPORTS
            _sectionHeader(
              Icons.car_crash_rounded,
              'Confirmed Accident Reports — OBB-SAT (${sim.accidentReports.length})',
              const Color(0xFF9A3412),
            ),
            const SizedBox(height: 8),
            if (sim.accidentReports.isEmpty)
              _emptyCard(
                  'No simulation-space OBB-SAT collisions recorded. Vehicles actively run collision avoidance.')
            else
              ...sim.accidentReports.map((acc) {
                final speedsSummary = acc.involvedSpeedsKmh.entries
                    .map((e) => '${e.key}: ${e.value.toStringAsFixed(0)} km/h')
                    .join(' · ');
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFDBA74)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${acc.id} · Plates [${acc.involvedPlates.join(" & ")}] (${acc.involvedVehicleIds.join(", ")})',
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                          color: const Color(0xFF9A3412),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Location: ${acc.areaName} (${acc.roadName}) · GPS ${acc.gpsLat.toStringAsFixed(4)}, ${acc.gpsLng.toStringAsFixed(4)} · ${_fmtTime(acc.timestamp)}',
                        style: GoogleFonts.outfit(
                            fontSize: 11, color: AppTheme.textSecondary),
                      ),
                      if (speedsSummary.isNotEmpty)
                        Text(
                          'Pre-Impact Speeds: $speedsSummary · Model: ${acc.collisionModel}',
                          style: GoogleFonts.outfit(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary),
                        ),
                      Text(
                        'Vehicles Auto-Stopped · Notified ${acc.notifiedVehiclesCount} peers, Admin & Police POL-601',
                        style: GoogleFonts.outfit(
                            fontSize: 10.8, color: const Color(0xFF0F766E)),
                      ),
                    ],
                  ),
                );
              }),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _polBadge(String label, String val) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label: $val',
        style: GoogleFonts.outfit(
            fontSize: 10.5, color: Colors.white, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _cmdActionBtn({
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
              fontSize: 10.8,
              fontWeight: FontWeight.bold,
              color: Colors.white),
        ),
      ),
    );
  }

  Widget _sectionHeader(IconData icon, String title, Color color) {
    return Row(
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.outfit(
                fontSize: 13.5, fontWeight: FontWeight.bold, color: color),
          ),
        ),
      ],
    );
  }

  Widget _emptyCard(String text) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Text(
        text,
        style: GoogleFonts.outfit(fontSize: 11.5, color: AppTheme.textSecondary),
      ),
    );
  }
}
