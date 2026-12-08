// Progressive-overload rules. Pure Dart: no Flutter imports, fully unit tested.

import 'dart:math';

import '../models/models.dart';

class HistoryEntry {
  HistoryEntry(
      {required this.date,
      required this.startedAt,
      required this.sets,
      this.equipment,
      this.sample = false});

  /// Equipment this lift was done with (null for older entries).
  final String? equipment;
  final String date;
  final int startedAt;

  /// Only completed sets with reps > 0.
  final List<SetEntry> sets;
  final bool sample;
}

String _key(String name) => name.trim().toLowerCase();

/// Every past session where [profileId] did [exercise] (matched by lift name,
/// case-insensitive), oldest first.
List<HistoryEntry> history(
    List<Session> sessions, String profileId, String exercise) {
  final k = _key(exercise);
  final out = <HistoryEntry>[];
  for (final s in sessions) {
    final logs = s.logs[profileId];
    if (logs == null) continue;
    for (final e in logs) {
      if (_key(e.lift) != k) continue;
      final sets =
          e.sets.where((x) => x.done && (x.reps ?? 0) > 0).toList();
      if (sets.isNotEmpty) {
        out.add(HistoryEntry(
            date: s.date,
            startedAt: s.startedAt,
            sets: sets,
            equipment: e.equipment,
            sample: s.sample));
      }
      break;
    }
  }
  out.sort((a, b) => a.startedAt.compareTo(b.startedAt));
  return out;
}

/// The "best" weight of a session: the heaviest, or for assisted lifts the
/// LEAST assistance (set [lowest]).
double topWeight(List<SetEntry> sets, {bool lowest = false}) {
  if (sets.isEmpty) return 0;
  return sets.fold<double>(
      sets.first.weight ?? 0,
      (m, s) => lowest ? min(m, s.weight ?? 0) : max(m, s.weight ?? 0));
}

/// Total reps done at the top weight.
int repsAtTop(List<SetEntry> sets, {bool lowest = false}) {
  final t = topWeight(sets, lowest: lowest);
  return sets
      .where((s) => (s.weight ?? 0) == t)
      .fold<int>(0, (a, s) => a + (s.reps ?? 0));
}

/// Most reps in a single set.
int bestReps(List<SetEntry> sets) =>
    sets.fold<int>(0, (m, s) => max(m, s.reps ?? 0));

/// One number per session where higher always means better, used to detect
/// PRs: est. 1RM for loaded lifts, best set of reps for bodyweight, and for
/// assisted lifts less assistance first, then more reps.
double liftScore(List<SetEntry> sets, String? equipment) {
  if (isBodyweight(equipment)) return bestReps(sets).toDouble();
  if (lowerIsBetter(equipment)) {
    return -topWeight(sets, lowest: true) +
        repsAtTop(sets, lowest: true) / 1000;
  }
  return e1rm(sets);
}

/// The value plotted on a lift's chart: est. 1RM, best reps (bodyweight) or
/// the assistance used (assisted, where a falling line is progress).
double chartValue(List<SetEntry> sets, String? equipment) {
  if (isBodyweight(equipment)) return bestReps(sets).toDouble();
  if (lowerIsBetter(equipment)) return topWeight(sets, lowest: true);
  return e1rm(sets);
}

String chartTitle(String? equipment) => isBodyweight(equipment)
    ? 'best set (reps)'
    : lowerIsBetter(equipment)
        ? 'assistance (lower is better)'
        : equipment == kWeighted
            ? 'est. 1RM (added weight)'
            : 'est. 1RM';

/// Epley estimated one-rep max, best set.
double e1rm(List<SetEntry> sets) => sets.fold<double>(
    0, (m, s) => max(m, (s.weight ?? 0) * (1 + (s.reps ?? 0) / 30)));

/// How many sessions (including the latest) since the last improvement.
/// Improvement = heavier top weight (lighter assistance for assisted lifts),
/// or same top weight with more total reps at it. 1 means the latest session was a PR; 0 means no history.
int stallCount(List<HistoryEntry> h) {
  if (h.isEmpty) return 0;
  final low = lowerIsBetter(h.last.equipment);
  double? bestW;
  var bestR = 0;
  var bestIdx = 0;
  for (var i = 0; i < h.length; i++) {
    final w = topWeight(h[i].sets, lowest: low);
    final r = repsAtTop(h[i].sets, lowest: low);
    final better = bestW == null || (low ? w < bestW : w > bestW);
    if (better || (w == bestW && r > bestR)) {
      bestW = w;
      bestR = r;
      bestIdx = i;
    }
  }
  return h.length - bestIdx;
}

