import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/models/route_model.dart';
import 'package:vanet_mobile/services/vanet_api_service.dart';

class DriverSafeRouteScreen extends ConsumerStatefulWidget {
  const DriverSafeRouteScreen({super.key});

  @override
  ConsumerState<DriverSafeRouteScreen> createState() =>
      _DriverSafeRouteScreenState();
}

class _DriverSafeRouteScreenState extends ConsumerState<DriverSafeRouteScreen> {
  final VanetApiService _api = VanetApiService();
  bool _blockBC = true; // Farid Town Road (matches Sahiwal backend default)
  bool _blockDC = false; // High Street West
  bool _blockCF = false; // DHQ Hospital Road
  bool _isLoading = false;
  bool _isLiveBackend = false;
  RouteModel? _liveRoute;

  @override
  void initState() {
    super.initState();
    _fetchLiveSahiwalRoute();
  }

  List<String> get _blockedRoadIds => [
        if (_blockBC) 'ROAD_BC',
        if (_blockDC) 'ROAD_DC',
        if (_blockCF) 'ROAD_CF',
      ];

  Future<void> _fetchLiveSahiwalRoute() async {
    setState(() => _isLoading = true);
    final result = await _api.getRecommendedRoute(
      vehicleId: 'VEH_101',
      source: 'A', // Police Lines / GT Road Gate
      destination: 'F', // DHQ Teaching Hospital Sahiwal
      vehicleType: 'Standard',
      blockedRoads: _blockedRoadIds,
    );
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _liveRoute = result;
      _isLiveBackend = result != null;
    });
  }

  List<String> get _activePath {
    if (_liveRoute != null && _liveRoute!.recommendedPath.isNotEmpty) {
      return _liveRoute!.recommendedPath;
    }
    // Local Sahiwal Dijkstra fallback matching backend graph_builder.py edges
    if (!_blockDC && !_blockCF) return ['A', 'D', 'C', 'F'];
    if (!_blockDC && _blockCF) return ['A', 'D', 'C', 'E', 'F'];
    if (!_blockBC && !_blockCF) return ['A', 'B', 'C', 'F'];
    if (!_blockBC && _blockCF) return ['A', 'B', 'C', 'E', 'F'];
    return ['A', 'D', 'C', 'E', 'F'];
  }

  List<String> get _activePathNames {
    if (_liveRoute != null && _liveRoute!.displayRecommendedNames.isNotEmpty) {
      return _liveRoute!.displayRecommendedNames;
    }
    return _activePath
        .map((n) => RouteModel.sahiwalNodeLabels[n] ?? n)
        .toList();
  }

  String get _etaLabel {
    if (_liveRoute != null) {
      return '${_liveRoute!.eta} · ${_liveRoute!.distance}';
    }
    return _blockCF ? '11.4 mins · 14.0 km' : '8.2 mins · 13.3 km';
  }

  String get _routeStatus {
    if (_liveRoute != null) return _liveRoute!.recommendationReason;
    if (_blockedRoadIds.isEmpty) {
      return 'Optimal Sahiwal Shortest Path (All Corridors Clear)';
    }
    return 'Sahiwal Detour Active — Avoiding ${_blockedRoadIds.join(", ")}';
  }

  @override
  Widget build(BuildContext context) {
    final path = _activePath;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          'Sahiwal AI Safe Routing',
          style: GoogleFonts.outfit(
            fontSize: 18,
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
            // Live Backend Solver Pill
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Sahiwal City Corridor (Police Lines → DHQ Hospital)',
                    style: GoogleFonts.outfit(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (_isLiveBackend ? AppTheme.safe : AppTheme.warning)
                        .withOpacity(0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _isLiveBackend ? 'LIVE DIJKSTRA/A*' : 'LOCAL FALLBACK',
                    style: GoogleFonts.outfit(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: _isLiveBackend ? AppTheme.safe : AppTheme.warning,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Interactive Sahiwal 6-Node NetworkX Graph Visualizer
            Container(
              height: 270,
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFF1E293B), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.14),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Stack(
                  children: [
                    CustomPaint(
                      size: const Size(double.infinity, 270),
                      painter: _SahiwalDijkstraGraphPainter(
                        activePath: path,
                        blockBC: _blockBC,
                        blockDC: _blockDC,
                        blockCF: _blockCF,
                      ),
                    ),
                    if (_isLoading)
                      const Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: LinearProgressIndicator(minHeight: 3),
                      ),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withOpacity(0.20),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: const Color(0xFF10B981).withOpacity(0.6)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.alt_route_rounded,
                                size: 14, color: Color(0xFF34D399)),
                            const SizedBox(width: 5),
                            Text(
                              path.join(' → '),
                              style: GoogleFonts.outfit(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _etaLabel,
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            Text(
              'Simulate Sahiwal Road Blockages (Live FastAPI Dijkstra)',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                fontSize: 14.5,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 10),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _roadToggleChip(
                  label: 'Farid Town Rd (B-C)',
                  isBlocked: _blockBC,
                  onTap: () {
                    setState(() => _blockBC = !_blockBC);
                    _fetchLiveSahiwalRoute();
                  },
                ),
                _roadToggleChip(
                  label: 'High St West (D-C)',
                  isBlocked: _blockDC,
                  onTap: () {
                    setState(() => _blockDC = !_blockDC);
                    _fetchLiveSahiwalRoute();
                  },
                ),
                _roadToggleChip(
                  label: 'DHQ Hospital Rd (C-F)',
                  isBlocked: _blockCF,
                  onTap: () {
                    setState(() => _blockCF = !_blockCF);
                    _fetchLiveSahiwalRoute();
                  },
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Active Route Summary Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border:
                    Border.all(color: AppTheme.safe.withOpacity(0.5), width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.safe.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.navigation_rounded,
                            color: AppTheme.safe, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _activePathNames.join(' → '),
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _routeStatus,
                              style: GoogleFonts.outfit(
                                fontSize: 11.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _weightBadge('Distance', '40%', const Color(0xFF2563EB)),
                      _weightBadge('Traffic', '40%', const Color(0xFFD97706)),
                      _weightBadge('Accident', '20%', const Color(0xFFDC2626)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roadToggleChip({
    required String label,
    required bool isBlocked,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        decoration: BoxDecoration(
          color: isBlocked ? AppTheme.error.withOpacity(0.12) : AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isBlocked ? AppTheme.error : AppTheme.border,
            width: isBlocked ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isBlocked
                  ? Icons.block_rounded
                  : Icons.check_circle_outline_rounded,
              size: 16,
              color: isBlocked ? AppTheme.error : AppTheme.safe,
            ),
            const SizedBox(width: 6),
            Text(
              isBlocked ? '$label (Blocked)' : label,
              style: GoogleFonts.outfit(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: isBlocked ? AppTheme.error : AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _weightBadge(String label, String pct, Color color) {
    return Column(
      children: [
        Text(
          pct,
          style: GoogleFonts.outfit(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 11,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _SahiwalDijkstraGraphPainter extends CustomPainter {
  final List<String> activePath;
  final bool blockBC;
  final bool blockDC;
  final bool blockCF;

  _SahiwalDijkstraGraphPainter({
    required this.activePath,
    required this.blockBC,
    required this.blockDC,
    required this.blockCF,
  });

  bool _isEdgeInPath(String u, String v) {
    for (int i = 0; i < activePath.length - 1; i++) {
      final a = activePath[i];
      final b = activePath[i + 1];
      if ((a == u && b == v) || (a == v && b == u)) return true;
    }
    return false;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final nodes = <String, Offset>{
      'A': Offset(size.width * 0.12, size.height * 0.56),
      'B': Offset(size.width * 0.36, size.height * 0.28),
      'D': Offset(size.width * 0.36, size.height * 0.80),
      'C': Offset(size.width * 0.58, size.height * 0.56),
      'E': Offset(size.width * 0.72, size.height * 0.26),
      'F': Offset(size.width * 0.88, size.height * 0.56),
    };

    // Exact match to backend/app/services/routing/graph_builder.py edges!
    final edges = [
      ['A', 'B'], // GT Road North
      ['A', 'D'], // Stadium Rd
      ['B', 'C'], // Farid Town Rd
      ['D', 'C'], // High Street West
      ['C', 'E'], // High Street East
      ['C', 'F'], // DHQ Hospital Rd
      ['E', 'F'], // Jail Rd / Pull Bazar
    ];

    for (final e in edges) {
      final u = e[0];
      final v = e[1];
      final p1 = nodes[u]!;
      final p2 = nodes[v]!;
      final isBlocked = (u == 'B' && v == 'C' && blockBC) ||
          (u == 'D' && v == 'C' && blockDC) ||
          (u == 'C' && v == 'F' && blockCF);
      final isActive = _isEdgeInPath(u, v);

      if (isActive) {
        canvas.drawLine(
          p1,
          p2,
          Paint()
            ..color = const Color(0xFF10B981).withOpacity(0.35)
            ..strokeWidth = 10.0
            ..strokeCap = StrokeCap.round,
        );
      }

      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = isBlocked
              ? const Color(0xFFEF4444)
              : (isActive ? const Color(0xFF34D399) : const Color(0xFF475569))
          ..strokeWidth = isActive ? 4.0 : (isBlocked ? 3.0 : 2.0)
          ..strokeCap = StrokeCap.round,
      );

      if (isBlocked) {
        final mid = Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2);
        canvas.drawCircle(mid, 10, Paint()..color = const Color(0xFFDC2626));
        final tp = TextPainter(
          text: TextSpan(
            text: '✕',
            style: GoogleFonts.outfit(
                color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, mid.translate(-tp.width / 2, -tp.height / 2));
      }
    }

    nodes.forEach((id, pos) {
      final isInPath = activePath.contains(id);
      final isEndpoint = id == 'A' || id == 'F';
      final fillColor = id == 'A'
          ? const Color(0xFF3B82F6)
          : (id == 'F'
              ? const Color(0xFFE45D3F)
              : (isInPath ? const Color(0xFF10B981) : const Color(0xFF334155)));

      canvas.drawCircle(pos, isEndpoint ? 16.0 : 13.5, Paint()..color = fillColor);
      canvas.drawCircle(
        pos,
        isEndpoint ? 16.0 : 13.5,
        Paint()
          ..color = Colors.white.withOpacity(0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );

      final tp = TextPainter(
        text: TextSpan(
          text: id,
          style: GoogleFonts.outfit(
            color: Colors.white,
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos.translate(-tp.width / 2, -tp.height / 2));

      // Sahiwal Junction Short Name under node
      final label = RouteModel.sahiwalNodeLabels[id] ?? id;
      final ltp = TextPainter(
        text: TextSpan(
          text: label,
          style: GoogleFonts.outfit(
            color: Colors.white.withOpacity(0.85),
            fontSize: 9.0,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      ltp.paint(canvas, pos.translate(-ltp.width / 2, 18));
    });
  }

  @override
  bool shouldRepaint(covariant _SahiwalDijkstraGraphPainter oldDelegate) => true;
}
