<img src="assets/icon.svg" width="64" height="64" alt="">

# Puzzles & Peons

A Puzzle & Dragons style orb puzzle RPG that runs inside the WoW Forever client. Collect murlocs, kobolds, gnolls,
elementals, Defias, worgen and dragons, build a team of five with a borrowed helper, and fight through miniature dungeons by dragging one orb
across the board. Every orb it passes swaps along the way, and matches, cascades and combos power your creatures' attacks.

## What is in it

- Twenty dungeons: Elwynn Forest (Hogger), Westfall (Foe Reaper 4000), Ragefire Chasm (the Searing Blade cult and
  Taragaman the Hungerer), the Deadmines (Rhahk'Zor, Gilnid, Edwin VanCleef), Shadowfang Keep (Arugal and his curses),
  Wailing Caverns (druids who turn into serpents, and a song that wakes Naralex), Blackfathom Deeps (water that rises around your orbs), the Stockade (a prison riot whose cell doors lock your orbs),
  Razorfen Kraul (quilboar who wall off your drag path with thorns), Gnomeregan (bombs that tick down on your board), the
  Scarlet Monastery's four wings (the Graveyard, the Library, the Armory and the Cathedral, where zealots hit harder side by
  side and Whitemane raises Mograine if you let her), Razorfen Downs (ring the gong with Holy orbs to call Tuten'kash early)
  and Uldaman (Archaedas wakes his stone guardians as he weakens). Each one you beat opens the next. After that comes the
  endgame for 4-star teams: Zul'Farrak (hold the pyramid stairs against waves of trolls with Sergeant Bly's crew, who then
  turn on you), Maraudon (poison seeps into the board until you defeat Celebras, who is freed and fights beside you), the
  Sunken Temple (light the statues in the right order to call Atal'alarion, and match Heal to drain Hakkar's blood before it
  fills) and Blackrock Depths (a random challenger in the Ring of Law, then Emperor Thaurissan, who has to fall before Princess
  Moira steps in to heal him).
- Thirteen zones beside the dungeons. In the Eastern Kingdoms, Loch Modan and Silverpine Forest open after Elwynn Forest, Redridge Mountains after
  Ragefire Chasm, Duskwood and the Wetlands after the Deadmines, Hillsbrad Foothills after the Stockade, and the Arathi
  Highlands and Stranglethorn Vale (ending in the Gurubashi Arena) after Gnomeregan. In Kalimdor, Durotar opens after Elwynn
  Forest, the Barrens after Westfall, the Stonetalon Mountains after the Stockade, and Ashenvale and Thousand Needles (ending
  in the race on the Shimmering Flats) after Razorfen Kraul. Each is a short chain of stages through the zone's places, with a named rare or quest boss at the end of
  every stage. They are optional and never hold the dungeons back, and Home lists them under a heading for each continent.
- The Proving Grounds: a scored dungeon that opens after Shadowfang Keep. Every win earns a rank from C to S, and a new
  best score pays a Candle once a week.
- Ranking Tournaments: a new scored dungeon each week, the same for everyone, sometimes with a team rule such as No Fire.
  Your best score goes to guildmates and friends who run the addon, and a board ranks you among them. Every grade pays
  Commendations, and A and S also pay a Candle.
- Holidays: while one of nine WoW festivals runs, it brings a three-stage event dungeon and a limited recruit. They are the
  Lunar Festival, Love is in the Air, Noblegarden, Children's Week, the Midsummer Fire Festival, Brewfest, Hallow's End,
  Pilgrim's Bounty and Winter Veil, and each pays its Candles again every year.
- A Heroic version of every dungeon. It opens when you earn the Cleared medal and adds one visible twist, such as Blight
  orbs falling in or a shorter move timer, for 1.5 times the XP and gold.
- Three starter squads that play differently: Murloc family stacking, Kobold big Fire matches, and Peon rainbow matches.
- Leader and helper skills (your slot-1 leader and the helper you borrow for slot 6 both count), actives, and recruits that drop from defeated enemies.
- Evolution: most creatures evolve at level 12 for gold and either a boss trophy or a material of their colour. Three of
  them choose between two forms. Two forms evolve once more late in the game: the Kobold squad's Candle Guard into the Candle
  Captain when its limit breaks have taken it to level 40, and the Peon squad's Shire Steward into the Shire Marshal after one
  limit break, at level 45.