class Suggestion {
  Suggestion.first()
      : first = true,
        last = null,
        keep = const [],
        advance = const [],
        how = '',
        readyForWeight = false,
        stall = 0;

  Suggestion({
    required this.last,
    required this.keep,
    required this.advance,
    required this.how,
    required this.readyForWeight,
    required this.stall,
  }) : first = false;

  /// True when this person has never logged the exercise.
  final bool first;
  final HistoryEntry? last;

  /// Last session's sets, padded/trimmed to the target set count.
  final List<SetEntry> keep;

  /// The next step up.
  final List<SetEntry> advance;

  /// Human description of the step, e.g. "+1 rep per set".
  final String how;

  /// Every set reached repMax last time, so the advance adds weight.
  final bool readyForWeight;
  final int stall;
}

double round2(double x) => (x * 100).roundToDouble() / 100;

/// What to do next time for one person on one exercise.
///
/// Rule (double progression):
/// * every set reached [repMax] -> add [inc] weight, reps back to [repMin]
/// * otherwise -> +1 rep on each set, capped at [repMax]
Suggestion suggest({
  required List<Session> sessions,
  required String profileId,
  required String exercise,
  required int targetSets,
  required int repMin,
  required int repMax,
  required double inc,
  required String unit,
}) {
  final h = history(sessions, profileId, exercise);
  if (h.isEmpty) return Suggestion.first();
  final last = h.last;
  final keep = last.sets
      .map((s) => SetEntry(weight: s.weight ?? 0, reps: s.reps))
      .toList();
  final n = targetSets > 0 ? targetSets : keep.length;
  while (keep.length < n) {
    keep.add(keep.last.copy());
  }
  final trimmed = keep.sublist(0, n);

  final eq = last.equipment;
  final ready = trimmed.every((s) => (s.reps ?? 0) >= repMax);
  List<SetEntry> adv;
  String how;
  if (isBodyweight(eq) ||
      (lowerIsBetter(eq) && topWeight(trimmed, lowest: true) <= 0)) {
    // Nothing to add or take off: keep stacking reps (no cap at repMax).
    adv = trimmed
        .map((s) => SetEntry(weight: s.weight, reps: (s.reps ?? 0) + 1))
        .toList();
    how = ready
        ? '+1 rep per set. Range topped: try ${isBodyweight(eq) ? 'Weighted' : 'Bodyweight'}'
        : '+1 rep per set';
    return Suggestion(
      last: last,
      keep: trimmed,
      advance: adv,
      how: how,
      readyForWeight: false,
      stall: stallCount(h),
    );
  }
  if (ready && lowerIsBetter(eq)) {
    final w = max(0.0, round2(topWeight(trimmed, lowest: true) - inc));
    adv = List.generate(n, (_) => SetEntry(weight: w, reps: repMin));
    how = '−${fmtNum(inc)} $unit assist, back to $repMin reps';
  } else if (ready) {
    final w = round2(topWeight(trimmed) + inc);
    adv = List.generate(n, (_) => SetEntry(weight: w, reps: repMin));
    how = '+${fmtNum(inc)} $unit, back to $repMin reps';
  } else {
    adv = trimmed
        .map((s) =>
            SetEntry(weight: s.weight, reps: min(repMax, (s.reps ?? 0) + 1)))
        .toList();
    how = '+1 rep per set';
  }
  return Suggestion(
    last: last,
    keep: trimmed,
    advance: adv,
    how: how,
    readyForWeight: ready,
    stall: stallCount(h),
  );
}

/// 60.0 -> "60", 62.5 -> "62.5".
String fmtNum(num? v) {
  if (v == null) return '';
  final d = v.toDouble();
  if (d == d.roundToDouble()) return d.toInt().toString();
  return round2(d).toString();
}

/// "60 kg × 8, 8, 7" when weights match, otherwise "60×8, 62.5×6".
/// Weighted lifts read "+10 kg ×", assisted ones "−20 kg assist ×".
String formatSets(List<SetEntry> sets, String unit, {String? equipment}) {
  if (sets.isEmpty) return '';
  String w(double v) => switch (equipment) {
        kWeighted => '+${fmtNum(v)}',
        kAssisted => '−${fmtNum(v)}',
        _ => fmtNum(v),
      };
  final ws = sets.map((s) => s.weight ?? 0).toSet();
  if (ws.length == 1) {
    final v = ws.first;
    final head = v == 0
        ? (equipment == kAssisted ? 'Unassisted × ' : 'BW × ')
        : '${w(v)} $unit${equipment == kAssisted ? ' assist' : ''} × ';
    return head + sets.map((s) => '${s.reps ?? 0}').join(', ');
  }
  return sets.map((s) => '${w(s.weight ?? 0)}×${s.reps ?? 0}').join(', ');
}
