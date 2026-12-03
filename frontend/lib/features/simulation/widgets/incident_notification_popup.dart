import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/features/simulation/models/simulation_models.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';
import 'package:vanet_mobile/features/simulation/widgets/simulation_panels.dart';

/// Structured 3-Tab Right-Side Dashboard (`LIVE STATUS` | `VEHICLES` | `LOGS`)
/// keeping the road canvas 100% clear while displaying synchronized signal state,
/// the complete 10-stage automated accident-response lifecycle, Police Thana &
/// Rescue 1122 simulated dispatch stages, live 5-min countdown, all 5 vehicle
/// notifications, timestamped event history, live vehicle tracking, and full logs.
class IncidentNotificationPopup extends ConsumerStatefulWidget {
  const IncidentNotificationPopup({super.key});

  @override
  ConsumerState<IncidentNotificationPopup> createState() =>
      _IncidentNotificationPopupState();
}

class _IncidentNotificationPopupState
    extends ConsumerState<IncidentNotificationPopup>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _logsViewMode = 'TIMELINE'; // 'TIMELINE' | 'OBU_INSPECTOR'
  String _timelineFilter = 'ALL'; // 'ALL' | 'V2V' | 'V2I' | 'EMERGENCY'

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _fmtSimSec(double sec) => '[${sec.toStringAsFixed(1).padLeft(4, '0')}s]';

  String _fmtCountdown(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _fmtTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  SimVehicle? _findVehicle(List<SimVehicle> vehicles, String id) {
    for (final v in vehicles) {
      if (v.id == id) return v;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final sim = ref.watch(simulationProvider);
    final notifier = ref.read(simulationProvider.notifier);
    final popup = sim.incidentPopup;
    final bool hasCrisis =
        popup != null && popup.phase != 'CLEARED' && sim.accidentReports.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: hasCrisis
              ? const Color(0xFFDC2626).withOpacity(0.55)
              : const Color(0xFFE2E8F0),
          width: hasCrisis ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, outerConstraints) {
          if (outerConstraints.maxHeight < 48) {
            return const SizedBox.shrink();
          }
          return Column(
            children: [
              // Top 3-Tab Switcher: LIVE STATUS | VEHICLES | LOGS
              Container(
                color: Colors.white,
                child: TabBar(
                  controller: _tabController,
                  labelColor: const Color(0xFFE45D3F),
                  unselectedLabelColor: const Color(0xFF64748B),
                  indicatorColor: const Color(0xFFE45D3F),
                  indicatorWeight: 2.6,
                  labelStyle: GoogleFonts.outfit(
                      fontSize: 11.2, fontWeight: FontWeight.w800),
                  unselectedLabelStyle: GoogleFonts.outfit(
                      fontSize: 11.0, fontWeight: FontWeight.w600),
                  tabs: [
                    Tab(
                      height: 40,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            hasCrisis
                                ? Icons.warning_amber_rounded
                                : Icons.monitor_heart_rounded,
                            size: 14,
                            color: hasCrisis ? const Color(0xFFDC2626) : null,
                          ),
                          const SizedBox(width: 4),
                          const Flexible(
                            child: Text('LIVE STATUS',
                                overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                    ),
                    Tab(
                      height: 40,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.directions_car_rounded, size: 14),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'VEHICLES (${sim.vehicles.length})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Tab(
                      height: 40,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.list_alt_rounded, size: 14),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'LOGS (${sim.v2vLogs.length + sim.v2iSecurityAlerts.length})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),

              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildLiveStatusTab(sim, notifier),
                    _buildLiveVehiclesTab(sim, notifier),
                    _buildLogsTab(sim),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ===========================================================================
  // TAB 1: STRUCTURED LIVE STATUS (10-Stage Lifecycle, Synced Signals, Timer, Alerts)
  // ===========================================================================
  Widget _buildLiveStatusTab(
    SimulationState sim,
    SimulationNotifier notifier,
  ) {
    final popup = sim.incidentPopup;
    // SINGLE SOURCE OF TRUTH: always derive live signal states directly from sim.nsSignalGreen!
    final String liveNsState = sim.nsSignalGreen ? 'GREEN' : 'RED';
    final String liveEwState = sim.nsSignalGreen ? 'RED' : 'GREEN';

    final int stageNum = popup?.lifecycleStage ?? 1;
    final String stageName =
        popup?.lifecycleStageName ?? 'Normal Traffic Operation';
    final bool isViolationOnly = popup?.phase == 'VIOLATION';
    final bool isCleared = popup?.roadCleared == true || popup?.phase == 'CLEARED';
    final bool hasAccident = popup != null && !isViolationOnly;

    final Color bannerBg = popup == null
        ? const Color(0xFF0F172A)
        : (isCleared
            ? const Color(0xFF059669)
            : (isViolationOnly
                ? const Color(0xFFD97706)
                : (popup.phase == 'MANAGED'
                    ? const Color(0xFF0F766E)
                    : const Color(0xFFDC2626))));

    final Widget crisisBanner = Container(
      color: bannerBg,
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                popup == null
                    ? Icons.traffic_rounded
                    : (isCleared
                        ? Icons.check_circle_rounded
                        : (isViolationOnly
                            ? Icons.report_problem_rounded
                            : Icons.car_crash_rounded)),
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      popup?.title ?? 'SMART TRAFFIC MONITORING',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 13.5,
                        letterSpacing: 0.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Stage $stageNum/10 · $stageName',
                      style: GoogleFonts.outfit(
                        color: Colors.white.withOpacity(0.92),
                        fontSize: 10.6,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: notifier.runSmartTrafficAccidentScenario,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.20),
                    borderRadius: BorderRadius.circular(8),
                    border:
                        Border.all(color: Colors.white.withOpacity(0.40)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.replay_rounded,
                          size: 13, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(
                        'Replay',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // 10-Stage Lifecycle Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (stageNum / 10.0).clamp(0.1, 1.0),
              minHeight: 4.5,
              backgroundColor: Colors.white.withOpacity(0.22),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, tabConstraints) {
        if (tabConstraints.maxHeight < 96) {
          return SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: crisisBanner,
          );
        }
        return Column(
          children: [
            // 1. Compact Crisis / Lifecycle Banner + Replay Button
            crisisBanner,

            // 2. Scrollable Structured Dashboard Body
            Expanded(
          child: ListView(
            padding: const EdgeInsets.all(10),
            children: [
              // A. Synchronized Traffic Signal Status (Single Source of Truth!)
              _card(
                title: 'Traffic Signal Status (Live Synced)',
                icon: Icons.traffic_rounded,
                accent: const Color(0xFF0F172A),
                trailing: sim.signalPreemptedBy != null
                    ? _pillBadge(
                        sim.signalPreemptedBy == 'SAFE-CLEAR'
                            ? 'GREEN HOLD'
                            : 'GREEN WAVE · ${sim.signalPreemptedBy}',
                        const Color(0xFF10B981),
                      )
                    : null,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _signalChip('North → South', liveNsState, sim.nsSignalGreen),
                    _signalChip('East → West', liveEwState, !sim.nsSignalGreen),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              // B. Accident Summary + Prominent Live 5-Min Blockage Countdown
              if (popup == null)
                _card(
                  title: 'Automated 10-Stage Lifecycle Ready',
                  icon: Icons.sensors_rounded,
                  accent: const Color(0xFF0284C7),
                  child: Text(
                    'Monitoring Central Signal Intersection with AI Camera, ANPR, OBB-SAT collision detection, V2V/V2I alerts, Police Thana (NW) & Rescue 1122 (SE) simulated dispatch.',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      color: const Color(0xFF475569),
                      height: 1.38,
                    ),
                  ),
                )
              else ...[
                _card(
                  title: 'Accident Summary & Blockage Timer',
                  icon: Icons.car_crash_rounded,
                  accent: isCleared
                      ? const Color(0xFF059669)
                      : const Color(0xFFDC2626),
                  trailing: hasAccident
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isCleared
                                ? const Color(0xFF059669)
                                : const Color(0xFFDC2626),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            isCleared
                                ? 'ROAD CLEARED'
                                : 'ROAD BLOCKED · ${_fmtCountdown(popup.blockageRemainingSeconds)}',
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 11.2,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        )
                      : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${popup.intersectionName} · GPS (${popup.gpsLat.toStringAsFixed(4)}, ${popup.gpsLng.toStringAsFixed(4)})'
                        '${popup.accidentTimestamp != null ? " · ${_fmtTime(popup.accidentTimestamp!)}" : ""}',
                        style: GoogleFonts.outfit(
                          fontSize: 10.4,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF475569),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          if (popup.violatorPlate != null)
                            Expanded(
                              child: _vehicleMiniBox(
                                role: 'Responsible (ANPR)',
                                id: popup.violatorId ?? 'VIO-901',
                                plate: popup.violatorPlate!,
                                speed: popup.violatorSpeedKmh,
                                accent: const Color(0xFFDC2626),
                              ),
                            ),
                          if (popup.violatorPlate != null &&
                              popup.affectedPlate != null)
                            const SizedBox(width: 7),
                          if (popup.affectedPlate != null)
                            Expanded(
                              child: _vehicleMiniBox(
                                role: 'Affected Vehicle',
                                id: popup.affectedVehicleId ?? 'VEH-101',
                                plate: popup.affectedPlate!,
                                speed: popup.affectedSpeedKmh,
                                accent: const Color(0xFF0284C7),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                if (hasAccident) ...[
                  const SizedBox(height: 8),

                  // C. Side-by-Side Police Thana (NW) & Rescue 1122 (SE) Granular Response
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _emergencyStageCard(
                          title: 'Police Thana (NW)',
                          icon: Icons.local_police_rounded,
                          accent: const Color(0xFF1D4ED8),
                          status: popup.policeStatus ?? 'DISPATCHED',
                          stageDetail: popup.policeStageDetail ??
                              'Report received · POL-601 dispatched',
                          idTag: '${popup.policeReportId ?? "POL"} [Sim]',
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: _emergencyStageCard(
                          title: 'Rescue 1122 (SE)',
                          icon: Icons.local_hospital_rounded,
                          accent: const Color(0xFFDC2626),
                          status: popup.rescueStatus ?? 'SOS SENT',
                          stageDetail: popup.rescueStageDetail ??
                              'SOS received · AMB-701 dispatched',
                          idTag: '${popup.rescueAlertId ?? "R1122"} [Sim]',
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // D. Messages Sent to Other Vehicles (All 5 clearly inspectable!)
                  _card(
                    title:
                        'Messages to Other Vehicles (${popup.vehicleNotifications.length})',
                    icon: Icons.campaign_rounded,
                    accent: const Color(0xFFEA580C),
                    trailing: _pillBadge(
                      isCleared ? 'CLEARED' : 'BLOCKED ~5 MIN',
                      isCleared
                          ? const Color(0xFF059669)
                          : const Color(0xFFEA580C),
                    ),
                    child: Column(
                      children: popup.vehicleNotifications.map((n) {
                        final liveCar = _findVehicle(sim.vehicles, n.vehicleId);
                        final bool isReroute = n.actionType == 'REROUTE';
                        final bool isSlow = n.actionType == 'SPEED_REDUCE';
                        final Color c = isCleared
                            ? const Color(0xFF059669)
                            : (isReroute
                                ? const Color(0xFF059669)
                                : (isSlow
                                    ? const Color(0xFFD97706)
                                    : const Color(0xFF475569)));
                        final String tag = isCleared
                            ? 'RESUMED'
                            : (isReroute
                                ? 'ALT ROUTE ↪'
                                : (isSlow ? 'SLOW DOWN ↓' : 'HOLD'));

                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 7),
                          decoration: BoxDecoration(
                            color: c.withOpacity(0.06),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: c.withOpacity(0.28)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${n.vehicleId} [${n.licensePlate}]',
                                      style: GoogleFonts.outfit(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFF0F172A),
                                      ),
                                    ),
                                  ),
                                  _pillBadge(tag, c),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isCleared
                                    ? 'Road cleared — normal traffic restored.'
                                    : (n.suggestedRoute != null
                                        ? 'Bypass: ${n.suggestedRoute}'
                                        : n.message),
                                style: GoogleFonts.outfit(
                                  fontSize: 10.2,
                                  color: const Color(0xFF334155),
                                  height: 1.28,
                                ),
                              ),
                              if (!isCleared && isSlow && liveCar != null)
                                Text(
                                  'Speed: ${n.speedBeforeKmh?.round() ?? 34} → ${liveCar.currentSpeedKmh.round()} km/h',
                                  style: GoogleFonts.outfit(
                                    fontSize: 9.8,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFFB45309),
                                  ),
                                ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],

                // E. Timestamped Event History Timeline
                if (popup.eventHistory.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _card(
                    title: 'Event History (${popup.eventHistory.length})',
                    icon: Icons.history_rounded,
                    accent: const Color(0xFF334155),
                    child: Column(
                      children: popup.eventHistory.take(12).map((e) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.elapsedSec > 0
                                    ? _fmtSimSec(e.elapsedSec)
                                    : _fmtTime(e.timestamp),
                                style: GoogleFonts.outfit(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF0284C7),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${e.stageTitle} — ${e.detail}',
                                  style: GoogleFonts.outfit(
                                    fontSize: 10.0,
                                    color: const Color(0xFF1E293B),
                                    height: 1.28,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
      },
    );
  }

  // ===========================================================================
  // TAB 2: LIVE VEHICLE TRACKING (ID, Plate, Class, Status, Direction, Speed, Route)
  // ===========================================================================
  String _describeRoute(SimulationState sim, SimVehicle v) {
    if (v.patrolRouteLabels.isNotEmpty) {
      return v.patrolRouteLabels.join(' → ');
    }
    if (v.destinationLabel != null && v.destinationLabel!.isNotEmpty) {
      return v.destinationLabel!;
    }
    if (v.isRerouting) {
      return 'Outer Alternative Bypass (Clockwise)';
    }
    if (v.escortedByVehicleId == 'POL-601') {
      return v.isStopped ? 'Police Thana Bay 2 (NW)' : 'Escort → Police Thana (NW)';
    }
    if (v.escortedByVehicleId == 'AMB-701') {
      return v.isStopped ? 'Rescue 1122 Bay 2 (SE)' : 'Transport → Rescue 1122 (SE)';
    }
    return sim.mapPreset.nearestRoadName(v.position);
  }

  Widget _buildLiveVehiclesTab(
    SimulationState sim,
    SimulationNotifier notifier,
  ) {
    return ListView.separated(
      padding: const EdgeInsets.all(10),
      itemCount: sim.vehicles.length,
      separatorBuilder: (_, __) => const SizedBox(height: 7),
      itemBuilder: (context, index) {
        final v = sim.vehicles[index];
        final isSel = v.id == sim.selectedVehicleId;
        final routeStr = _describeRoute(sim, v);
        final Color accent = v.isCrashed || v.isRedLightViolator
            ? const Color(0xFFDC2626)
            : (v.role == 'police'
                ? const Color(0xFF1D4ED8)
                : (v.role == 'ambulance'
                    ? const Color(0xFFDC2626)
                    : (v.isRerouting
                        ? const Color(0xFF059669)
                        : (v.isSpeedReducedForAccident
                            ? const Color(0xFFD97706)
                            : const Color(0xFF0284C7)))));

        return InkWell(
          onTap: () => notifier.selectVehicle(v.id),
          borderRadius: BorderRadius.circular(11),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isSel ? const Color(0xFFEFF6FF) : Colors.white,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: isSel ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0),
                width: isSel ? 1.5 : 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        v.licensePlate,
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 10.0,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${v.id} · ${v.category}',
                        style: GoogleFonts.outfit(
                          fontSize: 11.0,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF0F172A),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    _pillBadge(
                      v.isEmergency ? 'EMERGENCY' : 'NORMAL',
                      v.isEmergency
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF475569),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Status: ${v.speedStatus}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 10.2,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF334155),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${v.currentSpeedKmh.round()} km/h · ${v.compassDir}',
                      style: GoogleFonts.outfit(
                        fontSize: 10.3,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Route: $routeStr',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 9.8,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF0284C7),
                  ),
                ),
                if (v.activeDriverAlert != null &&
                    v.activeDriverAlert!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    v.activeDriverAlert!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 9.6,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // ===========================================================================
  // TAB 3: FIXED RIGHT-SIDE SYSTEM & VANET LOGS (Timeline + OBU/V2V Inspector)
  // ===========================================================================
  Widget _buildLogsTab(SimulationState sim) {
    final popup = sim.incidentPopup;
    final List<({String ts, String tag, Color color, String text, String cat})> entries = [];

    // 1. Chronological 10-Stage Lifecycle Events ([02.5s] ANPR, OBB-SAT, POLICE, RESCUE, TRAFFIC, V2V, SYSTEM)
    if (popup != null) {
      for (final e in popup.eventHistory) {
        final Color c = e.tag == 'ANPR' || e.tag == 'SIGNAL'
            ? const Color(0xFFF59E0B)
            : (e.tag == 'ACCIDENT'
                ? const Color(0xFFEF4444)
                : (e.tag == 'POLICE'
                    ? const Color(0xFF60A5FA)
                    : (e.tag == 'RESCUE'
                        ? const Color(0xFFF87171)
                        : (e.tag == 'TRAFFIC' || e.tag == 'CLEARED'
                            ? const Color(0xFF34D399)
                            : const Color(0xFF38BDF8)))));
        final cat = (e.tag == 'POLICE' || e.tag == 'RESCUE' || e.tag == 'ACCIDENT')
            ? 'EMERGENCY'
            : (e.tag == 'V2V' ? 'V2V' : 'V2I');
        entries.add((
          ts: e.elapsedSec > 0 ? _fmtSimSec(e.elapsedSec) : _fmtTime(e.timestamp),
          tag: e.tag,
          color: c,
          text: '${e.stageTitle}. ${e.detail}',
          cat: cat,
        ));
      }
    }

    // 2. V2I / RSU Multi-Hop Communication Events
    for (final m in sim.v2iSecurityAlerts.take(35)) {
      entries.add((
        ts: _fmtTime(m.timestamp),
        tag: 'RSU/V2I',
        color: const Color(0xFF38BDF8),
        text: '${m.senderId} → ${m.receiverId}: ${m.payloadText}',
        cat: 'V2I',
      ));
    }

    // 3. 50m V2V / OBU BSM Packet Exchanges
    for (final m in sim.v2vLogs.take(35)) {
      entries.add((
        ts: _fmtTime(m.timestamp),
        tag: m.accepted ? 'V2V/OBU' : m.deliveryStatus.label,
        color: m.accepted ? const Color(0xFF34D399) : const Color(0xFFF87171),
        text: '${m.senderId} [${m.senderPlate}] → ${m.receiverId} (${m.distanceMeters.toStringAsFixed(0)}m): ${m.payloadText}',
        cat: 'V2V',
      ));
    }

    final filtered = _timelineFilter == 'ALL'
        ? entries
        : entries.where((e) => e.cat == _timelineFilter).toList();

    return LayoutBuilder(
      builder: (context, logConstraints) {
        if (logConstraints.maxHeight < 76) {
          return const SizedBox.shrink();
        }
        return Column(
          children: [
        // Top mode switcher: TIMELINE LOGS | OBU & V2V INSPECTOR
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          color: const Color(0xFFF1F5F9),
          child: Row(
            children: [
              Expanded(
                child: _logModeBtn(
                  label: 'SYSTEM TIMELINE',
                  active: _logsViewMode == 'TIMELINE',
                  onTap: () => setState(() => _logsViewMode = 'TIMELINE'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _logModeBtn(
                  label: 'OBU / V2V INSPECTOR',
                  active: _logsViewMode == 'OBU_INSPECTOR',
                  onTap: () => setState(() => _logsViewMode = 'OBU_INSPECTOR'),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFE2E8F0)),

        if (_logsViewMode == 'OBU_INSPECTOR')
          const Expanded(child: SimulationInspectorPanel())
        else ...[
          // Category filter chips
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _logFilterChip('ALL', 'ALL (${entries.length})'),
                  const SizedBox(width: 5),
                  _logFilterChip('EMERGENCY', 'POLICE / 1122'),
                  const SizedBox(width: 5),
                  _logFilterChip('V2I', 'V2I / RSU'),
                  const SizedBox(width: 5),
                  _logFilterChip('V2V', 'V2V / OBU'),
                ],
              ),
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(8, 2, 8, 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF1E293B)),
              ),
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        'Waiting for VANET / RSU / OBU events...',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          color: Colors.white60,
                        ),
                      ),
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const Divider(
                        height: 8,
                        color: Color(0xFF1E293B),
                      ),
                      itemBuilder: (context, idx) {
                        final item = filtered[idx];
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.ts,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 9.8,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: item.color.withOpacity(0.18),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                item.tag,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 8.6,
                                  fontWeight: FontWeight.bold,
                                  color: item.color,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                item.text,
                                style: GoogleFonts.outfit(
                                  fontSize: 10.2,
                                  color: Colors.white.withOpacity(0.92),
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ),
        ],
      ],
    );
      },
    );
  }

  Widget _logModeBtn({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? const Color(0xFF0F172A) : const Color(0xFFCBD5E1),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.outfit(
            fontSize: 10.0,
            fontWeight: FontWeight.w800,
            color: active ? Colors.white : const Color(0xFF334155),
          ),
        ),
      ),
    );
  }

  Widget _logFilterChip(String key, String label) {
    final active = _timelineFilter == key;
    return InkWell(
      onTap: () => setState(() => _timelineFilter = key),
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF0284C7) : Colors.white,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: active ? const Color(0xFF0284C7) : const Color(0xFFCBD5E1),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 9.8,
            fontWeight: FontWeight.bold,
            color: active ? Colors.white : const Color(0xFF334155),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // SHARED COMPACT CARD HELPERS
  // ===========================================================================
  Widget _card({
    required String title,
    required IconData icon,
    required Color accent,
    Widget? trailing,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: accent.withOpacity(0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.outfit(
                    fontSize: 11.4,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 7),
          child,
        ],
      ),
    );
  }

  Widget _signalChip(String axis, String status, bool isGreen) {
    final c = isGreen ? const Color(0xFF16A34A) : const Color(0xFFDC2626);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: c.withOpacity(0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.withOpacity(0.38)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            '$axis: $status',
            style: GoogleFonts.outfit(
              fontSize: 10.8,
              fontWeight: FontWeight.w800,
              color: c,
            ),
          ),
        ],
      ),
    );
  }

  Widget _vehicleMiniBox({
    required String role,
    required String id,
    required String plate,
    required double? speed,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: accent.withOpacity(0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withOpacity(0.26)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            role,
            style: GoogleFonts.outfit(
              fontSize: 9.5,
              fontWeight: FontWeight.bold,
              color: accent,
            ),
          ),
          const SizedBox(height: 3),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              plate,
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontSize: 10.2,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '$id${speed != null ? " · ${speed.round()} km/h" : ""}',
            style: GoogleFonts.outfit(
              fontSize: 9.8,
              color: const Color(0xFF475569),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emergencyStageCard({
    required String title,
    required IconData icon,
    required Color accent,
    required String status,
    required String stageDetail,
    required String idTag,
  }) {
    final bool done = status == 'FIR FILED (AT THANA)' ||
        status == 'RESCUE COMPLETE' ||
        status == 'AT RESCUE 1122';
    final Color badgeColor = done ? const Color(0xFF059669) : accent;

    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: badgeColor.withOpacity(0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: accent),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 10.8,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _pillBadge(status, badgeColor),
          const SizedBox(height: 5),
          Text(
            stageDetail,
            style: GoogleFonts.outfit(
              fontSize: 10.1,
              color: const Color(0xFF334155),
              height: 1.3,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            idTag,
            style: GoogleFonts.outfit(
              fontSize: 9.2,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pillBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: GoogleFonts.outfit(
          color: Colors.white,
          fontSize: 8.8,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
