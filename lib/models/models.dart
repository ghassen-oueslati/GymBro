import 'dart:math';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

final _rng = Random();

/// Short unique id, safe for map keys and file names.
String newId() =>
    DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
    _rng.nextInt(0x7fffffff).toRadixString(36);

String _two(int n) => n.toString().padLeft(2, '0');

/// Local calendar day as `YYYY-MM-DD`. Never use UTC for day keys.
String dayKey(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

DateTime parseDay(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

String todayKey() => dayKey(DateTime.now());

double? _d(Object? v) => v == null ? null : (v as num).toDouble();
int? _i(Object? v) => v == null ? null : (v as num).toInt();
Map<String, dynamic> _m(Object? v) => Map<String, dynamic>.from(v as Map);
List<Map<String, dynamic>> _l(Object? v) =>
    v == null ? [] : (v as List).map(_m).toList();

// ---------------------------------------------------------------------------
// People
// ---------------------------------------------------------------------------

class Profile {
  Profile({required this.id, required this.name, required this.color});

  final String id;
  String name;

  /// ARGB colour int, always taken from [kPalette].
  int color;

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        name: j['name'] as String,
        color: _i(j['color'])!,
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'color': color};
}

// ---------------------------------------------------------------------------
// Templates
// ---------------------------------------------------------------------------

class ExerciseTemplate {
  ExerciseTemplate({
    required this.id,
    required this.name,
    this.sets = 3,
    this.repMin = 8,
    this.repMax = 12,
    this.inc = 2.5,
  });

  final String id;
  String name;
  int sets;
  int repMin;
  int repMax;

  /// Weight added when the lifter tops the rep range on every set.
  double inc;

  ExerciseTemplate copy() => ExerciseTemplate(
      id: id, name: name, sets: sets, repMin: repMin, repMax: repMax, inc: inc);

  factory ExerciseTemplate.fromJson(Map<String, dynamic> j) => ExerciseTemplate(
        id: j['id'] as String,
        name: j['name'] as String,
        sets: _i(j['sets']) ?? 3,
        repMin: _i(j['repMin']) ?? 8,
        repMax: _i(j['repMax']) ?? 12,
        inc: _d(j['inc']) ?? 2.5,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'sets': sets,
        'repMin': repMin,
        'repMax': repMax,
        'inc': inc,
      };
}

class WorkoutTemplate {
  WorkoutTemplate({
    required this.id,
    required this.name,
    required this.color,
    required this.exercises,
  });

  final String id;
  String name;
  int color;
  List<ExerciseTemplate> exercises;

  WorkoutTemplate copy() => WorkoutTemplate(
      id: id,
      name: name,
      color: color,
      exercises: exercises.map((e) => e.copy()).toList());

  factory WorkoutTemplate.fromJson(Map<String, dynamic> j) => WorkoutTemplate(
        id: j['id'] as String,
        name: j['name'] as String,
        color: _i(j['color'])!,
        exercises: _l(j['exercises']).map(ExerciseTemplate.fromJson).toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'color': color,
        'exercises': exercises.map((e) => e.toJson()).toList(),
      };
}

// ---------------------------------------------------------------------------
// Logged work
// ---------------------------------------------------------------------------

class SetEntry {
  SetEntry({this.weight, this.reps, this.done = false});

  double? weight;
  int? reps;
  bool done;

  SetEntry copy() => SetEntry(weight: weight, reps: reps, done: done);

  factory SetEntry.fromJson(Map<String, dynamic> j) => SetEntry(
        weight: _d(j['w']),
        reps: _i(j['r']),
        done: j['done'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {'w': weight, 'r': reps, 'done': done};
}

class ExerciseLog {
  ExerciseLog({
    required this.name,
    required this.repMin,
    required this.repMax,
    required this.inc,
    required this.sets,
    this.choice,
  });

  String name;
  int repMin;
  int repMax;
  double inc;

  /// 'keep', 'advance' or null (typed freely).
  String? choice;
  List<SetEntry> sets;

  factory ExerciseLog.fromJson(Map<String, dynamic> j) => ExerciseLog(
        name: j['name'] as String,
        repMin: _i(j['repMin']) ?? 8,
        repMax: _i(j['repMax']) ?? 12,
        inc: _d(j['inc']) ?? 2.5,
        choice: j['choice'] as String?,
        sets: _l(j['sets']).map(SetEntry.fromJson).toList(),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'repMin': repMin,
        'repMax': repMax,
        'inc': inc,
        'choice': choice,
        'sets': sets.map((s) => s.toJson()).toList(),
      };
}

class Session {
  Session({
    required this.id,
    required this.date,
    required this.startedAt,
    required this.name,
    required this.profileIds,
    required this.logs,
    this.templateId,
    this.durationSec = 0,
    this.sample = false,
  });

  final String id;

  /// Local day key.
  final String date;

  /// Epoch ms; used for ordering within a day.
  final int startedAt;
  final String? templateId;
  final String name;
  final List<String> profileIds;
  final int durationSec;

  /// profileId -> exercises that person completed.
  final Map<String, List<ExerciseLog>> logs;

  /// Made-up demo data; removable from Settings.
  final bool sample;

  bool get isDuo => profileIds.length > 1;

  factory Session.fromJson(Map<String, dynamic> j) => Session(
        id: j['id'] as String,
        date: j['date'] as String,
        startedAt: _i(j['startedAt']) ?? 0,
        templateId: j['templateId'] as String?,
        name: j['name'] as String,
        profileIds: List<String>.from(j['profileIds'] as List),
        durationSec: _i(j['durationSec']) ?? 0,
        sample: j['sample'] as bool? ?? false,
        logs: _m(j['logs']).map((k, v) =>
            MapEntry(k, _l(v).map(ExerciseLog.fromJson).toList())),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'startedAt': startedAt,
        'templateId': templateId,
        'name': name,
        'profileIds': profileIds,
        'durationSec': durationSec,
        'sample': sample,
        'logs': logs.map(
            (k, v) => MapEntry(k, v.map((e) => e.toJson()).toList())),
      };
}

class Plan {
  Plan({required this.id, required this.date, required this.templateId});

  final String id;
  final String date;
  final String templateId;

  factory Plan.fromJson(Map<String, dynamic> j) => Plan(
      id: j['id'] as String,
      date: j['date'] as String,
      templateId: j['templateId'] as String);

  Map<String, dynamic> toJson() =>
      {'id': id, 'date': date, 'templateId': templateId};
}

// ---------------------------------------------------------------------------
// In-progress session (survives app restarts)
// ---------------------------------------------------------------------------

class ActivePer {
  ActivePer({this.choice, required this.sets});

  String? choice;
  List<SetEntry> sets;

  factory ActivePer.fromJson(Map<String, dynamic> j) => ActivePer(
        choice: j['choice'] as String?,
        sets: _l(j['sets']).map(SetEntry.fromJson).toList(),
      );

  Map<String, dynamic> toJson() =>
      {'choice': choice, 'sets': sets.map((s) => s.toJson()).toList()};
}

class ActiveExercise {
  ActiveExercise({
    required this.id,
    required this.name,
    required this.sets,
    required this.repMin,
    required this.repMax,
    required this.inc,
    required this.per,
  });

  final String id;
  final String name;
  final int sets;
  final int repMin;
  final int repMax;
  final double inc;

  /// profileId -> that person's sets for this exercise.
  final Map<String, ActivePer> per;

  factory ActiveExercise.fromJson(Map<String, dynamic> j) => ActiveExercise(
        id: j['id'] as String,
        name: j['name'] as String,
        sets: _i(j['sets']) ?? 3,
        repMin: _i(j['repMin']) ?? 8,
        repMax: _i(j['repMax']) ?? 12,
        inc: _d(j['inc']) ?? 2.5,
        per: _m(j['per']).map((k, v) => MapEntry(k, ActivePer.fromJson(_m(v)))),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'sets': sets,
        'repMin': repMin,
        'repMax': repMax,
        'inc': inc,
        'per': per.map((k, v) => MapEntry(k, v.toJson())),
      };
}

class ActiveSession {
  ActiveSession({
    required this.id,
    required this.date,
    required this.startedAt,
    required this.name,
    required this.profileIds,
    required this.exercises,
    this.templateId,
  });

  final String id;
  final String date;
  final int startedAt;
  final String? templateId;
  final String name;
  final List<String> profileIds;
  final List<ActiveExercise> exercises;

  bool get isDuo => profileIds.length > 1;

  factory ActiveSession.fromJson(Map<String, dynamic> j) => ActiveSession(
        id: j['id'] as String,
        date: j['date'] as String,
        startedAt: _i(j['startedAt']) ?? 0,
        templateId: j['templateId'] as String?,
        name: j['name'] as String,
        profileIds: List<String>.from(j['profileIds'] as List),
        exercises: _l(j['exercises']).map(ActiveExercise.fromJson).toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'startedAt': startedAt,
        'templateId': templateId,
        'name': name,
        'profileIds': profileIds,
        'exercises': exercises.map((e) => e.toJson()).toList(),
      };
}

// ---------------------------------------------------------------------------
// Settings and root document
// ---------------------------------------------------------------------------

class Settings {
  Settings({
    this.unit = 'kg',
    this.restSeconds = 90,
    this.stallThreshold = 3,
    this.stepGoal = 8000,
    this.stepProfileId,
    this.themeMode = 'system',
  });

  String unit;

  /// 'system' | 'light' | 'dark'.
  String themeMode;
  int restSeconds;

  /// Sessions without a gain before the app nudges to progress.
  int stallThreshold;
  int stepGoal;

  /// Which profile this phone's step sensor belongs to (null = first).
  String? stepProfileId;

  factory Settings.fromJson(Map<String, dynamic> j) => Settings(
        unit: j['unit'] as String? ?? 'kg',
        restSeconds: _i(j['restSeconds']) ?? 90,
        stallThreshold: _i(j['stallThreshold']) ?? 3,
        stepGoal: _i(j['stepGoal']) ?? 8000,
        stepProfileId: j['stepProfileId'] as String?,
        themeMode: j['themeMode'] as String? ?? 'system',
      );

  Map<String, dynamic> toJson() => {
        'unit': unit,
        'restSeconds': restSeconds,
        'stallThreshold': stallThreshold,
        'stepGoal': stepGoal,
        'stepProfileId': stepProfileId,
        'themeMode': themeMode,
      };
}

class AppData {
  AppData({
    required this.settings,
    required this.profiles,
    required this.templates,
    required this.plans,
    required this.sessions,
    required this.steps,
    this.active,
    this.stepLastRaw,
    this.stepLastDate,
  });

  static const schemaVersion = 1;

  Settings settings;
  List<Profile> profiles;
  List<WorkoutTemplate> templates;
  List<Plan> plans;
  List<Session> sessions;
  ActiveSession? active;

  /// profileId -> dayKey -> steps.
  Map<String, Map<String, int>> steps;

  /// Last raw pedometer reading (cumulative since boot on Android).
  int? stepLastRaw;
  String? stepLastDate;

  /// Steps entries flagged as sample data: profileId -> set of day keys.
  /// Kept separately so sample steps can be removed without touching real ones.
  final Map<String, Set<String>> sampleStepDays = {};

  factory AppData.fromJson(Map<String, dynamic> j) {
    final d = AppData(
      settings: Settings.fromJson(_m(j['settings'] ?? {})),
      profiles: _l(j['profiles']).map(Profile.fromJson).toList(),
      templates: _l(j['templates']).map(WorkoutTemplate.fromJson).toList(),
      plans: _l(j['plans']).map(Plan.fromJson).toList(),
      sessions: _l(j['sessions']).map(Session.fromJson).toList(),
      active: j['active'] == null ? null : ActiveSession.fromJson(_m(j['active'])),
      steps: _m(j['steps'] ?? {}).map((k, v) =>
          MapEntry(k, _m(v).map((dk, n) => MapEntry(dk, (n as num).toInt())))),
      stepLastRaw: _i(j['stepLastRaw']),
      stepLastDate: j['stepLastDate'] as String?,
    );
    _m(j['sampleStepDays'] ?? {}).forEach((k, v) {
      d.sampleStepDays[k] = Set<String>.from(v as List);
    });
    return d;
  }

  Map<String, dynamic> toJson() => {
        'schema': schemaVersion,
        'settings': settings.toJson(),
        'profiles': profiles.map((p) => p.toJson()).toList(),
        'templates': templates.map((t) => t.toJson()).toList(),
        'plans': plans.map((p) => p.toJson()).toList(),
        'sessions': sessions.map((s) => s.toJson()).toList(),
        'active': active?.toJson(),
        'steps': steps,
        'stepLastRaw': stepLastRaw,
        'stepLastDate': stepLastDate,
        'sampleStepDays':
            sampleStepDays.map((k, v) => MapEntry(k, v.toList())),
      };
}
