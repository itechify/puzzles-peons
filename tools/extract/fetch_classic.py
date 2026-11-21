import urllib.request,gzip,re,json
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
from common import OUT
out=OUT
p=out/'classic.sql.gz'
if not p.exists(): p.write_bytes(urllib.request.urlopen('https://raw.githubusercontent.com/cmangos/classic-db/master/Full_DB/ClassicDB_1_12_1_z2815.sql.gz').read())
s=gzip.decompress(p.read_bytes()).decode('utf8')
a=s.index('CREATE TABLE `creature_template`'); (out/'creature-template.sql').write_text(s[a:s.index('UNLOCK TABLES;',a)],encoding='utf8')
url='https://raw.githubusercontent.com/cmangos/mangos-classic/master/src/game/Globals/SharedDefines.h'
try: (out/'anims.txt').write_bytes(urllib.request.urlopen(url).read())
except Exception as e: print(e)

