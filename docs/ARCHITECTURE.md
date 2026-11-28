# Architecture and module contracts (current)

One document for the code as built. Game rules are in `DESIGN.md`; open work is in `NOTES.md`. When this file and the code disagree, the code
wins; fix this file. Player strings are not quoted here (they are being edited); cite the key or the `Describe.*` function instead.

```
SavedVariables PuzzlesPeonsDB ── Core/Save (migrate) ──> db
                                                   │
UI (screens) ── calls ──> Core/Game (commit layer: the only code that mutates db)
     ▲                         │ uses Run / Combat / Skills / Progression / Board / RNG
     └──── event log ◄─────────┘
```

**Golden rule:** UI never mutates game state. It calls a `Game.*` function, which mutates `db` synchronously (the commit) and returns an
**event log**. The UI then *presents* the log. Presentation can be skipped at any time (`Sequencer:FinishAll()`) and the widgets re-sync from
state. Reloading mid-presentation shows the committed state. Rewards are granted inside the commit and guarded by `run.id` (`profile.claimed[run.id]`).

## Module map and load order

`PuzzlesPeons/PuzzlesPeons.toc` is the source of truth. Every file starts with `local ADDON, ns = ...` and exports onto `ns`.

- **Core (pure Lua; no WoW API, no frames, no `GetTime`)**, loaded by `tests/loader.lua` in this order: `Util, RNG, Board, DragPath, Awaken, Combat,
  Skills, Run, Profile, Progression, Economy, Ranked, Save, Describe, Book, Draws, Shop, Game, Upgrades, TeamConfig, TeamConfigGame, Helpers, Latent, Awoken`.
  - `Board` grid, matching, gravity, skyfall (`Board.resolve`); `DragPath` the swap path of a gesture; `RNG` the saved generator.
  - `Awaken` (awakenings, #5): `Awaken.totals(run)` is the one place that decides a turn's active awakenings (every member's list, or none while
    `run.status.awokenBind.turns > 0`, the hook for Awoken Bind #17). Hooks the formulas call: `orbMult(totals, orb, count)` (per combo, in
    `Combat.planAttacks` and `planHeal`), `memberMult(run, member, summary)` (Enhanced Combos), `moveTime(totals)` (`Combat.moveTime`),
    `skillBoost(totals)` (`Run.applySkillBoost` at `Run.new`), `statMults` / `applyStats` (`Run.member`), and the #6 / #7 hooks (shapes, resists,
    killers, Recover Bind; see "Shapes, resists, killers, Awoken Bind and latents"). Each gives exactly x1 / 0 / nil for a team with none. Latent
    awakenings (#34) count in `totals` and `memberCounts` and an Awoken Bind spares them. A new kind is a data entry plus one hook here;
    `Awaken.order()` is the deterministic evaluation order (awakening keys, then latent keys).
  - `Combat` formulas, targeting, enemy actions and statuses, Heroic modifiers; `Skills` actives, supplies, leader multipliers.
  - `Run` building and validating a run; `Profile` the profile shape, repair and recruiting; `Progression` levels, training, evolution, contracts, medals,
    limit break and plus points (the stats; the commits are in `Upgrades`).
  - `Economy` the earned currency (Candles): balance, meter, weekly caps, idempotency keys and ledger. A commit layer of its own, see "Core/Economy API".
  - `Ranked` (Revision 9, #38) scores a victory of a score-ranked dungeon and records its personal best and claimed ranks.
  - `Describe` turns state and content into player text (UI code never builds game text itself); `Save` versions and migrations.
  - `Book` the Creature Book's read model (#36): states, entries, groups, counts and the detail of one creature, from the profile and the content.
  - `Draws` recruit draws for Candles: the pool, the rates, the pity and the saved generator. A commit layer of its own, see "Core/Draws API".
  - `Shop` the Candle shop: rows from `Content/Shop.lua` (loaded last of the Content files) and a registry of row kinds. See "Core/Shop API".
  - `Game` the commit layer. Loaded after it and adding to it: `Upgrades` (limit break and plus points, #32, #33), `TeamConfig` and
    `TeamConfigGame` (per-team assists and badges, #9, #37), `Helpers` (guild helpers' wire format and roster, #39), `Latent` (latent awakenings' slots, tokens and
    commits, `Game.addLatent` / `Game.removeLatent`, and the shop's `latent` row kind, #34), `Awoken` (awakening unlocks, #54: the count, the
    `Game.awaken` commit, the idol roll and the shop's `awakening` row kind). Each has its own section below.
- **Content (pure data tables)**, defined after Core, read lazily by Core at call time so the order between Core and Content is free:
  `AssetIds` (verified client ids, written by the extraction tool), `EvolutionArt` (the generated forms' verified art), `Orbs`, `Skills` (actives, leaders,
  enemy actions), `Awakenings` (#5), `Creatures` (and `Starters`), `ActiveFx` (contract-only creatures with the newer actives and leaders), `Enemies`,
  `Dungeons` (and medals, Heroic specs, tutorial, ranked), `Items` (trophies, supplies, materials), `TeamBadges` (#37), `Evolutions` (the generated evolved
  and branch forms), `EvolutionSkills` (hand-authored branch and boss-form skills), `Shop` (the Candle shop's rows), `Latents` (#34: the latent
  awakening defs, their token items and their shop rows; after `Shop`, so the shop lists its own rows first).
- **UI (presentation)**, in this order: `Theme, Widgets, Cards, TeamTabs, CollectionBar, AwakeningChips, Data,
  Data/{Dungeons,Skills,Supplies,Results,Teams,Awakenings,Book,Economy,Draws,Helpers,Upgrades,TeamConfig,Latents}, HelperNet, Data/Shop, Sequencer, Sound, OrbArt,
  Models, BoardView, BoardHazards, BoardCellFx, MainFrame, Toasts, Earn, SelfCheck`, then `Screens/*` (Home and its folder, `Starter`, `TeamUpgrades`,
  `TeamTactics`, `TeamLatents`, `Team`, `Book`, `Dungeons`, Battle and its folder, Results and its folder, `Recruit` and its folder, `Settings`), then `Main.lua`.
  - `UI/Earn.lua` (`ns.Earn`) turns WoW events into Economy sources and `UI/Toasts.lua` (`ns.Toasts`) announces Candles; see "UI contracts".
    `UI/HelperNet.lua` is the guild-helper transport (#39).
  - `UI/Data.lua` (`ns.UI.Data`) is the **only** UI code that reads core data shapes; `Data/*` add to the same table.
  - Big screens are folders that share one table each, never globals: `ns.WidgetKit` (Widgets/Cards), `ns.BattleUI` (`Screens/Battle/*`: Effects, Shadow,
    ActiveFx, Stage, Team, Supplies, Hints, Sync, Present, PresentFlow, Board, Continue, Screen), `ns.HomeUI` (`Screens/Home/*`: LeaderNote, Dungeons, List,
    Contracts, Supplies, Next, Helpers, Screen), `ns.ResultsUI` (`Screens/Results/*`: Recap, Rows, Screen), `ns.RecruitUI` (`Screens/Recruit/*`: Machine, Show,
    Pool; created by `Machine.lua`, used by `Recruit.lua`). `Battle.lua`, `Home.lua` and `Results.lua` create
    the table; the folder files extend it. `TeamUpgrades.lua`, `TeamTactics.lua` and `TeamLatents.lua` (#34) are panels of the Team screen.
  - `Screens/Dungeons.lua` is the Home screen under a second name; the others are `Starter`, `Team`, `Recruit`, `Book`, `Battle`, `Results`, `Settings`.
  - `Main.lua` wires events, slash commands, SavedVariables, the AddonCompartment entry and combat auto-hide.

## Data shapes

### Board (`Core/Board.lua`)
`{ cols = 6, rows = 5, cells = { [i] = "fire"|... } }`, `i = (r - 1) * cols + c`, r = 1 is the top row. `Board.resolve(b, rng, opts)` returns
`{ steps = { {combos, falls, spawns}, ... }, combos = {...} }`; `opts = { weights, unmatchable, noSkyfall, maxSteps }`. Normal skyfall uses
`Board.DEFAULT_WEIGHTS` (six orbs, equal, no Blight).

Board mechanics (DESIGN.md, "Board mechanics"). Two optional maps ride on the board. Both are nil on a board that never used them, and they go back to nil when emptied,
so a normal run's board keeps exactly `{cols, rows, cells}`:
- `fx[i] = { kind = "flooded", turns = n }` (Rising Water) belongs to the **cell**. Swaps, gravity and refill move orbs through it; it never moves. `Board.findCombos`
  treats a flooded cell like an empty one, so an orb there never counts and breaks a line: `FFF~F` (cell 4 flooded) is one 3-match of cells 1-3, and a line needs
  three dry orbs in a row. `Board.flood(b, cells, turns)` (an already flooded cell keeps the longer count), `Board.bottomRows(b, n)`, `Board.randomDryCells(b, rng, n)`,
  `Board.drain(b)`, `Board.tickFlood(b) -> flooded {{cell, turns}}, receded {cells}`, `Board.flooded(b, i)`, `Board.caveInCells(b)` (the cave-in's 10 cells on 6x5, no RNG).
- `meta[i] = { fuse, dmg, src = actionKey, from = enemyKey }` (Volatile Bombs) belongs to the **orb** of type `"bomb"`. Every Board function that moves an orb moves it
  (`swap`/`applyPath`, `gravity`); every one that changes the type away from bomb drops it (`setType`, `convert`, `convertRandom`, `clear` = a matched bomb is defused,
  `reroll`). `Board.placeBombs(b, rng, n, fuse, dmg, src, from)` draws like `convertRandom`; `Board.tickFuses(b) -> fuses {{cell, fuse}}, exploded {{cell, dmg, src, from}}`
  (an exploded bomb becomes Blight). Bombs never fall: `fill` and `refill` draw from `Board.SKY_TYPES` (the seven old types), whatever the weights say. `Board.ALL_TYPES`
  has eight types (bomb letter `X`).
- `mods[i] = { key = n, ... }` (orb modifiers: enhanced, locked, hidden and so on, one positive integer per key) also belongs to the **orb** and moves with it in
  `swap` and `gravity`, but a type change keeps it; `clear` and `reroll` drop it. Read with `Board.modsAt(b, i)` / `Board.mod(b, i, key)`, write with
  `Board.setMod(b, i, key, n | nil)`. Serialized after the bomb section as `;o=<cell>:<key>=<n>:...` (keys sorted); `Run` repair drops malformed entries.
- `Board.findCombos` gives each combo `count`, `lines`, `fullRow`, `fullCol`, `cross`, `L`, `box` and `shape` (`Board.shapeOf`: box, cross, L, row, four or nil).
  The board event's steps carry them to the UI.
- Locked orbs (#18) are the `lock` modifier (value always 1, no timer): `Board.isLocked(b, i)`, `Board.lockedCount`, `Board.lock(b, cells)` (skips empty and locked cells, stops at
  `Board.LOCK_MAX` = 12, lowest cell first), `Board.lockRandom(b, rng, n)` (one shuffle of the unlocked orbs, like `convertRandom`), `Board.lockType(b, t)` (no RNG),
  `Board.unlockAll(b)`. A lock moves with its orb (swap, gravity), survives `setType`/`convert` and goes when the orb is matched or on a reroll.
  Poison orbs (#19) are an orb type, `"poison"`, letter `P`: in `Board.ALL_TYPES` but not `Board.SKY_TYPES`, made by `Board.placePoison(b, rng, n)` (capped at `Board.POISON_MAX` = 8,
  no draw at the cap).
- Dimmed orbs (#24) are the `unmatchable` modifier (value = moves left): `Board.DIM`, `Board.isDim(b, i)`, `Board.inert(b, i)` (flooded or dimmed: what `findCombos`, `wouldMatch` and `matchTypes`
  skip), `Board.markRandom(b, rng, key, n, turns)` / `Board.dimRandom` (one shuffle, like `convertRandom`), `Board.tickMods(b, key)` -> `left = { {cell, turns} }`, `gone = { cells }` (nil, nil
  when no orb has the key). `Combat.tickBoard` emits `statusTick { what = "dim", dimmed, expired }` only while an orb is dimmed; the enemy action `dim` puts `dimmed = {cells}, turns` in the `enemyAction` event.
- Cell effects that are plain maps cell -> moves left (#22 and later): `Board.CELL_KINDS = { tape = "t", cloud = "c", spin = "s" }`, stored as `board.tape`, `board.cloud`, `board.spin`, serialized as `;t=`, `;c=`, `;s=`,
  copied by `Board.copy`, repaired by `Run` (in range, positive whole numbers). `Board.setCells(b, kind, cells, turns)` (keeps the longer count), `Board.cellTurns`, `Board.tickCells(b, kind)` -> `left, gone` (nil, nil
  when none). Tape: `Board.isTaped(b, i)`, `Board.isWall(b, i)` (locked or taped: the one wall predicate the drag tracker, the pickup refusal, the sim and QA bots use), `Board.hasLegalSwap(b)`, `Board.canStartFrom(b, i)` (a free orb with a free neighbour: the only kind a forced start may mark),
  `Board.tapeLines(b, rng, axis, n, turns)` (one shuffle of the line numbers; at most 2 lines; never ends the last legal swap) -> `cells, lines`. `Board.lock` also stops before it would end the last legal swap when tape is on.
  The enemy action `tape` puts `taped = {cells}, lines, axis, turns` in the `enemyAction` event; `Combat.tickBoard` emits `statusTick { what = "tape", taped = { {cell, turns} }, expired = { cells } }` while a cell is taped.
- Spinners (#23): `board.spin[cell] = moves left` (a cell effect, see above). `Board.SPIN_ORDER = Board.ORBS` (Fire, Frost, Nature, Holy, Shadow, Heal), `Board.spinNext(t)` (nil for Blight, bombs and Poison), `Board.spin(b)` (every spinner
  advances its orb one type, returns the changed cells), `Board.spinRandom(b, rng, n, turns)` (one shuffle). **`Board.applyPath` calls `Board.spin` after every swap**, which is what makes the result depend on the path and not on time.
  The enemy action `spinners` puts `spun = {cells}, turns` in the `enemyAction` event; `Combat.tickBoard` emits `statusTick { what = "spin", spun = { {cell, turns} }, expired = { cells } }`.
- Clouds (#21): `board.cloud[cell] = moves left` (a cell effect). `Board.cloudRect(b, rng, w, h, turns)` (two draws: column then row of the top-left cell; cut down to the board) -> `cells, { c, r, w, h }`, `Board.isCloudy(b, i)`. No rule reads it.
  The enemy action `clouds` puts `clouded = {cells}, rect, turns` in the `enemyAction` event; `Combat.tickBoard` emits `statusTick { what = "cloud", clouded = { {cell, turns} }, expired = { cells } }`.
- Hidden orbs (#20) are the `hidden` modifier (value = moves left): `Board.HIDE`, `Board.isHidden(b, i)`, `Board.hideRandom(b, rng, n, turns)` (one shuffle). The core never hides anything from itself; `Combat.tickBoard` emits
  `statusTick { what = "hide", hidden = { {cell, turns} }, revealed = { cells } }` while an orb is covered, and the enemy action `hide` puts `hidden = {cells}, turns` in the `enemyAction` event (cells and turns, never colours).
- `DragPath.new(cols, rows, startCell, x, y, blocked)`: `blocked(cell)` is a wall. The tracker never steps into a blocked cell, a blocked diagonal slides along a free side, and the scan
  in `_segment` moves on past a target it cannot reach, so the same gesture gives the same path however it is cut into segments.
- `Board.serialize` writes a plain board exactly as before (`"FFINLH/..."`) and adds `;w=<cell>:<turns>,...` and `;m=<cell>:<fuse>:<dmg>:<src>:<from>,...` sections only
  when the maps exist; `deserialize` reads both forms. `Board.copy` deep-copies the maps.

### Run (resumable dungeon state, `db.run`; plain tables only)
```lua
run = {
  id = "r12", dungeon = "elwynn", floor = 1, floors = 4, turn = 0,
  rng = 123456, seed = n,                 -- RNG state (RNG.new(run.rng) ... run.rng = r.state)
  startCell = nil | cellIndex,           -- a forced start (#25): the next move must begin on this free orb; set by the enemy action forceStart, used up by an accepted move, repaired on load
  tutorial = nil | { step = 1, path = {...} },
  heroic = nil | true, modifier = nil | { key, name, text, ...params },   -- deep copy of the dungeon's modifier
  firstClear = nil | true,
  board = { cols, rows, cells, fx = nil | {...}, meta = nil | {...}, mods = nil | {...} },   -- see Board above; saved as the table itself
  hp, maxHp, rcv,
  team = { { uid, key, level, hp, atk, rcv, attr, sub, family, family2?, active, cd, cdMax, bound, helper = true|nil,
             awakenings = nil | { key, ... }, latents = nil | { key, ... } }, ... },  -- snapshot at start, slot 1 = leader;
                                         -- hp/atk/rcv include stat awakenings and stat latents (#34)
  target = nil | enemyIndex,
  enemies = { { key, hp, maxHp, atk, def, attr, cd, cdMax, step, dead, elite = true|nil, endure = n|nil, chance = p|nil,
                intent = { action, text, icon, ... }, thresholds = {...}, pattern = {...}, fired = {k = true}, fresh = true|nil,
                status = { shield, absorb, comboShield, enraged, phased } } },
  status = { shield = {reduce,turns}, poison = {dmg,turns}, haste = {seconds,turns}, moveBonus = {seconds,turns},
             buffs = { {attr|family, atkMult, turns} }, veil = {mult,turns}, awokenBind = nil | {turns} },   -- awokenBind: #17
  latentRng = nil | n,                    -- the latent-token drop stream (#34), like materialRng
  supplies = { { key, used } },           -- copied from the loadout at start
  pity = { [creatureKey] = misses }, misses = { [creatureKey] = n },
  earned = { xp, gold, drops, items, floors },
  stats = { ... },                        -- folded from each move's events (recap, defeat cause)
  result = nil | "victory" | "defeat" | "abandoned",
  downed = nil | true, continues = nil | n,   -- the team fell and a continue is on offer (hp is 0); continues bought so far
}
```
`Run.validate(run)` decides whether a saved run can resume. It accepts a board only at 6 x 5 or 7 x 6 (`Run.isBoardSize`), reading the size from the board's own `cols` and `rows`; `repairBoardMaps` uses the same size. It accepts bomb cells and repairs the board maps: malformed or off-board flood
records are dropped, a bomb with no state gets `{fuse = 2, dmg = 0}`, state on a non-bomb cell is dropped); an invalid one is abandoned safely. A run that is Heroic for a dungeon without a Heroic
spec is rejected (reason `"heroic"`), a non-`true` heroic flag is dropped with its modifier, and a lost modifier is re-copied.

### Profile (`db.profile`, `Profile.new`)
```lua
profile = {
  starter = nil | "murloc" | "kobold" | "peon",
  gold = 0, nextUid = 1, nextRunId = 1,
  collection = { [uid] = { uid, key, level, xp, skill, acquired, limitBreak?, plus? = { hp, atk, rcv }, latents? = { key, ... } } },
                                                                   -- limit break and plus points (#32, #33); latent awakenings (#34)
  teams = { {uid1, ... uid5}, {}, {}, {}, {} }, activeTeam = 1,   -- saved teams: 5 to 7 tables of uids by slot
                                                                   -- (holes allowed; slots 1-5 are own creatures, the helper is
                                                                   -- borrowed per run, #62; {} is a free place);
                                                                   -- activeTeam is the team runs, previews and goals use
  adventurers = nil | { seed, day },                              -- wandering adventurers (#62): the day Home last stamped
  adventurerRank = nil | { xp, rest, awaySince },                  -- Adventurer Rank and Rested (#65)
  items = { hogger_paw = 1 },                                      -- trophies
  dungeons = { [key] = { unlocked, clears, best, heroicClears, heroicBest } },
  claimed = { r12 = true },                                        -- run ids already paid out
  tutorial = { drag, active, target, helperHint, heroic_<modifier hint or key>, shadowfang, curse, veil, phased, ... },   -- UI-owned hint flags
                                                                   -- (news_caps: set by save v13, read by Onboarding.away)
  pity = { [creatureKey] = misses },
  contract = nil | { key, progress, need = 3|5 },
  medals = { [dungeonKey] = { cleared, swift, restricted, heroic } },
  ranked = { [dungeonKey] = { best = score, bestRank = "A", claimed = { S = true, A = true } } },   -- optional (Revision 9, #38); Ranked.repair cleans it
  bag = { [supplyKey] = count },  loadout = { supplyKey, supplyKey, ... },   -- bag max 99 each, loadout max 2 or 3
  lastSpend = runId,                                               -- when gold was last spent (nextGoal)
  seen = { [creatureKey] = true },                                 -- the Creature Book (#36): met as an enemy, shown as a drop, recruited,
                                                                   -- or the next form of a known creature (Profile.markSeen, inside commits)
  draws = nil | { rng, pity, count,                                -- recruit draws (Core/Draws.lua); nil until the first draw
                  reveal = nil | { count, key, rarity, pity, recruit = {...} } },  -- #55, UI-owned: a draw whose show waits to be dismissed
  economy = nil | { balance, earned, spent, meter, serial, told, clock, keys = { [key] = expiry }, keyCount,
                    week = { ends, used = { [family] = n }, told = { [family] = true } },
                    log = { { n, t, a, s, d } } },                 -- Candles (Core/Economy.lua); nil until the first grant
  teamConfig = nil | { [team] = { assists = { [slot] = uid }, badge = key } },   -- per-team assists and badges (#9, #37); TeamConfig.repair
  sharedHelper = nil | uid,                                        -- the creature shared with the guild (#39); dropped when no longer owned
}
```
`Profile.repair(p)` keeps unknown fields and unknown keys from newer builds (an unknown contract key or supply key is kept, never advanced).
It pads `teams` to the rank's capacity, drops unknown and repeated uids from every team, and resets an out-of-range `activeTeam` to 1.
`Profile.repairSeen` keeps `seen` a table of `key = true` (unknown keys kept), keeps every owned creature seen, and on a save without the
field at all rebuilds it from the collection and the floors of every dungeon with `clears >= 1`. `Profile.markSeen(p, key)` marks a creature
and its `evolvesTo` chain; `Profile.markEnemiesSeen(p, enemies)` marks each enemy's `recruit` and the enemy's own key when it is a creature.
Commit points: `Profile.addCreature`, `Game.startRun` and the floor advance (after `Run.spawnFloor`), `Game.evolve`, and `Game.init` for a resumed run.
`Profile.teamEmpty(p, i)` is true for a team with no collection creature in any slot; `Profile.validTeam(i)` for an integer 1..5.
Teams have numbers, not names (the shell calls them "Team 1" to "Team 5").

### db (SavedVariables `PuzzlesPeonsDB`)
```lua
db = { version = Save.CURRENT, settings = {...}, profile = profile, run = run|nil, lastResult = rewards|nil, window = {...}, selfCheck = {...} }
settings = { sound, anim = "full"|"reduced"|"minimal", combat = "hide"|"stay",
             reopenAfterCombat, scale, showDamageNumbers, toasts }  -- optional orbStyle = "icons" selects the icon fallback art
-- #118: the move time is not a setting. The repair drops an old save's settings.moveTime on every load (no version bump).
```

### Save versions (`Core/Save.lua`, `Save.CURRENT = 13`)
`Save.migrate(db)` takes nil or any older version and returns a valid current db without wiping data; unknown fields are preserved, and a db from a
newer build keeps its version and only gets what this build needs repaired. A shipped migration is never edited. Each one only adds optional fields:
- v1: early builds kept profile fields at the top level and called the run `currentRun`; move them into `db.profile` / `db.run`.
- v2: `profile.pity`; a run in progress re-snapshots each member's creature fields, flags its slot-5 helper, gains `pity` / `misses`, and drops the retired Skeleton from its spawned enemies' drops.
- v3: `profile.medals = {}` (no retroactive medals or gold: a dungeon cleared earlier earns Cleared on its next win).
- v4: `profile.bag`, `profile.loadout`, and `run.supplies = {}`.
- v5: nothing is written; Heroic fields (`heroicClears`, `heroicBest`, `medals[key].heroic`) appear with the first Heroic win. A run in progress stays a normal run.
- v6: a dungeon whose `unlock` target is closed opens it if the profile has `clears >= 1` (a save that beat the Deadmines finds Shadowfang open, with no notice and nothing granted).
- (no version) Board mechanics add only the optional `board.fx` / `board.meta` fields, so no migration: an old run has neither and plays as before.
- (no version) The board foundation (#4) adds only the optional `board.mods` field, so no migration: an old run has none and plays as before.
- (no version) The Candle shop (#45) adds no saved field at all: it writes the `items` and `bag` tables that already exist.
- (no version) Recruit draws and continues (#43, #44) add only optional fields: `profile.draws`, `run.downed`, `run.continues` and `rewards.continues`.
  An older build abandons a downed run it finds (0 HP) as it would any run it cannot resume.
- (no version) Awakening unlocks (#54) add only the optional `collection[uid].awoken` count (nil = every awakening unlocked, which is how every
  creature from before #54 loads; `Profile.repair` clamps it to 0..#list and keeps nil), the optional `run.awakenRng` stream and the display-only
  `run.team[i].awoken`, so no migration. A run in progress keeps its `awakenings` snapshot. An older build ignores the count and shows every awakening.
- (no version) Awakenings (#5) add only the optional `run.team[i].awakenings` list. A run saved before them has none and plays as before until it ends;
  `Run.validate` repairs a malformed list (strings only, nil when empty; an unknown key is kept and ignored) and never rejects the run for it.
- (no version) Candles (#42) add only the optional `profile.economy` table (nil until the first grant, cleaned by `Economy.repair`) and the `toasts`
  setting (filled with its default like any setting), so no migration: an old save has no Candles and an older build keeps the table untouched.
- (no version) Tape, clouds, spinners, hidden orbs, dimmed orbs and the forced start (#20 to #25) add only optional fields (`board.tape`, `board.cloud`, `board.spin`, the `hidden` and `unmatchable` modifiers in `board.mods`,
  `run.startCell`), all repaired on load, so no migration: an old run has none and plays as before.
- (no version) Locked orbs (#18) and Poison orbs (#19) add no field: a lock is a `board.mods` entry and a Poison orb is a cell type (`Run` repair accepts it), so an old run has neither and plays as before.
- (no version) Score-ranked dungeon (#38, Revision 9): `profile.ranked` is optional and repaired by `Profile.repair` (`Ranked.repair`). The Proving Grounds opens through
  `openedBy = "shadowfang"`: `Profile.repair` opens it for a save that has a Shadowfang clear, and a new clear opens it in `Game.finishRun`. Nothing is granted, and a run in progress is untouched.
- v7: saved teams. `profile.teams` is padded to five team tables and `activeTeam` is made an integer 1..5. Team 1 and any other team table the save had are kept as they are; a run in progress is untouched.
- (no version) The Creature Book (#36) adds only the optional `profile.seen` table, repaired and backfilled by `Profile.repair`, so no migration.
- (no version) Limit break and plus points (#32, #33) add only optional `limitBreak` and `plus` on collection entries (plus clamped to 30 per stat by #52);
  per-team assists and badges (#9, #37) only the optional `profile.teamConfig`; guild helpers (#39) only `profile.sharedHelper` (the received roster is
  session memory, never saved); per-run board size (#46, #48) only the board's own `cols` / `rows`; latent awakenings (#34) only `latents` on collection
  entries and run members, `run.latentRng` and token counts in `profile.items`; Awoken Bind (#17) only `run.status.awokenBind`. All are repaired by
  `Profile.repair` or `Run.validate`.
- v8: Blackfathom Deeps and Gnomeregan. The v6 rule again: a dungeon whose `unlock` target is closed opens it if the profile has `clears >= 1`, so a save that beat
  Shadowfang finds Blackfathom open and Gnomeregan still locked. Nothing is granted; a run in progress is untouched (its team snapshot has no `family2`, which only
  King of Gnomeregan reads, and no old run can hold him).
- v9 (#62): a team of six. Saved teams are untouched (slot 5, the helper until now, is the fifth own member and keeps its assist);
  `profile.tutorial.helperHint` is cleared once so the new helper hint shows. A run in progress is untouched: its own slot-5 helper keeps
  `helper = true` (and its leader skill) until it ends, a borrowed one stays borrowed. `Run.validate` refuses a team of more than
  `Profile.ROW_SIZE` (6) members.
- v10 (#64): stages inside dungeons. Every dungeon the save had cleared gets its lead-up stages back-filled
  (`Stages.backfill`, `{ clears = 0, backfilled = true }`): passed (open) but not cleared, so each still pays its first clear
  and Candle on the first real win and the card still plays the main stage. Nothing is granted by the migration; a run in
  progress is a main-stage run (`run.stage` nil) and plays on. `Stages.repair` keeps `backfilled` only on `true` with no
  clears. (Test and QA set-ups use `Stages.markCleared`, a real clear, instead.)
- (no version) Adventurer Rank (#65) adds only the optional `profile.adventurerRank`, repaired by `Rank.repair`. A save
  without it is converted once ("Welcome back", see the Adventurer Rank section); the conversion ignores v10's stage records.
- v11 (#69): Ragefire Chasm (after Westfall) and the Stockade (after Blackfathom Deeps) are inserted into the chain. Each
  opens (`{ unlocked = true, clears = 0 }`) for a profile already past it: the dungeon whose `unlock` names it has a clear, or the
  dungeon it unlocks is already open. No stage record is written and nothing is granted, so it starts at its first stage with
  every first clear, Candle, medal and trophy still to win, and Rank counts none of it. Every dungeon the profile had open stays
  open. A run in progress is untouched.
- v12 (#76): Wailing Caverns is inserted after Shadowfang Keep (it opens Blackfathom Deeps). The v11 rule for it alone: it opens
  for a profile with a Shadowfang clear or with Blackfathom already open; nothing is granted or written beyond
  `{ unlocked = true, clears = 0 }`. The v6 and v8 rules walk today's `unlock` chain, so a save from before v8 that beat
  Shadowfang reaches Wailing Caverns through v8, and Blackfathom waits for its clear.
- No bump (#77): Razorfen Kraul is inserted after the Stockade (it opens Gnomeregan) by `Profile.repair`, which runs on every
  load: a profile with a Stockade clear or with Gnomeregan open gets `{ unlocked = true, clears = 0 }` for it, and nothing
  else. v11 keeps its original successor for the Stockade (`gnomeregan`, hard-coded), so a pre-v11 save still gets the
  Stockade from an open Gnomeregan. Wave 7 runs both: a v11 save past Shadowfang and the Stockade finds Wailing Caverns
  (v12) and the Kraul (repair) open at their first stages (`tests/wave7_chain_test.lua`, `tools/qa/oldsaves.mjs` case `kraul`).
- No bump (#85): the Scarlet Monastery's Graveyard follows Gnomeregan. `Profile.repair` gives a profile with a Gnomeregan
  clear `{ unlocked = true, clears = 0 }` for it, and nothing else; the other wings open through the chain.
- No bump (#86): `Profile.repair` reads each chain dungeon's `unlock` and opens Razorfen Downs or Uldaman at its first stage
  for a profile whose predecessor has a clear. Wave 9 order: Gnomeregan, the four Scarlet wings (11 to 14), the Downs (15),
  Uldaman (16), the Proving Grounds (17), so a save past Gnomeregan finds only the Graveyard open and each of the other five
  opens with the one before it, every first clear still to earn (`tests/wave9_chain_test.lua`).
- No bump (#91, #92): the same repair opens Zul'Farrak after an Uldaman clear, Maraudon after Zul'Farrak, the Sunken Temple
  after Maraudon and Blackrock Depths after the Temple. Wave 10 order: Uldaman (16), Zul'Farrak (17), Maraudon (18), the
  Sunken Temple (19), Blackrock Depths (20), the Proving Grounds (21). A v13 save past Uldaman finds only Zul'Farrak open and
  each of the other three opens with the one before it, every first clear still to earn (`tests/wave10_chain_test.lua`).
- v13 (#83, the long game): the XP and Rank curves are slower. Every collection entry keeps its `level`; its `xp` (on the old
  `30 x level` curve) is rescaled to the same share of `Progression.xpToNext(level)`. `profile.adventurerRank.xp` moves onto the
  new curve at the same rank and share (`Rank.convertV12`, `Rank.fromV12`), and the optional `adventurerRank.owed` (a small
  integer) records the Candle milestones the new table puts at or under that rank that the old one did not; `Rank.repair`
  pays it once with the "Welcome back" grant and clears it. A save with no rank gets one from `legacyXp`, counted on the old
  curve and converted the same way. Caps only rose (2 stars 30, 3 stars 40, 4 stars 50), so no level is lost. Wave 8: a played
  save (it has a `starter`) also gets `profile.restWelcome = true`, which `Rank.repair` turns into one Rested run (`REST_RUN` on top
  of `rest`, capped at three) and clears, and `profile.tutorial.news_caps = true`, which stays and gives the away page its
  "Level caps rose" line (`tests/wave8_test.lua`). No other field changes; a run in progress plays on from its snapshot (`tests/longgame_test.lua`, `tools/qa/oldsaves.mjs` expects the
  converted XP).

## Core/Game API (the commit layer; pure, takes `db`)

| Function | Returns |
|---|---|
| `Game.init(db)` | db (migrated); repairs invalid run/profile |
| `Game.chooseStarter(db, starterKey)` | events (`recruit` x4) |
| `Game.startRun(db, dungeonKey, seed?, opts?)` | run, events (`runStart`, `floorStart`); `opts.heroic` for the Heroic version; refusals `"runInProgress"`, `"unknownDungeon"`, `"locked"`, `"heroicLocked"`, `"noTeam"` spend no run id and leave the bag alone |
| `Game.useActive(db, slot, now?)` | ok, events, or `false, reason` (`"noTarget"` when every effect is a strike/gravity and every enemy is phased; `"downed"` while a continue is on offer) |
| `Game.useSupply(db, index, now?)` | `true, events` or `false, reason` (`"noRun"`, `"downed"`, `"badIndex"`, `"used"`, `"unknown"`); no turn passes |
| `Game.setTarget(db, enemyIndex)` | selects a target (clears it when that enemy is phased) |
| `Game.moveTime(db)` | seconds for this turn: `Combat.moveTime(run)`, the 6 s `Combat.BASE_MOVE_TIME` + leader + awakenings + badge + statuses - haste - fog, minimum 2; no setting (#118) |
| `Game.submitMove(db, path, now?, opts?)` | events (`{}, "downed"` while a continue is on offer; `opts.offerContinue`: see "Continue after a defeat"). Applies the path, resolves, attacks, enemy turn, floor change; on victory/defeat claims rewards into the profile, sets `db.lastResult`, sets `db.run = nil`. Rejections return no events plus a reason: `"noRun"`, `"noSwap"`, `"badPath"`, `"locked"` (the path starts on or enters a locked orb), `"taped"` (the same for a taped cell), `"start"` (`run.startCell` is set and the path begins elsewhere); no turn, no RNG drawn |
| `Game.abandonRun(db)` / `Game.ackResult(db)` | events (defeat-like result, 50% floor XP) / clears `db.lastResult` |
| `Game.train(db, uid)` / `Game.evolve(db, uid)` / `Game.setTeamSlot(db, teamIdx, slot, uid)` | ok, reason (`setTeamSlot`: `teamIdx` 1..5, else `"badTeam"`) |
| `Game.teams(db)` | the available team places: `{ index, active, empty, count, leader = creatureKey, members = { {slot, uid, key} } }` |
| `Game.setActiveTeam(db, i)` | `true` or `false, reason`: `"badTeam"`, `"inRun"` (never during a run), `"emptyTeam"`; choosing the active team again is `true` |
| `Game.copyTeam(db, from, to)` | `true` or `false, reason`: `"badTeam"` (also `from == to`), `"inRun"`, `"emptyTeam"`. Copies slot for slot into a new table and replaces `to` |
| `Game.clearTeam(db, i)` | `true` or `false, reason`: `"badTeam"`, `"inRun"`, `"lastTeam"`. Clearing the active team makes the nearest saved team active (the one before it first) |
| `Game.restrictedCheck(db, dungeonKey, teamIdx?)` | `{ rule, need, met, offenders = {names} }` for a saved team (default: the active one), or nil when the dungeon has no Restricted medal |
| `Game.trainCost(db, uid)` | `cost, catchUp` (nil at the cap). The UI must use this, not the one-argument `Progression.trainCost(level)` |
| `Game.trainQuote(db, uid, levels?)` | #80, `Core/Upgrades.lua`: `{ from, to, levels, cost, catchUp, max }` for up to `levels` single Trains (nil = as many as the cap and the gold allow), each priced as `Game.train` would price it then; or `nil, "inRun" | "unknown" | "maxLevel"`. Changes nothing |
| `Game.trainLevels(db, uid, levels?)` | #80: that quote in one commit: `true, { { type = "levelUp", uid, key, from, level, cost, levels, catchUp } }` or `false, reason` (also `"gold"` when not one level is affordable). The same gold and levels as the single Trains (`tests/longgame_test.lua`); XP toward the next level is kept, and clears at the cap |
| `Game.capSinks(db, uid)` | #80: nil while the creature can still Train; at its cap, what gold buys next, in order: `{ kind = "limitBreak", item, count, have, gold, cap, can }` while a limit break is left, `{ kind = "plus", stat, gold, item, can }` while a plus point has room, `{ kind = "evolve", to, gold }`. Team's Train line (`UI.Data.trainCap`) reads it, and so does the Next line (wave 8: Goals `atCap` and `spend`) |
| `Game.teamPreview(db, teamIdx?, opts?)` | `{ hp, rcv, members, leaderText, helper, helperName, helperText, helperSlot, helperUid, borrowed }` (default: the active team; `opts.helper` previews a borrowed helper in slot 6, else there is none) |
| `Game.helperRecord(record)` | a helper record made safe for a run (`Helpers.sanitize`, plus `source` when it is a short lower-case word) or nil (#62) |
| `Game.adventurerDay(db, day, seed?)` | stamps the UTC day the wandering adventurers are drawn for (the first stamp also sets the seed): `true, changed` or `false, "badDay"` (#62) |
| `Game.likelyDrops(db, dungeonKey)` | the dungeon's drops with chances (`Describe.dungeonDrops`, `Describe.dropsLine`) |
| `Game.contractsUnlocked(db)`, `Game.contractOptions(db)`, `Game.setContract(db, key)` | see Progression |
| `Game.heroicUnlocked(db, key)` | true when the dungeon has a Heroic spec and `profile.medals[key].cleared` |
| `Game.dungeonMedals(db, key)` | medals in `ns.MedalOrder`, plus `heroic` when the dungeon has one |
| `Game.supplies(db)`, `Game.buySupply(db, key, n?)`, `Game.setLoadout(db, list)` | see Supplies |
| `Game.nextGoal(db, now?)` | #81: `Goals.next(db, now)`: `{ kind = "evolve"|"train"|"replay"|"limitBreak"|"plus"|"awaken"|"draw"|"daily"|"dungeon"|"medal"|"rank"|"contract"|"none", text, target, source, ... }`; a replay goal has `stage`, `level`, `want` (wave 8); a limitBreak goal has `gold`, `item`, `cap`, a plus goal `gold`, `stat` (wave 8); an evolve goal has `ready` (false: the evolve-prep goal, with `dungeon`, `heroic`); `source` names the `Goals.ORDER` entry that gave it |
| `Goals.ORDER`, `Goals.SOURCES`, `Goals.add(name, fn, before)`, `Goals.FIX_ORDER`, `Goals.addFix(name, fn, before)`, `Goals.context(db, now)` | the Next line's priority table (`Core/Goals.lua`, pure). A source is `fn(ctx) -> goal or nil`; `ctx = { db, p, now, team, level, frontier, behind }` |
| `Onboarding.ready(name, db)`, `Onboarding.used(name, db)`, `Onboarding.gate(name)`, `Onboarding.away(db, now)`, `Onboarding.established(p)`, `Onboarding.AWAY` | #81 (`Core/Onboarding.lua`, pure): when the ledger, feats, bounties, quartermaster and daily open, and the away page's lines `{ id, text, action, target }` |
| `Game.leaderEvolution(db)` | `{ uid, key, evolved, evolvesTo, ready, reason }` for the active team's slot 1, or nil |
| `Book.entries(profile)` / `Book.groups(profile, mode)` / `Book.counts(profile)` / `Book.detail(profile, key)` / `Book.state(profile, key)` | the Creature Book (`Core/Book.lua`, pure reads): entries in book order (an unknown entry carries only `key`, `state`, `family`, `groups`), groups for `"all"`, `"family"` or `"dungeon"` as `{ id, name, total, seen, owned, entries }`, overall counts, and one creature's detail by state (seen: name, look, `places` in opened dungeons; owned: also `stats1`, `statsMax`, `maxLevel`, `active`, `leader`, `evolveNeeds`, `flavor`, `entry`, `ownedAs`). `Book.places(profile, key, unlockedOnly)` reads drop chances through `Describe.dungeonDrops` |
| `Game.hardTarget(db)` | `dungeonKey, heroic`: the first `hard` dungeon (Shadowfang, Blackfathom, Gnomeregan) open and uncleared, else (every dungeon open) the first open Heroic not yet won; nil |

## Core/Economy API (Candles; a second commit layer, pure, takes `db`)

`Core/Economy.lua` owns `db.profile.economy` the way `Game` owns the rest of `db`: every function changes it synchronously and
returns an event log, and a refusal returns an empty list plus a reason and changes nothing. It has no clock: `now` is epoch seconds
(the UI passes `GetServerTime()`), or `{ now, weekEnds, dayEnds }` with the client's reset times, or nil. Without a clock nothing
expires or rolls over and the sources marked `clock = true` (`heroic`, `daily`) are refused with `"noClock"`.

| Function | Returns |
|---|---|
| `Economy.grant(db, source, key, amount, now, opts?)` | events, or `{}` plus `"badAmount"`, `"badSource"`, `"badKey"`, `"noProfile"`, `"noClock"`, `"duplicate"`, `"capped"`, `"full"`, `"keysFull"`. Pays once per `key` while the key lives; `opts = { detail, life }` |
| `Economy.feed(db, source, key, now, opts?)` | events (a `currencyMeter` first). Adds the source's points to the meter; each full meter pays 1 (source `meter`, family `world`). Keyed sources count once per key; `opts.count` for several kills |
| `Economy.earn(db, source, key, now, opts?)` | the one entry point for a source in `Economy.SOURCES`: feeds or grants its amount |
| `Economy.spend(db, amount, reason, now?)` | `true, events` or `false, "badAmount" \| "noProfile" \| "funds"`. Used by `Draws.draw` and `Game.continueRun`; `Economy.PRICE` holds the prices |
| `Economy.balance(db)`, `Economy.canAfford(db, n)` | read only |
| `Economy.summary(db, now)` | `{ balance, earned, spent, meter, meterSize, weekEnds, caps = { {family, used, max} }, log = { {n, t, amount, source, detail} } }` (newest first); creates nothing |
| `Economy.unseen(db)`, `Economy.markSeen(db, serial)` | ledger entries not yet announced (oldest first) and the serial to mark; spends are never listed |
| `Economy.repair(e)` | cleans a saved table in place (called by `Profile.repair`); nil for a non-table |

- `Economy.SOURCES[source] = { points | amount, family?, keyed?, life?, clock? }`; `Economy.CAPS[family]` are the weekly caps
  (`world`, `dungeon`, `raid`, `pvp`); `Economy.METER = 100`, `MAX_BALANCE = 99999`, `LOG_MAX = 30`, `KEYS_MAX = 2000`;
  `Economy.NAME` / `NAME_ONE` / `ICON` are the only place the currency's name and icon are written.
- **Keys.** `keys[key] = expiry`: a key blocks until its expiry, which is the end of the period it guards (`life` seconds, or
  `"day"` / `"week"` for that reset). Pruning (at the week rollover, and when the table is full) drops expired keys only; a table
  still full refuses the grant (`"keysFull"`). Callers build keys with `string.format("%d", n)`, never `..` on a number (Lua 5.3
  writes a float id as `"101.0"`). A grant that a cap or the ceiling leaves no room for does not use up its key.
- **The week.** `week = { ends, used = { family = n }, told = { family = true } }`. `ends` is saved; a clock at or past it starts a
  new week whose end is the caller's `weekEnds` when that is believable (in the future, at most a week and an hour away) and
  Tuesday 15:00 UTC otherwise. An `ends` impossibly far ahead is replaced but `used` is kept. A clock up to a day behind
  `economy.clock` is held at it; one further behind is believed.
- **Events:** `currency {amount, source, detail?, balance, family?, n}`, `currencyCap {family, n}` (once per family per week; also a
  zero-amount ledger entry with source `cap`), `currencyMeter {points, meter}`, `currencySpend {amount, reason, balance, n}`. `n` is
  the ledger serial.
- **From a run:** `finishRun` pays `firstClear` (key `clear:<dungeon>`), `medal` (`medal:<dungeon>:<id>`), `heroic`
  (`heroic:<dungeon>`, weekly) and `daily` (`daily`) on a victory, inside the `claimed` guard, appends their `currency` events after
  the `victory` event and sets `rewards.currency = { total, balance, grants = { {source, amount, detail} } }` (absent when nothing was
  paid). `rewards.currency` also lists the rank milestone's Candle (`source = "rank"`, #65) that `Rank.commit` granted in the same
  run, so its total is every Candle the run paid and the Results line names them all. `Game.submitMove(db, path, now)`, `Game.useActive(db, slot, now)` and `Game.useSupply(db, index, now)` take the clock as an
  optional last argument for this; without it the two clock-bound grants are skipped and everything else is unchanged.
- **Balance guard:** the economy reads and writes nothing a run's outcome depends on (`tests/economy_test.lua` plays one run with and
  without a clock; `tools/sim` output is byte-identical).

## Core/Draws API (recruit draws; pure, takes `db`)

`Core/Draws.lua` (`ns.Draws`) is a commit layer for `db.profile.draws = { rng, pity, count }` (optional, nil until the first draw,
cleaned by `Draws.repair` from `Profile.repair`).

| Function | Returns |
|---|---|
| `Draws.pool()` | `{ list = { {key, rarity, rate} }` (3-stars first, then by name)`, byRarity = { [r] = {keys} }` (sorted by key: what the roll indexes)`, rates = { [r] = chance }, rarities }`. The one function that decides who is in the pool; the screen lists it and the roll picks from it |
| `Draws.eligible(key)` | in the pool: not `retired`, `contractOnly` or an evolved form, a rarity in `Draws.RATES` (2 and 3), and a drop source (`Book.appearances(key)` has `drop`) |
| `Draws.info(db)` | `{ price, balance, affordable, count, pity, pityAt, guaranteedIn, pool }`; creates nothing |
| `Draws.draw(db, now?, seed?)` | `true, events` or `false, "noProfile" \| "noStarter" \| "emptyPool" \| "funds"`. Checks first, then spends (`Economy.spend`, ledger text "Recruit draw"), rolls and recruits (`Profile.recruit`) in one call; a refusal changes nothing and draws no random number |

- `Draws.RATES = { [3] = 0.10, [2] = 0.90 }`, `Draws.PITY = 15`, `Draws.TOP = 3`; the price is `Economy.PRICE.draw` (`Economy.PRICE = { draw = 5, continue = 2 }`
  holds the draw's and the continue's price; shop rows carry their own). A rarity with no creature gives its share to the others, so the rates always sum to 1.
- The generator is `ns.RNG` on `draws.rng` (saved after every draw). `seed` only starts it on the first draw (the UI passes the time); without one it is
  derived from the profile. A roll always takes two numbers (rarity, then index), so the stream is the same whether or not the pity fired. `run.rng` is never touched.
- `pity` counts draws since the last 3-star; at `PITY - 1` the next draw is forced to the top rarity. `guaranteedIn = PITY - pity`.
- Events: the `currencySpend`, then `draw {key, rarity, pity?, price, balance, count, guaranteedIn}` and `recruit {uid, key, duplicate, skill, gold?, cdFrom?, cdTo?, draw = true}`.
- #55 presentation helpers (no rule reads them): `Draws.teases(count, rarity)` says whether a 3-star's capsule starts silver and turns gold (count % 3 == 0;
  never a 2-star). `Draws.repairReveal(r)` cleans `draws.reveal`, the result `UI.Data.draw` keeps (in the same call as the commit) until the player dismisses
  the show: a valid creature key, numeric `rarity` and `count`, and only the plain (string, number, boolean) fields of the recruit event; anything else is dropped.

## Core/Shop API (the Candle shop; pure, takes `db`)

`Core/Shop.lua` (`ns.Shop`) sells rows of `ns.ShopRows` (`Content/Shop.lua`). It keeps no state of its own: a purchase spends Candles and changes whatever
the row's kind owns (`profile.items`, `profile.bag`).

| Function | Returns |
|---|---|
| `Shop.list(db)` | every valid row in `ns.ShopRows` order: `{ key, kind, section, name, icon, detail, count, price, have, how, affordable, blocked }`. `blocked` is the kind's refusal (`"full"`, `"unknown"`) or nil. Creates nothing |
| `Shop.buy(db, key, now?)` | `true, events` or `false, "noProfile" \| "unknownRow" \| "unknownKind" \| "funds"`, or the kind's own reason. Check (row, kind, room, Candles), then `Economy.spend` (ledger text: the row's name, "x3" for a bundle) and the kind's `grant`, in one call; a refusal changes nothing |
| `Shop.register(kind, handler)` | registers or replaces a row kind: `{ describe(row) -> { name, icon, detail }, have(db, row) -> n or nil, check(db, row) -> true or false, reason, grant(db, row) }`. `grant` only runs after `check` passed |
| `Shop.addRow(row)` | adds a row (same key: replaces it). `row = { key, kind, price, section, how, ... }` plus whatever its kind reads (`item`, `count`) |
| `Shop.valid(row)` | a key, a registered kind, a whole positive `price` and a non-empty `how`. A row that is not valid is not listed and cannot be bought |

- **The hook for later systems** (#32, #33, #34): a Core file calls `ns.Shop.register("latent", {...})`, a Content file calls `ns.Shop.addRow({...})`. Kinds and rows
  are looked up when the shop is listed or bought from, never at load, so the order of files does not matter. `tests/shop_test.lua` registers a throwaway kind and
  buys it, and the `shop` scenario does the same through the screen.
- **Shipped kinds:** `material` (`check`: the item is a material and `have + count <= Shop.MATERIAL_MAX` (9999, where `Game.grantMaterial` would clamp); `grant`:
  `Game.grantMaterial`) and `supply` (`check`: the supply exists and `have + count <= Profile.BAG_MAX`; `grant`: into `profile.bag`). Neither clamps: a purchase that
  does not fit whole is refused before any Candle is spent.
- **Rows:** `material_<item>` for every key of `ns.MaterialOrder` (count 1, price 2) and `supply_<key>` for every key of `ns.SupplyOrder` (count 3, price 1).
  `ns.ShopSections` orders the headings (`materials`, `supplies`, `upgrades`); a section with no row is not shown.
- **`how` is required:** the sentence on how to get the same thing without Candles. `tests/shop_test.lua` checks every shipped row has one.
- **Prices** live with what they price: `Economy.PRICE` for the draw and the continue, `ns.ShopRows[i].price` for shop rows.
- Events: the `currencySpend`, then `shopBuy {key, kind, item, count, price, balance, have}`.

## Commendations (#74)

`Core/Commendations.lua` owns release quotes, protection checks and Quartermaster purchases. `profile.commendations`
is an optional nonnegative integer balance, repaired on load with no save version change. `Profile.recruit` retains
spare copies while using the oldest owned form of the line for the existing duplicate rewards.

- `Commendations.releaseOptions(db, uids)` returns per-copy availability and a bulk quote. `Game.releaseCreatures(db, uids)`
  rechecks the entire selection, including counts by evolution root and all saved team references, before deleting
  any copy or crediting either currency. The commit returns a `release` receipt with the quantity and both rewards.
- `Commendations.shop(db, now)` lists the permanent offers plus a boss from `Content/Quartermaster.lua` when server
  seconds are available. `Game.buyQuartermaster(db, key, now, shownWeek)` rechecks the displayed week for a boss and
  verifies room and funds at the click. It uses the existing shop handlers for materials and idols and returns a
  `quartermasterBuy` receipt. Its stock and balance are independent of Candle spending and draw RNG. Its check refuses
  a `limited` creature (#73's holiday recruits) whatever a stock row says.
- Wave 6: spare copies are not more creatures. `Book.counts` and the own-N Feats count Book entries, the evolve Feats
  count different evolved forms, `Rank`'s legacy conversion takes each line's best level, `Book.branchTaken` is not
  reopened by a spare base copy, and the event panel's "yours" is `Profile.lineEntry`. `tests/wave6_integration_test.lua`.
- #87, the veteran stock: a `Content/Quartermaster.lua` row may carry `rank` (the Adventurer Rank that opens it) and `weekly`
  (how many the Quartermaster sells a week, from the Tuesday reset). `profile.qmBought = { week, [item] = n }` is optional and
  repaired by `Commendations.repair`; the check refuses `"rankLocked"` and `"quartermasterStock"`, and `shop` rows carry
  `rank`, `weekly` and `left`. A row of kind `"tome"` sells one tome (the shop handler in `Core/Tomes.lua`).

## Tomes of Knowledge (#87)

`Core/Tomes.lua` (pure) and `Content/Tomes.lua` (`ns.TomeOrder`; items of kind `"tome"` with a fixed `xp`). A tome is a
stack in `profile.items`, at most `Tomes.HOLD_MAX`; a grant past it is lost and never listed (`Tomes.grant` returns what it
added). No save version: `Tomes.repair` (from `Profile.repair`) keeps whole stacks and drops a bad `faireTomeDay` or Scribe
counter.

- `Tomes.quote(db, uid, key, count?)` and `Game.feedTomes(db, uid, key, count?)`: one commit through `Progression.addXp` to
  any creature, bench included; feeding takes only what the creature can use before its cap and returns one `tomeFeed`
  event (`from`, `level`, `levels`, `wasted`), or `false, "inRun" | "unknown" | "unknownTome" | "noTome" | "maxLevel"`.
- Sources: `Tomes.roll(run)` once per cleared floor of a repeat clear at or above `DROP_LEVEL` (24), on its own stream
  `run.tomeRng` (validated by `Run.validate`), so no combat, recruit, material, latent or Idol number moves; the wave 9
  dungeons (31 to 40) use `DROP_TABLE`'s level-30 row. `Tomes.faireItems` (the Faire's first win of a day, inside
  `finishRun`), `Tomes.bountyPrizes`, the Quartermaster's tome rows and the Scribe (`Game.scribeQuote`,
  `Game.scribeTome`: essences of the colour held most, `SCRIBE_WEEKLY` a week) open at Adventurer Rank `OPEN_RANK` (50).
- The view: Team's Tomes panel (`UI/Screens/TeamTomes.lua`, `UI/Data/Tomes.lua`, opened from Team Upgrades); Results folds a
  dropped tome like a material ("Tome: <name> xN"). QA: scenario `tomes87`, `tools/qa/shots_tomes.mjs`. The economy model's
  `TOMES` knob (default 1, the feeding player; `TOMES=0` reproduces wave 8) and `ONLY`.

## Continue after a defeat (in `Core/Game`)

- `Game.submitMove(db, path, now?, opts?)`: with `opts.offerContinue` a lethal move leaves the run **downed** when a continue can be bought (continues left and
  the Candles for one): `run.hp = 0`, `run.downed = true`, the floor kept, and the log ends with `downed {price, balance, used, left}` instead of `defeat`.
  Without the option (tests, the simulator, any caller that cannot show the offer) a lethal move ends the run exactly as before. The battle screen is the only
  caller that passes it.
- While downed, `submitMove` returns `{}, "downed"` and `useActive` / `useSupply` return `false, "downed"`; nothing changes.
- `Game.continueInfo(db)`: `{ price, balance, affordable, used, max, left, downed }`, nil without a run. `Game.MAX_CONTINUES = 2`.
- `Game.continueRun(db, now?)`: `true, events` or `false, "noRun" | "notDowned" | "noContinues" | "funds"`. Spends `Economy.PRICE.continue` (ledger text "Continue")
  and restores the team in one call: a swapped leader back first (`Combat.swapLeader`), binds, changed attributes and skill delays (cd above `cdMax`) undone,
  `status.poison / haste / veil / atkDown / rcvDown` cleared, totals recomputed, `hp = maxHp`, `downed = nil`, `run.continues + 1`. The team's own statuses
  (`shield`, `moveBonus`, `buffs`, `bonusCombos`, `noSkyfall`), the board with its hazards, the enemies and `run.rng` are untouched. The log is the spend, then
  `continue {n, price, balance, hp, maxHp, rcv, cleared = {names}, swapSlot?, team, teamStatus}`; `swapSlot` and the snapshot are the same fields a swap expiry
  sends, and the events go through `trackStats`, so the damage tally follows the leader back.
- `Game.giveUp(db)`: events of the defeat (`finishRun`), or `{}` plus `"noRun" | "notDowned"`. `Game.abandonRun` on a downed run also finishes it as `"defeat"`.
- `Run.validate` accepts 0 HP only with `downed == true` (and drops a `downed` flag on a run with HP), and cleans `run.continues`. So the offer survives a load.
- A continued run: `rewards.continues = n`; `Progression.medalsMet` never returns `swift` and `medalProgress` marks the Swift record `continued = true, met = false`;
  `prog.best` / `heroicBest` are not updated. Everything else in `finishRun` is unchanged.

## Event log (returned by `Game.*`, presented in order)

Events are copies: changing one never changes `db`. Numbers are the values *after* that step, so the UI can present without reading the final state.
Every field added after the first version is optional, so an older presenter keeps working.

Order inside `submitMove`: `board`, `comboTotal`, `attack` / `enemyDefeated` (slot order), `enemyStatus` (thresholds), `heal`, `poisonOrbs` (only when Poison orbs matched), `statusTick` / `cooldowns` (step 4),
then, while an enemy is still alive, the board hazards (`Combat.tickBoard`: `statusTick{what="flood"}`, `statusTick{what="fuse"}`, `explode`; nothing at all on a board
without the maps), then (unless an explosion felled the team) `countdown` for each living enemy, then per acting enemy `enemyAction` + `intent`, then `intent` for enemies refreshed without acting,
`statusTick{what="shield"}` (end of turn), and finally `defeat`, or `floorClear` + (`floorStart` + preemptives | `victory` + `levelUp` / `recruit`).

- `runStart {runId, dungeon, board, hp, maxHp, tutorial?, heroic?, modifier?}`: first event of `startRun`.
- `board {before, steps, after, swaps}`: the board view animates the matches. `steps[k].combos[j].n` is the running combo number (1-based across cascades).
- `comboTotal {combos, mult}`.
- `attack {slot, attr, raw, targets = { {enemy, amount, hp, mult = "weak"|"strong"|nil, absorbed, nullified, need?, endured?, killed} }, mass, sub, breakdown = {combo, leader, cond, buff, awaken?, awakenFired?}, leaderFired?}`.
  `awaken` (#5) is the awakenings' part of this attack (orb awakenings x Enhanced Combos; nil when x1), `awakenFired` the self awakenings that applied. Main and sub attacks have their own breakdown.
  `raw` is damage before attribute, shields and DEF; `leader` is every leader/helper multiplier together (after the x8 cap); `cond` is the board-conditional part.
  For `absorbed` targets `amount` is the HP the enemy gained. `need` = the combos a shield asked for (when `nullified`); `endured` = the hit was capped so an enemy kept 1 HP (tutorial).
  A phased enemy is never in `targets`; an attack with nothing to hit emits no `attack` event.
- `heal {amount, hp, cured, awaken?}`: only when a Heal combo matched (the veil multiplies it). `awaken` (#5): the Enhanced Heal Orbs multiplier when one applied.
- `enemyDefeated {enemy, drop?, chance?}`: `chance` is the drop chance that was rolled, pity included.
- `enemyStatus {enemy, status = "enraged", mult}` or `{enemy, status = "threshold", action, phase?}`: changes what the enemy does next, never what lands this turn; a refreshed `intent` follows.
  `phase = true` when the threshold also swapped the enemy's pattern (a second phase: the threshold action first, then the new pattern from its first action).
- `statusTick {what = "poison", amount, hp, expired}` (poison never takes the team below 1 HP) or `{what = "shield"|"haste"|"moveBonus"|"buff"|"bind"|"enemyShield"|"absorb"|"comboShield"|"veil"|"phased", expired = true, slot|enemy|attr|family}`.
- `cooldowns {cds = { [slot] = cd }}`, `countdown {enemy, cd}`.
- Board hazards (after the step-4 statuses, so poison's 1 HP floor never undoes a blast; skipped on a move that clears the floor, which stops the clock):
  `statusTick {what = "flood", flooded = { {cell, turns} }, receded = { cells }, expired = true|nil}` every turn the board has water;
  `statusTick {what = "fuse", fuses = { {cell, fuse} }}` every turn it has bombs (still-ticking ones);
  `explode {cells, hits = {dmg per bomb}, amount, hp, hpBefore, to = "blight", key = actionKey, text, from = enemyKey}` when a fuse reached 0. Each bomb deals its stored
  `dmg` through the team shield and leader damage reduction (minimum 1, like an attack hit) and can defeat the team; the enemy phase is then skipped. Stats fold it in
  like an enemy hit (`lastHit`, the `bigHit` defeat cause, lowest HP).
  Water and bombs are board state, so they carry to the next floor with the orbs (a floor-clearing move does not tick them).
  Timing: a flood cast with `turns = n` (in the enemy phase or as a preemptive) blocks exactly the next n moves; a bomb with `fuse = n` explodes after the n-th move
  that follows it, unless matched or converted first.
- `poisonOrbs {orbs, amount, hp, hpBefore}`: matched Poison orbs cost `max(1, floor(maxHp x Combat.POISON_ORB_PCT))` each (4%), never below 1 HP, not mitigated; `hp` is the HP after.
- `enemyAction {enemy, action, key, text, preemptive?, hp = teamHpAfter, ...}`, by action: `lock` `locked = {cells}` (newly locked, sorted; `of` = the colour for a by-colour lock; never `changed`, which means a type change);
  `poisonOrbs` `changed, to = "poison"`; `attack` `hits = {dmg, ...}` (after the team shield and reduction);
  `blight` `changed = {cells}, to = "blight"`; `flood` `cells, turns` (every cell the water now covers); `bombs` `changed, to = "bomb", fuse, dmg`; `convert` `changed, from, to` (the list may be empty); `poison` / `bind` / `shield` / `absorb` / `comboShield` / `haste`
  `status = {<name> = {...}}` (bind also `slot`; a bind of several members also `slots` and `status.binds = { {slot, turns} }`, while `slot` and `status.bind` keep the first); `phase` `status = {phased = {turns}}`; `veil` `status = {veil = {mult, turns}}`; `heal` `amount, enemyHp`.
- `intent {enemy, intent, cd}`: the next intent and countdown. Intent fields: `{key, action, text, icon, amount, hits, n, turns, slot, slots, attr, combos, reduce, seconds, pct, from, to, mult, rows, fuse, override}`.
  Bind: `slot`; with the spec's `n > 1`, `slots` (sorted, the first pick included, never more than the team has). The first pick is the same single RNG draw a one-member bind makes.
  Flood: `rows` (bottom rows, no RNG) or `n` (random dry cells, picked when it lands), `turns`. Bombs: `n`, `fuse`, `amount` (per bomb, pre-mitigation: spec `dmg`, else ATK x `mult`, enrage applies).
  `intent.amount` is per hit and **pre-mitigation**. Convert intents carry no count (the board changes before it lands).
- `active {slot, skill, cd, hp, effects}` and `supply {index, key, effects, hp}` share effect records: `{kind = "convert", from, to, changed}`, `spawn`, `delay {turns, enemies}`,
  `shield {reduce, turns}`, `heal {amount, hp}`, `cure`, `cleanse {to, changed, cured}`, `buff {attr|family, atkMult, turns}`, `moveTime {seconds, turns}`,
  `gravity {pct, targets}`, `strike {attr, targets}`, `reroll {board}`, `drain {cells}` (every flooded cell dries), `defuse {to, changed}` (every bomb becomes `to`, default Fire), `unlock {cells}` (every lock comes off); `cleanse` also turns Poison orbs to Heal (`changed` lists Blight and Poison cells together, sorted). `enemyDefeated`, `floorClear` and friends can follow.
- `floorClear {floor, floors, xp, gold}` (a Heroic run: the totals are already x`rewardMult`, floored) and `floorStart {floor, floors, enemies}`.
- `cellsOpen {floor, cells}` (#69): in a dungeon with `cells` (the Stockade), every orb still locked when a floor is cleared is
  unlocked (`Board.unlockAll`), between `floorClear` and the next `floorStart`; `cells` lists them, sorted. Not sent when no lock
  was left. `Present.cellsOpen` takes the padlocks off and shows "The cells open" before the walk.
- `victory {result, rewards}` and `defeat {result = "defeat"|"abandoned", rewards}`; `rewards` is also `db.lastResult`.
- `currency {amount, source, detail?, balance, family?, n}` after a `victory`, one per Candle grant of the run (see "Core/Economy API"). The battle
  presenter has no step for it: the header and the toast show it once the results screen is up.
- `levelUp {uid, key, level, from, cost?, catchUp?}` (`cost` when from Training), `recruit {uid, key, duplicate, skill, gold?, cdFrom?, cdTo?, starter?, contract?}`
  (a duplicate below its skill cap raises the skill level and carries the active's base and new cooldown; at the cap it becomes `gold`; `contract = true` when a contract completed), `evolve {uid, from, key}`.

`rewards = { result, runId, dungeon, floor, floors, turns, hp, maxHp, xp, gold, firstClear, heroic?, levelUps, recruits, items, unlocked, lostDrops, corrupt?,
camp = {xp, count, levelUps}, contract = {key, progress, need, gained, completed, recruit}, medals = {{id, name, gold, dungeon, heroic?}}, medalsMissed = {{id, name, desc, need, got, met}},
supplies = {used, returned}, recap = {bestCombo, totalDamage, bestHit, lowestHp, mvp, lastHit, cause, causeInfo},
currency = {total, balance, grants = {{source, amount, detail}}}? }`. `camp` is always present; `medals` holds only newly earned
medals (medal gold goes to `profile.gold` but is not in `rewards.gold`); `rewards.items` holds a trophy on the first normal clear only. Read `supplies`, `medalsMissed` and
`recap.cause` defensively: a result still pending after an upgrade may lack them.

## Rules the core guarantees

- **Interaction order:** every UI call goes through `Game.*`; a rejected call returns an empty list plus a reason and changes nothing.
- **Determinism:** all randomness is `ns.RNG` (Park-Miller). The whole state is one number saved in `run.rng`. The constants are floats on purpose:
  Fengari's integers are 32-bit and integer products would overflow, while float products stay below 2^53 and are exact on Lua 5.1 and 5.3.
  A rejected move draws no RNG. A normal run's RNG stream is unchanged by features it does not use (modifiers return nil weights).
- **Rewards once:** XP, gold, drops, contract progress, camp XP, medals and unused-supply returns are all granted in `finishRun`, after the `claimed[run.id]` guard.
  A Heroic win never touches the normal `clears` / `best` (they drive first clear and contract unlock).
- **Medals** are judged in the commit by `Progression.medalsMet(dungeonKey, run)` from `run.team` (the start snapshot, helper included) and `run.turn`.
  Restricted rules are `Progression.RESTRICTIONS`: `noFire`, `oneFamily` (the first family only), `noHealers`, `noShadow`, `noFrost`, `smallTeam` (at most `Progression.SMALL_TEAM` = 4
  members since #62, the helper included); `Progression.restrictionOffenders(rule, team)` lists who broke one (`smallTeam`: every member after the fourth, in slot order). The cards' verdict reads the offenders, so each
  rule's offender list is empty exactly when the rule holds.
  `Game.restrictedCheck` runs the same judgement (`Progression.medalProgress`) on a saved team's members before a run, so the cards can say whether a team qualifies.
- **The active team:** `Run.new`, `Profile.teamUids`, `Game.teamPreview`, `Game.leaderEvolution` and through it `Game.nextGoal` all read `profile.activeTeam`.
  A run plays from its own snapshot (`run.team`); while one is in progress `setActiveTeam`, `copyTeam` and `clearTeam` refuse (`setTeamSlot` does not: the Team screen locks slot edits itself).
  Once a starter is chosen the active team is never empty through these calls: an empty team cannot be made active and the last saved team cannot be cleared.

## Progression, contracts, medals, supplies

- **Evolution:** `Progression.evolveLevel(key)` (12, or the cap if lower; nil when the creature does not evolve), `Progression.evolvesWith(itemKey)` lists the creatures an item evolves (`Describe.itemUse` renders "Evolves Wolf Master Nandos"); `canEvolve` returns `notMaxLevel` for a low level
  (the UI words it as "level 12"), `missingItem`, `gold`. The evolved form keeps level, XP and skill. `Describe.evolveNeeds(key)` renders the requirement.
- **Training:** `Progression.trainCost(level, highest)`; below `highestLevel - CATCHUP_GAP (2)` it is `10 + 5 x level`, else `20 + 15 x level`. Training keeps earned XP.
- **Contracts:** `Game.contractsUnlocked` (`profile.dungeons.westfall.clears >= 1`); `Game.contractOptions` lists every non-evolved, non-retired creature
  (`Progression.contractable`) as `{key, name, need, owned, skill, skillCap, rarity, drops = {{dungeon, chance}}}`; `Game.setContract` returns `true` or `false, "locked"|"unknown"|"notContractable"`
  (picking the current target again keeps progress; switching starts at 0 and the UI confirms). Gain per victory = 1 (`contractGain` = 2 on Heroic) + 1 per new medal; progress past `need` is dropped;
  completion goes through `Profile.recruit` and the recruit is not repeated in `rewards.recruits`. `Describe.contractLine(contract)` renders progress.
- **Camp XP:** `floor(rewards.xp x Progression.CAMP_SHARE (0.3))` to owned creatures off the run's team (by uid) below their cap; recruits of this run join after it.
- **Leader cap:** `Skills.LEADER_ATK_CAP = 8` clamps stacked leader x helper ATK (`Skills.leaderAtk`); `Skills.conditions(defs, summary)` says which conditions a turn met.
  The helper (the borrowed slot-6 member since #62, always the last of `run.team`) is marked `run.team[i].helper = true` and its skill
  multiplies with the leader's (`Skills.leaderDefs(run)`).
- **Pity:** `Combat.PITY_STEP = 0.05` per miss. A victory commits `run.pity`; a defeat or abandon adds only `run.misses` (lost drops never reset pity). Enemy instances carry `chance`.
- **Supplies** (`ns.Supplies`, `ns.SupplyOrder` in `Content/Items.lua`; effects use the active vocabulary): `Game.supplies(db)` lists `{key, name, icon, cost, desc, count, loadout}`;
  `Game.buySupply` reasons `"unknown"`, `"badCount"`, `"gold"`, `"full"`; `Game.setLoadout` reasons `"badLoadout"`, `"tooMany"`, `"unknown"`, `"notOwned"`. `startRun` copies the loadout into `run.supplies`
  and takes them from the bag only after every refusal has passed (it brings what the bag holds, in loadout order). Unused supplies return in `finishRun`.
- **Defeat cause** (`rewards.recap.cause`, defeat only), judged from the floor the team fell on, in this precedence: `comboShield` (hits nullified on 2+ turns by one enemy), `absorb`, `bigHit`
  (one action >= 40% of max HP), `poison` (ticks >= 15% of max HP), `attrition`. `causeInfo` carries detail for the tip. `rewards.medalsMissed[i].met` says whether this run met that medal's own condition.
- **`Game.nextGoal`** priority (#81, `Core/Goals.lua`, DESIGN "The Next line"): prepare (the team is under the frontier dungeon's level, or hard content is next with an
  unevolved leader: a ready team evolution, a replay for XP (wave 8, kind `replay`: the team averages more than a level under the frontier stage and nothing
  else can be done now; `target` the dungeon, `stage` the stage key, the dungeon's own for its main stage; `Goals.farBehind(ctx)`, `Goals.replayStage(p,
  level)`, `Goals.replayGoal(db)` for the economy model), the evolve prep with its missing level and gold, Train, at the cap (wave 8: a payable limit break,
  then plus points at the final cap, from `Game.capSinks`), an Idol), a team evolution ready now, the frontier stage or dungeon, Candles for a draw, Idols or a payable limit break,
  today's daily, a missing medal (the Heroic medal is skipped), a score rank still to reach (Revision 9, kind `rank`), the contract, the collection.
  `target` is a uid (evolve, train, limitBreak, plus, awaken), a dungeon key (dungeon, replay, medal, rank), or nil. A click on a replay goal starts its stage. The unspent-gold goal (`GOAL_GOLD`) is gone.
- **Score ranks (Revision 9, #38):** `Ranked.score(stats)` adds four whole-number parts from the run's own stats: speed (`SPEED_PER_TURN` 40 per turn under `SPEED_TURNS` 24),
  combos (`COMBO_PER_COMBO` 80 per combo in the best move, up to `COMBO_CAP` 8), damage (1 per `DAMAGE_PER_POINT` 100 dealt, up to `DAMAGE_CAP` 400) and HP left
  (`HP_POINTS` 400 x HP / max HP). The rank is the first of `dungeon.ranked.ranks` (highest first, Content) whose `min` the score reaches; the lowest rank has min 0.
  `Ranked.record(p, key, def, stats)` runs inside the victory commit (heroic never): it raises `profile.ranked[key].best` and `bestRank`, and pays the rank's gold once per
  profile (`claimed[rank]`). `rewards.ranked = { rank, score, parts, best, bestScore, bestRank, gold, firstRank, premium }`; `premium` is recorded and not granted (a hook for the
  premium currency). `Ranked.share(p, key)` is the one read a guild-sharing feature (#39) needs. `rewards.unlockedAlso` names a second dungeon a clear opened.
- **Elites and the tutorial:** a pool floor may name `elite = enemyKey` (spawns first, flagged `elite = true`). The Elwynn tutorial (`Dungeons.elwynn.tutorial`) has a scripted board and path,
  `enemiesBy[leader attribute]`, `hpScale`/`atkScale`, `firstCd`, `endure`, `leftHp`/`rightHp`, and `Run.calibrateTutorial` sizes the two enemies' HP from an exact dry run of the scripted move so floor 1
  can never end before move 3 and the right-hand enemy's small hit always lands on move 2. How often floor 1 ends on move 3 depends on play (`bash scripts/lua.sh tools/sim/tutorial.lua 200`).
- **Heroic** (`dungeon.heroic = { modifier, recommended, hpMult, atkMult, rewardMult, contractGain, bossDrop, medal }`): every enemy spawns with HP x`hpMult` and ATK x`atkMult` on top of the floor `scale`
  (`Run.makeEnemy`); rewards x`rewardMult` once in `finishRun` (camp XP follows; medal and duplicate gold are not scaled); `rewards.heroic = true`, `firstClear = false`, no trophy; a win bumps
  `profile.dungeons[key].heroicClears` and lowers `heroicBest`. Modifiers live in `Core/Combat.lua` and each is nil-safe for hand-built runs:
  `blightSkyfall {weight}` and `scorched {heal}` via `Combat.skyfallWeights(run)`; `restless {cd}` via `Combat.countdown`; `fog {seconds, combos}` in `Combat.moveTime` and `Combat.makeIntent` (boss combo shields only);
  `bloodmoon {below}` via `Combat.applyBloodmoon` at spawn; `tide {turns}` (Blackfathom) in `Combat.makeIntent` (every flood intent `turns` longer); `fallout {weight, fuse}` (Gnomeregan) in
  `Combat.skyfallWeights` (Blight at `weight`) and `Combat.makeIntent` (every bomb fuse `fuse` shorter, minimum 1). `heroic.hazards = { [enemyKey] = { actionKey, ... } }` (optional) puts those actions at the front
  of that enemy's pattern for the Heroic run only (`Run.applyHazards`; Westfall's Defias Watchman gets Poison Flask, Shadowfang's Commander Springvale gets Chains of Justice). `Describe.modifier(x)` and `Describe.heroic(x)` give the card text; UI text never carries a literal multiplier.
- **Hard dungeons:** `dungeon.hard = true` (Shadowfang, Blackfathom, Gnomeregan) marks content tuned against evolved leaders: `Game.hardTarget` and the cards' "Best with an evolved leader" note (`D.dungeonHard`) read it.
- **Shadowfang mechanics:** `convert`, `phase` and `veil` enemy actions. `Combat.targetable(e)` is false for a phased enemy (`Combat.currentTarget` skips it; mass attacks, gravity and strikes pass it by; `Skills.canUse` refuses an
  all-strike active when nothing is targetable). `Combat.healOrbMult(run)` multiplies only Heal-orb healing, so every preview of an active or supply stays true. Phase and veil tick at step 4, so `turns = 1`
  means exactly the team's next move. `Describe.enemyStatus(e)`, `Describe.teamStatus(run)` and `Describe.intent` render them. The `multiCombo` leader condition is in `Skills.CONDITIONAL`.
- `Combat.intentDamage(run, intent)` is the mitigated damage an attack intent would deal now (used for lethal warnings).
- **Threshold patterns** (Blackfathom, Gnomeregan): a threshold may carry `pattern` next to its `action`. When it fires the enemy's `pattern` is replaced (a deep copy) and `step` reset;
  `e.fresh` keeps the next landing from advancing the step, so the order is the threshold action, then the new pattern from its first action. Content keeps the action out of the
  new pattern's first place (Aku'mai's Rising Tide, Thermaplugg's Bomb Frenzy come last in theirs), so a phase never casts it twice in a row (`tests/revision7_test.lua`).
- **Second families:** a creature's optional `family2` (the Gnome Tinker: Peon and Gnome; Thermaplugg: Gnome and Machine) is copied into the run snapshot; `Skills.matches` (leaders, buffs)
  matches a family filter on either one. `Describe.familyText(c)` / `D.familyText(def)` render "Peon/Gnome". `tests/balance_test.lua` reads it, so the x10 pair bound counts it.

## Content contracts

- `Orbs.lua`: `ns.Orbs.info[type] = {name, color, glow, icon, short}`; `ns.Orbs.mult(atkAttr, defAttr)`.
- `Awakenings.lua` (#5): `ns.Awakenings[key] = { name, short, kind, scope = "team"|"self", icon, ...params }` (kinds `orb{orb, pct, bigPct, big}`, `combos{n, mult}`, `time{seconds}`,
  `skillBoost{turns}`, `stat{stat, pct}`; the file header has the rules) and `ns.AwakeningOrder` (display and evaluation order). Icons are verified client icons (`tests/awaken_test.lua` checks them).
- `Creatures.lua`: `ns.Creatures[key] = { name, short?, family, family2?, attr, sub, rarity, maxLevel, hp = {l1, max}, atk, rcv, active, leader, awakenings = {key, ...}, evolvesTo, evolveItem, evolveGold, evolutionChoices?, asset, icon, flavor, retired?, contractOnly? }`;
  `short` is the name on the Results recruit row when the full one does not fit; `ns.Starters`; `ns.RarityCap`.
- `Enemies.lua`: `ns.Enemies[key] = { name, short?, family, attr, hp, atk, def, cd, pattern = {actionKeys}, preemptive, heroicPreemptive?, heroicTeamAction?, thresholds = {{below, enrage|action, pattern?}}, recruit, dropRate, asset, icon, boss?, elite? }`
  (`short`: the battle name when the full one does not fit its 120 px row at 11 pt); `ns.BOSS_REPEAT_DROP = 0.25`.
- `Skills.lua`: `ns.Actives[key]`, `ns.Leaders[key]`, `ns.EnemyActions[key]`; effect vocabularies are in the file header. Board-mechanic actions: `rising_water` (bottom row, 2 turns:
  Tide Priestess, Aku'mai), `rising_tide` (bottom 2 rows: Aku'mai below half HP), `flash_flood` (6 random cells: Twilight Aquamancer), `bomb_toss` (3 bombs, fuse 3, ATK x1: Dark Iron Agent),
  `thermaplugg_bombs` (3, fuse 4, x0.8), `thermaplugg_volley` (5, fuse 3, x0.6); `bomb_volley` (5, fuse 2, x0.7) is a template no enemy uses. `kelris_sleep` is a bind with `n = 2`.
- `Dungeons.lua`: `ns.Dungeons[key] = { name, zone, order, recommended, hard?, floors = { {pool, count, scale, elite?} | {boss, adds, scale} }, unlock, rewards, medals, heroic, tutorial?, art }`; `ns.DungeonOrder` (the chain in order, Ragefire Chasm and the Stockade included, then the Proving Grounds: twenty-one entries since wave 10; the zones (#70) keep their own `Zones.order()`, and the daily dungeons (#67), events (#73, #94) and the tournament (#93) are in `ns.Dungeons` but not in the order), `ns.MedalOrder` (the three normal medals), `ns.MedalNames`.
- `Shop.lua` (loaded last): `ns.ShopRows` (the Candle shop's rows with their prices) and `ns.ShopSections`; see "Core/Shop API".
- `Items.lua`: trophies (`ns.Items`), supplies. `AssetIds.lua`: verified client ids (evidence in `docs/research/assets.md`). Every enemy and creature `asset` key is the snake_case form of an `ns.AssetIds.creatures` entry.

## UI contracts

- `ns.Theme`: colours, fonts, `Theme.ApplyBackdrop(frame, style)`, `Theme.ANIM = { full = 1, reduced = 0.6, minimal = 0.15 }`.
- `ns.Sequencer`: `seq = Sequencer.new(owner)`; `seq:Add(fn, duration)`, `seq:Wait(t)`, `seq:Run(onDone)`, `seq:FinishAll()` (runs every remaining step with `instant = true`), `seq:Clear()`. One OnUpdate, removed when idle.
- `ns.BoardView` keeps `view.flood[i] = turns` and `view.meta[i] = fuse` beside its cells (from `SetBoard`, moved by the drag and resolve steps like the core moves
  them). `UI/BoardHazards.lua` draws them: a water overlay per flooded cell on its own layer (over the orbs, under the effects and the held orb) with the turn count, and
  the fuse as a FontString on the orb sprite (`orb:SetFuse(n)`, a pulsing red ring at 1 via an AnimationGroup, no OnUpdate). `:PlayFlood(cells, turns)`,
  `:PlayFloodTick(flooded, receded)`, `:PlayDrain(cells)`, `:SetFuses(list)`, `:PlayExplode(cells, onDone)`, `:GetFx()`, `:PlayChanged(cells, toType, onDone, fuses)`.
  Water animations are cosmetic; `_layout` repaints the water from the model, so a skip ends on the committed board.
- `ns.BoardView` keeps `view.lock[i] = true` beside `flood` and `meta` (read from `board.mods`, moved by `_applySteps` with falls, dropped with matched cells and spawns). `orb:SetLocked(on)` (`UI/OrbArt.lua`) draws a steel
  ring and a padlock (`Media/Orbs/lock`), so a lock travels with its sprite. `_beginDrag` refuses a locked orb (a shake and `view.onLockedTouch(cell)`), the tracker gets `view.lockWall`, and `_wallClamp` stops the
  held sprite at a lock's edge. `UI/BoardHazards.lua` has `:PlayLock(cells)`, `:PlayUnlock(cells)`, `:SetLocks(set)` (after a reroll) and `:IsLocked(i)`. `Battle` plays `enemyAction` lock (padlocks close) and the
  `unlock` effect, and `Present.poisonOrbs` shows "-N POISON" over the HP bar. First-time hints: `locks` and `poisonOrbs` (`Screens/Battle/Hints.lua`).
- `view.dim[i] = turns` (dimmed orbs, from `board.mods`) moves with its orb through swaps (`_swapInto`) and falls (`_applySteps`) and is restored by `CancelDrag`; `orb:SetDim(turns)` darkens the sprite and
  draws the count. `view:GetMods()` gives `board.mods` shape for the live combo count (`Stage.liveCombos`); `:PlayDim(cells, turns)`, `:TickDims(left, gone)`, `:ClearOrbMods()` (after a reroll). Hint key `dim`.
- `view.cloud[i] = turns`: one cloud tile per cell on a layer over the orbs and water (level base+8) and under tape, spinners, the start ring and the held orb, mirrored by cell parity so the tile does not repeat; one count in the first cell.
  `:PlayCloud(cells, turns)`, `:TickCloud(left, gone)`; `GetMods()` and the hint helper `seenTypes` leave clouded cells out. Hint key `clouds`.
- `view.hid[i] = turns` (hidden orbs, from `board.mods`) moves with its orb through swaps, falls and `CancelDrag`; `orb:SetHidden(on)` makes the sprite draw the cover (`Media/Orbs/hidden`, the pseudo orb type `hidden` in `Orbs.info`) in place of
  its type, with the cover's glow, no fuse and no icon ring. `_beginDrag` keeps a covered orb covered in the hand (glow, ghost) and calls `view.onPickup(cell, nil)`, so no strong/weak arrow shows; `view:GetMods()` marks covered orbs unmatchable for the live
  combo count; `Hints.lua` reads `seenTypes(board)`, which skips covered cells. `:PlayHide(cells, turns)`, `:TickHide(left, revealed)`, `:ClearOrbMods()` (after a reroll). Hint key `hide`.
- `view.spin[i] = turns`: a ring overlay per cell (`UI/BoardHazards.lua`); `_swapInto` calls `_spinOrbs()` after each swap (the same rule as `Board.spin`, one type per swap, the held orb and the ghost included). `:PlaySpin(cells, turns)`, `:TickSpin(left, gone)`. Hint key `spinners`.
- `view.startCell` (set by `Sync` from `run.startCell`, by the `forceStart` enemyAction presentation, cleared when a move is sent): `view:SetStartCell(cell, animate)` draws the pulsing ring, `_beginDrag` refuses any other press
  (`_startRefuse`: shake, "Start from the glow", `view.onStartRefused(cell)`). The enemyAction event carries `cell` (and `startCleared = true` when a later lock or tape took the cell). Hint key `forceStart`.
- `view.tape[i] = turns` (a cell effect, so it never moves with an orb): `UI/BoardHazards.lua` draws a strip overlay per cell on its own layer (over the orbs, under the held orb) with the count; `view.lockWall` and `view:IsWall(i)` cover locks and tape for the
  tracker, the pickup refusal (`onLockedTouch(cell, "lock"|"tape")`) and `_wallClamp`. `:PlayTape(cells, turns)`, `:TickTape(left, gone)`. Hint key `tape`.
- **Board size in the battle (#47):** `Screens/Battle/Board.lua` builds one `BoardView` per size the first time that size is needed (`buildView(s, cols, rows)`: cell = `floor(min(384 / cols, 320 / rows))`,
  origin = centred across the 384 px area and flush with its bottom; `view.originX/originY` hold it) and keeps them in `s.views["6x5"]`, `s.views["7x6"]`. `BU.useBoard(cols, rows)` makes the run's size the current `s.view` (hides the other, tells
  the window with `UI.SetBoardCell(view.cs)`); `Sync` calls it before it shows or fills the board and resets the cell when no run is on screen. `BU.boardXY()` is the current board's corner (the bomb blasts start there). `UI.SetBoardCell(px)`
  makes `UI.MinScale()` use that cell (default 64) and lifts the window at once if it is below the new floor. The QA board finders (`tools/qa/lib.mjs`, `guards.mjs`, `oldsaves.mjs`, `playthrough.mjs`) accept both frame sizes and read the column count from the frame's shape.
- Leader-granted board size (#48): `Skills.boardSizeOf(team)` reads the slot-1 leader's `{ kind = "boardSize", size = "7x6" }` effect (`nil` for any size `Run.isBoardSize` refuses); `Run.new` fills a board of that size (the tutorial stays 6 x 5).
  `Describe` says "Battles on a 7x6 board when leading". Caps scale with the board: `Board.lockMax(b)`, `Board.poisonMax(b)`.
- `ns.BoardView.new(parent, opts)`: `:SetBoard`, `:SetInputEnabled`, `:SetMoveTime`; callbacks `onMoveFinished(path)`, `onPickup()`, `onSwap(n)`; `:PlaySteps(steps, opts, onCombo, onDone)`, `:PlayChanged(cells, toType, onDone)`,
  `:CancelDrag()` (restores the board if no swap happened; returns the path or nil), `:IsDragging()`, `:FinishAnimations()`. OnUpdate runs only while dragging or animating.
- Screens: `ns.Screens[name] = { create(parent) -> frame, show(frame, ...), hide(frame) }`; `ns.UI.Show(name, ...)` switches. Screen names: `home` (also `dungeons`), `starter`, `team`, `recruit`, `book`, `battle`, `results`, `settings`.
- Nav strip: four buttons (Dungeons, Team, Book, Settings), 90 px each; `book` is a nav screen and is remembered as where the player was.
- Book (`Screens/Book.lua`, data through `Data/Book.lua`): a mode switch (`settings.bookMode`: all, family, dungeon), a detail panel (`detail.awakenings` is an empty line reserved for awakenings), and a
  `W.ScrollList` of rows (a group header row, or up to seven book cards). A book card is its own widget (not `W.CreatureCard`): an unknown entry gets the generic question-mark icon, no stars, no level and the "???" mark.
- `ns.Models`: creature models with a portrait fallback. `ns.Sound.Play(key[, n])` plays through `AssetIds.soundKits` then `sounds` then a SOUNDKIT fallback and never maps to a raid or ready-check alert. `ns.OrbArt` uses custom TGAs with a spell-icon fallback.
- `ns.SelfCheck` (`/pp check`): see `CLIENT_CHECKS.md`. It never touches the run, profile or window; its report is `PuzzlesPeonsDB.selfCheck`.
  Its `fonts` category measures GameFontNormal (a string's width and line height, a wrapped string's height and lines) beside the emulator's numbers,
  to calibrate the emulator's text metrics (`docs/EMULATOR.md`, "Text metrics").
- Window: `PuzzlesPeonsFrame` (in `UISpecialFrames`), content 400 x 660 px unscaled, movable by the title bar, scaled by a corner grip from `UI.MinScale()` (a board cell stays >= 36 physical px) to 1.4. Position and scale are saved.
  Battle layout top to bottom: scene about 250 px, team strip about 74 px, team HP bar about 18 px, board 6 x 5 cells of 64 px = 384 x 320. The window swallows the mouse wheel so it never zooms the camera; lists have their own handler.
- Awakenings (#5): `W.AwakeningChips(parent, {size, gap, cols, rows, align})` (`UI/AwakeningChips.lua`) draws icons with the copy count in the corner and a tooltip each;
  `:SetList(list, maxCols)` shows as many as fit (the last one "+N", whose tooltip lists the rest) and sizes the frame to them, `:UsedWidth()`. `UI/Data/Awakenings.lua` adds
  `D.awakening(key)`, `D.creatureAwakenings(key)`, `D.awakeningLines(key)` (creature tooltips), `D.teamAwakenings()` (the active team, from `teamPreview().members`) and
  `D.teamAwakeningsTip`. Text comes from `Describe.awakening`, `Describe.awakeningTotal`, `Describe.awakeningList` and `Describe.teamAwakenings`. The Team detail panel shows them
  at the right of the attribute line (`d.awaken`), the Team header right of the totals (`f.awaken`, laid out by `f:LayoutTotals` between the title and the gold, closing the
  totals' spacing first), Home right of the team cards (`team.awaken`, two columns, three rows).
  Battle layout top to bottom: scene about 250 px, team strip about 74 px, team HP bar about 18 px, board 6 x 5 cells of 64 px = 384 x 320 (a 7 x 6 board, #47: 7 x 6 cells of 53 px = 371 x 318 at x 14, y 342, flush with the bottom). The window swallows the mouse wheel so it never zooms the camera; lists have their own handler.
- Saved teams: `W.TeamTabs(parent, opts)` (`UI/TeamTabs.lua`) draws the tabs and reports clicks (`onPick(team)`); `ns.UI.Data` (`Data/Teams.lua`) has `teams`, `teamCount`, `teamName`,
  `switchTeam`, `newTeam` (copy the active team into a free place and switch), `clearTeam`, `teamTooltip`, `restricted` and `restrictedLines`.
  Team shows all available places in a row between the header and the slots (number plus leader icon, "+ New" for the first free place: a click saves a copy of the current team there), and a Clear button once
  there is a second team (it asks first). Home shows the saved teams as number tabs in the team panel's title row once there is a second one ("Your team" until then); a click switches and refreshes the screen.
  A Restricted medal still to earn carries `teamLines` in its `D.medals` entry: whether the active team qualifies, who breaks the rule, and which other saved teams would qualify.
- Home: three dungeon cards at a time in a list that scrolls one card per wheel notch (rail plus "N more" tabs), opening on the newest open dungeon or the run in progress. Cards whose Heroic is open get a Normal/Heroic switch.
  A Supplies header button opens the shop; the clickable `Next:` line comes from `Game.nextGoal`; `UI.RefreshNav()` shows the Team badge when an evolve is ready.
- Battle: floating labels about an enemy (its action, Ambush!, ENRAGED!, a heal, DELAY) go through `BU.enemyCallout`: a box inside the enemy's column under the name row and the
  countdown badge, stacked in lanes so two never overlap, shrunk to fit. Hit numbers go through `BU.enemyHitText`: their own lanes in the enemy's column (rows 20 to 140 of the stage),
  starting on the attacker's row and moving down past anything showing there. Callout and hit lanes keep out of each other's rows; when a callout finds no room, the hit numbers under it
  fade out at once (`f.gone`), so a callout is never covered (`tools/qa/scenarios.mjs lanes` measures it, and shows the old placement overlapping). Intent lines fall back to `Describe.intentShort`.
- Battle: a bind of several members marks every bound card from `status.binds`. Dungeon tints (`ZONE_TINT`), creature sound families (`SOUND_PREFIX`) and the first-floor hints for
  Shadowfang, Blackfathom and Gnomeregan live in `Screens/Battle.lua` and `Screens/Battle/Hints.lua`; dungeon advice, preparation and icons in `UI/Data/Dungeons.lua`.
- Battle: combo-shield and absorb plates over enemy portraits (live combo count while dragging), supply buttons at the ends of the team HP bar, the Heroic header and one-time modifier hint, and `Screens/Battle/Shadow.lua` for the
  curse intent, phased enemies (ghosted, an "Out of reach" plate, no target), the veil chip and tagged heals, and Blood Moon marks on HP bars.
- Candles: `UI/Data/Economy.lua` adds `D.now()`, `D.clock()` (server time plus the client's reset times, for the core), `D.currency()`,
  `D.currencyTip()`, `D.currencyLine()`, `D.earn(source, key, opts)` (commit, then refresh the header and poke the toasts), `D.toastsWaiting()`, `D.toasts()` / `D.toastsSeen(serial)`.
  The title bar holds the balance (`frame.candles`: icon, number, a 36 px meter line; `UI.RefreshCurrency()`), left of the Menu and close buttons on every screen.
- `ns.Earn` (`UI/Earn.lua`): `Earn.Init()` from `Main.lua` after the saved game loads; it starts at `PLAYER_LOGIN` and registers `PARTY_KILL`,
  `CHAT_MSG_COMBAT_XP_GAIN`, `QUEST_TURNED_IN`, `PLAYER_LEVEL_UP`, `UI_INFO_MESSAGE`, `ENCOUNTER_START`, `ENCOUNTER_END`, `BOSS_KILL`, `PVP_MATCH_COMPLETE`
  with literal `register("EVENT")` calls (the API audit reads them). Handlers only detect and call `D.earn`; every payload value is checked with
  `issecretvalue` before it is compared, matched or used as a key, and each handler runs under `pcall` (the first error of a session goes to the error
  handler, the rest to `Earn.stats.errors`). Chat and info lines are matched with patterns built from the client's own format strings
  (`COMBATLOG_XPGAIN_FIRSTPERSON`, `ERR_ZONE_EXPLORED`, `ERR_ZONE_EXPLORED_XP`). `Earn.stats` counts what was seen; `/pp check` stores it.
- `ns.Toasts` (`UI/Toasts.lua`): `Toasts.Poke()` shows the unseen ledger entries when nothing blocks (`Toasts.Blocked()`: `"combat"` from
  `Toasts.SetCombat` or `InCombatLockdown`, `"battle"` while `ns.Screens.battle.IsBusy()`); it waits 0.4 s first so Candles that arrive together share a
  toast. A toast on screen when combat starts (`SetCombat(true)`) or when a drag or a move starts (`Toasts.Hold()`, called by the battle screen's `setBusy`
  and `_onPickup`) goes back to the head of the queue. One unnamed frame under UIParent in the DIALOG strata, no mouse input, docked beside the window or at the top of the screen. It is not in the
  window's strata on purpose: the window raises itself over everything in HIGH when it opens, and a frame there lifted it over its own nav strip.
- Recruit, the Shop tab: a `W.Choice` in the header row switches `f.mode` between `"draw"` and `"shop"` (`UI.Show("recruit", mode)` opens one; the tab is
  remembered while the window lives, and hidden when the core has no shop). `UI/Data/Shop.lua` adds `D.shopItems()` (headings and rows in one flat list, each row
  with its button label, whether it is on, the reason when it is off, and its tooltip lines ending in the row's `how`) and `D.shopBuy(key)` (commits, then refreshes
  the header balance and the nav's Team badge). The list is a `W.ScrollList` of 12 rows; one cell type paints a heading or an offer from the item alone, with no
  code per row kind.
- Recruit (`UI/Screens/Recruit.lua`, screen name `recruit`, a nav item between Team and Book; `UI.CanRecruit()` and a click on the title-bar balance open it from
  any nav screen). The Draw tab is Gizzik's Prize-o-Matic (#55), split by responsibility over `ns.RecruitUI`:
  - `Recruit/Machine.lua`: `R.CreateMachine(parent)` builds the layered machine (`R.LAYERS`, `R.Tex(name)` = `Media\Prize\name`; one body texel is
    `R.MACHINE_SCALE` = 0.72 units, the pivots are in `tools/art/make_prize.py`'s header) and moves it: `SetCrank(t)`, `SetDial(tick)`, `SetQuip`, `SetRunning`,
    `SetShake(dx, dy, rot)` (the pile only rotates), `SetTray`, `SetHintGlow`. The crank drag uses the hit frame's OnMouseDown/OnMouseUp, `GetCursorPosition`
    and the `IsMouseButtonDown` fallback like the board; its OnUpdate runs only while a drag or the running lights need it (the machine is idle at rest).
    `m.canPull`, `m.onPull(how)` and `m.onRefuse(why)` are the screen's hooks. Every texture has its own draw layer or sublevel.
  - `Recruit/Show.lua`: `R.CreateShow(screen, panel, machine)`, the show over the panel: one `W.Timeline`, and `PaintFinal()`, the last frame, which every path
    ends on (watching, a skip, minimal, a reopened show). Sounds and the roar play only while it runs live (`s.live`), never from a skip. The model frame is
    hidden until the pop.
  - `Recruit/Pool.lua`: `R.CreatePool(screen, w, h)`, the "Pool and rates" panel (the pool rows, the pity line, the count line).
  - `Recruit.lua` wires them: Turn and "Pool and rates" under the panel, the rates line, the first-visit hint, `f:Pull(how)` (commits with `D.draw`, then
    plays), `f:CloseShow()`. `show()` opens on the waiting result's last frame when `D.drawPending()` has one; `hide()` only stops the show.
  `UI/Data/Draws.lua` adds `D.drawInfo()` (also `rates`, `tick`, `ticks`, `count`), `D.draw()` (commits, keeps `draws.reveal`, returns what the show plays,
  texts derived from the saved record), `D.drawPending()`, `D.drawSeen()`, `D.drawQuip(moment)`, `D.crankHintDue()`/`D.crankHintDone()`,
  `D.continueOffer()`, `D.continueRun()`, `D.giveUp()`. `Models:PlayFirst(names)` plays the first animation a model has.
- Battle, the continue offer (`UI/Screens/Battle/Continue.lua`): `BU.refreshContinue()` runs at the end of every `_sync` and shows a panel over the board
  whenever `run.downed` (built on first use); `setBusy` keeps the board's input off and the hints stay hidden while it is up. `Battle._onContinue` /
  `_onGiveUp` call the core and present its events; `Present.downed` and `Present.continue` are the two presenter steps (the continue applies the event's team
  snapshot like a swap expiry does).
- Results read `db.lastResult` only through `ns.UI.Data.result()`; they show a defeat tip from `recap.cause`, medals still to earn, a supplies line, camp XP and contract lines, and the Heroic badge.

## Interruption policy

- **Hide during a drag:** a deliberate close (button or Esc) after >= 1 swap commits the move (`Game.submitMove`) and skips its presentation. With no swap the drag is cancelled. An involuntary hide (combat auto-hide) cancels the drag and restores the board.
- **Hide during presentation:** `Sequencer:FinishAll()`, then sync. The state was already committed.
- **Combat** (`PLAYER_REGEN_DISABLED`) hides the window when `settings.combat == "hide"`, prints one chat line, and does not reopen unless `reopenAfterCombat` is set. Hidden frames have no OnUpdate.
- **`/reload` mid-run:** `db.run` is restored and the battle screen rebuilds from it. A pending `db.lastResult` shows the results screen.
- **Candle toasts:** the Candles are committed before a toast is asked for. A toast on screen when combat starts is hidden and shown again after it; a
  `/reload` loses at most the toast (entries not yet announced are still unseen in the saved ledger and toast after the next login).

## Input and pacing contracts

- `DragPath.moveTo` steps exactly where the gesture crosses a hysteresis or corner line (CORNER 0.33, MARGIN 0.12), so the same gesture gives the same swaps however it is sampled. On release, BoardView samples the final cursor position before ending the move.
- The move timer is a deadline (`GetTime()` at the first swap plus the move time) and expiry is checked before new movement counts. A cursor leaving the board clamps the held orb at the edge.
- A mouse-down on the board during presentation fast-forwards it and starts the drag. Per-frame loops are pcall-guarded.
- Measured input lock after a move (median, with the #58 count): 2.4 s at full animation, 1.5 s reduced, 0.4 s minimal; after a floor
  change (the #59 walk, and the WARNING before a boss floor) 4.8 s, 2.9 s and 0.8 s, up to 7.5 s at full before a boss. A click skips
  either at once (`node tools/qa/playthrough.mjs kobold elwynn 2 --anim=full|reduced|minimal` prints it).

## Enemy threshold hit contracts

`Combat.hitEnemy(run, i, raw, attr, summary, hit)` accepts optional `hit.pierce` (void bypass only).
`Combat.finishHit(run, i, damage, result?, hit?)` checks damageVoid, damageAbsorb, resolve and Endure,
then caps overkill and commits HP. Gravity uses this resolver with fixed damage. Result flags are
`voided`, `damageAbsorbed` (also `absorbed`) and `resolved`; the presenter consumes those flags for cues.
The statuses use `{threshold, turns}`, and `Run.validate` repairs malformed optional entries without
a save-version change. Content's optional `heroicPreemptive` replaces `preemptive` only for Heroic spawn, and `heroicPattern` replaces `pattern` only in Heroic runs (Run.floorEnemies; the Deadmines' Defias Overseer adds the cave-in this way).
Expiry events use each status key. The committed event log drives plates, chips, HP and cues; skip/reload
rebuilds them from the committed state. Defeat recap tracks damageVoid (2 blocked moves), damageAbsorb
and resolve separately after combo shields and before attribute absorb. No new WoW API is used.

## Team-side enemy effects (#13-16)

Optional run.status.atkDown/rcvDown = {reduce, turns}; leaderSwap = {slot, turns} records the slot
holding the original leader while run.team is physically swapped. Optional member.attributeChange =
{original, turns} stores restoration data; member.attr is the effective main attribute. Run.validate
repairs malformed optional records without a save-version change. Delayed cd can exceed cdMax.
Combat.skillDelay/swapLeader/teamDebuff/attributeChange centralize application for future resistance.
Enemy intents store unique target slots using the saved RNG. Resists (#7) roll in Combat.resists for bind, blight, poison and haste only.
Team-changing enemyAction and swap-expiry statusTick events carry team/teamStatus/maxHp/rcv/hp
snapshots for presentation. Presentation copies them and rebuilds cards; final sync handles skip/reload.
Game.trackStats remaps per-slot damage on swap events in event order to preserve recap identity.
Heroic-only heroicTeamAction supplements an enemy's normal/heroic preemptive without replacing it.
## Active effects: board change, rows and columns, haste, extra combos, no skyfall (#27, #28)

- `Board.changeAll(b, rng, types, {matches?})` (match-free whole-board fill; returns changed cells), `Board.lineCells(b, "row"|"col", index)` and
  `Board.makeLine(b, kind, index, to)` (returns changed cells and the whole line), `Board.wouldMatch(b, i, t)` / `Board.matchTypes(b, i)` and
  `Board.refill(b, rng, weights, avoidMatches)`; `Board.resolve` takes `opts.avoidMatches`. The existing `opts.noSkyfall` still means "no refill at all".
- Effect records in `active` / `supply` events: `boardChange {types, changed, board}`, `makeRow` / `makeCol {to, changed, cells}`,
  `haste {turns, cds = {[slot] = cd}, changed = {slots}}` (the user's own cooldown rides on the event's `cd`), `addCombos {n, total}`, `noSkyfall {turns}`.
- `comboTotal {combos, mult, bonus?}`: `combos` includes the banked extra combos, `bonus` says how many. `statusTick {what = "noSkyfall", expired = true}`.
- Run status (optional, repaired by `Run.validate`, no save version change): `status.bonusCombos = n`, `status.noSkyfall = {turns}`. `Skills.canUse` can refuse with `"nothingToCharge"`.
- UI: `UI/Screens/Battle/ActiveFx.lua` (chips and the haste/combo/sky presentation); board changes, rows and columns reuse the conversion animation in `PresentFlow.lua`.
- Content: `Content/ActiveFx.lua` adds the actives, leaders and five `contractOnly` creatures of #27 and #28 (it now holds nine: #29 and #48 added two each) (`tests/content_test.lua` accepts a creature with no drop when it is a contract target).

## Contract leader evaluation (#30-31)

Board combos add optional `fullRows` alongside `fullRow`; Combat.summarize adds `rows` and
`shapes` maps. Skills.condValue evaluates rows, connected, shape and strict hpAbove/hpBelow.
Combat.planAttacks evaluates against a private summary with hpFraction from the current run,
leaving caller data untouched. Leader ATK breakdown/fired flags use the same condition result.
HP reduction evaluates at incoming attack start, with a single keep factor for multi-hit actions.
Follow-up plans are appended after member plans and carry `followUp=true`; their fixed hits
pass through Combat.finishHit and emit standard attack/enemyDefeated events. The presenter
adds a FOLLOW-UP tag. Combat.planHeal includes flat auto-heal, shared by simulator and commit.
No new saved state, migrations or WoW APIs. `contractOnly` is content metadata; contract
eligibility already includes every non-retired, non-evolved recruit.


### Evolution extensions (#35)

`Content/Evolutions.lua` loads after Items and registers new creatures, actives, leaders and
material items without modifying the base roster file. `Progression.evolutionChoices(key)`
returns an ordered list (empty when there is no evolution); `canEvolve(profile, entry, target?)`
validates a supplied target. `Game.evolve(db, uid, target?)` requires an explicit target on a
branching line, rejects in-run changes, and commits the cost and form before returning its
`evolve` event. Existing single-target callers remain valid.

A generated form copies its base's colours. A branch form takes its row's new colour as `sub`; `ns.FormSubs[formKey]`
(wave 9) gives a non-branch form a second colour its base lacks (the Tunnel Warden's Fire, the Candle Guard's Frost). Its
added Enhanced Orbs awakening stays its base's colour (`ns.FormAwakenings` adds shapes, resists and killers the same way).

Materials use optional keys in `profile.items`. Profile repair clamps known material counts
to integers from 0 to 9,999, replaces malformed counts with zero and preserves unknown keys.
`Game.grantMaterial(db, key, count)` grants only known materials and positive finite counts;
the future shop must charge its currency in its own commit before calling this helper.
No save version or migration changes. `run.materialEligible` is captured at start from a
prior normal clear; nil disables rolls on old runs. `run.materialRng` is an optional saved
Park-Miller state, initialized from a separate seed hash only when a floor roll is reached.
Run repair validates both fields. `Game.rollMaterial` advances only that stream. Floor commits
append material keys to `run.earned.items`; the existing victory claim guard pays them once.
Defeat and abandonment discard materials just like other floor items.

UI/Data supplies choice names, current-level stats, cap and skill descriptions. Team renders
the picker and forwards its explicit target through the existing Game call. Profile.markSeen
marks both branches so the Creature Book can show them. Rarity cards support four stars.


### Evolution art evidence and picker text (#50)

`Content/EvolutionArt.lua` is generated by `tools/extract/build_evolution_art.py` and loads
immediately after AssetIds. Its `ns.EvolutionArt` table maps form keys to verified display,
model, scale, icon and base display; it registers the same entries in AssetIds.creatures.
Evolutions assigns the form's asset key and icon from this table. Models.Entry resolves
the exact form key, without new aliases. Base entries and trophy forms are unchanged.

`Describe.evolutionSkills(key, skill)` returns compact active and leader text without the
redundant skill names, including the retained skill cooldown. UI/Data includes those texts
in each evolution result; Team draws them with the existing font, texture and button APIs.
The picker reuses its frames and still forwards an explicit target through Game.evolve.

SelfCheck model rows mark `evolution`, validate `mapping` (content asset and portrait agree
with the registered art), and include any fallback reason. Texture rows retain an
`evolutions` list even when a path is deduplicated against a shared icon. The existing
asynchronous model loads and texture probes test all 36 forms. No new WoW APIs, saved
game fields or migration are needed.
## Enhanced orbs and the actives enhance / attributeChange (#8, #29)

- Board: `Board.PLUS`, `Board.isEnhanced(b, i)`, `Board.enhance(b, cells)`, `Board.enhanceType(b, type|{types})` (no RNG) and
  `Board.enhanceRandom(b, rng, n)` (one shuffle); all return the cells newly enhanced, sorted. Stored as `b.mods[i].plus = 1` (serialized in `;o=`).
- `Board.findCombos` sets `combo.plus` (enhanced orbs in the combo) only when it is above 0. `Combat.summarize` adds `plus = {type = {[k] = n}}`
  (by the index of `byType[type]`) and `plusOrbs = {type = n}`, both only when some combo had them. `Combat.comboFactor(count, plus)` is the
  weight of one combo; `attrFactor` (attacks and `planHeal`) sums it. The UI's per-combo share (`Present.lua` buildPlan) uses the same function.
- Skyfall hook: `Board.refill(b, rng, weights, avoidMatches, plusChance)` and `Board.resolve(..., {plusChance})`. Per refilled cell: the type
  draw, then one `rng:chance(p)` only when `plusChance[type] > 0`; spawns carry `plus = 1`. `Game.submitMove` passes `Combat.plusSkyfall(run)`
  (nil today; the awakening work fills it).
- Effect records: `enhance {of, n, cells}`, `attributeChange {attr, turns, slots, target}` (applied through `Combat.attributeChange`; expiry is the
  existing `statusTick {what = "attributeChange"}`).
- UI: `OrbArt` `orb:SetPlus(bool)`; `BoardView` keeps `self.plus[i]` beside its cells and moves it like a fuse (drag swap, drag snapshot and
  restore, `_applySteps`, spawns). `BoardHazards.lua`: `View:PlayEnhance(cells)`, `View:SetPlusMap(set)`, `View:SetModsFrom(board)` (a reroll or
  board change now repaints locks and sparkles from the event's board string instead of clearing the locks). `Battle/ActiveFx.lua`
  `Battle._presentFxEnhance` presents both effects; `Hints.lua` has the one-time `enhanced` hint (`profile.tutorial.enhanced`, a UI flag).
- No saved-state shape change beyond the modifier key (already validated by `Run._repairBoardMaps`), no migration, no new WoW API.

## Guild helpers (#39)

Three layers, one direction of trust: the wire is untrusted, the core sanitizes, the UI only reads.

- **`Core/Helpers.lua` (pure, last in the Core order).** The wire format (`Helpers.encode` / `encodeRequest` / `decode`:
  `"H:<version>:<creatureKey>:<level>:<skill>:<extra>"` and `"R:<version>"`, `MAX_LEN` 240, digit counts bounded, the extra
  field reserved for awakenings), name handling (`normName`: colour codes and bars stripped, "First Surname" and
  "First-Surname" one key; `displayName`, `NAME_MAX` 32), the roster (`newRoster`, `receive(roster, sender, text, now, me)`
  returns `"record", rec | "request", norm | nil, reason` with reasons `badSender, self, rateLimited, notString, tooLong,
  malformed, version, unknownCreature`; `RATE` 1 s per sender, `EXPIRY` 30 min, `MAX` 40 senders; `prune`, `get`, `list`),
  `sanitize(record)` (a fresh clamped copy with a clean `from`, what `Game.startRun` trusts) and the player's own share
  (`own(profile)`: `profile.sharedHelper` when still owned, else the active team's leader, `default = true`; `encodeOwn`).
- **Run and Game.** `Run.borrowedMember(record)` builds the helper member from Content (`uid = nil`, `helper = true`,
  `borrowed = { from, source? }`); `Run.teamMembers(profile, teamIdx, borrowed)` builds the team's own slots 1 to 5 and appends
  it as the sixth member (#62; a team with nobody of its own gets none). Without `borrowed` there is no helper. `Run.new` takes `opts.borrowed`. `Run.validate` drops a malformed `borrowed`
  marker and clears the uid of a marked member. `Game.startRun(db, key, seed, { helper = record })` sanitizes the record
  (refusals `"badHelper"`, `"helperTutorial"` on the tutorial run, `"noTeam"` without a leader; all before the run id is
  taken), the `runStart` event carries `helper = { from, key, level }`, `Game.borrowedHelper(run)` reads the marker and
  `rewards.helper` carries it. `finishRun` pays XP by uid as before, so the borrowed member gets nothing and the creature
  left at home gets camp XP. `Game.teamPreview(db, teamIdx, { helper })` (its result gains `borrowed = { from, key, level }`)
  and `Game.restrictedCheck(db, key, teamIdx, { helper })` judge the team as the run would. `Game.sharedHelper(db)` and
  `Game.setSharedHelper(db, uid | nil)` (`false, "unknown"`) own `profile.sharedHelper`, an optional uid `Profile.repair`
  drops when it is no longer owned. No save version bump: every new field is optional.
- **`UI/HelperNet.lua` (`ns.HelperNet`).** The only file that calls `C_ChatInfo`. Registers the prefix at `PLAYER_LOGIN`
  (results 0 and 1 both count as registered), listens to `CHAT_MSG_ADDON` (every field through `issecretvalue` first,
  then GUILD routes to `Helpers.receive` with the player's own name spellings), tracks
  combat from the REGEN events, and sends with one pending record and one pending request at most, `SEND_GAP` 5 s
  between sends, retries on results 3 and 8, nothing in combat or lockdown; a hard refusal counts the text as sent. A
  request from a guildmate answers after `REPLY_DELAY` plus a jitter by name. `Net.Sync()` sends only when the encoded
  share changed (Home's `RefreshTeam` and the Team screen's `Refresh` call it, so a new leader or team goes out), a
  keepalive re-sends the unchanged share every `KEEPALIVE` 10 min, and `Net.Request()` runs once per 30 s. The pick for the next run (`Pick`, `Picked`, `ClearPick`) and the roster
  are session state: a `/reload` starts empty. `Net.OnChange(fn)` batches roster changes for the UI; `Net.Status()` and
  `Net._state()` feed `/pp check` and QA.
- **UI.** `UI/Data/Helpers.lua` (`D.helpersOn`, `helperList`, `pickedHelper(Record)`, `pickHelper`, `clearHelperPick`,
  `sharedHelper`, `shareNextTeamMember`, `requestHelpers`, `helperStatusLine`, `helperCardNote`, `helperResultTitle`,
  `borrowedLine`); `D.teamPreview`, `D.restricted` (active team) and `D.startRun` pass the picked helper in `opts`.
  `UI/Screens/Home/Helpers.lua` (`HU.addHelperMethods`: `OpenHelpers`, `RefreshHelpers`, `BorrowHelper`, `OpenFriends`,
  `ShareNext`, `AskHelpers`, `HelperCardClick`) is a modal in the Supplies pattern. Home's slot-6 card opens it after
  the tutorial (the list always holds #62's adventurers) and shows the picked helper captioned "Borrowed"; there is no
  "use your own" path, since the helper is always borrowed (#62). The battle card tooltip adds the owner line
  (`D.borrowedLine`); Results list the team's own five and title the rows "helper from <name>" when `rewards.helper`
  is set. `/pp check` lists the four `C_ChatInfo` functions, `UnitFullName`, `UnitName` and `issecretvalue` as optional,
  the two events, and whether the prefix is registered with the last send result.
- **Emulator.** `C_ChatInfo` is modelled in `tools/emulator` (`docs/EMULATOR.md`, "Supported API"): linked worlds are
  guildmates, GUILD echoes to the sender, delivery is on the receiver's next frame, `receiveAddonMessage` injects raw
  text. `tools/qa/scenarios.mjs helpers` runs two clients; `tools/qa/shots_helpers.mjs` takes the screenshots.


### Friend helper transport and cache (#61)

`HelperNet` reads character friends through `C_FriendList.GetNumFriends` and `GetFriendInfoByIndex` at login and
on `FRIENDLIST_UPDATE`. It combines those targets with optional account-wide `db.helperFriends`. Matching uses
full, case-insensitive addresses. Bare names are qualified with the local realm when the client uses realm
suffixes. In the regional name mode, the client supplies the surname separator.

The existing prefix carries `R:1` requests and validated `H:1:...` records by WHISPER. The transport checks friend
membership at receive and again before sending queued work. Outgoing whispers share the guild send gap, respect
combat and chat lockdown, and have per-friend request and reply cooldowns. Login, presence changes, periodic
refresh and Ask again request records. Known offline WoW friends are skipped on requests. Puzzles-only friends
have no presence feed and are probed on refresh.

`db.helperCache` optionally stores each friend's last validated wire record and server timestamp. `Save.migrate`
repairs both optional fields without a version bump. The transport prunes records after seven days and exposes
them only for current friends. Fresh records from online friends sort ahead of cached ones, and the guild roster
keeps its existing session lifetime. The picker deduplicates friends also seen in the guild roster.

Data appends the records of #62's `Helpers.adventurers(profile, nil)`. Home has no selected dungeon, so it passes no key
and the core pitches them at its frontier (the furthest open dungeon that is not ranked). Borrowing passes the chosen
record, with its `source`, through the same core path as a guild helper (`Game.helperRecord` keeps the source).

### Evolution identity content (#51)

`Content/Evolutions.lua` folds the generic family HP bonus into compatible stat data instead
of appending a duplicate. A multi-family stat is split into disjoint scopes for the current
roster, preserving other families' existing multipliers. Tests compare all current recipients.
`Content/EvolutionSkills.lua`, loaded immediately afterward, authors the six branch jobs and
five signature boss actives. Existing creature, active and leader keys remain stable.
No core resolver or presentation API changes: all effects use existing native specs and
return the usual committed active log. Saved run snapshots keep their stats and cooldowns;
their content keys resolve the revised skills. No save-version change or migration.

`tools/sim/sim.lua 30 160 evolutions` opts into the eleven fixed identity rosters without
altering the default configurations or labels. UI QA chooses both branches, uses all eleven
skills through battle cards, verifies presentation, skips a row effect and reloads the result.


### Limit break and plus points (#32, #33)

`Progression.maxLevel(key)` remains the content rarity cap (#83: 15 / 30 / 40 / 50 for 1 to 4 stars). `Progression.statLevel(key)`
is where a stat range ends: a creature's own `statLevel`, else `ns.RarityStatLevel[rarity]` (15 / 20 / 25 / 30, the caps before
#83); `stats` grows linearly through it and on at the same slope to the cap, so a level reachable before #83 gives the same
numbers. `limitCost(entry)` prices a break at half (then all) of `xpToNext(maxLevel)` in gold (#80), and
`trainCostFor` prices a level at 0.75 gold per XP, 0.5 on the early table's levels 1 to 11 (wave 8; a quarter of either to catch up, a gold per XP past the cap).
`xpToNext(level)` (wave 8) is `XP_EARLY[level]` to level 11, then `xpLong(max(level, XP_FLAT_TO))` from `XP_FLAT_FROM` (13) and `xpLong(level)` at 12, where
`xpLong` is #83's `30 x level x XP_LONG (0.75) x (level + 16)`. `Helpers.adventurerFit(profile, record)` scores a helper's leader skill against the team the
way the sim's `helperFit` does; the helper question uses it to pick a wandering adventurer when the last helper is not on offer. `levelCap(entry)` adds the validated
optional `entry.limitBreak` capacity (5 or 10). `stats(key, level, entry)` and `entryStats(entry)`
apply reduced post-cap growth plus `entry.plus = {hp, atk, rcv}` (0..99 each). Calls without the
optional entry retain the previous stat result. Run.member consumes entryStats before any awakening
stat layer; its copied markers are display data, while hp/atk/rcv remain the committed snapshot.
Run validation repairs those optional markers without recomputing stats.

`Core/Upgrades.lua`, loaded after Game, exports `canLimitBreak`/`limitBreak` and `canAddPlus`/`addPlus`.
They reject a current run, validate all costs before mutation, debit existing essences/gold once,
and return a committed `limitBreak` or `plus` event. Profile repair bounds only known creatures'
optional fields and preserves unknown keys. Save.CURRENT remained 8 per that roadmap brief (it is 9 since #62).
The existing material RNG stream and floor eligibility are reused unchanged.

`Game.progressionShopRows()` returns #45-compatible material rows (stable keys, material kind,
count 1, price 2, materials section). Its canonical keys match the existing essence rows so a shop
should merge them, not create duplicate offers. The grant seam remains Game.grantMaterial; there is
no shop UI dependency. `UI/Data/Upgrades.lua` owns the view model; `TeamUpgrades.lua` renders it and
calls Game. Team adds one button under a slightly shorter portrait, leaving skill/action layout
intact for awakenings. Team, Book, battle and Results cards show the summed plus badge. Battle
damage previews temporarily hide it and a refresh restores it. No WoW API was added.


### Assists and badges (#9, #37)

`Core/TeamConfig.lua` owns optional `profile.teamConfig[team] = {assists = {[slot] = uid}, badge = key}`.
Absent config is the old team. Assignment validates ownership, a filled host slot, distinct donors,
and exclusion from that team's member slots. Game.setTeamSlot refuses an assigned donor, releases
an emptied slot's assist, and keeps assignments on their original slots through swaps. copyTeam
deep-copies config; clearTeam removes it. `TeamConfig.repair` runs after teams and progress repair:
it drops malformed fields and stale uids, resolves duplicate donors in ascending slot order, and
keeps future badge/creature keys inactive plus unknown config fields. No version bump or migration.

`Core/TeamConfigGame.lua` exports `Game.setAssist(db, team, slot, uid|nil)` and
`Game.setTeamBadge(db, team, key|nil)`. They reject a run, validate before committing, and return
`assistSet` / `badgeSet` events. `Content/TeamBadges.lua` defines the four choices and normal-clear
unlock gates. No RNG, currency, item or new asset is involved.

Run.teamMembers calls TeamConfig.applyMembers after building the real bodies. It replaces active,
effective skill level, cdMax and starting cd; optional `member.assist = {uid,key,skill}` identifies
the source. Host stats, leader and awakening data stay untouched. Restricted rules see this actual
member list, so noHealers reads the equipped active without adding the donor as another member.
Borrowed helpers bypass assists. Team Config uses the full optional Awaken.skillBoost/teamCounts
result when present, so a native cooldown already clamped at 1 cannot lose inherited starting charge.
The badge adds its own starting charge afterward, also with a minimum of 1.

Run.new snapshots optional `run.badge`. Run.teamTotals(members, badge) applies HP/RCV after leader
totals; Combat's leader recalculation and Game.continueRun pass the same badge. Combat.moveTime
reads its move-time bonus. Run repair validates optional markers without rebuilding stats or cooldowns.
Describe.active uses an explicit member's cdMax so inherited tooltips show the +2 penalty.
No change is needed inside Run.member's stat construction, leaving the awakening stat layer separate.

`UI/Data/TeamConfig.lua` decodes config, choices, sources and errors. `Screens/TeamTactics.lua`
owns the Assists button for the selected slot, the assist icons under the cards (#110) and the pooled assist/badge picker, with small hooks into Team. The existing flavor
space names an equipped source; skills show the donor's skill level. TeamTabs appends the badge's
letter and its tooltip includes the full bonus. Collection cards mark current-team donors A;
battle tooltips name the inherited source. The shared helper wire stays unchanged. No new WoW API.


## A team of six and wandering adventurers (#62)

- **Shape.** `Profile.TEAM_SIZE = 5` own slots (what `profile.teams[t]` holds), `Profile.HELPER_SLOT = 6`, `Profile.ROW_SIZE = 6`
  (the most members a run has). `Run.members(profile, uids)` builds own members and never flags a helper; `Run.teamMembers`
  appends the borrowed member last. `Profile.helperUid` is gone. Every own-slot loop runs over `TEAM_SIZE`; every run-member loop
  (battle cards, refreshes) runs over the members or `#S.cards`.
- **`Core/Adventurers.lua`** (pure, after `Core/Helpers.lua`): `ns.Adventurers` and `ns.Helpers.adventurers(profile, dungeonKey, opts?)`
  = `Adventurers.list`. It returns `Adventurers.COUNT` (3) records `{ key, level, skill, awoken, from, source = "adventurer", id }`; the
  first five fields pass `Helpers.sanitize` unchanged, so the picker hands a record straight to `Game.startRun` as `opts.helper`.
  A nil or unknown dungeon means the furthest open one; `opts.heroic` uses the Heroic's recommended level. Draw: rendezvous hashing
  over the seen base forms (`RNG.seedFrom(seed, day, dungeon, key)`, the lowest three; see DESIGN "A team of six"), with fallbacks so
  the list is never short. State: `profile.adventurers = { seed, day }` (optional; `Adventurers.repair` in `Profile.repair`), written
  only by `Game.adventurerDay` through `Adventurers.stamp`. No clock in the core: `Home:Refresh` stamps `floor(time() / 86400)`.
- **Battle cards** (`UI/Screens/Battle/Team.lua`): `S.cards[k]` shows `vm.team[k]` (the index every event's `slot` means). `BU.placeOf(vm, k)`
  puts the helper in place `BU.TEAM_PLACES` (6) and everyone else in place k; `BU.placeX(place)` is the x. `refreshCard` moves a
  card to its place by updating `c.baseX` (Present, Effects and ActiveFx read `baseX`), and `S.emptySlots[place]` dims every place
  nobody stands in. `BU.CARD_W = 62`, `BU.CARD_GAP = 2`, `BU.HELPER_GAP = 12` (`UI/Screens/Battle.lua`).
- **Home and Team rows.** Home: `HU.TEAM_CARD = 48`, `TEAM_CARD_GAP = 4`, `TEAM_HELPER_GAP = 12`; `team.cards[6]` is the helper card
  (`D.pickedHelper`, else "+ Helper"), `team.cards[1..5]` the own slots. Team: `f.slots[1..5]` are armable own slots, `f.slots[6]` shows the
  picked helper and opens Home with the helper list (`UI.Show("home", "helpers")`). `D.HELPER_TIP`, `D.HELPER_HOW` and `D.HELPER_HINT`
  say slot 6; `D.helperHintDue` is due once `tutorial.drag` is set.
- **Sim** (`tools/sim/sim.lua`): every row lends an adventurer (`adventurerFor`: seed 4242, day = run index, best `helperFit` of the three)
  after `seeArrival` marks the Book with the dungeons on the way; `NOADV=1` turns it off, `SHARD=k/n` plays a slice of the rows and
  `tools/sim/par.sh` runs the shards in parallel and merges them into the same table. Opt-in `smallteam` rows measure the small-team medal.

## Polish contracts (#53)

- `Run.shownStats(entry, level?)` is the one stat function: `Progression.stats` for the level (plus points, limit break),
  then `Awaken.applyStats` over the creature's awakenings and the entry's latents, one rounding pass; it returns
  `{ hp, atk, rcv, base = { hp, atk, rcv }, awakenings, latents }`. `Run.member` snapshots it; `UI.Data.stats(key, level,
  entry)` and `UI.Data.statsTip` show it on every screen; `UI/Data/Upgrades.lua` previews each plus point with it.
- `Game.train` refuses with `"inRun"` while a run is saved, like every other upgrade; the Team view models (`D.train`,
  `D.evolve`) carry the same reason.
- `UI/Data/Features.lua` (`D.featureOpen(name)`, `D.featureHintDue()`, `D.featureHintDone(name)`, `D.featureStates()`,
  `D.FEATURE_ORDER`) decides when assists, badges, Upgrades and latent slots show. Opening is sticky through
  `profile.tutorial.open_<name>`; a system already in use opens with `hint_<name>` set. Team, TeamTactics, the detail's
  latent strip and the shop's token rows read it; a core without the system keeps it closed as before.
- Results news: every line is built, then `foldNews(list, max)` folds item lines into one with a tooltip and the tail
  into "and N more"; the layout pass folds tighter instead of removing lines. News lines carry `tip = { title, body }`.
- Badges have no `short` or `mark`; `D.teamBadge` derives `letter` from the name. `D.assistOptions` lists outsiders in
  the collection's sort and filter with the current assist first.

## Integration rule contracts (#52, core)

`Combat.attributeChange(run, slots, attr, turns, source)` stores optional `source` as `active`
or `enemy`; omitted callers are enemy actions. Skills supplies `active` and includes it in the
effect log. Run repair validates the optional marker. Continue clears enemy and unmarked legacy
changes, preserving active changes and their remaining duration. Restricted attribute rules and
offender lists read `attributeChange.original` while a change exists. Save version remains 8.

`Ranked.parts` accepts optional `stats.continues`; a positive value produces zero HP points and
`parts.continued = true`. Game passes the run's count at finish. `Describe.rankedParts` supplies
the shared parts wording including the continued reason. Clean runs keep their old parts shape.
The Results data/view binding is owned by the presentation pass.

`Skills.canUse` returns `lineCovered` for a fully covered row/column active; `UI.Data.reason`
provides its text. `Combat.tickBoard` accepts optional `{floodOnly=true}` on a clearing move,
so flood events still commit while fuse/modifier clocks stay frozen. No extra RNG is consumed.
`Board.isEnhanceable` is shared by mutation, queries and saved-board repair; hazard conversions
drop `plus` without dropping locks.

`Progression.PLUS_MAX` is 30. `Progression.plusMaterial(profile)` selects the largest known
material stack with `MaterialOrder` tie-breaking, or nil. `plusCost(entry,stat,profile)` returns
that optional item, `count=1`, `anyMaterial=true` and the unchanged gold price. Consumers showing
the chosen item must pass the profile; the Upgrades commit does so and refuses empty inventory
with `missingAnyMaterial`. This selection draws no RNG. Limit-break costs are unchanged.

`Draws.draw` exchanges a full-skill duplicate's ordinary gold for one matching material inside
the synchronous commit, through `Game.grantMaterial`. The recruit event carries `material` and
`materialCount` instead of `gold`, and `Describe.recruit` formats the reveal. Profile.recruit's
ordinary duplicate behavior and the draw pool, pity and RNG stream are unchanged.

`Game.continueInfo` adds derived boolean `underleveled`; `UI.Data.continueWarning(info)` provides
the optional warning string, reading current info when omitted. No new persisted field is needed.
The continue view, covered-line refusal display, ranked-parts binding and updated upgrade/draw
previews are presentation-pass hooks; this core patch does not edit those screen files.

## Integration review, presentation contracts (#52)

- **Book state `branch`.** `Book.state` returns "owned" | "branch" | "seen" | "unknown". `Book.branchTaken(profile, key)`
  returns the entry and the key of the form the line became when `key` is the other form of a branch pair
  (`evolutionChoices`), no entry holds `key` and a copy of the base became the other form (a spare base copy, #74, does not reopen it). Entries carry `branchOf`,
  `Book.detail` adds `branchOf` / `branchOfName` and fills the page like an owned one without `entry`. Counts tally a
  branch as owned. `Book.owned` is unchanged.
- **Economy source `rankedBest`** (amount 1, life "week", clock). `finishRun` pays it in its Candle block when
  `rewards.ranked.best` is true, key `rankedBest:<dungeon>`, detail the dungeon key. It appears in `rewards.currency`
  like any grant. No new saved field.
- **Result view (`UI.Data.result`).** `candles = { total, grants = { { source, amount, text, short } } }` from
  `rewards.currency` on a victory (nil when nothing was paid). Items carry `material = true|false`. Ranked `parts` keep
  the core's `continued` flag, and the parts line is `Describe.rankedParts`.
- **Results layout.** The Candles line is its own section (`candlesBox`, `RU.CANDLES_H`) after the totals in `stack()`,
  so the density steps count it. Medal chips are placed by measured width.
- **Hint hold.** `Hints.lua` refuses the band over the models to a one-time hint while any `S.calloutLanes[i]` holds a
  text, and sets `S.hintWaiting`. `Effects.lua` calls `BU.onFloatDone()` from a floating text's own tween when its lane
  empties; that offers the hint again when the battle is idle (not busy, not dragging, not downed, no tutorial). No
  timer and no OnUpdate is added, so an idle battle still runs none.
- **Chips.** A chip entry may be `neutral = true` (gold edge). `BU.teamActionText(ev, vm, maxBefore)` gives the HP-row
  words for skillDelay, leaderSwap and attributeChange events. The view model's `attributeChange` keeps the core's
  `source`.
- **Materials for the shell.** `UI.Data.materialCounts()`, `materialsLine()` (a tooltip line, nil while the player has
  never held one) and `materialsIcons(bright)`.
- **Ranked card.** `UI.Data.rankNext(key)` is the rank above the best one earned (the top rank before a scored win,
  nil at the top), read from `ranked.ranks`; `rankCandleLine()` reads the amount from `Economy.SOURCES.rankedBest`.
- **Content.** `Content/Evolutions.lua` holds `skillNames[formKey] = { active?, leader }`; keys never change.
  `tests/content_test.lua` requires unique creature names, unique active and leader skill names, and that no form skill
  is named after its creature or keeps its base's name.

## Shapes, resists, killers, Awoken Bind and latents (#6, #7, #17, #34)

- `Core/Awaken.lua` hooks (each x1 / 0 / nil for a team without them): `fourMult(run, m)`, `rowMult(totals, orb, rows)` / `rowPays(totals, orb)`,
  `lHeal(totals)` -> mult, unbind turns, `pierces(run, m)`, `resistChance(run, status, member?)`, `recoverBind(totals, healMax)`, `killers(run, m)` ->
  `{ [family] = mult }`. `Awaken.memberCounts(run, m)` = a member's awakenings (none under an Awoken Bind) plus its latents; `Awaken.totals` adds
  every member's latents too. `Awaken.def(key)` reads `ns.Awakenings` then `ns.Latents`; `Awaken.order()` lists latent keys after awakening keys.
- `Combat.summarize` adds `comboShape = { [type] = { [k] = shape } }` beside `plus` (absent when no combo has a shape).
- `Combat.planAttacks`: a Two-Pronged member's 4-orb combos become an extra plan entry `{ shape = "four", mass = false }`; entries carry `killers`,
  `pierce` and `shape = "box"`. Attack events carry `shape` and `pierce`; a target result carries `killer = true`.
- `Combat.killerMult(hit, e)` / `Combat.enemyFamily(e)` (read from `ns.Enemies[e.key].family` at hit time: no run repair).
- `Combat.resists(run, rng, status, member?)`: the single roll point; no draw at 0 or 1. `enemyAct` uses it for bind (per slot), blight, poison, haste.
  Events: `enemyAction.resisted = true` (whole action) or `= { slots }` (bind); a resisted bind keeps `slot` / `status.bind` for the first member bound.
- `Combat.applyUnbind(run, summary, events)` after `applyHeal`: event `unbind { turns, slots = { {slot, bound} }, awokenBind = left|0 }` only when something changed.
- `Combat.markShapes(run, combos, summary)` (called by `Game.submitMove` on the board event's own combos) sets `combo.paid`; `Describe.shapeCallout(paid)` words it.
- Awoken Bind: enemy action `awokenBind {turns}`, `run.status.awokenBind = { turns }` (optional, repaired by `Run.repairTeamEffects`), ticked in
  `tickStatuses` (`statusTick { what = "awokenBind", expired }`), cleared by a continue.
- Latents (`Core/Latent.lua`, `ns.Latent`): `slots(entry)`, `size(key)`, `used(entry)`, `list(entry)`, `tokens(profile, key)`, `repair(entry)` (from
  `Progression.repairUpgrades`), `canAdd(db, uid, key)`, `add` / `remove` (also `Game.addLatent` / `Game.removeLatent`): events
  `latent { op = "add"|"remove", uid, key, used, slots, tokens }`; reasons `inRun`, `unknown`, `unknownLatent`, `noToken`, `noRoom`, `noLatent`.
  Data: `profile.collection[uid].latents = { key, ... }` (optional), tokens in `profile.items[key]` (items of kind `latent`, `Content/Latents.lua`),
  `member.latents` in the run snapshot (repaired by `Run.validate`), `run.latentRng` (optional). `Game.rollLatent(run)` per cleared floor.
  Shop kind `latent` (rows `token_<key>`, section `upgrades`). No save version change: every field is optional.
- UI: `UI/Data/Latents.lua` (`D.latents(uid)`, `D.latentTip`, `D.latentReason`), `UI/Screens/TeamLatents.lua` (`ns.LatentsUI`), the Team detail's
  `detail.latent` strip (the portrait is 60 high to make room). Battle: `Present.unbind`, KILLER / PIERCE hit tags, "Resisted" cues, the Awoken Bind
  chip (`grey = true` chip entries desaturate their icon). BoardView shows `Describe.shapeCallout(combo.paid)` under the combo label. No new WoW API.

## Awakening unlocks (#54)

`Core/Awoken.lua` (`ns.Awoken`), pure. Rules in DESIGN.md "Unlocking awakenings (#54)".

- **The count.** `entry.awoken` = how many of the entry's current form's awakenings are unlocked, from the start of `Content/Creatures.lua`'s
  list. nil = all. `Awoken.count(entry)`, `Awoken.max(key)`, `Awoken.full(entry)`, `Awoken.nextKey(entry)` and `Awoken.list(entry)` (the unlocked
  keys, nil when none, the same shape as `Awaken.copyList`). `Awoken.repair(entry)` keeps nil, clamps a number to 0..#list (any count from 0 up for
  an unknown creature) and drops anything else to nil. `Profile.addCreature` writes 0; `Game.evolve` keeps the count and repairs it against the new
  form. Every evolved form has at least its base's list (`tests/awoken_test.lua`), so evolving never lowers the count.
- **The one reader.** `Run.shownStats(entry, level)` takes its awakenings from `Awoken.list(entry)`, so `Run.member`, the team totals, every
  `Core/Awaken.lua` hook and every screen (`D.stats`) see only the unlocked ones. `Run.member` also copies `awoken` onto the member (display only;
  `Run.validate` drops a bad one). `D.stats(key, level)` without an entry previews a fresh recruit (`awoken = 0`); so does `Book.detail`.
- **Commits.** `Game.awaken(db, uid)` / `Game.canAwaken`: one Idol of Awakening (`profile.items.idol_of_awakening`, item kind `"awakening"`,
  cap `Awoken.HOLD_MAX` 999) unlocks the next one, no gold; refusals `noProfile`, `inRun`, `unknown`, `awokenMax`, `noItem`; event
  `{ type = "awaken", uid, key, from, to, awakening, held }`. `Profile.recruit` unlocks one on a duplicate (`Awoken.unlockOne`) before its skill or gold
  step and returns `awokenFrom`, `awokenTo`, `awakening`; the recruit events of drops, contracts and Candle draws carry the same three fields.
- **The drop.** `Game.rollAwakening(run)` (= `Awoken.roll`) runs once per cleared floor of every run, after the material and latent rolls, on
  `run.awakenRng` (seeded from `"awakenings"` and the run seed). The stream draws on every floor, but since #80 only the last floor's draw can pay:
  `Awoken.chance(run)`, `Awoken.CHANCE` (0.15) on a main stage, `Awoken.CHANCE_STAGE` (0.06) on a lead-up stage or a daily (0.75 a floor before
  #80). The idol is added to `run.earned.items` and granted by the victory commit (lost and not listed past the cap). No other stream moves.
- **Guild helpers.** The wire record's extra field carries the count as `a<n>` (`Helpers.VERSION` stays 1); an empty field, or one without an `a`
  part, means all unlocked. `clampRecord`, `decode`, `sanitize`, `receive` (always overwrites, so an empty field resets an older count), `own` and
  `Run.borrowedMember` pass it through.
- **UI.** `D.awakenCount(src)`, `D.creatureAwakenings(src)` (unlocked chips, then locked ones with `locked = true`), `D.awakeningLines(src)` and
  `D.awakeningHeading(src)` take any creature-shaped table and read its `awoken`; a preview passes `awoken = 0` (`D.previewAwoken(key)` for contract
  offers; `D.bookAwakenings(detail)` for the Book's chips beside the attribute line). `W.AwakeningChips` dims a locked chip and adds the board's
  padlock texture. The Upgrades panel's Awaken block reads `D.awakenRow(entry)`.
  `D.featureOpen("awaken")` (UI/Data/Features.lua) opens it with the first idol or the first unlock; it is never "used", so its hint always shows once.

## Battle pacing presentation (#58, #59)

- `UI/Screens/Battle/PaceRules.lua` (`BU.Pace`) holds the pure rules, loaded by `tests/pace_test.lua` beside the core:
  `slotStages(events)` (each card's number before the combo multiplier and leader skills, after the combo multiplier, and
  the attack total, from `attack.raw` and `attack.breakdown.combo/leader`), `baseOf(attack)`, `comboStyle(n)`, `bigTurn(n)`,
  `stamps(team, combos, bonus, hpFraction, stages)`, `bossFloors(dungeonDef)`, `walkTimes(k, mode, boss)`,
  `layerOffset(speed, p, width)`, `countValue(from, to, p)`.
- `stamps` is the only place the screen reads leader skills: it runs `Skills.leaderAtk` per skill on the team from the
  view-model before the move (`S.vm`, never the committed run, whose HP is already after the turn) and accepts the split
  only when leader part x helper part equals every attack's `breakdown.leader`. The helper is the member flagged `helper`,
  never a fixed slot.
- `UI/Screens/Battle/TurnCount.lua` (`BU.TurnCount`) draws: card count-ups (`countCard`, which queues when given a
  delay), the combo ring, the big-turn flash, the stamps, the enemy hit count-up and column shake. Present.lua decides when.
  Stamps and the flash are state tweens, so `FlushState` and a skip put them at rest; count-ups stop when their pooled
  frame is reused (`useId`) or dropped (`gone`).
- `BoardView:PlaySteps(steps, { comboStyle = fn })`: the label style of the n-th "N Combo!"; without it the label is as
  before.
- Banners still never outlive the turn on the board, but the combo total now holds the sequence for its count
  (`Present.comboTotal`'s step lasts until the last race ends). Measured hold from banner to first hit: 1.8 s full, 1.1 s
  reduced, 0.26 s minimal (scenario `pace58`).
- `UI/Screens/Battle/Walk.lua` (`BU.Walk`): the parallax layers on the stage frame and the walk and alert steps.
  `Walk.layersFor(key)` reads `ns.StageArt` at use time (QA injects a fake entry after load); `Walk.apply(key, tint)` is
  called from `refreshHeader` when the dungeon or its entry changes; copy 1 of the fallback layer is `S.stageBg`, which
  keeps the zone tint. Layer textures sit on the stage's BACKGROUND sublevels -8..-1; the stage's 15% shade (`S.stageShade`,
  sublevel 1) covers only the fallback and is hidden under painted layers (`S.layersPainted`). `S.walks` counts
  finished walks so the offset carries on (`Pace.layerOffset(speed, p, period, walked)`); `Battle._sync` resets it to
  `run.floor - 1` (`Walk.at`), so every run starts at the start of its tiles and a /reload keeps the place.
- `Present.floorStart` adds the walk step when the log has a `floorClear` (`plan.walk`), the alert step when
  `Pace.bossFloors(def)[ev.floor]`, then the old step (enemies in, BOSS banner, Aggro) with a short shake on a boss floor.
  Walk and alert tweens are state tweens, so a skip, a close or `FlushState` put them at rest; a /reload rebuilds from
  `db.run`, which already holds the new floor.
- Sound key `bossWarn` resolves to the verified kit `ALARM_CLOCK_WARNING_3` (12889), the move timer's warning too.
- `BU.clearFloats()` (Effects.lua) fades every floating text still up, except those shown with `style.keepWalk`; the walk and
  the alert call it so the old floor's numbers stay behind. A floor clear with a recruit note waits 0.85 s (times k) instead of
  0.25 s so the note can be read first.

## Stage scenery (#60)

`Content/StageArt.lua` (`ns.StageArt`), pure data, loaded with the other Content files. `Battle/Walk.lua` (#59) draws it
(`Walk.layersFor`, `Walk.apply`); a dungeon without an entry keeps the tinted `stage` texture. All nine dungeons have an entry, and each daily dungeon tier shares
the entry of the dungeon its daily borrows (`scenery`: the Fire Invasion Ragefire Chasm's).

- **Contract.** `ns.StageArt[dungeonKey] = { layers = { { tex, width, height, y, speed }, ... } }`, back to front. `tex` is a
  `Media\Stage\<dungeon>_<layer>` path without extension. `width` x `height` is one tile's on-screen size in stage px (1 texel per
  px, power-of-two). `y` is the tile's top edge in px down from the stage's top (400 x 216). `speed` is the share of the camera's
  travel the layer scrolls (camera d px right, layer d * speed px left). The floor has speed 1. Every texture tiles horizontally.
- **Geometry.** Enemies stand on the feet line, y = 122 (the target ring's centre and the portrait fallback's bottom). Every
  dungeon has the same three layers at the same places: far 1024 x 128 at y 0 (speed 0.25, opaque), middle 1024 x 128 at y 0
  (0.6, transparent), floor 512 x 128 at y 88 (1, opaque from y 110). The far and middle layers fill everything above the floor. The art keeps the text zones dark: names
  (3..18), hit numbers (20..140), HP bars (134..148), intents and chips (148..216).
- **Art.** `tools/art/make_stage.py` paints the layers (Pillow and `prize_kit.py`, seeded, byte-identical runs; TGA plus a PNG twin):
  it is the driver, `tools/art/stage/kit.py` the shared canvas, materials and helpers, and `tools/art/stage/<dungeon>.py` one
  painter per dungeon (its docstring lists its layers).
  Each layer is painted at 2x on a canvas three tiles wide with every element and every noise grid repeated per tile, so blurs,
  bevels and the final resample wrap; the middle tile is kept. `tools/art/stage_drafts.py <dungeon>` writes the 3x tiling strips,
  a measured seam score (pass under 1.5), a composite of the three layers at three camera positions with the text zones marked,
  and each text zone's brightness against a budget (it exits non-zero on a seam or a zone over budget).
  `tools/qa/shots_stage.mjs` shoots every dungeon in the real battle screen: at rest, under hit numbers and mid-walk.
- **Checks.** `tests/stage_art_test.lua` (shape, power-of-two sizes, back-to-front speeds, the floor under the feet line, every
  dungeon's far, mid and floor layers at the shared geometry), `tools/check_paths.py` (each listed texture exists as a 32-bit TGA
  with its PNG twin, at the entry's size; every tex line is read, every dungeon has its three layers, and `Media/Stage` holds
  nothing unlisted) and scenario `stage60` (every dungeon's run shows its own layers at the start of their tiles).

## Stages inside dungeons (#64)

`Core/Stages.lua` (pure) owns the stage model; `Content/Dungeons.lua` gives a chain dungeon `stages = { leadUp..., { main =
true } }`. A lead-up entry is `{ key, name, recommended, blurb, floors, rewards }`; its key is unique and never a dungeon key.
The main stage's key is the dungeon key and its floors, rewards and level are the dungeon's own tables.

- `Stages.list(dk)` (every stage in play order, built per call), `Stages.get(dk, stageKey)` (nil or the dungeon key = the
  main stage; an index works too), `Stages.ofRun(run)`, `Stages.floors(run)`, `Stages.rewards(run)`, `Stages.runKey(stage)`
  (nil for the main stage).
- Progress: the main stage is `profile.dungeons[dk].clears / best`; a lead-up stage is
  `profile.dungeons[dk].stages[stageKey] = { clears, best, backfilled }` (optional; `Stages.repair` cleans it from
  `Profile.repair`, and unknown keys are kept). Two tests: `Stages.cleared(p, dk, key)` (a real win: a tick, and the first
  clear is spent) and `Stages.passed` (cleared, back-filled by Save v10, or its dungeon's main stage is cleared: it no
  longer holds the next stage back). `Stages.isOpen` (dungeon unlocked, and the stage before passed), `Stages.frontier`
  (the first stage not passed: what a card plays), `Stages.progress` (cleared stages), `Stages.stats`,
  `Stages.backfill` (Save v10), `Stages.markCleared` (test and QA set-ups), `Stages.recordWin` (drops the mark).
- A run carries `run.stage` = the lead-up stage key, nil on the main stage (so every run saved before stages is a
  main-stage run). `Run.new`, `Run.floorEnemies`, `Run.validate` (an unknown stage is refused, and Game.init ends that run
  safely), `advanceIfCleared` and `continueInfo` read the stage.
- `Game.startRun(db, dk, seed, { stage = key })`: nil is the main stage; refuses `unknownStage`, `heroicStage` (Heroic is
  the main stage's only) and `stageLocked`, after `locked`. A lead-up stage's default seed hashes its key too; the main
  stage's seed is unchanged. `runStart` carries `stage`.
- `finishRun`: `rewards.stage` (nil on the main stage) and, on a lead-up stage's first clear, `rewards.unlockedStage` (the
  next stage's key). Medals, medalsMissed, the dungeon unlocks (`unlock`, `openedBy`) and the score happen only on the main
  stage (`main` in the code). A lead-up stage's first clear pays `Stages.FIRST_CLEAR_CANDLES` through
  `Economy.grant(db, "firstClear", "clear:<dk>:<stageKey>", 1, ...)`; the stage record is the lasting guard (the key
  expires after a week). The ledger detail "dk:stageKey" reads as the stage's name (`Describe.currencySource`).
- `Describe.dungeonDrops(dk, profile, stageKey)` and `Game.likelyDrops(db, dk, stageKey)` take an optional stage.
- `Game.nextGoal`: an open dungeon whose current stage is a lead-up stage gives `{ kind = "dungeon", target, stage }`.
- UI: `UI.Data.stages(dk)`, `currentStage`, `frontierStage`, `stageOf`, `placeName`, `stageCandles`; `D.run().title` is a
  lead-up stage's own name (the Continue banner and Settings); `D.startRun(dk,
  heroic, stage)` plays the frontier stage when no stage is given. `UI/Screens/Home/Stages.lua` draws the chip and the stage
  list (`screen.stagePanel`, `screen.stagesOpen`; UI state only, so a `/reload` closes it). The battle view model has
  `stage`, and the boss pips and alert read the stage's floors. `D.result()` adds `stage`, `stageName`, `unlockedStage`,
  `unlockedStageName`, `title`, `placeName` and `recommended`.
- Tests and tools: `tests/stages_test.lua`; `T.openStages(p)` for a test about another system that plays a main stage;
  `PP_PROBE.clearStages(dk)` for such a scenario; the sim's `stage:<key>` rows come after every older row.

## Adventurer Rank (#65)

- `Core/Rank.lua` owns the curve (#83: `Rank.threshold`, `n x (50 + 90 x (n - 1))` with float constants, and `Rank.levelAt`),
  the v12 conversion (`Rank.fromV12`, `Rank.convertV12`, `Rank.MILESTONES_V12`), milestone table (`Rank.MILESTONES`, read-only; the docs test totals its Candles) and
  Rested reserve. The legacy conversion (`legacyXp`) reads only `profile.dungeons[dk].clears` and `heroicClears`, never
  the stage records Save v10 back-fills (`clears = 0`), so a cleared dungeon counts once. Optional `profile.adventurerRank` stores
  `{ xp, rest, awaySince }`. `Profile.repair` converts old progress after repairing the collection, dungeons and
  Candle ledger. It repairs the rank before using it to size the loadout and validate team slots. The save version
  stays the same.
- `Main.lua` passes the server epoch through `UI.Data.now()` at `PLAYER_LOGOUT` and on load. `Rank.login` consumes
  the logout timestamp, credits elapsed seconds up to the cap and ignores backwards time. A run's reserve persists
  across reloads. A clockless caller earns base Rank EXP and only spends Rested if its profile already has a charge.
- `Game.finishRun` calls `Rank.commit` once after computing base XP and checking the run claim. The base XP is the
  run's `xp` local, which reads the stage's rewards on a lead-up stage (#64), so stage runs feed Rank and spend Rested too. The function returns
  creature XP for both the team and camp. It writes optional `lastResult.adventurerRank` and appends a `rankUp` event
  when the rank changes. `Economy.grantRank` credits one ledger entry for the crossed milestones. The run claim and
  the saved XP establish eligibility. Rank grants consume neither expiring ledger keys nor weekly caps.
- `Profile.teamCount(p)` and `Profile.loadoutMax(p)` apply the rank bonuses to the five-team and two-supply floors.
  The optional result feeds the Results news and XP tooltip through `UI/Data/Rank.lua`. Rank news stays visible
  when the Results column has room for only one news line. When a first clear raises the rank, its bonus moves to the
  rank line's tooltip. The Home title bar reads the same rank view.

## Ragefire Chasm and the Stockade (#69)

- Content: `Content/Dungeons.lua` holds the two dungeon entries (their own commented blocks; `ns.DungeonOrder` lists them after
  Westfall and Blackfathom, and `order` is each dungeon's place in that list). Everything else they add is in
  `Content/RagefireStockade.lua`, loaded after `Content/Items.lua`: the two trophies (`ns.Items`), their enemy actions
  (`ns.EnemyActions`), 23 enemies, the actives and leader skills, the two recruits and the two trophy forms, and the
  `evolvesTo` / `evolveItem` / `evolveGold` of the two contract creatures they evolve. It asserts that no key is reused.
- `cells = true` on a dungeon (the Stockade): `Game` opens every lock left when a floor is cleared (`cellsOpen`, above). The
  locks themselves are ordinary enemy actions (`cell_door`, a preemptive on every prisoner; Bazil Thredd's `lockdown` threshold).
- Save v11 opens each inserted dungeon for a profile past it (see Save versions).
- Displays: every new enemy and form display is a `tools/extract/dungeon_assets.json` row verified by `build_assets.py`.
- Stage art: `tools/art/stage/ragefire.py` and `stockade.py` (driven by `make_stage.py`), listed in `Content/StageArt.lua`.
- Balance: `tools/sim/sim.lua` adds their rows after every older row, with their own seen path (`SEEN_PATH_69`) so the older
  rows keep their adventurers; filter `"ragefire|stockade|trogg_tunnels|searing_den|long_hall|east_cells|west_cells"` (and
  `"ragefire heroic|stockade heroic"`).

## Wailing Caverns (#76)

- Content: `Content/WailingCaverns.lua`, loaded after `Content/ZonesB.lua`, holds the whole dungeon: its entry in `ns.Dungeons`
  (it sets `key` itself, as the zone files do), the Glowing Shard, its enemy actions, 18 enemies, the actives and leader skills,
  the Druid of the Fang and the Fanglord with their evolution. `Content/Dungeons.lua` only lists it in `ns.DungeonOrder` after
  Shadowfang (whose `unlock` names it) and renumbers the later dungeons' `order`.
- Snake forms: the enemy action `transform { form, atkMult }`. `Combat.makeIntent` copies `form` and `mult` into the intent;
  `Combat.enemyAct` sets `e.form`, multiplies `e.atk` and swaps `e.pattern` to the definition's `forms[form].pattern` (from its
  first action), once, with no RNG; the enemyAction event carries `form` and the new `atk`. `Run.validate` drops a form the
  definition lacks. The view: `BU.enemyAsset(e)` and `BU.enemyModelKey(e)` (UI/Screens/Battle/Naralex.lua) pick the display,
  and `BU.transformCue` swaps the model when the event plays.
- Naralex's Awakening: a floor spec with `song = { turns, below }`. `Run.startSong` (called by `Run.spawnFloor`) sets
  `run.status.song = { left, turns, below }` on that floor and clears it on any other, and the floorStart event carries it.
  `Game.tickSong` runs in `Game.submitMove` after the defeat check and before `advanceIfCleared`: with enemies standing it
  appends `{ type = "song", left, turns, below, faltered }` and, at 0, `{ type = "naralexWakes", enemies }` plus an
  `enemyDefeated { banished = true }` per enemy (no drop roll, no RNG), so the floor clear that follows wins the run. A floor
  without `song` is untouched (no event, no state). `Run.repairSong` drops a malformed song on load; a continue keeps it.
  The view (Naralex.lua): `Present.song`, `Present.naralexWakes`, the team HP bar chip (`BU.songChips`) and the Disciple of
  Naralex at the stage's left edge (`BU.refreshSinger`, called with the HP bar's refresh).
- Save v12 opens it for a profile past it (see Save versions).
- Displays: 23 `tools/extract/dungeon_assets.json` rows verified by `build_assets.py`. Stage art: `tools/art/stage/wailing_caverns.py`.
- Balance: `tools/sim/sim.lua` adds its rows after every older row, with its own seen path (`SEEN_PATH_76`) and Heroic levels
  (`HEROIC_LEVELS_76`) so the older rows keep their adventurers and their order; filter
  `"wailing_caverns|cavern_mouth|serpent_pools|fanglords_den"` (and `"wailing_caverns heroic"`). `DUNGEON_MULT` and
  `HEROIC_MULT` now take keys with "_", and `DIAG=1` also counts the wins Naralex ended.

## Kalimdor (#77)

- Content: `Content/Kalimdor.lua`, loaded after `Content/WailingCaverns.lua`, holds Durotar and the Barrens (`kind = "zone"`,
  `continent = "kalimdor"`, opened by Elwynn Forest and Westfall) and the chain dungeon Razorfen Kraul with its enemies, the
  Thorn Wall and Thorn Crossing actions (the Stockade-era `tape` action on a column or a row, 2 turns), the recruits and
  Razorflank's Idol. `Content/Dungeons.lua` lists the Kraul in `ns.DungeonOrder` after the Stockade (whose `unlock` names it)
  and renumbers Gnomeregan (10) and the Proving Grounds (11).
- Save: `Profile.repair` opens the Kraul for a profile past it, without a version bump (see Save versions).
- Home: `UI.Data.homeList` groups the zones by continent (`Zones.CONTINENTS`): a "Dungeons" header, an "Eastern Kingdoms"
  header (`foldZones`, the #70 setting kept) and a "Kalimdor" header (`foldKalimdor`). A continent with no zones is not
  listed. `D.sectionOf(key)` answers `"dungeon"`, `"zone"` or `"kalimdor"`.
- Displays: 37 `tools/extract/dungeon_assets.json` rows and 40 icons, verified by `build_assets.py`. Stage art:
  `tools/art/stage/durotar.py`, `barrens.py`, `razorfen_kraul.py`.
- Balance: `tools/sim/sim.lua` appends the zone rows ("zone:<stage>") and the Kraul rows after #76's, with the Kraul's own
  seen path (`KRAUL_PATH`, which leaves Wailing Caverns out so the rows keep the adventurers #77 measured); filter
  `"razorfen_kraul|thorn_gate|bramblewalk|deaths_head_hall"` or `"zone:"`.

## The Scarlet Monastery (#85)

- Content: `Content/ScarletMonastery.lua`, loaded after `Content/Kalimdor.lua`, holds the four wings (`scarlet_graveyard`,
  `scarlet_library`, `scarlet_armory`, `scarlet_cathedral`; each sets its `key`), their enemy actions, 32 enemies, the actives
  and leader skills, the three recruits and their trophy forms, Mograine and Whitemane and their 4-star forms, and the five
  trophies. `Content/Dungeons.lua` lists the wings in `ns.DungeonOrder` after Gnomeregan (whose `unlock` names the
  Graveyard). Wave 9: the Cathedral's `unlock` names #86's Razorfen Downs, and the Proving Grounds' `order` is 17.
- Scarlet Zeal: a dungeon field `zeal = { per }` (every wing) or the Heroic modifier `zealous { per }` (the Cathedral's,
  which replaces it). `Combat.zealMult(run, e)` is 1 + per x the other living, non-waiting Scarlet enemies (family
  `scarlet`) for a Scarlet enemy that is not waiting itself, else 1. `Combat.makeIntent` computes ATK through it (with the
  enrage) and stores `intent.zeal` when above 1. `Combat.refreshZeal(run, events)` recomputes the ATK numbers of every
  living Scarlet enemy's intent whose zeal changed and appends `intent` events, with no RNG; `Game.submitMove` (after the
  player's damage), `settleEffects` (actives and supplies) and `Combat.enemyPhase` (a revive) call it. In a dungeon without
  zeal `zealPer` is nil and nothing happens: no event, no state, no RNG.
- Waiting enemies: a boss floor's `waiting = { keys }` spawns those enemies after the rest with `e.waiting = <the boss's
  key>` (`Run.floorEnemies`; a waiting boss is scaled like the boss). `Combat.targetable` refuses them, `Combat.enemyPhase`
  neither counts them down nor lets them act, and the `delay` active skips them. `Combat.checkWaiting(run, events)` (after
  the player's damage, in `Game.submitMove` and `settleEffects`) clears `e.waiting` once no living enemy of that key stands,
  sets `e.arrived = run.turn` (that move's countdown is skipped) and appends `{ type = "enemyEnters", enemy, intent, cd }`.
- Scarlet Resurrection: the enemy action `revive { target, pct, after }`. `Combat.enemyAct` raises the first dead enemy of
  key `target` that has not risen (`e.risen`): `pct` of its max HP, statuses cleared, pattern from the top with a fresh
  intent (`Combat.setNextIntent`, which may draw), and no recruit any more (its drop was rolled when it fell). The caster
  then cycles `after`. The event carries `target`, `enemyHp`, `intent` and `cd` (or `fizzled`). `Run.validate` keeps
  `waiting` (a known enemy key), `arrived` (a number) and `risen` (true) and drops anything else.
- Herod's Whirlwind: an `attack` with `spin` and `spinTurns`. `makeIntent` copies them; `enemyAct` adds spinners
  (`Board.spinRandom`, drawn only by such an attack) after the hits, and the event carries `spun` and `turns`.
- Two trophies: `rewards.trophy2` (the Cathedral's Whitemane's Chapeau) is granted with `rewards.trophy` on the first clear
  (`finishRun`), and the card's first-clear lines list both (UI/Screens/Home/Dungeons.lua).
- Save: `Profile.repair` opens the Graveyard for a profile with a Gnomeregan clear, without a version bump (see Save
  versions).
- The view (UI/Screens/Battle/Scarlet.lua): `BU.zealEntry` (the "Zeal +N%" chip, from Stage.lua's `statusEntries`),
  `Present.enemyEnters`, `BU.reviveCue` (from `Present.enemyAction`) and `BU.waitingFor`. Shadow.lua's `phased(e)` treats a
  waiting enemy as out of reach (ghosted, no target marks) and paints its plate "Waiting / for <name>"; Stage.lua hides its
  countdown badge; Present.lua plays an attack's `spun`. Hints: `scarlet_zeal`, `scarlet_whitemane`, `scarlet_waiting`,
  `scarlet_whirlwind` (the `phased` hint skips waiting enemies).
- Displays: 36 `tools/extract/dungeon_assets.json` rows and their icons, verified by `build_assets.py`. Stage art:
  `tools/art/stage/scarlet_*.py` (one module a wing and `scarlet_kit.py`).
- Balance: `tools/sim/sim.lua` appends the wings' rows after #77's, with their own seen path (`SCARLET_PATH`) and a new row
  flag `evolveAll` (label `*e`: every own member takes its one evolution); filter
  `"scarlet|chapel_graves|torture_chamber|hound_gallery|the_stacks|training_grounds|chapel_gardens|inquisitors_cell"`.
  The economy model's hour table has a row per wing, and in the level-30-plus band its player limit breaks a capped team
  member when it can pay (below that band nothing changed).

## Zones for levels 25 to 40 (#88)

- Content: `Content/ZonesC.lua` (Hillsbrad Foothills, the Arathi Highlands, Stranglethorn Vale) and `Content/ZonesD.lua` (the
  Stonetalon Mountains, Ashenvale, Thousand Needles), loaded after `Content/Kalimdor.lua`. Each file adds its enemy actions,
  enemies, recruits (actives, leaders, creatures) and zone entries on the #70 contract; nothing in Core changed. The
  Gurubashi Arena (four boss floors) and the Shimmering Flats (forced start as a preemptive, spinners, haste) are built from
  existing enemy actions.
- Openers: the Stockade, Razorfen Kraul and Gnomeregan. Every first stage is 31 or lower, so a chain dungeon added at 31 or
  above (#85, #86) changes no opener.
- Stage art: `Content/StageArt.lua` has one entry per zone; `tools/art/stage/<zone>.py`, registered in `tools/art/make_stage.py`.
- Displays: 81 `tools/extract/dungeon_assets.json` rows, verified by `build_assets.py` (`AssetIds.lua` 274 to 355 creatures).
- Balance: `tools/sim/sim.lua` appends 57 zone rows after the Kraul's ("zone:<stage>"), so every older row keeps its numbers.
- Tests: `tests/zones88_test.lua`; the one-time Candle totals in `tests/stages_test.lua` and `tests/events_ledger_test.lua`
  (153 to 178 on the branch; 233 with #85 and #86 at the wave 9 integration). QA: scenario `zones88`, `tools/qa/shots_zones88.mjs`, and the six zones in `tools/qa/shots_stage.mjs`.

## Daily dungeons (#67)

- `Core/Daily.lua` (pure) owns the schedule and the day: `Daily.date(clock)` turns the UI's clock (`UI.Data.clock()`:
  `{ now, dayEnds }`, the one Core/Economy takes) into the reset period and its UTC date (weekday, day of the month), and
  `Daily.today(clock)` names the live daily. `Daily.canStart(profile, tierKey, clock)` checks today's daily and the tier's gate
  (`ns.DailyGates`); `Game.startRun` calls it for a daily key instead of the chain's unlock and stage checks, and needs
  `opts.now`. The run carries `run.daily = Daily.stamp(...)` (key, tier, day, Faire multiplier) from its start.
- Content: `ns.DailyOrder`, `ns.DailyDungeons[key]` (weekday, title, kind, element, essence, scenery, pool, boss, tiers) and
  one `ns.Dungeons` entry per tier with `daily` and `tier`, outside `ns.DungeonOrder`. Floors may set `bossScale` (a boss is
  otherwise unscaled; `Run.floorEnemies`). `Content/StageArt.lua` maps each tier to its daily's `scenery` art.
- `Game.finishRun`: a daily pays `Daily.FIRST_CLEAR_CANDLES` once (`Daily.paysFirstClear`: the tier's first clear with no other
  tier of the daily cleared) instead of a dungeon's first-clear Candles, and `Daily.creatureXp` applies the Faire's multiplier
  after `Rank.commit`. `advanceIfCleared` rolls `Daily.rollEssence` (stream `run.essenceRng`) instead of the random material
  for an invasion. Contracts, Rank and the first win of the day are untouched, so a daily win counts like any other.
- UI: `UI/Data/Daily.lua` (`D.daily()`, `D.dailyWeek`, `D.dailyLeft`, `D.dailyPrize`, `D.startDaily`) and
  `UI/Screens/Home/Daily.lua` (the banner `screen.dailyBanner` in the Continue banner's place, the panel `screen.dailyPanel`,
  `screen.dailyOpen`; a `C_Timer.After` per shown minute, no OnUpdate). `Home/Screen.lua` reserves the banner's row when no run
  is in progress; `Home/List.lua` hides the "N more" tabs while the panel covers the list.
- Tests and tools: `tests/daily_test.lua`; scenarios `daily` and `dailySmall`; `tools/qa/shots_daily.mjs`; the sim's
  `daily:<key>` rows come after the stage rows (`arrive` names the dungeon whose arrival model a row uses).

## Bounty Board and Feats (#68)

- `Core/Bounties.lua` (pure): `Bounties.board(db, clock)` posts or returns the week's three posters (`profile.bounties =
  { ends, rows = { { id, progress } } }`, drawn from `RNG.seedFrom("bounties", weekEnd)` and the profile's eligible pool, held to
  the weekly reset from `Economy.weekEnd`); `Bounties.active` is the same once a board exists. `Bounties.move` (from
  `Game.submitMove`: landed orb damage, real combos) and `Bounties.win` (from `finishRun` on every victory) advance them; a
  finished poster pays `Bounties.GOLD`, `Bounties.MATERIALS` (2) of the current leader's colour (`Progression.leaderMaterial`;
  an Idol before #80) and a Candle from the `bounty` family's weekly cap of 3. Its `bounty` event carries `item` and `materials`
  (and `idols = 0`); a poster finished by a move lists them on Results with the run's items. Poster ids: `clear`,
  `patrol`, `combo`, `murloc`, `holy`, `proving`, `damage`, `swift:<dungeon>`, `restricted:<dungeon>` (`Bounties.definition`).
  The Swift and Restricted pool walks `ns.DungeonOrder` and takes a dungeon whose main stage is open, so the inserted
  dungeons (#69) join on their own and the daily dungeons (outside the order, no medals) never post.
- `Core/Feats.lua` (pure): `Feats.list(db)` (14 milestone rows plus one "every stage" row per `ns.DungeonOrder` dungeon),
  `Feats.observe` (the best real combo, `profile.featBestCombo`), `Feats.commit` (marks `profile.feats[id]`, pays one-time Candles
  through `Economy.grantMilestone`, otherwise `Feats.MATERIALS` (3) of the leader's colour each (#80; an Idol before), and its
  `feat` events carry `item` and `materials` with `idols = 0`; `welcome` folds a veteran's first load into one event),
  `Feats.candleTotal()` (the one-time Candles, counted in DESIGN's total).
- UI: `UI/Data/Bounties.lua`, `UI/Screens/Bounties.lua` (the board and the Feats tab, a `W.ScrollList`), the Feat toast in
  `UI/Toasts.lua`, Home's Bounties nav button (`UI/MainFrame.lua`). Tests: `tests/bounties_feats_test.lua`, scenario
  `bountiesFeats`, `tools/qa/shots_bounties.mjs`.

## Progression wave 4 together (#67, #68, #69)

- One-time Candles: `tests/stages_test.lua` derives the total (102) from the content (first clears, medals, stages), the rank
  milestones, `Daily.oneTimeCandles()` and `Feats.candleTotal()`; `tests/rank_test.lua` checks DESIGN's number against the same
  parts. `tests/wave4_test.lua` covers the bounty pool with the inserted dungeons and a daily win on the win posters.
- Heroic hints: `UI.Data.heroicHint` keys `profile.tutorial["heroic_" .. (modifier.hint or modifier.key)]`; the Stockade's
  Riot reuses Blood Moon's rule (`key = "bloodmoon"`) with `hint = "riot"`.
- The Fire Invasion's `scenery` is `ragefire`.
- The sim's order: the older rows, #69's dungeon and stage rows, then #67's daily rows. Seeds depend on the run index, not
  the row, so each block keeps its numbers.

## Zones (#70)

- The contract (`Core/Zones.lua`, its header): a zone is an `ns.Dungeons` entry with `kind = "zone"`, `continent`
  (`"eastern"` or `"kalimdor"`), `opensAfter` (a chain dungeon key) and `stages` like #64's, the last one
  `{ main = true, name = <its sub-zone> }`. It has no `unlock`, `openedBy`, `medals`, `heroic`, `hard`, `ranked` or trophy,
  and it is never in `ns.DungeonOrder`. `Zones.order()` finds the zones by `kind` (level, then `order`, then key) and sets
  each one's `key`, so a zone file only adds entries; `tests/zones_test.lua` holds every zone to the contract, including
  "`opensAfter` is the chain dungeon just below the zone's first stage".
- Opening is read, never written: `Profile.isUnlocked(p, zone)` asks `Zones.isOpen`, which is true once the opener has a
  main-stage clear (or a stored `unlocked` flag, which the sim sets). No save version, no migration; a veteran's zones are
  open on load. `Game.finishRun` names the zones an opener's first clear opened in `rewards.unlockedZones`. Results adds them
  to the "New dungeon unlocked" line (", and 2 zones", the names in its tooltip); a clear that opened no dungeon gets a
  "New zones" line of its own, marked `zones = true`, the first news line to give way when the box is full.
- Candles: `Game.finishRun` pays a zone's last stage `Zones.finalCandles()` (the stage's 1 and the zone's 1) through
  Economy's `firstClear` source instead of a dungeon's 3. `Zones.oneTimeCandles()` is the zones' share of the one-time
  total (`tests/stages_test.lua`, `tests/rank_test.lua`).
- Who lists zones: Home (`UI.Data.homeList`, below), the Book (`Book` indexes every zone stage with a `stage` key, so a place
  reads "Loch Modan: Ironband's Excavation Site", and a zone is a Book group after the chain), the draw pool (through the
  Book), and the contract picker's drop list (`Game.contractOptions`, the zone at its best chance). Who does not: Feats,
  bounties, `nextGoal`, `hardTarget`, the adventurers' frontier, `Stages.leadUpCount`, the daily gates and the chain's sim rows.
- Home (`UI/Data/Zones.lua`, `UI/Screens/Home/Sections.lua`): `D.homeList()` is the chain's defs alone until a zone is open,
  then a header item (`D.homeSection`: `{ section = "dungeon" | "zone" | "kalimdor", title, entries, folded, summary, ... }`)
  before each section's cards (#77 splits the zones by continent). A header takes a card's place in the list and is drawn on the card row's own frame (`row.head`; the
  card's parts hide), so the list keeps its three rows of one height. `row.key` is nil on a header row. Folding is a
  presentation setting (`db.settings.foldDungeons`, `foldZones`, `foldKalimdor`, nil when open); a strip icon (`screen:ShowCard(key)`) and
  the "Next:" line's highlight unfold the card's section.
- A zone's last stage names its sub-zone: `Zones.finalName`, used by `UI.Data.placeName`, the run title, Results' place and
  the battle header.
- Content: `Content/Zones.lua` (part A: Loch Modan, Silverpine Forest, Redridge Mountains), loaded after
  `Content/RagefireStockade.lua` (it reuses that file's enemy actions), then `Content/ZonesB.lua` (part B: Duskwood and the
  Wetlands, both `opensAfter = "deadmines"`, with their own recruits' actives and leaders). A zone file only adds entries:
  enemy, stage and recruit keys and enemy icons are unique across both files.
- Balance: `tools/sim/sim.lua` adds a row per zone stage and squad after the daily rows ("zone:<stage>", the zone's key for
  its last stage; filter `"zone:"`), each with the team and arrival of the chain dungeon at that level (`ZONE_TEAM`; part
  B's rows add `evolve = true`, arriving from Shadowfang Keep and Blackfathom Deeps).

## Mid-floor arrivals (#86)

- A floor can declare a `gong` for its `boss`. Its `adds` start alone. `Run.reinforce` reads the resolved move's actual
  combos. If the gong rings, it appends the boss and credits the floor haul. The sentry's defeat also calls the boss.
  Guardian floors declare the enemy keys and the normal and Heroic HP fractions that call them.
- Game checks arrivals after surviving the enemy phase and after direct-damage effects. A new enemy gets normal
  floor scaling and a full countdown. Slots, including dead slots, record who has joined, so a reload needs no
  separate encounter flag. Game marks the arrivals seen and checks floor completion after they join.
- The `reinforcements` event supplies the new slots and enemy snapshots. Presentation updates the view with those
  snapshots, plays the arrival, then syncs from the run at the usual end of the sequence.
- `Profile.repair` follows the chain's incoming unlock links for the two new dungeons. It only unlocks access to a
  first stage and keeps save version 13.

## Allies, the stairs and the corrupted waters (#91)

- `Core/Allies.lua` (pure) holds the ally rules. Definitions are `ns.AllyDefs[key] = { name, short, icon, strike, crew, heal,
  cleanse }` (`Content/ZulFarrakMaraudon.lua`). The ally fighting now is `Allies.current(run)`: the run's own `run.ally`, else
  the current floor's `ally`.
  - `Allies.checkRedeem(run, events)` runs in Game's `reinforce` step after moves and actives. A fallen enemy whose
    definition says `redeems = key` sets `run.ally`, turns Poison orbs to Heal when the ally has `cleanse`, and appends
    `{ type = "redeemed", enemy, ally, changed }`. This happens before the floor can clear.
  - `Allies.tick(run, rng, events)` runs after the song in `Game.submitMove` (a survived move with enemies standing, so never
    on actives). First the waters: `Allies.watersOrbs(run)` orbs turn to Poison through `Board.placePoison`, which respects the
    Poison cap, appending `watersSeep { changed }`. Then the ally: a `strike` takes that share of the max HP from the living
    enemy with the most HP, never below 1, appending `allyStrike { ally, enemy, amount, hp, who, short, move }`. A `heal`
    appends `allyHeal { ally, amount, hp }`.
  - Every other dungeon draws nothing here, so its RNG stream is unchanged. `Allies.repair` (in `Run.validate`) drops an
    unknown ally.
- Dungeon `waters = { orbs }` (Maraudon) turns on the seep. It stops once a cleansing ally arrives, unless the Heroic
  modifier `foulWaters { orbs, lasting }` keeps it going.
- `Run.reinforce` has two more floor shapes:
  - `summon = "mallet"`: like the gong, the boss is absent at the start and joins when no enemy is standing (Zul'Farrak's
    Gahz'rilla after Velratha).
  - `waves = { {keys}, ... }, every = n` (Zul'Farrak's stairs): `Run.floorEnemies` spawns wave 1. The next wave joins `every`
    turns after the last one, or at once when no enemy stands. It fills dead slots first, then appends up to `Run.MAX_ENEMIES`
    (3, the stage's slots), and waits while it would not fit. Enemies carry `wave` and `joined` (the turn), saved with the run
    and repaired by `Run.validate`, so a reload changes nothing.
  - The `reinforcements` event adds `summon`, `wave` and `waves`. The stairs also name `boss` and `adds` so that the Book,
    likely drops, the sim's arrival and the content tests see every wave enemy.
- UI: `UI/Screens/Battle/Endgame.lua` presents `redeemed` (Celebras's slot rises in the redeemed display), `watersSeep`,
  `allyStrike` and `allyHeal`. `BU.allyChips` puts the ally's chip on the team HP bar (Team.lua). `BU.reinforcementBanner`
  supplies the words for the Mallet and each wave (PresentFlow's `reinforcements`).
  - A reused slot forgets its model key so it reloads the newcomer's display.
  - A floor with `banner = { title, text }` shows that banner in place of "BOSS" (the stairs, Bly's double-cross).
  - `Pace.bossFloors` skips summon and waves floors. `vmFromRun` copies `run.ally`. `UI.Data.floorSpec(view, field)` feeds the
    four hints.
- Tests and tools: `tests/zf_maraudon_test.lua`; scenarios `zf91` and `zf91Small`; `tools/qa/shots_zf91.mjs`; stage art in
  `tools/art/stage/zul_farrak.py` and `maraudon.py`. The sim rows come last (`limit = 10`: limit-broken members), and the
  economy model's hour table has Zul'Farrak and Maraudon rows (wave 10: run a `45x1` plan to reach Blackrock Depths).

## The Candle Guard's late step (wave 10)

- A creature with `evolveAtCap = true` (only `kobold_vermin_ascended`, the Candle Guard) evolves at its limit-broken cap:
  `Progression.evolveLevel` returns `maxLevel + LIMIT_MAX` for it (40), where every other creature keeps
  `min(evolveLevel or 12, maxLevel)`. `canEvolve`, `Game.evolve`, `Describe.evolveNeeds` ("level 40 (limit breaks first)")
  and `UI.Data.evolve` read that one function. The entry keeps its `limitBreak`, so the Candle Captain (`kobold_vermin_captain`,
  3 stars, built in `Content/Evolutions.lua` after the generated forms) starts at 40 of 50.
- The Captain is a material form with its own skills (the Guard's strike at the Guard's cooldown, the leader with the
  family HP fold); `tests/evolutions_test.lua` holds the late step to its base's cooldown. Its art is display 2152 and
  Inv_Misc_Lantern_01 (`tools/extract/evolution_art.json`; `build_evolution_art.py` reads a chained form's base display
  from its own spec).
- The sim's endgame rows (#91's `limit`, #92's `endgame`) take the step (`setupDb`'s `late`); no other row evolves twice.
- #95: `evolveAtCap` may be a number, the levels past the first cap the step waits for. The Shire Steward
  (`human_peasant_ascended`, 3 stars, cap 40) has `evolveAtCap = 5`, so it steps at 45 after one limit break (at 40 an economy
  model seed took the step before Uldaman fell). Every reader above works unchanged; the sim's `late` block now also checks
  the row's level against `Progression.evolveLevel`, which no Captain row is under. The Shire Marshal (`human_peasant_marshal`,
  4 stars, cap 50, the kept limit break making 55) is built after the Captain; its active is the Steward's plus
  `{ kind = "convert", from = "poison", to = "holy" }`. It is the only skill that converts from Poison, so the balance bot
  (`tools/sim/sim.lua` and the economy model's copy) gives that effect no gate of its own: the skill fires on Call to Arms'
  terms. `tests/awaken_test.lua` lets a late step from a form with five awakenings keep the same five. Art: display 1859
  (Marshal McBride) and Inv_Misc_Bell_01.

## The Sunken Temple and Blackrock Depths (#92)

- `Core/TempleDepths.lua` (pure, `ns.TempleDepths`) keeps one floor-local counter, `run.endgame = { step }`, for a floor with
  `statues`, `blood` or `moira` (`Endgame.start` from `Run.spawnFloor`; `Endgame.repair` from `Run.validate` clamps the step
  to the floor's cap and drops it elsewhere). Every change appends `endgameClock { step, cue? }`.
  - `statues = { "nature", "frost", "holy" }` (the statue circle): `Endgame.statues` (from `Run.reinforce`) lights the next
    statue when a committed move matches its colour, one per move; the last one joins the floor's `boss` (Atal'alarion). The
    floor holds while `Endgame.awaitingStatues` (Game's `advanceIfCleared` and `Run.validate` both ask it), so killing the
    sentry first does not clear it.
  - `blood = { cap, heroicCap }` (Hakkar): `Endgame.blood` runs after the board ticks in `Game.submitMove`. A Heal match empties
    the counter; at the cap the boss acts once more with `temple_blood_burst` and its own intent is restored.
  - `moira = { turns, heroicTurns }` (the Imperial Seat): `Endgame.moira` runs after attacks (and after actives, through
    `settleEffects`). Moira waits (`waiting`) until the deadline, then joins and restores 22% of the Emperor's max HP
    (`enemyEnters` with `emperorHp`, `restored`); if the Emperor falls first she leaves (`moiraLeaves { enemy }`).
- `bossPool = { keys }` (the Ring of Law): `Run.floorEnemies` draws the boss once, from the run's RNG, when the floor spawns,
  and `floorStart` carries `ring = true`. The Book, the sim's arrival and `Pace.bossFloors` read the pool.
- UI: `UI.Data.endgameClock(view)` writes the header's clock (statues, blood, Moira's turns) and `UI.Data.endgameScenery(view)`
  picks a floor's `scenery` stage art. PresentFlow presents `endgameClock` (a statue lit), `moiraLeaves`, the Ring's banner and
  the finale's victory line; three hints explain the clocks. `vmFromRun` and `floorStart` copy `run.endgame`.
- Tests and tools: `tests/temple_depths_test.lua`; scenarios `temple92` and `temple92Small`; `tools/qa/shots_temple92.mjs`; stage art in
  `tools/art/stage/temple_depths.py` (eight scenes, through `make_stage.py`'s `ENDGAME_SCENES`). The sim's `endgame` rows
  limit-break each member as far as the row's level needs, and the bot and the economy model favour the statue or Heal match
  a clock asks for (`TempleDepths.priorityMatch`).

## The Innkeeper's Ledger and holiday events (#73)

- `Core/Ledger.lua` (pure): `Ledger.view(profile, clock)` (page, lines stamped, today), `Ledger.due` and `Ledger.stamp(db,
  clock)`, which `Game.stampLedger(db, now)` wraps: it stamps the next line of `profile.ledger = { stamps, day, at, offset }`
  (optional, repaired by `Ledger.repair`; `at` is the clock at the last stamp and `offset` the daily reset it used, both
  missing before wave 6). The day key is `Ledger.period(clock, ledger)`: the client's reset hint, else the saved reset.
  A stamp is due once 24 hours have passed since `at` and today's period began after `at`, so a hint that comes and goes
  never pays twice in a day. The stamp pays its line in the same call (gold, `profile.bag`, `Game.grantMaterial`, `Awoken.grant`, or
  Economy's `ledger` source for day 7). It returns `{ type = "ledgerStamp", day, page, line, paid }` and any Candle events.
- `Core/Events.lua` (pure): the calendar (`Events.window(spec, year)`, `Events.current(clock)`, `Events.upcoming`, the lunar
  table `Events.LUNAR_NEW_YEAR`), opening (`Events.isOpen`: the Westfall gate, read like a zone's; `Profile.isUnlocked` asks
  it), `Events.canStart(profile, key, clock)` (`Game.startRun` calls it for an event key, then the usual stage check),
  `Events.stamp` (`run.event = { key, year }`), the yearly Candles (`Events.recordWin` against `profile.events[key] = { year,
  won }`, paid by `Game.finishRun` through Economy's `event` source with a 400-day key; event stages never take the
  `firstClear` branches) and `Events.rollGift` (stream `run.giftRng`; `finishRun` adds it to the items or the gold and
  `rewards.eventGift`).
- Content (`Content/Events.lua`): `ns.EventOrder`, `ns.EventDefs[key]` (title, dungeon, window, icon, colors, blurb, prize,
  recruit, gift) and one staged dungeon per event in `ns.Dungeons` with `kind = "event"` and `event = key`, outside
  `ns.DungeonOrder` and the zones. Recruits carry `limited = <event>`: `Draws.eligible` and `Progression.contractable` refuse
  them, and `Book.listed` lists them once seen. `Book.appearances` scans the event stages; the Book groups them after the
  zones.
- Economy: two sources and weekly families, `ledger` and `event`, with guard caps (2 and 8) above what their rules can pay
  in a week (1 and 4); `Describe` and `D.candleSourceShort` name them.
- UI: `UI/Data/Ledger.lua` (`D.ledger`, `D.ledgerDue`, `D.stampLedger`, `D.ledgerPaidText`) and `UI/Ledger.lua`
  (`ns.LedgerUI`: the page over the window, a `W.Timeline` stamp that a click finishes; `LedgerUI.Check()` runs from Home's
  show and does nothing unless a stamp is due and `LedgerUI.AUTO` is on). `UI/Data/Events.lua` (`D.eventInfo`, `D.startEvent`,
  `D.eventGiftNews`, and an event's last-stage name through `D.zoneFinalName`) and `UI/Screens/Home/Events.lua` (the banner
  `screen.eventBanner` beside `screen.dailyBanner`, the panel `screen.eventPanel`, `screen.eventOpen`; animation groups and a
  reset timer, no OnUpdate). `Home/Screen.lua` splits the top row when both banners show; `HU.layoutBannerText` stacks a half
  banner's name over its time left.
- Tests and tools: `tests/events_ledger_test.lua`; scenarios `ledger`, `ledgerSmall`, `events`, `eventsSmall` (QA's `ledger`
  option keeps the ledger's stamp on; it is off by default); `tools/qa/shots_events.mjs`; the sim's `event:<stage>` rows come
  after the zone rows; stage art in `tools/art/stage/hallows_end.py`, `winter_veil.py`, `lunar_festival.py`; the wax seal
  from `tools/art/make_ledger.py`.
- #94 adds six more events on the same contract (`Content/Events2.lua`: Love is in the Air, Noblegarden, Children's Week,
  Midsummer, Brewfest, Pilgrim's Bounty). `Events.window` gains three rules: `easter` (Western Easter Sunday plus a range),
  `weekday` (the first given weekday on or after a date, for n days) and `thanksgiving` (the fourth Thursday of November plus
  a range), all in integer day arithmetic so Lua 5.1 and Fengari agree. `Events.live(clock)` can return two events; the UI
  reads them through `D.eventInfo(clock, key)` (`key` picks one, `others` lists the rest), which drives the banner's "+1"
  (`eventBanner.more`) and the panel's "Also: <other>" switch. `Events.yearCandles()` is the yearly budget (36: nine events,
  4 each). Tests: `tests/events2_test.lua`; shots: `tools/qa/shots_events94.mjs`.

## Ranking Tournaments (#93)

- `Core/Tournament.lua` (pure). `Tournament.week(db, clock)` gives `{ id, ends, left }`; the id is the Tuesday 15:00 UTC grid
  week nearest `Economy.weekEnd`. `Tournament.build(week)` is a pure, cached function of the week number alone (themes,
  elite, boss, rule, five floors). `Tournament.install(week)` writes a week's floors into `ns.Dungeons.tournament.floors` in
  place. `Game.startRun` installs the current week and stamps `run.tournament = { week, rule }`, and `Stages.ofRun`
  reinstalls the run's own week before any floor is read, so a run never plays another week's floors.
- Hooks in shared code, each one commented `#93`: `Run.scaledEnemy` calls `Tournament.shape(run, e)` (the floor's strength,
  no recruit); `Game.startRun` checks the gate, the clock and the rule (`tournamentLocked`, `noClock`, `tournamentRule`);
  `Game.finishRun` calls `Tournament.record` inside the claimed guard (`rewards.tournament`), and its Candle chain gives the
  tournament its own branch, so the generic first-clear Candle never pays; `Profile.isUnlocked` and `Profile.repair`;
  `Economy.CAPS.tournament = 2` and the `tournament` source.
- `Game.settleTournament(db, clock)` closes a finished week (its place, kept in `profile.tournament.last`) and opens the
  current one. Home, a heard score and a Start call it. 1.0: nothing is paid for a place (`ns.TournamentTop` is gone).
- `Tournament.hear(p, week, norm, name, score, champ, via, now)` files a heard score on the saved board after validation,
  and drops a hidden sender ("hidden").
- Hidden players (1.0): `Game.hideTournamentPlayer(db, norm, name)` and `Game.showTournamentPlayers(db)` call
  `Tournament.hide` (refuses "" and, past `HIDDEN_MAX` 50, returns "full") and `Tournament.unhideAll`;
  `Tournament.hiddenNames(p)` lists them for the panel. `profile.tournament.hidden = { [norm] = name }` carries over in
  `settleTo` and `repair`.
  The wire codec is `Tournament.encodeScore`, `encodeRequest`, `decode` and `encodeOwn`.
- The draw (#101): weeks before `Tournament.DRAW_FROM` (2972, Tue 2026-12-15) keep the first draw from the week's own
  seed; from it on, `Tournament.drawn` takes the rule and the boss from shuffled blocks so neither repeats the week
  before. `Tournament.drawOf(week)` says which draw a week uses, and `Tournament.wireVersion(week)` is the message
  version (1 or 2): each client drops a score whose version does not match its week, so a board never mixes the two
  draws. `profile.tournament.draw` and `run.tournament.draw` carry `Tournament.DRAW`; a record or run from an older
  client in a draw-2 week loses its best score and board on load, and the grades it paid stay paid.
- `UI/TournamentNet.lua` is the transport, on the prefix `PzlPeonsT`. It shares the helper transport's send gap, combat and
  lockdown rules and friend gate through `HelperNet.Shared` (`gapLeft`, `send`, `address`, `friendTarget`, `friendKeys`,
  `me`, `inCombat`), and keeps its own queue and diagnostics (`TournamentNet.Status`, shown by `/pp check`).
- `UI/Data/Tournament.lua` (`D.tournamentInfo`, `D.startTournament`, `D.tournamentResult` and the Results lines) and
  `UI/Screens/Home/Tournament.lua` (the card, the panel and the board; `HU.addTournamentMethods`). Results reuses the ranked
  score box with `res.ranked.tournament` set.
