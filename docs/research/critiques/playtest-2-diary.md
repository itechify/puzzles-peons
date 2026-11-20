# Playtest 2 diary (Murloc Tide, fresh save, emulator, 2026-11-19)

Written before reading `_scratch/playtest/REPORT.md`. Every action was a real click or drag on the emulated UI;
Lua was used only to read state and to find click targets. Moves came from a deliberately weak planner
(60 random short paths, second-best pick one turn in four). Zero Lua errors across the whole session.

## Timeline

1. **Starter screen** (01). Three crews with model placeholder, leader skill, active and four icons. Picked Murloc Tide.
   Confirm dialog warns "You can't swap squads later". Reveal (04) shows four Lv 1 murlocs and a one-line explanation of
   the leader slot and the helper slot. Clear, no questions left.
2. **Home, fresh** (05). "Next: Clear Elwynn Forest to unlock Westfall." Supplies button with two empty slots and 0 gold.
   I opened Supplies out of curiosity (06): five items, prices, "Bring up to 2", all Buy buttons greyed. Fine.
3. **Elwynn run 1, tutorial** (07-13). Arrow + glowing orb, hint 1 under the board. Move 1 made 3 combos; both hits landed on the
   Fire kobold as RESIST 54 / RESIST 59 while the Frost-weak wolf was untouched (11). Hint 2 appeared, then the wolf bit for 63 and
   hint 3 ("match Heal orbs") showed with the wolf kept at 1 HP (12). Hint 4 (READY card) showed when the Forager's skill came up.
   The hint panel sits over the bottom orb row for hints 2-4 (12, 13).
4. **Elwynn floors 2-4.** Used actives when ready. Hogger: Gnoll Swipe 82, took a 369 hit at turn 15 (281/650 lowest), healed with
   Forage. Won in 19 turns. Results (14): +250 gold, +340 XP, all Lv 5, Cleared +50 and Restricted +75 (I never knew what Restricted
   asked for), "Swift: 10 turns or fewer (you took 19)", two recruits shown only as "New recruit" (Hogger and a bear; names in tooltip).
5. **Home after run 1** (17). "Next: 375 gold to spend: buy Supplies for your next run or train your team." The Helper hint bar appeared.
   Team (18): Train 95 for Lv 5->6, Evolve needs level 12 + Foe Reaper Core + 600 gold. Armed the helper slot ("Pick below") but my
   click on Hogger missed; I went on without a helper (a plausible player slip).
6. **Supplies**: bought Minor Healing Potion (60) and Elixir of the Mongoose (90), pressed Bring on both (20). Start tooltip lists what I bring.
   Westfall card tooltip (22): "Recommended level 7. Your team averages level 5. A little low: expect a hard boss." plus full drop list and medal rules.
7. **Westfall run 2** (Lv 5, no helper). Floors 1-3 smooth. Floor 4: the Watchman telegraphed "Smoke Bomb: immune below 3 combos", cast it
   (turn 8 to 9), and sat at 196 HP through two one-combo moves (run2.log T9-T11) before falling. No screenshot of the shield; this is
   where the one-time combo-shield hint was spent.
   Foe Reaper (run2-floor5): countdown 1 on arrival, "Harvest: 2x 250". I drank the elixir at once, took 500, healed to 617, then Thresh 625
   killed the team on turn 16. I still had the potion. Defeat screen (24): tip names Thresh, 68% of HP, suggests full HP, a shield skill or
   Frost Oil. Supplies line: "Minor Healing Potion is back in your bag." Half XP, camp XP to Hogger and the bear.
8. **Home after defeat** (25): "Next: Clear Westfall to unlock The Deadmines." Team: put Hogger in slot 5 (26); "Hogger joined in the Helper slot",
   HP 1,370, "Works best with: Gnolls, Beasts". Shop (28): bought Frost Oil, but Bring stayed grey because slot 2 still held the used-up
   Elixir ("None left: buy one"). Note at the bottom was truncated ("Buy anot..."). Started Westfall with only the potion.
9. **Westfall run 3** (Lv 6 + Hogger Lv 2). Won in 14 turns, lowest 870/1,370, Hogger MVP. Results (30): +505 gold, Lv 9, medals
   "Restricted: One family only (you brought Hogger)", "Swift ... you took 14", Fire Elemental recruit, Deadmines unlocked, Foe Reaper Core.
10. **Contracts** (33): picker lists 27 creatures with "Also drops in ..." lines; one click set Kobold Miner, no confirm. Shop: slot tooltip
    explains "click to free the slot"; clicked it, packed Frost Oil (36). Team: evolve not ready (Lv 9). Deadmines tooltip: "Too low: train
    your team or replay an earlier dungeon first." Started it anyway with 800 gold in the bank.
