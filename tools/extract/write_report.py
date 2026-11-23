"""Regenerate the research note and compact checked-in evidence snapshot."""
import sys,json,hashlib
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from common import OUT,REPO
E=json.loads((OUT/'evidence.json').read_text()); status=json.loads((OUT/'table-status.json').read_text())
E['tables']=status
E['inputHashes']={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in [OUT/'net/listfile.csv',OUT/'classic.sql.gz',OUT/'anims.txt',REPO/'tools/extract/dungeon_assets.json']}
(REPO/'tools/extract/verified-assets.json').write_text(json.dumps(E,indent=2),encoding='utf8')
lines=['# Verified client assets', '', 'Extracted 2026-11-19; dungeon extension verified 2026-11-20 from **wowf 1.60.1.70959 / Interface 16001**. No game process interaction and no writes under the WoW install. This is static data verification, not an in-client visual/audio test.', '',
'## Reproduce', '', 'From the repository root (Python 3.10+; Pillow required for BLP conversion):', '', '```powershell', 'python -I tools/extract/prepare.py', 'python -I tools/extract/common.py', 'python -I tools/extract/fetch_classic.py', 'python -I tools/extract/parse_reference.py', 'python -I tools/extract/build_assets.py', 'python -I tools/extract/export_art.py', 'python -I tools/extract/write_report.py', '```', '',
'`prepare.py` copies public listfile/DBD/TACTKeys caches from the read-only BiSpector prior art when available; otherwise it downloads public listfile/keys. All caches go to `_scratch/extract/`. DBD definitions are fetched on demand. `export_art.py` accepts extra Interface paths as arguments, parses Lua string paths, rejects traversal, and writes lowercase PNG paths under `tools/emulator/client-art/` (gitignored). No server is needed.', '',
'## Method and authority', '',
'- Reader modules (`casc.py`, `wdc.py`, `dbd.py`, `tables.py`, `salsa20.py`) copied with credit from BiSpector. CASC chain: `.build.info` → wowf build config → encoding → local indices → BLTE → root. File reads verify content MD5 and reject missing-key chunks.',
'- File names: wowdev community listfile filtered against **this build\'s root**. Display → `CreatureDisplayInfo.ModelID` → `CreatureModelData.FileDataID` → listfile path. Each selected model was decoded locally; texture variation references are checked against the root. Some skin payloads are not downloaded locally, so root existence is not a guarantee of offline rendering.',
'- Every DB2 below matched its exact build and layout in [WoWDBDefs](https://github.com/wowdev/WoWDBDefs). No nearest-build schema fallback was used. No hotfix overlay was applied; these are shipped base-table values.',
'- Names are not in these DB2s. NPC associations use [CMaNGOS Classic-DB, Full_DB/ClassicDB_1_12_1_z2815.sql.gz](https://github.com/cmangos/classic-db/blob/master/Full_DB/ClassicDB_1_12_1_z2815.sql.gz), `creature_template.Entry/Name/ModelId1`. This public Classic reference cross-check covers **all named bosses below**, but does not prove Forever server NPC assignments. Only the corresponding display/model existence is verified locally.',
'- AnimationData no longer contains names. Names are cross-referenced to the [CMaNGOS Anim enum](https://github.com/cmangos/mangos-classic/blob/master/src/game/Globals/SharedDefines.h); numeric rows are checked locally. `Attack2H` means `Attack2HTight` (18), `BattleRoar` means `SpellBattleRoar` (55), `Birth` is 127. Do not confuse spell cast 32 with directed cast 53.',
'- Sound kits come from **this build\'s own** `Interface/AddOns/Blizzard_SharedXML/Mainline/SoundKitConstants.lua` (discovered using BiSpector\'s 70938 UI source), and must also exist in SoundKit.db2. Sound files are read locally, not merely found by name.',
'- [Machine evidence](../../tools/extract/verified-assets.json) records input SHA256s, DB2 layouts, every decoded asset\'s FDID/path/hash, creature joins, and complete M2 sequence ID sets. `AssetIds.lua` comments give each sound path and each icon/texture FDID.', '', '| DB2 | FileDataID | Rows | Layout |', '|---|---:|---:|---|']
for n,r in status.items():lines.append(f"| {n} | {r['fdid']} | {r['rows']} | `{r['layout_hash']}` |")
lines += ['', '## Creature mappings', '',
'Classic look is retained for creature models below unless noted. **Existing numeric IDs do not imply classic geometry:** Defias and VanCleef now use human HD; Smite uses tauren HD. Character displays require ExtendedDisplayInfo customization/equipment, so use `SetDisplayInfo(display)`, not just `SetModel(model)`. `scale` is the client display scale, not the server NPC scale. Icons are thematic UI choices; candle/claw/gear icons are substitutes where no exact portrait was identified.', '',
'Each row is independently checked in CDI/CMD/root. “NPC” is the public Classic reference entry; “—” means archetype selected by model/skin, without an NPC-name claim. Skins are TextureVariationFileDataID listfile names (zero entries omitted).', '', '| Key / NPC name | NPC | Display | ModelID → model FDID | Model path; skin; caveat |', '|---|---:|---:|---|---|']
for key,name,npc,id,mid,f,model,skins,extended in E['creatures']:
 skin=', '.join(Path(s).name for s in skins) or 'character customization / embedded textures'
 note=' **HD**.' if '_hd.m2' in model else ''
 if extended:note+=f' ExtendedDisplayInfo {extended}.'
 if key=='murlocTidehunter':note+=' Green/base skin here; use Coastrunner for blue.'
 if key=='cookie':note+=' Shares Warrior display; no unique cook model.'
 if key=='goldtooth':note+=' Albino skin; not a unique boss mesh.'
 if key=='oldMurkEye':note+=' Shares Nightcrawler display; size in Lua is CDI only.'
 if key in ('baronSilverlaine','hauntedServitor','wailingGuardsman','tormentedOfficer','deathswornCaptain'):note+=' Ghost look is a server aura in game; the bare display may render as a plain human.'
 if key=='tormentedSpirit':note+=' A Tirisfal Glades ghost (Classic NPC 1533), not a Keep NPC; chosen because the banshee mesh reads as a ghost by itself.'
 if key in ('rethilgore','razorclawTheButcher'):note+=' Rethilgore and Razorclaw share this display; not a unique boss mesh.'
 lines.append(f'| `{key}` / {name} | {npc or "—"} | {id} | {mid} → {f} | `{model}`; {skin}.{note} |')
