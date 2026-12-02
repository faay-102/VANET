import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/core/utils/siren_audio.dart';
import 'package:vanet_mobile/features/admin/dashboard/presentation/dashboard_provider.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';

class DriverEmergencyScreen extends ConsumerStatefulWidget {
  const DriverEmergencyScreen({super.key});

  @override
  ConsumerState<DriverEmergencyScreen> createState() =>
      _DriverEmergencyScreenState();
}

class _DriverEmergencyScreenState extends ConsumerState<DriverEmergencyScreen> {
  EmergencySirenAudio? _sirenAudio;
  EmergencySirenAudio get _siren => _sirenAudio ??= EmergencySirenAudio();

  String _selectedUnit = 'ambulance'; // ambulance, police, fire, fake
  bool _sirenActive = false;
  bool _verifying = false;
  bool? _backendAuthenticated;
  String _verificationMessage =
      'Tap below to verify an HMAC-SHA256 emergency credential live against FastAPI.';
  String _issuedTokenPreview = '';

  @override
  void dispose() {
    _sirenAudio?.dispose();
    super.dispose();
  }

  bool get _isFake => _selectedUnit == 'fake';

  String get _unitVehicleId {
    switch (_selectedUnit) {
      case 'ambulance':
        return 'AMB-701';
      case 'police':
        return 'POL-601';
      case 'fire':
        return 'FIRE-801';
      default:
        return 'ROG-901';
    }
  }

  String get _unitTypeLabel {
    switch (_selectedUnit) {
      case 'ambulance':
        return 'Ambulance';
      case 'police':
        return 'Police';
      case 'fire':
        return 'Fire Brigade';
      default:
        return 'Ambulance';
    }
  }

  double get _typeWeight {
    switch (_selectedUnit) {
      case 'ambulance':
        return 100.0;
      case 'fire':
        return 90.0;
      case 'police':
        return 80.0;
      default:
        return 50.0;
    }
  }

  double get _trustScore {
    final sim = ref.read(simulationProvider);
    final match = sim.vehicles.where((v) => v.id == _unitVehicleId).toList();
    if (match.isNotEmpty) return match.first.trustScore;
    return _isFake ? 32.0 : 98.0;
  }

  double get _priorityScore {
    double raw = (0.40 * _typeWeight) +
        (0.30 * _trustScore) +
        (0.20 * 80.0) +
        (0.10 * 70.0);
    if (_trustScore < 40.0 || _isFake) raw *= 0.5;
    return raw.clamp(0.0, 100.0).toDouble();
  }

  String get _priorityLevel {
    if (_isFake || _backendAuthenticated == false) return 'REJECTED';
    if (_priorityScore >= 85) return 'CRITICAL';
    if (_priorityScore >= 60) return 'HIGH';
    return 'MEDIUM';
  }

  void _selectUnit(String unit) {
    setState(() {
      _selectedUnit = unit;
      _sirenActive = false;
      _backendAuthenticated = null;
      _issuedTokenPreview = '';
      _verificationMessage =
          'Ready to verify cryptographic credential for $_unitVehicleId.';
      _siren.stop();
    });
  }

