# Whole-game review: a new player's first hour, a veteran's first open, and ten hours of economy (#78)

Reviewed tree: 9ac6aed (main after PR #79, everything through wave 6). Date: 2026-11-24. Game code was read only.

## Verdict

Each system holds up on its own screen. Together they have two problems that more content will make worse.

1. **The game runs out in about two hours.** A player who follows the game's own prompts first-clears six of the eight
   chain dungeons in the first 71 minutes and hits the level cap at about minute 60. The economy model clears the whole
   chain, every zone and the Proving Grounds in 1.3 to 2.4 hours across nine runs. After that there is nothing new to
   win, the addon pays about 4 Candles a day from its repeating sources, and every currency except Candles piles up.
2. **Everything is introduced in the first 25 minutes.** By minute 4 a new player has seen the Ledger, the helper
   hint, the awakenings hint, the Upgrades panel with limit breaks and plus points, and a gold nudge. By minute 25 they
   have met 20 named systems. Nothing is held back for later, so nothing arrives later.

The ten changes I would make before adding Wailing Caverns or Kalimdor are at the end.

## How this was done

All three scripts are in `tools/qa/` and repeat exactly (pinned seeds, pinned server clock).

| What | Script | Method |
|---|---|---|
| New player | `review78_newplayer.mjs` (driver: `review78_lib.mjs`) | The browser emulator with the Ledger on, clock 2026-11-24 18:00 UTC. Real clicks and real drags. Lua reads state and plans a move; it sets nothing. The bot does what the screen asks: it follows the "Next:" line (train, evolve), borrows a helper when the hint offers one, spends Idols, draws at 5 Candles, picks a contract when the panel asks. |
| Veteran | `review78_veteran.mjs` | The old build 7afff20 (save v8, the build `oldsaves.mjs` calls the installed one) plays its first Elwynn run through its own UI. A long-time player's progress is then set in that build's shapes and through its own `Game.*` calls, and it logs out at rest. HEAD loads that text (v8 to v11). State is diffed headless; the first open is captured frame by frame on 2026-11-24 and inside Winter Veil (2026-12-20). |
| Economy | `review78_economy.lua` | Lua 5.1 on the pure core through the real `Game.*` commits, with a trimmed copy of the balance sim's bot (160 paths a move; its bomb, flood, Blight-conversion and reroll rules are left out, so it plays Blackfathom and Gnomeregan a little worse than the sim does). One profile plays 10 hours under a fixed spending policy written at the top of the file. Nine runs: three squads, four seeds, three session plans, a slow player, WoW Candles, and a spend-on-everything policy. |
| Screen load | `review78_count.mjs` | Visible strings and hover or click targets on Home, Team and Recruit for four profiles. |

Time. The emulator plays the presentation in real seconds (about 5 s a move with the walk between floors). A person
also thinks and drags, so the walkthrough adds 8 s a move and 12 s for each Results or Home. The economy model uses
13 s a turn and 30 s between runs; the slow variant uses 20 s and 45 s.

Limits. The bots do not get tired, confused or bored, and they lose less than a person will: the walkthrough bot lost
1 run of 26, the model's 1 to 5 of about 175. A person who loses a third of the late runs adds perhaps an hour.
Two things the walkthrough bot does not do: it fills the fifth team slot once and never changes the team again, so
Hogger, VanCleef, Nandos and Gelihast sat on the bench; and it evolves only creatures on the team. Where a finding
leans on either, it says so. Nothing here was seen in the real client. Models are placeholders in every screenshot. Icons that show as pink
checkers are missing from the emulator's art export only (finding 21).

Screenshots are in `C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\`. The diaries are `C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\diary.txt`,
`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\veteran\veteran.log.txt` and
`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\economy\*.txt`.

## Walkthrough 1: the first hour (Kobold squad)

| Minute | What happened | New on screen |
|---:|---|---|
| 0 | Starter screen, squad picked | Candle balance (0) in the title bar before anything explains it |
| 1 | First Home, covered by the Innkeeper's Ledger (+250 gold) | Ledger, rank bar, Supplies and two supply slots, medals legend, stage chip, contract line (locked), six nav buttons |
| 1 to 2 | A look behind every nav button before the first run | Team, Recruit (Draw, Shop, Quartermaster), Book, Bounties (this posts the first board) and Feats, Settings |
| 2 to 4 | Northshire Valley: four tutorial hints, win in 6 moves. Results: 3 Candles, 3 Idols, a recruit, and a Feat alert | Results, Candles line, Idols, Feat alert, "Next: 405 gold to spend" |
| 4 | Team: two hints (helper, awakenings). Upgrades panel. Train. Helper picker | Team, Upgrades (awakenings, limit break, plus points), helpers, adventurers, friends and sharing |
| 6 | Fargodeep Mine. Rank 2. First draw at 5 Candles (a Blackfathom Sea Witch) | Rank-up line, Prize-o-Matic, pool and rates |
| 8 to 11 | Crystal Lake, then Hogger. Rank 3 to 6, Westfall opens, "and 2 zones" | Dungeons section header, zones, daily banner ("opens after Westfall"), badges hint, Normal/Heroic switch, medals, trophy |
| 12 | Bounty Board: two of three posters already complete. Feats: 4 of 23 | Bounties, Feats |
| 13 to 21 | Westfall's four stages. Rank 6 to 14, sixth team slot | Team tabs |
| 22 | Contracts open. Assists hint. Leader evolves. First daily (Frost Invasion, Lesser) | Contract picker (63 creatures), assists, evolution, daily panel, essences |
| 25 | Upgrades hint (first material) | Upgrades hint |
| 24 to 29 | Ragefire Chasm: three runs, Cleared and Swift medals | |
| 30 to 40 | The Deadmines: four runs. Rank 23, third supply slot | Third supply slot |
| 40 to 53 | Shadowfang Keep: four runs, won first try. Rank 31 | Proving Grounds |
| 53 to 61 | Blackfathom Deeps: two runs. Every team member at its level cap | "Max level" on all five XP bars |
| 61 to 71 | The Stockade: first defeat (run 23), then three stage wins | |

End of the hour: 26 runs, 25 won. Six chain dungeons cleared, 37 creatures, Rank 40, 10 draws, 7 contracts picked,
6,597 gold, 71 Idols unspent, 0 essences, 0 Commendations. Clicks spent on upkeep: 29 Train, 15 Awaken, 2 Evolve.
The issue's checklist all landed inside the hour: Elwynn's stages (minutes 2 to 11), first recruit (4), first draw (6),
first rank-up (6), Westfall (11), first bounty seen (12), first daily (22), the Ledger (1).

## Walkthrough 2: the veteran's first open

The old save: version 8, 39 creatures, 23,590 gold, 23 Candles, six dungeons cleared six times each, three Heroics,
an evolved leader with 8 plus points and a limit break, a contract at 2 of 3, two saved teams. No run and no waiting
result.

What the migration changed at login (headless diff, `C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\veteran\veteran.log.txt`):

| Field | Old build | HEAD after login |
|---|---|---|
| Save version | 8 | 11 |
| Candles | 23 | 29 (+6 "Welcome back! Adventurer Rank 34") |
| Rank | none | 34 (8,270 EXP), 0 of 3 Rested runs |
| Idols | 0 | 8 (eight Feats paid at once) |
| Dungeons open | 7 | 9 (Ragefire Chasm and the Stockade, at stage 1) |
| Lead-up stages | none | 14 open and unwon, 1 Candle each |
| Zones open | none | 4 (Loch Modan, Silverpine, Duskwood, the Wetlands) |
| Gold, creatures, items, teams, contract | | unchanged |

Then `/pp`: Home shows, the Ledger stamps (+250 gold) and covers it, and two alerts play beside the window in the first
six seconds: "+6 Candles, Welcome back! Adventurer Rank 34" and "Welcome back, 8 Feats earned, 8 Idols". No Lua error,
no failed check, nothing lost. Opened on Dec 20 the same thing happens with the Darkmoon Faire and Winter Veil banners
side by side.

Is it overwhelming? Less than I expected: two alerts, shown one at a time, and a Home that looks like the old one with
a banner and a rank bar. The problem is the reverse. Seven things changed for this player and the game mentions two.
Finding 4 has the detail.

## Economy over 10 hours

Base case: Kobold squad, ten sessions of one hour on ten days, no WoW income (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\economy\kobold_10x1_s1.txt`).

