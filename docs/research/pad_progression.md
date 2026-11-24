# PAD progression and "more levels": research for the next waves

Purpose: the factual groundwork for "the progression implementation so we have more levels like PAD does", and for
later passes that mirror Puzzle & Dragons (PAD) systems with WoW twists. It has five parts:

1. PAD's systems today, with sources.
2. What Puzzles & Peons has today, with `file:line` references (base: `95a9365`, origin/main).
3. A mapping table: PAD system, do we have it, a WoW analogue, cost and dependencies.
4. A content inventory for more levels: Classic zones and dungeons for a level 1 to 30-ish curve, what art and
   enemies we already have for each, and what each needs.
5. A suggested order for the work, derived from the four parts.

No game code changed. Companion docs: `pad_difficulty.md` (PAD's entry difficulty and the April 2026 Stage Dungeon
renewal, which this file builds on and does not repeat), `pad_ui.md`, `curator_economy.md`, `assets.md`.

Tags, as in `pad_difficulty.md`:

- **[S n]**: confirmed by source n in the list at the end of part 1.
- **[PD n]**: confirmed by source n of `pad_difficulty.md`.
- **(recall, unverified)**: general knowledge of the game, no page read this pass.
- **(derived)**: our inference, not a PAD fact.

## 1. PAD's systems today

### 1.0 Source quality (read first)

- Every page came back through a fetch tool as a summary, official NA posts included, so quoted text may differ slightly
  from the source. Japanese guides are marked **[JP]**; their numbers went through the tool's translation.
- Three pages behind the numbers part 3 leans on were fetched a second time and their key lines read verbatim: the
  GameWith stage guide [S3] (rank gates, the stone totals), the July Quest post [S11] and the kamigame weekday list [S4]
  (Monday to Friday verbatim; Saturday and Sunday only in summary).
- Game8 pages all carry a "2025-11-20" stamp, but their content is older (their Normal list still shows the floor
  lengths cut in Nov 2022). They are labelled "content older".
- Unreachable this pass, as in earlier passes: pad.fandom.com (402), puzzledragonx.com (DNS), web.archive.org and Reddit
  (blocked), altema.jp and namu.wiki (403), pad.chesterip.cc (a JS app, title only). Nothing below comes from them.
- Dates: posts that show a month and day but no year get the year from the URL suffix (`-2604` = April 2026).

### 1.1 The dungeon catalogue

The big change: **Ver.23.0 (Apr 15, 2026) replaced Normal and Technical Dungeons with Stage Dungeons, unlocked by player
rank** [S1; PD 1]. Ver.21.7 (Oct 2024) had already filed Normal and Technical under "Stage" and moved Quest dungeons under
Special [S2].

