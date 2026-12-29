#!/bin/bash
# Installs version $FROM on a running emulator and presses Update in it.
set -ex
P=com.ingun.compress
mkdir -p shots
shot() { sleep "${2:-2}"; adb exec-out screencap -p > "shots/$1.png"; }
tap() { python3 tool/ci/tap.py "$@" || { shot error; adb logcat -d > shots/full-log.txt; exit 1; }; }
installed() { adb shell dumpsys package $P | sed -n 's/.*versionName=\([0-9.]*\).*/\1/p' | head -1; }
TO=$(curl -sSfL "$RELEASES/latest/download/update.json" | python3 -c 'import json, sys; print(json.load(sys.stdin)["version"])')
[ "$TO" != "$FROM" ]
curl -sSfL -o old.apk "$RELEASES/download/v$FROM/IngUn-Compress.apk"
adb shell settings put global hide_error_dialogs 1
adb install old.apk
[ "$(installed)" = "$FROM" ]
# What the person allows the first time, on a page of the system.
adb shell appops set $P REQUEST_INSTALL_PACKAGES allow
adb shell cmd locale set-app-locales $P --locales th
adb shell am start -W -n $P/.MainActivity; shot 1-offer 20
tap --see "$TO"
tap --last 'อัปเดต'; shot 2-pressed
# Android may ask first, or install at once.
for i in $(seq 60); do
  [ "$(installed)" != "$TO" ] || break
  if [ -z "$asked" ] && adb shell dumpsys activity activities | grep -m1 topResumedActivity | grep -q packageinstaller; then
    shot 3-system-asks; tap --last Update; asked=1
  fi
  sleep 5
done
[ "$(installed)" = "$TO" ]
adb shell am start -W -n $P/.MainActivity; shot 4-after 8
adb shell pidof $P
echo "Updated from $FROM to $TO"
