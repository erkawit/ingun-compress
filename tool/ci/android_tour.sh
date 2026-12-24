#!/bin/bash
# Pictures of every page for the manual, light and dark. Runs after android_smoke.sh.
set -x
P=com.ingun.compress
D=/sdcard/Download
shot() { sleep "${2:-2}"; adb exec-out screencap -p > "shots/tour-$1.png"; }
tap() { python3 tool/ci/tap.py "$@" || { shot "error-$RANDOM"; return 1; }; }
typed() { adb shell input text "$1"; sleep 1; if adb shell dumpsys input_method | grep -q mInputShown=true; then adb shell input keyevent BACK; sleep 1; fi; }
python3 - <<'PY'
import zipfile
with zipfile.ZipFile('trip.zip', 'w', zipfile.ZIP_DEFLATED) as z:
    z.writestr('งบประมาณ 2570.csv', 'รายการ,บาท\n' * 90000)
    z.writestr('รายงานประชุม.docx', 'รายงาน ' * 30000)
    z.write('design/logo.png', 'รูปทริป/IMG_1.png')
PY
adb push trip.zip "$D/งานเดือนธันวาคม.zip"
for i in 1 2 3; do adb push design/logo.png "$D/IMG_$i.png"; done
adb push test/data/friend.ingunpub "$D/friend.ingunpub"
adb shell "content call --uri content://media --method scan_volume --arg external_primary" || true
adb shell cmd uimode night no
adb shell am force-stop $P; adb shell am start -W -n $P/.MainActivity; sleep 5
tap 'กุญแจ'; tap 'สร้างกุญแจ'; sleep 2
tap --field 1; typed Prae; tap --field 2; typed demo-password-1; tap --field 3; typed demo-password-1
shot key-create
tap --last 'สร้าง'; sleep 6
tap --last 'เพิ่มจากไฟล์'; sleep 3; tap friend.ingunpub; sleep 3; shot key-add; tap --last 'เพิ่ม'; sleep 5
tap --last 'บีบอัด'; tap 'เพิ่มไฟล์'; sleep 3; tap 'งานเดือน'; sleep 3
tap 'ส่งให้คนเดียว'; tap --last 'ผู้รับ'; tap --last 'ต้นน้ำ'; shot light-person
tap --last 'ลดขนาดรูป'; tap 'เพิ่มรูป'; sleep 3; tap IMG_1; sleep 3
tap --last 'เปิดไฟล์'; tap 'เลือกไฟล์'; sleep 3; tap 'งานเดือน'; sleep 3
for t in light dark; do
  [ $t = dark ] && adb shell cmd uimode night yes; sleep 2
  tap --last 'บีบอัด'; shot $t-compress
  tap --last 'เปิดไฟล์'; shot $t-archive
  tap --last 'ลดขนาดรูป'; shot $t-pictures
  tap --last 'กุญแจ'; shot $t-keys
  tap --last 'ตั้งค่า'; shot $t-settings
done
tap --last 'บีบอัด'; tap 'รหัสผ่าน'; shot dark-password; adb shell cmd uimode night no; shot light-password 3
