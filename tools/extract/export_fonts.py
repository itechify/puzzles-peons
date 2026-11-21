"""Export the client's UI fonts (Fonts\\*.TTF) from CASC for the emulator's text metrics.
Usage: python -I tools/extract/export_fonts.py
Writes tools/emulator/client-art/fonts/<name lowercased>.ttf (gitignored) and a fonts.json manifest.
Game files are opened read-only. The client's _forever_/Fonts/*.slug files are a compiled glyph cache,
not fonts, so the TTFs come from CASC.
"""
import sys, json, hashlib
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from casc import CASC
REPO = Path(__file__).resolve().parent.parent.parent
OUT = REPO / '_scratch/extract'
DEST = REPO / 'tools/emulator/client-art/fonts'

# The Latin fonts the FrameXML font objects use (FileDataIDs from the community listfile).
FONTS = {
    'Fonts/FRIZQT__.TTF': 615960,
    'Fonts/ARIALN.TTF': 615958,
    'Fonts/MORPHEUS.TTF': 615962,
    'Fonts/SKURRI.TTF': 615961,
    'Fonts/FRIZQT___CYR.ttf': 615971,
    'Fonts/NIM_____.ttf': 615967,
}


def main():
    keys = OUT / 'net/TACTKeys_WoW.txt'
    c = CASC(r'C:\Program Files (x86)\World of Warcraft', 'wowf', str(keys) if keys.exists() else None)
    DEST.mkdir(parents=True, exist_ok=True)
    listfile = OUT / 'net/listfile.csv'
    names = {}
    if listfile.exists():
        for line in listfile.read_text(encoding='utf8').splitlines():
            f, _, p = line.partition(';')
            if f.isdigit():
                names[int(f)] = p
    manifest = {'build': c.version, 'fonts': {}}
    for path, fdid in FONTS.items():
        if names and names.get(fdid, '').lower() != path.lower():
            raise ValueError(f'listfile disagrees for {fdid}: {names.get(fdid)!r} vs {path!r}')
        res = c.read_fdid(fdid)
        if res.missing_key_chunks:
            raise ValueError(('encrypted', path))
        if res.data[:4] not in (b'\x00\x01\x00\x00', b'OTTO', b'true'):
            raise ValueError(f'{path}: not a TrueType/OpenType file')
        out = DEST / Path(path).name.lower()
        out.write_bytes(res.data)
        manifest['fonts'][path.lower().replace('/', '\\')] = {
            'fdid': fdid, 'file': out.name, 'bytes': len(res.data), 'md5': hashlib.md5(res.data).hexdigest(),
        }
        print(f'{path} ({fdid}) -> {out.relative_to(REPO)} {len(res.data)} bytes')
    (DEST / 'fonts.json').write_text(json.dumps(manifest, indent=2))
    print('Exported', len(manifest['fonts']), 'fonts from build', c.version)


if __name__ == '__main__':
    main()
