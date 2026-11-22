import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/core/utils/report_downloader.dart';

class SecurityReportsScreen extends ConsumerStatefulWidget {
  const SecurityReportsScreen({super.key});

  @override
  ConsumerState<SecurityReportsScreen> createState() => _SecurityReportsScreenState();
}

class _SecurityReportsScreenState extends ConsumerState<SecurityReportsScreen> {
  String _selectedTimeframe = 'This Week';
  bool _isDownloading = false;

  Map<String, List<String>> get _timeframeStats => {
    'Today': ['1', '0', '3', '0'],
    'This Week': ['15', '3', '42', '6'],
    'This Month': ['58', '11', '164', '19'],
    'All Time': ['230', '45', '650', '72'],
  };

  void _handleDownload() async {
    setState(() => _isDownloading = true);

    // Generate comprehensive CSV audit report content
    final csvContent = StringBuffer();
    csvContent.writeln('VANET XAI MISBEHAVIOR DETECTION & TRUST AUDIT LOG');
    csvContent.writeln('Report Scope:,$_selectedTimeframe');
    csvContent.writeln('Generated At:,${DateTime.now().toIso8601String()}');
    csvContent.writeln('System Authority:,VANET RSU Controller 01');
    csvContent.writeln('');
    csvContent.writeln('Timestamp,Node_ID,Role,Packet_Type,Speed_kmh,Trust_Score_Pct,Risk_Level,Attack_Classification,Top_SHAP_Feature,Action_Taken');
    csvContent.writeln('${DateTime.now().subtract(const Duration(minutes: 2)).toIso8601String()},ATK-707,Attacker,BSM_TELEMETRY,135.4,24.8,CRITICAL,Speed Anomaly,delta_v > +45 km/h,Blacklisted & BSM Dropped');
    csvContent.writeln('${DateTime.now().subtract(const Duration(minutes: 5)).toIso8601String()},EV-AMB-001,Emergency,PRIORITY_BEACON,78.2,99.0,SAFE,Authentic PKI,pki_cert_verified,Preemption Express Corridor Cleared');
    csvContent.writeln('${DateTime.now().subtract(const Duration(minutes: 8)).toIso8601String()},NODE-101,Civilian,BSM_TELEMETRY,58.0,94.2,SAFE,Genuine Traffic,delta_pos < 1.2m,Accepted into Cooperative Mesh');
    csvContent.writeln('${DateTime.now().subtract(const Duration(minutes: 12)).toIso8601String()},ATK-305,Attacker,BSM_TELEMETRY,0.0,32.0,HIGH,False Sudden Brake,accel < -6.5 m/s2 (no obstruction),Quarantined (Host Swerved)');
    csvContent.writeln('${DateTime.now().subtract(const Duration(minutes: 18)).toIso8601String()},NODE-204,Civilian,BSM_TELEMETRY,61.5,91.8,SAFE,Genuine Traffic,trust_decay_normal,Accepted');
    csvContent.writeln('${DateTime.now().subtract(const Duration(minutes: 25)).toIso8601String()},SYB-902,Attacker,BSM_TELEMETRY,60.0,18.5,CRITICAL,Sybil / Identity Spoof,mac_duplicate_cluster,Isolated & RSU Revoked');
    csvContent.writeln('${DateTime.now().subtract(const Duration(minutes: 35)).toIso8601String()},NODE-408,Civilian,BSM_TELEMETRY,54.0,88.4,SAFE,Genuine Traffic,kalman_residual_low,Accepted');
    csvContent.writeln('${DateTime.now().subtract(const Duration(minutes: 42)).toIso8601String()},EV-POL-003,Emergency,PRIORITY_BEACON,85.0,98.5,SAFE,Authentic PKI,pki_cert_verified,Priority Granted');

    final fileName = 'VANET_Security_Audit_Report_${_selectedTimeframe.replaceAll(' ', '_')}.csv';
    final resultMsg = await downloadFile(fileName, csvContent.toString());

    if (mounted) {
      setState(() => _isDownloading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            resultMsg,
            style: GoogleFonts.outfit(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
          ),
          backgroundColor: AppTheme.safe,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.secondarySurface,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          'Security Reports',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 🔹 Timeframe Dropdown (Matching Mockup 11)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedTimeframe,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textSecondary),
                  style: GoogleFonts.outfit(
                    color: AppTheme.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                  ),
                  onChanged: (String? newValue) {
                    if (newValue != null) {
                      setState(() => _selectedTimeframe = newValue);
                    }
                  },
                  items: <String>['Today', 'This Week', 'This Month', 'All Time']
                      .map<DropdownMenuItem<String>>((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text(value),
                    );
                  }).toList(),
                ),
              ),
            ),

            const SizedBox(height: 14),

            // 🔹 4 Stat Summary Cards (2x2 Grid matching Mockup 11)
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.35,
              children: [
                _buildMetricCard('Malicious Vehicles', _timeframeStats[_selectedTimeframe]?[0] ?? '15', AppTheme.error),
                _buildMetricCard('Fake Emergencies', _timeframeStats[_selectedTimeframe]?[1] ?? '3', AppTheme.warning),
                _buildMetricCard('Total Alerts', _timeframeStats[_selectedTimeframe]?[2] ?? '42', AppTheme.primary),
                _buildMetricCard('Accidents', _timeframeStats[_selectedTimeframe]?[3] ?? '6', const Color(0xFF2563EB)),
              ],
            ),

            const SizedBox(height: 18),

            // 🔹 Attack Types Donut Chart Section (Matching Mockup 11)
            Container(
              padding: const EdgeInsets.all(16),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Attack Types',
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      // Donut Chart
                      SizedBox(
                        width: 120,
                        height: 120,
                        child: PieChart(
                          PieChartData(
                            sectionsSpace: 2,
                            centerSpaceRadius: 36,
                            sections: [
                              PieChartSectionData(color: const Color(0xFF10B981), value: 30, radius: 20, showTitle: false),
                              PieChartSectionData(color: const Color(0xFF3B82F6), value: 20, radius: 20, showTitle: false),
                              PieChartSectionData(color: const Color(0xFFF59E0B), value: 20, radius: 20, showTitle: false),
                              PieChartSectionData(color: const Color(0xFFEF4444), value: 15, radius: 20, showTitle: false),
                              PieChartSectionData(color: const Color(0xFF8B5CF6), value: 10, radius: 20, showTitle: false),
                              PieChartSectionData(color: const Color(0xFF9CA3AF), value: 5, radius: 20, showTitle: false),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 18),

                      // Donut Legend
                      Expanded(
                        child: Column(
                          children: [
                            _buildAttackLegendRow('False Position', '30%', const Color(0xFF10B981)),
                            const SizedBox(height: 5),
                            _buildAttackLegendRow('False Speed', '20%', const Color(0xFF3B82F6)),
                            const SizedBox(height: 5),
                            _buildAttackLegendRow('Sybil Attack', '20%', const Color(0xFFF59E0B)),
                            const SizedBox(height: 5),
                            _buildAttackLegendRow('Replay Attack', '15%', const Color(0xFFEF4444)),
                            const SizedBox(height: 5),
                            _buildAttackLegendRow('DoS Behavior', '10%', const Color(0xFF8B5CF6)),
                            const SizedBox(height: 5),
                            _buildAttackLegendRow('Others', '5%', const Color(0xFF9CA3AF)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            // 🔹 Full-width Download Report Button (Matching Mockup 11)
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                onPressed: _isDownloading ? null : _handleDownload,
                child: _isDownloading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.surface),
                      )
                    : Text(
                        'Download Report',
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 11,
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: GoogleFonts.outfit(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttackLegendRow(String title, String percent, Color color) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 10.5,
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 4),
        Text(
          percent,
          style: GoogleFonts.outfit(
            fontSize: 10.5,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }
}