| Tab or type | What it is | Permanent or rotating |
|---|---|---|
| Stage (Stages 1 to 5) | The main progression: 5 stages of 10 dungeons, 50 in all [S20, JP]; free stamina until a floor's first clear [S1] | permanent |
| Stage: Arena, Arena 2 | The old endgame colosseums regrouped (Annihilation Extreme Colosseum, Shura's Realm, Dimension of the Mystic, Unknown Nova and others), 2 to 12 floors each [S3, JP] | permanent |
| Stage: "Extreme Boss Rush!" | Where the old Descended and No Continues challenge sets went [S1] | permanent |
| Special: weekday dungeons | One per weekday, each for one kind of material (1.5) [S4, JP] | weekly rotation |
| Special: weekday Arenas | 7, one per weekday, 99 stamina, 10 battles [S4, JP] | weekly rotation |
| Special: utility | "+ Points Cave" (always on) [S5], "TAMADRA Infestation!", "Training Dungeon!" [S6] | permanent |
| Special: Limited Time Dungeons (LTD, the old "guerrilla") | Short daily windows: 3 hours a day in 2024 [S8], 2 hours in 2025 [S6]; an in-game LTD schedule since Feb 2025 [S9] | rotating |
| Special: Descended | Rotating boss dungeons, often with a rule ("-No Dupes", "-Solo") [S6] | rotating |
| Special: seasonal and collab | Event-bound, 1 to 3 weeks; the Feb 2026 New Year had 6 dungeons and a 10-level event Quest [S7] | rotating |
| Quest (monthly) | Lv1 to Lv10 for the month plus a harder "Battle! EX Rush!" from mid-month [S11] | monthly |
| Story | Fixed-team chapters that chain [S12]; rank 20 [S29, JP] | permanent |
| Ranking (Tournaments) | About a week; best score across clears, fixed team, no continues; top 5% get a crown [S13]; rank 120 [S14, JP] | rotating |
| Multiplayer (co-op) | Halves the stamina to enter [S16, JP]; NA unlock moved from rank 6 to 50 in Oct 2024 [S2] | permanent |
| Expedition (new in 2026) | Send a team away on a timer instead of playing; Explorer Rank 50 [S18] | permanent |
| Dungeon Shop (Feb 2025) | Buy select time-limited dungeons with coins, including rank-EXP and evo-material ones [S9] | permanent |

Not found under these names on any page this pass: "Dungeon of Awakening", "Pengdra Village", "Tamadra Village" (a 2018 guide
mentions a Tamadra Village [S19], old). Today's equivalents are TAMADRA Infestation [S6], + Points Cave [S5] and the weekday
material dungeons [S4].

### 1.2 How a main progression dungeon is built

**Today (Stage Dungeons, since April 2026):**

- 5 stages x 10 dungeons = 50, plus Arena and Arena 2 [S20, JP].
- Unlock by rank, read verbatim on GameWith [S3, JP]: Stage 1 at ranks 1 to 199, Stage 2 200+, Stage 3 300+, Stage 4 400+, Stage 5 500+,
  Arena 600+, Arena 2 700+. Whether a stage also needs the previous one cleared: not on any page (unverified).
- Shape: Stage 1's Tower of Departure has 3 floors and the other nine 5 floors each, with 3-battle floors and a 5-battle final
  floor; stamina rises from 3 to 8 in Stage 1 and 10 to 13 in Stage 2 [PD 13]. Stage 4 is 10 dungeons, mostly 5 floors (about 46
  floors) [S3]. Stage 5 is boss dungeons of 1 floor at 99 stamina and 10 battles, a 6-floor Super Boss Rush and the Dragon
  Secret Realms [S3, S20].
- Stage 1 names (Tower of Departure, Vulcan Volcano, Neptune Glacier, Giant's Tower and others) are the old first Normal
  dungeons [S20; PD 19]. (derived) Stages 1 to 3 are mostly old Normals and 2 to 5 old Technicals, regrouped.

**History (Normal and Technical, until April 2026):**

- About 50 Normal dungeons with 188 sub-dungeons (3.76 each) and 72 Technical with 270 (3.75 each) [S21, undated fan database].
- Game8's Normal list (content older) [S22, JP]: the first 7 dungeons have **3 floors** (two short floors and a boss floor:
  Tower of Departure is Tower Entrance, Departure Room, First Trial at 3 / 3 / 5 stamina, 35 / 40 / 100 EXP); then **5 floors per
  dungeon**; stamina per floor climbs 3 to 5, then 5 to 7, 7 to 11, 9 to 12, 10 to 15, 13 to 17, and 30 to 120 in the
  "Legendary" and Arena endgame.
- NA numbering: Normal ran "Stage 1-1: Departure Tower" to "Stage 3-14: Legendary Earth" in 2022 [S23]; Technical "Stage 1-1"
  to "3-10" plus "EX 1-1" to "EX 2-10" in 2025 [S6].
- Unlocks: Technical at rank 10 (2021) [S15], rank 50 from Oct 2024 [S2]. Floor N opening floor N+1, and the last floor opening
  the next dungeon, is the usual description, but no page this pass states it (recall, unverified).

### 1.3 First-clear rewards and scoring

- **Today:** first clears of the Stage Dungeons pay **61 Magic Stones** [S1]: 50 across Stages 1 to 5 and 11 across the Arenas
  [S20, JP]. (derived) That is about 1 per dungeon, not per floor; no page gives a per-dungeon number.
- A permanent **Stage Dungeon Quest** (it replaced the Novice Quest): 100 stones and 2.5M Monster Points [S1].
- Achievement rewards for Arena clears without continues: 225 stones and 2.7M MP per the Ver.23.0 post [S1]; GameWith lists
  150 achievement stones instead and a grand total of 386 stones and 5.2M MP that its own parts (61 + 100 + 150 = 311) do not add
  up to [S3, JP, read verbatim]. The official 225 reconciles it: 61 + 100 + 225 = 386 stones and 2.5M + 2.7M = 5.2M MP
  (derived), so GameWith's "150" looks like a typo or an older figure.
- **History:** Normal first clears paid stones (reset once, in Mar 2022, so they paid again) [S23]; a 2018 guide reads it as 1
  stone per dungeon [S19, old]. Technical floors paid 10,000 MP per first clear (2024) [S12, S24]. Story Dungeons pay 1 stone per
  first-clear floor; Sonia's Chapter adds 100 for the full clear (121 in all) [S17, JP; S12].
- **Score:** Ranking tournaments score the best clear (time and skill-clear deductions) and crown the top 5% [S13]. Older
  score dungeons graded S to C with a prize per grade [S19, old]. No S rank on today's Stage dungeons was found (unverified).

### 1.4 Player Rank

- Rank-ups may raise "Stamina, Cost, Friend slots", not each every time; friend slots stop at 50 from rank [S26].
- One more saved team per 100 ranks (rank 1100 = 17 teams) [S16, JP].
- Rank-up refills stamina (old guide) [S19]; current behaviour unverified.
- Stamina: 1 point per 3 minutes in JP since Jan 2016 [S28, JP]; NA's current rate unverified. 1 stone refills; 2 free video
  refills a day [S17, JP].
- Rank EXP: from clearing dungeons, and far faster than stamina: Tower Entrance 3 stamina = 35 EXP [S22]; a Monday Arena run,
  99 stamina = 2.3M EXP [S4, JP]. Boosted by rank-EXP leader skills, a pass, a badge and a "double EXP" video twice a day
  [S14, S16, S9]. 4.4 billion EXP to rank 1000; no cap since about 2023 (players above 2000) [S16, JP].
- Rank gates: Technical and co-op (rank 10 JP, 50 NA), Story 20, a friend's leader as helper 40, Trade 110, Ranking 120 [S14, JP];
  Stages at 200 / 300 / 400 / 500, Arenas at 600 / 700 [S3, JP]. Rank 120 takes about a day [S14, JP].
- Rank rewards: 1 stone at ranks 150, 200, 250, 300, 400, 500; 1 per tier from 600 to 1000; 10 each at 1050 to 1200 [S25, JP;
  S14, JP]; rank-gated "Memorial" egg machines at 150, 250, 500, 700, 800, 1000, 1100 [S14, S16, JP].
- Max stamina, team cost and friend slots by rank today: **no table found** (unverified). The only numbers are a 2018 guide's
  (50 stamina at rank 66, 100 at 167, 200 at 367) [S19, old].

### 1.5 Daily and rotating dungeons, fodder and fusion

- **Weekday dungeons** (kamigame, updated 2026-07-24; Mon to Fri read verbatim) [S4, JP]: Monday a high-EXP dungeon "suited to ranking up"
  (it also drops metal dragons in its Arena); Tuesday Keepers evo materials; Wednesday Masks; Thursday Dragon Fruit and a
  rare Diamond Dragon Fruit; Friday Lits; Saturday Rare Stones and Sunday coins (about 1.7M per run) from the summary only.
  Each weekday also has an Arena (99 stamina, 10 battles); Sunday's drops Gold Dragons [S4, JP].
- Older NA pattern: Metal (Mon), Ruby, Sapphire, Emerald and Gold dragons through the week, Keepers, Masks, Dragon Plants and Spirits
  [S19, old].
- **LTDs** of an hour or so: Metal, Gold, Ruby, Sapphire and Emerald Dragon "Carnivals", Points Paradise, Jewel Rush [S8]; clear
  rewards such as 13 King TAMADRA a period [S6].
- **XP fodder**: King Metal Dragon gives 1,000,000 EXP (1,500,000 to the same attribute), Super King 1.5M (2.25M), Noel Dragon
  4M (6M) [S30, JP]. Same attribute x1.5; Great Success x1.5 and Super Success x2 [S30, S32, JP]. Fusion costs coins:
  "(base level) x 100 x (number of fodder) + (pluses fused) x 1,000" [S33, JP, 2018 updated 2021]. A King Metal Dragon sells for
  1,000,000 coins [S31, JP].
- **Modern shortcut**: EXP Stock (from selling and from dungeons) feeds "Max Enhance", which takes a monster to max level, skill and
  Super Limit Break in one step [S12].

### 1.6 Box, selling, Monster Points and exchange

- Box cap 22,000 since Dec 3, 2024 (was 20,500) [S36]; +5 slots per Magic Stone [S34], or by video [S36]. A 2018 start of 100 [S19, old].
- Selling is final [S26]; it pays coins and EXP Stock [S12].
- Monster Points from selling and event quests, cap 9,999,999 [S37, JP]. The MP shop is a price ladder: 1,000 for basic evo
  materials, 3,000 Tamadra, 25,000 a latent, 100,000 rare stones, 300,000 the "MP dragons", up to 5,000,000 four endgame monsters
  [S37, JP, Nov 2026].
- Monster Exchange trades monsters or medals for monsters, for example event-medal exchanges during Super Godfest [S38].

### 1.7 Login bonuses, quests, achievements

- **Cumulative login stones** (JP, Nov 2026): 3 on day 10, 5 on day 30, 5 on day 60, 10 on day 100, 5 on day 150, then 5 every 50 days
  and 10 every 100 [S17, JP]. A consecutive-day coin bonus existed in 2018 [S19, old]; whether it still does is unverified.
- **Login Stamps** (since Dec 2023): event rewards by days logged in during an event, up to 100 stones in the Feb 2026 New Year
  [S9, S7]. **A video stone** once a day since Oct 2024, about 30 a month [S9, S17].
- **Monthly Quest** [S11, read verbatim; the July 2025 issue]: "All 10 floors from Lv1~Lv10"; "Get up to 120 Magic Stones through
  Quest Level Rewards and Quest Rewards"; Quest Level rewards are 5 stones a level, 100 at Quest Level 20; a high-difficulty
  "Battle! EX Rush!" from mid-month.
- **Event Quests** (since Oct 2024): missions give Quest Points, which raise a Quest Level that pays stones [S39]; about 10 stones an
  event [S7, S6].
- **Achievements** (before Ver.23.0, content older): Beginner (monster book at 50 to 250 owned, rank 150 to 500: 1 stone each),
  Maniacs 1 to 3 (1, 5 and 10 stones per tier); 371 stones in all [S25, JP]. Ver.23.0 changed the sets [S1].

### 1.8 The first hours, and what brings a mid-game player back daily

- **First hours**: a five-part tutorial (controls, helpers, team and fusion, attributes, skills and egg machines) [S40]; one pull
  during it and 50 stones by mail after [S29, JP]; a mailed Beginners Support Team [S9]; Stage 1 is free until first clear and
  pays about a stone a dungeon (derived from the total) [S1, S20]; the Stage Dungeon Quest pays 100 more [S1]; Story Dungeons from rank 20 (Sonia's Chapter,
  121 stones) [S29, S17, JP]; Master Fagan's Training with a fixed team per floor [S24]. Rank 120 in about a day [S14, JP].
  (derived) After a day or two the stage gates (200, 300...) become a rank grind.
- **Daily hooks**: stamina that refills (3 min a point) plus 2 video refills [S28, S17]; the daily video stone [S9]; the
  weekday dungeon and Arena of the day [S4]; LTD windows with clear rewards [S8, S6]; the monthly Quest's 120 stones [S11];
  weekly Ranking crowns [S13]; Godfest at 10 stones a pull [S38]; long goals in rank milestones, achievements and the MP shop
  [S25, S37]. No session or retention numbers were found.

### Sources for part 1

Official NA (puzzleanddragons.us):

- S1 Ver.23.0 Update, Apr 15 [2026]: https://www.puzzleanddragons.us/single-post/ver-23-0-update-2604
- S2 Ver.21.7 Update, Oct 24, 2024: https://www.puzzleanddragons.us/single-post/ver-21-7-update-241023
- S5 + Points Cave, May 6, 2019: https://www.puzzleanddragons.us/single-post/2019/05/06/-points-cave-and-super-points-cave-arrive
- S6 Rank Up Support Event, Mar 2025: https://www.puzzleanddragons.us/single-post/rank-up-support-event-250317
- S7 PAD New Year Returns, Feb 2026: https://www.puzzleanddragons.us/single-post/pad-new-year-returns-2602
- S8 Popular LTDs for 3 hours daily, Jul 2024: https://www.puzzleanddragons.us/single-post/popular-limited-time-dungeons-available-for-3-hours-daily-240723
- S9 Guide to recent major updates, Feb 2026: https://www.puzzleanddragons.us/single-post/perfect-for-returning-new-players-a-guide-to-recent-major-updates-2602
- S11 July Quest, Jul 2025: https://www.puzzleanddragons.us/single-post/july-quest-new-dungeons-arrive-2507
- S12 Major Updates in the Last 3 Years, Mar 2024: https://www.puzzleanddragons.us/single-post/major-updates-in-the-last-3-years-240305
- S13 Harvest Havoc Tournament, Nov 2025: https://www.puzzleanddragons.us/single-post/harvest-havoc-tournament-2511
- S15 0 stamina for select dungeons, Oct 2021: https://www.puzzleanddragons.us/single-post/play-select-dungeons-at-0-stamina-cost-3
- S18 How to play Expedition Dungeons, Jun [2026]: https://www.puzzleanddragons.us/single-post/how-to-play-expedition-dungeons-2606
- S23 Ver.19.9 Update, Mar 2022: https://www.puzzleanddragons.us/single-post/ver-19-9-update
- S24 Super Beginner Support Event, Feb 2024: https://www.puzzleanddragons.us/single-post/super-beginner-support-event-240226
- S26 FAQ: https://www.puzzleanddragons.us/frequentlyaskedquestions
- S34 Ver.18.8 Update, Mar 2021: https://www.puzzleanddragons.us/single-post/ver-18-8-update
- S36 Monster Box expansion notice, Dec 3, 2024: https://www.puzzleanddragons.us/info/notice-regarding-monster-box-size-expansion/241202
- S38 Super Godfest, Dec 2025: https://www.puzzleanddragons.us/single-post/10-magic-stones-super-godfest-2512
- S39 How to play Event Quest, Oct 2024: https://www.puzzleanddragons.us/single-post/how-to-play-event-quest-241023
- S40 Tutorial Overview, Sep 2021: https://www.puzzleanddragons.us/single-post/tutorial-overview

Japanese guides:

- S3 GameWith, Stage Dungeon guide, 2026-11-24: https://xn--0ck4aw2h.gamewith.jp/article/show/549596
- S4 kamigame, weekday dungeons, 2026-07-24: https://kamigame.jp/puzzle-dragons/%E3%83%80%E3%83%B3%E3%82%B8%E3%83%A7%E3%83%B3/%E6%9B%9C%E6%97%A5%E3%83%80%E3%83%B3%E3%82%B8%E3%83%A7%E3%83%B3/index.html
- S14 kamigame, rank-up guide, 2025-06-13: https://kamigame.jp/puzzle-dragons/%E3%81%8A%E5%BD%B9%E7%AB%8B%E3%81%A1%E6%83%85%E5%A0%B1%E3%83%BB%E3%82%B3%E3%83%A9%E3%83%A0/%E3%83%A9%E3%83%B3%E3%82%AF%E4%B8%8A%E3%81%92.html
- S16 Game8, rank guide (content older): https://game8.jp/pazudora/36622
- S17 kamigame, Magic Stone guide, 2026-11-21: https://kamigame.jp/puzzle-dragons/%E3%81%8A%E5%BD%B9%E7%AB%8B%E3%81%A1%E6%83%85%E5%A0%B1%E3%83%BB%E3%82%B3%E3%83%A9%E3%83%A0/%E9%AD%94%E6%B3%95%E7%9F%B3.html
- S20 AppMedia, Stage Dungeon list, 2026-10-11: https://appmedia.jp/?p=79773035
- S22 Game8, Normal dungeon EXP list (content older): https://game8.jp/pazudora/16896
- S25 Game8, achievement rewards (content older): https://game8.jp/pazudora/61872
- S28 Dengeki Online, stamina 5 to 3 min, Jan 2016: https://dengekionline.com/elem/000/001/194/1194990/
- S29 AppMedia, beginner guide, 2026-11-23: https://appmedia.jp/pazudora/13802
- S30 AppMedia, EXP fodder list, Oct 2022: https://appmedia.jp/?p=462457
- S31 kamigame, King Metal Dragon, 2026-11-07: https://kamigame.jp/puzzle-dragons/%E3%83%A2%E3%83%B3%E3%82%B9%E3%82%BF%E3%83%BC/%E3%82%AD%E3%83%B3%E3%82%B0%E3%83%A1%E3%82%BF%E3%83%AB%E3%83%89%E3%83%A9%E3%82%B4%E3%83%B3.html
- S32 Game8, levelling guide: https://game8.jp/pazudora/145445
- S33 AppBank, coin costs, 2018 (updated 2021): https://www.appbank.net/2018/02/26/iphone-application/1506274.php
- S37 AppMedia, MP shop, Nov 18, 2026: https://appmedia.jp/?p=72493

Community:

- S19 Community Google Doc guide (about 2018, old): https://docs.google.com/document/d/e/2PACX-1vTe0RFt3wNHjFTdehvaGqHyQZUdOizKDxpdRGhd4GN8eXWvYMBno6ZsNoyZoz26h7lNyBU_IvXW0gvP/pub
- S21 PAD database (fan site, undated, inactive): https://sites.google.com/view/pad-database

## 2. Puzzles & Peons today

All paths are under `PuzzlesPeons/` unless they start with `docs/` or `tools/`. When DESIGN.md and the code disagree,
the code is quoted (two such cases are flagged below).

### 2.1 Dungeons, floors and the unlock chain

- Seven dungeons in a fixed order: `Content/Dungeons.lua:45` (`elwynn, westfall, deadmines, shadowfang, blackfathom,
  gnomeregan, proving_grounds`). There is no sub-dungeon or stage concept: a dungeon is one list of floors, and a floor
  is one encounter (a pool pick of 1 to 3 enemies, an elite plus a pick, or a boss with adds), `Content/Dungeons.lua:2-6`.

| Dungeon | Floors | Recommended level | Unlock | Lines |
|---|---|---|---|---|
| Elwynn Forest | 4 | 1 | open from the start (`Core/Profile.lua:26`) | `Content/Dungeons.lua:53-119` |
| Westfall | 5 | 7 | Elwynn win | `:120-149` |
| The Deadmines | 6 | 12 | Westfall win | `:150-181` |
| Shadowfang Keep | 6 | 18 (`hard`) | Deadmines win | `:184-219` |
| Blackfathom Deeps | 6 | 22 (`hard`) | Shadowfang win | `:223-258` |
| Gnomeregan | 6 | 24 (`hard`) | Blackfathom win | `:262-293` |
| The Proving Grounds | 5 | 19 (scored) | Shadowfang win (`openedBy`) | `:297-322` |

- 38 floors in all, one encounter each. (derived) PAD's Stage 1 alone has 48 floors of 3 to 5 battles [PD 13], so our
  whole catalogue is shorter than PAD's first stage.
- The chain: a victory opens `dungeon.unlock` (`Core/Game.lua:397`) and any dungeon whose `openedBy` names this one
  (`Core/Game.lua:409`). Gnomeregan's `unlock` is nil (`Content/Dungeons.lua:273`): the chain ends there.
- The recommended level stops at 24 because of the level caps: `ns.RarityCap = { 15, 20, 25 }` for 1 to 3 stars
  (`Content/Creatures.lua:12`) and 30 for the 4-star evolved forms (`Content/Evolutions.lua:4`); DESIGN.md explains it at
  `docs/DESIGN.md:440-441`. Since #32 a limit break adds up to 10 levels to any creature (`Core/Progression.lua:29-30`,
  `LIMIT_MAX = 10`, two blocks of 5), so a 3-star can reach 35 and a 4-star 40. (derived) The cap that pinned Gnomeregan at
  24 is softer now: content up to about 30 to 35 has room, at the price of essences and gold.