lines += ['', 'No verified NPC named “Defias Captain” was found in the reference; use the verified Watchman/Pirate archetypes or Captain Greenskin as appropriate, without relabeling them as a distinct NPC.', '',
'Shadowfang Keep (Revision 5): every NPC requested for the dungeon resolves in this build. The names "Shadowfang Darkweaver" and "Shadowfang Ragefang" are not in the reference; the real Keep worgen are Moonwalker, Darksoul, Wolfguard, Ragetooth, Whitescalp, Glutton and Bloodhowler, so `shadowfangDarksoul` and `shadowfangRagetooth` are used. The ghosts in the Keep (Silverlaine, Haunted Servitor, Wailing Guardsman, Tormented Officer, Deathsworn Captain) are HD human characters whose ghostly look in the live game comes from a server-side aura, so the bare display may show an ordinary human: confirm in the client before relying on it. The voidwalker add uses the voidwalker mesh at display scale 0.6.', '',
'## Per-model animations', '',
'M2 sequence metadata was read from MD20 headers (unwrapped from MD21 when present), sequence array at header offset 28, 64-byte entries. These are **declared sequence IDs**, not proof of usable animation tracks: aliases, external `.anim` payloads, flags, frame blending and PlayerModel behavior still require client confirmation. Missing IDs must not be assumed playable. [Complete sets for all selected models](../../tools/extract/verified-assets.json) are under `sequences`.', '',
'For the requested key models, the table lists **all declared IDs** for compact classic meshes; the human HD row lists requested IDs only because its complete set is much larger. VanCleef and Defias share that same M2, with different character customization.', '', '| Model | Declared IDs |', '|---|---|']
for model,r in E['sequences'].items():
 if model in ['creature/murloc/murloc.m2','creature/kobold/kobold.m2','creature/gnollmelee/gnollmelee.m2','creature/gnollcaster/gnollcaster.m2','creature/gnoll/gnoll.m2','character/human/male/humanmale_hd.m2','creature/dragonwhelp/dragonwhelp.m2']:
  ids=r['ids'];label=''
  if 'humanmale_hd' in model:
   label=f" ({len(ids)} total unique IDs; requested subset)";ids=sorted(set(ids)&set(E['anims'].values()))
  lines.append(f'| `{model}`{label} | '+', '.join(map(str,ids))+' |')
