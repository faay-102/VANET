import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/dashboard_provider.dart';
import 'package:vanet_mobile/features/admin/trust/presentation/widgets/trust_chart.dart';
import 'package:vanet_mobile/features/admin/vehicles/presentation/widgets/trust_badge.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';
import 'package:vanet_mobile/models/trust_model.dart';
import 'package:vanet_mobile/widgets/stat_card.dart';

class TrustManagementScreen extends ConsumerStatefulWidget {
  const TrustManagementScreen({super.key});

  @override
  ConsumerState<TrustManagementScreen> createState() =>
      _TrustManagementScreenState();
}

class _TrustManagementScreenState extends ConsumerState<TrustManagementScreen> {
  double _wDirect = 0.40;
  double _wHistory = 0.30;
  double _wComm = 0.20;
  double _wXai = 0.10;
  double _decayHalfLifeSec = 300.0;
  double _maxUncertainDrop = 10.0;
  bool _configSynced = false;
  List<TrustModel> _liveRankings = const [];

  @override
  void initState() {
    super.initState();
    _loadLiveTrustData();
  }

  Future<void> _loadLiveTrustData() async {
    final api = ref.read(vanetApiServiceProvider);
    final cfg = await api.getTrustConfig();
    final rankings = await api.getTrustRanking();
    if (!mounted) return;
    setState(() {
      if (cfg.isNotEmpty) {
        _wDirect = (cfg['weight_direct'] as num?)?.toDouble() ?? 0.40;
        _wHistory = (cfg['weight_history'] as num?)?.toDouble() ?? 0.30;
        _wComm = (cfg['weight_communication'] as num?)?.toDouble() ?? 0.20;
        _wXai = (cfg['weight_xai'] as num?)?.toDouble() ?? 0.10;
        _decayHalfLifeSec =
            (cfg['decay_half_life_seconds'] as num?)?.toDouble() ?? 300.0;
        _maxUncertainDrop =
            (cfg['max_single_uncertain_drop'] as num?)?.toDouble() ?? 10.0;
        _configSynced = true;
      }
      if (rankings.isNotEmpty) {
        _liveRankings = rankings;
      }
    });
  }

