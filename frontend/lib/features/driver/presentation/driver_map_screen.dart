import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/utils/siren_audio.dart';
import 'package:vanet_mobile/features/simulation/models/simulation_models.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';
import 'package:vanet_mobile/features/simulation/widgets/city_map_painter.dart';
import 'package:vanet_mobile/features/simulation/widgets/incident_notification_popup.dart';

class DriverMapScreen extends ConsumerStatefulWidget {
  const DriverMapScreen({super.key});

  @override
  ConsumerState<DriverMapScreen> createState() => _DriverMapScreenState();
}

class _DriverMapScreenState extends ConsumerState<DriverMapScreen>
    with SingleTickerProviderStateMixin {
  // TRAFFIX Signature White & Warm-Orange Palette
  static const Color _bg = Color(0xFFF6F7F9);
  static const Color _card = Color(0xFFFFFFFF);
  static const Color _line = Color(0xFFE5E7EB);
  static const Color _tx = Color(0xFF101828);
  static const Color _tx2 = Color(0xFF5B6678);
  static const Color _tx3 = Color(0xFF8A94A6);
  static const Color _brand = Color(0xFFE45D3F); // Signature TRAFFIX Orange
  static const Color _brandBg = Color(0xFFFFF1ED);
  static const Color _brandBorder = Color(0xFFFAC6B8);
  static const Color _green = Color(0xFF12A05C);
  static const Color _greenBg = Color(0xFFE6F6EE);
  static const Color _amber = Color(0xFFD97706);
  static const Color _amberBg = Color(0xFFFDF1DE);
  static const Color _red = Color(0xFFDC3545);
  static const Color _redBg = Color(0xFFFDEAEC);
  static const Color _cyan = Color(0xFF0891B2);

  late AnimationController _pulseController;
  EmergencySirenAudio? _sirenAudio;
  bool _soundEnabled = false;
  final DraggableScrollableController _mobileSheetCtrl =
      DraggableScrollableController();
  int _requestedPanelTab = 0;
  double _gestureStartZoom = 1.0;
  Offset _lastFocalPoint = Offset.zero;

  EmergencySirenAudio get _siren => _sirenAudio ??= EmergencySirenAudio();

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  @override
  void dispose() {
    _sirenAudio?.dispose();
    _mobileSheetCtrl.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _syncSiren(SimulationState sim) {
    final policeActive = sim.policeReports.any((r) => r.status != 'RESOLVED');
    if (_soundEnabled && policeActive) {
      _siren.start(emergencyType: 'police');
    } else {
      _sirenAudio?.stop();
    }
  }

  String _fmtSimClock(double elapsedSeconds) {
    final total = elapsedSeconds.floor().clamp(0, 359999);
    final h = (total ~/ 3600).toString().padLeft(2, '0');
    final m = ((total % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String _fmtShortClock(double elapsedSeconds) {
    final total = elapsedSeconds.floor().clamp(0, 359999);
    final m = ((total % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _fmtCountdown(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _openMobileTab(int tabIndex) {
    setState(() => _requestedPanelTab = tabIndex);
    if (_mobileSheetCtrl.isAttached) {
      _mobileSheetCtrl.animateTo(
        0.78,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  SimVehicle? _hitTestVehicle(
    Offset localPos,
    Size canvasSize,
    SimulationState sim,
  ) {
    final focus = sim.followSelectedCar
        ? (sim.smoothCameraFocus ?? sim.selectedVehicle.position)
        : null;
    final tx = MapViewportTransform(
      canvasSize: canvasSize,
      map: sim.mapPreset,
      zoomLevel: sim.zoomLevel,
      focusWorldMeters: focus,
      panOffsetMeters: sim.panOffsetMeters,
    );
    SimVehicle? closest;
    double closestPx = 32.0;

    for (final v in sim.vehicles) {
      final vPx = tx.worldToScreen(v.position);
      final d = (vPx - localPos).distance;
      if (d < closestPx) {
        closestPx = d;
        closest = v;
      }
    }
    return closest;
  }

  @override
  Widget build(BuildContext context) {
    final sim = ref.watch(simulationProvider);
    final notifier = ref.read(simulationProvider.notifier);

    ref.listen<SimulationState>(simulationProvider, (prev, next) {
      final prevActive =
          prev?.policeReports.any((r) => r.status != 'RESOLVED') ?? false;
      final nextActive =
          next.policeReports.any((r) => r.status != 'RESOLVED');
      if (prevActive != nextActive ||
          next.policeReports.length != (prev?.policeReports.length ?? 0)) {
        _syncSiren(next);
      }
    });

    final isWide = MediaQuery.of(context).size.width >= 900;
    final hasActiveCrash = sim.vehicles.any((v) => v.isCrashed);
    final hasActiveAttack = sim.vehicles.any((v) => v.isAttacking);
    final connectedVehiclesCount =
        sim.vehicles.where((v) => v.connectedPeerIds.isNotEmpty).length;

    return Scaffold(
      backgroundColor: isWide ? _bg : _card,
      body: SafeArea(
        child: isWide
            ? _buildDesktopLayout(
                context,
                sim,
                notifier,
                hasActiveCrash: hasActiveCrash,
                hasActiveAttack: hasActiveAttack,
                connectedVehiclesCount: connectedVehiclesCount,
              )
            : _buildMobileLayout(
                context,
                sim,
                notifier,
                hasActiveCrash: hasActiveCrash,
                hasActiveAttack: hasActiveAttack,
                connectedVehiclesCount: connectedVehiclesCount,
              ),
      ),
    );
  }

  // ===========================================================================
  // DESKTOP LAYOUT (White & Orange TRAFFIX Dashboard)
  // ===========================================================================
  Widget _buildDesktopLayout(
    BuildContext context,
    SimulationState sim,
    SimulationNotifier notifier, {
    required bool hasActiveCrash,
    required bool hasActiveAttack,
    required int connectedVehiclesCount,
  }) {
    return Column(
      children: [
        _buildDesktopHeader(
          context,
          sim,
          notifier,
          connectedVehiclesCount: connectedVehiclesCount,
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            child: Row(
              children: [
                Expanded(
                  child: _buildMapCard(
                    sim,
                    notifier,
                    isMobile: false,
                    hasActiveCrash: hasActiveCrash,
                    hasActiveAttack: hasActiveAttack,
                  ),
                ),
                const SizedBox(width: 14),
                const SizedBox(
                  width: 390,
                  child: IncidentNotificationPopup(),
                ),
              ],
            ),
          ),
        ),
        _buildKpiFooter(sim, notifier),
      ],
    );
  }

  // ===========================================================================
  // MOBILE MAP-FIRST LAYOUT (Inspired by TRAFFIX Mobile Mockup — White & Orange!)
  // ===========================================================================
  Widget _buildMobileLayout(
    BuildContext context,
    SimulationState sim,
    SimulationNotifier notifier, {
    required bool hasActiveCrash,
    required bool hasActiveAttack,
    required int connectedVehiclesCount,
  }) {
    return Column(
      children: [
        // 1. Ultra-Clean Mobile Header: [←] Intersection   V2V N   [···]
        Container(
          decoration: const BoxDecoration(
            color: _card,
            border: Border(bottom: BorderSide(color: _line)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              if (Navigator.of(context).canPop())
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.arrow_back_rounded,
                      size: 20, color: _tx),
                  onPressed: () => Navigator.of(context).pop(),
                )
              else
                const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Intersection',
                      style: GoogleFonts.outfit(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: _tx,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      'TRAFFIX · ${sim.nsSignalGreen ? "N→S Green" : "E→W Green"}',
                      style: GoogleFonts.outfit(
                        fontSize: 10.8,
                        fontWeight: FontWeight.w600,
                        color: _brand,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              // Live green V2V connected count badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: _greenBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'V2V $connectedVehiclesCount',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _green,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              // Clean "···" button opening the Simulation bottom sheet menu
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Simulation menu',
                icon: const Icon(Icons.more_horiz_rounded,
                    size: 22, color: _tx),
                onPressed: () => _showMobileSimulationMenu(context, notifier),
              ),
            ],
          ),
        ),

        // 2. Full-Height Map-First Canvas + Clean Pull-Up Summary / Messages / Vehicles Sheet
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: _buildMapCard(
                  sim,
                  notifier,
                  isMobile: true,
                  hasActiveCrash: hasActiveCrash,
                  hasActiveAttack: hasActiveAttack,
                ),
              ),
              DraggableScrollableSheet(
                controller: _mobileSheetCtrl,
                initialChildSize: 0.36,
                minChildSize: 0.28,
                maxChildSize: 0.88,
                snap: true,
                snapSizes: const [0.28, 0.36, 0.78, 0.88],
                builder: (context, scrollController) {
                  return Container(
                    decoration: BoxDecoration(
                      color: _card,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(22),
                      ),
                      border: Border.all(color: _line),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF101828).withOpacity(0.10),
                          blurRadius: 16,
                          offset: const Offset(0, -4),
                        ),
                      ],
                    ),
                    child: LayoutBuilder(
                      builder: (context, sheetConstraints) {
                        final headerScroll = SingleChildScrollView(
                          controller: scrollController,
                          physics: const ClampingScrollPhysics(),
                          child: _buildMobileSummaryHeader(sim),
                        );
                        if (sheetConstraints.maxHeight < 230) {
                          return headerScroll;
                        }
                        return Column(
                          children: [
                            // Draggable Summary Header (Risk + TTC/Timer + 3 KPIs + Messages/Vehicles buttons)
                            headerScroll,
                            // Expanded 3-tab Messages / Vehicles / Logs view when pulled up
                            Expanded(
                              child: IncidentNotificationPopup(
                                key: ValueKey('mob_panel_$_requestedPanelTab'),
                                initialTabIndex: _requestedPanelTab,
                                compactMobileMode: true,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Mobile Bottom Sheet Summary Card matching Page 1 of the mobile mockup (in White & Orange!)
  Widget _buildMobileSummaryHeader(SimulationState sim) {
    final popup = sim.incidentPopup;
    final bool activeCrash =
        sim.accidentReports.isNotEmpty && popup?.roadCleared != true;

    // Determine highest active risk link for the headline
    ActiveV2VLink? topRiskLink;
    for (final l in sim.activeLinks) {
      if (l.riskLevel == SafetyRiskStatus.critical) {
        topRiskLink = l;
        break;
      }
      if (l.riskLevel == SafetyRiskStatus.warning &&
          (topRiskLink == null ||
              topRiskLink.riskLevel != SafetyRiskStatus.warning)) {
        topRiskLink = l;
      } else if (l.riskLevel == SafetyRiskStatus.caution && topRiskLink == null) {
        topRiskLink = l;
      }
    }

    final String riskTitle;
    final String riskSubtitle;
    final String rightBigValue;
    final String rightSubLabel;
    final Color accentColor;
    final IconData riskIcon;

    if (activeCrash) {
      riskTitle = 'Road blocked';
      riskSubtitle = 'Police & Rescue 1122 dispatched';
      rightBigValue = _fmtCountdown(popup?.blockageRemainingSeconds ?? 300);
      rightSubLabel = 'Blockage timer';
      accentColor = _red;
      riskIcon = Icons.car_crash_rounded;
    } else if (topRiskLink != null &&
        topRiskLink.riskLevel == SafetyRiskStatus.critical) {
      riskTitle = 'High risk';
      riskSubtitle = '${topRiskLink.fromId} and ${topRiskLink.toId}';
      rightBigValue = topRiskLink.ttcSeconds != null
          ? '${topRiskLink.ttcSeconds!.toStringAsFixed(1)}s'
          : 'STOP';
      rightSubLabel = 'Time to collision';
      accentColor = _red;
      riskIcon = Icons.warning_rounded;
    } else if (topRiskLink != null &&
        topRiskLink.riskLevel == SafetyRiskStatus.warning) {
      riskTitle = 'Medium risk';
      riskSubtitle = '${topRiskLink.fromId} and ${topRiskLink.toId}';
      rightBigValue = topRiskLink.ttcSeconds != null
          ? '${topRiskLink.ttcSeconds!.toStringAsFixed(1)}s'
          : 'SLOW';
      rightSubLabel = 'Time to collision';
      accentColor = _brand;
      riskIcon = Icons.change_history_rounded;
    } else if (popup?.roadCleared == true) {
      riskTitle = 'Road cleared';
      riskSubtitle = 'Normal traffic resumed';
      rightBigValue = sim.nsSignalGreen ? 'N→S' : 'E→W';
      rightSubLabel = 'Green signal';
      accentColor = _green;
      riskIcon = Icons.check_circle_rounded;
    } else {
      riskTitle = 'Safe traffic';
      riskSubtitle = 'V2V radius ${sim.v2vRadiusMeters.round()}m active';
      rightBigValue = sim.nsSignalGreen ? 'N→S' : 'E→W';
      rightSubLabel = 'Green signal';
      accentColor = _green;
      riskIcon = Icons.verified_rounded;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        children: [
          // Drag handle
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: _line,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 10),

          // Row 1: Risk Title + Pair (Left) | TTC / Timer (Right)
          Row(
            children: [
              Icon(riskIcon, size: 18, color: accentColor),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      riskTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _tx,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      riskSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        color: _tx2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    rightBigValue,
                    style: GoogleFonts.outfit(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: accentColor,
                      height: 1.1,
                    ),
                  ),
                  Text(
                    rightSubLabel,
                    style: GoogleFonts.outfit(
                      fontSize: 10.5,
                      color: _tx3,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Row 2: 3 Clean Centered Metrics (Vehicles · V2V links · Time)
          Row(
            children: [
              Expanded(
                child: _mobileMetric('${sim.vehicles.length}', 'Vehicles'),
              ),
              Expanded(
                child: _mobileMetric('${sim.activeLinks.length}', 'V2V links'),
              ),
              Expanded(
                child: _mobileMetric(
                    _fmtShortClock(sim.simulationElapsedSec), 'Time'),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Row 3: Quick Pill Switchers (Messages | Vehicles) — tap pulls up sheet!
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: _bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _line),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _mobilePillBtn(
                    label: 'Messages',
                    active: _requestedPanelTab == 0,
                    onTap: () => _openMobileTab(0),
                  ),
                ),
                Expanded(
                  child: _mobilePillBtn(
                    label: 'Vehicles',
                    active: _requestedPanelTab == 1,
                    onTap: () => _openMobileTab(1),
                  ),
                ),
                Expanded(
                  child: _mobilePillBtn(
                    label: 'Logs',
                    active: _requestedPanelTab == 2,
                    onTap: () => _openMobileTab(2),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Row 4: Clean Single-Line Status Footnote
          Align(
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  activeCrash
                      ? Icons.warning_amber_rounded
                      : Icons.check_rounded,
                  size: 14,
                  color: activeCrash ? _red : _green,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    activeCrash
                        ? 'Accident active · Emergency units en route'
                        : (sim.preventedAccidentsCount > 0
                            ? 'Accident prevented (${sim.preventedAccidentsCount})'
                            : (popup?.roadCleared == true
                                ? 'Accident cleared · Normal traffic'
                                : 'Safe traffic flow · Pull up for details')),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 11.8,
                      fontWeight: FontWeight.w600,
                      color: activeCrash ? _red : _green,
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

  Widget _mobileMetric(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: _tx,
            height: 1.15,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 11,
            color: _tx3,
          ),
        ),
      ],
    );
  }

  Widget _mobilePillBtn({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? _card : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: active ? _brand : _tx2,
          ),
        ),
      ),
    );
  }

  /// Mobile "···" Bottom Sheet Menu matching Page 2 Screen #4 (White & Orange!)
  void _showMobileSimulationMenu(
    BuildContext context,
    SimulationNotifier notifier,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return Consumer(
          builder: (context, ref, _) {
            final sim = ref.watch(simulationProvider);
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: _line,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Simulation',
                      style: GoogleFonts.outfit(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: _tx,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _sheetActionRow(
                      icon: Icons.shield_outlined,
                      title: 'Accident Prevention Mode',
                      trailing: sim.v2vPreventionMode ? 'Active' : 'Start',
                      trailingColor: sim.v2vPreventionMode ? _brand : _tx2,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        notifier.runV2VAccidentPreventionScenario();
                      },
                    ),
                    _sheetActionRow(
                      icon: Icons.emergency_outlined,
                      title: 'Accident & Emergency Mode',
                      trailing: !sim.v2vPreventionMode ? 'Active' : 'Start',
                      trailingColor: !sim.v2vPreventionMode ? _brand : _tx2,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        notifier.runSmartTrafficAccidentScenario();
                      },
                    ),
                    _sheetActionRow(
                      icon: Icons.adjust_rounded,
                      title: 'V2V radius',
                      trailing: '${sim.v2vRadiusMeters.round()} m ›',
                      trailingColor: _tx2,
                      onTap: notifier.cycleV2VRadius,
                    ),
                    _sheetActionRow(
                      icon: Icons.dehaze_rounded,
                      title: 'Scenarios',
                      trailing: '›',
                      trailingColor: _tx3,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        _showMobileScenariosSheet(context, notifier);
                      },
                    ),
                    _sheetActionRow(
                      icon: Icons.settings_outlined,
                      title: 'More settings',
                      trailing: '›',
                      trailingColor: _tx3,
                      showDivider: false,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        _showMobileMoreSettingsSheet(context, notifier);
                      },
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

  void _showMobileScenariosSheet(
    BuildContext context,
    SimulationNotifier notifier,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        final items = const [
          ('smart_traffic_accident', 'Accident & Emergency Mode (10-Step)'),
          ('v2v_prevention', 'Accident Prevention Mode (Dynamic V2V)'),
          ('normal', 'Calm Smart Traffic Corridor'),
          ('rear_speedup', 'Rear-Risk Autonomous Speed-Up'),
          ('fake_roamer', 'Fake-Msg Roamer + Police Dispatch'),
          ('verified_ambulance', 'Verified Ambulance Green Corridor'),
          ('fake_emergency_reject', 'Fake Emergency Siren Rejection'),
        ];
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Demo Scenarios',
                  style: GoogleFonts.outfit(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _tx,
                  ),
                ),
                const SizedBox(height: 8),
                ...items.map(
                  (it) => _sheetActionRow(
                    icon: Icons.auto_awesome_rounded,
                    title: it.$2,
                    trailing: 'Run',
                    trailingColor: _brand,
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      notifier.runDemoScenario(it.$1);
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMobileMoreSettingsSheet(
    BuildContext context,
    SimulationNotifier notifier,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return Consumer(
          builder: (context, ref, _) {
            final sim = ref.watch(simulationProvider);
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'More settings',
                      style: GoogleFonts.outfit(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: _tx,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _sheetActionRow(
                      icon: sim.isRunning
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      title: sim.isRunning
                          ? 'Pause simulation'
                          : 'Resume simulation',
                      trailing: sim.isRunning ? 'Running' : 'Paused',
                      trailingColor: _brand,
                      onTap: notifier.togglePlayPause,
                    ),
                    _sheetActionRow(
                      icon: Icons.refresh_rounded,
                      title: 'Reset simulation',
                      trailing: 'Reset',
                      trailingColor: _tx2,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        notifier.resetSimulation();
                      },
                    ),
                    _sheetActionRow(
                      icon: Icons.hub_rounded,
                      title: 'V2V network lines',
                      trailing: sim.showV2VNetwork ? 'ON' : 'OFF',
                      trailingColor: sim.showV2VNetwork ? _green : _tx3,
                      onTap: notifier.toggleV2VNetwork,
                    ),
                    _sheetActionRow(
                      icon: Icons.wb_sunny_outlined,
                      title: 'Map style',
                      trailing: sim.isNightMode ? 'Dark' : 'Light',
                      trailingColor: _brand,
                      onTap: notifier.toggleNightMode,
                    ),
                    _sheetActionRow(
                      icon: Icons.speed_rounded,
                      title: 'Playback speed',
                      trailing: '${sim.playbackSpeed}×',
                      trailingColor: _brand,
                      onTap: notifier.cyclePlaybackSpeed,
                    ),
                    _sheetActionRow(
                      icon: Icons.local_police_outlined,
                      title: 'Police Command Dashboard',
                      trailing: 'Open ›',
                      trailingColor: _brand,
                      showDivider: false,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        context.push('/police-command');
                      },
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

  Widget _sheetActionRow({
    required IconData icon,
    required String title,
    required String trailing,
    required Color trailingColor,
    required VoidCallback onTap,
    bool showDivider = true,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: showDivider
              ? const Border(bottom: BorderSide(color: _line))
              : null,
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: _tx),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.outfit(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: _tx,
                ),
              ),
            ),
            Text(
              trailing,
              style: GoogleFonts.outfit(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: trailingColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // DESKTOP SINGLE-ROW HEADER BAR (White & Orange TRAFFIX Theme)
  // ===========================================================================
  Widget _buildDesktopHeader(
    BuildContext context,
    SimulationState sim,
    SimulationNotifier notifier, {
    required int connectedVehiclesCount,
  }) {
    final popup = sim.incidentPopup;
    final bool isAccidentBlocked =
        sim.accidentReports.isNotEmpty && popup?.roadCleared != true;
    final bool isPreventionActive = sim.v2vPreventionMode;

    return Container(
      decoration: const BoxDecoration(
        color: _card,
        border: Border(bottom: BorderSide(color: _line)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Row(
        children: [
          if (Navigator.of(context).canPop()) ...[
            _squareIconBtn(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Back',
              onTap: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: 10),
          ],
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'TRAFFIX',
                style: GoogleFonts.outfit(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                  color: _brand,
                  height: 1.05,
                ),
              ),
              Text(
                'Smart traffic and accident management',
                style: GoogleFonts.outfit(
                  fontSize: 11,
                  color: _tx3,
                  height: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),

          // Moved V2V Network Header + Active Mode Switcher (replaces High risk & signal pills)
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // V2V Network Active Status Header (moved from map top-left)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isAccidentBlocked ? _redBg : _greenBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: (isAccidentBlocked ? _red : _green)
                            .withOpacity(0.28),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isAccidentBlocked
                              ? Icons.car_crash_rounded
                              : Icons.wifi_tethering_rounded,
                          size: 15,
                          color: isAccidentBlocked ? _red : _green,
                        ),
                        const SizedBox(width: 7),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isAccidentBlocked
                                  ? 'Road blocked · ${_fmtCountdown(popup?.blockageRemainingSeconds ?? 300)}'
                                  : (sim.showV2VNetwork
                                      ? 'V2V network active'
                                      : 'Traffic monitor active'),
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: isAccidentBlocked ? _red : _tx,
                                height: 1.1,
                              ),
                            ),
                            Text(
                              isAccidentBlocked
                                  ? 'Police & Rescue 1122 responding'
                                  : (sim.signalPreemptedBy != null
                                      ? '$connectedVehiclesCount connected · Green wave'
                                      : '$connectedVehiclesCount vehicles connected'),
                              style: GoogleFonts.outfit(
                                fontSize: 10.5,
                                color: _tx2,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Mode Selector: Accident Prevention Mode vs Accident & Emergency Mode
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: _bg,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: _line),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _headerModeButton(
                          icon: Icons.shield_outlined,
                          label: 'Accident Prevention Mode',
                          active: isPreventionActive,
                          onTap: notifier.runV2VAccidentPreventionScenario,
                        ),
                        const SizedBox(width: 4),
                        _headerModeButton(
                          icon: Icons.emergency_outlined,
                          label: 'Accident & Emergency Mode',
                          active: !isPreventionActive,
                          onTap: notifier.runSmartTrafficAccidentScenario,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(width: 10),
          _squareIconBtn(
            icon: sim.isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
            tooltip: sim.isRunning ? 'Pause simulation' : 'Resume simulation',
            onTap: notifier.togglePlayPause,
          ),
          const SizedBox(width: 6),
          _squareIconBtn(
            icon: Icons.refresh_rounded,
            tooltip: 'Reset simulation',
            onTap: notifier.resetSimulation,
          ),
          const SizedBox(width: 8),
          _buildDesktopSimulationMenu(context, sim, notifier),
        ],
      ),
    );
  }

  Widget _headerModeButton({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: active ? _brand : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: _brand.withOpacity(0.24),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: active ? Colors.white : _tx2,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 12,
                fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                color: active ? Colors.white : _tx2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopSimulationMenu(
    BuildContext context,
    SimulationState sim,
    SimulationNotifier notifier,
  ) {
    return PopupMenuButton<String>(
      offset: const Offset(0, 42),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: _line),
      ),
      onSelected: (value) {
        switch (value) {
          case 'demo_smart_traffic':
            notifier.runSmartTrafficAccidentScenario();
            break;
          case 'demo_v2v_prevent':
            notifier.runV2VAccidentPreventionScenario();
            break;
          case 'demo_calm':
            notifier.runDemoScenario('normal');
            break;
          case 'demo_rear':
            notifier.runDemoScenario('rear_speedup');
            break;
          case 'demo_roamer':
            notifier.runDemoScenario('fake_roamer');
            break;
          case 'demo_amb':
            notifier.runDemoScenario('verified_ambulance');
            break;
          case 'demo_fake_siren':
            notifier.runDemoScenario('fake_emergency_reject');
            break;
          case 'cycle_radius':
            notifier.cycleV2VRadius();
            break;
          case 'toggle_v2v_net':
            notifier.toggleV2VNetwork();
            break;
          case 'toggle_rings':
            notifier.toggleShowAllRings();
            break;
          case 'toggle_auto_speed':
            notifier.toggleAutonomousSpeedControl();
            break;
          case 'toggle_clear_road':
            notifier.toggleCleanRoadView();
            break;
          case 'toggle_theme':
            notifier.toggleNightMode();
            break;
          case 'cycle_speed':
            notifier.cyclePlaybackSpeed();
            break;
          case 'toggle_siren':
            setState(() => _soundEnabled = !_soundEnabled);
            _syncSiren(sim);
            break;
          case 'add_car':
            notifier.addVehicle(role: 'autonomous');
            break;
          case 'police_cmd':
            context.push('/police-command');
            break;
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'demo_smart_traffic',
          child: Text('1. Accident & Emergency Mode (10-Step)'),
        ),
        const PopupMenuItem(
          value: 'demo_v2v_prevent',
          child: Text('2. Accident Prevention Mode (Dynamic V2V)'),
        ),
        const PopupMenuItem(
          value: 'demo_calm',
          child: Text('3. Calm Smart Traffic Corridor'),
        ),
        const PopupMenuItem(
          value: 'demo_rear',
          child: Text('4. Rear-Risk Autonomous Speed-Up'),
        ),
        const PopupMenuItem(
          value: 'demo_roamer',
          child: Text('5. Fake-Msg Roamer + Police Dispatch'),
        ),
        const PopupMenuItem(
          value: 'demo_amb',
          child: Text('6. Verified Ambulance Green Corridor'),
        ),
        const PopupMenuItem(
          value: 'demo_fake_siren',
          child: Text('7. Fake Emergency Siren Rejection'),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'cycle_radius',
          child: Text(
              'V2V Radius: ${sim.v2vRadiusMeters.round()}m (35/50/75/100m)'),
        ),
        PopupMenuItem(
          value: 'toggle_v2v_net',
          child: Text(
              'V2V Network Lines: ${sim.showV2VNetwork ? "ON" : "OFF"}'),
        ),
        PopupMenuItem(
          value: 'toggle_rings',
          child: Text(
              'V2V Radius Circles: ${sim.showAllV2VRings ? "All vehicles" : "Selected only"}'),
        ),
        PopupMenuItem(
          value: 'toggle_auto_speed',
          child: Text(
              'Autonomous Braking: ${sim.autonomousSpeedControl ? "ON" : "OFF"}'),
        ),
        PopupMenuItem(
          value: 'toggle_clear_road',
          child: Text('Clear Road View: ${sim.cleanRoadView ? "ON" : "OFF"}'),
        ),
        PopupMenuItem(
          value: 'toggle_theme',
          child: Text('Map Style: ${sim.isNightMode ? "Dark" : "Light"}'),
        ),
        PopupMenuItem(
          value: 'cycle_speed',
          child: Text('Playback Speed: ${sim.playbackSpeed}×'),
        ),
        PopupMenuItem(
          value: 'toggle_siren',
          child: Text('Police Siren Audio: ${_soundEnabled ? "ON" : "OFF"}'),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'add_car',
          child: Text('+ Add Autonomous Vehicle'),
        ),
        const PopupMenuItem(
          value: 'police_cmd',
          child: Text('Open Police Command Dashboard'),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: _brand,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Simulation',
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.keyboard_arrow_down_rounded,
                size: 16, color: Colors.white),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // MAP CANVAS CARD (Clean, Unobstructed Road View with Camera Controls Only)
  // ===========================================================================
  Widget _buildMapCard(
    SimulationState sim,
    SimulationNotifier notifier, {
    required bool isMobile,
    required bool hasActiveCrash,
    required bool hasActiveAttack,
  }) {
    final night = sim.isNightMode;

    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(isMobile ? 0 : 14),
        border: isMobile
            ? null
            : Border.all(
                color: hasActiveCrash
                    ? _red.withOpacity(0.55)
                    : (hasActiveAttack ? _amber.withOpacity(0.55) : _line),
                width: hasActiveCrash ? 1.5 : 1.0,
              ),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final canvasSize = Size(constraints.maxWidth, constraints.maxHeight);
          final focus = sim.followSelectedCar
              ? (sim.smoothCameraFocus ?? sim.selectedVehicle.position)
              : null;

          return Stack(
            children: [
              Listener(
                onPointerSignal: (event) {
                  if (event is PointerScrollEvent) {
                    // Mouse wheel / trackpad zoom on desktop & web
                    final zoomStep = event.scrollDelta.dy < 0 ? 0.18 : -0.18;
                    notifier.setZoomLevel(sim.zoomLevel + zoomStep);
                  }
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) {
                    final hit =
                        _hitTestVehicle(details.localPosition, canvasSize, sim);
                    if (hit != null) {
                      notifier.selectVehicle(hit.id);
                    }
                  },
                  onDoubleTap: () {
                    if (sim.zoomLevel > 1.35) {
                      notifier.resetCamera();
                    } else {
                      notifier.setZoomLevel(2.0);
                    }
                  },
                  onScaleStart: (details) {
                    _gestureStartZoom = sim.zoomLevel;
                    _lastFocalPoint = details.localFocalPoint;
                  },
                  onScaleUpdate: (details) {
                    double activeZoom = sim.zoomLevel;
                    if (details.pointerCount >= 2 ||
                        (details.scale - 1.0).abs() > 0.01) {
                      activeZoom = (_gestureStartZoom * details.scale)
                          .clamp(1.0, 3.0)
                          .toDouble();
                      notifier.setZoomLevel(activeZoom);
                    }
                    final delta = details.localFocalPoint - _lastFocalPoint;
                    _lastFocalPoint = details.localFocalPoint;
                    if (activeZoom > 1.02 && delta.distanceSquared > 0.25) {
                      final tx = MapViewportTransform(
                        canvasSize: canvasSize,
                        map: sim.mapPreset,
                        zoomLevel: activeZoom,
                        focusWorldMeters: focus,
                        panOffsetMeters: sim.panOffsetMeters,
                      );
                      notifier.panCameraBy(tx.screenDeltaToWorldDelta(delta));
                    }
                  },
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RepaintBoundary(
                        child: CustomPaint(
                          size: canvasSize,
                          painter: StaticSahiwalMapPainter(
                            map: sim.mapPreset,
                            isNightMode: night,
                            zoomLevel: sim.zoomLevel,
                            focusWorldMeters: focus,
                            panOffsetMeters: sim.panOffsetMeters,
                            showMapLabels:
                                sim.showMapLabels && !sim.cleanRoadView,
                          ),
                        ),
                      ),
                      RepaintBoundary(
                        child: AnimatedBuilder(
                          animation: _pulseController,
                          builder: (context, _) {
                            return CustomPaint(
                              size: canvasSize,
                              painter: DynamicVanetOverlayPainter(
                                sim: sim,
                                pulsePhase: _pulseController.value,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Compact Camera Controls (Top-Right)
              Positioned(
                right: 10,
                top: 10,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.95),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: _line),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF101828).withOpacity(0.08),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _mapMiniBtn(
                        icon: sim.zoomLevel > 1.05 || sim.followSelectedCar
                            ? Icons.fit_screen_rounded
                            : Icons.my_location_rounded,
                        tooltip: sim.zoomLevel > 1.05 || sim.followSelectedCar
                            ? 'Reset camera'
                            : 'Follow selected vehicle',
                        active: sim.followSelectedCar,
                        onTap: () {
                          if (sim.zoomLevel > 1.05 || sim.followSelectedCar) {
                            notifier.resetCamera();
                          } else {
                            notifier.toggleFollowCar();
                          }
                        },
                      ),
                      const SizedBox(width: 4),
                      _mapMiniBtn(
                        icon: Icons.add_rounded,
                        tooltip: 'Zoom in',
                        onTap: notifier.zoomIn,
                      ),
                      const SizedBox(width: 4),
                      _mapMiniBtn(
                        icon: Icons.remove_rounded,
                        tooltip: 'Zoom out',
                        onTap: notifier.zoomOut,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ===========================================================================
  // DESKTOP KPI FOOTER BAR (White & Orange Theme + Interactive Radius KPI)
  // ===========================================================================
  Widget _buildKpiFooter(SimulationState sim, SimulationNotifier notifier) {
    final popup = sim.incidentPopup;
    final bool activeCrash =
        sim.accidentReports.isNotEmpty && popup?.roadCleared != true;
    final bool hasHigh = sim.vehicles
        .any((v) => !v.isCrashed && v.riskStatus == SafetyRiskStatus.critical);
    final bool hasMed = sim.vehicles
        .any((v) => !v.isCrashed && v.riskStatus == SafetyRiskStatus.warning);
    final bool hasLow = sim.vehicles
        .any((v) => !v.isCrashed && v.riskStatus == SafetyRiskStatus.caution);

    final String riskText = activeCrash || hasHigh
        ? 'High'
        : (hasMed ? 'Medium' : (hasLow ? 'Low' : 'Safe'));
    final Color riskColor = activeCrash || hasHigh
        ? _red
        : (hasMed ? _brand : (hasLow ? _amber : _green));
    final Color riskBg = activeCrash || hasHigh
        ? _redBg
        : (hasMed ? _brandBg : (hasLow ? _amberBg : _greenBg));

    final String bannerText;
    final Color bannerBg;
    final Color bannerBorder;
    final Color bannerFg;
    final IconData bannerIcon;

    if (activeCrash) {
      bannerText =
          'Accident detected · Road blocked (${_fmtCountdown(popup?.blockageRemainingSeconds ?? 300)})';
      bannerBg = _redBg;
      bannerBorder = _red.withOpacity(0.35);
      bannerFg = const Color(0xFF991B1B);
      bannerIcon = Icons.warning_amber_rounded;
    } else if (popup?.roadCleared == true) {
      bannerText = 'Accident cleared · Normal traffic flow resumed';
      bannerBg = _greenBg;
      bannerBorder = _green.withOpacity(0.35);
      bannerFg = const Color(0xFF065F46);
      bannerIcon = Icons.check_circle_rounded;
    } else if (sim.preventedAccidentsCount > 0) {
      bannerText =
          'Accident prevented (${sim.preventedAccidentsCount}) · Safe traffic flow maintained';
      bannerBg = _brandBg;
      bannerBorder = _brandBorder;
      bannerFg = const Color(0xFF9A3412);
      bannerIcon = Icons.verified_rounded;
    } else {
      bannerText = 'Safe traffic flow · Autonomous V2V monitoring active';
      bannerBg = _greenBg;
      bannerBorder = _green.withOpacity(0.35);
      bannerFg = const Color(0xFF065F46);
      bannerIcon = Icons.check_circle_outline_rounded;
    }

    return Container(
      decoration: const BoxDecoration(
        color: _card,
        border: Border(top: BorderSide(color: _line)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _kpiTile(
                    icon: Icons.directions_car_rounded,
                    iconBg: _brandBg,
                    iconColor: _brand,
                    label: 'Total vehicles',
                    value: '${sim.vehicles.length}',
                  ),
                  const SizedBox(width: 18),
                  _kpiTile(
                    icon: Icons.compare_arrows_rounded,
                    iconBg: const Color(0xFFE7F7FB),
                    iconColor: _cyan,
                    label: 'V2V connections',
                    value: '${sim.activeLinks.length}',
                  ),
                  const SizedBox(width: 18),
                  _kpiTile(
                    icon: Icons.warning_amber_rounded,
                    iconBg: riskBg,
                    iconColor: riskColor,
                    label: 'Collision risk',
                    value: riskText,
                    valueColor: riskColor,
                  ),
                  const SizedBox(width: 18),
                  _kpiTile(
                    icon: Icons.schedule_rounded,
                    iconBg: _bg,
                    iconColor: _tx2,
                    label: 'Simulation time',
                    value: _fmtSimClock(sim.simulationElapsedSec),
                  ),
                  const SizedBox(width: 18),
                  Tooltip(
                    message: 'Click to change V2V radius (35 / 50 / 75 / 100m)',
                    child: InkWell(
                      onTap: notifier.cycleV2VRadius,
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        child: _kpiTile(
                          icon: Icons.adjust_rounded,
                          iconBg: _brandBg,
                          iconColor: _brand,
                          label: 'V2V radius',
                          value: '${sim.v2vRadiusMeters.round()}m',
                          valueColor: _brand,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            flex: 2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: bannerBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: bannerBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(bannerIcon, size: 16, color: bannerFg),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      bannerText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: bannerFg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kpiTile({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: iconColor),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: GoogleFonts.outfit(fontSize: 11.5, color: _tx3),
            ),
            Text(
              value,
              style: GoogleFonts.outfit(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: valueColor ?? _tx,
                height: 1.1,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _squareIconBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _line),
          ),
          child: Icon(icon, size: 18, color: _tx),
        ),
      ),
    );
  }

  Widget _mapMiniBtn({
    required IconData icon,
    required String tooltip,
    bool active = false,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: active ? _brand : _card,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: active ? _brand : _line),
          ),
          child: Icon(icon, size: 15, color: active ? Colors.white : _tx),
        ),
      ),
    );
  }
}
