import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../data/defaults.dart';
import '../logic/steps_logic.dart';
import '../models/models.dart';
import '../services/step_service.dart';

const kAccentColor = Color(kAccent);
const kGood = Color(0xFF0F8F79);

class Dot extends StatelessWidget {
  const Dot(this.color, {super.key, this.size = 10, this.ring = false});
  final Color color;
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: ring ? null : color,
          border: ring ? Border.all(color: color, width: 2) : null,
        ),
      );
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color, this.onColor});
  final String text;
  final Color? color;
  final Color? onColor;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color ?? cs.secondaryContainer,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: onColor ?? cs.onSecondaryContainer)),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 24, 0, 12),
        child: Row(children: [
          Expanded(
              child: Text(text,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.3))),
          if (trailing != null) trailing!,
        ]),
      );
}

class EmptyBox extends StatelessWidget {
  const EmptyBox(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Theme.of(context).dividerColor, width: 1.5),
        ),
        child: Text(text,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).hintColor)),
      );
}

/// Choice chips for picking a profile (optionally "Everyone" = null).
class ProfileChips extends StatelessWidget {
  const ProfileChips(
      {super.key,
      required this.selected,
      required this.onSelected,
      this.allowAll = false});

  final String? selected;
  final ValueChanged<String?> onSelected;
  final bool allowAll;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return Wrap(spacing: 8, runSpacing: 8, children: [
      if (allowAll)
        ChoiceChip(
            label: const Text('Everyone'),
            selected: selected == null,
            onSelected: (_) => onSelected(null)),
      for (final p in store.data.profiles)
        ChoiceChip(
          avatar: Dot(Color(p.color)),
          label: Text(p.name),
          selected: selected == p.id,
          onSelected: (_) => onSelected(p.id),
        ),
    ]);
  }
}

Future<bool> confirm(BuildContext context, String message, String yes) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(c, true),
            child: Text(yes)),
      ],
    ),
  );
  return r ?? false;
}

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];
const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String monthTitle(int y, int m) => '${_months[m - 1]} $y';
String shortDate(String day) {
  final d = parseDay(day);
  return '${_wd[d.weekday - 1]} ${d.day} ${_months[d.month - 1].substring(0, 3)}';
}

/// Dialog to type a day's step count. Returns null on cancel.
Future<int?> editStepsDialog(BuildContext context, String title, int current) {
  final c = TextEditingController(text: current > 0 ? '$current' : '');
  return showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(labelText: 'Steps'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(c.text) ?? 0),
            child: const Text('Save')),
      ],
    ),
  );
}

/// Today's (or any day's) steps with goal bar.
class StepsCard extends StatelessWidget {
  const StepsCard({super.key, required this.profileId, required this.day, this.dense = false});
  final String profileId;
  final String day;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final p = store.profile(profileId);
    final steps = store.stepsOn(profileId, day);
    final goal = store.settings.stepGoal;
    final pct = goal <= 0 ? 0.0 : (steps / goal).clamp(0.0, 1.0);
    final isPhone = profileId == store.stepProfileId && day == todayKey();
    String? status;
    if (isPhone) {
      status = switch (store.stepStatus) {
        StepStatus.running => 'Counting on this phone',
        StepStatus.denied => 'Permission needed to count steps',
        StepStatus.unavailable => 'No step sensor on this device',
        _ => 'Starting step counter…',
      };
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.directions_walk_rounded),
            const SizedBox(width: 6),
            Expanded(
                child: Text('${p?.name ?? ''} · steps',
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            if (steps >= goal && goal > 0)
              const Tag('Goal hit', color: kGood, onColor: Colors.white),
            IconButton(
              tooltip: 'Edit steps',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final v = await editStepsDialog(
                    context, '${p?.name ?? ''} · ${shortDate(day)}', steps);
                if (v != null) store.setSteps(profileId, day, v);
              },
            ),
          ]),
          Text('$steps',
              style: TextStyle(
                  fontSize: dense ? 22 : 34, fontWeight: FontWeight.w800, height: 1, fontFeatures: const [FontFeature.tabularFigures()])),
          Text('of $goal (${compactSteps(goal)}) goal',
              style: TextStyle(color: Theme.of(context).hintColor)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
                value: pct,
                minHeight: 12,
                color: steps >= goal ? kGood : Theme.of(context).colorScheme.primary),
          ),
          if (status != null) ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                  child: Text(status,
                      style: TextStyle(fontSize: 13, color: Theme.of(context).hintColor))),
              if (store.stepStatus == StepStatus.denied)
                TextButton(
                    onPressed: store.startStepTracking, child: const Text('Allow')),
            ]),
          ],
        ]),
      ),
    );
  }
}
