# The long game (#83) and its economy (#80): the measurements

The raw output behind DESIGN.md "Pacing targets" ("The long game in hours", "Measured", "The level bands and the enemies").
"Before" is 326cdc9 (main after wave 7), run from a clean export with this branch's model script and sim fixes; "after" is
this branch. Line ends are LF.

| File | Command |
|---|---|
| `sim_default_before.txt`, `sim_default_after.txt` | `bash tools/sim/par.sh 30 160` |
| `sim_heroic_before.txt`, `sim_heroic_after.txt` | `bash tools/sim/par.sh 30 160 heroic` |
| `sim_medals_before.txt`, `sim_medals_after.txt` | `bash scripts/lua.sh tools/sim/sim.lua 30 160 medals` (the Swift p25 table at the end) |
| `economy_<before or after>_<squad>_20x1_s1.txt` | `QUIET=1 bash scripts/lua.sh tools/qa/review78_economy.lua <squad> 20x1 1` |
| `economy_*_kobold_slow_20x1_s1.txt` | the same with `TURN_S=20 RUN_S=45` |
| `economy_*_kobold_sinks_20x1_s1.txt` | the same with `SINKS=1` (the player who spends on everything) |
| `economy_after_<squad>_s2.txt`, `_s3.txt` | seeds 2 and 3 of the 20x1 plan |
| `economy_after_kobold_10x2.txt` | `HOURS=20 ... kobold 10x2 1` (ten two-hour sessions) |

Each economy report ends with the hour table (each chain dungeon's first clear against the targets), the timings of the
team's full awakening, its first cap and its first affordable limit break, the arrival at each main stage, and the flow of
every currency. The "before" sim tables were taken with the sim as it was except its `medals` filter, which stopped at Razorfen
Kraul on main; `sim_default_after.txt` carries the Stockade's Long Hall and West Cells rows from a 30-run rerun after their
stage bosses' `bossScale` (every row has its own seeds, so the rest of the table is unchanged by it).