11. **Deadmines run 4** (Lv 9). Rhahk'Zor died on his first turn (Savage Rend + Frost Shock) before his shield came up. VanCleef: live plate
    "Needs 4 combos / you have 2" during the drag (run4-shield-mid-drag), Cutthroat 490, poison. Used the potion at 678/1,720 (banner covers the
    intent line for a moment), Frost Oil at 640 when Blade Flurry was due. Won in 21 turns, lowest 640. Results (39): +890 gold, Lv 13,
    contract 2/3 (tooltip: 1 for the victory and 1 for new medals), three recruits incl. Rhahk'Zor and VanCleef, "Restricted: No healers (you
    brought Murloc Forager)".
12. **Evolve** (41-46): "Next: Murloc Tidehunter can evolve!" and a "!" badge on Team. Click Next -> Team with it selected, Evolve -> confirm
    dialog states the cost -> Murloc Tidecaller, leader skill x2 / x3. Settings (47) are plain and complete.
13. **Elwynn run 5** for Swift with the evolved team: 6 turns, Swift +75, contract complete, Kobold Miner joined (51). Supplies shop showed
    both slots red "None left: buy one" (49); rebuying filled them again. `/reload` round trip kept gold 1,305, 13 creatures, the potion.

14. **Westfall run 6, Lv 13-15 murlocs only, no helper** (after a reviewer pointed out the hour was not full and medals were untried).
    Second contract: Defias Bandit (the picker warned "Also drops in Westfall (20%)"; it dropped during this very run, so the contract
    paid only "Skill Lv 1", exactly as warned). Foe Reaper's live plate read "Absorbs Fire" with a red "x0.5" marker (run6-shield-mid-drag).
    Won in exactly 10 turns: Swift +150 and Restricted +150.
15. **Deadmines run 7, no healer** (Forager out, Hogger back as helper, potion + Frost Oil). Floors 1-5 fine; Gilnid took me to 1,003.
    VanCleef: the weak planner managed 1-2 combos a move, the plate stayed "Needs 4 combos / you have 0-2", Cutthroat 490 twice.
    Potion used at 383, Frost Oil earlier at Gilnid. Lost on turn 17. Defeat tip: "shield stops every move with fewer than 4 combos: 4 of
    your moves did nothing. Go for 4 small matches in one move; the banner on its portrait counts them. A Swiftness Potion gives you
    more time." Medals line: "Restricted: No healers (your team qualifies)".
16. **Diagnostic, not play** (`diag_hint.mjs`): the one-time combo-shield hint text never appeared in any of my text dumps although its
    flag was set. With the flag cleared and a shield forced on a floor-1 enemy, the hint shows and stays through a move, so the code works;
    the flag was most likely spent in run 2 when the Watchman's Smoke Bomb was up for two turns, where I captured no text. The throwaway run
    was abandoned through Settings ("You keep half the XP and gold earned so far", then "No XP or gold: you left on floor 1").

## Corrections after review
- Restricted paid once in the first five runs (Elwynn run 1, rule "No Fire creatures", met by accident). Westfall and Deadmines listed it as
  missed with the reason. Run 6 earned it deliberately.
- Rhahk'Zor's intent line read "Slash: 280 dmg"; only the Watchman telegraphed "immune below 3 combos".
- The unused potion in run 2 was my script's rule (drink below 40% HP), not a player's choice; the intent line showed Thresh 625 (red styling
  for lethal intents was seen in run 4, `run4-shield-after.png`).
- Tested build: the addon code of commit bea3008 (page loaded 22:55; later commits touch docs only). Uncommitted copy edits in the tree are not mine.

## Numbers

| Run | Dungeon | Team | Turns | Result | Lowest HP | Gold after |
|---|---|---|---|---|---|---|
| 1 | Elwynn | Lv 1, no helper | 19 | win | 281/650 | 375 |
| 2 | Westfall | Lv 5, no helper, potion+elixir | 16 | loss at the boss (Thresh 625) | 0 | 275 |
| 3 | Westfall | Lv 6 + Hogger, potion | 14 | win | 870/1,370 | 800 |
| 4 | Deadmines | Lv 9 + Hogger, potion+oil | 21 | win (first try) | 640/1,720 | 1,840 |
| 5 | Elwynn | Lv 13 evolved | 6 | win, Swift | 2,469/2,536 | 1,305 (after evolve) |
| 6 | Westfall | Lv 13 murlocs only, potion+swiftness | 10 | win, Swift + Restricted | 1,369/1,869 | 1,810 |
| 7 | Deadmines | Lv 15 no healer + Hogger, potion+oil | 17 | loss at VanCleef (combo shield) | 0 | 1,830 |

Moves: 19 + 16 + 14 + 21 + 6 + 10 + 17 = 103. At a human pace of about 20 s per move (think, 6 s drag, 2.5 s presentation) that is
about 35 minutes of board time, plus roughly 1.5 minutes per run of results and menus, so about 45 minutes in all. The bot itself took
about 25 minutes of wall clock.
