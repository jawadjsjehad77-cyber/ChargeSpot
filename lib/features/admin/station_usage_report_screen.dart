// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

class StationUsageReportScreen extends StatefulWidget {
  const StationUsageReportScreen({
    super.key,
    required this.charger,
    required this.onFlag,
  });

  final Map<String, dynamic> charger;
  final Future<void> Function(String status) onFlag;

  @override
  State<StationUsageReportScreen> createState() => _StationUsageReportScreenState();
}

class _StationUsageReportScreenState extends State<StationUsageReportScreen> {
  final _db = Supabase.instance.client;
  late DateTime _weekStart;
  late Future<Map<String, dynamic>> _report;

  DateTime _monday(DateTime value) {
    final date = DateTime(value.year, value.month, value.day);
    return date.subtract(Duration(days: date.weekday - DateTime.monday));
  }

  @override
  void initState() {
    super.initState();
    _weekStart = _monday(DateTime.now());
    _reload();
  }

  void _reload() {
    final end = _weekStart.add(const Duration(days: 7));
    final name = (widget.charger['station_name'] ?? widget.charger['name'] ?? '').toString();
    _report = Future.wait([
      _db.from('charging_sessions').select()
          .eq('station_name', name)
          .eq('is_demo', false)
          .gte('start_time', _weekStart.toIso8601String())
          .lt('start_time', end.toIso8601String())
          .order('start_time'),
      _db.from('reservations').select()
          .eq('station_name', name)
          .eq('is_demo', false)
          .gte('start_at', _weekStart.toIso8601String())
          .lt('start_at', end.toIso8601String())
          .order('start_at'),
    ]).then((rows) => {
      'sessions': (rows[0] as List).map((e) => Map<String, dynamic>.from(e)).toList(),
      'reservations': (rows[1] as List).map((e) => Map<String, dynamic>.from(e)).toList(),
    });
  }

  Future<void> _chooseWeek() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _weekStart,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'Choose any date in the week',
    );
    if (selected == null || !mounted) return;
    setState(() {
      _weekStart = _monday(selected);
      _reload();
    });
  }

  String _date(DateTime date) => '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  String _time(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    return date == null ? 'Time not set' : TimeOfDay.fromDateTime(date).format(context);
  }

  @override
  Widget build(BuildContext context) {
    final weekEnd = _weekStart.add(const Duration(days: 6));
    final name = (widget.charger['station_name'] ?? widget.charger['name'] ?? 'Charging station').toString();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Station weekly report'),
        actions: [
          TextButton.icon(
            onPressed: _chooseWeek,
            icon: const Icon(Icons.calendar_month, size: 17),
            label: Text('Week of ${_date(_weekStart)}'),
          ),
          if (widget.charger['isDirectoryOnly'] != true)
            PopupMenuButton<String>(
              tooltip: 'Station actions',
              onSelected: (status) async {
                await widget.onFlag(status);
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
      body: FutureBuilder<Map<String, dynamic>>(
        future: _report,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Unable to load this week’s station activity: ${snapshot.error}', textAlign: TextAlign.center),
            ));
          }
          final data = snapshot.data!;
          final sessions = data['sessions'] as List<Map<String, dynamic>>;
          final reservations = data['reservations'] as List<Map<String, dynamic>>;
          final completed = sessions.where((e) => e['status'] == 'completed').length;
          final planned = sessions.where((e) => e['status'] == 'planned').length;
          final cancelled = sessions.where((e) => e['status'] == 'cancelled').length;
          final reserved = reservations.where((e) => e['status'] == 'reserved').length;
          final cancelledReservations = reservations.where((e) => e['status'] == 'cancelled').length;
          final daily = <DateTime, List<Map<String, dynamic>>>{};
          for (var i = 0; i < 7; i++) {
            final day = _weekStart.add(Duration(days: i));
            daily[day] = [];
          }
          for (final row in sessions) {
            final date = DateTime.tryParse(row['start_time']?.toString() ?? '')?.toLocal();
            if (date != null) daily[DateTime(date.year, date.month, date.day)]?.add({...row, '_kind': 'Session'});
          }
          for (final row in reservations) {
            final date = DateTime.tryParse(row['start_at']?.toString() ?? '')?.toLocal();
            if (date != null) daily[DateTime(date.year, date.month, date.day)]?.add({...row, '_kind': 'Reservation'});
          }
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Text(name, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: AppTheme.navy)),
              const SizedBox(height: 5),
              Text(widget.charger['station_address']?.toString() ?? widget.charger['address']?.toString() ?? 'Address not listed', style: const TextStyle(color: AppTheme.muted)),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_month, color: AppTheme.greenDark),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Selected week', style: TextStyle(fontSize: 11, color: AppTheme.muted)),
                        Text('${_date(_weekStart)} – ${_date(weekEnd)}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.navy)),
                      ])),
                      const Icon(Icons.edit_calendar, color: AppTheme.greenDark),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text('Weekly overview', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.navy)),
              const SizedBox(height: 9),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                childAspectRatio: 1.9,
                children: [
                  _metric('Reservations', '${reservations.length}', Icons.event_available),
                  _metric('Charging sessions', '${sessions.length}', Icons.bolt),
                  _metric('Completed', '$completed', Icons.check_circle_outline),
                  _metric('Planned', '$planned', Icons.schedule),
                  _metric('Cancelled sessions', '$cancelled', Icons.cancel_outlined),
                  _metric('Still reserved', '$reserved', Icons.bookmark_outline),
                ],
              ),
              const SizedBox(height: 8),
              Text('Cancelled reservations: $cancelledReservations', style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
              const SizedBox(height: 18),
              const Text('Daily activity', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.navy)),
              const SizedBox(height: 8),
              ...daily.entries.map((entry) {
                final items = entry.value;
                return Card(
                  margin: const EdgeInsets.only(bottom: 9),
                  child: Padding(
                    padding: const EdgeInsets.all(13),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text('${_date(entry.key)}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.navy))),
                        Text('${items.length} records', style: const TextStyle(color: AppTheme.greenDark, fontWeight: FontWeight.w700, fontSize: 11)),
                      ]),
                      if (items.isEmpty) const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text('No recorded activity', style: TextStyle(color: AppTheme.muted, fontSize: 12)),
                      ),
                      ...items.map((item) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(item['_kind'] == 'Session' ? Icons.bolt : Icons.event, color: AppTheme.greenDark),
                        title: Text(item['_kind'] == 'Session' ? 'Charging session' : 'Reservation'),
                        subtitle: Text('${_time(item['start_time'] ?? item['start_at'])} – ${_time(item['end_time'] ?? item['end_at'])}'),
                        trailing: Text((item['status'] ?? 'unknown').toString().toUpperCase(), style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppTheme.greenDark)),
                      )),
                    ]),
                  ),
                );
              }),
              const SizedBox(height: 10),
              const InfoCard(child: Text(
                'Only non-demo records saved for this station are included. Revenue is not attributed to a station because the current payment transaction records do not contain a station reference. No sample or estimated revenue is shown as real data.',
                style: TextStyle(color: AppTheme.muted, fontSize: 11, height: 1.4),
              )),
            ],
          );
        },
      ),
    );
  }

  Widget _metric(String label, String value, IconData icon) => Card(
    child: Padding(
      padding: const EdgeInsets.all(11),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, color: AppTheme.greenDark, size: 18),
        const SizedBox(height: 5),
        Text(value, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: AppTheme.navy)),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: AppTheme.muted)),
      ]),
    ),
  );
}
