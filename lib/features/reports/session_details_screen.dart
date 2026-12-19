// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures
import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/services/check_in_window.dart';
import '../../core/widgets/booking_feedback.dart';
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
  bool _refreshing = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    unawaited(_refreshSession());
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _refreshSession());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refreshSession() async {
    if (_busy || _refreshing || !mounted) return;
    _refreshing = true;
    final id = _id;
    try {
      final updated = await AppRepository().session(id);
      if (mounted && !_busy && id == _id) setState(() => _session = updated);
    } catch (_) {
      if (mounted && !_busy) setState(() {});
    } finally {
      _refreshing = false;
    }
  }

  DateTime? get _start => DateTime.tryParse(_session['start_time']?.toString() ?? '');
  DateTime? get _end => DateTime.tryParse(_session['end_time']?.toString() ?? '');
  CheckInState get _checkIn => _session['charger_port_id'] == null
      ? CheckInState.missingWindow : checkInState(_start, _end, DateTime.now());

  String get _checkInMessage {
    switch (_checkIn) {
      case CheckInState.missingWindow:
        return 'This older activity needs a booked charger and time window. Modify the reservation or choose Start now.';
      case CheckInState.tooEarly:
        return 'Check-in opens at ${_date(_start!.subtract(const Duration(minutes: 15)))}. You can move the reservation earlier if a charger is available.';
      case CheckInState.expired:
        return 'Your check-in window has expired. Choose a new reservation.';
      case CheckInState.open:
        return 'Check-in is open. You can start charging now.';
    }
  }

  Future<void> _checkInPressed() async {
    if (_busy) return;
    if (_checkIn == CheckInState.open) {
      await _act('start');
      return;
    }
    if (_checkIn == CheckInState.expired) {
      showBookingFeedback(context, _checkInMessage);
      return;
    }
    final choice = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Check-in not open'),
      content: Text('$_checkInMessage\n\nStart now moves this reservation to a one-hour slot beginning now, if the charger and your schedule are available.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Keep booking')),
        TextButton(onPressed: () => Navigator.pop(ctx, 'edit'), child: const Text('Modify')),
        FilledButton(onPressed: () => Navigator.pop(ctx, 'now'), child: const Text('Start now')),
      ],
    ));
    if (!mounted || choice == null) return;
    if (choice == 'edit') {
      await _edit();
      return;
    }
    setState(() => _busy = true);
    try {
      final now = DateTime.now();
      final moved = await AppRepository().sessionAction(_id, 'reschedule', startTime: now, endTime: now.add(const Duration(hours: 1)));
      if (!mounted) return;
      setState(() => _session = moved);
      final started = await AppRepository().sessionAction(_id, 'start');
      if (!mounted) return;
      setState(() => _session = started);
      showBookingFeedback(context, 'Reservation updated. Charging started.', error: false);
    } catch (error) {
      if (mounted) showBookingFeedback(context, bookingErrorMessage(error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        unawaited(_refreshSession());
      }
    }
  }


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
        showBookingFeedback(context, success ? 'Simulated payment successful. Receipt saved.' : 'Simulated payment failed. You can retry.', error: !success);
      } else if (action == 'start') {
        showBookingFeedback(context, 'Charging started.', error: false);
      } else if (action == 'reschedule') {
        showBookingFeedback(context, 'Reservation updated.', error: false);
      }
    } catch (error) {
      if (mounted) showBookingFeedback(context, bookingErrorMessage(error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        unawaited(_refreshSession());
      }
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
        OutlinedButton.icon(onPressed: _busy ? null : _checkInPressed, icon: const Icon(Icons.bolt), label: const Text('Check in & start charging')),
        const SizedBox(height: 6),
        Text(_checkInMessage, style: TextStyle(color: _checkIn == CheckInState.open ? AppTheme.greenDark : AppTheme.muted, fontSize: 12)),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _busy ? null : _cancel, icon: const Icon(Icons.cancel_outlined), label: const Text('Cancel reservation')),
      ],
      if (_status == 'charging') ...[
        FilledButton.icon(onPressed: _busy ? null : _finish, icon: const Icon(Icons.stop_circle_outlined), label: const Text('End charging & calculate cost')),
        const SizedBox(height: 8),
        Text('Charging automatically ends at ${_date(_end)}. The virtual meter estimates energy from charger power and elapsed time.', style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
      ],
      if (_status == 'cancelled') const Text('This reservation is cancelled or expired. Add a new session from Search to book again.', style: TextStyle(color: AppTheme.muted)),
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
