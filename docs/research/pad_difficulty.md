# Puzzle & Dragons (PAD) entry-level difficulty curve, for a retune

Purpose: how hard PAD's first dungeons are today (late 2026), where the first wall sits, what a helper
and leader skills are worth early, and how much harder the second tier is. It is the basis for retuning an
original orb-matching RPG (6 dungeons of 4 to 6 floors, a team of own creatures plus 1 helper). We borrow
the shape of the curve only.

## Source quality note (read first)

The structure of today's entry content is well sourced: official patch notes plus one current Japanese
dungeon list. Feel numbers (win rates, fail rates, turns per battle, early enemy HP and ATK, early leader
multipliers in the main game) are not. No fetched page publishes them. Claims are tagged:

- **[V n]**: confirmed by fetched source n below. "(summary-only)" means the fetch tool returned that part
  as a model summary, not verbatim text. Treat it as weaker.
- **(recall, unverified)**: general knowledge of the game. Hypothesis only.
- **(derived)**: my inference from the sourced facts. Not a PAD fact.

Dates: several official posts show a month and day but no year. Their years come from the URL suffix
(for example `-2604` = April 2026). Game8 page 14, dated 2026.02.20, announces the Stage Dungeon renewal as
upcoming, which backs the 2026 reading.

Unreachable or empty this pass: altema.jp (HTTP 403 on two pages), namu.wiki (403), bo3.gg leader
ranking (200 with an empty body), Instructables beginner guide (title only). Reddit returned no results
in search. A search for the leader skill of the mailed Beginners Support Team found nothing. Earlier
passes found pad.fandom.com (402), puzzledragonx.com (DNS) and web.archive.org (blocked) unusable; not retried.

## Sources fetched

Official (puzzleanddragons.us):

1. Ver.23.0 Update, Apr 15 [2026]: https://www.puzzleanddragons.us/single-post/ver-23-0-update-2604
   Normal and Technical Dungeons become Stage Dungeons; stages unlock by rank; Stages 1 to 5 cost 0
   stamina until first clear; 61 Magic Stones from first clears; Training Arena moves into the Training Dungeon.
2. Ver.23.3 Update, Jul 22 [2026]: https://www.puzzleanddragons.us/single-post/ver-23-3-update-2607
   A new Arena 1 dungeon opens at rank 600.
3. Ver.23.4 Update, Oct 22 [2026]: https://www.puzzleanddragons.us/single-post/ver-23-4-update-2610
   Rapid Mode (rank 365+, about 30% faster enemy actions, double stamina, cleared floors only); two
   monsters excluded from Helper Settings.
4. Guide for returning and new players, Feb 27 [2026]:
   https://www.puzzleanddragons.us/single-post/perfect-for-returning-new-players-a-guide-to-recent-major-updates-2602
   Beginners Support Team mailed after the tutorial (Nov 2023); Story Dungeons use fixed teams; video
   continue (Jun 2024).
5. Major updates in the last 3 years, Mar 5, 2024:
   https://www.puzzleanddragons.us/single-post/major-updates-in-the-last-3-years-240305
   Normal clear status reset so first-clear Magic Stones pay again; Technical first clears pay 10,000
   Monster Points; Story Dungeons "only playable with Fixed Teams".
6. Ver.21.7 Update, Oct 24, 2024: https://www.puzzleanddragons.us/single-post/ver-21-7-update-241023
   Technical Dungeons and Multiplayer unlock rank raised from 6 to 50; Normal and Technical move to "Stage".
7. Ver.20.3 Update, Nov 25, 2022: https://www.puzzleanddragons.us/single-post/ver-20-3-update
   On select Normal and Technical floors, "Floors with 5 Battles > changed to 3 Battles" and "Floors with
   7 Battles > changed to 5 Battles"; each stage's final floor excluded; 10,000 MP first-clear reward.
8. Ver.19.9 Update, Mar 17, 2022: https://www.puzzleanddragons.us/single-post/ver-19-9-update
   Normal Dungeons free until first clear; the chain ran "Stage 1-1: Departure Tower - Stage 3-14:
   Legendary Earth"; Training Arena-No Continues needs a Legendary Earth clear.
9. Super Beginner Support Event, Feb 23, 2024:
   https://www.puzzleanddragons.us/single-post/super-beginner-support-event-240226
   For "new and returning players": 0-stamina Story and Technical floors, a 10-stamina Training Dungeon
   ("Easy to clear"), a tutorial pack, and Master Fagan's Training with a fixed team per floor.
