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

WorkoutTemplate _t(String name, int color, List<List<Object>> ex) =>
    WorkoutTemplate(
      id: newId(),
      name: name,
      color: color,
      exercises: ex
          .map((e) => ExerciseTemplate(
                id: newId(),
                name: e[0] as String,
                sets: e[1] as int,
                repMin: e[2] as int,
                repMax: e[3] as int,
                inc: (e[4] as num).toDouble(),
              ))
          .toList(),
    );

List<WorkoutTemplate> defaultTemplates() => [
      _t('Push day', kPalette[5], [
        ['Bench press', 3, 6, 10, 2.5],
        ['Overhead press', 3, 6, 10, 2.5],
        ['Incline dumbbell press', 3, 8, 12, 2],
        ['Lateral raise', 3, 12, 15, 1],
        ['Triceps pushdown', 3, 10, 15, 2.5],
      ]),
      _t('Pull day', kPalette[0], [
        ['Deadlift', 3, 4, 6, 5],
        ['Pull-up', 3, 6, 10, 2.5],
        ['Barbell row', 3, 6, 10, 2.5],
        ['Face pull', 3, 12, 15, 2.5],
        ['Biceps curl', 3, 8, 12, 1],
      ]),
      _t('Leg day', kPalette[2], [
        ['Back squat', 3, 5, 8, 5],
        ['Romanian deadlift', 3, 8, 10, 5],
        ['Leg press', 3, 10, 12, 10],
        ['Leg curl', 3, 10, 12, 2.5],
        ['Calf raise', 3, 12, 15, 5],
      ]),
    ];

AppData defaultData() => AppData(
      settings: Settings(),
      profiles: [
        Profile(id: newId(), name: 'Me', color: kPalette[0]),
        Profile(id: newId(), name: 'Partner', color: kPalette[1]),
      ],
      templates: defaultTemplates(),
      plans: [],
      sessions: [],
      steps: {},
    );
