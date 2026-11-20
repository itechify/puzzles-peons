# Working notes

## Status (2026-11-20)
Six dungeons (Elwynn, Westfall, Deadmines, Shadowfang Keep, Blackfathom Deeps, Gnomeregan), their Heroic versions, supplies, contracts, medals,
camp XP, evolutions (including Packleader Nandos, Lady Sarevess and Crowd Pummeler 9-60), up to five saved teams and the dual leader all work end
to end in the emulator: starter, Elwynn tutorial, Hogger, results, rewards, team, next run, up to Thermaplugg. Blackfathom and Gnomeregan bring the
board mechanics (Rising Water, Volatile Bombs). Save version 8. **Nothing has been verified in the real client**; the emulator is not proof of client fidelity.

Measured on this tree: `bash scripts/test.sh` passes 234 Lua tests; `node --test tools/emulator/test/` passes 27; `tools/qa/scenarios.mjs` holds 30 scenarios
(`grep -c "^scenario(" tools/qa/scenarios.mjs`); the 9 sets of `tools/qa/shots_all.sh` produce 189 screenshots (`shots_deeps` makes 19 of them).
`shots_heroic` pins its run seeds, so its boards no longer depend on the clock. Recount these when you change them; do not trust this paragraph.

## How to verify
- `bash scripts/test.sh`: syntax, accidental globals, TOC files exist, the font lint (ASCII plus the middle dot), and the Lua 5.1 unit tests.
- `node --test tools/emulator/test/`: the emulator's own tests (setup: `cd tools/emulator && pnpm install`).
- `node tools/qa/scenarios.mjs [name ...]`: end-to-end scenarios through the real UI with hit-tested clicks and drags (all four dungeons, actives, helpers, Team, contracts,
  supplies, Heroic, Shadowfang, interrupts, scales, `/pp check`, and "no feature" runs for graceful degradation). It fails on any Lua error or on an event type that was never presented.
- `node tools/qa/playthrough.mjs kobold elwynn 2`: headless end-to-end runs that print the input lock per move and check `/reload`, Esc mid-drag, rewards once and combat hide.
  `PP_ADDON_DIR` runs it against an installed copy.
- `node tools/emulator/build.mjs`, then `bash tools/qa/shots_all.sh <name>`: screenshots into `_scratch/out/<name>/<set>/`. To check a refactor is visual-only, run it before and after
  and `python -I tools/qa/compare_shots.py _scratch/out/before _scratch/out/after` (needs Pillow). A single set: `node tools/qa/shots_<set>.mjs <outDir>`.
- `bash scripts/lua.sh tools/sim/sim.lua 100 200 [filter]`: the balance table (`medals`, `heroic`, `shadowfang`, `blackfathom`, `gnomeregan` filters); `tools/sim/tutorial.lua 200` for the tutorial floor.
  Same seeds every run. The full 40-run table takes about 8 minutes; to check that a change leaves a dungeon alone, run it per dungeon (`" westfall L"`) and diff the rows.
- `python -I tools/check_paths.py`: every art path the addon uses must be in the client listfile. It needs the cache at `_scratch/extract/net/listfile.csv`; re-create it with `tools/extract`.
- `python -I tools/qa/api_audit/audit.py`: the offline WoW API audit.
- `node tools/qa/oldsaves.mjs`: real saves from every past save version (v1 to v7) load at HEAD and finish their runs. The old builds get one in-memory guard: their
  SetTexCoord on the masked portrait icon, which the client and the emulator refuse since 464f51c.
- `node tools/qa/textfit.mjs`: text fit with the client's real fonts. `node tools/qa/selfcheck_coverage.mjs`: `/pp check` probes every referenced texture.
- `bash tools/install.sh <dir> && python -I tools/qa/check_install.py <dir>/PuzzlesPeons`: the installed copy is complete.