| Hour | Gold held | Candles in / out | Commendations held | Idols held | Essences held | Rank | Team level | Chain |
|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 1 | 14,142 | 71 / 65 | 0 | 87 | 0 | 44 | 22.0 | 7 of 9 |
| 2 | 31,046 | 48 / 50 | 81 | 169 | 1 | 71 | 24.0 | 9 of 9 |
| 3 | 40,706 | 4 / 5 | 195 | 228 | 7 | 96 | 24.0 | done |
| 5 | 73,008 | 4 / 5 | 488 | 348 | 51 | 132 | 24.0 | done |
| 10 | 151,282 | 2 / 0 | 1,466 | 657 | 120 | 194 | 24.0 | done |

Ten-hour totals for that run: gold 163,347 in and 10,510 out; Candles 157 in and 155 out (31 draws: 14 new creatures,
17 duplicates); Idols 676 in and 19 out; Commendations 1,549 in and 0 out; essences 153 in and 33 out. Of 173 runs,
107 were repeats of a dungeon already cleared (the policy farms the highest one, which is Gnomeregan from hour 2).
"Chain" counts the eight chain dungeons and the Proving Grounds.

Where gold comes from: repeat runs 59%, releasing spare copies 16%, first clears 11%, Heroics 6%, dailies 4%. Where it
goes: 30 plus points 5,850, five evolutions 3,700, training 960.

