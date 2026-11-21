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
