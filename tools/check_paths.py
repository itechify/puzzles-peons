import re, glob, os
lf = set()
for line in open('_scratch/extract/net/listfile.csv', encoding='utf-8', errors='ignore'):
    p = line.strip().split(';', 1)
    if len(p) == 2: lf.add(p[1].lower())
BS = chr(92)
bad = []; n = 0
for f in glob.glob('PuzzlesPeons/**/*.lua', recursive=True):
    src = open(f, encoding='utf-8').read()
    found = [m.group(1) for m in re.finditer(r'"(Interface\\[^"]+)"', src)]
    found += ['Interface' + BS*2 + 'Icons' + BS*2 + m.group(1) for m in re.finditer(r'I \.\. "([A-Za-z0-9_]+)"', src)]
    for p in found:
        q = p.replace(BS*2, '/').lower()
        if q.startswith('interface/addons/') or q.endswith('/'): continue
        n += 1
        if not any((q + ext) in lf for ext in ('.blp', '.tga', '')): bad.append((os.path.basename(f), p))
print(n, 'paths checked;', len(bad), 'missing')
for b in sorted(set(bad)): print(b)

# #55: every layer the Recruit machine draws (R.LAYERS in UI/Screens/Recruit/Machine.lua) is a power-of-two,
# 32-bit uncompressed TGA in Media/Prize (the format the client reads), with its PNG twin for the emulator.
import struct
src = open('PuzzlesPeons/UI/Screens/Recruit/Machine.lua', encoding='utf-8').read()
m = re.search(r'R\.LAYERS = \{(.*?)\}', src, re.S)
layers = re.findall(r'"([a-z_]+)"', m.group(1)) if m else []
art_bad = []
for name in layers:
    tga = os.path.join('PuzzlesPeons', 'Media', 'Prize', name + '.tga')
    if not os.path.isfile(tga) or not os.path.isfile(tga[:-4] + '.png'):
        art_bad.append((name, 'missing')); continue
    head = open(tga, 'rb').read(18)
    _, _, itype, _, _, _, _, _, w, h, bpp, _ = struct.unpack('<BBBHHBHHHHBB', head)
    if itype != 2 or bpp != 32 or w & (w - 1) or h & (h - 1):
        art_bad.append((name, 'type %d, %d bpp, %dx%d' % (itype, bpp, w, h)))
print(len(layers), 'prize layers checked;', len(art_bad), 'bad')
for b in art_bad: print(b)
if not layers: print('no prize layers found'); art_bad.append(('LAYERS', 'not found'))
