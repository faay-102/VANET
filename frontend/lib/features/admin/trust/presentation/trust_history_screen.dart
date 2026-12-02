import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/dashboard_provider.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';
import 'package:vanet_mobile/models/trust_model.dart';
import 'package:vanet_mobile/widgets/status_badge.dart';

class TrustHistoryScreen extends ConsumerStatefulWidget {
  final String vehicleId;
  final double currentScore;
  final String status;

  const TrustHistoryScreen({
    super.key,
    this.vehicleId = 'VEH-101',
    this.currentScore = 88.0,
    this.status = 'Trusted',
  });

  @override
  ConsumerState<TrustHistoryScreen> createState() => _TrustHistoryScreenState();
}

class _TrustHistoryScreenState extends ConsumerState<TrustHistoryScreen> {
  TrustModel? _liveTrust;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchLiveTrust();
  }

  Future<void> _fetchLiveTrust() async {
    final api = ref.read(vanetApiServiceProvider);
    final res = await api.getTrustScore(widget.vehicleId);
    if (!mounted) return;
    setState(() {
      _liveTrust = res;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final simState = ref.watch(simulationProvider);
    final dashState = ref.watch(dashboardProvider);

    final simVehicles =
        simState.vehicles.where((v) => v.id == widget.vehicleId).toList();
    final dashMatches = dashState.trustRankings
        .where((t) => t.vehicleId == widget.vehicleId)
        .toList();

    final TrustModel trust = _liveTrust ??
        (simVehicles.isNotEmpty
            ? TrustModel(
                vehicleId: simVehicles.first.id,
                currentTrust: simVehicles.first.trustScore,
                previousTrust: simVehicles.first.trustScore,
                trustChange: 0.0,
                reason: simVehicles.first.isAttacking
                    ? 'Active ${simVehicles.first.attackType} penalized by Dynamic Trust Engine.'
                    : 'Consistent Sahiwal V2V telemetry (${simVehicles.first.licensePlate}).',
                trustHistory: simVehicles.first.trustHistory.isNotEmpty
                    ? simVehicles.first.trustHistory
                    : [simVehicles.first.trustScore],
                attackCount: simVehicles.first.isAttacking ? 1 : 0,
                directObservation: simVehicles.first.trustFactors['direct'] ??
                    simVehicles.first.trustScore,
                historicalBehavior:
                    simVehicles.first.trustFactors['historical'] ??
                        simVehicles.first.trustScore,
                communicationConsistency:
                    simVehicles.first.trustFactors['communication'] ??
                        simVehicles.first.trustScore,
                xaiConfidence: simVehicles.first.trustFactors['xai'] ??
                    (simVehicles.first.isAttacking ? 25.0 : 98.0),
              )
            : (dashMatches.isNotEmpty
                ? dashMatches.first
                : TrustModel(
                    vehicleId: widget.vehicleId,
                    currentTrust: widget.currentScore,
                    previousTrust: widget.currentScore,
                    trustChange: 0.0,
                    reason: 'Baseline initialized trust state.',
                    trustHistory: [widget.currentScore],
                    attackCount: 0,
                  )));

    final category = trust.category;
    final badgeColor = category == 'Untrusted'
        ? AppTheme.error
        : (category == 'Suspicious' ? AppTheme.warning : AppTheme.safe);

    final trendPoints = trust.trustHistory.length >= 2
        ? trust.trustHistory
        : [trust.previousTrust, trust.currentTrust];

    final spots = List<FlSpot>.generate(
      trendPoints.length,
      (i) => FlSpot(i.toDouble(), trendPoints[i].clamp(0.0, 100.0).toDouble()),
    );

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 18, color: AppTheme.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Auditable Trust History',
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: AppTheme.primary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Live Audit',
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: _fetchLiveTrust,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Vehicle ID: ${trust.vehicleId}',
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  Text(
                    _loading
                        ? 'Syncing...'
                        : (_liveTrust != null
                            ? 'LIVE FASTAPI AUDIT'
                            : 'LOCAL SESSION'),
                    style: GoogleFonts.outfit(
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: _liveTrust != null
                          ? AppTheme.safe
                          : AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // 1. Current Score & Category Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: badgeColor.withOpacity(0.4)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Composite Trust Score',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: '${trust.currentTrust.toStringAsFixed(1)} ',
                                style: GoogleFonts.outfit(
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                  color: badgeColor,
                                ),
                              ),
                              TextSpan(
                                text: '/ 100',
                                style: GoogleFonts.outfit(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        StatusBadge(label: category, color: badgeColor),
                        const SizedBox(height: 6),
                        Text(
                          'Time Decay: ${(trust.timeDecayFactor * 100).toStringAsFixed(0)}%',
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 2. Weighted Contributing Factors Breakdown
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
                      'Contributing Trust Factors',
                      style: GoogleFonts.outfit(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _factorRow(
                      'Direct Observation',
                      trust.directObservation,
                      trust.weights['direct_observation'] ?? 0.40,
                    ),
                    _factorRow(
                      'Historical Behavior (Time Decay)',
                      trust.historicalBehavior,
                      trust.weights['historical_behavior'] ?? 0.30,
                    ),
                    _factorRow(
                      'Communication Consistency',
                      trust.communicationConsistency,
                      trust.weights['communication_consistency'] ?? 0.20,
                    ),
                    _factorRow(
                      'XAI Confidence',
                      trust.xaiConfidence,
                      trust.weights['xai_confidence'] ?? 0.10,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 3. Dynamic Trust Score Trend Chart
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
                      'Trust Score Trend (${spots.length} epochs)',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 170,
                      child: LineChart(
                        LineChartData(
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: false,
                            getDrawingHorizontalLine: (val) => const FlLine(
                              color: AppTheme.border,
                              strokeWidth: 1,
                            ),
                          ),
                          titlesData: FlTitlesData(
                            rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                            topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 30,
                                interval: 25,
                                getTitlesWidget: (value, meta) => Text(
                                  value.toInt().toString(),
                                  style: GoogleFonts.outfit(
                                      fontSize: 10,
                                      color: AppTheme.textSecondary),
                                ),
                              ),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 22,
                                interval: 1,
                                getTitlesWidget: (value, meta) => Text(
                                  'T${value.toInt() + 1}',
                                  style: GoogleFonts.outfit(
                                      fontSize: 9.5,
                                      color: AppTheme.textSecondary),
                                ),
                              ),
                            ),
                          ),
                          borderData: FlBorderData(show: false),
                          minX: 0,
                          maxX: (spots.length - 1).toDouble().clamp(1.0, 100.0).toDouble(),
                          minY: 0,
                          maxY: 100,
                          lineBarsData: [
                            LineChartBarData(
                              spots: spots,
                              isCurved: true,
                              curveSmoothness: 0.3,
                              color: badgeColor,
                              barWidth: 3,
                              isStrokeCapRound: true,
                              dotData: const FlDotData(show: true),
                              belowBarData: BarAreaData(
                                show: true,
                                color: badgeColor.withOpacity(0.12),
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

              // 4. Auditable Trust History Timeline
              Text(
                'Auditable Trust Event Log (${trust.auditLog.length})',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              if (trust.auditLog.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Text(
                    trust.reason,
                    style: GoogleFonts.outfit(
                        fontSize: 12, color: AppTheme.textSecondary),
                  ),
                )
              else
                ...trust.auditLog.reversed.take(15).map((evt) {
                  final isDrop = evt.delta < 0;
                  final c = isDrop ? AppTheme.error : AppTheme.safe;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.withOpacity(0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${evt.previousScore.toStringAsFixed(1)} → ${evt.currentScore.toStringAsFixed(1)} (${evt.delta >= 0 ? "+" : ""}${evt.delta.toStringAsFixed(1)})',
                              style: GoogleFonts.outfit(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: c,
                              ),
                            ),
                            Text(
                              evt.isUncertain
                                  ? 'UNCERTAIN-CAPPED'
                                  : evt.trustStatus.toUpperCase(),
                              style: GoogleFonts.outfit(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: evt.isUncertain
                                    ? AppTheme.warning
                                    : AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          evt.reason,
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            color: AppTheme.textPrimary,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${evt.timestamp} · Conf ${evt.confidence.toStringAsFixed(1)}% · Decay ${(evt.timeDecayFactor * 100).toStringAsFixed(0)}%',
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  );
                }),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _factorRow(String label, double score, double weight) {
    final c = score >= 80
        ? AppTheme.safe
        : (score >= 40 ? AppTheme.warning : AppTheme.error);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$label (${(weight * 100).round()}%)',
                style: GoogleFonts.outfit(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textPrimary),
              ),
              Text(
                '${score.toStringAsFixed(1)} / 100',
                style: GoogleFonts.outfit(
                    fontSize: 12, fontWeight: FontWeight.bold, color: c),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (score / 100.0).clamp(0.0, 1.0).toDouble(),
              minHeight: 7,
              backgroundColor: AppTheme.secondarySurface,
              color: c,
            ),
          ),
        ],
      ),
    );
  }
}
