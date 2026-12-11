// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures, unnecessary_underscores
import 'package:flutter/material.dart';
import '../../core/services/app_repository.dart';
import '../../core/services/charging_station_service.dart';
import '../../core/services/maps_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

class StationsScreen extends StatefulWidget {
  const StationsScreen({super.key});
  @override
  State<StationsScreen> createState() => _StationsScreenState();
}

class _StationsScreenState extends State<StationsScreen> {
  final _search = TextEditingController();
  final _service = ChargingStationService();
  late Future<List<Map<String, dynamic>>> _stations;
  bool _adding = false;
  String _connectorFilter = 'All';
  String _priceFilter = 'Any';
  String _distanceFilter = 'Any';
  String _statusFilter = 'Any';

  @override
  void initState() {
    super.initState();
    _stations = _service.nearbyStations();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _refresh() => setState(() => _stations = _service.nearbyStations());

  Future<void> _addSession(Map<String, dynamic> station) async {
    if (_adding) return;
    final now = DateTime.now();
    final startTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now.add(const Duration(minutes: 15))),
      helpText: 'Choose charging start time',
    );
    if (startTime == null || !mounted) return;
    final endTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: (startTime.hour + 1) % 24, minute: startTime.minute),
      helpText: 'Choose charging end time',
    );
    if (endTime == null || !mounted) return;
    final start = DateTime(now.year, now.month, now.day, startTime.hour, startTime.minute);
    var end = DateTime(now.year, now.month, now.day, endTime.hour, endTime.minute);
    if (!end.isAfter(start)) end = end.add(const Duration(days: 1));
    if (end.difference(start) > const Duration(hours: 12)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a charging window of 12 hours or less.')),
      );
      return;
    }
    setState(() => _adding = true);
    try {
      await AppRepository().addSession(station, startTime: start, endTime: end);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('\${station['name']} added to your Activity sessions.'), behavior: SnackBarBehavior.floating),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save session: $e')),
      );
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Nearby charging stations'),
      centerTitle: true,
      actions: [
        PopupMenuButton<String>(
          tooltip: 'Filter stations',
          icon: const Icon(Icons.filter_list),
          onSelected: (value) => setState(() {
            if (value.startsWith('Connector:')) _connectorFilter = value.substring(10);
            if (value.startsWith('Price:')) _priceFilter = value.substring(6);
            if (value.startsWith('Distance:')) _distanceFilter = value.substring(9);
            if (value.startsWith('Status:')) _statusFilter = value.substring(7);
            if (value == 'Reset filters') { _connectorFilter = 'All'; _priceFilter = 'Any'; _distanceFilter = 'Any'; _statusFilter = 'Any'; }
          }),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'Connector:All', child: Text('Connector: All')),
            PopupMenuItem(value: 'Connector:CCS', child: Text('Connector: CCS')),
            PopupMenuItem(value: 'Connector:Type 2', child: Text('Connector: Type 2')),
            PopupMenuItem(value: 'Connector:CHAdeMO', child: Text('Connector: CHAdeMO')),
            PopupMenuDivider(),
            PopupMenuItem(value: 'Price:Any', child: Text('Price: Any')),
            PopupMenuItem(value: 'Price:≤ 1.50 SAR', child: Text('Price: ≤ 1.50 SAR/kWh')),
            PopupMenuItem(value: 'Price:≤ 2.00 SAR', child: Text('Price: ≤ 2.00 SAR/kWh')),
            PopupMenuDivider(),
            PopupMenuItem(value: 'Distance:Any', child: Text('Distance: Any')),
            PopupMenuItem(value: 'Distance:10 km', child: Text('Distance: within 10 km')),
            PopupMenuItem(value: 'Distance:20 km', child: Text('Distance: within 20 km')),
            PopupMenuDivider(),
            PopupMenuItem(value: 'Status:Any', child: Text('Status: Any')),
            PopupMenuItem(value: 'Status:Available', child: Text('Status: Available')),
            PopupMenuItem(value: 'Status:Busy', child: Text('Status: Busy')),
            PopupMenuDivider(),
            PopupMenuItem(value: 'Reset filters', child: Text('Reset filters')),
          ],
        ),
        IconButton(
          onPressed: _refresh,
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh GPS results',
        ),
      ],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _stations,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting)
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text('Finding stations near your location…'),
              ],
            ),
          );
        if (snapshot.hasError)
          return _ErrorState(
            message: snapshot.error.toString(),
            onRetry: _refresh,
          );
        final all = snapshot.data ?? [];
        final query = _search.text.trim().toLowerCase();
        final results = all.asMap().entries.map((entry) {
          final station = entry.value;
          return <String, dynamic>{...station, 'demoPrice': 1.25 + (entry.key % 5) * 0.2, 'demoAvailability': entry.key.isEven ? 'Available' : 'Busy'};
        }).where((s) {
          final matchesQuery = ['name', 'address', 'city', 'operator', 'connector'].any((k) => (s[k] ?? '').toString().toLowerCase().contains(query));
          final connector = (s['connector'] ?? '').toString().toLowerCase();
          final matchesConnector = _connectorFilter == 'All' || connector.contains(_connectorFilter.toLowerCase());
          final price = s['demoPrice'] as num;
          final matchesPrice = _priceFilter == 'Any' || (_priceFilter == '≤ 1.50 SAR' ? price <= 1.5 : price <= 2.0);
          final distance = (s['distanceMeters'] as num?) ?? 999999;
          final matchesDistance = _distanceFilter == 'Any' || distance <= (_distanceFilter == '10 km' ? 10000 : 20000);
          final matchesStatus = _statusFilter == 'Any' || s['demoAvailability'] == _statusFilter;
          return matchesQuery && matchesConnector && matchesPrice && matchesDistance && matchesStatus;
        }).toList();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search nearby stations or operators',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    onPressed: () {
                      _search.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.clear),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: Row(
                children: [
                  const Icon(
                    Icons.my_location,
                    size: 16,
                    color: AppTheme.greenDark,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${results.length} stations · sorted by straight-line distance',
                      style: const TextStyle(
                        color: AppTheme.muted,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  if (all.isNotEmpty)
                    Text(
                      ChargingStationService.distanceLabel(
                        all.first['distanceMeters'] as num,
                      ),
                      style: const TextStyle(
                        color: AppTheme.greenDark,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: results.isEmpty
                  ? const Center(
                      child: Text(
                        'No mapped charging stations found in this area.',
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                      itemCount: results.length,
                      itemBuilder: (context, index) {
                        final station = results[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: Padding(
                            padding: const EdgeInsets.all(13),
                            child: Row(
                              children: [
                                const CircleAvatar(
                                  backgroundColor: AppTheme.lightGreen,
                                  child: Icon(
                                    Icons.ev_station,
                                    color: AppTheme.greenDark,
                                  ),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: InkWell(
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => StationDetailsScreen(
                                          station: station,
                                          onAdd: () => _addSession(station),
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          station['name'].toString(),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            color: AppTheme.navy,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          [station['address'], station['city']]
                                                  .where(
                                                    (e) =>
                                                        e != null &&
                                                        e.toString().isNotEmpty,
                                                  )
                                                  .join(' · ')
                                                  .isEmpty
                                              ? 'Address not listed'
                                              : [
                                                      station['address'],
                                                      station['city'],
                                                    ]
                                                    .where(
                                                      (e) =>
                                                          e != null &&
                                                          e
                                                              .toString()
                                                              .isNotEmpty,
                                                    )
                                                    .join(' · '),
                                          style: const TextStyle(
                                            color: AppTheme.muted,
                                            fontSize: 11,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          '${ChargingStationService.distanceLabel(station['distanceMeters'] as num)} · ${station['powerLabel']} · ${station['operator']}',
                                          style: const TextStyle(
                                            color: AppTheme.greenDark,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text('Sample: ${(station['demoPrice'] as num? ?? 1.25).toStringAsFixed(2)} SAR/kWh · ${station['demoAvailability'] ?? 'Available'}', style: const TextStyle(color: AppTheme.muted, fontSize: 10)),
                                      ],
                                    ),
                                  ),
                                ),
                                IconButton.filled(
                                  onPressed: _adding
                                      ? null
                                      : () => _addSession(station),
                                  tooltip: 'Add charging session',
                                  icon: const Icon(Icons.add),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Station locations are sourced from OpenStreetMap. Listing presence does not confirm that a charger is working or available.',
                style: TextStyle(color: AppTheme.muted, fontSize: 10),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        );
      },
    ),
    floatingActionButton: FutureBuilder<List<Map<String, dynamic>>>(
      future: _stations,
      builder: (context, snap) {
        if (!snap.hasData || snap.data!.isEmpty) return const SizedBox.shrink();
        return FloatingActionButton.extended(
          onPressed: _adding ? null : () => _addSession(snap.data!.first),
          icon: const Icon(Icons.add),
          label: const Text('Add nearest station'),
        );
      },
    ),
  );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.location_off, size: 42, color: AppTheme.muted),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}

class StationDetailsScreen extends StatelessWidget {
  const StationDetailsScreen({
    super.key,
    required this.station,
    required this.onAdd,
  });
  final Map<String, dynamic> station;
  final VoidCallback onAdd;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Station details')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const CircleAvatar(
          radius: 34,
          backgroundColor: AppTheme.lightGreen,
          child: Icon(Icons.ev_station, size: 34, color: AppTheme.greenDark),
        ),
        const SizedBox(height: 18),
        Text(
          station['name'].toString(),
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppTheme.navy,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${station['address'] ?? 'Address not listed'}',
          style: const TextStyle(color: AppTheme.muted),
        ),
        const SizedBox(height: 16),
        InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _detail(
                'Distance',
                ChargingStationService.distanceLabel(
                  station['distanceMeters'] as num,
                ),
              ),
              _detail('Operator', station['operator'].toString()),
              _detail('Power', station['powerLabel'].toString()),
              _detail(
                'Connector',
                (station['connector']?.toString().isNotEmpty ?? false)
                    ? station['connector'].toString()
                    : 'Not listed',
              ),
              _detail('Sample price', '${(station['demoPrice'] as num? ?? 1.25).toStringAsFixed(2)} SAR/kWh'),
              _detail('Sample status', station['demoAvailability']?.toString() ?? 'Available'),
              _detail('Source', 'OpenStreetMap'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'Add to charging sessions',
          icon: Icons.add,
          onPressed: onAdd,
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => MapsService.openDirections(
            stationName: station['name'].toString(),
            city: station['city']?.toString() ?? '',
          ),
          icon: const Icon(Icons.directions),
          label: const Text('Get directions'),
        ),
        const SizedBox(height: 12),
        const Text(
          'Price and availability are hypothetical sample values for demonstration only. Adding a station records it as a planned session in ChargeSpot; it does not activate the physical charger.',
          style: TextStyle(color: AppTheme.muted, fontSize: 11),
        ),
      ],
    ),
  );
  Widget _detail(String title, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        SizedBox(
          width: 90,
          child: Text(title, style: const TextStyle(color: AppTheme.muted)),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: AppTheme.navy,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}
