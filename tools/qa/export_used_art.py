"""Exports every client texture/icon path the addon references to tools/emulator/client-art (PNG), so the
emulator shows real art. Reads the local WoW Forever CASC data read-only. Usage: python -I tools/qa/export_used_art.py"""
import glob, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BS = chr(92)
paths = set()
for f in glob.glob(os.path.join(ROOT, 'PuzzlesPeons', '**', '*.lua'), recursive=True):
    src = open(f, encoding='utf-8').read()
    for m in re.finditer(r'"(Interface\\[^"]+)"', src):
        paths.add(m.group(1).replace(BS * 2, BS))
    for m in re.finditer(r'I \.\. "([A-Za-z0-9_]+)"', src):
        paths.add('Interface' + BS + 'Icons' + BS + m.group(1))
paths = sorted(p for p in paths if 'AddOns' not in p and not p.endswith(BS))
sys.exit(subprocess.call([sys.executable, '-I', os.path.join(ROOT, 'tools', 'extract', 'export_art.py')] + paths, cwd=ROOT))
