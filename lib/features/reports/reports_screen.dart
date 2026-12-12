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
  final Set<String> _selectedSessionIds = <String>{};
  bool _selectionMode = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _sessions = AppRepository().sessions();
    _reports = AppRepository().reports();
  }

  void _toggleSelectionMode() {
    setState(() {
      _selectionMode = !_selectionMode;
      _selectedSessionIds.clear();
    });
  }

  void _toggleSession(String id, bool selected) {
    setState(() {
      if (selected) {
        _selectedSessionIds.add(id);
      } else {
        _selectedSessionIds.remove(id);
      }
    });
  }

  Future<void> _deleteSelectedSessions() async {
    if (_selectedSessionIds.isEmpty) return;
    final count = _selectedSessionIds.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete selected sessions?'),
        content: Text(
          'The selected sessions will be removed from Activity. Completed sessions will remain available in Session history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ids = _selectedSessionIds.toList(growable: false);
    try {
      final deletedCount = await AppRepository().deleteSessions(ids);
      if (!mounted) return;
      setState(() {
        _selectedSessionIds.clear();
        _selectionMode = false;
        _reload();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$deletedCount session${deletedCount == 1 ? '' : 's'} removed from Activity. Completed sessions remain in history.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete sessions: $error')),
      );
    }
  }

  Future<void> _markCompleted(String id) async {
    try {
      await AppRepository().updateSessionStatus(id, 'completed');
      if (mounted) setState(_reload);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update session: $e')),
      );
    }
  }

  Future<void> _openHistory(List<Map<String, dynamic>> sessions) async {
    try {
      final completed = await AppRepository().completedSessions();
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => _SessionHistoryScreen(sessions: completed),
        ),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load completed history: $error')),
      );
    }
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
      title: Text(
        _selectionMode ? '${_selectedSessionIds.length} selected' : 'Activity',
      ),
      centerTitle: true,
      actions: [
        if (_selectionMode)
          IconButton(
            onPressed: _selectedSessionIds.isEmpty
                ? null
                : _deleteSelectedSessions,
            tooltip: 'Delete selected sessions',
            icon: const Icon(Icons.delete_outline),
          ),
        IconButton(
          onPressed: _toggleSelectionMode,
          tooltip: _selectionMode ? 'Cancel selection' : 'Select sessions',
          icon: Icon(_selectionMode ? Icons.close : Icons.checklist),
        ),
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
              if (!_selectionMode)
                TextButton.icon(
                  onPressed: _addSession,
                  icon: const Icon(Icons.add, size: 17),
                  label: const Text('Add'),
                )
              else
                TextButton(
                  onPressed: () async {
                    final items = await _sessions;
                    if (!mounted) return;
                    setState(() {
                      final ids = items
                          .map((e) => e['id']?.toString())
                          .whereType<String>()
                          .toSet();
                      if (_selectedSessionIds.length == ids.length) {
                        _selectedSessionIds.clear();
                      } else {
                        _selectedSessionIds
                          ..clear()
                          ..addAll(ids);
                      }
                    });
                  },
                  child: const Text('Select all'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _sessions,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const InfoCard(
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return InfoCard(
                  child: Text('Could not load sessions: ${snapshot.error}'),
                );
              }
              final items = snapshot.data ?? [];
              if (items.isEmpty) {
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
              }
              return Column(
                children: items.map((session) {
                  final id = session['id']?.toString() ?? '';
                  final selected = _selectedSessionIds.contains(id);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      onTap: _selectionMode && id.isNotEmpty
                          ? () => _toggleSession(id, !selected)
                          : null,
                      leading: _selectionMode
                          ? Checkbox(
                              value: selected,
                              activeColor: AppTheme.greenDark,
                              onChanged: id.isEmpty
                                  ? null
                                  : (value) =>
                                        _toggleSession(id, value ?? false),
                            )
                          : const CircleAvatar(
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
                        _sessionSubtitle(session),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      isThreeLine: true,
                      trailing: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _status(session['status']?.toString() ?? 'planned'),
                            style: const TextStyle(color: AppTheme.greenDark, fontSize: 10, fontWeight: FontWeight.w700),
                          ),
                          if ((session['status']?.toString() ?? 'planned') == 'planned')
                            IconButton(
                              tooltip: 'Mark as completed',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.check_circle_outline, color: AppTheme.greenDark),
                              onPressed: id.isEmpty ? null : () => _markCompleted(id),
                            ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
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
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const InfoCard(
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final items = snapshot.data ?? [];
              if (items.isEmpty) {
                return const InfoCard(
                  child: Text(
                    'You have not submitted any station reports.',
                    style: TextStyle(color: AppTheme.muted, fontSize: 12),
                  ),
                );
              }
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
    floatingActionButton: FutureBuilder<List<Map<String, dynamic>>>(
      future: _sessions,
      builder: (context, snapshot) => FloatingActionButton(
        heroTag: 'session-history',
        tooltip: 'Completed session history',
        onPressed: snapshot.hasData ? () => _openHistory(snapshot.data!) : null,
        child: const Icon(Icons.history),
      ),
    ),
    bottomNavigationBar: _selectionMode && _selectedSessionIds.isNotEmpty
        ? SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
                onPressed: _deleteSelectedSessions,
                icon: const Icon(Icons.delete_outline),
                label: Text('Delete ${_selectedSessionIds.length} selected'),
              ),
            ),
          )
        : null,
  );

  String _sessionSubtitle(Map<String, dynamic> session) {
    final start = DateTime.tryParse(session['start_time']?.toString() ?? '');
    final end = DateTime.tryParse(session['end_time']?.toString() ?? '');
    final address = session['station_address']?.toString() ?? '';
    if (start == null || end == null) return '$address\nAdded ${_date(session['created_at'])}';
    return '$address\n${TimeOfDay.fromDateTime(start).format(context)} – ${TimeOfDay.fromDateTime(end).format(context)}';
  }

  String _date(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '');
    if (date == null) return 'just now';
    return '${date.toLocal().day}/${date.toLocal().month}/${date.toLocal().year}';
  }

  String _status(String value) => value.replaceAll('_', ' ').toUpperCase();
}

class _SessionHistoryScreen extends StatelessWidget {
  const _SessionHistoryScreen({required this.sessions});
  final List<Map<String, dynamic>> sessions;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Session history'), centerTitle: true),
    body: sessions.isEmpty
        ? const Center(child: Text('No completed sessions yet.'))
        : ListView.builder(
            padding: const EdgeInsets.all(18),
            itemCount: sessions.length,
            itemBuilder: (context, index) {
              final session = sessions[index];
              final start = DateTime.tryParse(session['start_time']?.toString() ?? '');
              final end = DateTime.tryParse(session['end_time']?.toString() ?? '');
              final window = start == null || end == null
                  ? 'Completed session'
                  : '${TimeOfDay.fromDateTime(start).format(context)} – ${TimeOfDay.fromDateTime(end).format(context)}';
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppTheme.lightGreen,
                    child: Icon(Icons.check, color: AppTheme.greenDark),
                  ),
                  title: Text(session['station_name']?.toString() ?? 'Charging station'),
                  subtitle: Text('${session['station_address'] ?? ''}\n$window'),
                  trailing: const Text('COMPLETED', style: TextStyle(color: AppTheme.greenDark, fontSize: 10, fontWeight: FontWeight.w700)),
                ),
              );
            },
          ),
  );
}
