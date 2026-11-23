"""Offline client-family audit. Run: python -I tools/qa/api_audit/audit.py (writes to _scratch/api-audit/).
No imports from repo, no network/client access, all writes beside this script.
GETGLOBAL is authoritative; source scanning supplements member/literal references.
Method inference is deliberately conservative, not a Lua type checker. Unknown
receivers are reported rather than proving compatibility from a name match.
"""
import collections, json, os, re, subprocess, functools, sys
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[3]  # repo root
OUT = ROOT / '_scratch' / 'api-audit'
OUT.mkdir(parents=True, exist_ok=True)
# From a git worktree the sibling checkout is elsewhere: PP_API_EXTRACT (or PP_UI_EXTRACT) names the extract folder then.
EX = Path(os.environ.get('PP_API_EXTRACT') or os.environ.get('PP_UI_EXTRACT') or (ROOT.parent / 'bispector/_scratch/extract/interface'))
DOC = EX / 'Blizzard_APIDocumentationGenerated'
UI = EX / 'ui-source'
ADDONS = Path('C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns')
def read(p): return p.read_text(encoding='utf-8-sig', errors='replace')
def names(s, kind): return re.findall(r'Name\s*=\s*"([^"]+)"\s*,\s*Type\s*=\s*"'+kind+'"',s)
docs = {}; funcs = collections.defaultdict(list); methods = collections.defaultdict(list); events = collections.defaultdict(list)
for p in sorted(DOC.glob('*.lua')):
    s=read(p); docs[p.name]=s
    namespace=re.search(r'Namespace\s*=\s*"([^"]+)"',s)
    target=methods if re.search(r'Type\s*=\s*"ScriptObject"',s[:500]) else funcs
    for n in names(s,'Function'):
        key=(namespace[1]+'.' if namespace and target is funcs else '')+n
        target[key].append(p.name)
    for n in re.findall(r'LiteralName\s*=\s*"([^"]+)"',s): events[n].append(p.name)
loaded=set(read(EX/'camelot-loaded.txt').lower().splitlines())
ui={p.relative_to(UI).as_posix().lower():(p,read(p)) for p in UI.rglob('*') if p.suffix.lower() in ('.lua','.xml')}
active={k:v for k,v in ui.items() if k in loaded}
templates=collections.defaultdict(list); handlers=collections.defaultdict(list); fontdefs=collections.defaultdict(list)
widgettypes={'Frame','Button','Texture','FontString','PlayerModel','Model','StatusBar','MaskTexture','GameTooltip','AnimationGroup','Animation','Alpha','Scale','Translation','Rotation','CheckButton','ScrollFrame','EditBox','Slider'}
for k,(p,s) in active.items():
    for m in re.finditer(r'<(?:\w+:)?(\w+)\b[^>]*\bname="([^"]+)"[^>]*>',s):
        loc=k+':'+str(s.count('\n',0,m.start())+1)
        templates[m[2]].append(loc)
        if m[1]=='Font': fontdefs[m[2]].append(loc)
    if p.suffix.lower()!='.xml': continue
    try: tree=ET.fromstring(s)
    except ET.ParseError: continue
    def walk(el,typ=None):
        tag=el.tag.split('}')[-1]
        if tag in widgettypes: typ=tag
        if tag.startswith('On') and typ: handlers[(typ,tag)].append(k)
        for child in el: walk(child,typ)
    walk(tree)

@functools.lru_cache(maxsize=None)
def evidence(pattern, limit=4):
    found=[]; rx=re.compile(pattern)
    for k,(p,s) in active.items():
        m=rx.search(s)
        if m: found.append(k+':'+str(s.count('\n',0,m.start())+1))
        if len(found)>=limit: break
    return found

rows=[]
def add(kind,name,loc,status,ev=(),receiver=None,types=None):
    rows.append(dict(kind=kind,name=name,location=loc,status=status,evidence=list(ev),receiver=receiver,types=types))
