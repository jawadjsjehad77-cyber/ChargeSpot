// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

class ChargingSessionScreen extends StatefulWidget {
  const ChargingSessionScreen({super.key});
  @override
  State<ChargingSessionScreen> createState() => _ChargingSessionScreenState();
}

class _ChargingSessionScreenState extends State<ChargingSessionScreen> {
  bool active = true;
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Charging session')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: CircleAvatar(
            radius: 95,
            backgroundColor: AppTheme.green,
            child: CircleAvatar(
              radius: 82,
              backgroundColor: Colors.white,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.bolt, color: AppTheme.green, size: 32),
                  Text(
                    active ? '68%' : '100%',
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(active ? 'Charging' : 'Complete'),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        const InfoCard(
          child: Column(
            children: [
              Text('Energy delivered     24.8 kWh'),
              Divider(),
              Text('Duration                   32 min'),
              Divider(),
              Text('Current cost             \$10.42'),
            ],
          ),
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          label: active ? 'Stop charging' : 'Finish',
          icon: Icons.stop_circle,
          onPressed: () => setState(() => active = false),
        ),
      ],
    ),
  );
}