lines += ['', '<details><summary>Complete human HD sequence IDs (Defias and VanCleef)</summary>', '', ', '.join(map(str,E['sequences']['character/human/male/humanmale_hd.m2']['ids'])), '', '</details>']
lines += ['', '### Requested animation names available on key models', '', '| Model | Supported requested names (metadata) |', '|---|---|']
for key,model in [('murloc','creature/murloc/murloc.m2'),('kobold','creature/kobold/kobold.m2'),('gnoll melee','creature/gnollmelee/gnollmelee.m2'),('Defias / VanCleef','character/human/male/humanmale_hd.m2'),('whelp','creature/dragonwhelp/dragonwhelp.m2')]:
 ids=E['sequences'][model]['ids'];lines.append('| '+key+' | '+', '.join(k+' '+str(v) for k,v in E['anims'].items() if v in ids)+' |')
lines += ['', 'Notably, the classic whelp declares no `Dead` 6 or dedicated `Fly` 135; it animates using its own Stand/Walk/Run sequences. The existence of Fly in AnimationData does not add it to the whelp.', '',
'## Sounds, icons and UI art', '',
f"Catalog totals: **{len(E['creatures'])} creatures, {len(E['anims'])} animation constants, {len(E['sounds'])} sound files, {len(E['soundKits'])} sound kits, {len(E['icons'])} icon keys, {len(E['textures'])} texture keys**. Shared paths export once; the export manifest is `_scratch/extract/art-export.json`.", '',
'Creature audio keys cover aggro/attack/wound/death for murloc, kobold, gnoll, wolf, bear, boar, harvest golem, ogre, air/earth/fire/water elementals, skeleton, ghoul, zombie, voidwalker, whelp and dragon. Imp samples use the modern **demonfelimp** voice set, not a verified classic imp linkage. Human male attack/wound/death use character combat sounds. VanCleef has verified aggro and slay lines. Hogger has no separately named sound found; use gnoll audio as a deliberate substitute, not a claim of unique Hogger voice.', '',
'Murloc aggro is the classic `mmurlocaggroa.ogg` candidate (not auditioned). `frostImpact` uses the modern revamp Frostbolt impact; `shadowImpact` is a generic warlock shadow impact, **not a positively linked Shadow Bolt spell effect**. Fireball and lightning impact paths name the spell explicitly. UI tick/coin files are resolved from the corresponding SoundKitEntry rows. `comboChime`, `victory`, and `defeat` are chosen reusable effects; suitability/volume has not been auditioned. `LEVELUPSOUND` / `LEVEL_UP` are absent from the selected SoundKitConstants source; use verified `sounds.levelUp` instead.', '',
'All seven orb symbols, creature/ability/currency/reward icons and ten UI texture files in the Lua catalog decode with Pillow. Backdrop borders/backgrounds, parchment, portrait mask, status bar, action glow, star, casting spark and highlight are file textures. **No atlas-only texture is used**, so `textures.atlas` is intentionally absent; no unverified atlas names are exported. The prior-art atlases.json remains read-only and is not proof of a 70959 atlas assignment.', '',
'## Custom texture format evidence', '',
'Prefer **TGA (simple custom RGBA art)** or **BLP (native/compressed game art)**. Read-only installed-addon inventory found 3,630 TGA, 11,986 BLP and 423 PNG files. PNG files alone would not establish support, but installed `EllesmereUIBags/EllesmereUIBags_Bank.lua:216` explicitly calls `bgAtlas:SetTexture("Interface\\\\AddOns\\\\EllesmereUI\\\\media\\\\modern_blizz.png")`; `EllesmereUIBags_OfflineView.lua:197` similarly calls `SetTexture` on `eui-person.png`. This is evidence of intended PNG use in installed modern addons, **not observed successful rendering in this client**. Do not claim PNG unsupported; keep emulator PNGs separate from production addon art until a user-run client check confirms it. No matching PNG texture usage was found in the extracted Blizzard UI source.', '',
'## Remaining client checks', '',
'- Render the selected displays, framing/scales, HD character customization/equipment, kobold candle visibility, and named-boss likeness. Client-only data cannot prove the current Forever server uses these same display assignments.',
'- Test each chosen animation on its actual model; sequence presence does not prove a playable track. Confirm transitions, missing-ID fallback and external animation payload availability.',
'- Audition sounds, especially murloc aggro, modern imp/Frostbolt/shadow substitutes, chime lengths and victory/defeat volume. Confirm PlaySoundFile/PlaySound behavior and user sound-channel settings.',
'- Check border insets, parchment tiling, portrait alpha masking, texture blending and custom PNG/TGA/BLP rendering. Emulator PNG decoding does not prove client rendering fidelity.',
'- `scripts/test.sh`: 200 passed, 0 failed at the 2026-11-20 dungeon extension verification. It checks Lua 5.1 syntax/globals and the existing pure-core tests; it does not verify the game renderer.', '']
# Keep dungeon evidence reproducible alongside the general catalog.
extra=E['dungeonInputs']; keys={r['key'] for r in extra['creatures']}
lines += ['', '## Blackfathom Deeps and Gnomeregan additions', '',
'All 26 requested NPC names, including optional Old Serra\'kis and Mechanized Sentry, occur in the pinned Classic reference. No requested NPC was missing. ModelId1 is selected; this is not evidence of the Forever server assignment. All selected display rows join to CreatureModelData and locally decoded MD20/MD21 models, with no sequence-parser errors. Every icon and sound below has a root/listfile match and locally read payload recorded by SHA256 in the machine evidence. Icons additionally decode to emulator PNGs. Audio was not auditioned.', '',
'HD characters in this addition: Twilight Acolyte (dwarf male), Twilight Aquamancer (orc female), Twilight Lord Kelris (orc male), Leper Gnome (gnome male), and Dark Iron Agent (dwarf male). Use SetDisplayInfo for customization/equipment. Other selected meshes use classic creature paths. Creature skins can be shared across distinct displays; scale is only the client display scale.', '',
'Icon names below omit the common interface/icons/ prefix and .blp suffix. Creature evidence gives Classic NPC entry, CMD model ID, and decoded model FileDataID; the main table above includes the skin and ExtendedDisplayInfo values.', '',
'| Key | Display | Model path | Icon | Evidence |', '|---|---:|---|---|---|']
for key,name,npc,display,mid,fdid,model,skins,extended in E['creatures']:
 if key in keys:
  icon=next(x['icon'] for x in extra['creatures'] if x['key']==key)
  icon=E['icons'][icon].replace('\\','/').split('/')[-1]
  lines.append(f'| `{key}` | {display} | `{model}` | `{icon}` | NPC {npc}; CMD {mid}; model FDID {fdid} |')
