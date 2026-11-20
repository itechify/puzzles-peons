# Working notes

## Status (2026-11-19)
The first playable loop works end to end in the emulator: starter → Elwynn (tutorial floor) → Hogger → results →
rewards → team → next run. 86 Lua tests and 16 emulator tests pass. `tools/qa/playthrough.mjs` plays whole runs
with real drags and checks /reload, Esc mid-drag, rewards-once and combat hide. Nothing has been verified in the real client yet.

## How to verify
- `bash scripts/test.sh`: lint plus Lua 5.1 unit tests.
- `node --test tools/emulator/test/`: the emulator's own tests.
- `node tools/qa/playthrough.mjs kobold elwynn 2`: a headless end-to-end run that prints the input-lock time per move.
- `node tools/qa/scenarios.mjs [name ...]`: 23 scenarios through the real UI (incl. `contracts`, and `norev2` for graceful degradation) (all dungeons, actives, helper teams, the Team screen, interrupts, scales, /pp check). They fail on any Lua error or on an event type that was never presented.
- `node tools/emulator/build.mjs && node tools/qa/shots.mjs _scratch/shots murloc`: headless screenshots.
- `bash scripts/lua.sh tools/sim/sim.lua 100 200`: the balance table.
- `python -I tools/check_paths.py`: every art path the addon uses must be in the client listfile (it needs the
  listfile cache at `_scratch/extract/net/listfile.csv`; re-create it with `tools/extract`).

## Decisions
- **Target client:** WoW Forever 1.60.1.70959, `## Interface: 16001`, the modern 12.x client with Retail-style APIs. Source:
  `.build.info`, the installed addons, and BiSpector's `docs/research/addon-api.md`.
- **No live-client access** (the user's choice). Verification is offline: Lua 5.1 unit tests, a Fengari browser/Node
  emulator of a WoW API subset (`tools/emulator`), Blizzard UI source and CASC data. Real-client items are tracked in `docs/CLIENT_CHECKS.md`.
- **Commit layer:** `Core/Game.lua` mutates `db` synchronously and returns an event log, and the UI only presents it.
  Interrupting or skipping presentation can't change the outcome. Rewards are guarded by `profile.claimed[run.id]`.
- **Mid-drag close:** a deliberate close after ≥1 swap commits the move. With no swap, or on combat auto-hide, the drag
  is cancelled and the board restored. Cancelling every close would have made Esc a free undo.
- **Cursor leaving the board** clamps the held orb at the edge rather than ending the move.
- **Orb attributes:** Fire, Frost, Nature, Holy, Shadow, plus Heal and Blight (a jammer).
  The cycle is Fire > Frost > Nature > Fire, and Holy and Shadow beat each other.
- **RNG:** Park–Miller, giving identical results on Lua 5.1 doubles and 5.3 integers. Its state is saved in the run.

## Known issues / next
- **Unverified in the real client:** drag feel, models, animations, sounds, TGA rendering and CPU. The first session should
  follow `docs/CLIENT_CHECKS.md`, "First five minutes", and `/pp check`.
  Offline evidence: our TGAs match the format of 2,758 working TGAs in installed addons (type 2, 32 bpp, 8-bit alpha). The installed
  Forever addon Curator uses the same PlayerModel calls (`SetDisplayInfo` in a pcall, `OnModelLoaded`, `HasAnimation`, camera setters).
- Pacing: the input lock after a move is about 2 s at full (it was 4–5 s), 1.2 s reduced and 0.4 s minimal.
- Team cards use icons, not 3D portraits (to keep CPU low).
- Revision 2 is done: recruitment contracts (after Westfall), camp XP, catch-up training, evolution at level 12, medals
  (Cleared, Swift, Restricted), and a ×8 leader ATK cap. Save version 3.
- Not done: dungeon cards don't yet show "expected clears" next to the per-encounter drop chance (Revision 2 item 1).
- Revision 3 (from the first-hour playtest) is done: supplies (a gold sink with tactical choice), a three-move tutorial,
  earlier 3-combo shields (Westfall elite, Rhahk'Zor), live shield and absorb plates, defeat tips by cause, medals to earn, a
  Next goal line and an evolve badge. Save version 4. Tests: 150 Lua and 21 UI scenarios.
- QA note: the kobold playthrough bot sometimes loses its first run now. That is variance (88% vs 87% first-run win rate over 240 seeds).
- Revision 4 is done: Heroic versions of all three dungeons (Candlesmoke Blight skyfall, Scorched Fields, Fog of the Foundry), ×1.5
  rewards, +2 contract progress, a Heroic medal. Save version 5. Tests: 167 Lua and 23 UI scenarios.
- Revision 5 is done: Shadowfang Keep (4th dungeon: Curse of the Worgen, Veil of Shadow, Arugal's Shadow Port, Blood Moon heroic,
  four worgen/undead recruits). Save version 6. The UI was split into smaller files (pixel-identical). Tests: 179 Lua, 24+ UI scenarios.
- Next ideas: a team switcher (saved teams per dungeon), floating action labels that don't cover enemy names, a sound pass in the client.
