"""Build verified Lua assets and evidence from the local client, without client input.
CASC/WDC/DBD readers copied from BiSpector; see their header credits.
Prerequisites: python -I tools/extract/common.py, fetch_classic.py, parse_reference.py.
"""
import sys,json,re,struct,hashlib
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from common import context, OUT, REPO
c,P=context(); D=json.loads((OUT/'tables.json').read_text()); P={int(f):p for f,p in P.items()}; bypath={p:f for f,p in P.items()}
EXTRA=json.loads((Path(__file__).resolve().parent/'dungeon_assets.json').read_text())
verified={}
def read(f):
 r=c.read_fdid(f)
 if r.missing_key_chunks: raise ValueError(('encrypted',f))
 verified[f]={'path':P.get(f),'bytes':len(r.data),'sha256':hashlib.sha256(r.data).hexdigest()}
 return r.data
def path(p):
 p=p.lower().replace('\\','/'); p=p if p.endswith(('.blp','.tga','.m2')) else p+'.blp'
 f=bypath.get(p)
 if not f: return None
 read(f); return p[:-4].replace('/','\\')
icons={}
choices={
'fire':'spell_fire_flamebolt','frost':'spell_frost_frostbolt02','nature':'spell_nature_lightning','holy':'spell_holy_holybolt','shadow':'spell_shadow_shadowbolt','heal':'spell_nature_healingtouch','blight':'spell_nature_nullifydisease',
'murloc':'inv_misc_head_murloc_01','kobold':'achievement_boss_kobold','gnoll':'inv_misc_monsterclaw_04','wolf':'ability_hunter_pet_wolf','bear':'ability_hunter_pet_bear','boar':'ability_hunter_pet_boar','spider':'ability_hunter_pet_spider','golem':'spell_shadow_animatedead','defias':'inv_misc_bandana_03','ogre':'inv_misc_head_ogre_01','fireElemental':'spell_fire_elemental_totem','waterElemental':'spell_frost_summonwaterelemental_2','earthElemental':'spell_nature_earthelemental_totem','airElemental':'spell_nature_invisibilitytotem','skeleton':'spell_shadow_raisedead','undead':'spell_shadow_animatedead','imp':'spell_shadow_summonimp','voidwalker':'spell_shadow_summonvoidwalker','felhunter':'spell_shadow_summonfelhunter','succubus':'spell_shadow_summonsuccubus','dragon':'inv_misc_head_dragon_01','whelp':'inv_misc_head_dragon_01','peon':'achievement_character_orc_male','gold':'inv_misc_coin_01','xp':'xp_icon','chest':'inv_misc_treasurechest01a','evolution':'inv_misc_gem_diamond_02','frostNova':'spell_frost_frostnova','chainHeal':'spell_nature_healingwavegreater','totem':'spell_nature_stoneskintotem','powerWordShield':'spell_holy_powerwordshield','lightningBolt':'spell_nature_lightning','fireball':'spell_fire_flamebolt','curse':'spell_shadow_curseofmannoroth','poison':'spell_nature_corrosivebreath','shieldWall':'ability_warrior_shieldwall','battleShout':'ability_warrior_battleshout',
# Revision 5 (Shadowfang Keep)
'worgen':'ability_worgen_darkflight','ghost':'achievement_halloween_ghost_01','arugal':'achievement_boss_archmagearugal','paladin':'ability_paladin_hammeroftherighteous'}
fallbacks={'kobold':'inv_misc_candle_01','ogre':'inv_misc_monsterhead_02','xp':'inv_misc_book_09','peon':'inv_axe_04','golem':'inv_misc_gear_01'}
choices.update(EXTRA['icons'])
for k,n in choices.items():
 p=path('interface/icons/'+n)
 if not p and k in fallbacks: p=path('interface/icons/'+fallbacks[k])
 if p: icons[k]=p
 else: print('MISSING ICON',k,n)
