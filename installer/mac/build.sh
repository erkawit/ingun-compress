#!/bin/bash
# Makes dist/IngUn-Compress.dmg from the built app. Runs on a Mac.
#
# With an Apple Developer account, set INGUN_MAC_APP_ID ("Developer ID
# Application: …") and INGUN_NOTARY_PROFILE (a notarytool keychain profile);
# macOS then opens the app without a warning.
set -euo pipefail
cd "$(dirname "$0")/../.."
APP="build/macos/Build/Products/Release/IngUn Compress.app"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
mkdir -p dist
ditto "$APP" "$W/IngUn Compress.app"
if [ -n "${INGUN_MAC_APP_ID:-}" ]; then
  find "$W/IngUn Compress.app/Contents/Frameworks" -maxdepth 1 -name '*.framework' \
    -exec codesign --force --options runtime --timestamp --sign "$INGUN_MAC_APP_ID" {} \;
  codesign --force --options runtime --timestamp --sign "$INGUN_MAC_APP_ID" "$W/IngUn Compress.app"
fi
codesign --verify --deep --strict "$W/IngUn Compress.app"
ln -s /Applications "$W/Applications"
rm -f dist/IngUn-Compress.dmg
# Now and then a Mac is still busy with the new files.
for i in 1 2 3; do
  hdiutil create -volname "IngUn Compress" -srcfolder "$W" -format ULFO -ov dist/IngUn-Compress.dmg && break
  [ "$i" -lt 3 ] && sleep 5
done
if [ -n "${INGUN_NOTARY_PROFILE:-}" ]; then
  xcrun notarytool submit dist/IngUn-Compress.dmg --keychain-profile "$INGUN_NOTARY_PROFILE" --wait
  xcrun stapler staple dist/IngUn-Compress.dmg
fi
ls -l dist
