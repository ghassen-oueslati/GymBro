#!/usr/bin/env bash
# Generates the android/ and ios/ folders (not committed yet) and adds the
# step-counter permissions. Safe to re-run.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ ! -d android ] || [ ! -d ios ]; then
  flutter create . --platforms=android,ios --project-name overload_gym --org com.overload
fi

# flutter create adds a counter-app widget test that doesn't match this app.
if [ -f test/widget_test.dart ] && grep -q "MyApp" test/widget_test.dart; then
  rm test/widget_test.dart
fi

# Android: activity recognition permission for the step sensor.
MANIFEST=android/app/src/main/AndroidManifest.xml
if ! grep -q "ACTIVITY_RECOGNITION" "$MANIFEST"; then
  perl -0pi -e 's#<application#<uses-permission android:name="android.permission.ACTIVITY_RECOGNITION"/>\n    <application#' "$MANIFEST"
  echo "Added ACTIVITY_RECOGNITION to $MANIFEST"
fi

# iOS: Motion & Fitness usage string for CMPedometer.
PLIST=ios/Runner/Info.plist
if ! grep -q "NSMotionUsageDescription" "$PLIST"; then
  perl -0pi -e 's#</dict>\s*</plist>#\t<key>NSMotionUsageDescription</key>\n\t<string>Overload counts your daily steps and shows them on the calendar.</string>\n</dict>\n</plist>#' "$PLIST"
  echo "Added NSMotionUsageDescription to $PLIST"
fi

flutter pub get
echo "Done. Run: flutter run"
