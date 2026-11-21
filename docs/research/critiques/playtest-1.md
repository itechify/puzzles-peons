# Puzzles & Peons: first-hour playtest (emulator, Peon Work Crew)

Method: real clicks and drags in headless Edge, with Lua used only to read state. A planner bot chose the moves: 60 candidate paths, then 300 for the last run. `world.lua` was NOT used for levelling, and I never trained, so the curve is XP-only. Moves cost ~4 s, plus ~2.5 s of presentation and ~30 s of menus per run.

## Player diary
- **0:00-0:40, starter.** The screen is clear and pretty. "Leader skill: Peon ATK x1.5 / x2.5 / x3.5 at 3/4/5 attributes" is jargon before the player knows what a leader is. Confirm dialog, "Peon Work Crew!" recruit card, "To the dungeons!".
- **0:40-1:30, tutorial floor.** A glowing orb and an arrow ask for one drag. It produces 3 cascading combos and both enemies die. **First fun is at ~1 min**, and it is a good one.
- **Floor 2.** It spikes: enemies go 85 HP -> 272 HP and their hits 20 -> 65 damage. Floors 3 and 4 are fine.
- **Hogger (3,800 HP) at Lv 1.** 11 turns, with the team dropping to 281/730 HP. This is tense and winnable, and the READY actives matter.
- **Run 1 results (~3.5 min).** Lv 1 -> 5, three recruits, Westfall unlocked.
- **Team screen.** The Helper slot is empty and Hogger sits in the collection. The player has to work out that Hogger goes in the Helper slot.
- **Westfall (rec. Lv 7, team Lv 5).** Floors 1-4 last 2-3 turns each and cost almost no HP. The boss, Foe Reaper, kills me at 882 -> 257 HP on a telegraphed 625 hit. The defeat screen explains the cause and gives a tip.
- **Westfall win, run 3 (~8 min).** Deadmines and contracts unlock.
- **Contract picker.** 27 creatures, all "3 victories". I took Black Whelp.
- **Deadmines at Lv 9.** I died on floor 3 with 137 HP left and 40 gold. I replayed Westfall twice (Lv 9 -> 11 -> 14).
- **VanCleef.** The weak bot lost 3 times: at Lv 11, 12 and 14. The stronger bot beat him in 11 turns at Lv 14 -> 18.
- **Totals.** 10 runs, 152 moves, **~20 min** to the first Deadmines clear with the stronger bot. A weak planner went 0 for 4 in Deadmines.
- **Last beat.** All three medals paid out (+650 gold), I got the trophy, and Evolve worked. Gold finished at 3,345, unspent.

## Problems (priority order)
1. **The VanCleef wall hides its rule.**
   - Evidence: `_scratch/playtest/28-vancleef-fight.png`. Boss HP stays 4600/4600 and the portrait says "BLOCKED". The only cue is a ~10 px chip, "4+ combo 1", and it overlaps the intent line and the "2 Combos" floating text. The tooltip explains it ("Immune below 4 combos") but you have to hover.
   - Three defeat tips (Blade Flurry took 30%/37% of HP; "worn down a little at a time") never mention the shield. Damage dealt to him was 0 for several turns.
   - Fix: make the shield a banner on the boss, "Need 4 combos this turn (you have 2)", with a live count. When a boss has taken 0 damage for 2 or more turns, make the defeat tip say so. Show the shield on the earlier boss that teaches it, so VanCleef isn't the first time. I didn't observe where the `comboShield` hint fired; the flag was set, but I never saw the banner.
2. **Level is the only difficulty lever, and it swings hard.**
   - Evidence: Lv 9 died on Deadmines floor 3 (137 HP left, run log; results text only); Lv 11 reached floor 6 (results text only). Westfall floors 1-4 at Lv 5 are trivial.
   - XP per run is large: Lv 5 -> 18 in 10 runs, with the cap at 20-25. Training is +20 HP / +7 ATK for 200-290 gold, about 3%, so gold has no sink (3,345 unspent).
   - Fix: add a gold sink (skill-ups, an evolve stone, a catch-up shop) and slow late XP.
3. **The tutorial is one move long.**
   - Hints 2 and 3 ("each creature attacks when its colour is matched", "watch the countdown, match Heal") sit in `Content/Dungeons.lua` but never show. Move 1 clears floor 1, so `refreshTutorial` hides the hints on floor 2 (`07-first-move-done.png`).
   - That screenshot also shows the "Several enemies" banner covering both enemy portraits, and the floating "Recruit!" text colliding with the name.
   - Floor 2 is a 3x HP and damage jump.
   - Fix: make the scripted floor 2 moves, or split the scripted floor into 2-3 turns and let the enemy hit once so the countdown is taught. Move the hint banner off the portraits.
4. **After the last dungeon there is no goal.**
   - Evidence: `34-home-endgame.png`. All three dungeons show "Replay" and the footer still says "Pick a dungeon to start a run". Evolve is ready and 3,345 gold sits unspent, and nothing says so.
   - Fix: surface "Orc Peon can evolve!" with a badge on Team. Add a next-goal line (endless, harder tier, or "collect all 27").
5. **The contract and medals are weakly motivating.**
   - Medal icons are unexplained until hover. "No Fire" and "No healers" were trivially met by my team (all 3 Deadmines medals paid on the first clear).
   - My contract creature dropped as a normal drop during the run, so completion paid only "Skill Lv 1" (`33-results-deadmines-win.png`).
   - Fix: hint the unearned medal on the results screen ("Swift: 10 turns, you took 22"), and have the picker mark creatures that already drop in the dungeon you will play.
6. **The defeat copy punishes.**
   - "Lost with the run: Riverpaw Brute, Defias Bandit. Recruits only join you when you win" (`18-results-westfall.png`).
   - The "worn down a little at a time" tip contradicts a 420-840 damage one-turn death.
   - Fix: pick the tip by cause of death.
7. **Minor.**
   - A helper whose skill "Affects: Hogger" only feels dead.
   - After evolving, the leader slot reads "Pick below" under a filled portrait (`37-evolved.png`).
   - The "Human Peasant / Gnome Tinker / Forsaken Gravedigger" peon crew is charming, not off-tone.

## Moments to protect
1. The first scripted drag: 3 cascading combos, damage numbers rising off the cards (`06-first-move-mid.png`, `05-battle-start.png`).
2. Hogger at Lv 1: 3,800 HP, 281 HP left, win, then "Lv 5" and "New recruit" (`12-results-1.png`).
3. The victory results stack: MVP, Camp XP, contract bar, recruits, medals, trophy (`33-results-deadmines-win.png`), and the evolve payoff after VanCleef (`37-evolved.png`).

## Screenshots (all under `C:\Users\itech\.t3\projects\puzzles-peons\_scratch\playtest\`)
05-battle-start, 06-first-move-mid, 07-first-move-done, 12-results-1, 18-results-westfall, 21-contract-picker, 28-vancleef-fight, 33-results-deadmines-win, 34-home-endgame, 37-evolved.
