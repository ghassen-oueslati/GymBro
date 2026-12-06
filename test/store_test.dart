import 'package:flutter_test/flutter_test.dart';
import 'package:overload_gym/data/app_store.dart';
import 'package:overload_gym/data/defaults.dart';
import 'package:overload_gym/models/models.dart';

void main() {
  test('duo session saves separate logs per person', () {
    final store = AppStore.memory(defaultData());
    final me = store.data.profiles[0].id, partner = store.data.profiles[1].id;
    final push = store.data.templates.first;
    store.startSession(push.id, [me, partner]);
    store.editSet(0, me, 0, weight: 60, reps: 8);
    store.toggleSetDone(0, me, 0);
    store.editSet(0, partner, 0, weight: 30, reps: 10);
    store.toggleSetDone(0, partner, 0);
    final summary = store.finishSession();
    expect(summary, isNotNull);
    expect(store.active, isNull);
    final s = store.data.sessions.single;
    expect(s.isDuo, isTrue);
    expect(s.logs[me]!.single.sets.single.weight, 60);
    expect(s.logs[partner]!.single.sets.single.weight, 30);
  });

  test('finishing with nothing ticked saves nothing', () {
    final store = AppStore.memory(defaultData());
    store.startSession(store.data.templates.first.id, [store.data.profiles[0].id]);
    expect(store.finishSession(), isNull);
    expect(store.data.sessions, isEmpty);
    expect(store.active, isNotNull);
  });

  test('advance fills next targets from history', () {
    final store = AppStore.memory(defaultData());
    final me = store.data.profiles[0].id;
    final push = store.data.templates.first;
    store.startSession(push.id, [me]);
    for (var i = 0; i < 3; i++) {
      store.editSet(0, me, i, weight: 60, reps: 8);
      store.toggleSetDone(0, me, i);
    }
    store.finishSession();
    store.startSession(push.id, [me]);
    store.chooseProgression(0, me, 'advance');
    final sets = store.active!.exercises[0].per[me]!.sets;
    expect(sets.map((s) => s.reps), [9, 9, 9]);
  });

  test('json round trip keeps everything', () {
    final store = AppStore.memory(defaultData());
    store.loadSample();
    final json = store.data.toJson();
    final back = AppData.fromJson(json);
    expect(back.sessions.length, store.data.sessions.length);
    expect(back.steps.keys, store.data.steps.keys);
    expect(back.sampleStepDays.isNotEmpty, isTrue);
    store.clearSample();
    expect(store.data.sessions, isEmpty);
    expect(store.data.steps.values.every((m) => m.isEmpty), isTrue);
  });

  test('raw steps go to the phone owner profile', () {
    final store = AppStore.memory(defaultData());
    final partner = store.data.profiles[1].id;
    store.updateSettings((s) => s.stepProfileId = partner);
    store.onRawSteps(1000);
    store.onRawSteps(1600);
    expect(store.stepsOn(partner, todayKey()), 600);
  });
}
