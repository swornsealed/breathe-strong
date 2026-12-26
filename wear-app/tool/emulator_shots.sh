#!/usr/bin/env bash
# Installs the watch app on the running Wear OS emulator, taps through an airway session and a breathing session,
# and saves a screenshot of each screen to wear-shots/. Run from the repository root.
set -euo pipefail

OUT=wear-shots
mkdir -p "$OUT"
adb install -r wear-app/app/build/outputs/apk/debug/app-debug.apk

# A Wear OS emulator shows "Starting..." for a while after it reports that it has booted. Keep opening the app
# until it is the window in front.
focused() { adb shell dumpsys window | grep -E "mCurrentFocus|mFocusedApp" | grep -q "com.breathestrong.wear.MainActivity"; }
for i in $(seq 1 40); do
  adb shell am start -W -n com.breathestrong.app/com.breathestrong.wear.MainActivity > /dev/null || true
  sleep 6
  if focused; then break; fi
  echo "waiting for the watch to finish starting ($i)"
done
focused
# The emulator's own "Starting..." banner can stay over the app for minutes. Look at the screen itself: carry on
# only once the blue Breathing button can be seen where the start screen draws it.
seen() {
  adb exec-out screencap > /tmp/wear-screen.raw
  python3 - <<'PY'
import struct, sys
d = open('/tmp/wear-screen.raw', 'rb').read()
w, h = struct.unpack('<II', d[:8])
head = len(d) - w * h * 4          # 12 or 16 bytes, by Android version
o = head + (int(h * 0.395) * w + int(w * 0.30)) * 4
r, g, b = d[o], d[o + 1], d[o + 2]
sys.exit(0 if r < 110 and 90 < g < 170 and b > 190 else 1)
PY
}
for i in $(seq 1 40); do
  if focused && seen; then break; fi
  echo "waiting for the start screen to show ($i)"
  sleep 10
  focused || adb shell am start -W -n com.breathestrong.app/com.breathestrong.wear.MainActivity > /dev/null || true
done
focused
seen
adb shell am force-stop com.breathestrong.app
adb shell am start -W -n com.breathestrong.app/com.breathestrong.wear.MainActivity > /dev/null
sleep 6
focused

# The screen's size, so taps land in the same place on any watch.
SIZE=$(adb shell wm size | tail -1 | sed 's/.*: //' | tr -d '\r')
W=${SIZE%x*}
H=${SIZE#*x}
tap() { adb shell input tap $((W * $1 / 100)) $((H * $2 / 100)); sleep 1; }
shot() { adb exec-out screencap -p > "$OUT/$1.png"; }

shot 1-start
tap 50 58            # Airway
shot 2-next-exercise
tap 50 74            # Start
sleep 1
shot 3-hold
sleep 4
shot 4-rest
tap 36 78            # Pause
shot 5-paused
tap 50 72            # End
tap 50 36            # Breathing
tap 50 50
tap 50 50
shot 6-breathing
adb shell input keyevent KEYCODE_BACK   # leaves the session for the start screen
sleep 1
tap 67 79            # Link
shot 7-link-code

# The app must still be the one on screen: it did not crash along the way.
focused
ls -la "$OUT"
