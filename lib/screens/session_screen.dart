import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../logic/overload.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'exercises_screen.dart';

void openSession(BuildContext context) {
  Navigator.of(context).push(MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => const SessionScreen(),
  ));
}

/// Bottom sheet: choose who trains (1 = solo, 2+ = duo), then start.
Future<void> pickPeopleAndStart(BuildContext context, String? templateId) async {
  final store = context.read<AppStore>();
  if (store.active != null) {
    final resume = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Workout in progress'),
        content: Text('Finish or discard ${store.active!.name} first.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Close')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Resume')),
        ],
      ),
    );
    if (resume == true && context.mounted) openSession(context);
    return;
  }
  final t = store.template(templateId);
  final selected = <String>{store.data.profiles.first.id};
  final go = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Start ${t?.name ?? 'empty workout'}',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text("Who's training? Pick one for solo, two for duo.",
              style: TextStyle(color: Theme.of(ctx).hintColor)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in store.data.profiles)
              FilterChip(
                avatar: Dot(Color(p.color)),
                label: Text(p.name),
                selected: selected.contains(p.id),
                onSelected: (v) => setS(() => v ? selected.add(p.id) : selected.remove(p.id)),
              ),
          ]),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: selected.isEmpty ? null : () => Navigator.pop(ctx, true),
              child: Text(selected.length > 1 ? 'Start duo' : 'Start solo'),
            ),
          ),
        ]),
      );
    }),
  );
  if (go != true || !context.mounted) return;
  // Keep profile order stable (as listed in People).
  final ids = store.data.profiles.map((p) => p.id).where(selected.contains).toList();
  store.startSession(templateId, ids);
  openSession(context);
}

class SessionScreen extends StatefulWidget {
  const SessionScreen({super.key});

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  Timer? _tick;
  DateTime? _restEnd;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_restEnd != null && DateTime.now().isAfter(_restEnd!)) {
        _restEnd = null;
        HapticFeedback.heavyImpact();
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String _clock(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  Future<void> _finish(AppStore store) async {
    final summary = store.finishSession();
    if (summary == null) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('No sets ticked'),
          content: const Text('Tick ✓ on the sets you completed, or discard this workout.'),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Back'))],
        ),
      );
      return;
    }
    if (!mounted) return;
    final nav = Navigator.of(context);
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Workout saved'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final s in summary)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: Color(s.color), width: 5)),
                color: Theme.of(c).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.profileName, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('${s.sets} sets · ${s.volume.round()} ${store.unit} volume · '
                    'advanced ${s.advanced} exercise${s.advanced == 1 ? '' : 's'}'),
                if (s.prs.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('PR: ${s.prs.join(', ')}',
                        style: const TextStyle(color: kGood, fontWeight: FontWeight.w700)),
                  ),
              ]),
            ),
        ]),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Done'))],
      ),
    );
    nav.pop();
  }

  Future<void> _addExercise(AppStore store) async {
    final pick = await pickExercise(context);
    if (pick == null || !mounted) return;
    final sets = TextEditingController(text: '3');
    final lo = TextEditingController(text: '8');
    final hi = TextEditingController(text: '12');
    final inc = TextEditingController(text: fmtNum(defaultInc(pick.equipment)));
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(liftName(pick.exercise.name, pick.equipment)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(equipLoadHint(pick.equipment),
              style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13)),
          const SizedBox(height: 10),
          Row(children: [
            for (final (ctl, label) in [
              (sets, 'Sets'),
              (lo, 'Min reps'),
              (hi, 'Max reps'),
              (inc, '+${store.unit}')
            ]) ...[
              Expanded(
                  child: TextField(
                      controller: ctl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: label))),
              const SizedBox(width: 6),
            ],
          ]),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Add')),
        ],
      ),
    );
    if (ok != true) return;
    store.addExercise(
      name: pick.exercise.name,
      exerciseId: pick.exercise.id,
      equipment: pick.equipment,
      sets: int.tryParse(sets.text) ?? 3,
      repMin: int.tryParse(lo.text) ?? 8,
      repMax: int.tryParse(hi.text) ?? 12,
      inc: double.tryParse(inc.text.replaceAll(',', '.')) ?? 2.5,
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final a = store.active;
    if (a == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('No workout in progress')));
    }
    final elapsed = (DateTime.now().millisecondsSinceEpoch - a.startedAt) ~/ 1000;
    final restLeft = _restEnd == null
        ? 0
        : (_restEnd!.difference(DateTime.now()).inMilliseconds / 1000).ceil();
    final names = a.profileIds.map((p) => store.profile(p)?.name ?? '?').join(' + ');

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
            tooltip: 'Hide',
            icon: const Icon(Icons.keyboard_arrow_down),
            onPressed: () => Navigator.pop(context)),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(a.name),
          Text('${a.isDuo ? 'Duo' : 'Solo'} · $names · ${_clock(elapsed)}',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).hintColor)),
        ]),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              onPressed: () => _finish(store),
              child: const Text('Finish'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 120),
        children: [
          for (var i = 0; i < a.exercises.length; i++)
            _ExerciseCard(
              exIndex: i,
              onSetDone: () => setState(() => _restEnd =
                  DateTime.now().add(Duration(seconds: store.settings.restSeconds))),
            ),
          OutlinedButton.icon(
            onPressed: () => _addExercise(store),
            icon: const Icon(Icons.add),
            label: const Text('Add exercise'),
          ),
          const SizedBox(height: 8),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
            onPressed: () async {
              if (await confirm(context, 'Discard this workout? Nothing will be saved.', 'Discard')) {
                store.discardSession();
                if (context.mounted) Navigator.pop(context);
              }
            },
            child: const Text('Discard workout'),
          ),
        ],
      ),
      bottomSheet: restLeft > 0
          ? Container(
              color: Theme.of(context).colorScheme.inverseSurface,
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
              child: SafeArea(
                top: false,
                child: Row(children: [
                  Text('Rest', style: TextStyle(color: Theme.of(context).colorScheme.onInverseSurface)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(_clock(restLeft),
                        style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: Theme.of(context).colorScheme.onInverseSurface)),
                  ),
                  FilledButton.tonal(
                      onPressed: () => setState(() =>
                          _restEnd = _restEnd!.add(const Duration(seconds: 30))),
                      child: const Text('+30s')),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                      onPressed: () => setState(() => _restEnd = null),
                      child: const Text('Skip')),
                ]),
              ),
            )
          : null,
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({required this.exIndex, required this.onSetDone});
  final int exIndex;
  final VoidCallback onSetDone;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final a = store.active!;
    final ex = a.exercises[exIndex];
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 4),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ex.lift, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                Text(
                    [
                      if (store.exercise(ex.exerciseId) != null)
                        store.exercise(ex.exerciseId)!.muscle,
                      '${ex.sets} sets · ${ex.repMin}–${ex.repMax} reps',
                      if (ex.equipment != null) equipLoadHint(ex.equipment),
                    ].join(' · '),
                    style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13)),
              ]),
            ),
            TextButton(
              onPressed: () async {
                if (await confirm(context, 'Remove ${ex.lift} from this workout?', 'Remove')) {
                  store.removeExercise(exIndex);
                }
              },
              child: const Text('Remove'),
            ),
          ]),
        ),
        for (final pid in a.profileIds)
          if (store.profile(pid) != null)
            _PersonBlock(exIndex: exIndex, profile: store.profile(pid)!, onSetDone: onSetDone),
      ]),
    );
  }
}

