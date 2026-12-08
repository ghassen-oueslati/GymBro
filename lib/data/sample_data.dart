import 'dart:math';

import '../models/models.dart';

/// Adds five weeks of made-up sessions and steps, all flagged as sample.
/// Push Mon, Pull Wed (first profile only), Legs Fri. The first exercise of
/// each template is deliberately stuck so the stall nudges show.
void addSampleData(AppData data) {
  if (data.profiles.isEmpty || data.templates.isEmpty) return;
  final a = data.profiles[0];
  final b = data.profiles.length > 1 ? data.profiles[1] : null;
  const bases = [
    [60.0, 40.0, 20.0, 8.0, 25.0],
    [100.0, 0.0, 50.0, 20.0, 10.0],
    [80.0, 60.0, 120.0, 30.0, 60.0],
  ];
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, now.day - 35, 18);
  final rng = Random(7);

  for (var d = 0; d < 35; d++) {
    final day = DateTime(start.year, start.month, start.day + d, 18);
    final key = dayKey(day);

    // Steps for both people.
    for (final p in [a, if (b != null) b]) {
      if (data.steps[p.id]?.containsKey(key) ?? false) continue;
      final base = p == a ? 7500 : 9000;
      (data.steps[p.id] ??= {})[key] = base + rng.nextInt(6000) - 2500;
      (data.sampleStepDays[p.id] ??= {}).add(key);
    }

    final ti = {DateTime.monday: 0, DateTime.wednesday: 1, DateTime.friday: 2}[day.weekday];
    if (ti == null || ti >= data.templates.length) continue;
    final t = data.templates[ti];
    final week = d ~/ 7;
    final pids = [a.id, if (b != null && ti != 1) b.id];
    final logs = <String, List<ExerciseLog>>{};
    for (final pid in pids) {
      final f = pid == a.id ? 1.0 : 0.6;
      logs[pid] = [
        for (var j = 0; j < t.exercises.length; j++)
          () {
            final e = t.exercises[j];
            final span = max(1, e.repMax - e.repMin + 1);
            final rawBase = j < bases[ti].length ? bases[ti][j] : 20.0;
            final base = (rawBase * f / 2.5).round() * 2.5;
            double w;
            int r;
            if (j == 0) {
              w = base;
              r = e.repMin + 1;
            } else {
              r = e.repMin + (week % span);
              w = base + e.inc * (week ~/ span);
            }
            if (isBodyweight(e.equipment)) w = 0;
            return ExerciseLog(
              name: e.name,
              equipment: e.equipment,
              repMin: e.repMin,
              repMax: e.repMax,
              inc: e.inc,
              sets: List.generate(
                  e.sets, (_) => SetEntry(weight: w, reps: r, done: true)),
            );
          }(),
      ];
    }
    data.sessions.add(Session(
      id: newId(),
      date: key,
      startedAt: day.millisecondsSinceEpoch,
      templateId: t.id,
      name: t.name,
      profileIds: pids,
      durationSec: 3600,
      logs: logs,
      sample: true,
    ));
  }
}