- Floors draw enemies with the run RNG; elites and bosses are fixed (`docs/DESIGN.md:421-422`). Team HP, cooldowns and
  statuses carry across floors; floors do not heal.
- Pacing targets by dungeon (win %, turns) are in `docs/research/pad_difficulty.md`, "Targets for Puzzles & Peons", and
  measured with `tools/sim/sim.lua`.

### 2.2 Heroic

- A Heroic opens with the dungeon's Cleared medal (`Core/Game.lua:596-602`). Same floors with HP and ATK multipliers, one
  modifier, x1.5 XP and gold, +2 contract progress, a 50% boss recruit chance, a Heroic medal, no trophy and never a first
  clear (`Content/Dungeons.lua:15-34` documents the spec).
- Per-dungeon specs: `Content/Dungeons.lua:71-79, 140-148, 170-180, 206-218, 244-257, 282-292`. Hazards put one extra
  action at the front of a named enemy's pattern in the Heroic only (`hazards`, `:20-21`).
- Code and DESIGN.md disagree on the Deadmines Heroic ATK: `atkMult = 1.95` at `Content/Dungeons.lua:176`, x1.8 in the
  table at `docs/DESIGN.md:450`. The code is current (the comment at `:174-175` explains the 0.15).

### 2.3 Medals, first-clear rewards and trophies

- Three medals per chain dungeon, each paid once: Cleared, Swift (win in N turns or fewer) and Restricted (win under a rule),
  `Content/Dungeons.lua:9-14, 65-69, 134-138, 164-168, 200-204, 238-242, 276-280`; plus the Heroic medal. The Proving
  Grounds has only Cleared (`:310-312`). Granted at `Core/Game.lua:422-440`.
- Medal gold runs 50 to 450 (normal) and 150 to 1,000 (Heroic). Table: `docs/DESIGN.md:491-499`.
- First clear (normal only; `Core/Game.lua:25` `isFirstClear`, applied at `:254-260`): `firstClearXp` and `firstClearGold`
  per dungeon (Elwynn 120 XP and 150 gold up to Gnomeregan 750 and 1,000), the dungeon's trophy (`Core/Game.lua:370`), a
  100% boss recruit chance (`Core/Run.lua:134-142`), 3 Candles (`Core/Economy.lua:61`, paid at `Core/Game.lua:491`).
- Trophies are evolution keys: `Content/Items.lua:9-20`. Each evolves a named creature, often from an earlier dungeon
  (`docs/DESIGN.md:476-480`).
- Score ranks exist in one dungeon: the Proving Grounds scores every win from speed, combos, damage and HP left and gives
  S, A, B or C (`Core/Ranked.lua:21-27`, `Content/Dungeons.lua:313-320`). Each rank's gold pays once (S 600 down to C 75);
  a new best pays 1 Candle a week (`Core/Economy.lua:67`).

### 2.4 Candles (the earned premium currency)

- Rules in `Core/Economy.lua`; sources at `:52-67`, weekly caps at `:45` (world 100, dungeon bosses 20, raid bosses 16,
  battlegrounds 6), prices at `:32` (draw 5, continue 2).
- In the addon: first clear 3 (once), each medal 1 (once), each Heroic win 2 (per dungeon per week), first win of the day 2,
  a new Proving Grounds best 1 a week (`:61-67`). The seven dungeons hold 46 one-time Candles (`docs/DESIGN.md:590-592`).
- From WoW play: kills with experience, quests, levels and new areas feed a 100-point meter; dungeon bosses, raid bosses
  and battlegrounds pay at once (`Core/Economy.lua:52-60`, detection in `UI/Earn.lua`). (derived) This is our analogue of
  PAD's login and event stones: the player is paid for playing WoW, not for logging in.
- What Candles buy: a recruit draw (5), a continue (2, at most two per run, `Core/Game.lua:924`), and shop rows
  (`Content/Shop.lua:21-35`: a chosen essence 2, three supplies 1, an Idol of Awakening 2; latent tokens 2 each from
  `Content/Latents.lua`). Nothing is Candles-only (`docs/DESIGN.md:741-743`).

### 2.5 Recruits, drops and the draw