class _PersonBlock extends StatelessWidget {
  const _PersonBlock({required this.exIndex, required this.profile, required this.onSetDone});
  final int exIndex;
  final Profile profile;
  final VoidCallback onSetDone;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final a = store.active!;
    final ex = a.exercises[exIndex];
    final per = ex.per[profile.id]!;
    final sg = store.suggestionFor(profile.id, ex);
    final stalled = !sg.first && sg.stall >= store.settings.stallThreshold;
    final hint = Theme.of(context).hintColor;
    final unit = store.unit;

    Widget nudge(String text) => Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: kAccentColor.withAlpha(30),
            border: Border.all(color: kAccentColor),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        );

    return Container(
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: Color(profile.color), width: 5),
          top: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (a.isDuo)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(children: [
              Dot(Color(profile.color)),
              const SizedBox(width: 6),
              Text(profile.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
        if (sg.first)
          Text(
              isBodyweight(ex.equipment)
                  ? 'First time logging this. Aim for ${ex.repMin}–${ex.repMax} clean reps.'
                  : lowerIsBetter(ex.equipment)
                      ? 'First time logging this. Pick the assistance that lets you do ${ex.repMin}–${ex.repMax} clean reps.'
                      : 'First time logging this. Pick a weight you can do for ${ex.repMin}–${ex.repMax} clean reps.',
              style: TextStyle(color: hint, fontSize: 14))
        else ...[
          Text.rich(TextSpan(
            style: TextStyle(color: hint, fontSize: 14),
            children: [
              TextSpan(text: 'Last · ${shortDate(sg.last!.date)}: '),
              TextSpan(
                  text: formatSets(sg.last!.sets, unit, equipment: ex.equipment),
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.onSurface)),
            ],
          )),
          if (stalled)
            nudge('Plateau: same numbers for ${sg.stall} sessions. Time to progress: '
                'go for ${formatSets(sg.advance, unit, equipment: ex.equipment)}.')
          else if (sg.readyForWeight)
            nudge(lowerIsBetter(ex.equipment)
                ? 'You hit ${ex.repMax} reps on every set. Drop the assistance today.'
                : 'You hit ${ex.repMax} reps on every set. Move up the weight today.'),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: _ChoiceButton(
                label: 'Same as last',
                sub: formatSets(sg.keep, unit, equipment: ex.equipment),
                selected: per.choice == 'keep',
                highlight: false,
                onTap: () => store.chooseProgression(exIndex, profile.id, 'keep'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ChoiceButton(
                label: 'Advance ↑',
                sub: sg.how,
                selected: per.choice == 'advance',
                highlight: stalled || sg.readyForWeight,
                onTap: () => store.chooseProgression(exIndex, profile.id, 'advance'),
              ),
            ),
          ]),
        ],
        for (var i = 0; i < per.sets.length; i++)
          _SetRow(
            index: i,
            set: per.sets[i],
            placeholder: (!sg.first && i < sg.keep.length) ? sg.keep[i] : null,
            unit: unit,
            equipment: ex.equipment,
            onWeight: (v) => store.editSet(exIndex, profile.id, i, weight: v, clearWeight: v == null),
            onReps: (v) => store.editSet(exIndex, profile.id, i, reps: v, clearReps: v == null),
            onToggle: () {
              if (store.toggleSetDone(exIndex, profile.id, i)) onSetDone();
            },
          ),
        Row(children: [
          TextButton(onPressed: () => store.addSet(exIndex, profile.id), child: const Text('+ Set')),
          const Spacer(),
          if (per.sets.length > 1)
            TextButton(onPressed: () => store.removeSet(exIndex, profile.id), child: const Text('− Set')),
        ]),
      ]),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton(
      {required this.label,
      required this.sub,
      required this.selected,
      required this.highlight,
      required this.onTap});
  final String label;
  final String sub;
  final bool selected;
  final bool highlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = selected ? cs.surface : cs.onSurface;
    return Material(
      color: selected ? cs.onSurface : cs.surfaceContainerHighest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
            color: selected ? cs.onSurface : (highlight ? kAccentColor : Colors.transparent),
            width: 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          child: Column(children: [
            Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: fg)),
            Text(sub,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: fg.withAlpha(190))),
          ]),
        ),
      ),
    );
  }
}

