#!/bin/bash
# Uses the app on a running emulator the way a person would, in Thai, and
# saves pictures of it.
set -ex
P=com.ingun.compress
D=/sdcard/Download
mkdir -p shots
shot() { sleep "${2:-2}"; adb exec-out screencap -p > "shots/$1.png"; }
tap() { python3 tool/ci/tap.py "$@" || { shot error; adb logcat -d > shots/full-log.txt; exit 1; }; }
# Back closes the keyboard, but leaves the app when there is none.
typed() { adb shell input text "$1"; sleep 1; if adb shell dumpsys input_method | grep -q mInputShown=true; then adb shell input keyevent BACK; sleep 1; fi; }
adb shell settings put global hide_error_dialogs 1
adb install test.apk
for i in $(seq 30); do adb shell "mkdir -p $D && touch $D/.ready && rm $D/.ready" && break; sleep 2; done
# An ending that Android does not know must survive too.
head -c 300000 /dev/zero | tr '\0' 'a' > sample.ingdata
adb push sample.ingdata $D/sample.ingdata
adb push test/data/locked.ingun $D/locked.ingun
adb shell cmd locale set-app-locales $P --locales th
adb shell am start -W -n $P/.MainActivity; shot 1-start 8
# The first page asks for access to the files, and lists them once it has it.
tap --last 'อนุญาต'; shot 1-allow 4
tap 'Allow access to manage all files'; adb shell input keyevent BACK; shot 1-files 4
tap --see sample.ingdata
tap --hold sample.ingdata; shot 1-chosen
tap sample.ingdata
tap --last 'บีบอัด'
tap 'เพิ่มไฟล์'; shot 2-picker 4
tap sample.ingdata; shot 3-file 4
adb shell input swipe 540 1700 540 500 300; shot 4-options
# The button at the end of the page, not the one in the bar.
tap --last 'บีบอัด' || true
shot 5-after 4
if ! adb shell ls "'$D/IngUn Compress'" | grep -q sample.zip; then
  adb shell uiautomator dump /sdcard/ui.xml; adb pull /sdcard/ui.xml shots/ui.xml
  # Both hold the same word, so take the one above the bar.
  python3 - <<'PY'
import re, subprocess
s = open('shots/ui.xml').read()
spots = [[int(x) for x in b] for t, *b in re.findall(r'content-desc="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', s) if t.strip() == 'บีบอัด']
x1, y1, x2, y2 = max(spots, key=lambda b: b[2] - b[0])
subprocess.run(['adb', 'shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2)], check=True)
PY
  shot 5-after 5
fi
adb pull "$D/IngUn Compress/sample.zip" got.zip
unzip -p got.zip sample.ingdata | cmp - sample.ingdata
# A locked file: wrong password first.
tap 'เปิดไฟล์'; tap 'เลือกไฟล์'; shot 6-picker 4
tap locked.ingun; shot 7-locked 4; tap --see locked.ingun
tap --field; typed wrong
tap 'แตกไฟล์'; sleep 5; tap --see 'รหัสผ่านไม่ถูกต้อง'; shot 8-wrong
tap --field; for i in $(seq 8); do adb shell input keyevent DEL; done
typed open-sesame
tap 'แตกไฟล์'; sleep 6; shot 9-open
adb shell ls -R "'$D/IngUn Compress'" | tee shots/list.txt
grep -q hello.txt shots/list.txt
# With IngUn Explorer beside it, the next result opens there.
curl -sSfL --retry 3 -o explorer.apk https://github.com/erkawit/ingun-explorer/releases/latest/download/IngUn-Explorer.apk
adb install explorer.apk
adb shell appops set com.ingun.explorer MANAGE_EXTERNAL_STORAGE allow
adb shell pm grant com.ingun.explorer android.permission.POST_NOTIFICATIONS || true
tap 'ทำรายการใหม่'; tap 'เลือกไฟล์'; sleep 4; tap locked.ingun; sleep 4
tap --field; typed open-sesame
tap 'แตกไฟล์'; sleep 6; shot 9-explorer-button
tap 'เปิดใน IngUn Explorer'; shot 9-explorer 10
adb shell dumpsys activity activities | grep -m1 topResumedActivity | grep com.ingun.explorer
tap --see hello.txt
# The system's picker shows recent files first, and android_tour.sh needs room for its own there.
adb shell ls -R "'$D/IngUn Compress'"
adb shell "rm -r '$D/IngUn Compress/locked'*"
adb shell am start -n $P/.MainActivity; sleep 3
# The same into a folder of choice, first by the app's own list and then, without access to all files, by the system's.
opens() { tap 'เลือกไฟล์'; sleep 3; tap locked.ingun; sleep 4; adb shell input swipe 540 1700 540 900 300; tap 'เลือกโฟลเดอร์'; sleep 3; }
takes() { shot "9-$1-chosen"; tap --see "$1"; tap --field; typed open-sesame; tap 'แตกไฟล์'; sleep 6; shot "9-$1-done"; tap --see 'เสร็จแล้ว'; adb shell ls -R "$D/$1" | grep hello.txt; }
adb shell mkdir -p $D/BoxA $D/BoxB
adb shell input swipe 540 1700 540 500 300; tap 'ทำรายการใหม่'
opens; shot 9-folders; tap BoxA; tap 'ใช้โฟลเดอร์นี้'; takes BoxA
adb shell appops set --uid $P MANAGE_EXTERNAL_STORAGE deny; adb shell am force-stop $P
adb shell am start -W -n $P/.MainActivity; sleep 6
tap --last 'เปิดไฟล์'
opens; shot 9-system
python3 tool/ci/tap.py BoxB || { tap Download; tap BoxB; }
tap 'USE THIS FOLDER'; shot 9-system-asks; python3 tool/ci/tap.py --last ALLOW || tap --last Allow; sleep 2; takes BoxB
adb shell appops set --uid $P MANAGE_EXTERNAL_STORAGE allow; adb shell am force-stop $P
# The system's list opens where it was last, and what follows expects Downloads.
for x in com.google.android.documentsui com.android.documentsui; do adb shell pm clear $x || true; done
adb shell rm -r $D/BoxA $D/BoxB
adb shell am start -W -n $P/.MainActivity; sleep 6
tap 'กุญแจ'; shot 10-keys
tap --last 'ตั้งค่า'; shot 12-settings; adb shell input swipe 540 1700 540 400 300; shot 13-settings-end
adb shell cmd uimode night yes; tap 'ลดขนาดรูป'; shot 11-dark 3
adb logcat -d -s flutter:V AndroidRuntime:E > shots/log.txt
# The tool that reads the screen crashes at times too, under a process of its own.
grep -A 3 FATAL shots/log.txt || true
! grep -E "Process: $P\b|Unhandled Exception|EXCEPTION CAUGHT" shots/log.txt
