# Puzzles & Peons: second first-hour playtest (emulator, Murloc Tide)

Method: fresh save, headless Edge, real clicks and drags only. A weak planner chose moves and drank supplies by fixed rules, so supply
timing is the bot's. I never trained. Seven runs, 103 moves: about 45 minutes at a human pace. Tested build: the addon code of
`bea3008` (later commits touch docs only; the uncommitted copy edits in the tree are not mine). Diary: `_scratch/playtest2/DIARY.md`.
Zero Lua errors.

## Diary
- **Starter and reveal.** Clear. Murloc Tide; the confirm warns the choice is permanent.
- **Tutorial (run 1).** The arrow drag gave 3 combos, but both hits read RESIST on the Fire kobold while the Frost-weak wolf stood untouched. Hints 2, 3 and READY all showed. Hogger took me to 281/650. Won in 19 turns.
- **Home.** "Next: 375 gold to spend" sent me to Supplies for a potion and an elixir.
- **Westfall at Lv 5 (run 2), no helper.** The Watchman's 3-combo shield ate two one-combo moves on floor 4. Thresh 625, telegraphed, killed me on turn 16. The tip named the hit and Frost Oil.
- **Run 3** with Hogger as helper: won in 14, unlocking the Deadmines and contracts.
- **Deadmines at Lv 9 (run 4)** despite "Too low". VanCleef's plate read "Needs 4 combos / you have 2" under my finger. Won first try in 21 turns, lowest 640/1,720.
- **Evolve.** "Next: Murloc Tidehunter can evolve!" plus a Team badge; one click landed on it.
- **Run 5**, Elwynn in 6 turns: Swift, contract complete. A `/reload` kept everything.
- **Run 6**, Westfall with murlocs only: exactly 10 turns, Swift and Restricted both paid. Foe Reaper's plate read "Absorbs Fire".
- **Run 7**, Deadmines without the Forager: VanCleef's shield ate four moves. Lost on turn 17.

## Previous top problems
1. **VanCleef hides his rule: yes.** Live plate during and after the drag (`run4-shield-mid-drag.png`); the defeat tip says "4 of your moves did nothing. Go for 4 small matches; the banner counts them" (`59-deadmines-defeat-comboshield-full.png`). The earlier lesson happened in run 2: the Watchman's shield was live for two turns and my one-combo moves did nothing, where the one-time hint was spent (no screenshot; a diagnostic confirms it shows). Rhahk'Zor died before casting both times.
2. **No gold sink, level swings hard: partly.** Supplies are a real sink with real decisions, and the evolve took 600. But Lv 9 plus Hogger and two supplies cleared the Deadmines first try, and I ended with 1,830 gold unspent.
3. **One-move tutorial: yes.** Three hints over three moves, a hit lands on move 2, floor 2 no longer spikes. See new problem 1.
4. **No goal after the last dungeon: yes.** The Next line changed eight times and was right each time; the badge and click-through worked.
5. **Contracts and medals weak: partly.** Missed medals are spelled out with the reason ("you brought Hogger"), both Westfall medals were earned on purpose, and the picker warned "Also drops in Westfall (20%)" before my contract creature dropped mid-run and paid only a skill level. Restricted's first payout (Elwynn, "No Fire creatures") was accidental.
6. **Punishing defeat copy: yes** (`24-defeat-full.png`).
7. **Minor: yes.**

## New problems
1. **The hint panel hides the bottom orb row while you plan a free move.** Hints 2-4 and the READY hint sit over row 5 (`12-after-move2-hint3.png`, `13-after-move3.png`). "Match Heal orbs" is asked with a sixth of the board unknown. Fix: shift the board down under the panel, or put the hint in the empty space under the intent lines.
2. **The first scripted move teaches RESIST to a Frost team.** "RESIST 54, RESIST 59" on the Fire kobold is a Murloc player's first feedback (`11-after-move1.png`). Fix: default the tutorial target to the enemy weak to the leader's colour, or pick the tutorial pair per starter.
3. **An out-of-stock slot blocks Bring with no visible cause.** After the elixir ran out, Frost Oil's Bring stayed grey and slot 2 read "None left: buy one"; the reason was only in a disabled tooltip and the note truncated to "Buy anot..." (`28-supplies-potion-frostoil.png`). I ran with one supply. Fix: Bring replaces an empty slot automatically; label it "Empty: click to free".
4. **Burst skips Rhahk'Zor's lesson, and the level label is a weak guide.** Rhahk'Zor died on turn 1 in both visits, so the mid-boss never showed his shield. "Too low: train your team" preceded a first-try clear at Lv 9, while Lv 15 lost to VanCleef on combos. Fix: give Rhahk'Zor his shield from turn 1; word the Deadmines warning around combos, not level.
5. **Recruits are anonymous on results.** Hogger, Rhahk'Zor and VanCleef all read "New recruit" (`39-deadmines-victory-full.png`); the contract label wraps into the Lv badge (`51-elwynn-swift-full.png`). Fix: name under the icon, stars for bosses.
6. **Nice to have.** When a packed potion would have survived the fatal hit (run 2: 617 HP, Thresh 625), say so in the tip, and name the shield skill the player owns (Thick Hide).

## Best moments
- "Needs 4 combos / you have 2" under the drag, Cutthroat 490 above it, 5.8 s on the clock (`run4-shield-mid-drag.png`).
- The run 7 defeat tip: it counted my wasted moves and told me what to buy.
- Hogger into slot 5, then MVP of the Westfall clear.
- Run 6 landing on exactly 10 turns for two medals at once.

## Screenshots (`C:\Users\itech\.t3\projects\puzzles-peons\_scratch\playtest2\shots\`)
`12-after-move2-hint3.png`, `11-after-move1.png`, `28-supplies-potion-frostoil.png`, `run4-shield-mid-drag.png`, `59-deadmines-defeat-comboshield-full.png`, `39-deadmines-victory-full.png`.
