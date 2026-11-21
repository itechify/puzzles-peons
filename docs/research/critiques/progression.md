# Progression critique experiments

All scripts use tests/loader.lua and the built Core/Content modules. No gameplay rules were patched.

- sim.lua: adapted tools/sim/sim.lua, 30 runs/configuration, 100 candidates/turn; skill 0; equal stated levels (including helper); no tutorial. The no-helper Elwynn baseline is obtainable; Elwynn helper configurations are counterfactual controls. Helpers in later dungeons assume prior recruitment/catch-up. Fresh database means first-clear drops; first-clear bonuses occur after combat.
- teams.lua alternatives: 30 runs/configuration, 100 candidates; equal levels, skill 0, repeat-clear flags. Gnoll roster is Hogger/Wolf/Bear/Mystic/Brute, helper Brute. Wolfhelper swaps Wolf and Brute. Elemental roster is Fire Elemental/Harvest Golem/Water Elemental/Mystic/Earth Elemental. Defias is Bandit/Pillager/Rhahkzor/Mystic/VanCleef, so this is a POST-CAMPAIGN benchmark.
- teams.lua pairs: all 20 ordered leader/helper pairs per starter + Hogger roster (60 configurations), 15 runs each, 80 candidates. Remaining three members keep roster order.
- journey.lua: 15 profiles per starter, 80 candidates. Real starting levels, XP and recruits; no training; add Hogger at slot 5 after Elwynn; retry the next dungeon until clear (15-attempt guard). Starter entries reach level 5 after Elwynn, Hogger enters at 1. Bot uses the same active heuristics as upstream sim.
- economy.lua: 10,000 independent profiles/target. Real floor generation, enemy instance drop chances and per-creature pity, assuming every floor is defeated and every run clears. Acquisition results are repeat farming from zero pity, not combat win estimates; Hogger is repeat acquisition, since the first clear guarantees him. XP and training calculations call real Progression functions.
- tests.txt: scripts/test.sh, 110 passed, 0 failed.

Reproduce from repository root:
bash scripts/lua.sh _scratch/critique-progression/sim.lua 30 100
bash scripts/lua.sh _scratch/critique-progression/teams.lua 30 100 alternatives
bash scripts/lua.sh _scratch/critique-progression/teams.lua 15 80 pairs
bash scripts/lua.sh _scratch/critique-progression/journey.lua 15 80
bash scripts/lua.sh _scratch/critique-progression/economy.lua

The bot is greedy, not a human player: no long-term active planning or targeted attack selection; its move-window-to-path-length approximation is inherited unchanged. Win rates are small-sample estimates, and turns are not wall-clock time. In particular, Elwynn measurements disable the guided tutorial; sequential campaigns retain live progression after each run.
