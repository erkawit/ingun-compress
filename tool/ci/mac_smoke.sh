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
