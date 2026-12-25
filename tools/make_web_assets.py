"""Makes the icons and fonts of the web app. Needs Pillow and fontTools.

python tools/make_web_assets.py <flutter>/bin/cache/artifacts/material_fonts
"""
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

root = Path(__file__).parent.parent


def icon(name, size, view):
    """The Android icon: 8 white cells on blue. [view] of its 108 units show."""
    big = size * 4
    im = Image.new('RGB', (big, big), '#2F5FD0')
    draw = ImageDraw.Draw(im)
    k, edge = big / view, (108 - view) / 2
    for y in (33, 48, 63):
        for x in (33, 48, 63):
            if (x, y) != (48, 48):
                a, b = (x - edge) * k, (y - edge) * k
                draw.rectangle((a, b, a + 12 * k - 1, b + 12 * k - 1), 'white')
    im.resize((size, size), Image.LANCZOS).save(root / 'web' / name, optimize=True)


icon('favicon.png', 48, 54)
icon('icons/180.png', 180, 72)
icon('icons/192.png', 192, 72)
icon('icons/512.png', 512, 72)

# Latin letters only. Flutter adds the regular font itself.
source = {f.name.lower(): f for f in Path(sys.argv[1]).glob('*.ttf')}
for weight, target in [
    ('medium', 'assets/web/Roboto-Medium.ttf'),
    ('bold', 'assets/web/Roboto-Bold.ttf'),
]:
    (root / target).parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([
        sys.executable, '-m', 'fontTools.subset', source[f'roboto-{weight}.ttf'],
        '--unicodes=U+0020-007E,U+00A0-024F,U+0300-036F,U+2010-2026,'
        'U+2030-203A,U+20AC,U+2122,U+2212',
        '--layout-features=kern,mark,mkmk,ccmp,tnum,lnum,locl',
        f'--output-file={root / target}',
    ], check=True)
