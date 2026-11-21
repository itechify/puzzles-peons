# Verifies an installed copy: every TOC file present, no unlisted .lua, no PNG twins shipped.
# Usage: bash tools/install.sh <dir> && python -I tools/qa/check_install.py <dir>/PuzzlesPeons
import os, sys
root = sys.argv[1]
BS = chr(92)
toc = [l.strip().split(' [')[0] for l in open(os.path.join(root, 'PuzzlesPeons.toc'), encoding='utf-8') if l.strip() and not l.startswith('#')]
norm = lambda p: p.replace(BS, '/')
missing = [t for t in toc if not os.path.exists(os.path.join(root, norm(t)))]
files = [os.path.relpath(os.path.join(d, f), root).replace(os.sep, '/') for d, _, fs in os.walk(root) for f in fs]
tocset = set(norm(t) for t in toc)
unlisted = [f for f in files if f.endswith('.lua') and f not in tocset]
print('toc entries', len(toc), '| missing', missing, '| unlisted lua', unlisted,
      '| png', sum(f.endswith('.png') for f in files), '| tga', sum(f.endswith('.tga') for f in files), '| files', len(files))