stdlib=set('_G assert collectgarbage error getmetatable ipairs math next pairs pcall print rawequal rawget rawset select setmetatable string table tonumber tostring type unpack xpcall'.split())
files=sorted(p for p in (ROOT/'PuzzlesPeons').rglob('*.lua') if not {'Core','Content'} & set(p.parts))
sources={p.relative_to(ROOT).as_posix():read(p) for p in files}; rawlist=[]
for p in files:
    rel=p.relative_to(ROOT).as_posix(); s=read(p); sources[rel]=s
    listing=subprocess.run([str(ROOT/'_scratch/lua/luac5.1.exe'),'-l','-p',str(p)],capture_output=True,text=True,check=True).stdout
    rawlist.append('FILE '+rel+'\n'+listing)
    for line,n in re.findall(r'\[(\d+)\]\s+GETGLOBAL[^\n]*;\s*([^\r\n]+)',listing):
        n=n.strip().strip('"'); loc=rel+':'+line
        if n in stdlib: add('global',n,loc,'Lua standard library'); continue
        if n=='PuzzlesPeonsDB': add('global',n,loc,'addon-owned'); continue
        ev=funcs.get(n,[])
        if not ev:
            # Namespace tables are documented by their members.
            ev=[v[0] for k,v in funcs.items() if k.startswith(n+'.')]
        if ev: add('global',n,loc,'generated docs',sorted(set(ev))); continue
        ev=evidence(r'(?m)^'+re.escape(n)+r'\s*=|^function\s+'+re.escape(n)+r'\s*\(|<(?:Frame|GameTooltip|Font)\b[^>]*\bname="'+re.escape(n)+r'"')
        add('global',n,loc,'loaded UI definition' if ev else 'UNCONFIRMED',ev)

    # Remove comments preserving line numbers, retain literals for API arguments.
    clean=re.sub(r'--\[\[.*?\]\]',lambda m:'\n'*m[0].count('\n'),s,flags=re.S)
    clean=re.sub(r'--[^\n]*','',clean)
    def loc(pos): return rel+':'+str(clean.count('\n',0,pos)+1)
    # Namespaced member reads, including non-call guards.
    for m in re.finditer(r'\b(C_\w+|Settings)\.(\w+)',clean):
        name=m[1]+'.'+m[2]; ev=funcs.get(name,[]) or evidence(r'(?:function\s+'+re.escape(name)+r'\s*\(|'+re.escape(name)+r'\s*=)')
        add('member',name,loc(m.start()),'generated docs' if name in funcs else ('loaded UI definition' if ev else 'UNCONFIRMED'),ev)
    if p.name=='SelfCheck.lua':
        for block in re.finditer(r'local (?:REQUIRED|OPTIONAL)\s*=\s*\{(.*?)\}',clean,re.S):
            for m in re.finditer(r'"([\w.]+)"',block[1]):
                n=m[1]; ev=funcs.get(n,[]) or [v[0] for k,v in funcs.items() if k.startswith(n+'.')]
                if not ev: ev=evidence(r'(?m)^'+re.escape(n)+r'\s*=|^function\s+'+re.escape(n)+r'\s*\(')
                add('dynamic probe',n,loc(block.start(1)+m.start()),'generated docs' if n in funcs or any(k.startswith(n+'.') for k in funcs) else ('loaded UI definition' if ev else 'UNCONFIRMED'),ev)
    # Constructors and simple aliases, collecting possibilities by receiver expression.
    inferred=collections.defaultdict(set)
    inferred['UIParent'].add('Frame'); inferred['GameTooltip'].add('GameTooltip')
    for m in re.finditer(r'([\w.]+)\s*=\s*CreateFrame\("(\w+)"',clean): inferred[m[1]].add(m[2])
    for m in re.finditer(r'(\w+)\s*=\s*pcall\(CreateFrame,\s*"(\w+)"',clean): inferred[m[1]].add(m[2])
    for m in re.finditer(r'([\w.]+)\s*=\s*[\w.]+:(CreateTexture|CreateFontString|CreateMaskTexture|CreateAnimationGroup|CreateAnimation)\(\s*(?:"(\w+)")?',clean):
        inferred[m[1]].add({'CreateTexture':'Texture','CreateFontString':'FontString','CreateMaskTexture':'MaskTexture','CreateAnimationGroup':'AnimationGroup','CreateAnimation':m[3] or 'Animation'}[m[2]])
    for _ in range(3):
        for m in re.finditer(r'([\w.]+)\s*=\s*([\w.]+)\s*(?:[,;\n]|$)',clean): inferred[m[1]].update(inferred[m[2]])
    own=set(re.findall(r'function\s+[\w.]+:(\w+)\s*\(',clean))
    # Special receiver mappings from object ownership in this addon.
    if p.name=='Models.lua':
        for r in ('m','model','self.model'): inferred[r]={'PlayerModel'}
        for r in ('p','f','fl','self.frame','self.portrait','self.flashFrame'): inferred[r]={'Frame'}
        for r in ('self.portrait.icon','self.portrait.ring','self.flashTex'): inferred[r]={'Texture'}
    if p.name=='SelfCheck.lua':
        for r in ('m',): inferred[r]={'PlayerModel'}
        for r in ('tex','controlTexture'): inferred[r]={'Texture'}
    # All colon invocations (excluding definitions); dot method pointers below.
    calls=[]
    for m in re.finditer(r'([\w.]+|\])\s*:\s*(\w+)\s*\(',clean):
        if re.search(r'function\s+$',clean[max(0,m.start()-15):m.start()]): continue
        calls.append((m[1],m[2],m.start(),'colon'))
    for m in re.finditer(r'\b([\w.]+)\.([A-Z]\w+)\b(?!\s*\()',clean):
        if m[2] in methods and not m[1].startswith(('ns.','C_','Settings')): calls.append((m[1],m[2],m.start(),'pointer/guard'))
    for recv,name,pos,form in calls:
        ts=sorted(inferred[recv]); ev=methods.get(name,[])
        if ev: status='generated method; receiver inferred' if ts else 'generated method; receiver unresolved'
        elif name in own or name.startswith('_') or any(re.search(r'function\s+[\w.]+:'+re.escape(name)+r'\s*\(',x) for x in sources.values()) or name=='moveTo': status='addon method'
        elif name in ('gsub','gmatch','match','find','sub','upper','lower','format'): status='Lua string method'
        else:
            ev=evidence(r'function\s+[\w.]+:'+re.escape(name)+r'\s*\(')
            status='loaded UI mixin method' if ev else 'UNCONFIRMED'
        add('method',name,loc(pos),status,ev,recv,ts)
    for m in re.finditer(r'([\w.]+):(?:SetScript|HookScript)\(\s*"(\w+)"',clean):
        ts=sorted(inferred[m[1]])
        if not ts:
            # Frame-common handlers; ownership review required in report.
            ts=['Frame'] if m[2]!='OnClick' else ['Button']
        ev=[]
        for t in ts:
            ev+=handlers.get((t,m[2]),[])
            if t in ('PlayerModel','Button','StatusBar'): ev+=handlers.get(('Frame',m[2]),[])
        add('handler',m[2],loc(m.start()),'loaded UI widget usage' if ev else 'UNCONFIRMED',sorted(set(ev))[:4],m[1],ts)
    for m in re.finditer(r'\b(?:register|RegisterEvent)\(\s*"([A-Z_]+)"',clean):
        ev=events.get(m[1],[]); add('event',m[1],loc(m.start()),'generated docs' if ev else 'UNCONFIRMED',ev)
    for m in re.finditer(r'CreateFrame\("\w+",[^\n]*?,\s*"([^"]+)"\)',clean):
        for t in m[1].split(','):
            ev=templates.get(t.strip(),[]); add('template',t.strip(),loc(m.start()),'loaded XML definition' if ev else 'UNCONFIRMED',ev)
    for m in re.finditer(r'"((?:GameFont|NumberFont)\w+)"',clean):
        ev=fontdefs.get(m[1],[]); add('font',m[1],loc(m.start()),'loaded XML definition' if ev else 'UNCONFIRMED',ev)
    for m in re.finditer(r':CreateAnimation\("(\w+)"',clean):
        ev=[n for n in docs if n=='SimpleAnim'+m[1]+'APIDocumentation.lua']
        usage=evidence(r'<'+re.escape(m[1])+r'\b')
        add('animation type',m[1],loc(m.start()),'generated docs and loaded XML' if ev and usage else 'UNCONFIRMED',ev+usage)
    for m in re.finditer(r':SetBlendMode\("(\w+)"',clean):
        ev=evidence(r'alphaMode="'+re.escape(m[1])+r'"|:SetBlendMode\("'+re.escape(m[1])+r'"')
        add('blend mode',m[1],loc(m.start()),'loaded UI usage' if ev else 'UNCONFIRMED',ev)
    if p.name=='Sound.lua':
        part=clean[clean.index('local FALLBACK'):clean.index('local ALIAS')]
        for m in re.finditer(r'"([A-Z][A-Z0-9_]+)"',part):
            ev=evidence(r'\b'+re.escape(m[1])+r'\s*=\s*\d+')
            add('soundkit',m[1],loc(clean.index('local FALLBACK')+m.start()),'loaded UI definition' if ev else 'UNCONFIRMED',ev)