The other eight runs:

| Run | Chain cleared at | Gold held | Idols held | Commendations in | Candles in | Draws (new) | Lost |
|---|---:|---:|---:|---:|---:|---:|---:|
| Kobold, 10 x 1 h, seed 4 | 1.90 h | 165,632 | 724 | 1,469 | 169 | 33 (11) | 1 |
| Murloc, 10 x 1 h | 1.33 h | 278,140 | 999 (the cap) | 2,843 | 176 | 35 (7) | 0 |
| Peon, 10 x 1 h | 1.62 h | 221,545 | 902 | 2,009 | 173 | 34 (11) | 3 |
| Kobold, 5 x 2 h | 1.73 h | 147,426 | 625 | 1,236 | 132 | 26 (11) | 5 |
| Kobold, 2 x 5 h (a weekend) | 1.85 h | 151,858 | 710 | 1,925 | 120 | 24 (12) | 1 |
| Kobold, slow (20 s a turn, 45 s a run) | 2.44 h | 105,515 | 458 | 1,025 | 156 | 31 (14) | 0 |
| Kobold, 5 Candles a day from WoW | 1.64 h | 155,651 | 649 | 1,587 | 208 | 41 (13) | 3 |
| Kobold, spends on everything | 1.80 h | 20,830 | 698 | 1,644 | 165 | 33 (13) | 0 |

The last row is the player who uses every sink: limit breaks, levels past the cap, every Commendation turned into
materials and every material into plus points. That player spends 154,140 of 177,450 gold (plus points 87,750,
training past the cap 53,690, limit breaks 9,000) and all 1,472 Commendations. It takes 368 one-item Quartermaster
purchases and 450 Add point clicks, and it finishes all 90 plus points on all five team members by hour 10.

Per currency:

- **Gold** flows in at 15,000 to 20,000 an hour once Gnomeregan is on farm. An ordinary player has about 10,000 of
  sinks in total. The deep sinks exist and are sized for this income, but they sit behind the Upgrades panel and behind
  hundreds of clicks.
- **Candles** are front-loaded. The addon pays 63 to 71 in the first hour and about 48 in the second (the 123
  one-time Candles), then 0 to 4 an hour. A draw costs 5. So the first evening has 20-plus draws, and from the second
  day a draw takes one to two days unless WoW play feeds the meter. More than half of all draws are duplicates by
  draw 30, because the pool is the same 27 creatures that drop in the dungeons being farmed.
- **Idols** arrive at about 70 an hour (75% a floor). The team's awakenings are done after 15 to 19 Idols; the
  walkthrough's team had none left to unlock at minute 12. The whole collection has about 115 locked awakenings. So 80% of Idols can never be
  used.
- **Commendations** come only from releasing spare copies: 205 to 386 releases in ten hours for 1,000 to 2,800. The
  weekly boss recruit costs 90 to 120, so under an hour of farming buys it.
- **Essences** are the scarce one, and scarce at the wrong time: 0 in hand for the first 20 minutes and at minute 71,
  which is when the team first needs five of one colour to limit break.

## Findings, ranked by player impact

### 1. Two hours of game, then a farm with no goal

Evidence. Chain first clears in the model: Elwynn 0.09 to 0.18 h, Westfall 0.20 to 0.35 h, the Deadmines 0.45 to
0.72 h, Shadowfang 0.63 to 0.97 h, Gnomeregan 1.33 to 2.44 h. The real-UI walkthrough, with a weaker planner, cleared
Blackfathom Deeps at minute 61. Zones (16 stages) and the Proving Grounds fit inside the same two hours. In the base
run hours 3 to 10 are repeat runs: 107 of the 173. `DESIGN.md` pillar 3 says a dungeon takes 5 to 8 minutes. In the walkthrough a lead-up
stage took 25 to 69 s of presentation plus 3 to 11 moves, about 1 to 2.5 minutes, and a main stage 50 to 130 s plus
8 to 23 moves, 2 to 5 minutes.

