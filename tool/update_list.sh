#!/bin/bash
# update_list.sh DIR VERSION: writes DIR/update.json, the list of files that the
# app reads to update itself, and signs it with the release key (INGUN_SIGNING_KEY).
set -euo pipefail
cd "$(dirname "$0")/.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
printf %s "$INGUN_SIGNING_KEY" | tr -d '[:space:]' | base64 -d > "$T/key.pk8"
python3 - "$1" "$2" <<'PY'
import hashlib, json, sys
from pathlib import Path
out, version = Path(sys.argv[1]), sys.argv[2]
names = ['IngUn-Compress-Setup.exe', 'IngUn-Compress.apk', 'IngUn-Compress.dmg',
         'IngUn-Compress-x86_64.AppImage', 'IngUn-Compress-aarch64.AppImage']
files = {n: {'size': (out / n).stat().st_size, 'sha256': hashlib.sha256((out / n).read_bytes()).hexdigest()} for n in names}
(out / 'update.json').write_text(json.dumps({'version': version, 'files': files}, indent=1) + '\n')
PY
openssl dgst -sha256 -sign "$T/key.pk8" -keyform DER -out "$T/sig" "$1/update.json"
base64 -w0 "$T/sig" > "$1/update.json.sig"
# The key that the app trusts must be the one that signed.
openssl dgst -sha256 -verify core/release.pub -signature "$T/sig" "$1/update.json"
