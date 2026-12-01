import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';

class DriverHazardsScreen extends StatefulWidget {
  const DriverHazardsScreen({super.key});

  @override
  State<DriverHazardsScreen> createState() => _DriverHazardsScreenState();
}

class _DriverHazardsScreenState extends State<DriverHazardsScreen> {
  String _selectedFilter = 'ALL';

  final List<Map<String, dynamic>> _hazards = [
    {
      'id': 'H-1',
      'title': 'Sudden Braking Warning',
      'location': '150m Ahead · Road Segment A-B',
      'severity': 'CRITICAL',
      'color': AppTheme.error,
      'icon': Icons.car_crash_rounded,
      'description':
          'Lead vehicle #V4091 triggered Emergency Electronic Brake Light (EEBL). Reduce speed immediately.',
      'time': 'Just now',
      'hasDetour': false,
    },
    {
      'id': 'H-2',
      'title': 'Multi-Vehicle Blockage (ROAD_DC)',
      'location': '1.2 km Ahead · Road Segment D-C',
      'severity': 'CRITICAL',
      'color': AppTheme.error,
      'icon': Icons.block_rounded,
      'description':
          'Segment ROAD_DC obstructed. Dijkstra detour route active via A → B → C → F.',
      'time': '2 mins ago',
      'hasDetour': true,
    },
    {
      'id': 'H-3',
      'title': 'Slippery Road Surface (RSU-04)',
      'location': '400m Ahead · Corridor Node C',
      'severity': 'WARNING',
      'color': const Color(0xFFD97706),
      'icon': Icons.water_drop_rounded,
      'description':
          'Roadside Unit #04 detected low traction surface. Recommended speed: < 40 km/h.',
      'time': '5 mins ago',
      'hasDetour': false,
    },
  ];

  void _reportLiveHazard() {
    setState(() {
      _hazards.insert(0, {
        'id': 'H-${DateTime.now().millisecondsSinceEpoch % 1000}',
        'title': 'Driver-Reported Road Blockage',
        'location': '300m Ahead · Junction Node B',
        'severity': 'CRITICAL',
        'color': AppTheme.error,
        'icon': Icons.warning_amber_rounded,
        'description':
            'Live V2X hazard broadcast sent to nearby vehicles & RSU network for instant rerouting.',
        'time': 'Just now',
        'hasDetour': true,
      });
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.primary,
        content: Text(
          'V2X Hazard Broadcast sent to surrounding vehicles!',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _selectedFilter == 'ALL'
        ? _hazards
        : _hazards.where((h) => h['severity'] == _selectedFilter).toList();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          'Accident & Road Hazards',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        onPressed: _reportLiveHazard,
        icon: const Icon(Icons.campaign_rounded, size: 20),
        label: Text(
          'Report Hazard',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 12.5),
        ),
      ),
      body: Column(
        children: [
          // 🔹 Interactive Severity Filter Chips + Live Count
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                _filterChip('ALL', 'All (${_hazards.length})'),
                const SizedBox(width: 8),
                _filterChip('CRITICAL', 'Critical'),
                const SizedBox(width: 8),
                _filterChip('WARNING', 'Warning'),
              ],
            ),
          ),

          // 🔹 Hazard Feed List
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check_circle_outline_rounded,
                            size: 48, color: AppTheme.safe),
                        const SizedBox(height: 10),
                        Text(
                          'All Clear — No Active Hazards',
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final h = filtered[index];
                      return _hazardCard(h);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String key, String label) {
    final selected = _selectedFilter == key;
    return InkWell(
      onTap: () => setState(() => _selectedFilter = key),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppTheme.primary : AppTheme.border,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: selected ? Colors.white : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _hazardCard(Map<String, dynamic> h) {
    final Color severityColor = h['color'] as Color;
    final bool hasDetour = h['hasDetour'] as bool;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: severityColor.withOpacity(0.35), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: severityColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(h['icon'] as IconData,
                    color: severityColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      h['title'] as String,
                      style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    Text(
                      h['location'] as String,
                      style: GoogleFonts.outfit(
                          color: AppTheme.textSecondary, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: severityColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  h['severity'] as String,
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            h['description'] as String,
            style: GoogleFonts.outfit(
                fontSize: 12.5, height: 1.4, color: AppTheme.textPrimary),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                h['time'] as String,
                style: GoogleFonts.outfit(
                    fontSize: 11, color: AppTheme.textSecondary),
              ),
              Row(
                children: [
                  if (hasDetour)
                    TextButton.icon(
                      onPressed: () => context.push('/driver/safe-route'),
                      icon: const Icon(Icons.alt_route_rounded,
                          size: 15, color: AppTheme.primary),
                      label: Text(
                        'View Detour',
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _hazards.removeWhere((item) => item['id'] == h['id']);
                      });
                    },
                    icon: const Icon(Icons.check_rounded,
                        size: 15, color: AppTheme.safe),
                    label: Text(
                      'Acknowledge',
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.safe,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
