"""Anton advance width in em for a string. usage: python tool/anton.py "TEXT" [font] """
import sys
from fontTools.ttLib import TTFont
font = sys.argv[2] if len(sys.argv) > 2 else 'Anton-Regular'
f = TTFont(f'assets/fonts/{font}.ttf'); cmap = f.getBestCmap(); hm = f['hmtx']; u = f['head'].unitsPerEm
print(round(sum(hm[cmap[ord(c)]][0] for c in sys.argv[1]) / u, 3))
