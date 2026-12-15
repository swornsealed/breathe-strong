#!/bin/bash
# Builds the watch app for the Forerunner 245 Music.
#   tools/build.sh <folder holding Garmin's Connect IQ SDK> <developer key .der> <output .prg>
# The SDK comes from developer.garmin.com (Connect IQ SDK, Linux zip).
# tools/fr245m-compiler.json is a stand-in for Garmin's own device file, written
# from the published Forerunner 245 Music spec. With a Garmin developer login,
# the SDK Manager downloads the real ones for every watch; use those for a
# store release.
set -e
here="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$HOME/.Garmin/ConnectIQ/Devices/fr245m"
[ -f "$HOME/.Garmin/ConnectIQ/Devices/fr245m/compiler.json" ] || cp "$here/tools/fr245m-compiler.json" "$HOME/.Garmin/ConnectIQ/Devices/fr245m/compiler.json"
java -Xms1g -Dfile.encoding=UTF-8 -jar "$1/bin/monkeybrains.jar" -o "$3" -f "$here/monkey.jungle" -y "$2" -d fr245m -l 0 -r -w
