import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../models/models.dart';
import '../widgets/common.dart';

IconData equipIcon(String e) => switch (e) {
      kBarbell => Icons.horizontal_rule_rounded,
      kDumbbell => Icons.fitness_center_rounded,
      kBodyweight => Icons.accessibility_new_rounded,
      kWeighted => Icons.add_circle_outline_rounded,
      kAssisted => Icons.vertical_align_bottom_rounded,
      _ => Icons.settings_input_component_rounded,
    };

/// Default weight jump when a lift tops its rep range, by equipment.
double defaultInc(String equipment) => switch (equipment) {
      kDumbbell => 2,
      kAssisted => 5,
      _ => 2.5,
    };

/// An exercise picked from the library together with the equipment to use.
typedef ExercisePick = ({Exercise exercise, String equipment});

/// Bottom sheet to choose from the library (or create a new exercise on the
/// spot). Returns null when dismissed.
Future<ExercisePick?> pickExercise(BuildContext context) {
  return showModalBottomSheet<ExercisePick>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _PickerSheet(),
  );
}

Future<String?> _chooseEquipment(BuildContext context, Exercise x) async {
  if (x.equipment.length == 1) return x.equipment.first;
  return showDialog<String>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text(x.name),
      children: [
        for (final e in x.equipment)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(c, e),
            child: ListTile(
              leading: Icon(equipIcon(e)),
              title: Text(equipLabel(e)),
              subtitle: Text(equipLoadHint(e)),
            ),
          ),
      ],
    ),
  );
}

class _PickerSheet extends StatefulWidget {
  const _PickerSheet();

  @override
  State<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends State<_PickerSheet> {
  String _q = '';
  String? _muscle;

  Future<void> _choose(Exercise x) async {
    final eq = await _chooseEquipment(context, x);
    if (eq != null && mounted) Navigator.pop(context, (exercise: x, equipment: eq));
  }

  Future<void> _create() async {
    final saved = await Navigator.of(context).push<Exercise>(MaterialPageRoute(
      builder: (_) => ExerciseEditor(
          exercise: Exercise(id: newId(), name: '', muscle: _muscle ?? kMuscles.first),
          isNew: true),
    ));
    if (saved != null && mounted) await _choose(saved);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final list = store.exercisesSorted
        .where((e) =>
            (_muscle == null || e.muscle == _muscle) &&
            e.name.toLowerCase().contains(_q.trim().toLowerCase()))
        .toList();
    final h = MediaQuery.of(context).size.height;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: h * 0.8,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                      hintText: 'Search exercises', prefixIcon: Icon(Icons.search)),
                  onChanged: (v) => setState(() => _q = v),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                  onPressed: _create,
                  icon: const Icon(Icons.add),
                  label: const Text('New')),
            ]),
          ),
          _MuscleFilter(selected: _muscle, onChanged: (m) => setState(() => _muscle = m)),
          Expanded(
            child: list.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: EmptyBox('No match. Tap New to add it to your exercises.'))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: list.length,
                    itemBuilder: (_, i) => _ExerciseTile(
                        exercise: list[i], onTap: () => _choose(list[i])),
                  ),
          ),
        ]),
      ),
    );
  }
}

class _MuscleFilter extends StatelessWidget {
  const _MuscleFilter({required this.selected, required this.onChanged});
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
                label: const Text('All'),
                selected: selected == null,
                onSelected: (_) => onChanged(null)),
          ),
          for (final m in kMuscles)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                  label: Text(m),
                  selected: selected == m,
                  onSelected: (_) => onChanged(selected == m ? null : m)),
            ),
        ],
      ),
    );
  }
}

class _ExerciseTile extends StatelessWidget {
  const _ExerciseTile({required this.exercise, this.onTap, this.trailing});
  final Exercise exercise;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(exercise.name,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Row(children: [
                  Tag(exercise.muscle),
                  const SizedBox(width: 8),
                  for (final e in exercise.equipment)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Tooltip(
                          message: equipLabel(e),
                          child: Icon(equipIcon(e), size: 18, color: hint)),
                    ),
                  Flexible(
                    child: Text(exercise.equipment.map(equipShort).join(' · '),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: hint)),
                  ),
                ]),
              ]),
            ),
            if (trailing != null) trailing!,
          ]),
        ),
      ),
    );
  }
}

/// The "Exercises" half of the Workouts tab: browse, search and edit the library.
class ExercisesView extends StatefulWidget {
  const ExercisesView({super.key});

