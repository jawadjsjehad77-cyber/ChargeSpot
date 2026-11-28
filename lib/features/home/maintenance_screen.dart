// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

class MaintenanceScreen extends StatefulWidget {
  const MaintenanceScreen({super.key});
  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen> {
  bool resolved = false;
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Maintenance issues')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        if (!resolved)
          InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Chip(label: Text('HIGH PRIORITY')),
                const Text(
                  'Connector unavailable',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                    color: AppTheme.navy,
                  ),
                ),
                const Text('Central Plaza · Connector 08'),
                const SizedBox(height: 8),
                const Text(
                  'Communication lost with the connector. Last successful heartbeat was at 10:12 AM.',
                ),
                const SizedBox(height: 12),
                PrimaryButton(
                  label: 'Mark as resolved',
                  icon: Icons.check,
                  onPressed: () => setState(() => resolved = true),
                ),
              ],
            ),
          )
        else
          const InfoCard(
            child: Text(
              'All caught up — no high-priority issues need attention.',
            ),
          ),
        const SizedBox(height: 14),
        const InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Chip(label: Text('MEDIUM PRIORITY')),
              Text(
                'Reduced charging speed',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text('Riverside Charge · Connector 02'),
              Text(
                'Output is currently limited to 32 kW. Remote diagnostics are recommended.',
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
