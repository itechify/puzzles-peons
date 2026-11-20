<img src="assets/icon.svg" width="64" height="64" alt="">

# Puzzles & Peons

A Puzzle & Dragons–style orb puzzle RPG that runs inside the **WoW Forever** client. Collect murlocs, kobolds,
gnolls, elementals, Defias and dragons, build a team, and fight through miniature dungeons by dragging one orb
through the board. Every orb it passes swaps along the way, and matches, cascades and combos power your creatures' attacks.

- Dungeons: Elwynn Forest (Hogger), Westfall (Foe Reaper 4000) and the Deadmines (Rhahk'Zor, Gilnid, Edwin VanCleef).
- Three starter squads that play differently: Murloc family stacking, Kobold big fire matches, and Peon rainbow matches.
- Leader and helper skills, actives, recruits that drop from defeated enemies, training, evolutions.
- Built for interruptions: close it any time, even mid-drag. Your run is saved after every move and survives `/reload`
  and logout. It hides itself when you enter combat.

## Install

Copy the `PuzzlesPeons` folder into `World of Warcraft\_forever_\Interface\AddOns\`, or from a shell in this repo run:

```sh
tools/install.sh "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns"     # --dry-run to preview
```

Then **restart the client** (a brand-new addon folder may not appear after `/reload`), and type `/pp`.

To update, run the same command again. Your progress lives in `WTF\Account\<account>\SavedVariables\PuzzlesPeons.lua`
and is migrated forward, never wiped.

## Play

| | |
|---|---|
| `/pp` or `/peons` | open or close (also the AddOn compartment button on the minimap) |
| `/pp check` | self-test: textures, creature models, animations, APIs. The report is saved for troubleshooting |
| `/pp reset window` | recentre the window and reset its scale |
| Drag the title bar / the corner grip | move / scale the window |
| Esc | close (a drag in progress is committed if you already swapped an orb) |

Hold the left mouse button on an orb and move: it swaps with every orb it passes, diagonals included. The timer
starts on the first swap. Let go to resolve: three or more in a line match, touching matches of one colour are one combo,
and every combo multiplies damage. Heal orbs heal, and Blight orbs are junk from enemies. Watch each enemy's countdown
and intent, click an enemy to target it, and click a creature card with a glowing border to use its skill (it costs no turn).

## Status

This is the first playable milestone. It has been verified offline with Lua unit tests, a browser/Node emulator that
runs the addon's real Lua against an emulated WoW UI API, and end-to-end scripted playthroughs. **It has not yet been
played in the real client.** 3D models, sounds and the true drag feel are unverified there; see `docs/CLIENT_CHECKS.md`.

## Development

```sh
bash scripts/test.sh                                  # lint + Lua 5.1 unit tests
cd tools/emulator && pnpm install && cd ../..         # once
node --test tools/emulator/test/                      # emulator tests
node tools/qa/playthrough.mjs kobold elwynn 2         # headless end-to-end runs with real drags
node tools/emulator/build.mjs                         # then open tools/emulator/dist/index.html (file://)
bash scripts/lua.sh tools/sim/sim.lua 100 200         # balance simulator
```

Read `AGENTS.md`, `docs/DESIGN.md`, `docs/ARCHITECTURE.md` and `NOTES.md` before changing things.
