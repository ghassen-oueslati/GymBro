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
// Exercise library
// ---------------------------------------------------------------------------

/// Muscle groups an exercise can target (gym terms).
const List<String> kMuscles = [
  'Chest',
  'Back',
  'Shoulders',
  'Traps',
  'Biceps',
  'Triceps',
  'Forearms',
  'Quads',
  'Hamstrings',
  'Glutes',
  'Calves',
  'Core',
];

/// How an exercise is loaded. Each one keeps its own weight history.
const String kBarbell = 'barbell';
const String kDumbbell = 'dumbbell';
const String kMachine = 'machine';
const String kBodyweight = 'bodyweight';
const String kWeighted = 'weighted';
const String kAssisted = 'assisted';
const List<String> kEquipment = [
  kBarbell,
  kDumbbell,
  kMachine,
  kBodyweight,
  kWeighted,
  kAssisted,
];

String equipLabel(String e) => switch (e) {
      kBarbell => 'Barbell',
      kDumbbell => 'Dumbbell',
      kBodyweight => 'Bodyweight',
      kWeighted => 'Weighted (belt / vest / plate)',
      kAssisted => 'Assisted (machine / band)',
      _ => 'Machine / Cable',
    };

/// Short form used in lift names, e.g. "Bench press (Barbell)".
String equipShort(String e) => switch (e) {
      kBarbell => 'Barbell',
      kDumbbell => 'Dumbbell',
      kBodyweight => 'Bodyweight',
      kWeighted => 'Weighted',
      kAssisted => 'Assisted',
      _ => 'Machine',
    };

/// What the number typed in the weight box means for this equipment.
String equipLoadHint(String? e) => switch (e) {
      kBarbell => 'Total plates on the bar',
      kDumbbell => 'Weight of each dumbbell',
      kMachine => 'Stack pin or plates loaded',
      kBodyweight => 'Reps only, no added weight',
      kWeighted => 'Added weight (belt, vest or plate)',
      kAssisted => 'Assistance. Less is harder',
      _ => '',
    };

/// Overload goes the other way: the lifter progresses by using LESS assistance.
bool lowerIsBetter(String? e) => e == kAssisted;

/// No weight is typed for these.
bool isBodyweight(String? e) => e == kBodyweight;

/// Name that keys an exercise's history: the same movement on a different
/// piece of equipment is a different lift with its own numbers.
String liftName(String name, String? equipment) =>
    equipment == null ? name : '$name (${equipShort(equipment)})';

class Exercise {
  Exercise({
    required this.id,
    required this.name,
    required this.muscle,
    this.description = '',
    List<String>? equipment,
  }) : equipment = equipment ?? [kBarbell];

  final String id;
  String name;
  String muscle;
  String description;

  /// Equipment variants available for this movement (at least one).
  List<String> equipment;

  factory Exercise.fromJson(Map<String, dynamic> j) => Exercise(
        id: j['id'] as String,
        name: j['name'] as String,
        muscle: j['muscle'] as String? ?? kMuscles.first,
        description: j['description'] as String? ?? '',
        equipment: ((j['equipment'] as List?) ?? const [])
            .map((e) => e as String)
            .where(kEquipment.contains)
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'muscle': muscle,
        'description': description,
        'equipment': equipment,
      };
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
    this.exerciseId,
    this.equipment,
  });

  final String id;
  String name;
  int sets;
  int repMin;
  int repMax;

  /// Weight added when the lifter tops the rep range on every set.
  double inc;

  /// Library exercise this row came from (null for older free-text rows).
  String? exerciseId;

  /// 'barbell' | 'dumbbell' | 'machine' (null for older free-text rows).
  String? equipment;

  String get lift => liftName(name, equipment);

  ExerciseTemplate copy() => ExerciseTemplate(
      id: id,
      name: name,
      sets: sets,
      repMin: repMin,
      repMax: repMax,
      inc: inc,
      exerciseId: exerciseId,
      equipment: equipment);

  factory ExerciseTemplate.fromJson(Map<String, dynamic> j) => ExerciseTemplate(
        id: j['id'] as String,
        name: j['name'] as String,
        sets: _i(j['sets']) ?? 3,
        repMin: _i(j['repMin']) ?? 8,
        repMax: _i(j['repMax']) ?? 12,
        inc: _d(j['inc']) ?? 2.5,
        exerciseId: j['exerciseId'] as String?,
        equipment: j['equipment'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'sets': sets,
        'repMin': repMin,
        'repMax': repMax,
        'inc': inc,
        'exerciseId': exerciseId,
        'equipment': equipment,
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
    this.equipment,
  });

  String name;

  /// 'barbell' | 'dumbbell' | 'machine' (null for older entries).
  String? equipment;
  String get lift => liftName(name, equipment);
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
        equipment: j['equipment'] as String?,
        sets: _l(j['sets']).map(SetEntry.fromJson).toList(),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'equipment': equipment,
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
    this.exerciseId,
    this.equipment,
  });

  final String id;
  final String name;
  final String? exerciseId;
  final String? equipment;
  String get lift => liftName(name, equipment);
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
        exerciseId: j['exerciseId'] as String?,
        equipment: j['equipment'] as String?,
        per: _m(j['per']).map((k, v) => MapEntry(k, ActivePer.fromJson(_m(v)))),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'exerciseId': exerciseId,
        'equipment': equipment,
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
    List<Exercise>? exercises,
    this.active,
    this.stepLastRaw,
    this.stepLastDate,
  }) : exercises = exercises ?? [];

  static const schemaVersion = 1;
  static const kLibraryVersion = 2;

  /// The exercise library (name, muscle group, description, equipment).
  List<Exercise> exercises;

  /// Bumped when the starter library gains exercises or equipment kinds;
  /// older files get the new starters merged in on load.
  int libraryVersion = kLibraryVersion;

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
      exercises: _l(j['exercises']).map(Exercise.fromJson).toList(),
      plans: _l(j['plans']).map(Plan.fromJson).toList(),
      sessions: _l(j['sessions']).map(Session.fromJson).toList(),
      active: j['active'] == null ? null : ActiveSession.fromJson(_m(j['active'])),
      steps: _m(j['steps'] ?? {}).map((k, v) =>
          MapEntry(k, _m(v).map((dk, n) => MapEntry(dk, (n as num).toInt())))),
      stepLastRaw: _i(j['stepLastRaw']),
      stepLastDate: j['stepLastDate'] as String?,
    );
    d.libraryVersion = _i(j['libraryVersion']) ?? 1;
    _m(j['sampleStepDays'] ?? {}).forEach((k, v) {
      d.sampleStepDays[k] = Set<String>.from(v as List);
    });
    return d;
  }

  Map<String, dynamic> toJson() => {
        'schema': schemaVersion,
        'settings': settings.toJson(),
        'profiles': profiles.map((p) => p.toJson()).toList(),
        'libraryVersion': libraryVersion,
        'exercises': exercises.map((e) => e.toJson()).toList(),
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
