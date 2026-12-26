#!/bin/bash
# Starts the app in the iPhone simulator and takes a picture.
set -ex
mkdir -p shots
ID=$(xcrun simctl list devices available -j | python3 -c "
import json, sys
print([d['udid'] for r, l in json.load(sys.stdin)['devices'].items() if 'iOS' in r for d in l if d['name'].startswith('iPhone')][-1])")
xcrun simctl boot "$ID"; xcrun simctl bootstatus "$ID" -b
xcrun simctl install "$ID" build/ios/iphonesimulator/Runner.app
xcrun simctl launch "$ID" com.ingun.compress -AppleLanguages '(th)' -AppleLocale th_TH
sleep 15
xcrun simctl io "$ID" screenshot shots/1-start.png
xcrun simctl spawn "$ID" launchctl list | grep com.ingun.compress
