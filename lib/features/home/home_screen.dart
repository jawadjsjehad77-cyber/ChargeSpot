// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/services/maps_service.dart';
import '../../core/testing/saudi_station_data.dart';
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

  final String userName;
  final String userEmail;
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
        onDestinationSelected: (value) => setState(() => _tab = value),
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

class _ExplorePage extends StatelessWidget {
  const _ExplorePage({required this.userName});

  final String userName;

  Future<void> _openNearbyMap(BuildContext context) async {
    try {
      final opened = await MapsService.openNearbyStations();
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open Google Maps.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open Google Maps.')),
        );
      }
    }
  }

  void _openStations(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StationsScreen()),
    );
  }

  void _openDetails(BuildContext context, Map<String, dynamic> station) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StationDetailsScreen(station: station),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final featured = DemoData.stations.take(2).toList();

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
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
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Notifications'),
                          content: const Text(
                            'ChargeSpot does not receive live charger alerts '
                            'from operators yet. Check the operator app for '
                            'station status updates.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Close'),
                            ),
                          ],
                        ),
                      ),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white12,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.notifications_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: 38),
                Text(
                  'GOOD MORNING, ${userName.toUpperCase()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF9EB1BC),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Ready to charge?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 22),
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _openStations(context),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      child: Row(
                        children: [
                          Icon(Icons.search, color: AppTheme.muted),
                          SizedBox(width: 11),
                          Text(
                            'Search location or station',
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
            delegate: SliverChildListDelegate(
              [
                _MapPreview(
                  onOpenMap: () => _openNearbyMap(context),
                  onViewList: () => _openStations(context),
                ),
                const SizedBox(height: 24),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Featured stations',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.navy,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Listed public charging locations in Saudi Arabia',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: () => _openStations(context),
                      child: const Text('See all'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...featured.map(
                  (station) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _StationPreviewCard(
                      station: station,
                      onTap: () => _openDetails(context, station),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Station information is directory data, not live availability. '
                  'Confirm status and pricing with the operator before travelling.',
                  style: TextStyle(
                    color: AppTheme.muted,
                    fontSize: 10,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MapPreview extends StatelessWidget {
  const _MapPreview({
    required this.onOpenMap,
    required this.onViewList,
  });

  final VoidCallback onOpenMap;
  final VoidCallback onViewList;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 202,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _MapPainter()),
            ),
            Positioned(
              left: 48,
              top: 40,
              child: _MapPin(label: 'EVIQ', onTap: onOpenMap),
            ),
            Positioned(
              right: 52,
              bottom: 48,
              child: _MapPin(label: 'KSA', onTap: onOpenMap),
            ),
            Positioned(
              left: 10,
              bottom: 10,
              child: FilledButton.tonalIcon(
                onPressed: onOpenMap,
                icon: const Icon(Icons.my_location, size: 17),
                label: const Text('Open GPS map'),
              ),
            ),
            Positioned(
              right: 10,
              bottom: 10,
              child: FilledButton(
                onPressed: onViewList,
                child: const Text('View list'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xFFE7EEE9));
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 17
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(-20, size.height * .78),
      Offset(size.width + 20, size.height * .2),
      road,
    );
    canvas.drawLine(
      Offset(size.width * .22, -20),
      Offset(size.width * .72, size.height + 20),
      road,
    );
    canvas.drawLine(
      Offset(-20, size.height * .35),
      Offset(size.width + 20, size.height * .74),
      road,
    );
    final edge = Paint()
      ..color = const Color(0xFFD8E1DC)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(-20, size.height * .76),
      Offset(size.width + 20, size.height * .18),
      edge,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MapPin extends StatelessWidget {
  const _MapPin({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.navy,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.bolt, color: Colors.white, size: 16),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StationPreviewCard extends StatelessWidget {
  const _StationPreviewCard({required this.station, required this.onTap});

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
              const CircleAvatar(
                backgroundColor: AppTheme.lightGreen,
                foregroundColor: AppTheme.greenDark,
                child: Icon(Icons.bolt),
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
                      '${station['powerLabel']} · ${station['connector']} · ${station['operator']}',
                      style: const TextStyle(
                        color: AppTheme.text,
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