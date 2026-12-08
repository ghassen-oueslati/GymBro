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

  test('default library links every starter workout row to an exercise', () {
    final store = AppStore.memory(defaultData());
    expect(store.data.exercises.length, greaterThan(20));
    for (final t in store.data.templates) {
      for (final e in t.exercises) {
        final lib = store.exercise(e.exerciseId);
        expect(lib, isNotNull, reason: e.name);
        expect(lib!.equipment, contains(e.equipment));
      }
    }
  });

  test('library: create, edit, delete; empty name rejected; equipment never empty', () {
    final store = AppStore.memory(defaultData());
    final before = store.data.exercises.length;
    expect(store.saveExercise(Exercise(id: 'x', name: '  ', muscle: 'Chest')), isNull);
    final cable = store.saveExercise(Exercise(
        id: 'cf',
        name: ' Cable fly ',
        muscle: 'Chest',
        description: ' high to low ',
        equipment: []))!;
    expect(cable.name, 'Cable fly');
    expect(cable.description, 'high to low');
    expect(cable.equipment, [kBarbell]);
    expect(store.data.exercises.length, before + 1);
    cable.muscle = 'Shoulders';
    store.saveExercise(cable);
    expect(store.exercise('cf')!.muscle, 'Shoulders');
    expect(store.data.exercises.length, before + 1);
    store.deleteExercise('cf');
    expect(store.exercise('cf'), isNull);
  });

  test('each equipment keeps its own weight history', () {
    final store = AppStore.memory(defaultData());
    final me = store.data.profiles[0].id;
    store.startSession(null, [me]);
    store.addExercise(name: 'Bench press', equipment: kBarbell);
    store.addExercise(name: 'Bench press', equipment: kDumbbell);
    store.editSet(0, me, 0, weight: 80, reps: 8);
    store.toggleSetDone(0, me, 0);
    store.editSet(1, me, 0, weight: 30, reps: 10);
    store.toggleSetDone(1, me, 0);
    store.finishSession();

    final bar = store.data.sessions.single.logs[me]!;
    expect(bar.map((l) => l.lift), ['Bench press (Barbell)', 'Bench press (Dumbbell)']);
    expect(store.exercisesFor(me), containsAll(['Bench press (Barbell)', 'Bench press (Dumbbell)']));

    store.startSession(null, [me]);
    store.addExercise(name: 'Bench press', equipment: kDumbbell);
    final sg = store.suggestionFor(me, store.active!.exercises[0]);
    expect(sg.last!.sets.single.weight, 30);
  });

  test('exercise library and equipment survive a json round trip', () {
    final store = AppStore.memory(defaultData());
    final back = AppData.fromJson(store.data.toJson());
    expect(back.exercises.length, store.data.exercises.length);
    final row = back.templates.first.exercises.first;
    expect(row.equipment, kBarbell);
    expect(row.exerciseId, isNotNull);
  });

  test('old rows without equipment still match history by plain name', () {
    expect(liftName('Bench press', null), 'Bench press');
    expect(liftName('Bench press', kMachine), 'Bench press (Machine)');
  });

  test('old library files get the new starter exercises and equipment merged in', () {
    final data = defaultData();
    data.exercises.removeWhere((e) => e.name == 'Dip');
    data.exercises.firstWhere((e) => e.name == 'Pull-up').equipment = [kBarbell];
    data.exercises.add(Exercise(id: 'mine', name: 'My move', muscle: 'Core'));
    mergeStarterLibrary(data);
    expect(data.exercises.where((e) => e.name == 'Dip').length, 1);
    final pull = data.exercises.firstWhere((e) => e.name == 'Pull-up');
    expect(pull.equipment, containsAll([kBarbell, kBodyweight, kWeighted, kAssisted]));
    expect(data.exercises.any((e) => e.id == 'mine'), isTrue);
    mergeStarterLibrary(data);
    expect(data.exercises.where((e) => e.name == 'Dip').length, 1);
  });

  test('assisted session: less assistance next time is a PR', () {
    final store = AppStore.memory(defaultData());
    final me = store.data.profiles[0].id;
    void session(double assist, int reps) {
      store.startSession(null, [me]);
      store.addExercise(name: 'Pull-up', equipment: kAssisted);
      store.editSet(0, me, 0, weight: assist, reps: reps);
      store.toggleSetDone(0, me, 0);
    }

    session(30, 8);
    store.finishSession();
    session(25, 8);
    final s = store.finishSession()!;
    expect(s.single.prs, ['Pull-up (Assisted)']);
  });
}
