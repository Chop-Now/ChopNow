"""List horizontal bands of content in a reference frame (in 390-wide px).

usage: python tool/rows.py A3 [x0 x1] [y0 y1]
A band = consecutive rows that contain pixels differing from the background
sampled at the left edge of that row. Use it to read headline sizes, gaps
and paddings straight from the design.
"""
import sys
from PIL import Image

im = Image.open(f'docs/redesign/ref/{sys.argv[1]}.png').convert('RGB')
S = 3
x0, x1 = (int(sys.argv[2]) * S, int(sys.argv[3]) * S) if len(sys.argv) > 3 else (0, im.width)
y0, y1 = (int(sys.argv[4]) * S, int(sys.argv[5]) * S) if len(sys.argv) > 5 else (0, im.height)
px = im.load()
bands = []
cur = None
for y in range(y0, y1):
    bg = px[x0, y]
    xs = [x for x in range(x0, x1, 2)
          if sum(abs(a - b) for a, b in zip(px[x, y], bg)) > 60]
    if xs:
        if cur is None:
            cur = [y, y, min(xs), max(xs)]
        else:
            cur[1] = y
            cur[2] = min(cur[2], min(xs))
            cur[3] = max(cur[3], max(xs))
    elif cur is not None:
        bands.append(cur)
        cur = None
if cur:
    bands.append(cur)
for a, b, l, r in bands:
    print(f'y {a/S:7.1f}-{b/S:7.1f} (h {(b-a+1)/S:5.1f})  x {l/S:6.1f}-{r/S:6.1f}')
