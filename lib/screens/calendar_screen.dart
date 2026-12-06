import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../logic/steps_logic.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import '../widgets/session_card.dart';
import 'session_screen.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  String _selected = todayKey();

  /// null = everyone (steps then show the phone owner's).
  String? _filter;

  void _shift(int m) => setState(() => _month = DateTime(_month.year, _month.month + m));

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final stepPid = _filter ?? store.stepProfileId;
    final goal = store.settings.stepGoal;
    final first = _month;
    final offset = first.weekday - 1; // Monday first
    final start = DateTime(first.year, first.month, 1 - offset);
    final days = List.generate(42, (i) => DateTime(start.year, start.month, start.day + i));
    final today = todayKey();

    // Month step summary for the shown profile.
    final inMonth = days.where((d) => d.month == _month.month).map(dayKey);
    final monthSteps = inMonth.map((k) => store.stepsOn(stepPid, k)).where((n) => n > 0).toList();
    final total = monthSteps.fold<int>(0, (a, b) => a + b);
    final goalDays = monthSteps.where((n) => n >= goal).length;

    final selSessions = store.sessionsOn(_selected, profileId: _filter);
    final selPlans = store.plansOn(_selected);
    final hint = Theme.of(context).hintColor;
    final cs = Theme.of(context).colorScheme;

    return ListView(padding: const EdgeInsets.all(16), children: [
      ProfileChips(selected: _filter, allowAll: true, onSelected: (v) => setState(() => _filter = v)),
      const SizedBox(height: 10),
      Row(children: [
        IconButton.outlined(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
        Expanded(
          child: Text(monthTitle(_month.year, _month.month),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        ),
        IconButton.outlined(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right)),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        for (final w in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
          Expanded(
              child: Text(w,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: hint, fontWeight: FontWeight.w600, fontSize: 12))),
      ]),
      const SizedBox(height: 4),
      GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        childAspectRatio: 0.72,
        children: [
          for (final d in days)
            _DayCell(
              date: d,
              inMonth: d.month == _month.month,
              isToday: dayKey(d) == today,
              isSelected: dayKey(d) == _selected,
              sessionColors: store
                  .sessionsOn(dayKey(d), profileId: _filter)
                  .map((s) => Color(store.template(s.templateId)?.color ?? 0xFF888888))
                  .toList(),
              planColors: store
                  .plansOn(dayKey(d))
                  .map((p) => Color(store.template(p.templateId)?.color ?? 0xFF888888))
                  .toList(),
              steps: store.stepsOn(stepPid, dayKey(d)),
              goal: goal,
              onTap: () => setState(() {
                _selected = dayKey(d);
                if (d.month != _month.month) _month = DateTime(d.year, d.month);
              }),
            ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        'Dot: workout · ring: planned · number: ${store.profile(stepPid)?.name ?? ''}\'s steps '
        '(green = goal hit)',
        style: TextStyle(color: hint, fontSize: 12),
      ),
      const SizedBox(height: 12),
      Card(
        color: cs.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            _Stat(compactSteps(total), 'steps this month'),
            _Stat(monthSteps.isEmpty ? '–' : compactSteps(total ~/ monthSteps.length), 'daily average'),
            _Stat('$goalDays', 'days goal hit'),
          ]),
        ),
      ),
      SectionTitle(shortDate(_selected),
          trailing: FilledButton.tonalIcon(
            icon: const Icon(Icons.add),
            label: const Text('Plan'),
            onPressed: () => _plan(context, store),
          )),
      StepsCard(profileId: stepPid, day: _selected, dense: true),
      for (final p in selPlans)
        if (store.template(p.templateId) case final t?)
          Card(
            child: ListTile(
              leading: Dot(Color(t.color), size: 12, ring: true),
              title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Planned'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (_selected == today)
                  FilledButton(
                      onPressed: () => pickPeopleAndStart(context, t.id),
                      child: const Text('Start')),
                IconButton(
                    tooltip: 'Remove plan',
                    onPressed: () => store.removePlan(p.id),
                    icon: const Icon(Icons.close)),
              ]),
            ),
          ),
      for (final s in selSessions) SessionCard(session: s, allowDelete: true),
      if (selPlans.isEmpty && selSessions.isEmpty)
        const Padding(padding: EdgeInsets.only(top: 4), child: EmptyBox('No workout on this day.')),
    ]);
  }

  Future<void> _plan(BuildContext context, AppStore store) async {
    final id = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('Plan for ${shortDate(_selected)}',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          ),
          for (final t in store.data.templates)
            ListTile(
              leading: Dot(Color(t.color), size: 14),
              title: Text(t.name),
              onTap: () => Navigator.pop(c, t.id),
            ),
        ]),
      ),
    );
    if (id != null) store.addPlan(_selected, id);
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
        ]),
      );
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.inMonth,
    required this.isToday,
    required this.isSelected,
    required this.sessionColors,
    required this.planColors,
    required this.steps,
    required this.goal,
    required this.onTap,
  });

  final DateTime date;
  final bool inMonth;
  final bool isToday;
  final bool isSelected;
  final List<Color> sessionColors;
  final List<Color> planColors;
  final int steps;
  final int goal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = isSelected ? cs.onSurface : cs.surfaceContainerLow;
    final fg = isSelected ? cs.surface : cs.onSurface;
    final hitGoal = goal > 0 && steps >= goal;
    return Opacity(
      opacity: inMonth ? 1 : 0.35,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
              color: isToday ? cs.primary : Theme.of(context).dividerColor,
              width: isToday ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('${date.day}', style: TextStyle(fontWeight: FontWeight.w700, color: fg)),
              Wrap(spacing: 2, runSpacing: 2, alignment: WrapAlignment.center, children: [
                for (final c in sessionColors.take(3)) Dot(c, size: 7),
                for (final c in planColors.take(2)) Dot(c, size: 7, ring: true),
              ]),
              FittedBox(
                child: Text(
                  steps > 0 ? compactSteps(steps) : ' ',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: hitGoal ? (isSelected ? const Color(0xFF3CCFB1) : kGood) : fg.withAlpha(160),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
