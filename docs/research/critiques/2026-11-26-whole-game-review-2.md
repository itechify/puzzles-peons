# Whole-game review 2: Elwynn to Blackrock Depths, as a new player and as a veteran, over 45 hours

Reviewed tree: 97f421e (main after PR #98: wave 10, #95 and #97). Date: 2026-11-26. Game code was read only; the review's own
tools changed (below). The first review, `2026-11-24-whole-game-review.md`, is the model, and its findings are rechecked here.

## Verdict

The first 20 hours are in good shape. Most of the first review's problems are fixed. The first hour now holds 0 Idols and 4,172 gold
where it held 71 and 6,597. The team is level 13 at minute 72, not capped at minute 60. Rank is 12, not 40. Home opens
uncovered with 53 strings, not 60. The bot cleared the Deadmines at minute 40 to 45 with no losses. The early chain lands
in its bands on nearly every seed.

The game's problems are now after Uldaman, and there are three big ones.

1. **The endgame is two stages replayed for 10 to 18 hours.** Between Uldaman's first clear and the Depths', 72 to 79%
   of play time is replays, almost all of it Zul'Farrak's main stage (5 to 11 hours) and the Scarlet Cathedral (3 to 7
   hours). The Next line says the same "Replay ... for XP" sentence on every Home for an hour or more at a time.
2. **The draw stops working at hour 7.** The draw pool (57 creatures) is fully owned between hours 5 and 10. After that,
   99 to 100% of draws are duplicates, streaks run to 90 in a row, and about 95 of the 110 draws in 45 hours give nothing
   new. Candles, the game's headline currency, buy almost nothing for 38 of 45 hours. This is the playtest complaint, and
   the randomness is fine: the pool is empty.
3. **A finished player has no goal, and a returning one is not told what arrived.** After the Depths the Next line asks a
   Kobold player for Elwynn's "No Fire creatures" medal, on 13 of 15 Homes. The tournament bars the same team six weeks
   running. Gold, Idols, essences and Tomes pile up with nothing to buy for the team. A wave 9 player who opens the wave 10
   build is told nothing, because the "While you were away" page's id was never bumped.

Pacing and balance against the targets: the endgame squads arrive 29.6 to 43.3 hours apart at the Depths (target 32 to 36,
3 of 12 runs in band). The Kobold squad wins the Temple and the Depths 92 to 100% (target 60 to 80). Findings 4 and 5 have
what the two investigations found and what they could and could not fix.

## How this was done

| What | Script | Method |
|---|---|---|
| New player, first hour | `review78_newplayer.mjs` | As in the first review: the browser emulator, real clicks and drags, the bot follows the Next line. Kobold, seed 7801, twice (once to the Deadmines). |
| New player, late game | `review78_newplayer.mjs` with `R78_SAVE`, `R78_TIME`, `R78_MINUTES` (new) | The economy model dumps its save at chain milestones (`DUMP` in `review78_economy.lua`, new). The emulator boots from a dump and the same bot plays a session through the real UI. Six sessions: Kobold after Uldaman (60 min), Murloc seed 3 after Zul'Farrak (45), Kobold after the Temple inside Winter Veil and inside the Lunar Festival with the tournament (45 each), Kobold a day after the Depths (45), and a tour of the end save's bosses. |
| Veteran | `review78_veteran.mjs` (new `--save`, `--old`, `--dates`) | The first review's v8 veteran again; and a wave 9 veteran: the wave 9 build (50c8f31) ran its own economy model to Uldaman, and that v13 save opened at HEAD on three dates (plain, Winter Veil, Love is in the Air). |
| Finished player | `review2_finished.mjs` (new) | The 45-hour end save opened a day, a week and a month later: everything still to do, what it pays, and what each currency can still buy. |
| Economy | `review78_economy.lua` | 45 one-hour sessions, three squads, seeds 1 to 4 (the "#95 pacing" table, reproduced to the hundredth), plus a spend-on-everything player (`SINKS=1`) and a slow player (20 s a turn, 45 s a run, 65 hours). |
| Balance | `tools/sim/par.sh` | The default table at 97f421e (`par.sh 30 160`, 659 lines), and the endgame rows at 100 and 300 runs (finding 5). |
| Screen load | `review78_count.mjs` (new `R78_COUNT`) | Strings and targets on Home for the early and the late saves. |

**Limits.** The checkpoint sessions start from saves the model made, so every one-time hint, the away page and the "New"
markers fire on their first open; those are logged as method artifacts and not counted. A dumped save has no logout time,
so it shows 0 of 3 Rested runs. The browser bot plays worse than the sim's bot: it ignores Poison orbs and the 5-combo
shield, never rebuilds its team for a rule, and takes the first contract offered. A person probably loses fewer late runs
than it did, and more than the model did (the model won 97 to 99% of its farm runs). The model's draw stream is seeded by
the seed alone, so seed 3 of every squad draws the same creatures (finding 4). Nothing here was seen in the real client.

Evidence: `C:\Users\itech\Coding\_artifacts\puzzles-peons\review2\` (called ART below): `newplayer\` (diaries and
screenshots per session, and the agent's notes `newplayer_review2.md`), `veteran\` (`veteran_finished_notes.md`, the draw
analysis in `draws\`), `econ\` (the 12 baselines and the variants), `kobold\` and `pacing\` (the two investigations' runs).

## The first hour at HEAD, against the first review

| Minute | What happened |
|---:|---|
| 0 to 4 | Starter, first Home (53 strings, 38 targets; no Ledger page over it), the tutorial run. The Ledger stamps after the first run. |
| 10 | Elwynn cleared. A festival banner appears: "Pilgrim's Bounty opens after Westfall" (finding 9). |
| 19 | Westfall cleared: contracts, the daily and the Bounty Board open, each with its notice. |
| 31 | Ragefire Chasm cleared: the Quartermaster, assists, first evolutions. |
| 40.5 (44.7) | The Deadmines cleared, no losses. |
| 41 to 66 | "Replay Ragefire Chasm for XP: your team is level 12 and The Courtyard asks for level 14." on 10 Homes in a row; 10 replays for one team level. This is wave 8's deliberate slowdown before Shadowfang. |
| 72 | 28 runs, 0 lost. Rank 12, team level 13, 4,172 gold, 0 Idols, 8 contracts, 7 draws. |

The first review's findings, rechecked: fixed are 2 (Idols), 3 (gold), 5 (the cap at minute 60), 6 (the Ledger first),
9 (Rank), 10 (the stale helper), 13 (Results noise), 15 (Bounties) and 16 (the chips under Supplies). Partly fixed: 7
(about 15 systems by minute 25, against 20) and 8 (the Next line's order and wording are fixed; findings 1 and 3 are its
new problems). 4 (the veteran) is finding 6 here. Still open: 12 (spare copies; "Collection over 100" at 102 creatures)
and 14 (contracts: 8 in 72 minutes, 88 rows, no filter). Naming (17) is partly fixed: the Quartermaster names its
currency and the daily panel closes with "Back", but the Proving Grounds' grades are still "Rank".

## Economy over 45 hours

Twelve runs, three squads and seeds 1 to 4, 13 s a turn and 30 s a run (`ART\econ\<squad>_45x1_s<seed>.txt`). Held at
hours 10, 20, 36 and 45, the range over the twelve runs:

| | Hour 10 | Hour 20 | Hour 36 | Hour 45 |
|---|---|---|---|---|
| Gold | 2,800 to 20,000 | 4,000 to 33,000 | 16,000 to 172,000 | 80,000 to 387,000 |
| Commendations | 870 to 1,140 | 40 to 770 | 10 to 400 | 0 to 320 |
| Idols | 5 to 20 | 27 to 50 | 53 to 84 | 73 to 105 |
| Essences | 150 to 260 | 230 to 310 | 260 to 470 | 250 to 480 |
| Evolution lines owned (of 101) | 85 to 88 | 87 to 88 | 88 to 91 | 90 to 91 |
| Team level | 26 to 29 | 38 to 41 | 47 to 51 | 50 to 51 |

Candles: 547 to 584 in over 45 hours, all spent on 109 to 116 draws. Heroics are the biggest single source (about 230),
then dailies, first clears and zones. Gold: training and limit breaks take nearly everything until the team caps at level
50 (hours 36 to 41); after that gold grows by about 20,000 an hour with nothing the model buys. Commendations: the
Quartermaster's Tome stock drains them, the one sink that keeps pace. Idols: 92 to 101 earned, 16 or 17 ever used. Tomes:
68 to 84 earned, mostly fed; at the cap they stop. The spend-on-everything player (`SINKS=1`, Kobold seed 1) spends 773,000 of 775,000 gold,
and its chain lands in band where the ordinary player's is late (Uldaman 19.15 against 21.69, the Depths 35.31 against
36.97): on that seed the limit breaks the ordinary policy waits for are the difference. The slow player clears the Depths at
55.6 hours, about 1.5 times the ordinary one, as DESIGN expects.

## Difficulty against `pad_difficulty.md`

The sim's canonical rows (`par.sh 30 160` at 97f421e for the whole table; DESIGN's 100-run tables where a row is close)
hold their bands through Uldaman with the exceptions DESIGN already records and accepts: evolved Murloc and
Kobold near 100% in the Heroics of Westfall and the Deadmines, the evolved Worgen roster at 89% in Shadowfang, and Kobold's
Uldaman and its Heroic 1 to 3 points over. Past Uldaman the rows out of band are Kobold's (finding 5: Zul'Farrak 89, the
Temple 100 / 92, the Depths 96 / 66 at 300 runs), with Murloc's Maraudon (81) and Depths (85) and Peon's Temple (84) within
the noise of 80. Turns per win fit the late band's 25 to 40 except Kobold's Maraudon Heroic (41.6 at 30 runs): the Kobold
squad wins the most and takes the longest, 30 to 35 turns a run against Murloc's 17 to 27.

What the bands do not show is how the played game feels. The economy model's teams win 94 to 99% of their replays and 20
chain main stages in 20 to 33 tries (Peon seed 3 lost 13 first tries, the others 0 to 5). The pad_difficulty target for
a first try at a late main stage is 60 to 80%, and the model's first tries come close to that on the late seeds. But
three quarters of the endgame is replays the team wins almost every time (finding 1), so the hours between first clears
carry no risk at all. The browser bot, a weaker puzzler than any person who plays for 40 hours, lost 3 of 9 and 4 of 8
Cathedral replays at one to three levels over the wing, all to Whitemane's 5-combo shield and big hits. Its defeat recap
named both.

## Findings, ranked by how much they hurt a player

### 1. The endgame is two stages replayed for 10 to 18 hours

Evidence. From Uldaman's first clear to the Depths', the twelve runs spend 72 to 79% of their play time on replays, and
almost all of it on two stages: Zul'Farrak's main stage (4.9 to 10.6 hours a run) and the Scarlet Cathedral (2.9 to 6.9).
That stretch is 12.7 to 23.7 hours long. In the browser, the Kobold session after Uldaman spent 55 of its 60 minutes on 9
Cathedral replays under "Replay Scarlet Cathedral for XP: your team is level 39 and The Troll Graveyard asks for level 41."
(the team went from 38.8 to 39.2; `ART\newplayer\cp1_kobold_uldaman\diary.txt`). The Murloc seed 3 session ran 8 Cathedral replays in 43 minutes for no
level (`cp2_murloc_zf`). After the Temple, Zul'Farrak replays took about 10 minutes each (`cp3_kobold_temple`). A Cathedral
win pays 2,820 XP against 44,000 to 50,000 a level (`cp1 ... cp-64-results-04-scarlet_cathedral.png`).

Why. The level curve from 40 to 50 asks for far more XP than first clears give, by design (the hour targets need it). The
replay goal (`Goals.replayStage`) names the single stage with the best XP a minute. That is Zul'Farrak's main stage from level 43
(5,120 XP a run), and before that the Cathedral, a level-36 wing the team out-levelled hours ago. The line never offers the
daily, a Heroic, the tournament or a zone as the XP source, and it does not weigh how often the stage is lost (the bot lost
3 of 9 and 4 of 8 Cathedral replays to Whitemane's 5-combo shield).

Fix. Keep the hours; change what fills them. (a) The replay goal offers a rotation, not one stage: every stage within
about 15% of the best XP a minute, and the dungeon's own Heroic and today's daily when they pay as well. A small bonus
for the first win of the day in each different dungeon gives a reason to move. (b) Raise the replay XP of the endgame lead-up
stages and lower the main stages' by the same total, so the stages of the dungeon you are in are the farm, not a wing
from ten levels ago. (c) Say the end of the climb: "Replay for XP: about 6 more runs to level 41." (c) is wording and
safe now. (a) and (b) change what the model plays, so every hour table moves and the two investigations' candidates
(findings 4 and 5) would need measuring again: they are a design proposal to measure first, against the rule that no
hour table moves earlier.

### 2. Every draw is a duplicate from about hour 7

Evidence. The draw pool is 42 two-stars and 15 three-stars (`Draws.eligible`: anything that drops anywhere). All 42
two-stars are owned by draw 23 to 28 (hours 5 to 7), all 15 three-stars by hour 10, and the last new creature from a draw
comes at draw 19 or 20 (hours 3.4 to 4.5) in the model runs that logged it (`ART\veteran\draws\analysis.txt`). The chance
a draw is a duplicate is 41 to 59% at hour 1 and 100% at hours 10, 20 and 40; with contracts off, 72 to 76% at hour 10 and
90 to 99% at hour 20. Over 45 hours the twelve runs made 109 to 116 draws and got 10 to 15 new creatures. The finished
player's "Pool and rates" reads "Owned" on every row (`ART\veteran\finished\kobold_s1_end\d1\fin-d1-28-recruit-pool.png`).
A duplicate pays a skill level or essences, and essences already pile up (250 to 480 held). The draws' own randomness
matches the owned share exactly: the user's playtest felt the pool running dry.

A side effect: the pool is the same from the first draw to the last, so a level 1 player can draw Celebras, a level 45
Maraudon boss, and on seed 3 the model does (finding 4).

Fix. Two decisions for the designer, then a ticket. (a) The user's proposal: keep the rarity roll and the pity, then pick
among the unowned creatures of that rarity while any are left (`ART\veteran\draws\proposal.txt`). On the logged runs this lifts the new creatures from draws from 13 to 15 to 19
or 20, and the duplicates from hour 1 to 10 from 76 to 81% to 59 to 72% (19 to 31% with contracts off). It changes nothing
once the pool is complete. It costs 16 to 56 Commendations from releases in 45 hours and makes contracts and the
Quartermaster's two stock recruits worth a little less. (b) What a completed pool pays instead. Options: grow the pool
with progress (a dungeon's recruits join it when the dungeon opens, which also keeps Celebras out of hour 1), an evolved-form
or limit-break material on a duplicate of a line at its skill cap, or a draw that can roll the next locked tier. (a)
changes every run's draws, so it moves early hours a little on every seed; measure it.

### 3. A finished player has no goal worth playing

Evidence. After the Depths, the Kobold player's Next line says "Elwynn Forest medal Restricted: No Fire creatures (main or
sub attribute, helper included)." on 13 of 15 Homes (`ART\newplayer\cp4_kobold_depths\diary.txt`). It pays one Candle and
needs a team built from the bench, which the line does not say. A bot that obeyed it ran 25 Elwynn runs in 45 minutes for
nothing (`cp4v1_kobold_depths_elwynn_loop`). What else the finished player finds (`ART\veteran\veteran_finished_notes.md`,
`demand.txt`): the Depths' Heroic (+3 Candles a week), the Proving Grounds, the daily, Feats at 33 of 35, a bounty that asks for
"a Murloc leader", Hogger at level 1 for 90 Commendations, and the tournament, barred by its rule (finding 7). The best goal is hidden: 54 to 56 evolved forms are
unowned and 45 or 46 of them can evolve right now for 69,000 gold in all ("Master of forms" sits at 4 or 5 of 10), while
the line asks for a 37,100-gold limit break. Restricted medals stand at 4 or 5 of 20, Swift at 15 to 20 of 20, and 9 of the
12 holiday recruits are not owned.

Fix. After the chain, the Next line leads with collection and mastery goals the player can act on: an evolution the player
can afford now ("Evolve Defias Pillager: 1,500 gold"), the next Heroic not won this week, the tournament when the team
passes the rule. It skips a Restricted medal unless a saved team passes the rule, or it names the team to build.

### 4. The endgame's hours spread 14 hours apart

Evidence. First clears of the Depths (target 32 to 36): Murloc 30.82, 31.47, 43.26, 29.87; Kobold 36.97, 34.97, 38.38,
33.83; Peon 34.09, 30.67, 37.17, 29.57. Three of twelve are in band. Five are early (Murloc 1, 2 and 4 and Peon 2 and 4).
Those five are early at nearly every milestone from Razorfen Downs on (Murloc 4: the Downs 15.58, Uldaman 17.18,
Zul'Farrak 19.87, Maraudon 23.12, the Temple 26.96). Four are late, and seed 3 is its squad's slowest run on every squad.
Earlier: Kobold 3's Cathedral 16.27 (12 to 16), Kobold 1's Uldaman 21.69 (17 to 20), Murloc 3's Cathedral 17.88.

Causes (the pacing investigation, `ART\pacing\`):
- **Seed 3: the draw.** The model's draw stream is seeded by the seed alone, so seed 3 of every squad draws Celebras the
  Redeemed first. He takes slot 5 for the whole game. He is the only drawable 3-star without a 4-star form, so from about
  hour 16 he waits at his cap of 40, then 45, and trails the team. Swapping only the draw stream moves the gap with it
  (seed 1 with seed 3's draws reaches the Depths at 37.19 for Murloc and 39.74 for Peon; seed 3 with seed 1's at 35.57 and 31.29).
  A real player who draws an early 3-star boss keeps it too. This is a game cause.
- **A model artifact on top.** The model, and the balance sim, press Celebras's Cleansing Waters only when the team is low
  and poisoned, which almost never happens outside Maraudon, so his heal goes unused. A person heals when low.
- **Murloc 3's last gap: limit-break gold.** Its 3-star Murlocs sit at 45 of 45 waiting for 50,400-gold limit breaks. Half-price
  limit breaks bring it to 32.68 but move Murloc 1 too (30.82 to 29.81).
- **Kobold 1's Uldaman.** Its Candle Guard waits at its cap of 35 from hour 16.5 to 19.5 for a 31,000-gold limit break, then
  trails by 2 or 3 levels; the model also waits half a level after a loss, 1.5 hours at level 38. The spend-on-everything
  player on the same seed clears Uldaman at 19.15.
- **The early side** is the squads themselves: the Murloc squad is the fastest at every late dungeon and never trails.

The three seed-3 runs share one draw stream (the model seeds draws by the seed alone), so they are one unlucky draw seen
three times, not three independent outliers. How much the draw alone decides: the same Murloc seed 1 game with four other
draw streams (`DRAW_SEED=5` to `8`, on the stacked tree below) clears the Depths at 31.68, 32.62, 24.81 and 33.14 hours,
against 30.82 with its own. Draw stream 7 gave a 3-star with a 4-star form in slot 5 by Shadowfang and cleared Zul'Farrak
at 15.47. So the endgame's spread is mostly which 3-stars the draw gives in the first hours, and no per-dungeon tune will
put twelve runs inside a four-hour band. Finding 2's pool that grows with progress is the lever that narrows it.

**All the candidates together** (the Tunnel Breaker, Celebras's form, and the model pressing a heal whenever the team is
low; `SKILL_GATE=any`; tree `r2/stack`): the Depths' first clears are Murloc 30.82, 31.47, 37.55, 29.87; Kobold 37.19,
35.05, 34.40, 33.79; Peon 34.09, 30.67, 31.79, 29.57. Four of twelve in band (three before); the late side shrinks to
Kobold 1 and Murloc 3, the early side is unchanged. Only 8 rows of `par.sh 30 160` move, all Kobold (finding 5).

Candidate (branch `t3/review-economy-outliers`, 51ebd66): Celebras gets a 4-star form, "Celebras, Keeper of the Grove", in
the generated-form pattern (a Nature essence at level 12 and 1,000 gold, x1.6, the heal a turn faster). Seeds 1, 2 and 4 of
every squad are byte-identical over 45 hours; so is the default sim table. It does not keep "nothing earlier" on seed 3:
the form arrives at level 12, so seed 3's team is stronger from the first hours (Westfall to the Deadmines move by up to
0.02 hours, Kobold 3's Uldaman moves from 18.77 to 19.94, still in band), and its Cathedral gains come from that team. Seed 3 before / after: Murloc's Cathedral 17.88 to 15.82, Temple 36.06 to
32.40, Depths 43.26 to 37.42; Kobold's Cathedral 16.27 to 15.43, Uldaman 18.77 to 19.94; Peon's Zul'Farrak 25.85 to 24.33, Depths 37.17 to 35.48.
With the sim and model also pressing the heal whenever the team is low (`SKILL_GATE=any`), Murloc 3 is in band everywhere
but the Depths (37.55). Design question: a level-12 step for a Maraudon boss is cheap next to Theradras and Gahz'rilla,
which need level 42 or 45 and a trophy. Finding 2's "grow the pool with progress" would remove the cause instead (Celebras
could not be drawn before Maraudon opens), but it changes every run's draws.

Not fixed: Kobold 1's Uldaman and Murloc 3's Depths. The levers that reach them (cheaper limit breaks, more XP) move the
early seeds as much. A catch-up aimed at a member several levels below the team (a cheaper limit break for it alone,
or tomes routed to it by the Next line) was not run.

### 5. The Kobold squad wins the late endgame 85 to 100%

Evidence (300 runs, `ART\kobold\base300.txt`): Kobold wins Zul'Farrak 89% (Heroic 68), the Temple 100 (92) and the Depths 96
(66); target 60 to 80, Heroics 50 to 70, the Depths' Heroic 40 to 60. Murloc and Peon sit in or near band.

What the investigation tried (`ART\kobold\`), Kobold Zul'Farrak / Temple / Depths, main / Heroic:

| Trial (100 runs unless noted) | Zul'Farrak | Temple | Depths | Cost |
|---|---|---|---|---|
| Before (300 runs) | 89 / 68 | 100 / 92 | 96 / 66 | |
| Tunnel Warden's shield off | 74 / 56 | 98 / 79 | 83 / 46 | Maraudon 56 / 41 |
| Ore Hauler's Big Haul without Heal orbs | 78 / 61 | 97 / 72 | 81 / 45 | Maraudon 45 / 31 |
| Both off | 66 / 39 | 85 / 55 | 68 / 35 | the Temple still 85 |
| Enemy hits that pierce shields, every enemy | 67 / 50 | 95 / 75 | 82 / 42 | moves Murloc and Peon rows (their adventurer shields) |
| Best per-dungeon mix of enemy answers | 75 / 54 | 82 / 49 | 82 / 42 | the same |
| The Tunnel Breaker at 42 (300 runs) | 71 / 51 | | | Maraudon 69-72 to 60-62, Heroic 57 to 43 |
| **The Tunnel Breaker at 48 (300 runs, the candidate)** | 89 / 68 | **92 / 80** | **85 / 49** | none |

Candidate (branch `t3/endgame-kobold-balance`, cf995f9 and three DESIGN commits): after both limit breaks, at level 48, the
Tunnel Warden can evolve into the Tunnel Breaker, a 4-star whose Cave-In is a 4x Frost strike and 3 Fire orbs at Shore Up's
cooldown, with no shield. `par.sh 30 160` changes 8 rows, all Kobold (the Temple and its Heroic, the Depths, its Heroic and
lead-ups); every Murloc and Peon row and every Kobold row before the Temple is byte-identical. The Kobold hours through the
Temple are identical; the Depths moves 0.0 to +0.4 hours (seeds 1 and 3 were already late). In the sim's L48 and L50 rows
it closes the Depths' Heroic (49) and halves the gap elsewhere; Zul'Farrak (89), the Temple (92 / 80) and the Depths (85) stay
above the band.

What a player gets is less than those rows. The model's Warden reaches 48 and evolves at hours 32.4 to 35.0, after the
Temple's first clear (the team arrives at the Temple at about level 46.6), so the Temple's first clear is played without
it. The step is also optional and gives up the shield, so a player who keeps Shore Up keeps the old odds. The Breaker
is a partial answer for the Depths and the Temple's Heroic, and none for the first clears of Zul'Farrak or the Temple.

Why nothing endgame-only reaches the band: in the Temple the Ore Hauler's Heal orbs keep Hakkar's blood empty, so even with
both the shield and the Heal orbs gone Kobold wins 85. Every enemy-side answer to shields also hits the Murloc and Peon
squads, whose borrowed adventurer carries a shield. A Breaker before 48 breaks Maraudon. The remaining choices are the
designer's: accept the Kobold squad as the late game's easy squad (it is the slowest one, 31 turns a run against 23 and 27);
or let Murloc and Peon rows move a few points for the per-dungeon enemy answers (the best mix reaches 75 / 82 / 82); or
add a Temple rule against Heal-orb sustain that the other squads do not meet.

The Breaker has no model of its own yet (the Warden's model with its own portrait); `tools/extract/build_evolution_art.py`
needs a verified art row for it.

### 6. Returning players are not told what arrived

Evidence. The wave 9 veteran (a v13 save the wave 9 build made at Uldaman, opened at HEAD on three dates) gets no away
page, no toast and no dot. `Onboarding.AWAY` is still `"wave8"` (`PuzzlesPeons/Core/Onboarding.lua:27`) at both builds,
though its comment says to bump it when an update adds something to tell. Bumped, the page would name only Zul'Farrak, three stages, Feats and the
live holiday; it has no line for the tournament, the six new holidays or the three endgame dungeons still locked behind
Zul'Farrak. Only the tournament card hints that anything arrived (`ART\veteran\w9vet\love\vet-love-07-home.png`).
Nothing is lost or paid twice for either veteran.

The first review's v8 veteran: the away page now lists ten lines before the Ledger (`ART\veteran\veteran\today\vet-today-07-away-page.png`),
but not the tournament. Rested runs: 1 of 3 (the first review asked for 3). Home still opens on Elwynn, Westfall and Ragefire
(the wave 9 veteran's opens on the frontier, which is right). The Next line still leads with "Kobold Tunneler can evolve!".
The welcome-back Candles carry no time, so the Candle tooltip says "latest 14d ago" above them (`vet-today-10-home-tip-candles.png`).

Fix. Bump the away id with a wave 10 line set: the four endgame dungeons, the tournament, the holidays (and the one live
now). Give a migrated save its three Rested runs. Open Home on the frontier for the v8 save too. Stamp the welcome grant.

### 7. The tournament rule repeats for weeks and bars whole squads

Evidence. Over 520 weeks the three rules take a third each, as DESIGN says. But a week repeats the week before's rule 74%
of the time (33% would be chance) and its boss 30% (7%) (`ART\newplayer\weeks.lua`, `weeks2.lua`). The coming year has
23 to 27 No Fire weeks of 52, including six in a row from Dec 22 to Feb 2, all of Winter Veil. The Kobold squad's whole
team is Fire, so the panel says "Rule: No Fire. Your team breaks it (4 creatures)." and Start stays off for six weeks
(`ART\newplayer\cp3_kobold_temple\cp-57-tournament-panel.png`). In an open week the tournament played well: "Grade B,
1,680 points New best", "Grades C to B: 12 Commendations" (`cp3b_kobold_temple_feb\cp-66-results-04-tournament.png`).

Fix. Draw each week's rule so it never repeats the week before (and the boss likewise). On the panel, when the active team
breaks the rule, offer a saved team that passes it, or a "Build a team for this rule" button that opens Team filtered.

### 8. Late rewards that do nothing

Evidence. Idols: 41 to 105 held with every team awakening done ("Every awakening is unlocked. Idols of Awakening held: 66",
cp4), and the Quartermaster still sells them for 25 Commendations. Tomes at the cap: the team is level 50 and the Tomes
panel has nothing to feed (`ART\veteran\finished\kobold_s1_end_d30\d30\fin-d30-35-team-tomes.png`); the Scribe's Minor
Tome is 2,000 XP against 66,620 a level. The holiday present "Gaily Wrapped Present: 200 gold" arrives with 43,533 gold in hand.
Holiday stages (levels 9 to 20) fall to a level 47 team in 3 to 7 moves, and their recruits join at level 1
(`cp3_kobold_temple\cp-54-results-03-event_winter_veil.png`). Gold reaches 80,000 to 387,000 by hour 45.

Fix. Retire the Idol from the Quartermaster once nothing owned is locked, and let Idols buy something late (a latent slot,
a Restricted-medal token). Scale holiday stages and presents to the team's level band (a second tier, as the daily has).
Let a finished player turn gold into something that shows: evolved forms (finding 3), and Tomes for bench creatures from the Tomes panel.

### 9. The first hour: smaller things

- The festival banner sits on Home from minute 10: "Pilgrim's Bounty opens after Westfall" (`ART\newplayer\newplayer\np-43-home-after-04-elwynn.png`).
  This is the locked-banner pattern #81 removed for the daily. Its short form "Pilgrim's" reads as cut (`np-112-home-end.png`).
- "No helper yet. Borrow one for slot 6: its leader skill also applies." shows between runs after 27 borrowed runs (`np-112-home-end.png`).
- The "Ten in a row" Feat alert still plays over the first Results (`np-23-results-01-elwynn-northshire.png`).
- Contracts complete about every nine minutes and each asks for a pick from 88 rows with no filter (`np-66`); the first
  review's finding 14 stands.

### 10. Naming and text

- The Proving Grounds' grades are still "Rank" (`Core/Goals.lua:372` "reach rank", `UI/Screens/Home/Dungeons.lua:673` "Best
  rank", `UI/Screens/Results/Screen.lua:52`), while the tournament says "Grade".
- Maraudon's defeat recap gives the generic "Your HP ran down over the whole fight. Match Heal orbs..." and does not name
  the poisoned water or Celebras (`cp5_kobold_end_tour\cp-72-results-03-maraudon.png`).
- `node tools/qa/textfit.mjs`: nothing cut off. 53 strings run past their parent in 16 places (overhang by design) and 83
  are within 5% of their box.

### 11. Small and deferred

- The 4-star steps are clear and far: "Missing: Level 40, after limit breaks (now 37)" for the Candle Captain, "Level 45
  (now 40)" for the Shire Marshal. No dump had one ready, so the evolve screen itself was not seen in this review.
- On Dec 22 the wave 9 veteran's save got no Ledger page; not traced.

## What works and should not be touched

- Every endgame mechanic reads clearly and in WoW's own terms: "The Mallet rings! Gahz'rilla rises from the pool", "Sergeant
  Bly's crew", "The water is poisoned. Orbs turn to Poison after every move. Defeat Celebras to free him.", the statue order,
  "Blood 1/3 Match Heal", "RING OF LAW", "Imperial Decree: skills delayed 2 turns" with "Moira joins in 4"
  (`cp5_kobold_end_tour`). The bosses, names and mechanics follow the real dungeons.
- The Cathedral's defeat recap names Mograine's shield and the moves that did nothing.
- The stage lists, the tournament panel and the daily panel say exactly what is locked and why.
- The first hour: the first review's fixes hold, with no Lua error and no failed check in any session.
- Both veterans' migrations: nothing lost, nothing paid twice.
- The Quartermaster's Tome stock is the one late sink that keeps pace with its currency.

## The changes, by player impact

1. Make the endgame's replays a rotation across the dungeon's own stages, Heroics and dailies, and show how many runs are left
   (finding 1).
2. Decide the draw: prefer unowned creatures, and what a complete pool pays (finding 2; a design decision first).
3. Give a finished player real goals on the Next line, and drop goals that need a team the player does not have (finding 3).
4. Close the endgame's spread: Celebras's form or a pool that grows with progress, the skill-gate model fix, a catch-up for a
   trailing member (finding 4).
5. The Tunnel Breaker, and a decision on the rest of the Kobold gap (finding 5).
6. Tell returning players what wave 10 added (finding 6).
7. Stop the tournament rule repeating, and offer a team that passes it (finding 7).
8. Retire or repurpose the late rewards that do nothing (finding 8).
9. The first-hour and naming items (findings 9 and 10).

## Tickets

Ready for the fix wave: #99 the Next line in the endgame and after the chain (findings 1, 3, 10), #100 returning players
(6), #101 the tournament rule (7), #102 late rewards (8), #103 first-hour and naming polish (9, 10). Waiting on a design
decision: #104 Kobold's endgame (5), #105 the endgame's hours spread (4), #106 the draw (2), #107 the replay rotation and
XP reshuffle (1).

## Checks run on this tree

- The 12 economy baselines reproduce DESIGN's "#95 pacing" table to the hundredth.
- `node tools/qa/textfit.mjs`: "TEXT FIT: nothing cut off".
- `bash scripts/test.sh`: 994 passed on this tree (the review's tools merged); the investigation branches pass 995 and 996
  with their own tests, and 997 merged together.
- `tools/sim/par.sh 30 160` at 97f421e: 659 lines; both investigation candidates leave every Murloc and Peon row byte-identical.
- No Lua error and no failed harness check in any browser session (every `run.log` ends `"errs":[],"failed":0`).

## To reproduce

```sh
node tools/emulator/build.mjs
node tools/qa/review78_newplayer.mjs _scratch/r2/newplayer kobold 7801                      # the first hour
bash scripts/lua.sh tools/qa/review78_economy.lua kobold 45x1 1                               # one baseline (about 50 min)
DUMP=_scratch/r2/dump QUIET=1 bash scripts/lua.sh tools/qa/review78_economy.lua kobold 45x1 1 # the checkpoint saves
R78_SAVE=_scratch/r2/dump/kobold_s1_uldaman.lua R78_MINUTES=60 node tools/qa/review78_newplayer.mjs _scratch/r2/cp1 kobold 7811
node tools/qa/review78_veteran.mjs _scratch/r2/veteran                                        # the v8 veteran
node tools/qa/review78_veteran.mjs _scratch/r2/w9vet --save=<wave 9 dump> --old=50c8f31 --dates=plain:2027-01-08,veil:2026-12-22,love:2027-02-10
node tools/qa/review2_finished.mjs _scratch/r2/dump/kobold_s1_end.lua _scratch/r2/finished --days=1,7
```

The agents' notes in ART (`newplayer\newplayer_review2.md`, `veteran\veteran_finished_notes.md`) have every command with its
exact arguments.
