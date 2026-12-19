// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures
import 'package:flutter/material.dart';
import '../../core/services/app_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../home/reservation_dialog.dart';

class SessionDetailsScreen extends StatefulWidget {
  const SessionDetailsScreen({super.key, required this.session});
  final Map<String, dynamic> session;

  @override
  State<SessionDetailsScreen> createState() => _SessionDetailsScreenState();
}

class _SessionDetailsScreenState extends State<SessionDetailsScreen> {
  late Map<String, dynamic> _session = Map.of(widget.session);
  bool _busy = false;

  String get _id => _session['id'].toString();
  String get _status => _session['status']?.toString() ?? 'planned';
  String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return 'Not set';
    return '${date.day}/${date.month}/${date.year} · ${TimeOfDay.fromDateTime(date).format(context)}';
  }

  String _amount(dynamic value) => value is num ? value.toStringAsFixed(2) : '—';

  Future<void> _act(String action, {ReservationWindow? window, double? energy, bool success = true}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final updated = await AppRepository().sessionAction(_id, action, startTime: window?.start, endTime: window?.end, energy: energy, success: success);
      if (!mounted) return;
      setState(() => _session = updated);
      if (action == 'pay') {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(success ? 'Simulated payment successful. Receipt saved.' : 'Simulated payment failed. You can retry.')));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update session: $error')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit() async {
    final window = await chooseReservationWindow(context, oldStart: DateTime.tryParse(_session['start_time']?.toString() ?? ''));
    if (window != null && mounted) await _act('reschedule', window: window);
  }

  Future<void> _cancel() async {
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Cancel reservation?'),
      content: const Text('The virtual charger will be released and the cancellation will be recorded.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep reservation')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Cancel reservation')),
      ],
    ));
    if (confirmed == true && mounted) await _act('cancel');
  }

  Future<void> _finish() async {
    var meter = '';
    String? error;
    final energy = await showDialog<double>(context: context, builder: (ctx) => StatefulBuilder(builder: (context, refresh) => AlertDialog(
      title: const Text('End virtual charging'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Enter simulated meter energy. The bill will be calculated using the reserved tariff.'),
        const SizedBox(height: 12),
        TextField(keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (v) => meter=v, decoration: InputDecoration(labelText: 'Energy delivered (kWh)',errorText: error)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Back')),
        FilledButton(onPressed: () {
          final amount = double.tryParse(meter);
          if (amount == null || !amount.isFinite || amount <= 0 || amount > 300) {
            refresh(() => error = 'Enter a value between 0 and 300'); return;
          }
          Navigator.pop(ctx, amount);
        }, child: const Text('Calculate cost')),
      ],
    )));
    if (energy != null && mounted) await _act('finish', energy: energy);
  }

  Future<void> _pay() async {
    final result = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Simulated payment'),
      content: Text('Total: SAR ${_amount(_session['total_cost'])}\nNo real payment will be processed. Choose an outcome to test payment handling.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Back')),
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Test failure')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm payment')),
      ],
    ));
    if (result != null && mounted) await _act('pay', success: result);
  }

  Widget _detail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(children: [
      Expanded(child: Text(label, style: const TextStyle(color: AppTheme.muted))),
      const SizedBox(width: 12),
      Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.navy))),
    ]),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Session details'), centerTitle: true),
    body: ListView(padding: const EdgeInsets.all(18), children: [
      const Center(child: CircleAvatar(radius: 30, backgroundColor: AppTheme.lightGreen, child: Icon(Icons.ev_station, size: 30, color: AppTheme.greenDark))),
      const SizedBox(height: 14),
      Text(_session['station_name']?.toString() ?? 'Charging station', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppTheme.navy)),
      Text(_session['station_address']?.toString() ?? '', style: const TextStyle(color: AppTheme.muted)),
      const SizedBox(height: 16),
      InfoCard(child: Column(children: [
        _detail('Status', _status.toUpperCase()),
        _detail('Charger', _session['charger_label']?.toString() ?? 'Legacy activity'),
        _detail('Start', _date(_session['start_time'])),
        _detail('End', _date(_session['end_time'])),
        if (_session['rate_per_kwh'] != null) _detail('Virtual tariff', 'SAR ${_amount(_session['rate_per_kwh'])}/kWh'),
        if (_session['energy_kwh'] != null) _detail('Energy', '${_session['energy_kwh']} kWh'),
        if (_session['total_cost'] != null) _detail('Total (simulated)', 'SAR ${_amount(_session['total_cost'])}'),
        if (_session['payment_status'] != null) _detail('Payment', _session['payment_status'].toString().toUpperCase()),
      ])),
      const SizedBox(height: 16),
      if (_busy) const LinearProgressIndicator(),
      if (_status == 'planned') ...[
        FilledButton.icon(onPressed: _busy ? null : _edit, icon: const Icon(Icons.edit_calendar), label: const Text('Modify reservation')),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _busy ? null : () => _act('start'), icon: const Icon(Icons.bolt), label: const Text('Check in & start charging')),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _busy ? null : _cancel, icon: const Icon(Icons.cancel_outlined), label: const Text('Cancel reservation')),
      ],
      if (_status == 'charging') FilledButton.icon(onPressed: _busy ? null : _finish, icon: const Icon(Icons.stop_circle_outlined), label: const Text('End charging & calculate cost')),
      if (_status == 'completed' && _session['total_cost'] != null && _session['payment_status'] != 'succeeded')
        FilledButton.icon(onPressed: _busy ? null : _pay, icon: const Icon(Icons.payment), label: const Text('Pay virtual charging bill')),
      if (_session['receipt_id'] != null) ...[
        const SizedBox(height: 12),
        InfoCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Digital receipt', style: TextStyle(fontWeight: FontWeight.w800, color: AppTheme.navy, fontSize: 17)),
          _detail('Reference', _session['receipt_id'].toString()),
          _detail('Amount', 'SAR ${_amount(_session['total_cost'])}'),
          _detail('Energy', '${_session['energy_kwh']} kWh'),
          _detail('Station', _session['station_name'].toString()),
          _detail('Result', 'Simulated payment confirmed'),
        ])),
      ],
      const SizedBox(height: 12),
      const Text('Check in within 15 minutes of your start time. Virtual chargers, tariff, meter readings and payments are simulated; no physical charger is operated and no money is charged.', style: TextStyle(color: AppTheme.muted, fontSize: 11)),
    ]),
  );
}
