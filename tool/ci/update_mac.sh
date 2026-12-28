#!/bin/bash
# Installs version $FROM and presses Update in it.
set -ex
mkdir -p shots
TO=$(curl -sSfL "$RELEASES/latest/download/update.json" | python3 -c 'import json, sys; print(json.load(sys.stdin)["version"])')
[ "$TO" != "$FROM" ]
curl -sSfL -o old.dmg "$RELEASES/download/v$FROM/IngUn-Compress.dmg"
A="/Applications/IngUn Compress.app"
hdiutil attach -nobrowse -mountpoint /tmp/old old.dmg
ditto "/tmp/old/IngUn Compress.app" "$A"
hdiutil detach /tmp/old
installed() { /usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$A/Contents/Info.plist"; }
running() { pgrep -f "$A/Contents/MacOS"; }
[ "$(installed)" = "$FROM" ]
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
open -a "$A"; sleep 20; screencapture -x shots/1-offer.png
OLD=$(running)
IFS=, read -r X Y WIDTH HEIGHT <<< "$(osascript -e 'tell application "System Events" to tell process "IngUn Compress" to get {position, size} of window 1' | tr -d ' ')"
# The button is near the right end of the line at the top. Cancel takes its place, so stop once the download runs.
started() { [ -n "$(find ~/Library/Caches -maxdepth 3 -name ingun-update 2>/dev/null)" ]; }
for ((y = Y + 34; y < Y + 100; y += 8)); do
  ! started || break
  ./mouse $((X + WIDTH - 78)) $y; sleep 2
done
screencapture -x shots/2-pressed.png
started
for i in $(seq 60); do [ "$(installed || true)" != "$TO" ] || break; sleep 5; done
sleep 15; screencapture -x shots/3-after.png
[ "$(installed)" = "$TO" ]
codesign --verify --deep --strict "$A"
NEW=$(running)
[ "$(wc -l <<< "$NEW")" -eq 1 ] && [ "$NEW" != "$OLD" ]
echo "Updated from $FROM to $TO"
