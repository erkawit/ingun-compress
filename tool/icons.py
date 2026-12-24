"""Draws every app icon from design/logo.png. Needs Pillow. Run from the root."""
import json
from pathlib import Path

from PIL import Image, ImageDraw

logo = Image.open('design/logo.png').convert('RGBA')
# The emblem above the wordmark, without stray half-transparent specks.
mark = logo.crop((240, 150, 1014, 985))
alpha = mark.split()[3].point(lambda a: 0 if a < 24 else a)
mark.putalpha(alpha)
mark = mark.crop(alpha.getbbox())
LIGHT = (232, 251, 247, 255)


def on(size, share, back=None, round_=0.0, inset=0.0):
    """The emblem at `share` of a square, on an optional rounded tile."""
    n = size * 4 if size < 256 else size * 2
    im = Image.new('RGBA', (n, n))
    if back:
        i = int(n * inset)
        ImageDraw.Draw(im).rounded_rectangle((i, i, n - i - 1, n - i - 1), int(n * round_), fill=back)
    m = mark.copy()
    m.thumbnail((int(n * share), int(n * share)), Image.LANCZOS)
    im.alpha_composite(m, ((n - m.width) // 2, (n - m.height) // 2))
    return im.resize((size, size), Image.LANCZOS)


on(512, 1).save('design/logo-mark.png')
on(256, 1).save('assets/icon.png')
sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
on(256, 1).save('windows/runner/resources/app_icon.ico', sizes=[(s, s) for s in sizes], append_images=[on(s, 1) for s in sizes])
for f in Path('macos/Runner/Assets.xcassets/AppIcon.appiconset').glob('*.png'):
    on(int(f.stem.split('_')[-1]), .62, LIGHT, .185, .098).save(f)
ios = Path('ios/Runner/Assets.xcassets/AppIcon.appiconset')
for i in json.loads((ios / 'Contents.json').read_text())['images']:
    if 'filename' in i:
        s = round(float(i['size'].split('x')[0]) * int(i.get('scale', '1x')[0]))
        on(s, .74, LIGHT).convert('RGB').save(ios / i['filename'])
res = Path('android/app/src/main/res')
for d, k in {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}.items():
    on(int(48 * k), .74, LIGHT, .5).save(res / f'mipmap-{d}/ic_launcher.png')
    on(int(108 * k), .48).save(res / f'mipmap-{d}/ic_launcher_fg.png')
