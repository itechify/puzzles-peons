# Pixel-compares two shot trees made by tools/qa/shots_all.sh (set folders of .png files).
# Usage (repo root): python -I tools/qa/compare_shots.py <dirA> <dirB> [--md]   (needs Pillow; exit 1 when any pair differs)
import sys, os
from PIL import Image, ImageChops
a, b = sys.argv[1], sys.argv[2]
md = '--md' in sys.argv
rows, ndiff = [], 0
for sub in sorted(os.listdir(a)):
    pa = os.path.join(a, sub)
    if not os.path.isdir(pa): continue
    names = sorted(set(os.listdir(pa)) | set(os.listdir(os.path.join(b, sub)) if os.path.isdir(os.path.join(b, sub)) else set()))
    for n in names:
        if not n.endswith('.png'): continue
        fa, fb = os.path.join(a, sub, n), os.path.join(b, sub, n)
        if not os.path.exists(fa) or not os.path.exists(fb):
            rows.append((sub, n, 'MISSING', '')); ndiff += 1; continue
        ia, ib = Image.open(fa).convert('RGBA'), Image.open(fb).convert('RGBA')
        if ia.size != ib.size:
            rows.append((sub, n, 'SIZE', f'{ia.size} vs {ib.size}')); ndiff += 1; continue
        # Every channel counts: Image.getbbox on an RGBA image looks at alpha only, which called all opaque
        # screenshots identical. Compare colour and alpha as separate images instead.
        d = ImageChops.difference(ia, ib)
        r, g, bl, al = d.split()
        bbox = ImageChops.lighter(ImageChops.lighter(r, g), ImageChops.lighter(bl, al)).getbbox()
        if bbox is None:
            rows.append((sub, n, 'identical', ''))
        else:
            px = sum(1 for p in d.getdata() if p != (0, 0, 0, 0))
            rows.append((sub, n, 'DIFF', f'{px} px, bbox {bbox}')); ndiff += 1
if md:
    print('| set | shot | result | detail |'); print('|---|---|---|---|')
    for r in rows: print(f'| {r[0]} | {r[1]} | {r[2]} | {r[3]} |')
else:
    for r in rows:
        if r[2] != 'identical': print(*r)
print(f'{len(rows)} pairs, {len(rows) - ndiff} identical, {ndiff} differ')
sys.exit(1 if ndiff else 0)
