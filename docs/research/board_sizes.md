# Research: other board sizes, 7x6 and 5x4 (issue #26)

Status: research only, no code changed. Part of roadmap #3. Base commit d5c41b6.
Method: grep for every 6x5 assumption in Core, UI, tests, tools and docs; read the battle window geometry; a
pixel budget for 7x6; a density check of random boards; and the repo's balance sim run on copies of the core
with the board size changed (`_scratch/sizesim_*`, outside the repo, not committed). The sim copies changed two
things: `Run.COLS, Run.ROWS` and the bot's start cell (`rng:int(1, 30)` became `rng:int(1, b.cols * b.rows)`,
because the bot hard-codes 30 cells, tools/sim/sim.lua:91). With 6x5 the two changes are no-ops (the copy's 6x5 output was not diffed against a run of the repo's own sim, which takes about 25 minutes; treat it as the same code path, not a verified byte match).

## 1. Short answer

A 7x6 board fits the existing 400 x 660 battle window if cells shrink from 64 px to 53 px. The window does not
have to grow. The core is already parameterised by `cols` and `rows` almost everywhere; the hard parts are the
fixed size in `Run` (validation and map repair) and the balance, not the geometry. The balance sim makes the balance
part the real cost: a full 7x6 board raised the average win rate by about 20 points, so it needs tuning before any
leader gets it. 5x4 is better done as an
enemy hazard that floods a ring of cells on the normal 6x5 board, which needs no size change at all.

**Recommendation: do the 7x6 board, leader-granted only, with 53 px cells and no window change, after a balance
pass. Do not do 5x4 as a board size. Wontfix the variant that grows the window.** Details and tickets at the end.

## 2. Every place that assumes 6x5

Fixed in the core (`Run`):

- `PuzzlesPeons/Core/Run.lua:11` `Run.COLS, Run.ROWS = 6, 5` is the only source of the size for new runs
  (`:237` fills `Board.new(Run.COLS, Run.ROWS)`).
- `Run.lua:313` validation rejects any board whose `cols`/`rows` differ from `Run.COLS/ROWS`, so a saved run of a
  different size would be refused on load.
- `Run.lua:252` (`repairBoardMaps`) and `Run.lua:316` loop over `Run.COLS * Run.ROWS` cells. A 7x6 board's map
  entries past cell 30 would be silently dropped on load (fx, meta, mods), which is data loss, not just a
  rejection. This is the most important core bug to avoid.

Generic in the core (no change needed for a second size):

- `Core/Board.lua`: `Board.new(cols, rows)`, `idx`, `cr`, `inBounds`, `fill`, `findCombos`, `gravity`, `refill`,
  `bottomRows`, `randomDryCells`, `serialize`. `Board.deserialize` (194-198) infers the size from the row strings
  through `fromRows`, so a 7x6 string round-trips. A plain board carries `cols` and `rows` in its table.
- `Core/DragPath.lua`: `DragPath.new(cols, rows, ...)`, `cellAt(cols, rows, ...)`. Generic.
- `Core/Combat.lua:620` (`bottomRows`) and `Board.flood` are generic.
- Tests: 8 unit-test files build `Board.new(6, 5)` literally (`tests/boardmech_test.lua`, `board_test.lua`,
  `combat_test.lua`, `dragpath_test.lua`, `game_test.lua`, `revision5_test.lua`, `revision7_test.lua`,
  `shapes_test.lua`), plus `tools/art/dev/run_battle.lua:198`. They keep passing; they only need new 7x6 cases.

Fixed in the UI:

- `UI/Screens/Battle/Board.lua:25` `ns.BoardView.new(s.inner, { cols = 6, rows = 5, cell = 64 })`, the only
  place the battle creates the board, takes the size from nowhere. `BoardView.lua:129-130` defaults to 6 and 5,
  and `:131` 64 px cells.
