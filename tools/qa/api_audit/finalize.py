"""Resolve cross-category duplicates and record explicitly weaker evidence.
Run after audit.py; uses only files in the audit and read-only ground truth.
"""
import collections,json,os,re,subprocess,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[3]; OUT=ROOT/'_scratch'/'api-audit'
EX=Path(os.environ.get('PP_API_EXTRACT') or os.environ.get('PP_UI_EXTRACT') or (ROOT.parent/'bispector/_scratch/extract/interface'))
d=json.loads((OUT/'results.json').read_text());rows=d['items']
loaded=set((EX/'camelot-loaded.txt').read_text().lower().splitlines())
sources=[]
for p in (EX/'ui-source').rglob('*'):
 if p.suffix.lower() in ('.lua','.xml') and p.relative_to(EX/'ui-source').as_posix().lower() in loaded:
  sources.append((p.relative_to(EX/'ui-source').as_posix(),p.read_text(encoding='utf-8-sig',errors='replace')))
for r in rows:
 if r['status']=='installed-addon usage ONLY':
  n=r['name']
  # Cross-category definitions (notably XML GameTooltip).
  strong=next((x for x in rows if x['name']==n and x['status']=='loaded UI definition'),None)
  if strong:r['status']=strong['status'];r['evidence']=strong['evidence'];continue
  hits=[]
  for path,s in sources:
   m=re.search(r'(?<![\w.])'+re.escape(n)+r'(?=\s*[:\[])',s)
   if m:hits.append(path+':'+str(s.count('\n',0,m.start())+1))
   if len(hits)==4:break
  if hits:r['status']='loaded Blizzard usage ONLY';r['evidence']=hits;continue
  # The initial lexical candidate search can hit C_AddOns.GetAddOnMetadata;
  # exact bare-global use is required for installed-addon evidence.
  hits=[]
  for p in Path('C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns').rglob('*.lua'):
   s=p.read_text(encoding='utf-8-sig',errors='replace')
   m=re.search(r'(?<![\w.])'+re.escape(n)+r'\b',s)
   if m:hits.append(str(p)+':'+str(s.count('\n',0,m.start())+1))
   if len(hits)==4:break
  r['evidence']=hits;r['status']='installed-addon usage ONLY' if hits else 'UNCONFIRMED'
for r in rows:
 if r['name']=='GetAddOnMetadata' and r['status']=='installed-addon usage ONLY':
  r['status']='UNCONFIRMED (installed compatibility shims only)'
count=collections.defaultdict(set)
for r in rows:count[r['kind']+' / '+r['status']].add(r['name'])
d['counts']={k:len(v) for k,v in sorted(count.items())}
(OUT/'results.json').write_text(json.dumps(d,indent=2))
lines=['# Full offline evidence inventory','', 'Build 70938 sources; target 70959. Loaded-file membership does not prove initialization timing or unguarded runtime availability. Methods with unresolved receiver types prove only method-name existence. See receiver-review.json and report.md.','', '| Kind | Name | Location | Status | Receiver/types | Evidence |','|---|---|---|---|---|---|']
seen=set()
for r in rows:
 key=(r['kind'],r['name'],r['location'],r['receiver'])
 if key in seen:continue
 seen.add(key)
 lines.append('| '+' | '.join([r['kind'],r['name'],r['location'],r['status'],str(r['receiver'] or '')+' '+str(r['types'] or ''),'; '.join(r['evidence'])])+' |')
(OUT/'full-results.md').write_text('\n'.join(lines)+'\n')
print(json.dumps(d['counts'],indent=2))
for n in sorted({r['name'] for r in rows if r['status'] in ('installed-addon usage ONLY','UNCONFIRMED')}):
 print(n, next(r['evidence'] for r in rows if r['name']==n))
subprocess.run([sys.executable,'-I',str(OUT/'receiver-review.py')],check=True)
