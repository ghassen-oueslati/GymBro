# GymBro

<img src="assets/logo.png" alt="GymBro logo" width="96">

A Flutter gym log that coaches progressive overload.

- **Exercise library**: create exercises with a muscle group, a description and the equipment you do them on (barbell, dumbbell, machine/cable, bodyweight, weighted, assisted). Each equipment keeps its own weight and progress. Workouts are built by picking from the library, or by creating a new exercise on the spot. Find it under **Workouts, Exercises**.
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

## Install the APK on another phone (Android)

1. **Build the APK** on your computer:

   ```bash
   flutter build apk --release
   ```

   The file is `build/app/outputs/flutter-apk/app-release.apk` (about 50 MB).
   For a smaller file for one phone, use `flutter build apk --release --split-per-abi`. Most modern phones need `app-arm64-v8a-release.apk`.

2. **Send it to the phone**: USB cable, Google Drive, Telegram "Saved messages", email, or `adb`.

   With a cable and USB debugging on, `adb install -r build/app/outputs/flutter-apk/app-release.apk` installs it directly and you can skip steps 3 and 4.

3. **Allow installs from that source** on the phone. Open the APK from your file manager or Drive. When Android asks, tap **Settings** and turn on **Allow from this source** for that app (Files, Drive, Chrome...). On older Android versions this is **Settings, Security, Install unknown apps**.

4. **Install** it. If Play Protect warns about an unrecognised app, tap **More details**, then **Install anyway**. The APK is signed with a debug key, which is fine for personal use.

5. **Open GymBro** and allow **Physical activity** when asked, or the step counter will stay at 0.

Updating later: build a new APK and install it over the old one. Your data is kept as long as it is signed with the same key, so build on the same computer. Uninstalling the app deletes the data.

Notes:

- The release build is signed with the debug key. For the Play Store you need your own keystore (`flutter.dev/to/android-deploy`).
- iOS cannot sideload a file like this. Use Xcode on a Mac (`flutter run --release` with the phone plugged in) or TestFlight.

## How weight is logged

| Equipment | The number you type is |
|---|---|
| Barbell | total plates on the bar |
| Dumbbell | the weight of each dumbbell |
| Machine / Cable | the stack pin or plates loaded |
| Bodyweight | nothing, reps only. Reps keep climbing past the range |
| Weighted | the added weight (belt, vest or plate), not your body weight |
| Assisted | the assistance (assist machine or band). **Less is harder**: when you top the rep range the app takes weight OFF |

The same exercise on two kinds of equipment is two separate lifts, for example "Bench press (Barbell)" and "Bench press (Dumbbell)", with their own history, plateau alerts and charts.

## Appearance

Light and dark themes follow the logo: lime on near-black. Switch in **People, Training, Appearance** (Auto follows the phone, or pick Light or Dark).

## Test

```bash
flutter analyze
flutter test
```

See `CLAUDE.md` for architecture and the backlog.
