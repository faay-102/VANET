import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';

class DriverXAIScreen extends StatefulWidget {
  final String vehicleId;

  const DriverXAIScreen({
    super.key,
    required this.vehicleId,
  });

  @override
  State<DriverXAIScreen> createState() => _DriverXAIScreenState();
}

class _DriverXAIScreenState extends State<DriverXAIScreen> {
  int _selectedScenario = 0; // 0: EventualStop, 1: Speed Anomaly, 2: Normal

  final List<Map<String, dynamic>> _scenarios = [
    {
      'chip': 'EventualStop',
      'title': 'Malicious — EventualStop (Attack 16)',
      'isMalicious': true,
      'confidence': 99.9,
      'trust': 71.0,
      'summary':
          'Vehicle reported 8.4 m/s speed while GPS position remained completely frozen (0.0m displacement).',
      'advice': 'Maintain 25m buffer and ignore collision broadcasts from this node.',
      'bars': [
        {'name': 'delta_pos_magnitude', 'val': 3.12, 'max': 3.5},
        {'name': 'speed_mag2', 'val': 1.47, 'max': 3.5},
        {'name': 'pos_residual', 'val': 0.87, 'max': 3.5},
        {'name': 'delta_spd_magnitude', 'val': 0.54, 'max': 3.5},
        {'name': 'acceleration_magnitude', 'val': 0.22, 'max': 3.5},
      ],
    },
    {
      'chip': 'Speed Spike',
      'title': 'Malicious — Kinematic Speed Anomaly',
      'isMalicious': true,
      'confidence': 97.4,
      'trust': 54.0,
      'summary':
          'Abrupt acceleration spike (+18.4 m/s²) exceeds physical sedan dynamics envelope.',
      'advice': 'Flagged by XGBoost; autonomous lane-dodge readiness elevated.',
      'bars': [
        {'name': 'acceleration_magnitude', 'val': 2.80, 'max': 3.5},
        {'name': 'delta_spd_magnitude', 'val': 1.45, 'max': 3.5},
        {'name': 'speed_mag2', 'val': 0.55, 'max': 3.5},
        {'name': 'pos_residual', 'val': 0.20, 'max': 3.5},
        {'name': 'delta_pos_magnitude', 'val': 0.10, 'max': 3.5},
      ],
    },
    {
      'chip': 'Normal Car',
      'title': 'Trusted — Compliant Telemetry',
      'isMalicious': false,
      'confidence': 99.6,
      'trust': 94.0,
      'summary':
          'Reported speed (19.9 m/s) matches actual displacement (19.9m/s) with near-zero physics residual (0.09).',
      'advice': 'Safe cooperative V2V neighbor — standard cruise headway.',
      'bars': [
        {'name': 'delta_pos_magnitude', 'val': -3.20, 'max': 3.5},
        {'name': 'pos_residual', 'val': -0.75, 'max': 3.5},
        {'name': 'speed_mag2', 'val': -0.45, 'max': 3.5},
        {'name': 'delta_spd_magnitude', 'val': -0.12, 'max': 3.5},
        {'name': 'acceleration_magnitude', 'val': -0.05, 'max': 3.5},
      ],
    },
  ];

  @override
  Widget build(BuildContext context) {
    final data = _scenarios[_selectedScenario];
    final bool isMal = data['isMalicious'] as bool;
    final double conf = data['confidence'] as double;
    final double trust = data['trust'] as double;
    final Color accent = isMal ? AppTheme.error : AppTheme.safe;
    final List<Map<String, dynamic>> bars =
        (data['bars'] as List).cast<Map<String, dynamic>>();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          'AI Explanation (SHAP)',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 🔹 Interactive Scenario Switcher
            Row(
              children: List.generate(_scenarios.length, (i) {
                final selected = i == _selectedScenario;
                final isRed = _scenarios[i]['isMalicious'] as bool;
                final c = isRed ? AppTheme.error : AppTheme.safe;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: i < 2 ? 8 : 0),
                    child: InkWell(
                      onTap: () => setState(() => _selectedScenario = i),
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: selected ? c : AppTheme.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: selected ? c : AppTheme.border),
                        ),
                        child: Text(
                          _scenarios[i]['chip'] as String,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: selected ? Colors.white : AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),

            const SizedBox(height: 16),

            // 🔹 Confidence Ring & Decision Hero Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: accent.withOpacity(0.45), width: 1.5),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 72,
                    height: 72,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: conf / 100.0,
                          strokeWidth: 7,
                          backgroundColor: accent.withOpacity(0.15),
                          valueColor: AlwaysStoppedAnimation<Color>(accent),
                        ),
                        Center(
                          child: Text(
                            '${conf.toStringAsFixed(1)}%',
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              color: accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data['title'] as String,
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          data['summary'] as String,
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Trust Score: ${trust.toStringAsFixed(0)} / 100',
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 🔹 Visual TreeSHAP Feature Attribution Bars
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TreeSHAP Feature Contributions (XGBoost)',
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.bold,
                      fontSize: 14.5,
                      color: AppTheme.primary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ...bars.map((b) {
                    final double v = (b['val'] as num).toDouble();
                    final double maxV = (b['max'] as num).toDouble();
                    final double ratio = (v.abs() / maxV).clamp(0.05, 1.0);
                    final Color barColor =
                        v >= 0 ? AppTheme.error : AppTheme.safe;
                    final String sign = v >= 0 ? '+' : '';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                b['name'] as String,
                                style: GoogleFonts.outfit(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              Text(
                                '$sign${v.toStringAsFixed(2)}',
                                style: GoogleFonts.outfit(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: barColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 8,
                              backgroundColor: AppTheme.border.withOpacity(0.5),
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(barColor),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 🔹 Crisp 1-Line Driver Action Pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: accent.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(
                    isMal ? Icons.shield_outlined : Icons.verified_rounded,
                    color: accent,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      data['advice'] as String,
                      style: GoogleFonts.outfit(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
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
}
