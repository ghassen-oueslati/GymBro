# CLAUDE.md — GymBro (Flutter gym log)

Read this first. It describes what exists, why it is built this way, and what to do next.

## ⚠️ Status: first compile still pending

All code was written in an environment with **no Flutter/Dart SDK** (the SDK download was blocked), so it has **never been compiled, analyzed or tested**. It was reviewed carefully by hand, but expect a few compile errors or lints.

**Your first task, before anything else:**

1. `./tool/setup_platforms.sh` (runs `flutter create .` for android/ios, adds permissions, `pub get`)
2. `flutter pub upgrade --major-versions` if any dependency fails to resolve
3. `flutter analyze` → fix every error and warning
4. `flutter test` → all of `test/` must pass. The tests describe the intended behaviour: fix the code, not the test, unless the test is clearly wrong.
5. Run on a real Android phone and walk through the "Manual QA" list below.
6. Commit the generated `android/` and `ios/` folders.

Then update this Status section.

## Product summary

A personal gym app for the owner and their training partner, on one phone.

- Profiles (people). Default: "Me" and "Partner".
- Workout templates (Push, Pull, Leg day…) with exercises: sets, rep range (min–max), weight increment.
- Sessions are **solo** (1 profile) or **duo** (2+). Each person logs their own sets, history and suggestions.
- **Progressive overload coaching** for every exercise and person (see rules below).
- **Calendar**: logged sessions, planned workouts, daily steps, month step summary.
- **Daily step counter** from the phone's pedometer, attributed to one profile ("This phone counts steps for"). Manual edits for any profile and day.
- Progress: 30-day step bars, plus each lift's estimated-1RM chart and history.
- Sample data generator (tagged `sample`) for demos, removable in one tap.

There is also a web prototype with the same workout features (no steps) published as a Claude artifact. The Flutter app replaces it, and there is no data sync between them.

## Architecture

```
lib/
  main.dart                 bootstrap: AppStore.open() + Provider
  app.dart                  theme, HomeShell (bottom nav, lifecycle flush, starts step tracking)
  models/models.dart        all data classes + JSON (de)serialisation + day-key helpers
  data/
    app_store.dart          ChangeNotifier: the ONLY place state changes; debounced atomic JSON save
    defaults.dart           palette, default profiles/templates
    sample_data.dart        demo history generator
  logic/                    PURE DART, no Flutter imports, unit tested
    overload.dart           history(), stallCount(), suggest(), e1rm, formatting
    steps_logic.dart        applyStepReading() (cumulative counter → daily totals), compactSteps
  services/step_service.dart  pedometer + permission_handler wrapper
  screens/                  today, calendar, workouts (+TemplateEditor), exercises (library list, editor, picker sheet), progress (+LiftDetail), people, session
  widgets/                  common (Dot, Tag, ProfileChips, StepsCard, dialogs), session_card, charts (CustomPainter)
test/                       overload_test, steps_logic_test, store_test
tool/setup_platforms.sh
```

**State**: a single `AppStore` (provider `ChangeNotifier`). Screens `context.watch<AppStore>()` and call mutator methods. Never mutate `store.data` from widgets. Add a method to `AppStore` instead.

**Persistence**: one JSON file `overload_data.json` in the app documents dir. Saves are debounced by 400 ms and atomic (write `.tmp`, then rename). The file is also flushed when the app is paused. A corrupt file is copied aside as `.corrupt-<ts>` and the app starts fresh. `AppData.schemaVersion` = 1. If you change the shape, add a migration in `AppData.fromJson`. This is fine for years of personal data (≈ a few MB). Move to drift/sqlite only if it gets slow.

**Charts** are hand-written `CustomPainter`s (`widgets/charts.dart`), so there is no chart dependency.

**Dependencies**: provider, path_provider, pedometer, permission_handler. Keep the list short.

## Data model (JSON shape)

- `exercises[]` (library) `{id, name, muscle, description, equipment[] 'barbell'|'dumbbell'|'machine'|'bodyweight'|'weighted'|'assisted'}`
- `profiles[]` `{id, name, color(ARGB int from kPalette)}`
- `templates[]` `{id, name, color, exercises[] {id, name, sets, repMin, repMax, inc}}`
- `sessions[]` `{id, date 'YYYY-MM-DD' (local), startedAt ms, templateId?, name, profileIds[], durationSec, sample, logs: {profileId: [ {name, repMin, repMax, inc, choice 'keep'|'advance'|null, sets[] {w, r, done}} ]}}`
- `plans[]` `{id, date, templateId}`
- `active` (in-progress session, survives restarts) `{..., exercises[] {..., per: {profileId: {choice, sets[]}}}}`
- `steps` `{profileId: {date: int}}`, `stepLastRaw`, `stepLastDate`, `sampleStepDays {profileId: [date]}`
- `settings` `{unit 'kg'|'lb', restSeconds, stallThreshold, stepGoal, stepProfileId?}`