10. Story Dungeon post, Jul 1, 2021:
    https://puzzleanddragons.us/single-post/new-story-dungeon-the-four-guardians-meimei-s-training-added
    "Story Dungeons are available after reaching Rank 20." Fixed teams. 1 Magic Stone per first-clear floor.
11. Tutorial Overview, Sep 16, 2021: https://www.puzzleanddragons.us/single-post/tutorial-overview
    Five tutorial parts; part 2 covers "Selecting a Helper".
12. FAQ, Tutorials, Tips: https://www.puzzleanddragons.us/frequentlyaskedquestions ,
    https://www.puzzleanddragons.us/tutorials , https://www.puzzleanddragons.us/tips
    Friend slots stop growing at 50; team cost limits; video titles ("Team Building & Helpers", "Friends").
    No text on helpers, leader multipliers or difficulty.

Japanese guide sites:

13. AppMedia Stage Dungeon list, header 2026-10-11: https://appmedia.jp/?p=79773035
    Per-floor stamina and battle counts for Stages 1 to 5 and the Arenas, read verbatim.
14. Game8 Magic Stone party guide, updated 2026.02.20: https://game8.jp/pazudora/548874
    Announces the Normal plus Technical renewal into Stage Dungeons, "unlocked per rank"; two farming
    parties and how far each clears.
15. Game8 leader ranking, updated 2026.11.24 (JST): https://game8.jp/pazudora/18865
    Stat tables of current top leaders (ATK, RCV, damage reduction).
16. kamigame Technical dungeon list, updated 2025/05/22 (pre-renewal; stamina and EXP only):
    https://kamigame.jp/puzzle-dragons/%E3%83%80%E3%83%B3%E3%82%B8%E3%83%A7%E3%83%B3/%E3%83%86%E3%82%AF%E3%83%8B%E3%82%AB%E3%83%AB%E3%83%80%E3%83%B3%E3%82%B8%E3%83%A7%E3%83%B3/index.html

Community and reference:

17. Mantastic, "New or Returning to PAD? What to Play", Nov 23, 2021:
    https://mantasticpad.com/2021/11/23/new-or-returning-to-pad-what-to-play/
    Play Normals until a wall, then Technicals; names the Training Arenas as the Normal wall.
18. Mantastic, "New Player Help Guide" (undated, probably 2015 to 2016):
    https://mantasticpad.com/classic-help-guides/new-player-goals-and-what-to-strive-for/
    Alternate Normal and Technical at walls; expect to replay dungeons; ask friends for helper leaders.
19. Mantastic FAQ, Mar 2018: https://mantasticpad.com/2018/03/29/puzzle-and-dragons-frequently-asked-questions/
    Departure Tower is "the starting dungeon"; spending a stone to continue is "generally unwise".
20. Community Google Doc guide (about 2017 to 2018, outdated):
    https://docs.google.com/document/d/e/2PACX-1vTe0RFt3wNHjFTdehvaGqHyQZUdOizKDxpdRGhd4GN8eXWvYMBno6ZsNoyZoz26h7lNyBU_IvXW0gvP/pub
    "Continues: NEVER DO THIS!"; team cost and stamina grow with rank; dungeon sections summary-only.
21. HandWiki mirror of the Wikipedia article (edited Feb 2024): https://handwiki.org/wiki/Software:Puzzle_&_Dragons
    Helper and continue rules; Normal vs Technical enemy behavior.
22. Super Mario Wiki, damage calculations of the 3DS spin-off "Super Mario Bros. Edition" (a different,
    gentler game): https://www.mariowiki.com/Puzzle_%26_Dragons:_Super_Mario_Bros._Edition_damage_calculations
    Leader multipliers of that game and how leader and helper stack.

## Q1. How easy are the first dungeons today?

- [V 1] Since Ver.23.0 (April 2026) the entry content is **Stage Dungeons**, which replaced both Normal and
  Technical Dungeons. Stages unlock by player rank. Stages 1 to 5 cost 0 stamina until a floor's first
  clear. Clear data from the old Normal Dungeons did not carry over.
- [V 13] Stage 1 has 10 dungeons. Tower of Departure has 3 floors (3, 3 and 5 battles; stamina 3, 3, 5).
  Each of the other 9 has 5 floors: four floors of **3 battles** and a final floor of **5 battles**.
  Stamina runs 5, 7 and 8 across the stage. Stage 1 totals 48 floors and about 164 battles (derived count).
  Stage 2's Bountiful Land (last listed, with a floor named "A New Journey") costs 10 stamina per 3-battle
  floor and 13 for its 5-battle final floor.
- (derived) The Stage 1 names (Tower of Departure, the volcano and glacier dungeons) look like the old
  first Normal dungeons ([V 19] calls Departure Tower "the starting dungeon").
