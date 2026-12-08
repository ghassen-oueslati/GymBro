import '../models/models.dart';

/// Colours used for profiles and workouts (ARGB).
const List<int> kPalette = [
  0xFF2643E9, // cobalt
  0xFFE8467C, // pink
  0xFF0F8F79, // teal
  0xFFF29D0C, // amber
  0xFF7A4CF0, // violet
  0xFFFF5A36, // coral
];

/// Coral used for "push harder" prompts.
const int kAccent = 0xFFFF5A36;

Exercise _x(String name, String muscle, List<String> equipment,
        [String description = '']) =>
    Exercise(
        id: newId(),
        name: name,
        muscle: muscle,
        equipment: equipment,
        description: description);

const _bb = kBarbell,
    _db = kDumbbell,
    _mc = kMachine,
    _bw = kBodyweight,
    _wt = kWeighted,
    _as = kAssisted;

/// Starter library. Everything here can be edited or deleted in the app.
List<Exercise> defaultExercises() => [
      _x('Bench press', 'Chest', [_bb, _db, _mc],
          'Flat press. Shoulder blades pinched, feet planted, bar to mid chest.'),
      _x('Incline press', 'Chest', [_bb, _db, _mc],
          'Bench at 30 degrees to hit the upper chest.'),
      _x('Dip', 'Chest', [_bw, _wt, _as], 'Lean forward for chest, upright for triceps. Lower until the shoulders pass the elbows.'),
      _x('Push-up', 'Chest', [_bw, _wt], 'Rigid plank, chest to the floor.'),
      _x('Chest fly', 'Chest', [_db, _mc], 'Wide arc, slight bend in the elbows. Pec deck or cable crossover.'),
      _x('Pull-up', 'Back', [_bw, _wt, _as], 'Overhand grip, chest to the bar. Weighted: belt or vest. Assisted: machine or band, less assist is harder.'),
      _x('Chin-up', 'Back', [_bw, _wt, _as], 'Underhand grip. Biceps and lats.'),
      _x('Deadlift', 'Back', [_bb], 'Hinge from the hips, flat back, push the floor away.'),
      _x('Bent-over row', 'Back', [_bb, _db, _mc], 'Torso near parallel, pull to the lower ribs.'),
      _x('Lat pulldown', 'Back', [_mc], 'Pull the bar to the upper chest, drive the elbows down.'),
      _x('Seated cable row', 'Back', [_mc], 'Chest up, pull the handle to the belly button.'),
      _x('Overhead press', 'Shoulders', [_bb, _db, _mc], 'Strict press from the shoulders, glutes tight.'),
      _x('Lateral raise', 'Shoulders', [_db, _mc], 'Raise to shoulder height, lead with the elbows.'),
      _x('Rear delt fly', 'Shoulders', [_db, _mc], 'Hinged over or on the pec deck, squeeze the back of the shoulders.'),
      _x('Face pull', 'Shoulders', [_mc], 'Rope to the face, elbows high. Rear delts and upper back.'),
      _x('Shrug', 'Traps', [_bb, _db, _mc], 'Straight up, no rolling.'),
      _x('Biceps curl', 'Biceps', [_bb, _db, _mc], 'Elbows pinned to the sides, no swinging.'),
      _x('Hammer curl', 'Biceps', [_db], 'Neutral grip. Hits the brachialis and forearms.'),
      _x('Triceps pushdown', 'Triceps', [_mc], 'Elbows locked at the sides, full lockout.'),
      _x('Skull crusher', 'Triceps', [_bb, _db], 'Lower to the forehead, elbows in.'),
      _x('Overhead triceps extension', 'Triceps', [_db, _mc], 'Long head stretch. Keep the elbows pointing up.'),
      _x('Wrist curl', 'Forearms', [_bb, _db], 'Forearms on a bench, curl through the wrist only.'),
      _x('Back squat', 'Quads', [_bb], 'Bar on the traps, break parallel, knees track over toes.'),
      _x('Front squat', 'Quads', [_bb], 'Bar on the front delts, upright torso.'),
      _x('Leg press', 'Quads', [_mc], 'Plate-loaded or stack. Full depth without the hips curling up.'),
      _x('Leg extension', 'Quads', [_mc], 'Pause at the top, control the way down.'),
      _x('Bulgarian split squat', 'Quads', [_bw, _bb, _db], 'Rear foot on a bench. Per-leg work.'),
      _x('Romanian deadlift', 'Hamstrings', [_bb, _db], 'Soft knees, hips back, bar down the thighs.'),
      _x('Leg curl', 'Hamstrings', [_mc], 'Lying or seated. Squeeze at the top.'),
      _x('Hip thrust', 'Glutes', [_bb, _mc], 'Upper back on a bench, drive through the heels.'),
      _x('Calf raise', 'Calves', [_mc, _db, _bb], 'Full stretch at the bottom, pause at the top.'),
      _x('Hanging leg raise', 'Core', [_bw, _wt], 'Hang from the bar, raise the legs without swinging.'),
      _x('Crunch', 'Core', [_bw, _wt], 'Curl the ribs to the hips. Weighted: plate on the chest.'),
      _x('Cable crunch', 'Core', [_mc], 'Round the spine, bring the elbows to the knees.'),
    ];

