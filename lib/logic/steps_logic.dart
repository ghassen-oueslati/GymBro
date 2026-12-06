// Daily step accumulation from a cumulative pedometer counter. Pure Dart.
//
// Android's step sensor reports steps since the last reboot. We keep the last
// raw value and add each positive delta to the current day. A drop in the raw
// value means the phone rebooted, so the new raw value itself is the delta.

class StepReadingResult {
  StepReadingResult(
      {required this.days, required this.lastRaw, required this.lastDate});

  /// dayKey -> steps for the tracked profile (a new map; input is not mutated).
  final Map<String, int> days;
  final int lastRaw;
  final String lastDate;
}

/// Largest delta accepted from one reading. Guards against a bogus first
/// reading after reinstall or a sensor glitch adding e.g. 400k steps.
const int kMaxStepDelta = 60000;

StepReadingResult applyStepReading({
  required Map<String, int> days,
  required int? lastRaw,
  required int raw,
  required String today,
}) {
  final out = Map<String, int>.from(days);
  out.putIfAbsent(today, () => 0);
  if (lastRaw == null) {
    // First reading ever: only establishes the baseline.
    return StepReadingResult(days: out, lastRaw: raw, lastDate: today);
  }
  var delta = raw - lastRaw;
  if (delta < 0) delta = raw; // reboot
  if (delta > kMaxStepDelta) delta = 0; // implausible jump: rebaseline
  out[today] = (out[today] ?? 0) + delta;
  return StepReadingResult(days: out, lastRaw: raw, lastDate: today);
}

/// "8.4k" style label for calendar cells.
String compactSteps(int n) {
  if (n < 1000) return '$n';
  final k = n / 1000;
  return k >= 10 ? '${k.round()}k' : '${(k * 10).round() / 10}k';
}