textures={}
for k,p in {'dialogBorder':'DialogFrame/UI-DialogBox-Border','dialogBackground':'DialogFrame/UI-DialogBox-Background','tooltipBorder':'Tooltips/UI-Tooltip-Border','parchment':'AchievementFrame/UI-Achievement-Parchment-Horizontal','portraitMask':'CharacterFrame/TempPortraitAlphaMask','statusBar':'TargetingFrame/UI-StatusBar','actionGlow':'Buttons/UI-ActionButton-Border','star':'Cooldown/star4','castingSpark':'CastingBar/UI-CastingBar-Spark','buttonHighlight':'Buttons/UI-Common-MouseHilight'}.items():
 v=path('interface/'+p)
 if v: textures[k]=v
 else: print('MISSING TEXTURE',k,p)
N=json.loads((OUT/'npc.json').read_text()); N={r[1]:r for r in N}
creatures={}; evidence=[]; sequences={}
def creature(key,name=None,id=None,icon=None):
 npc=N.get(name) if name else None
 id=id or (npc[2] if npc else None)
 if str(id) not in D['CreatureDisplayInfo']: print('MISSING DISPLAY',key,id);return
 r=D['CreatureDisplayInfo'][str(id)]; m=D['CreatureModelData'][str(r['ModelID'])]; f=m['FileDataID']; model=P.get(f)
 if not model: print('MISSING MODEL',key,f);return
 raw=read(f)
 skins=[P.get(x,str(x)) for x in r['TextureVariationFileDataID'] if x]
 for x in r['TextureVariationFileDataID']:
  if x and x not in P: raise ValueError(('skin not in root', x))
 creatures[key]={'display':id,'model':model.replace('/','\\'),'scale':r['CreatureModelScale'],'icon':icons.get(icon)}
 evidence.append([key,name or 'archetype (path/skin only)',npc[0] if npc else None,id,r['ModelID'],f,model,skins,r['ExtendedDisplayInfoID']])
 if model not in sequences:
  try:
   if raw[:4]==b'MD21':
    size=struct.unpack_from('<I',raw,4)[0]; raw=raw[8:8+size]
   assert raw[:4]==b'MD20',raw[:4]
   count,offset=struct.unpack_from('<II',raw,28)
   assert offset+count*64<=len(raw),(count,offset,len(raw))
   seq=[struct.unpack_from('<HH',raw,offset+64*i) for i in range(count)]
   sequences[model]={'fdid':f,'ids':sorted(set(a for a,b in seq)),'subsequenceCount':len(seq)}
  except Exception as ex: sequences[model]={'error':str(ex)}