  @override
  State<ExercisesView> createState() => _ExercisesViewState();
}

class _ExercisesViewState extends State<ExercisesView> {
  String _q = '';
  String? _muscle;

  void _edit(Exercise e, {required bool isNew}) {
    Navigator.of(context).push(MaterialPageRoute<Exercise>(
      builder: (_) => ExerciseEditor(exercise: e, isNew: isNew),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final list = store.exercisesSorted
        .where((e) =>
            (_muscle == null || e.muscle == _muscle) &&
            e.name.toLowerCase().contains(_q.trim().toLowerCase()))
        .toList();
    final children = <Widget>[];
    String? current;
    for (final e in list) {
      if (e.muscle != current) {
        current = e.muscle;
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 0, 8),
          child: Text(e.muscle.toUpperCase(),
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                  color: Theme.of(context).hintColor)),
        ));
      }
      children.add(_ExerciseTile(
        exercise: e,
        onTap: () => _edit(e, isNew: false),
        trailing: const Icon(Icons.chevron_right),
      ));
    }
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Row(children: [
          Expanded(
            child: TextField(
              decoration: const InputDecoration(
                  hintText: 'Search exercises', prefixIcon: Icon(Icons.search)),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('New'),
            onPressed: () => _edit(
                Exercise(id: newId(), name: '', muscle: _muscle ?? kMuscles.first),
                isNew: true),
          ),
        ]),
      ),
      _MuscleFilter(selected: _muscle, onChanged: (m) => setState(() => _muscle = m)),
      Expanded(
        child: children.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(16),
                child: EmptyBox('No exercises here yet. Tap New to add one.'))
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: children),
      ),
    ]);
  }
}

/// Create or edit a library exercise: name, muscle group, description and the
/// equipment it can be done on (each equipment keeps its own weight history).
class ExerciseEditor extends StatefulWidget {
  const ExerciseEditor({super.key, required this.exercise, required this.isNew});
  final Exercise exercise;
  final bool isNew;

  @override
  State<ExerciseEditor> createState() => _ExerciseEditorState();
}

class _ExerciseEditorState extends State<ExerciseEditor> {
  late final Exercise e = Exercise(
      id: widget.exercise.id,
      name: widget.exercise.name,
      muscle: widget.exercise.muscle,
      description: widget.exercise.description,
      equipment: List.of(widget.exercise.equipment));
  late final _name = TextEditingController(text: e.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    e.name = _name.text;
    final saved = context.read<AppStore>().saveExercise(e);
    if (saved == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Give the exercise a name first')));
      return;
    }
    Navigator.pop(context, saved);
  }

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? 'New exercise' : 'Edit exercise'),
        actions: [
          if (!widget.isNew)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final store = context.read<AppStore>();
                if (await confirm(
                    context,
                    'Delete ${e.name} from your exercises? Workouts and logged sets keep their copy.',
                    'Delete')) {
                  store.deleteExercise(e.id);
                  if (context.mounted) Navigator.pop(context);
                }
              },
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _save,
        icon: const Icon(Icons.check),
        label: const Text('Save'),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 120), children: [
        TextField(
          controller: _name,
          autofocus: widget.isNew,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Name', hintText: 'e.g. Cable fly'),
        ),
        const SectionTitle('Muscle group'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in kMuscles)
            ChoiceChip(
                label: Text(m),
                selected: e.muscle == m,
                onSelected: (_) => setState(() => e.muscle = m)),
        ]),
        const SectionTitle('Equipment'),
        Text(
          'Pick every way you do it. Each one keeps its own weight and progress, '
          'so a dumbbell press never mixes with the barbell one. Assisted lifts '
          'progress by using less assistance.',
          style: TextStyle(color: hint, fontSize: 12),
        ),
        const SizedBox(height: 12),
        for (final eq in kEquipment)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: CheckboxListTile(
              value: e.equipment.contains(eq),
              onChanged: (on) => setState(() {
                if (on == true) {
                  e.equipment.add(eq);
                } else if (e.equipment.length > 1) {
                  e.equipment.remove(eq);
                }
              }),
              secondary: Icon(equipIcon(eq)),
              title: Text(equipLabel(eq)),
              subtitle: Text(equipLoadHint(eq)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            ),
          ),
        const SectionTitle('Description'),
        TextFormField(
          initialValue: e.description,
          minLines: 3,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
              hintText: 'Setup, cues, grip, range of motion…'),
          onChanged: (v) => e.description = v,
        ),
      ]),
    );
  }
}