WorkoutTemplate _t(String name, int color, List<Exercise> lib,
        List<List<Object>> ex) =>
    WorkoutTemplate(
      id: newId(),
      name: name,
      color: color,
      exercises: ex.map((e) {
        final x = lib.firstWhere((l) => l.name == e[0]);
        return ExerciseTemplate(
          id: newId(),
          name: x.name,
          exerciseId: x.id,
          equipment: e[5] as String,
          sets: e[1] as int,
          repMin: e[2] as int,
          repMax: e[3] as int,
          inc: (e[4] as num).toDouble(),
        );
      }).toList(),
    );

List<WorkoutTemplate> defaultTemplates(List<Exercise> lib) => [
      _t('Push day', kPalette[5], lib, [
        ['Bench press', 3, 6, 10, 2.5, _bb],
        ['Overhead press', 3, 6, 10, 2.5, _bb],
        ['Incline press', 3, 8, 12, 2, _db],
        ['Lateral raise', 3, 12, 15, 1, _db],
        ['Triceps pushdown', 3, 10, 15, 2.5, _mc],
      ]),
      _t('Pull day', kPalette[0], lib, [
        ['Deadlift', 3, 4, 6, 5, _bb],
        ['Pull-up', 3, 6, 10, 2.5, _bw],
        ['Bent-over row', 3, 6, 10, 2.5, _bb],
        ['Face pull', 3, 12, 15, 2.5, _mc],
        ['Biceps curl', 3, 8, 12, 1, _db],
      ]),
      _t('Leg day', kPalette[2], lib, [
        ['Back squat', 3, 5, 8, 5, _bb],
        ['Romanian deadlift', 3, 8, 10, 5, _bb],
        ['Leg press', 3, 10, 12, 10, _mc],
        ['Leg curl', 3, 10, 12, 2.5, _mc],
        ['Calf raise', 3, 12, 15, 5, _mc],
      ]),
    ];

AppData defaultData() {
  final lib = defaultExercises();
  return AppData(
      exercises: lib,
      settings: Settings(),
      profiles: [
        Profile(id: newId(), name: 'Me', color: kPalette[0]),
        Profile(id: newId(), name: 'Partner', color: kPalette[1]),
      ],
      templates: defaultTemplates(lib),
      plans: [],
      sessions: [],
      steps: {},
    );
}

/// Adds starter exercises missing from [data] and any new equipment kinds to
/// starters it already has. Matches by name, never removes or renames.
void mergeStarterLibrary(AppData data) {
  for (final x in defaultExercises()) {
    final i = data.exercises
        .indexWhere((e) => e.name.toLowerCase() == x.name.toLowerCase());
    if (i < 0) {
      data.exercises.add(x);
    } else {
      final have = data.exercises[i].equipment;
      for (final e in x.equipment) {
        if (!have.contains(e)) have.add(e);
      }
    }
  }
}
