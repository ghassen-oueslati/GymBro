import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../logic/overload.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import '../widgets/session_card.dart';
import 'session_screen.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.onOpenCalendar});
  final VoidCallback onOpenCalendar;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final today = todayKey();
    final planned = store
        .plansOn(today)
        .map((p) => store.template(p.templateId)?.name)
        .whereType<String>()
        .toList();
    final stalls = store.stalledLifts();
    final recent = store.sessionsNewestFirst.take(3).toList();
    final band = Theme.of(context).appBarTheme.backgroundColor;

    return ListView(padding: EdgeInsets.zero, children: [
      Container(
        color: band,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (store.active != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
              decoration: BoxDecoration(
                  color: kAccentColor, borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                Expanded(
                    child: Text('${store.active!.name} in progress',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700))),
                FilledButton.tonal(
                    onPressed: () => openSession(context),
                    child: const Text('Resume')),
              ]),
            ),
          Text(
            planned.isEmpty
                ? shortDate(today)
                : '${shortDate(today)} · Planned: ${planned.join(', ')}',
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth > 560 ? 3 : 2;
            final w = (c.maxWidth - 12 * (cols - 1)) / cols;
            return Wrap(spacing: 12, runSpacing: 12, children: [
              for (final t in store.data.templates)
                SizedBox(
                  width: w,
                  child: _Plate(
                    title: t.name,
                    subtitle:
                        '${t.exercises.length} exercises · ${store.lastDoneLabel(t.id)}',
                    color: Color(t.color),
                    onTap: () => pickPeopleAndStart(context, t.id),
                  ),
                ),
              SizedBox(
                width: w,
                child: _Plate(
                  title: 'Empty workout',
                  subtitle: 'Add exercises as you go',
                  color: Colors.blueGrey.shade200,
                  onTap: () => pickPeopleAndStart(context, null),
                ),
              ),
            ]);
          }),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          StepsCard(profileId: store.stepProfileId, day: today),
          SectionTitle('Time to progress',
              trailing: Text('${store.settings.stallThreshold}+ flat sessions',
                  style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13))),
          if (stalls.isEmpty)
            const EmptyBox('No stalls. Everyone is climbing.')
          else
            for (final s in stalls)
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: kAccentColor, width: 1.5),
                ),
                child: ListTile(
                  leading: Dot(Color(s.profile.color), size: 12),
                  title: Text('${s.profile.name} · ${s.exercise}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                      '${formatSets(s.last.sets, store.unit)} — no gain for ${s.stall} sessions. '
                      'Add a rep or ${store.unit} next time.'),
                ),
              ),
          SectionTitle('Recent',
              trailing: TextButton(
                  onPressed: onOpenCalendar, child: const Text('Calendar'))),
          if (recent.isEmpty)
            const EmptyBox('No workouts logged yet. Tap a workout above to start.')
          else
            for (final s in recent) SessionCard(session: s),
        ]),
      ),
    ]);
  }
}

class _Plate extends StatelessWidget {
  const _Plate(
      {required this.title,
      required this.subtitle,
      required this.color,
      required this.onTap});
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 3,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 116,
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: color, width: 8)),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF11162A),
                      height: 1.05)),
              Text(subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF5A6379))),
            ],
          ),
        ),
      ),
    );
  }
}