- `UI/Screens/Battle/Stage.lua:434` falls back to `view.cols or 6`, `view.rows or 5` for combo counting.
- `UI/MainFrame.lua:36` `BOARD_CELL, MIN_CELL_PX = 64, 36` sets the minimum window scale (`UI.MinScale`, 106).
- `UI/Screens/Battle.lua:25` (a comment), `:53` `BOARD_Y, BOARD_X = 340, 8`, `:46` `CW, CH = 400, 660`.
- `BoardView.lua:4` (a comment that says 6, 5, 64).

Fixed in QA and docs:

- Four QA helpers find the board frame by its exact size: `tools/qa/guards.mjs:35`, `tools/qa/lib.mjs:388`,
  `tools/qa/oldsaves.mjs:213`, `tools/qa/playthrough.mjs:145` (all match 384 x 320). Each would need the new size
  or a lookup by name. `tools/qa/scenarios.mjs` uses 6-letter row strings (`QUIET_ROWS`, `setBoard`) that would
  need a 7-letter variant for 7x6 scenarios.
- `DESIGN.md:36` ("The board is 6 columns x 5 rows") and `ARCHITECTURE.md:313` (the pixel layout).
- `tools/emulator/fixtures/grid` is its own 6x5 fixture, not the addon; no change needed.

Hard-coded pixels that would scale with the size: only the board frame and the cell (`BoardView.lua:131`,
`Battle/Board.lua:25`, `MainFrame.lua:36`). Team cards, HP bar, stage and hints use `CW` and fixed heights, not
the board.

## 3. Battle window geometry and cell size

Content area: 400 x 660 (`Battle.lua:46`; `MainFrame.lua:30`). Board origin: x = 8, y = 340 (`Battle.lua:53`).
The board is the bottom of the window, so its height is the limit:

| Layout | Cells | Board size | Bottom edge | Fits 400 x 660? | Orb (0.92 x cell) |
|---|---|---|---|---|---|
| Today | 6 x 5 at 64 px | 384 x 320 | 660 | yes, exact | 59 px |
| 7x6, same window | 7 x 6 at 53 px | 371 x 318 | 658 | yes, width 379 of 400 | 49 px |
| 7x6, 54 px | 7 x 6 at 54 px | 378 x 324 | 664 | no, 4 px over | 50 px |
| 7x6, keep 64 px | 7 x 6 at 64 px | 448 x 384 | 724 | no, width 448 and height 724 | 59 px |

Largest integer cell for 7x6 in the current window: floor((660 - 340) / 6) = 53 px (and 371 px wide, which fits).

Mouse precision: a 53 px cell is 17% smaller than today (69% of the area). That is a comfortable mouse target
(an orb is 49 px, and drag hysteresis is 0.12 of a cell, so 6.4 px instead of 7.7 px at 64 px). A 4 px gutter
between the board and the window edge is lost, which is cosmetic. On screen the cell is 53 x scale x UI scale.

The window scale rule (`MainFrame.lua:103-112`): the cell must stay at least `MIN_CELL_PX = 36` screen px, so
`MinScale = ceil(36 / (BOARD_CELL x UI scale))`, clamped to [0.7, 1]. With the cell at 53 px:

- UI scale 1.0: minimum window scale 0.70, cell 37 px. Fine.
- UI scale 0.64 (the QA default, `tools/qa/lib.mjs:227`): 36 / (53 x 0.64) = 1.06, which the clamp caps at 1.0.
  The window cannot shrink, and the cell is 34 px, 2 px under the project's own floor. Today at 64 px the floor is
  0.88 there. This is the one real defect of 53 px cells; the fix is to lower `MIN_CELL_PX` for big boards or
  accept the 34 px cell and say so.
- `defaultScale` (`MainFrame.lua:114`): (h - 40) / 712 at 1080 px is above 1, so the default is 1.0 on normal
  screens. At 768 px it is 1.0 as well (728 / 712 = 1.02).

