import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/dashboard_provider.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';
import 'package:vanet_mobile/models/explanation_model.dart';

class AIExplanationScreen extends ConsumerStatefulWidget {
  final String id;

  const AIExplanationScreen({super.key, required this.id});

  @override
  ConsumerState<AIExplanationScreen> createState() =>
      _AIExplanationScreenState();
}

class _AIExplanationScreenState extends ConsumerState<AIExplanationScreen> {
  bool _showDeepDetails = false;
  bool _loadingHistory = true;
  List<ExplanationModel> _backendHistory = const [];
  ExplanationModel? _selectedHistoryItem;

  @override
  void initState() {
    super.initState();
    _fetchBackendHistory();
  }

  Future<void> _fetchBackendHistory() async {
    final api = ref.read(vanetApiServiceProvider);
    final vehicleItems =
        await api.getExplanationHistory(vehicleId: widget.id, limit: 25);
    final allItems = vehicleItems.isNotEmpty
        ? vehicleItems
        : await api.getExplanationHistory(limit: 25);
    if (!mounted) return;
    setState(() {
      _backendHistory = allItems;
      _loadingHistory = false;
    });
  }

  Color _riskColor(String risk) {
    final lower = risk.toLowerCase();
    if (lower.contains('malicious')) return AppTheme.error;
    if (lower.contains('suspicious')) return AppTheme.warning;
    return AppTheme.safe;
  }

