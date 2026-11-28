// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/services/app_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../create_report/create_report_screen.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  Future<List<Map<String, dynamic>>> _items = AppRepository().reports();

  Future<void> _createReport() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreateReportScreen()),
    );
    if (mounted) setState(() => _items = AppRepository().reports());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Activity'),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _createReport,
            tooltip: 'Report a station issue',
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _items,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final reports = snapshot.data ?? <Map<String, dynamic>>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              const InfoCard(
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: AppTheme.greenDark),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Charging sessions are not recorded because live '
                        'charger control is not connected to an operator yet.',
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
              const SizedBox(height: 22),
              const Text(
                'Charging sessions',
                style: TextStyle(
                  color: AppTheme.navy,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              const InfoCard(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Column(
                    children: [
                      Icon(
                        Icons.bolt_outlined,
                        color: AppTheme.muted,
                        size: 34,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'No charging sessions yet',
                        style: TextStyle(
                          color: AppTheme.navy,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'When operator session integration is available, '
                        'your charging history can appear here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTheme.muted,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Station reports',
                    style: TextStyle(
                      color: AppTheme.navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _createReport,
                    icon: const Icon(Icons.add, size: 17),
                    label: const Text('New report'),
                  ),
                ],
              ),
              if (reports.isEmpty)
                const InfoCard(
                  child: Text(
                    'You have not submitted any station reports.',
                    style: TextStyle(color: AppTheme.muted, fontSize: 12),
                  ),
                )
              else
                ...reports.map(
                  (report) => Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.report_outlined,
                        color: AppTheme.greenDark,
                      ),
                      title: Text(
                        report['title']?.toString() ?? 'Station report',
                      ),
                      subtitle: Text(
                        report['description']?.toString() ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Text(
                        report['status']?.toString() ?? 'Submitted',
                        style: const TextStyle(
                          color: AppTheme.greenDark,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
