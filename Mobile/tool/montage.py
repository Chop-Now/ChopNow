"""Several design-vs-app pairs in one image. usage: python tool/montage.py out.png ID=golden ID=golden ...
(Each pair: design left, app right, scaled to 250 wide.)"""
import sys
from PIL import Image

W = 250
tiles = []
for arg in sys.argv[2:]:
    sid, g = arg.split('=')
    r = Image.open(f'docs/redesign/ref/{sid}.png').convert('RGB')
    a = Image.open(g).convert('RGB')
    r = r.resize((W, round(r.height * W / r.width)))
    a = a.resize((W, round(a.height * W / a.width)))
    h = max(r.height, a.height)
    t = Image.new('RGB', (W * 2 + 4, h + 14), (200, 40, 160))
    t.paste(r, (0, 14)); t.paste(a, (W + 4, 14))
    from PIL import ImageDraw
    ImageDraw.Draw(t).text((3, 1), sid, fill=(255, 255, 255))
    tiles.append(t)
H = max(t.height for t in tiles)
out = Image.new('RGB', (sum(t.width for t in tiles) + 10 * (len(tiles) - 1), H), (60, 60, 60))
x = 0
for t in tiles:
    out.paste(t, (x, 0)); x += t.width + 10
out.save(sys.argv[1]); print(out.size)