Growing the window instead keeps 64 px cells but needs a 472 x 776 frame (`MainFrame.lua:30-34`), and the
window size is a stated contract (`MainFrame.lua:16-17`). It also changes `CW` (400) for every stage slot, team
card and HP bar. Those reads are spread across `Battle/*` (Effects, Hints, Present, Team, Stage). High cost, high regression risk, and no
gameplay gain over 53 px. Wontfix.

## 4. Core changes for a 7x6 board

- **Per-run size.** Store the size on the run (the board already carries `cols` and `rows`). Replace the global
  checks in `Run.lua:313` with an allowed-size set (6x5 or 7x6), and make `repairBoardMaps` (`:252`, `:316`) use
  the board's own size. Without this, valid 7x6 map entries are dropped on load.
- **Saves.** Old runs have no size change, and a plain board already stores `cols`/`rows`, so no migration and no
  `Save.CURRENT` bump is needed (the coordination rule holds). A 7x6 run loaded by an old client is rejected by
  the old validation; that is acceptable only if 7x6 is shown to players as a new-version feature.
- **Drag, combos, refill.** Already generic (section 2). The bot in `tools/sim/sim.lua:91` hard-codes 30 start
  cells and must use the board size.
- **Content that counts cells.** Floods and spawns (section 5) are numbers of cells or orbs. They read the same
  on any size, but their share of the board changes.

## 5. Balance

Density check (400 random boards per size, six equal orb types as `Board.DEFAULT_WEIGHTS`, no ready match at
fill, one adjacent swap at a time; a rough local check, not a full move). The script was run from `_scratch/research`
and is not committed; the method is the one described here.

| Board | Adjacent swaps per board | P(a swap makes a match) | Orbs per matching swap |
|---|---|---|---|
| 5x4 (30 -> 20 cells) | 31 | 0.094 | 3.17 |
| 6x5 (today) | 49 | 0.109 | 3.25 |
| 7x6 | 71 | 0.118 | 3.22 |

So a single swap is about as likely to match on 7x6 (+8%); the larger effect is that a drag can reach more cells
and there are 45% more swaps to choose from, so the best move is better. Full-move combos, cascades and
the damage formulas are what matter for balance, and only the sim measures them.

Balance sim (`tools/sim/sim.lua 30`: 30 runs per configuration, 160 samples per turn, same seeds). Each
variant is the repo's core with only `Run.COLS, Run.ROWS` changed (and the bot's start cell range, see Method).
Every one of the 102 configurations was run for each size:

| Board | Mean win % (102 configs) | Configs moved by 10+ points | Mean change in turns to win | Examples (base -> variant) |
|---|---|---|---|---|
| 6x5 (today, base) | 69.3 | - | - | - |
| 7x6 | 88.8 (+19.5) | 66 | -3.0 turns | Kobold + helper, Shadowfang L16: 10 -> 70%; Murloc + helper, Blackfathom L22: +67 points; Peon, Westfall L6: 57 -> 87% |
| 5x4 | 28.3 (-41.1) | 76 | +4.0 turns | Kobold, Deadmines L9: 83 -> 0%; Peon + helper, Westfall L6: 57 -> 3% |