  void _openConfigEditor() {
    double d = _wDirect;
    double h = _wHistory;
    double c = _wComm;
    double x = _wXai;
    double hl = _decayHalfLifeSec;
    double cap = _maxUncertainDrop;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final sum = d + h + c + x;
            final normD = sum > 0 ? d / sum : 0.40;
            final normH = sum > 0 ? h / sum : 0.30;
            final normC = sum > 0 ? c / sum : 0.20;
            final normX = sum > 0 ? x / sum : 0.10;

            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Configure Trust Scoring Rules',
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Weights auto-normalize to 100% upon saving to FastAPI.',
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _weightSlider(
                      'Direct Observation',
                      '${(normD * 100).toStringAsFixed(0)}%',
                      d,
                      0.1,
                      0.7,
                      (v) => setModalState(() => d = v),
                    ),
                    _weightSlider(
                      'Historical Behavior (Time Decay)',
                      '${(normH * 100).toStringAsFixed(0)}%',
                      h,
                      0.1,
                      0.6,
                      (v) => setModalState(() => h = v),
                    ),
                    _weightSlider(
                      'Communication Consistency',
                      '${(normC * 100).toStringAsFixed(0)}%',
                      c,
                      0.05,
                      0.5,
                      (v) => setModalState(() => c = v),
                    ),
                    _weightSlider(
                      'XAI Confidence',
                      '${(normX * 100).toStringAsFixed(0)}%',
                      x,
                      0.05,
                      0.4,
                      (v) => setModalState(() => x = v),
                    ),
                    _weightSlider(
                      'Historical Time-Decay Half-Life',
                      '${hl.round()} s',
                      hl,
                      60.0,
                      900.0,
                      (v) => setModalState(() => hl = v),
                    ),
                    _weightSlider(
                      'Max Drop on Single Uncertain Prediction',
                      '-${cap.round()} pts',
                      cap,
                      4.0,
                      20.0,
                      (v) => setModalState(() => cap = v),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () async {
                        final roundedD =
                            double.parse(normD.toStringAsFixed(3));
                        final roundedH =
                            double.parse(normH.toStringAsFixed(3));
                        final roundedC =
                            double.parse(normC.toStringAsFixed(3));
                        final roundedX = double.parse(
                            (1.0 - roundedD - roundedH - roundedC)
                                .toStringAsFixed(3));

                        final api = ref.read(vanetApiServiceProvider);
                        await api.updateTrustConfig({
                          'weight_direct': roundedD,
                          'weight_history': roundedH,
                          'weight_communication': roundedC,
                          'weight_xai': roundedX,
                          'decay_half_life_seconds': hl,
                          'max_single_uncertain_drop': cap,
                        });
                        if (!mounted) return;
                        setState(() {
                          _wDirect = roundedD;
                          _wHistory = roundedH;
                          _wComm = roundedC;
                          _wXai = roundedX;
                          _decayHalfLifeSec = hl;
                          _maxUncertainDrop = cap;
                        });
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: const Color(0xFF0F172A),
                            content: Text(
                              'Trust scoring rules updated (${(roundedD * 100).round()}/${(roundedH * 100).round()}/${(roundedC * 100).round()}/${(roundedX * 100).round()}%).',
                            ),
                          ),
                        );
                      },
                      child: Text(
                        'Save Scoring Rules',
                        style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _weightSlider(
    String label,
    String valText,
    double val,
    double min,
    double max,
    ValueChanged<double> onChanged,
  ) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(label,
                  style: GoogleFonts.outfit(
                      fontSize: 12, color: AppTheme.textPrimary)),
            ),
            Text(valText,
                style: GoogleFonts.outfit(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary)),
          ],
        ),
        Slider(
          value: val.clamp(min, max).toDouble(),
          min: min,
          max: max,
          activeColor: AppTheme.primary,
          onChanged: onChanged,
        ),
      ],
    );
  }

  void _showTrustDetails(BuildContext context, TrustModel trust) {
    final scoreColor = trust.currentTrust >= 80
        ? AppTheme.safe
        : (trust.currentTrust >= 40 ? AppTheme.warning : AppTheme.error);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'TRUST AUDIT: ${trust.vehicleId}',
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          letterSpacing: 0.5,
                          color: AppTheme.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.secondarySurface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildDetailCol(
                        'CURRENT',
                        '${trust.currentTrust.toStringAsFixed(1)}%',
                        color: scoreColor,
                      ),
                      _buildDetailCol(
                        'PREVIOUS',
                        '${trust.previousTrust.toStringAsFixed(1)}%',
                      ),
                      _buildDetailCol(
                        'DELTA',
                        '${trust.trustChange >= 0 ? '+' : ''}${trust.trustChange.toStringAsFixed(1)}%',
                        color: trust.trustChange >= 0
                            ? AppTheme.safe
                            : AppTheme.error,
                      ),
                      _buildDetailCol(
                        'DECAY',
                        '${(trust.timeDecayFactor * 100).toStringAsFixed(0)}%',
                        color: AppTheme.primary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'CONTRIBUTING FACTORS',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    letterSpacing: 0.8,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                _factorBar(
                  'Direct Observation',
                  trust.directObservation,
                  trust.weights['direct_observation'] ?? _wDirect,
                ),
                _factorBar(
                  'Historical Behavior (Time-Decayed)',
                  trust.historicalBehavior,
                  trust.weights['historical_behavior'] ?? _wHistory,
                ),
                _factorBar(
                  'Communication Consistency',
                  trust.communicationConsistency,
                  trust.weights['communication_consistency'] ?? _wComm,
                ),
                _factorBar(
                  'XAI Confidence',
                  trust.xaiConfidence,
                  trust.weights['xai_confidence'] ?? _wXai,
                ),
                const SizedBox(height: 12),
                Text(
                  'Assessment Justification:',
                  style: GoogleFonts.outfit(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  trust.reason,
                  style: GoogleFonts.outfit(
                    color: AppTheme.textPrimary,
                    fontSize: 12.2,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'TEMPORAL CONVERGENCE',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    letterSpacing: 0.8,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                TrustChart(history: trust.trustHistory),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    context.push('/trust/history/${trust.vehicleId}');
                  },
                  icon: const Icon(Icons.history_rounded, size: 17),
                  label: Text(
                    'Open Full Auditable History',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _factorBar(String label, double score, double weight) {
    final color = score >= 80
        ? AppTheme.safe
        : (score >= 40 ? AppTheme.warning : AppTheme.error);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  '$label (${(weight * 100).round()}%)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 11.5,
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${score.toStringAsFixed(1)} / 100',
                style: GoogleFonts.outfit(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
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
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  static Widget _buildDetailCol(String label, String value, {Color? color}) {
    return Column(
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            color: AppTheme.textSecondary,
            fontSize: 9.5,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: color ?? AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final dashState = ref.watch(dashboardProvider);
    final simState = ref.watch(simulationProvider);

    // Combine live backend rankings + active Sahiwal simulation vehicles + dashboard rankings
    final Map<String, TrustModel> combinedMap = {};
    for (final t in dashState.trustRankings) {
      combinedMap[t.vehicleId] = t;
    }
    for (final t in _liveRankings) {
      combinedMap[t.vehicleId] = t;
    }
    for (final v in simState.vehicles) {
      combinedMap[v.id] = TrustModel(
        vehicleId: v.id,
        currentTrust: v.trustScore,
        previousTrust: v.trustScore,
        trustChange: 0.0,
        reason: v.isAttacking
            ? 'Active ${v.attackType} penalized by Dynamic Trust Engine.'
            : (v.role == 'suspicious'
                ? 'Jittery telemetry under cautious monitoring.'
                : 'Consistent Sahiwal V2V BSM compliance (${v.licensePlate}).'),
        trustHistory: [95.0, v.trustScore],
        attackCount: v.isAttacking ? 1 : 0,
        directObservation: v.trustFactors['direct'] ?? v.trustScore,
        historicalBehavior: v.trustFactors['historical'] ?? v.trustScore,
        communicationConsistency:
            v.trustFactors['communication'] ?? v.trustScore,
        xaiConfidence: v.trustFactors['xai'] ?? (v.isAttacking ? 22.0 : 98.0),
        weights: {
          'direct_observation': _wDirect,
          'historical_behavior': _wHistory,
          'communication_consistency': _wComm,
          'xai_confidence': _wXai,
        },
      );
    }

    final rankings = combinedMap.values.toList()
      ..sort((a, b) => b.currentTrust.compareTo(a.currentTrust));

    final trustedCount = rankings.where((t) => t.currentTrust >= 80.0).length;
    final suspiciousCount = rankings
        .where((t) => t.currentTrust >= 40.0 && t.currentTrust < 80.0)
        .length;
    final untrustedCount = rankings.where((t) => t.currentTrust < 40.0).length;

    return Scaffold(
      backgroundColor: AppTheme.secondarySurface,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    size: 18, color: AppTheme.textPrimary),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        title: Text(
          'Dynamic Trust Management',
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: AppTheme.primary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Configure Scoring Rules',
            icon: const Icon(Icons.tune_rounded, size: 20),
            onPressed: _openConfigEditor,
          ),
          IconButton(
            tooltip: 'Refresh Live Trust',
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: _loadLiveTrustData,
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Configurable Scoring Formula Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Configurable Trust Formula (0–100)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: _openConfigEditor,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withOpacity(0.25),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: AppTheme.primary.withOpacity(0.6)),
                          ),
                          child: Text(
                            _configSynced ? 'EDIT RULES' : 'CONFIGURE',
                            style: GoogleFonts.outfit(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      _formulaChip('Direct', '${(_wDirect * 100).round()}%'),
                      _formulaChip('History', '${(_wHistory * 100).round()}%'),
                      _formulaChip('Comm', '${(_wComm * 100).round()}%'),
                      _formulaChip('XAI', '${(_wXai * 100).round()}%'),
                      _formulaChip(
                          'Half-Life', '${_decayHalfLifeSec.round()}s'),
                      _formulaChip(
                          'Uncertain Cap', '-${_maxUncertainDrop.round()}pt'),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 2. 3 Trust Category Summary Cards
            Row(
              children: [
                Expanded(
                  child: StatCard(
                    title: 'Trusted',
                    value: '$trustedCount',
                    icon: Icons.verified_user_outlined,
                    color: AppTheme.safe,
                    trend: '80-100 pts',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StatCard(
                    title: 'Suspicious',
                    value: '$suspiciousCount',
                    icon: Icons.warning_amber_rounded,
                    color: AppTheme.warning,
                    trend: '40-79 pts',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StatCard(
                    title: 'Untrusted',
                    value: '$untrustedCount',
                    icon: Icons.gpp_bad_outlined,
                    color: AppTheme.error,
                    trend: '<40 pts',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),

            Text(
              'DYNAMIC VEHICLE TRUST LEADERBOARD (${rankings.length})',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                fontSize: 11.5,
                letterSpacing: 0.8,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),

            // 3. Trust Rankings List
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: rankings.length,
              itemBuilder: (context, index) {
                final trust = rankings[index];
                final score = trust.currentTrust;
                final statusColor = score >= 80
                    ? AppTheme.safe
                    : (score >= 40 ? AppTheme.warning : AppTheme.error);

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: AppTheme.controlCardDecoration(
                    borderColor: AppTheme.border,
                    surfaceColor: AppTheme.surface,
                    radius: 10,
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => _showTrustDetails(context, trust),
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: statusColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                    color: statusColor.withOpacity(0.25)),
                              ),
                              child: Center(
                                child: Text(
                                  '#${index + 1}',
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                    color: statusColor,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    trust.vehicleId,
                                    style: GoogleFonts.outfit(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    'D:${trust.directObservation.round()} · H:${trust.historicalBehavior.round()} · C:${trust.communicationConsistency.round()} · X:${trust.xaiConfidence.round()}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                      color: AppTheme.textSecondary,
                                      fontSize: 10.8,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                TrustBadge(status: trust.category),
                                const SizedBox(height: 3),
                                Text(
                                  '${score.toStringAsFixed(1)}%',
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: statusColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.chevron_right_rounded,
                                color: AppTheme.textSecondary, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _formulaChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label: $value',
        style: GoogleFonts.outfit(
          fontSize: 10.5,
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
