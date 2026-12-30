/// Wall-Clock Deadline Pomodoro Timer Engine (v4.2).
/// Computes remaining time directly from a persisted `sessionEndEpochMs`
/// instead of decrementing a counter on each timer tick — guaranteeing
/// 0 seconds of drift across Android Doze, screen lock, or Windows sleep!
class WallClockTimerMath {
  /// Returns `(secondsLeft, overtimeSeconds, shouldComplete)` for a running session at [now].
  static ({int secondsLeft, int overtimeSeconds, bool shouldComplete}) reconcile({
    required DateTime now,
    required int sessionEndEpochMs,
    required bool isFocusPhase,
    required bool flowOvertimeEnabled,
  }) {
    final nowMs = now.millisecondsSinceEpoch;
    final diffMs = sessionEndEpochMs - nowMs;
    if (diffMs > 0) {
      return (
        secondsLeft: (diffMs / 1000).ceil(),
        overtimeSeconds: 0,
        shouldComplete: false,
      );
    }
    if (isFocusPhase && flowOvertimeEnabled) {
      final overSecs = ((-diffMs) / 1000).floor().clamp(1, 24 * 3600);
      return (
        secondsLeft: 0,
        overtimeSeconds: overSecs,
        shouldComplete: false,
      );
    }
    return (
      secondsLeft: 0,
      overtimeSeconds: 0,
      shouldComplete: true,
    );
  }
}
