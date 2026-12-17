#!/bin/bash
# Raw store shots (12 languages x iPhone 6.9" and iPad 13") into store/raw-ios/,
# then App Previews (iPhone 886x1920, iPad 1200x1600) into store/appstore-previews/.
# Apply capture.patch first (see README.md). Takes about 2 hours in all.
set -e
T=$(cd "$(dirname "$0")" && pwd)
P=$(cd "$T/../.." && pwd)
PAIRS="en:en-US hi:hi-IN bn:bn-BD ar:ar pt:pt-BR id:id es:es-419 tr:tr-TR ru:ru-RU de:de-DE it:it-IT vi:vi"
if [ "$1" != "previews" ]; then
  for pair in $PAIRS; do
    lang=${pair%%:*}; loc=${pair#*:}
    python3 "$T/movie_shots.py" "$P" 1290 2796 $lang "$P/store/raw-ios/$loc/iphone"
    python3 "$T/movie_shots.py" "$P" 2064 2752 $lang "$P/store/raw-ios/$loc/ipad"
  done
fi
if [ "$1" != "shots" ]; then
  mkdir -p "$P/store/appstore-previews"
  for pair in $PAIRS; do
    lang=${pair%%:*}; loc=${pair#*:}
    python3 "$T/movie_preview.py" "$P" 886 1920 $lang "$P/store/appstore-previews/${loc}_iphone.mp4"
    python3 "$T/movie_preview.py" "$P" 1200 1600 $lang "$P/store/appstore-previews/${loc}_ipad.mp4"
  done
fi
echo ALL_DONE