Why. Mostly arithmetic. The chain is 27 runs (19 lead-up stages and 8 main stages) of 1 to 5 minutes, there is no
stamina by design, and first clears with the day's daily and the zones pay enough XP to arrive at every main stage at or above its
recommended level, so nothing has to be played twice. Five further 3-hour model runs printed the team at each main stage
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\economy\arr_*.txt`): it was within about
one level at Shadowfang (17.4 to 19.0 against 18), Blackfathom (21.0 to 22.4 against 22) and Gnomeregan (23.0 to
25.0 against 24), up to two above at the Stockade, and two to three above at Ragefire Chasm and the Deadmines.

Retries do not slow it down either. Chain main stages went 72 wins in 76 tries across the nine 10-hour runs; even if
all four losses fell on the late five that is 45 of 49. In the five 3-hour runs the late five went 25 of 27. The
targets in `DESIGN.md` are 85 to 95% for the Deadmines and 60 to 85% for the four after it. The sim rows already have
full awakenings and an adventurer, so those are not the difference. What the played teams had that the rows do not is
roster: by Blackfathom one to four evolved members and a 3-star boss in slot 5 (often in its 4-star form), where a
row has the evolved leader and one 2-star recruit. I did not isolate how much of the gap that explains.

Fix. Decide what the long game is before adding breadth: at this pace two more dungeons add 20 to 25 minutes.
(a) Add the played roster as sim rows (the arrival lines above give it per squad) and tune Shadowfang and later
against them. At the target win rates the chain gains perhaps 15 minutes, so this helps the feel more than the length.
(b) Give repeats a purpose inside the chain. Today the recommended level is met by first clears; if first clears paid
about half the XP, each dungeon from the Deadmines on would ask for a few repeat runs (my estimate, not measured),
which is where medals, drops and contracts already pay. (c) Give the cleared-everything player a ladder: Heroic and medal goals on the
"Next:" line with their Candles, and a weekly reason to play the Proving Grounds. (d) Make the level-cap decision that
NOTES says is waiting on the user before #76 and #77 land. In the model every team member is at its cap by the
Stockade, and the team's average (23.0) sits under Gnomeregan's recommended 24 with no way up except a limit break.

### 2. Idols are worthless within 15 minutes, and they are the reward for almost everything

Evidence. 71 unspent after one hour
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-118-home-end.png`), 657 to 999 after ten. The walkthrough's team had nothing left to unlock at minute 12, after 12 Idols; the two
evolutions and a new member later took 3 more.
Yet 18 of 23 Feats pay "1 Idol" (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-49-bounties-feats.png`), every bounty pays one
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-48-bounties-first-board.png`), the veteran's welcome is "8 Idols"
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\veteran\today\vet-today-04-first-open-6s.png`), the Ledger's day 5 is one, the Candle shop sells one for 2 Candles
and the Quartermaster for 6 Commendations (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-16-day0-recruit-quartermaster.png`). Every Results screen
ends on "Idol of Awakening x3. Use them in Team > Upgrades." (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-26-results-01-elwynn-northshire.png`).

Fix. Drop the roll from 75% a floor to one roll a run (about 25% on a stage, 50% on a main stage), which still
finishes a team in the first hour. Take the Idol out of the two shops. Pay Feats and bounties in something scarce:
an essence of the player's choice, or a Candle for the dungeon Feats. Remove the Idol line from Results once every
creature on the team is fully awakened.

### 3. Gold piles up because its sinks are hidden and slow

Evidence. 151,282 gold idle at hour 10 against 10,510 spent. In the walkthrough gold went from 21 at minute 40 to
6,597 at minute 71, the moment the team hit its cap and Train went grey
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-119-team-end.png`). The "Next:" line then said "2,427 gold to spend" and "2,973 gold to spend: buy Supplies or train your team"
on two Homes in a row while Train was disabled for all five members
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-106-home-after-21-blackfathom-forgotten_pool.png`). The spend-everything player does drain it, with
818 clicks.

Fix. Make the next sink visible when the last one closes. When a team member is at its cap, the Train button's place
should say what a limit break needs ("Limit break: 5 Cinder Shards, 1,000 gold. You have 0."), and the gold nudge
should name a sink that is open. Add "x10" and "Max" to Add point and a quantity to Quartermaster purchases. Then
revisit prices: 1,000 and 2,000 gold for a limit break is four minutes of Gnomeregan.

### 4. The veteran is told about two of seven changes

Evidence. The alerts name the Rank and the Feats (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\veteran\today\vet-today-02-first-open-1s.png`,
`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\veteran\today\vet-today-04-first-open-6s.png`). Nothing mentions Ragefire Chasm and the Stockade (two dungeons
inserted mid-chain), the four open zones, the 14 back-filled stages worth 14 Candles, the daily dungeon, the Bounty
Board, or the Quartermaster. Home opens scrolled past the Dungeons header onto Elwynn, Westfall and Ragefire
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\veteran\veil\vet-veil-07-home.png`); the zones are 12 cards down (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\veteran\today\vet-today-14-home-list-09.png`).
The "Next:" line says "Kobold Tunneler can evolve!". Team then queues four one-time hints in a row (helper, badges,
awakenings, assists), and the awakenings hint goes to a player whose creatures are all fully awakened.
A player away for 14 days gets 0 of 3 Rested runs, because an old save has no logout time.

