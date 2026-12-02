import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/core/utils/report_downloader.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/dashboard_provider.dart';
import 'package:vanet_mobile/features/simulation/models/simulation_models.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';

/// Live Sahiwal Security & Audit Report Screen backed by /api/v1/reports/security + simulation state.
class SecurityReportsScreen extends ConsumerStatefulWidget {
  const SecurityReportsScreen({super.key});

  @override
  ConsumerState<SecurityReportsScreen> createState() =>
      _SecurityReportsScreenState();
}

class _SecurityReportsScreenState extends ConsumerState<SecurityReportsScreen> {
  Map<String, dynamic> _backendReport = const {};
  bool _loading = true;
  bool _isDownloading = false;

  @override
  void initState() {
    super.initState();
    _fetchLiveReport();
  }

  Future<void> _fetchLiveReport() async {
    final api = ref.read(vanetApiServiceProvider);
    final res = await api.getSecurityReport();
    if (!mounted) return;
    setState(() {
      _backendReport = res;
      _loading = false;
    });
  }

  Future<void> _handleDownload() async {
    setState(() => _isDownloading = true);
    final sim = ref.read(simulationProvider);

    final csvContent = StringBuffer();
    csvContent.writeln('SAHIWAL SMART VANET — LIVE SECURITY & AUDIT EXPORT');
    csvContent.writeln('City:,Sahiwal, Punjab, Pakistan');
    csvContent.writeln('Generated At:,${DateTime.now().toUtc().toIso8601String()}');
    csvContent.writeln('');
    csvContent.writeln(
        'Vehicle_ID,License_Plate,Category,Speed_kmh,Trust_Score,Security_Status,Safety_Decision,Attack_Type');
    for (final v in sim.vehicles) {
      csvContent.writeln(
          '${v.id},${v.licensePlate},${v.category},${v.currentSpeedKmh.toStringAsFixed(1)},${v.trustScore.toStringAsFixed(1)},${v.securityStatus},${v.safetyDecision.label},${v.attackType}');
    }
    csvContent.writeln('');
    csvContent.writeln(
        'Incident_ID,Offender_ID,Plate,Verification,Confidence,Behavior,Last_Area,Detected_At');
    for (final inc in sim.securityIncidents) {
      csvContent.writeln(
          '${inc.incidentId},${inc.offenderId},${inc.offenderPlate},${inc.verificationStatus},${inc.confidence.toStringAsFixed(1)},${inc.detectedBehavior},${inc.lastKnownArea},${inc.detectionTime.toUtc().toIso8601String()}');
    }

    final fileName =
        'Sahiwal_VANET_Audit_${DateTime.now().millisecondsSinceEpoch}.csv';
    final resultMsg = await downloadFile(fileName, csvContent.toString());

    if (mounted) {
      setState(() => _isDownloading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            resultMsg,
            style: GoogleFonts.outfit(
                color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          backgroundColor: AppTheme.safe,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sim = ref.watch(simulationProvider);
    final dash = ref.watch(dashboardProvider);

    final int maliciousCount = sim.vehicles
        .where((v) => v.isAttacking || v.trustScore < 40.0)
        .length;
    final int rejectedAlerts = sim.rejectedUnverifiedAlertsCount;
    final int totalPoliceAndIncidents =
        sim.policeReports.length + sim.securityIncidents.length;
    final int accidentsCount = sim.accidentReports.length;
    final int v2vLogsCount = sim.v2vLogs.length +
        ((_backendReport['v2v_logs_count'] as num?)?.toInt() ?? 0);

    // Aggregate real attack distribution from backend + simulation incidents
    final Map<String, int> dist = {};
    if (_backendReport['attack_distribution'] is Map) {
      (_backendReport['attack_distribution'] as Map).forEach((k, v) {
        final cnt = (v as num?)?.toInt() ?? 0;
        if (cnt > 0) dist[k.toString()] = (dist[k.toString()] ?? 0) + cnt;
      });
    }
    for (final inc in sim.securityIncidents) {
      dist[inc.detectedBehavior] = (dist[inc.detectedBehavior] ?? 0) + 1;
    }

    const palette = [
      Color(0xFFEF4444),
      Color(0xFF3B82F6),
      Color(0xFFF59E0B),
      Color(0xFF8B5CF6),
      Color(0xFF10B981),
    ];

    final distEntries = dist.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final totalDist = distEntries.fold<int>(0, (s, e) => s + e.value);

    return Scaffold(
      backgroundColor: AppTheme.secondarySurface,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          'Live Security Reports',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Backend Report',
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: _fetchLiveReport,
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
                    'Sahiwal Live Telemetry & Backend Audit',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _loading
                      ? 'Syncing...'
                      : (_backendReport.isNotEmpty
                          ? 'LIVE FASTAPI'
                          : 'LOCAL SESSION'),
                  style: GoogleFonts.outfit(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: _backendReport.isNotEmpty
                        ? AppTheme.safe
                        : AppTheme.warning,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.28,
              children: [
                _buildMetricCard(
                    'Untrusted / Rogue Nodes', '$maliciousCount', AppTheme.error),
                _buildMetricCard('Unverified Alerts Rejected',
                    '$rejectedAlerts', const Color(0xFF0F766E)),
                _buildMetricCard('Police & Security Logs',
                    '$totalPoliceAndIncidents', AppTheme.primary),
                _buildMetricCard('OBB-SAT Collisions', '$accidentsCount',
                    const Color(0xFF2563EB)),
              ],
            ),

            const SizedBox(height: 16),

            // Dynamic Attack Distribution Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Observed Misbehavior Distribution ($totalDist events)',
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (distEntries.isEmpty)
                    Text(
                      'Zero attack events recorded yet. Run a Guided Demo Scenario or AI Model Lab inference to populate real statistics.',
                      style: GoogleFonts.outfit(
                          fontSize: 12, color: AppTheme.textSecondary),
                    )
                  else
                    Row(
                      children: [
                        SizedBox(
                          width: 110,
                          height: 110,
                          child: PieChart(
                            PieChartData(
                              sectionsSpace: 2,
                              centerSpaceRadius: 30,
                              sections: List.generate(
                                distEntries.take(5).length,
                                (idx) => PieChartSectionData(
                                  color: palette[idx % palette.length],
                                  value: distEntries[idx].value.toDouble(),
                                  radius: 18,
                                  showTitle: false,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: List.generate(
                              distEntries.take(5).length,
                              (idx) {
                                final e = distEntries[idx];
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: palette[idx % palette.length],
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          e.key,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.outfit(
                                              fontSize: 11.2,
                                              color: AppTheme.textPrimary),
                                        ),
                                      ),
                                      Text(
                                        '${e.value}',
                                        style: GoogleFonts.outfit(
                                            fontSize: 11.2,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.textPrimary),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'System Counters',
                    style: GoogleFonts.outfit(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '• V2V / V2I Packet Logs: $v2vLogsCount (Accepted ${sim.acceptedCount}, Rejected ${sim.rejectedCount}, Dropped ${sim.droppedCount})\n'
                    '• Active Monitored Fleet: ${sim.vehicles.length} live simulation nodes (${dash.vehicles.length} backend registry)\n'
                    '• XAI Detection Records: ${sim.explanationHistory.length} local + backend history',
                    style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                        height: 1.45),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _isDownloading ? null : _handleDownload,
                icon: const Icon(Icons.download_rounded, size: 18),
                label: Text(
                  _isDownloading
                      ? 'Exporting Live CSV...'
                      : 'Export Live Sahiwal Audit CSV',
                  style: GoogleFonts.outfit(
                      fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCard(String title, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: GoogleFonts.outfit(
                  fontSize: 22, fontWeight: FontWeight.bold, color: color),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
                fontSize: 11.2,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }
}
