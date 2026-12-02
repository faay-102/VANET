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
  late AnimationController _pulseController;
  EmergencySirenAudio? _sirenAudio;
  bool _soundEnabled = false;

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
    _pulseController.dispose();
    super.dispose();
  }

  void _syncSiren(SimulationState sim) {
    final policeActive =
        sim.policeReports.any((r) => r.status != 'RESOLVED');
    if (_soundEnabled && policeActive) {
      _siren.start(emergencyType: 'police');
    } else {
      _siren.stop();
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
      final prevCount = prev?.policeReports.length ?? 0;
      if (next.policeReports.length > prevCount ||
          next.policeReports.every((r) => r.status == 'RESOLVED')) {
        _syncSiren(next);
      }
    });

    final isWide = MediaQuery.of(context).size.width >= 900;
    final hasActiveCrash = sim.vehicles.any((v) => v.isCrashed);
    final hasActiveAttack = sim.vehicles.any((v) => v.isAttacking);
    final activePoliceCount =
        sim.policeReports.where((r) => r.status != 'RESOLVED').length;

    return Scaffold(
      backgroundColor:
          sim.isNightMode ? const Color(0xFF060B16) : const Color(0xFFF1F5F9),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(isWide ? 10.0 : 6.0),
          child: Column(
            children: [
              // 1. TOP HEADER BAR: Map Selector + Live Signal Status + Theme + Controls
              _buildTopHeader(context, sim, notifier, activePoliceCount,
                  compact: !isWide),
              const SizedBox(height: 6),

              // 2. ACTION CONTROL STRIP: Smart Traffic Demo, Clear Road View, Scenarios, Add Car
              _buildActionStrip(
                sim,
                notifier,
                hasActiveCrash: hasActiveCrash,
                hasActiveAttack: hasActiveAttack,
              ),

              const SizedBox(height: 6),

              // 3. RESPONSIVE BODY:
              //    - Desktop / Web (>= 900px): 60% Clear Road Canvas + 40% Side Panel (Logs & Side Notification Popup)
              //    - Mobile (< 900px): Clear Map Canvas + Bottom Draggable Sheet (Logs & Notification Popup)
              Expanded(
                child: isWide
                    ? Row(
                        children: [
                          Expanded(
                            flex: 6,
                            child: _buildInteractiveMapCanvas(
                              sim,
                              notifier,
                              isMobile: false,
                              hasActiveCrash: hasActiveCrash,
                              hasActiveAttack: hasActiveAttack,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 4,
                            child: _buildSidePanelWithPopup(sim, notifier),
                          ),
                        ],
                      )
                    : Stack(
                        children: [
                          // Full-height unobstructed road map on Mobile!
                          Positioned.fill(
                            child: _buildInteractiveMapCanvas(
                              sim,
                              notifier,
                              isMobile: true,
                              hasActiveCrash: hasActiveCrash,
                              hasActiveAttack: hasActiveAttack,
                            ),
                          ),

                          // Mobile-Friendly Swipe-Up Draggable Inspector & Popup Sheet
                          DraggableScrollableSheet(
                            initialChildSize: sim.incidentPopup?.isActive == true
                                ? 0.45
                                : 0.22,
                            minChildSize: 0.13,
                            maxChildSize: 0.84,
                            snap: true,
                            snapSizes: const [0.13, 0.22, 0.55, 0.84],
                            builder: (context, scrollController) {
                              return Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(18)),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.18),
                                      blurRadius: 14,
                                      offset: const Offset(0, -3),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  children: [
                                    // Swipe Handle attached to DraggableScrollableSheet controller
                                    SingleChildScrollView(
                                      controller: scrollController,
                                      physics: const ClampingScrollPhysics(),
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                            14, 8, 14, 6),
                                        child: Column(
                                          children: [
                                            Container(
                                              width: 38,
                                              height: 4,
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFCBD5E1),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    'Side Panel: OBU · V2V (${sim.v2vLogs.length}) · Police & 1122 (${sim.policeReports.length + sim.rescueAlerts.length})',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: GoogleFonts.outfit(
                                                      fontSize: 10.8,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: const Color(
                                                          0xFF334155),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  '${sim.selectedVehicle.id} · ${sim.selectedVehicle.currentSpeedKmh.round()} km/h',
                                                  style: GoogleFonts.outfit(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.bold,
                                                    color:
                                                        const Color(0xFFE45D3F),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: _buildSidePanelWithPopup(
                                          sim, notifier),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Structured 3-Tab Right-Side Dashboard (`LIVE STATUS` | `VEHICLES` | `LOGS`)
  /// keeping the road canvas 100% clear with synchronized signals & zero congestion.
  Widget _buildSidePanelWithPopup(
    SimulationState sim,
    SimulationNotifier notifier,
  ) {
    return const IncidentNotificationPopup();
  }

  Widget _buildTopHeader(
    BuildContext context,
    SimulationState sim,
    SimulationNotifier notifier,
    int activePoliceCount, {
    bool compact = false,
  }) {
    final night = sim.isNightMode;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: night ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: night ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(night ? 0.25 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          if (Navigator.of(context).canPop()) ...[
            InkWell(
              onTap: () => Navigator.of(context).pop(),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Icon(Icons.arrow_back_rounded,
                    size: 19,
                    color: night ? Colors.white : const Color(0xFF0F172A)),
              ),
            ),
            const SizedBox(width: 4),
          ],
          const Icon(Icons.map_rounded, size: 18, color: Color(0xFFE45D3F)),
          const SizedBox(width: 8),

          // Particular City Map Dropdown Selector (Default: Sahiwal, Punjab, Pakistan)
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: sim.mapPreset.id,
                dropdownColor: night ? const Color(0xFF0F172A) : Colors.white,
                isDense: true,
                isExpanded: true,
                icon: Icon(Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: night ? Colors.white70 : const Color(0xFF334155)),
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: night ? Colors.white : const Color(0xFF0F172A),
                ),
                items: SimMapPreset.presets.map((preset) {
                  return DropdownMenuItem<String>(
                    value: preset.id,
                    child: Text(
                      preset.name,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (id) {
                  if (id == null) return;
                  final preset =
                      SimMapPreset.presets.firstWhere((m) => m.id == id);
                  notifier.switchMap(preset);
                },
              ),
            ),
          ),

          const SizedBox(width: 6),

          // Live Traffic Signal Status Indicator (placed cleanly in header, NEVER over the road!)
          if (!compact) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: night
                    ? const Color(0xFF1E293B)
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: night
                      ? const Color(0xFF334155)
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _signalDot(sim.nsSignalGreen),
                  const SizedBox(width: 4),
                  Text(
                    'N→S ${sim.nsSignalGreen ? "GREEN" : "RED"}',
                    style: GoogleFonts.outfit(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: sim.nsSignalGreen
                          ? const Color(0xFF22C55E)
                          : const Color(0xFFEF4444),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      '|',
                      style: TextStyle(
                        fontSize: 10,
                        color: night ? Colors.white30 : Colors.black26,
                      ),
                    ),
                  ),
                  _signalDot(!sim.nsSignalGreen),
                  const SizedBox(width: 4),
                  Text(
                    'E→W ${!sim.nsSignalGreen ? "GREEN" : "RED"}',
                    style: GoogleFonts.outfit(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: !sim.nsSignalGreen
                          ? const Color(0xFF22C55E)
                          : const Color(0xFFEF4444),
                    ),
                  ),
                  if (sim.signalPreemptedBy != null) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        sim.signalPreemptedBy == 'SAFE-CLEAR'
                            ? 'GREEN HOLD'
                            : 'GREEN WAVE · ${sim.signalPreemptedBy}',
                        style: GoogleFonts.outfit(
                          fontSize: 8.8,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 6),
          ],

          // Playback Speed Toggle (0.5x Slow-Mo / 1x / 1.5x)
          Tooltip(
            message: 'Simulation Playback Speed (0.5x / 1x / 1.5x)',
            child: InkWell(
              onTap: notifier.cyclePlaybackSpeed,
              borderRadius: BorderRadius.circular(9),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                decoration: BoxDecoration(
                  color: sim.playbackSpeed != 1.0
                      ? const Color(0xFF7C3AED)
                      : (night
                          ? const Color(0xFF1E293B)
                          : const Color(0xFFF1F5F9)),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  '${sim.playbackSpeed}×',
                  style: GoogleFonts.outfit(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: sim.playbackSpeed != 1.0
                        ? Colors.white
                        : (night ? Colors.white : const Color(0xFF334155)),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 5),

          // Day / Night Tactical Mode Toggle
          _iconBtn(
            icon: night ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            tooltip: night ? 'Switch to Day Map' : 'Switch to Night Command Map',
            color: night ? const Color(0xFFFACC15) : const Color(0xFF334155),
            bg: night ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
            onTap: notifier.toggleNightMode,
          ),
          const SizedBox(width: 5),

          // Live Police Status Badge (hidden on ultra-compact mobile header to avoid overflow)
          if (!compact) ...[
            InkWell(
              onTap: () => context.push('/police-command'),
              borderRadius: BorderRadius.circular(9),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: activePoliceCount > 0
                      ? const Color(0xFF1D4ED8)
                      : (night
                          ? const Color(0xFF1E293B)
                          : const Color(0xFFF1F5F9)),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_police_rounded,
                      size: 13,
                      color: activePoliceCount > 0
                          ? Colors.white
                          : (night ? Colors.white70 : const Color(0xFF475569)),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      activePoliceCount > 0 ? 'DPO ($activePoliceCount)' : 'DPO OK',
                      style: GoogleFonts.outfit(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: activePoliceCount > 0
                            ? Colors.white
                            : (night ? Colors.white70 : const Color(0xFF475569)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 5),
          ],

          // Play/Pause
          _iconBtn(
            icon: sim.isRunning
                ? Icons.pause_rounded
                : Icons.play_arrow_rounded,
            tooltip: sim.isRunning ? 'Pause simulation' : 'Resume simulation',
            color: sim.isRunning
                ? (night ? Colors.white : const Color(0xFF0F172A))
                : const Color(0xFF10B981),
            bg: night ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
            onTap: notifier.togglePlayPause,
          ),
          const SizedBox(width: 4),

          // Siren Sound Toggle
          _iconBtn(
            icon: _soundEnabled
                ? Icons.volume_up_rounded
                : Icons.volume_off_rounded,
            tooltip: 'Toggle Police Siren Sound',
            color: _soundEnabled
                ? const Color(0xFF3B82F6)
                : (night ? Colors.white54 : const Color(0xFF64748B)),
            bg: night ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
            onTap: () {
              setState(() => _soundEnabled = !_soundEnabled);
              _syncSiren(sim);
            },
          ),
          const SizedBox(width: 4),

          // Reset Map
          _iconBtn(
            icon: Icons.refresh_rounded,
            tooltip: 'Reset Sahiwal Simulation',
            color: night ? Colors.white70 : const Color(0xFF475569),
            bg: night ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
            onTap: notifier.resetSimulation,
          ),
        ],
      ),
    );
  }

  Widget _buildActionStrip(
    SimulationState sim,
    SimulationNotifier notifier, {
    required bool hasActiveCrash,
    required bool hasActiveAttack,
  }) {
    final night = sim.isNightMode;
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          // 0a. One-Click Smart Traffic & Accident Detection Demo Replay
          InkWell(
            onTap: notifier.runSmartTrafficAccidentScenario,
            borderRadius: BorderRadius.circular(12),
            child: _actionChip(
              icon: Icons.play_circle_filled_rounded,
              label: 'Smart Traffic Demo',
              bg: const Color(0xFF059669),
              fg: Colors.white,
            ),
          ),
          const SizedBox(width: 6),

          // 0b. Clear Road View Toggle (DEFAULT ON — hides canvas overlays so roads & cars stay unobstructed!)
          InkWell(
            onTap: notifier.toggleCleanRoadView,
            borderRadius: BorderRadius.circular(12),
            child: _actionChip(
              icon: Icons.visibility_rounded,
              label: sim.cleanRoadView ? 'Clear Road: ON' : 'Clear Road: OFF',
              bg: sim.cleanRoadView
                  ? const Color(0xFF0284C7)
                  : (night ? const Color(0xFF0F172A) : Colors.white),
              fg: sim.cleanRoadView
                  ? Colors.white
                  : (night ? Colors.white70 : const Color(0xFF334155)),
              borderColor: sim.cleanRoadView
                  ? const Color(0xFF0284C7)
                  : (night ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
            ),
          ),
          const SizedBox(width: 6),

          // 0c. Guided One-Click Demo Scenarios (great for live FYP viva!)
          PopupMenuButton<String>(
            onSelected: notifier.runDemoScenario,
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'smart_traffic_accident',
                child: Text(
                    '1. Smart Traffic & Accident (N→S Green / E→W Red + 1122)'),
              ),
              PopupMenuItem(
                value: 'normal',
                child: Text('2. Calm Smart Traffic Corridor'),
              ),
              PopupMenuItem(
                value: 'rear_speedup',
                child: Text('3. Rear-Risk Autonomous Speed-Up (↑) + Follow Cam'),
              ),
              PopupMenuItem(
                value: 'fake_roamer',
                child: Text('4. Fake-Msg Roamer (Plate Alert + DPO Police)'),
              ),
              PopupMenuItem(
                value: 'organic_crash',
                child: Text('5. Reckless Collision → Auto-Stop + OBB-SAT Report'),
              ),
              PopupMenuItem(
                value: 'verified_ambulance',
                child: Text('6. Verified Ambulance Emergency Route (A* + Yield)'),
              ),
              PopupMenuItem(
                value: 'fake_emergency_reject',
                child: Text('7. Fake Emergency Vehicle Rejection (Invalid Token)'),
              ),
            ],
            child: _actionChip(
              icon: Icons.auto_awesome_rounded,
              label: 'Demo Scenarios',
              bg: const Color(0xFFE45D3F),
              fg: Colors.white,
            ),
          ),
          const SizedBox(width: 6),

          // 1. Add Vehicle Menu (All 7 Section 4 categories)
          PopupMenuButton<String>(
            onSelected: (role) => notifier.addVehicle(role: role),
            itemBuilder: (_) => const [
              PopupMenuItem(
                  value: 'civilian', child: Text('+ Add Civilian Car')),
              PopupMenuItem(
                  value: 'autonomous',
                  child: Text('+ Add Autonomous Car (Speed Avoid)')),
              PopupMenuItem(
                  value: 'suspicious', child: Text('+ Add Suspicious Vehicle')),
              PopupMenuItem(
                  value: 'rogue', child: Text('+ Add Malicious / Rogue Car')),
              PopupMenuItem(
                  value: 'ambulance', child: Text('+ Add Rescue 1122 Ambulance')),
              PopupMenuItem(
                  value: 'police', child: Text('+ Add Sahiwal Police Patrol')),
            ],
            child: _actionChip(
              icon: Icons.add_circle_outline_rounded,
              label: 'Add Car (${sim.vehicles.length})',
              bg: night ? const Color(0xFF1E293B) : const Color(0xFF0F172A),
              fg: Colors.white,
            ),
          ),
          const SizedBox(width: 6),

          // 2. Autonomous Speed Variation Toggle
          InkWell(
            onTap: notifier.toggleAutonomousSpeedControl,
            borderRadius: BorderRadius.circular(12),
            child: _actionChip(
              icon: Icons.speed_rounded,
              label: sim.autonomousSpeedControl
                  ? 'Auto Speed: ON'
                  : 'Auto Speed: OFF',
              bg: sim.autonomousSpeedControl
                  ? const Color(0xFF7C3AED)
                  : const Color(0xFFD97706),
              fg: Colors.white,
            ),
          ),
          const SizedBox(width: 6),

          // 3. Trigger Network-Wide Fake-Msg Roaming Alert + Police Dispatch
          PopupMenuButton<String>(
            onSelected: (atk) => notifier.triggerAttack(attackType: atk),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'Fake GPS / Position Spoofing',
                child: Text('Fake GPS Roamer → Warn Area (Plate) + Police'),
              ),
              PopupMenuItem(
                value: 'Fake Speed Broadcast (138 km/h)',
                child: Text('Fake Speed Roamer → Warn Area (Plate) + Police'),
              ),
              PopupMenuItem(
                value: 'Fake Emergency Beacon',
                child: Text('Fake Emergency Roamer → Warn Area (Plate) + Police'),
              ),
            ],
            child: _actionChip(
              icon: Icons.bolt_rounded,
              label: 'Fake Msg Roamer',
              bg: const Color(0xFFDC2626),
              fg: Colors.white,
            ),
          ),
          const SizedBox(width: 6),

          // 4. Spawn Autonomous Reckless Speeder
          InkWell(
            onTap: notifier.spawnRecklessDriverScenario,
            borderRadius: BorderRadius.circular(12),
            child: _actionChip(
              icon: Icons.flash_on_rounded,
              label: 'Reckless Speeder',
              bg: const Color(0xFFEA580C),
              fg: Colors.white,
            ),
          ),
          const SizedBox(width: 6),

          // 5. Toggle 50m V2V Rings for all cars
          InkWell(
            onTap: notifier.toggleShowAllRings,
            borderRadius: BorderRadius.circular(12),
            child: _actionChip(
              icon: Icons.radar_rounded,
              label: sim.showAllV2VRings ? '50m Rings: ALL' : '50m Ring: 1',
              bg: night ? const Color(0xFF0F172A) : Colors.white,
              fg: night ? Colors.white : const Color(0xFF334155),
              borderColor:
                  night ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
            ),
          ),
          const SizedBox(width: 6),

          // 6. Toggle 300m Situational Awareness Radar
          InkWell(
            onTap: notifier.toggle300mRadar,
            borderRadius: BorderRadius.circular(12),
            child: _actionChip(
              icon: Icons.track_changes_rounded,
              label: sim.show300mRadar ? '300m Radar: ON' : '300m Radar: OFF',
              bg: sim.show300mRadar
                  ? (night ? const Color(0xFF0C4A6E) : const Color(0xFFE0F2FE))
                  : (night ? const Color(0xFF0F172A) : Colors.white),
              fg: sim.show300mRadar
                  ? (night ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1))
                  : (night ? Colors.white70 : const Color(0xFF475569)),
              borderColor: sim.show300mRadar
                  ? const Color(0xFF0EA5E9)
                  : (night ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
            ),
          ),
          const SizedBox(width: 6),

          // 7. Toggle Autonomous Perception Cones & 3D Safety Boxes
          InkWell(
            onTap: notifier.togglePerceptionSensors,
            borderRadius: BorderRadius.circular(12),
            child: _actionChip(
              icon: Icons.sensors_rounded,
              label: sim.showPerceptionSensors ? 'AV Sensors: ON' : 'AV Sensors: OFF',
              bg: sim.showPerceptionSensors
                  ? (night ? const Color(0xFF164E63) : const Color(0xFFCFFAFE))
                  : (night ? const Color(0xFF0F172A) : Colors.white),
              fg: sim.showPerceptionSensors
                  ? (night ? const Color(0xFF67E8F9) : const Color(0xFF0E7490))
                  : (night ? Colors.white70 : const Color(0xFF475569)),
              borderColor: sim.showPerceptionSensors
                  ? const Color(0xFF06B6D4)
                  : (night ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
            ),
          ),
          const SizedBox(width: 6),

          // 8. Toggle Clean Cinematic View vs Plate/Road Labels
          InkWell(
            onTap: notifier.toggleMapLabels,
            borderRadius: BorderRadius.circular(12),
            child: _actionChip(
              icon: Icons.label_outline_rounded,
              label: sim.showMapLabels ? 'Labels: ON' : 'Labels: OFF',
              bg: sim.showMapLabels
                  ? (night ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0))
                  : (night ? const Color(0xFF0F172A) : Colors.white),
              fg: night ? Colors.white : const Color(0xFF334155),
              borderColor:
                  night ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
            ),
          ),

          if (hasActiveCrash) ...[
            const SizedBox(width: 6),
            InkWell(
              onTap: notifier.clearAccidents,
              borderRadius: BorderRadius.circular(12),
              child: _actionChip(
                icon: Icons.cleaning_services_rounded,
                label: 'Clear Accident',
                bg: const Color(0xFF059669),
                fg: Colors.white,
              ),
            ),
          ],

          if (hasActiveAttack) ...[
            const SizedBox(width: 6),
            InkWell(
              onTap: notifier.clearAttacks,
              borderRadius: BorderRadius.circular(12),
              child: _actionChip(
                icon: Icons.verified_user_rounded,
                label: 'Resolve Attack',
                bg: const Color(0xFF1D4ED8),
                fg: Colors.white,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _signalDot(bool isGreen) {
    final c = isGreen ? const Color(0xFF22C55E) : const Color(0xFFEF4444);
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        color: c,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: c.withOpacity(0.65),
            blurRadius: 4,
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveMapCanvas(
    SimulationState sim,
    SimulationNotifier notifier, {
    required bool isMobile,
    required bool hasActiveCrash,
    required bool hasActiveAttack,
  }) {
    final night = sim.isNightMode;

    return LayoutBuilder(
      builder: (context, constraints) {
        final canvasSize = Size(constraints.maxWidth, constraints.maxHeight);
        final focus = sim.followSelectedCar
            ? (sim.smoothCameraFocus ?? sim.selectedVehicle.position)
            : null;
        return Stack(
          children: [
            // Dual RepaintBoundary Simulation Canvas:
            // Layer 1 (Static Map Twin) repaints ONLY on zoom/pan/theme/map change.
            // Layer 2 (Dynamic Vehicle & Signal Overlay) animates smoothly at 60 FPS on top.
            // ZERO logs, banners, or floating HUD boxes overlaid on top of the road!
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) {
                final hit =
                    _hitTestVehicle(details.localPosition, canvasSize, sim);
                if (hit != null) {
                  notifier.selectVehicle(hit.id);
                }
              },
              onPanUpdate: (details) {
                final tx = MapViewportTransform(
                  canvasSize: canvasSize,
                  map: sim.mapPreset,
                  zoomLevel: sim.zoomLevel,
                  focusWorldMeters: focus,
                  panOffsetMeters: sim.panOffsetMeters,
                );
                notifier.panCameraBy(tx.screenDeltaToWorldDelta(details.delta));
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      size: canvasSize,
                      painter: StaticSahiwalMapPainter(
                        map: sim.mapPreset,
                        isNightMode: sim.isNightMode,
                        zoomLevel: sim.zoomLevel,
                        focusWorldMeters: focus,
                        panOffsetMeters: sim.panOffsetMeters,
                        showMapLabels: sim.showMapLabels && !sim.cleanRoadView,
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

            // Subtle outer frame border glow when Crash or Attack is active (never blocks road)
            if (hasActiveCrash || hasActiveAttack)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _pulseController,
                    builder: (_, __) {
                      final alpha = 0.20 +
                          0.35 * (0.5 - (_pulseController.value - 0.5).abs());
                      return Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: (hasActiveCrash
                                    ? const Color(0xFFEA580C)
                                    : const Color(0xFFDC2626))
                                .withOpacity(alpha.clamp(0.15, 0.70).toDouble()),
                            width: 2.5,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

            // Bottom-Right Compact Interactive Camera Controls (tucked cleanly at corner edge)
            Positioned(
              bottom: isMobile ? 140 : 12,
              right: 10,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: (night ? const Color(0xFF0F172A) : Colors.white)
                      .withOpacity(0.92),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: night
                        ? const Color(0xFF334155)
                        : const Color(0xFFCBD5E1),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.12),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _camBtn(
                      icon: Icons.my_location_rounded,
                      tooltip: sim.followSelectedCar
                          ? 'Unlock Follow Camera'
                          : 'Follow Selected Car',
                      active: sim.followSelectedCar,
                      night: night,
                      onTap: notifier.toggleFollowCar,
                    ),
                    const SizedBox(height: 3),
                    // Direct Zoom Presets: 1x City / 1.8x Sector / 2.4x Street
                    _zoomPresetBtn(
                      label: '1×',
                      active: (sim.zoomLevel - 1.0).abs() < 0.25,
                      night: night,
                      onTap: () => notifier.setZoomLevel(1.0),
                    ),
                    const SizedBox(height: 2),
                    _zoomPresetBtn(
                      label: '1.8×',
                      active: sim.zoomLevel >= 1.25 && sim.zoomLevel < 2.1,
                      night: night,
                      onTap: () => notifier.setZoomLevel(1.8),
                    ),
                    const SizedBox(height: 2),
                    _zoomPresetBtn(
                      label: '2.4×',
                      active: sim.zoomLevel >= 2.1,
                      night: night,
                      onTap: () => notifier.setZoomLevel(2.4),
                    ),
                    const SizedBox(height: 3),
                    _camBtn(
                      icon: Icons.add_rounded,
                      tooltip: 'Zoom In',
                      active: false,
                      night: night,
                      onTap: notifier.zoomIn,
                    ),
                    const SizedBox(height: 3),
                    _camBtn(
                      icon: Icons.remove_rounded,
                      tooltip: 'Zoom Out',
                      active: false,
                      night: night,
                      onTap: notifier.zoomOut,
                    ),
                    if (sim.zoomLevel > 1.05 ||
                        sim.followSelectedCar ||
                        sim.panOffsetMeters != Offset.zero) ...[
                      const SizedBox(height: 3),
                      _camBtn(
                        icon: Icons.fit_screen_rounded,
                        tooltip: 'Reset Camera View',
                        active: false,
                        night: night,
                        onTap: notifier.resetCamera,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _zoomPresetBtn({
    required String label,
    required bool active,
    required bool night,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: 'Set Map Zoom to $label',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          width: 28,
          padding: const EdgeInsets.symmetric(vertical: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active
                ? const Color(0xFF0EA5E9)
                : (night ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 9.0,
              fontWeight: FontWeight.w800,
              color: active
                  ? Colors.white
                  : (night ? Colors.white70 : const Color(0xFF334155)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _camBtn({
    required IconData icon,
    required String tooltip,
    required bool active,
    required bool night,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: active
                ? const Color(0xFF7C3AED)
                : (night ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 15,
            color: active
                ? Colors.white
                : (night ? Colors.white : const Color(0xFF334155)),
          ),
        ),
      ),
    );
  }

  Widget _actionChip({
    required IconData icon,
    required String label,
    required Color bg,
    required Color fg,
    Color? borderColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: borderColor != null ? Border.all(color: borderColor) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconBtn({
    required IconData icon,
    required String tooltip,
    required Color color,
    required Color bg,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
      ),
    );
  }
}
