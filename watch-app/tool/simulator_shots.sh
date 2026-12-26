#!/usr/bin/env bash
# Builds the watch app for the simulator, opens each screen in turn and saves a screenshot to watch-shots/.
# Run from watch-app/ on a Mac with Xcode and XcodeGen.
set -euo pipefail

OUT="${1:-watch-shots}"
mkdir -p "$OUT"
xcodegen generate
xcodebuild -project BreatheStrongWatch.xcodeproj -scheme BreatheStrongWatch -configuration Debug \
  -sdk watchsimulator -derivedDataPath build CODE_SIGNING_ALLOWED=NO build | tail -40

APP=$(find build/Build/Products -maxdepth 2 -name "Breathe Strong.app" | head -1)
[ -d "$APP" ] || { echo "The watch app was not built"; exit 1; }

# One simulator of each size the machine has, smallest to largest: every screen must fit on all of them.
SIZES=$(xcrun simctl list devices available | grep -oE "\((3[89]|4[0-9])mm\)" | tr -d '()' | sort -u)
[ -n "$SIZES" ] || { xcrun simctl list devices available; echo "No Apple Watch simulator found"; exit 1; }
for size in $SIZES; do
  LINE=$(xcrun simctl list devices available | grep "($size)" | tail -1)
  UDID=$(echo "$LINE" | grep -oE "[0-9A-F-]{36}")
  echo "== $size: $LINE"
  xcrun simctl boot "$UDID" || true
  xcrun simctl bootstatus "$UDID" -b
  xcrun simctl install "$UDID" "$APP"
  mkdir -p "$OUT/$size"
  n=1
  for screen in start intro hold breathing done offer paused; do
    xcrun simctl terminate "$UDID" com.breathestrong.app.watchkitapp 2>/dev/null || true
    SIMCTL_CHILD_BS_SCREEN="$screen" xcrun simctl launch "$UDID" com.breathestrong.app.watchkitapp
    sleep 6
    xcrun simctl io "$UDID" screenshot "$OUT/$size/$n-$screen.png"
    n=$((n + 1))
  done
  xcrun simctl shutdown "$UDID" || true
done
ls -R "$OUT"
