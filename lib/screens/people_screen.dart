import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../data/defaults.dart';
import '../services/step_service.dart';
import '../widgets/common.dart';

class PeopleScreen extends StatelessWidget {
  const PeopleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final s = store.settings;
    final hint = Theme.of(context).hintColor;

    Widget numSetting(String label, int value, int minV, void Function(int) on) => ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(label),
          trailing: SizedBox(
            width: 100,
            child: TextFormField(
              key: ValueKey('$label$value'),
              initialValue: '$value',
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onFieldSubmitted: (v) {
                final n = int.tryParse(v);
                if (n != null && n >= minV) on(n);
              },
              onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            ),
          ),
        );

    return ListView(padding: const EdgeInsets.all(16), children: [
      SectionTitle('Profiles',
          trailing: FilledButton.icon(
              onPressed: store.addProfile, icon: const Icon(Icons.person_add), label: const Text('Add'))),
      for (final p in store.data.profiles)
        Card(
          key: ValueKey(p.id),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Row(children: [
                Dot(Color(p.color), size: 16),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    initialValue: p.name,
                    decoration: const InputDecoration(labelText: 'Name'),
                    onChanged: (v) => store.renameProfile(p.id, v),
                  ),
                ),
                IconButton(
                  tooltip: 'Delete profile',
                  onPressed: store.data.profiles.length < 2
                      ? null
                      : () async {
                          if (await confirm(context,
                              'Delete ${p.name}? Their past sets stay in sessions but leave progress.',
                              'Delete')) {
                            store.deleteProfile(p.id);
                          }
                        },
                  icon: const Icon(Icons.delete_outline),
                ),
              ]),
              const SizedBox(height: 10),
              Wrap(spacing: 10, children: [
                for (final c in kPalette)
                  GestureDetector(
                    onTap: () => store.recolorProfile(p.id, c),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: p.color == c ? Theme.of(context).colorScheme.onSurface : Colors.transparent,
                            width: 3),
                      ),
                    ),
                  ),
              ]),
            ]),
          ),
        ),
      const SectionTitle('Steps'),
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('This phone counts steps for'),
              trailing: DropdownButton<String>(
                value: store.stepProfileId,
                onChanged: (v) => store.updateSettings((x) => x.stepProfileId = v),
                items: [
                  for (final p in store.data.profiles)
                    DropdownMenuItem(value: p.id, child: Text(p.name)),
                ],
              ),
            ),
            numSetting('Daily step goal', s.stepGoal, 100, (n) => store.updateSettings((x) => x.stepGoal = n)),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Step counter'),
              subtitle: Text(switch (store.stepStatus) {
                StepStatus.running => 'Running',
                StepStatus.denied => 'Permission denied',
                StepStatus.unavailable => 'No sensor available',
                StepStatus.idle => 'Not started',
              }),
              trailing: store.stepStatus == StepStatus.running
                  ? null
                  : TextButton(onPressed: store.startStepTracking, child: const Text('Start')),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'Other people\'s steps can be typed in from the calendar or Today (pencil icon).',
                style: TextStyle(color: hint, fontSize: 13),
              ),
            ),
          ]),
        ),
      ),
      const SectionTitle('Training'),
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Units'),
              trailing: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'kg', label: Text('kg')),
                  ButtonSegment(value: 'lb', label: Text('lb')),
                ],
                selected: {s.unit},
                onSelectionChanged: (v) => store.updateSettings((x) => x.unit = v.first),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Appearance'),
              trailing: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'system', label: Text('Auto')),
                  ButtonSegment(value: 'light', label: Text('Light')),
                  ButtonSegment(value: 'dark', label: Text('Dark')),
                ],
                selected: {s.themeMode},
                onSelectionChanged: (v) =>
                    store.updateSettings((x) => x.themeMode = v.first),
              ),
            ),
            numSetting('Rest timer (seconds)', s.restSeconds, 10,
                (n) => store.updateSettings((x) => x.restSeconds = n)),
            numSetting('Plateau alert after N sessions without progress', s.stallThreshold, 2,
                (n) => store.updateSettings((x) => x.stallThreshold = n)),
          ]),
        ),
      ),
      const SectionTitle('Try it out'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              'Loads five weeks of made-up Push/Pull/Leg sessions and daily steps for the first two '
              'profiles, tagged Sample. Bench press, Deadlift and Back squat are deliberately stuck '
              'so you can see the overload nudges.',
              style: TextStyle(color: hint, fontSize: 13),
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              OutlinedButton(onPressed: store.loadSample, child: const Text('Load sample history')),
              TextButton(
                  onPressed: store.hasSample ? () => store.clearSample() : null,
                  child: const Text('Remove sample')),
            ]),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text('Everything is stored on this phone only.',
            style: TextStyle(color: hint, fontSize: 12)),
      ),
    ]);
  }
}