- Enemies drop the creature they map to (`recruit`): 1-stars and most 2-stars at 12%, 15% or 20% per enemy
  (`Content/Enemies.lua`; 12 enemies at 0.12, 12 at 0.15, 5 at 0.2). Bosses drop at 100% on the first clear, then 25%
  (`ns.BOSS_REPEAT_DROP`, `Content/Enemies.lua:12`), 50% in Heroic. Misses build a per-creature pity of +5% each
  (`Core/Combat.lua:456`). Drops are lost on a defeat (`Core/Game.lua:471`).
- The draw (Gizzik's Prize-o-Matic): 10% 3-star, 90% 2-star, hard pity on the 15th draw (`Core/Draws.lua:24-26`). The pool is
  every droppable 2-star and 3-star base form (25 today), excluding contract-only creatures (`docs/DESIGN.md:636-641`).
- Contracts (open after the first Westfall win, `Core/Game.lua:1267-1270`): pick one creature, and every victory adds 1
  progress (+1 per new medal, +2 for a Heroic win); 3 wins for a 2-star, 5 for a 3-star (`Core/Progression.lua:17-18`,
  progress at `Core/Game.lua:454-469`). Seventeen creatures are contract-only (`docs/DESIGN.md:639`).
- Duplicates: one collection entry per creature line. A duplicate raises the skill level (up to 2) and unlocks one
  awakening, then pays `50 x rarity` gold (`Core/Profile.lua:340-362`, `Core/Progression.lua:11, 199-203`). There is no
  second copy to keep, feed or sell.
- Roster, counted by loading the content with `tests/loader.lua`: 57 base creatures (the retired Mine Skeleton included; 17
  contract-only, most of them in `Content/ActiveFx.lua`) and 42 evolved forms (36 generated in `Content/Evolutions.lua`, 6
  authored), against 60 enemy definitions. Starter squads: `Content/Creatures.lua:375-387`.

### 2.6 XP, levels and gold sinks

- XP per cleared floor, plus boss and first-clear bonuses on a win; a defeat keeps half the floor XP and gold
  (`Core/Game.lua:256-263`, `Core/Progression.lua:13`). Every team member gets the full XP; `xpToNext(level) = 30 x level`
  (`Core/Progression.lua:127-129`).
- Camp XP: every owned creature not on the team gets 30% of the run's XP (`Core/Progression.lua:14`, `Core/Game.lua:336-355`).
  (derived) This is our answer to PAD's fodder feeding: the bench levels by itself.
- Gold sinks, all in gold:
  - Training, an instant level: `20 + 15 x level`, or `10 + 5 x level` for a creature more than 2 levels below the collection's
    best, or `200 + 40 x level` above the rarity cap (`Core/Progression.lua:150-177`).
  - Evolution: starters 500 to 800 gold plus a trophy (`Content/Creatures.lua:70, 103, 136`); trophy evolutions 1,000 to 1,400
    (`:288, 319, 349`); essence evolutions `400 + 200 x rarity` (`Content/Evolutions.lua:174`).
  - Limit break 1,000 and 2,000 gold plus essences; plus points `50 + 10 x points` gold plus 1 essence
    (`Core/Progression.lua:105-125`).
  - Supplies 50 to 90 gold each, two per run (`Content/Items.lua:34-54`, `Core/Profile.lua:106-107`).
- Materials: after a dungeon's first clear each floor of a won run has a 20% chance of one essence (`Core/Game.lua:1055-1062`,
  eligibility at `:649`), 10% of a latent token (`:1067-1075`), and 75% of an Idol of Awakening, first clears included
  (`Core/Awoken.lua:25`).

### 2.7 The Creature Book

- `Core/Book.lua`: every creature is unknown, seen or owned; seen comes from meeting it as an enemy, a drop or a recruit
  (`Core/Profile.lua:45-73`). Groups by family and by dungeon with "owned / total, seen" counts (`Core/Book.lua:254-298`).
  There is no reward for completion. (derived) It is the natural place for PAD-style collection milestones.

### 2.8 Helpers

- Slot 6 is a borrowed helper from a friend, a guildmate or one of three wandering adventurers a day
  (`Core/Adventurers.lua:24-27, 56, 141`). Lending earns nothing (`docs/DESIGN.md:1609-1611`). (derived) PAD pays friend points
  for lending; we have no such loop.

### 2.9 Daily and weekly: what exists

| Cadence | What | Where |
|---|---|---|
| Daily | First win of the day: 2 Candles | `Core/Economy.lua:64`, `Core/Game.lua:498` |
| Daily | Three new wandering adventurers (seeded by profile and UTC day) | `Core/Adventurers.lua:56`, stamped by `UI/Screens/Home/Screen.lua:324` |
| Daily | WoW dungeon and raid bosses pay once per boss per day | `Core/Economy.lua:58-59` |
| Weekly | Each dungeon's Heroic win: 2 Candles | `Core/Economy.lua:63` |
| Weekly | A new Proving Grounds best: 1 Candle | `Core/Economy.lua:67` |
| Weekly | Candle caps by family, shared by alts | `Core/Economy.lua:45` |

There is no rotating dungeon, no weekday dungeon, no event dungeon and no login bonus.

### 2.10 What does not exist (said explicitly)

- **Player rank or account level**: none. Nothing gates content but the unlock chain and medals.
- **Stamina**: none, by design (`docs/DESIGN.md:507-508, 555-556`): "There are no energy timers and nothing is sold."
- **Box size**: none. The collection is one entry per creature line (`Core/Profile.lua:340-362`), so it cannot overflow.
- **Selling or monster points**: none. Duplicates turn into skill levels, awakenings and then gold.
- **Login bonus, monthly quests, achievements or missions**: none. The Next goal line on Home (`Core/Game.lua:1485`) is the
  only goal surface; medals are the closest thing to achievements.
- **Sub-dungeons, stages or a per-floor first-clear reward**: none (see 2.1).
- **Save**: version 9 (`Core/Save.lua:9`). NOTES.md still says 8 in its status paragraph; DESIGN.md's "Save v9" (#62) is right.

## 3. Mapping: PAD system to Puzzles & Peons

Cost: **S** about one ticket (a day or less), **M** a few tickets or a wave, **L** a multi-wave project. Everything in the
analogue and cost columns is (derived). "Rule" means our standing rules: nothing sold, no stamina, Candles never gate a run
(`docs/DESIGN.md:507-508, 741-743`).

