"""Shared read-only asset access. Reader modules credited to BiSpector."""
import sys, json
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from casc import CASC
from tables import TableLoader, TABLES
REPO = HERE.parent.parent
OUT = REPO / '_scratch/extract'
def context():
    c = CASC(r'C:\Program Files (x86)\World of Warcraft', 'wowf', str(OUT/'net/TACTKeys_WoW.txt'))
    root = set(c.root.all_fdids())
    paths = {}
    for line in (OUT/'net/listfile.csv').read_text(encoding='utf8').splitlines():
        f, _, p = line.partition(';')
        if f.isdigit() and int(f) in root:
            paths[int(f)] = p.lower()
    return c, paths

def load_tables(c, paths, names):
    for n in names:
        TABLES[n] = next(f for f,p in paths.items() if p == 'dbfilesclient/'+n.lower()+'.db2')
    loader = TableLoader(c, str(OUT/'dbd'))
    result = {n:loader.load(n).rows for n in names}
    (OUT/'table-status.json').write_text(json.dumps(loader.status, indent=2))
    return result

if __name__ == '__main__':
    c,p = context()
    print('BUILD',c.version, 'paths', len(p))
    db = load_tables(c,p,['CreatureDisplayInfo','CreatureModelData','AnimationData','SoundKit','SoundKitEntry'])
    (OUT/'tables.json').write_text(json.dumps(db))
    (OUT/'paths.json').write_text(json.dumps(p))
    for n,r in db.items(): print(n, list(r.items())[:1])
