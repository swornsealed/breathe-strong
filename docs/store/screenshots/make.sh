#!/bin/sh
# Remakes the store screenshots from the real app with sample data.
#   sh docs/store/screenshots/make.sh
# All six screens are made here, from the app's own Home, Train, Airway routine, Sleep and Progress screens.
set -e
cd "$(dirname "$0")/../../.."
node docs/store/screenshots/web-shots.js
python3 docs/store/screenshots/frame.py
# and the Google Play set
node docs/store/screenshots/web-shots.js play
python3 docs/store/screenshots/frame.py play
