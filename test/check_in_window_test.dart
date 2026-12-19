import 'package:chargespot/core/services/check_in_window.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime.utc(2026, 12, 19, 19);
  final end = start.add(const Duration(hours: 1));
  test('check-in explains older missing time windows', () {
    expect(checkInState(null, end, start), CheckInState.missingWindow);
    expect(checkInState(start, null, start), CheckInState.missingWindow);
  });
  test('check-in opens fifteen minutes before start', () {
    expect(checkInState(start, end, start.subtract(const Duration(minutes: 16))), CheckInState.tooEarly);
    expect(checkInState(start, end, start.subtract(const Duration(minutes: 15))), CheckInState.open);
    expect(checkInState(start, end, start), CheckInState.open);
  });
  test('check-in closes at grace end or reservation end', () {
    expect(checkInState(start, end, start.add(const Duration(minutes: 15))), CheckInState.expired);
    expect(checkInState(start, start.add(const Duration(minutes: 5)), start.add(const Duration(minutes: 5))), CheckInState.expired);
  });
}
