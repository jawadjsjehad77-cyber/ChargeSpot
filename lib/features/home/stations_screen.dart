// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures, unnecessary_underscores
import 'dart:async';
import 'package:flutter/material.dart';
import 'reservation_dialog.dart';
import '../../core/services/virtual_station_directory.dart';
import '../../core/services/app_repository.dart';
import '../../core/services/charging_station_service.dart';
import '../../core/services/maps_service.dart';
import '../../core/services/station_connectors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/booking_feedback.dart';
import 'station_filter_menu.dart';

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
  Timer? _availabilityTimer;
  bool _pollingAvailability = false;
  String _connectorFilter = 'All';
  String _distanceFilter = 'Any';
  String _priceFilter = 'Any';
  String _availabilityFilter = 'Any';

  @override
  void initState() {
    super.initState();
    _stations = _service.nearbyStations();
    _availabilityTimer = Timer.periodic(const Duration(seconds: 15), (_) => _refreshAvailability());
  }

  @override
  void dispose() {
    _availabilityTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _refresh() => setState(() => _stations = _service.nearbyStations());

  Future<void> _refreshAvailability() async {
    if (_pollingAvailability || _adding || !mounted) return;
    _pollingAvailability = true;
    final original = _stations;
    try {
      final results = await original;
      final catalogue = await AppRepository().catalog();
      final managedById = {for (final station in catalogue) station['id']: station};
      final refreshed = <Map<String, dynamic>>[];
      for (final station in results) {
        final managed = managedById[station['id']];
        if (managed?['archived'] == true) continue;
        refreshed.add(managed == null
          ? {...station, 'catalogUnavailable': false}
          : {...station, ...catalogStation(managed), 'catalogUnavailable': false});
      }
      if (mounted && identical(original, _stations) && !_adding) {
        setState(() => _stations = Future.value(refreshed));
      }
    } catch (_) {
      // Keep the last listing; booking is still validated by the server.
    } finally {
      _pollingAvailability = false;
    }
  }

  List<Map<String, dynamic>> _filteredStations(List<Map<String, dynamic>> all) =>
      filterStations(
        all,
        query: _search.text,
        connector: _connectorFilter,
        distance: _distanceFilter,
        price: _priceFilter,
        availability: _availabilityFilter,
      );

  Future<void> _addSession(Map<String, dynamic> station, {BuildContext? sourceContext}) async {
    final feedbackContext = sourceContext ?? context;
    if (_adding) return;
    setState(() => _adding = true);
    final window = await chooseReservationWindow(feedbackContext, station: station);
    if (!mounted || !feedbackContext.mounted || window == null) {
      if (mounted) setState(() => _adding = false);
      return;
    }
    try {
      await AppRepository().addSession(station, startTime: window.start, endTime: window.end, portId: window.portId);
      if (!mounted || !feedbackContext.mounted) return;
      _refresh();
      showBookingFeedback(feedbackContext, '${station['name']} added to your Activity sessions.', error: false);
    } catch (e) {
      if (mounted && feedbackContext.mounted) showBookingFeedback(feedbackContext, bookingErrorMessage(e));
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
        StationFilterMenu(
          connector: _connectorFilter,
          distance: _distanceFilter,
          price: _priceFilter,
          availability: _availabilityFilter,
          onPriceChanged: (value) => setState(() => _priceFilter = value),
          onAvailabilityChanged: (value) => setState(() => _availabilityFilter = value),
          onConnectorChanged: (value) =>
              setState(() => _connectorFilter = value),
          onDistanceChanged: (value) =>
              setState(() => _distanceFilter = value),
          onReset: () => setState(() {
            _connectorFilter = 'All';
            _distanceFilter = 'Any';
            _priceFilter = 'Any';
            _availabilityFilter = 'Any';
          }),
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
        final results = _filteredStations(all);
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
                  if (results.isNotEmpty)
                    Text(
                      ChargingStationService.distanceLabel(
                        results.first['distanceMeters'] as num,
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
                  ? Center(
                      child: Text(
                        all.isEmpty
                            ? 'No mapped charging stations found in this area.'
                            : 'No stations match your search and filters.',
                        textAlign: TextAlign.center,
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
                                          onAdd: (sourceContext) => _addSession(station, sourceContext: sourceContext),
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
                                        const SizedBox(height: 4),
                                        Text(virtualPriceLabel(station), style: const TextStyle(color: AppTheme.muted, fontSize: 10)),
                                        Text(virtualAvailabilityLabel(station), style: const TextStyle(color: AppTheme.greenDark, fontSize: 10)),
                                        Text(
                                          '${StationConnectors.label(station)}${StationConnectors.isListed(station) ? '' : ' (unverified)'}',
                                          style: const TextStyle(
                                            color: AppTheme.muted,
                                            fontSize: 11,
                                          ),
                                        ),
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
                'Location data comes from OpenStreetMap and managed stations. Prices and availability refer to simulated ChargeSpot chargers.',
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
        final results = _filteredStations(snap.data ?? []);
        if (snap.connectionState == ConnectionState.waiting || results.isEmpty) {
          return const SizedBox.shrink();
        }
        return FloatingActionButton.extended(
          onPressed: _adding ? null : () => _addSession(results.first),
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
  final Future<void> Function(BuildContext) onAdd;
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
                StationConnectors.isListed(station)
                    ? 'Connector listed'
                    : 'Typical connector (unverified)',
                StationConnectors.label(station),
              ),
              _detail('Virtual price', virtualPriceLabel(station)),
              _detail('Availability', virtualAvailabilityLabel(station)),
              _detail('Source', (station['source'] ?? 'OpenStreetMap').toString()),
            ],
          ),
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'Add to charging sessions',
          icon: Icons.add,
          onPressed: () => onAdd(context),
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
          'Connector suggestions and virtual tariffs are unverified for real chargers. Reservations hold a simulated ChargeSpot port only and cannot activate physical charging equipment.',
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
