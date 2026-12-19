// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/services/virtual_station_directory.dart';

class ReservationWindow {
  const ReservationWindow(this.start, this.end, this.portId);
  final DateTime start;
  final DateTime end;
  final String? portId;
}

Future<ReservationWindow?> chooseReservationWindow(
  BuildContext context, {
  Map<String, dynamic>? station,
  DateTime? oldStart,
}) async {
  String? portId;
  if (station != null) {
    final ports = virtualPorts(station).where((port) => port['sensor_status'] == 'available').toList();
    if (ports.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No virtual chargers available. Refresh or choose another station.')));
      return null;
    }
    if (ports.length > 1) {
      final chosen = await showDialog<int>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Choose a virtual charger'),
          children: [
            for (var i = 0; i < ports.length; i++)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text('${ports[i]['label']} · ${ports[i]['connector']}\nSAR ${ports[i]['price_per_kwh']}/kWh'),
                ),
              ),
          ],
        ),
      );
      if (chosen == null || !context.mounted) return null;
      portId = ports[chosen]['id']?.toString();
    } else {
      portId = ports.first['id']?.toString();
    }
  }
  final now = DateTime.now();
  final initial = oldStart != null && oldStart.isAfter(now) ? oldStart.toLocal() : now.add(const Duration(minutes: 5));
  final day = await showDatePicker(context: context, initialDate: initial, firstDate: DateTime(now.year, now.month, now.day), lastDate: now.add(const Duration(days: 90)), helpText: 'Choose reservation date');
  if (day == null || !context.mounted) return null;
  final startTime = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial), helpText: 'Choose charging start time');
  if (startTime == null || !context.mounted) return null;
  final endTime = await showTimePicker(context: context, initialTime: TimeOfDay(hour: (startTime.hour + 1) % 24, minute: startTime.minute), helpText: 'Choose charging end time');
  if (endTime == null || !context.mounted) return null;
  final start = DateTime(day.year, day.month, day.day, startTime.hour, startTime.minute);
  var end = DateTime(day.year, day.month, day.day, endTime.hour, endTime.minute);
  if (!end.isAfter(start)) end = end.add(const Duration(days: 1));
  if (start.isBefore(DateTime.now().subtract(const Duration(minutes: 1))) || end.difference(start) > const Duration(hours: 12)) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Choose a future charging window of 12 hours or less.')));
    return null;
  }
  return ReservationWindow(start, end, portId);
}
