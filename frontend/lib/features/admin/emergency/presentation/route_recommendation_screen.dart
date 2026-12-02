import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/models/route_model.dart';
import 'package:vanet_mobile/services/vanet_api_service.dart';

class RouteRecommendationScreen extends ConsumerStatefulWidget {
  final RouteModel? route;

  const RouteRecommendationScreen({super.key, this.route});

  @override
  ConsumerState<RouteRecommendationScreen> createState() =>
      _RouteRecommendationScreenState();
}

class _RouteRecommendationScreenState
    extends ConsumerState<RouteRecommendationScreen> {
  final VanetApiService _api = VanetApiService();
  String _source = 'A';
  String _destination = 'F';
  String _vehicleType = 'Ambulance';
  String _algorithm = 'astar'; // 'astar' or 'dijkstra'
  bool _isLoading = false;
  bool _isLive = false;
  RouteModel? _route;

  @override
  void initState() {
    super.initState();
    _route = widget.route;
    _fetchLiveRoute();
  }

  Future<void> _fetchLiveRoute() async {
    if (_source == _destination) return;
    setState(() => _isLoading = true);
    final vid = _vehicleType == 'Police'
        ? 'POL-601'
        : (_vehicleType == 'Fire Brigade' ? 'FIRE-801' : 'AMB-701');
    final res = await _api.getRecommendedRoute(
      vehicleId: vid,
      source: _source,
      destination: _destination,
      vehicleType: _vehicleType,
      algorithm: _algorithm,
    );
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (res != null) {
        _route = res;
        _isLive = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeRoute = _route ??
        const RouteModel(
          vehicleId: 'AMB_404',
          type: 'Ambulance',
          city: 'Sahiwal, Punjab, Pakistan',
          distance: '13.3 km',
          eta: '8.2 mins',
          traffic: 'Moderate',
          incidentStatus: 'Blocked: ROAD_BC (Farid Town Rd)',
          recommendationReason:
              'Detoured around Farid Town Road blockage via Stadium Rd & Mission Chowk to DHQ Hospital Sahiwal.',
          recommendedPath: ['A', 'D', 'C', 'F'],
          recommendedPathNames: [
            'Police Lines',
            'Stadium Chowk',
            'Mission Chowk',
            'DHQ Hospital'
          ],
          alternativePath: ['A', 'D', 'C', 'E', 'F'],
          alternativePathNames: [
            'Police Lines',
            'Stadium Chowk',
            'Mission Chowk',
            'Pull Bazar',
            'DHQ Hospital'
          ],
          priority: 'Critical',
          isAuthenticated: true,
        );

    return Scaffold(
      backgroundColor: AppTheme.secondarySurface,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Sahiwal Emergency Routing',
          style: GoogleFonts.outfit(
            fontSize: 17.5,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: _fetchLiveRoute,
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_isLoading) ...[
              const LinearProgressIndicator(minHeight: 3),
              const SizedBox(height: 10),
            ],

            // Origin & Destination Selector Card (Sahiwal City Junctions)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Sahiwal City Corridor Solver',
                          style: GoogleFonts.outfit(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: (_isLive ? AppTheme.safe : AppTheme.warning)
                              .withOpacity(0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _isLive ? 'LIVE FASTAPI' : 'CACHED',
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: _isLive ? AppTheme.safe : AppTheme.warning,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _nodeDropdown(
                          label: 'Origin',
                          value: _source,
                          onChanged: (v) {
                            if (v == null || v == _destination) return;
                            setState(() => _source = v);
                            _fetchLiveRoute();
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _nodeDropdown(
                          label: 'Destination',
                          value: _destination,
                          onChanged: (v) {
                            if (v == null || v == _source) return;
                            setState(() => _destination = v);
                            _fetchLiveRoute();
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: Text('Ambulance',
                            style: GoogleFonts.outfit(
                                fontSize: 11, fontWeight: FontWeight.bold)),
                        selected: _vehicleType == 'Ambulance',
                        onSelected: (_) {
                          setState(() => _vehicleType = 'Ambulance');
                          _fetchLiveRoute();
                        },
                      ),
                      ChoiceChip(
                        label: Text('Police',
                            style: GoogleFonts.outfit(
                                fontSize: 11, fontWeight: FontWeight.bold)),
                        selected: _vehicleType == 'Police',
                        onSelected: (_) {
                          setState(() => _vehicleType = 'Police');
                          _fetchLiveRoute();
                        },
                      ),
                      ChoiceChip(
                        label: Text('Fire Brigade',
                            style: GoogleFonts.outfit(
                                fontSize: 11, fontWeight: FontWeight.bold)),
                        selected: _vehicleType == 'Fire Brigade',
                        onSelected: (_) {
                          setState(() => _vehicleType = 'Fire Brigade');
                          _fetchLiveRoute();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Text(
                        'Pathfinder:',
                        style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary),
                      ),
                      ChoiceChip(
                        label: Text('A* Heuristic',
                            style: GoogleFonts.outfit(
                                fontSize: 11, fontWeight: FontWeight.bold)),
                        selected: _algorithm == 'astar',
                        onSelected: (_) {
                          setState(() => _algorithm = 'astar');
                          _fetchLiveRoute();
                        },
                      ),
                      ChoiceChip(
                        label: Text('Dijkstra',
                            style: GoogleFonts.outfit(
                                fontSize: 11, fontWeight: FontWeight.bold)),
                        selected: _algorithm == 'dijkstra',
                        onSelected: (_) {
                          setState(() => _algorithm = 'dijkstra');
                          _fetchLiveRoute();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Recommended Live Dijkstra/A* Route Card
            Text(
              'Recommended Corridor (${activeRoute.algorithmUsed} · ${activeRoute.recommendedPath.join(" → ")})',
              style: GoogleFonts.outfit(
                fontSize: 14.5,
                fontWeight: FontWeight.bold,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 8),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.safe.withOpacity(0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildStatusRow(
                      'Credential Status',
                      activeRoute.isAuthenticated
                          ? 'HMAC-SHA256 Verified Emergency Unit'
                          : 'Unverified (No Priority)',
                      activeRoute.isAuthenticated
                          ? AppTheme.safe
                          : AppTheme.error),
                  const Divider(color: AppTheme.border, height: 18),
                  _buildStatRow(
                      'Sahiwal Route', activeRoute.displayRecommendedNames.join(' → ')),
                  const Divider(color: AppTheme.border, height: 18),
                  _buildStatRow('Estimated Distance', activeRoute.distance),
                  const Divider(color: AppTheme.border, height: 18),
                  _buildStatRow('Estimated ETA', activeRoute.eta),
                  const Divider(color: AppTheme.border, height: 18),
                  _buildStatRow('Reason', activeRoute.recommendationReason),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Ranked Route Alternatives with Estimated Distances & Congestion
            Text(
              'Safe Alternative Routes & Distances',
              style: GoogleFonts.outfit(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildStatusRow('Active Hazards', activeRoute.incidentStatus,
                      AppTheme.error),
                  const Divider(color: AppTheme.border, height: 18),
                  if (activeRoute.alternatives.isEmpty) ...[
                    _buildStatRow('Backup Path',
                        activeRoute.displayAlternativeNames.join(' → ')),
                    const SizedBox(height: 6),
                    _buildStatRow('Backup Distance', activeRoute.alternativeDistance),
                  ] else
                    ...activeRoute.alternatives.asMap().entries.map((entry) {
                      final i = entry.key;
                      final alt = entry.value;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.secondarySurface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Alternative #${i + 1} (${alt.path.join(" → ")})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.textPrimary),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${alt.distanceKm.toStringAsFixed(1)} km · ${alt.etaMin.toStringAsFixed(1)} mins',
                                  style: GoogleFonts.outfit(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primary),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              alt.pathNames.join(' → '),
                              style: GoogleFonts.outfit(
                                  fontSize: 11, color: AppTheme.textPrimary),
                            ),
                            Text(
                              '${alt.note} · Avg Congestion ${alt.avgCongestion.toStringAsFixed(0)}%',
                              style: GoogleFonts.outfit(
                                  fontSize: 10.2,
                                  color: AppTheme.textSecondary),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),

            const SizedBox(height: 22),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Activating Sahiwal priority green corridor: ${activeRoute.displayRecommendedNames.join(" → ")}',
                        style: GoogleFonts.outfit(
                            color: Colors.white, fontSize: 12.5),
                      ),
                      backgroundColor: AppTheme.safe,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                  context.push('/simulation');
                },
                child: Text(
                  'Open Live Sahiwal Simulator',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    fontSize: 14.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _nodeDropdown({
    required String label,
    required String value,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 11,
            color: AppTheme.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: AppTheme.secondarySurface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              style: GoogleFonts.outfit(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
              items: RouteModel.sahiwalNodeLabels.entries.map((e) {
                return DropdownMenuItem<String>(
                  value: e.key,
                  child: Text('${e.key}: ${e.value}',
                      overflow: TextOverflow.ellipsis),
                );
              }).toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusRow(String label, String status, Color color) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 12.5,
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            status,
            textAlign: TextAlign.right,
            style: GoogleFonts.outfit(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 12.5,
            color: AppTheme.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: GoogleFonts.outfit(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