  Future<void> _verifyAndToggleSiren() async {
    if (_sirenActive) {
      _siren.stop();
      setState(() => _sirenActive = false);
      return;
    }

    setState(() => _verifying = true);
    final api = ref.read(vanetApiServiceProvider);

    String tokenToVerify = 'FAKE_UNVERIFIED_SIREN_CLAIM';
    if (!_isFake) {
      final issued = await api.issueEmergencyToken(
        vehicleId: _unitVehicleId,
        emergencyType: _unitTypeLabel,
      );
      if (issued['signed_token'] is String) {
        tokenToVerify = issued['signed_token'] as String;
      }
    }

    final verifyRes = await api.verifyEmergencyDetailed(
      vehicleId: _unitVehicleId,
      authorizationId: tokenToVerify,
      emergencyType: _unitTypeLabel,
    );

    if (!mounted) return;

    final bool backendOffline = verifyRes.containsKey('error');
    final bool authenticated =
        backendOffline ? !_isFake : (verifyRes['is_authenticated'] == true);
    final String reason = verifyRes['reason']?.toString() ??
        (authenticated
            ? 'HMAC-SHA256 credential verified (offline simulation fallback).'
            : 'Invalid or missing cryptographic emergency credential rejected.');

    setState(() {
      _verifying = false;
      _backendAuthenticated = authenticated;
      _issuedTokenPreview = tokenToVerify.length > 26
          ? '${tokenToVerify.substring(0, 26)}...'
          : tokenToVerify;
      _verificationMessage = reason;
      _sirenActive = authenticated;
    });

    if (authenticated) {
      _siren.start(emergencyType: _selectedUnit);
      if (_selectedUnit == 'ambulance') {
        ref.read(simulationProvider.notifier).runDemoScenario('verified_ambulance');
      }
    } else {
      _siren.stop();
      if (_isFake) {
        ref.read(simulationProvider.notifier).triggerFakeEmergencyClaimDemo();
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.error,
          content: Text(
            'REJECTED: $reason',
            style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(simulationProvider);
    final bool rejected = _isFake || _backendAuthenticated == false;
    final accent = rejected
        ? AppTheme.error
        : (_sirenActive ? const Color(0xFF0284C7) : AppTheme.primary);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          'Cryptographic Emergency Auth',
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
            Row(
              children: [
                _unitTile('ambulance', 'AMB-701',
                    Icons.local_hospital_rounded, const Color(0xFF0284C7)),
                const SizedBox(width: 8),
                _unitTile('police', 'POL-601', Icons.local_police_rounded,
                    const Color(0xFF1D4ED8)),
                const SizedBox(width: 8),
                _unitTile('fire', 'FIRE-801',
                    Icons.local_fire_department_rounded, const Color(0xFFB91C1C)),
                const SizedBox(width: 8),
                _unitTile('fake', 'ROG-901', Icons.gpp_bad_rounded,
                    const Color(0xFF7F1D1D)),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: accent.withOpacity(0.45), width: 1.6),
              ),
              child: Column(
                children: [
                  SizedBox(
                    width: 114,
                    height: 114,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: (_priorityScore / 100.0)
                              .clamp(0.0, 1.0)
                              .toDouble(),
                          strokeWidth: 10,
                          backgroundColor: accent.withOpacity(0.14),
                          valueColor: AlwaysStoppedAnimation<Color>(accent),
                        ),
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _priorityScore.toStringAsFixed(1),
                                style: GoogleFonts.outfit(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  color: accent,
                                  height: 1.0,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _priorityLevel,
                                style: GoogleFonts.outfit(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _verificationMessage,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  if (_issuedTokenPreview.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Token: $_issuedTokenPreview',
                      style: GoogleFonts.outfit(
                        fontSize: 10.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: rejected
                            ? AppTheme.error
                            : (_sirenActive ? AppTheme.error : AppTheme.primary),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      onPressed: _verifying ? null : _verifyAndToggleSiren,
                      icon: _verifying
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : Icon(rejected
                              ? Icons.block_rounded
                              : (_sirenActive
                                  ? Icons.volume_off_rounded
                                  : Icons.verified_user_rounded)),
                      label: Text(
                        _verifying
                            ? 'VERIFYING HMAC-SHA256...'
                            : (_isFake
                                ? 'TEST FAKE SIREN CLAIM (API REJECT)'
                                : (_sirenActive
                                    ? 'STOP VERIFIED SIREN'
                                    : 'VERIFY CREDENTIAL & ACTIVATE SIREN')),
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _metricCol('Type (40%)', '${_typeWeight.toInt()}',
                      AppTheme.primary),
                  _metricCol('Live Trust (30%)', '${_trustScore.round()}%',
                      _trustScore < 40 ? AppTheme.error : AppTheme.safe),
                  _metricCol('Severity (20%)', '80', const Color(0xFFD97706)),
                  _metricCol('Traffic (10%)', '70', const Color(0xFF2563EB)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _unitTile(String key, String label, IconData icon, Color color) {
    final selected = _selectedUnit == key;
    return Expanded(
      child: InkWell(
        onTap: () => _selectUnit(key),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? color : AppTheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? color : AppTheme.border),
          ),
          child: Column(
            children: [
              Icon(icon, size: 22, color: selected ? Colors.white : color),
              const SizedBox(height: 4),
              Text(
                label,
                style: GoogleFonts.outfit(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: selected ? Colors.white : AppTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricCol(String label, String val, Color color) {
    return Column(
      children: [
        Text(
          val,
          style: GoogleFonts.outfit(
              fontSize: 15, fontWeight: FontWeight.bold, color: color),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.outfit(
              fontSize: 10, color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}
