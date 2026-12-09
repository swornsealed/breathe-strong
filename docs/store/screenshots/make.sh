#!/bin/sh
# Remakes the store screenshots from the real app with sample data.
#   sh docs/store/screenshots/make.sh
# The two recorder screens (raw/night.png and raw/trend.png) come from store_shots_test.dart, which needs a
# recorded night; see the note at the top of that file. The rest are made here.
set -e
cd "$(dirname "$0")/../../.."
node docs/store/screenshots/web-shots.js
python3 docs/store/screenshots/frame.py
