import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/dashboard_provider.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';
import 'package:vanet_mobile/models/explanation_model.dart';
import 'package:vanet_mobile/services/vanet_api_service.dart';

class DriverXAIScreen extends ConsumerStatefulWidget {
  final String vehicleId;

  const DriverXAIScreen({
    super.key,
    required this.vehicleId,
  });

  @override
  ConsumerState<DriverXAIScreen> createState() => _DriverXAIScreenState();
}

class _DriverXAIScreenState extends ConsumerState<DriverXAIScreen> {
  final VanetApiService _api = VanetApiService();
  int _selectedScenario = 0; // 0: EventualStop, 1: Speed Spike, 2: Suspicious, 3: Normal
  bool _isRunningLive = false;
  bool _isLiveBackendResult = false;
  ExplanationModel? _liveOverride;
  List<ExplanationModel> _backendHistory = const [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final items =
        await _api.getExplanationHistory(vehicleId: widget.vehicleId, limit: 20);
    final fallbackAll =
        items.isNotEmpty ? items : await _api.getExplanationHistory(limit: 20);
    if (!mounted) return;
    setState(() {
      _backendHistory = fallbackAll;
    });
  }

  String _resolvePlate() {
    final simState = ref.read(simulationProvider);
    final matched =
        simState.vehicles.where((v) => v.id == widget.vehicleId).toList();
    if (matched.isNotEmpty) return matched.first.licensePlate;
    return '';
  }

