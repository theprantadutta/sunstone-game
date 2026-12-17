#!/bin/bash
# Captures the 8 store screenshots from an Android device in one language.
#   tools/capture_store_shots.sh <adb serial> <out dir> [game lang code]
# e.g. tools/capture_store_shots.sh RR8W901JDRL store/raw/de-DE/phone de
# Needs a debug build installed. The game stages each shot itself
# (files/dev_shots), prints "[shot] <name>" and holds the frame for 3 s;
# this grabs the screen each time, until "[shot] done". Media volume goes to 0.
# Game language codes: hi bn ar pt id es tr ru de it vi (none = English).
# Afterwards, convert non-English shots to JPEG (q90) before committing.
D=$1; OUT=$2; LANG_=$3
mkdir -p "$OUT"
P=com.pranta.sunstone
LOG=$(mktemp)
adb -s $D shell media volume --stream 3 --set 0 >/dev/null 2>&1
adb -s $D shell am force-stop $P
adb -s $D shell run-as $P rm -f files/autopilot files/dev_lang files/dev_start
adb -s $D shell run-as $P touch files/dev_shots
if [ -n "$LANG_" ]; then adb -s $D shell "run-as $P sh -c 'echo $LANG_ > files/dev_lang'"; fi
adb -s $D logcat -c
adb -s $D shell monkey -p $P -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
adb -s $D logcat -s godot:I > "$LOG" &
LP=$!
seen=""; t=0
while [ $t -lt 480 ]; do
  sleep 0.5; t=$((t+1))
  for name in $(grep -o '\[shot\] [a-z0-9_]*' "$LOG" | sed 's/\[shot\] //'); do
    case " $seen " in *" $name "*) continue;; esac
    seen="$seen $name"
    [ "$name" = done ] && break 2
    sleep 0.6; adb -s $D exec-out screencap -p > "$OUT/$name.png"; echo "$D $name"
  done
done
kill $LP 2>/dev/null; rm -f "$LOG"
adb -s $D shell am force-stop $P
adb -s $D shell run-as $P rm -f files/dev_shots files/dev_lang
adb -s $D shell input keyevent KEYCODE_HOME
echo "$D done"