class _SetRow extends StatelessWidget {
  const _SetRow({
    required this.index,
    required this.set,
    required this.placeholder,
    required this.unit,
    required this.equipment,
    required this.onWeight,
    required this.onReps,
    required this.onToggle,
  });
  final int index;
  final SetEntry set;
  final SetEntry? placeholder;
  final String unit;
  final String? equipment;
  final ValueChanged<double?> onWeight;
  final ValueChanged<int?> onReps;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    const green = kGood;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(children: [
        SizedBox(
          width: 24,
          child: Text('${index + 1}',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w800, color: Theme.of(context).hintColor)),
        ),
        const SizedBox(width: 6),
        if (!isBodyweight(equipment)) ...[
          Expanded(
            child: NumField(
              value: set.weight,
              hint: placeholder != null
                  ? fmtNum(placeholder!.weight)
                  : switch (equipment) {
                      kWeighted => '+$unit',
                      kAssisted => '−$unit',
                      kDumbbell => '$unit each',
                      _ => unit,
                    },
              decimal: true,
              done: set.done,
              onChanged: (v) => onWeight(v),
            ),
          ),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Text('×')),
        ] else
          const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Text('BW ×', style: TextStyle(fontWeight: FontWeight.w800))),
        Expanded(
          child: NumField(
            value: set.reps?.toDouble(),
            hint: placeholder?.reps?.toString() ?? 'reps',
            decimal: false,
            done: set.done,
            onChanged: (v) => onReps(v?.round()),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 52,
          height: 48,
          child: IconButton.filled(
            style: IconButton.styleFrom(
              backgroundColor: set.done ? green : Theme.of(context).colorScheme.surfaceContainerHighest,
              foregroundColor: set.done ? Colors.white : Theme.of(context).hintColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            tooltip: 'Set done',
            onPressed: onToggle,
            icon: const Icon(Icons.check),
          ),
        ),
      ]),
    );
  }
}

/// Numeric text field that keeps its own controller and only overwrites the
/// text when the stored number changes from outside (e.g. "Advance" tapped).
class NumField extends StatefulWidget {
  const NumField({
    super.key,
    required this.value,
    required this.hint,
    required this.decimal,
    required this.onChanged,
    this.done = false,
  });
  final double? value;
  final String hint;
  final bool decimal;
  final bool done;
  final ValueChanged<double?> onChanged;

  @override
  State<NumField> createState() => _NumFieldState();
}

class _NumFieldState extends State<NumField> {
  late final TextEditingController _c =
      TextEditingController(text: fmtNum(widget.value));

  double? _parse(String s) => double.tryParse(s.replaceAll(',', '.'));

  @override
  void didUpdateWidget(covariant NumField old) {
    super.didUpdateWidget(old);
    if (_parse(_c.text) != widget.value) {
      _c.text = fmtNum(widget.value);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _c,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      keyboardType: TextInputType.numberWithOptions(decimal: widget.decimal),
      inputFormatters: [
        FilteringTextInputFormatter.allow(
            widget.decimal ? RegExp(r'[0-9.,]') : RegExp(r'[0-9]')),
      ],
      decoration: InputDecoration(
        hintText: widget.hint,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
              color: widget.done ? kGood : Theme.of(context).dividerColor,
              width: widget.done ? 2 : 1),
        ),
      ),
      onChanged: (s) => widget.onChanged(s.trim().isEmpty ? null : _parse(s)),
    );
  }
}
