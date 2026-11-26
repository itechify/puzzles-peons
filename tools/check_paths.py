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

# #60: every stage layer in Content/StageArt.lua is a power-of-two, 32-bit uncompressed TGA in Media/Stage with its
# PNG twin, and its size matches the entry's width and height.
src = open('PuzzlesPeons/Content/StageArt.lua', encoding='utf-8').read()
stage = re.findall(r'tex = DIR \.\. "([a-z_]+)", width = (\d+), height = (\d+)', src)
literal_lines = len(stage)
# Wave 10: #91, #92 and #94 build their entries in a loop over literal keys (`for _, key in ipairs({ "a", "b" }) do ...
# tex = DIR .. key .. "_far", ...`); each key gets the loop's layers.
loop_lines, loop_read = 0, 0
for keys, body in re.findall(r'for _, key in ipairs\(\{([^}]*)\}\) do\n(.*?)\nend\n', src, re.S):
    layers = re.findall(r'tex = DIR \.\. key \.\. "(_[a-z]+)", width = (\d+), height = (\d+)', body)
    loop_lines += body.count('tex = DIR')
    loop_read += len(layers)
    for key in re.findall(r'"([a-z_]+)"', keys):
        stage += [(key + suffix, w, h) for suffix, w, h in layers]
stage_bad = []
for name, sw, sh in stage:
    tga = os.path.join('PuzzlesPeons', 'Media', 'Stage', name + '.tga')
    if not os.path.isfile(tga) or not os.path.isfile(tga[:-4] + '.png'):
        stage_bad.append((name, 'missing')); continue
    head = open(tga, 'rb').read(18)
    _, _, itype, _, _, _, _, _, w, h, bpp, _ = struct.unpack('<BBBHHBHHHHBB', head)
    if itype != 2 or bpp != 32 or w & (w - 1) or h & (h - 1) or (w, h) != (int(sw), int(sh)):
        stage_bad.append((name, 'type %d, %d bpp, %dx%d (entry %sx%s)' % (itype, bpp, w, h, sw, sh)))
# Every tex line is one the pattern above read (a line it misses would go unchecked), every dungeon has its far, mid
# and floor layers, and Media/Stage holds no texture the data does not list.
if src.count('tex = DIR') != literal_lines + loop_read or loop_read != loop_lines:
    stage_bad.append(('StageArt', '%d tex lines, %d read' % (src.count('tex = DIR'), literal_lines + loop_read)))
order = re.search(r'ns\.DungeonOrder = \{([^}]*)\}', open('PuzzlesPeons/Content/Dungeons.lua', encoding='utf-8').read())
names = {n for n, _, _ in stage}
for key in re.findall(r'"([a-z_]+)"', order.group(1)) if order else []:
    for part in ('far', 'mid', 'floor'):
        if key + '_' + part not in names:
            stage_bad.append((key + '_' + part, 'no StageArt entry'))
for f in sorted(os.listdir(os.path.join('PuzzlesPeons', 'Media', 'Stage'))):
    if os.path.splitext(f)[0] not in names:
        stage_bad.append((f, 'not listed in StageArt'))
print(len(stage), 'stage layers checked;', len(stage_bad), 'bad')
for b in stage_bad: print(b)
if not stage: print('no stage layers found'); stage_bad.append(('StageArt', 'not found'))