Fix. One "While you were away" page on the first open of a migrated save, in the Ledger's frame and before it:
"2 new dungeons: Ragefire Chasm, the Stockade. 4 zones open. 14 stages to win, 1 Candle each. A daily dungeon.
Weekly bounties. Rank 34: +6 Candles." Each line a link. Give a migrated save three Rested runs. Skip a hint for a
system the save has no use for.

### 5. The level cap arrives at minute 60 and nothing says what comes after

Evidence. `C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-110-results-23-stockade-long_hall.png`: all five XP bars read "Max level" on the first
defeat of the hour. The team is 25, 25, 15, 20, 20: the Kobold Vermin is a 1-star that stops at 15, which a new player
cannot know when they keep the starter squad. (The bot never swapped in the 3-stars it had recruited; a player who
does gets a few more levels of room. The model, which does swap, has every member at its cap by the Stockade, at
1.0 to 1.8 hours, and a flat team level from hour 2.) Train is off, XP is thrown away, and the next step (a limit break)
needs five essences of one colour when the player holds none and has never seen one drop from a chain dungeon
(they drop only on repeat clears and in dailies).

Fix. Show the cap on the card before it bites ("Lv 15 / 15" in a warning colour, and "evolve to raise the cap" in the
Vermin's detail, which already lists what the evolution needs). Let first clears drop essences from Shadowfang on, so
the first limit break is reachable when it is first wanted. Add a "Next:" goal for it.

### 6. The first thing a new player sees on Home is a login-bonus page

Evidence. `C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-05-first-home-ledger.png`: the Ledger covers Home before the player has seen it or played a
move. Its seven cells name potions, an essence, an Idol and elixirs, none of which mean anything yet.

Fix. Stamp the first line after the first win. On later days, play the stamp inside a banner in the daily row and open
the full page on a click; a modal each morning for 250 gold is more ceremony than the reward carries.

### 7. Twenty systems in 25 minutes

Evidence. The walkthrough table. By minute 4, after one three-floor run, the player has two Team hints
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-30-team-hint-1-45.png`), an Upgrades panel that explains limit breaks and plus points to a level 2
creature (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-33-team-upgrades-panel.png`), a helper picker with sharing, "Ask again" and "Friends"
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-35-helpers-panel.png`), and a gold nudge. Before any run, Recruit already has three tabs with nothing
affordable, including a Quartermaster that prices things in a currency the player has never heard of
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-16-day0-recruit-quartermaster.png`), and Bounties has a 23-row Feats list. Targets on Home grow from
47 to 61 in the hour, on Team from 43 to 65.

