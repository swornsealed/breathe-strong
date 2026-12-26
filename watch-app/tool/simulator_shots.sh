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

# The largest ordinary Apple Watch the machine has a simulator for.
UDID=$(xcrun simctl list devices available | grep -E "Apple Watch Series [0-9]+ \(4[5-9]mm\)" | tail -1 | grep -oE "[0-9A-F-]{36}")
[ -n "$UDID" ] || { xcrun simctl list devices available; echo "No Apple Watch simulator found"; exit 1; }
xcrun simctl boot "$UDID" || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl install "$UDID" "$APP"

n=1
for screen in start intro hold breathing done offer paused; do
  xcrun simctl terminate "$UDID" com.breathestrong.app.watchkitapp 2>/dev/null || true
  SIMCTL_CHILD_BS_SCREEN="$screen" xcrun simctl launch "$UDID" com.breathestrong.app.watchkitapp
  sleep 6
  xcrun simctl io "$UDID" screenshot "$OUT/$n-$screen.png"
  n=$((n + 1))
done
ls -la "$OUT"