- [V 7] The 3-battle floors date from Nov 2022, when select 5-battle floors became 3 and 7-battle floors became 5.
- [V 11] The tutorial has five parts: controls, enemies and eggs (with "Selecting a Helper"), mass
  attacks, attributes, skills.
- [V 4, 7, 9] The tutorial pays out a lot: a Beginners Support Team by mail (Nov 2023), a Leveling
  Material Set, Awoken Badges, and in a 2024 event 100,000,000 coins, 100,000,000 EXP Stock and 50,000
  Monster Points. (derived) So a new player probably starts Stage 1 with a ready-made team; its strength
  was not found.
- [V 10, 5] Story Dungeons (rank 20) use fixed teams; [V 17] it is "a fixed team that has the capacity to
  clear the dungeon". [V 9] Master Fagan's Training is "a beginner-friendly dungeon, where each floor will
  have a fixed team".
- No fetched page gives early enemy HP or ATK, or any fail rate for new players. (recall, unverified)
  First-floor enemies die to one or two matches and hit lightly. (derived) Free first clears, mailed
  teams and fixed-team practice content all point to very few early failures, but no number backs this.

## Q2. How fast does it ramp, and where is the first wall?

- [V 17] The named Normal wall (2021) was the **Training Arenas** (TA1 to TA3): "I would play all the
  Normal dungeons possible and then switch to Technical when you hit a Wall"; the Arenas' "higher levels
  are quite difficult". The Technical walls were the Ultimate and Alt. Arenas.
- [V 8] Training Arena-No Continues needed a clear of Legendary Earth, Stage 3-14, the end of the Normal
  chain. (derived) So the wall sat behind most of the chain, which spanned three stages (Stage 3 alone had 14 dungeons).
- [V 1] Ver.23.0 moved Training Arena floors into the Training Dungeon. No fetched source names a wall
  inside the current Stage Dungeons. The Training Arena wall is pre-2026 data.
- [V 18] Older advice: "Attempt the hardest normal dungeon you can see, if stuck switch to technical, then
  switch back if hitting another wall." Also: "you are going to have to play dungeons over and over again."
- [V 13] The ramp shows in stamina and floor length. Stages 1 to 4 keep the same dungeon shape (four
  3-battle floors and one 5-battle final floor in the rows read), with stamina rising from 3 to 8 (Stage 1)
  to 10 to 13 (Stage 2). The first listed Stage 4 floor has 8 battles. Stage 5 floors have 6 to 10 battles at
  99 stamina, and some carry rule tags ("no same character", "no recovery", "all attributes required").
  Arena 2 floors run 10 to 15 battles at 99 stamina.
- [V 6, 2] Harder tiers are rank-gated: Technical moved from rank 6 to rank 50 in Oct 2024, and a 2026
  Arena 1 dungeon needs rank 600.
- [V 14] Game8's farming parties: one clears up to the Magic Stone Dragon Great Cave and, per the page,
  cannot handle the 10-battle floors; another clears up to Machine Noah (a Stage 5 floor). (derived) These are
  experienced-player teams. No source says where a true starter team first fails.

## Q3. Clear expectations (battles, turns, win rates, continues)

- [V 13] Battles per floor: 3 on ordinary floors and 5 on a dungeon's final floor through Stage 4 (rows
  read), 6 to 10 in Stage 5, 10 to 15 in Arena 2.
- No published win rates, turns per battle or turns per dungeon were found. (recall, unverified) Early
  trash dies in 1 turn per battle and early bosses in 2 to 4, so a 3-battle floor takes 3 to 5 turns and a
  5-battle final floor 6 to 10.
- [V 20, 19] Guides say not to buy continues: "NEVER stone for continues"; spending a stone is "generally
  unwise". [V 21] A continue refills HP and resets the board. [V 4] Since Jun 2024 a continue can be had by
  watching a video "in dungeons where Continues are available".
- [V 18] The expected loop is retry and grind ("play dungeons over and over again"; "Go at your own pace").
- (derived) PAD makes early failure rare and later failure cheap. The video continue lowers the cost of a loss.

## Q4. The helper's role early

- [V 11] Picking a helper is taught in the second tutorial part, before team editing.
- [V 21] The helper comes from another player. Before Ver.7.4.1 only friends' leader skills worked;
  Ver.7.4.1 made non-friend ("adventurer") helpers' leader skills active too. Guests exist and count.
