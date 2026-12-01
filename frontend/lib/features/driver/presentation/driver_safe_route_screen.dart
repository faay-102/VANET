import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';

class DriverSafeRouteScreen extends StatefulWidget {
  const DriverSafeRouteScreen({super.key});

  @override
  State<DriverSafeRouteScreen> createState() => _DriverSafeRouteScreenState();
}

class _DriverSafeRouteScreenState extends State<DriverSafeRouteScreen> {
  bool _blockDC = true; // Matches backend active accident on ROAD_DC
  bool _blockBC = false;

  List<String> get _activePath {
    if (!_blockDC) return ['A', 'D', 'C', 'F'];
    if (!_blockBC) return ['A', 'B', 'C', 'F'];
    return ['A', 'B', 'E', 'F'];
  }

  String get _etaLabel {
    if (!_blockDC) return '4 mins · 4.1 km';
    if (!_blockBC) return '6 mins · 4.8 km';
    return '8 mins · 6.2 km';
  }

  String get _routeStatus {
    if (!_blockDC) return 'Optimal Shortest Path (All Roads Clear)';
    if (!_blockBC) return 'Detour Active — Avoiding Blocked ROAD_DC';
    return 'Emergency Fallback Detour — Avoiding D-C & B-C';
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
          'AI Safe Detour Routing',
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
            // 🔹 Interactive 6-Node VANET Graph Visualizer
            Container(
              height: 250,
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFF1E293B), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.12),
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
                      size: const Size(double.infinity, 250),
                      painter: _DijkstraGraphPainter(
                        activePath: path,
                        blockDC: _blockDC,
                        blockBC: _blockBC,
                      ),
                    ),
                    // Top-left live path pill
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withOpacity(0.18),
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
                    // Top-right ETA badge
                    Positioned(
                      top: 12,
                      right: 12,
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

            // 🔹 Interactive Accident Simulator Controls
            Text(
              'Simulate Road Blockage (Live Dijkstra)',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: _roadToggleButton(
                    label: 'Block Road D-C',
                    isBlocked: _blockDC,
                    onTap: () => setState(() => _blockDC = !_blockDC),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _roadToggleButton(
                    label: 'Block Road B-C',
                    isBlocked: _blockBC,
                    onTap: () => setState(() => _blockBC = !_blockBC),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // 🔹 Active Route Summary Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.safe.withOpacity(0.5), width: 1.5),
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
                              'Active Path: ${path.join(' → ')}',
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              _routeStatus,
                              style: GoogleFonts.outfit(
                                fontSize: 12,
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
                      _weightBadge('Accident Risk', '20%', const Color(0xFFDC2626)),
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

  Widget _roadToggleButton({
    required String label,
    required bool isBlocked,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: isBlocked
              ? AppTheme.error.withOpacity(0.12)
              : AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isBlocked ? AppTheme.error : AppTheme.border,
            width: isBlocked ? 1.6 : 1.0,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isBlocked ? Icons.block_rounded : Icons.check_circle_outline_rounded,
              size: 18,
              color: isBlocked ? AppTheme.error : AppTheme.safe,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                isBlocked ? '$label (Blocked)' : label,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isBlocked ? AppTheme.error : AppTheme.textPrimary,
                ),
                overflow: TextOverflow.ellipsis,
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

class _DijkstraGraphPainter extends CustomPainter {
  final List<String> activePath;
  final bool blockDC;
  final bool blockBC;

  _DijkstraGraphPainter({
    required this.activePath,
    required this.blockDC,
    required this.blockBC,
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
      'A': Offset(size.width * 0.12, size.height * 0.58),
      'B': Offset(size.width * 0.38, size.height * 0.30),
      'D': Offset(size.width * 0.38, size.height * 0.80),
      'C': Offset(size.width * 0.66, size.height * 0.58),
      'E': Offset(size.width * 0.66, size.height * 0.25),
      'F': Offset(size.width * 0.88, size.height * 0.55),
    };

    final edges = [
      ['A', 'B'],
      ['A', 'D'],
      ['B', 'C'],
      ['D', 'C'],
      ['B', 'E'],
      ['C', 'F'],
      ['E', 'F'],
    ];

    // Draw edges
    for (final e in edges) {
      final u = e[0];
      final v = e[1];
      final p1 = nodes[u]!;
      final p2 = nodes[v]!;
      final isBlocked =
          (u == 'D' && v == 'C' && blockDC) || (u == 'B' && v == 'C' && blockBC);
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

      // Draw Blocked X badge on blocked edges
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

    // Draw Nodes
    nodes.forEach((id, pos) {
      final isInPath = activePath.contains(id);
      final isEndpoint = id == 'A' || id == 'F';
      final fillColor = id == 'A'
          ? const Color(0xFF3B82F6)
          : (id == 'F'
              ? const Color(0xFFE45D3F)
              : (isInPath ? const Color(0xFF10B981) : const Color(0xFF334155)));

      canvas.drawCircle(
        pos,
        isEndpoint ? 17.0 : 14.0,
        Paint()..color = fillColor,
      );
      canvas.drawCircle(
        pos,
        isEndpoint ? 17.0 : 14.0,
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
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos.translate(-tp.width / 2, -tp.height / 2));
    });
  }

  @override
  bool shouldRepaint(covariant _DijkstraGraphPainter oldDelegate) => true;
}
