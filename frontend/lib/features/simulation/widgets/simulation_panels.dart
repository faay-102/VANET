import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/features/simulation/models/simulation_models.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';

class SimulationInspectorPanel extends ConsumerStatefulWidget {
  const SimulationInspectorPanel({super.key});

  @override
  ConsumerState<SimulationInspectorPanel> createState() =>
      _SimulationInspectorPanelState();
}

class _SimulationInspectorPanelState
    extends ConsumerState<SimulationInspectorPanel>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _logFilter = 'V2V_50M'; // 'V2V_50M', 'V2I_ALERTS', 'ISSUES', 'ALL'
  String _obuSubTab = 'RECEIVED'; // 'RECEIVED', 'SENT', 'SAFETY'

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

  String _fmtTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final sim = ref.watch(simulationProvider);
    final notifier = ref.read(simulationProvider.notifier);

    final activePoliceCount =
        sim.policeReports.where((r) => r.status != 'RESOLVED').length;
    final activeCrashCount = sim.vehicles.where((v) => v.isCrashed).length;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, outerConstraints) {
          if (outerConstraints.maxHeight < 48) {
            return const SizedBox.shrink();
          }
          return Column(
            children: [
              // Tab Bar Header
              Container(
                decoration: const BoxDecoration(
                  color: Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
                  border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                child: TabBar(
                  controller: _tabController,
                  labelColor: const Color(0xFFE45D3F),
                  unselectedLabelColor: const Color(0xFF64748B),
                  indicatorColor: const Color(0xFFE45D3F),
                  indicatorWeight: 2.5,
                  labelStyle: GoogleFonts.outfit(
                      fontSize: 11.5, fontWeight: FontWeight.bold),
                  unselectedLabelStyle: GoogleFonts.outfit(
                      fontSize: 11.5, fontWeight: FontWeight.w500),
                  tabs: [
                    Tab(
                      height: 40,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.dashboard_rounded, size: 13),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'OBU (${sim.vehicles.length})',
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
                          const Icon(Icons.cell_tower_rounded, size: 13),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'V2V/V2I (${sim.v2vLogs.length + sim.v2iSecurityAlerts.length})',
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
                          Icon(
                            Icons.local_police_rounded,
                            size: 13,
                            color:
                                (activePoliceCount > 0 || activeCrashCount > 0)
                                    ? const Color(0xFFDC2626)
                                    : null,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Police/1122 (${sim.policeReports.length + sim.rescueAlerts.length + sim.accidentReports.length})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: LayoutBuilder(
                  builder: (context, bodyConstraints) {
                    final tabView = TabBarView(
                      controller: _tabController,
                      children: [
                        _buildVehicleDashboardsTab(sim, notifier),
                        _buildV2VLogsTab(sim),
                        _buildPoliceAndAccidentsTab(sim, notifier),
                      ],
                    );
                    // Prevent RenderFlex overflow when mobile DraggableScrollableSheet is collapsed!
                    if (bodyConstraints.maxHeight < 380) {
                      return ClipRect(
                        child: SingleChildScrollView(
                          physics: const ClampingScrollPhysics(),
                          child: SizedBox(
                            height: 460,
                            child: tabView,
                          ),
                        ),
                      );
                    }
                    return tabView;
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ===========================================================================
  // TAB 1: INDIVIDUAL VEHICLE OBU DASHBOARDS (Separate Sent & Received Logs!)
  // ===========================================================================
  Widget _buildVehicleDashboardsTab(
      SimulationState sim, SimulationNotifier notifier) {
    final selected = sim.selectedVehicle;
    final (lat, lng) = sim.mapPreset.metersToGps(selected.position);
    final road = sim.mapPreset.nearestRoadName(selected.position);
    final area = sim.mapPreset.nearestAreaName(selected.position);
    final speedDelta = selected.currentSpeedKmh - selected.targetCruiseSpeedKmh;

    final displayedMessages = _obuSubTab == 'SENT'
        ? selected.sentMessages
        : selected.receivedMessages;

    Color riskColor(SafetyRiskStatus r) {
      switch (r) {
        case SafetyRiskStatus.critical:
          return const Color(0xFFDC2626);
        case SafetyRiskStatus.warning:
          return const Color(0xFFEA580C);
        case SafetyRiskStatus.caution:
          return const Color(0xFFD97706);
        case SafetyRiskStatus.safe:
          return const Color(0xFF059669);
      }
    }

    final activeRiskColor = riskColor(selected.riskStatus);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Switch between ANY of the 7+ vehicles
        SizedBox(
          height: 46,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            itemCount: sim.vehicles.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (context, index) {
              final v = sim.vehicles[index];
              final isSel = v.id == selected.id;
              final dotColor = v.isCrashed || v.isAttacking || v.role == 'rogue'
                  ? const Color(0xFFDC2626)
                  : v.color;

              return InkWell(
                onTap: () => notifier.selectVehicle(v.id),
                borderRadius: BorderRadius.circular(14),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(
                    color: isSel
                        ? const Color(0xFF0F172A)
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: v.isAttacking || v.isCrashed || v.role == 'rogue'
                          ? const Color(0xFFDC2626)
                          : (isSel
                              ? const Color(0xFF0F172A)
                              : const Color(0xFFE2E8F0)),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                            color: dotColor, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${v.id} · ${v.category}',
                        style: GoogleFonts.outfit(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: isSel ? Colors.white : const Color(0xFF1E293B),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        // Selected Vehicle OBU Cockpit Telemetry Card
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: selected.isCrashed ||
                      selected.isAttacking ||
                      selected.securityStatus == 'MALICIOUS'
                  ? const Color(0xFFFEF2F2)
                  : (selected.securityStatus == 'SUSPICIOUS'
                      ? const Color(0xFFFFFBEB)
                      : const Color(0xFFF8FAFC)),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected.isCrashed ||
                        selected.isAttacking ||
                        selected.securityStatus == 'MALICIOUS'
                    ? const Color(0xFFFCA5A5)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: selected.color.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        selected.role == 'police'
                            ? Icons.local_police_rounded
                            : (selected.role == 'ambulance'
                                ? Icons.local_hospital_rounded
                                : Icons.directions_car_rounded),
                        size: 16,
                        color: selected.color,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${selected.id} [${selected.licensePlate}] · ${selected.category}',
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: const Color(0xFF0F172A),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '$area ($road) · GPS ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
                            style: GoogleFonts.outfit(
                              fontSize: 10,
                              color: const Color(0xFF64748B),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    // Security Status & Trust Pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: selected.trustScore >= 75
                            ? const Color(0xFFDCFCE7)
                            : (selected.trustScore >= 50
                                ? const Color(0xFFFEF3C7)
                                : const Color(0xFFFEE2E2)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${selected.securityStatus} · ${selected.trustScore.toStringAsFixed(0)}%',
                        style: GoogleFonts.outfit(
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                          color: selected.trustScore >= 75
                              ? const Color(0xFF166534)
                              : (selected.trustScore >= 50
                                  ? const Color(0xFF92400E)
                                  : const Color(0xFF991B1B)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Telemetry Metrics + Actions
                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _miniMetric(
                      'SPD',
                      '${selected.currentSpeedKmh.toStringAsFixed(0)} km/h${selected.isSpeedingUpToAvoid ? " ↑" : (speedDelta < -6 ? " ↓" : "")}',
                      selected.isCrashed
                          ? const Color(0xFFDC2626)
                          : (selected.isSpeedingUpToAvoid
                              ? const Color(0xFF0284C7)
                              : (speedDelta < -6
                                  ? const Color(0xFFD97706)
                                  : const Color(0xFF059669))),
                    ),
                    _miniMetric(
                      'HDG',
                      '${selected.headingDeg.toStringAsFixed(0)}° ${selected.compassDir}',
                      const Color(0xFF334155),
                    ),
                    _miniMetric(
                      'STATE',
                      selected.speedStatus,
                      selected.isCrashed || selected.isAttacking
                          ? const Color(0xFFDC2626)
                          : (selected.isSpeedingUpToAvoid
                              ? const Color(0xFF0284C7)
                              : const Color(0xFF334155)),
                    ),
                    InkWell(
                      onTap: () => notifier.toggleVehicleAutonomous(selected.id),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 4),
                        decoration: BoxDecoration(
                          color: selected.isAutonomous
                              ? const Color(0xFFEDE9FE)
                              : const Color(0xFFE2E8F0),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          selected.isAutonomous ? 'AUTO: ON' : 'AUTO: OFF',
                          style: GoogleFonts.outfit(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            color: selected.isAutonomous
                                ? const Color(0xFF6D28D9)
                                : const Color(0xFF475569),
                          ),
                        ),
                      ),
                    ),
                    if (!selected.isEmergency && !selected.isAttacking)
                      InkWell(
                        onTap: () => notifier.triggerAttack(
                          attackerId: selected.id,
                          attackType: 'Fake GPS / Position Spoofing',
                        ),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDC2626),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Send Fake Msgs',
                            style: GoogleFonts.outfit(
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    if (selected.isAttacking ||
                        selected.role == 'rogue' ||
                        sim.vehicleExplanations.containsKey(selected.id))
                      InkWell(
                        onTap: () => context.push('/driver/xai/${selected.id}'),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF7C3AED),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Explain AI (SHAP/LIME)',
                            style: GoogleFonts.outfit(
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    InkWell(
                      onTap: () => context.push('/trust/history/${selected.id}'),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F766E),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Trust Audit',
                          style: GoogleFonts.outfit(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // Section 9: Autonomous Safety Controller Telemetry Strip
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: activeRiskColor.withOpacity(0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: activeRiskColor.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'RISK: ${selected.riskStatus.label}${selected.collisionRiskType != "NONE" ? " (${selected.collisionRiskType})" : ""}',
                              style: GoogleFonts.outfit(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: activeRiskColor,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F172A),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'DECISION: ${selected.safetyDecision.label}',
                              style: GoogleFonts.outfit(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          Text(
                            'Prev ${selected.previousSpeedKmh.round()} → Cur ${selected.currentSpeedKmh.round()} → Target ${selected.targetSpeedKmh.round()} km/h',
                            style: GoogleFonts.outfit(
                              fontSize: 9.8,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                          Text(
                            'Stop ${selected.stoppingDistanceMeters.toStringAsFixed(1)}m${selected.ttcSeconds != null ? " · TTC ${selected.ttcSeconds!.toStringAsFixed(1)}s" : ""}',
                            style: GoogleFonts.outfit(
                              fontSize: 9.5,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        selected.safetyReason,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 10,
                          color: const Color(0xFF334155),
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Trust Factors — Direct(40%): ${(selected.trustFactors['direct'] ?? selected.trustScore).round()} · Hist(30%): ${(selected.trustFactors['historical'] ?? selected.trustScore).round()} · Comm(20%): ${(selected.trustFactors['communication'] ?? selected.trustScore).round()} · XAI(10%): ${(selected.trustFactors['xai'] ?? 100.0).round()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 9.2,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF475569),
                        ),
                      ),
                      if (selected.activeDriverAlert != null &&
                          selected.activeDriverAlert!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 5),
                          decoration: BoxDecoration(
                            color: selected.isRerouting
                                ? const Color(0xFFECFDF5)
                                : const Color(0xFFFFF7ED),
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(
                              color: selected.isRerouting
                                  ? const Color(0xFF6EE7B7)
                                  : const Color(0xFFFDBA74),
                            ),
                          ),
                          child: Text(
                            selected.activeDriverAlert!,
                            style: GoogleFonts.outfit(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: selected.isRerouting
                                  ? const Color(0xFF047857)
                                  : const Color(0xFF9A3412),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // 3-Way OBU Sub-Switcher: RECEIVED | SENT | SAFETY ACTION HISTORY
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          child: Row(
            children: [
              _obuSubTabBtn(
                'RECEIVED',
                'Recv (${selected.receivedMessages.length})',
              ),
              const SizedBox(width: 5),
              _obuSubTabBtn(
                'SENT',
                'Sent (${selected.sentMessages.length})',
              ),
              const SizedBox(width: 5),
              _obuSubTabBtn(
                'SAFETY',
                'Safety (${selected.actionHistory.length})',
              ),
            ],
          ),
        ),
        const Divider(height: 8, color: Color(0xFFE2E8F0)),

        // Sent / Received message list OR Autonomous Safety Action History
        Expanded(
          child: _obuSubTab == 'SAFETY'
              ? (selected.actionHistory.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Monitoring autonomous collision safety for ${selected.id}. Action transitions (Maintain / Safe Accelerate / Decelerate / Brake / Stop) will log here.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
                      itemCount: selected.actionHistory.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (context, idx) {
                        final act = selected.actionHistory[idx];
                        final c = riskColor(act.riskStatus);
                        return Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.withOpacity(0.35)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${act.decision.label} · ${act.riskStatus.label}${act.riskType != "NONE" ? " (${act.riskType})" : ""}',
                                    style: GoogleFonts.outfit(
                                      fontSize: 10.8,
                                      fontWeight: FontWeight.bold,
                                      color: c,
                                    ),
                                  ),
                                  Text(
                                    _fmtTime(act.timestamp),
                                    style: GoogleFonts.outfit(
                                      fontSize: 9.8,
                                      color: const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Speed: ${act.previousSpeedKmh.round()} → ${act.currentSpeedKmh.round()} → Target ${act.targetSpeedKmh.round()} km/h · Stop ${act.stoppingDistanceMeters.toStringAsFixed(1)}m${act.ttcSeconds != null ? " · TTC ${act.ttcSeconds!.toStringAsFixed(1)}s" : ""}',
                                style: GoogleFonts.outfit(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1E293B),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                act.reason,
                                style: GoogleFonts.outfit(
                                  fontSize: 10.2,
                                  color: const Color(0xFF475569),
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ))
              : (displayedMessages.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          _obuSubTab == 'SENT'
                              ? 'No outgoing BSM transmissions recorded for ${selected.id} yet.'
                              : 'Waiting for peers within 50m Haversine range to exchange BSMs with ${selected.id}...',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
                      itemCount: displayedMessages.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (context, idx) {
                        final msg = displayedMessages[idx];
                        return _buildMessageTile(msg,
                            showReceiver: _obuSubTab == 'SENT');
                      },
                    )),
        ),
      ],
    );
  }

  Widget _obuSubTabBtn(String keyVal, String label) {
    final active = _obuSubTab == keyVal;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _obuSubTab = keyVal),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: active ? Colors.white : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 2: SEPARATED 50M V2V vs V2I MULTI-HOP LOGS + PACKET STATUS COUNTERS
  // ===========================================================================
  Widget _buildV2VLogsTab(SimulationState sim) {
    final List<V2VMessageLog> filtered;
    if (_logFilter == 'V2V_50M') {
      filtered = sim.v2vLogs;
    } else if (_logFilter == 'V2I_ALERTS') {
      filtered = sim.v2iSecurityAlerts;
    } else if (_logFilter == 'ISSUES') {
      filtered = sim.v2vLogs
          .where((m) => m.deliveryStatus != V2VDeliveryStatus.accepted)
          .toList();
    } else {
      filtered = [...sim.v2iSecurityAlerts, ...sim.v2vLogs]
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    }

    return Column(
      children: [
        // Live Packet Delivery Accounting Bar (Accepted, Rejected, Dropped, Invalid, Expired)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          color: const Color(0xFFF8FAFC),
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _statPill('Acc', sim.acceptedCount, const Color(0xFF059669)),
              _statPill('Rej', sim.rejectedCount, const Color(0xFFDC2626)),
              _statPill('Drop', sim.droppedCount, const Color(0xFF64748B)),
              _statPill('Inv', sim.invalidCount, const Color(0xFF991B1B)),
              _statPill('Exp', sim.expiredCount, const Color(0xFFD97706)),
              _statPill('Links', sim.activeLinks.length, const Color(0xFF2563EB)),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFE2E8F0)),

        // Channel Separation Filter Chips (50m V2V vs Multi-Hop V2I Alerts vs Dropped/Errors)
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip('V2V_50M', '50m V2V (${sim.v2vLogs.length})'),
                const SizedBox(width: 6),
                _filterChip('V2I_ALERTS',
                    'V2I Alerts (${sim.v2iSecurityAlerts.length})'),
                const SizedBox(width: 6),
                _filterChip('ISSUES', 'Dropped / Err'),
                const SizedBox(width: 6),
                _filterChip('ALL', 'All'),
              ],
            ),
          ),
        ),
        const Divider(height: 1, color: Color(0xFFE2E8F0)),

        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    _logFilter == 'V2I_ALERTS'
                        ? 'No V2I multi-hop security alerts yet. Trigger Fake Msg Roamer or Crash.'
                        : 'No V2V logs in this category yet.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(
                        fontSize: 11.5, color: const Color(0xFF64748B)),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(10),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (context, idx) {
                    return _buildMessageTile(filtered[idx], showReceiver: true);
                  },
                ),
        ),
      ],
    );
  }

  // ===========================================================================
  // TAB 3: SAHIWAL POLICE DISPATCH & ACCIDENT REPORTS
  // ===========================================================================
  Widget _buildPoliceAndAccidentsTab(
      SimulationState sim, SimulationNotifier notifier) {
    return ListView(
      padding: const EdgeInsets.all(10),
      children: [
        // Quick Launch to Full Dedicated Police Command Dashboard + Alert Validation Demo Controls
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            InkWell(
              onTap: () => context.push('/police-command'),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E3A8A),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.local_police_rounded,
                        size: 13, color: Colors.white),
                    const SizedBox(width: 5),
                    Text(
                      'Open Police Command',
                      style: GoogleFonts.outfit(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            InkWell(
              onTap: notifier.injectUnverifiedAlertDemo,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F766E),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Test Unverified Rumor (${sim.rejectedUnverifiedAlertsCount})',
                  style: GoogleFonts.outfit(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            InkWell(
              onTap: notifier.triggerFakeEmergencyClaimDemo,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFD97706),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Test Fake Siren',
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
        const SizedBox(height: 8),

        Row(
          children: [
            const Icon(Icons.local_police_rounded,
                size: 16, color: Color(0xFF1D4ED8)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Sahiwal DPO Police Dispatch (${sim.policeReports.length})',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: const Color(0xFF1E3A8A),
                ),
              ),
            ),
            if (sim.vehicles.any((v) => v.isAttacking))
              TextButton(
                onPressed: notifier.clearAttacks,
                style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8)),
                child: Text('Resolve',
                    style: GoogleFonts.outfit(
                        fontSize: 11, fontWeight: FontWeight.bold)),
              ),
          ],
        ),
        if (sim.policeReports.isEmpty)
          Container(
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Text(
              'Sahiwal Police Lines / DPO standing by. Trigger a Fake-Msg Roamer or Reckless Speeder to dispatch POL-601 automatically.',
              style: GoogleFonts.outfit(
                  fontSize: 11, color: const Color(0xFF64748B)),
            ),
          )
        else
          ...sim.policeReports.map((r) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF93C5FD)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${r.id} · Plate ${r.offenderPlate.isNotEmpty ? r.offenderPlate : r.offenderId}',
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 11.8,
                              color: const Color(0xFF1E3A8A),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: r.status == 'RESOLVED'
                                ? const Color(0xFF059669)
                                : const Color(0xFF1D4ED8),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${r.assignedUnit} · ${r.status}',
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Offense: ${r.misbehaviorType} · Roaming in ${r.areaName.isNotEmpty ? r.areaName : r.roadName}',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      'GPS: ${r.gpsLat.toStringAsFixed(4)}, ${r.gpsLng.toStringAsFixed(4)} · ${_fmtTime(r.timestamp)}${r.distanceToTargetMeters != null ? " · Dist ${r.distanceToTargetMeters!.toStringAsFixed(0)}m" : ""}',
                      style: GoogleFonts.outfit(
                          fontSize: 10, color: const Color(0xFF475569)),
                    ),
                    if (r.patrolRoute.isNotEmpty)
                      Text(
                        'Patrol Route: ${r.patrolRoute.join(" → ")}',
                        style: GoogleFonts.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1E3A8A)),
                      ),
                    if (r.roamingAreaHistory.isNotEmpty)
                      Text(
                        'Roaming History: ${r.roamingAreaHistory.map((e) => e.areaName).take(3).join(" ← ")}',
                        style: GoogleFonts.outfit(
                            fontSize: 9.8, color: const Color(0xFF64748B)),
                      ),
                    const SizedBox(height: 3),
                    Text(
                      r.evidence,
                      style: GoogleFonts.outfit(
                          fontSize: 10.5, color: const Color(0xFF334155)),
                    ),
                  ],
                ),
              )),

        const SizedBox(height: 6),
        Row(
          children: [
            const Icon(Icons.local_hospital_rounded,
                size: 16, color: Color(0xFFDC2626)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Rescue 1122 Emergency SOS Alerts (${sim.rescueAlerts.length})',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: const Color(0xFF991B1B),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (sim.rescueAlerts.isEmpty)
          Container(
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Text(
              'Rescue 1122 standing by. Automatic SOS with accident GPS & affected vehicle details triggers upon collision detection.',
              style: GoogleFonts.outfit(
                  fontSize: 11, color: const Color(0xFF64748B)),
            ),
          )
        else
          ...sim.rescueAlerts.map((ra) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFCA5A5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${ra.id} · Affected [${ra.affectedPlate}] (${ra.affectedVehicleId})',
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 11.6,
                              color: const Color(0xFF991B1B),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: ra.status == 'ON_SCENE' ||
                                    ra.status == 'RESOLVED'
                                ? const Color(0xFF059669)
                                : const Color(0xFFDC2626),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${ra.assignedUnit} · ${ra.status}',
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${ra.locationName} (${ra.roadName}) · GPS ${ra.gpsLat.toStringAsFixed(4)}, ${ra.gpsLng.toStringAsFixed(4)} · ${_fmtTime(ra.timestamp)}',
                      style: GoogleFonts.outfit(
                          fontSize: 10, color: const Color(0xFF475569)),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      ra.details,
                      style: GoogleFonts.outfit(
                          fontSize: 10.5, color: const Color(0xFF334155)),
                    ),
                  ],
                ),
              )),

        const SizedBox(height: 6),
        Row(
          children: [
            const Icon(Icons.car_crash_rounded,
                size: 16, color: Color(0xFFEA580C)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Overlap Accident Reports (${sim.accidentReports.length})',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: const Color(0xFF9A3412),
                ),
              ),
            ),
            if (sim.vehicles.any((v) => v.isCrashed))
              TextButton(
                onPressed: notifier.clearAccidents,
                style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8)),
                child: Text('Clear Crash',
                    style: GoogleFonts.outfit(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFDC2626))),
              ),
          ],
        ),
        if (sim.accidentReports.isEmpty)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Text(
              'Zero collisions recorded. Run "Demo Scenarios → Organic Collision" or turn Auto Speed OFF with Reckless Speeder.',
              style: GoogleFonts.outfit(
                  fontSize: 11, color: const Color(0xFF64748B)),
            ),
          )
        else
          ...sim.accidentReports.map((a) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFDBA74)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${a.id} · Plates ${a.involvedPlates.isNotEmpty ? a.involvedPlates.join(" & ") : a.involvedVehicleIds.join(" & ")}',
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 11.8,
                              color: const Color(0xFF9A3412),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDC2626),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'CARS STOPPED',
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${a.areaName.isNotEmpty ? "${a.areaName} · " : ""}${a.roadName} · GPS (${a.gpsLat.toStringAsFixed(4)}, ${a.gpsLng.toStringAsFixed(4)}) · ${_fmtTime(a.timestamp)}',
                      style: GoogleFonts.outfit(
                          fontSize: 10.5, color: const Color(0xFF475569)),
                    ),
                    if (a.involvedSpeedsKmh.isNotEmpty)
                      Text(
                        'Pre-Impact Speeds: ${a.involvedSpeedsKmh.entries.map((e) => "${e.key} ${e.value.round()} km/h").join(" | ")} · ${a.collisionModel}',
                        style: GoogleFonts.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF9A3412)),
                      ),
                    Text(
                      'V2I notified ${a.notifiedVehiclesCount} vehicles · Police Informed: ${a.policeNotified ? "YES" : "NO"}',
                      style: GoogleFonts.outfit(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF0F172A)),
                    ),
                  ],
                ),
              )),
      ],
    );
  }

  Widget _buildMessageTile(V2VMessageLog msg, {required bool showReceiver}) {
    final Color statusColor;
    switch (msg.deliveryStatus) {
      case V2VDeliveryStatus.accepted:
        statusColor = msg.isNetworkWide
            ? const Color(0xFFDC2626)
            : const Color(0xFF059669);
        break;
      case V2VDeliveryStatus.rejected:
        statusColor = const Color(0xFFDC2626);
        break;
      case V2VDeliveryStatus.invalid:
        statusColor = const Color(0xFF991B1B);
        break;
      case V2VDeliveryStatus.expired:
        statusColor = const Color(0xFFD97706);
        break;
      case V2VDeliveryStatus.dropped:
        statusColor = const Color(0xFF64748B);
        break;
    }

    final isV2i = msg.channel == 'V2I_MULTIHOP';
    final Color bg = isV2i
        ? const Color(0xFFFEF2F2)
        : (msg.deliveryStatus == V2VDeliveryStatus.accepted
            ? const Color(0xFFF8FAFC)
            : statusColor.withOpacity(0.06));

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: statusColor.withOpacity(0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                decoration: BoxDecoration(
                  color: isV2i ? const Color(0xFF7C3AED) : statusColor,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  isV2i
                      ? 'V2I MULTI-HOP'
                      : '${msg.distanceMeters.toStringAsFixed(1)}m',
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 8.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  showReceiver
                      ? '${msg.senderId}${msg.senderPlate.isNotEmpty ? " [${msg.senderPlate}]" : ""} → ${msg.receiverId}'
                      : 'From ${msg.senderId}${msg.senderPlate.isNotEmpty ? " [${msg.senderPlate}]" : ""}',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    fontSize: 10.5,
                    color: const Color(0xFF0F172A),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  msg.deliveryStatus.label,
                  style: GoogleFonts.outfit(
                    fontSize: 8.5,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                _fmtTime(msg.timestamp),
                style: GoogleFonts.outfit(
                    fontSize: 9, color: const Color(0xFF64748B)),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${msg.id} · ${msg.payloadText}',
            style: GoogleFonts.outfit(
              fontSize: 10.2,
              color: const Color(0xFF334155),
              height: 1.25,
            ),
          ),
          if (msg.deliveryStatus != V2VDeliveryStatus.accepted || isV2i) ...[
            const SizedBox(height: 2),
            Text(
              msg.statusReason,
              style: GoogleFonts.outfit(
                fontSize: 9.2,
                fontWeight: FontWeight.w600,
                color: statusColor,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statPill(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.30)),
      ),
      child: Text(
        '$label: $count',
        style: GoogleFonts.outfit(
          fontSize: 9.5,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _miniMetric(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: GoogleFonts.outfit(
                fontSize: 9.5, color: const Color(0xFF64748B)),
          ),
          Text(
            value,
            style: GoogleFonts.outfit(
                fontSize: 9.8, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String key, String label) {
    final active = _logFilter == key;
    return InkWell(
      onTap: () => setState(() => _logFilter = key),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 10.5,
            fontWeight: FontWeight.bold,
            color: active ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }
}
