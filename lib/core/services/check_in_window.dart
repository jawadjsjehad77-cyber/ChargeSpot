enum CheckInState { missingWindow, tooEarly, open, expired }

CheckInState checkInState(DateTime? start, DateTime? end, DateTime now) {
  if (start == null || end == null || !end.isAfter(start)) {
    return CheckInState.missingWindow;
  }
  final opens = start.subtract(const Duration(minutes: 15));
  final graceEnd = start.add(const Duration(minutes: 15));
  final closes = end.isBefore(graceEnd) ? end : graceEnd;
  if (now.isBefore(opens)) return CheckInState.tooEarly;
  if (!now.isBefore(closes)) return CheckInState.expired;
  return CheckInState.open;
}
