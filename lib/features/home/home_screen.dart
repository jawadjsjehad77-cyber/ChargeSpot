// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures, unnecessary_underscores
import 'package:flutter/material.dart';
import '../../core/services/app_repository.dart';
import '../../core/services/charging_station_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../reports/reports_screen.dart';
import 'profile_screen.dart';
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
      ProfileScreen(
        userName: widget.userName,
        userEmail: widget.userEmail,
        onSignOut: widget.onSignOut,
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
  @override
  void initState() {
    super.initState();
    _nearby = ChargingStationService().nearbyStations();
  }

  void _refresh() =>
      setState(() => _nearby = ChargingStationService().nearbyStations());
  void _openStations() =>
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const StationsScreen()),
      ).then((_) {
        if (mounted) _refresh();
      });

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

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.bg,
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
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _openStations,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 15,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.search, color: AppTheme.muted),
                          SizedBox(width: 10),
                          Text(
                            'Find charging stations near me',
                            style: TextStyle(color: AppTheme.muted),
                          ),
                        ],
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
                  final station = stations.first;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const CircleAvatar(
                                backgroundColor: AppTheme.lightGreen,
                                child: Icon(
                                  Icons.ev_station,
                                  color: AppTheme.greenDark,
                                ),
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
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                    Text(
                                      station['operator'].toString(),
                                      style: const TextStyle(
                                        color: AppTheme.muted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.near_me_outlined,
                                color: AppTheme.greenDark,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            ChargingStationService.distanceLabel(
                              station['distanceMeters'] as num,
                            ),
                            style: const TextStyle(
                              color: AppTheme.greenDark,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${station['powerLabel']} · ${station['connector']}',
                            style: const TextStyle(
                              color: AppTheme.muted,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _openStations,
                              icon: const Icon(Icons.add),
                              label: const Text('Choose station / add session'),
                            ),
                          ),
                        ],
                      ),
                    ),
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
    floatingActionButton: FloatingActionButton(
      onPressed: _openStations,
      tooltip: 'Find station and add session',
      child: const Icon(Icons.add),
    ),
  );
}
