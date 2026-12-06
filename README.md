# Overload

A Flutter gym log that coaches progressive overload.

- **Workout templates**: Push, Pull and Leg days to start with. Edit sets, rep range and weight increment per exercise.
- **Calendar**: logged workouts (dots), planned workouts (rings) and each day's steps (green when the goal is hit), plus a monthly step summary.
- **Progressive overload**: every exercise shows last time's numbers with **Same as last** and **Advance ↑** buttons. A lift with no gain for N sessions (default 3) gets a nudge.
- **Profiles, solo and duo**: track a partner on the same phone. In a duo workout each exercise has a block for each person with their own history and suggestions.
- **Daily step counter**: the phone's step sensor feeds one profile. Any day can be edited by hand, e.g. for your partner.
- **Progress**: a 30-day step chart, plus each lift's estimated 1RM trend and status.

## Run

```bash
./tool/setup_platforms.sh   # generates android/ and ios/, adds permissions
flutter run
```

Requires Flutter 3.22+ (Dart 3.4+). The step counter needs a real device; emulators usually have no step sensor.

## Test

```bash
flutter analyze
flutter test
```

See `CLAUDE.md` for architecture and the backlog.
