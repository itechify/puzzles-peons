import re,json,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent)); from common import OUT
s=(OUT/'creature-template.sql').read_text(encoding='utf8'); rows=[]
for m in re.finditer(r"\((\d+),'((?:\\.|[^'])*)',(?:'(?:\\.|[^'])*'|NULL),\d+,\d+,(\d+),(\d+),(\d+),(\d+),",s):
 rows.append([int(m[1]),m[2].replace("\\'","'"),*[int(m[i]) for i in range(3,7)]])
(OUT/'npc.json').write_text(json.dumps(rows))
print('Parsed', len(rows), 'Classic NPC records')