for key,name,icon in [
('murloc','Murloc','murloc'),('murlocForager','Murloc Forager','murloc'),('murlocCoastrunner','Murloc Coastrunner','murloc'),('murlocTidehunter','Murloc Tidehunter','murloc'),('murlocOracle','Murloc Oracle','murloc'),('murlocMinorOracle','Murloc Minor Oracle','murloc'),('murlocWarrior','Murloc Warrior','murloc'),('oldMurkEye','Old Murk-Eye','murloc'),('koboldVermin','Kobold Vermin','kobold'),('koboldMiner','Kobold Miner','kobold'),('koboldTunneler','Kobold Tunneler','kobold'),('koboldGeomancer','Kobold Geomancer','kobold'),('goldtooth','Goldtooth','kobold'),('riverpawGnoll','Riverpaw Gnoll','gnoll'),('gnollMystic','Riverpaw Mystic','gnoll'),('gnollShaman','Riverpaw Shaman','gnoll'),('hogger','Hogger','gnoll'),('timberWolf','Timber Wolf','wolf'),('prowler','Prowler','wolf'),('youngForestBear','Young Forest Bear','bear'),('princess','Princess','boar'),('mineSpider','Mine Spider','spider'),('harvestGolem','Harvest Golem','golem'),('defiasBandit','Defias Bandit','defias'),('defiasThug','Defias Thug','defias'),('defiasPillager','Defias Pillager','defias'),('defiasConjurer','Defias Conjurer','defias'),('defiasWatchman','Defias Watchman','defias'),('edwinVanCleef','Edwin VanCleef','defias'),('mrSmite','Mr. Smite','ogre'),('rhahkZor',"Rhahk'Zor",'ogre'),('sneedsShredder',"Sneed's Shredder",'golem'),('sneed','Sneed','peon'),('gilnid','Gilnid','peon'),('captainGreenskin','Captain Greenskin','peon'),('cookie','Cookie','murloc'),('fireElemental','Fire Elemental','fireElemental'),('waterElemental','Water Elemental','waterElemental'),('felhunter','Felhunter','felhunter'),('blackWhelp','Black Dragon Whelp','whelp'),('greenWhelp','Dreaming Whelp','whelp'),('redWhelp','Red Whelp','whelp'),('blackDrake','Black Drake','dragon'),('orcPeon','Peon','peon'),('footman','Hillsbrad Footman','shieldWall')]: creature(key,name,icon=icon)
# Revision 5 (Shadowfang Keep): named NPCs from the Classic reference (creature_template.ModelId1), each
# resolved in this build's CDI/CMD like the rows above. The HD-human ghosts (Silverlaine, Servitor, Guardsman,
# Officer, Captain) get their translucent look from a server aura in game, so the bare display may render as a
# plain human; Tormented Spirit (a Tirisfal Glades ghost) is the banshee mesh and reads as a ghost on its own.
for key,name,icon in [('shadowfangMoonwalker','Shadowfang Moonwalker','worgen'),('shadowfangDarksoul','Shadowfang Darksoul','worgen'),('shadowfangWolfguard','Shadowfang Wolfguard','worgen'),('shadowfangRagetooth','Shadowfang Ragetooth','worgen'),('bleakWorg','Bleak Worg','wolf'),('slaveringWorg','Slavering Worg','wolf'),('lupineHorror','Lupine Horror','wolf'),('rethilgore','Rethilgore','worgen'),('razorclawTheButcher','Razorclaw the Butcher','worgen'),('baronSilverlaine','Baron Silverlaine','ghost'),('commanderSpringvale','Commander Springvale','paladin'),('odoTheBlindwatcher','Odo the Blindwatcher','worgen'),('wolfMasterNandos','Wolf Master Nandos','worgen'),('fenrusTheDevourer','Fenrus the Devourer','wolf'),('archmageArugal','Archmage Arugal','arugal'),('arugalVoidwalker',"Arugal's Voidwalker",'voidwalker'),('hauntedServitor','Haunted Servitor','ghost'),('wailingGuardsman','Wailing Guardsman','ghost'),('tormentedOfficer','Tormented Officer','ghost'),('deathswornCaptain','Deathsworn Captain','ghost'),('tormentedSpirit','Tormented Spirit','ghost')]: creature(key,name,icon=icon)
for entry in EXTRA['creatures']:
 if entry['name'] not in N: raise ValueError(('missing reference NPC',entry))
 if N[entry['name']][0:3:2] != [entry['npc'],entry['display']]:
  raise ValueError(('changed Classic reference assignment',entry))
 if entry['key'] in creatures: raise ValueError(('duplicate creature key',entry['key']))
 creature(entry['key'],entry['name'],icon=entry['icon'])
 if entry['key'] not in creatures or not creatures[entry['key']]['icon']:
  raise ValueError(('unverified requested creature/icon',entry))
 model=creatures[entry['key']]['model'].replace('\\','/')
 if 'error' in sequences[model]: raise ValueError(('invalid requested model',entry,sequences[model]))
