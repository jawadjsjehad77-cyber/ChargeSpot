// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/testing/demo_data.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../reports/reports_screen.dart';
import '../notifications/notifications_screen.dart';
import 'stations_screen.dart';
import 'wallet_screen.dart';
import 'profile_screen.dart';
import 'manager_dashboard_screen.dart';
import 'maintenance_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int tab = 0;
  bool manager = false;
  @override
  Widget build(BuildContext c) {
    final pages = manager
        ? [
            const ManagerDashboardScreen(),
            const StationsScreen(manager: true),
            const MaintenanceScreen(),
            ProfileScreen(
              onManagerChanged: (v) {
                setState(() {
                  manager = v;
                  tab = 0;
                });
              },
            ),
          ]
        : [
            const _Explore(),
            const ReportsScreen(),
            const WalletScreen(),
            ProfileScreen(
              onManagerChanged: (v) {
                setState(() {
                  manager = v;
                  tab = 0;
                });
              },
            ),
          ];
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: tab, children: pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: manager
            ? const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard),
                  label: 'Overview',
                ),
                NavigationDestination(
                  icon: Icon(Icons.ev_station),
                  label: 'Stations',
                ),
                NavigationDestination(icon: Icon(Icons.build), label: 'Issues'),
                NavigationDestination(
                  icon: Icon(Icons.person),
                  label: 'Profile',
                ),
              ]
            : const [
                NavigationDestination(icon: Icon(Icons.map), label: 'Explore'),
                NavigationDestination(
                  icon: Icon(Icons.history),
                  label: 'Activity',
                ),
                NavigationDestination(
                  icon: Icon(Icons.credit_card),
                  label: 'Wallet',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person),
                  label: 'Profile',
                ),
              ],
      ),
    );
  }
}

class _Explore extends StatelessWidget {
  const _Explore();
  @override
  Widget build(BuildContext c) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const BrandLogo(),
          IconButton(
            onPressed: () => Navigator.push(
              c,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
            icon: const Icon(Icons.notifications_none),
          ),
        ],
      ),
      const SizedBox(height: 24),
      const Text(
        'GOOD MORNING, ALEX',
        style: TextStyle(
          color: AppTheme.greenDark,
          fontWeight: FontWeight.bold,
        ),
      ),
      const Text(
        'Ready to charge?',
        style: TextStyle(
          fontSize: 29,
          fontWeight: FontWeight.w900,
          color: AppTheme.navy,
        ),
      ),
      const SizedBox(height: 15),
      InkWell(
        onTap: () => Navigator.push(
          c,
          MaterialPageRoute(builder: (_) => const StationsScreen()),
        ),
        child: const InfoCard(
          child: Row(
            children: [
              Icon(Icons.search),
              SizedBox(width: 10),
              Text('Search location or station'),
            ],
          ),
        ),
      ),
      const SizedBox(height: 18),
      Container(
        height: 155,
        decoration: BoxDecoration(
          color: const Color(0xFFE5ECE9),
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Center(
          child: Icon(Icons.map_outlined, size: 80, color: AppTheme.greenDark),
        ),
      ),
      const SizedBox(height: 20),
      const Text(
        'Nearby stations',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      ...DemoData.stations
          .take(2)
          .map(
            (s) => Padding(
              padding: const EdgeInsets.only(top: 10),
              child: InfoCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.ev_station, color: AppTheme.green),
                  title: Text(s['name'].toString()),
                  subtitle: Text('${s['address']} · ${s['distance']}'),
                  trailing: Text('${s['available']}/${s['total']} free'),
                ),
              ),
            ),
          ),
    ],
  );
}
