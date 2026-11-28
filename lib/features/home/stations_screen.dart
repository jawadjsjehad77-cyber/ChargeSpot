// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/services/app_repository.dart';
import '../../core/services/maps_service.dart';
import '../../core/testing/saudi_station_data.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

class StationsScreen extends StatefulWidget {
  const StationsScreen({super.key});

  @override
  State<StationsScreen> createState() => _StationsScreenState();
}

class _StationsScreenState extends State<StationsScreen> {
  final _searchController = TextEditingController();
  String _city = 'All cities';
  bool _fastOnly = false;
  bool _favoritesOnly = false;
  List<String> _favoriteIds = <String>[];

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    final ids = await AppRepository().favorites();
    if (mounted) setState(() => _favoriteIds = ids);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final cities = <String>{
      'All cities',
      ...DemoData.stations.map((station) => station['city'].toString()),
    }.toList();
    final results = DemoData.stations.where((station) {
      final searchable = [
        station['name'],
        station['address'],
        station['city'],
        station['operator'],
      ].join(' ').toLowerCase();
      final power = station['power'] as int?;
      return searchable.contains(query) &&
          (_city == 'All cities' || station['city'] == _city) &&
          (!_fastOnly || (power != null && power >= 75)) &&
          (!_favoritesOnly || _favoriteIds.contains(station['id'].toString()));
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Find a charger'), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search station, city, or operator',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _city,
                  decoration: const InputDecoration(
                    labelText: 'City',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                  items: cities
                      .map(
                        (city) =>
                            DropdownMenuItem(value: city, child: Text(city)),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setState(() => _city = value ?? 'All cities'),
                ),
              ),
              const SizedBox(width: 10),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: const Text('Fast charge'),
                selected: _fastOnly,
                onSelected: (value) => setState(() => _fastOnly = value),
              ),
              FilterChip(
                label: const Text('Favourites'),
                selected: _favoritesOnly,
                onSelected: (value) => setState(() => _favoritesOnly = value),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            '${results.length} listed locations',
            style: const TextStyle(
              color: AppTheme.muted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          if (results.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 70),
              child: Column(
                children: [
                  Icon(Icons.search_off, size: 44, color: AppTheme.muted),
                  SizedBox(height: 12),
                  Text(
                    'No stations found',
                    style: TextStyle(
                      color: AppTheme.navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Try another station name or city.',
                    style: TextStyle(color: AppTheme.muted),
                  ),
                ],
              ),
            )
          else
            ...results.map(
              (station) => Padding(
                padding: const EdgeInsets.only(bottom: 11),
                child: _StationCard(
                  station: station,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => StationDetailsScreen(station: station),
                      ),
                    );
                    await _loadFavorites();
                  },
                ),
              ),
            ),
          const SizedBox(height: 8),
          const InfoCard(
            child: Text(
              'Directory information is not live charger telemetry. '
              'Availability and tariffs can change; confirm them with the '
              'station operator before travelling.',
              style: TextStyle(
                color: AppTheme.muted,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: () => MapsService.openNearbyStations(),
            icon: const Icon(Icons.map_outlined),
            label: const Text('See charging stations in Google Maps'),
          ),
          const SizedBox(height: 6),
          const Text(
            'Directory source: EVGulf · Saudi Arabia',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.muted, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _StationCard extends StatelessWidget {
  const _StationCard({required this.station, required this.onTap});

  final Map<String, dynamic> station;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppTheme.lightGreen,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.bolt, color: AppTheme.greenDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      station['name'].toString(),
                      style: const TextStyle(
                        color: AppTheme.navy,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${station['address']} · ${station['city']}',
                      style: const TextStyle(
                        color: AppTheme.muted,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${station['powerLabel']} · ${station['connector']}',
                      style: const TextStyle(
                        color: AppTheme.text,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      station['operator'].toString(),
                      style: const TextStyle(
                        color: AppTheme.greenDark,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppTheme.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class StationDetailsScreen extends StatefulWidget {
  const StationDetailsScreen({super.key, required this.station});

  final Map<String, dynamic> station;

  @override
  State<StationDetailsScreen> createState() => _StationDetailsScreenState();
}

class _StationDetailsScreenState extends State<StationDetailsScreen> {
  bool _isFavorite = false;
  bool _loadingFavorite = true;

  @override
  void initState() {
    super.initState();
    _loadFavorite();
  }

  Future<void> _loadFavorite() async {
    try {
      final saved = await AppRepository().favorites();
      if (!mounted) return;
      setState(() {
        _isFavorite = saved.contains(widget.station['id'].toString());
        _loadingFavorite = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingFavorite = false);
    }
  }

  Future<void> _toggleFavorite() async {
    final saved = await AppRepository().toggleFavorite(
      widget.station['id'].toString(),
    );
    if (!mounted) return;
    setState(() => _isFavorite = saved);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved ? 'Added to favourites' : 'Removed from favourites',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _openDirections() async {
    final opened = await MapsService.openDirections(
      stationName: widget.station['name'].toString(),
      city: widget.station['city'].toString(),
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Google Maps.')),
      );
    }
  }

  Future<void> _openOperator() async {
    final opened = await MapsService.openOperator(
      widget.station['operatorUrl'].toString(),
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the operator website.')),
      );
    }
  }

  Future<void> _openSource() async {
    final opened = await MapsService.openSource(
      widget.station['sourceUrl'].toString(),
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the source listing.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final station = widget.station;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SizedBox(
              height: 245,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _DetailMapPainter()),
                  ),
                  Positioned(
                    top: 12,
                    left: 16,
                    child: CircleAvatar(
                      backgroundColor: Colors.white,
                      child: IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back),
                      ),
                    ),
                  ),
                  const Center(
                    child: Icon(
                      Icons.location_on,
                      color: AppTheme.green,
                      size: 54,
                    ),
                  ),
                  Positioned(
                    right: 14,
                    bottom: 12,
                    child: FilledButton.tonalIcon(
                      onPressed: _openDirections,
                      icon: const Icon(Icons.directions, size: 17),
                      label: const Text('Directions'),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'PUBLIC CHARGING LOCATION',
                          style: TextStyle(
                            color: AppTheme.greenDark,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                      IconButton.outlined(
                        onPressed: _loadingFavorite ? null : _toggleFavorite,
                        icon: Icon(
                          _isFavorite ? Icons.favorite : Icons.favorite_border,
                          color: _isFavorite ? AppTheme.danger : AppTheme.navy,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    station['name'].toString(),
                    style: const TextStyle(
                      color: AppTheme.navy,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${station['address']} · ${station['city']}, Saudi Arabia',
                    style: const TextStyle(color: AppTheme.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _DetailStat(
                          icon: Icons.bolt,
                          value: station['powerLabel'].toString(),
                          label: 'Max power',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _DetailStat(
                          icon: Icons.electrical_services,
                          value: station['connector'].toString(),
                          label: 'Connector',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _DetailStat(
                          icon: Icons.business,
                          value: station['operator'].toString(),
                          label: 'Network',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Before you go',
                    style: TextStyle(
                      color: AppTheme.navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 9),
                  const InfoCard(
                    child: Text(
                      'Live connector availability, operating hours, and '
                      'charging prices are not supplied by this directory. '
                      'Check the operator app or website before travelling.',
                      style: TextStyle(
                        color: AppTheme.muted,
                        fontSize: 11,
                        height: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: _openDirections,
                      icon: const Icon(Icons.near_me_outlined),
                      label: const Text('Get directions'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 50,
                    child: OutlinedButton.icon(
                      onPressed: _openOperator,
                      icon: const Icon(Icons.open_in_new),
                      label: Text('Open ${station['operator']} website'),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton.icon(
                    onPressed: _openSource,
                    icon: const Icon(Icons.source_outlined, size: 17),
                    label: const Text('View source listing'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailStat extends StatelessWidget {
  const _DetailStat({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 92,
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: AppTheme.greenDark, size: 19),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppTheme.navy,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(color: AppTheme.muted, fontSize: 9),
          ),
        ],
      ),
    );
  }
}

class _DetailMapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xFFE7EEE9), BlendMode.src);
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(-10, size.height * .72),
      Offset(size.width + 10, size.height * .2),
      road,
    );
    canvas.drawLine(
      Offset(size.width * .28, -10),
      Offset(size.width * .7, size.height + 10),
      road,
    );
    canvas.drawLine(
      Offset(-10, size.height * .25),
      Offset(size.width + 10, size.height * .78),
      road,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