- [V 20, summary-only] A team is "your Leader, four Subs, and a Friend Leader".
- [V 3] The game has Helper Settings, from which some monsters are excluded. [V 12] Friend slots stop growing at 50.
- [V 10, 9] Story and Fagan dungeons use fixed teams, so the most guided beginner content has no helper choice.
- [V 18] For hard content the old advice is to find friends whose leader fits ("asking for help").
- (recall, unverified) A helper list, friends and strangers, is offered before every normal run, so in
  practice the player always brings one. Stage 1 does not need the helper's leader skill. Mid content does.

## Q5. Leader skill multipliers, early vs late, and the leader x helper product

- No fetched source gives the main game's early leader multipliers or the starter team's leader skill.
- [V 22, spin-off only] In Super Mario Bros. Edition leader skills run x1.2 to x5.5 ATK. "Multipliers from
  Leader and Helper Skills stack with one another": x1.4 and x1.4 give x1.96; x2.5 and x3 give x7.5.
- [V 15] Current main-game top leaders, Game8 Nov 2026: ATK 120x to 250x, damage reduction 82 to 83%, RCV
  4x to 5x. The fetched text does not say whether these are per leader or leader x helper combined.
- (recall, unverified) In the main game the leader and helper multiply. Early-era (2012 to 2014) leaders
  were about x1.5 to x2 for common monsters and x2.5 to x4 for top gacha leaders, so pairs ran x2.25 to x16.
- (derived) An x8 product cap fits the spin-off and the recalled early PAD scale (x2 times x4, or about
  x2.8 per side). It rests on those two, not on a sourced main-game number. The current 100x+ figures come
  from a decade of power creep and are not a model for a 6-dungeon game.

## Q6. Technical (the second tier) vs Normal

- [V 21] Technical enemies "possess their own skills to increase their damage output or change the
  player's board"; Normal enemies "will only ever cause standard damage". Some Technicals restrict monsters
  or turn off passives.
- [V 20, summary-only] Technicals are "more advanced than Normals" and their monsters "may have special abilities".
- [V 6, 1] Technical unlocked at rank 6, then rank 50 (Oct 2024), and was merged into Stage Dungeons (Apr 2026).
  [V 13] Some current Stage 5 floors carry rule tags (no duplicates, no recovery, all attributes).
- No fetched source gives a numeric Normal to Technical HP or ATK ratio. The difference is described as
  mechanics (enemy skills, team rules), not stats.

## What this means for a game like ours

Mapping (derived): a PAD floor is 3 battles (5 on the final floor), and each battle is one wave. Our floor is one
encounter, so our 4 to 6 floor dungeon is about one PAD final floor long, and our 6 dungeons together are
shorter than PAD's Stage 1. PAD's curve has to be compressed hard.

Suggested numbers, at the recommended level, starter or evolved team plus a helper. Every win % and turn
band below is derived; PAD publishes none.

| Item | Suggestion | Basis |
|---|---|---|
| Dungeon 1 (tutorial dungeon) win % | 98 to 100 | derived from Q1 (free first clear, mailed team, fixed-team practice) |
| Dungeon 2 win % | 95 to 100 | derived; nothing in PAD's Stage 1 is described as hard |
| Dungeon 3 win % | 85 to 95, a first bump | derived |
| First real wall | Dungeon 4 of 6 at the earliest, needing an evolved leader plus a helper | derived; PAD's named wall sat near the end of its Normal chain [V 8, 17], compressed here |
| Dungeons 4 to 6 first-try win % | 60 to 80, rising to 85+ with a fed team | derived from the retry and grind loop [V 18] |
| Turns per floor | trash 1 to 2, elite 2 to 4, boss 3 to 6 | recall and derived |
| Turns per dungeon | early 8 to 15, mid 15 to 30, late 25 to 40 | derived (floors times turns per floor) |
| Continue | cheap and offered early, so a failed run is a short loss | [V 4] video continue; derived |
| Heroic win % (fed team, at level) | 50 to 70 | derived |
| Heroic stat ratio vs normal | x1.0 to x1.3 HP and ATK, plus one added mechanic | derived; PAD sources give mechanics, not a ratio [V 21] |
| Leader x helper ATK cap x8 | keep | derived from [V 22] and recall of early PAD |

Notes for the retune:

- Gate harder content by progression (evolution, level, clears), the way PAD gates by rank [V 6, 2], so
  the stat curve between dungeons can stay gentle.
- Put the Heroic difference mostly in mechanics. That matches the Technical tier [V 21] and the current
  rule tags [V 13]. A small stat bump plus one visible modifier fits PAD's pattern.
- (derived) A fail rate above about 5% in dungeons 1 and 2 would be at odds with how much PAD invests in
  making its first content safe (free first clears, mailed teams, fixed-team lessons).