# Usage fallback is weaker, never equated with a definition or runtime success.
for r in rows:
    if r['status']=='UNCONFIRMED' and r['kind'] in ('global','member','dynamic probe'):
        ev=evidence(r'(?<![\w.])'+re.escape(r['name'])+r'\s*\(')
        if ev: r['status']='loaded Blizzard usage ONLY'; r['evidence']=ev
unconfirmed={r['name'] for r in rows if r['status']=='UNCONFIRMED'}
(OUT/'preliminary.json').write_text(json.dumps(rows,indent=2),encoding='utf-8')
print('Primary evidence complete; scanning installed addon usage for '+str(sorted(unconfirmed)),flush=True)
addonhits=collections.defaultdict(list)
if unconfirmed:
    rx=re.compile(r'\b(?:'+'|'.join(re.escape(n) for n in sorted(unconfirmed))+r')\b')
    for p in ADDONS.rglob('*'):
        if p.suffix.lower() not in ('.lua','.xml'): continue
        try: s=read(p)
        except OSError: continue
        for m in rx.finditer(s):
            n=m[0]
            if len(addonhits[n])<4: addonhits[n].append(str(p)+':'+str(s.count('\n',0,m.start())+1))
for r in rows:
    if r['status']=='UNCONFIRMED' and addonhits[r['name']]:
        r['status']='installed-addon usage ONLY'; r['evidence']=addonhits[r['name']]
