import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/core/utils/responsive.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/dashboard_provider.dart';
import 'package:vanet_mobile/models/explanation_model.dart';

class AIModelLabScreen extends ConsumerStatefulWidget {
  const AIModelLabScreen({super.key});

  @override
  ConsumerState<AIModelLabScreen> createState() => _AIModelLabScreenState();
}

class _AIModelLabScreenState extends ConsumerState<AIModelLabScreen> {
  // Active Test Scenario Selection
  String _selectedDatasetSample =
      'Position Spoofing: EventualStop (Frozen Displacement)';
  String _targetVehicleId = 'VEH-102';
  String _targetLicensePlate = 'SLW-2045';

  // Authentic 21 Kinematic Features Telemetry Input Sliders
  double _deltaPosMagnitude = 0.0; // Dominant SHAP feature
  double _posResidual = 8.43; // Dead-reckoning position residual
  double _speedMag2 = 10.38; // Current BSM speed magnitude (m/s)
  double _deltaSpdMagnitude = 1.96; // Velocity delta (m/s)
  double _accelerationMag = 1.96; // Acceleration magnitude (m/s²)

  // Runtime Model Inspection State (from /api/v1/prediction/model-info)
  Map<String, dynamic>? _modelInfo;
  bool _loadingModelInfo = true;

  // Live Local VeReMi Dataset State (loaded directly from dataset/processed_dataset.csv)
  Map<String, dynamic>? _datasetSummary;
  String? _datasetError;
  List<Map<String, dynamic>> _datasetSamples = const [];
  String _datasetLabelFilter = 'all'; // 'all' | 'malicious' | 'normal'
  bool _loadingDataset = false;
  bool _trainingDataset = false;
  int? _activeDatasetRowIndex;
  String? _activeDatasetGroundTruth;
  Map<String, double>? _activeDatasetRowFeatures;

  // Inference Result State
  bool _isInferring = false;
  bool _hasInferred = false;
  bool _isLiveBackendResult = false;
  String _prediction = 'Malicious';
  String _riskClass = 'Malicious'; // Normal | Suspicious | Malicious
  double _confidence = 0.0;
  String _detectedAttack = 'Position Spoofing (EventualStop)';
  String _humanReason =
      'Run live XGBoost inference to inspect TreeSHAP and LIME attributions for this vehicle.';
  String _timestamp = '';
  bool _isOod = false;
  List<String> _oodFeatures = const [];
  String _disclaimer = ExplanationModel.defaultDisclaimer;
  double? _trustBefore;
  double _trustPenalty = 0.0;
  double _resultingTrust = 100.0;
  String _trustStatus = 'Trusted';
  Map<String, double> _shapAttributions = const {};
  Map<String, double> _limeAttributions = const {};

  // Historical Prediction Log (from /api/v1/prediction/history + session)
  List<Map<String, dynamic>> _predictionHistory = const [];

  @override
  void initState() {
    super.initState();
    _loadModelInfoAndHistory();
  }

  Future<void> _loadModelInfoAndHistory() async {
    final apiService = ref.read(vanetApiServiceProvider);
    final info = await apiService.getModelInfo();
    final history = await apiService.getPredictionHistory(limit: 15);
    if (!mounted) return;
    setState(() {
      _modelInfo = info.isNotEmpty ? info : null;
      _loadingModelInfo = false;
      if (history.isNotEmpty) {
        _predictionHistory = history;
      }
    });
    _loadRealDataset();
  }

