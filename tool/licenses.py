"""Collects the licenses of the Rust parts into assets/rust.txt. Run from the root after changing core/Cargo.lock."""
import json
import subprocess
from pathlib import Path

meta = json.loads(subprocess.check_output(['cargo', 'metadata', '--format-version', '1', '--locked'], cwd='core'))
tree = subprocess.check_output(['cargo', 'tree', '-e', 'normal', '--target', 'all', '--prefix', 'none', '--locked'], cwd='core', text=True)
used = {tuple(line.split()[:2]) for line in tree.splitlines() if line}
texts = {}
for p in sorted(meta['packages'], key=lambda p: p['name']):
    if (p['name'], 'v' + p['version']) not in used or p['name'] == 'ingun_core':
        continue
    root = Path(p['manifest_path']).parent
    files = sorted(f for f in root.iterdir() if f.is_file() and f.name.upper().startswith(('LICENSE', 'LICENCE', 'COPYING', 'NOTICE', 'UNLICENSE')))
    # Of a choice such as "MIT OR Apache-2.0" the shorter one is enough.
    if ' OR ' in (p['license'] or '') and any('MIT' in f.name.upper() for f in files):
        files = [f for f in files if 'MIT' in f.name.upper() or 'NOTICE' in f.name.upper()]
    text = '\n\n'.join(f.read_text(errors='replace').strip() for f in files) or f'License: {p["license"]}'
    texts.setdefault(text, []).append(f'{p["name"]} {p["version"]}')
Path('assets/rust.txt').write_text('\n\n---\n\n'.join('\n'.join(names) + '\n\n' + t for t, names in texts.items()) + '\n')
print(len(used), 'parts,', len(texts), 'texts')
