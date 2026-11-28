// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/testing/demo_data.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import 'charging_session_screen.dart';

class StationsScreen extends StatefulWidget {
  const StationsScreen({super.key, this.manager = false});
  final bool manager;
  @override
  State<StationsScreen> createState() => _StationsScreenState();
}

class _StationsScreenState extends State<StationsScreen> {
  final q = TextEditingController();
  bool fast = false;
  @override
  void dispose() {
    q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final list = DemoData.stations
        .where(
          (s) =>
              s['name'].toString().toLowerCase().contains(
                q.text.toLowerCase(),
              ) &&
              (!fast || (s['power'] as int) >= 75),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.manager ? 'Manage stations' : 'Find a charger'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          TextField(
            controller: q,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search stations',
            ),
          ),
          const SizedBox(height: 10),
          ChoiceChip(
            label: const Text('Fast charge'),
            selected: fast,
            onSelected: (v) => setState(() => fast = v),
          ),
          Text('${list.length} stations found'),
          ...list.map(
            (s) => Padding(
              padding: const EdgeInsets.only(top: 10),
              child: InfoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s['name'].toString(),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppTheme.navy,
                      ),
                    ),
                    Text('${s['address']} · ${s['distance']}'),
                    Text(
                      '${s['power']} kW · ${s['price']} USD/kWh',
                      style: const TextStyle(color: AppTheme.greenDark),
                    ),
                    if (!widget.manager)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => Navigator.push(
                            c,
                            MaterialPageRoute(
                              builder: (_) => const ChargingSessionScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.bolt),
                          label: const Text('Start charge'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (list.isEmpty) const Text('No stations found. Clear your search.'),
        ],
      ),
    );
  }
}