for k,id,icon in [('earthElemental',69,'earthElemental'),('airElemental',5187,'airElemental'),('skeleton',158,'skeleton'),('ghoul',137,'undead'),('zombie',1200,'undead'),('banshee',915,'undead'),('imp',4449,'imp'),('voidwalker',1130,'voidwalker'),('succubus',159,'succubus'),('humanPeasant',308,'defias'),('gnome',352,'peon')]: creature(k,id=id,icon=icon)
anims={'Stand':0,'Death':1,'Spell':2,'Walk':4,'Run':5,'Dead':6,'StandWound':8,'CombatWound':9,'CombatCritical':10,'Stun':14,'AttackUnarmed':16,'Attack1H':17,'Attack2H':18,'Attack2HLoose':19,'ReadyUnarmed':25,'Ready1H':26,'SpellPrecast':31,'SpellCast':32,'SpellCastArea':33,'SpellPrecastDirected':51,'SpellPrecastOmni':52,'SpellCastDirected':53,'SpellCastOmni':54,'BattleRoar':55,'EmoteTalk':60,'EmoteWave':67,'EmoteCheer':68,'EmoteDance':69,'EmoteRoar':74,'Birth':127,'Fly':135,'DragonSpitFly':184}
anims={k:v for k,v in anims.items() if str(v) in D['AnimationData']}
sounds={}
def sound(k,p):
 f=bypath.get(p)
 if f:
  read(f);sounds[k]=f
 else:print('MISSING SOUND',k,p)
for key,folder in {'murloc':'murloc','kobold':'kobold','gnoll':'gnoll','wolf':'wolf','bear':'bear','boar':'boar','harvestGolem':'harvestgolem','ogre':'ogre','airElemental':'elementalair','earthElemental':'elementalearth','fireElemental':'elementalfire','waterElemental':'waterelemental','skeleton':'skeleton','ghoul':'ghoul','zombie':'zombie','imp':'demonfelimp','voidwalker':'voidwalker','whelp':'dragonwhelp','dragon':'dragons'}.items():
 files=sorted(p for p in bypath if p.startswith('sound/creature/'+folder+'/') and p.endswith(('.ogg','.wav')))
 for action in ['aggro','attack','wound','death']:
  match=[p for p in files if action in p.split('/')[-1] and not any(t in p.split('/')[-1] for t in ['critical','crit','preaggro','stage'])]
  if match:sound(key+action.title(),match[0])
for k,p in {'vanCleefAggro':'sound/creature/edwinvancleef/edwinvancleefaggro01.ogg','vanCleefSlay':'sound/creature/edwinvancleef/edwinvancleefslay01.ogg','fireImpact':'sound/spells/fireballimpacta.ogg','frostImpact':'sound/spells/spell_ma_revamp_frostbolt_impact_01.ogg','natureImpact':'sound/spells/lightningboltimpact.ogg','holyImpact':'sound/spells/holylight_low_head.ogg','shadowImpact':'sound/spells/spell_wl_shadow_impact_01.ogg','levelUp':'sound/interface/levelup.ogg','questComplete':'sound/interface/iquestcomplete.ogg','victory':'sound/interface/pvpvictoryalliancemono.ogg','defeat':'sound/interface/ui_petbattle_defeat01.ogg','comboChime':'sound/spells/fx_chimeelemental_sun_01.ogg'}.items(): sound(k,p)
for k,p in EXTRA['sounds'].items():
 sound(k,p)
 if k not in sounds: raise ValueError(('unverified requested sound',k,p))
