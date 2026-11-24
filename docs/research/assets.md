# Verified client assets

Extracted 2026-11-19; dungeon extension verified 2026-11-20 from **wowf 1.60.1.70959 / Interface 16001**. No game process interaction and no writes under the WoW install. This is static data verification, not an in-client visual/audio test.

## Reproduce

From the repository root (Python 3.10+; Pillow required for BLP conversion):

```powershell
python -I tools/extract/prepare.py
python -I tools/extract/common.py
python -I tools/extract/fetch_classic.py
python -I tools/extract/parse_reference.py
python -I tools/extract/build_assets.py
python -I tools/extract/export_art.py
python -I tools/extract/write_report.py
```

`prepare.py` copies public listfile/DBD/TACTKeys caches from the read-only BiSpector prior art when available; otherwise it downloads public listfile/keys. All caches go to `_scratch/extract/`. DBD definitions are fetched on demand. `export_art.py` accepts extra Interface paths as arguments, parses Lua string paths, rejects traversal, and writes lowercase PNG paths under `tools/emulator/client-art/` (gitignored). No server is needed.

## Method and authority

- Reader modules (`casc.py`, `wdc.py`, `dbd.py`, `tables.py`, `salsa20.py`) copied with credit from BiSpector. CASC chain: `.build.info` → wowf build config → encoding → local indices → BLTE → root. File reads verify content MD5 and reject missing-key chunks.
- File names: wowdev community listfile filtered against **this build's root**. Display → `CreatureDisplayInfo.ModelID` → `CreatureModelData.FileDataID` → listfile path. Each selected model was decoded locally; texture variation references are checked against the root. Some skin payloads are not downloaded locally, so root existence is not a guarantee of offline rendering.
- Every DB2 below matched its exact build and layout in [WoWDBDefs](https://github.com/wowdev/WoWDBDefs). No nearest-build schema fallback was used. No hotfix overlay was applied; these are shipped base-table values.
- Names are not in these DB2s. NPC associations use [CMaNGOS Classic-DB, Full_DB/ClassicDB_1_12_1_z2815.sql.gz](https://github.com/cmangos/classic-db/blob/master/Full_DB/ClassicDB_1_12_1_z2815.sql.gz), `creature_template.Entry/Name/ModelId1`. This public Classic reference cross-check covers **all named bosses below**, but does not prove Forever server NPC assignments. Only the corresponding display/model existence is verified locally.
- AnimationData no longer contains names. Names are cross-referenced to the [CMaNGOS Anim enum](https://github.com/cmangos/mangos-classic/blob/master/src/game/Globals/SharedDefines.h); numeric rows are checked locally. `Attack2H` means `Attack2HTight` (18), `BattleRoar` means `SpellBattleRoar` (55), `Birth` is 127. Do not confuse spell cast 32 with directed cast 53.
- Sound kits come from **this build's own** `Interface/AddOns/Blizzard_SharedXML/Mainline/SoundKitConstants.lua` (discovered using BiSpector's 70938 UI source), and must also exist in SoundKit.db2. Sound files are read locally, not merely found by name.
- [Machine evidence](../../tools/extract/verified-assets.json) records input SHA256s, DB2 layouts, every decoded asset's FDID/path/hash, creature joins, and complete M2 sequence ID sets. `AssetIds.lua` comments give each sound path and each icon/texture FDID.

| DB2 | FileDataID | Rows | Layout |
|---|---:|---:|---|
| CreatureDisplayInfo | 1108759 | 14227 | `7275F5F6` |
| CreatureModelData | 1365368 | 1197 | `0F5449F8` |
| AnimationData | 1375431 | 1806 | `BBF66A3C` |
| SoundKit | 1237434 | 23522 | `A7FB0451` |
| SoundKitEntry | 1237435 | 91847 | `8F82FF7D` |

## Creature mappings

Classic look is retained for creature models below unless noted. **Existing numeric IDs do not imply classic geometry:** Defias and VanCleef now use human HD; Smite uses tauren HD. Character displays require ExtendedDisplayInfo customization/equipment, so use `SetDisplayInfo(display)`, not just `SetModel(model)`. `scale` is the client display scale, not the server NPC scale. Icons are thematic UI choices; candle/claw/gear icons are substitutes where no exact portrait was identified.

Each row is independently checked in CDI/CMD/root. “NPC” is the public Classic reference entry; “—” means archetype selected by model/skin, without an NPC-name claim. Skins are TextureVariationFileDataID listfile names (zero entries omitted).

| Key / NPC name | NPC | Display | ModelID → model FDID | Model path; skin; caveat |
|---|---:|---:|---|---|
| `murloc` / Murloc | 285 | 617 | 31 → 125024 | `creature/murloc/murloc.m2`; sahauginskinblue.blp. |
| `murlocForager` / Murloc Forager | 46 | 441 | 31 → 125024 | `creature/murloc/murloc.m2`; sahauginskin.blp. |
| `murlocCoastrunner` / Murloc Coastrunner | 126 | 983 | 31 → 125024 | `creature/murloc/murloc.m2`; sahauginskinblue.blp. |
| `murlocTidehunter` / Murloc Tidehunter | 127 | 1995 | 31 → 125024 | `creature/murloc/murloc.m2`; sahauginskin.blp. Green/base skin here; use Coastrunner for blue. |
| `murlocOracle` / Murloc Oracle | 517 | 1079 | 31 → 125024 | `creature/murloc/murloc.m2`; sahauginskinblue.blp. |
| `murlocMinorOracle` / Murloc Minor Oracle | 456 | 486 | 31 → 125024 | `creature/murloc/murloc.m2`; sahauginskinblue.blp. |
| `murlocWarrior` / Murloc Warrior | 171 | 1305 | 31 → 125024 | `creature/murloc/murloc.m2`; sahauginskinblue.blp. |
| `oldMurkEye` / Old Murk-Eye | 391 | 5243 | 31 → 125024 | `creature/murloc/murloc.m2`; sahauginskingray.blp. Shares Nightcrawler display; size in Lua is CDI only. |
| `koboldVermin` / Kobold Vermin | 6 | 10913 | 26 → 124691 | `creature/kobold/kobold.m2`; koboldskinnormal.blp. |
| `koboldMiner` / Kobold Miner | 40 | 373 | 26 → 124691 | `creature/kobold/kobold.m2`; koboldskinnormal.blp. |
| `koboldTunneler` / Kobold Tunneler | 475 | 139 | 26 → 124691 | `creature/kobold/kobold.m2`; koboldskinnormal.blp. |
| `koboldGeomancer` / Kobold Geomancer | 476 | 163 | 26 → 124691 | `creature/kobold/kobold.m2`; koboldskinalbino.blp. |
| `goldtooth` / Goldtooth | 327 | 2299 | 26 → 124691 | `creature/kobold/kobold.m2`; koboldskinalbino.blp. Albino skin; not a unique boss mesh. |
| `riverpawGnoll` / Riverpaw Gnoll | 117 | 175 | 123 → 124192 | `creature/gnollmelee/gnollmelee.m2`; riverpawgnollfighterskin.blp. |
| `gnollMystic` / Riverpaw Mystic | 453 | 502 | 122 → 124186 | `creature/gnollcaster/gnollcaster.m2`; riverpawgnollcasterskin.blp. |
| `gnollShaman` / Riverpaw Shaman | 1065 | 204 | 122 → 124186 | `creature/gnollcaster/gnollcaster.m2`; riverpawgnollcasterskin.blp. |
| `hogger` / Hogger | 448 | 384 | 123 → 124192 | `creature/gnollmelee/gnollmelee.m2`; riverpawgnollfighterskin.blp. |
| `timberWolf` / Timber Wolf | 69 | 604 | 43 → 126487 | `creature/wolf/wolf.m2`; wolfskintimber.blp, wolfskintimberalpha.blp. |
| `prowler` / Prowler | 118 | 11415 | 73 → 123388 | `creature/direwolf/direwolf.m2`; direwolfskinlightgrey.blp, direwolfskinlightgreyalpha.blp. |
| `youngForestBear` / Young Forest Bear | 822 | 1006 | 83 → 123040 | `creature/bear/bear.m2`; bearskinbrown.blp. |
| `princess` / Princess | 330 | 8871 | 66 → 123090 | `creature/boar/boar.m2`; boarskinyellow.blp. |
| `mineSpider` / Mine Spider | 43 | 368 | 30 → 124903 | `creature/minespider/minespider.m2`; minespiderskinsteel.blp. |
| `harvestGolem` / Harvest Golem | 36 | 367 | 71 → 124235 | `creature/golemharvest/golemharvest.m2`; harvestgolemskinbrown.blp, harvestgolembitsbrown.blp. |
| `defiasBandit` / Defias Bandit | 116 | 2357 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 3265. |
| `defiasThug` / Defias Thug | 38 | 5035 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 883. |
| `defiasPillager` / Defias Pillager | 589 | 2338 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 865. |
| `defiasConjurer` / Defias Conjurer | 619 | 2329 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 858. |
| `defiasWatchman` / Defias Watchman | 1725 | 184 | 16 → 124553 | `creature/humanthief/humanthief.m2`; humanthiefskin_var2.blp. |
| `edwinVanCleef` / Edwin VanCleef | 639 | 2029 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 641. |
| `mrSmite` / Mr. Smite | 646 | 2026 | 7399 → 968705 | `character/tauren/male/taurenmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 638. |
| `rhahkZor` / Rhahk'Zor | 644 | 14403 | 32 → 125263 | `creature/ogre/ogre.m2`; ogreskinbeige.blp. |
| `sneedsShredder` / Sneed's Shredder | 642 | 1269 | 176 → 124225 | `creature/goblin/goblinshredder.m2`; goblin.blp, goblinshredderskin01.blp, goblinshredderskin02.blp. |
| `sneed` / Sneed | 643 | 7125 | 831 → 119376 | `character/goblin/male/goblinmale.m2`; character customization / embedded textures. ExtendedDisplayInfo 4823. |
| `gilnid` / Gilnid | 1763 | 7124 | 831 → 119376 | `character/goblin/male/goblinmale.m2`; character customization / embedded textures. ExtendedDisplayInfo 4819. |
| `captainGreenskin` / Captain Greenskin | 647 | 7113 | 831 → 119376 | `character/goblin/male/goblinmale.m2`; character customization / embedded textures. ExtendedDisplayInfo 4808. |
| `cookie` / Cookie | 645 | 1305 | 31 → 125024 | `creature/murloc/murloc.m2`; sahauginskinblue.blp. Shares Warrior display; no unique cook model. |
| `fireElemental` / Fire Elemental | 575 | 1405 | 160 → 123934 | `creature/fireelemental/fireelemental.m2`; fireelementalskin.blp. |
| `waterElemental` / Water Elemental | 510 | 525 | 110 → 126426 | `creature/waterelemental/waterelemental.m2`; waterelementalskin.blp. |
| `felhunter` / Felhunter | 417 | 850 | 139 → 123878 | `creature/felhound/felhound.m2`; felhoundskin.blp. |
| `blackWhelp` / Black Dragon Whelp | 441 | 387 | 6 → 123610 | `creature/dragonwhelp/dragonwhelp.m2`; dragonwhelpskinblack.blp. |
| `greenWhelp` / Dreaming Whelp | 741 | 621 | 6 → 123610 | `creature/dragonwhelp/dragonwhelp.m2`; dragonwhelpskingreen.blp. |
| `redWhelp` / Red Whelp | 1042 | 9583 | 6 → 123610 | `creature/dragonwhelp/dragonwhelp.m2`; dragonwhelpskinred.blp. |
| `blackDrake` / Black Drake | 7044 | 6374 | 571 → 123636 | `creature/drake/drake.m2`; drakeskinblack1.blp, drakeskinblack2.blp, drakeskinblack3.blp. |
| `orcPeon` / Peon | 14901 | 10038 | 6838 → 917116 | `character/orc/male/orcmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 6957. |
| `footman` / Hillsbrad Footman | 2268 | 4125 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 1874. |
| `shadowfangMoonwalker` / Shadowfang Moonwalker | 3853 | 729 | 44 → 126511 | `creature/worgen/worgen.m2`; wargenskinwhite.blp. |
| `shadowfangDarksoul` / Shadowfang Darksoul | 3855 | 657 | 44 → 126511 | `creature/worgen/worgen.m2`; wargenskinblack.blp. |
| `shadowfangWolfguard` / Shadowfang Wolfguard | 3854 | 203 | 44 → 126511 | `creature/worgen/worgen.m2`; wargenskinblack.blp. |
| `shadowfangRagetooth` / Shadowfang Ragetooth | 3859 | 736 | 44 → 126511 | `creature/worgen/worgen.m2`; wargenskinblack.blp. |
| `bleakWorg` / Bleak Worg | 3861 | 801 | 43 → 126487 | `creature/wolf/wolf.m2`; wolfskinarctic.blp, wolfskinarcticalpha.blp. |
| `slaveringWorg` / Slavering Worg | 3862 | 11421 | 73 → 123388 | `creature/direwolf/direwolf.m2`; direwolfskindarkblack.blp, direwolfskindarkblackalpha.blp. |
| `lupineHorror` / Lupine Horror | 3863 | 2446 | 171 → 126488 | `creature/wolf/wolf_ghost.m2`; wolfskin_ghost.blp. |
| `rethilgore` / Rethilgore | 3914 | 524 | 44 → 126511 | `creature/worgen/worgen.m2`; wargenskinbrown.blp. Rethilgore and Razorclaw share this display; not a unique boss mesh. |
| `razorclawTheButcher` / Razorclaw the Butcher | 3886 | 524 | 44 → 126511 | `creature/worgen/worgen.m2`; wargenskinbrown.blp. Rethilgore and Razorclaw share this display; not a unique boss mesh. |
| `baronSilverlaine` / Baron Silverlaine | 3887 | 3222 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 1470. Ghost look is a server aura in game; the bare display may render as a plain human. |
| `commanderSpringvale` / Commander Springvale | 4278 | 3223 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 1471. |
| `odoTheBlindwatcher` / Odo the Blindwatcher | 4279 | 522 | 44 → 126511 | `creature/worgen/worgen.m2`; wargenskinblack.blp. |
| `wolfMasterNandos` / Wolf Master Nandos | 3927 | 11179 | 44 → 126511 | `creature/worgen/worgen.m2`; wargenskinbrown.blp. |
| `fenrusTheDevourer` / Fenrus the Devourer | 4274 | 2352 | 73 → 123388 | `creature/direwolf/direwolf.m2`; direwolfskindarkblack.blp, direwolfskindarkblackalpha.blp. |
| `archmageArugal` / Archmage Arugal | 4275 | 2353 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 879. |
| `arugalVoidwalker` / Arugal's Voidwalker | 4627 | 1131 | 162 → 126369 | `creature/voidwalker/voidwalker.m2`; voidwalkerskin.blp. |
| `hauntedServitor` / Haunted Servitor | 3875 | 3229 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 1477. Ghost look is a server aura in game; the bare display may render as a plain human. |
| `wailingGuardsman` / Wailing Guardsman | 3877 | 3226 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 1474. Ghost look is a server aura in game; the bare display may render as a plain human. |
| `tormentedOfficer` / Tormented Officer | 3873 | 3225 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 1473. Ghost look is a server aura in game; the bare display may render as a plain human. |
| `deathswornCaptain` / Deathsworn Captain | 3872 | 3224 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 1472. Ghost look is a server aura in game; the bare display may render as a plain human. |
| `tormentedSpirit` / Tormented Spirit | 1533 | 9534 | 144 → 123014 | `creature/banshee/banshee.m2`; bansheeskin.blp. A Tirisfal Glades ghost (Classic NPC 1533), not a Keep NPC; chosen because the banshee mesh reads as a ghost by itself. |
| `blackfathomMyrmidon` / Blackfathom Myrmidon | 4807 | 4762 | 332 → 125078 | `creature/nagamale/nagamale.m2`; nagamaleskinblack.blp, sirenreflect.blp. |
| `blackfathomSeaWitch` / Blackfathom Sea Witch | 4805 | 4982 | 531 → 125069 | `creature/nagafemale/siren.m2`; sirenskinpurple.blp. |
| `blackfathomTidePriestess` / Blackfathom Tide Priestess | 4802 | 4983 | 531 → 125069 | `creature/nagafemale/siren.m2`; sirenskinpurple.blp. |
| `twilightAcolyte` / Twilight Acolyte | 4809 | 2882 | 5408 → 878772 | `character/dwarf/male/dwarfmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 1187. |
| `twilightAquamancer` / Twilight Aquamancer | 4811 | 2886 | 7200 → 949470 | `character/orc/female/orcfemale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 1191. |
| `murkshallowSnapclaw` / Murkshallow Snapclaw | 4815 | 2835 | 172 → 124790 | `creature/lobstrok/lobstrok.m2`; lobstrokbluegreen.blp. |
| `akumaiFisher` / Aku'mai Fisher | 4824 | 1244 | 173 → 125837 | `creature/seaturtle/seaturtle.m2`; seaturtleskin.blp. |
| `akumaiSnapjaw` / Aku'mai Snapjaw | 4825 | 5026 | 173 → 125837 | `creature/seaturtle/seaturtle.m2`; seaturtleskinred.blp. |
| `ghamooRa` / Ghamoo-ra | 4887 | 5027 | 173 → 125837 | `creature/seaturtle/seaturtle.m2`; seaturtleskinred.blp. |
| `ladySarevess` / Lady Sarevess | 4831 | 4979 | 531 → 125069 | `creature/nagafemale/siren.m2`; sirenskinorange.blp. |
| `gelihast` / Gelihast | 6243 | 1773 | 31 → 125024 | `creature/murloc/murloc.m2`; sahauginskinorange.blp. |
| `twilightLordKelris` / Twilight Lord Kelris | 4832 | 4939 | 6838 → 917116 | `character/orc/male/orcmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 3165. |
| `oldSerrakis` / Old Serra'kis | 4830 | 1816 | 133 → 126153 | `creature/threshadon/threshadon.m2`; threshadonskingreen.blp. |
| `akumai` / Aku'mai | 4829 | 2837 | 62 → 124581 | `creature/hydra/hydra.m2`; hydraskinsilver.blp. |
| `leperGnome` / Leper Gnome | 1211 | 6921 | 6837 → 900914 | `character/gnome/male/gnomemale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 4654. |
| `irradiatedPillager` / Irradiated Pillager | 6329 | 976 | 41 → 126239 | `creature/troglodyte/troglodyte.m2`; troglodyteskingreen.blp. |
| `caverndeepBurrower` / Caverndeep Burrower | 6206 | 830 | 41 → 126239 | `creature/troglodyte/troglodyte.m2`; troglodyteskinpurple.blp. |
| `mechanoTank` / Mechano-Tank | 6225 | 5926 | 671 → 124210 | `creature/gnomespidertank/gnomespidertank.m2`; gnomespidertankskingreen.blp, pilotskin_yellow_01.blp. |
| `darkIronAgent` / Dark Iron Agent | 6212 | 3456 | 5408 → 878772 | `character/dwarf/male/dwarfmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 1712. |
| `grubbis` / Grubbis | 7361 | 6533 | 41 → 126239 | `creature/troglodyte/troglodyte.m2`; troglodyteskingreen.blp. |
| `chomper` / Chomper | 6215 | 4906 | 1 → 123020 | `creature/basilisk/basilisk.m2`; basiliskskinwhite.blp, basiliskcrystalskinjade.blp. |
| `viscousFallout` / Viscous Fallout | 7079 | 5497 | 110 → 126426 | `creature/waterelemental/waterelemental.m2`; waterelementalgreenskin.blp. |
| `electrocutioner6000` / Electrocutioner 6000 | 6235 | 6915 | 671 → 124210 | `creature/gnomespidertank/gnomespidertank.m2`; gnomespidertankskinblack.blp, pilotskin_yellow_01.blp, pilotskin_yellow_01.blp, pilotskin_yellow_01.blp. |
| `crowdPummeler960` / Crowd Pummeler 9-60 | 6229 | 6774 | 771 → 124208 | `creature/gnomespidertank/gnomebot.m2`; gnomespidertankskinred.blp. |
| `mekgineerThermaplugg` / Mekgineer Thermaplugg | 7800 | 6980 | 853 → 124209 | `creature/gnomespidertank/gnomepounder.m2`; gnomespidertankskinred.blp, pilotskin_yellow_01.blp, pilotgoggles_yellow_01.blp. |
| `mechanizedSentry` / Mechanized Sentry | 6233 | 6978 | 852 → 124865 | `creature/mechastrider/gnomemechastrider.m2`; gnomemechastriderskinred.blp. |
| `harvestWatcher` / Harvest Watcher | 114 | 378 | 71 → 124235 | `creature/golemharvest/golemharvest.m2`; harvestgolemskingrey.blp, harvestgolembitsgrey.blp. |
| `murlocTidecaller` / Murloc Tidecaller | 545 | 5293 | 31 → 125024 | `creature/murloc/murloc.m2`; sahauginskin.blp. |
| `wailingBanshee` / Wailing Banshee | 10464 | 8782 | 144 → 123014 | `creature/banshee/banshee.m2`; bansheeskin.blp. |
| `undertakerMordo` / Undertaker Mordo | 1568 | 1582 | 7233 → 959310 | `character/scourge/male/scourgemale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 142. |
| `earthElemental` / archetype (path/skin only) | — | 69 | 69 → 123747 | `creature/elementalearth/elementalearth.m2`; rockelementalskinbrown.blp. |
| `airElemental` / archetype (path/skin only) | — | 5187 | 591 → 122877 | `creature/airelemental/airelemental.m2`; airelementalskin.blp. |
| `skeleton` / archetype (path/skin only) | — | 158 | 70 → 125942 | `creature/skeleton/skeleton.m2`; skeletonskin.blp. |
| `ghoul` / archetype (path/skin only) | — | 137 | 45 → 124160 | `creature/ghoul/ghoul.m2`; ghoulskingrey.blp. |
| `zombie` / archetype (path/skin only) | — | 1200 | 168 → 126570 | `creature/zombie/zombie.m2`; zombieskinblack.blp. |
| `banshee` / archetype (path/skin only) | — | 915 | 144 → 123014 | `creature/banshee/banshee.m2`; bansheeskin.blp. |
| `imp` / archetype (path/skin only) | — | 4449 | 371 → 124622 | `creature/imp/imp.m2`; impskinblack.blp. |
| `voidwalker` / archetype (path/skin only) | — | 1130 | 162 → 126369 | `creature/voidwalker/voidwalker.m2`; voidwalkerskin.blp. |
| `succubus` / archetype (path/skin only) | — | 159 | 37 → 126081 | `creature/succubus/succubus.m2`; succubusnewskinmagenta.blp, succubusskinwingmagenta.blp, succubushairmagenta.blp. |
| `humanPeasant` / archetype (path/skin only) | — | 308 | 74 → 124507 | `creature/humanmalepeasant/humanmalepeasant.m2`; humanmalepeasantlightskin.blp. |
| `gnome` / archetype (path/skin only) | — | 352 | 131 → 124198 | `creature/gnome/gnome.m2`; gnomeskin.blp. |
| `ragefireTrogg` / Ragefire Trogg | 11318 | 11609 | 41 → 126239 | `creature/troglodyte/troglodyte.m2`; troglodyteskinash.blp. |
| `ragefireShaman` / Ragefire Shaman | 11319 | 11610 | 41 → 126239 | `creature/troglodyte/troglodyte.m2`; troglodyteskinash.blp. |
| `earthborer` / Earthborer | 11320 | 11010 | 911 → 126512 | `creature/worm/worm.m2`; wormskinbrown.blp. |
| `moltenElemental` / Molten Elemental | 11321 | 2075 | 69 → 123747 | `creature/elementalearth/elementalearth.m2`; rockelementalskinblack.blp. |
| `searingBladeCultist` / Searing Blade Cultist | 11322 | 11434 | 6838 → 917116 | `character/orc/male/orcmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 8148. |
| `searingBladeEnforcer` / Searing Blade Enforcer | 11323 | 11430 | 6838 → 917116 | `character/orc/male/orcmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 8144. |
| `searingBladeWarlock` / Searing Blade Warlock | 11324 | 11438 | 6838 → 917116 | `character/orc/male/orcmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 8152. |
| `oggleflint` / Oggleflint | 11517 | 11611 | 41 → 126239 | `creature/troglodyte/troglodyte.m2`; troglodyteskinash.blp. |
| `jergoshTheInvoker` / Jergosh the Invoker | 11518 | 11429 | 6838 → 917116 | `character/orc/male/orcmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 8143. |
| `bazzalan` / Bazzalan | 11519 | 2007 | 78 → 125796 | `creature/satyr/satyr.m2`; satyrskinred.blp, satyrskinredalpha.blp. |
| `taragamanTheHungerer` / Taragaman the Hungerer | 11520 | 7970 | 551 → 123870 | `creature/felguard/felguard.m2`; felguardskinblack.blp. |
| `targorrTheDread` / Targorr the Dread | 1696 | 517 | 112 → 125377 | `creature/orcmalewarriorlight/orcmalewarriorlight.m2`; blackrockclanorcwarriorskin.blp. |
| `kamDeepfury` / Kam Deepfury | 1666 | 825 | 5408 → 878772 | `character/dwarf/male/dwarfmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 1713. |
| `dextrenWard` / Dextren Ward | 1663 | 2149 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 747. |
| `defiasCaptive` / Defias Captive | 1707 | 2144 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 742. |
| `defiasConvict` / Defias Convict | 1711 | 2145 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 744. |
| `defiasInmate` / Defias Inmate | 1708 | 2146 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 745. |
| `defiasInsurgent` / Defias Insurgent | 1715 | 2147 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 746. |
| `defiasPrisoner` / Defias Prisoner | 1706 | 2148 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 743. |
| `bazilThredd` / Bazil Thredd | 1716 | 1621 | 7661 → 1011653 | `character/human/male/humanmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 328. |
| `hamhock` / Hamhock | 1717 | 3250 | 33 → 125264 | `creature/ogre/ogremage.m2`; ogreskinyellow.blp. |
| `bruegalIronknuckle` / Bruegal Ironknuckle | 1720 | 2142 | 5408 → 878772 | `character/dwarf/male/dwarfmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 368. |
| `twilightElementalist` / Twilight Elementalist | 4814 | 2890 | 6838 → 917116 | `character/orc/male/orcmale_hd.m2`; character customization / embedded textures. **HD**. ExtendedDisplayInfo 1195. |

No verified NPC named “Defias Captain” was found in the reference; use the verified Watchman/Pirate archetypes or Captain Greenskin as appropriate, without relabeling them as a distinct NPC.

Shadowfang Keep (Revision 5): every NPC requested for the dungeon resolves in this build. The names "Shadowfang Darkweaver" and "Shadowfang Ragefang" are not in the reference; the real Keep worgen are Moonwalker, Darksoul, Wolfguard, Ragetooth, Whitescalp, Glutton and Bloodhowler, so `shadowfangDarksoul` and `shadowfangRagetooth` are used. The ghosts in the Keep (Silverlaine, Haunted Servitor, Wailing Guardsman, Tormented Officer, Deathsworn Captain) are HD human characters whose ghostly look in the live game comes from a server-side aura, so the bare display may show an ordinary human: confirm in the client before relying on it. The voidwalker add uses the voidwalker mesh at display scale 0.6.

## Per-model animations

M2 sequence metadata was read from MD20 headers (unwrapped from MD21 when present), sequence array at header offset 28, 64-byte entries. These are **declared sequence IDs**, not proof of usable animation tracks: aliases, external `.anim` payloads, flags, frame blending and PlayerModel behavior still require client confirmation. Missing IDs must not be assumed playable. [Complete sets for all selected models](../../tools/extract/verified-assets.json) are under `sequences`.

For the requested key models, the table lists **all declared IDs** for compact classic meshes; the human HD row lists requested IDs only because its complete set is much larger. VanCleef and Defias share that same M2, with different character customization.

| Model | Declared IDs |
|---|---|
| `creature/murloc/murloc.m2` | 0, 1, 4, 5, 8, 9, 10, 14, 15, 16, 17, 18, 25, 32, 41, 42, 57, 58, 107, 108, 111, 112, 118, 131, 132, 143, 225 |
| `creature/kobold/kobold.m2` | 0, 1, 4, 5, 9, 10, 16, 17, 32, 48, 49, 62, 106, 110, 136 |
| `creature/gnollmelee/gnollmelee.m2` | 0, 1, 4, 5, 9, 10, 14, 16, 17, 18, 19, 25, 26, 27, 32, 41, 42, 48, 49, 62, 100, 106, 110, 131, 132, 136 |
| `creature/gnollcaster/gnollcaster.m2` | 0, 1, 4, 5, 9, 10, 14, 16, 17, 18, 19, 25, 26, 27, 32, 41, 42, 48, 49, 62, 100, 106, 110, 131, 132, 136 |
| `character/human/male/humanmale_hd.m2` (363 total unique IDs; requested subset) | 0, 1, 4, 5, 8, 9, 10, 14, 16, 17, 18, 19, 25, 26, 51, 52, 53, 54, 55, 60, 67, 68, 69, 74 |
| `creature/dragonwhelp/dragonwhelp.m2` | 0, 1, 4, 5, 9, 10, 16, 32, 51, 52 |

<details><summary>Complete human HD sequence IDs (Defias and VanCleef)</summary>

0, 1, 3, 4, 5, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 83, 84, 85, 87, 88, 89, 90, 91, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 118, 119, 120, 121, 123, 124, 125, 126, 128, 129, 131, 132, 133, 134, 136, 137, 138, 139, 140, 141, 142, 143, 181, 185, 186, 187, 193, 195, 199, 208, 209, 210, 211, 212, 215, 216, 223, 225, 474, 476, 477, 478, 482, 484, 486, 500, 502, 503, 508, 510, 512, 514, 516, 518, 520, 522, 524, 526, 584, 588, 590, 592, 600, 602, 604, 618, 646, 650, 654, 656, 660, 662, 664, 666, 668, 670, 672, 674, 676, 678, 680, 682, 684, 686, 688, 690, 692, 696, 698, 702, 704, 706, 716, 718, 720, 722, 724, 726, 728, 730, 732, 734, 736, 774, 778, 804, 806, 808, 810, 812, 814, 816, 818, 820, 822, 824, 826, 828, 830, 836, 838, 840, 842, 852, 854, 858, 860, 862, 874, 876, 878, 880, 882, 888, 890, 896, 898, 900, 904, 918, 920, 922, 926, 940, 942, 944, 948, 962, 964, 966, 968, 970, 972, 978, 982, 984, 988, 992, 994, 996, 998, 1000, 1002, 1004, 1006, 1034, 1064, 1074, 1076, 1078, 1080, 1088, 1092, 1102, 1104, 1106, 1108, 1110, 1112, 1114, 1116, 1118, 1120, 1122, 1128, 1130, 1132, 1134, 1136, 1138, 1140, 1142, 1144, 1146, 1148, 1150, 1154, 1156, 1158, 1160, 1162, 1178, 1194, 1196, 1200, 1202, 1206, 1208, 1210, 1212, 1214, 1216, 1220, 1222, 1232, 1234, 1236, 1238, 1240, 1242, 1244, 1260, 1272, 1284, 1296, 1300, 1304, 1306, 1308, 1310, 1312, 1314, 1316, 1318, 1320, 1322, 1326, 1330, 1332, 1334, 1338, 1342, 1388, 1392, 1394, 1448, 1488, 1490, 1492, 1716, 1738, 1740, 1742, 1744, 1770, 1772, 1776, 1778, 1780, 1782, 1784, 1786

</details>

### Requested animation names available on key models

| Model | Supported requested names (metadata) |
|---|---|
| murloc | Stand 0, Death 1, Walk 4, Run 5, StandWound 8, CombatWound 9, CombatCritical 10, Stun 14, AttackUnarmed 16, Attack1H 17, Attack2H 18, ReadyUnarmed 25, SpellCast 32 |
| kobold | Stand 0, Death 1, Walk 4, Run 5, CombatWound 9, CombatCritical 10, AttackUnarmed 16, Attack1H 17, SpellCast 32 |
| gnoll melee | Stand 0, Death 1, Walk 4, Run 5, CombatWound 9, CombatCritical 10, Stun 14, AttackUnarmed 16, Attack1H 17, Attack2H 18, Attack2HLoose 19, ReadyUnarmed 25, Ready1H 26, SpellCast 32 |
| Defias / VanCleef | Stand 0, Death 1, Walk 4, Run 5, StandWound 8, CombatWound 9, CombatCritical 10, Stun 14, AttackUnarmed 16, Attack1H 17, Attack2H 18, Attack2HLoose 19, ReadyUnarmed 25, Ready1H 26, SpellPrecastDirected 51, SpellPrecastOmni 52, SpellCastDirected 53, SpellCastOmni 54, BattleRoar 55, EmoteTalk 60, EmoteWave 67, EmoteCheer 68, EmoteDance 69, EmoteRoar 74 |
| whelp | Stand 0, Death 1, Walk 4, Run 5, CombatWound 9, CombatCritical 10, AttackUnarmed 16, SpellCast 32, SpellPrecastDirected 51, SpellPrecastOmni 52 |

Notably, the classic whelp declares no `Dead` 6 or dedicated `Fly` 135; it animates using its own Stand/Walk/Run sequences. The existence of Fly in AnimationData does not add it to the whelp.

## Sounds, icons and UI art

Catalog totals: **130 creatures, 32 animation constants, 120 sound files, 18 sound kits, 76 icon keys, 10 texture keys**. Shared paths export once; the export manifest is `_scratch/extract/art-export.json`.

Creature audio keys cover aggro/attack/wound/death for murloc, kobold, gnoll, wolf, bear, boar, harvest golem, ogre, air/earth/fire/water elementals, skeleton, ghoul, zombie, voidwalker, whelp and dragon. Imp samples use the modern **demonfelimp** voice set, not a verified classic imp linkage. Human male attack/wound/death use character combat sounds. VanCleef has verified aggro and slay lines. Hogger has no separately named sound found; use gnoll audio as a deliberate substitute, not a claim of unique Hogger voice.

Murloc aggro is the classic `mmurlocaggroa.ogg` candidate (not auditioned). `frostImpact` uses the modern revamp Frostbolt impact; `shadowImpact` is a generic warlock shadow impact, **not a positively linked Shadow Bolt spell effect**. Fireball and lightning impact paths name the spell explicitly. UI tick/coin files are resolved from the corresponding SoundKitEntry rows. `comboChime`, `victory`, and `defeat` are chosen reusable effects; suitability/volume has not been auditioned. `LEVELUPSOUND` / `LEVEL_UP` are absent from the selected SoundKitConstants source; use verified `sounds.levelUp` instead.

All seven orb symbols, creature/ability/currency/reward icons and ten UI texture files in the Lua catalog decode with Pillow. Backdrop borders/backgrounds, parchment, portrait mask, status bar, action glow, star, casting spark and highlight are file textures. **No atlas-only texture is used**, so `textures.atlas` is intentionally absent; no unverified atlas names are exported. The prior-art atlases.json remains read-only and is not proof of a 70959 atlas assignment.

## Custom texture format evidence

Prefer **TGA (simple custom RGBA art)** or **BLP (native/compressed game art)**. Read-only installed-addon inventory found 3,630 TGA, 11,986 BLP and 423 PNG files. PNG files alone would not establish support, but installed `EllesmereUIBags/EllesmereUIBags_Bank.lua:216` explicitly calls `bgAtlas:SetTexture("Interface\\AddOns\\EllesmereUI\\media\\modern_blizz.png")`; `EllesmereUIBags_OfflineView.lua:197` similarly calls `SetTexture` on `eui-person.png`. This is evidence of intended PNG use in installed modern addons, **not observed successful rendering in this client**. Do not claim PNG unsupported; keep emulator PNGs separate from production addon art until a user-run client check confirms it. No matching PNG texture usage was found in the extracted Blizzard UI source.

## Remaining client checks

- Render the selected displays, framing/scales, HD character customization/equipment, kobold candle visibility, and named-boss likeness. Client-only data cannot prove the current Forever server uses these same display assignments.
- Test each chosen animation on its actual model; sequence presence does not prove a playable track. Confirm transitions, missing-ID fallback and external animation payload availability.
- Audition sounds, especially murloc aggro, modern imp/Frostbolt/shadow substitutes, chime lengths and victory/defeat volume. Confirm PlaySoundFile/PlaySound behavior and user sound-channel settings.
- Check border insets, parchment tiling, portrait alpha masking, texture blending and custom PNG/TGA/BLP rendering. Emulator PNG decoding does not prove client rendering fidelity.
- `scripts/test.sh`: 200 passed, 0 failed at the 2026-11-20 dungeon extension verification. It checks Lua 5.1 syntax/globals and the existing pure-core tests; it does not verify the game renderer.


## Blackfathom Deeps and Gnomeregan additions

All 26 requested NPC names, including optional Old Serra'kis and Mechanized Sentry, occur in the pinned Classic reference. No requested NPC was missing. ModelId1 is selected; this is not evidence of the Forever server assignment. All selected display rows join to CreatureModelData and locally decoded MD20/MD21 models, with no sequence-parser errors. Every icon and sound below has a root/listfile match and locally read payload recorded by SHA256 in the machine evidence. Icons additionally decode to emulator PNGs. Audio was not auditioned.

HD characters in this addition: Twilight Acolyte (dwarf male), Twilight Aquamancer (orc female), Twilight Lord Kelris (orc male), Leper Gnome (gnome male), and Dark Iron Agent (dwarf male). Use SetDisplayInfo for customization/equipment. Other selected meshes use classic creature paths. Creature skins can be shared across distinct displays; scale is only the client display scale.

Icon names below omit the common interface/icons/ prefix and .blp suffix. Creature evidence gives Classic NPC entry, CMD model ID, and decoded model FileDataID; the main table above includes the skin and ExtendedDisplayInfo values.

| Key | Display | Model path | Icon | Evidence |
|---|---:|---|---|---|
| `blackfathomMyrmidon` | 4762 | `creature/nagamale/nagamale.m2` | `inv_misc_nagamale` | NPC 4807; CMD 332; model FDID 125078 |
| `blackfathomSeaWitch` | 4982 | `creature/nagafemale/siren.m2` | `inv_misc_nagafemale` | NPC 4805; CMD 531; model FDID 125069 |
| `blackfathomTidePriestess` | 4983 | `creature/nagafemale/siren.m2` | `inv_misc_nagafemale` | NPC 4802; CMD 531; model FDID 125069 |
| `twilightAcolyte` | 2882 | `character/dwarf/male/dwarfmale_hd.m2` | `spell_shadow_shadowbolt` | NPC 4809; CMD 5408; model FDID 878772 |
| `twilightAquamancer` | 2886 | `character/orc/female/orcfemale_hd.m2` | `spell_frost_summonwaterelemental` | NPC 4811; CMD 7200; model FDID 949470 |
| `murkshallowSnapclaw` | 2835 | `creature/lobstrok/lobstrok.m2` | `ability_hunter_pet_crab` | NPC 4815; CMD 172; model FDID 124790 |
| `akumaiFisher` | 1244 | `creature/seaturtle/seaturtle.m2` | `ability_hunter_pet_turtle` | NPC 4824; CMD 173; model FDID 125837 |
| `akumaiSnapjaw` | 5026 | `creature/seaturtle/seaturtle.m2` | `ability_hunter_pet_turtle` | NPC 4825; CMD 173; model FDID 125837 |
| `ghamooRa` | 5027 | `creature/seaturtle/seaturtle.m2` | `ability_hunter_pet_turtle` | NPC 4887; CMD 173; model FDID 125837 |
| `ladySarevess` | 4979 | `creature/nagafemale/siren.m2` | `inv_misc_nagafemale` | NPC 4831; CMD 531; model FDID 125069 |
| `gelihast` | 1773 | `creature/murloc/murloc.m2` | `inv_misc_head_murloc_01` | NPC 6243; CMD 31; model FDID 125024 |
| `twilightLordKelris` | 4939 | `character/orc/male/orcmale_hd.m2` | `spell_shadow_shadowbolt` | NPC 4832; CMD 6838; model FDID 917116 |
| `oldSerrakis` | 1816 | `creature/threshadon/threshadon.m2` | `ability_hunter_pet_crocolisk` | NPC 4830; CMD 133; model FDID 126153 |
| `akumai` | 2837 | `creature/hydra/hydra.m2` | `achievement_boss_bazil_akumai` | NPC 4829; CMD 62; model FDID 124581 |
| `leperGnome` | 6921 | `character/gnome/male/gnomemale_hd.m2` | `achievement_character_gnome_male` | NPC 1211; CMD 6837; model FDID 900914 |
| `irradiatedPillager` | 976 | `creature/troglodyte/troglodyte.m2` | `inv_misc_monsterclaw_04` | NPC 6329; CMD 41; model FDID 126239 |
| `caverndeepBurrower` | 830 | `creature/troglodyte/troglodyte.m2` | `inv_misc_monsterclaw_04` | NPC 6206; CMD 41; model FDID 126239 |
| `mechanoTank` | 5926 | `creature/gnomespidertank/gnomespidertank.m2` | `inv_gizmo_01` | NPC 6225; CMD 671; model FDID 124210 |
| `darkIronAgent` | 3456 | `character/dwarf/male/dwarfmale_hd.m2` | `achievement_character_dwarf_male` | NPC 6212; CMD 5408; model FDID 878772 |
| `grubbis` | 6533 | `creature/troglodyte/troglodyte.m2` | `inv_misc_monsterclaw_04` | NPC 7361; CMD 41; model FDID 126239 |
| `chomper` | 4906 | `creature/basilisk/basilisk.m2` | `inv_misc_monsterscales_03` | NPC 6215; CMD 1; model FDID 123020 |
| `viscousFallout` | 5497 | `creature/waterelemental/waterelemental.m2` | `inv_misc_slime_01` | NPC 7079; CMD 110; model FDID 126426 |
| `electrocutioner6000` | 6915 | `creature/gnomespidertank/gnomespidertank.m2` | `spell_nature_lightningshield` | NPC 6235; CMD 671; model FDID 124210 |
| `crowdPummeler960` | 6774 | `creature/gnomespidertank/gnomebot.m2` | `inv_gizmo_01` | NPC 6229; CMD 771; model FDID 124208 |
| `mekgineerThermaplugg` | 6980 | `creature/gnomespidertank/gnomepounder.m2` | `inv_gizmo_01` | NPC 7800; CMD 853; model FDID 124209 |
| `mechanizedSentry` | 6978 | `creature/mechastrider/gnomemechastrider.m2` | `inv_gizmo_01` | NPC 6233; CMD 852; model FDID 124865 |
| `harvestWatcher` | 378 | `creature/golemharvest/golemharvest.m2` | `spell_shadow_animatedead` | NPC 114; CMD 71; model FDID 124235 |
| `murlocTidecaller` | 5293 | `creature/murloc/murloc.m2` | `inv_misc_head_murloc_01` | NPC 545; CMD 31; model FDID 125024 |
| `wailingBanshee` | 8782 | `creature/banshee/banshee.m2` | `achievement_halloween_ghost_01` | NPC 10464; CMD 144; model FDID 123014 |
| `undertakerMordo` | 1582 | `character/scourge/male/scourgemale_hd.m2` | `spell_shadow_animatedead` | NPC 1568; CMD 7233; model FDID 959310 |

### Family and effect icons

| Key | Icon path | FileDataID | Evidence |
|---|---|---:|---|
| `naga` | `interface/icons/inv_misc_nagamale.blp` | 1391617 | Build root, listfile, decoded BLP/PNG |
| `nagaFemale` | `interface/icons/inv_misc_nagafemale.blp` | 1391616 | Build root, listfile, decoded BLP/PNG |
| `turtle` | `interface/icons/ability_hunter_pet_turtle.blp` | 132199 | Build root, listfile, decoded BLP/PNG |
| `turtleShell` | `interface/icons/inv_misc_fish_turtle_01.blp` | 133935 | Build root, listfile, decoded BLP/PNG |
| `hydra` | `interface/icons/achievement_boss_bazil_akumai.blp` | 236403 | Build root, listfile, decoded BLP/PNG |
| `hydraFigurine` | `interface/icons/trade_archaeology_whitehydrafigurine.blp` | 463493 | Build root, listfile, decoded BLP/PNG |
| `trogg` | `interface/icons/inv_misc_monsterclaw_04.blp` | 134297 | Build root, listfile, decoded BLP/PNG |
| `troggWeapon` | `interface/icons/inv_mace_1h_troggking_c_01.blp` | 2564349 | Build root, listfile, decoded BLP/PNG |
| `mechanical` | `interface/icons/inv_gizmo_01.blp` | 132995 | Build root, listfile, decoded BLP/PNG |
| `mechanicalGear` | `interface/icons/inv_misc_gear_01.blp` | 134063 | Build root, listfile, decoded BLP/PNG |
| `ooze` | `interface/icons/inv_misc_slime_01.blp` | 134437 | Build root, listfile, decoded BLP/PNG |
| `oozeGreen` | `interface/icons/inv_misc_slime_02.blp` | 134438 | Build root, listfile, decoded BLP/PNG |
| `bomb` | `interface/icons/inv_misc_bomb_01.blp` | 133709 | Build root, listfile, decoded BLP/PNG |
| `bombBundle` | `interface/icons/inv_misc_bomb_02.blp` | 133710 | Build root, listfile, decoded BLP/PNG |
| `flood` | `interface/icons/spell_frost_summonwaterelemental.blp` | 135861 | Build root, listfile, decoded BLP/PNG |
| `electricShock` | `interface/icons/spell_nature_lightningshield.blp` | 136051 | Build root, listfile, decoded BLP/PNG |
| `crab` | `interface/icons/ability_hunter_pet_crab.blp` | 132186 | Build root, listfile, decoded BLP/PNG |
| `threshadon` | `interface/icons/ability_hunter_pet_crocolisk.blp` | 132187 | Build root, listfile, decoded BLP/PNG |
| `gnomePortrait` | `interface/icons/achievement_character_gnome_male.blp` | 236446 | Build root, listfile, decoded BLP/PNG |
| `darkIron` | `interface/icons/achievement_character_dwarf_male.blp` | 236444 | Build root, listfile, decoded BLP/PNG |
| `basilisk` | `interface/icons/inv_misc_monsterscales_03.blp` | 134305 | Build root, listfile, decoded BLP/PNG |

### Family and effect sounds

Existing murlocAggro and murlocAttack remain available with their original values; see AssetIds.lua for the exact paths and IDs. New family sounds use the original named creature folders. Mechanical uses gnomepounder robot samples; this does not establish each robot NPC's sound linkage. Ooze uses classic slime samples even though Viscous Fallout has a water-elemental model. Explosion, waterSplash and electricShock are reusable effects, not verified dungeon spell-to-sound assignments.

| Key | FileDataID | Path | Evidence |
|---|---:|---|---|
| `nagaAggro` | 556119 | `sound/creature/naga/nagaaggro.ogg` | Build root, listfile, decoded CASC payload/hash |
| `nagaAttack` | 556109 | `sound/creature/naga/nagaattacka.ogg` | Build root, listfile, decoded CASC payload/hash |
| `nagaDeath` | 556121 | `sound/creature/naga/nagadeath.ogg` | Build root, listfile, decoded CASC payload/hash |
| `nagaFemaleAggro` | 556122 | `sound/creature/nagafemale/nagafemaleaggro.ogg` | Build root, listfile, decoded CASC payload/hash |
| `nagaFemaleAttack` | 556125 | `sound/creature/nagafemale/nagafemaleattacka.ogg` | Build root, listfile, decoded CASC payload/hash |
| `nagaFemaleDeath` | 556130 | `sound/creature/nagafemale/nagafemaledeatha.ogg` | Build root, listfile, decoded CASC payload/hash |
| `turtleAggro` | 559878 | `sound/creature/seaturtle/seaturtleaggroa.ogg` | Build root, listfile, decoded CASC payload/hash |
| `turtleAttack` | 559876 | `sound/creature/seaturtle/seaturtleattacka.ogg` | Build root, listfile, decoded CASC payload/hash |
| `turtleDeath` | 559874 | `sound/creature/seaturtle/seaturtledeatha.ogg` | Build root, listfile, decoded CASC payload/hash |
| `hydraAggro` | 552315 | `sound/creature/hydra/mhydraaggroa.ogg` | Build root, listfile, decoded CASC payload/hash |
| `hydraAttack` | 552309 | `sound/creature/hydra/mhydraattacka.ogg` | Build root, listfile, decoded CASC payload/hash |
| `hydraDeath` | 552313 | `sound/creature/hydra/mhydradeatha.ogg` | Build root, listfile, decoded CASC payload/hash |
| `troggAggro` | 562772 | `sound/creature/troglodyte/mtroglodyteaggroa.ogg` | Build root, listfile, decoded CASC payload/hash |
| `troggAttack` | 562778 | `sound/creature/troglodyte/mtroglodyteattacka.ogg` | Build root, listfile, decoded CASC payload/hash |
| `troggDeath` | 562780 | `sound/creature/troglodyte/mtroglodytedeatha.ogg` | Build root, listfile, decoded CASC payload/hash |
| `gnomeAggro` | 550357 | `sound/creature/gnome/gnomeaggroa.ogg` | Build root, listfile, decoded CASC payload/hash |
| `gnomeAttack` | 550360 | `sound/creature/gnome/gnomeattacka.ogg` | Build root, listfile, decoded CASC payload/hash |
| `gnomeDeath` | 550358 | `sound/creature/gnome/gnomedeatha.ogg` | Build root, listfile, decoded CASC payload/hash |
| `mechanicalAttack` | 550483 | `sound/creature/gnomepounder/gnomepounderattacka.ogg` | Build root, listfile, decoded CASC payload/hash |
| `mechanicalDeath` | 550487 | `sound/creature/gnomepounder/gnomepounderdeath.ogg` | Build root, listfile, decoded CASC payload/hash |
| `oozeAggro` | 560696 | `sound/creature/slime/mslimeaggroa.ogg` | Build root, listfile, decoded CASC payload/hash |
| `oozeAttack` | 560699 | `sound/creature/slime/mslimeattacka.ogg` | Build root, listfile, decoded CASC payload/hash |
| `oozeDeath` | 560700 | `sound/creature/slime/mslimedeatha.ogg` | Build root, listfile, decoded CASC payload/hash |
| `explosion` | 568528 | `sound/spells/smallexplosions_generic_01.ogg` | Build root, listfile, decoded CASC payload/hash |
| `waterSplash` | 540233 | `sound/character/footsteps/enterwatersplash/enterwatermediuma.ogg` | Build root, listfile, decoded CASC payload/hash |
| `electricShock` | 566331 | `sound/doodad/fx_electricitysparkmedium_01.ogg` | Build root, listfile, decoded CASC payload/hash |

### Selection caveats

- `leperGnome`: ModelId1 is the male variant; the reference also lists 6922, 6923 and 6924. This NPC is entry 1211, not the distinct Captured Leper Gnome.
- `twilightAcolyte`: ModelId1 selected; reference alternatives are 2883, 2884 and 2885.
- `twilightAquamancer`: ModelId1 selected; reference alternatives are 2887, 2888 and 2889.
- `chomper`: Basilisk companion of Grubbis, not a trogg.
- `akumaiFisher`: A turtle despite its name, not a humanoid fisher.
- `akumaiSnapjaw`: Turtle model; shares its mesh with the other turtles.
- `oldSerrakis`: Optional threshadon boss; icon is a thematic crocolisk substitute.
- `trogg`: Claw icon is a thematic substitute, not a trogg portrait.
- `mechanical`: Gnome pounder attack/death samples are reusable robot effects, not verified voice assignments for every machine.
- `gnome`: Creature gnome audio, not player character exertions or a named Leper Gnome voice assignment.
- `electricShock`: Electricity spark effect, not a verified spell-to-sound link.
- `waterSplash`: Medium water-entry footstep splash reused for flood feedback.
- `hydraFigurine`: Archaeology figurine icon, a stylized hydra fallback.
- `murkshallowSnapclaw`: Classic reference display resolves to the lobstrok (lobster-like crab) mesh, not creature/crab. The crab icon is thematic.
- `viscousFallout`: Classic reference display resolves to a green water elemental, not the slime mesh. Ooze icon/audio are thematic feedback.
- `blackfathomSeaWitch`: Sea Witch and Tide Priestess use the same siren mesh and purple skin with distinct display rows.
- `blackfathomTidePriestess`: Shares purple siren mesh/skin with Sea Witch, not a unique priestess model.
- `ghamooRa`: Shares red sea turtle mesh/skin with Akumai Snapjaw, with a distinct display scale.
- `grubbis`: Shares green troglodyte mesh/skin with Irradiated Pillager, with a distinct display scale.
- `harvestWatcher`: Lore pass: the contract Harvest Watcher's own display; the Harvest Reaper form uses Harvest Reaper 379.
- `murlocTidecaller`: Lore pass: the Tidecaller's own display, replacing Old Murk-Eye's.
- `wailingBanshee`: Lore pass: the Stratholme Wailing Banshee's own display, replacing Tormented Spirit's.
- `undertakerMordo`: Lore pass: a Forsaken (Undead player mesh) worker for the Forsaken Gravedigger, replacing the Scourge zombie 1200. The HD outfit (CreatureDisplayInfoExtra 142) needs a client check.

No running client interaction was used. Remaining checks are in-client framing, character customization, animation playback, and audio suitability/volume.


## Material evolution asset evidence (#35)

All 36 forms deliberately reuse the closest verified model and portrait: their base creature's.
`tools/extract/evolution-assets.json` records display ids, model and icon file ids, sizes and
SHA-256 hashes. `verify_evolutions.py` resolves the same aliases as UI/Models, follows cached
CreatureDisplayInfo -> CreatureModelData, and reads the model and portrait from the local CASC
without changing the client. The cache is from 1.60.1.70959; the installed CASC is now
1.60.1.71037, recorded separately in the evidence. No file ids were invented.

Distinct skins and portraits for each form would make collection cards easier to distinguish.
In particular Winter Wolf would benefit from an arctic wolf skin, Ember Miner from a fiery
kobold skin and Rime Elemental from an icy water skin. These need their own client evidence
and emulator art before replacing the current fallbacks.


## Distinct material-form art (#50)

`tools/extract/evolution_art.json` is the reviewed input for all 36 forms. Run
`python -I tools/extract/build_evolution_art.py` (or the existing `verify_evolutions.py`
entry point) to generate Content/EvolutionArt.lua, evolution-assets.json and the ignored
emulator portrait PNGs. It reads current local CASC and exact layout-matched CDI/CMD,
then verifies the model and icon payloads. It checks texture references against the
client root and records local skin hashes when available. A missing local skin is
reported as `inRoot=true, locallyCached=false`, not as a decoded payload.

The new evidence supersedes #35's reused-base art evidence: all 36 displays and icons
differ from their bases, across 22 distinct model files. No unchanged-display fallback
was needed. Four forms change only the display scale (Ore Hauler, Ember Miner, Blazing
Elemental and Surging Elemental); all other selections change a mesh, skin or outfit.
There are 31 unique skin payloads in the root but absent from local CASC indices.
All 36 icon files and 22 model files were decoded and hashed. No file ids were invented.

The live tables are build 1.60.1.71037 with layouts 7275F5F6 and 0F5449F8; the public
definitions match those layouts although that build number is not yet listed. Selected
rows are decoded rows, not encrypted placeholders. Evidence includes table diagnostics,
source-input SHA-256, base display, changed visual fields, skin references and M2 sequences.
HD outfit references are also resolved through CreatureDisplayInfoExtra (layout 4D9FE25C,
exact build definition), with the decoded race/sex and baked-material resource ids recorded.
Classic NPC names guided candidate selection; custom form names are game content and
do not claim a Forever server NPC assignment. The emulator renders icons and placeholder
models, so native model framing, outfits and streamed skins still require client checks.


## Ragefire Chasm and the Stockade (#69)

`tools/extract/dungeon_assets.json` lists 23 more displays, read from the local CASC (wowf 1.60.1.71037) by
`build_assets.py` like every row above: the 11 Ragefire Chasm enemies, the 11 Stockade enemies and the Twilight
Elementalist display the Twilight Invoker wears. Five are meshes no verified display used before (worm, satyr,
felguard, orcmalewarriorlight, ogremage); each model was decoded and its sequence ids recorded. No read failed and
no substitute was needed. The HD humanoids among them carry the same client caveat as every HD humanoid.

## Wailing Caverns (#76)

`dungeon_assets.json` lists 23 more displays, each the NPC's own Classic `ModelId1`, read from the local CASC (wowf
1.60.1.71091) by `build_assets.py`, and 12 icons. Nine are meshes no verified display used before (raptor, crocodile,
serpent, bogbeast, windserpent, faeriedragon, thunderlizard, and the night elf male and female HD humanoids); each model
was decoded and its sequence ids recorded. Threshadon, seaturtle, murloc and taurenmale_hd were known. The forms use the
Deviate Moccasin (4305) and Cobrahn Snake Form (4435) rows; Boahn (4212) is the Fanglord's display, and the Disciple of
Naralex (1941) stands on the stage during the song. Naralex (4216) is verified but nothing shows him yet. Every model file was in the local client, so no substitute was
needed; the skins are not in the local indices, as for every creature we ship (they stream). `AssetIds.lua` gained the 23
rows and 12 icons, every older row unchanged. `verified-assets.json` gained them too, with the #73 holiday rows that were in
`dungeon_assets.json` but not yet in the snapshot (48 joins, 20 sequence sets, 24 icons and 43 verified files in all).

## Zones, part A (#70)

`tools/extract/dungeon_assets.json` lists 44 more displays, read from the local CASC (wowf 1.60.1.71037) by
`build_assets.py` like every row above: one row per enemy of Loch Modan, Silverpine Forest and Redridge Mountains, each
the NPC's own Classic `ModelId1`. None is a new mesh: every model file was already among the verified ones (kobold,
troglodyte, ogre, gnollmelee, gnollcaster, direwolf, worgen, ghoul, banshee, boar, murloc, humanmale_hd, orcmale_hd), so
no new sequence set was recorded. Seven rows reuse a display an earlier row already had (163, 729, 915, 1079, 1305, 5243,
and 160 twice) under the zone NPC's own name. The Dalaran mages and the Blackrock orcs are HD humanoids and carry the
same client caveat as every HD humanoid. `verified-assets.json` gained the 44 creature joins.

## Zones, part B (#70)

`dungeon_assets.json` lists 15 more displays for Duskwood and the Wetlands, each the NPC's own Classic `ModelId1`, and four
icons (`achievement_zone_duskwood`, `achievement_zone_wetlands_01`, and the Nightbane and Bluegill icons). None is a new mesh
(ghoul, direwolf, worgen, murloc, dwarfmale_hd, orcmale_hd). Five rows reuse a display an earlier row already had (11179
Wolf Master Nandos, 736 Shadowfang Ragetooth, 203 Shadowfang Wolfguard, 506 Murloc Flesheater, 486 Murloc Minor Oracle)
under the zone NPC's own name. At integration `build_assets.py` regenerated `AssetIds.lua` from both parts' rows on wowf
1.60.1.71091 (from the cached DB2 tables in `_scratch/extract`), and every older row came out unchanged; the file's header now
names 71091. `verified-assets.json` is part A's snapshot extended with part B's 15 creature joins, 4 icons and 4 verified
files, and the new `dungeon_assets.json` input hash; its `buildNotes` record the build.
