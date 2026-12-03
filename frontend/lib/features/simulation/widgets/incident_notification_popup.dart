import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/features/simulation/models/simulation_models.dart';
import 'package:vanet_mobile/features/simulation/providers/simulation_provider.dart';
import 'package:vanet_mobile/features/simulation/widgets/simulation_panels.dart';

/// Clean White & Warm-Orange 3-Tab Dashboard (`Live status` | `Vehicles` | `Logs`)
/// used both in the Desktop right-side card and inside the Mobile pull-up sheet.
class IncidentNotificationPopup extends ConsumerStatefulWidget {
  final int initialTabIndex;
  final bool compactMobileMode;

  const IncidentNotificationPopup({
    super.key,
    this.initialTabIndex = 0,
    this.compactMobileMode = false,
  });

  @override
  ConsumerState<IncidentNotificationPopup> createState() =>
      _IncidentNotificationPopupState();
}

class _IncidentNotificationPopupState
    extends ConsumerState<IncidentNotificationPopup>
    with SingleTickerProviderStateMixin {
  // TRAFFIX Signature White & Warm-Orange Palette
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

  late TabController _tabController;
  String _liveMsgFilter = 'V2V'; // 'V2V' | 'Alerts' | 'Actions'
  String _logFilter = 'All'; // 'All' | 'ANPR' | 'V2V' | 'Warning' | 'Prevented' | 'OBU'

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _fmtShortClock(double sec) {
    final total = sec.floor().clamp(0, 359999);
    final m = ((total % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _fmtTime(DateTime dt) {
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _fmtCountdown(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _shortAvatar(String id) {
    final parts = id.split('-');
    if (parts.length >= 2 && parts.last.length <= 3) return parts.last;
    if (id.length <= 3) return id;
    return id.substring(0, 3).toUpperCase();
  }

  String _directionWord(String compass) {
    switch (compass) {
      case 'N':
        return 'North';
      case 'S':
        return 'South';
      case 'E':
        return 'East';
      case 'W':
        return 'West';
      default:
        return compass;
    }
  }

  String _describeRoute(SimulationState sim, SimVehicle v) {
    if (v.patrolRouteLabels.isNotEmpty) {
      return v.patrolRouteLabels.join(' → ');
    }
    if (v.destinationLabel != null && v.destinationLabel!.isNotEmpty) {
      return v.destinationLabel!;
    }
    if (v.isRerouting) return 'Outer bypass (clockwise)';
    if (v.escortedByVehicleId == 'POL-601') {
      return v.isStopped ? 'Police Station Bay 2' : 'Escort → Police Station';
    }
    if (v.escortedByVehicleId == 'AMB-701') {
      return v.isStopped ? 'Rescue 1122 Bay 2' : 'Transport → Rescue 1122';
    }
    return sim.mapPreset.nearestRoadName(v.position);
  }

  @override
  Widget build(BuildContext context) {
    final sim = ref.watch(simulationProvider);
    final notifier = ref.read(simulationProvider.notifier);

    return Container(
      decoration: widget.compactMobileMode
          ? const BoxDecoration(color: _card)
          : BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _line),
            ),
      clipBehavior: widget.compactMobileMode ? Clip.none : Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, outerConstraints) {
          if (outerConstraints.maxHeight < 48) {
            return const SizedBox.shrink();
          }
          return Column(
            children: [
              // Hide duplicate TabBar in compactMobileMode (mobile header already has pill tabs!)
              if (!widget.compactMobileMode)
                Container(
                  decoration: const BoxDecoration(
                    color: _card,
                    border: Border(bottom: BorderSide(color: _line)),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    labelColor: _brand,
                    unselectedLabelColor: _tx3,
                    indicatorColor: _brand,
                    indicatorWeight: 2.2,
                    dividerColor: Colors.transparent,
                    labelStyle: GoogleFonts.outfit(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    unselectedLabelStyle: GoogleFonts.outfit(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    tabs: [
                      const Tab(height: 44, text: 'Live status'),
                      Tab(
                        height: 44,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Flexible(
                              child: Text('Vehicles',
                                  overflow: TextOverflow.ellipsis),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '${sim.vehicles.length}',
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                color: _tx3,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Tab(height: 44, text: 'Logs'),
                    ],
                  ),
                ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildLiveStatusPane(sim, notifier),
                    _buildVehiclesPane(sim, notifier),
                    _buildLogsPane(sim),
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
  // TAB 1: LIVE STATUS / MESSAGES (White & Orange Light Feed)
  // ===========================================================================
  Widget _buildLiveStatusPane(
    SimulationState sim,
    SimulationNotifier notifier,
  ) {
    final popup = sim.incidentPopup;
    final bool hasAccident = popup != null && popup.phase != 'VIOLATION';
    final bool isCleared = popup?.roadCleared == true;

    final activeVehicles = sim.vehicles
        .where((v) =>
            !(v.isEmergency &&
                (v.interceptionStatus == 'STANDBY' ||
                    v.interceptionStatus == 'AT_STATION')))
        .toList();
    final connectedCount =
        sim.vehicles.where((v) => v.connectedPeerIds.isNotEmpty).length;
    final totalMessages = sim.v2vEventLogs.length +
        sim.v2vLogs.length +
        sim.v2iSecurityAlerts.length;

    final List<_FeedEntry> feed = [];

    if (popup != null) {
      for (final e in popup.eventHistory.take(8)) {
        final bool isAlert = e.tag == 'ACCIDENT' ||
            e.tag == 'ANPR' ||
            e.tag == 'POLICE' ||
            e.tag == 'RESCUE';
        final bool isV2V = e.tag == 'V2V';
        feed.add(_FeedEntry(
          time: e.elapsedSec > 0 ? _fmtShortClock(e.elapsedSec) : _fmtTime(e.timestamp),
          sortTime: e.timestamp,
          avatar: e.tag == 'POLICE'
              ? 'POL'
              : (e.tag == 'RESCUE' ? '112' : (isV2V ? 'V2V' : 'SYS')),
          avatarBg: e.tag == 'CLEARED'
              ? _green
              : (e.tag == 'POLICE'
                  ? const Color(0xFF1E3A8A)
                  : (e.tag == 'RESCUE' || e.tag == 'ACCIDENT' ? _red : _brand)),
          who: e.stageTitle,
          tag: e.tag == 'CLEARED'
              ? 'INFO'
              : (isAlert ? 'ALERT' : (isV2V ? 'V2V' : 'ACTION')),
          tagBg: e.tag == 'CLEARED'
              ? const Color(0xFFE5F4F8)
              : (isAlert ? _amberBg : (isV2V ? _greenBg : _brandBg)),
          tagFg: e.tag == 'CLEARED'
              ? _cyan
              : (isAlert ? _amber : (isV2V ? _green : _brand)),
          text: e.detail,
          textColor: e.tag == 'CLEARED' ? _green : null,
          categories: {isAlert ? 'Alerts' : (isV2V ? 'V2V' : 'Actions')},
        ));
      }
    }

    for (final e in sim.v2vEventLogs.take(20)) {
      final bool isPrevented = e.tag == 'PREVENTED';
      final bool isWarn = e.tag == 'V2V_WARN' || e.tag == 'V2V_BRAKE';
      final bool isRisk = e.tag == 'V2V_RISK';
      final bool isConn = e.tag == 'V2V_CONN' || e.tag == 'V2V_DISC';
      final Set<String> cats = <String>{
        if (isConn || isRisk || isWarn || isPrevented) 'V2V',
        if (isWarn) 'Alerts',
        if (isRisk || isPrevented || e.tag == 'V2V_ROUTE') 'Actions',
      };
      if (cats.isEmpty) cats.add('Actions');
      feed.add(_FeedEntry(
        time: e.elapsedSec > 0 ? _fmtShortClock(e.elapsedSec) : _fmtTime(e.timestamp),
        sortTime: e.timestamp,
        avatar: isPrevented ? 'SYS' : (isWarn ? 'SYS' : 'V2V'),
        avatarBg: isPrevented
            ? _green
            : (e.tag == 'V2V_BRAKE' ? _red : (isWarn ? _amber : _brand)),
        who: e.stageTitle,
        tag: isPrevented
            ? 'INFO'
            : (isWarn ? 'ALERT' : (isConn || isRisk ? 'V2V' : 'ACTION')),
        tagBg: isPrevented
            ? const Color(0xFFE5F4F8)
            : (isWarn ? _amberBg : (isConn || isRisk ? _greenBg : _brandBg)),
        tagFg: isPrevented
            ? _cyan
            : (isWarn ? _amber : (isConn || isRisk ? _green : _brand)),
        text: e.detail,
        textColor: isPrevented ? _green : null,
        categories: cats,
      ));
    }

    for (final m in sim.v2vLogs.take(30)) {
      final bool isWarn = m.messageType == 'COLLISION_WARNING' ||
          m.messageType == 'EMERGENCY_BRAKE';
      final bool isPrevented = m.messageType == 'ACCIDENT_PREVENTED';
      final Set<String> cats = <String>{
        'V2V',
        if (isWarn) 'Alerts',
        if (isPrevented || m.messageType == 'ALT_ROUTE_PLANNED') 'Actions',
      };
      feed.add(_FeedEntry(
        time: _fmtTime(m.timestamp),
        sortTime: m.timestamp,
        avatar: _shortAvatar(m.senderId),
        avatarBg: isPrevented ? _green : (isWarn ? _amber : _brand),
        who: '${m.senderId} → ${m.receiverId}',
        tag: isPrevented ? 'INFO' : (isWarn ? 'ALERT' : 'V2V'),
        tagBg: isPrevented
            ? const Color(0xFFE5F4F8)
            : (isWarn ? _amberBg : _greenBg),
        tagFg: isPrevented ? _cyan : (isWarn ? _amber : _green),
        text: m.payloadText,
        textColor: isPrevented ? _green : null,
        categories: cats,
      ));
    }

    // Always sort newest-first so live V2V exchanges between approaching cars appear immediately at top!
    feed.sort((a, b) => b.sortTime.compareTo(a.sortTime));

    final filtered =
        feed.where((f) => f.categories.contains(_liveMsgFilter)).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight < 64) return const SizedBox.shrink();
        return ListView(
          padding: EdgeInsets.fromLTRB(
            14,
            widget.compactMobileMode ? 6 : 14,
            14,
            14,
          ),
          children: [
            // Desktop Network Overview 3-tile strip (mobile already shows KPIs in sheet header)
            if (!widget.compactMobileMode) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Network overview',
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _tx,
                    ),
                  ),
                  Text(
                    'Connected $connectedCount · Messages $totalMessages',
                    style: GoogleFonts.outfit(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: _tx3,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: activeVehicles.take(3).toList().asMap().entries.map((entry) {
                  final idx = entry.key;
                  final v = entry.value;
                  final isLast = idx == activeVehicles.take(3).length - 1;
                  final connected = v.connectedPeerIds.isNotEmpty;
                  return Expanded(
                    child: Container(
                      margin: EdgeInsets.only(right: isLast ? 0 : 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _card,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            v.id,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _tx,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${v.currentSpeedKmh.round()} km/h · ${_directionWord(v.compassDir)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              color: _tx2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            connected ? '● Connected' : '○ Standby',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: connected ? _green : _tx3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
            ],

            // Contextual Smart-Traffic Accident / Police Station / Rescue 1122 Strip
            if (hasAccident) ...[
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: isCleared ? _greenBg : _redBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: (isCleared ? _green : _red).withOpacity(0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            isCleared
                                ? 'Accident cleared · Traffic resumed'
                                : 'Road blocked (${_fmtCountdown(popup.blockageRemainingSeconds)})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isCleared ? _green : _red,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: notifier.runSmartTrafficAccidentScenario,
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            child: Text(
                              'Replay ↻',
                              style: GoogleFonts.outfit(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: _brand,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: _miniAgencyChip(
                            title: 'Police Station',
                            status: popup.policeStatus ?? 'REPORT RECEIVED',
                            color: const Color(0xFF1E3A8A),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _miniAgencyChip(
                            title: 'Rescue 1122',
                            status: popup.rescueStatus ?? 'SOS RECEIVED',
                            color: _red,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Vehicle Messages Header + Orange-Accented Filter Pills
            if (!widget.compactMobileMode) ...[
              Text(
                'Vehicle messages',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _tx,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: ['V2V', 'Alerts', 'Actions'].map((label) {
                final on = _liveMsgFilter == label;
                return InkWell(
                  onTap: () => setState(() => _liveMsgFilter = label),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                    decoration: BoxDecoration(
                      color: on ? _brandBg : _card,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: on ? _brandBorder : _line,
                      ),
                    ),
                    child: Text(
                      label,
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: on ? _brand : _tx2,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 6),

            // Clean Light Message Feed (Mobile style: left short ID, right timestamp!)
            if (filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'Waiting for vehicle V2V messages...',
                  style: GoogleFonts.outfit(fontSize: 12.5, color: _tx3),
                ),
              )
            else
              ...filtered.take(24).map((m) => _buildMessageRow(m)),
          ],
        );
      },
    );
  }

  Widget _miniAgencyChip({
    required String title,
    required String status,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          Text(
            status,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: _tx,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageRow(_FeedEntry m) {
    if (widget.compactMobileMode) {
      // Mobile mockup layout: [101]  VEH-101 → VEH-102  V2V    01:15
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: _line)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 34,
              child: Text(
                m.avatar,
                style: GoogleFonts.outfit(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _tx3,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              m.who,
                              style: GoogleFonts.outfit(
                                fontSize: 12.8,
                                fontWeight: FontWeight.w700,
                                color: _tx,
                              ),
                            ),
                            Text(
                              m.tag,
                              style: GoogleFonts.outfit(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: m.tagFg,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        m.time,
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          color: _tx3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    m.text,
                    style: GoogleFonts.outfit(
                      fontSize: 12.2,
                      fontWeight: m.textColor != null
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: m.textColor ?? _tx2,
                      height: 1.32,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Desktop clean light feed row
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 44,
            child: Text(
              m.time,
              style: GoogleFonts.outfit(
                fontSize: 11.5,
                color: _tx3,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: m.avatarBg,
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Text(
              m.avatar,
              style: GoogleFonts.outfit(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 3,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      m.who,
                      style: GoogleFonts.outfit(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _tx,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: m.tagBg,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        m.tag,
                        style: GoogleFonts.outfit(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: m.tagFg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  m.text,
                  style: GoogleFonts.outfit(
                    fontSize: 12.2,
                    fontWeight:
                        m.textColor != null ? FontWeight.w600 : FontWeight.w400,
                    color: m.textColor ?? _tx2,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // TAB 2: VEHICLES (Clean Minimal Rows on Mobile / Accordion Cards on Desktop)
  // ===========================================================================
  Widget _buildVehiclesPane(
    SimulationState sim,
    SimulationNotifier notifier,
  ) {
    return ListView.separated(
      padding: EdgeInsets.all(widget.compactMobileMode ? 12 : 14),
      itemCount: sim.vehicles.length,
      separatorBuilder: (_, __) =>
          SizedBox(height: widget.compactMobileMode ? 0 : 8),
      itemBuilder: (context, index) {
        final v = sim.vehicles[index];
        final isSel = v.id == sim.selectedVehicleId;
        final routeStr = _describeRoute(sim, v);

        final Color riskBg;
        final Color riskFg;
        final String riskLabel;
        if (v.isCrashed || v.riskStatus == SafetyRiskStatus.critical) {
          riskBg = _redBg;
          riskFg = _red;
          riskLabel = v.isCrashed
              ? 'Crash'
              : 'High${v.ttcSeconds != null ? " · ${v.ttcSeconds!.toStringAsFixed(1)}s" : ""}';
        } else if (v.riskStatus == SafetyRiskStatus.warning ||
            v.isSpeedReducedForAccident) {
          riskBg = _brandBg;
          riskFg = _brand;
          riskLabel =
              'Medium${v.ttcSeconds != null ? " · ${v.ttcSeconds!.toStringAsFixed(1)}s" : ""}';
        } else if (v.riskStatus == SafetyRiskStatus.caution) {
          riskBg = _amberBg;
          riskFg = _amber;
          riskLabel = 'Low';
        } else {
          riskBg = _greenBg;
          riskFg = _green;
          riskLabel = v.isEmergency ? 'Emergency' : 'Safe';
        }

        final Color avatarBg = v.role == 'police'
            ? const Color(0xFF1E3A8A)
            : (v.role == 'ambulance' || v.isRedLightViolator
                ? _red
                : (v.id == 'VEH-101' ? _brand : v.color));

        return InkWell(
          onTap: () => notifier.selectVehicle(v.id),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: widget.compactMobileMode ? 6 : 10,
              vertical: widget.compactMobileMode ? 11 : 10,
            ),
            decoration: widget.compactMobileMode
                ? BoxDecoration(
                    color: isSel ? _brandBg.withOpacity(0.55) : _card,
                    border: const Border(bottom: BorderSide(color: _line)),
                  )
                : BoxDecoration(
                    color: isSel ? _brandBg.withOpacity(0.55) : _card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSel ? _brandBorder : _line,
                    ),
                  ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (widget.compactMobileMode)
                      SizedBox(
                        width: 34,
                        child: Text(
                          _shortAvatar(v.id),
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _tx3,
                          ),
                        ),
                      )
                    else
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: avatarBg,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _shortAvatar(v.id),
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            v.id,
                            style: GoogleFonts.outfit(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: _tx,
                            ),
                          ),
                          Text(
                            widget.compactMobileMode
                                ? '${v.currentSpeedKmh.round()} km/h · ${_directionWord(v.compassDir)}'
                                : '${v.licensePlate} · ${v.currentSpeedKmh.round()} km/h ${_directionWord(v.compassDir)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 11.8,
                              color: _tx3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (widget.compactMobileMode)
                      Text(
                        riskLabel,
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: riskFg,
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: riskBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          riskLabel,
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: riskFg,
                          ),
                        ),
                      ),
                  ],
                ),
                if (isSel) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.only(top: 8),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: _line)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Plate: ${v.licensePlate} · Route: $routeStr · Pos (${v.position.dx.round()}, ${v.position.dy.round()})',
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            color: _tx2,
                            height: 1.4,
                          ),
                        ),
                        Text(
                          'Status: ${v.speedStatus}',
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            color: _tx2,
                            height: 1.4,
                          ),
                        ),
                        Text(
                          'Peers: ${v.connectedPeerIds.isEmpty ? "None in ${sim.v2vRadiusMeters.round()}m range" : v.connectedPeerIds.join(", ")}',
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: v.connectedPeerIds.isEmpty ? _tx3 : _cyan,
                            height: 1.4,
                          ),
                        ),
                      ],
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
  // TAB 3: LOGS (Clean Light System Timeline + Optional OBU/V2V Inspector)
  // ===========================================================================
  Widget _buildLogsPane(SimulationState sim) {
    final popup = sim.incidentPopup;
    final List<_TimelineRow> rows = [];

    if (popup != null) {
      for (final e in popup.eventHistory) {
        final bool isDone = e.tag == 'CLEARED';
        final bool isWarn = e.tag == 'ACCIDENT' || e.tag == 'ANPR';
        rows.add(_TimelineRow(
          time: e.elapsedSec > 0
              ? _fmtShortClock(e.elapsedSec)
              : _fmtTime(e.timestamp),
          sortTime: e.timestamp,
          symbol: isDone ? '✓' : (isWarn ? '!' : '★'),
          badgeColor: isDone
              ? _green
              : (e.tag == 'POLICE'
                  ? const Color(0xFF1E3A8A)
                  : (e.tag == 'RESCUE' || e.tag == 'ACCIDENT' ? _red : _brand)),
          title: e.stageTitle,
          detail: e.detail,
          cat: e.tag == 'ANPR'
              ? 'ANPR'
              : (isDone ? 'Prevented' : (isWarn ? 'Warning' : 'V2V')),
        ));
      }
    }

    for (final e in sim.v2vEventLogs) {
      final bool isPrev = e.tag == 'PREVENTED';
      final bool isWarn = e.tag == 'V2V_WARN' || e.tag == 'V2V_BRAKE';
      rows.add(_TimelineRow(
        time: e.elapsedSec > 0
            ? _fmtShortClock(e.elapsedSec)
            : _fmtTime(e.timestamp),
        sortTime: e.timestamp,
        symbol: isPrev ? '✓' : (isWarn ? '!' : '↔'),
        badgeColor: isPrev
            ? _green
            : (e.tag == 'V2V_BRAKE' ? _red : (isWarn ? _brand : _cyan)),
        title: e.stageTitle,
        detail: e.detail,
        cat: isPrev ? 'Prevented' : (isWarn ? 'Warning' : 'V2V'),
      ));
    }

    for (final m in sim.v2vLogs.take(35)) {
      final bool isWarn = m.messageType == 'COLLISION_WARNING' ||
          m.messageType == 'EMERGENCY_BRAKE';
      final bool isPrev = m.messageType == 'ACCIDENT_PREVENTED';
      rows.add(_TimelineRow(
        time: _fmtTime(m.timestamp),
        sortTime: m.timestamp,
        symbol: isPrev ? '✓' : (isWarn ? '!' : '↔'),
        badgeColor: isPrev
            ? _green
            : (isWarn ? _brand : (m.accepted ? _cyan : _red)),
        title: '${m.senderId} → ${m.receiverId} (${m.messageType})',
        detail: m.payloadText,
        cat: isPrev ? 'Prevented' : (isWarn ? 'Warning' : 'V2V'),
      ));
    }

    rows.sort((a, b) => b.sortTime.compareTo(a.sortTime));

    final filtered = _logFilter == 'All'
        ? rows
        : rows.where((r) => r.cat == _logFilter).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight < 124) return const SizedBox.shrink();
        return Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                14,
                widget.compactMobileMode ? 6 : 14,
                14,
                8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'System timeline',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _tx,
                        ),
                      ),
                      Text(
                        '${rows.length} events',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: _tx3,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      'All',
                      'ANPR',
                      'V2V',
                      'Warning',
                      'Prevented',
                      'OBU',
                    ].map((label) {
                      final on = _logFilter == label;
                      return InkWell(
                        onTap: () => setState(() => _logFilter = label),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: on ? _brandBg : _card,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: on ? _brandBorder : _line,
                            ),
                          ),
                          child: Text(
                            label,
                            style: GoogleFonts.outfit(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: on ? _brand : _tx2,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            if (_logFilter == 'OBU')
              const Expanded(child: SimulationInspectorPanel())
            else
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'No events in this category yet.',
                          style: GoogleFonts.outfit(fontSize: 12.5, color: _tx3),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                        itemCount: filtered.length,
                        itemBuilder: (context, idx) {
                          final r = filtered[idx];
                          return Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: const BoxDecoration(
                              border: Border(bottom: BorderSide(color: _line)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 42,
                                  child: Text(
                                    r.time,
                                    style: GoogleFonts.outfit(
                                      fontSize: 11.5,
                                      color: _tx3,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: r.badgeColor,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    r.symbol,
                                    style: GoogleFonts.outfit(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r.title,
                                        style: GoogleFonts.outfit(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: _tx,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        r.detail,
                                        style: GoogleFonts.outfit(
                                          fontSize: 12,
                                          color: _tx2,
                                          height: 1.3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
          ],
        );
      },
    );
  }
}

class _FeedEntry {
  final String time;
  final DateTime sortTime;
  final String avatar;
  final Color avatarBg;
  final String who;
  final String tag;
  final Color tagBg;
  final Color tagFg;
  final String text;
  final Color? textColor;
  final Set<String> categories;

  const _FeedEntry({
    required this.time,
    required this.sortTime,
    required this.avatar,
    required this.avatarBg,
    required this.who,
    required this.tag,
    required this.tagBg,
    required this.tagFg,
    required this.text,
    this.textColor,
    required this.categories,
  });
}

class _TimelineRow {
  final String time;
  final DateTime sortTime;
  final String symbol;
  final Color badgeColor;
  final String title;
  final String detail;
  final String cat;

  const _TimelineRow({
    required this.time,
    required this.sortTime,
    required this.symbol,
    required this.badgeColor,
    required this.title,
    required this.detail,
    required this.cat,
  });
}
