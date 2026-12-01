#!/usr/bin/env bash
# Installs the recorder smoke test on the running emulator with its permissions
# granted, starts it, and reads the result from the device log.
# Build first:  flutter build apk --debug --target=integration_test/recorder_smoke_test.dart
set -euo pipefail
APK=build/app/outputs/flutter-apk/app-debug.apk
PKG=com.breathestrong.app
ACTIVITY=com.breathestrong.breathe_strong_recorder.MainActivity

adb uninstall "$PKG" >/dev/null 2>&1 || true
# -g grants the microphone and notification permissions, so no dialog blocks the test.
adb install -g "$APK"
adb logcat -c
adb shell am start -n "$PKG/$ACTIVITY"

# The test records for 75 seconds; allow for a slow emulator start.
for i in $(seq 1 60); do
  sleep 5
  LOG=$(adb logcat -d -s flutter:V || true)
  if echo "$LOG" | grep -q -E "All tests passed|Some tests failed|Test failed"; then break; fi
done

echo "----- device log -----"
echo "$LOG" | grep -E "recorder smoke|All tests passed|Some tests failed|Test failed|Expected|Actual|Exception|EXCEPTION" || true
echo "----------------------"
if adb logcat -d | grep -q "FATAL EXCEPTION"; then
  echo "The app crashed:"; adb logcat -d | grep -A 12 "FATAL EXCEPTION" | head -40; exit 1
fi
echo "$LOG" | grep -q "recorder smoke:" || { echo "The recording did not finish."; exit 1; }
echo "$LOG" | grep -q "All tests passed" || { echo "The smoke test did not pass."; exit 1; }
echo "Recorded a short night on the emulator."