Reading: the board size is a large balance lever, not a small tweak. On 7x6 the greedy bot wins far more often
and in fewer turns, mostly on the configurations that were hardest at 6x5. The 5x4 board is close to unwinnable
for the same squads. Absolute numbers are the bot's, not a human's, and the bot's greedy path search has not
been tuned for 42 cells. Consequences: a 7x6 leader needs its own retune against the sim before it ships (the
leader's numbers would otherwise be well above the rest of the roster), and the 5x4 idea should not be a board
size. The 6x5 output of the copy was not compared against a repo run (see Method).

Other balance effects, from Content and Combat:

- **Combo ceiling and multiplier.** Each combo adds `0.25` to the multiplier (`DESIGN.md:71`). The ceiling of
  combos is about cells/3 (6 on 20 cells, 10 on 30, 14 on 42); realistic counts are far lower, so the ceiling is
  not the issue, but the average is.
- **Mass attack and shape conditions.** A 5-orb combo (`DESIGN.md:76`, and every `bigMatch 5+` leader) is more
  likely on 42 cells. A full row needs 7 orbs, not 6, so `row` combos on 7x6 are rarer per line. Leaders that
  read `fullRow`, `box`, `cross` or `L` (`Board.shapeOf`) change meaning.
- **Floods and spawns.** `Spill` (a 5-cell flood, `tests/boardmech_test.lua:8` and `:274`) is 17% of a
  6x5 board and 12% of a 7x6. A bottom-row flood (`Combat.lua:620`) covers 7 cells (17%) instead of 6 (20%).
  Fixed spawns such as `spawn shadow n=5` (`Content/Skills.lua:111`, `:123`) are a smaller share of 42 cells.
  Every such enemy action gets less hard on 7x6 unless its numbers are retuned.
- **Tutorial and heroic.** The tutorial board is fixed 6x5 text (`fromRows`), so it is unaffected. Heroic
  modifiers that flood or bomb would hit a smaller share of the board on 7x6.

Balance guard (AGENTS.md): a team with none of the new things must deal exactly today's damage. A leader-granted
7x6 changes only runs with that leader, and the sim must show the 6x5 output byte-identical.

## 6. Design options for #26

| Option | Change | Verdict |
|---|---|---|
| A. 7x6 for every run | Size in `Run.COLS`, all runs | No. Changes every balance number at once, the guard cannot hold. |
| B. 7x6 granted by a leader | A leader effect sets the run's board size; per-run size (section 4) | Recommended. Only that leader's runs change, the guard can hold. |
| C. 5x4 as a board size | Smaller boards for some runs | No. Half the cells, a combo is nearly every move, the drag has no room. |
| D. 5x4 as an enemy hazard | An enemy action floods the 10 cells outside a centred 5x4 area (one column and one row of the 6x5 board) for N turns, using `Board.flood` | Recommended. Reuses the Rising Water cell effect, so no size change, no save change. Orbs still move through flooded cells, as the design says. |
| E. Grow the window for 64 px cells | 448 x 724 frame | No. Section 3. |

## Recommendation

**Do B (leader-granted 7x6, tuned by the sim) and D (5x4 as an enemy hazard); wontfix E and C as a board size; A is not needed.**

- B needs the per-run size first (section 4), then the 7x6 layout at 53 px, then a leader and a balance pass. The
  sim shows a full-board 7x6 is worth about 20 win points on average, so a 7x6 leader must be tuned down to
  the roster's level, not added on top of it. If that tuning cannot hold the leader's numbers near today's, drop B.
- D is the cheap way to give the 5x4 idea a place in play. It is an enemy action, so it costs one pattern in
  `Board.flood`, one Describe line, a QA scenario and a Content entry.
- Open issue to settle before B ships: the 0.64 UI scale floor (section 3). Pick a smaller `MIN_CELL_PX` for big
  boards, or accept 34 px cells at that scale.

Follow-up tickets (not created, per the brief):

1. **Per-run board size.** Store and validate the run's size (6x5 or 7x6) in `Core/Run.lua`; `repairBoardMaps`
   and validation use the board's own size; tests cover a 7x6 map round trip, unchanged 6x5 saves, and a refusal
   of other sizes. No save bump.
2. **7x6 battle layout.** Take the board size from the run in `UI/Screens/Battle/Board.lua`, cell 53 px, decide
   the `MIN_CELL_PX` floor at UI scale 0.64, update the four QA board finders and add a 7-letter row helper to
   `tools/qa/scenarios.mjs`; screenshots of drag and combo on 7x6.
3. **Leader-granted 7x6 and balance pass.** A leader effect that sets the board size; run the sim before and
   after (6x5 byte-identical); record the 7x6 leader's numbers in `DESIGN.md` Pacing targets; update DESIGN.md:36.
4. **Cave-in: 5x4 hazard.** An enemy action that floods the 10 cells outside a centred 5x4 area for N turns (a
   pattern for `Board.flood`), with a Describe line and a Content entry; the wording goes through the humanizer skill.
