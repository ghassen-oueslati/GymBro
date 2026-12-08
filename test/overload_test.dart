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

  group('bodyweight, weighted and assisted', () {
    Session sess(int day, String ex, String eq, List<List<num>> sets) => Session(
          id: 's$day',
          date: '2026-11-${day.toString().padLeft(2, '0')}',
          startedAt: day * 1000,
          name: 'Pull',
          profileIds: ['me'],
          logs: {
            'me': [
              ExerciseLog(
                name: ex,
                equipment: eq,
                repMin: 6,
                repMax: 10,
                inc: 5,
                sets: [
                  for (final s in sets)
                    SetEntry(weight: s[0].toDouble(), reps: s[1].toInt(), done: true)
                ],
              )
            ]
          },
        );

    Suggestion sg(List<Session> ss, String ex, String eq) => suggest(
        sessions: ss,
        profileId: 'me',
        exercise: liftName(ex, eq),
        targetSets: 3,
        repMin: 6,
        repMax: 10,
        inc: 5,
        unit: 'kg');

    test('assisted: topping the range REMOVES assistance', () {
      final r = sg([
        sess(1, 'Pull-up', kAssisted, [[30, 10], [30, 10], [30, 10]])
      ], 'Pull-up', kAssisted);
      expect(r.readyForWeight, isTrue);
      expect(r.advance.map((s) => s.weight), [25, 25, 25]);
      expect(r.advance.map((s) => s.reps), [6, 6, 6]);
      expect(r.how, contains('assist'));
    });

    test('assisted: below the top it adds reps, same assistance', () {
      final r = sg([
        sess(1, 'Pull-up', kAssisted, [[30, 8], [30, 7], [30, 6]])
      ], 'Pull-up', kAssisted);
      expect(r.advance.map((s) => s.weight), [30, 30, 30]);
      expect(r.advance.map((s) => s.reps), [9, 8, 7]);
    });

    test('assisted: assistance never goes below zero, then it stacks reps', () {
      final r = sg([
        sess(1, 'Pull-up', kAssisted, [[2.5, 10], [2.5, 10], [2.5, 10]])
      ], 'Pull-up', kAssisted);
      expect(r.advance.map((s) => s.weight), [0, 0, 0]);
      final z = sg([
        sess(1, 'Pull-up', kAssisted, [[0, 10], [0, 10], [0, 10]])
      ], 'Pull-up', kAssisted);
      expect(z.advance.map((s) => s.weight), [0, 0, 0]);
      expect(z.advance.map((s) => s.reps), [11, 11, 11]);
    });

    test('assisted: less assistance counts as an improvement, more is a plateau', () {
      final up = [
        for (final (i, w) in [30, 25, 20].indexed)
          sess(i + 1, 'Pull-up', kAssisted, [[w, 8]])
      ];
      expect(stallCount(history(up, 'me', 'Pull-up (Assisted)')), 1);
      final down = [
        sess(1, 'Pull-up', kAssisted, [[20, 8]]),
        sess(2, 'Pull-up', kAssisted, [[25, 8]]),
        sess(3, 'Pull-up', kAssisted, [[30, 8]]),
      ];
      expect(stallCount(history(down, 'me', 'Pull-up (Assisted)')), 3);
    });

    test('bodyweight: reps keep climbing past the range, weight stays 0', () {
      final r = sg([
        sess(1, 'Pull-up', kBodyweight, [[0, 10], [0, 10], [0, 9]])
      ], 'Pull-up', kBodyweight);
      expect(r.advance.map((s) => s.weight), [0, 0, 0]);
      expect(r.advance.map((s) => s.reps), [11, 11, 10]);
      expect(r.readyForWeight, isFalse);
    });

    test('weighted: topping the range ADDS weight', () {
      final r = sg([
        sess(1, 'Pull-up', kWeighted, [[10, 10], [10, 10], [10, 10]])
      ], 'Pull-up', kWeighted);
      expect(r.advance.map((s) => s.weight), [15, 15, 15]);
      expect(r.advance.map((s) => s.reps), [6, 6, 6]);
    });

    test('same movement on different equipment never shares history', () {
      final ss = [
        sess(1, 'Pull-up', kAssisted, [[30, 8]]),
        sess(2, 'Pull-up', kBodyweight, [[0, 6]]),
      ];
      expect(history(ss, 'me', 'Pull-up (Assisted)').length, 1);
      expect(history(ss, 'me', 'Pull-up (Bodyweight)').length, 1);
      expect(history(ss, 'me', 'Pull-up (Weighted)'), isEmpty);
    });

    test('scores: PR direction per equipment', () {
      SetEntry e(num w, int r) => SetEntry(weight: w.toDouble(), reps: r, done: true);
      expect(liftScore([e(20, 8)], kAssisted), greaterThan(liftScore([e(30, 8)], kAssisted)));
      expect(liftScore([e(20, 9)], kAssisted), greaterThan(liftScore([e(20, 8)], kAssisted)));
      expect(liftScore([e(0, 12)], kBodyweight), greaterThan(liftScore([e(0, 10)], kBodyweight)));
      expect(liftScore([e(60, 8)], kBarbell), greaterThan(liftScore([e(60, 6)], kBarbell)));
    });

    test('formatting reads naturally', () {
      SetEntry e(num w, int r) => SetEntry(weight: w.toDouble(), reps: r, done: true);
      expect(formatSets([e(0, 8), e(0, 7)], 'kg', equipment: kBodyweight), 'BW × 8, 7');
      expect(formatSets([e(10, 8)], 'kg', equipment: kWeighted), '+10 kg × 8');
      expect(formatSets([e(30, 8)], 'kg', equipment: kAssisted), '−30 kg assist × 8');
      expect(formatSets([e(0, 8)], 'kg', equipment: kAssisted), 'Unassisted × 8');
    });
  });
}