Fix. Open systems when they pay off, the way #53 already does for badges and assists: the Quartermaster tab with the
first spare copy; Bounties after the Elwynn clear; the daily banner when a tier is open, where today it sits locked
for ten minutes saying "opens after Westfall" (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-46-home-after-04-elwynn.png`); the Upgrades panel as
its Awaken section alone until a material is held; the helper picker's Friends and Share rows after the first borrow.

### 8. The "Next:" line gives advice that is stale, blocked or beside the point

Evidence. It showed the gold nudge on 10 of 27 Homes, starting after the first run with 405 gold
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-27-home-after-01-elwynn-northshire.png`), because the threshold is a flat 300 and the Ledger pays 250
on day one. It told a capped team to train (finding 3). From the Stockade on it said "Blackfathom Sea Witch can
evolve!" about a bench creature, ahead of the next stage. (It stayed for five Homes only because the bot does not
evolve bench creatures; the point is the order, an evolution of a creature that is not on the team outranking the
next stage.) It reads "Next: Next stage: Northshire Valley"
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-07-first-home.png`). It has no goal for 71 Idols, for 5 Candles in hand, for an unplayed daily, for an
unopened Bounty Board or for a zone. For the veteran it leads with a bench evolution over two new dungeons.

Fix. Order: the next stage or dungeon; then one line for whatever is unspent and spendable right now (Candles for a
draw, Idols with a locked awakening on the team, gold only when the team is under the next stage's level and can
train); then today's daily; then evolutions of creatures on the team. Drop the doubled word ("Next: Northshire Valley,
stage 1 of 4 in Elwynn Forest.").

### 9. Rank goes up on almost every run, so it stops meaning anything

Evidence. A rank-up on 22 of 26 runs. Rank 6 after Hogger, 14 after Westfall
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-64-results-08-westfall.png`), 40 at minute 71. The model: 44 at one hour, 96 at three, 194 at ten.
The last milestone is Rank 100, reached before hour 4. The rank-up line takes the first news slot on Results each
time and pushes real news into "and 2 more".

Fix. A steeper curve. `50 + 12 x (rank - 1)` needs 6,322 EXP for Rank 30 while one Gnomeregan repeat pays
1,640; a quadratic term that puts Rank 30 near hour 10 fits PAD's rank better. Show the rank line on Results only when
the rank unlocks something.

### 10. A borrowed helper never goes home

Evidence. The picker says "Borrow a creature for your next run and use its leader skill. It goes home after the run."
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-35-helpers-panel.png`). The Kobold Vermin borrowed at level 2 at minute 4 was still slot 6 at
minute 71 beside a level 25 leader (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-118-home-end.png`). `UI/Data/Helpers.lua` keeps the adventurer
pick in a local with the level it had when picked; nothing clears it after a run. `DESIGN.md` says the adventurers
sit "at about the dungeon's recommended level", which is true only at the moment of picking.

Fix. After a run, re-pick the same adventurer at today's level, or clear the pick and let Home's slot say "Pick a
helper". Either way make the sentence true.

### 11. Home: what competes, and a calmer order

Counts (`review78_count.mjs`):

| Profile | Home strings | Home hover or click targets | Team strings | Team targets |
|---|---:|---:|---:|---:|
| New player, first Home | 60 | 47 | 58 | 43 |
| New player after an hour | 79 | 61 | 76 | 65 |
| Veteran, today | 75 | 66 | 78 | 68 |
| Veteran, Winter Veil | 77 | 67 | 78 | 68 |

The veteran's Home in Winter Veil (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\veteran\veil\vet-veil-07-home.png`) has fourteen blocks asking for attention:
the rank bar, the Candle balance, the "9 more / 4 more" chips, Supplies with three slots, gold, the daily banner, the
event banner, three dungeon cards (each with a stage chip, a Normal/Heroic switch, four medals, three drop chances, a
status line and a button), the contract panel, the "Next:" line, the helper hint, the team tabs, the team panel with
six cards and six awakening chips, and two paragraphs of leader and helper text. A new player's first Home also
carries a medals legend for medals they cannot earn for ten minutes and a locked contract line for twenty
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-07-first-home.png`).

The window is 400 x 660 and Home is doing three jobs: choosing a run, managing the team and reading news.

A calmer order, top to bottom:

1. One "today" strip: daily, event and Ledger stamp as three small chips, each opening its panel.
2. The "Next:" line directly under it, as the one thing in gold.
3. The list, opened on the card "Next:" points at. Cards lose the drop percentages and the medal row to the tooltip
   and the stage list, which already has them.
4. The team as one row of six cards with HP and move time. The leader and helper paragraphs move to the card
   tooltips. Edit team stays.
5. The contract becomes a chip on the team row ("Contract 2/3") that opens the picker.
6. Supplies stays in the header. The medals legend and the "Pick a dungeon" paragraph go.

That takes a new player's Home from 60 strings to about 30 without removing a feature.

### 12. Spare copies turn into a chore, and their currency undercuts the draw

Evidence. 205 to 386 releases in ten hours. A weekend session reaches 180 creatures in hand before releasing
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\economy\kobold_2x5_s1.txt`). The veteran's Release list is 39 rows that all read "Kept"
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\veteran\today\vet-today-30-team-release.png`). A 3-star boss costs 90 to 120 Commendations at the Quartermaster,
which is 35 to 50 minutes of Gnomeregan repeats, against an average of about 8 draws (40 Candles) for a 3-star from
the machine and five wins for a 3-star contract.

Fix. A setting "Release spare copies as they arrive", on by default once the player has released once. In the
Release list show releasable copies first and fold the kept ones. Price the weekly boss so it is a week's goal:
with income at 100 to 280 an hour, 600 is closer than 120.

### 13. Results is dense but readable; three things make it noisier than it needs to be

Evidence. `C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-45-results-04-elwynn.png` has 24 lines in nine groups and a Feat alert beside it, and it
still reads top to bottom. The noise: the rank line on every screen (finding 9), the Idol line on every screen
(finding 2), and a Feat alert that plays over the reveal for a reward of "1 Idol". Alerts do not stack: they queue,
one at a time, 3.6 s each, and the most seen after one run was two (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-66-toast-08-westfall-1.png`,
`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-67-toast-08-westfall-2.png`). That part works.

