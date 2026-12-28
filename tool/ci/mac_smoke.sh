#!/bin/bash
# Installs from the disk image, then opens a file the way Finder does.
set -ex
mkdir -p shots ~/Demo
hdiutil attach dist/IngUn-Compress.dmg
ditto "/Volumes/IngUn Compress/IngUn Compress.app" "/Applications/IngUn Compress.app"
hdiutil detach "/Volumes/IngUn Compress"
A="/Applications/IngUn Compress.app"
codesign --verify --deep --strict "$A"
lipo -archs "$A/Contents/MacOS/IngUn Compress" | grep x86_64 | grep arm64
find "$A" -name '*ingun_core*' -type f -perm +111 -exec lipo -archs {} \; | grep x86_64 | grep arm64
cp README.md ~/Demo/notes.txt; cp test/data/locked.ingun ~/Demo/
open -a "$A" ~/Demo/notes.txt; sleep 12; screencapture -x shots/1-file.png
pgrep -f "IngUn Compress.app/Contents/MacOS"
# While it runs, and through the file type alone.
open ~/Demo/locked.ingun; sleep 6; screencapture -x shots/2-locked.png
[ "$(pgrep -f 'IngUn Compress.app/Contents/MacOS' | wc -l)" -eq 1 ]
# On its own the app shows folders.
pkill -f "IngUn Compress.app/Contents/MacOS"; sleep 2
open -a "$A"; sleep 8; screencapture -x shots/3-folders.png
pkill -f "IngUn Compress.app/Contents/MacOS"; sleep 2
# With IngUn Explorer beside it, an unpacked folder opens there.
E="/Applications/IngUn Explorer.app"
curl -sSfL --retry 3 -o explorer.dmg https://github.com/erkawit/ingun-explorer/releases/latest/download/IngUn-Explorer.dmg
hdiutil attach -nobrowse -mountpoint /tmp/explorer explorer.dmg
ditto "/tmp/explorer/IngUn Explorer.app" "$E"
hdiutil detach /tmp/explorer
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$E"
cat > mouse.swift <<'S'
import CoreGraphics
import Foundation
let a = CommandLine.arguments, at = CGPoint(x: Double(a[1])!, y: Double(a[2])!)
for t in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
  CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: at, mouseButton: .left)?.post(tap: .cghidEventTap)
  usleep(100_000)
}
S
swiftc mouse.swift -o mouse
echo one > ~/Demo/one.txt; echo two > ~/Demo/two.txt; (cd ~/Demo && zip -q "two files.zip" one.txt two.txt)
open -a "$A" ~/Demo/"two files.zip"; sleep 10
W=$(osascript -e 'tell application "System Events" to tell process "IngUn Compress" to get {position, size} of window 1' | tr -d ' ')
IFS=, read -r X Y WIDTH HEIGHT <<< "$W"
# In the right column. The main button is the lowest thing there, so look for it from below.
AT=$((X + WIDTH - 320))
for ((y = Y + HEIGHT - 30; y > Y + 120; y -= 20)); do
  [ ! -d ~/Demo/"two files" ] || break
  ./mouse $AT $y; sleep 1
done
sleep 2; screencapture -x shots/4-unpacked.png
test -f ~/Demo/"two files/two.txt"
# The way to Explorer is the first button of the result, so look for it from above.
for ((y = Y + 120; y < Y + 520; y += 16)); do
  ! pgrep -f "$E/Contents/MacOS" || break
  ./mouse $AT $y; sleep 1
done
sleep 12; screencapture -x shots/5-explorer.png
pgrep -f "$E/Contents/MacOS"
# It remembers its tabs, so its settings tell which folder it shows.
grep -rlF "Demo/two files" ~/Library/"Application Support"/com.ingun.explorer
pkill -f "$E/Contents/MacOS"; pkill -f "IngUn Compress.app/Contents/MacOS"