lines += ['', '### Family and effect icons', '', '| Key | Icon path | FileDataID | Evidence |', '|---|---|---:|---|']
by_path={v['path']:f for f,v in E['verified'].items()}
for key in extra['icons']:
 path=E['icons'][key].replace('\\','/')+'.blp'
 lines.append(f'| `{key}` | `{path}` | {by_path[path]} | Build root, listfile, decoded BLP/PNG |')
lines += ['', '### Family and effect sounds', '',
'Existing murlocAggro and murlocAttack remain available with their original values; see AssetIds.lua for the exact paths and IDs. New family sounds use the original named creature folders. Mechanical uses gnomepounder robot samples; this does not establish each robot NPC\'s sound linkage. Ooze uses classic slime samples even though Viscous Fallout has a water-elemental model. Explosion, waterSplash and electricShock are reusable effects, not verified dungeon spell-to-sound assignments.', '',
'| Key | FileDataID | Path | Evidence |', '|---|---:|---|---|']
for key,path in extra['sounds'].items():
 lines.append(f"| `{key}` | {E['sounds'][key]} | `{path}` | Build root, listfile, decoded CASC payload/hash |")
lines += ['', '### Selection caveats', '']
for key,note in extra['notes'].items(): lines.append(f'- `{key}`: {note}')
lines += ['', 'No running client interaction was used. Remaining checks are in-client framing, character customization, animation playback, and audio suitability/volume.', '']
dest=REPO/'docs/research/assets.md';dest.parent.mkdir(parents=True,exist_ok=True);dest.write_text('\n'.join(lines),encoding='utf8')
print('Wrote',dest)
