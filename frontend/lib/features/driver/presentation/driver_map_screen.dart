import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/features/driver/presentation/driver_provider.dart';
import 'package:vanet_mobile/models/alert_model.dart';
import 'package:vanet_mobile/core/utils/siren_audio.dart';

class DriverMapScreen extends ConsumerStatefulWidget {
  const DriverMapScreen({super.key});

  @override
  ConsumerState<DriverMapScreen> createState() => _DriverMapScreenState();
}

class _DriverMapScreenState extends ConsumerState<DriverMapScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;

  // --- Active Interactive Control Selection ---
  // 'host' = user controls purple Host car
  // 'challenger' = user controls red/other challenger car
  String _activeControl = 'host';
  String? _currentlyDragging; // 'host' or 'challenger'
  bool _aiAutopilot = true; // Auto evasive dodge vs pure manual driver control

  // Challenger Vehicle State
  Offset? _interactiveCarPos;
  String _interactiveCarType =
      'speed_attack'; // 'civilian', 'speed_attack', 'gps_spoof', 'ambulance', 'police', 'fire', 'fake_emergency'
  String _interactiveCarLabel = 'ATK-707';
  double _interactiveCarSpeed = 135.0; // km/h

  // Host Car Physical State (Purple-Blue, 'Host') — Clean 2-Lane Highway
  double _trainedCarLaneOffset = 65.0; // Target X: -laneCenter (Left), +laneCenter (Right)
  double _trainedCarCurrentX = 65.0; // Smoothly interpolated position
  double _trainedCarSpeed = 60.0; // km/h
  int _hostLaneIndex = 1; // -1 = Left Lane, +1 = Right Lane
  int _dodgeCooldownTicks = 0; // Latching counter to prevent lane-hunting/shaking
  bool _initializedPositions = false;

  bool _isEmergencyBraking = false;
  bool _isDodging = false;
  int _dodgeDirection = 0; // -1 = Left, +1 = Right
  String _aiDecision = 'V2X CRUISE: SAFE HEADWAY VERIFIED';
  Color _aiDecisionColor = const Color(0xFF059669);

  // Mathematical Beta-Distribution Trust State: T = alpha / (alpha + beta)
  double _alpha = 88.0;
  double _beta = 12.0;
  double _liveTrustScore = 88.0;

  // 🔔 Live V2X Floating Notification Pop-up State
  bool _showPopup = false;
  String _popupTitle = '';
  String _popupMessage = '';
  Color _popupColor = const Color(0xFFDC2626);
  IconData _popupIcon = Icons.warning_amber_rounded;
  String _lastAlertEventKey = '';
  DateTime _lastAlertTime = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _popupHideAfter = DateTime.fromMillisecondsSinceEpoch(0);

  bool get _isVerifiedEmergency =>
      _interactiveCarType == 'ambulance' ||
      _interactiveCarType == 'police' ||
      _interactiveCarType == 'fire';

  void _triggerPopupNotification({
    required String eventKey,
    required String title,
    required String message,
    required Color color,
    required IconData icon,
    required String category,
    required String severity,
  }) {
    final now = DateTime.now();
    // Always keep popup visible and updated while event is active
    _popupTitle = title;
    _popupMessage = message;
    _popupColor = color;
    _popupIcon = icon;
    _showPopup = true;
    _popupHideAfter = now.add(const Duration(seconds: 3));

    // Push into Driver Alerts feed (throttled per eventKey every 4s to avoid spam)
    final isNewEvent = eventKey != _lastAlertEventKey ||
        now.difference(_lastAlertTime).inSeconds >= 4;
    if (isNewEvent) {
      _lastAlertEventKey = eventKey;
      _lastAlertTime = now;
      ref.read(driverProvider.notifier).addLiveAlert(
            AlertModel(
              id: 'SIM-${now.millisecondsSinceEpoch % 100000}',
              category: category,
              title: title,
              description: message,
              timestamp: now,
              severity: severity,
              vehicleId: _interactiveCarLabel.split(' ').first,
            ),
          );
    }
  }

  // 🔊 Emergency Vehicle Siren Audio Controller (Lazy-init safe for Hot Reload)
  EmergencySirenAudio? _sirenAudio;
  EmergencySirenAudio get _siren => _sirenAudio ??= EmergencySirenAudio();
  bool _soundEnabled = true;

  void _syncSirenAudio() {
    if (_soundEnabled && _isVerifiedEmergency) {
      _siren.start(emergencyType: _interactiveCarType);
    } else {
      _siren.stop();
    }
  }

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 15),
    )
      ..addListener(_onTick)
      ..repeat();
  }

  @override
  void dispose() {
    _sirenAudio?.dispose();
    _animController.removeListener(_onTick);
    _animController.dispose();
    super.dispose();
  }

  // --- Real-Time AI Autonomous Reaction Loop (Snappy, Zero-Miss Dodge + Live V2X Alerts) ---
  void _onTick() {
    if (!mounted) return;
    final size = MediaQuery.maybeOf(context)?.size ?? const Size(400, 800);
    final cx = size.width * 0.5;
    final playerY = size.height * 0.55;
    final roadWidth = math.min(size.width * 0.80, 290.0);
    final laneWidth = roadWidth / 2.0;
    final laneCenterOffset = laneWidth * 0.5;

    // Initialize Host in Right Lane (+1) and Challenger in Left Lane (-1) on first tick
    if (!_initializedPositions) {
      _initializedPositions = true;
      _hostLaneIndex = 1;
      _trainedCarLaneOffset = laneCenterOffset;
      _trainedCarCurrentX = laneCenterOffset;
      _interactiveCarPos ??= Offset(cx - laneCenterOffset, size.height * 0.32);
    }
    _interactiveCarPos ??= Offset(cx - laneCenterOffset, size.height * 0.32);

    final targetPos = _interactiveCarPos!;
    final playerPos = Offset(cx + _trainedCarCurrentX, playerY);

    // 1. Calculate Relative Kinematics
    final dx = targetPos.dx - playerPos.dx;
    final dy =
        targetPos.dy - playerPos.dy; // Negative = Ahead, Positive = Behind
    final distPixels = math.sqrt(dx * dx + dy * dy);
    final distMeters = (distPixels / 4.5).clamp(2.0, 150.0);

    // 2. Evaluate Anomaly & Compute Mathematical Beta Trust
    if (_interactiveCarType == 'speed_attack') {
      _alpha = 25.0;
      _beta = 75.0;
      _liveTrustScore = (_alpha / (_alpha + _beta)) * 100.0; // 25% Untrusted
    } else if (_interactiveCarType == 'gps_spoof') {
      _alpha = 15.0;
      _beta = 85.0;
      _liveTrustScore = (_alpha / (_alpha + _beta)) * 100.0; // 15% Rogue
    } else if (_interactiveCarType == 'fake_emergency') {
      _alpha = 20.0;
      _beta = 80.0;
      _liveTrustScore = (_alpha / (_alpha + _beta)) * 100.0; // 20% Fake Siren
    } else if (_interactiveCarType == 'ambulance') {
      _alpha = 99.0;
      _beta = 1.0;
      _liveTrustScore = 99.0; // Authenticated PKI Ambulance
    } else if (_interactiveCarType == 'police') {
      _alpha = 97.0;
      _beta = 3.0;
      _liveTrustScore = 97.0; // Authenticated PKI Police Patrol
    } else if (_interactiveCarType == 'fire') {
      _alpha = 98.0;
      _beta = 2.0;
      _liveTrustScore = 98.0; // Authenticated PKI Fire Brigade
    } else {
      _alpha = 94.0;
      _beta = 6.0;
      _liveTrustScore = (_alpha / (_alpha + _beta)) * 100.0; // 94% Trusted
    }

    // 3. Robust 2-Lane Autonomous Reaction Logic (-1 = Left Lane, +1 = Right Lane)
    final challengerLaneIndex = targetPos.dx < cx ? -1 : 1;
    final isSameLane = challengerLaneIndex == _hostLaneIndex;
    final isAheadDangerous = isSameLane && dy < 15.0 && dy > -220.0;
    final isCritClose = isSameLane && dy < 10.0 && dy > -52.0;

    if (_aiAutopilot) {
      if (_isVerifiedEmergency) {
        // Verified Emergency Preemption Protocol (Ambulance / Police / Fire) -> Yield opposite lane
        final emergencyName = _interactiveCarType == 'police'
            ? 'POLICE PATROL'
            : (_interactiveCarType == 'fire' ? 'FIRE BRIGADE' : 'AMBULANCE');
        final yieldLane = challengerLaneIndex == 1 ? -1 : 1;
        _hostLaneIndex = yieldLane;
        _trainedCarLaneOffset = yieldLane * laneCenterOffset;
        _isDodging = true;
        _dodgeDirection = yieldLane;
        _isEmergencyBraking = false;
        _trainedCarSpeed = 42.0;
        _aiDecision = 'PRIORITY YIELD: CLEARING LANE FOR $emergencyName';
        _aiDecisionColor = const Color(0xFF0284C7);

        _triggerPopupNotification(
          eventKey: 'emergency_$_interactiveCarType',
          title: '$emergencyName APPROACHING (PKI Verified)',
          message:
              '$_interactiveCarLabel (${_liveTrustScore.toStringAsFixed(0)}% Trust) requesting priority corridor. Auto-yielding lane.',
          color: const Color(0xFF0284C7),
          icon: _interactiveCarType == 'police'
              ? Icons.local_police_rounded
              : (_interactiveCarType == 'fire'
                  ? Icons.local_fire_department_rounded
                  : Icons.local_hospital_rounded),
          category: 'Emergency',
          severity: 'High',
        );
      } else if (_interactiveCarType == 'fake_emergency' &&
          distMeters < 45.0) {
        // Fake Emergency Claim -> REJECT priority! Only dodge if directly blocking ahead
        if (isCritClose) {
          _isEmergencyBraking = true;
          _trainedCarSpeed = 0.0;
          _aiDecision = 'FAKE SIREN BLOCKED + EMERGENCY BRAKE';
          _aiDecisionColor = const Color(0xFFDC2626);
        } else if (isAheadDangerous) {
          if (_dodgeCooldownTicks <= 0) {
            _hostLaneIndex = -_hostLaneIndex; // Swap cleanly between Left (-1) & Right (+1)
            _dodgeCooldownTicks = 15;
          }
          _trainedCarLaneOffset = _hostLaneIndex * laneCenterOffset;
          _isDodging = true;
          _dodgeDirection = _hostLaneIndex;
          _isEmergencyBraking = false;
          _trainedCarSpeed = 54.0;
          _aiDecision = 'FAKE EMERGENCY REJECTED: EVASIVE DODGE';
          _aiDecisionColor = const Color(0xFFDC2626);
        } else {
          if (_dodgeCooldownTicks > 0) _dodgeCooldownTicks--;
          _isDodging = false;
          _isEmergencyBraking = false;
          _trainedCarSpeed = 60.0;
          _aiDecision = 'FAKE EMERGENCY INTERCEPTED (NO YIELD)';
          _aiDecisionColor = const Color(0xFFDC2626);
        }

        _triggerPopupNotification(
          eventKey: 'fake_emergency_alert',
          title: 'FAKE EMERGENCY BEACON INTERCEPTED!',
          message:
              '$_interactiveCarLabel failed PKI signature & Trust (${_liveTrustScore.toStringAsFixed(0)}%). Priority preemption REJECTED!',
          color: const Color(0xFFDC2626),
          icon: Icons.gpp_bad_rounded,
          category: 'Emergency',
          severity: 'Critical',
        );
      } else if (isCritClose) {
        // Critical collision hazard: Emergency Brake
        _isEmergencyBraking = true;
        _trainedCarSpeed = 0.0;
        _aiDecision = 'COLLISION THREAT: EMERGENCY BRAKE ACTIVATED';
        _aiDecisionColor = const Color(0xFFDC2626);

        _triggerPopupNotification(
          eventKey: 'collision_brake',
          title: 'COLLISION WARNING — EMERGENCY BRAKE!',
          message:
              '$_interactiveCarLabel critically close (${distMeters.toStringAsFixed(1)}m ahead). Automated emergency braking engaged.',
          color: const Color(0xFFDC2626),
          icon: Icons.warning_rounded,
          category: 'Security',
          severity: 'Critical',
        );
      } else if (isAheadDangerous) {
        // Threat ahead in same lane! Instantly swap to the open lane
        if (_dodgeCooldownTicks <= 0) {
          _hostLaneIndex = -_hostLaneIndex; // Clean 2-lane swap: Left (-1) <-> Right (+1)
          _dodgeCooldownTicks = 15;
        }

        _trainedCarLaneOffset = _hostLaneIndex * laneCenterOffset;
        _isDodging = true;
        _dodgeDirection = _hostLaneIndex;
        _isEmergencyBraking = false;
        _trainedCarSpeed = 52.0;
        final dirLabel = _hostLaneIndex < 0 ? 'LEFT LANE' : 'RIGHT LANE';
        _aiDecision = 'AI EVASIVE DODGE: SWERVING TO $dirLabel';
        _aiDecisionColor = const Color(0xFFEA580C);

        final isMal = _liveTrustScore < 50.0;
        _triggerPopupNotification(
          eventKey: isMal ? 'dodge_malicious_$_interactiveCarType' : 'dodge_obstacle',
          title: isMal
              ? 'MALICIOUS VEHICLE AHEAD — DODGING!'
              : 'OBSTACLE IN LANE — AUTO-SWERVING',
          message:
              '$_interactiveCarLabel (${distMeters.toStringAsFixed(1)}m, Trust ${_liveTrustScore.toStringAsFixed(0)}%). Host switching to $dirLabel.',
          color: isMal ? const Color(0xFFDC2626) : const Color(0xFFEA580C),
          icon: isMal ? Icons.security_rounded : Icons.swap_horiz_rounded,
          category: isMal ? 'Security' : 'Traffic',
          severity: isMal ? 'High' : 'Medium',
        );
      } else {
        // Road is clear
        if (_dodgeCooldownTicks > 0) {
          _dodgeCooldownTicks--;
        } else {
          _isDodging = false;
          _isEmergencyBraking = false;
          _dodgeDirection = 0;
          _trainedCarSpeed = 60.0;
          // Keep Host neatly centered inside its current lane
          _trainedCarLaneOffset = _hostLaneIndex * laneCenterOffset;
        }

        if (_liveTrustScore < 40.0) {
          _aiDecision = 'MALICIOUS NODE FLAGGED: SAFE BUFFER MAINTAINED';
          _aiDecisionColor = const Color(0xFFDC2626);
        } else {
          _aiDecision = 'NORMAL CRUISE: SAFE HEADWAY VERIFIED';
          _aiDecisionColor = const Color(0xFF059669);
        }

        // Auto-hide notification banner once threat clears
        if (_showPopup && DateTime.now().isAfter(_popupHideAfter)) {
          _showPopup = false;
        }
      }
    }

    // Smooth, agile physical position interpolation
    _trainedCarCurrentX += (_trainedCarLaneOffset - _trainedCarCurrentX) * 0.18;

    setState(() {});
  }

  // --- Scenario Vehicle Drag Handler (Host is 100% Autonomous AI) ---
  void _onPanStart(DragStartDetails details) {
    _currentlyDragging = 'challenger';
    setState(() {});
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final size = MediaQuery.of(context).size;
    final cx = size.width * 0.5;
    final roadWidth = math.min(size.width * 0.80, 290.0);
    // Keep scenario vehicle cleanly within the 2-lane highway boundaries
    setState(() {
      _interactiveCarPos = Offset(
        details.localPosition.dx
            .clamp(cx - roadWidth * 0.44, cx + roadWidth * 0.44),
        details.localPosition.dy.clamp(120.0, size.height - 130.0),
      );
    });
  }

  void _onPanEnd(DragEndDetails details) {
    _currentlyDragging = null;
    setState(() {});
  }

  void _selectVehicleType(String type, String label, double speed) {
    setState(() {
      _interactiveCarType = type;
      _interactiveCarLabel = label;
      _interactiveCarSpeed = speed;
      _dodgeCooldownTicks = 0;
    });
    _syncSirenAudio();
  }

  @override
  Widget build(BuildContext context) {
    final driverState = ref.watch(driverProvider);
    final size = MediaQuery.of(context).size;
    final cx = size.width * 0.5;
    final roadWidth = math.min(size.width * 0.80, 290.0);
    final laneCenterOffset = roadWidth * 0.25;

    final targetPos =
        _interactiveCarPos ?? Offset(cx - laneCenterOffset, size.height * 0.32);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // 1. INTERACTIVE TOUCH CANVAS: Direct touch on Host OR Challenger!
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: _onPanStart,
            onPanUpdate: _onPanUpdate,
            onPanEnd: _onPanEnd,
            child: CustomPaint(
              size: Size.infinite,
              painter: _VanetInteractivePainter(
                cycle: _animController.value,
                trainedCarX: _trainedCarCurrentX,
                trainedCarSpeed: _trainedCarSpeed,
                isBraking: _isEmergencyBraking,
                isDodging: _isDodging,
                dodgeDirection: _dodgeDirection,
                testCarPos: targetPos,
                testCarType: _interactiveCarType,
                testCarLabel: _interactiveCarLabel,
                testCarTrust: _liveTrustScore,
                activeControl: _activeControl,
                currentlyDragging: _currentlyDragging,
                baseTrust: driverState.trustScore,
              ),
            ),
          ),

          // 2. SINGLE MINIMALIST TOP STATUS / LIVE ALERT PILL (Zero Clutter)
          SafeArea(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: _showPopup ? _popupColor : Colors.white.withOpacity(0.95),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: _showPopup
                        ? _popupColor
                        : const Color(0xFFE2E8F0),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (_showPopup ? _popupColor : Colors.black)
                          .withOpacity(_showPopup ? 0.30 : 0.08),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    if (Navigator.of(context).canPop()) ...[
                      InkWell(
                        onTap: () => Navigator.of(context).pop(),
                        borderRadius: BorderRadius.circular(20),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: _showPopup
                                ? Colors.white
                                : const Color(0xFF0F172A),
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: _showPopup
                            ? Colors.white.withOpacity(0.22)
                            : _aiDecisionColor.withOpacity(0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _showPopup
                            ? _popupIcon
                            : (_isEmergencyBraking
                                ? Icons.warning_rounded
                                : (_isDodging
                                    ? Icons.swap_horiz_rounded
                                    : Icons.verified_user_rounded)),
                        color: _showPopup ? Colors.white : _aiDecisionColor,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _showPopup ? _popupTitle : _shortStatusText,
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.0,
                          color: _showPopup
                              ? Colors.white
                              : const Color(0xFF0F172A),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Compact Speed + Trust Pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: _showPopup
                            ? Colors.white.withOpacity(0.20)
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${_trainedCarSpeed.toStringAsFixed(0)} km/h · ${_liveTrustScore.toStringAsFixed(0)}%',
                        style: GoogleFonts.outfit(
                          fontSize: 11.0,
                          fontWeight: FontWeight.bold,
                          color: _showPopup
                              ? Colors.white
                              : (_liveTrustScore >= 75
                                  ? const Color(0xFF059669)
                                  : const Color(0xFFDC2626)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // 🔊 Siren Sound Toggle Button
                    InkWell(
                      onTap: () {
                        setState(() => _soundEnabled = !_soundEnabled);
                        _syncSirenAudio();
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: _showPopup
                              ? Colors.white.withOpacity(0.22)
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          _soundEnabled
                              ? Icons.volume_up_rounded
                              : Icons.volume_off_rounded,
                          size: 16,
                          color: _showPopup
                              ? Colors.white
                              : const Color(0xFF475569),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Clean Vehicle Picker Button
                    InkWell(
                      onTap: _showVehiclePickerModal,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: _showPopup
                              ? Colors.white.withOpacity(0.22)
                              : const Color(0xFFE45D3F),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.tune_rounded,
                            size: 16, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 3. COMPACT ICON-FIRST BOTTOM DOCK (Minimal Text, Maximum Highway View)
          Positioned(
            bottom: 14,
            left: 14,
            right: 14,
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.95),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildIconModeButton(
                        icon: Icons.directions_car_rounded,
                        label: 'Normal',
                        color: const Color(0xFF059669),
                        isSelected: _interactiveCarType == 'civilian',
                        onTap: () =>
                            _selectVehicleType('civilian', 'CIV-102', 60.0),
                      ),
                      const SizedBox(width: 6),
                      _buildIconModeButton(
                        icon: Icons.bolt_rounded,
                        label: 'Attack',
                        color: const Color(0xFFDC2626),
                        isSelected: _interactiveCarType == 'speed_attack' ||
                            _interactiveCarType == 'gps_spoof',
                        onTap: () => _selectVehicleType(
                            'speed_attack', 'ATK-707', 135.0),
                      ),
                      const SizedBox(width: 6),
                      _buildIconModeButton(
                        icon: Icons.local_hospital_rounded,
                        label: 'Ambulance',
                        color: const Color(0xFF0284C7),
                        isSelected: _interactiveCarType == 'ambulance',
                        onTap: () =>
                            _selectVehicleType('ambulance', 'AMB-911', 85.0),
                      ),
                      const SizedBox(width: 6),
                      _buildIconModeButton(
                        icon: Icons.local_police_rounded,
                        label: 'Police',
                        color: const Color(0xFF1D4ED8),
                        isSelected: _interactiveCarType == 'police',
                        onTap: () =>
                            _selectVehicleType('police', 'POL-601', 92.0),
                      ),
                      const SizedBox(width: 6),
                      _buildIconModeButton(
                        icon: Icons.local_fire_department_rounded,
                        label: 'Fire',
                        color: const Color(0xFFB91C1C),
                        isSelected: _interactiveCarType == 'fire',
                        onTap: () =>
                            _selectVehicleType('fire', 'FIRE-16', 78.0),
                      ),
                      const SizedBox(width: 6),
                      _buildIconModeButton(
                        icon: Icons.gpp_bad_rounded,
                        label: 'Fake',
                        color: const Color(0xFF7F1D1D),
                        isSelected: _interactiveCarType == 'fake_emergency',
                        onTap: () => _selectVehicleType(
                            'fake_emergency', 'FAKE-509', 98.0),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String get _shortStatusText {
    if (_isEmergencyBraking) return 'Emergency Brake!';
    if (_isVerifiedEmergency) {
      final tag = _interactiveCarType == 'police'
          ? 'Police'
          : (_interactiveCarType == 'fire' ? 'Fire Brigade' : 'Ambulance');
      return 'Yielding for $tag';
    }
    if (_interactiveCarType == 'fake_emergency') return 'Fake Siren Blocked';
    if (_isDodging) {
      return _hostLaneIndex < 0 ? 'Dodging Left' : 'Dodging Right';
    }
    if (_liveTrustScore < 40.0) return 'Malicious Node Tracked';
    return 'Safe Cruise';
  }

  Widget _buildIconModeButton({
    required IconData icon,
    required String label,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: EdgeInsets.symmetric(
            horizontal: isSelected ? 11 : 9, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? color : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? color : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 16, color: isSelected ? Colors.white : color),
            if (isSelected) ...[
              const SizedBox(width: 5),
              Text(
                label,
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 11.0,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showVehiclePickerModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Select Scenario Vehicle',
                  style: GoogleFonts.outfit(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF0F172A)),
                ),
                const SizedBox(height: 12),
                _pickerOption(
                  icon: Icons.speed_rounded,
                  color: const Color(0xFFDC2626),
                  title: 'Speed Anomaly (ATK-707)',
                  subtitle: '140 km/h · Trust 25% (Untrusted)',
                  onTap: () {
                    _selectVehicleType('speed_attack', 'ATK-707', 140.0);
                    Navigator.pop(ctx);
                  },
                ),
                _pickerOption(
                  icon: Icons.gps_off_rounded,
                  color: const Color(0xFF991B1B),
                  title: 'GPS Spoofer (GHOST-909)',
                  subtitle: 'Position Falsification · Trust 15%',
                  onTap: () {
                    _selectVehicleType('gps_spoof', 'GHOST-909', 70.0);
                    Navigator.pop(ctx);
                  },
                ),
                _pickerOption(
                  icon: Icons.local_hospital_rounded,
                  color: const Color(0xFF0284C7),
                  title: 'Ambulance (AMB-1122)',
                  subtitle: 'PKI Verified · Trust 99%',
                  onTap: () {
                    _selectVehicleType('ambulance', 'AMB-1122', 95.0);
                    Navigator.pop(ctx);
                  },
                ),
                _pickerOption(
                  icon: Icons.local_police_rounded,
                  color: const Color(0xFF1D4ED8),
                  title: 'Police Patrol (POL-601)',
                  subtitle: 'PKI Verified · Trust 97%',
                  onTap: () {
                    _selectVehicleType('police', 'POL-601', 92.0);
                    Navigator.pop(ctx);
                  },
                ),
                _pickerOption(
                  icon: Icons.local_fire_department_rounded,
                  color: const Color(0xFFB91C1C),
                  title: 'Fire Brigade (FIRE-16)',
                  subtitle: 'PKI Verified · Trust 98%',
                  onTap: () {
                    _selectVehicleType('fire', 'FIRE-16', 78.0);
                    Navigator.pop(ctx);
                  },
                ),
                _pickerOption(
                  icon: Icons.gpp_bad_rounded,
                  color: const Color(0xFF7F1D1D),
                  title: 'Fake Emergency (FAKE-509)',
                  subtitle: 'Invalid Token · Rejected (Trust 20%)',
                  onTap: () {
                    _selectVehicleType('fake_emergency', 'FAKE-509', 98.0);
                    Navigator.pop(ctx);
                  },
                ),
                _pickerOption(
                  icon: Icons.check_circle_rounded,
                  color: const Color(0xFF059669),
                  title: 'Normal Car (CIV-204)',
                  subtitle: 'Compliant Telemetry · Trust 94%',
                  onTap: () {
                    _selectVehicleType('civilian', 'CIV-204', 55.0);
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _pickerOption({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        radius: 18,
        backgroundColor: color.withOpacity(0.12),
        child: Icon(icon, color: color, size: 18),
      ),
      title: Text(title,
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13)),
      subtitle: Text(subtitle,
          style:
              GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF64748B))),
      trailing: const Icon(Icons.arrow_forward_ios_rounded,
          size: 14, color: Color(0xFF94A3B8)),
      onTap: onTap,
    );
  }
}

// ============================================================================
// Real-Time VANET Interactive Highway Custom Painter
// ============================================================================
class _VanetInteractivePainter extends CustomPainter {
  final double cycle;
  final double trainedCarX;
  final double trainedCarSpeed;
  final bool isBraking;
  final bool isDodging;
  final int dodgeDirection;
  final Offset testCarPos;
  final String testCarType;
  final String testCarLabel;
  final double testCarTrust;
  final String activeControl;
  final String? currentlyDragging;
  final double baseTrust;

  _VanetInteractivePainter({
    required this.cycle,
    required this.trainedCarX,
    required this.trainedCarSpeed,
    required this.isBraking,
    required this.isDodging,
    required this.dodgeDirection,
    required this.testCarPos,
    required this.testCarType,
    required this.testCarLabel,
    required this.testCarTrust,
    required this.activeControl,
    required this.currentlyDragging,
    required this.baseTrust,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final animSpeed = isBraking ? 0.0 : (trainedCarSpeed / 60.0);
    final animPhase = (cycle * animSpeed) % 1.0;

    // 1. Soft Smart-City Landscaped Terrain Gradient
    final bgRect = Rect.fromLTWH(0, 0, size.width, size.height);
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFECFDF5), Color(0xFFD1FAE5), Color(0xFFECFDF5)],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(bgRect);
    canvas.drawRect(bgRect, bgPaint);

    // 2. Clean 2-Lane Smart V2X Highway
    final double roadWidth = math.min(size.width * 0.80, 290.0);
    final double laneWidth = roadWidth / 2.0;
    final double leftEdge = cx - roadWidth * 0.5;
    final double rightEdge = cx + roadWidth * 0.5;

    // Outer Paved Shoulder & Soft Drop Shadow
    final shoulderRect = Rect.fromCenter(
      center: Offset(cx, size.height * 0.5),
      width: roadWidth + 24.0,
      height: size.height,
    );
    canvas.drawRect(shoulderRect, Paint()..color = const Color(0xFF94A3B8));

    // Main Rich Asphalt Surface (Subtle Horizontal Gradient for Depth)
    final roadRect = Rect.fromCenter(
      center: Offset(cx, size.height * 0.5),
      width: roadWidth,
      height: size.height,
    );
    final asphaltPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF1E293B), Color(0xFF334155), Color(0xFF1E293B)],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(roadRect);
    canvas.drawRect(roadRect, asphaltPaint);

    // Crisp Metallic Highway Curbs + Solid White Edge Markings
    final curbPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 3.5;
    canvas.drawLine(Offset(leftEdge - 12, 0), Offset(leftEdge - 12, size.height), curbPaint);
    canvas.drawLine(Offset(rightEdge + 12, 0), Offset(rightEdge + 12, size.height), curbPaint);

    final edgeStripePaint = Paint()
      ..color = const Color(0xFFF8FAFC).withOpacity(0.85)
      ..strokeWidth = 2.5;
    canvas.drawLine(Offset(leftEdge + 6, 0), Offset(leftEdge + 6, size.height), edgeStripePaint);
    canvas.drawLine(Offset(rightEdge - 6, 0), Offset(rightEdge - 6, size.height), edgeStripePaint);

    // 3. Roadside Trees & Smart V2I RSU Communication Towers
    _drawRoadsideScenery(canvas, size, leftEdge - 12, rightEdge + 12, animPhase);

    // 4. Two-Way Yellow Center Highway Divider (Separates Opposite Directions)
    _drawMovingDashedLine(canvas, cx, size.height, animPhase);

    // 5. Two-Way Directional Lane Arrows:
    //    Left Lane = Oncoming Traffic (↓ DOWN), Right Lane = Host Traffic (↑ UP)
    _drawDirectionalArrows(canvas, cx - laneWidth * 0.5, size.height, animPhase,
        pointingDown: true);
    _drawDirectionalArrows(canvas, cx + laneWidth * 0.5, size.height, animPhase,
        pointingDown: false);

    // 6. Positions
    final playerPos = Offset(cx + trainedCarX, size.height * 0.55);

    // 7. Draw 360-Degree AI Perception Scanner from Host
    _drawAiPerceptionScanner(canvas, playerPos, testCarPos, cycle);

    // 8. Distance & Target Vector Line
    _drawTargetVectorLine(canvas, playerPos, testCarPos, testCarTrust);

    // 8. Draw Trained Solo Host Vehicle (Host) - Purple-Blue
    _drawHostCar(
      canvas: canvas,
      pos: playerPos,
      bodyColor: const Color(0xFF7C3AED),
      roofColor: const Color(0xFF4F46E5),
      label: 'Host',
      isBraking: isBraking,
      isDodging: isDodging,
      dodgeDirection: dodgeDirection,
      isSelected: activeControl == 'host',
      isBeingDragged: currentlyDragging == 'host',
    );

    // 9. Draw Challenger Test Vehicle
    if (testCarType == 'ambulance') {
      _drawAmbulance(
        canvas: canvas,
        pos: testCarPos,
        label: testCarLabel,
        isSelected: activeControl == 'challenger',
        isBeingDragged: currentlyDragging == 'challenger',
      );
    } else if (testCarType == 'police') {
      _drawPoliceCar(
        canvas: canvas,
        pos: testCarPos,
        label: testCarLabel,
        cycle: cycle,
      );
    } else if (testCarType == 'fire') {
      _drawFireTruck(
        canvas: canvas,
        pos: testCarPos,
        label: testCarLabel,
        cycle: cycle,
      );
    } else {
      _drawTestCar(
        canvas: canvas,
        pos: testCarPos,
        label: testCarLabel,
        trustScore: testCarTrust,
        isSelected: activeControl == 'challenger',
        isBeingDragged: currentlyDragging == 'challenger',
        type: testCarType,
      );
    }
  }

  // --- Dynamic AI Perception Scanner ---
  void _drawAiPerceptionScanner(
      Canvas canvas, Offset host, Offset target, double anim) {
    final radarPaint = Paint()
      ..color = const Color(0xFF7C3AED).withOpacity(0.08)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(host, 160.0, radarPaint);

    final pulseRadius = 60.0 + (anim * 100.0);
    final wavePaint = Paint()
      ..color = (testCarTrust < 40
              ? const Color(0xFFDC2626)
              : const Color(0xFF7C3AED))
          .withOpacity(((1.0 - anim) * 0.45).clamp(0.0, 1.0))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(host, pulseRadius, wavePaint);
  }

  // --- Target Telemetry Vector Line ---
  void _drawTargetVectorLine(
      Canvas canvas, Offset host, Offset target, double trust) {
    final color = trust >= 75
        ? const Color(0xFF059669)
        : (trust >= 40 ? const Color(0xFFEA580C) : const Color(0xFFDC2626));
    final linePaint = Paint()
      ..color = color.withOpacity(0.6)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    canvas.drawLine(host, target, linePaint);

    final mid =
        Offset((host.dx + target.dx) * 0.5, (host.dy + target.dy) * 0.5);
    final distMeters = (math.sqrt(math.pow(target.dx - host.dx, 2) +
                math.pow(target.dy - host.dy, 2)) /
            4.5)
        .clamp(2.0, 150.0);

    final tp = TextPainter(
      text: TextSpan(
        text: '${distMeters.toStringAsFixed(1)}m',
        style: GoogleFonts.outfit(
            color: color, fontSize: 10, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final bgRect = Rect.fromCenter(
        center: mid, width: tp.width + 12, height: tp.height + 6);
    canvas.drawRRect(RRect.fromRectAndRadius(bgRect, const Radius.circular(4)),
        Paint()..color = Colors.white);
    tp.paint(canvas, mid.translate(-tp.width * 0.5, -tp.height * 0.5));
  }

  // --- Host Car Painter ---
  void _drawHostCar({
    required Canvas canvas,
    required Offset pos,
    required Color bodyColor,
    required Color roofColor,
    required String label,
    required bool isBraking,
    required bool isDodging,
    required int dodgeDirection,
    required bool isSelected,
    required bool isBeingDragged,
  }) {
    const double w = 44.0;
    const double h = 70.0;

    // Selection / Touch Halo Ring
    if (isSelected || isBeingDragged) {
      canvas.drawCircle(
        pos,
        48.0,
        Paint()
          ..color = const Color(0xFF7C3AED).withOpacity(0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }

    // Drop Shadow
    canvas.drawOval(
      Rect.fromCenter(
          center: pos.translate(0, 5), width: w * 1.25, height: h * 0.95),
      Paint()..color = Colors.black26,
    );

    // Chassis
    final bodyRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: pos, width: w, height: h),
      const Radius.circular(8),
    );
    canvas.drawRRect(bodyRRect, Paint()..color = bodyColor);
    canvas.drawRRect(
      bodyRRect,
      Paint()
        ..color = isBraking ? const Color(0xFFDC2626) : Colors.white60
        ..style = PaintingStyle.stroke
        ..strokeWidth = isBraking ? 2.5 : 1.2,
    );

    // Roof & Glass
    final roofRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: pos, width: w * 0.68, height: h * 0.52),
      const Radius.circular(4),
    );
    canvas.drawRRect(roofRRect, Paint()..color = roofColor);

    // V2X Shark Antenna
    canvas.drawCircle(
        Offset(pos.dx, pos.dy + 8), 3.0, Paint()..color = Colors.white);

    // Headlights
    canvas.drawCircle(Offset(pos.dx - 13, pos.dy - (h * 0.42)), 3.5,
        Paint()..color = const Color(0xFFFEF08A));
    canvas.drawCircle(Offset(pos.dx + 13, pos.dy - (h * 0.42)), 3.5,
        Paint()..color = const Color(0xFFFEF08A));

    // Emergency Brake Lights
    if (isBraking) {
      final brakePaint = Paint()
        ..color = const Color(0xFFFF0000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawCircle(
          Offset(pos.dx - 14, pos.dy + (h * 0.42)), 6.0, brakePaint);
      canvas.drawCircle(
          Offset(pos.dx + 14, pos.dy + (h * 0.42)), 6.0, brakePaint);
    }

    // Turn Signal Indicators during Dodge
    if (isDodging) {
      final blinkX = dodgeDirection < 0 ? (pos.dx - 18) : (pos.dx + 18);
      canvas.drawCircle(
        Offset(blinkX, pos.dy - (h * 0.3)),
        6.0,
        Paint()
          ..color = const Color(0xFFF59E0B)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }

    // Badge
    _drawBadge(canvas, pos.translate(0, -h * 0.68), label, bodyColor);
  }

  // --- Challenger Test Vehicle Painter ---
  void _drawTestCar({
    required Canvas canvas,
    required Offset pos,
    required String label,
    required double trustScore,
    required bool isSelected,
    required bool isBeingDragged,
    required String type,
  }) {
    const double w = 42.0;
    const double h = 68.0;

    final color = trustScore >= 75
        ? const Color(0xFF059669)
        : (trustScore >= 40
            ? const Color(0xFFD97706)
            : const Color(0xFFDC2626));

    // Selection / Dragging Halo Ring
    if (isSelected || isBeingDragged) {
      canvas.drawCircle(
        pos,
        48.0,
        Paint()
          ..color = color.withOpacity(0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }

    // Drop Shadow
    canvas.drawOval(
      Rect.fromCenter(
          center: pos.translate(0, 5), width: w * 1.25, height: h * 0.95),
      Paint()..color = Colors.black26,
    );

    // Chassis
    final bodyRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: pos, width: w, height: h),
      const Radius.circular(8),
    );
    canvas.drawRRect(bodyRRect, Paint()..color = color);

    // Roof Glass
    final roofRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: pos, width: w * 0.68, height: h * 0.52),
      const Radius.circular(4),
    );
    canvas.drawRRect(roofRRect, Paint()..color = Colors.black87);

    // Tail / Head lights
    canvas.drawCircle(Offset(pos.dx - 13, pos.dy - (h * 0.42)), 3.5,
        Paint()..color = const Color(0xFFFEF08A));
    canvas.drawCircle(Offset(pos.dx + 13, pos.dy - (h * 0.42)), 3.5,
        Paint()..color = const Color(0xFFFEF08A));

    // Floating Badge (Short & Clean)
    _drawBadge(canvas, pos.translate(0, -h * 0.68), label, color);
  }

  // --- Ambulance Painter ---
  void _drawAmbulance({
    required Canvas canvas,
    required Offset pos,
    required String label,
    required bool isSelected,
    required bool isBeingDragged,
  }) {
    const double w = 48.0;
    const double h = 82.0;

    // Drop Shadow
    canvas.drawOval(
      Rect.fromCenter(
          center: pos.translate(0, 6), width: w * 1.25, height: h * 0.95),
      Paint()..color = Colors.black38,
    );

    // Body
    final bodyRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: pos, width: w, height: h),
      const Radius.circular(8),
    );
    canvas.drawRRect(bodyRRect, Paint()..color = Colors.white);
    canvas.drawRRect(
        bodyRRect,
        Paint()
          ..color = const Color(0xFFDC2626)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0);

    // Red Cross
    final crossPaint = Paint()..color = const Color(0xFFDC2626);
    canvas.drawRect(
        Rect.fromCenter(center: pos, width: 7, height: 24), crossPaint);
    canvas.drawRect(
        Rect.fromCenter(center: pos, width: 24, height: 7), crossPaint);

    // Siren
    canvas.drawCircle(
      Offset(pos.dx, pos.dy - 16),
      8.0,
      Paint()
        ..color = const Color(0xFF0284C7)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    _drawBadge(
        canvas, pos.translate(0, -h * 0.68), label, const Color(0xFFDC2626));
  }

  // --- Police Patrol Car Painter (Navy/White + Flashing Red/Blue Lightbar) ---
  void _drawPoliceCar({
    required Canvas canvas,
    required Offset pos,
    required String label,
    required double cycle,
  }) {
    const double w = 44.0;
    const double h = 74.0;

    // Drop Shadow
    canvas.drawOval(
      Rect.fromCenter(
          center: pos.translate(0, 5), width: w * 1.25, height: h * 0.95),
      Paint()..color = Colors.black38,
    );

    // Dark Navy Chassis
    final bodyRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: pos, width: w, height: h),
      const Radius.circular(8),
    );
    canvas.drawRRect(bodyRRect, Paint()..color = const Color(0xFF0F172A));
    canvas.drawRRect(
      bodyRRect,
      Paint()
        ..color = const Color(0xFF3B82F6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // White Police Center Stripe / Doors
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: pos, width: w - 6, height: h * 0.42),
        const Radius.circular(4),
      ),
      Paint()..color = Colors.white,
    );

    // Alternating Flashing Red/Blue Police Lightbar
    final flashToggle = ((cycle * 30).floor() % 2) == 0;
    canvas.drawCircle(
      Offset(pos.dx - 9, pos.dy - 6),
      6.5,
      Paint()
        ..color =
            flashToggle ? const Color(0xFFEF4444) : const Color(0xFF2563EB)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawCircle(
      Offset(pos.dx + 9, pos.dy - 6),
      6.5,
      Paint()
        ..color =
            flashToggle ? const Color(0xFF2563EB) : const Color(0xFFEF4444)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );

    // Headlights
    canvas.drawCircle(Offset(pos.dx - 13, pos.dy - (h * 0.42)), 3.5,
        Paint()..color = const Color(0xFFFEF08A));
    canvas.drawCircle(Offset(pos.dx + 13, pos.dy - (h * 0.42)), 3.5,
        Paint()..color = const Color(0xFFFEF08A));

    _drawBadge(
        canvas, pos.translate(0, -h * 0.68), label, const Color(0xFF1D4ED8));
  }

  // --- Fire Brigade Truck Painter ---
  void _drawFireTruck({
    required Canvas canvas,
    required Offset pos,
    required String label,
    required double cycle,
  }) {
    const double w = 50.0;
    const double h = 88.0;

    // Drop Shadow
    canvas.drawOval(
      Rect.fromCenter(
          center: pos.translate(0, 6), width: w * 1.25, height: h * 0.95),
      Paint()..color = Colors.black38,
    );

    // Bright Red Engine Body
    final bodyRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: pos, width: w, height: h),
      const Radius.circular(7),
    );
    canvas.drawRRect(bodyRRect, Paint()..color = const Color(0xFFDC2626));
    canvas.drawRRect(
      bodyRRect,
      Paint()
        ..color = const Color(0xFFFDE047)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // Metallic Ladder on Top
    final ladderPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 2.2;
    canvas.drawLine(
        Offset(pos.dx - 7, pos.dy - 14), Offset(pos.dx - 7, pos.dy + 34), ladderPaint);
    canvas.drawLine(
        Offset(pos.dx + 7, pos.dy - 14), Offset(pos.dx + 7, pos.dy + 34), ladderPaint);
    for (double y = -8; y <= 28; y += 9) {
      canvas.drawLine(
          Offset(pos.dx - 7, pos.dy + y), Offset(pos.dx + 7, pos.dy + y), ladderPaint);
    }

    // Flashing Amber/Red Emergency Beacon
    final pulse = ((cycle * 24).floor() % 2) == 0;
    canvas.drawCircle(
      Offset(pos.dx, pos.dy - 26),
      8.0,
      Paint()
        ..color = pulse ? const Color(0xFFFACC15) : const Color(0xFFEF4444)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    _drawBadge(
        canvas, pos.translate(0, -h * 0.66), label, const Color(0xFFB91C1C));
  }

  // --- Badge Helper ---
  void _drawBadge(Canvas canvas, Offset center, String text, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: GoogleFonts.outfit(
            color: color, fontSize: 10.0, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final pillRect = Rect.fromCenter(
        center: center, width: tp.width + 16, height: tp.height + 7);
    canvas.drawRRect(
        RRect.fromRectAndRadius(pillRect, const Radius.circular(6)),
        Paint()..color = Colors.white);
    canvas.drawRRect(
      RRect.fromRectAndRadius(pillRect, const Radius.circular(6)),
      Paint()
        ..color = color.withOpacity(0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    tp.paint(canvas, center.translate(-tp.width * 0.5, -tp.height * 0.5));
  }

  void _drawRoadsideScenery(
      Canvas canvas, Size size, double leftBoundary, double rightBoundary, double anim) {
    const double spacing = 180.0;
    final double offset = (anim * spacing * 3.0) % spacing;

    final treeOuter = Paint()..color = const Color(0xFF10B981).withOpacity(0.28);
    final treeInner = Paint()..color = const Color(0xFF059669).withOpacity(0.38);
    final rsuPolePaint = Paint()..color = const Color(0xFF475569);
    final rsuGlowPaint = Paint()
      ..color = const Color(0xFF38BDF8).withOpacity(0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);

    int idx = 0;
    for (double y = -spacing + offset; y < size.height + spacing; y += spacing) {
      // Left verge trees (if space exists)
      if (leftBoundary > 28) {
        final tx = math.max(18.0, leftBoundary - 28.0);
        canvas.drawCircle(Offset(tx, y), 16.0, treeOuter);
        canvas.drawCircle(Offset(tx - 2, y - 2), 9.5, treeInner);

        // Alternate RSU Smart V2I Node on left shoulder
        if (idx % 2 == 0) {
          final rsuPos = Offset(leftBoundary - 8.0, y + spacing * 0.5);
          canvas.drawCircle(rsuPos, 6.0, rsuGlowPaint);
          canvas.drawCircle(rsuPos, 3.5, rsuPolePaint);
        }
      }

      // Right verge trees (if space exists)
      if (size.width - rightBoundary > 28) {
        final tx = math.min(size.width - 18.0, rightBoundary + 28.0);
        canvas.drawCircle(Offset(tx, y + 60.0), 15.0, treeOuter);
        canvas.drawCircle(Offset(tx + 2, y + 58.0), 8.5, treeInner);

        // Alternate RSU Smart V2I Node on right shoulder
        if (idx % 2 == 1) {
          final rsuPos = Offset(rightBoundary + 8.0, y + spacing * 0.5);
          canvas.drawCircle(rsuPos, 6.0, rsuGlowPaint);
          canvas.drawCircle(rsuPos, 3.5, rsuPolePaint);
        }
      }
      idx++;
    }
  }

  void _drawMovingDashedLine(
      Canvas canvas, double x, double height, double anim) {
    final dashPaint = Paint()
      ..color = const Color(0xFFFACC15).withOpacity(0.90)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    const double dashLen = 28.0;
    const double gap = 22.0;
    final double offset = (anim * 250.0) % (dashLen + gap);

    // Parallel Two-Way Yellow Center Highway Lines
    for (double y = -dashLen + offset; y < height; y += (dashLen + gap)) {
      canvas.drawLine(Offset(x - 3.0, y), Offset(x - 3.0, y + dashLen), dashPaint);
      canvas.drawLine(Offset(x + 3.0, y), Offset(x + 3.0, y + dashLen), dashPaint);
    }
  }

  void _drawDirectionalArrows(
      Canvas canvas, double laneCx, double height, double anim,
      {required bool pointingDown}) {
    final arrowPaint = Paint()
      ..color = Colors.white.withOpacity(0.22)
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    const double spacing = 220.0;
    final double offset = (anim * spacing * 2.0) % spacing;

    for (double y = -spacing + offset; y < height + spacing; y += spacing) {
      if (pointingDown) {
        // Oncoming Traffic Arrow (Pointing DOWN ↓)
        final p = Path()
          ..moveTo(laneCx - 9, y + 11)
          ..lineTo(laneCx, y + 22)
          ..lineTo(laneCx + 9, y + 11);
        canvas.drawPath(p, arrowPaint);
        canvas.drawLine(Offset(laneCx, y), Offset(laneCx, y + 20), arrowPaint);
      } else {
        // Forward Traffic Arrow (Pointing UP ↑)
        final p = Path()
          ..moveTo(laneCx - 9, y + 11)
          ..lineTo(laneCx, y)
          ..lineTo(laneCx + 9, y + 11);
        canvas.drawPath(p, arrowPaint);
        canvas.drawLine(Offset(laneCx, y + 2), Offset(laneCx, y + 22), arrowPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _VanetInteractivePainter oldDelegate) => true;
}