Fix. Findings 2 and 9, and hold Feat alerts until the Results reveal has finished.

### 14. Contracts complete every eight minutes and each one asks for a pick from 63 rows

Evidence. Seven contracts picked in the first hour. The picker lists 63 creatures by rarity and name with no filter
(`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-69-contract-picker.png`); NOTES already lists the missing filter. A 2-star needs 3 victories and a
stage win takes two minutes.

Fix. "New only" on by default, and "Same again" on the completed line. Or count main-stage wins only, which makes a
contract a goal again.

### 15. Bounties do nothing until the player happens to open the tab

Evidence. `Bounties.active` only counts play once a board exists, and a board is posted by the first visit
(`DESIGN.md`, "Bounty Board"). Nothing on Home points there. When the walkthrough came back at minute 12, two of three
posters were complete with no alert in between (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-48-bounties-first-board.png`).

Fix. Post the first board with the Elwynn clear, put an alert on a completed poster, and show "Bounties 2/3" on the
nav button.

### 16. Bug: the "N more" chips run under the Supplies button once the third supply slot unlocks

Evidence. `C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-118-home-end.png` and `C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\veteran\today\vet-today-14-home-list-09.png`: "8 more" and
"4 more" overlap the Supplies icon. `UI/Screens/Home/List.lua:24` computes the free stretch for two slots
(`SUPPLIES_LEFT`); `Home/Screen.lua:337` moves the button 23 px left for the third slot, which Rank 20 grants at about
minute 40.

Fix. Read the button's left edge, or use `loadoutMax()` in the constant. `textfit.mjs` does not see it because both
strings fit their own boxes.

### 17. Naming and consistency

- "Rank" is two things: Adventurer Rank 34 in the title bar, and "Best rank A" and "Earn S rank" for the Proving
  Grounds. Call the second "grade".
- Essence, material and "Evolution material" are the same five items: the Ledger says "an essence", the shop says
  "Materials", the Quartermaster says "Evolution material", Upgrades says "any material counts", the keys say essence.
  Pick "material" and use the item names.
- "Dungeons" is the nav button, the screen title, the section header ("Dungeons 9") and the button that closes the
  daily panel (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-74-daily-panel-open.png`). The last one should read "Back".
- Slot 6 is captioned "+ Helper", "Helpers", "Helper" and "Borrowed" on different screens and states.
- Quartermaster buttons read "Buy 15" with no currency word or icon, on a screen whose title bar shows Candles. Write
  "15 Commendations" or add an icon. The only explanation of how to earn Commendations is the tab's tooltip.
- The Recruit nav tooltip (`UI/MainFrame.lua:526`) names the draw and the shop and leaves out the Quartermaster.
- The helper hint and the helper line say the same thing twice on one screen
  (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-27-home-after-01-elwynn-northshire.png`).
- The Candle balance tooltip says "You earn Candles by playing WoW" first. In the first two hours 100% of them come
  from the addon.

### 18. Where the game and DESIGN disagree

- Pillar 3, "A dungeon takes 5 to 8 minutes": measured 1 to 2.5 for a stage and 2 to 5 for a main stage (finding 1).
- "Borrowed for one run": it stays (finding 10).
- Candle sizing, "about one draw an hour, the draw stays the thing worth saving for": the addon pays 13 draws in the
  first hour and then almost none.
- #54's tuning ("a normal player arrives at each dungeon near the old fully-unlocked win rates") assumes awakenings
  unlock over the chain. The team was fully unlocked at minute 12, before Westfall's first stage.
- NOTES says save version 10 and S from 1,975 points; the code is at 11 and 2,015 (`Core/Save.lua:9`,
  `Content/Dungeons.lua:590`). The wave 7 brief lets #76 bump the save "to v11", which is taken: it will need v12.

### 19. Small things

- The starter screen shows a Candle balance of 0 before Candles exist for the player (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-01-starter.png`).
- "Ten in a row" paid on the tutorial run in the walkthrough, with "Best combo 13" on Results
  (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-26-results-01-elwynn-northshire.png`). Eight headless first runs gave a best of 4 to 6, so it is
  rare. I did not check how many of the 13 came from the drag and how many fell in afterwards.
- The veteran's Elwynn card offers three level 1 stages to a level 20 team for a Candle each
  (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\veteran\today\vet-today-17-stages-elwynn.png`). It is 14 runs of about 90 s for 14 Candles. Fine as it is if
  finding 4's page says so.
