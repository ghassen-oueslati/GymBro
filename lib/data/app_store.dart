import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../logic/overload.dart';
import '../logic/steps_logic.dart';
import '../models/models.dart';
import '../services/step_service.dart';
import 'defaults.dart';
import 'sample_data.dart';

/// Single source of truth. All mutations go through methods here, which
/// notify listeners and schedule a debounced atomic save to a JSON file.
class AppStore extends ChangeNotifier {
  AppStore._(this._file, this.data);

  /// For tests: in-memory store that never touches disk.
  AppStore.memory(this.data) : _file = null;

  final File? _file;
  AppData data;
  Timer? _saveTimer;

  final StepService _steps = StepService();
  StepStatus stepStatus = StepStatus.idle;

  static Future<AppStore> open() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/overload_data.json');
    AppData data;
    try {
      if (await file.exists()) {
        final raw = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        data = AppData.fromJson(raw);
        // Files saved before the library (or before a newer starter set):
        // merge in missing starter exercises and equipment kinds. Existing
        // workout rows keep working (they match history by name).
        if (data.libraryVersion < AppData.kLibraryVersion) {
          mergeStarterLibrary(data);
          data.libraryVersion = AppData.kLibraryVersion;
        }
      } else {
        data = defaultData();
      }
    } catch (e) {
      // Keep the unreadable file for recovery, start fresh.
      if (await file.exists()) {
        await file.copy('${file.path}.corrupt-${DateTime.now().millisecondsSinceEpoch}');
      }
      data = defaultData();
    }
    if (data.profiles.isEmpty) data.profiles.addAll(defaultData().profiles);
    return AppStore._(file, data);
  }

  void _changed() {
    notifyListeners();
    if (_file == null) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), _save);
  }

  Future<void> _save() async {
    final f = _file;
    if (f == null) return;
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(data.toJson()), flush: true);
    await tmp.rename(f.path);
  }

  /// Call when the app goes to background so nothing is lost.
  Future<void> flush() async {
    _saveTimer?.cancel();
    await _save();
  }

  // ---------------------------------------------------------------- lookups

  Settings get settings => data.settings;
  String get unit => data.settings.unit;

  Profile? profile(String id) {
    for (final p in data.profiles) {
      if (p.id == id) return p;
    }
    return null;
  }

  WorkoutTemplate? template(String? id) {
    if (id == null) return null;
    for (final t in data.templates) {
      if (t.id == id) return t;
    }
    return null;
  }

  List<Session> get sessionsNewestFirst =>
      [...data.sessions]..sort((a, b) => b.startedAt.compareTo(a.startedAt));

  List<Session> sessionsOn(String day, {String? profileId}) => data.sessions
      .where((s) =>
          s.date == day &&
          (profileId == null || s.profileIds.contains(profileId)))
      .toList()
    ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  List<Plan> plansOn(String day) =>
      data.plans.where((p) => p.date == day).toList();

  Suggestion suggestionFor(String profileId, ActiveExercise ex) => suggest(
        sessions: data.sessions,
        profileId: profileId,
        exercise: ex.lift,
        targetSets: ex.sets,
        repMin: ex.repMin,
        repMax: ex.repMax,
        inc: ex.inc,
        unit: unit,
      );

  /// Exercises [profileId] has history for, most recently trained first.
  List<String> exercisesFor(String profileId) {
    final last = <String, int>{};
    final names = <String, String>{};
    for (final s in data.sessions) {
      for (final e in s.logs[profileId] ?? const <ExerciseLog>[]) {
        if (!e.sets.any((x) => x.done)) continue;
        final k = e.lift.trim().toLowerCase();
        names[k] = e.lift;
        if ((last[k] ?? 0) < s.startedAt) last[k] = s.startedAt;
      }
    }
    final keys = names.keys.toList()
      ..sort((a, b) => last[b]!.compareTo(last[a]!));
    return keys.map((k) => names[k]!).toList();
  }

  /// Lifts that have gone [Settings.stallThreshold]+ sessions without a gain.
  List<({Profile profile, String exercise, int stall, HistoryEntry last})>
      stalledLifts() {
    final out =
        <({Profile profile, String exercise, int stall, HistoryEntry last})>[];
    for (final p in data.profiles) {
      for (final name in exercisesFor(p.id)) {
        final h = history(data.sessions, p.id, name);
        final k = stallCount(h);
        if (h.isNotEmpty && k >= settings.stallThreshold) {
          out.add((profile: p, exercise: name, stall: k, last: h.last));
        }
      }
    }
    return out;
  }

  String lastDoneLabel(String templateId) {
    Session? latest;
    for (final s in data.sessions) {
      if (s.templateId == templateId &&
          (latest == null || s.startedAt > latest.startedAt)) {
        latest = s;
      }
    }
    if (latest == null) return 'Not done yet';
    final days =
        parseDay(todayKey()).difference(parseDay(latest.date)).inDays;
    return days == 0 ? 'Done today' : days == 1 ? 'Yesterday' : '$days days ago';
  }

  // ---------------------------------------------------------------- people

  void addProfile() {
    data.profiles.add(Profile(
        id: newId(),
        name: 'New person',
        color: kPalette[data.profiles.length % kPalette.length]));
    _changed();
  }

  void renameProfile(String id, String name) {
    profile(id)?.name = name;
    _changed();
  }

  void recolorProfile(String id, int color) {
    profile(id)?.color = color;
    _changed();
  }

  void deleteProfile(String id) {
    if (data.profiles.length < 2) return;
    data.profiles.removeWhere((p) => p.id == id);
    if (settings.stepProfileId == id) settings.stepProfileId = null;
    _changed();
  }

  // ---------------------------------------------------------------- settings

  void updateSettings(void Function(Settings s) edit) {
    edit(data.settings);
    _changed();
  }

  // ---------------------------------------------------------------- exercises

  Exercise? exercise(String? id) {
    for (final e in data.exercises) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Library sorted by muscle group, then name.
  List<Exercise> get exercisesSorted => List.of(data.exercises)
    ..sort((a, b) {
      final m = kMuscles.indexOf(a.muscle).compareTo(kMuscles.indexOf(b.muscle));
      return m != 0 ? m : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

  /// Adds or updates a library exercise. Returns the saved exercise, or null
  /// when the name is empty. Workouts keep their own copy of the name, so
  /// renaming here never rewrites logged history.
  Exercise? saveExercise(Exercise e) {
    e.name = e.name.trim();
    if (e.name.isEmpty) return null;
    e.description = e.description.trim();
    if (e.equipment.isEmpty) e.equipment = [kBarbell];
    final i = data.exercises.indexWhere((x) => x.id == e.id);
    if (i >= 0) {
      data.exercises[i] = e;
    } else {
      data.exercises.add(e);
    }
    _changed();
    return e;
  }

  void deleteExercise(String id) {
    data.exercises.removeWhere((e) => e.id == id);
    _changed();
  }

  // ---------------------------------------------------------------- templates

  void saveTemplate(WorkoutTemplate t) {
    t.name = t.name.trim().isEmpty ? 'Workout' : t.name.trim();
    t.exercises = t.exercises.where((e) => e.name.trim().isNotEmpty).map((e) {
      e.name = e.name.trim();
      e.sets = e.sets < 1 ? 1 : e.sets;
      e.repMin = e.repMin < 1 ? 1 : e.repMin;
      if (e.repMax < e.repMin) e.repMax = e.repMin;
      if (e.inc <= 0) e.inc = 2.5;
      return e;
    }).toList();
    final i = data.templates.indexWhere((x) => x.id == t.id);
    if (i >= 0) {
      data.templates[i] = t;
    } else {
      data.templates.add(t);
    }
    _changed();
  }

  void deleteTemplate(String id) {
    data.templates.removeWhere((t) => t.id == id);
    data.plans.removeWhere((p) => p.templateId == id);
    _changed();
  }

  // ---------------------------------------------------------------- calendar

  void addPlan(String day, String templateId) {
    data.plans.add(Plan(id: newId(), date: day, templateId: templateId));
    _changed();
  }

  void removePlan(String id) {
    data.plans.removeWhere((p) => p.id == id);
    _changed();
  }

  void deleteSession(String id) {
    data.sessions.removeWhere((s) => s.id == id);
    _changed();
  }

  // ---------------------------------------------------------------- session

  ActiveSession? get active => data.active;

  ActivePer _blankPer(int sets) => ActivePer(
      sets: List.generate(sets < 1 ? 1 : sets, (_) => SetEntry()));

  void startSession(String? templateId, List<String> profileIds) {
    final t = template(templateId);
    data.active = ActiveSession(
      id: newId(),
      date: todayKey(),
      startedAt: DateTime.now().millisecondsSinceEpoch,
      templateId: t?.id,
      name: t?.name ?? 'Workout',
      profileIds: List.of(profileIds),
      exercises: (t?.exercises ?? const <ExerciseTemplate>[])
          .map((e) => ActiveExercise(
                id: newId(),
                name: e.name,
                exerciseId: e.exerciseId,
                equipment: e.equipment,
                sets: e.sets,
                repMin: e.repMin,
                repMax: e.repMax,
                inc: e.inc,
                per: {for (final p in profileIds) p: _blankPer(e.sets)},
              ))
          .toList(),
    );
    // Starting today's planned workout clears the plan.
    data.plans.removeWhere(
        (p) => p.date == todayKey() && p.templateId == templateId);
    _changed();
  }

  /// Fill a person's sets from "Same as last" (keep) or "Advance".
  void chooseProgression(int exIndex, String profileId, String choice) {
    final ex = data.active!.exercises[exIndex];
    final sg = suggestionFor(profileId, ex);
    if (sg.first) return;
    final per = ex.per[profileId]!;
    final src = choice == 'advance' ? sg.advance : sg.keep;
    per.choice = choice;
    per.sets = [
      for (var i = 0; i < src.length; i++)
        SetEntry(
            weight: src[i].weight,
            reps: src[i].reps,
            done: i < per.sets.length && per.sets[i].done),
    ];
    _changed();
  }

  void editSet(int exIndex, String profileId, int setIndex,
      {double? weight, int? reps, bool clearWeight = false, bool clearReps = false}) {
    final s = data.active!.exercises[exIndex].per[profileId]!.sets[setIndex];
    if (weight != null || clearWeight) s.weight = weight;
    if (reps != null || clearReps) s.reps = reps;
    _changed();
  }

  /// Toggles a set. When ticking an empty set, it takes last time's numbers.
  /// Returns true if the set is now done (caller starts the rest timer).
  bool toggleSetDone(int exIndex, String profileId, int setIndex) {
    final ex = data.active!.exercises[exIndex];
    final s = ex.per[profileId]!.sets[setIndex];
    if (s.done) {
      s.done = false;
      _changed();
      return false;
    }
    final sg = suggestionFor(profileId, ex);
    final ph = (!sg.first && setIndex < sg.keep.length) ? sg.keep[setIndex] : null;
    s.weight ??= ph?.weight ?? 0;
    s.reps ??= ph?.reps;
    if (s.reps == null || s.reps! <= 0) {
      _changed();
      return false;
    }
    s.done = true;
    _changed();
    return true;
  }

  void addSet(int exIndex, String profileId) {
    final sets = data.active!.exercises[exIndex].per[profileId]!.sets;
    final last = sets.isEmpty ? SetEntry() : sets.last;
    sets.add(SetEntry(weight: last.weight, reps: last.reps));
    _changed();
  }

  void removeSet(int exIndex, String profileId) {
    final sets = data.active!.exercises[exIndex].per[profileId]!.sets;
    if (sets.length > 1) sets.removeLast();
    _changed();
  }

  void addExercise(
      {required String name,
      String? exerciseId,
      String? equipment,
      int sets = 3,
      int repMin = 8,
      int repMax = 12,
      double inc = 2.5}) {
    final a = data.active!;
    a.exercises.add(ActiveExercise(
      id: newId(),
      name: name.trim(),
      exerciseId: exerciseId,
      equipment: equipment,
      sets: sets,
      repMin: repMin,
      repMax: repMax < repMin ? repMin : repMax,
      inc: inc,
      per: {for (final p in a.profileIds) p: _blankPer(sets)},
    ));
    _changed();
  }

  void removeExercise(int exIndex) {
    data.active!.exercises.removeAt(exIndex);
    _changed();
  }

  void discardSession() {
    data.active = null;
    _changed();
  }

  /// Saves the active session. Returns per-person summaries, or null when no
  /// set was ticked (nothing is saved then).
  List<SessionSummary>? finishSession() {
    final a = data.active;
    if (a == null) return null;
    final logs = <String, List<ExerciseLog>>{};
    final summaries = <SessionSummary>[];
    for (final pid in a.profileIds) {
      final logsFor = <ExerciseLog>[];
      final prs = <String>[];
      var advanced = 0;
      for (final ex in a.exercises) {
        final per = ex.per[pid];
        if (per == null) continue;
        final done = per.sets
            .where((s) => s.done && (s.reps ?? 0) > 0)
            .map((s) => SetEntry(weight: s.weight ?? 0, reps: s.reps, done: true))
            .toList();
        if (done.isEmpty) continue;
        final before = history(data.sessions, pid, ex.lift);
        final prevBest = before.isEmpty
            ? 0.0
            : before
                .map((h) => liftScore(h.sets, ex.equipment))
                .reduce((x, y) => x > y ? x : y);
        if (before.isNotEmpty &&
            liftScore(done, ex.equipment) > prevBest + 0.0001) {
          prs.add(ex.lift);
        }
        if (per.choice == 'advance') advanced++;
        logsFor.add(ExerciseLog(
            name: ex.name,
            equipment: ex.equipment,
            repMin: ex.repMin,
            repMax: ex.repMax,
            inc: ex.inc,
            choice: per.choice,
            sets: done));
      }
      logs[pid] = logsFor;
      final p = profile(pid);
      summaries.add(SessionSummary(
        profileName: p?.name ?? '?',
        color: p?.color ?? kPalette[0],
        sets: logsFor.fold(0, (n, e) => n + e.sets.length),
        volume: logsFor.fold<double>(
            0,
            (n, e) => n +
                e.sets.fold<double>(
                    0, (m, s) => m + (s.weight ?? 0) * (s.reps ?? 0))),
        advanced: advanced,
        prs: prs,
      ));
    }
    if (logs.values.every((l) => l.isEmpty)) return null;
    data.sessions.add(Session(
      id: a.id,
      date: a.date,
      startedAt: a.startedAt,
      templateId: a.templateId,
      name: a.name,
      profileIds: a.profileIds,
      durationSec:
          (DateTime.now().millisecondsSinceEpoch - a.startedAt) ~/ 1000,
      logs: logs,
    ));
    data.active = null;
    _changed();
    return summaries;
  }

  // ---------------------------------------------------------------- steps

  String get stepProfileId {
    final id = settings.stepProfileId;
    if (id != null && profile(id) != null) return id;
    return data.profiles.first.id;
  }

  int stepsOn(String profileId, String day) => data.steps[profileId]?[day] ?? 0;

  Future<void> startStepTracking() async {
    stepStatus = await _steps.start(
      onRaw: onRawSteps,
      onStatus: (s) {
        stepStatus = s;
        notifyListeners();
      },
    );
    notifyListeners();
  }

  /// Feeds one raw pedometer reading into today's total for the phone owner.
  void onRawSteps(int raw) {
    final pid = stepProfileId;
    final r = applyStepReading(
      days: data.steps[pid] ?? {},
      lastRaw: data.stepLastRaw,
      raw: raw,
      today: todayKey(),
    );
    data.steps[pid] = r.days;
    data.stepLastRaw = r.lastRaw;
    data.stepLastDate = r.lastDate;
    data.sampleStepDays[pid]?.remove(todayKey());
    _changed();
  }

  /// Manual entry, e.g. for a partner or to correct a day.
  void setSteps(String profileId, String day, int steps) {
    (data.steps[profileId] ??= {})[day] = steps < 0 ? 0 : steps;
    data.sampleStepDays[profileId]?.remove(day);
    _changed();
  }

  // ---------------------------------------------------------------- sample data

  bool get hasSample =>
      data.sessions.any((s) => s.sample) ||
      data.sampleStepDays.values.any((d) => d.isNotEmpty);

  void loadSample() {
    clearSample(notify: false);
    addSampleData(data);
    _changed();
  }

  void clearSample({bool notify = true}) {
    data.sessions.removeWhere((s) => s.sample);
    data.sampleStepDays.forEach((pid, days) {
      for (final d in days) {
        data.steps[pid]?.remove(d);
      }
    });
    data.sampleStepDays.clear();
    if (notify) _changed();
  }
}

class SessionSummary {
  SessionSummary({
    required this.profileName,
    required this.color,
    required this.sets,
    required this.volume,
    required this.advanced,
    required this.prs,
  });

  final String profileName;
  final int color;
  final int sets;
  final double volume;
  final int advanced;
  final List<String> prs;
}