Exercise history is matched by **lift name** = name + equipment (`liftName()`, e.g. "Bench press (Barbell)"), trimmed and case-insensitive. Each equipment of an exercise has its own history, so weights never mix (barbell = total plates on the bar, dumbbell = each dumbbell, machine = stack pin or plates, weighted = added weight, assisted = assistance where LESS is better, bodyweight = reps only, weight 0). Older rows with no equipment match by plain name. Workouts and logs keep their own copy of the name, so renaming or deleting a library exercise never rewrites history; renaming does start a fresh history for new sessions. Files saved before the library existed are seeded with the starter library on load (`AppStore.open`, `AppData.libraryVersion`, `mergeStarterLibrary`: adds missing starters and new equipment kinds, never removes or renames).

Day keys are always **local** dates (`dayKey(DateTime)`). Never use `toIso8601String()` or UTC for days.

## Progressive overload rules (`logic/overload.dart`)

Double progression per exercise and person:

- **Advance**: if every set last time reached `repMax`, add `inc` to the top weight and reset all sets to `repMin`. Otherwise add +1 rep to each set, capped at `repMax`.
- **Assisted lifts** run the rule backwards: topping `repMax` on every set *subtracts* `inc` from the assistance (floored at 0), a plateau/improvement means *less* assistance, and the chart plots assistance (falling = progress). At 0 assistance and for **bodyweight** lifts there is no weight to move, so reps keep climbing past `repMax`. PRs use `liftScore()` (e1RM, best reps, or least assistance); all of it keys off the equipment stored on each log.
- **Same as last**: last session's sets, padded or trimmed to the template's set count.
- **Stall count** = sessions since the last improvement, the latest included. Improvement means a heavier top weight, or the same top weight with more total reps at it. A worse day is not an improvement. `stall >= settings.stallThreshold` (default 3) → coral nudge in the session plus a "Time to progress" list on Today. 1 means the last session was a PR.
- **Est. 1RM** = Epley, `w × (1 + r/30)`, best set. Used for the charts and PR detection when a session finishes.
- Ticking ✓ on an empty set fills it with last time's numbers (placeholders).

## Step counter (`logic/steps_logic.dart`, `services/step_service.dart`)

`pedometer` reports a **cumulative** count (on Android, steps since reboot). `applyStepReading` keeps `lastRaw` and adds each delta to *today*:

- First reading ever → baseline only (0 added).
- Raw drops → reboot → the delta is the new raw value.
- Delta > 60 000 → treated as a glitch, rebaseline.

**Known limitation (most important backlog item):** steps are only attributed when the app receives a reading. If the app isn't opened for a day or more, the steps walked in that gap all land on the day it's next opened, and the days in between show 0. iOS behaviour of the plugin's counter also needs verifying on a device.

## Backlog (priority order)

1. **Make it compile and pass tests** (see Status).
2. **Accurate historical steps**: integrate the `health` package (Health Connect on Android, HealthKit on iOS). On launch and resume, query daily step totals for the last ~30 days and write them into `steps[stepProfileId]`. Keep the pedometer as a live fallback when Health isn't available. Don't overwrite days the user edited by hand: add a `manualStepDays` set and respect it.
3. Android background: optionally a periodic WorkManager task to sample the counter around midnight, if Health Connect isn't used.
4. Widget tests for the session flow (start duo → Advance → tick → finish → summary) and the calendar cells.
5. Export/import JSON (share sheet) for backup. Optional cloud sync later.
6. Edit a finished session (currently delete only).
7. Exercise library and rename-with-history (alias names).
8. Notifications: rest timer finished while backgrounded, planned workout reminder.
9. Plate calculator and warm-up sets.

## Conventions

- Business rules go in `lib/logic/` as pure functions with unit tests. Widgets stay thin.
- Every state change goes through an `AppStore` method that ends with `_changed()`.
- Keep colours from `kPalette`. Coral `kAccent` means "push harder" and green `kGood` means goal hit / PR. Don't use them for anything else.
- Material 3. Support light and dark themes. Tap targets ≥ 44 px.
- No new dependency without a reason written in the PR or commit message.
- Before committing: run `flutter analyze` (zero issues) and `flutter test` (all pass).

## Manual QA checklist

- [ ] Fresh install shows Me/Partner and the three templates. The step card asks for permission and then counts.
- [ ] People → Load sample history: Today lists stalled Bench/Deadlift/Back squat, and the calendar shows dots plus step numbers.
- [ ] Start Push day as a duo: both people see their own "Last" line, nudges and Same/Advance values. Advance fills the inputs.
- [ ] Tick a set → rest timer appears. +30s and Skip work.
- [ ] Kill the app mid-session → reopen → the session resumes with entered values.
- [ ] Finish → the summary shows sets, volume, advances and PRs per person. The session appears on the calendar day.
- [ ] Calendar: Everyone/Me/Partner filter changes the dots and the step numbers. Editing steps with the pencil persists.
- [ ] Plan a workout on a future day → a ring appears. Start it today → the plan is cleared.
- [ ] Remove sample: only sample sessions and steps disappear.