## Targets for Puzzles & Peons

Set by the team-of-six ticket (#62) from the suggestions above, so every number here is derived. The balance sim
(`tools/sim/sim.lua`, 30 runs a row, about 8 points either way) measures them. The rows that carry a target are the
full team: the starter squad with a recruit as its fifth own member (`+helper` in the sim's labels, the old slot-5
helper) and a wandering adventurer in slot 6. From Shadowfang Keep on the leader is evolved (`*`), as DESIGN.md already
assumes for the hard dungeons.

| Dungeon | Recommended level | Rows that carry it | Win % | Turns per win |
|---|---|---|---|---|
| Elwynn Forest | 1 | each squad at L1 and L3 (four own creatures and an adventurer) | 98 to 100 | 6 to 11 |
| Westfall | 7 | each squad at L6 to L8, with or without its recruit | 95 to 100 | 8 to 13 |
| The Deadmines | 12 | `+helper` L12 | 85 to 95 | 11 to 17 |
| Shadowfang Keep, the first wall | 18 | `*+helper` L18 | 70 to 85 | 12 to 18 |
| | | `+helper` L18, leader not evolved | 60 or less | |
| Blackfathom Deeps | 22 | `*+helper` L22 | 65 to 80 | 13 to 20 |
| Gnomeregan | 30 (24 before #83) | `*+helper` L30 | 60 to 80 | 13 to 20 |
| Every Heroic | the Heroic's | the best leader the level allows (evolved from L12), its recruit and an adventurer | 50 to 70 at the recommended level, at most 85 at the top of the band | the normal dungeon's plus 0 to 4 |

#83 (the long game) moved the top of the chain up its level band (the Stockade 24, Razorfen Kraul 27, Gnomeregan 30) and
rescaled their enemies, so these bands hold at the new levels; DESIGN.md "Pacing targets" has the tables.

**The level-30-plus band (#85, wave 9; derived).** Past level 30 a 2-star stops at its cap, so a team of the squad's
starters with only the leader evolved is no longer what a player brings. The economy model's teams reach Gnomeregan with
every starter evolved (3-star forms, cap 40) and a 4-star leader. The rows that carry these bands are `*e+helper`: every
own member takes its one evolution, the leader its trophy form, with Gnomeregan's helper and an adventurer. A `*+helper`
row (only the leader evolved, the rest capped at 30) is reported beside it and may sit far below.

| Dungeon | Recommended level | Rows that carry it | Win % | Turns per win |
|---|---|---|---|---|
| Scarlet Graveyard | 31 | `*e+helper` L31 | 65 to 85 | 10 to 18 |
| Scarlet Library, Scarlet Armory | 32, 34 | `*e+helper` L32, L34 | 60 to 80 | 11 to 24 |
| Scarlet Cathedral (the end of the band's first dungeon) | 36 | `*e+helper` L36 | 60 to 80 | 12 to 28 |
| Razorfen Downs, Uldaman (#86; wave 9 balance) | 38, 39 | `*e+helper` L38, L39 (the squad's late recruit as helper) | 60 to 80 | about the Cathedral's |
| Zul'Farrak, Maraudon (#91, the endgame) | 42, 45 | `*e+helper`, limit-broken as far as the level needs (`limit = 10`) | 60 to 80 | the late band's 25 to 40 for a seven-floor run (the Murloc squad faster) |
| Their lead-up stages | the stage's | `*e+helper` | 85 to 100, never below the main stage | 4 to 12 |
| Their Heroics | the Heroic's | `*e+helper` | 50 to 70 at the recommended level, at most 85 | the normal dungeon's plus 0 to 4 |

The squads spread here as they do at Gnomeregan: the Murloc squad's two-colour leader runs up to 15 points over a band
and the Kobold squad's Fire-only damage takes the most turns. The turn ceilings follow the late "25 to 40 turns a
dungeon" above, for a five-floor dungeon with a two-phase last floor.

Also:

- Turns per floor: a normal floor 1 to 2, an elite or mid-dungeon boss 2 to 4, the final boss 3 to 6.
- A squad without its recruit (four own creatures and an adventurer) may sit up to 10 points under its dungeon's
  band. The recruit rosters (elemental, worgen, gelihast, gnomes) may sit up to 10 points either side of it.
- The x8 cap on the leader times helper ATK multiplier stays (Q5).
- A Heroic is never easier than its normal dungeon: its multipliers stay at x1 or more (`tests/revision4_test.lua`).
  Where the normal retune already lifts a dungeon, its Heroic multiplier comes down first and the modifier carries
  the rest, the way PAD's second tier differs by mechanics more than stats (Q6).
