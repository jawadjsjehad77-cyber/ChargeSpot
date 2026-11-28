// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures, unnecessary_underscores
import 'package:flutter/material.dart';
import '../../core/services/app_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../home/stations_screen.dart';
import '../create_report/create_report_screen.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late Future<List<Map<String, dynamic>>> _sessions;
  late Future<List<Map<String, dynamic>>> _reports;
  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _sessions = AppRepository().sessions();
    _reports = AppRepository().reports();
  }

  Future<void> _addSession() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StationsScreen()),
    );
    if (mounted) setState(_reload);
  }

  Future<void> _createReport() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreateReportScreen()),
    );
    if (mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Activity'),
      centerTitle: true,
      actions: [
        IconButton(
          onPressed: _addSession,
          tooltip: 'Find a station and add a session',
          icon: const Icon(Icons.add),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: () async {
        setState(_reload);
        await _sessions;
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Charging sessions',
                style: TextStyle(
                  color: AppTheme.navy,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              TextButton.icon(
                onPressed: _addSession,
                icon: const Icon(Icons.add, size: 17),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _sessions,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting)
                return const InfoCard(
                  child: Center(child: CircularProgressIndicator()),
                );
              if (snapshot.hasError)
                return InfoCard(
                  child: Text('Could not load sessions: ${snapshot.error}'),
                );
              final items = snapshot.data ?? [];
              if (items.isEmpty)
                return InfoCard(
                  child: Column(
                    children: [
                      const Icon(
                        Icons.bolt_outlined,
                        color: AppTheme.muted,
                        size: 36,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'No charging sessions yet',
                        style: TextStyle(
                          color: AppTheme.navy,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Find a nearby station and tap + to add it here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.muted, fontSize: 11),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _addSession,
                        icon: const Icon(Icons.add),
                        label: const Text('Find a station'),
                      ),
                    ],
                  ),
                );
              return Column(
                children: items
                    .map(
                      (session) => Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: AppTheme.lightGreen,
                            child: Icon(
                              Icons.ev_station,
                              color: AppTheme.greenDark,
                            ),
                          ),
                          title: Text(
                            session['station_name']?.toString() ??
                                'Charging station',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppTheme.navy,
                            ),
                          ),
                          subtitle: Text(
                            '${session['station_address'] ?? ''}\nAdded ${_date(session['created_at'])}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          isThreeLine: true,
                          trailing: Text(
                            _status(session['status']?.toString() ?? 'planned'),
                            style: const TextStyle(
                              color: AppTheme.greenDark,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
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
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _reports,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting)
                return const InfoCard(
                  child: Center(child: CircularProgressIndicator()),
                );
              final items = snapshot.data ?? [];
              if (items.isEmpty)
                return const InfoCard(
                  child: Text(
                    'You have not submitted any station reports.',
                    style: TextStyle(color: AppTheme.muted, fontSize: 12),
                  ),
                );
              return Column(
                children: items
                    .map(
                      (report) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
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
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 12),
          const Text(
            'A saved session is a ChargeSpot activity record. Starting, stopping, or monitoring a physical charger requires a compatible operator API.',
            style: TextStyle(color: AppTheme.muted, fontSize: 10, height: 1.4),
          ),
        ],
      ),
    ),
  );

  String _date(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '');
    if (date == null) return 'just now';
    return '${date.toLocal().day}/${date.toLocal().month}/${date.toLocal().year}';
  }

  String _status(String value) => value.replaceAll('_', ' ').toUpperCase();
}