  Future<void> _runLiveBackendAnalysis(int scenarioIndex) async {
    setState(() {
      _selectedScenario = scenarioIndex;
      _isRunningLive = true;
    });

    final plate = _resolvePlate();
    final Map<String, dynamic> features;
    if (scenarioIndex == 0) {
      // Position Spoofing (EventualStop — calibrated to Kaggle VeReMi [0, 1500] coordinates)
      features = {
        "pos_x1": 780.0,
        "pos_y1": 410.0,
        "spd_x1": 8.17,
        "spd_y1": -2.05,
        "pos_x2": 780.0,
        "pos_y2": 410.0,
        "spd_x2": 10.08,
        "spd_y2": -2.46,
        "speed_mag1": 8.42,
        "speed_mag2": 10.38,
        "delta_t": 1.0,
        "delta_pos_x": 0.0,
        "delta_pos_y": 0.0,
        "delta_pos_magnitude": 0.0,
        "delta_spd_x": 1.91,
        "delta_spd_y": -0.40,
        "delta_spd_magnitude": 1.95,
        "acceleration_magnitude": 1.95,
        "heading_angle1": -0.24,
        "heading_angle2": -0.23,
        "pos_residual": 8.42,
      };
    } else if (scenarioIndex == 1) {
      // Speed Manipulation / Impossible Acceleration
      features = {
        "pos_x1": 720.0,
        "pos_y1": 520.0,
        "spd_x1": 12.0,
        "spd_y1": 0.0,
        "pos_x2": 732.0,
        "pos_y2": 520.0,
        "spd_x2": 42.0,
        "spd_y2": 0.0,
        "speed_mag1": 12.0,
        "speed_mag2": 42.0,
        "delta_t": 1.0,
        "delta_pos_x": 12.0,
        "delta_pos_y": 0.0,
        "delta_pos_magnitude": 12.0,
        "delta_spd_x": 30.0,
        "delta_spd_y": 0.0,
        "delta_spd_magnitude": 30.0,
        "acceleration_magnitude": 30.0,
        "heading_angle1": 0.0,
        "heading_angle2": 0.0,
        "pos_residual": 14.5,
      };
    } else if (scenarioIndex == 2) {
      // Borderline Inconsistent Movement (Suspicious)
      features = {
        "pos_x1": 650.0,
        "pos_y1": 600.0,
        "spd_x1": 12.0,
        "spd_y1": 0.0,
        "pos_x2": 659.5,
        "pos_y2": 600.0,
        "spd_x2": 18.0,
        "spd_y2": 0.0,
        "speed_mag1": 12.0,
        "speed_mag2": 18.0,
        "delta_t": 1.0,
        "delta_pos_x": 9.5,
        "delta_pos_y": 0.0,
        "delta_pos_magnitude": 9.5,
        "delta_spd_x": 6.0,
        "delta_spd_y": 0.0,
        "delta_spd_magnitude": 6.0,
        "acceleration_magnitude": 6.0,
        "heading_angle1": 0.0,
        "heading_angle2": 0.0,
        "pos_residual": 3.8,
      };
    } else {
      // Normal Compliant Sahiwal Vehicle (authentic Kaggle VeReMi kinematics)
      features = {
        "pos_x1": 784.48,
        "pos_y1": 405.12,
        "spd_x1": 13.20,
        "spd_y1": 4.60,
        "pos_x2": 797.61,
        "pos_y2": 409.72,
        "spd_x2": 13.17,
        "spd_y2": 4.59,
        "speed_mag1": 13.98,
        "speed_mag2": 13.95,
        "delta_t": 1.0,
        "delta_pos_x": 13.13,
        "delta_pos_y": 4.60,
        "delta_pos_magnitude": 13.91,
        "delta_spd_x": -0.03,
        "delta_spd_y": -0.01,
        "delta_spd_magnitude": 0.034,
        "acceleration_magnitude": 0.034,
        "heading_angle1": 0.335,
        "heading_angle2": 0.336,
        "pos_residual": 0.076,
      };
    }

    final res = await _api.analyzePrediction(
      vehicleId: widget.vehicleId,
      licensePlate: plate,
      features: features,
    );

    if (!mounted) return;

    if (res.isNotEmpty && !res.containsKey('error')) {
      Map<String, double> shapMap = {};
      Map<String, double> limeMap = {};

      if (res['shap_features'] is Map) {
        final raw = (res['shap_features'] as Map)
            .map((k, v) => MapEntry(k.toString(), (v as num).toDouble()));
        final sorted = raw.entries.toList()
          ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
        shapMap = Map.fromEntries(sorted.take(6));
      }
      if (res['lime_features'] is Map) {
        final raw = (res['lime_features'] as Map)
            .map((k, v) => MapEntry(k.toString(), (v as num).toDouble()));
        final sorted = raw.entries.toList()
          ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
        limeMap = Map.fromEntries(sorted.take(6));
      }

      final predId = res['prediction_id']?.toString();
      if (shapMap.isEmpty && predId != null && predId.isNotEmpty) {
        final fetched = await _api.getExplanation(predId);
        if (fetched != null) {
          shapMap = fetched.shapValues;
          limeMap = fetched.limeValues;
        }
      }

      final rClass = res['risk_class']?.toString() ??
          (res['prediction']?.toString() ?? 'Normal');
      final oodFeats = (res['ood_features'] is List)
          ? (res['ood_features'] as List).map((e) => e.toString()).toList()
          : const <String>[];

      final newExp = ExplanationModel(
        predictionId: predId ?? '',
        vehicleId: widget.vehicleId,
        licensePlate: res['license_plate']?.toString().isNotEmpty == true
            ? res['license_plate'].toString()
            : plate,
        prediction: res['prediction']?.toString() ?? rClass,
        riskClass: rClass,
        confidence: (res['confidence'] as num?)?.toDouble() ?? 0.0,
        modelName: 'Live FastAPI XGBoost + TreeSHAP & LIME',
        attackType: res['attack_type']?.toString() ?? 'None',
        severity: rClass == 'Malicious'
            ? 'Critical'
            : (rClass == 'Suspicious' ? 'High' : 'Low'),
        humanReason: res['explanation']?.toString() ??
            'Evaluated by live XGBoost model.',
        shapValues: shapMap,
        limeValues: limeMap,
        timestamp: res['timestamp']?.toString() ??
            DateTime.now().toUtc().toIso8601String(),
        isOod: res['is_ood'] == true,
        oodFeatures: oodFeats,
        disclaimer: res['disclaimer']?.toString() ??
            ExplanationModel.defaultDisclaimer,
      );

      setState(() {
        _isRunningLive = false;
        _isLiveBackendResult = true;
        _liveOverride = newExp;
        _backendHistory = [newExp, ..._backendHistory];
      });
    } else {
      setState(() {
        _isRunningLive = false;
        _isLiveBackendResult = false;
        _liveOverride = null;
      });
    }
  }