## Decisions
- **Target client:** WoW Forever 1.60.1.70959, `## Interface: 16001`, the modern 12.x client with Retail-style APIs. Source: `.build.info`, the installed addons, and the sibling BiSpector project's `docs/research/addon-api.md`.
- **No live-client access** (the user's choice). Verification is offline: Lua 5.1 unit tests, the Fengari emulator, Blizzard UI source and CASC data. Real-client items live in `docs/CLIENT_CHECKS.md`.
- **Commit layer:** `Core/Game.lua` mutates `db` synchronously and returns an event log, and the UI only presents it. Interrupting or skipping presentation cannot change the outcome.
  Rewards are guarded by `profile.claimed[run.id]`.
- **Mid-drag close:** a deliberate close after at least one swap commits the move. With no swap, or on combat auto-hide, the drag is cancelled and the board restored. Cancelling every close would make Esc a free undo.
- **Cursor leaving the board** clamps the held orb at the edge rather than ending the move.
- **Orbs:** Fire, Frost, Nature, Holy, Shadow, plus Heal and Blight (a jammer). Fire beats Frost beats Nature beats Fire; Holy and Shadow beat each other.
- **RNG:** Park-Miller with **float constants on purpose**. Fengari's integers are 32-bit, so integer products would overflow; as floats every product stays below 2^53 and is exact on Lua 5.1 and 5.3.
  The state is one number saved in `run.rng`.
- **Leader cap:** stacked leader and helper ATK is clamped at x8 (`Skills.LEADER_ATK_CAP`); `tests/balance_test.lua` enumerates every pair a save can own. Zug Zug, Work Complete! and Candle Is Mine!
  are scoped to their own family so the cap rarely bites.
- **Heroic multipliers are per dungeon** from the sim, not a flat x1.6 / x1.35. Westfall's modifier is Scorched Fields because the planned Restless Harvest changed nothing against Foe Reaper
  (`restless` stays in the engine, unused). Shadowfang's Heroic is small because normal Shadowfang is already tuned for evolved leaders.
- **Medal Swift turns** are the pooled 25th percentile of the sim at each dungeon's recommended level; rerun `sim.lua ... medals` if the balance changes.
- **Blackfathom and Gnomeregan (Revision 7)** are tuned like Shadowfang, against evolved leaders with a helper. Gnomeregan's recommended level is 24, not the 26 in the
  plan: 25 is the level cap, so its Heroic is 25. The Tide Rises adds a flood turn, not a row (the count on the water shows it, and it works for random-cell floods).
  The trophies evolve the dungeons' own recruits, as Arugal's staff does (Sea Witch to Lady Sarevess, Mechano-Tank to Crowd Pummeler 9-60).
- **Second families** (`family2`) instead of changing a family: the Gnome Tinker stays a Peon (every existing sim row is byte-identical) and is also a Gnome for
  King of Gnomeregan. The x10 pair bound in `tests/balance_test.lua` caps any leader that counts Gnomes at x2.5, because Work Complete! (x4) counts the Tinker too.
- **Gelihast** asks for 5 combos (Murloc HP x1.3, ATK x2.5, x3.25 at 5+ combos). With the planned Frost-and-Nature condition he and a Tidecaller helper hit the x8
  cap on almost every move and won every sim run in about 11 turns. Leading the squad with its Water Elemental he beats the Tidecaller (83% against 65% in Blackfathom).
- **Hit numbers and callouts** have separate lanes over each enemy; when they cannot both fit, the callout wins and the hit numbers under it fade.
- **Pacing:** the input lock after a move is about 2 s at full animation, 1.2 s reduced, 0.4 s minimal. Team cards use icons, not 3D portraits, to keep CPU low.
- **Offline evidence for client assumptions:** our TGAs match the format of 2,758 working TGAs in installed addons (type 2, 32 bpp, 8-bit alpha), and the installed Forever addon Curator uses the same PlayerModel calls
  (`SetDisplayInfo` in a pcall, `OnModelLoaded`, `HasAnimation`, camera setters). The middle dot renders in installed addons, so player text may use it.

## Known issues
- Unverified in the real client: drag feel, models, animations, sounds, TGA rendering, text fit and CPU. The first session follows `docs/CLIENT_CHECKS.md`, "First five minutes".
- Text fit is measured with the client's fonts in the emulator but not yet calibrated: `/pp check` now records GameFontNormal metrics (the `fonts`
  category) beside the emulator's, so the first in-client run can confirm them. `node tools/qa/textfit.mjs` reports nothing cut off;
  a handful of strings sit within 5% of their box and may need a trim once the client's numbers are known.
- Dungeon cards show the per-encounter drop chance but not "expected clears".
- The simulator's win rates in `docs/DESIGN.md` were measured at Revisions 4 and 5 (Blackfathom and Gnomeregan at Revision 7); rerun before tuning from them.
- Gelihast leading the Murlocs with the Tidecaller as helper still wins 95 to 100% of sim runs in Blackfathom and Gnomeregan (9 to 13 turns): the late-game Murloc home
  is the strongest team in the game. Watch it in play before tuning it down. The Murloc squad (Tidecaller and Water Elemental) wins 93% in normal Gnomeregan, above the
  60-85% target, because Frost and Nature beat most of its enemies.
- Heroic Gnomeregan is the hardest content: the sim's Peon squad wins about 23% at the level cap (Fallout's Blight cuts into its five-colour matches), Kobold 53%, Murloc 63%.
- The Blackfathom and Gnomeregan models, HD humanoids and family sounds are unchecked in the client (`docs/CLIENT_CHECKS.md`, "Visuals and models" and "Sound").

## Next priorities
1. Run `docs/CLIENT_CHECKS.md` in the real client (first five minutes, then the groups) and fix what it finds: model framing, text fit, sounds.
2. A sound pass in the client.
3. Packleader Nandos is only reachable after the first Shadowfang clear (the staff is its trophy), so it is a Heroic tool; watch whether players miss it.
   The same holds for Lady Sarevess and Crowd Pummeler 9-60.
4. Playtest Blackfathom and Gnomeregan for drag feel: whether the water and the fuses read at a glance on the real board, and whether a 3-turn Bomb Frenzy is fair.

## Where things are
- `docs/DESIGN.md` the game as built; `docs/ARCHITECTURE.md` module contracts, data shapes, event log, save versions; `docs/EMULATOR.md` the browser harness;
  `docs/research/assets.md` where asset ids come from; `docs/research/critiques/` playtest and critique reports (index in its README).