- Recruit reopens on the last tab used, so a player who looked at the Quartermaster lands there when they come to draw.

### 20. What works and should not be touched

- The four tutorial hints arrive one a move and sit clear of the enemies (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-22-tutorial-move-1.png`).
- The defeat recap names the hit, its share of HP and two concrete counters
  (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-110-results-23-stockade-long_hall.png`).
- The stage list and the daily panel are the clearest screens in the game
  (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\veteran\today\vet-today-17-stages-elwynn.png`, `C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\newplayer\np-74-daily-panel-open.png`).
- The Candles line on Results says what each Candle was for.
- The migration: nothing lost, nothing paid twice and no error for the veteran's save on both dates. `oldsaves.mjs`
  passes all 48 of its cases on this tree.
- Alerts queue and never stack.

### 21. Tooling note

The Ledger's header icon, the zone emblems and cards, the event icon and several zone recruits draw as pink checkers
in every screenshot (`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-b7f516c4-930455a572a92551\_scratch\review78\veteran\today\vet-today-14-home-list-09.png`). `python -I tools/check_paths.py` reports 749
paths checked and 0 missing, so the client has them; the emulator's `client-art` export predates waves 5 and 6. Rerun
`tools/qa/export_used_art.py` before anyone reviews those screens by eye.

## The top 10 changes, by player impact

1. Decide the long game before adding dungeons: tune Shadowfang and later against played rosters, give repeats a
   purpose inside the chain, and settle the level cap for content above 25 (finding 1).
2. Cut Idol drops to one roll a run and stop paying Idols for Feats, bounties, the Ledger and in both shops
   (finding 2).
3. Surface the gold sinks when Train closes, and add "x10 / Max" to plus points and a quantity to the Quartermaster
   (finding 3).
4. Add a one-time "While you were away" page for migrated saves, with Rested runs (finding 4).
5. Make the first limit break reachable at the cap: essences from first clears, a cap warning on 1-star starters
   (finding 5).
6. Move the Ledger off the first Home and out of a daily modal (finding 6).
7. Stage the systems: Quartermaster, Bounties, the daily banner and the full Upgrades panel open when they first pay
   off (finding 7).
8. Rework the "Next:" line's order and wording, and give it goals for unspent Candles, Idols and the daily
   (finding 8).
9. Steepen the Rank curve and show the rank line only when it unlocks something (finding 9).
10. Fix the two bugs players will hit in the first hour: the stale helper and the header chips under Supplies
    (findings 10 and 16).

Next in line: the Home layout in finding 11, auto-release and the boss price in finding 12.

## Checks run on this tree

- `bash scripts/test.sh`: 803 passed, 0 failed.
- `node tools/qa/scenarios.mjs`: all 103 scenario rows passed, no failed check.
- `node tools/qa/textfit.mjs`: "TEXT FIT: nothing cut off".
- `node tools/qa/oldsaves.mjs`: all 48 cases passed (save v1 to v10, the first, veteran, heroic, pending and helper cases).
- `python -I tools/check_paths.py`: 749 paths checked, 0 missing.
- The three review scripts ended with no Lua error.

## To reproduce

```sh
node tools/emulator/build.mjs
node tools/qa/review78_newplayer.mjs _scratch/review78/newplayer     # about 20 minutes
node tools/qa/review78_veteran.mjs _scratch/review78/veteran         # about 5 minutes
node tools/qa/review78_count.mjs
bash scripts/lua.sh tools/qa/review78_economy.lua kobold 10x1 1       # about 2 minutes; see the file header for plans and knobs
SINKS=1 bash scripts/lua.sh tools/qa/review78_economy.lua kobold 10x1 1
```
