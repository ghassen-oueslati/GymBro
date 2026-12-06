import 'package:flutter_test/flutter_test.dart';
import 'package:overload_gym/logic/overload.dart';
import 'package:overload_gym/models/models.dart';

Session _s(int day, String pid, String ex, List<List<num>> sets) => Session(
      id: 's$day',
      date: '2026-11-${day.toString().padLeft(2, '0')}',
      startedAt: day * 1000,
      name: 'Push',
      profileIds: [pid],
      logs: {
        pid: [
          ExerciseLog(
            name: ex,
            repMin: 6,
            repMax: 10,
            inc: 2.5,
            sets: [
              for (final s in sets)
                SetEntry(weight: s[0].toDouble(), reps: s[1].toInt(), done: true)
            ],
          )
        ]
      },
    );

Suggestion _sg(List<Session> ss, {int sets = 3}) => suggest(
      sessions: ss,
      profileId: 'me',
      exercise: 'bench press',
      targetSets: sets,
      repMin: 6,
      repMax: 10,
      inc: 2.5,
      unit: 'kg',
    );

void main() {
  test('first time has no suggestion', () {
    expect(_sg([]).first, isTrue);
  });

  test('advance adds one rep per set below max', () {
    final sg = _sg([
      _s(1, 'me', 'Bench press', [[60, 8], [60, 8], [60, 7]])
    ]);
    expect(sg.first, isFalse);
    expect(sg.readyForWeight, isFalse);
    expect(sg.advance.map((s) => s.reps), [9, 9, 8]);
    expect(sg.advance.every((s) => s.weight == 60), isTrue);
    expect(sg.how, '+1 rep per set');
  });

  test('topping the rep range adds weight and resets reps', () {
    final sg = _sg([
      _s(1, 'me', 'Bench press', [[60, 10], [60, 10], [60, 10]])
    ]);
    expect(sg.readyForWeight, isTrue);
    expect(sg.advance.map((s) => s.weight), [62.5, 62.5, 62.5]);
    expect(sg.advance.map((s) => s.reps), [6, 6, 6]);
  });

  test('keep pads to target set count', () {
    final sg = _sg([
      _s(1, 'me', 'Bench press', [[60, 8], [60, 8]])
    ], sets: 4);
    expect(sg.keep.length, 4);
    expect(sg.keep.last.reps, 8);
  });

  test('stall counts sessions since the last improvement', () {
    final same = [[60, 8], [60, 8], [60, 8]];
    final h = [
      _s(1, 'me', 'Bench press', [[57.5, 8], [57.5, 8], [57.5, 8]]),
      _s(2, 'me', 'Bench press', same),
      _s(3, 'me', 'Bench press', same),
      _s(4, 'me', 'Bench press', same),
    ];
    expect(_sg(h).stall, 3);
    // A rep gain at the same weight resets it.
    h.add(_s(5, 'me', 'Bench press', [[60, 9], [60, 8], [60, 8]]));
    expect(_sg(h).stall, 1);
    // A worse day doesn't count as improvement.
    h.add(_s(6, 'me', 'Bench press', [[60, 7], [60, 7], [60, 7]]));
    expect(_sg(h).stall, 2);
  });

  test('history is per profile and case-insensitive', () {
    final ss = [
      _s(1, 'me', 'BENCH PRESS ', [[60, 8]]),
      _s(2, 'partner', 'Bench press', [[30, 8]]),
    ];
    expect(history(ss, 'me', 'bench press').length, 1);
    expect(history(ss, 'partner', 'Bench Press').single.sets.single.weight, 30);
  });

  test('formatting', () {
    expect(formatSets([SetEntry(weight: 60, reps: 8), SetEntry(weight: 60, reps: 7)], 'kg'),
        '60 kg × 8, 7');
    expect(formatSets([SetEntry(weight: 60, reps: 8), SetEntry(weight: 62.5, reps: 6)], 'kg'),
        '60×8, 62.5×6');
    expect(fmtNum(62.5), '62.5');
    expect(fmtNum(60.0), '60');
  });
}