# UI constants: read this build's own file; prior art supplies discovery, not authority.
skpath='interface/addons/blizzard_sharedxml/mainline/soundkitconstants.lua'
sk=read(bypath[skpath]).decode('utf8')
(OUT/'SoundKitConstants.lua').write_text(sk)
want=['IG_MAINMENU_OPEN','IG_MAINMENU_CLOSE','IG_CHARACTER_INFO_TAB','U_CHAT_SCROLL_BUTTON','LEVELUPSOUND','LEVEL_UP','IG_QUEST_LIST_COMPLETE','LOOT_WINDOW_COIN_SOUND','IG_BACKPACK_COIN_SELECT','IG_BACKPACK_COIN_OK','IG_BACKPACK_COIN_CANCEL','READY_CHECK','RAID_WARNING','ALARM_CLOCK_WARNING_3','PVP_THROUGH_QUEUE','UI_EPICLOOT_TOAST','UI_RAID_BOSS_DEFEATED',
 # #55 Gizzik's Prize-o-Matic: the capsule's roll and landing, and the 3-star fanfare.
 'UI_BONUS_LOOT_ROLL_START','UI_BONUS_LOOT_ROLL_END','UI_LEGENDARY_LOOT_TOAST']
constants={k:int(v) for k,v in re.findall(r'^\s*(\w+)\s*=\s*(\d+)',sk,re.M)}
kits={k:constants[k] for k in want if k in constants and str(constants[k]) in D['SoundKit']}
for key,kit in [('orbTick','U_CHAT_SCROLL_BUTTON'),('coin','LOOT_WINDOW_COIN_SOUND')]:
 entries=[r for r in D['SoundKitEntry'].values() if r['SoundKitID']==kits[kit] and r['FileDataID'] in P]
 if entries: read(entries[0]['FileDataID']);sounds[key]=entries[0]['FileDataID']
# Human combat Foley is character, not creature audio.
for act in ['attack','wound','death']:
 files=sorted(p for p in bypath if p.startswith('sound/character/human/male/') and 'male' in p and 'female' not in p and act in p.split('/')[-1] and 'crit' not in p)
 if files:sound('humanMale'+act.title(),files[0])
lines=['local ADDON, ns = ...','-- Generated by tools/extract/build_assets.py; verified local CASC wowf '+c.version+'.','-- Icons are thematic UI symbols, not evidence of NPC identity. See docs/research/assets.md.','ns.AssetIds = {','    creatures = {']
def q(s):return json.dumps(s)
for k,r in creatures.items():
 lines.append('        %s = { display = %d, model = %s, scale = %.9g, icon = %s }, -- CDI -> CMD; %s'%(k,r['display'],q(r['model']),r['scale'],q(r['icon']) if r['icon'] else 'nil',r['model']))
lines+=['    },']
for section,values in [('anims',anims),('sounds',sounds),('soundKits',kits),('icons',icons),('textures',textures)]:
 lines+=['    '+section+' = {']
 for k,v in values.items():
  comment={'anims':'AnimationData.db2; names: CMaNGOS Anim enum','sounds':P.get(v,'') if isinstance(v,int) else '', 'soundKits':'SoundKitConstants.lua + SoundKit.db2','icons':'CASC file '+str(bypath.get(v.replace('\\','/')+'.blp')) if isinstance(v,str) else '', 'textures':'CASC file '+str(bypath.get(v.replace('\\','/')+'.blp')) if isinstance(v,str) else ''}[section]
  lines.append('        %s = %s, -- %s'%(k,q(v) if isinstance(v,str) else v,comment))
 lines+=['    },']
lines+=['}','']
(REPO/'PuzzlesPeons/Content').mkdir(parents=True,exist_ok=True)
(REPO/'PuzzlesPeons/Content/AssetIds.lua').write_text('\n'.join(lines),encoding='utf8')
(OUT/'evidence.json').write_text(json.dumps({'build':c.version,'creatures':evidence,'sequences':sequences,'verified':verified,'anims':anims,'sounds':sounds,'soundKits':kits,'icons':icons,'textures':textures,'dungeonInputs':EXTRA},indent=2))
print('CREATURES',len(creatures),'ANIMS',len(anims),'SOUNDS',len(sounds),'KITS',len(kits),'ICONS',len(icons),'TEXTURES',len(textures))
print('SEQUENCE ERRORS',[(m,r) for m,r in sequences.items() if 'error' in r])


