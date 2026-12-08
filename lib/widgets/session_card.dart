import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../logic/overload.dart';
import '../models/models.dart';
import 'common.dart';

/// Expandable summary of a logged session.
class SessionCard extends StatelessWidget {
  const SessionCard({super.key, required this.session, this.allowDelete = false});
  final Session session;
  final bool allowDelete;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final s = session;
    final t = store.template(s.templateId);
    final people = s.profileIds.map(store.profile).whereType<Profile>().toList();
    final mins = s.durationSec ~/ 60;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        leading: Dot(Color(t?.color ?? 0xFF888888), size: 12),
        title: Row(children: [
          Flexible(
              child: Text(s.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700))),
          const SizedBox(width: 6),
          if (s.sample) const Tag('Sample'),
        ]),
        subtitle: Text(
            '${shortDate(s.date)} · ${people.map((p) => p.name).join(' + ')}'
            '${mins > 0 ? ' · $mins min' : ''}'),
        trailing: Tag(s.isDuo ? 'Duo' : 'Solo'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final p in people) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: Row(children: [
                Dot(Color(p.color)),
                const SizedBox(width: 6),
                Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
            for (final e in s.logs[p.id] ?? const <ExerciseLog>[])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
                  Expanded(child: Text(e.lift)),
                  Text(formatSets(e.sets.where((x) => x.done).toList(), store.unit, equipment: e.equipment),
                      style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
                ]),
              ),
          ],
          if (allowDelete)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete session'),
                onPressed: () async {
                  if (await confirm(context,
                      'Delete this session? Its sets leave everyone\'s history.', 'Delete')) {
                    store.deleteSession(s.id);
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}
