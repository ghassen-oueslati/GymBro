import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../data/defaults.dart';
import '../logic/overload.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'session_screen.dart';

class WorkoutsScreen extends StatelessWidget {
  const WorkoutsScreen({super.key});

  void _edit(BuildContext context, WorkoutTemplate t, {required bool isNew}) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => TemplateEditor(template: t.copy(), isNew: isNew),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return ListView(padding: const EdgeInsets.all(16), children: [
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
                  exercises: [ExerciseTemplate(id: newId(), name: '')],
                ),
                isNew: true),
          )),
      if (store.data.templates.isEmpty) const EmptyBox('No workouts yet. Tap New.'),
      for (final t in store.data.templates)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Dot(Color(t.color), size: 12),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(t.name,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                OutlinedButton(onPressed: () => _edit(context, t, isNew: false), child: const Text('Edit')),
                const SizedBox(width: 8),
                FilledButton(
                    onPressed: () => pickPeopleAndStart(context, t.id), child: const Text('Start')),
              ]),
              const SizedBox(height: 6),
              Text(
                t.exercises.isEmpty
                    ? 'No exercises'
                    : t.exercises.map((e) => '${e.name} ${e.sets}×${e.repMin}–${e.repMax}').join(' · '),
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
          onPressed: () => setState(() => t.exercises.add(ExerciseTemplate(id: newId(), name: ''))),
          icon: const Icon(Icons.add),
          label: const Text('Add exercise'),
        ),
      ]),
    );
  }

  Widget _exerciseRow(int i, String unit) {
    final e = t.exercises[i];
    Widget num(String label, String init, ValueChanged<String> on) => Expanded(
          child: TextFormField(
            initialValue: init,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: label),
            onChanged: on,
          ),
        );
    return Card(
      key: ValueKey(e.id),
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(children: [
            Expanded(
              child: TextFormField(
                initialValue: e.name,
                decoration: InputDecoration(labelText: 'Exercise ${i + 1}'),
                onChanged: (v) => e.name = v,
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
          const SizedBox(height: 8),
          Row(children: [
            num('Sets', '${e.sets}', (v) => e.sets = int.tryParse(v) ?? e.sets),
            const SizedBox(width: 6),
            num('Min reps', '${e.repMin}', (v) => e.repMin = int.tryParse(v) ?? e.repMin),
            const SizedBox(width: 6),
            num('Max reps', '${e.repMax}', (v) => e.repMax = int.tryParse(v) ?? e.repMax),
            const SizedBox(width: 6),
            num('+$unit', fmtNum(e.inc),
                (v) => e.inc = double.tryParse(v.replaceAll(',', '.')) ?? e.inc),
          ]),
        ]),
      ),
    );
  }
}
