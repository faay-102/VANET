import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';

class DriverSafeRouteScreen extends StatelessWidget {
  const DriverSafeRouteScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
            // Destination & Route Summary Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.my_location_rounded, color: AppTheme.primary, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Origin: Simulation Node A (Highway Sector 1)',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13.5),
                        ),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.only(left: 9),
                    child: SizedBox(
                      height: 16,
                      child: VerticalDivider(color: AppTheme.border, thickness: 1.5),
                    ),
                  ),
                  Row(
                    children: [
                      const Icon(Icons.location_on_rounded, color: AppTheme.error, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Destination: Simulation Node F (Emergency Hub)',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13.5),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Route Comparison (Primary Safe Route vs Blocked / Compromised Route)
            Text(
              'Recommended Safe Trajectory',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 10),

            _routeOptionCard(
              title: 'Detour Route — A → B → C → F (Recommended)',
              via: 'Avoids blocked Road D-C & low-trust nodes via Corridor B-C',
              eta: '6 mins (4.8 km)',
              trustRating: '99% Verified Safe Nodes',
              trustColor: AppTheme.safe,
              isRecommended: true,
              algorithm: 'Computed via Dijkstra (A* benchmarked): Cost = 0.40·Distance + 0.40·Traffic + 0.20·AccidentRisk',
            ),

            const SizedBox(height: 12),

            _routeOptionCard(
              title: 'Primary Route — A → D → C → F (Blocked / Risk)',
              via: 'Via Road Segment D-C (Active Accident Blockage)',
              eta: '14 mins (5.2 km)',
              trustRating: '52% High Risk (Active Blockage & Anomalies)',
              trustColor: AppTheme.error,
              isRecommended: false,
              algorithm: 'Segment ROAD_DC flagged for collision blockage and suspicious telemetry alerts.',
            ),
          ],
        ),
      ),
    );
  }

  Widget _routeOptionCard({
    required String title,
    required String via,
    required String eta,
    required String trustRating,
    required Color trustColor,
    required bool isRecommended,
    required String algorithm,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isRecommended ? AppTheme.surface : AppTheme.secondarySurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isRecommended ? AppTheme.safe : AppTheme.border,
          width: isRecommended ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(title, style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13.5)),
              ),
              if (isRecommended)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: AppTheme.safe, borderRadius: BorderRadius.circular(4)),
                  child: Text('OPTIMAL', style: GoogleFonts.outfit(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold)),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(via, style: GoogleFonts.outfit(fontSize: 12, color: AppTheme.textSecondary)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(eta, style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  trustRating,
                  style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 11.5, color: trustColor),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const Divider(height: 16),
          Text(algorithm, style: GoogleFonts.outfit(fontSize: 11, color: AppTheme.textSecondary, fontStyle: FontStyle.italic)),
        ],
      ),
    );
  }
}
