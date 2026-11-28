// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/testing/demo_data.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

class ManagerDashboardScreen extends StatelessWidget {
  const ManagerDashboardScreen({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Station manager overview')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.navy,
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('TODAY’S REVENUE', style: TextStyle(color: Colors.white70)),
              Text(
                '\$486.20',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '+12.4% compared with yesterday',
                style: TextStyle(color: Colors.greenAccent),
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        const Row(
          children: [
            Expanded(child: InfoCard(child: Text('Active now\\n9'))),
            SizedBox(width: 10),
            Expanded(child: InfoCard(child: Text('Needs attention\\n2'))),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          'Station status',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        ...DemoData.stations.map(
          (s) => InfoCard(
            child: ListTile(
              leading: const Icon(Icons.ev_station, color: AppTheme.green),
              title: Text(s['name'].toString()),
              subtitle: Text(
                '${s['available']} available · ${s['total']} connectors',
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
