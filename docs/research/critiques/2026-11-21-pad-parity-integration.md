# Integrated review of feat/pad-parity (b6ccadb)

Reviewer pass over the ~20 features merged since `main`, played together in the emulator. Nothing under
`PuzzlesPeons/`, `docs/` or `tools/` was edited; every script and screenshot is under `_scratch/`.

Screenshot paths below are relative to `_scratch/review/out/` in this worktree
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-95ae9186-bade86ed98ae2927\_scratch\review\out\`).

## How it was tested

- **Gates on the merged head:** `scripts/test.sh` 486 passed; `tools/qa/scenarios.mjs` 34 scenarios, exit 0;
  `node --test tools/emulator/test/` exit 0; `oldsaves.mjs` exit 0; `selfcheck_coverage.mjs` exit 0;
  **`textfit.mjs` exit 1 (6 strings cut off, finding 8)**. All 27 screenshot sets ran with no Lua error
  (`_scratch/out/review/`, logs in `_scratch/gates/`).
- **Fresh save, played by real clicks and drags** (`_scratch/review/play_fresh.mjs`, UI scale 1.0): starter pick,
  the tutorial run shot move by move, every nav screen, then Elwynn, Westfall and the Deadmines (each won first
  try) and 14 Shadowfang attempts, all lost, with continues bought while Candles lasted. 248 screenshots in `fresh/`.
  Limits of that bot: it never evolved its leader, never filled slot 5, and its Train clicks did not register, so the
  Shadowfang losses say little about balance (Home did tell it to evolve, see `sheet-fresh-shadowfang.png`).
- **Late save** (`_scratch/review/late.mjs <section>`, profile set up by Lua, then real input): every base creature
  owned at its cap, materials, trophies, 80 Candles. Sections: all screens, evolve, plus points, draws, shop, Book,
  guild helpers (`late-screens/`); both limit breaks, Train above the cap, the branch picker and the Book after a
  branch (`late-screens3/`; `late-screens2/` is an earlier pass whose clicks missed); Heroic Westfall, Deadmines and
  Shadowfang with contract-only actives and a borrowed helper, a continue with a `/reload` while downed
  (`late-westfall/`, `late-deadmines/`, `late-shadowfang/`, `late-shadowfang2/`); the Proving Grounds twice
  (`late-proving/`); the Restricted-medal repro (`late-kindle/`); the shop while the continue offer is up
  (`late-downspend/`); the Candle toast (`late-toast/`); a hint against a preemptive label (`late-hintlap/`).
- **Scale 0.64** (1920x1080): screens, Heroic Westfall and the stacked board again (`late-*-064/`). Seven screens
  were compared by eye with 1.0: shop, Upgrades, Results, a battle, the contract picker, guild helpers, the stacked board.
- **Forced states** are marked "forced" below: Lua set HP, cooldowns or a board that natural play reaches rarely.
- **Pure-core repros:** `bash scripts/lua.sh _scratch/review/core_repro.lua` (also `q1.lua`, `q2.lua`, `q3.lua`).
- **Not tested:** the real client, sound, the WoW-side Candle sources (`UI/Earn.lua` events), two live linked
  clients for guild helpers (records were injected as addon messages), Blackfathom and Gnomeregan Heroic play,
  Gnomeregan at all, and a fresh save past Shadowfang.

No Lua error appeared in any of about 30 runs, on any screen, at either scale.

## Findings, most important first

### 1. A temporary attribute change decides the Restricted medal (bug-high)
- **Where:** Results, medals. `Core/Progression.lua`, `RESTRICTIONS` and `OFFENDERS` (`noFire`, `noShadow`,
  `noFrost`) read `m.attr` from the run's team, which Kindle the Ranks (#29) and Shadow Shift (#16) overwrite.
- **Repro:** Blackfathom with Twilight Flamecaller leading Murloc Tidehunter and Murloc Oracle (both Frost). Home says
  "Your team does not qualify: Murloc Tidehunter and Murloc Oracle". Use Kindle the Ranks on the last floor and win
  within 2 moves: the Restricted medal (400 gold, 1 Candle, contract progress) is paid. The reverse also holds: an
  enemy attribute change still running on a winning move would take the medal away from a team that qualifies.
- **Shots:** `late-kindle/k01-home-restricted-verdict.png`, `late-kindle/k05-results.png`. Core: `core_repro.lua`, case 1.
- **Fix:** judge `m.attributeChange and m.attributeChange.original or m.attr`, the rule `Run.teamTotals` already
  uses for HP. Add a test that wins with a change running, in both directions.

### 2. A continue raises the Proving Grounds rank (bug-high)
- **Where:** Results, score. `Core/Ranked.lua` (`Ranked.parts`), called from `Game.lua` `finishRun` with `run.hp`.
- **Repro (core, like for like):** the same run reaching the last floor at 1 HP scores Rank B, 1,223 points (HP part 63)
  when it wins as it is, and Rank A, 1,520 (HP part 400, +300 gold) when the team is felled, pays 2 Candles and wins.
  The continue refills HP and "HP left" is read after it. `core_repro.lua`, case 2.
- **In the UI:** a run that sat at 0 HP on the last floor was scored 400 of 400 for HP left and paid Rank S with
  "Continued once" on the same screen (forced: HP set to 1 before the lethal move). The earlier clean run on that save
  was an A; its gap to S is speed, so the two UI runs are not a like-for-like pair.
- **Shots:** `late-proving/p21-continue-offer.png`, `late-proving/p31-results.png`.
- **Fix:** Swift already refuses continued runs. Do the same here: a continued run scores 0 for HP left (and the
  parts line says why), or keeps the rank but pays no first-time rank reward.

### 3. Skill Drain, Scramble and Shadow Shift land almost unannounced (design, with one overlay bug)
- **Where:** Battle, Heroic Deadmines and Shadowfang. `UI/Screens/Battle/Hints.lua` (`hintTop`), `Battle/Team.lua`.
- **Overlay bug, natural case:** a save that has seen every older hint opens Heroic Westfall floor 4. The new one-time
  Poison hint is placed in the band over the models while the Watchman's "Ambush!" and "Damage Void" labels are still
  playing there, and covers them. The lock hint and the other Heroic preemptives share that band on a first visit.
  (The Deadmines shots show the same overlap with the combo-shield and Blight hints; those are forced, since that
  profile had not seen hints a real player would have by then.)
- **Thin feedback, any save:** after Skill Drain the cards read 7 on a skill whose tooltip says "Cooldown 6. Skill
  ready in 7 turn(s)." with no word about a delay. After Scramble the only cue is "Lead 2" under the new leader, and
  max HP drops (2,891 to 2,612) without a line. After Shadow Shift five card borders turn purple and the tooltip of
  the Holy Jewelcrafter still says "Holy / Frost".
- **Shots:** `late-hintlap/i-18-crop-hint-over-void-label.png` (frames in `late-hintlap/sheet.png`),
  `late-deadmines/d20-crop-hint-over-callout.png`, `late-deadmines/d21-delayed-card-tooltip.png`,
  `late-deadmines/d30-gilnid-scramble.png`, `late-deadmines/d31-swapped-leader-tooltip.png`,
  `late-shadowfang/s21-shifted-card-tooltip.png`.
- **Fix:** hold a one-time hint until the floor's preemptive labels have played. Give the cards a chip or tooltip line
  for each state: "Delayed +2 (Skill Drain)", "Attacks as Shadow, 1 turn", "Leading for 2 turns (Scramble)".

### 4. Row and column skills are spent for nothing on flooded cells (design)
- **Where:** Battle. `Core/Skills.lua` (`canUse`, `makeRow`/`makeCol`), `Core/Board.lua` (`makeLine`).
- **Repro:** Heroic Deadmines, after the Overseer's cave-in (top row and left column buried), press Tide Pillar ("Make
  the left column all Frost orbs"). All five orbs sit under rubble, nothing matches, cooldown 6 is gone. The skill's
  column is exactly the cave-in's column. Gem Seam and Candle Line make the bottom row, which is exactly the row
  Rising Water floods in Blackfathom. `canUse` returns true and the tooltip says nothing.
- **Shots:** `late-deadmines/d13-f2-tide-pillar-under-rubble-tooltip.png`, `late-deadmines/d13-f2-tide-pillar-under-rubble-after.png`. Core: case 4.
- **Fix:** either refuse with a reason while the whole line is flooded (as the haste-only skill is refused), or let a
  made line dry the cells it lands on, which also gives these recruits a job in the two water dungeons.

### 5. Rubble and water do not recede on a move that clears a floor (design)
- **Where:** `Core/Game.lua` `submitMove` (`tickBoard` runs only while an enemy lives). This is on purpose: the
  comment on `Combat.tickBoard` says "a move that clears the floor stops the clock". But team debuffs do tick on the
  same move (DESIGN, "Enemy actions on the team": "including floor-clearing moves"), so the two clocks disagree.
- **Repro:** Heroic Deadmines with a team that clears most floors in one or two moves. A 2-turn cave-in cast on floor 2
  at turn 5 was still on the board on floor 3 (count 2, under Rhahk'Zor's 4-combo shield and Skill Drain) and on
  floor 5 (count 1). Core: after a clearing move the rubble stays at 2 turns while Weaken goes from 2 to 1.
- **Shots:** `late-deadmines/d20-rhahkzor-skill-drain.png`, `late-deadmines/d30-gilnid-scramble.png`. Core: `q3.lua`.
- **Fix:** tick floods on clearing moves too (keep fuses frozen, which favours the player), or clear a flood when the
  floor that made it ends. A strong team is the one this punishes, since it never spends a turn waiting.

### 6. Candles never appear on the Results screen (design)
- **Where:** Results. DESIGN lists it under "Not built"; `rewards.currency` already carries the numbers.
- **Repro:** win the first run. The title bar goes from 0 to 6 with nothing in the window saying why. The only notice
  is a toast outside the window ("+3 Candles, From 2 rewards") that is gone within 4 seconds.
- **Shots:** `fresh/b-elwynn1-results.png`, `late-toast/t11-results-early-whole-screen.png`, `late-toast/t12-results-4s-whole-screen.png`.
- **Fix:** one Results line beside gold and XP, "+6 Candles: first clear 3, Cleared medal 1, first win today 2". It is
  the premium reward of the run and the screen that lists every other reward leaves it out.

### 7. Plus points cost far more than the game can pay (design)
- **Where:** Team, Upgrades. `Core/Progression.lua` (`plusCost`), `Game.rollMaterial`.
- **Numbers:** 99 points in one stat cost 53,460 gold and 99 matching essences; one creature's three stats cost
  160,380 gold and 297 essences. A repeat win rolls about 1.2 essences across five colours, so about 0.24 of the
  colour needed: roughly 410 wins for one stat, or 198 Candles through the shop (the meter pays at most 100 a week).
  A point gives +10 HP, +5 ATK or +3 RCV. Limit break by comparison is 15 essences in all.
- **Shot:** `late-screens/t10-upgrades-plus-points.png`. Core: case 6.
- **Fix:** cap at about 30 per stat, or take any colour, or pay gold only past the first few points. Also note that a
  guild helper is lent at its rarity cap without upgrades (a level 30, +297 leader goes out as level 20 with base
  stats, `q3.lua`), so the investment never reaches guildmates.

### 8. The shop's material rows are cut off, and the text-fit gate fails (bug-low)
- **Where:** Recruit, Shop tab. `UI/Data/Shop.lua` or `Content/Shop.lua` detail line, from commit b6ccadb.
- **Repro:** open Recruit, Shop. Every material row reads "You have 0. Evolves and upgrades Fire cr...".
  `node tools/qa/textfit.mjs` exits 1: the five rows need 252 to 275 px of a 220 px box (6 strings).
- **Shots:** `fresh/a04-new-recruit-shop.png`, `late-screens-064/r06-shop.png`.
- **Fix:** "You have 0. For Fire creatures." and move "evolution, limit break, plus points" to the row tooltip.

### 9. One item goes by four names and has no inventory (bug-low)
- **Where:** Shop ("Evolution materials", "Cinder Shard"), Upgrades panel ("5 essences + 1,000 gold", "Essences drop
  on return trips"), its confirm ("Wildheart Seed x5"), Results ("Trophy: Grave Dust", `Results/Screen.lua:749`
  labels every item a trophy).
- **Repro:** win a repeat run that drops a material, then open Upgrades on any creature.
- **Shots:** `late-proving/p12-results.png`, `late-toast/t12-results-4s-whole-screen.png`, `late-screens/t10-upgrades-plus-points.png`.
- **Fix:** pick one word (the shop's "material" plus the item's name), label Results lines "Material:", and show the
  five counts somewhere a player can find them (Team header or the balance tooltip). Today a count is visible only on
  the Shop row or in the Upgrades panel of a creature of that colour.

### 10. The Creature Book cannot be completed (bug-low)
- **Where:** Book. `Core/Book.lua` counts, `Core/Profile.lua` `recruit` (a duplicate of an evolved line is a skill level).
- **Repro:** evolve the Timber Wolf into Winter Wolf. A second Timber Wolf becomes a skill level, so Elder Wolf can
  never be owned. Same for Kobold Miner and Water Elemental: 3 of the 96 entries are out of reach on any save.
  The other branch's page says "Recruit it to see its stats, skills and story", which is also what every
  not-yet-evolved form says, although no evolved form can be recruited and the Team picker shows those skills freely.
- **Shots:** `late-screens3/u11-branch-picker.png`, `late-screens3/u20-book-timber_wolf_ascended.png` (Elder Wolf after
  Winter Wolf was chosen), `late-screens2/u20-book-murloc_tidecaller.png`. Core: `q2.lua`.
- **Fix:** count a branch pair as one entry once either form is owned, show the other as "branch not taken", and
  say "Evolve Timber Wolf to see this" on evolved forms.

### 11. Evolved forms have no skill names, and two creatures share a name (polish)
- **Where:** `Content/Evolutions.lua` generated skills. Team, Book, guild helpers panel.
- **Repro:** 36 of the 42 evolved forms have a leader skill named after the creature and 25 an active too: "Black
  Drake. Active: Black Drake. Leader skill: Black Drake." The helpers panel reads "Winter Wolf, Leader skill: Winter
  Wolf". The evolved Harvest Golem is named Harvest Reaper, and so is the unrelated contract-only recruit.
- **Shots:** `late-screens2/u20-book-black_whelp_ascended.png`, `late-screens2/u20-book-harvest_golem_ascended.png`,
  `late-screens2/u20-book-harvest_reaper.png`, `late-screens/g03-helpers-panel.png`. Core: `q1.lua`, `q2.lua`.
- **Fix:** name the skills (the six branch forms and five bosses already have real ones), rename one Harvest Reaper,
  and add a content test for duplicate creature names.

### 12. Text left over from before the new evolutions (bug-low)
- **Where:** `UI/Screens/Team.lua:372`, `UI/Data/Supplies.lua:239`, `README.md`.
- **Repro:** select any creature with no evolution (every evolved form, every contract-only recruit) and hover Evolve:
  "Starter leaders and Wolf Master Nandos evolve at level 12 with a boss trophy." 39 forms now evolve, most with a
  material. README says "Four dungeons" and does not mention the Book, the Proving Grounds, guild helpers, material
  evolutions or upgrades.
- **Shot:** `late-screens/t06-evolved-form-evolve-tooltip.png`.
- **Fix:** "This creature has no further form." in both places; bring the README list up to date.

### 13. The recruit draw is the weakest thing Candles buy (design)
- **Where:** Recruit, Draw tab. `Core/Draws.lua`.
- **Why:** the pool is 25 creatures that all drop from enemies and can all be taken by contract in 3 wins with no luck.
  By design it leaves out the contract-only recruits (DESIGN, "The pool"; the screen says "25 creatures"), so it holds
  nothing exclusive. A draw costs about an hour of questing. Once a
  creature's skill is full a copy pays 100 or 150 gold, where the same 5 Candles buy two and a half materials.
  Day one, the screen names every boss up to Thermaplugg while the Book still shows them as "???".
- **Shots:** `fresh/a04-new-recruit-draw.png`, `late-screens/r03-reveal-done.png`.
- **Fix:** give the draw something of its own (a small share of the pool for contract-only recruits, or a material
  in place of gold for a full-skill copy), or drop its price to 3.

### 14. The Proving Grounds has no reason to be replayed (design)
- **Where:** Home card, Results. `Content/Dungeons.lua` `proving_grounds`.
- **Why:** all four rank rewards together are 1,125 gold, once; one Heroic Gnomeregan win pays 1,095. No Candles, no
  shared guild best. A level 20 team got Rank A at 1,693 on its first try, 7 points under S. The card and its tooltip
  never state the thresholds or the weight of each part. The background is Elwynn's, for a Stormwind yard of
  Shadowfang enemies.
- **Shots:** `late-screens/h04-proving-card-tooltip.png`, `late-proving/p12-results.png`.
- **Fix:** tune the thresholds from the sim, show "S from 1,700" on the card, and pay a Candle for a new personal best
  each week so the score keeps a purpose.

### 15. A continue removes the team's own Kindle the Ranks (bug-low)
- **Where:** `Core/Game.lua` `continueRun` clears every `m.attributeChange`, whoever cast it. DESIGN: a continue
  "keeps what the team did for itself".
- **Repro:** use Kindle the Ranks, go down, continue: the cards are back to their own colours while an ATK buff cast
  the same turn is kept. Core: case 3.
- **Fix:** mark the change with its source and clear only the enemy's.

### 16. Two different mechanics are both called "absorb" on one boss (polish)
- **Where:** Battle plates and intents. Heroic Foe Reaper opens with "Absorb >= 3000" and then casts "Overheat: absorbs Fire".
- **Shots:** `late-westfall/w33-kindle-vs-absorb-after.png`, `late-stack/x01-everything-at-once.png` (forced).
- **Fix:** keep "Absorbs Fire" and rename the threshold rule on the plate, for example "Heals from hits of 3,000+".

### 17. Orb markers collide when stacked (polish, latent)
- **Where:** `UI/BoardHazards.lua`. Forced board; no content pairs locks with water today (locks are Heroic
  Shadowfang, water is the Deadmines Heroic and Blackfathom).
- **Repro:** a locked, enhanced orb on a flooded cell: the padlock and the flood counter share the lower right
  corner and the counter covers the lock. Lock plus sparkle on a dry cell reads fine. In the core an enhanced orb
  turned into Blight, Poison or a bomb keeps its flag, so a Blight combo reports enhanced orbs (case 5).
- **Shots:** `late-stack/x01-crop-lock-under-flood-count.png`, `late-shadowfang2/s36-locked-and-enhanced.png` (the good case).
- **Fix:** move the flood counter to the lower left; drop `plus` when an orb becomes a type that cannot be enhanced.

### 18. The team status row runs out of room (polish, forced)
- **Where:** Battle, HP bar chips. With five debuffs and five buffs the HP bar shrinks to about a quarter of its width,
  chips lose their labels, and Veil, Weaken and Wither show the same icon with only a number.
- **Shots:** `late-stack/x01-everything-at-once.png`, `late-stack-064/x01-everything-at-once.png`,
  `late-shadowfang/s10-rethilgore-wither.png` (natural play: "Rushed 1" beside an unlabelled chip).
- **Fix:** distinct icons for the three cuts, and a second chip row before the bar gives up width.

### 19. Small cut-offs (polish)
- Results MVP line: "(34% of the team'..." (`late-toast/t12-results-4s-whole-screen.png`).
- Guild helpers: "Kobold Candlekeeper Lv 25, your le..." (`late-screens/g03-helpers-panel.png`).
- Results medals: with two medals earned, "Restricted" drops its gold while "Heroic +500" keeps it
  (`late-deadmines/d41-results.png`).
- Recruit nav tooltip mentions the draw only, not the Shop tab.

### 20. The continue is offered on runs it cannot save (design, low)
- **Repro:** fresh save, an unevolved level 12 team in Shadowfang (recommended 18): two continues bought on floors 2 and
  4, 4 Candles gone, defeat anyway. The offer shows price and balance but not the odds. Home had warned this team
  ("Best with an evolved leader"), so this is a nudge, not a trap.
- **Shots:** `sheet-fresh-shadowfang.png` (Home, the offer, the result), `fresh/d04-shadowfang-downed-1.png`.
- **Fix:** one line on the offer when the team is 3 or more levels under the recommendation.

### 21. Docs and QA drift (polish)
- `NOTES.md` says 235 Lua tests (486 now), save status and counts predate this wave.
- `DESIGN.md`: the Candle shop section says limit break and stat upgrades "do not exist yet"; the roster paragraph
  counts 54 creatures and 8 contract-only (97 and 15); Candle sizing counts six dungeons (seven pay a first clear).
- `tools/qa/shots_all.sh` leaves out `shots_helpers`, `shots_upgrades`, `shots_evolutions`, `shots_evolution_art`
  and `shots_evolution_identity`.
- `NOTES.md` already lists the contract picker's missing filter; with 15 contract-only recruits among 54 rows it
  matters more now (`late-screens-064/h08-contract-picker.png`).

## Whole-design notes

- **Currencies.** Gold (levels, supplies, evolution fees, upgrades), Candles (draws, continues, shop), five materials,
  six trophies, five supplies, contract progress, skill levels, medals, ranks. Gold and materials are the real
  progression; Candles mostly buy a shortcut to materials. That is coherent, but the player is never shown it in one
  place, and the material is the currency with the worst labelling (finding 9) and the worst sink (finding 7).
- **Heroic stacks.** Heroic Deadmines now layers fog (1 s less, +1 combo), cave-in, Skill Drain, Scramble and
  Weaken. Each was tuned alone. Together, floor 3 can ask for 4 combos on a 5x4 dry board with skills pushed back
  (findings 3 and 5). Worth one sim pass with all of them on.
- **What held up.** Leader swap with a borrowed helper, continue after a swap (leader back in slot 1), `/reload` while
  downed, spending the Candles in the shop while the offer is up (button goes grey with a reason), both limit breaks and
  Train above the cap, kept through evolution (`late-screens3/u09-hogger-evolved-keeps-limit.png`: level 30 of 40), a borrowed evolved form in battle and on Results, locked plus enhanced orbs, and layout at 0.64
  (it matched 1.0 on the seven screens compared).
