// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/services/app_repository.dart';
import '../../core/widgets/app_widgets.dart';
import '../create_report/create_report_screen.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  Future<List<Map<String, dynamic>>> items = AppRepository().reports();
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: const Text('Activity & reports'),
      actions: [
        IconButton(
          onPressed: () async {
            await Navigator.push(
              c,
              MaterialPageRoute(builder: (_) => const CreateReportScreen()),
            );
            setState(() => items = AppRepository().reports());
          },
          icon: const Icon(Icons.add),
        ),
      ],
    ),
    body: FutureBuilder(
      future: items,
      builder: (c, s) => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const InfoCard(
            child: Text('This month: 83.6 kWh     Total spent: \$34.20'),
          ),
          const SizedBox(height: 18),
          const Text(
            'Recent sessions',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const ListTile(
            leading: Icon(Icons.bolt),
            title: Text('Greenway Hub'),
            subtitle: Text('Today · 24.8 kWh'),
            trailing: Text('\$10.42'),
          ),
          const ListTile(
            leading: Icon(Icons.bolt),
            title: Text('Riverside Charge'),
            subtitle: Text('May 18 · 31.2 kWh'),
            trailing: Text('\$11.23'),
          ),
          const SizedBox(height: 18),
          const Text(
            'Submitted reports',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          ...(s.data ?? []).map(
            (r) => ListTile(
              leading: const Icon(Icons.report),
              title: Text(r['title']),
              subtitle: Text(r['description']),
              trailing: Text(r['status']),
            ),
          ),
        ],
      ),
    ),
  );
}
