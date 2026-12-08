import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../logic/overload.dart';
import '../logic/steps_logic.dart';
import '../models/models.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  String? _pid;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final pid = (_pid != null && store.profile(_pid!) != null) ? _pid! : store.data.profiles.first.id;
    final p = store.profile(pid)!;
    final now = DateTime.now();
    final last30 = List.generate(
        30, (i) => store.stepsOn(pid, dayKey(DateTime(now.year, now.month, now.day - 29 + i))));
    final logged = last30.where((n) => n > 0).toList();
    final avg = logged.isEmpty ? 0 : logged.fold<int>(0, (a, b) => a + b) ~/ logged.length;
    final names = store.exercisesFor(pid);
    final n = store.settings.stallThreshold;

    return ListView(padding: const EdgeInsets.all(16), children: [
      ProfileChips(selected: pid, onSelected: (v) => setState(() => _pid = v)),
      SectionTitle('Steps · last 30 days',
          trailing: Text('avg ${compactSteps(avg)}/day',
              style: TextStyle(color: Theme.of(context).hintColor))),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            StepBars(values: last30, goal: store.settings.stepGoal),
            const SizedBox(height: 6),
            Text('Dashed line: ${store.settings.stepGoal} goal',
                style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12)),
          ]),
        ),
      ),
      const SectionTitle('Lifts'),
      if (names.isEmpty) EmptyBox('No lifts logged for ${p.name} yet.'),
      for (final name in names)
        Builder(builder: (context) {
          final h = history(store.data.sessions, pid, name);
          final last = h.last;
          final k = stallCount(h);
          final low0 = lowerIsBetter(last.equipment);
          final t = topWeight(last.sets, lowest: low0);
          final atTop = last.sets.where((s) => (s.weight ?? 0) == t).length;
          final Widget status = h.length < 2
              ? const Tag('New')
              : k >= n
                  ? Tag('Plateau $k', color: kAccentColor, onColor: Colors.white)
                  : k == 1
                      ? const Tag('PR last time', color: kGood, onColor: Colors.white)
                      : Tag('Holding $k');
          return Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => LiftDetail(profileId: pid, exercise: name))),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                          '${t > 0 ? '${last.equipment == kWeighted ? '+' : low0 ? '−' : ''}${fmtNum(t)} ${store.unit}${low0 ? ' assist' : ''} × ${atTop == 0 ? 0 : repsAtTop(last.sets, lowest: low0) ~/ atTop}' : (low0 ? 'Unassisted × ${bestReps(last.sets)}' : 'BW × ${bestReps(last.sets)}')}'
                          ' · ${h.length} sessions',
                          style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13)),
                      const SizedBox(height: 4),
                      status,
                    ]),
                  ),
                  SizedBox(
                      width: 92,
                      child: LineChart(
                          values: h.map((e) => chartValue(e.sets, e.equipment)).toList(), height: 36, minimal: true)),
                ]),
              ),
            ),
          );
        }),
    ]);
  }
}

class LiftDetail extends StatelessWidget {
  const LiftDetail({super.key, required this.profileId, required this.exercise});
  final String profileId;
  final String exercise;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final h = history(store.data.sessions, profileId, exercise);
    final p = store.profile(profileId);
    if (h.isEmpty || p == null) {
      return Scaffold(appBar: AppBar(title: Text(exercise)), body: const SizedBox());
    }
    final last = h.last;
    final eq = last.equipment;
    final low = lowerIsBetter(eq);
    final vals = h.map((e) => chartValue(e.sets, eq)).toList();
    final best = low ? vals.reduce((a, b) => a < b ? a : b) : vals.reduce((a, b) => a > b ? a : b);
    final k = stallCount(h);
    final unit = store.unit;
    Widget stat(String v, String l) => Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(child: Text(v, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                Text(l, style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
              ]),
            ),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(exercise)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Dot(Color(p.color)),
          const SizedBox(width: 6),
          Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        Text.rich(TextSpan(children: [
          TextSpan(
              text: '${fmtNum(chartValue(last.sets, eq).round())} ',
              style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800)),
          TextSpan(
              text: '${isBodyweight(eq) ? '' : '$unit '}${chartTitle(eq)}',
              style: const TextStyle(fontSize: 18)),
        ])),
        const SizedBox(height: 8),
        Row(children: [
          stat(isBodyweight(eq) ? '${best.round()} reps' : '${fmtNum(low ? best : best.round())} $unit', low ? 'Least assistance' : isBodyweight(eq) ? 'Best set' : 'Best est. 1RM'),
          stat(isBodyweight(eq) ? '${repsAtTop(last.sets)} reps' : '${fmtNum(topWeight(last.sets, lowest: low))} $unit', low ? 'Last assistance' : isBodyweight(eq) ? 'Last total reps' : 'Last top weight'),
          stat(k >= store.settings.stallThreshold ? 'Plateau' : k == 1 ? 'PR' : 'Hold $k', 'Status'),
        ]),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: LineChart(
              values: vals,
              labels: h.map((e) {
                final d = parseDay(e.date);
                return '${d.day}/${d.month}';
              }).toList(),
              height: 220,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(children: [
            for (final e in h.reversed)
              ListTile(
                dense: true,
                title: Row(children: [
                  Text(shortDate(e.date)),
                  if (e.sample) ...[const SizedBox(width: 6), const Tag('Sample')],
                ]),
                trailing: Text(formatSets(e.sets, unit, equipment: e.equipment)),
              ),
          ]),
        ),
      ]),
    );
  }
}
