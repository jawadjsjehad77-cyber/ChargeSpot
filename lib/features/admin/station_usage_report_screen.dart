// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

class StationUsageReportScreen extends StatelessWidget {
  const StationUsageReportScreen({super.key, required this.charger, required this.onFlag});
  final Map<String, dynamic> charger;
  final Future<void> Function(String status) onFlag;

  static const rows = [
    ['2026-12-01', '4', '0', '1', '3', '82.12'],
    ['2026-12-02', '0', '0', '0', '0', '0.00'],
    ['2026-12-03', '0', '0', '0', '0', '0.00'],
    ['2026-12-04', '0', '0', '0', '0', '0.00'],
    ['2026-12-05', '0', '0', '0', '0', '0.00'],
    ['2026-12-06', '17', '0', '2', '15', '503.49'],
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Usage & Revenue'),
      actions: [
        PopupMenuButton<String>(
          tooltip: 'Station actions',
          onSelected: (status) async {
            await onFlag(status);
            if (context.mounted) Navigator.pop(context);
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'flagged', child: Text('Flag station')),
            PopupMenuItem(value: 'out_of_service', child: Text('Mark out of service')),
            PopupMenuItem(value: 'active', child: Text('Mark active')),
          ],
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(charger['station_name']?.toString() ?? 'Charging station',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.navy)),
        const SizedBox(height: 5),
        Text(charger['station_address']?.toString() ?? '', style: const TextStyle(color: AppTheme.muted)),
        const SizedBox(height: 18),
        const InfoCard(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Report: Usage & Revenue', style: TextStyle(fontWeight: FontWeight.w800, color: AppTheme.navy)),
            SizedBox(height: 8),
            Text('Report Period: This month (2026-12-01 to 2026-12-06)'),
            Text('Timezone: Riyadh'),
            Text('Currency: SAR'),
            SizedBox(height: 6),
            Text('Sample report data', style: TextStyle(color: AppTheme.muted, fontSize: 11)),
          ],
        )),
        const SizedBox(height: 16),
        const Text('Daily Breakdown', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.navy)),
        const SizedBox(height: 8),
        ...rows.map((row) => Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(row[0], style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.navy)),
              const SizedBox(height: 6),
              Wrap(spacing: 12, runSpacing: 6, children: [
                Text('Bookings: ${row[1]}'),
                Text('Cancelled: ${row[2]}'),
                Text('No-shows: ${row[3]}'),
                Text('Completed: ${row[4]}'),
                Text('Revenue: ${row[5]} SAR', style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.greenDark)),
              ]),
            ]),
          ),
        )),
        const SizedBox(height: 8),
        const InfoCard(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Period totals', style: TextStyle(fontWeight: FontWeight.w800, color: AppTheme.navy)),
            SizedBox(height: 6),
            Text('21 Bookings · 0 Cancelled · 3 No-shows · 18 Completed'),
            Text('585.61 SAR Revenue', style: TextStyle(fontWeight: FontWeight.w800, color: AppTheme.greenDark)),
          ],
        )),
      ],
    ),
  );
}