- Upgrades: materials and gold raise a creature's level cap and add points to its HP, ATK and RCV.
- Creature Book: every creature in the game, with what you own and what you have met so far.
- Guild helpers: guildmates who run the addon each share one creature, and you can borrow one as your helper for a run.
- Recruitment contracts (after Westfall) let you pick the creature you want. Win runs to complete it, with no luck needed.
- Medals for each dungeon (Cleared, Swift, Restricted and Heroic) pay gold and count toward your contract.
- Camp XP: creatures left off your team still earn a share of every run, so your bench keeps up.
- Tomes of Knowledge: from Adventurer Rank 50, the Darkmoon Faire, bounties, the Quartermaster and the Scribe give tomes you
  can feed to any creature for XP, and late dungeons sometimes drop one.
- Supplies: potions you buy with gold and bring on a run. Using one costs no turn.
- Candles: a second currency you earn by playing WoW. Kills that give experience, quests, new levels and areas fill a meter,
  and dungeon bosses, raid bosses and battlegrounds pay at once. First clears, medals and your first win each day pay too.
  Nothing is sold and no run costs a Candle.
- Recruit draws: 5 Candles for one creature from a pool of 2-star and 3-star recruits. The Recruit screen lists the pool
  and every rate, and a 3-star is certain by the 15th draw.
- Candle shop: on the Recruit screen's Shop tab, 2 Candles buy a material of the colour you pick and 1 Candle
  buys three of a supply. Both are also earned by playing, so Candles only save time.
- Continue: when your team falls you can stand up again for 2 Candles, with full HP and binds and debuffs cleared, up to
  twice per run. A continued run cannot earn the Swift medal.
- Up to five saved teams. Switch between them on the Team screen or Home; the Restricted medal tooltip says which team qualifies.
- Built for interruptions: close it any time, even mid-drag. Your run is saved after every move and survives `/reload` and
  logout. It hides itself when you enter combat.

## Install

Copy the `PuzzlesPeons` folder into `World of Warcraft\_forever_\Interface\AddOns\`, or from a shell in this repo run:

```sh
tools/install.sh "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns"     # --dry-run to preview
```

Then restart the client (a brand-new addon folder may not appear after `/reload`) and type `/pp`.

To update, run the same command again and `/reload`. Your progress lives in `WTF\Account\<account>\SavedVariables\PuzzlesPeons.lua`
and carries over to the new version.

## Commands

| | |
|---|---|
| `/pp` or `/peons` | open or close the window (also the AddOn compartment button on the minimap) |
| `/pp candles` | how many Candles you have and how full the meter is |
| `/pp check` | self-test of textures, creature models, animations and APIs. The report is saved for troubleshooting |
| `/pp check sound` | the same, plus a test of each sound (you will hear short clips) |
| `/pp reset window` | recentre the window and reset its scale |
| Drag the title bar or the corner grip | move or scale the window |
| Esc | close. A drag in progress is committed if you already swapped an orb |

## How to play

Hold the left mouse button on an orb and move: it swaps with every orb it passes, diagonals included. The timer starts on
the first swap. Let go to resolve. Three or more in a line match, touching matches of one colour are one combo, and every
extra combo raises your damage. Each creature attacks when its own colour is matched, and 5 or more orbs in one match hits
every enemy. Heal orbs heal, and Blight orbs are junk that enemies make.

Watch each enemy's countdown and its intent, click an enemy to target it, and click a creature card with a glowing border to
use its skill. Skills and supplies cost no turn.

## Status

This is the first playable milestone. It has been verified offline with Lua unit tests, a browser and Node emulator that
runs the addon's real Lua against an emulated WoW UI API, and scripted end-to-end playthroughs. It has never been run in the
real WoW Forever client. 3D models, sounds, text fit and the true drag feel are unverified there. `docs/CLIENT_CHECKS.md` is
the checklist for the first real session, and it starts with a five-minute smoke test.

## Development

```sh
bash scripts/test.sh                                  # lint + Lua 5.1 unit tests
cd tools/emulator && pnpm install && cd ../..         # once
node --test tools/emulator/test/                      # emulator tests
node tools/qa/scenarios.mjs                           # UI scenarios through the real screens
node tools/qa/playthrough.mjs kobold elwynn 2         # headless end-to-end runs with real drags
node tools/emulator/build.mjs                         # then open tools/emulator/dist/index.html (file://)
bash tools/qa/shots_all.sh <name>                     # screenshots into _scratch/out/<name>/
bash scripts/lua.sh tools/sim/sim.lua 100 200         # balance simulator
```

Read `AGENTS.md`, `docs/DESIGN.md`, `docs/ARCHITECTURE.md` and `NOTES.md` before changing things.