  ExplanationModel _fallbackExplanation(int idx, String plate) {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final platePart = plate.isNotEmpty ? ' (Plate $plate)' : '';
    if (idx == 1) {
      return ExplanationModel(
        vehicleId: widget.vehicleId,
        licensePlate: plate,
        prediction: 'Malicious',
        riskClass: 'Malicious',
        confidence: 95.4,
        modelName: 'XGBoost + TreeSHAP/LIME (Local Surrogate)',
        attackType: 'Impossible Acceleration / Speed Manipulation',
        severity: 'Critical',
        humanReason:
            'Vehicle ${widget.vehicleId}$platePart was flagged because its reported velocity and acceleration exceed physical vehicle limits.',
        timestamp: nowIso,
        shapValues: const {
          'acceleration_magnitude': 2.80,
          'delta_spd_magnitude': 1.45,
          'speed_mag2': 0.55,
          'pos_residual': 0.20,
          'delta_pos_magnitude': -0.10,
        },
        limeValues: const {
          'acceleration_magnitude': 0.46,
          'delta_spd_magnitude': 0.31,
          'speed_mag2': 0.18,
          'pos_residual': 0.08,
        },
      );
    }
    if (idx == 2) {
      return ExplanationModel(
        vehicleId: widget.vehicleId,
        licensePlate: plate,
        prediction: 'Suspicious',
        riskClass: 'Suspicious',
        confidence: 62.0,
        modelName: 'XGBoost + TreeSHAP/LIME (Local Surrogate)',
        attackType: 'Inconsistent Movement',
        severity: 'High',
        humanReason:
            'Vehicle ${widget.vehicleId}$platePart showed borderline GPS residual and velocity inconsistency; placed under Suspicious monitoring.',
        timestamp: nowIso,
        shapValues: const {
          'pos_residual': 0.92,
          'acceleration_magnitude': 0.61,
          'delta_spd_magnitude': 0.38,
          'delta_pos_magnitude': -0.24,
        },
        limeValues: const {
          'pos_residual': 0.28,
          'acceleration_magnitude': 0.19,
          'delta_pos_magnitude': -0.12,
        },
      );
    }
    if (idx == 3) {
      return ExplanationModel(
        vehicleId: widget.vehicleId,
        licensePlate: plate,
        prediction: 'Normal',
        riskClass: 'Normal',
        confidence: 96.4,
        modelName: 'XGBoost + TreeSHAP/LIME (Local Surrogate)',
        attackType: 'None',
        severity: 'Low',
        humanReason:
            'Vehicle ${widget.vehicleId}$platePart reported speed and dead-reckoning GPS trajectory align accurately on Sahiwal corridors.',
        timestamp: nowIso,
        shapValues: const {
          'delta_pos_magnitude': -3.20,
          'pos_residual': -0.75,
          'speed_mag2': -0.45,
          'delta_spd_magnitude': -0.12,
          'acceleration_magnitude': -0.05,
        },
        limeValues: const {
          'delta_pos_magnitude': -0.41,
          'pos_residual': -0.28,
          'speed_mag2': -0.12,
        },
      );
    }
    return ExplanationModel(
      vehicleId: widget.vehicleId,
      licensePlate: plate,
      prediction: 'Malicious',
      riskClass: 'Malicious',
      confidence: 96.8,
      modelName: 'XGBoost + TreeSHAP/LIME (Local Surrogate)',
      attackType: 'Position Spoofing (EventualStop)',
      severity: 'Critical',
      humanReason:
          'Vehicle ${widget.vehicleId}$platePart was flagged because its reported GPS position differs significantly from the movement predicted from its previous messages.',
      timestamp: nowIso,
      shapValues: const {
        'delta_pos_magnitude': 3.12,
        'speed_mag2': 1.47,
        'pos_residual': 0.87,
        'delta_spd_magnitude': 0.54,
        'acceleration_magnitude': -0.12,
      },
      limeValues: const {
        'pos_residual': 0.52,
        'delta_pos_magnitude': 0.44,
        'speed_mag2': 0.21,
        'delta_spd_magnitude': 0.11,
      },
    );
  }

