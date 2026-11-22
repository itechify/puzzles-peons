"""Recheck the reused evolution meshes and portraits against the client CASC.

Uses the common extractor's cached tables, listfile and local read-only CASC access.
"""
import sys, json, re, hashlib, subprocess
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import context, OUT, REPO

c, paths = context()
tables = json.loads((OUT / 'tables.json').read_text())
by_path = {p: f for f, p in paths.items()}
src = (REPO / 'PuzzlesPeons/UI/Models.lua').read_text()
aliases = dict(re.findall(r'(\w+) = "(\w+)"', src.split('local ALIAS = {')[1].split('}')[0]))
assets = (REPO / 'PuzzlesPeons/Content/AssetIds.lua').read_text()
displays = {k: int(v) for k, v in re.findall(r'(\w+) = \{ display = (\d+)', assets)}
report = []
roster = REPO / '_scratch/evolution_assets.lua'
roster.parent.mkdir(parents=True, exist_ok=True)
roster.write_text("""local ns = assert(loadfile('tests/loader.lua'))('.')()
for key, c in pairs(ns.Creatures) do
  if c.evolvedFrom and ns.Items[ns.Creatures[c.evolvedFrom].evolveItem].kind == 'material' then
    print(key .. '\\t' .. c.evolvedFrom .. '\\t' .. c.asset .. '\\t' .. c.icon)
  end
end
""")
result = subprocess.run(['bash', 'scripts/lua.sh', '_scratch/evolution_assets.lua'], cwd=REPO,
                        capture_output=True, text=True, check=True)
for line in result.stdout.splitlines():
    key, base, asset, icon = line.split('\t')
    camel = re.sub(r'_(\w)', lambda m: m[1].upper(), asset)
    display = displays[aliases.get(asset, camel)]
    row = tables['CreatureDisplayInfo'][str(display)]
    model_id = row['ModelID']
    model = tables['CreatureModelData'][str(model_id)]
    model_file = model['FileDataID']
    icon_file = by_path[icon.lower().replace('\\', '/') + '.blp']
    evidence = {}
    for kind, fdid in [('model', model_file), ('icon', icon_file)]:
        data = c.read_fdid(fdid)
        assert not data.missing_key_chunks
        evidence[kind] = dict(file=fdid, path=paths[fdid], bytes=len(data.data), sha256=hashlib.sha256(data.data).hexdigest())
    report.append(dict(key=key, base=base, display=display, **evidence))
dest = Path(__file__).with_name('evolution-assets.json')
dest.write_text(json.dumps(dict(build=c.version, tableBuild='1.60.1.70959', forms=sorted(report, key=lambda r: r['key'])), indent=2) + '\n')
print(f'{len(report)} evolution models and icons verified from CASC: {dest}')