  Future<void> _loadRealDataset({String? labelFilter}) async {
    final nextFilter = labelFilter ?? _datasetLabelFilter;
    setState(() {
      _loadingDataset = true;
      _datasetLabelFilter = nextFilter;
    });
    final apiService = ref.read(vanetApiServiceProvider);
    final summary = await apiService.getDatasetSummary(autoLoad: true);
    final samplesResp = await apiService.getDatasetSamples(
      limit: 10,
      label: nextFilter,
    );
    if (!mounted) return;
    final rawList = samplesResp['samples'];
    setState(() {
      _loadingDataset = false;
      if (!summary.containsKey('error') && summary.isNotEmpty) {
        _datasetSummary = summary;
        _datasetError = null;
      } else if (summary.containsKey('error')) {
        _datasetError = summary['error']?.toString();
      }
      if (rawList is List) {
        _datasetSamples = rawList
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    });
  }

  Future<void> _trainModelOnRealDataset() async {
    setState(() => _trainingDataset = true);
    final apiService = ref.read(vanetApiServiceProvider);
    final res = await apiService.trainOnDataset();
    if (!mounted) return;
    setState(() => _trainingDataset = false);
    if (res.containsKey('error')) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.error,
          content: Text('Dataset training failed: ${res['error']}'),
        ),
      );
      return;
    }
    await _loadModelInfoAndHistory();
    if (!mounted) return;
    final acc = res['metrics']?['Accuracy']?.toString() ?? 'verified';
    final auc = res['metrics']?['ROC-AUC']?.toString() ?? '';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.safe,
        content: Text(
          'Trained locally on VeReMi dataset! Accuracy: $acc${auc.isNotEmpty ? " · ROC-AUC: $auc" : ""}',
        ),
      ),
    );
  }

  void _selectRealDatasetRow(Map<String, dynamic> row) {
    final rawFeats = row['features'];
    if (rawFeats is! Map) return;
    final feats = rawFeats.map(
      (k, v) => MapEntry(k.toString(), (v as num).toDouble()),
    );
    setState(() {
      _activeDatasetRowIndex = (row['row_index'] as num?)?.toInt();
      _activeDatasetGroundTruth = row['ground_truth']?.toString();
      _activeDatasetRowFeatures = feats;
      _targetVehicleId = row['vehicle_id']?.toString() ?? 'VEREMI-ROW';
      _targetLicensePlate = 'VEREMI-${_activeDatasetRowIndex ?? 0}';
      _deltaPosMagnitude =
          (feats['delta_pos_magnitude'] ?? 0.0).clamp(0.0, 30.0).toDouble();
      _posResidual =
          (feats['pos_residual'] ?? 0.0).clamp(0.0, 25.0).toDouble();
      _speedMag2 = (feats['speed_mag2'] ?? 0.0).clamp(0.0, 45.0).toDouble();
      _deltaSpdMagnitude =
          (feats['delta_spd_magnitude'] ?? 0.0).clamp(0.0, 25.0).toDouble();
      _accelerationMag =
          (feats['acceleration_magnitude'] ?? 0.0).clamp(0.0, 25.0).toDouble();
    });
    _runModelInference();
  }

  void _loadDatasetSample(String sampleName) {
    setState(() {
      _selectedDatasetSample = sampleName;
      _activeDatasetRowIndex = null;
      _activeDatasetGroundTruth = null;
      _activeDatasetRowFeatures = null;

      if (sampleName == 'Normal Highway BSM (Compliant Moving Fleet)') {
        _deltaPosMagnitude = 14.8;
        _posResidual = 0.09;
        _speedMag2 = 15.2;
        _deltaSpdMagnitude = 0.40;
        _accelerationMag = 0.40;
      } else if (sampleName ==
          'Position Spoofing: EventualStop (Frozen Displacement)') {
        _deltaPosMagnitude = 0.0;
        _posResidual = 8.43;
        _speedMag2 = 10.38;
        _deltaSpdMagnitude = 1.96;
        _accelerationMag = 1.96;
      } else if (sampleName ==
          'Stationary Stopped Vehicle (Normal Stopped Fleet)') {
        _deltaPosMagnitude = 0.0;
        _posResidual = 0.0;
        _speedMag2 = 0.0;
        _deltaSpdMagnitude = 0.0;
        _accelerationMag = 0.0;
      } else if (sampleName ==
          'Speed Manipulation / Impossible Acceleration') {
        _deltaPosMagnitude = 14.0;
        _posResidual = 9.2;
        _speedMag2 = 42.0;
        _deltaSpdMagnitude = 24.5;
        _accelerationMag = 24.5;
      } else if (sampleName ==
          'Inconsistent Movement / Borderline Suspicious') {
        _deltaPosMagnitude = 9.5;
        _posResidual = 3.8;
        _speedMag2 = 16.0;
        _deltaSpdMagnitude = 6.2;
        _accelerationMag = 6.2;
      } else if (sampleName == 'Out-of-Distribution (OOD) Extreme Telemetry') {
        _deltaPosMagnitude = 30.0;
        _posResidual = 25.0;
        _speedMag2 = 45.0;
        _deltaSpdMagnitude = 15.0;
        _accelerationMag = 15.0;
      }
    });
    _runModelInference();
  }

  Future<void> _runModelInference() async {
    setState(() => _isInferring = true);

    final bool isOodTest = _activeDatasetRowFeatures == null &&
        _selectedDatasetSample.contains('Out-of-Distribution');
    final bool isStationaryPreset = _activeDatasetRowFeatures == null &&
        _speedMag2 < 0.5 &&
        _deltaPosMagnitude < 0.5 &&
        _posResidual < 0.5;
    final double posResidualVal = isOodTest ? 50000.0 : _posResidual;
    final double accelVal = isOodTest ? 5000.0 : _accelerationMag;

    // Calibrated to Kaggle veremi_extension_simple.csv coordinate distribution (~[0, 1500])
    final double baseSpdX1 = isStationaryPreset ? 0.0 : 8.17;
    final double baseSpdY1 = isStationaryPreset ? 0.0 : -2.05;
    final double baseSpdY2 = isStationaryPreset ? 0.0 : -2.46;
    final double baseSpdMag1 = isStationaryPreset ? 0.0 : 8.42;

    final Map<String, dynamic> payloadFeatures =
        _activeDatasetRowFeatures != null
            ? Map<String, dynamic>.from(_activeDatasetRowFeatures!)
            : {
                "pos_x1": 780.0,
                "pos_y1": 410.0,
                "spd_x1": baseSpdX1,
                "spd_y1": baseSpdY1,
                "pos_x2": 780.0 + _deltaPosMagnitude,
                "pos_y2": 410.0,
                "spd_x2": _speedMag2,
                "spd_y2": baseSpdY2,
                "speed_mag1": baseSpdMag1,
                "speed_mag2": _speedMag2,
                "delta_t": 1.0,
                "delta_pos_x": _deltaPosMagnitude,
                "delta_pos_y": 0.0,
                "delta_pos_magnitude": _deltaPosMagnitude,
                "delta_spd_x": _deltaSpdMagnitude,
                "delta_spd_y": isStationaryPreset ? 0.0 : -0.40,
                "delta_spd_magnitude": _deltaSpdMagnitude,
                "acceleration_magnitude": accelVal,
                "heading_angle1": isStationaryPreset ? 0.0 : -0.24,
                "heading_angle2": isStationaryPreset ? 0.0 : -0.23,
                "pos_residual": posResidualVal,
              };

    try {
      final apiService = ref.read(vanetApiServiceProvider);
      final liveResult = await apiService.analyzePrediction(
        vehicleId: _targetVehicleId,
        licensePlate: _targetLicensePlate,
        features: payloadFeatures,
      );

      if (liveResult.isNotEmpty && !liveResult.containsKey('error')) {
        final String pred = liveResult['prediction']?.toString() ?? 'Normal';
        final String rClass = liveResult['risk_class']?.toString() ??
            (pred.toLowerCase().contains('malicious')
                ? 'Malicious'
                : (pred.toLowerCase().contains('suspicious')
                    ? 'Suspicious'
                    : 'Normal'));
        final double conf = (liveResult['confidence'] as num?)?.toDouble() ?? 0.0;
        final String attack =
            liveResult['attack_type']?.toString() ?? 'None';
        final double? trustBefore =
            (liveResult['trust_score_before'] as num?)?.toDouble();
        final double trust =
            (liveResult['trust_score'] as num?)?.toDouble() ?? 70.0;
        final double trustDelta =
            (liveResult['trust_delta'] as num?)?.toDouble() ??
                (trustBefore != null
                    ? double.parse((trust - trustBefore).toStringAsFixed(2))
                    : 0.0);
        final String status =
            liveResult['trust_status']?.toString() ?? 'Trusted';
        final String reason = liveResult['explanation']?.toString() ??
            'Evaluated by live XGBoost pipeline.';
        final String ts = liveResult['timestamp']?.toString() ??
            DateTime.now().toUtc().toIso8601String();
        final bool ood = liveResult['is_ood'] == true;
        final List<String> oodFeats = (liveResult['ood_features'] is List)
            ? (liveResult['ood_features'] as List)
                .map((e) => e.toString())
                .toList()
            : const [];
        final String disc = liveResult['disclaimer']?.toString() ??
            ExplanationModel.defaultDisclaimer;

        Map<String, double> shap = {};
        Map<String, double> lime = {};

        if (liveResult['shap_features'] is Map) {
          final raw = (liveResult['shap_features'] as Map)
              .map((k, v) => MapEntry(k.toString(), (v as num).toDouble()));
          final sorted = raw.entries.toList()
            ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
          shap = Map.fromEntries(sorted.take(6));
        }
        if (liveResult['lime_features'] is Map) {
          final raw = (liveResult['lime_features'] as Map)
              .map((k, v) => MapEntry(k.toString(), (v as num).toDouble()));
          final sorted = raw.entries.toList()
            ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
          lime = Map.fromEntries(sorted.take(6));
        }

        final predId = liveResult['prediction_id']?.toString();
        if (shap.isEmpty && predId != null && predId.isNotEmpty) {
          final xai = await apiService.getExplanation(predId);
          if (xai != null) {
            shap = xai.shapValues;
            lime = xai.limeValues;
          }
        }

        final refreshedHistory =
            await apiService.getPredictionHistory(limit: 15);

        if (mounted) {
          setState(() {
            _isInferring = false;
            _hasInferred = true;
            _isLiveBackendResult = true;
            _prediction = pred;
            _riskClass = rClass;
            _confidence = conf;
            _detectedAttack = attack;
            _humanReason = reason;
            _timestamp = ts;
            _isOod = ood;
            _oodFeatures = oodFeats;
            _disclaimer = disc;
            _trustBefore = trustBefore;
            _trustPenalty = trustDelta;
            _resultingTrust = trust;
            _trustStatus = status;
            _shapAttributions = shap;
            _limeAttributions = lime;
            if (refreshedHistory.isNotEmpty) {
              _predictionHistory = refreshedHistory;
            }
          });
        }
        return;
      }
    } catch (_) {
      // Offline surrogate fallback when FastAPI is unreachable
    }

    // Offline kinematic surrogate fallback (clearly marked as LOCAL SURROGATE)
    String rClass = 'Normal';
    String attack = 'None (Compliant BSM Telemetry)';
    double conf = 94.0;
    double penalty = 2.0;
    bool ood = isOodTest;
    List<String> oodFeats =
        isOodTest ? ['pos_residual', 'acceleration_magnitude'] : const [];
    Map<String, double> shap;
    Map<String, double> lime;
    String reason;

    if (isOodTest) {
      rClass = 'Suspicious';
      attack = 'Fake Telemetry (Out-of-Distribution Input)';
      conf = 88.5;
      penalty = -15.0;
      shap = const {
        'pos_residual': 2.95,
        'acceleration_magnitude': 2.40,
        'speed_mag2': 1.15,
        'delta_spd_magnitude': 0.85,
        'delta_pos_magnitude': 0.42,
      };
      lime = const {
        'pos_residual': 0.51,
        'acceleration_magnitude': 0.44,
        'speed_mag2': 0.21,
      };
      reason =
          'Vehicle $_targetVehicleId (Plate $_targetLicensePlate) submitted telemetry far outside the StandardScaler training distribution (OOD).';
    } else if (_speedMag2 > 2.0 && _deltaPosMagnitude < 1.0) {
      rClass = 'Malicious';
      attack = 'Position Spoofing (EventualStop)';
      conf = 96.4;
      penalty = -30.0;
      shap = const {
        'delta_pos_magnitude': 3.12,
        'speed_mag2': 1.47,
        'pos_residual': 0.87,
        'delta_spd_magnitude': 0.54,
        'acceleration_magnitude': 0.22,
      };
      lime = const {
        'pos_residual': 0.48,
        'delta_pos_magnitude': 0.41,
        'speed_mag2': 0.23,
        'delta_spd_magnitude': 0.11,
      };
      reason =
          'Vehicle $_targetVehicleId (Plate $_targetLicensePlate) was flagged because its reported GPS position remained frozen while broadcasting moving velocity.';
    } else if (_accelerationMag > 8.0 || _deltaSpdMagnitude > 12.0) {
      rClass = 'Malicious';
      attack = 'Impossible Acceleration / Speed Manipulation';
      conf = 95.1;
      penalty = -30.0;
      shap = const {
        'acceleration_magnitude': 2.80,
        'delta_spd_magnitude': 1.45,
        'speed_mag2': 0.55,
        'pos_residual': 0.20,
        'delta_pos_magnitude': 0.10,
      };
      lime = const {
        'acceleration_magnitude': 0.46,
        'delta_spd_magnitude': 0.31,
        'speed_mag2': 0.18,
      };
      reason =
          'Vehicle $_targetVehicleId (Plate $_targetLicensePlate) was flagged because its reported acceleration and velocity delta exceed physical vehicle limits.';
    } else if (_posResidual > 5.0) {
      rClass = 'Malicious';
      attack = 'Position Spoofing (GPS Residual Mismatch)';
      conf = 93.8;
      penalty = -30.0;
      shap = const {
        'pos_residual': 2.45,
        'delta_pos_magnitude': 1.20,
        'speed_mag2': 0.65,
        'delta_spd_magnitude': 0.32,
        'acceleration_magnitude': 0.18,
      };
      lime = const {
        'pos_residual': 0.52,
        'delta_pos_magnitude': 0.28,
        'speed_mag2': 0.15,
      };
      reason =
          'Vehicle $_targetVehicleId (Plate $_targetLicensePlate) was flagged because its reported GPS position differs significantly from dead-reckoning predictions.';
    } else if (_posResidual > 2.5 || _accelerationMag > 4.5) {
      rClass = 'Suspicious';
      attack = 'Inconsistent Movement';
      conf = 61.5;
      penalty = -15.0;
      shap = const {
        'pos_residual': 0.92,
        'acceleration_magnitude': 0.68,
        'delta_spd_magnitude': 0.35,
        'delta_pos_magnitude': -0.25,
        'speed_mag2': 0.14,
      };
      lime = const {
        'pos_residual': 0.29,
        'acceleration_magnitude': 0.22,
        'delta_pos_magnitude': -0.14,
      };
      reason =
          'Vehicle $_targetVehicleId (Plate $_targetLicensePlate) exhibited moderate kinematic inconsistency and has been placed under Suspicious monitoring.';
    } else {
      rClass = 'Normal';
      attack = 'None (Compliant BSM Telemetry)';
      conf = 95.6;
      penalty = 2.0;
      shap = const {
        'delta_pos_magnitude': -3.40,
        'pos_residual': -0.75,
        'speed_mag2': -0.45,
        'delta_spd_magnitude': -0.12,
        'acceleration_magnitude': -0.05,
      };
      lime = const {
        'delta_pos_magnitude': -0.41,
        'pos_residual': -0.28,
        'speed_mag2': -0.12,
      };
      reason =
          'Vehicle $_targetVehicleId (Plate $_targetLicensePlate) telemetry aligns with physical dead-reckoning kinematics.';
    }

    final double surrogateBefore = _hasInferred ? _resultingTrust : 85.0;
    final double calculatedTrust =
        (surrogateBefore + penalty).clamp(0.0, 100.0);
    final double actualSurrogateDelta =
        double.parse((calculatedTrust - surrogateBefore).toStringAsFixed(1));
    final String status = calculatedTrust >= 80.0
        ? 'Trusted'
        : (calculatedTrust >= 40.0 ? 'Suspicious' : 'Untrusted');
    final nowIso = DateTime.now().toUtc().toIso8601String();

    if (mounted) {
      setState(() {
        _isInferring = false;
        _hasInferred = true;
        _isLiveBackendResult = false;
        _prediction = rClass;
        _riskClass = rClass;
        _confidence = conf;
        _detectedAttack = attack;
        _humanReason = reason;
        _timestamp = nowIso;
        _isOod = ood;
        _oodFeatures = oodFeats;
        _disclaimer = ExplanationModel.defaultDisclaimer;
        _trustBefore = surrogateBefore;
        _trustPenalty = actualSurrogateDelta;
        _resultingTrust = calculatedTrust;
        _trustStatus = status;
        _shapAttributions = shap;
        _limeAttributions = lime;
        _predictionHistory = [
          {
            'prediction_id': 'LOCAL-${DateTime.now().millisecondsSinceEpoch % 10000}',
            'vehicle_id': _targetVehicleId,
            'license_plate': _targetLicensePlate,
            'risk_class': rClass,
            'attack_type': attack,
            'confidence': conf,
            'timestamp': nowIso,
            'is_ood': ood,
          },
          ..._predictionHistory,
        ].take(15).toList();
      });
    }
  }

  void _deployTestInstanceToNetwork() {
    final vehicleId = 'VEH-${DateTime.now().millisecondsSinceEpoch % 1000}';

    ref.read(dashboardProvider.notifier).addTestVehicle(
          id: vehicleId,
          initialTrust: _resultingTrust,
          isEmergency: false,
          speed: _speedMag2 * 3.6,
        );

    if (_riskClass == 'Malicious' || _riskClass == 'Suspicious') {
      ref.read(dashboardProvider.notifier).injectAttackOnVehicle(
            vehicleId: vehicleId,
            attackType: _detectedAttack.split('(')[0].trim(),
          );
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF0F172A),
        content: Text(
          'Vehicle $vehicleId deployed to fleet with $_trustStatus status (${_resultingTrust.toStringAsFixed(1)}%).',
        ),
      ),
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
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'AI Model Lab (XGBoost + XAI)',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Center(
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: Responsive.maxContentWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. RUNTIME MODEL INSPECTION CARD (NO FABRICATED METRICS)
                _buildModelInspectionCard(),

                const SizedBox(height: 16),

                // 1b. DIRECT LOCAL KAGGLE VEREMI DATASET LOADER & TRAINER
                _buildLocalDatasetCard(),

                const SizedBox(height: 16),

                // 2. TARGET VEHICLE & DATASET SAMPLE LOADER
                _buildDatasetSampleSelector(),

                const SizedBox(height: 16),

                // 3. TELEMETRY FEATURE ADJUSTERS (Sliders)
                _buildTelemetryFeatureCard(),

                const SizedBox(height: 18),

                // 4. RUN INFERENCE BUTTON
                ElevatedButton.icon(
                  onPressed: _isInferring ? null : _runModelInference,
                  icon: _isInferring
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.play_arrow_rounded, size: 20),
                  label: Text(_isInferring
                      ? 'Running XGBoost + TreeSHAP & LIME...'
                      : 'Run Live Inference (TreeSHAP & LIME)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    textStyle: GoogleFonts.outfit(
                        fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ),

                const SizedBox(height: 18),

                // 5. INFERENCE & EXPLAINABLE AI OUTPUT (SHAP + LIME + DISCLAIMER)
                if (_hasInferred) _buildInferenceResultCard(),

                const SizedBox(height: 16),

                // 6. HISTORICAL PREDICTIONS LIST
                _buildPredictionHistoryCard(),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModelInspectionCard() {
    final bool backendConnected = _modelInfo != null;
    final String modelClass =
        _modelInfo?['model_class']?.toString() ?? 'XGBClassifier (best_model.joblib)';
    final int featureCount =
        (_modelInfo?['n_features_expected'] as num?)?.toInt() ?? 21;
    final bool scalerLoaded = _modelInfo?['scaler_loaded'] == true;
    final bool shapReady = _modelInfo?['treeshap_ready'] == true;
    final bool limeReady = _modelInfo?['lime_ready'] == true;
    final bool metricsVerified = _modelInfo?['metrics_verified'] == true;
    final Map<String, dynamic>? verifiedMetrics =
        _modelInfo?['verified_metrics'] is Map
            ? Map<String, dynamic>.from(_modelInfo!['verified_metrics'] as Map)
            : null;
    final String metricsNote = _modelInfo?['metrics_note']?.toString() ??
        'Unverified accuracy/ROC-AUC claims are hidden until verified against an evaluation artifact (backend/models/evaluation_metrics.json).';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.20),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.psychology_rounded,
                    color: AppTheme.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      modelClass,
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'VeReMi 21-Feature Kinematic Pipeline · StandardScaler',
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: (backendConnected
                          ? const Color(0xFF10B981)
                          : const Color(0xFFF59E0B))
                      .withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: (backendConnected
                              ? const Color(0xFF10B981)
                              : const Color(0xFFF59E0B))
                          .withOpacity(0.5)),
                ),
                child: Text(
                  _loadingModelInfo
                      ? 'INSPECTING...'
                      : (backendConnected ? 'LIVE INSPECTED' : 'OFFLINE LAB'),
                  style: GoogleFonts.outfit(
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    color: backendConnected
                        ? const Color(0xFF34D399)
                        : const Color(0xFFFBBF24),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              _metricPill('Features', '$featureCount VeReMi',
                  const Color(0xFF38BDF8)),
              _metricPill('Scaler', scalerLoaded ? 'Verified' : 'Standard',
                  const Color(0xFF34D399)),
              _metricPill('TreeSHAP', shapReady ? 'Active' : 'Surrogate',
                  const Color(0xFFA78BFA)),
              _metricPill('LIME', limeReady ? 'Active' : 'Surrogate',
                  const Color(0xFF38BDF8)),
              _metricPill(
                'Tiers',
                '3-Class',
                const Color(0xFFFBBF24),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (metricsVerified && verifiedMetrics != null)
            Wrap(
              spacing: 14,
              runSpacing: 8,
              children: const [
                'Accuracy',
                'Precision',
                'Recall',
                'F1-Score',
                'ROC-AUC',
              ]
                  .where((k) => verifiedMetrics.containsKey(k))
                  .map((k) {
                return _metricPill(
                  k,
                  verifiedMetrics[k].toString(),
                  const Color(0xFF34D399),
                );
              }).toList(),
            )
          else
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white.withOpacity(0.12)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.verified_outlined,
                      size: 15, color: Color(0xFFFBBF24)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      metricsNote,
                      style: GoogleFonts.outfit(
                        fontSize: 10.5,
                        color: Colors.white70,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _metricPill(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value,
            style: GoogleFonts.outfit(
                fontSize: 13.5, fontWeight: FontWeight.bold, color: color)),
        const SizedBox(height: 2),
        Text(label,
            style: GoogleFonts.outfit(
                fontSize: 10,
                color: Colors.white70,
                fontWeight: FontWeight.w500)),
      ],
    );
  }

  Widget _buildLocalDatasetCard() {
    final bool loaded = _datasetSummary?['loaded'] == true;
    final int totalRows =
        (_datasetSummary?['total_rows'] as num?)?.toInt() ?? 0;
    final int normalRows =
        (_datasetSummary?['normal_rows'] as num?)?.toInt() ?? 0;
    final int maliciousRows =
        (_datasetSummary?['malicious_rows'] as num?)?.toInt() ?? 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.storage_rounded,
                  size: 18, color: AppTheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Actual VeReMi Dataset (Local Backend)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (loaded ? AppTheme.safe : AppTheme.warning)
                      .withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  loaded ? '$totalRows rows' : 'Not loaded',
                  style: GoogleFonts.outfit(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: loaded ? AppTheme.safe : AppTheme.warning,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Builder(builder: (context) {
            final rawSources = (_datasetSummary?['raw_source_files'] is List)
                ? (_datasetSummary!['raw_source_files'] as List)
                    .map((e) => e.toString())
                    .toList()
                : const <String>[];
            final rawNote = rawSources.isNotEmpty
                ? ' Raw source: dataset/${rawSources.join(", dataset/")}.'
                : '';
            return Text(
              loaded
                  ? 'Processed dataset: dataset/processed_dataset.csv ($normalRows Normal · $maliciousRows Malicious · 21 VeReMi features).$rawNote'
                  : (_datasetError != null
                      ? 'Backend notice: $_datasetError'
                      : 'Start FastAPI backend and tap below to process dataset/raw_dataset.csv into dataset/processed_dataset.csv.$rawNote'),
              style: GoogleFonts.outfit(
                fontSize: 11.5,
                color: (!loaded && _datasetError != null)
                    ? AppTheme.error
                    : AppTheme.textSecondary,
                height: 1.35,
              ),
            );
          }),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: _trainingDataset ? null : _trainModelOnRealDataset,
                icon: _trainingDataset
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.model_training_rounded, size: 16),
                label: Text(_trainingDataset
                    ? 'Training on VeReMi...'
                    : 'Load Dataset & Train Locally'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  textStyle: GoogleFonts.outfit(
                      fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _loadingDataset ? null : () => _loadRealDataset(),
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: Text(_loadingDataset ? 'Loading...' : 'Refresh Rows'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.textPrimary,
                  side: const BorderSide(color: AppTheme.border),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  textStyle: GoogleFonts.outfit(
                      fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          if (_datasetSamples.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: const [
                ('all', 'All Rows'),
                ('malicious', 'Malicious'),
                ('normal', 'Normal'),
              ].map((item) {
                final on = _datasetLabelFilter == item.$1;
                return ChoiceChip(
                  label: Text(item.$2,
                      style: GoogleFonts.outfit(
                          fontSize: 11, fontWeight: FontWeight.w600)),
                  selected: on,
                  onSelected: (_) => _loadRealDataset(labelFilter: item.$1),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            Text(
              _activeDatasetRowIndex != null
                  ? 'Active Dataset Row: #$_activeDatasetRowIndex (Ground Truth: $_activeDatasetGroundTruth) — tap any row to test live:'
                  : 'Tap any actual VeReMi dataset row to run live XGBoost + TreeSHAP/LIME:',
              style: GoogleFonts.outfit(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 150,
              child: ListView.separated(
                itemCount: _datasetSamples.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (context, idx) {
                  final row = _datasetSamples[idx];
                  final rIdx = (row['row_index'] as num?)?.toInt() ?? idx;
                  final gt = row['ground_truth']?.toString() ?? 'Normal';
                  final isMal = gt == 'Malicious';
                  final isSel = _activeDatasetRowIndex == rIdx;
                  return InkWell(
                    onTap: () => _selectRealDatasetRow(row),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSel
                            ? AppTheme.primary.withOpacity(0.08)
                            : AppTheme.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSel ? AppTheme.primary : AppTheme.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: (isMal ? AppTheme.error : AppTheme.safe)
                                  .withOpacity(0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              isMal ? 'ATTACK' : 'NORMAL',
                              style: GoogleFonts.outfit(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: isMal ? AppTheme.error : AppTheme.safe,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Row #$rIdx · ${row['summary'] ?? ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(Icons.play_circle_outline_rounded,
                              size: 16, color: AppTheme.primary),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDatasetSampleSelector() {
    final samples = [
      'Position Spoofing: EventualStop (Frozen Displacement)',
      'Normal Highway BSM (Compliant Moving Fleet)',
      'Stationary Stopped Vehicle (Normal Stopped Fleet)',
      'Speed Manipulation / Impossible Acceleration',
      'Inconsistent Movement / Borderline Suspicious',
      'Out-of-Distribution (OOD) Extreme Telemetry',
    ];

    final vehiclePresets = const [
      ('VEH-101', 'SLW-1042'),
      ('VEH-102', 'SLW-2045'),
      ('VEH-103', 'SLW-3318'),
      ('ROG-901', 'SLW-9901'),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Target Vehicle & VeReMi Scenario',
            style: GoogleFonts.outfit(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppTheme.primary),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: vehiclePresets.map((vp) {
              final selected = _targetVehicleId == vp.$1;
              return ChoiceChip(
                label: Text('${vp.$1} · ${vp.$2}',
                    style: GoogleFonts.outfit(
                        fontSize: 11, fontWeight: FontWeight.w600)),
                selected: selected,
                onSelected: (_) {
                  setState(() {
                    _targetVehicleId = vp.$1;
                    _targetLicensePlate = vp.$2;
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _selectedDatasetSample,
            isExpanded: true,
            decoration: InputDecoration(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppTheme.border)),
            ),
            items: samples.map((s) {
              return DropdownMenuItem(
                value: s,
                child: Text(s,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                        fontSize: 12.0, fontWeight: FontWeight.w500)),
              );
            }).toList(),
            onChanged: (val) {
              if (val != null) _loadDatasetSample(val);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTelemetryFeatureCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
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
                  'Adjust Kinematic Telemetry Features',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'VeReMi 21 Features',
                style: GoogleFonts.outfit(
                    fontSize: 11,
                    color: AppTheme.primary,
                    fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _sliderRow(
            label: 'Physical Displacement (delta_pos_magnitude)',
            valueText: '${_deltaPosMagnitude.toStringAsFixed(2)} m',
            min: 0.0,
            max: 30.0,
            value: _deltaPosMagnitude,
            onChanged: (v) => setState(() {
              _deltaPosMagnitude = v;
              if (_activeDatasetRowFeatures != null) {
                _activeDatasetRowFeatures!['delta_pos_magnitude'] = v;
              }
            }),
          ),
          _sliderRow(
            label: 'Dead-Reckoning Residual (pos_residual)',
            valueText: '${_posResidual.toStringAsFixed(2)} m',
            min: 0.0,
            max: 25.0,
            value: _posResidual,
            onChanged: (v) => setState(() {
              _posResidual = v;
              if (_activeDatasetRowFeatures != null) {
                _activeDatasetRowFeatures!['pos_residual'] = v;
              }
            }),
          ),
          _sliderRow(
            label: 'Reported Speed Magnitude (speed_mag2)',
            valueText:
                '${_speedMag2.toStringAsFixed(1)} m/s (${(_speedMag2 * 3.6).toInt()} km/h)',
            min: 0.0,
            max: 45.0,
            value: _speedMag2,
            onChanged: (v) => setState(() {
              _speedMag2 = v;
              if (_activeDatasetRowFeatures != null) {
                _activeDatasetRowFeatures!['speed_mag2'] = v;
              }
            }),
          ),
          _sliderRow(
            label: 'Velocity Delta (delta_spd_magnitude)',
            valueText: '${_deltaSpdMagnitude.toStringAsFixed(2)} m/s',
            min: 0.0,
            max: 25.0,
            value: _deltaSpdMagnitude,
            onChanged: (v) => setState(() {
              _deltaSpdMagnitude = v;
              if (_activeDatasetRowFeatures != null) {
                _activeDatasetRowFeatures!['delta_spd_magnitude'] = v;
              }
            }),
          ),
          _sliderRow(
            label: 'Acceleration (acceleration_magnitude)',
            valueText: '${_accelerationMag.toStringAsFixed(2)} m/s²',
            min: 0.0,
            max: 25.0,
            value: _accelerationMag,
            onChanged: (v) => setState(() {
              _accelerationMag = v;
              if (_activeDatasetRowFeatures != null) {
                _activeDatasetRowFeatures!['acceleration_magnitude'] = v;
              }
            }),
          ),
        ],
      ),
    );
  }

  Widget _sliderRow({
    required String label,
    required String valueText,
    required double min,
    required double max,
    required double value,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                      fontSize: 11.5, color: AppTheme.textSecondary)),
            ),
            const SizedBox(width: 8),
            Text(valueText,
                style: GoogleFonts.outfit(
                    fontSize: 12.0,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary)),
          ],
        ),
        Slider(
          value: value.clamp(min, max).toDouble(),
          min: min,
          max: max,
          activeColor: AppTheme.primary,
          inactiveColor: AppTheme.border,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildInferenceResultCard() {
    final cardColor = _riskColor(_riskClass);
    final IconData statusIcon = _riskClass == 'Malicious'
        ? Icons.gpp_bad_rounded
        : (_riskClass == 'Suspicious'
            ? Icons.warning_amber_rounded
            : Icons.verified_user_rounded);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardColor.withOpacity(0.45), width: 1.5),
        boxShadow: const [
          BoxShadow(
              color: Color.fromRGBO(0, 0, 0, 0.04),
              blurRadius: 10,
              offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(statusIcon, color: cardColor, size: 22),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '$_riskClass ($_prediction)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          color: cardColor),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: cardColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Confidence: ${_confidence.toStringAsFixed(1)}%',
                      style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: cardColor),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: (_isLiveBackendResult
                              ? AppTheme.safe
                              : AppTheme.warning)
                          .withOpacity(0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _isLiveBackendResult ? 'LIVE FASTAPI' : 'LOCAL SURROGATE',
                      style: GoogleFonts.outfit(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: _isLiveBackendResult
                            ? AppTheme.safe
                            : AppTheme.warning,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Vehicle: $_targetVehicleId (Plate $_targetLicensePlate) · Class: $_detectedAttack',
            style: GoogleFonts.outfit(
                fontSize: 12.2,
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w600),
          ),
          if (_timestamp.isNotEmpty)
            Text(
              'Timestamp: $_timestamp',
              style: GoogleFonts.outfit(
                  fontSize: 10.5, color: AppTheme.textSecondary),
            ),
          if (_isOod) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.warning.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.warning.withOpacity(0.5)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.radar_rounded,
                      color: AppTheme.warning, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Out-of-Distribution (OOD) Input Detected: ${_oodFeatures.isEmpty ? "Extreme standardized z-score (>6σ)" : _oodFeatures.join(", ")}. Treat confidence cautiously.',
                      style: GoogleFonts.outfit(
                          fontSize: 11,
                          color: AppTheme.textPrimary,
                          height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.secondarySurface,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _humanReason,
              style: GoogleFonts.outfit(
                  fontSize: 12, color: AppTheme.textPrimary, height: 1.35),
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),

          // Dynamic Trust Breakdown
          Row(
            children: [
              Expanded(
                child: Text(
                  'Dynamic Trust Engine Update (0.4D + 0.3H + 0.2C + 0.1X)',
                  style: GoogleFonts.outfit(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary),
                ),
              ),
              Text(
                _isLiveBackendResult
                    ? 'Exact Backend ΔTrust'
                    : 'Surrogate ΔTrust',
                style: GoogleFonts.outfit(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: _isLiveBackendResult
                      ? AppTheme.safe
                      : AppTheme.warning,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.secondarySurface,
              borderRadius: BorderRadius.circular(8),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  if (_trustBefore != null) ...[
                    _trustFormulaCol(
                      'BEFORE',
                      '${_trustBefore!.toStringAsFixed(1)}%',
                      color: AppTheme.textSecondary,
                    ),
                    const SizedBox(width: 20),
                  ],
                  _trustFormulaCol(
                      'ΔTRUST',
                      '${_trustPenalty >= 0 ? "+" : ""}${_trustPenalty.toStringAsFixed(1)}%',
                      color: _trustPenalty < 0 ? AppTheme.error : AppTheme.safe),
                  const SizedBox(width: 20),
                  _trustFormulaCol('AFTER',
                      '${_resultingTrust.toStringAsFixed(1)}%',
                      color: cardColor),
                  const SizedBox(width: 20),
                  _trustFormulaCol('STATUS', _trustStatus, color: cardColor),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // TreeSHAP Feature Attributions
          Text(
            'TreeSHAP Local Feature Attribution (Positive = Risk ↑, Negative = Normal ↓)',
            style: GoogleFonts.outfit(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary),
          ),
          const SizedBox(height: 8),
          ..._buildAttributionRows(_shapAttributions, maxScale: 4.0),

          const SizedBox(height: 14),

          // LIME Local Feature Contributions
          Text(
            'LIME Local Surrogate Contributions (dP/dX)',
            style: GoogleFonts.outfit(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary),
          ),
          const SizedBox(height: 8),
          ..._buildAttributionRows(_limeAttributions, maxScale: 0.75),

          const SizedBox(height: 14),

          // Mandatory Academic XAI Disclaimer
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B).withOpacity(0.06),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded,
                    size: 16, color: AppTheme.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _disclaimer,
                    style: GoogleFonts.outfit(
                      fontSize: 10.8,
                      color: AppTheme.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Deploy to Live Fleet
          ElevatedButton.icon(
            onPressed: _deployTestInstanceToNetwork,
            icon: const Icon(Icons.send_rounded, size: 16),
            label: const Text('Deploy this Test Result to Live Fleet'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F172A),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
              textStyle: GoogleFonts.outfit(
                  fontSize: 12.5, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildAttributionRows(
    Map<String, double> values, {
    required double maxScale,
  }) {
    if (values.isEmpty) {
      return [
        Text(
          'No feature weights returned yet.',
          style:
              GoogleFonts.outfit(fontSize: 11.5, color: AppTheme.textSecondary),
        ),
      ];
    }

    final sorted = values.entries.toList()
      ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));

    return sorted.take(6).map((entry) {
      final val = entry.value;
      final isPositive = val >= 0;
      final normWidth = (val.abs() / maxScale).clamp(0.05, 1.0).toDouble();

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4.0),
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: Text(
                entry.key,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                    fontSize: 11.5, color: AppTheme.textPrimary),
              ),
            ),
            Expanded(
              flex: 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: normWidth,
                  backgroundColor: AppTheme.secondarySurface,
                  color: isPositive ? AppTheme.error : AppTheme.safe,
                  minHeight: 8,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 54,
              child: Text(
                '${isPositive ? "+" : ""}${val.toStringAsFixed(3)}',
                textAlign: TextAlign.right,
                style: GoogleFonts.outfit(
                  fontSize: 11.2,
                  fontWeight: FontWeight.bold,
                  color: isPositive ? AppTheme.error : AppTheme.safe,
                ),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  Widget _buildPredictionHistoryCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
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
                  'Recent Prediction History',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_predictionHistory.length} records',
                style: GoogleFonts.outfit(
                    fontSize: 11, color: AppTheme.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_predictionHistory.isEmpty)
            Text(
              'No inference records yet. Run an inference above to log predictions with timestamps.',
              style: GoogleFonts.outfit(
                  fontSize: 11.5, color: AppTheme.textSecondary),
            )
          else
            ..._predictionHistory.take(8).map((item) {
              final risk = item['risk_class']?.toString() ??
                  item['prediction']?.toString() ??
                  'Normal';
              final color = _riskColor(risk);
              final vid = item['vehicle_id']?.toString() ?? 'VEH';
              final plate = item['license_plate']?.toString() ?? '';
              final attack = item['attack_type']?.toString() ?? 'None';
              final conf = (item['confidence'] as num?)?.toDouble() ?? 0.0;
              final ts = item['timestamp']?.toString() ?? '';
              final ood = item['is_ood'] == true;

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.secondarySurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: color.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 36,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$vid${plate.isNotEmpty ? " ($plate)" : ""} · $risk${ood ? " [OOD]" : ""}',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          Text(
                            '$attack · ${conf.toStringAsFixed(1)}% · $ts',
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
              );
            }),
        ],
      ),
    );
  }

  Widget _trustFormulaCol(String label, String value, {Color? color}) {
    return Column(
      children: [
        Text(value,
            style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: color ?? AppTheme.textPrimary)),
        const SizedBox(height: 2),
        Text(label,
            style: GoogleFonts.outfit(
                fontSize: 9.5,
                fontWeight: FontWeight.bold,
                color: AppTheme.textSecondary)),
      ],
    );
  }
}
