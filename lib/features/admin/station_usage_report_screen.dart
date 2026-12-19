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
  String _period = 'Weekly';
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

  DateTime get _end => switch (_period) {
    'Daily' => _weekStart.add(const Duration(days: 1)),
    'Monthly' => DateTime(_weekStart.year, _weekStart.month + 1),
    _ => _weekStart.add(const Duration(days: 7)),
  };

  DateTime _periodStart(DateTime date) => switch (_period) {
    'Daily' => DateTime(date.year, date.month, date.day),
    'Monthly' => DateTime(date.year, date.month),
    _ => _monday(date),
  };

  void _reload() {
    final end = _end;
    final name = (widget.charger['station_name'] ?? widget.charger['name'] ?? '').toString();
    final id = widget.charger['id']?.toString();
    final sessionQuery = _db.from('charging_sessions').select().eq('is_demo', false);
    final reservationQuery = _db.from('reservations').select().eq('is_demo', false);
    final sessions = id == null ? sessionQuery.eq('station_name', name) : sessionQuery.eq('station_id', id);
    final reservations = id == null ? reservationQuery.eq('station_name', name) : reservationQuery.eq('station_id', id);
    _report = Future.wait([
      sessions.gt('end_time', _weekStart.toUtc().toIso8601String()).lt('start_time', end.toUtc().toIso8601String()).order('start_time'),
      reservations.gte('start_at', _weekStart.toUtc().toIso8601String()).lt('start_at', end.toUtc().toIso8601String()).order('start_at'),
      if (id != null)
        _db.from('payment_transactions').select('amount,created_at,status')
            .eq('station_id', id).eq('is_simulated', true).eq('status','succeeded')
            .gte('created_at',_weekStart.toUtc().toIso8601String()).lt('created_at',end.toUtc().toIso8601String())
      else
        Future.value(<Map<String,dynamic>>[]),
    ]).then((rows) => {
      'sessions': (rows[0] as List).map((e) => Map<String, dynamic>.from(e)).toList(),
      'reservations': (rows[1] as List).map((e) => Map<String, dynamic>.from(e)).toList(),
      'payments': (rows[2] as List).map((e) => Map<String, dynamic>.from(e)).toList(),
    });
  }

  Future<void> _chooseWeek() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _weekStart,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'Choose a date for the report',
    );
    if (selected == null || !mounted) return;
    setState(() {
      _weekStart = _periodStart(selected);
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
    final weekEnd = _end.subtract(const Duration(days: 1));
    final name = (widget.charger['station_name'] ?? widget.charger['name'] ?? 'Charging station').toString();
    return Scaffold(
      appBar: AppBar(
        title: Text('$_period report'),
        actions: [
          PopupMenuButton<String>(tooltip: 'Report period', icon: const Icon(Icons.date_range), onSelected: (value) => setState(() { _period = value; _weekStart = _periodStart(_weekStart); _reload(); }), itemBuilder: (_) => const [PopupMenuItem(value: 'Daily', child: Text('Daily')), PopupMenuItem(value: 'Weekly', child: Text('Weekly')), PopupMenuItem(value: 'Monthly', child: Text('Monthly'))]),
          TextButton.icon(
            onPressed: _chooseWeek,
            icon: const Icon(Icons.calendar_month, size: 17),
            label: Text(_date(_weekStart)),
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
              child: Text('Unable to load station activity: ${snapshot.error}', textAlign: TextAlign.center),
            ));
          }
          final data = snapshot.data!;
          final sessions = data['sessions'] as List<Map<String, dynamic>>;
          final reservations = data['reservations'] as List<Map<String, dynamic>>;
          final payments = data['payments'] as List<Map<String, dynamic>>;
          final revenue = payments.fold<double>(0, (total, row) => total + ((row['amount'] as num?)?.toDouble() ?? 0));
          final energy = sessions.fold<double>(0, (sum, row) => sum + ((row['energy_kwh'] as num?)?.toDouble() ?? 0));
          final portCount = (widget.charger['virtualPorts'] as List?)?.length ?? 0;
          int usedMinutesFor(List<Map<String, dynamic>> rows) => rows.fold<int>(0, (sum, row) {
            final start = DateTime.tryParse(row['checked_in_at']?.toString() ?? '')?.toLocal();
            final finish = DateTime.tryParse(row['finished_at']?.toString() ?? '')?.toLocal();
            if (start == null || finish == null) return sum;
            final rangeStart = start.isBefore(_weekStart) ? _weekStart : start;
            final rangeEnd = finish.isAfter(_end) ? _end : finish;
            return sum + (rangeEnd.isAfter(rangeStart) ? rangeEnd.difference(rangeStart).inMinutes : 0);
          });
          final usedMinutes = usedMinutesFor(sessions);
          final availableMinutes = _end.difference(_weekStart).inMinutes * portCount;
          final utilization = availableMinutes == 0 ? '—' : '${(100 * usedMinutes / availableMinutes).clamp(0,100).toStringAsFixed(1)}%';
          final completed = sessions.where((e) => e['status'] == 'completed').length;
          final planned = sessions.where((e) => e['status'] == 'planned').length;
          final cancelled = sessions.where((e) => e['status'] == 'cancelled').length;
          final reserved = reservations.where((e) => e['status'] == 'reserved').length;
          final cancelledReservations = reservations.where((e) => e['status'] == 'cancelled').length;
          final daily = <DateTime, List<Map<String, dynamic>>>{};
          for (var i = 0; i < _end.difference(_weekStart).inDays; i++) {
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
                        Text('Selected ${_period.toLowerCase()} period', style: const TextStyle(fontSize: 11, color: AppTheme.muted)),
                        Text('${_date(_weekStart)} – ${_date(weekEnd)}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.navy)),
                      ])),
                      const Icon(Icons.edit_calendar, color: AppTheme.greenDark),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text('$_period overview', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.navy)),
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
                  _metric('Virtual revenue (SAR)', revenue.toStringAsFixed(2), Icons.payments_outlined),
                  _metric('Energy (kWh)', energy.toStringAsFixed(2), Icons.electric_bolt),
                  _metric('Recorded utilization', utilization, Icons.insights),
                  _metric('Payments', '${payments.length}', Icons.receipt_long),
                ],
              ),
              const SizedBox(height: 8),
              Text('Cancelled reservations: $cancelledReservations', style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
              const SizedBox(height: 18),
              if (portCount > 0) ...[
                const Text('Individual charger utilization', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.navy)),
                const Text('Recorded completed charging time ÷ selected-period capacity. Virtual network estimates.', style: TextStyle(color: AppTheme.muted, fontSize: 11)),
                for (final port in (widget.charger['virtualPorts'] as List))
                  Builder(builder: (context) {
                    final records = sessions.where((row) => row['charger_port_id'] == port['id']).toList();
                    final capacity = _end.difference(_weekStart).inMinutes;
                    final rate = capacity == 0 ? 0.0 : (usedMinutesFor(records) / capacity).clamp(0.0, 1.0).toDouble();
                    return Card(child: ListTile(
                      leading: const Icon(Icons.ev_station, color: AppTheme.greenDark),
                      title: Text(port['label']?.toString() ?? 'Charger'),
                      subtitle: LinearProgressIndicator(value: rate, color: AppTheme.greenDark, backgroundColor: AppTheme.lightGreen),
                      trailing: Text('${(rate * 100).toStringAsFixed(1)}%'),
                    ));
                  }),
                const SizedBox(height: 18),
              ],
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
                        Expanded(child: Text(_date(entry.key), style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.navy))),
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
                'Revenue totals are from successful simulated payments, not real money. Recorded utilization uses completed virtual charging time divided by the current virtual port capacity for this period; it is not physical charger occupancy.',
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
