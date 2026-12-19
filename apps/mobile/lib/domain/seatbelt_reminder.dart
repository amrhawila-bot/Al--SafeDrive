/// Seatbelt reminder logic. There is NO seatbelt sensor input:
/// confirmation is the driver tapping the checklist. Until then,
/// remind periodically during the trip. Never claim the belt is
/// worn/unworn from any sensor.
class SeatbeltReminder {
  final Duration interval;
  bool confirmed = false;
  DateTime? _tripStartedAt;
  DateTime? _lastReminderAt;
  int reminderCount = 0;

  SeatbeltReminder({this.interval = const Duration(minutes: 2)});

  void tripStarted(DateTime now) {
    _tripStartedAt = now;
    _lastReminderAt = null;
    reminderCount = 0;
  }

  void tripEnded() {
    _tripStartedAt = null;
    _lastReminderAt = null;
  }

  void confirm() => confirmed = true;
  void unconfirm() => confirmed = false;

  /// True when a reminder should fire now (and records it).
  /// First reminder fires immediately at trip start if unconfirmed,
  /// then every [interval] until confirmed.
  bool reminderDue(DateTime now) {
    if (confirmed || _tripStartedAt == null) return false;
    final last = _lastReminderAt;
    if (last == null || now.difference(last) >= interval) {
      _lastReminderAt = now;
      reminderCount++;
      return true;
    }
    return false;
  }
}
