import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../data/defaults.dart';
import '../logic/overload.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'exercises_screen.dart';
import 'session_screen.dart';

class WorkoutsScreen extends StatefulWidget {
  const WorkoutsScreen({super.key});

  @override
  State<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends State<WorkoutsScreen> {
  bool _showExercises = false;

  void _edit(BuildContext context, WorkoutTemplate t, {required bool isNew}) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => TemplateEditor(template: t.copy(), isNew: isNew),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: SizedBox(
          width: double.infinity,
          child: SegmentedButton<bool>(
            segments: [
              const ButtonSegment(
                  value: false,
                  icon: Icon(Icons.list_alt_rounded),
                  label: Text('Workouts')),
              ButtonSegment(
                  value: true,
                  icon: const Icon(Icons.fitness_center_rounded),
                  label: Text('Exercises (${store.data.exercises.length})')),
            ],
            selected: {_showExercises},
            onSelectionChanged: (v) => setState(() => _showExercises = v.first),
          ),
        ),
      ),
      Expanded(
        child: _showExercises ? const ExercisesView() : _workouts(context, store),
      ),
    ]);
  }

  Widget _workouts(BuildContext context, AppStore store) {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
      SectionTitle('Your workouts',
          trailing: FilledButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('New'),
            onPressed: () => _edit(
                context,
                WorkoutTemplate(
                  id: newId(),
                  name: 'New workout',
                  color: kPalette[4],
                  exercises: [],
                ),
                isNew: true),
          )),
      if (store.data.templates.isEmpty) const EmptyBox('No workouts yet. Tap New.'),
      for (final t in store.data.templates)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Dot(Color(t.color), size: 12),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(t.name,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
                OutlinedButton(onPressed: () => _edit(context, t, isNew: false), child: const Text('Edit')),
                const SizedBox(width: 8),
                FilledButton(
                    onPressed: () => pickPeopleAndStart(context, t.id), child: const Text('Start')),
              ]),
              const SizedBox(height: 8),
              Text(
                t.exercises.isEmpty
                    ? 'No exercises'
                    : t.exercises.map((e) => '${e.lift} ${e.sets}×${e.repMin}–${e.repMax}').join(' · '),
                style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13),
              ),
            ]),
          ),
        ),
    ]);
  }
}

class TemplateEditor extends StatefulWidget {
  const TemplateEditor({super.key, required this.template, required this.isNew});
  final WorkoutTemplate template;
  final bool isNew;

  @override
  State<TemplateEditor> createState() => _TemplateEditorState();
}

class _TemplateEditorState extends State<TemplateEditor> {
  WorkoutTemplate get t => widget.template;

  @override
  Widget build(BuildContext context) {
    final store = context.read<AppStore>();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? 'New workout' : 'Edit workout'),
        actions: [
          if (!widget.isNew)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await confirm(context, 'Delete this workout template? Logged sessions stay.', 'Delete')) {
                  store.deleteTemplate(t.id);
                  if (context.mounted) Navigator.pop(context);
                }
              },
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          store.saveTemplate(t);
          Navigator.pop(context);
        },
        icon: const Icon(Icons.check),
        label: const Text('Save'),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
        TextFormField(
          initialValue: t.name,
          decoration: const InputDecoration(labelText: 'Name'),
          onChanged: (v) => t.name = v,
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 10, children: [
          for (final c in kPalette)
            GestureDetector(
              onTap: () => setState(() => t.color = c),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Color(c),
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: t.color == c ? Theme.of(context).colorScheme.onSurface : Colors.transparent,
                      width: 3),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 8),
        Text(
          'Rep range drives the overload logic: hit max reps on every set and the app '
          'moves you up by the + amount, back to min reps.',
          style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13),
        ),
        for (var i = 0; i < t.exercises.length; i++) _exerciseRow(i, store.unit),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _addFromLibrary,
          icon: const Icon(Icons.add),
          label: const Text('Add exercise'),
        ),
      ]),
    );
  }

  Future<void> _addFromLibrary() async {
    final pick = await pickExercise(context);
    if (pick == null) return;
    setState(() => t.exercises.add(ExerciseTemplate(
          id: newId(),
          name: pick.exercise.name,
          exerciseId: pick.exercise.id,
          equipment: pick.equipment,
          inc: defaultInc(pick.equipment),
        )));
  }

  Future<void> _swapExercise(ExerciseTemplate e) async {
    final pick = await pickExercise(context);
    if (pick == null) return;
    setState(() {
      e.name = pick.exercise.name;
      e.exerciseId = pick.exercise.id;
      e.equipment = pick.equipment;
      e.inc = defaultInc(pick.equipment);
    });
  }

  Widget _exerciseRow(int i, String unit) {
    final e = t.exercises[i];
    final store = context.read<AppStore>();
    final lib = store.exercise(e.exerciseId);
    Widget num(String label, String init, ValueChanged<String> on) => Expanded(
          child: TextFormField(
            initialValue: init,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: label),
            onChanged: on,
          ),
        );
    return Card(
      key: ValueKey('${e.id}${e.equipment}'),
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _swapExercise(e),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.name,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(
                        [
                          if (store.exercise(e.exerciseId) != null)
                            store.exercise(e.exerciseId)!.muscle,
                          if (e.equipment != null) equipLoadHint(e.equipment),
                        ].join(' · '),
                        style: TextStyle(
                            fontSize: 12, color: Theme.of(context).hintColor)),
                  ]),
                ),
              ),
            ),
            IconButton(
                tooltip: 'Move up',
                onPressed: i == 0
                    ? null
                    : () => setState(() {
                          final x = t.exercises.removeAt(i);
                          t.exercises.insert(i - 1, x);
                        }),
                icon: const Icon(Icons.arrow_upward)),
            IconButton(
                tooltip: 'Move down',
                onPressed: i == t.exercises.length - 1
                    ? null
                    : () => setState(() {
                          final x = t.exercises.removeAt(i);
                          t.exercises.insert(i + 1, x);
                        }),
                icon: const Icon(Icons.arrow_downward)),
            IconButton(
                tooltip: 'Remove',
                onPressed: () => setState(() => t.exercises.removeAt(i)),
                icon: const Icon(Icons.close)),
          ]),
          if (lib != null && lib.equipment.length > 1) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(spacing: 8, children: [
                for (final eq in lib.equipment)
                  ChoiceChip(
                    avatar: Icon(equipIcon(eq), size: 16),
                    label: Text(equipShort(eq)),
                    selected: e.equipment == eq,
                    onSelected: (_) => setState(() {
                      e.equipment = eq;
                      e.inc = defaultInc(eq);
                    }),
                  ),
              ]),
            ),
          ],
          const SizedBox(height: 8),
          Row(children: [
            num('Sets', '${e.sets}', (v) => e.sets = int.tryParse(v) ?? e.sets),
            const SizedBox(width: 6),
            num('Min reps', '${e.repMin}', (v) => e.repMin = int.tryParse(v) ?? e.repMin),
            const SizedBox(width: 6),
            num('Max reps', '${e.repMax}', (v) => e.repMax = int.tryParse(v) ?? e.repMax),
            if (!isBodyweight(e.equipment)) ...[
              const SizedBox(width: 6),
              num(
                  '${lowerIsBetter(e.equipment) ? '−' : '+'}${e.equipment == kDumbbell ? '$unit/db' : unit}',
                  fmtNum(e.inc),
                  (v) => e.inc = double.tryParse(v.replaceAll(',', '.')) ?? e.inc),
            ],
          ]),
        ]),
      ),
    );
  }
}