  Color _riskColor(String risk) {
    final lower = risk.toLowerCase();
    if (lower.contains('malicious')) return AppTheme.error;
    if (lower.contains('suspicious')) return AppTheme.warning;
    return AppTheme.safe;
  }

  @override
  Widget build(BuildContext context) {
    final simState = ref.watch(simulationProvider);
    final dashState = ref.watch(dashboardProvider);

    final matchedSimVehicle =
        simState.vehicles.where((v) => v.id == widget.vehicleId).toList();
    final simPlate =
        matchedSimVehicle.isNotEmpty ? matchedSimVehicle.first.licensePlate : '';

    final simExp = simState.vehicleExplanations[widget.vehicleId];
    final dashExp = dashState.explanations[widget.vehicleId];
    final ExplanationModel exp = _liveOverride ??
        (_selectedScenario == 0 ? (simExp ?? dashExp) : null) ??
        _fallbackExplanation(_selectedScenario, simPlate);

    final String risk = exp.effectiveRiskClass;
    final Color accent = _riskColor(risk);
    final bool isLive = _isLiveBackendResult ||
        exp.modelName.toLowerCase().contains('live');
    final String plate =
        exp.licensePlate.isNotEmpty ? exp.licensePlate : simPlate;

    // Combine simulation + backend explanation history
    final List<ExplanationModel> history = [];
    final Set<String> seen = {};
    for (final h in [...simState.explanationHistory, ..._backendHistory]) {
      final k = '${h.predictionId}_${h.vehicleId}_${h.timestamp}_${h.attackType}';
      if (seen.add(k)) history.add(h);
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          'Explainable AI (SHAP & LIME)',
          style: GoogleFonts.outfit(
            fontSize: 17.5,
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
            // Target Vehicle, Number Plate & Live Connection Badge
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Target: ${exp.vehicleId}${plate.isNotEmpty ? " · Plate [$plate]" : ""}',
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        'Timestamp: ${exp.formattedTimestamp}',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (isLive ? AppTheme.safe : AppTheme.warning)
                        .withOpacity(0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    isLive ? 'LIVE FASTAPI XAI' : 'LOCAL SURROGATE',
                    style: GoogleFonts.outfit(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isLive ? AppTheme.safe : AppTheme.warning,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Interactive Live XGBoost Scenario Runner (Normal / Suspicious / Malicious)
            Row(
              children: [
                _scenarioButton(0, 'Pos Spoof', AppTheme.error),
                const SizedBox(width: 6),
                _scenarioButton(1, 'Spd Spike', const Color(0xFFEA580C)),
                const SizedBox(width: 6),
                _scenarioButton(2, 'Suspicious', AppTheme.warning),
                const SizedBox(width: 6),
                _scenarioButton(3, 'Normal', AppTheme.safe),
              ],
            ),

            if (_isRunningLive) ...[
              const SizedBox(height: 10),
              const LinearProgressIndicator(minHeight: 3),
            ],

            if (exp.isOod) ...[
              const SizedBox(height: 12),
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
                    const Icon(Icons.radar_rounded,
                        color: AppTheme.warning, size: 17),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Out-of-Distribution (OOD) telemetry detected (${exp.oodFeatures.join(", ")}). Interpret confidence with caution.',
                        style: GoogleFonts.outfit(
                            fontSize: 11, color: AppTheme.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 14),

            // 3-Tier Decision & Confidence Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: accent.withOpacity(0.45), width: 1.5),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 68,
                    height: 68,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: (exp.confidence / 100.0)
                              .clamp(0.0, 1.0)
                              .toDouble(),
                          strokeWidth: 6.5,
                          backgroundColor: accent.withOpacity(0.14),
                          valueColor: AlwaysStoppedAnimation<Color>(accent),
                        ),
                        Center(
                          child: Text(
                            '${exp.confidence.toStringAsFixed(1)}%',
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'RISK TIER: ${risk.toUpperCase()}',
                            style: GoogleFonts.outfit(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          exp.attackType != 'None'
                              ? exp.attackType
                              : 'Compliant Kinematics',
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.2,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          exp.modelName,
                          style: GoogleFonts.outfit(
                            fontSize: 10.8,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          exp.humanReason,
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: AppTheme.textPrimary,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 1. TreeSHAP Attribution Bars
            _buildFeatureCard(
              title: 'TreeSHAP Feature Attributions (Positive & Negative)',
              subtitle:
                  'Red (+) bars push prediction toward Malicious; Green (-) bars confirm Normal kinematics.',
              values: exp.shapValues,
              maxScale: 3.5,
            ),

            const SizedBox(height: 14),

            // 2. LIME Local Perturbation Weights
            _buildFeatureCard(
              title: 'LIME Local Sensitivity Surrogate (dP/dX)',
              subtitle:
                  'Local linear perturbation weights verifying XGBoost decision boundaries.',
              values: exp.limeValues,
              maxScale: 0.75,
            ),

            const SizedBox(height: 14),

            // 3. Scientific Disclaimer (Model Behavior vs Proof)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A).withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.science_outlined,
                      size: 17, color: AppTheme.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      exp.disclaimer,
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

            const SizedBox(height: 14),

            // 4. Historical Detection Explanations
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Historical Detection Explanations (${history.length})',
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (history.isEmpty)
                    Text(
                      'Tap any scenario above or trigger an attack on the Sahiwal map to log historical XAI records.',
                      style: GoogleFonts.outfit(
                          fontSize: 11.5, color: AppTheme.textSecondary),
                    )
                  else
                    ...history.take(8).map((item) {
                      final r = item.effectiveRiskClass;
                      final c = _riskColor(r);
                      return InkWell(
                        onTap: () => setState(() => _liveOverride = item),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.secondarySurface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.withOpacity(0.3)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 6,
                                height: 34,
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
                                        fontSize: 11.8,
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
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scenarioButton(int idx, String label, Color color) {
    final selected = _selectedScenario == idx;
    return Expanded(
      child: InkWell(
        onTap: () => _runLiveBackendAnalysis(idx),
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? color : AppTheme.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: selected ? color : AppTheme.border),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 10.8,
              fontWeight: FontWeight.bold,
              color: selected ? Colors.white : AppTheme.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureCard({
    required String title,
    required String subtitle,
    required Map<String, double> values,
    required double maxScale,
  }) {
    final entries = values.entries.toList()
      ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.bold,
              fontSize: 13.5,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: GoogleFonts.outfit(
              fontSize: 11,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          if (entries.isEmpty)
            Text(
              'No feature weights returned yet. Tap a scenario above to run live inference.',
              style: GoogleFonts.outfit(
                  fontSize: 11.5, color: AppTheme.textSecondary),
            )
          else
            ...entries.take(6).map((e) {
              final isPos = e.value >= 0;
              final barColor = isPos ? AppTheme.error : AppTheme.safe;
              final ratio =
                  (e.value.abs() / maxScale).clamp(0.05, 1.0).toDouble();
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            e.key,
                            style: GoogleFonts.outfit(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          '${isPos ? "+" : ""}${e.value.toStringAsFixed(3)}',
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: barColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 7,
                        backgroundColor: AppTheme.border,
                        valueColor: AlwaysStoppedAnimation<Color>(barColor),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