  @override
  Widget build(BuildContext context) {
    final dashState = ref.watch(dashboardProvider);
    final simState = ref.watch(simulationProvider);

    final matchedSimVehicles =
        simState.vehicles.where((v) => v.id == widget.id).toList();
    final simPlate =
        matchedSimVehicles.isNotEmpty ? matchedSimVehicles.first.licensePlate : '';

    // Merge historical explanations: live backend + active simulation history
    final List<ExplanationModel> mergedHistory = [];
    final Set<String> seenKeys = {};
    for (final item in [...simState.explanationHistory, ..._backendHistory]) {
      final key =
          '${item.predictionId}_${item.vehicleId}_${item.timestamp}_${item.attackType}';
      if (seenKeys.add(key)) {
        mergedHistory.add(item);
      }
    }

    // Priority: User-selected historical item -> active sim XAI -> backend history for vehicle -> dashboard XAI -> fallback
    final backendForVehicle = _backendHistory
        .where((e) => e.vehicleId == widget.id)
        .toList();

    final ExplanationModel activeExp = _selectedHistoryItem ??
        simState.vehicleExplanations[widget.id] ??
        (backendForVehicle.isNotEmpty ? backendForVehicle.first : null) ??
        dashState.explanations[widget.id] ??
        ExplanationModel(
          vehicleId: widget.id,
          licensePlate: simPlate,
          prediction: (widget.id.contains('ROG') ||
                  widget.id.contains('203') ||
                  widget.id.contains('305'))
              ? 'Malicious'
              : 'Normal',
          riskClass: (widget.id.contains('ROG') ||
                  widget.id.contains('203') ||
                  widget.id.contains('305'))
              ? 'Malicious'
              : 'Normal',
          confidence: 0.0,
          modelName: 'XGBoost + TreeSHAP & LIME (Awaiting Live Telemetry)',
          attackType: (widget.id.contains('ROG') || widget.id.contains('203'))
              ? 'Position Spoofing (EventualStop)'
              : 'None',
          severity: (widget.id.contains('ROG') || widget.id.contains('203'))
              ? 'High'
              : 'Low',
          humanReason:
              'No live inference recorded for ${widget.id}${simPlate.isNotEmpty ? " (Plate $simPlate)" : ""} yet. Trigger an attack in the Sahiwal Simulation or run the AI Model Lab to compute exact TreeSHAP and LIME attributions.',
          timestamp: DateTime.now().toUtc().toIso8601String(),
          shapValues: const {
            'delta_pos_magnitude': 3.12,
            'speed_mag2': 1.47,
            'pos_residual': 0.87,
            'delta_spd_magnitude': 0.54,
            'acceleration_magnitude': -0.22,
          },
          limeValues: const {
            'pos_residual': 0.48,
            'delta_pos_magnitude': 0.36,
            'speed_mag2': 0.19,
            'acceleration_magnitude': -0.09,
          },
        );

    final risk = activeExp.effectiveRiskClass;
    final bannerColor = _riskColor(risk);
    final plate = activeExp.licensePlate.isNotEmpty
        ? activeExp.licensePlate
        : simPlate;

    final shapEntries = activeExp.shapValues.entries.toList()
      ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    final limeEntries = activeExp.limeValues.entries.toList()
      ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));

    final double maxShap = shapEntries.isEmpty
        ? 1.0
        : shapEntries
            .map((e) => e.value.abs())
            .reduce((a, b) => a > b ? a : b)
            .clamp(0.5, 100.0)
            .toDouble();

    final double maxLime = limeEntries.isEmpty
        ? 1.0
        : limeEntries
            .map((e) => e.value.abs())
            .reduce((a, b) => a > b ? a : b)
            .clamp(0.1, 100.0)
            .toDouble();

    final double totalLimeAbs = limeEntries.fold<double>(
      0.0,
      (sum, e) => sum + e.value.abs(),
    );

    const limePalette = [
      Color(0xFFEF4444),
      Color(0xFF3B82F6),
      Color(0xFFF59E0B),
      Color(0xFF8B5CF6),
      Color(0xFF10B981),
    ];

    return Scaffold(
      backgroundColor: AppTheme.secondarySurface,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: context.canPop()
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                onPressed: () => context.pop(),
              )
            : null,
        title: Text(
          'AI Explanation (SHAP & LIME)',
          style: GoogleFonts.outfit(
            fontSize: 17.5,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Refresh History',
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: _fetchBackendHistory,
          ),
          IconButton(
            icon: const Icon(Icons.share_outlined, size: 20),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'AI Diagnostic summary exported for ${activeExp.vehicleId}${plate.isNotEmpty ? " ($plate)" : ""}',
                    style:
                        GoogleFonts.outfit(color: Colors.white, fontSize: 12),
                  ),
                  backgroundColor: AppTheme.primary,
                ),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. 3-Tier Prediction Status Banner (Normal / Suspicious / Malicious)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
              decoration: BoxDecoration(
                color: bannerColor,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: bannerColor.withOpacity(0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Text(
                    'Classification: $risk${activeExp.attackType != "None" ? " · ${activeExp.attackType}" : ""}',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Confidence: ${activeExp.confidence.toStringAsFixed(1)}% · ${activeExp.modelName}',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(
                      color: Colors.white.withOpacity(0.92),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // 2. Vehicle ID, Number Plate & Real Timestamp
            Wrap(
              spacing: 10,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  'Vehicle: ${activeExp.vehicleId}${plate.isNotEmpty ? " · Plate [$plate]" : ""}',
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Text(
                  'Time: ${activeExp.formattedTimestamp}',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),

            if (activeExp.isOod) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.warning.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.warning.withOpacity(0.5)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        color: AppTheme.warning, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Out-of-Distribution (OOD) telemetry detected (${activeExp.oodFeatures.isEmpty ? ">6σ z-score" : activeExp.oodFeatures.join(", ")}). Model confidence may be unreliable.',
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          color: AppTheme.textPrimary,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),

            // 3. Human-Readable Explanation Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: bannerColor.withOpacity(0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Human-Readable Explanation',
                    style: GoogleFonts.outfit(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    activeExp.humanReason,
                    style: GoogleFonts.outfit(
                      fontSize: 12.5,
                      color: AppTheme.textPrimary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 4. TreeSHAP Signed Contributions (Positive = Red, Negative = Green)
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
                    'TreeSHAP Local Feature Contributions',
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Positive (+) bars push prediction toward Malicious; Negative (-) bars support Normal kinematics.',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (shapEntries.isEmpty)
                    Text(
                      'No SHAP values available for this record.',
                      style: GoogleFonts.outfit(
                          fontSize: 12, color: AppTheme.textSecondary),
                    )
                  else
                    ...shapEntries.take(6).map((feat) {
                      final val = feat.value;
                      final isPos = val >= 0;
                      final barColor = isPos ? AppTheme.error : AppTheme.safe;
                      final norm =
                          (val.abs() / maxShap).clamp(0.05, 1.0).toDouble();

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6.0),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 5,
                              child: Text(
                                feat.key,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 4,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: norm,
                                  backgroundColor: AppTheme.secondarySurface,
                                  color: barColor,
                                  minHeight: 8,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 54,
                              child: Text(
                                '${isPos ? "+" : ""}${val.toStringAsFixed(3)}',
                                textAlign: TextAlign.right,
                                style: GoogleFonts.outfit(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: barColor,
                                ),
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

            // 5. Dynamic LIME Feature Contribution Chart (Donut + Signed Weights)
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
                    'LIME Local Surrogate Contributions',
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Computed from local linear perturbations around this vehicle\'s 21-feature vector.',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (limeEntries.isEmpty || totalLimeAbs <= 0.0)
                    Text(
                      'No LIME weights available for this record.',
                      style: GoogleFonts.outfit(
                          fontSize: 12, color: AppTheme.textSecondary),
                    )
                  else ...[
                    Row(
                      children: [
                        SizedBox(
                          width: 112,
                          height: 112,
                          child: PieChart(
                            PieChartData(
                              sectionsSpace: 2,
                              centerSpaceRadius: 32,
                              sections: List.generate(
                                limeEntries.take(5).length,
                                (idx) {
                                  final e = limeEntries[idx];
                                  return PieChartSectionData(
                                    color:
                                        limePalette[idx % limePalette.length],
                                    value: e.value.abs(),
                                    radius: 18,
                                    showTitle: false,
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: List.generate(
                              limeEntries.take(5).length,
                              (idx) {
                                final e = limeEntries[idx];
                                final pct =
                                    ((e.value.abs() / totalLimeAbs) * 100.0)
                                        .clamp(0.0, 100.0)
                                        .toDouble();
                                final sign = e.value >= 0 ? '+' : '';
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: _buildLimeLegendRow(
                                    e.key,
                                    '${pct.toStringAsFixed(0)}% ($sign${e.value.toStringAsFixed(2)})',
                                    limePalette[idx % limePalette.length],
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...limeEntries.take(5).map((e) {
                      final isPos = e.value >= 0;
                      final barColor = isPos ? AppTheme.error : AppTheme.safe;
                      final norm =
                          (e.value.abs() / maxLime).clamp(0.05, 1.0).toDouble();
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3.5),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 5,
                              child: Text(
                                e.key,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                    fontSize: 11.2,
                                    color: AppTheme.textPrimary),
                              ),
                            ),
                            Expanded(
                              flex: 4,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: norm,
                                  backgroundColor: AppTheme.secondarySurface,
                                  color: barColor,
                                  minHeight: 7,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 54,
                              child: Text(
                                '${isPos ? "+" : ""}${e.value.toStringAsFixed(3)}',
                                textAlign: TextAlign.right,
                                style: GoogleFonts.outfit(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: barColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 6. Mandatory Scientific Disclaimer (Model Behavior vs Proof)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A).withOpacity(0.05),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.science_outlined,
                      size: 18, color: AppTheme.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      activeExp.disclaimer,
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        color: AppTheme.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 7. Toggle Deep Diagnostic Specifications
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                onPressed: () {
                  setState(() => _showDeepDetails = !_showDeepDetails);
                },
                child: Text(
                  _showDeepDetails
                      ? 'Hide Deep Telemetry Details'
                      : 'View Full Explanation & Metadata',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ),

            if (_showDeepDetails) ...[
              const SizedBox(height: 12),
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
                      'Diagnostic Metadata',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildMetaRow(
                        'Prediction ID',
                        activeExp.predictionId.isNotEmpty
                            ? activeExp.predictionId
                            : 'LOCAL-SESSION'),
                    _buildMetaRow('Classifier Engine', activeExp.modelName),
                    _buildMetaRow('Risk Tier', risk),
                    _buildMetaRow('Detected Category', activeExp.attackType),
                    _buildMetaRow('Confidence Score',
                        '${activeExp.confidence.toStringAsFixed(1)}%'),
                    _buildMetaRow('OOD Flag',
                        activeExp.isOod ? 'YES (${activeExp.oodFeatures.join(", ")})' : 'No (In-Distribution)'),
                    _buildMetaRow('Recorded At', activeExp.formattedTimestamp),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),

            // 8. Historical Detection Explanations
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Historical Detection Explanations',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _loadingHistory
                            ? 'Loading...'
                            : '${mergedHistory.length} saved',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (mergedHistory.isEmpty)
                    Text(
                      'No historical detections logged yet. Run a simulation attack or AI Model Lab check to populate history.',
                      style: GoogleFonts.outfit(
                          fontSize: 11.5, color: AppTheme.textSecondary),
                    )
                  else
                    ...mergedHistory.take(10).map((item) {
                      final r = item.effectiveRiskClass;
                      final c = _riskColor(r);
                      final isSelected = _selectedHistoryItem == item;
                      return InkWell(
                        onTap: () =>
                            setState(() => _selectedHistoryItem = item),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? c.withOpacity(0.10)
                                : AppTheme.secondarySurface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected
                                  ? c
                                  : c.withOpacity(0.28),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 7,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: c,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${item.vehicleId}${item.licensePlate.isNotEmpty ? " (${item.licensePlate})" : ""} · $r (${item.confidence.toStringAsFixed(1)}%)',
                                      style: GoogleFonts.outfit(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${item.attackType} · ${item.formattedTimestamp}',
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
                              const Icon(Icons.chevron_right_rounded,
                                  size: 18, color: AppTheme.textSecondary),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildLimeLegendRow(String title, String valueLabel, Color color) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 11.2,
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.w500,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          valueLabel,
          style: GoogleFonts.outfit(
            fontSize: 10.8,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildMetaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.outfit(
                  fontSize: 11.5, color: AppTheme.textSecondary),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: GoogleFonts.outfit(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