unique=collections.defaultdict(set)
for r in rows: unique[r['kind'],r['status']].add(r['name'])
counts={k+' / '+s:len(v) for (k,s),v in sorted(unique.items())}
result=dict(scope=[str(p.relative_to(ROOT)) for p in files],loaded_paths=len(loaded),matched_loaded_sources=len(active),counts=counts,items=rows)
(OUT/'results.json').write_text(json.dumps(result,indent=2),encoding='utf-8')
(OUT/'bytecode.txt').write_text('\n'.join(rawlist),encoding='utf-8')
lines=['# Full offline evidence inventory','', 'Build 70938 evidence; target 70959. Loaded source means included in camelot-loaded.txt, not proof of runtime initialization/load-on-demand timing. Receiver inference is conservative and file-local; generated-name matches alone do not certify receiver compatibility.', '', '```json',json.dumps(counts,indent=2),'```','','| Kind | Name | Location | Status | Receiver/types | Evidence |','|---|---|---|---|---|---|']
seen=set()
for r in rows:
    key=tuple(str(r[k]) for k in ('kind','name','location','receiver'))
    if key in seen: continue
    seen.add(key)
    lines.append('| '+' | '.join([r['kind'],r['name'],r['location'],r['status'],str(r['receiver'] or '')+' '+str(r['types'] or ''),'; '.join(r['evidence'])])+' |')
(OUT/'full-results.md').write_text('\n'.join(lines)+'\n',encoding='utf-8')
print(json.dumps(counts,indent=2))
print('Unconfirmed or installed-addon-only:',sorted({r['name'] for r in rows if r['status'] in ('UNCONFIRMED','installed-addon usage ONLY')}))
subprocess.run([sys.executable,'-I',str(Path(__file__).resolve().parent/'finalize.py')],check=True)
