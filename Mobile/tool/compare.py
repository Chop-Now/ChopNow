"""Side-by-side: design reference (docs/redesign/ref/<ID>.png) | app golden.

usage: python tool/compare.py C1 test/ui/goldens/discovery_01_home.png [out.png]
Both are scaled to the same width so spacing can be judged by eye.
"""
import sys
from PIL import Image, ImageDraw

W = 420


def load(p):
    im = Image.open(p).convert('RGB')
    return im.resize((W, round(im.height * W / im.width)), Image.LANCZOS)


ref = load(f'docs/redesign/ref/{sys.argv[1]}.png')
app = load(sys.argv[2])
h = max(ref.height, app.height)
out = Image.new('RGB', (W * 2 + 12, h + 20), (200, 40, 160))
out.paste(ref, (0, 20))
out.paste(app, (W + 12, 20))
d = ImageDraw.Draw(out)
d.text((4, 4), 'DESIGN ' + sys.argv[1], fill=(255, 255, 255))
d.text((W + 16, 4), 'APP', fill=(255, 255, 255))
dst = sys.argv[3] if len(sys.argv) > 3 else f'docs/redesign/cmp/{sys.argv[1]}.png'
import os
os.makedirs(os.path.dirname(dst), exist_ok=True)
out.save(dst)
print(dst, out.size)
