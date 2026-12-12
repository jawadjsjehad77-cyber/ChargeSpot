// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures, unnecessary_underscores
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/services/app_repository.dart';
import '../../core/services/charging_station_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../reports/reports_screen.dart';
import 'profile_screen.dart';
import 'vehicles_screen.dart';
import 'cards_screen.dart';
import 'stations_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.userName,
    required this.userEmail,
    required this.onSignOut,
  });
  final String userName, userEmail;
  final Future<void> Function() onSignOut;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  @override
  Widget build(BuildContext context) {
    final pages = [
      _ExplorePage(userName: widget.userName),
      const ReportsScreen(),
      const VehiclesScreen(),
      const CardsScreen(),
      ProfileScreen(
        userName: widget.userName,
        userEmail: widget.userEmail,
        onSignOut: widget.onSignOut,
        onNavigate: (index) => setState(() => _tab = index),
      ),
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: _tab, children: pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (v) => setState(() => _tab = v),
        indicatorColor: AppTheme.lightGreen,
        backgroundColor: Colors.white,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'Activity',
          ),
          NavigationDestination(
            icon: Icon(Icons.directions_car_outlined),
            selectedIcon: Icon(Icons.directions_car),
            label: 'Vehicles',
          ),
          NavigationDestination(
            icon: Icon(Icons.credit_card_outlined),
            selectedIcon: Icon(Icons.credit_card),
            label: 'Cards',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _ExplorePage extends StatefulWidget {
  const _ExplorePage({required this.userName});
  final String userName;
  @override
  State<_ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<_ExplorePage> {
  late Future<List<Map<String, dynamic>>> _nearby;
  StreamSubscription<Position>? _positionSubscription;
  String _locationLabel = 'Finding your current location…';

  @override
  void initState() {
    super.initState();
    _nearby = ChargingStationService().nearbyStations();
    _startLocationTracking();
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    super.dispose();
  }

  Future<void> _startLocationTracking() async {
    try {
      final position = await ChargingStationService().currentPosition();
      await _updateLocationLabel(position);
      await _positionSubscription?.cancel();
      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 500,
        ),
      ).listen(_onPositionChanged);
    } catch (_) {
      if (mounted) setState(() => _locationLabel = 'Location unavailable');
    }
  }

  Future<void> _onPositionChanged(Position position) async {
    await _updateLocationLabel(position);
    if (!mounted) return;
    setState(() => _nearby = ChargingStationService().nearbyStations());
  }

  Future<void> _updateLocationLabel(Position position) async {
    final label = await ChargingStationService().locationName(position);
    if (mounted) setState(() => _locationLabel = label);
  }

  void _refresh() {
    setState(() => _nearby = ChargingStationService().nearbyStations());
    _startLocationTracking();
  }

  void _openStations() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StationsScreen()),
    ).then((_) {
      if (mounted) _refresh();
    });
  }

  Future<void> _openStationDetails(Map<String, dynamic> station) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StationDetailsScreen(
          station: station,
          onAdd: () => _addStationSession(station),
        ),
      ),
    );
    if (mounted) _refresh();
  }

  Future<void> _addStationSession(Map<String, dynamic> station) async {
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
    try {
      await AppRepository().addSession(station, startTime: start, endTime: end);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${station['name']} added to your Activity sessions.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save session: $e')),
        );
      }
    }
  }

  Future<void> _notifications() async {
    try {
      final current = await AppRepository().notificationPreference();
      if (!mounted) return;
      final selected = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Notifications'),
          children: [
            RadioListTile<String>(
              value: 'off',
              groupValue: current,
              title: const Text('Turn notifications off'),
              onChanged: (v) => Navigator.pop(context, v),
            ),
            RadioListTile<String>(
              value: 'session_end',
              groupValue: current,
              title: const Text('When a session ends'),
              onChanged: (v) => Navigator.pop(context, v),
            ),
            RadioListTile<String>(
              value: 'all_changes',
              groupValue: current,
              title: const Text('Any change in a session'),
              onChanged: (v) => Navigator.pop(context, v),
            ),
          ],
        ),
      );
      if (selected != null)
        await AppRepository().setNotificationPreference(selected);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not load or save notification setting: $e'),
          ),
        );
    }
  }

  Widget _stationCard(Map<String, dynamic> station) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                backgroundColor: AppTheme.lightGreen,
                child: Icon(Icons.ev_station, color: AppTheme.greenDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      station['name'].toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.navy,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      station['operator'].toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            ChargingStationService.distanceLabel(
              station['distanceMeters'] as num,
            ),
            style: const TextStyle(
              color: AppTheme.greenDark,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          if ((station['powerLabel'] ?? '').toString().trim().isNotEmpty &&
              station['powerLabel'] != 'Power not listed')
            Text(
              [station['powerLabel'], station['connector']]
                  .where(
                    (value) =>
                        value != null && value.toString().trim().isNotEmpty,
                  )
                  .join(' · '),
              style: const TextStyle(color: AppTheme.muted, fontSize: 10),
            ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _openStationDetails(station),
              icon: const Icon(Icons.info_outline),
              label: const Text('View details'),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.bg,
    floatingActionButton: FloatingActionButton(
      onPressed: _openStations,
      tooltip: 'Search charging stations',
      child: const Icon(Icons.search),
    ),
    body: CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
            decoration: const BoxDecoration(
              color: AppTheme.navy,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const BrandLogo(light: true),
                    IconButton.filledTonal(
                      onPressed: _notifications,
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white12,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.notifications_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                Text(
                  'WELCOME, ${widget.userName.toUpperCase()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF9EB1BC),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Ready to charge?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 29,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 20),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 15,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.my_location,
                              color: AppTheme.greenDark,
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                _locationLabel,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppTheme.navy,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(20),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Nearest charging station',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.navy,
                    ),
                  ),
                  IconButton(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _nearby,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const InfoCard(
                      child: Padding(
                        padding: EdgeInsets.all(22),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    final errorText = snapshot.error.toString().replaceFirst(
                      'Exception: ',
                      '',
                    );
                    return InfoCard(
                      child: Column(
                        children: [
                          const Icon(
                            Icons.location_off,
                            size: 34,
                            color: AppTheme.muted,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            errorText,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppTheme.muted),
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _refresh,
                            icon: const Icon(Icons.my_location),
                            label: const Text('Try again'),
                          ),
                        ],
                      ),
                    );
                  }
                  final stations = snapshot.data ?? [];
                  if (stations.isEmpty) {
                    return const InfoCard(
                      child: Text(
                        'No charging stations are listed near your current location. Try a wider search.',
                        style: TextStyle(color: AppTheme.muted),
                      ),
                    );
                  }
                  return Column(
                    children: stations.take(3).map(_stationCard).toList(),
                  );
                },
              ),
              const SizedBox(height: 18),
              const InfoCard(
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: AppTheme.greenDark),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Distances are calculated from your GPS location. Station listings come from OpenStreetMap and do not confirm live charger availability.',
                        style: TextStyle(
                          color: AppTheme.muted,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ],
    ),
  );
}