| PAD system | We have it? | Ours today | WoW-flavoured analogue | Cost | Depends on |
|---|---|---|---|---|---|
| Main dungeons with sub-dungeons (Stage / old Normal) [S20, S22] | partly | 7 linear dungeons, no sub-dungeons (2.1) | A **zone** is a dungeon and its sub-zones are stages (Elwynn: Northshire, Fargodeep Mine, Crystal Lake, Brackwell, Forest's Edge); a Classic **dungeon** with wings is one dungeon with stages (Scarlet Monastery; the Deadmines as mine, foundry, ship) | M engine (a `stages` level in `Content/Dungeons.lua`, per-stage unlock, first clear and best, a stage list on the card, save repair) then S to L per zone | the schema, Save v10, Book groups, sim per stage, the Home card |
| Many more dungeons on a long curve [S20, S22] | partly | 38 floors in all; the chain ends at Gnomeregan (24) | Classic order: Ragefire, Wailing Caverns, the Stockade, Razorfen Kraul, Scarlet Monastery; zones 1 to 30 between them (part 4) | S to L each (part 4) | levels above 25 for content past Gnomeregan |
| Second, harder tier (old Technical) [PD 21] | yes | Heroic (2.2) | as is | done | |
| First-clear Magic Stones, about 1 per dungeon [S1, S20] | partly | 3 Candles per dungeon's first clear, 1 per medal (2.4) | 1 Candle per stage first clear; the dungeon's 3 stay on its last stage. Keep the 46-Candle ceiling in view, since a draw costs 5 | S | stages |
| Free stamina until first clear [S1] | yes, by rule | no stamina at all | keep | none | |
| Player Rank: gates, rewards, team slots [S3, S14, S16, S25] | no | nothing but the chain gates | **Adventurer Rank** (or a guild-style "Renown") from run XP: rank milestones pay Candles once and open saved-team slots, a third supply slot, the helper picker's size; a "Rested" bonus for the first run after time away (WoW's rested XP) instead of stamina | M | a profile field (optional, repaired on load), Economy source keys, the Home header |
| Stamina, rank-up refill [S28, S19] | no, by rule | | none. If pacing is ever needed, a **Rested** multiplier on XP (bank while away, spend on runs) rewards coming back without blocking play | S | the clock (`UI/Data/Economy.lua:31`) |
| Weekday material dungeons [S4] | no | essences drop at 20% a floor on any repeat win (2.6) | **Elemental Invasions**: one element a day (Monday Fire at the Searing Gorge's edge, Tuesday Frost, and so on), essences of that colour at a high rate, plus one weekend gold day. Short (3 floors), existing enemies of that attribute | M | the day clock (already in Economy and Adventurers), a `schedule` field, a "Today" tab |
| XP dungeon and Metal Dragons [S4, S30] | partly | camp XP 30%, Training for gold; no fodder (2.6) | **Darkmoon Faire weekend**: +XP (the Faire's "WHEE!" buff) and a Faire dungeon of carnival targets that pay big XP; or a "Mana Wyrm" style XP enemy that flees in N turns (PAD's metal dragons run away) | S to M | the clock; a flee rule is new (small) |
| Coin dungeon (Sunday, Gold Dragons) [S4] | no | gold only from runs and medals | **Venture Co. payroll** or a **Booty Bay vault**: goblin couriers (goblinmale mesh known) that drop gold and flee; Sunday | S to M | the flee rule above; gold sinks to make it matter |
| Awakening and plus-point dungeons (TAMADRA, + Points Cave) [S5, S6] | partly | Idols 75% a floor; plus points cost essences (2.6) | fold into the weekday rotation (a "Saturday Idols" day) | S | weekday dungeons |
| Limited Time Dungeons (daily hour windows) [S8] | no | | **rare spawns**: a named rare (Old Murk-Eye, Mother Fang, Goldtooth) appears on a floor some days, with a guaranteed drop on first kill | S to M | the day clock, verified rare displays (4.3) |
| Descended (rotating boss rush, rule tags) [S1, S6] | partly | Heroic modifiers and Restricted rules exist | **World boss week**: one boss gauntlet a week (all six chain bosses back to back, a rule tag), Candles on first clear each week | M | a floor list built from other dungeons' bosses |
| Arena (endgame boss rush) [S3] | no | | **Gurubashi Arena** or the **Ring of Blood**: every boss in a row, no continues | M | the same as above |
| Collab and seasonal events [S7] | no | | **WoW holidays**: Hallow's End (a Headless Horseman floor), Winter Veil, Brewfest, Lunar Festival; each a dungeon open during the holiday | L each | a holiday source: the calendar API is unverified in this client (`docs/CLIENT_CHECKS.md` item needed), else fixed dates |
| Ranking tournaments, S rank [S13] | partly | the Proving Grounds' S to C ranks, a weekly best (2.3) | a **weekly Proving Grounds rotation** (a different floor set and rule each week) and a guild board through the existing helper channel (`Ranked.share`) | S to M | the clock; guild messaging (#39) |
| Monthly Quest (Lv1 to 10, 120 stones) [S11] | no | | **Bounty board** (Stormwind's Wanted posters): 3 weekly tasks drawn from what exists ("win Westfall with one family", "Swift on any dungeon", "S rank"), each paying Candles; a monthly chain of 10 | M | the clock, Economy keys, the Restricted rules (`Core/Progression.lua:326-409`) |
| Achievements and missions [S25] | partly | medals per dungeon | **Feats**: Book milestones (own 25 / 50 / 75 creatures, PAD pays for monster book counts), clears, ranks; a small Candle each | S to M | Book counts (`Core/Book.lua:254`), Economy keys |
| Login bonus and login stamps [S17, S9] | no, on purpose | Candles from WoW play replace it (2.4) | keep: the "login" is playing WoW. Optionally a cumulative "days played" milestone (3 Candles at 10 days and so on) | S | Economy |
| Box size, expansion [S36] | no, not needed | one entry per creature line (2.10) | skip | none | |
| Selling, Monster Points, MP shop [S37] | no | duplicates turn into skill, awakenings, then gold | a **Quartermaster**: spent duplicates (past their caps) give a token that buys contract progress or a chosen creature, like PAD's MP ladder | M | a new currency; the shop's row kinds (`Core/Shop.lua:36-47`) |
| Monster Exchange [S38] | partly | contracts (2.5) | contracts are it; a medal-for-creature exchange could join the Quartermaster | S | the above |
| Egg machine, Godfest rate-ups [S38] | yes | Prize-o-Matic, 10% / pity 15 (2.5) | a **Darkmoon week** with a featured creature at a higher share | S | the clock, `Draws.pool` |
| Friend points for lending [S26] | no | lending earns nothing (2.8) | a remote lend cannot be seen safely, so reward the **borrower** for using a friend or guildmate helper (a little extra gold or XP), as PAD pays friend points to both sides | S | the helper record's source (`Core/Game.lua:605`) |
| Story dungeons with fixed teams [S12, S24] | partly | the guided first Elwynn floor | a fixed-team **story stage** per zone (the Defias storyline in Westfall, Arugal's in Silverpine) | M | stages, a fixed-team run option |
| Expedition (idle teams) [S18] | no | camp XP is the idle part | a **Garrison-style mission table**: send the bench away for hours, they return with essences. Fits WoW, but it is a big new loop | L | the clock, a timer state in the profile |
| Co-op [S16] | no | `docs/research/coop.md` | as researched there | L | addon messaging |
| Rank-EXP and stage gates by rank [S3] | no | | if Adventurer Rank lands, gate zone stages on it the way Stages 2 to 5 gate at 200 to 500 | S once rank exists | rank |

## 4. Content inventory for "more levels"

### 4.1 How the art was checked, and what "have" means

Every enemy below was looked up by name in the Classic `creature_template` dump that `tools/extract/fetch_classic.py`
saved (`_scratch/extract/creature-template.sql` in the main checkout), which gives its level range and display ids. Each
first display id was then resolved against the local client's tables (`_scratch/extract/tables.json`: CreatureDisplayInfo
to CreatureModelData to a FileDataID) and the client root's file list (`paths.json`). The method and script are in the
appendix. Each row carries one of four tags:

- **have**: that exact display id is already in `Content/AssetIds.lua`, verified by `tools/extract/build_assets.py` (bytes
  read, skins checked). Usable today.
- **model known**: a new display id on a model file we already ship verified displays for. It needs a row in
  `tools/extract/dungeon_assets.json` and a `build_assets.py` run, and its skin is unchecked, but the mesh, the animations
  (`AssetIds.anims`) and the framing are known.
- **new model**: the display and its model file are in the client root, but no verified display of ours uses that mesh.
  It needs the extract run plus a framing and animation check in the emulator and, later, the client.
- **no row**: the name did not match the Classic dump. These are name mismatches (Cataclysm-era bosses such as Adarogg,
  or punctuation such as "Mr. Smite"), not missing art.

These are **candidates**, not verified assets: the check confirms the display row, the model row and the model file in the
root, not the bytes or the skins. Two cautions:

- Every humanoid below (Searing Blade, Stockade, Scarlet Monastery, the Fang lords, the Syndicate) uses an `*_hd` character
  model. NOTES.md lists the HD humanoids as unchecked in the client. Beasts, troggs, quilboar and the like do not have that
  risk.
- `humanfemale_hd.m2` counts as a new model: every verified human display we ship is male.

### 4.2 Our level scale against Classic's

There is no single ratio: the curve is compressed at the top. The anchors, by the Classic levels of the enemies we
already use (looked up the same way as below): Elwynn (Classic 1 to 11) is our 1, Westfall (10 to 20) our 7, the Deadmines
(mobs 14 to 21) our 12, Shadowfang (18 to 26) our 18, Blackfathom (22 to 27) our 22, Gnomeregan (25 to 34) our 24. Each candidate
below is placed by its own mob range against these anchors (derived). By that placement Ragefire, Wailing Caverns, the Stockade and
Razorfen Kraul all fit under the current cap of 25; only Scarlet Monastery's later wings (and Razorfen Downs) need more. Inserting a dungeon mid-chain touches `unlock` in `Content/Dungeons.lua`, a save repair that
opens it for profiles past it (as Save v6 and v8 did), the sim rows, the medal and Candle totals (46 one-time Candles today),
and the Book's dungeon groups. Content past Gnomeregan needs creature levels above 25 (limit break, or a cap change).

### 4.3 The cheapest levels: verified displays we ship and never use

`Content/AssetIds.lua` holds 28 verified display keys (26 distinct looks) that no enemy or creature uses (checked against every `asset =` in
`Content/` and the aliases at `UI/Models.lua:48-55`):

| Group | Unused verified displays | Fits |
|---|---|---|
| Deadmines bosses left out | mrSmite 2026, sneedsShredder 1269, captainGreenskin 7113, mineSpider 368; cookie 1305 is the Murloc Warrior's display, so not a new look | a longer Deadmines, or its sub-stages (mine, foundry, ship) |
| Shadowfang bosses and trash left out | razorclawTheButcher 524 (Rethilgore's display, not a new look), odoTheBlindwatcher 522, fenrusTheDevourer 2352, deathswornCaptain 3224, wailingGuardsman 3226, tormentedOfficer 3225, shadowfangWolfguard 203, slaveringWorg 11421, lupineHorror 2446 | a longer Shadowfang, or the courtyard and the tower as sub-stages; Duskwood's Nightbane worgen share these meshes |
| Blackfathom and Gnomeregan | akumaiSnapjaw 5026, oldSerrakis 1816, mechanizedSentry 6978 | extra floors or a rare spawn |
| Westfall rare | oldMurkEye 5243 | a Westfall sub-stage boss (Old Murk-Eye, level 20) |
| Generic | murloc 617, felhunter 850, greenWhelp 621, blackDrake 6374, ghoul 137, zombie 1200, banshee 915, imp 4449, voidwalker 1130, succubus 159 | Tirisfal and Duskwood undead, a Searing Blade warlock's pets (Ragefire), a dragon event |

(derived) Before any new model, the Classic bosses we skipped in the Deadmines (Mr. Smite, Sneed's Shredder, Captain
Greenskin, Cookie) and Shadowfang (Razorclaw, Odo, Fenrus, the Deathsworn Captain) can make each of those dungeons a
PAD-style dungeon with sub-stages at no art cost.

### 4.4 Dungeons in Classic level order

Levels are the Classic dump's. "Ours" is a suggested recommended level placed against the anchors in 4.2 (derived).

#### Ragefire Chasm (Classic mobs 13 to 16; ours about 9 to 10, between Westfall and the Deadmines)

| Enemy | Level | Display, model | Tag |
|---|---|---|---|
| Ragefire Trogg, Ragefire Shaman | 13-15 | 11609, 11610 troglodyte | model known (Gnomeregan troggs) |
| Searing Blade Cultist, Enforcer, Warlock | 13-15 | 11434, 11430, 11438 orcmale_hd (female variants on orcfemale_hd) | model known (Orc Peon, Kelris; Aquamancer for female) |
| Molten Elemental | 13-15 | 2075 elementalearth | model known (Earth Elemental) |
| Earthborer | 13-14 | 11010 worm | new model |
| Oggleflint (boss) | 16 | 11611 troglodyte | model known |
| Jergosh the Invoker (boss) | 16 | 11429 orcmale_hd | model known |
| Bazzalan (boss) | 16 | 2007 satyr | new model |
| Taragaman the Hungerer (boss) | 16 | 7970 felguard | new model |
| Adarogg, Dark Shaman Koranthal, Slagmaw, Lava Guard Gordoth | | | no row (the Cataclysm bosses) |

- We have: the trogg and orc meshes, the Earth Elemental mesh, imp and voidwalker displays for the warlocks' pets.
- New: 3 meshes (worm, satyr, felguard), about 8 display rows, a boss icon (none of RFC's bosses has an `Achievement_Boss_*`
  icon in the client; a spell icon will do), a stage background.
- Boss mechanics: Jergosh's Curse of Weakness and Immolate map onto `atkDown` and `poison`; Taragaman's Fire Nova onto a
  mass `attack`; Bazzalan's poison onto `poison`. A dungeon theme could be lava: `blight` skyfall as embers, or a
  new "molten" orb hazard. Nothing new is needed in the engine.
- Fit: a Horde dungeon at the point where Alliance players are in Westfall. Short (4 to 5 floors), a good first
  "Normal dungeon 3" before the Deadmines.

#### Wailing Caverns (Classic mobs 15 to 22; ours about 14 to 15, between the Deadmines and Shadowfang)

| Enemy | Level | Display, model | Tag |
|---|---|---|---|
| Druid of the Fang | 19-20 | 4211 nightelfmale_hd | new model |
| Deviate Stalker | 15-17 | 1746 raptor | new model |
| Deviate Lurker | 16-17 | 1752 threshadon | model known (Old Serra'kis) |
| Evolving Ectoplasm | 17-18 | 1751 slime | new model |
| Deviate Crocolisk, Python, Viper, Moccasin | 18-21 | 2996 crocodile, 8173 snake, 4312 / 4305 serpent | new models |
| Deviate Shambler | 19-20 | 1084 bogbeast | new model |
| Deviate Dreadfang | 20-21 | 3006 windserpent | new model |
| Deviate Faerie Dragon (rare) | 20 | 1267 faeriedragon | new model |
| Lady Anacondra, Lords Cobrahn, Pythas, Serpentis (bosses) | 20-21 | 4313 nightelffemale_hd, 4213-4215 nightelfmale_hd | new models |
| Kresh (boss) | 20 | 5126 seaturtle | model known (Ghamoo-ra) |
| Skum (boss) | 21 | 4203 thunderlizard | new model |
| Verdan the Everliving (boss) | 21 | 4256 bogbeast | new model |
| Mad Magglish (boss) | 18 | 7221 goblinmale | model known (Sneed, Gilnid) |
| Mutanus the Devourer (final boss) | 22 | 4088 murloc | model known (every murloc) |
| Disciple of Naralex | 20 | 1941 taurenmale_hd | model known (Mr. Smite) |
| Naralex | 25 | 4216 nightelfmale_hd | new model |

- We have: Kresh, Mutanus, Magglish and the Disciple on known meshes; `Achievement_Boss_Mutanus_the_Devourer` is in the client.
- New: the most meshes of any candidate (night elf male and female HD, raptor, crocodile, snake, serpent, wind serpent,
  bogbeast, slime, thunder lizard, faerie dragon): about 11 new meshes and 20 display rows. Expensive.
- Boss mechanics: the Fang lords' Sleep is `bind{n}`; Serpentis and Cobrahn's serpent form is an attribute change; Druid of the
  Fang heals are `heal`; the dream theme fits `hide`, `clouds` and `dim` (all exist). Naralex's awakening could be a run-long
  event: survive N turns while Mutanus is "asleep" (new, small).
- Fit: the natural "sub-dungeon" dungeon (four Fang lords, each a short stage, then Mutanus).

#### The Stockade (Classic mobs 23 to 29; ours about 23, between Blackfathom and Gnomeregan)

| Enemy | Level | Display, model | Tag |
|---|---|---|---|
| Defias Prisoner, Convict, Inmate, Captive, Insurgent | 23-26 | 2148, 2145, 2146, 2144, 2147 humanmale_hd | model known (Defias) |
| Targorr the Dread (boss) | 24 | 517 orcmalewarriorlight | new model |
| Dextren Ward (boss) | 26 | 2149 humanmale_hd | model known |
| Bruegal Ironknuckle (rare) | 26 | 2142 dwarfmale_hd | model known (Dark Iron Agent) |
| Kam Deepfury (boss) | 27 | 825 dwarfmale_hd | model known |
| Hamhock (boss) | 28 | 3250 ogremage | new model (ogre.m2 is known from Rhahk'Zor) |
| Bazil Thredd (final boss) | 29 | 1621 humanmale_hd | model known |

- We have: nearly everything. Defias is an existing family (killers and leaders already read it), and
  `Achievement_Boss_Bazil_Thredd` is in the client.
- New: two meshes (Targorr's light orc warrior, Hamhock's ogre mage; Hamhock can also use ogre.m2), about 10 display rows,
  a stage background (cells).
- Boss mechanics: the prison theme is our locked orbs (`lock`, exists): cell doors lock orbs, and freeing them is matching them.
  Bazil Thredd's smoke bomb is `comboShield` (exists). Dextren Ward's fear could be `leaderSwap` (exists).
- Fit: the cheapest new dungeon on this list. Short (4 to 5 floors).

#### Razorfen Kraul (Classic mobs 23 to 33; ours about 24, a peer of Gnomeregan)

| Enemy | Level | Display, model | Tag |
|---|---|---|---|
| Razorfen Servitor, Warrior, Handler, Quilguard, Defender, Spearhide | 23-30 | 1343 quillboar, 6109 / 6108 / 6103 quillboarwarrior, 1963 / 6078 quillboar | new models |
| Razorfen Geomancer, Totemic; Death's Head Priest, Acolyte | 25-29 | 4647, 6112, 6096, 6093 quillboarcaster | new model |
| Raging Agam'ar | 25-26 | 2453 boar | model known (Princess) |
| Kraul Bat, Greater Kraul Bat | 30-32 | 1955, 1954 felbat | new model |
| Roogug (boss) | 28 | 6110 quillboarcaster | new model |
| Aggem Thorncurse, Death Speaker Jargba (bosses) | 30 | 6097 quillboar, 4644 quillboarwarrior | new models |
| Overlord Ramtusk (boss) | 32 | 4652 quillboarwarrior | new model |
| Earthcaller Halmgar (rare) | 32 | 6102 quillboarcaster | new model |
| Blind Hunter (rare) | 32 | 4735 felbat | new model |
| Agathelos the Raging (boss) | 33 | 2450 boar | model known |
| Charlga Razorflank (final boss) | 33 | 4642 quillboarcaster | new model |

- We have: the boar mesh; `Achievement_Boss_CharlgaRazorflank` is in the client.
- New: three quilboar meshes and the fel bat (four meshes, about 18 display rows), a new family (quilboar) for killers and
  leaders, a background.
- Boss mechanics: thorns are new (a "thorn" hazard that hurts the team when a marked orb is moved through, or damage back on
  big hits); Agathelos's rampage is `enrage` (exists); Charlga's heals are `heal`; the Death's Head priests are Shadow casters.
- Fit: a second end-of-chain dungeon beside Gnomeregan (a branch, like the Proving Grounds' `openedBy`), its Heroic at 25.
  The quilboar meshes also unlock Durotar, Mulgore, the Barrens and Razorfen Downs, so they pay for themselves.

#### Scarlet Monastery, four wings (Classic mobs 29 to 42; ours about 25 for the Graveyard, 27 to 34 for the rest)

| Wing and enemy | Level | Display, model | Tag |
|---|---|---|---|
| Graveyard: Unfettered Spirit | 31-32 | 5430 ghost | new model |
| Graveyard: Haunting Phantasm | 32-33 | 4629 shade | new model |
| Graveyard: Anguished Dead | 31-33 | 10255 zombie | model known |
| Graveyard: Interrogator Vishas | 32 | 2044 humanmale_hd | model known |
| Graveyard: Bloodmage Thalnos | 34 | 11396 skeletonmage | new model |
| Graveyard rares: Ironspine, Azshir, Fallen Champion | 33 | 5231 skeleton, 5534 humanmale_hd, 5230 scourgemale_hd | model known |
| Library: Scarlet Adept, Monk, Gallant, Chaplain | 33-36 | humanmale_hd (2603, 5726, 2463; Chaplain 2501 humanfemale_hd) | model known (female: new) |
| Library: Houndmaster Loksey; Scarlet Tracking Hound | 34; 33-34 | 2040 humanmale_hd; 2709 hyena | model known; new model |
| Library: Arcanist Doan | 37 | 5266 humanmale_hd | model known |
| Armory: Scarlet Defender, Myrmidon, Protector | 36-38 | humanmale_hd, humanfemale_hd | model known, new |
| Armory: Herod | 40 | 2041 humanmale_hd | model known |
| Cathedral: Scarlet Wizard, Centurion, Champion, Abbot | 38-40 | humanmale_hd, humanfemale_hd | model known, new |
| Cathedral: High Inquisitor Fairbanks | 40 | 2605 scourgemale_hd | model known |
| Cathedral: Scarlet Commander Mograine | 42 | 2042 humanmale_hd | model known |
| Cathedral: High Inquisitor Whitemane | 42 | 2043 humanfemale_hd | new model |

- We have: the male human HD mesh, skeleton, zombie and scourge meshes. No SM boss icon in the client
  (`achievement_boss_herod` and the like are absent); `achievement_challengemode_scarletmonastery_*` (bronze to platinum) and
  `inv_misc_token_scarletcrusade` are present and fit a wing card or medal.
- New: human female HD, hyena, ghost, shade, skeleton mage (five meshes, about 25 display rows), a "Scarlet Crusade"
  family, four backgrounds or one shared one.
- Boss mechanics: Whitemane raising Mograine is a new rule (an enemy that revives another once); Herod's Whirlwind is a
  multi-hit `attack`; Doan's Arcane Bubble is `damageVoid` or `absorb` (exist); Loksey's hounds are adds; Vishas's
  interrogation could be `skillDelay`.
- Fit: the clearest PAD-style "one dungeon, several sub-dungeons" in Classic: four wings that unlock in order, each a short
  stage with its own first clear. It needs creature levels above 25, so it comes after the level work.

#### Razorfen Downs (Classic 36 to 41): out of range

Tuten'kash (crypt fiend), Mordresh (skeleton), Glutton (flesh golem), Amnennar (lich) are all new meshes and level 39 to 41.
Listed for completeness; it belongs to a 30 to 40 band we do not have.

### 4.5 Zones as Normal dungeons with sub-stages

(derived) PAD's Normal dungeons are many short dungeons with sub-dungeons. Our analogue is a zone: each sub-zone a short
stage of 2 to 3 floors with a named rare or quest boss at the end. Today Elwynn and Westfall are each one 4 to 5 floor dungeon.
Zones in Classic level order, with what we can draw today:

| Zone (Classic) | Sub-stage ideas | We have (tag "have" or "model known") | New meshes needed |
|---|---|---|---|
| Elwynn Forest (1-10), exists | Northshire, Fargodeep Mine, Crystal Lake, Brackwell Pumpkin Patch, Forest's Edge | Kobold Vermin, Worker, Laborer, Tunneler, Miner, Geomancer, Timber Wolf, Prowler, Young Forest Bear, Mine Spider, Murloc Forager and Lurker, Defias Bandit and Thug, Hogger, Goldtooth, Princess (all **have**), Riverpaw gnolls (model known) | Forest Spider (tarantula), Morgaine the Sly (human female), Riverpaw Runt's `gnoll.m2` |
| Dun Morogh (1-10) | Coldridge Valley, Frostmane Hold, Gnomeregan's doorstep, Gol'Bolar Quarry | troggs (model known), Leper Gnome (**have**), wolves, boars and bears (model known), Hammerspine (model known) | Frostmane trolls (troll male HD), wendigo (Vagash, Old Icebeard), snow leopard (tiger) |
| Durotar (1-10) | Valley of Trials, Razor Hill, Thunder Ridge, Drygulch Ravine | Mottled Boar, Kul Tiras sailors (human HD), Burning Blade orcs, Fizzle Darkstorm (goblin), Makrura (lobstrok) | quilboar, harpy, scorpid, grell (Vile Familiar), raptor, tiger, troll HD (Zalazane) |
| Mulgore (1-10) | Camp Narache, Palemane Rock, Venture Co. mine, the Rolling Plains | Palemane gnolls (gnollmelee, gnollcaster), Venture Co. goblins | plainstrider (tallstrider), quilboar, lion (The Rake), kodo, `gnoll.m2` |
| Tirisfal Glades (1-10) | Deathknell, Agamand Mills, Brill, Scarlet Monastery road | Rotting Dead (**have** zombie), Scarlet Convert and Warrior (human HD), Gretchen Dedmar (scourge) | skeleton (naked), felbat, darkhound, skeleton mage, zombie arm |
| Teldrassil (1-10) | Shadowglen, Ban'ethil Barrow Den, Fel Rock | none | grell, furbolg, nightsaber (tiger), bogbeast, tarantula, owl, satyr, harpy |
| Westfall (10-20), exists | the farms, the Jangolode Mine, the Molsen Farm, the coast | Harvest Watcher (**have**), Harvest Reaper, Riverpaw, murlocs including Old Murk-Eye (**have**), Defias men, Coyote, Dust Devil, Brack, Foreman Thistlenettle (ghoul) | Defias women (human female HD), Fleshripper (carrion bird), Sea Crawler (crab), `gnoll.m2` |
| Loch Modan (10-20) | Stonesplinter Valley, Silver Stream Mine, Mo'grosh Stronghold, Thelsamar | Stonesplinter troggs, Tunnel Rat kobolds (**have**), Mo'grosh ogres, Dark Iron Sappers, boars and bears (all model known) | crocolisk, tarantula, carrion bird (Lord Condar) |
| Silverpine Forest (10-20) | Pyrewood, the Sepulcher, Ambermill, Shadowfang's gate | Moonrage worgen (**have**), Rot Hide gnolls, Dalaran mages (human HD), bears, worgs, Ivar the Foul (ghoul) | none for a minimum set; `gnoll.m2` for Snarlmane |
| Darkshore (10-20) | Auberdine coast, Bashal'Aran, the Master's Glaive | Greymist murlocs, Thistle Bear (**have**), Cursed Highborne (banshee), Darkshore Thresher (threshadon), Murkdeep (**have**), Lady Vespia (**have**, Sarevess's display) | furbolg, moonkin, grell, night elf female HD |
| The Barrens (10-25) | the Crossroads, the Stagnant Oasis, the Merchant Coast, Bael Modan | Southsea pirates (human HD), Venture Co. goblins, Silithid Swarmer (scorpion: new) | centaur (three meshes), quilboar, zhevra, thunder lizard, harpy, kodo, lion |
| Redridge Mountains (15-27) | Lakeshire, Render's Valley, Stonewatch, the Lakeridge Highway | Redridge Brute and Mystic, Blackrock orcs, Murloc Tidehunter (**have**), Black Dragon Whelp (**have**), Great Goretusk (boar), Bellygrub | tarantula, `gnoll.m2` |
| Stonetalon Mountains (15-27) | Windshear Crag, the Charred Vale, Sun Rock | Venture Co. goblins, Windshear kobolds | harpy, wyvern, tarantula, slime, night elf HD |
| Ashenvale (18-30) | Thistlefur Village, Satyrnaar, Raynewood Retreat | Ghostpaw wolves, Ashenvale Bear, Terrowulf worgen (**have**) | furbolg, satyr, bogbeast, tarantula, doomguard (Akkrilus) |
| Duskwood (18-30) | Raven Hill, the Rotting Orchard, Roland's Doom, Darkshire | Nightbane worgen (**have**, three displays shared with Shadowfang), Fenros (**have**, Nandos's display), ghouls (model known), Venom Web Spider (mine spider) | naked skeleton, flesh golem (Stitches), Black Ravager uses direwolf (known) |
| Wetlands (20-30) | Menethil Harbor, Dun Modr, Grim Batol's foothills, Angerfang | Bluegill murlocs (**have**), Mosshide gnolls, Dragonmaw orcs, Dark Iron dwarves (model known) | crocolisk, raptor, bogbeast |
| Hillsbrad Foothills (20-30) | Southshore, Azurelode Mine, Durnholde, Tarren Mill | Syndicate and Hillsbrad farmers (human HD), Torn Fin murlocs (**have**), Gray Bear, Dun Garok dwarves | mountain lion (tiger), tarantula |

(derived) The zones that need no new mesh for a playable set: Elwynn (more stages), Westfall (more stages), Loch Modan,
Silverpine, Redridge, Duskwood and Wetlands. Those are where "more levels" is cheapest. Zone icons in the client root:
`Achievement_Zone_*` for Elwynn, Dun Morogh, Durotar, Darkshore, the Barrens, Silverpine, Redridge, Duskwood, the Wetlands,
Ashenvale, Loch Modan, Westfall, Hillsbrad and Stonetalon, plus `achievement_zone_mulgore_01`,
`achievement_zone_tirisfalglades_01` and `achievement_zone_thousandneedles_01`. None for Teldrassil was found.

### 4.6 Meshes that unlock the most

(derived) Counting the zones and dungeons above that each new mesh serves:

| Mesh | Serves |
|---|---|
| quillboar, quillboarwarrior, quillboarcaster | Razorfen Kraul, Razorfen Downs, Durotar, Mulgore, the Barrens |
| tarantula | Elwynn, Teldrassil, Loch Modan, Redridge, Stonetalon, Ashenvale, Hillsbrad |
| harpy | Durotar, Teldrassil, the Barrens, Stonetalon |
| humanfemale_hd | Westfall and Deadmines Defias, Tirisfal, Scarlet Monastery, Ashenvale |
| crocodile | Wailing Caverns, Loch Modan, Wetlands |
| bogbeast | Wailing Caverns, Teldrassil, Ashenvale, Wetlands |
| furbolg | Teldrassil, Darkshore, Ashenvale |
| `gnoll.m2` (the small gnoll) | Elwynn, Westfall, Mulgore, Silverpine, Redridge |
| raptor | Wailing Caverns, Durotar, Wetlands |
| skeletonnaked, skeletonmage | Tirisfal, Duskwood, Scarlet Monastery, Razorfen Downs |

### 4.7 Engine vocabulary new content can reuse

Enemy actions (`Content/Skills.lua:312-339` documents them): `attack{mult, hits}`, `blight`, `poison`, `bind{turns, n}`,
`shield`, `absorb`, `comboShield`, `haste`, `heal`, `convert`, `phase`, `veil`, `flood`, `bombs`, `lock`, `clouds`, `hide`, `dim`,
`tape`, `spinners`, `forceStart`, `poisonOrbs`, plus `skillDelay`, `leaderSwap`, `atkDown`, `rcvDown`, `awokenBind`, `damageVoid`
and `resolve` (`:341-353`), thresholds with `enrage`, preemptives, and the Heroic modifiers (`Content/Dungeons.lua:26-34`). The new
rules the candidates above would want: a revive (Whitemane), thorns (Razorfen), a "survive N turns" floor (Naralex), and a
molten or lava hazard if Ragefire wants its own.

### 4.8 Enemy and creature definitions, not only art

"Have" above is about art. Enemy definitions (`Content/Enemies.lua`, 60 today) and creatures (`Content/Creatures.lua`) are a
separate cost: each new enemy needs stats, a pattern, a family and an icon, and each new recruit a creature entry with an
active, a leader skill, awakenings and a **distinct** icon (`Content/Creatures.lua:4-5`, tested by `tests/content_test.lua`).

| Candidate | Enemy definitions that exist today | New definitions |
|---|---|---|
| Elwynn stages | Kobold Vermin, Kobold Worker, Timber Wolf, Stonetusk Boar, Young Forest Bear, Murloc Streamrunner, Riverpaw Runt, Hogger | Kobold Tunneler, Miner, Geomancer, Prowler and Murloc Forager exist as creatures but not as enemies (a definition each); Goldtooth, Mine Spider, Defias Bandit and Thug are new |
| Westfall stages | Harvest Golem, Riverpaw Brute and Mystic, Defias Trapper, Murloc Coastrunner, Dust Devil, Brine Elemental, Defias Evoker, Defias Watchman, Foe Reaper 4000 | Harvest Watcher, Old Murk-Eye, Coyote and the named rares |
| Deadmines and Shadowfang stages | the current floors' enemies | Mr. Smite, Sneed's Shredder, Captain Greenskin, Cookie; Razorclaw, Odo, Fenrus, the Deathsworn Captain and the Keep's trash (about 12) |
| Duskwood, Silverpine, Redridge, Wetlands | none by name; the Shadowfang worgen, gnoll, murloc and whelp definitions are templates | all, but many are copies with a new name, attribute and pattern |
| Ragefire, Wailing Caverns, the Stockade, Razorfen Kraul, Scarlet Monastery | none | all (about 10, 20, 11, 18 and 25) |

(derived) So the cheapest "more levels" are the stages of the dungeons we already have, where most enemies exist.

### 4.9 Event and daily candidates (the same check)

| Idea | Candidates | Tag |
|---|---|---|
| Darkmoon Faire (XP or draw weekend) | Darkmoon Faire Carnie (humanmale_hd), Silas Darkmoon (gnomemale_hd), Sayge (gnollcaster) | model known |
| Gold day (goblins) | Goblin Shipbuilder and the Venture Co. goblins (goblinmale); Venture Co. Shredder (display 1269, the unused sneedsShredder) | model known; have |
| XP or rare day (whelplings) | Bronze Whelpling, Azure Whelpling (dragonwhelp) | model known |
| A Treasure Goblin | No Classic NPC row. The client root has `creature/treasuregoblinpet/treasuregoblinpet.m2`, but no CreatureModelData row points at it, so there is no display id for `SetDisplayInfo`. Showing it would need `PlayerModel:SetModel` by file, unverified in this client; a goblin courier on the known goblin mesh is the safe choice | no display |
| World bosses (a boss week) | Azuregos (dragonazurgoz), Lord Kazzak (lordkezzak), the Emerald dragons (lethon, taerar, dragon) | new models, level 63 |
| Mechanical Chicken (a joke floor) | display 7920, chicken mesh | new model |

Icons in the client root that fit these: `inv_misc_ticket_darkmoon_01`, `inv_misc_token_darkmoon_01`,
`inv_misc_darkmoonfaresigil_color1` to `5`, `inv_misc_coin_01` to `09`, `inv_misc_treasurechest01a` and its siblings,
`inv_cape_special_treasuregoblin_d_01`, `achievement_boss_zuldazar_treasuregolem`, `xp_icon`, `inv_misc_book_08` and `09`,
`inv_misc_token_scarletcrusade`, and `achievement_challengemode_scarletmonastery_bronze` to `platinum`. They are in the root
only; none is verified by `build_assets.py` yet.

## 5. Suggested order (derived)

1. **Stages inside dungeons** (M). A `stages` level in `Content/Dungeons.lua` with per-stage unlock, first clear and best turns,
   a stage list on the dungeon card, and a save repair that marks every stage of an already cleared dungeon as cleared. This is
   the PAD shape ("a dungeon of 3 to 5 short floors, unlocked one after another") and everything below hangs on it.
2. **Fill the first stages from art we already ship** (S to M, no new mesh). The Deadmines as the mine, the foundry and the ship
   with Mr. Smite, Sneed's Shredder, Captain Greenskin and Cookie; Shadowfang with Razorclaw, Odo, Fenrus and the Deathsworn
   Captain; Elwynn and Westfall split into sub-zone stages with Goldtooth, Princess, the unused Mine Spider and Old Murk-Eye (4.3, 4.5).
3. **A first-clear Candle per stage** (S), with the one-time Candle total recounted against the draw price.
4. **The Stockade** as the first new dungeon (S to M: two new meshes, Defias family, the lock mechanic as cell doors; its mobs
   place it about 23, between Blackfathom and Gnomeregan), then **Ragefire Chasm** (three new meshes) to fill the gap between
   Westfall and the Deadmines. Every enemy in both is a new enemy definition (4.8).
5. **Weekday Elemental Invasions** (M): one element a day with that essence at a high rate, plus a weekend gold or XP day. The
   first daily reason to come back that is not the first-win bonus; it reuses the day clock we already have.
6. **Adventurer Rank** (M): run XP raises it; milestones pay Candles once and open saved-team and supply slots; later, zone
   stages gate on it the way PAD's Stages gate at ranks 200 to 500. A Rested bonus, not stamina.
7. **A weekly Bounty board and Feats** (M): three weekly tasks built from the Restricted rules, Swift and ranks; one-time Feats for
   Book counts and clears. The monthly Quest and achievement analogues.
8. **The quilboar meshes, then the 25-plus band** (L): the three quilboar meshes open Razorfen Kraul (a Gnomeregan peer, under
   the cap), Durotar, Mulgore and the Barrens at once. Scarlet Monastery's wings past the Graveyard need creature levels above 25
   for everyone (limit break today, or a cap change), so that decision comes before them.

## Appendix: how the art check in part 4 was run

Read-only, against the extract cache in the main checkout (`_scratch/extract`, made by `tools/extract/common.py`,
`fetch_classic.py` and `parse_reference.py`). `parse_reference.py` drops the level columns, so this script re-reads the SQL
dump. Give it a JSON file of `{ "group": ["NPC name", ...] }`. It prints each name's Classic level range, first display
id, model file and tag (have, model known, new model). Run with `python -I`.

```python
import json, re, sys
from pathlib import Path
OUT = Path('_scratch/extract')  # the main checkout's extract cache
REPO = Path('.')  # the repo root
D = json.loads((OUT / 'tables.json').read_text())
P = json.loads((OUT / 'paths.json').read_text())
s = (OUT / 'creature-template.sql').read_text(encoding='utf8')
rows = {}
for m in re.finditer(r"\((\d+),'((?:\.|[^'])*)',(?:'(?:\.|[^'])*'|NULL),(\d+),(\d+),(\d+),(\d+),(\d+),(\d+),", s):
    rows.setdefault(m[2].replace("\'", "'"), []).append((int(m[1]), int(m[3]), int(m[4]), [int(m[i]) for i in range(5, 9) if int(m[i])]))
A = (REPO / 'PuzzlesPeons/Content/AssetIds.lua').read_text(encoding='utf8')
have_disp, have_model = {}, {}
for k, d, mdl in re.findall(r'^        ([a-zA-Z0-9]+) = \{ display = (\d+), model = "([^"]+)"', A, re.M):
    have_disp.setdefault(int(d), []).append(k)
    have_model.setdefault(mdl.replace('\\', '/').split('/')[-1], []).append(k)
def model_of(d):
    cdi = D['CreatureDisplayInfo'].get(str(d))
    if not cdi: return None
    cmd = D['CreatureModelData'].get(str(cdi['ModelID']))
    p = P.get(str(cmd['FileDataID'])) if cmd else None
    return p.split('/')[-1] if p else None
groups = json.loads(Path(sys.argv[1]).read_text())
for g, names in groups.items():
    print('## ' + g)
    for n in names:
        r = rows.get(n)
        if not r:
            print(f'  {n}: name not matched in DB'); continue
        e, lo, hi, disp = r[0]
        d = disp[0] if disp else 0
        mdl = model_of(d)
        if d in have_disp: tag = 'HAVE ' + ','.join(have_disp[d])
        elif mdl and mdl in have_model: tag = 'model-known (' + ','.join(have_model[mdl][:2]) + ')'
        elif mdl: tag = 'NEW MODEL'
        else: tag = 'no display row'
        lv = f'{lo}' if lo == hi else f'{lo}-{hi}'
        print(f'  {n} | L{lv} | d{d} {mdl} | {tag}')
```

Icons were checked the same way: `interface/icons/<name>.blp` among the values of `paths.json`.
