# Puzzles & Peons: game design (current)

One coherent description of the game as built. When this file and the code disagree, the code wins (`PuzzlesPeons/Content/*.lua`,
`PuzzlesPeons/Core/*.lua`); fix this file. Module contracts live in `ARCHITECTURE.md`, open work in `NOTES.md`.
How the design got here is in "History" at the end, and the playtest and critique reports are in `docs/research/critiques/`.

A short, replayable orb-matching RPG that keeps the feel of Puzzle & Dragons: plan, drag one orb through the board in a single
gesture, then watch the combos and cascades pay off. The theme is Warcraft: you collect murlocs, kobolds, gnolls, elementals,
undead, worgen, beasts, dragonkin, Defias, naga, gnomes and machines, and their abilities follow who they are.

Pillars:
1. **The drag is the game.** It must be responsive and readable, and the time pressure fair.
2. **Readable cause and effect.** Every match shows which creature it fired, and every enemy shows what it will do and when.
3. **Short sessions.** A dungeon takes 5 to 8 minutes. You can leave at any moment and return to the exact same state.
4. **New creatures mean new strategies.** Leaders, actives and families change how you play, not only how big the numbers get.

## Orbs

| Orb | Key | Theme |
|---|---|---|
| Fire | `fire` | fire magic, explosives, candles |
| Frost | `frost` | frost and water magic, the tides |
| Nature | `nature` | earth, storms, beasts, poison |
| Holy | `holy` | the Light |
| Shadow | `shadow` | shadow, death, fel and curses |
| Heal | `heal` | restores the team, attacks nothing |
| Blight | `blight` | a jammer: enemies create it; it matches and clears but does nothing |
| Bomb | `bomb` | Volatile Bombs (Gnomeregan): an enemy turns orbs into bombs with a fuse; never falls from the sky |
| Poison | `poison` | Poison orbs (Heroic Westfall): an enemy turns orbs into Poison; matching them hurts your team; never falls from the sky |

Advantage cycle: Fire beats Frost, Frost beats Nature, Nature beats Fire; Holy and Shadow beat each other. Advantage deals
x2, disadvantage x0.5 (`Orbs.mult`). The battle UI shows a strong/weak arrow over each enemy while you aim. Normal skyfall draws the
six real orbs at equal weight and never Blight.

## Board and the move

- The board is 6 columns x 5 rows, or 7 x 6 when the leader grants it. A new board never contains a ready match.
- **Board size (Core, #46, #47, #48):** a run's board carries its own size. Only 6 x 5 (the default) and 7 x 6 are valid
  (`Run.BOARD_SIZES`); a saved run of either size resumes, and any other size is refused. A **leader effect `boardSize = "7x6"`**
  makes the run start on 7 x 6: only the slot-1 leader counts (`Skills.boardSizeOf`), never the helper, because the two leaders that grant it
  (Wide Survey, Open Cavern) are priced against that board and a helper would let any strong leader borrow it. The tutorial run is
  always 6 x 5. The battle draws the size the run has: a 6 x 5 board takes the 384 x 320 board area with 64 px cells; a 7 x 6 board fits
  the same area with 53 px cells (371 x 318, centred across, flush with the window's bottom), so the 400 x 660 window never changes. A
  7 x 6 cell is 17% smaller (69% of the area). While a 7 x 6 run is on screen the window's smallest scale follows the 53 px cell
  (`UI.SetBoardCell`): at UI scale 1.0 the floor is still 0.70 (a 37 px cell); at UI scale 0.64 the floor would be 1.06, which the window
  cannot exceed, so it stops at 1.0 and the cell is **34 px on screen**, 2 px under the usual 36 px floor, which is accepted (the orb is
  still 31 px and the drag hysteresis 4 px). Every board hazard sizes itself from the board, not from 6 x 5 numbers: the cave-in rubble (cols +
  rows - 1 cells), a bottom-row flood (7 cells), taped lines (6 tall, 7 wide), cloud patches, the forced start and every cap
  (`Board.lockMax`, `Board.poisonMax` keep the 6 x 5 share of the cells: 12 and 8 on 30 cells, 17 and 11 on 42).
- **Pick up** any orb with the left mouse button. As the cursor moves, the held orb swaps with every cell it enters, diagonals
  included; moving back swaps back.
- The **move timer** starts on the first swap, not on pickup, so you can pick up and think. Base time is 6 s for every player,
  with no setting, so Ranking Tournament and Proving Grounds scores compare fairly (#118). Leaders, awakenings, badges, actives,
  supplies, haste and fog change it, with a floor of 2 s.
- The move ends on release or when the timer expires. If the cursor leaves the board the held orb clamps to the nearest edge
  cell. Releasing with no swap cancels the move, so no turn passes.
- **Resolution:** find matches, clear, gravity, seeded skyfall refill, repeat while new matches form (cascades). A match is a
  line of 3+ orbs of one type; matched orbs of one type that touch orthogonally are **one combo** (an L, a T, stacked lines). Every
  cascade adds combos.
- **Shapes:** each combo records its shape: `four` (exactly 4 orbs), `row` (a full row), `L` (two lines of 3 sharing a corner, 5 orbs),
  `cross` (a plus of 5) or `box` (a 3x3 square), plus `fullCol`. Shapes pay nothing by themselves; awakenings and leader skills read them.
- **Orb modifiers:** an orb can carry modifiers (`board.mods`: enhanced, locked, hidden and the like, added by later mechanics). They
  move with the orb, survive a type change and go when the orb is matched.

## Team

- Six places (#62): five of your own creatures and a helper. **Slot 1 is the leader. Slot 6 is the helper**, a creature
  borrowed for one run from a friend, a guildmate or a wandering adventurer, never one of your own: its leader skill also
  applies and multiplies with the leader's. The stacked ATK multiplier is capped at x8 (`Skills.LEADER_ATK_CAP`; the PAD
  research keeps it, `docs/research/pad_difficulty.md`). Saved teams hold slots 1 to 5. Slot 6 is drawn at the right end of
  every team row (battle, Home, Team), after a wider gap; a run with no helper picked plays without one. See "A team of six".
- Team HP is the sum of member HP and team RCV the sum of RCV, after leader multipliers. Empty slots are allowed.
- **Saved teams:** up to five, numbered Team 1 to Team 5. One is the current team, the one dungeons take. On the Team screen a row of five tabs
  switches between them; "+" on a free place saves a copy of the current team there and switches to it, and Clear frees the current team's place
  (the last team cannot be cleared). Home has tabs for the saved teams in its team panel once a second team exists. Teams are locked during a run.
  The same creature can be on several teams. Teams have no names: a tab shows the team's number, and on the Team screen its leader's icon.
- A creature has a main attribute, an optional sub attribute, a family, HP/ATK/RCV, one active skill and one leader skill. Rarity
  sets the level cap (#83): 1 star 15, 2 stars 30, 3 stars 40, 4 stars 50. A limit break raises a creature's cap by up to 10 more
  (see "Limit break and plus points"). A stat range in `Content/Creatures.lua` runs from level 1 to the rarity's **stat level**,
  the cap before #83 (15, 20, 25 and 30 for 1 to 4 stars, `ns.RarityStatLevel`; a creature may set its own `statLevel`), and growth
  keeps that slope up to the cap (`Progression.stats`). So every creature has exactly the stats it had before #83 at every level it
  could reach then, and more above: nobody lost a level or a point, they only gained room to grow (`tests/longgame_test.lua`).
- **The 4-star tier (#83).** Cap 50 and six latent slots. Its members are the boss recruits' evolved forms and the top evolutions:
  the seven forms generated from 3-star bosses (Hogger the Dread, Rhahk'Zor the Huge, Master VanCleef, Warlord Gelihast, Ancient
  Ghamoo-ra, Electro 9000, Overlord Thermaplugg; 4-star by the rule that a generated form is one star above its base),
  Packleader Nandos (Wolf Master Nandos's trophy form), and the three starter leaders' forms (Murloc Tidecaller, Kobold
  Candlekeeper, Peon Foreman), the evolution every player makes first and the leader of every evolved balance row. The four
  authored ones were 3-star: they keep their stat lines (stat level 25) and their tuned awakenings (4 or 5, the most a form has),
  and gain the cap and the slots (`ns.FourStarAuthored` in `Content/Evolutions.lua`). The trophy forms of 2-star recruits (Lady
  Sarevess, Crowd Pummeler 9-60, the Fanglord, the Twilight Invoker, the Defias Ringleader, the Razorfen Earthcaller) stay 3-star:
  one star above their base like every other evolution. A 4-star releases for 100 gold and 14 Commendations at level 1.
  #85 adds the Scarlet Cathedral's pair, the boss recruits Scarlet Commander Mograine and High Inquisitor Whitemane (3-star):
  Mograine's Might makes Grand Commander Mograine and Whitemane's Chapeau Grand Inquisitor Whitemane, both 4-star (stat level
  30), his leader ATK and hers HP and RCV for the Scarlet family (see "The Scarlet Monastery"). #86 adds Amnennar, Crypt Lich
  and Archaedas, Vault Keeper as 4-star trophy evolutions from the late chain. #91 adds the endgame's two: the Mallet of
  Zul'Farrak makes Gahz'rilla, Sacred Hydra (level 42, 3,400 gold) and the Gemshard Heart makes Theradras, Stone Queen (level
  45, 4,000 gold).
- Families: murloc, kobold, peon (peon, peasant, laborer-type folk), gnoll, beast, elemental, undead, defias, dragonkin, worgen, naga,
  twilight (the Twilight's Hammer), gnome and mechanical (shown as Machine). A creature may have a second family that leader skills also
  count: the Peon squad's Gnome Tinker is a Peon and a Gnome, and Mekgineer Thermaplugg a Gnome and a Machine. The one-family medal
  reads the first family only.

- **One stat number everywhere (#53).** A creature's HP / ATK / RCV on the Team detail, in the Upgrades panel, on the
  battle card, on Results and in the Book are what it brings to a run (`Run.shownStats`): its level stats with plus
  points and limit break, then its stat awakenings and stat latents. The stat line's tooltip lists those layers.

### When the late systems appear (#53)

- A new save sees none of assists, team badges, Upgrades or latent slots. Each shows on the Team screen the first time
  it becomes useful, and stays: **badges** when the first badge unlocks (the Elwynn clear), **Upgrades** when the first
  material is held, **latent slots** when the first token drops (the shop's token rows wait for the same moment),
  **assists** after the first Westfall clear. A save that already uses a system (an assist assigned, a badge worn, a
  plus point or limit break bought, a token fitted) opens it at once. Nothing is taken away: an open system stays open.
- Each system opens with a one-time hint in the helper line's place ("New: team badges. Each saved team can wear one.
  Your first is unlocked."), one at a time after the helper hint, dismissed with Got it. A save that opened a system by
  already using it never sees that hint. The flags live in `profile.tutorial` (`open_<system>`, `hint_<system>`) like
  the helper hint, with no save version change; Start over resets them with the rest of the profile.

### When the systems open (#81)

The #78 review counted twenty named systems in a new player's first 25 minutes. Five of them now open when they first
pay off, the way the Team systems above do (`Core/Onboarding.lua` has the rules, `UI/Data/Features.lua` the flags):

| System | Opens | Until then |
|---|---|---|
| The Innkeeper's Ledger | when the first run is over, so it stamps on the Home after the first Results | no page; the first Home is the player's own |
| Feats | with the first Feat | the Bounties button is locked, its tooltip "Opens with your first Feat." |
| The Bounty Board | when Westfall is cleared; the first board is posted at that moment, so play counts from then | the Weekly tab is locked, "Opens when you clear Westfall." |
| The Quartermaster | with the first Commendation (the first release), or when Ragefire Chasm is cleared | the Recruit tab is locked with its gate |
| The daily | its banner shows when its first tier opens (Westfall) | no banner; before, it sat locked for ten minutes after Elwynn |
| Contracts | as before, with Westfall | no panel; the locked line is gone from Home |

The review proposed Westfall for the Quartermaster. Westfall's clear already opens Ragefire Chasm, contracts, the daily,
the Bounty Board, two zones and the assists, so the Quartermaster waits one dungeon more unless the player releases a
creature first. A system that opens gets a "new" dot on its nav button until its screen is visited, and the Bounty Board
and the Quartermaster each get one notice beside the window ("New: the Bounty Board"). The Ledger and the daily show
themselves, and Feats arrive with their own Feat alert. The flags are `profile.tutorial` `open_`, `hint_` and `seen_<system>`;
nothing is hidden from the core: Feats, Candles and bounty progress commit whether or not their screen is open.

Home also lost its medals legend and the "Pick a dungeon to start a run" paragraph (each medal's tooltip names it), and
the locked contract line. The counts (`tools/qa/review78_count.mjs`), before and after, are in the #81 report.

### The Next line (#81)

One goal on Home, from one ordered table (`Core/Goals.lua`, `Goals.ORDER`). The first source with something to say wins:

1. **prepare**: the team is behind the frontier. It averages under the frontier dungeon's recommended level (its main
   stage's, so the lead-up stages train for the boss), or hard content is next and the leader is not an evolved form. It
   says the first fix open right now: a team member that can evolve, a replay for XP (wave 8, the "behind" goal below),
   the leader's evolution (with what it still needs),
   Train (the lowest member with room under its cap, when the gold pays for a level), at the cap (wave 8, `Game.capSinks`:
   the lowest capped member's limit break when its gold and material are in the bag, else plus points for a member at its
   final cap) or an Idol for a locked awakening. When nothing helps it stays quiet.
2. **evolve**: a creature on the team can evolve now.
3. **frontier**: the next stage ("Fargodeep Mine, stage 2 of 4 in Elwynn Forest.") or the dungeon whose clear opens the
   next ("Clear Elwynn Forest to open Westfall.").
4. **spend**: Candles enough for a draw, Idols with a locked awakening on the team, or a limit break the team can pay
   for now (wave 8). Plus points never show here: they have room for a long time and would bury the medals and the contract.
5. **daily**: today's daily is open and its first win, a Candle, is still to come.
6. **medal**, 7. **grade** (the Proving Grounds' next grade; #99: the line says "reach grade A", the word the tournament
   uses), 8. **contract**, 9. **collection**. #99 adds forms, heroic, tournament and build after the chain (below).

While the chain has a frontier, 4 to 9 never show: the line is the stage, with one exception, the behind goal.

**The behind goal (wave 8).** When the team averages more than a level under the frontier stage's recommended level (the
stage's own, a lead-up stage's too: `ctx.level < want - 1`, `Goals.farBehind`) and nothing can be done about it right now
(no Train level is affordable, no limit break or plus point at the cap, no Idol to place), "prepare" says to replay the
cleared chain stage that pays the most creature XP a minute: "Next: Replay Ragefire Chasm for XP: your team is level 12 and
The Courtyard asks for level 14." (`Goals.replayStage`: repeat XP, every floor's and the boss's, over 3 turns a floor plus 3
between runs.) Only stages at least a level under the team's (`Goals.REPLAY_MARGIN`), so a replay is a near-certain win;
chain dungeons only, not zones, dailies or Heroics. A click on the line starts that stage, the helper question first when it
is due, as its row's Start would. The goal is quiet when every team member is at its cap (the XP would be lost) or no
cleared stage is a level under the team. It overrides #81's "the line is the stage" for this case only: it is the one goal
that sits ahead of the frontier stage. It comes after a ready evolution and before the leader's evolution prep in
`Goals.FIX_ORDER` (evolveReady, replay, evolvePrep, train, atCap, awaken); it checks train, atCap and awaken itself and
stays quiet when they have something, so the order of #81's other fixes is unchanged. The economy model leaves the chain by
the same rule and farms the stage the goal names (`Goals.replayStage`); its report counts its farm runs by why it left the
chain and what the line said. In the twelve wave 8 runs (three squads, seeds 1 to 4) 167 to 180 runs each were behind the
frontier stage and the line named the same stage before all but 12 to 14 of them, never another stage; the 12 to 14 are
Gnomeregan's main stage, which opens nothing new, so #81's frontier (the stage, or the dungeon whose clear opens the next) has
nothing there and the line shows a medal. The model applies the rule to its own chain stage. Up to 10 more left the chain after
a loss (the model waits half a level, the line says the stage), and 124 to 221 came after the chain was done. #86 extends
the Next line's frontier to the final main stage, so Uldaman gets the same level and replay advice as the other dungeons.

**How many wins are left (#99).** The behind goal says how far the climb is: "Next: Replay Scarlet Cathedral for XP: about
18 more wins until The Troll Graveyard (level 41)." The count (`Goals.winsLeft`) is the replays the line itself will ask for:
wins until the team's rounded average is a level under the stage (where `Goals.farBehind` lets go), each paying the repeat XP
of the stage `Goals.replayStage` names at the team's level then, so a better stage opening on the way is counted too. It
runs on a copy of each member's level, XP and cap. Base XP only: Rested XP and a Train level bought from the replays' gold
can make it fewer, hence "about". When caps keep the average short within `Goals.WINS_MAX` (300) wins, the goal keeps the
old sentence ("your team is level 39 and The Troll Graveyard asks for level 41"). The count is what the line asks, not wins
to the stage's own level: a flat level-39 team on the Cathedral (2,820 XP a win) needs 35 wins to reach 41 and 18 to reach
40, where the line goes back to the stage. The goal's choice of stage and the rule that shows it do not change.

**After the chain (#99).** Once every chain dungeon's main stage is cleared (`Goals.chainDone`; the Proving Grounds is not
part of the chain), three sources lead with things a finished player can do now. Each one checks the chain itself and
goes quiet once obeyed. The order is prepare, evolve, frontier, **forms**, spend, daily, **heroic**, **tournament**, medal,
grade, contract, collection.
- **forms** (ahead of spend, whose limit break buried it): the cheapest evolution anywhere in the collection, the bench
  too, into a form no collection entry has yet, when its level, trophy and gold are there now: "Evolve Defias Pillager into
  Defias Overseer for 1,500 gold: a new form." (The trophy, when one is needed, is in the bag already.) A spare copy of an owned form is no goal. A click opens
  Team with that creature selected.
- **heroic**: the first Heroic in chain order the team is within a level of whose weekly Candle key (`heroic:<dungeon>`,
  written when the win pays) is not written this week: "Heroic Elwynn Forest: win it this week for 2 Candles." Quiet
  without a clock. A click starts the Heroic run, the helper question first.
- **tournament**: the Ranking Tournament is open, the player has no score this week, and the active team (no helper)
  meets this week's rule: "Ranking Tournament: your team fits this week's rule (No Fire). Play it for a grade and
  Candles." In an open week: "any team may enter this week." A click opens the tournament panel. The source reads
  `profile.tournament` and never creates it.
- **medal**, after the chain: a Restricted medal is a goal only when a saved team meets its rule (`Goals.restrictedTeam`,
  `Game.restrictedCheck` without a helper, the active team first). When that team is not the active one the line names it:
  "... Team 3 qualifies." Swift medals are said as before.
- **build** (after grade, before the contract, which always has something to say): the first Restricted medal no saved
  team meets, as the team to build: "Build a team with no Fire creatures for the Restricted medal in Elwynn Forest." A
  click lights the medal, whose tooltip says which teams qualify.
Before the chain is done, medal behaves as it always did and build is quiet.

**Short forms (#99).** A late save fills Home, so the Next line usually has one line and shows its short form (the tooltip
keeps the full sentence). The short forms keep what #99 adds: "Replay Scarlet Cathedral: about 33 more wins." ("for XP"
makes way for the count), "Elwynn Forest medal Restricted: Team 4 qualifies.", "Build a team for the Restricted medal in
Elwynn Forest.", "Evolve Kobold Miner: a new form.", "Win Heroic Scarlet Armory this week.", "Play this week's Ranking
Tournament." The longest of each fits one line (`endgame99`).

Before wave 8, #83's curve left a new team at level 7 in front of Ragefire Chasm (recommended 9) and a Train level cost
1,675 against 565 to 965 gold in hand: the wave 8 integration walkthrough lost Ragefire's last stage 10 times in a row,
and nothing on Home said to replay. Wave 8's early curve ("Progression and rewards") brings the team to each early dungeon
at its level on first clears, so in the walkthroughs the goal first shows after the Deadmines, where the slowdown before
Shadowfang Keep begins.

Never: gold on its own (the old line nagged at 300 gold after the first run), Train for a member at its cap (its limit
break or plus points show instead, and only when they can be paid), an evolution
of a bench creature, or "Next: Next stage". Other systems add a source with `Goals.add(name, fn, before)` or a fix for
"prepare" with `Goals.addFix(name, fn, before)`; a new goal kind also needs a line in `UI.Data.GOAL_KINDS` and in
`Home/Next.lua`.

### While you were away (#81)

An established save (anything cleared) gets one page on its first open after an update, before the Ledger: the dungeons
and zones open and never entered, the stages still to win for their Candle, the daily, the Bounty Board, Feats (with how
many are earned), the Ledger, a live holiday event and the Quartermaster, each with a button that goes there. Lines only
appear for what the save has open and has not used (`Onboarding.away`). It shows once per `Onboarding.AWAY` id (bump it
when an update brings something a returning player should hear about), and Settings > What's new opens it again. A new
save is marked seen at its first Home without the page. The systems it names give no notice and no dot afterwards.

Wave 8: a save migrated to v13 opens the page on "Level caps rose: 2-star to 30, 3-star to 40, and a new 4-star tier
reaches 50." (built from `ns.RarityCap`; its Open button goes to Team). A save born on v13 never gets that line. The
same migration gives the save Rested runs as a welcome back (all three since #100).

### While you were away, wave 10 (#100)

The second whole-game review opened a save the wave 9 build made at Uldaman with the wave 10 build and got no page, no
toast and no dot: `Onboarding.AWAY` was still `"wave8"`. It is `"wave10"` now, and three lines lead the page, each only
when it applies to the save:

- Endgame (`Onboarding.ENDGAME`: Zul'Farrak, Maraudon, the Sunken Temple, Blackrock Depths): the ones open and not
  cleared, and the next locked one with a count of the rest ("Endgame: Zul'Farrak is open. Maraudon and 2 more follow.").
  With none open: "4 endgame dungeons past Uldaman: ...". None once all four are cleared. These four leave the generic
  "New dungeons" line. Show points at the first open one (else the first locked one).
- The Ranking Tournament, until the save has a score (a best, last week's result or a win). Open goes to its panel.
  While it is locked the line names its gate and has no button.
- The holidays: how many a year (`#ns.EventOrder`, nine) and the one live now by its full title ("On now: Feast of
  Winter Veil."), whose Open goes to its panel; on a date with none live, the next one and how many days away ("Next:
  Lunar Festival, in 28 days."); with no clock, the count alone. It replaces the old event line.

The caps line keeps its own id (`Onboarding.CAPS_AWAY`, wave 8): a save that never saw the wave 8 page (the first review's
v8 veteran) still leads with it, once. The page that tells it marks `caps_wave10` (Settings' What's new keeps it) and
`away_wave8` (the next update's page does not lead with it). A save that saw the wave 8 page never gets it again.
The page holds twelve rows; past ten each row is 34 high instead of 40 so the page fits the window.

Also from the review: Home opens on the frontier for every save, the furthest open chain dungeon not cleared (it was the
first, so a veteran whose chain gained Ragefire Chasm and the Stockade opened on Elwynn); the Next line's dungeon still
wins, and zones and the scored dungeon are not the chain. The welcome-back Candle grant (`Rank.repair`, paid while the save
loads, before there is a clock) is stamped with the time of the first login that has one (`Rank.login`), so the Candle
tooltip no longer says "latest 14d ago" above it.

### What's new in 1.0 (#119, #120)

`Onboarding.AWAY` is `"v1_0"`, so every established save gets the page once more after the update. Since #120 the page
leads with the release notes: "New in 1.0.0:" and up to six lines (`UI.Data.RELEASE_NOTES_MAX`) from the top entry of
`Content/Changelog.lua`, then the save's own lines as before. With release notes and no lines of its own, the subtitle
reads "You have tried everything that is open." `CHANGELOG.md` keeps the long form of the same notes. Six notes cost 90
px, so a page of twelve rows shrinks them to fit the window: about 31 high in a 660 window, just over the 30 floor
(`ROW_H_MIN`). A seventh note would need fewer rows or a shorter note line.

### Assists and team badges (#9, #37)

- Each occupied slot of each saved team can carry one **assist**, another owned creature outside
  that team. It replaces the host's active with the donor's active at the donor's skill level, with
  **+2 turns added to its cooldown**. The host keeps its level, stats, attributes, families, leader
  skill and awakenings. No donor stats, plus points or awakenings transfer. Skills still use the
  host's attack/team recovery as their effects specify. Changing or removing an assist costs nothing.
- An assist cannot also occupy a member slot or assist a second slot on the same team. Remove its
  assignment before adding it to that team. Other saved teams may use the same creature independently.
  Assists stay with their **slots** when members swap, are released when a slot is emptied, and copy
  or clear with a saved team. An evolved donor supplies its new active the next time a run starts.
  A running team's active, donor identity and cooldown are fixed snapshots.
- Assists are **not extra team members**: they add no attributes, families, bodies or full team XP.
  They can receive ordinary bench/camp XP. Restricted medals inspect the actual hosts, including the
  equipped active: a healing assist breaks **No healers**, while a Fire assist on a non-Fire host
  does not break **No Fire**. Borrowed helpers use no assist. Slot 5 is an own slot like the others (#62),
  so its assist plays whenever the team does.
- A badge has one name (Surveyor's, Mender's, Defender's, Vanguard's Badge): the Team button reads it ("No badge"
  with none), the picker lists it, and a saved-team tab shows the team's number with the name's first letter ("1V").
  The Team header counts the team's awakenings in words ("16 awakenings") with every total in its tooltip (#53).
- Team shows one **Assists** button under the selected slot (UI pass #110; it was five sockets). A slot that has an assist
  shows its icon under its card, and a click on the icon opens that slot's picker. The picker lists the creatures outside the team (members
  cannot assist it, so they are not offered), the slot's current assist first and marked In use, in the order and
  colour filter of the collection grid (the same bar, the same settings), with an empty state when no creature outside
  the team can assist (#53). Each row shows the skill, its cooldown and its one-line effect (#110). It shows the inherited cooldown,
  and the detail panel names the equipped skill and donor. An assisting creature has an **A** marker
  in the collection. The collection scrolls two rows at a time to leave space for the Assists row.
- Each saved team can choose **one badge**, for free, or none. There is **no team cost cap**.

  | Badge | Tab mark | Bonus | Unlock: first normal clear |
  |---|---|---|---|
  | Surveyor's Badge | M | +1 s move time | Elwynn Forest |
  | Mender's Badge | R | Team RCV +5% | Westfall |
  | Defender's Badge | H | Team HP +10% | The Deadmines |
  | Vanguard's Badge | S | +1 Skill Boost | Shadowfang Keep |

  HP and RCV bonuses apply once to the team's rounded total after leaders, rounded to the nearest
  integer. They persist through leader swaps, continues and reloads. Move time adds to the 6 s base,
  leaders and active bonuses before the usual minimum of 2 s. Skill Boost shortens starting cooldowns
  by one, with **at least 1 turn left**, matching the awakening rule; it also applies to inherited
  skills and borrowed helpers. It never recharges skills again on a new floor, continue or reload.
  Badge choice appears in the Team header and as a letter after each saved-team number. Assists and
  badges are locked during a run. Old teams default to no assists and no badge.


## Damage and healing (per turn)

For each creature and each combo of its **main** attribute: `base = ATK x (1 + 0.25 x (orbs - 3))`. Its **sub** attribute, if any,
deals 1/3 of that amount from its own combos (1/10 of the main amount when sub equals main). Then multiply by:
- the **combo multiplier** `1 + 0.25 x (totalCombos - 1)`, counting every combo of every type including cascades,
- leader and helper multipliers (conditional ones only when their board condition is met) and active buffs,
- the **attribute multiplier** against the target (x2, x1, x0.5).

Then subtract the target's DEF (minimum 1 when the hit lands). Each creature hits the selected enemy, else the leftmost living,
targetable one. **Mass attack:** if any combo of the creature's attribute has 5+ orbs, its attack hits every enemy, each worked out
separately. Damage beyond an enemy's HP is lost, and attackers retarget when their target dies. Bound members do not attack.

Healing: for each Heal combo `teamRCV x (1 + 0.25 x (orbs - 3))`, times the combo multiplier and the leader heal multipliers.
Healing stops at max HP, and 4+ Heal orbs in one turn also cure poison.

Order inside a turn: board resolution, team attacks in slot order, team heal, status ticks (poison, shield and buff turn
counts), enemy countdowns (an enemy at 0 acts, left to right, then resets), defeat check, floor clear.

## Enemies

Each enemy has HP, ATK, DEF, an attribute and a **countdown** shown beside it. Its **intent is always visible** (icon and text of
its next action), and its numbers are fixed when the intent is shown, so the preview never lies. A pattern is a cyclic list of
actions, plus optional HP-threshold overrides that fire once and an optional preemptive action on spawn.

| Action | Effect |
|---|---|
| `attack` | ATK x mult, optionally several hits |
| `blight` | converts N random orbs to Blight |
| `poison` | damage per turn for N turns (never kills: leaves 1 HP) |
| `bind` | a team member cannot attack or use its active for N turns; with `n` (Kelris's Sleep), that many different members |
| `shield` | the enemy takes less damage for N turns |
| `absorb` | one attribute heals the enemy instead of hurting it for N turns |
| `comboShield` | damage is nullified unless the turn reaches N+ combos |
| `haste` | the move timer shrinks for M turns |
| `heal` | the enemy restores a share of its HP |
| `convert` | every orb of one type on the board becomes another (Curse of the Worgen: Heal to Shadow) |
| `phase` | Shadow Port: the enemy cannot be hit or selected for N moves, but still counts down and acts |
| `veil` | Veil of Shadow: Heal-orb healing is multiplied by 0.5 for N moves (actives and supplies are not affected) |
| `flood` | Rising Water: the bottom rows, or N random dry cells, are under water for N moves (see "Board mechanics"). Cave-in (`area = "cavein"`): the top row and left column, see "Cave-in (Deadmines Heroic)" |
| `bombs` | Volatile Bombs: N random orbs become bombs with a fuse; each one left when its fuse runs out explodes (see "Board mechanics") |
| `lock` | Locked orbs: N random orbs, or every orb of one colour, are locked until matched or unlocked (see "Board hazards") |
| `poisonOrbs` | Poison orbs: N random orbs become Poison (see "Board hazards") |
| `clouds` | Clouds: a w x h patch of the board is drawn as a cloud for T moves (see "Board hazards 2") |
| `hide` | Hidden orbs: N random orbs show a cover for T moves (see "Board hazards 2") |
| `dim` | Dimmed orbs: N random orbs cannot be matched for T moves (see "Board hazards 2") |
| `tape` | Tape: N random columns or rows are walls for T moves (see "Board hazards 2") |
| `forceStart` | Forced start: the next move has to begin on one marked orb (see "Board hazards 2") |
| `awokenBind` | Awoken Bind: the team's awakenings are off for N moves (latents stay on); a 5+ Heal combo takes one off (see "Awoken Bind (#17)") |
| `spinners` | Spinners: N random cells advance their orb one colour per swap of the move for T moves (see "Board hazards 2") |
| `enrage` (threshold) | ATK x1.5 once, below a HP fraction |
| `pattern` (threshold) | a second phase: below a HP fraction the enemy plays its threshold action, then a new cycle (Aku'mai, Thermaplugg) |

Elite enemies (a floor's `elite`) always spawn first. The tutorial floor uses `endure`: an enemy that cannot drop below 1 HP
until a given move.

## Awakenings

Every creature carries 2 to 5 awakenings, passive skills listed in `Content/Creatures.lua` (`awakenings`) and defined in `Content/Awakenings.lua`.
An evolved form has more than the creature it evolves from. A key can appear twice on one creature, and the copies add up. A new creature's
awakenings start locked and open one at a time (see "Unlocking awakenings (#54)" below). An unlocked one is always on: it does not depend on
level, slot or leader. Some count for the whole team: every copy on any of the five members (helper included) adds to the
team's total, and the total helps everyone. The rest help only the creature that carries them.

| Awakening | Scope | Effect per copy |
|---|---|---|
| Enhanced Fire / Frost / Nature / Holy / Shadow Orbs | team | each combo of that orb deals x(1 + 0.05 x copies), x(1 + 0.10 x copies) for a combo of 5+ orbs; it reaches main and sub attacks alike |
| Enhanced Heal Orbs | team | each Heal combo heals x(1 + 0.10 x copies), x(1 + 0.20 x copies) at 5+ orbs |
| Enhanced Combos | self | that creature's attacks x1.5 per copy on a turn of 7+ combos |
| Extend Time | team | +0.5 s of move time |
| Skill Boost | team | every active starts the run 1 turn more charged, never ready before the first move (start cooldown at least 1) |
| Enhanced HP / Attack / Recovery | self | that creature's HP +10% / ATK +10% / RCV +20%, fixed when the run starts |

Where the lists come from: every base creature has its own list (the contract-only recruits included). Each generated evolved or branch form
(`Content/Evolutions.lua`) has its base's list plus one Enhanced Orbs for its own colour (a branch form's new colour), at most five, so a form always has
one more than its base. Some forms also get a shape, resist or killer awakening (see "Shape awakenings, resists, killers, Awoken Bind and latent awakenings").

The order inside an attack (every step is a multiplier): orb factor x orb awakenings per combo, then the combo multiplier, leader and helper (capped at x8),
active buffs, the creature's own awakenings (Enhanced Combos), then an enemy's ATK down. A Heal combo works the same way: orb factor x Enhanced Heal Orbs,
combo multiplier, leader heal, Veil, then RCV down. A leader's flat follow-up hit and flat heal after a matched turn (#30, #31) get their orb's Enhanced
Orbs (Heal for the heal) at a 3-orb combo's rate; ATK down and RCV down do not reach them.

Orb and combo awakenings multiply the attack after the combo multiplier and are not leader multipliers, so the x8 leader cap does not limit them. A bound
member's awakenings still count (a bind stops its attacks and its active, nothing else). Awoken Bind (#17) switches off the per-turn ones
(orbs, combos, time, shapes, resists, killers) while it lasts. Stat awakenings and Skill Boost act once at the start of the run, so it does not touch those.

Where they show: icons with a tooltip each at the right of the creature's attribute line on the Team screen, a list in every creature tooltip, and the team's
totals (one icon per awakening with its copies, team-wide ones first) in the Team header and right of the cards in Home's team panel. The Team and Home
totals line's move time includes Extend Time.

### Unlocking awakenings (#54)

**The rule.** A collection entry may carry `awoken`, the number of its current form's awakenings that are unlocked, counted from the start
of its list in `Content/Creatures.lua`. It is a count, not a set of keys, because five evolved lines do not start with their base form's list
(the Blackfathom Sea Witch, Mechano-Tank, Orc Peon, Murloc Tidehunter and Kobold Geomancer lines). No count means every awakening is
unlocked: that is how every creature owned before this change loads, so a player's creatures stay as they were and the save version
stays 8. A creature that joins now starts at 0. Repair keeps a missing count missing and clamps a number to 0 up to the list's length.

**What unlocks one.** Each unlock opens the next locked awakening in list order.
- An Idol of Awakening (item kind `awakening`, the hydra figurine icon), fed on Team > Upgrades: no gold, refused during a run and when
  everything is unlocked.
- A duplicate recruit (a dungeon drop, a contract or a Candle draw). It still raises the skill level, or pays gold (a material from a draw)
  once the skill is maxed. Results, the draw reveal and the recruit tile say which awakening it unlocked.

**Evolving** keeps the count, capped at the new form's list. Every evolved form has at least as many awakenings as the form it comes from
(a content test checks it), so the count never shrinks.

**Idols (#80).** One roll a won run, on its last floor: 15% on a main stage (a dungeon's, a zone's or an event's; first clears and Heroic
runs included), 6% on a lead-up stage or a daily dungeon (`Awoken.CHANCE`, `Awoken.CHANCE_STAGE`), paid by the victory and listed on Results.
Before #80 each cleared floor had a 75% chance: about 70 Idols an hour against the 15 to 19 a team needs, so a team was fully awakened
in the first quarter hour and 657 to 999 sat unused at hour 10 (the #78 review). The stream still draws on every floor (`run.awakenRng`,
its own), so combat, recruit, material and latent numbers do not move. Feats and bounties pay materials now, not Idols ("Bounty Board
and Feats"); the Ledger's day 5 still pays one a week. A player holds up to 999; a drop past that is lost and not listed. The Candle
shop sells one for 2 Candles under Upgrades, the Quartermaster for 25 Commendations (6 before #80).

**What counts.** Only unlocked awakenings reach the run snapshot (`Run.shownStats` and `Run.member`): the stat awakenings, the team totals and
every effect. A run already in progress keeps the snapshot it started with. A guild helper's record carries the count in its extra field
(`a3`); an empty field (an older peer) means all unlocked. A creature you do not own (the Book, recruit and contract offers, the starter
screen) shows its whole list marked locked, with a fresh recruit's stats.

**On screen.** A locked chip is dimmed with a small padlock; its tooltip says how to unlock it. Creature tooltips head the list
"Awakenings (2/3)" and dim the locked lines. Team totals count only unlocked copies. Team > Upgrades has an Awaken row (the next awakening,
1 idol and how many you hold, the button, "(max)" at the end). The row, the Upgrades button and a one-time hint appear with the first idol or
the first unlock; a save from before the change has nothing locked and sees the hint with its first idol or unlock.

**Balance: the arrival model.** `AWOKEN=arrival` in the sim (`AWOKEN=full`, the default, is the table from before #54 byte for byte;
`AWOKEN=0` locks everything) gives each member what a normal player has unlocked on reaching that dungeon at that level:
1. Victories: the dungeons in order, each won once (its first clear) before the next one opens, then repeat wins of the last one cleared
   until the team has the XP of the row's level. Victory XP only: no training, no defeat XP. An Elwynn row arrives with none.
2. Idols: victories x 0.15, rounded down (#80: one roll a won run; floors won x 0.75 before).
3. Duplicates: the expected recruit drops of each member's line over those wins (base drop rates, no pity), rounded down; a creature recruited
   on the way spends its first drop joining.
4. Each member starts from its duplicates, then the idols go in slot order (leader first, helper last). A row with a later roster first spends
   what the starter squad took while it was the team.
The rate was tuned on the normal rows; Heroic rows assume a fed team and stay on `full`. 0.6 per floor left Peon Deadmines L9 15 points
under (100 runs); 0.75 brings every starter-squad row a player can reach within 10 points of today. By Deadmines L12 every starter squad is fully unlocked,
and every Shadowfang, Blackfathom and Gnomeregan starter row equals `full`.

Win %, 30 runs and 160 samples (`full` is the table from before #54 byte for byte; `0` is `AWOKEN=0` at 30 runs). 76 of the 102 default rows are
byte-identical between `full` and `arrival`, among them every Deadmines L12 and L14 row and every starter row in Shadowfang, Blackfathom and
Gnomeregan. The table lists the six rows #54 named and every row that moved. The Elwynn rows stay at 100 in all three modes.

| Row | Full | Arrival | 0 |
|---|---|---|---|
| murloc westfall L4 | 60 | 47 | 23 |
| murloc westfall L7 | 83 | 93 | 67 |
| murloc deadmines L9 | 43 | 60 | 23 |
| murloc+helper westfall L6 | 87 | 93 | 83 |
| kobold westfall L7 | 90 | 77 | 73 |
| peon westfall L4 | 47 | 30 | 33 |
| peon westfall L6 | 50 | 47 | 63 |
| peon westfall L7 | 80 | 73 | 47 |
| peon deadmines L9 | 43 | 37 | 10 |
| worgen shadowfang L16 | 57 | 50 | 33 |
| worgen shadowfang L18 | 50 | 53 | 53 |
| worgen* shadowfang L16 | 83 | 70 | 60 |
| worgen* shadowfang L18 | 73 | 87 | 87 |
| peon*+helper blackfathom L22 | 73 | 73 | 30 |
| worgen* blackfathom L22 | 70 | 70 | 23 |
| gnomes gnomeregan L24 | 87 | 87 | 50 |

At 30 runs a row moves about 9 points on noise alone (the worgen L18 rows above have the all-locked team level with or ahead of full), so
every row more than 10 under, every row that looked odd, and the ones the rate depends on, ran again at 100 runs:

| Row (100 runs) | Full | Arrival | 0 |
|---|---|---|---|
| murloc westfall L4 | 56 | 44 | 39 |
| kobold westfall L4 | 41 | 30 | 26 |
| peon westfall L4 | 38 | 24 | 27 |
| murloc westfall L7 | 89 | 89 | 78 |
| kobold westfall L7 | 74 | 83 | 69 |
| peon deadmines L9 | 42 | 36 | 16 |
| murloc deadmines L9 | 39 | 48 | 20 |
| worgen shadowfang L16 | 53 | 46 | 27 |
| worgen* shadowfang L16 | 86 | 71 | 56 |
| worgen shadowfang L18 | 60 | 58 | 49 |
| worgen* shadowfang L18 | 89 | 94 | 73 |

The Westfall L4 rows miss by 11 to 14 points at 100 runs. They sit below the normal path. An Elwynn first clear pays 340 XP,
enough for level 5, so a starter squad enters Westfall at level 5, and one Elwynn win pays at most four idols. No rate moves them: at 0.6,
0.75 and 1.0 per floor they measured murloc 45 / 44 / 46, kobold 29 / 30 / 34 and peon 32 / 24 / 30, inside the noise. Westfall was not retuned for them; that
would change the default table and the rows a player actually reaches. Peon Deadmines L9 is the row that set the rate (27 at 0.6, 36 at 0.75).
The worgen* Shadowfang L16 row is the other miss (15 under at 100 runs; L18 and L20 are level). It is a limit of the model more than of the
rate: the roster is Shadowfang's own recruits, so a player has it only after Shadowfang wins the model does not count, and the model also
gives the starter squad the first 11 idols. A player who has the roster has more idols than the row assumes.

## Actives and leaders

Active skills cost no turn. Each has a cooldown in turns that ticks once per player turn and carries across floors. Actives start a
run partly charged: cooldown `max(1, cd - 2)`. A **skill level** from duplicates lowers the cooldown by 1 per level (maximum 2
levels, cooldown never below 2). A duplicate of a creature at its skill cap pays gold (50 x rarity), or a material from a Candle draw.
Either way it unlocks the owned creature's next awakening (#54) and joins the collection as a fresh copy (#74).

Active effects (combinable): `convert`, `spawn`, `delay`, `shield`, `heal` / `healPct`, `cure`, `buff` (by attribute or family),
`moveTime`, `cleanse` (Blight to Heal and cure poison), `gravity` (percent of current HP to all enemies), `strike` (fixed attack at
the target, attribute applies), `reroll` (new board), `drain` (every flooded cell dries), `defuse` (every bomb becomes an orb, Fire by
default). Supplies reuse this vocabulary.

Leader effects: `stat` (static multipliers by family or attribute), `combos` (n combos), `bigMatch` (a combo of n+ orbs),
`rainbow` (n+ attributes matched; Heal and Blight never count), `attrsAll` (every listed type matched), `multiCombo` (n+ separate combos
of one attribute), `moveTime`, `damageReduction`, `healMult`. Conditional effects have a `base` (the multiplier when the
condition fails), so "x1.5, rising to x2.5" is one effect. Each leader skill names the members it affects.

## Roster (`Content/Creatures.lua`)

112 permanent entries: 3 starter squads (4 starters + 1 evolved form each), 37 recruits that drop in the dungeons and zones (15 in the first three, 4 each in
Shadowfang Keep, Blackfathom Deeps and Gnomeregan, 1 each in Ragefire Chasm, the Stockade and Razorfen Kraul, and 1 in each zone) and the 4 evolved forms of their trophies, 2 trophy forms of
contract creatures (#69: the Twilight Invoker and the Defias Ringleader), 17 contract-only recruits (8 with the #30/#31 leaders in
`Content/Creatures.lua`; 9 in `Content/ActiveFx.lua`: 5 with the #27/#28 actives, 2 with #29's and 2 with the #48 board-size leaders), 36 generated
evolved forms (`Content/Evolutions.lua`: 33 material evolutions and 3 branch forms, see the evolution sections), and 1 retired creature (Mine Skeleton:
it no longer drops but saves that own one keep a working creature). Evolved forms are not contract targets. #76 adds two:
the Druid of the Fang (a Wailing Caverns recruit) and the Fanglord, its trophy form. #85 adds ten: the Scarlet Sentry, Adept
and Myrmidon (one recruit a wing) with their trophy forms, and the Cathedral's Mograine and Whitemane with their 4-star forms.
#88 adds seven zone recruits, one in each of its six zones and a second in Stranglethorn Vale ("Zones for levels 25 to 40").
#91 adds seven: the Sandfury Witch Doctor and the Celebrian Dryad (15% drops), Gahz'rilla, Celebras the Redeemed and Princess
Theradras (boss recruits), and the 4-star forms of Gahz'rilla and Theradras ("Zul'Farrak and Maraudon").

**Starter squads** (pick one; leader first). Starter creatures have no drop source except where noted, but every starter
creature is a contract target (see Progression), so no pick locks you out of anything.
- **Murloc Tide**: Murloc Tidehunter (Frost, leader *Mrglglgl!*: Murloc HP x1.3, ATK x1.5, x2.5 when Frost and Nature are both
  matched; active *Tide Call*: 4 Frost orbs), Murloc Forager (Nature, *Forage*: heal 2x RCV and cure; also drops in Elwynn),
  Murloc Oracle (Frost/Nature, *Frost Shock*: delay 1), Murloc Coastrunner (Nature, *Riptide*: Heal to Nature; also drops in Westfall).
  Evolves to **Murloc Tidecaller** (needs Foe Reaper Core, level 12, 600 gold; *Mrglglgl Tide!*: Murloc HP x1.5, ATK x2, x3 with Frost and Nature).
- **Kobold Candle Crew**: Kobold Geomancer (Fire, leader *You No Take Candle!*: +1.5 s, Fire ATK x2.5 on a 4+ Fire combo; active
  *Fire Ward*: Nature to Fire), Kobold Tunneler (Frost, *Dig In*: 50% shield 2 turns), Kobold Vermin (Fire, *Candle Flare*: strike x3
  Fire; also drops in Elwynn), Kobold Laborer (Holy/Fire, *Haul*: Blight to Heal plus 3 Heal orbs). Evolves to **Kobold
  Candlekeeper** (needs Hogger's Trophy Paw, level 12, 500 gold; *Candle Is Mine!*: +2 s, Kobold HP x1.3, Kobold Fire ATK x2, x3 at a 4+ Fire combo).
  The members' forms (an essence each): Tunnel Warden (Frost/Fire), Candle Guard (Fire/Frost) and Ore Hauler (Holy/Fire). The
  Warden's Fire and the Guard's Frost came at the wave 9 integration ("Wave 9 integration"): Candle Is Mine! counts a Kobold
  with Fire as either colour, so it now reaches the Warden, the squad's one Frost hitter against Nature.
- **Peon Work Crew**: Orc Peon (Nature, leader *Zug Zug*: Peon ATK x1.5 at 3 attributes matched, x2.5 at 4, x3.5 at 5, RCV x1.5;
  active *Work Work*: +2 s and 2 Fire plus 2 Holy orbs), Human Peasant (Holy, *Rally*: team ATK x1.5 for 2 turns), Gnome Tinker
  (Fire/Frost, *Overclock*: Shadow to Fire), Forsaken Gravedigger (Shadow, *Exhume*: Heal to Shadow). Evolves to **Peon Foreman**
  (needs VanCleef's Bandana, level 12, 800 gold; *Work Complete!*: Peon ATK x2, x2.5 / x3.5 / x4 at 3 / 4 / 5 attributes).

Zug Zug and Work Complete! apply to Peons only, and Candle Is Mine! to Kobold Fire, because applied team-wide they stack past the x8
cap with an Elemental Fury helper. For the same reason the later leaders are scoped by family, and no leader that counts Gnomes goes past
x2.5: Work Complete! (x4) also counts the Gnome Tinker. `tests/balance_test.lua` enumerates every lead and helper pair one save can own and checks the cap.
The evolved leaders match Hogger's flat x2 when their condition fails and beat it when it holds.

**Recruits and where they drop** (chance per defeated enemy, before pity; bosses are certain on a first clear):

| Creature | Source |
|---|---|
| Kobold Vermin / Kobold Miner | Elwynn: Kobold Vermin 15% / Kobold Worker 15% (Miner: *Mine Gems*, Blight to Fire plus 3 Fire orbs) |
| Timber Wolf, Young Forest Bear | Elwynn: Timber Wolf 15%, Young Forest Bear 12% (beasts; Wolf leads *Pack Hunter*: Beast and Gnoll ATK x1.5) |
| Murloc Forager | Elwynn: Murloc Streamrunner 15% |
| Riverpaw Brute | Elwynn: Riverpaw Runt 12%; Westfall: Brute 15% (*Rampage*: Gnoll ATK x1.5 for 2 turns) |
| Hogger (3 stars) | Elwynn boss (*Big Bad Hogger*: Gnoll and Beast HP x1.5, ATK x2; *Savage Rend*: strike x6) |
| Harvest Golem, Riverpaw Mystic | Westfall: 12% each (Golem: Machine, Fire/Nature, *Thresh*, reroll; *Harvest Time*: Machine HP x1.5, Heal x1.5. Mystic: Holy/Nature, *Healing Wave*, heal 5x RCV) |
| Defias Bandit | Westfall: Trapper 15%, Watchman elite 20%; Deadmines: Overseer 12% (*Brotherhood*: Defias ATK x2, +1 s) |
| Murloc Coastrunner | Westfall 15% |
| Fire / Water / Earth Elemental | Westfall: Defias Evoker / Brine Elemental / Dust Devil, 12% each (Fire leads *Elemental Fury*: Elemental ATK x1.5, x3.5 with Fire, Frost and Nature matched; Water *Rising Tide*; Earth *Bedrock*) |
| Defias Pillager, Black Whelp | Deadmines 12% each (Whelp leads *Dragon's Hunger*: ATK x2 at a 5+ orb combo) |
| Rhahk'Zor, Edwin VanCleef (3 stars) | Deadmines bosses (VanCleef leads *The Brotherhood Rises*: Defias ATK x1.5, x3 at 5+ combos) |
| Shadowfang Moonwalker | Shadowfang: Moonwalker 15%, Rethilgore elite 20% (*Moonlit Hunt*: Shadow ATK x2 at 2+ separate Shadow combos) |
| Shadowfang Darksoul | Shadowfang 12% (*Dark Mending*: Shadow to Heal, the answer to the curse; *Twilight Pact*: Worgen HP x1.3, RCV x1.5, Heal x1.25) |
| Tormented Spirit | Shadowfang 15% (*Spectral Wail*: delay 1 and cleanse; *Chill of the Grave*: +1 s, 15% less damage) |
| Wolf Master Nandos (3 stars) | Shadowfang floor-5 boss (*Master of the Pack*: Worgen HP x1.3, ATK x2.5, x3.5 at 2+ Shadow combos). Evolves to **Packleader Nandos** (needs Arugal's Gnarled Staff, level 12, 1,000 gold; *Lord of the Pack*: Worgen HP x1.5, ATK x3, x4 at 2+ Shadow combos; *Lupine Howl*: delay every enemy 1 and 5 Shadow orbs, cooldown 7) |
| Ghamoo-ra (3 stars) | Blackfathom floor-2 boss (Beast, Nature; *Ancient Shell*: team HP x1.3, 30% less damage; *Shell Ward*: 60% shield for 2 turns) |
| Gelihast (3 stars) | Blackfathom floor-4 boss (Murloc, Frost/Nature; *Murloc Warlord*: Murloc HP x1.3, ATK x2.5, x3.25 at 5+ combos; *Warlord's Rally*: Murloc ATK x1.5 for 2 turns and 3 Nature orbs). The late-game Murloc leader: with the Tidecaller as helper a Murloc reaches the x8 cap |
| Blackfathom Sea Witch | Blackfathom: Sea Witch 12%, Lady Sarevess elite 20% (Naga, Frost/Shadow; *Ebb Tide*: drain the water and 3 Frost orbs; *Siren Song*: Frost ATK x1.5, Heal x1.25). Evolves to **Lady Sarevess** (needs the Fathom Core, level 12, 1,200 gold; *Call of the Deep*: Naga and Murloc HP x1.3, ATK x2, x3 with Frost and Nature; *Frost Volley*: drain and a x5 Frost strike) |
| Twilight Acolyte | Blackfathom: Acolyte 15%, Twilight Lord Kelris elite 20% (Twilight, Shadow/Holy; *Twilight Rite*: Frost to Shadow; *Dark Devotion*: Shadow and Holy ATK x1.5) |
| Electrocutioner 6000 (3 stars) | Gnomeregan floor-4 boss (Machine, Nature; *Megavolt*: 20% of every enemy's current HP; *High Voltage*: Nature ATK x1.5, x2.5 at 4+ combos) |
| Mekgineer Thermaplugg (3 stars) | Gnomeregan final boss (Gnome and Machine, Fire/Nature; *King of Gnomeregan*: Gnome and Machine ATK x2, x2.5 at 5+ combos, 15% less damage; *Overdrive*: +2 s, 3 Fire and 3 Nature orbs) |
| Mechano-Tank | Gnomeregan: Mechano-Tank 15%, Crowd Pummeler 9-60 elite 20% (Machine, Fire; *Defusal Kit*: every bomb and Blight orb to Fire; *Armor Plating*: Machine HP x1.5, 10% less damage). Evolves to **Crowd Pummeler 9-60** (needs Thermaplugg's Gyro-Core, level 12, 1,400 gold; *Pummel Protocol*: Machine HP x1.3, ATK x2, x3 at 4+ combos; *Pummel*: defuse and a x5 Fire strike) |
| Leper Gnome | Gnomeregan: Leper Gnome 15% (Gnome, Shadow/Nature; *Scrub Down*: cleanse and 3 Nature orbs; *Survivors*: Gnome HP x1.5, RCV x1.5) |
| Molten Elemental | Ragefire Chasm (#69): Molten Elemental 15% (Elemental, Fire/Nature; *Fire Shield*: 30% shield for 2 turns and 3 Fire orbs; *Living Magma*: Elemental HP x1.3, ATK x1.5, x2.5 with Fire and Nature matched) |
| Druid of the Fang | Wailing Caverns (#76): Druid of the Fang 15%, from The Cavern Mouth on (Humanoid, Nature/Shadow; *Healing Touch*: heal 25% of max HP and cure poison; *Fang Rites*: Nature HP x1.2, ATK x1.5). Evolves to **Fanglord** (needs the Glowing Shard, level 12, 1,200 gold; *Lords of the Fang*: Nature HP x1.3, Nature humanoids and beasts ATK x2, x3 at 2+ Nature combos; *Serpent Aspect*: Nature ATK x1.5 for 2 turns and 3 Shadow orbs) |
| Defias Insurgent | The Stockade (#69): Defias Insurgent 15% (Defias, Holy; *Jailbreak*: unlock every locked orb and 4 Holy orbs, the answer to the cell doors; *Riot*: Defias HP x1.2, ATK x1.5, x2.5 with Holy and Shadow matched) |
| Stonesplinter Seer | Loch Modan (#70): Stonesplinter Seer 15%, at Ironband's Excavation Site (Trogg, Nature; *Stone Storm*: a x5 Nature strike and 3 Nature orbs; *Stonesplinter Lore*: Trogg HP x1.3, Nature ATK x1.5) |
| Dalaran Apprentice | Silverpine Forest (#70): Dalaran Apprentice 15%, at Ambermill (Humanoid, Frost; *Frost Nova*: delay every enemy 1 and 3 Frost orbs; *Kirin Tor Studies*: Frost ATK x1.5, RCV x1.2) |
| Blackrock Shadowcaster | Redridge Mountains (#70): Blackrock Shadowcaster 15%, at Stonewatch Keep (Humanoid, Shadow; *Shadow Volley*: a x5 Shadow strike and Heal to Shadow; *Blackrock Ritual*: Shadow HP x1.2, ATK x1.5) |
| Scarlet Sentry | Scarlet Graveyard (#85): Scarlet Sentry 15% (Scarlet, Fire; *Sound the Alarm*: delay every enemy 1 and 3 Fire orbs; *Graveyard Watch*: Scarlet HP x1.2, ATK x1.5). Thalnos's Bloodstone makes the **Scarlet Cavalier** (3 stars; *Mounted Charge*: a x5 Fire strike and 3 Fire orbs; *Cavalry of the Crusade*: Scarlet HP x1.3, ATK x2, x2.75 at 4+ combos) |
| Scarlet Adept | Scarlet Library (#85): Scarlet Adept 15% (Scarlet, Holy; *Flash Heal*: heal 20% and cleanse; *Adept's Devotion*: Holy ATK x1.5, RCV x1.5). Doan's Spellbook makes the **Scarlet High Clerist** (3 stars; *Prayer of Healing*: heal 35%, cure and 3 Heal orbs; *Clerist's Blessing*: Scarlet HP x1.3, RCV x1.5, ATK x2, x2.75 at 5+ combos) |
| Scarlet Myrmidon | Scarlet Armory (#85): Scarlet Myrmidon 15% (Scarlet, Frost; *Frenzy*: Scarlet ATK x1.5 for 2 turns; *Myrmidon's Fervor*: Scarlet HP x1.2, Frost ATK x1.5). Herod's Shoulder makes the **Scarlet Praetorian** (3 stars; *Shield Wall*: 50% shield 2 turns and 3 Frost orbs; *Praetorian Guard*: Scarlet HP x1.5, ATK x2, x2.75 at 4+ combos, 10% less damage) |
| Scarlet Commander Mograine, High Inquisitor Whitemane (3 stars) | Scarlet Cathedral (#85) bosses. Mograine: Holy/Fire, *Divine Shield* (60% shield and 3 Holy orbs), *Scarlet Commander* (Scarlet HP x1.3, ATK x2.5, x3 at 5+ combos); Mograine's Might makes **Grand Commander Mograine** (4 stars; *Crusader's Wrath*, *Grand Commander*: Scarlet HP x1.4, ATK x3, x3.5 at 5+ combos). Whitemane: Holy/Shadow, *Resurrection* (heal 40% and cure), *High Inquisitor* (Scarlet HP x1.5, RCV x1.5, ATK x2); Whitemane's Chapeau makes **Grand Inquisitor Whitemane** (4 stars; *Scarlet Rebirth*: heal 60%, cure, 4 Heal orbs; *Grand Inquisitor*: Scarlet HP x1.6, RCV x1.6, ATK x2, x2.75 at 5+ combos). His lead with her as helper is x3.5 x x2.75 before the x8 cap |

Foe Reaper 4000 and Gilnid drop nothing.

**A recruit's main colour matches the enemy it drops from**, as in PAD, where the monster that joins you is the one you fought. Two drops
cross to a different creature with a different main colour: the Frost Murloc Streamrunner drops the Nature Murloc Forager, and the
Nature elite Rethilgore drops the Shadow Shadowfang Moonwalker (whose Nature sub matches him).

**Lore liberties** (kept on purpose; each has a reason, so there is no need to audit them again):
- Murloc Streamrunner, the Frost enemy, drops the Nature Murloc Forager: the tutorial needs a Frost enemy for Fire leaders to hit.
- The Riverpaw Mystic recruit is Holy/Nature to match its Holy enemy. The enemy stays Holy for dungeon tuning: a Nature Mystic
  would make Westfall floor 2 all Nature.
- The Leper Gnome recruit is Shadow/Nature to match its Shadow enemy. The enemy stays Shadow for dungeon tuning, so Frost does
  not double against nearly every Gnomeregan enemy (Revision 7). Its kit stays Nature: Scrub Down and Enhanced Nature.
- Kobold Tunneler is Frost (Revision 1, the underground stream). Kobold Laborer is Holy as candlelight, the Kobold squad's healer.
- Twilight Acolyte has a Holy sub as the Peon squad's helper. Shadowfang Darksoul has a Holy sub as the Keep's healer.
- Starter evolution trophies cross dungeons by design. Each trophy's flavor names the creature it evolves.
- Defias Conjurer keeps its Fire kit and its imp portrait: an imp is a fire demon. Classic Conjurers summon voidwalkers, but the
  voidwalker icon belongs to the Arugal's Voidwalker enemy, and a recruit may not wear another enemy's icon (`tests/content_test.lua`).
- Footman is in the Peon family: there is no soldier family.
- Rhahk'Zor is in the Defias family. That is his allegiance; he is an ogre.
- Stage enemies (#64): the Mechanized Sentry, a Classic trash mob, is Hall of Gears' boss, the one named machine its displays
  give that stage. The Tormented Officer is Holy, a fallen officer of the keep like Springvale, so the Courtyard is not all
  Frost and Shadow. Odo the Blindwatcher is Nature, so the Halls' boss differs from Razorclaw's Shadow. Cookie heals with Tidal
  Mend, the closest existing heal for a cook. Mr. Smite and Captain Greenskin are in the humanoid family.
- Ragefire Chasm and the Stockade (#69): an enemy's colour follows its Classic spells where it has one (the Ragefire Shaman's
  Lightning Bolt is Nature, the Searing Blade's Curse of Agony and Shadow Bolt are Shadow, the Molten Elemental's Fire Shield and
  Taragaman's Fire Nova are Fire, Hamhock's Chain Lightning and the Defias Captive's Infected Wound are Nature). Fighters with only
  physical spells take their kind's colour: troggs Nature like Gnomeregan's, Dark Iron dwarves (Kam Deepfury, Bruegal Ironknuckle)
  Fire like the Dark Iron Agent, rogues (the Defias Prisoner, Bazil Thredd, Bazzalan) Shadow like the Defias. The Stockade's other
  warriors are spread over the colours left (the Convict Frost, the Inmate Fire, Targorr Fire, Dextren Ward Shadow), so no colour
  runs the prison. The Defias Insurgent is Holy: its Battle Shout rallies the riot, and the recruit keeps its colour.
- Duskwood and the Wetlands (#70): Eliza's Fireball makes her Fire, and Fenros's Frost Armor makes him Frost.
  The Nightbane Shadow Weaver and Dragonmaw Shadowwarder cast Shadow Bolt. Balgaras is a Shadow warlock.
  The Bluegill Oracle's Healing Wave makes it Nature, and the Bluegill spearfighters are Frost like other coastal murlocs.
  Dark Iron sappers use Fire for their explosives, and Dragonmaw warriors are Fire like the other orc fighters.
- The trophies (#69) evolve contract creatures from nearby cults and crews: the Searing Blade Grimoire (Jergosh's book) turns the
  Twilight Flamecaller, a Fire and Shadow cultist like the Searing Blade, into the Twilight Invoker (in a Twilight Elementalist's
  robes), and the Warden's Key Ring turns the Defias Conjurer into the Defias Ringleader. The Footman would be the Stockade's
  natural warden, but it is a Peon, and any Peon leader above x2.5 would pair with the Peon Foreman's x4 past the x10 limit.
- The stage names The Trogg Tunnels, The Searing Blade's Den, The Long Hall, The East Cells and The West Cells describe the places;
  they are not Classic sub-zone names.
- Wailing Caverns (#76): colours follow the EventAI casts in the dump read against `spell_template`: Lightning Bolt,
  Thunderclap, Chained Bolt, Localized Toxin, Toxic Spit and Wild Regeneration are Nature; Sleep, Druid Slumber, Terrify and
  Naralex's Nightmare are Shadow. A Fanglord who casts both takes the one that spreads the stages (Anacondra and Serpentis
  Shadow, Cobrahn and Pythas Nature; Mutanus Shadow for his Nightmare). Beasts with only physical attacks take their kind's
  colour: the raptors Fire, the crocolisk, lurker and Kresh Frost (water beasts, like the murlocs). The faerie dragon is
  Holy: its spells are Arcane, which we do not have. A druid's serpent form wears the Deviate Moccasin's display (the
  druids' Serpent Form spell has no display row of its own), and the Fanglord wears Boahn's, another Druid of the Fang.
  Verdan is in the elemental family, Mutanus in the murloc family (his model). The Disciple of Naralex and Naralex are not
  enemies: the Disciple sings on Mutanus's floor. The stage names The Cavern Mouth, The Serpent Pools and The Fanglords'
  Den describe the places; they are not Classic sub-zone names. The research's Mad Magglish is left out (a goblin in a cave of
  druids and deviates, he would be the only one).
- Zones (#70): every enemy and boss stands where its spawns are in the Classic dump (`creature` rows read against the
  `game_tele` names), except Grizlak, the Moonrage Elder and Nightlash, which have no spawn row: Grizlak (a kobold rare) is
  placed in Silver Stream Mine with the Tunnel Rats, the Moonrage Elder is Pyrewood's elder turned at moonrise (the
  villagers' worgen forms), and Nightlash, the ghost of Beren's Peril, ends the Pyrewood stage next door. The Stonesplinter
  Seer spawns in Stonesplinter Valley but joins the tribe at Ironband's Excavation Site, where Magosh and Boss Galgosh are.
  Bellygrub ends Lakeshire, where the dump puts him (the issue's sketch had him at Stonewatch); Kazon ends Render's Rock,
  his camp, not Render's Valley. Colours follow the spell schools in the dump's `spell_template` (Renew makes Grizlak
  Holy, Frost Armor the Whitescalp Frost, Devotion Aura the Blackrock Champion Holy, Thunder Clap and Infected Wound
  Nature); physical fighters take their kind's colour (troggs, gnolls, ogres and boars Nature, murlocs Frost, worgen
  Shadow) and are spread over the colours left where a stage would otherwise be one colour (the Tunnel Rat Kobold Frost
  like the Kobold Tunneler, Boss Galgosh Frost, the Mo'grosh Ogre Frost, Emogg Fire, Chok'sul Shadow, the Redridge
  Thrasher Fire, the Blackrock Tracker Shadow, Kazon Frost, the Blackrock Gladiator Fire).

Recruit **pity**: each miss adds 5% to that creature's chance until it drops. A defeat or
abandon keeps its misses but never resets pity.

## Dungeons (`Content/Dungeons.lua`)

A dungeon is a fixed sequence of floors; a floor draws enemies from a small pool by the run seed, and bosses and elites are fixed.
Team HP, cooldowns and statuses carry over; floors do not heal you. A win unlocks the next dungeon, and clears are repeatable.
Since #64 each dungeon is played as stages, short lead-up runs before the dungeon itself (see "Stages inside dungeons"); the
table below is each dungeon's main stage.

| Dungeon | Floors | Recommended | Boss and mechanics |
|---|---|---|---|
| Elwynn Forest | 4 | level 1 | **Hogger**: telegraphed *Savage Maul* (x3 ATK, 3-turn countdown), enrages at 50%. Floor 1 of the first run is the guided tutorial |
| Westfall | 5 | 7 | Floor 4 elite **Defias Watchman** opens with Smoke Bomb (3-combo shield). **Foe Reaper 4000**: *Overheat* absorbs Fire, then *Oil Spill* makes Blight |
| Ragefire Chasm (#69) | 5 | 9 | Troggs and the Searing Blade cult under Orgrimmar. Floor 3 **Bazzalan** (poison, a twin slash, enrages at half), floor 4 elite **Searing Blade Warlock** with his voidwalker (Curse of Weakness), floor 5 **Taragaman the Hungerer** (*Fire Nova*: x2.6 on a 3-turn countdown, enrages at half) |
| The Deadmines | 6 | 12 | Floor 3 **Rhahk'Zor** (opens behind a 3-combo Ogre Wall, enrages at 50%), floor 5 **Gilnid** (*Molten Slag* Blight, poison), floor 6 **Edwin VanCleef** (4-combo Cloak of Shadows, multi-hit *Blade Flurry*, Kidney Shot) |
| Shadowfang Keep | 6 | 18 | Floor 2 elite **Rethilgore** (Curse of the Worgen), floor 3 **Baron Silverlaine** (Veil of Shadow), floor 4 elite **Springvale** (binds, heals), floor 5 **Wolf Master Nandos**, floor 6 **Archmage Arugal** (curse, Void Bolt, Shadow Port, Thundershock) |
| Wailing Caverns (#76) | 5 | 20 | The Druids of the Fang under the Barrens. Druids turn into serpents below half HP (*Serpent Form*, a telegraph). Floor 2 **Verdan the Everliving** (*Grasping Vines* lock 3 orbs), floor 4 **Lord Serpentis**, floor 5 **Mutanus the Devourer** with **Naralex's Awakening**: keep HP at half or more for 6 moves and Naralex wakes and banishes him. See "Wailing Caverns" |
| Blackfathom Deeps | 6 | 22 | Floor 2 **Ghamoo-ra** (opens behind Shell Guard, Shell Crush), floor 3 elite **Lady Sarevess** (three-hit Frost Arrows) with a Tide Priestess that floods the bottom row, floor 4 **Gelihast** (Net), floor 5 elite **Twilight Lord Kelris** (Sleep binds two members), floor 6 **Aku'mai** (floods the bottom row, two rows below half HP, frenzies below a quarter) |
| The Proving Grounds | 5 | 19 | Scored, not a chain step (opened by a Shadowfang clear). Shadowfang enemies in floors 1, 2 and 4; floor 3 elite **Commander Springvale**, floor 5 elite **Rethilgore**. No boss: the last floor's elite is the victory bonus. See "Score ranks" |
| The Stockade (#69) | 5 | 24 (23 before #83) | Stormwind's prison in a Defias riot. **Cell doors**: every prisoner opens by locking 2 orbs, and every lock left opens when the floor is cleared. Floor 2 elite **Bruegal Ironknuckle**, floor 3 **Dextren Ward** (*Intimidating Shout* swaps the leader for 2 turns), floor 5 **Bazil Thredd** (opens behind a 4-combo Smoke Bomb; below half HP, *Lockdown* locks 6 orbs) |
| Razorfen Kraul (#77) | 6 | 27 (24 before #83) | Aggem, Jargba, Ramtusk, Agathelos and Charlga. Thorn walls block the drag path for two moves. |
| Gnomeregan | 6 | 30 (24 before #83) | Floor 2 **Grubbis** with Chomper, floor 3 elite **Viscous Fallout** (Radiation Burst Blight, Irradiate poison) beside Dark Iron Agents that throw bombs, floor 4 **Electrocutioner 6000** (Megavolt, Chain Bolt), floor 5 elite **Crowd Pummeler 9-60** (four-hit Pummel), floor 6 **Mekgineer Thermaplugg** (bombs on a 4-turn fuse, then five on a 3-turn fuse below half HP) |
| Scarlet Graveyard (#85) | 5 | 31 | Scarlet Zeal on every wing. Floor 2 elite **Fallen Champion**, floor 3 **Interrogator Vishas** (Shadow Word: Pain, Interrogate delays skills), floor 5 **Bloodmage Thalnos** (Fire Nova, x2.4 on a 3-turn countdown). See "The Scarlet Monastery" |
| Scarlet Library (#85) | 5 | 32 | Floor 2 **Houndmaster Loksey** with two Tracking Hounds (Bloodlust), floor 3 elite **Scarlet Chaplain** (shields), floor 5 **Arcanist Doan** (below half: an Arcane Bubble that needs 5 combos, then Detonation) |
| Scarlet Armory (#85) | 5 | 34 | Floor 2 elite **Scarlet Protector**, floor 5 **Herod** (Whirlwind: a 3-turn telegraph, three hits, four orbs left spinning; enrages at 40%); two Scarlet Trainees wait and rush in when he falls |
| Scarlet Cathedral (#85) | 5 | 36 | Floor 2 elite **Scarlet Champion**, floor 5 **Scarlet Commander Mograine** (Divine Shield below 30%) and **High Inquisitor Whitemane**, who waits until he falls, then raises him with Scarlet Resurrection unless she falls first |
| Razorfen Downs (#86) | 5 | 38 | Tuten'kash joins when the gong rings or his sentry falls. Mordresh, Glutton and Amnennar hold the crypt. |
| Uldaman (#86) | 7 | 39 (40 before the wave 9 balance) | Troggs and Dark Iron miners lead into the Titan vault. Archaedas wakes two stone guardians as his health falls. |
| The Sunken Temple (#92) | 6 | 48 | The statue circle, Jammal'an and Ogom, two pairs of drakes, Eranikus and the Avatar of Hakkar. |
| Blackrock Depths (#92) | 5 | 50 | The Detention Block, the Ring of Law, the Grim Guzzler, the Lyceum and the Imperial Seat. |

The lessons are staged: countdowns and mass attacks (Hogger), reading intents and switching colours (Foe Reaper), combo shields at 3
before VanCleef asks for 4, and in Shadowfang an enemy that turns your own healing against you. Arugal's *Shadow Port* lands at the end of
a move and makes him unreachable for exactly the next move, which is also the move before his biggest hit (Thundershock x2.6). The card, the Start
tooltip and the first floor's hint say what helps: a Minor Healing Potion heals in full under the veil, and Shadowfang Darksoul turns Shadow back into
Heal. (No Shadowfang enemy makes Blight, so the Purification Draught is not suggested.) Normal Shadowfang
is tuned against evolved leaders with a helper, so every starter should have evolved by then. Blackfathom Deeps and Gnomeregan are tuned the
same way, and each brings a board mechanic (next section). Gnomeregan's recommended level was 24, not the 26 once planned, while 25 was the
3-star cap. Since #83 the caps are 30, 40 and 50, and the top of the chain spreads over the room they made: the Stockade 24,
Razorfen Kraul 27 and Gnomeregan 30, the 2-star cap. Gnomeregan's Heroic (31) asks for a limit break or a 3-star.
The Downs (38) and Uldaman (39, its Heroic 40) take the chain through the late 30s.

**Heroic versions** unlock with a dungeon's Cleared medal. Same floors and enemies with scaled stats, one visible modifier, x1.5 XP and
gold, +2 contract progress on a victory, a 50% boss recruit chance after the first clear, and a Heroic medal. They are never a first clear and give no trophy.

| Dungeon | Modifier | HP / ATK | Recommended | Medal gold |
|---|---|---|---|---|
| Elwynn | **Kobold Candlesmoke**: Blight orbs fall in at 0.6 weight | x6.2 / x4.6 | 8 | 150 |
| Westfall | **Scorched Fields**: Heal orbs fall half as often | x5.5 / x2.2 | 12 | 300 |
| Ragefire Chasm | **Searing Frenzy** (the restless rule): every enemy's countdown is 1 shorter; the Earthborer opens with 3 Poison orbs | x2.4 / x1.8 | 14 | 400 |
| Deadmines | **Fog of the Foundry**: -1 s move time, boss combo shields need +1 combo | x2.35 / x1.95 | 16 | 500 |
| Shadowfang | **Blood Moon**: every enemy enrages the first time it drops below 3/4 HP | x1.1 / x1.1 | 20 | 700 |
| Blackfathom | **The Tide Rises**: every flood lasts one turn longer | x1.1 / x1.1 (#83; x1 / x1 before) | 24 | 850 |
| The Stockade | **The Riot** (the bloodmoon rule): every enemy enrages the first time it drops below 3/4 HP; Bazil Thredd opens in a smokescreen over 5 orbs | x1 / x1 | 26 (#83; 25) | 925 |
| Gnomeregan | **Fallout**: Blight falls in at 0.02 weight, and every bomb fuse is 1 turn shorter (never below 1) | x1 / x1 | 31 (#83; 25) | 1,000 |
| Scarlet Graveyard | **The Restless Dead** (the restless rule): every enemy's countdown is 1 shorter | x1 / x1 | 32 | 1,050 |
| Scarlet Library | **Forbidden Knowledge** (the fog rule): 1 second less a move, and Doan's bubble needs 1 more combo | x1.1 / x1.05 | 33 | 1,100 |
| Scarlet Armory | **Battle Fervor** (the bloodmoon rule): every enemy enrages the first time it drops below 3/4 HP | x1.1 / x1.05 | 35 | 1,150 |
| Scarlet Cathedral | **Fervent Zeal** (`zealous`): Scarlet Zeal is 30% for each other Scarlet enemy standing, not 15% | x1.05 / x1 | 37 | 1,200 |
| Razorfen Downs | **Grave Rot**: Blight falls at 0.025 weight. Amnennar starts with Ice Tomb. | x1.12 / x1.12 | 39 | 1,100 |
| Uldaman | **Vault Alarm**: Archaedas calls his guardians at 85% and 60% health. | x1 / x1 (wave 9 balance; x1.07 / x1.05 before) | 40 (41 before) | 1,200 |
| The Sunken Temple | **Blood Rising**: Hakkar opens with Fire absorb. Blood boils over after two turns without a Heal match. | x1.05 / x1.05 | 49 | 1,550 |
| Blackrock Depths | **Imperial Guard**: Incendius opens with Fire absorb. Moira enters after three turns and heals Dagran. | x1.10 / x1.20 | 50 | 1,850 |

The multipliers are per dungeon, set from the balance sim, not a flat x1.6 / x1.35. Shadowfang's is small because its normal
numbers are already tuned for evolved leaders, and Blackfathom's and Gnomeregan's are smaller still because their modifiers do more: a x1.1 / x1.05
bump alone cost the sim's Kobold and Murloc squads 10 to 20 points, and Fallout's Blight cost the Peon squad 25 (Revision 7.1: the Blackfathom Heroic is x1.05 / x1 and
Gnomeregan's x1 / x1, so its modifier is the whole Heroic). The Tide Rises adds a turn rather than a row because the count on every flooded cell
shows it, and it works the same for the Aquamancer's random cells. The modifier `restless` (enemy countdowns 1 lower) waited in the engine
until Ragefire Chasm's Heroic used it (#69).

## Starting over

Settings, "Your game", **Start over** wipes every bit of progress after two confirmations: the starter, collection, teams, gold,
Candles, materials, tokens, dungeon progress, medals, contracts, any run and any waiting result (`Game.resetAccount`). The settings
and the window stay. The Candles bookkeeping also stays (the keys of what was already paid and this week's caps), so starting over
never pays the same quest, level or boss twice and never refills a week's cap. The starter screen comes next.

## Help, the ending and problems (1.0)

### How to play (#119)

The Help screen holds nine topics, and every number in them comes from the core, so it cannot drift from the rules. The
"?" in the title bar, `/pp guide`, Settings' How to play row and the starter screen's How to play link open it (before a
squad is chosen it opens as `starterHelp`, with no nav strip and Back to the squads). Play the tutorial floor again
calls `Game.replayTutorial`, which starts the tutorial run at once. Show tips again clears the one-time hints but keeps
drag, helperBorrowed, the pages and the `open_` and `seen_` flags: the `KEEP` list in `UI/Data/Features.lua`. Any new
tutorial flag that is not a hint goes on that list.

### The ending (#120)

The finale shows once per save, after the chain clears (the shell flag `tutorial.finale`). It has five portraits, the
team's own: helpers are borrowed for one run, so none of them stands in the picture. "Run again" on the clearing win
puts it off to the next Continue or the next open. Help's Credits topic opens it again (`ns.FinaleUI.Show`).

### Problem reports and a save that will not load (#121)

`/pp report` opens a selectable report: the version, build, locale, scales, any load error, the last five errors,
`inputWatch`, the `/pp check` summary and memory. It names no place to send it yet. When the addon catches an error, a
notice strip shows at the top of the window for 8 s, once per burst of errors; if the window was closed, it shows on the
next open.

A save that will not load is never replaced. Home shows the error with two buttons: Copy the error (the report) and Start
a new game, behind a confirm. The new game keeps the old data as `db.brokenSave = { save, error, time }`. `/pp help`
lists `/pp guide` and `/pp report`.

### Esc and the key binding (#123)

Esc closes the top panel first. `UI.PushOverlay(close, panel)` registers a panel. While any registered panel is visible,
the window's `UISpecialFrames` slot holds `PuzzlesPeonsOverlayCatcher` instead of the window, so Esc reaches the catcher,
which closes the top panel; there is no keyboard capture. With a panel up, dying, zoning or losing control closes the top
panel and leaves the window open, because `CloseAllWindows` runs the same list. `Bindings.xml` adds "Open or close the
window" under Puzzles & Peons. Settings has How to play, Report a problem and What's new rows.

### A newer version among guildmates (#122)

Helper and score records carry the sender's version. When a message shows its sender runs a newer build, the addon
prints one chat line a session:

- with the sender's version: "A guildmate runs a newer Puzzles & Peons (1.4.2). Update to see their helpers and scores."
- from a friend's whisper, "A friend" in place of "A guildmate";
- with no version to show (an untagged record with a newer wire version or a creature this build lacks): "A guildmate runs
  a newer Puzzles & Peons. Update to see their helpers and scores."

## Progression and rewards

- **XP and gold:** per floor cleared, plus a boss bonus and a first-clear bonus on a win. Defeat or abandon keeps 50% of floor
  XP and gold. All numbers are per dungeon in `Content/Dungeons.lua` (`rewards`). XP goes to every team member.
- **The XP curve (wave 8, on #83's long game).** Levels 1 to 11 come from a table, `Progression.XP_EARLY`: 30, 60, 100, 160,
  230, 320, 420, 500, 520, 540, 560. First clears alone, with no replays, carry a new team to each early chain dungeon at about
  its recommended level (a starter member reaches Westfall's main stage at 6.9, Ragefire Chasm's at 9.3 and the Deadmines' at
  12.0; `tests/early_pace_test.lua`). From level 12 it is #83's long-game curve, `30 x level x 0.75 x (level + 16)` rounded to
  tens, with levels 13 to 16 raised to level 17's 12,620: level 12 costs 7,560 and every level to 17 costs 12,620. That is the
  slowdown before Shadowfang Keep, where the Next line's replay goal pays for the levels. From 17 on the curve is #83's
  unchanged: 13,770 (18), 16,200 (20), 31,050 (30), 50,400 (40); 358,980 from level 1 to 31 (370,660 on #83's curve). It never
  decreases (Training keeps the XP already earned). #83's curve had `min(1 + 0.6 x (level - 3)^2, 0.75 x (level + 16))` as its
  factor, which made levels 5 to 11 cost 510 to 6,680 (2,230 at level 7) and left a new team at level 7 in front of Ragefire
  Chasm (9) on first clears alone. It was `30 x level` before #83, when the whole chain cleared in 1.6 to 2.7 hours. The curve
  is tuned with the economy model against "Pacing targets". Save v13 moves each creature's XP onto it at the same share of
  its level, so a v12 save keeps every level; no new save version was needed. (A development save already migrated to v13 on
  #83's curve can hold more XP than a level 5 to 11 now costs: it levels up on its next XP.)
- **Repeat XP rises along the chain (#83).** A main stage's repeat run (its floors and boss, no first clear) pays more than the
  one before it in the chain, so the dungeon a player farms is the newest one they can win: Elwynn 220, Westfall 470, Ragefire
  Chasm 525, the Deadmines 860, Shadowfang 1,180, Wailing Caverns 1,280, Blackfathom 1,410, the Stockade 1,475, Razorfen Kraul
  1,800, Gnomeregan 2,040. The trims Ragefire Chasm (#69), Wailing Caverns (#76) and Razorfen Kraul (#77) were given so their
  first clears would not over-level the flat curve are lifted; their lead-up stages pay between their neighbours' too.
- **Camp XP:** every owned creature that is not on the run's team gets 30% of the run's XP, so a bench catches up while you play.
  **Tomes of Knowledge (#87)** are the other way to feed the bench: fixed XP items fed on Team to any creature ("Tomes of
  Knowledge and the late sinks", after the Quartermaster).
- **Training:** gold buys an instant level. Since #83 the price follows the XP curve: three quarters of a gold per XP of the
  level (`0.75 x xpToNext(level)`, rounded to fives; 5,670 at level 12, 9,465 at 13 to 17), half a gold per XP on the early
  table's levels 1 to 11 (wave 8: 210 at level 7, 280 at 11, about one run's gold there), or a quarter of either, the catch-up
  price, for a creature more than 2 levels below the collection's highest. Training keeps the XP already earned toward the next level. It is the
  main gold sink: in the economy model it takes all the gold a player earns while the chain lasts, and adds about a fifth to
  the team's XP. (Before #83: `20 + 15 x level`, catch-up `10 + 5 x level`.) **Bulk Training (#80):** `Game.trainLevels(db, uid,
  levels)` buys several levels in one commit, each at the price a single Train would charge then (nil = as many as the gold and
  the cap allow), and `Game.trainQuote` prices it first. On Team (wave 8), "Train x5" and "Train to max" sit on the Train
  line's row while the creature can still train; each tooltip gives the levels and gold of its quote, and says when the gold
  or the cap stops it short. The line beside them shortens to fit (the catch-up note always stays).
- **Evolution:** a starter leader at level 12 plus its trophy and gold becomes its evolved form, keeping level, XP and skill.
  The trophy is cross-dungeon: Tidehunter needs Foe Reaper Core (Westfall), Geomancer Hogger's Paw (Elwynn), Orc Peon VanCleef's Bandana (Deadmines).
  Trophies drop on a dungeon's first normal clear only. Shadowfang's Arugal's Gnarled Staff evolves Wolf Master Nandos into Packleader Nandos by the same
  rule (level 12, the staff, 1,000 gold). Blackfathom's Fathom Core evolves the Blackfathom Sea Witch into Lady Sarevess (1,200 gold), and Gnomeregan's
  Thermaplugg's Gyro-Core evolves the Mechano-Tank into Crowd Pummeler 9-60 (1,400 gold). Razorflank's Idol evolves the
  Razorfen Totemic into a Razorfen Earthcaller (level 18, 1,400 gold). Since #69 two trophies evolve contract creatures:
  Ragefire Chasm's Searing Blade Grimoire turns the Twilight Flamecaller into the Twilight Invoker (700 gold; *Searing Pact*: Twilight HP x1.3,
  ATK x2, x3 with Fire and Shadow matched; *Searing Ritual*: the team attacks as Fire for 2 turns and 4 Fire orbs), and the Stockade's Warden's
  Key Ring turns the Defias Conjurer into the Defias Ringleader (1,300 gold; *Ringleader*: Defias HP x1.3, ATK x2, x3 with Fire and Shadow
  matched; *Firebrand*: Holy to Fire and 3 Shadow orbs). Wailing Caverns' Glowing Shard (#76) evolves its own recruit, the Druid of the
  Fang, into the Fanglord (1,200 gold). The dungeon cards and the Results trophy line name the creature a trophy evolves.
- **Evolved leader before hard content (Revision 6):** the Shadowfang, Blackfathom and Gnomeregan cards and every Heroic face say "Best with an evolved leader" while the team's leader
  is not an evolved form; when some creature can evolve right now the note is a link to Team. The sim shows why: Heroic Westfall and later, and normal
  Shadowfang, are 20 to 60 points easier with the evolved leader.
- **Recruitment contracts** (unlock after the first Westfall clear): choose one creature (any non-evolved, non-retired one,
  starters included). Every victory in any dungeon adds 1 progress, and 3 (5 for a 3-star) completes it: the creature joins, or a
  duplicate gives a skill level, or gold. Medals add +1 each when earned; Heroic victories add +2. Random drops and pity continue alongside.
- **Medals** (one gold payout each, once, and 1 contract progress): **Cleared** (win), **Swift** (win in N turns or fewer, N about the
  25th percentile of bot turns at the recommended level) and **Restricted** (win under a rule shown on the card), plus **Heroic**.
  The Restricted medal's tooltip says whether the current team qualifies, names the creatures that break the rule, and lists the saved teams that would qualify.

  | Dungeon | Swift | Restricted rule | Gold (cleared / swift / restricted) |
  |---|---|---|---|
  | Elwynn | 7 turns | no Fire creatures (main or sub, helper included) | 50 / 75 / 75 |
  | Westfall | 7 | one family only | 100 / 150 / 150 |
  | Ragefire Chasm | 10 | no Fire creatures (main or sub, helper included) | 125 / 200 / 200 |
  | Deadmines | 12 | no healers (no creature whose active heals) | 150 / 250 / 250 |
  | Shadowfang | 12 | no Shadow creatures | 200 / 350 / 350 |
  | Blackfathom | 15 (14 before #83) | no Frost creatures | 250 / 400 / 400 |
  | The Stockade | 12 (10 before #83) | one family only | 275 / 425 / 425 |
  | Gnomeregan | 13 (9 before #83) | bring at most 4 creatures (helper included) | 300 / 450 / 450 |
  | The Proving Grounds | none (Cleared only) | none | 250 / - / - |

- **Supplies** (a gold sink with tactical choice): buy with gold, bring up to 2 on a run, use one for no turn; used ones are consumed
  and unused ones return to the bag. Minor Healing Potion 60 g (heal 30% max HP), Elixir of the Mongoose 90 g (team ATK x1.5, 2 turns),
  Swiftness Potion 50 g (+2 s, 2 turns), Purification Draught 70 g (Blight to Heal, cure poison), Frost Oil 80 g (delay all enemies 1).
- **Next goal:** Home always shows one "Next:" line (an evolve ready; then, when Shadowfang, Blackfathom Deeps or Gnomeregan is open and uncleared or every dungeon is open and a Heroic
  is unwon, what the unevolved leader's evolution still needs if its trophy is in the bag; unspent gold, the next locked dungeon, a missing medal, then the
  contract). Defeat recaps name the cause (combo shield, absorb, one big hit, poison, attrition) and the tip is written for it.
- There are no energy timers and nothing is sold. One currency, Candles, is earned by playing (next section) and never
  gates a run. The dailies are a small bonus for the first win of the day and the day's daily dungeon (#67, "Daily dungeons").

### Limit break and plus points (#32, #33)

- Team's **Upgrades** button opens the selected creature's spending panel. Each creature, including
  evolved and contract creatures, can unlock two blocks of five levels above its rarity cap. Each
  unlock needs the current cap level: the first costs 5 matching essences and half the XP of a level at the creature's rarity cap in
  gold (`0.5 x xpToNext(cap)`, rounded to 100: 6,300 for a 1-star (5,200 before wave 8 raised level 15), 15,500 for a 2-star,
  25,200 for a 3-star, 37,100 for a 4-star; #80), the second costs 10 and twice the gold. (1,000 and 2,000 before #80, four minutes of Gnomeregan.) The unlock raises capacity only. Existing Train buys the levels, or run/camp
  XP earns them. Above the rarity cap, Train costs a gold per XP of the level (`xpToNext(level)`, #83; it was
  `200 + 40 x current level`) without a catch-up discount; XP needs `xpToNext` like any level. Each extra level adds 25% of the original linear
  stat growth, rounded from the rarity-cap endpoint rather than accumulating rounded increments.
- Plus points cap at **30 per stat**, 90 total (#52; it was 99). Each point adds **10 HP**, **5 ATK**, or **3 RCV**.
  One point costs 1 essence of any colour (the most-held one; ties in Fire, Frost, Nature, Holy, Shadow order) and
  `50 + 10 x existing points in that stat` gold. Cards show
  the sum as `+12`; the upgrade panel shows the three counts and bonuses. These flat bonuses and
  limit-break growth enter the creature's stats before awakening and leader effects.
- Both use the existing five attribute essences: a limit break the creature's main-attribute colour, a plus point any colour.
  Repeat dungeon floors already have the independent 20% material roll after that dungeon's first normal
  clear. No extra roll or item was added. The Candle shop (#45, `Content/Shop.lua`) sells the same five
  `material_<item>` rows at 2 Candles each; `Game.progressionShopRows()` returns those rows too, but nothing calls it.
- Unlocks and plus points survive evolution, including branch choices; an evolved form receives the
  same +5/+10 capacity relative to its new rarity cap. **No upgrade during a run** (#53): limit break, plus points,
  latent tokens, assists, badges, evolution and Train all refuse with the same reason ("You can't change the team
  during a run."), since run stats are snapshots and a level bought now would not show until the next run.
- The Upgrades panel shows the creature's run stats (the same number as the Team detail) and, per plus row, what one
  more point makes the stat ("HP 12 / 30   1,683 -> 1,694"); it says once that any material counts and names the one
  the next point takes, while the limit break line names the creature's own colour (#53). Shared guild helper
  codes retain their existing rarity-cap limits and do not transmit personal upgrades.
- Optional save fields use the existing optional-field repair path (the save version was 8 then; it is 10 now). Old entries gain no new fields, no
  migration is needed, and default simulator rosters remain unupgraded.



## Results news lines (#53)

The box under the medals holds four lines: the first-clear line, dungeon unlocks, a rank reward, the trophy, one
"Material:" line per material (the same one once with its count), one "Latent token(s):" line, one "Idol of Awakening xN" line, one
"Awakened: <name> 2/3" line per duplicate that unlocked something (#54), and "Heroic unlocked".
When there are more than four, the material, token, idol and unlock lines fold into one ("Also: 3 materials, 2 idols and 1 unlock")
whose tooltip lists them; whatever is still over becomes "and N more" with its own tooltip. Nothing is dropped
without a trace, and a token lost to the 999 cap is not listed at all. The Candles line names a lone medal
("first clear 3, Cleared medal 1, first win 2"; a rank milestone's Candle is listed too, "rank 1") and folds several into "medals 2" when it must shorten. Idols dropped on most wins (#54;
since #80 on about one win in seven), so their line was often there: on an already full screen it can tip the layout into its tighter form (the supplies line's short form, the medals
still to earn on one line).
With stages and rank (#64, #65) the order is: the rank-up line ("Adventurer Rank 10! +1 Candle, +1 team slot"), which takes the
first-clear line's place and carries it in its tooltip; the dungeon unlocks; "Next stage open: <stage>"; the score rank's reward;
then the items. Items fold first, so a stage first clear that ranks up keeps its rank and next-stage lines (scenario `wave3`).
When the box has room for one line only, the rank line stays and its tooltip lists the rest.

## Candles (the earned currency)

Puzzle & Dragons sells Magic Stones. Ours are Candles ("You no take candle!"), and the only way to get them is to play:
WoW itself, and this game. Nothing is sold, there is no stamina, and starting a run never costs a Candle. They pay for
recruit draws and for a continue after a defeat (the next two sections); and the Candle shop sells evolution materials and supplies (the section after those). The
rules are in `Core/Economy.lua` and the detection of WoW events in `UI/Earn.lua`.

**From ordinary WoW play.** Frequent things fill a meter of 100 points and each full meter pays 1 Candle, so one kill
never pays or toasts by itself. Rare things pay Candles at once.

| Source | Detected by | Pays | Once per |
|---|---|---|---|
| A kill that gives experience | `PARTY_KILL` paired with the "X dies, you gain N experience" chat line, either order, within 1.5 s | 2 points (1 inside a dungeon or raid) | kill |
| A quest turned in | `QUEST_TURNED_IN` | 25 points | quest, per character, per week |
| A new level | `PLAYER_LEVEL_UP` | 40 points | level, per character |
| An area discovered | `UI_INFO_MESSAGE` carrying the client's "Discovered" text | 10 points | area, per character |
| A dungeon boss | `ENCOUNTER_END` (success) or `BOSS_KILL` in a 5-player instance | 1 Candle | boss, per character, per day |
| A raid boss | the same in a raid | 2 Candles | boss, per character, per day |
| A finished battleground | `PVP_MATCH_COMPLETE` in a battleground (not an arena) | 1 Candle | match |

**In the addon**, paid inside the run commit and guarded by the run id like every other reward:

| Source | Pays | Once per |
|---|---|---|
| First clear of a dungeon (its main stage) | 3 Candles | dungeon, ever |
| First clear of a lead-up stage (#64) | 1 Candle | stage, ever |
| First clear of a zone stage (#70) | 1 Candle, 2 for a zone's last stage | stage, ever |
| First clear of a daily dungeon (#67), either tier | 1 Candle | daily, ever |
| Each medal (Cleared, Swift, Restricted, Heroic) | 1 Candle | medal, ever |
| Winning a dungeon's Heroic | 2 Candles | dungeon, per week |
| First win of the day, in any dungeon | 2 Candles | day |
| A new best score in a score-ranked dungeon (#52) | 1 Candle | dungeon, per week |
| A weekly bounty (#68) | 1 Candle | poster, per week |
| A Candle-paying Feat (#68) | 1 Candle | Feat, ever |
| A holiday event stage's first win in an event year (#73) | 1 Candle, 2 for its last stage | stage, per event year |
| Day 7 of the Innkeeper's Ledger (#73) | 1 Candle | ledger page (at most one a week) |
| A Ranking Tournament grade, A and S (#93) | 1 Candle each | grade, per week (weekly cap 2) |

**Weekly caps**, for the whole account: 100 Candles from the meter, 20 from dungeon bosses, 16 from raid bosses and 6 from
battlegrounds, plus 3 from bounties. The Innkeeper's Ledger and the holiday events (#73) have weekly caps of 2 and 8 as guards;
their own rules keep them to 1 and 4, so those caps are never reached in normal play. A capped meter stops filling. The first time a cap is reached in a week one toast says so, and then it
stays quiet. A Heroic that has paid this week, like a boss that has paid today, simply pays nothing until its reset.

**Sizing.** A recruit draw costs 5 Candles, a continue 2, an evolution material 2 and three supplies 1. An hour of questing is roughly 75
kills (150 points), 10 quests (250), 3 new areas (30) and part of a level (20): 450 points, 4 to 5 Candles, about one
draw. A dungeon run is 5 bosses (5 Candles), about 120 kills at 1 point (1) and a turn-in or two: 6 to 7, a bit more.
Inside the addon, the twenty-one dungeons, the thirteen zones, the seven daily dungeons, Adventurer Rank and Feats hold 274 Candles once (a veteran can reach all of them, see "Stages inside dungeons",
"Ragefire Chasm and the Stockade", "Wailing Caverns", "Zones", "Kalimdor", "The Scarlet Monastery", "Razorfen Downs and Uldaman", "Zones for levels 25 to 40", "Zul'Farrak and Maraudon" and "The Sunken Temple and Blackrock Depths"): 63 from the dungeons' first clears; 51 from stage first clears, one for each lead-up stage (#64); 81 from medals
(four in each of the twenty chain dungeons, Heroic included, and the Proving Grounds' Cleared); 7 from daily first clears, one for each daily dungeon (#67);
11 from rank milestones (#65); 5 from Feats (#68); and 56 from the zones (#70, #77 and #88: one for each zone stage's first clear and one more for each zone's last
stage). That is 54 draws at 5 Candles, up from 30 (233 before wave 10's Zul'Farrak, Maraudon, Sunken Temple and Blackrock Depths, 153 before wave 9's Scarlet Monastery, Razorfen Downs, Uldaman and six zones, 123 before Wailing Caverns and Razorfen Kraul, 102 before the zones, 71 before Ragefire Chasm, the Stockade, the daily
dungeons and Feats, 46 before stages and rank). Wave 7 added 30: Wailing Caverns 10 (#76), Razorfen Kraul 10 and Durotar and the Barrens 5 each (#77).
Wave 9's Scarlet Monastery (#85) adds 35: four first clears (12), sixteen medals (16) and seven lead-up stages (7).
Razorfen Downs and Uldaman (#86) add 20: two first clears (6), eight medals (8) and six lead-up stages (6).
Zul'Farrak and Maraudon (#91) add the same 20: two first clears (6), eight medals (8) and six lead-up stages (6).
The Sunken Temple and Blackrock Depths (#92) add 21: two first clears (6), eight medals (8) and seven lead-up stages (7).
Old profiles that cleared the predecessor find the next dungeon open and can still earn every first clear in it.
The addon can pay up to 61 per week: 40 from the twenty Heroics, 14 from the first win of each day, 1 from a new Proving Grounds best, 3 from bounties, 1 from the Innkeeper's Ledger (#73) and 2 from the Ranking Tournament (#93: an A and an S grade). In a week with a holiday event live it can pay up to 4 more, one event's stages (up to 8 on the few days two festivals overlap); each event pays its 4 once per event year, 36 a year for the nine (#73's three and #94's six, see "Six more holidays").
The ledger and the events repeat, so they add nothing to the one-time total above. Release and the Quartermaster (#74)
add no Candles at all: they pay and spend Commendations, a currency of their own. So the totals after wave 6 were 123 once
and 35 a week; with Wailing Caverns (#76) and Razorfen Kraul (#77) they were 153 once and 39 a week. Wave 9 makes them 233 once
and 51 a week, plus up to 4 in a festival week: the Scarlet Monastery's four wings (#85) add 35 once and 8 a week, Razorfen
Downs and Uldaman (#86) 20 once and 4 a week, and #88's six zones for levels 25 to 40 add 25 once (Hillsbrad, Arathi,
Stonetalon, Ashenvale and Thousand Needles 4 each, Stranglethorn 5) and nothing weekly. Zul'Farrak and Maraudon (#91) make
them 253 once and 55 a week: 20 once and 4 a week, the same as the Downs and Uldaman. The Sunken Temple and Blackrock
Depths (#92) make them 274 once and 59 a week: 21 once and 4 a week. Wave 10's Ranking Tournaments (#93) add a weekly family
of 2, so 61 a week, and #94's six holidays add 24 Candles a year (36 for the nine) and nothing to either total.
`tests/wave10_chain_test.lua` derives the 61 and the 36 from the content.
Rank and Feat grants sit outside the weekly caps. `tests/stages_test.lua` derives the one-time total from the content, the rank milestones, the
daily dungeons, the Feats and the zones.

**Content far below you pays nothing.** A grey kill has no experience line, so it never pairs. A boss whose level was
ten or more below yours when the fight started pays nothing. Quests are not checked: a quest pays its 25 points whatever
its level. At the level cap the client sends no experience lines at all, so kills stop feeding the meter there; quests,
areas, bosses and battlegrounds still pay. That gap is known and waits for a look at the real client.

**Nothing pays twice.** Keyed grants save the time their key stops blocking, which is the end of the
period it guards: a quest key lives a week, a boss key until the daily reset, a battleground key ten minutes, a Heroic
key until the weekly reset. A `/reload` or relog finds the keys again. Only expired keys are ever pruned, and if the
table were ever full (2,000 live keys) new keyed grants would be refused, never an old key dropped. Kills have no key: a
death is counted once per session by its GUID and the client does not replay events after a reload.

**Account or character.** The saved game is one per account, so there is one balance, one meter, one set of weekly caps
and one ledger. Keys for things a character does (quests, levels, areas, bosses, battlegrounds) carry that character's
GUID: an alt's quest is a different quest, but whatever an alt earns counts against the same weekly caps, so a stable of
alts cannot multiply them. Nothing is keyed before the client knows the GUID. The in-addon sources are account-wide,
like the collection they come from. Curator's rule of holding back what characters under level 10 earn is not built: the
meter's weekly cap bounds what cheap low-level play can pay.

**The clock** is the server's (`GetServerTime`), handed to the core with every call. The week ends at the client's own
weekly reset when it reports one and at Tuesday 15:00 UTC otherwise; the day at the client's daily reset or 15:00 UTC.
The end of the current week is saved, and only reaching it starts a new one, so a reset time the client reports now and
then cannot restart the caps mid-week. A clock that slips back a little is held at the last one seen. One that jumps far
back is believed, but what was paid this week still counts and every key still blocks.

**What the player sees.** The balance sits in the window's title bar on every screen, with a thin line under it for the
meter. Its tooltip explains Candles, shows the meter, the caps touched this week and the last six earnings. A toast
("+3 Candles", and what for) shows when Candles arrive. The Candles are already saved by then. The toast never shows
during combat or while a move is being dragged or resolved; what was earned meanwhile comes as one toast afterwards. It
docks beside the open window and sits near the top of the screen when the window is closed. Settings has a "Candle
toasts" switch, and `/pp candles` prints the balance and the meter.

**Not built.** A bonus for a dungeon's last boss (it needs the encounter journal to know which boss is last). A check
that the player took part in a battleground; the cap of 6 a week is the guard. (The results screen has its line for Candles since #52, read from
`rewards.currency`; the toast and the header show them too.)

## Adventurer Rank and Rested (#65)

Each completed run gives Rank EXP equal to its base creature XP, including the usual first-clear and Heroic bonuses.
A loss or abandon gives the XP the run keeps. Rank starts at 1. **Since #83** rank r takes `n x (50 + 90 x (n - 1))` EXP in all,
with n = r - 1, so each rank takes 180 more than the one before: Rank 10 at 6,930, 20 at 31,730, 30 at 74,530, 50 at 214,130,
80 at 558,530. (Before #83 it was `n x (50 + 6 x (n - 1))`: Rank 30 at 6,322 and the last milestone, 100, before hour 4; the
#78 review found a rank-up on 22 of 26 runs.) In the economy model (20 one-hour sessions, the three squads) Rank 10 comes in the
first hour, 30 near hour 5, 50 near hour 10, 60 near hour 13 and 80 near hour 19, and a rank-up comes about every third run in
the first hour and every five or six runs from Shadowfang on.
Home shows Rank EXP beside Candles, with the next milestone in the tooltip. Results names the new rank and what it unlocked.
Dungeon access follows the existing clear and medal rules. A lead-up stage run (#64) pays Rank EXP the same way, from its own
XP (its boss and first-clear XP included), and spends a Rested charge like any other run.

| Rank | One-time Candles | Extra slot |
|---|---:|---|
| 5, 15, 25 | 1 each | |
| 10 | 1 | Sixth saved team |
| 20 | 1 | Third supply |
| 30 | 1 | Seventh saved team |
| 40, 50, 60, 70, 80 | 1 each | |

#83 re-timed the table for the long game: the slot milestones kept their ranks, and the Candle milestones at 65, 80 and 100
moved down to 60, 70 and 80, each to a rank at or below its old one, so the 11 Candles still spread over about 20 hours.

Every 8 hours logged out earns one Rested run, up to three runs after 24 hours. Shorter absences add up. A save migrated
to v13 (wave 8) gets all three Rested runs on its first open, once (#100; it was one, on top of what it held).
The next run that pays XP spends one charge for double Rank EXP and 50% more creature XP, rounded down.
Camp XP is still 30% of the creature XP paid to the team. The blue section of the Home rank bar shows the
reserve as a share of its three-run cap, drawn in the space after current EXP. Runs can start at any Rested level.

**Save v13 (#83).** A save from before #83 keeps its rank: its EXP moves onto the new curve at the same rank and the same share
of the way to the next (`Rank.fromV12`), so no rank ever goes down, and the milestones the new table put at or under that rank
which the old one had not (60 and 70 for a rank between them, for example) pay their Candles once, with the "Welcome back"
alert. No slot moves, so none is lost.

An older save with no rank starts with 650 EXP per distinct known Normal dungeon cleared, 350 per distinct known Heroic cleared,
15 per level above 1 for each of the five highest-level owned creatures, and 30 per known creature past the first five, counted
on the old curve and moved onto the new one the same way.
Creature levels count up to their current cap. The starting rank makes the earned slots available immediately and pays
the Candles for all milestones already reached in one "Welcome back" grant.
Only a dungeon's main stage counts toward that EXP. Save v10 back-fills the lead-up stages of every dungeon an older save had
cleared (open, not cleared), and those records add nothing: the 650 EXP stands for the whole dungeon, stages included, so a dungeon is never
counted twice. The back-fill itself pays no Candles: each back-filled stage still pays its 1 Candle on the player's first real win of it. A save written by this build always has its rank already, so
stages cleared after the update earn Rank EXP from their runs and are never converted.

## Bounty Board and Feats (#68)

**Bounties.** Open Bounties from the Dungeons screen to post the first board. It offers three jobs, drawn from a
seed based on the server's weekly reset and saved until that reset. After the first visit, play counts toward the
board even while it is closed. Each job pays 1 Candle from the account's weekly bounty cap of 3, 100 gold and
2 materials of the current team leader's colour (#80; an Idol of Awakening before), subject to the usual balance and inventory limits.
From Adventurer Rank 50 (#87) each job also pays a Minor Tome of Knowledge, and the last of the three a Greater Tome as well.

- Swift and Restricted posters name a chain dungeon whose main stage is open: Ragefire Chasm and the Stockade join the pool
  once their main stage opens, like the others. The daily dungeons have no medals, so they post no Swift or Restricted job. Swift uses that dungeon's turn limit and
  requires a win without a continue. Restricted uses its medal's team rule, including the helper. The same
  rules count even after the player has earned the medals. Restricted needs at least one compatible owned creature.
- The Proving Grounds can post an S rank once it opens. Opening it also adds a 10,000-damage poster, which
  measures the best total of landed orb attacks in one move. Active skills are separate actions.
- Owning a Murloc adds a poster to win three runs with a Murloc in the original leader slot. Owning a creature
  with Holy as its main attribute adds a poster to win with a team whose members all have Holy as their main
  attribute, including the helper. Both count lead-up stages.
- If there are fewer than three eligible jobs, starter posters fill the open slots: win any run, win three runs,
  or match four real combos in a move.
- A daily dungeon's win is a normal victory, so it counts for every "win" poster (any run, three runs, the Murloc and Holy
  teams), and its moves count for the combo and damage posters.

**Feats.** The Feats tab shows progress and rewards. Each completed feat pays once and uses the same alerts queue as
Candles, with a gold-framed achievement alert. A veteran's saved milestones pay in one grant with one alert. The
Book decides what counts as seen and owned. Back-filled stages count once won. A saved run or pending Results recap
can establish an older ten-combo move if still present. Evolutions count distinct owned evolved creatures.

| Feat | Goals | Candle rewards |
|---|---|---|
| Creature Book | See 25, 50 and all. Own 10, 25 and 50. | See all and own 50 |
| Dungeons | All stages of each chain dungeon (nine rows with Ragefire Chasm and the Stockade; the daily dungeons have none). Win every Heroic (eight). | Every Heroic |
| Combos | Match at least 10 real combos in one move. | |
| Adventurer Rank | 10, 30 and 50. | Rank 50 |
| Evolutions | Evolve 1, 5 and 10 creatures. | Evolve 10 |

Each Candle feat pays one Candle. The other feats pay 3 materials of the current team leader's colour each (#80; one Idol of
Awakening before), the material its first limit break needs, so a player who reaches a cap has some in hand.

## Recruit draws (what Candles buy, 1)

A draw costs **5 Candles** (`Economy.PRICE.draw`) and adds one random creature from the pool. The Recruit screen
has its own button in the nav strip, and a click on the Candle balance in the title bar opens it too. Its Draw tab is
Gizzik's Prize-o-Matic (below). "Pool and rates" lists the player's pool with every creature's rate before anything is
spent, and the list is built by the same function the roll uses (`Draws.pool(profile)`), so the odds on screen are the odds.

**The pool** is every creature some enemy can drop, of 2 stars or more, in its base form: 57 today (42 two-star, 15
three-star bosses), from every dungeon whether or not it is open yet (#106 tried a pool that grows with progress and
reverted it, below). Left out:
- 1-star creatures. They drop at 12 to 15% per enemy in the first two dungeons, so an hour's Candles would be wasted on one.
- Starter-only creatures and the seventeen contract-only ones (`contractOnly`, in `Content/Creatures.lua` and `Content/ActiveFx.lua`). Contracts
  are how those are earned, and a draw must not make the contract board pointless.
- Evolved forms (evolution is their source) and the retired Mine Skeleton.

**Rates.** A draw is a 3-star 10% of the time and a 2-star 90%. The creature is then picked evenly among the player's
unowned creatures of that rarity, or among all of them once every one is owned (#106, below), so a row's rate is its
rarity's share over those candidates and an owned creature reads 0% while its rarity has an unowned one. The screen shows
them to two decimals.

The list names every creature in the pool, including ones the Creature Book still shows as "???": the odds cannot be
shown without the names. The Book is not changed by looking; a row's tooltip points to the Book only for a creature the
Book already knows.

**Hard pity.** The 15th draw after the last 3-star is a certain 3-star (`Draws.PITY`). The count is saved, a natural
3-star resets it, and the screen always says how many draws are left ("A 3-star is certain within 9 draws."). The
worst case for a 3-star is 75 Candles; the average is about 8 draws.

**Duplicates** follow the drop rule: the oldest creature of that line gains a skill level (its active's cooldown
drops by 1, up to 2 levels), or the draw pays an evolution material once the skill is full. It also unlocks the
next awakening if one is locked. The new copy joins at level 1 with its own skill and awakening progress. Base
and evolved forms count as one line.

**No re-rolls.** The generator is an `ns.RNG` whose state is saved in the profile after every draw
(`profile.draws.rng`), so the next creature is fixed before the click and a `/reload` cannot change it. Only the first
draw takes a seed. A refused draw (not enough Candles) spends nothing and draws no random number. A draw never touches
a run's generator, so it can be made during a run without changing it.

There is no ten-draw: at about 5 Candles an hour a player rarely holds 50.

### Draws prefer what you lack (#106)

The second whole-game review found the pool empty early: the economy model owned all 42 two-stars by draw 23 to 28 (hours
5 to 7) and every 3-star by hour 10, and from hour 6 on every draw was a duplicate in all twelve runs. By then a
duplicate's skill level or material is worth little.

**Prefer unowned.** The rarity roll and the pity are unchanged. The creature is picked evenly among the unowned creatures
of the rolled rarity (by creature line, the duplicate test of `Profile.recruit`), or among all of them once none is left.
Every draw still takes two random numbers, so the generator's stream does not depend on what the player owns.
`Draws.pool(profile)` gives the player's odds and "Pool and rates" lists them; an owned creature reads 0% while its rarity
has an unowned one. This was the user's playtest proposal; the PAD research (`docs/research/pad_progression.md`) has no
duplicate protection to compare it with. What a complete pool pays stays as it is: a duplicate can be released for
Commendations, which buy from the Quartermaster (PAD's Monster Points, `pad_progression.md` 1.6). Contracts and the
Quartermaster's stock recruits keep their own lists; neither reads `Draws.pool`.

**A pool that grows with progress: tried and reverted.** The decision also had a dungeon's recruits join the pool when the
dungeon opens (PAD's egg machines gated by rank, `pad_progression.md` 1.4), which would have kept Celebras out of the first
hour. It failed #106's acceptance gate (every milestone through Uldaman in band, or no further out than at the base): a new
player's pool is Elwynn's Hogger and Murloc Forager, so every seed's first 3-star was Hogger, whose 4-star form comes at
level 12, and the early chain ran ahead. The numbers are in "#105 and #106: the draw and the endgame's hours" below. It is
commit 0907884, reverted in its own commit, so it can be brought back with a fix for the early chain.

### Gizzik's Prize-o-Matic (the draw, as presented; #55)

The Draw tab is a goblin prize machine in green and brass, drawn in layers by `tools/art/make_prize.py`
(`Media/Prize`). It fills a framed panel; under it are the rates ("3-star 10%", "2-star 90%"), the **Turn: 5 Candles**
button and **Pool and rates**, which opens the pool list, the count and the pity rule as a panel over the machine. The
Shop tab is unchanged.

- **The machine:** a sign with two banks of bulbs (lit and still at rest, chasing while it runs), a glass dome holding
  mostly silver capsules and a few gold (4 in 53, near the real 10%), a coin plate, the tray and the crank.
- **The luck dial** has 15 ticks. The needle stands at the draws since the last 3-star (`profile.draws.pity`); on the
  last tick the next capsule is gold. Its tooltip says the guarantee in words. The needle only moves when the player is
  back at the machine, so it never gives a result away during the show.
- **Quips:** one line on the strip under the sign (`Content/PrizeQuips.lua`, 16 lines, ASCII, each checked to fit). The
  moment picks the set (a first visit, the dial within 3 ticks of gold, after a 3-star, after a duplicate, not enough
  Candles, idle, and mid-pull); the draw count picks the line, so it changes with every pull and never by chance.
- **First visit:** a one-time hint at the foot of the machine, "Pull the crank down to draw. A click on it works too.",
  while the crank's knob glows (`profile.tutorial.hint_crank`). "Got it" or the first pull ends it.

**A pull.** Drag the crank's knob down a half turn. Let go short of the bottom (85%) and it springs back; let go at the
bottom and it pulls. A click on the crank, or on Turn, pulls it for you. Without the Candles the crank does not move,
Gizzik says so, and Turn is off with its reason. The draw is committed (spent, rolled, recruited and saved) before any
of the show starts, and its result is kept in `profile.draws.reveal` until the player dismisses the show.

**The show** (about 3 s; about 4 s for a 3-star and 5 s with the tease):
1. The lever clunks and springs back, the machine whirrs and shakes (the capsule pile only turns about the dome's centre),
   and a capsule rolls into the tray.
2. The stage drops over the machine and the capsule comes up large: silver for a 2-star, gold for a 3-star. On about a
   third of 3-stars (`Draws.teases`: the draw count, never chance) it starts silver, shakes, and turns gold under a
   flash. A silver capsule never shakes, so a shake always means gold.
3. Pop: the halves fly apart, light rays, and the creature's model steps out with BattleRoar, EmoteRoar or an attack
   (the portrait in its gold ring when the model does not load).
4. The name (with "A certain 3-star!" above it when the dial paid out), then the stars land one at a time, then a big
   NEW! for a new creature, or for a duplicate the quieter lines it gave ("You own it already.", the skill or material
   line and any awakening it unlocked).
5. Last, "Back to the machine" and "Done" (Done goes to the dungeons). There is no automatic repeat.

A click anywhere skips to the last frame. "Reduced" animation halves the show; "minimal" shows the result card at once
(with the portrait). Closing the window, Esc, combat, a nav button or a `/reload` in the middle loses nothing and spends
nothing twice: the next time Recruit opens, the show's last frame is waiting.

**Sounds** (the sound setting applies; none of them is a raid or group alert): the lever (`g_levermetalcustom0.ogg`,
else the tab click), the machine (`UI_BONUS_LOOT_ROLL_START`, else the coin), the capsule landing
(`UI_BONUS_LOOT_ROLL_END`, else putting down a gem), the pop (`fx_beholderegg_burst01.ogg`, else the quest-complete
chime) and for 3-stars only the legendary loot fanfare (`UI_LEGENDARY_LOOT_TOAST`, else the epic loot toast).

## Continue after a defeat (what Candles buy, 2)

When a move fells the team and the player has the Candles, the run is not over yet. It waits on its floor ("downed")
behind an offer on the battle screen: **Continue for 2 Candles** (`Economy.PRICE.continue`), or **Give up**.

- **A continue** restores full HP on the same floor, the same turn count, the same enemies with their HP and countdowns,
  and the same board.
- **It clears what was done to the team:** binds, skill delays (a cooldown pushed past its maximum goes back to it),
  poison, the enemy's move-time cut (`haste`), the Veil of Shadow, the attack and recovery cuts (`atkDown`, `rcvDown`),
  changed attributes (each creature gets its own back) and a swapped leader, who returns to slot 1 first because team HP
  depends on who leads.
- **It keeps what the team did for itself:** its damage shield, move-time bonus, attack buffs, banked extra combos and
  no-skyfall turns. Water, bombs and Blight on the board stay too: they are the board's state, and the answer to them is
  still a match.
- **Two continues per run** (`Game.MAX_CONTINUES`). A third defeat is final even with Candles left, so a pile of Candles
  cannot buy a win outright.
- **No offer without the Candles.** With fewer than 2 the defeat is final at once, exactly as before continues existed.
  The offer shows the price, the balance and what is left ("This is the last continue of this run.").
- **Giving up** (or abandoning the run from Settings while the offer is up) ends the run as the same defeat it would
  have been: half the floor XP and gold, drops lost.
- **A continued run cannot earn the Swift medal**, however few turns it took, and does not set the dungeon's best turn
  count (the number shown beside the Swift goal). Swift is for a run won in one go. Cleared, Restricted and Heroic medals,
  first-clear rewards, trophies, contract progress and Candles are earned as usual.
- The results screen says "Continued once" (or twice) in its recap line, and a missed Swift medal reads "10 turns or
  fewer and no continue".

The offer is part of the saved run (`run.downed`), so it is there again after Esc, the Menu, combat hiding the window or
a `/reload`. While it is up the board, the cards and the supplies take no input. Nothing is spent until Continue is
clicked, and then the Candles and the restored team are saved in one step.

## The Candle shop (what Candles buy, 3)

The Recruit screen has Draw, Shop and Quartermaster tabs. The Shop tab sells the things that are also earned by playing, for
players who would rather spend Candles than time. **Nothing in it exists only for Candles**, and every row's tooltip
says how to get the same thing in play. Prices are content (`Content/Shop.lua`); the rules are in `Core/Shop.lua`.

| Row | Price | What you get | The way without Candles |
|---|---|---|---|
| Cinder Shard, Rime Pearl, Wildheart Seed, Dawn Crystal, Grave Dust | 2 Candles each | one evolution material of the colour you pick | when you win a dungeon you have cleared before, each of its floors has a 20% chance of one, of a random colour |
| Each of the five supplies | 1 Candle for three | three of that supply in the bag | Supplies on the Dungeons screen, one at a time for gold (50 to 90 each) |

- **Materials.** What a Candle buys here is the choice of colour: a drop is random, so the one material a creature
  needs takes about 25 cleared floors to turn up, four to six repeat wins. Two Candles is less than half a draw.
- **Supplies at a discount.** Candles and gold have no exchange rate, so the discount is stated against the gold price:
  the row shows what the bundle costs under Supplies ("240 gold under Supplies") next to its price of 1 Candle. Three
  supplies are 150 to 270 gold there, less than half of what one Gnomeregan win pays (730 gold).
- **No partial purchases.** A bundle that does not fit in the bag (99 of a supply) is refused whole and costs nothing,
  and so is a material past its ceiling. The button is off and says why.
- A purchase is saved at the click. The header balance, the row's "You have" count and the Team badge (a material can
  make an evolution ready) follow at once. Spending never toasts; the balance tooltip's recent list shows it.

**All prices in one view:** a recruit draw 5, a continue 2, an evolution material 2, three supplies 1. At about 5
Candles for an hour of questing, the shop rows are small change beside a draw, which is the intent: the draw stays the
thing worth saving for.

**A sixth saved team is not sold.** The ticket lists it, and it was left out on purpose. Sold for Candles it would be
the one thing here with no way through play, which breaks the rule above, so it would also need an unlock in play that
does not exist. And five is built into the save (`Profile.repair` and the v7 migration pad teams to five), both tab
strips (five fixed tabs on Team and in Home's title row) and their tests; a sixth means reworking those layouts with no
save bump allowed in this wave.

**Limit break and plus points (#32, #33) are built but are not shop rows:** they are paid in essences and gold on the Team screen's
Upgrades panel, and the shop's essence rows are how Candles reach them. **Latent tokens (#34) are the first upgrade kind with rows:** the seven
one-slot tokens at 2 Candles each, under Upgrades (killers only drop; see "Latent awakenings"). The Idol of Awakening (#54) is the first row
under Upgrades, 2 Candles, shown from the start (its `how`: any won run, 75% per floor). Any later kind works the same way: a row
is data plus a kind, and a kind is a handler the owning system registers (`ns.Shop.register`, `ns.Shop.addRow`). The
screen paints every row from what the core lists, so a new kind needs no change to the shop or the screen. An
"Upgrades" section is defined and stays hidden until a row lands in it. Each such row must bring its own way without
Candles (`how`), or the shop does not list it.

## Release and the Commendation Quartermaster (#74)

Dungeon drops, contracts and Candle draws keep the duplicate's existing skill, awakening and gold or material
rewards. Those rewards go to the oldest owned copy of the evolution line where applicable. The duplicate itself
joins at level 1 with its awakenings locked.

On Team, **Release** lists what each copy pays and why a protected creature must stay. In **Bulk release**, select
copies and review the combined payout. Both flows ask for confirmation. A release is final and fails as a whole
if any selection is invalid. Keep at least one copy across all forms of each evolution line. Every saved team's
members and assists, the shared helper, and every form of the active contract's creature are protected. Release
is locked during a run. Above 100 creatures, Team suggests releasing spare copies. Recruits can still join.

**Holiday recruits (#73, wave 6).** The festival recruits are limited 3-stars that come back with their event each year.
The Quartermaster never sells them (its check refuses a `limited` creature even if a stock row named one), draws and
contracts never offer them, and a spare copy releases like any 3-star (75 gold and 12 Commendations at level 1). The
last copy is protected like any line's.

**Spare copies are not more creatures (wave 6).** Everything that counts creatures counts each one once: the Book's
owned count and the own-N Feats count Book entries, the evolve Feats count different evolved forms, the Rank conversion
of an old save takes each line's best level, and an event's "yours" asks whether the line is owned. A spare copy of a
branch base does not reopen the branch not taken, so the Book's count never drops when a creature joins. Team's
"Collection (N)" does count copies: it is the size of the list below it.

| Current rarity | Gold at level 1 | Commendations at level 1 |
|---|---:|---:|
| 1 star | 25 | 1 |
| 2 stars | 50 | 1 |
| 3 stars | 75 | 12 |
| 4 stars and up | 25 per star | 12 plus 2 per star above 3 |

Each level above 1 adds 5 gold. Every five levels above 1 add one Commendation (levels 6, 11, 16, and so on).
Releasing leaves the Creature Book's discovery record intact.

The **Commendation Quartermaster** in Recruit sells one item or level-1 recruit per purchase. Its permanent
stock is always available. One boss recruit rotates each Tuesday at 15:00 UTC, in the order below, using server time.

| Stock | Commendations |
|---|---:|
| Harvest Golem, Defias Pillager | 15 each |
| Cinder Shard, Rime Pearl, Wildheart Seed, Dawn Crystal, Grave Dust | 4 each |
| Idol of Awakening | 25 (6 before #80) |
| Hogger (rotation) | 90 |
| Edwin VanCleef, Gelihast (rotation) | 120 each |
| Minor Tome of Knowledge (#87; rank 50, 3 a week) | 20 |
| Greater Tome of Knowledge (rank 60, 1 a week) | 100 |
| Grand Tome of Knowledge (rank 70, 2 a week) | 500 |

The tomes are the veteran stock ("Tomes of Knowledge and the late sinks" below): a row with a `rank` stays locked until the
Adventurer Rank reaches it, and a row with a `weekly` number sells that many in a week (the rotation's Tuesday 15:00 UTC reset).

Creature purchases add a fresh copy. Material and Idol purchases respect the existing holding limits. Rotating
stock needs a server clock. Candles remain the only draw currency. The one-time total stayed at 123 Candles (153 since wave 7's Wailing Caverns, Razorfen Kraul, Durotar and the Barrens).

## Tomes of Knowledge and the late sinks (#87)

Two things the longer game needed (#83's report, the #78 review). After #83 a recruit trained up beside a level-30 team cost
about 63,000 gold, and Commendations and essences piled up once the chain ended: in the economy model a player held 2,300 to
3,300 Commendations and 450 to 580 essences at hour 20.

**The items** (`Content/Tomes.lua`, kind `tome`, held in `profile.items` up to 999 of a kind). Fixed XP, like PAD's Metal Dragons.

| Item | XP | Where it comes from |
|---|---:|---|
| Minor Tome of Knowledge | 2,000 | bounties, drops, Quartermaster, the Scribe |
| Greater Tome of Knowledge | 10,000 | the Faire, bounties, drops, Quartermaster |
| Grand Tome of Knowledge | 50,000 | the Faire's own week, Quartermaster |

**Feeding.** On Team, Upgrades has a **Tomes (n)** button that opens the Tomes panel for the selected creature, bench creatures
included; Done returns to Upgrades. Each tome row has **Feed 1** and **Feed max** (as many as the creature can use, never more).
`Game.feedTomes(db, uid, tome, count)` is one commit through `Progression.addXp`, so levels, evolution and the cap behave as for
run XP. It takes only the tomes a creature can use (XP past its cap is never spent) and refuses at the cap ("a limit break opens
more room"), in a run, or with none held, and returns one `tomeFeed` event. It pays no Rank EXP, gold, Candles or contract
progress. The button opens with the first tome held or Adventurer Rank 50, with a one-time hint like the other Upgrades systems
(`UI/Data/Features.lua`).

**Sources.** Every one is a trickle, and every one but the drops opens at Adventurer Rank 50 (`Tomes.OPEN_RANK`):
- **The Darkmoon Faire:** the first win of the day on the Greater tier drops a Greater Tome, a Grand Tome in the Faire's own week
  (`profile.faireTomeDay` keeps the day). The Lesser tier pays none: a tome is many levels at the early curve. The banner's
  tooltip names the prize and says "(taken today)" or the rank it waits for.
- **Bounties:** each poster pays a Minor Tome, and the last of the week's three a Greater Tome too. Results lists them.
- **The Quartermaster** (above), for Commendations.
- **Late dungeons:** a repeat clear of a dungeon recommended at level 24 or more (a Heroic by its own level) drops one on 0.6% of
  floors: a Minor Tome (9 drops in 10 at levels 24 to 29, 3 in 4 from level 30), else a Greater Tome. Never a Grand Tome. Its own
  RNG stream (`run.tomeRng`), so no other roll moves.
- **The Scribe:** 25 essences of the colour held most make a Minor Tome, 3 a week (in the Tomes panel).

**Why they do not shorten the chain.** Rank 50 comes at about hour 10 in the model, after Razorfen Kraul and before most of
Gnomeregan, so the Deadmines, Shadowfang Keep, Blackfathom Deeps, the Stockade and Kraul are untouched. Quartermaster tiers are
weekly-limited (the tiers below rank 60 sell 6,000 XP a week at most, and a test holds that under 20,000) and a tome is the same
fixed XP at every level: at level 30 a Minor Tome is a fifteenth of a level. The first tries opened at rank 20 and 30 and moved the
Blackfathom row by 0.3 to 0.5 h, which broke the band's lower edge. One Faire prize at hour 5 was enough: the model leaves the
chain by a one-level rule, so a few thousand XP at that moment is a whole session. (`ONLY=faire,qm` in the model keeps only those
sources on, to find which one moves a row.) The economy model's player feeds every tome it gets to the team member furthest
behind, the most they can shorten the chain (`TOMES=1`, the default; `TOMES=0` plays wave 8's player and reproduces the old tables
byte for byte; `TOMES=bench` feeds the bench). Seed 1, 20 one-hour sessions, play hour of each main stage's first clear, before
(4bfaf5f) / after:

| Milestone (target) | Kobold | Murloc | Peon |
|---|---|---|---|
| Westfall, Ragefire Chasm, the Deadmines (about 0.5) | unchanged | unchanged | unchanged |
| Shadowfang Keep (3 to 4) | 3.07 / 3.07 | 3.00 / 3.00 | 3.23 / 3.23 |
| Wailing Caverns | 4.38 / 4.38 | 4.24 / 4.24 | 4.54 / 4.54 |
| Blackfathom Deeps, the Stockade (5 to 8) | 5.69, 6.84 / same | 5.23, 6.33 / same | 5.69, 6.73 / same |
| Razorfen Kraul (8 to 12) | 9.59 / 9.59 | 8.37 / 8.37 | 8.83 / 8.83 |
| Gnomeregan (8 to 12) | 11.92 / 11.73 | 10.62 / 10.38 | 11.14 / 10.79 |

Seeds 1 to 4 of the three squads (12 runs a side): every row up to Razorfen Kraul is the same (Kraul 7.96 to 9.59 both ways, a
hundredth or two off in one run), and Gnomeregan moves from 9.88 to 11.92 to 9.79 to 11.73 (mean -0.23 h, -0.09 to -0.35, about 2%
of the chain). No band edge is worse than before. Seed 1 over 20 hours, Kobold / Murloc / Peon: 28 / 31 / 28 tomes worth 248,000 /
358,000 / 248,000 XP (the Faire 60,000, the Quartermaster 132,000 to 232,000, drops 40,000 to 52,000, the Scribe 12,000, bounties
2,000 to 4,000). Fed to the bench instead (Kobold, `TOMES=bench`), the same 28 tomes are 99 bench levels and the table is byte for
byte the old one. The spend-everything player (`SINKS=1`, Kobold) reaches Shadowfang at 3.64 and Gnomeregan at 11.46 (11.59
before). These numbers are for the chain as it stands, Gnomeregan last. The Scarlet Monastery, Razorfen Downs and Uldaman extend
it past hour 12, where rank 50 and up are ordinary, so the table needs measuring again after those merge.

**The late sinks, and the choice.** The ticket offered four; this build does two and says why.
- **Commendations: the Quartermaster's veteran stock.** A stock row may carry a `rank` and a `weekly` stock (`Core/Commendations.lua`,
  `profile.qmBought` = { week, item = n }). The tomes are the first such rows: Minor 20 Commendations (rank 50, 3 a week), Greater 100
  (rank 60, 1 a week), Grand 500 (rank 70, 2 a week), about 100 XP a Commendation. PAD's MP shop is the model: stock that refills
  weekly. The pile needs a sink as big as itself, and this one is: the model's player held 2,300 to 3,300 Commendations at hour 20
  before and 1,040 to 1,470 after, and the Grand tier alone absorbs 1,000 a week once rank 70 is reached.
- **Essences: the Scribe.** Plus points already take an essence each and cap at 90 a creature, so they stay the main sink; the Scribe
  is for the surplus, at a rate (25 essences for 2,000 XP) and a weekly limit that keep it a trickle. The model's player, who buys
  few plus points, still held 310 to 440 essences at hour 20 (450 to 580 before): the rest of the pile is that policy, and `SINKS=1`
  spends it.
- **Not built:** cosmetic stage-art variants (art for every stage and no pacing effect, and nothing else the Candle or Commendation
  shops sell is cosmetic); a recurring Heroic key (it changes the run-start flow, Results and the weekly Candle caps, a ticket of
  its own).

**Save.** No new version: tome stacks are items, and the optional `faireTomeDay`, `qmBought` and `scribed` fields repair in
`Profile.repair` (`Tomes.repair`, `Commendations.repair`). The one-time Candle total stays 153; tomes add none.
Tests: `tests/tomes_test.lua`. QA: scenario `tomes87` (and `tomes87Small`), `tools/qa/shots_tomes.mjs`.

## Pacing targets

### A gentle early curve, then the slowdown at Shadowfang Keep (wave 8)

Decided 2026-11-24 (the lead, after the wave 8 integration walkthrough lost Ragefire Chasm's last stage 10 times in a row at
team level 7): early dungeons are near-certain wins at PAD's entry levels (`docs/research/pad_difficulty.md`), first clears
alone carry a new team to each early chain dungeon at about its recommended level, and the slowdown starts at Shadowfang
Keep. These hour targets for an ordinary player replace #83's (the next section keeps #83's numbers as history):

| Milestone | Target (play hours) |
|---|---|
| Westfall | under 0.5 |
| The Deadmines | about 0.5 (the wave 8 integration accepted it for the gentle early game; 1 to 1.5 before) |
| Shadowfang Keep | 3 to 4 |
| Blackfathom Deeps and the Stockade | 5 to 8 |
| Gnomeregan and Razorfen Kraul | 8 to 12 |
| The level-30-plus band | 12 to 20 |
| The Scarlet Monastery's four wings (#85, the band's first) | 12 to 16 (the issue said 13 to 17) |
| Razorfen Downs (#86) | 16 to 19 |
| Uldaman (#86) | 17 to 20 |

The whole chain measured against these, three squads and four seeds, is in "Wave 9 integration" (the wave 9 brief put the Downs
and Uldaman together at 16 to 20).

What changed: the XP curve's levels 1 to 11 (a table) and 12 to 16 (level 12 at #83's 7,560, 13 to 16 raised to level 17's
12,620), half a gold per XP for Train on levels 1 to 11, and the Next line's behind goal ("The Next line"), with the economy
model leaving the chain and choosing its replay by the same rule. #83's curve from level 17 up, every reward table and every
enemy are unchanged, so the default sim table (`bash tools/sim/par.sh 30 160`) is byte-identical to the wave 8 integration's
(362 lines), every row of every dungeon included. The helper question picks the best-fitting wandering adventurer when the
last helper is not on offer (#82's section).

**First clears alone (the guided player).** `GUIDED=1` in the economy model plays only what the Next line says: first clears,
its Train, evolve, Idol and replay goals, no dailies, zones or farming of its own. Three squads, seeds 1 to 4, 4 x 1 hour,
13 s a turn: every run reaches Westfall's main stage at team level 7.6 (recommended 7), Ragefire Chasm's at 9.6 (9) and the
Deadmines' at 12.0 (12), and wins each, except one Ragefire and one Deadmines defeat in 12 runs (peon, seed 3), each followed
by a win. A starter member's XP from first clears alone is 6.9, 9.3 and 12.0 levels at those three (`tests/early_pace_test.lua`).

**The walkthrough** (`tools/qa/review78_newplayer.mjs`, the browser bot that follows the Next line, `R78_UNTIL=deadmines`; its
own clock, 8 s a move plus the presentation and 12 s a screen). Seed "1" is the script's default 7801, as the integrator ran
it; seed 7 the other. Team level at each first clear (recommended), the minute of the Deadmines' first clear, defeats and the
longest run of them, replay goals followed:

| Squad, seed | Westfall (7) | Ragefire (9) | Deadmines (12) | Deadmines cleared | Defeats (longest run) | Replays |
|---|---|---|---|---|---|---|
| Kobold, 1 | 7.4 | 10.0 | 12.0 | minute 45.7 | 0 (0) | 10 |
| Kobold, 7 | 7.4 | 10.0 | 12.0 | minute 40.5 | 0 (0) | 12 |
| Murloc, 1 | 7.4 | 10.0 | 12.0 | minute 37.7 | 0 (0) | 12 |
| Murloc, 7 | 7.4 | 10.0 | 12.0 | minute 36.0 | 0 (0) | 14 |
| Peon, 1 | 7.4 | 10.0 | 12.0 | minute 41.9 | 0 (0) | 11 |
| Peon, 7 | 7.4 | 10.0, then 11.6 | 12.0 | minute 38.5 | 1 (1) | 13 |
| Kobold, literal 1 | 7.4 | 10.0 | 12.0 | minute 39.7 | 0 (0) | 10 |
| Murloc, literal 1 | 7.4 | 10.0 | 12.0 | minute 36.3 | 0 (0) | 14 |
| Peon, literal 1 | 7.4 | 10.0 | 12.0 | minute 36.7 | 0 (0) | 11 |

Each run lasts 70.1 to 72.8 minutes; the only run without a helper is the tutorial. Against the integrator's script the bot
also closes the Ledger page, picks the first form in "Choose a form", follows Idol goals, clicks a replay goal, and follows a
goal again when its text changes; its move planner and its use of skills are unchanged. Every run ends on 10 to 14 straight
replays (Ragefire Chasm at team level 12, then the Deadmines at 13): the slowdown before Shadowfang Keep.

Before wave 8 the same script on kobold lost Ragefire's last stage 10 times in a row from minute 33 at level 7 and ended at
minute 73 with Elwynn and Westfall cleared (rank 7). The early dungeons are now each cleared at their level; the replay goals
start after the Deadmines (Ragefire Chasm at team level 12, the Deadmines at 13), where the slowdown begins.

**Measured hours** (the economy model, 20 one-hour sessions, ordinary speed: 13 s a turn and 30 s a run). "Before" is e05e5ca
(the wave 8 integration, #83's curve) with its own model; "after" is this tree. Seed 1:

| Milestone (target) | Kobold before / after | Murloc before / after | Peon before / after |
|---|---|---|---|
| Westfall (under 0.5) | 0.33 / 0.25 | 0.27 / 0.21 | 0.29 / 0.23 |
| Ragefire Chasm | 0.82 / 0.37 | 0.68 / 0.32 | 0.71 / 0.35 |
| The Deadmines (1 to 1.5) | 2.26 / 0.49 | 2.03 / 0.44 | 2.05 / 1.43 |
| Shadowfang Keep (3 to 4) | 4.84 / 3.07 | 4.37 / 3.00 | 4.34 / 3.23 |
| Wailing Caverns | 5.88 / 4.38 | 5.19 / 4.24 | 5.11 / 4.54 |
| Blackfathom Deeps, the Stockade (5 to 8) | 7.45, 8.72 / 5.69, 6.84 | 6.49, 7.71 / 5.23, 6.33 | 6.28, 7.67 / 5.69, 6.73 |
| Gnomeregan, Razorfen Kraul (8 to 12) | 12.85, 10.52 / 11.92, 9.59 | 11.47, 9.30 / 10.62, 8.37 | 11.47, 9.28 / 11.14, 8.83 |

Seeds 1 to 4 of the three squads: Westfall 0.19 to 0.25, Ragefire 0.32 to 0.46, the Deadmines 0.44 to 1.43, Shadowfang 2.91 to
3.27, Wailing Caverns 4.17 to 4.60, Blackfathom 5.15 to 6.08, the Stockade 6.18 to 6.95, Razorfen Kraul 7.96 to 9.59, Gnomeregan
9.88 to 11.92; 0 to 5 losses in 406 to 507 runs. Outside a band besides the Deadmines: Shadowfang at 2.97 (Murloc, seed 2) and
2.91 (Peon, seed 4), Razorfen Kraul at 7.96 (Murloc, seed 2), and Murloc seed 1's Shadowfang, printed 3.00, is 2.9986 hours
(5 seconds early). The model's runs vary by about half an hour between seeds, so
the curve was set by the middle of the spread (level 12's cost, the level the plateau runs to and the long curve's factor
were swept over these 12 runs; `PROG=` tries numbers without editing Progression.lua).

**The Deadmines row cannot meet both decisions.** First clears alone bring the team to the Deadmines at its level, so the
model reaches it after the 15 first-clear runs before it: 0.44 to 0.59 hours, against a 1 to 1.5 band. Only a loss there
delays it (Peon, seeds 1 and 3, 1.43: the model waits half a level after a loss, 3,780 XP at level 12). The walkthrough's own
clock puts its first clear at minute 32 to 41. Making the Deadmines later would take more runs before it (more content, or
asking for replays before it), which the early-curve decision rules out; this tree keeps that decision and reports the row.

The slow player (`TURN_S=20 RUN_S=45`, Kobold, seed 1) reaches the Deadmines at 0.76, Shadowfang at 4.83, Blackfathom at 9.11
and Gnomeregan at 17.99 hours (#83's: 3.65, 7.88, 11.38, after 20). The spend-everything player (`SINKS=1`, Kobold) reaches
Shadowfang at 3.64 and Gnomeregan at 11.59. The rest of the economy, seed 1, before / after (the three squads):

| | Before (e05e5ca) | After |
|---|---|---|
| Rank at hours 1, 5, 10, 20 | 9 to 10, 30 to 32, 48 to 53, 79 to 92 | 8 to 11, 33 to 34, 49 to 54, 80 to 93 |
| Team level at hour 1 | 8.0 to 9.0 | 12.0 (all three: the Deadmines cleared, or one loss short of it) |
| Gold held at hour 10 | 9,275 to 24,888 | 6,535 to 19,376 |
| The team of five fully awakened | 4.6 to 6.6 hours | 4.5 to 5.6 hours |
| First team member at its cap | hour 13.6 to 19.7 | hour 12.8 to 19.2 (Peon: not within 20) |

### The long game in hours (#83)

Superseded for the hour targets by wave 8's table above; kept for its measurements and reasoning.

Decided 2026-11-24 (the user): an ordinary player takes a PAD-length 15 to 20 hours over the main chain. The chain that exists
today (Elwynn to Gnomeregan and Razorfen Kraul) fills the first 13 of them; the level-30-plus band that later waves add fills
hours 13 to 20. Each row is the play hour at which the dungeon's main stage is first cleared:

| Milestone | Target (play hours) |
|---|---|
| Elwynn Forest and Westfall | the first hour |
| Ragefire Chasm | between Westfall and the Deadmines (about hour 1.5) |
| The Deadmines | hours 2 to 3 |
| Shadowfang Keep | hours 4 to 6 |
| Wailing Caverns | between Shadowfang and Blackfathom (about hour 6) |
| Blackfathom Deeps and the Stockade | hours 6 to 9 |
| Gnomeregan and Razorfen Kraul | hours 9 to 13 |
| The level-30-plus band | hours 13 to 20, built by the next content waves |

Zones, dailies and Heroics stay side content: they help the climb without skipping it. Rank milestones spread over the whole
curve. The measuring stick is the #78 economy model (`tools/qa/review78_economy.lua`), extended for #83: a `<days>x<hours>` plan
(`20x1`, twenty one-hour sessions on twenty days, is the long-game base case) and an hour table at the end of its report that
prints each row's first-clear hour against these targets. "An ordinary player" is the model's fixed policy at 13 s a turn
and 30 s between runs, across the three starter squads; the slow player (20 s and 45 s) plays each run about 1.5 times as long and reaches each milestone about 1.5 times later.

**Measured (#83 and #80).** The economy model, 20 one-hour sessions, seed 1 (`bash scripts/lua.sh tools/qa/review78_economy.lua
<squad> 20x1 1`; the slow player adds `TURN_S=20 RUN_S=45`). "Before" is 326cdc9 (main after wave 7) with the same model
script; "after" is this tree. Each cell is the play hour of the main stage's first clear.

| Milestone (target) | Kobold before / after | Murloc before / after | Peon before / after | Slow Kobold before / after |
|---|---|---|---|---|
| Elwynn and Westfall (first hour) | 0.12, 0.23 / 0.13, 0.33 | 0.10, 0.22 / 0.09, 0.27 | 0.10, 0.21 / 0.11, 0.29 | 0.18, 0.35 / 0.20, 0.51 |
| Ragefire Chasm | 0.36 / 0.82 | 0.31 / 0.68 | 0.32 / 0.71 | 0.55 / 1.25 |
| The Deadmines (2 to 3) | 0.51 / 2.26 | 0.43 / 2.03 | 0.50 / 2.05 | 0.77 / 3.65 |
| Shadowfang Keep (4 to 6) | 0.67 / 4.84 | 0.57 / 4.37 | 0.64 / 4.34 | 1.03 / 7.88 |
| Wailing Caverns | 0.91 / 5.88 | 0.70 / 5.19 | 0.81 / 5.11 | 1.45 / 9.45 |
| Blackfathom Deeps, the Stockade (6 to 9) | 1.27, 2.16 / 7.45, 8.72 | 0.79, 1.55 / 6.49, 7.71 | 0.90, 1.02 / 6.28, 7.64 | 1.88, 2.26 / 11.38, 13.59 |
| Gnomeregan, Razorfen Kraul (9 to 13) | 2.44, 2.31 / 12.85, 10.52 | 1.73, 1.65 / 11.47, 9.30 | 1.98, 1.90 / 11.68, 9.14 | 2.72, 2.53 / after 20, 16.27 |

Seeds 1 to 4 of the three squads and a Kobold weekend-style `10x2` plan give these ranges (ordinary speed): Westfall 0.26 to
0.45, Ragefire 0.66 to 1.14, the Deadmines 1.99 to 2.81, Shadowfang 4.29 to 5.18, Wailing Caverns 5.11 to 6.17, Blackfathom 6.01
to 7.45, the Stockade 7.06 to 8.97, Razorfen Kraul 8.48 to 10.79 and Gnomeregan 10.40 to 12.93. Every row is inside its band but
two, by hundredths: the Murloc squad's Deadmines at 1.99 (seed 3) and its Kraul at 8.48 (seed 2); seeds of one squad differ by up
to 0.5 hours, so the bands hold with little room at their edges. The model wins almost every run (1 to 9 losses in about 400 to
520 runs, every chain main stage on arrival): it plays the roster it has collected, above the sim's canonical rows, as #78 found.
A person who loses a third of the late runs takes longer. The slow player plays a run 1.5 times as long, so it
reaches each milestone about 1.5 times later: the Deadmines at 3.7 hours and Shadowfang at 7.9. A player who reads a few seconds
faster than the model's 13 s a turn is still early at the Deadmines; the Murloc squad, the fastest, clears it at 2.03.
The rest of the economy over the same runs (before / after, the three squads at 13 s a turn):

| | Before | After |
|---|---|---|
| Gold held at hour 10 | 148,575 to 264,504 | 9,275 to 24,888 (Training takes it while the chain lasts) |
| Idols earned in 20 hours, held at hour 10 | 1,018 to 1,022, 644 to 999 (the cap) | 60 to 73, 9 to 13 |
| The team of five fully awakened | about 0.25 hours (the #78 walkthrough: minute 12) | 4.6 to 6.6 hours (Kobold just before Shadowfang, Murloc between Wailing Caverns and Blackfathom, Peon just after Blackfathom) |
| First team member at its cap; its limit break affordable | about minute 60, with no essence in hand (the #78 walkthrough) | hour 13.6 to 20; affordable 0 to 0.4 hours later |
| Rank at hours 1, 5, 10, 20 | 34 to 45, 120 to 160, 184 to 242, 274 to 356 | 9 to 10, 30 to 32, 48 to 53, 79 to 92 |
| Runs that raised the rank | 22 of 26 in the first hour (the walkthrough) | about 1 in 3 in the first hour, 1 in 6 from Shadowfang |

The spend-everything player (`SINKS=1`, Kobold) holds 42,098 gold at hour 20 against 200,353 before and spends 309,955 of the
353,443 it earns: training 172,005, plus points 87,750, limit breaks 46,500 (before: 182,340 of 383,593, most of it training past
the cap after the chain ended near hour 2.4).

The tables behind these numbers (the default, Heroic and medals sim tables before and after, and the model's reports) are in
`docs/research/longgame83/`.

**The level bands and the enemies (#83).** The top of the chain moved up the room the caps made (the Stockade 23 to 24,
Razorfen Kraul 24 to 27, Gnomeregan 24 to 30; their lead-up stages and Heroics by the same amount), and 2-stars now grow past
20, so rows at level 21 and up are stronger than before. Every enemy of Blackfathom Deeps, the Stockade, Razorfen Kraul and
Gnomeregan has x1.05, x1.1, x1.2 and x1.25 HP and ATK (their stages too; no enemy of theirs appears anywhere else), and the
Blackfathom and Wailing Caverns Heroics are x1.1 / x1.1 and x1.25 / x1.2 (x1 / x1 and x1.2 / x1.15). Each multiplier is the one
whose 100-run target rows land where the dungeon sat before #83 (Blackfathom x1.03 won 72 / 83 / 74 and x1.06 70 / 77 / 67;
the Stockade x1.08 84 / 77 / 73 and x1.12 73 / 70 / 62; the Kraul x1.15 76 / 84 / 86 and x1.2 74 / 85 / 74; Gnomeregan x1.22
83 / 58 / 75 and x1.28 80 / 53 / 68). The default table (`bash tools/sim/par.sh 30 160`): 236 of 360 rows are byte-identical,
every row of Elwynn, Westfall, Ragefire Chasm, the Deadmines, Shadowfang Keep and the zones but the Wetlands among them. The
rest are at level 20 and up, where a member or the adventurer can now pass an old cap. The target rows (evolved leader and
recruit; Murloc / Kobold / Peon, 30 runs):

| Row | Before (326cdc9) | After |
|---|---|---|
| Blackfathom L22 (65 to 80) | 70 / 87 / 70 | 67 / 83 / 80 |
| Wailing Caverns L20 (70 to 85) | 90 / 83 / 77 | 90 / 83 / 80 |
| The Stockade (60 to 80) | 83 / 60 / 83 at L23 | 80 / 73 / 77 at L24 |
| Razorfen Kraul (60 to 80) | 83 / 77 / 77 at L24 | 73 / 73 / 73 at L27 |
| Gnomeregan (60 to 80) | 93 / 57 / 73 at L24 | 87 / 63 / 73 at L30 |
| Heroic Shadowfang L20 / L22 | 80 / 60 / 73, 83 / 63 / 63 | 80 / 57 / 73, 87 / 77 / 57 |
| Heroic Wailing Caverns L22 / L24 | 77 / 60 / 47, 90 / 60 / 47 | 80 / 57 / 53, 87 / 73 / 67 |
| Heroic Blackfathom L24 / L25 | 83 / 70 / 67, 87 / 83 / 60 | 80 / 73 / 53, 73 / 77 / 73 |
| Heroic Stockade | 90 / 43 / 70 at L25 | 70 / 47 / 70 at L26 |
| Heroic Razorfen Kraul | 73 / 57 / 63 at L25 | 67 / 57 / 53 at L28 |
| Heroic Gnomeregan | 80 / 43 / 67 at L25 | 70 / 57 / 67 at L31 |

Swift medals follow the pooled p25 at the new levels (`sim.lua 30 160 medals`, which also stopped at Razorfen Kraul before #83:
the Kraul has no helper table of its own and borrows Gnomeregan's now): Blackfathom 15 (was 14), the Stockade 12 (10),
Razorfen Kraul 15 (14), Gnomeregan 13 (9); every other dungeon's p25 is unchanged.
Outside a band, as before: the Kobold squad in Blackfathom (83, was 87) and the Murloc squad in Gnomeregan (87, was 93); every
Heroic averages 59 to 70 at its recommended level. Two of the Stockade's lead-up stages came out no easier than its main stage
(the Long Hall's Kobold row 79 against 78, the West Cells' Peon row 77 against 69, at 100 runs): their bosses, Targorr and Hamhock,
appear only there and took the full x1.1, which a stage's `scale` does not reach. `bossScale = 0.9` on those two floors gives
90 to 95 (100 runs) against the main stage's 69 to 78. Among the rosters the gnomes in Gnomeregan fell from 80 to 53 and 57 (L30,
L32): Thermaplugg's 3-star line now competes with 2-stars at 30, inside the rosters' 10-point allowance below the band; the
worgen* roster went from 100 / 90 to 90 / 90. `AWOKEN=arrival` (the arrival model, now one Idol roll a won run) leaves the
Deadmines, Shadowfang, Blackfathom, Stockade, Kraul and Gnomeregan target rows within 4 points of the default (fully awakened)
ones, since a player arrives at each after many repeat wins; Wailing Caverns' arrival rows (73 / 70 / 67) are the model's
limit, not the dungeon's: its path never included Wailing Caverns.

**Team of six and the PAD-based retune (#62).** The targets come from `docs/research/pad_difficulty.md` ("Targets for Puzzles & Peons"):
the first two dungeons nearly always won (98 to 100 and 95 to 100), the Deadmines a first bump (85 to 95), Shadowfang Keep the first wall
(70 to 85 with an evolved leader, 60 or less without), Blackfathom Deeps 65 to 80, Gnomeregan 60 to 80, every Heroic 50 to 70 at its
recommended level and at most 85 at the top of its band. The rows that carry them are the full team: a starter squad with a recruit as its fifth
own member (`+helper` in the sim's labels, the slot-5 helper until #62) and a wandering adventurer in slot 6. The sim now lends every row an
adventurer (drawn from what the profile has seen on the way, a new day each run, the one whose leader skill suits the team best; `NOADV=1` turns it
off) and runs in parallel (`bash tools/sim/par.sh 30 160 [filter]`, the same table as one process). Three tables, 30 runs and 160 samples each,
same seeds: the baseline at 22a4fd5, the team of six on the old enemy numbers, and the retuned tree. The baseline matches the main
checkout's `_scratch/sim_final_normal.txt` (the reference from before the lore pass) except exactly the 12 lore-pass rows, which match the
lore-pass table below.

| Row (Murloc / Kobold / Peon) | Baseline | Six, old numbers | Retuned | Turns per win, retuned |
|---|---|---|---|---|
| Elwynn L1, squad | 100 / 100 / 100 | 100 / 100 / 100 | 100 / 100 / 100 | 7.2 / 9.6 / 7.9 |
| Westfall L7, squad | 83 / 90 / 80 | 100 / 100 / 97 | 100 / 100 / 97 | 9.1 / 10.3 / 9.4 |
| Westfall L6, squad and recruit | 87 / 100 / 97 | 100 / 100 / 100 | 100 / 100 / 100 | 9.1 / 8.7 / 8.6 |
| Deadmines L12, squad and recruit | 100 / 100 / 97 | 100 / 100 / 100 | 90 / 93 / 87 | 11.3 / 14.6 / 11.9 |
| Deadmines L12, squad alone | 77 / 100 / 77 | 100 / 100 / 100 | 73 / 83 / 57 | 13.2 / 19.1 / 14.2 |
| Shadowfang L18, evolved leader and recruit | 90 / 87 / 87 | 97 / 93 / 93 | 93 / 67 / 70 | 13.4 / 16.2 / 13.0 |
| Shadowfang L18, leader not evolved | 67 / 20 / 17 | 87 / 70 / 70 | 57 / 43 / 53 | 16.1 / 18.5 / 15.9 |
| Blackfathom L22, evolved leader and recruit | 77 / 80 / 73 | 97 / 97 / 93 | 70 / 87 / 70 | 16.0 / 17.8 / 15.8 |
| Gnomeregan L24, evolved leader and recruit | 90 / 70 / 90 | 100 / 90 / 90 | 93 / 57 / 73 | 10.5 / 20.7 / 15.1 |
| Rosters: worgen* Shadowfang L18, gelihast Blackfathom L22, gnomes Gnomeregan L24 | 73, 100, 83 | 100, 100, 100 | 97, 90, 80 | 12.9, 14.7, 14.0 |

| Heroic row, best leader the level allows, recruit and adventurer | Baseline | Six, old numbers | Retuned |
|---|---|---|---|
| Elwynn L8 / L10 (starter leader) | 77, 93, 47 / 80, 100, 73 | 93, 100, 90 / 93, 100, 97 | 73, 100, 60 / 93, 97, 73 |
| Westfall L12 / L14 (evolved) | 100, 100, 77 / 100, 100, 97 | 97, 100, 100 / 100, 100, 100 | 67, 77, 37 / 87, 87, 57 |
| Deadmines L16 / L18 (evolved) | 87, 100, 73 / 97, 100, 80 | 97, 97, 97 / 100, 100, 97 | 70, 57, 50 / 80, 80, 57 |
| Shadowfang L20 / L22 (evolved) | 80, 50, 87 / 80, 60, 90 | 93, 87, 93 / 87, 80, 97 | 80, 60, 73 / 83, 63, 63 |
| Blackfathom L24 / L25 (evolved) | 77, 87, 90 / 80, 83, 83 | 97, 100, 93 / 90, 100, 93 | 83, 70, 67 / 87, 83, 60 |
| Gnomeregan L25 (evolved) | 73, 70, 80 | 100, 87, 90 | 80, 43, 67 |

The sixth member alone lifted almost every row by 10 to 50 points and took 2 to 5 turns off a win (the squads without a recruit gained the most:
Kobold Westfall L4 33 to 97, Peon Deadmines L9 43 to 97). Changes, all measured on this tree:
- Base enemy HP and ATK of every enemy on a dungeon's floors: the Deadmines x1.6 / x1.7, Shadowfang Keep, Blackfathom Deeps and Gnomeregan
  x1.3 / x1.2 (Edwin VanCleef 8,464 HP and 626 ATK, Archmage Arugal 23,319 and 901, Aku'mai 26,520 and 1,330, Mekgineer Thermaplugg 31,169
  and 1,072). Elwynn and Westfall are unchanged: they were already in their bands, and the tutorial reads Elwynn's enemies (`tools/sim/tutorial.lua 200`
  plays as before). Sweeps that were not kept: all four at x1.5 / x1.35 put the evolved rows at 53 to 77 in Shadowfang and 13 to 83 in Gnomeregan;
  the Deadmines at x1.3 / x1.2 and x1.5 / x1.35 left its recruit rows at 97 to 100, x1.7 / x1.5 at 93 to 100, x1.5 / x1.8 at 87 to 97.
- Heroic multipliers: Elwynn x6.2 / x4.6 (was x5.2 / x3.8), Westfall x5.5 / x2.2 (was x4 / x1.4); the later Heroics keep theirs, since the normal
  rise carries them into the band. At 100 runs Elwynn Heroic L8 / L10 is 68, 95, 52 / 90, 99, 70 at x6.2 / x4.6; x6.4 / x4.8 gave 63, 89, 35 /
  87, 99, 63 and x6.5 / x5 gave 63, 82, 30 / 78, 98, 60, which take the Peon squad far under the band.
- Swift medals follow the pooled p25 again (`sim.lua 30 160 medals`): Elwynn 7 (was 9), Westfall 7 (10), the Deadmines 12, Shadowfang 12 (13),
  Blackfathom 14, Gnomeregan 9 (13: the Murloc squad's 9 to 10 turn wins now fill the fastest quarter there).
- Gnomeregan's small-team medal allows 4 creatures (was 3), helper included. The opt-in `smallteam` rows (each evolved squad at L24, its first two to
  four own creatures, with and without an adventurer): before the retune three bodies won 50 / 0 / 0, after it 10 / 0 / 0, and four bodies 57 / 0 / 3.
- The Proving Grounds' S rank moved to 2,015 points (see "Score ranks").

The target rows at 100 runs (Murloc / Kobold / Peon, the same seeds): the Deadmines 90 / 97 / 88, Shadowfang 91 / 71 / 78, Blackfathom
71 / 81 / 68, Gnomeregan 90 / 50 / 60, so the averages are 92, 80, 73 and 67, all inside their bands. The same rows with no helper at all
(`NOADV=1`, 30 runs, five own creatures): the Deadmines 40 / 50 / 37, Shadowfang 30 / 7 / 7, Blackfathom 3 / 43 / 7, Gnomeregan 20 / 0 / 0. The
numbers assume a helper in slot 6, so the picker has to offer one (the wandering adventurers) every time.

Outside the bands after the retune: the Murloc squad in Shadowfang and Gnomeregan (91 and 90 at 100 runs), the Kobold squad in Gnomeregan (50)
and one point over in Blackfathom (81). A flat multiplier per dungeon moves the squads together, not apart. Likely causes, not measured one by one:
the Murloc squad's two-colour x3 is easy to meet, and its helper lifts it most (Gnomeregan 20 without one, 90 with); the Kobold squad's damage is
Fire only and slow (20.7 turns a win in Gnomeregan). Without a recruit the Peon squad wins 57 in the Deadmines (a player who reaches it has one).
Heroic: the Kobold squad in Elwynn (100) and Gnomeregan (43) and the Peon squad in Westfall (37 at L12, 57 at L14) sit outside, the same squads that
sat outside before. The worgen* roster is 97 in Shadowfang, where its own five come from. Mean winning turns are inside the research's per-floor
ranges everywhere except Gnomeregan's Murloc (10.5) and Kobold (20.7) rows. Not remeasured: the opt-in `wide`, `leaders` and `evolutions` sets.

**Creature lore pass.** Four colour or family changes reach the sim: Hogger the enemy is Nature like the recruit (it was Shadow), the
Harvest Golem and Harvest Watcher are Machines (were Elemental; *Harvest Time* now gives Machine HP x1.5), the Riverpaw Mystic recruit
is Holy/Nature (was Nature/Holy) and the Leper Gnome recruit Shadow/Nature (was Nature/Shadow), each matching its enemy. Their
evolved forms follow: Holy and Shadow essence, Enhanced Holy and Enhanced Shadow. The kits stay: Healing Wave and Enhanced Nature on the
Mystic, Scrub Down's Nature orbs, the cleanse and Enhanced Nature on the Leper Gnome. Medal eligibility is unchanged, since the colour
medals check main or sub. Default table (30 runs, 160 samples) against the table before: 90 of 102 rows are byte-identical; the 12 that
moved contain Hogger (Elwynn), the golem and the Mystic (the elemental roster) or the Leper Gnome (the gnomes roster).

| Row | Win % before / after | Turns before / after | HP left before / after |
|---|---|---|---|
| murloc elwynn L1 | 100 / 100 | 11.1 / 8.9 | 80 / 89 |
| murloc elwynn L3 | 100 / 100 | 9.9 / 8.1 | 89 / 94 |
| kobold elwynn L1 | 100 / 100 | 11.1 / 13.9 | 91 / 96 |
| kobold elwynn L3 | 100 / 100 | 9.8 / 12.3 | 97 / 97 |
| peon elwynn L1 | 100 / 100 | 10.4 / 11.6 | 77 / 75 |
| peon elwynn L3 | 100 / 100 | 8.6 / 9.6 | 91 / 93 |
| elemental westfall L6 | 100 / 100 | 15.5 / 17.7 | 84 / 85 |
| elemental deadmines L12 | 100 / 100 | 17.9 / 18.1 | 94 / 90 |
| gnomes blackfathom L22 | 57 / 83 | 14.0 / 14.7 | 73 / 63 |
| gnomes blackfathom L24 | 73 / 77 | 14.2 / 14.7 | 64 / 66 |
| gnomes gnomeregan L24 | 87 / 83 | 13.1 / 13.6 | 69 / 67 |
| gnomes gnomeregan L25 | 90 / 83 | 13.1 / 13.5 | 71 / 69 |

The elemental roster keeps the golem: it still wins every run, so there was no need to swap in the Tidewall Elemental.
A Nature Hogger takes double damage from Frost and half from Fire, and Holy no longer doubles on him. Every starter still clears
normal Elwynn every time; the Murloc squad is about 2 turns faster and the Kobold squad about 3 turns slower, which is the colour wheel
at work, so the Kobold squad is left alone. The Elwynn Swift medal stays at 9 turns: the pooled p25 of the medals run (40 runs) is 9
before and after (p50 11 to 12). Heroic Elwynn with the helper (`elwynn heroic`, 40 runs; win % at L8 / L10): Murloc 63 / 83 to
78 / 80, Kobold 98 / 100 to 95 / 100, Peon 73 / 88 to 48 / 73. At 100 runs the Peon row is 64 / 85 before and 45 / 73 after, under the
60 to 80% Heroic band at L8. No small change brought it back, so the Peon squad is unchanged too (100 runs, L8 / L10): a Frost sub on
the Forsaken Gravedigger 43 / 74, that plus Enhanced Frost Orbs 48 / 75; Enhanced Attack on the Human Peasant changed nothing at
40 runs (48 / 75). Its Elwynn helper, the Fire Kobold Miner, now does half damage to Hogger. The tutorial floor (`tools/sim/tutorial.lua`)
does not meet Hogger and is unchanged.

The opt-in `evolutions` set (30 runs) moves on the four rosters with the Riverpaw Mystic or the Leper Gnome; the other seven rows are
byte-identical. Win % before / after, mean winning turns before / after: Elder Wolf 100 / 100, 11.9 / 11.9; Winter Wolf 100 / 100,
17.8 / 17.1; Hogger the Dread 80 / 97, 23.3 / 23.0; Overlord Thermaplugg 97 / 97, 12.3 / 12.9. (The "before" here is the tree just
before this pass; the #51 table further down is older.)

Awakening unlocks (#54) leave the default table unchanged (a sim team is fully unlocked unless `AWOKEN` says otherwise); the arrival model and
its numbers are in "Unlocking awakenings (#54)".

Core integration corrections (#52), measured against 59a15c1 with 30 seeds and 160 path samples
per configuration: 85 of the 102 default rows remain byte-identical. The 17 changed rows are all
Blackfathom, where floods now tick on floor-clearing moves. No enemy or leader numbers changed.
The changed win rates below are percentages; the other changed rows differ only in turns, HP
or defeat-floor distribution. Plus purchases and Candle draws do not occur in the default sim.

| Blackfathom row | Before | After |
|---|---|---|
| Kobold + helper L22 | 27 | 33 |
| Evolved Peon + helper L22 | 70 | 73 |
| Evolved Peon + helper L24 | 73 | 77 |
| Gelihast with Water Elemental helper L22 | 80 | 83 |
| Gelihast with Water Elemental helper L24 | 80 | 83 |
| Gnome roster L22 | 80 | 77 |
**Leader-granted 7 x 6 (#48).** A bigger board is worth a lot by itself (the research sim, `docs/research/board_sizes.md`, measured +19.5 win points over
102 configurations), so the leaders that grant it carry weaker multipliers. `bash scripts/lua.sh tools/sim/sim.lua 100 160 wide` (opt-in, the default
rows are untouched) plays the Peon Work Crew with each leader in front of the Peasant, Tinker and Gravedigger at Westfall level 6 and Deadmines level 12 (the plain Peon crew
wins 57% and 63% there). Three runs of the same team: on 7 x 6 with the leader as shipped, on 6 x 5 with the same multipliers (`WIDE=off`), and on 6 x 5 with a plain
x1.5 ATK leader for the creature's attribute (`WIDE=control`, what a typical contract leader gives). 100 runs each, win %, Westfall L6 / Deadmines L12:

| Leader | 7 x 6 as shipped | 6 x 5, same multipliers | 6 x 5, plain x1.5 leader |
|---|---|---|---|
| Wide Survey (Gnome Surveyor; the whole team ATK x0.85) | 5 / 28 | 1 / 3 | 8 / 27 |
| Open Cavern (Kobold Trailblazer; Fire members ATK x0.9, HP x0.75) | 14 / 44 | 1 / 12 | 18 / 43 |

The board alone is worth +4, +25, +13 and +32 points on these four rows (+18.5 on average, in line with the research), and the shipped multipliers land within 4 points of a
plain x1.5 leader on all four rows (-3, +1, -4, +1), so a 7 x 6 team is no stronger than an ordinary contract leader's. The numbers were found by moving the ATK
multiplier (`WIDE_STAT="wide_survey=atk:0.9,open_cavern=atk:0.9/hp:0.75"`): each 0.1 of team ATK is worth about 6 win points on these rows, and the board about
18, so x1.0 was still +8 over the control and x0.85 matches it. The default sim is byte-identical (a team with neither leader never reaches the new code).

A normal floor takes 1 to 3 turns and a boss 4 to 7, so a full dungeon is 12 to 20 turns, about 5 to 8 minutes. A level-appropriate team
with a sensible leader and helper should win Heroic runs roughly 60 to 80% of the time. (Before #62. The current targets are the PAD-based ones in
"Team of six and the PAD-based retune" above: Heroic 50 to 70 at the recommended level, normal floors 1 to 2 turns, bosses 3 to 6.) These are measured by the balance sim
(`bash scripts/lua.sh tools/sim/sim.lua [runs] [samples] [filter]`, same seeds every run), not by the unit tests; `tests/balance_test.lua` only
checks the leader multiplier cap. Figures last measured with the sim (Revision 4 and 5; rerun before relying on them): Heroic pooled win rates at the
recommended levels about 70% Elwynn, 75% Westfall and 64% Deadmines; Shadowfang at level 18 about 82 to 94% for an evolved leader plus helper
and 26 to 66% unevolved. Revision 6 (30 runs, 160 samples): the worgen roster wins 57% at 18 and 77% at 20 with Wolf Master Nandos, 83% and 90%
with Packleader Nandos. Blackfathom and Gnomeregan (Revision 7.1, 100 runs, 160 samples): at the recommended level the evolved starter leaders
with a helper win 63 to 76% in Blackfathom (level 22) and 73 to 87% in Gnomeregan (level 24) in 13 to 18 turns, while unevolved leaders win 3 to 24%.
Gelihast leading the same Murlocs and Water Elemental wins 72% in Blackfathom and 85% in Gnomeregan, level with the Tidecaller. With the Tidecaller as his
helper both leaders count every member, the pair reaches the x8 cap and wins 98 to 100% in 9 to 12 turns: the strongest team in the game.
Thermaplugg's gnomes and machines win 62 to 66% in Blackfathom and 73 to 80% in Gnomeregan. Heroic at levels 24 and 25: Blackfathom 67 to 81%,
Gnomeregan 68 to 77% (evolved leaders with a helper).

Revision 7.1 (the sim's outliers) and what caused them:
- **Peon squad in Heroic (35 to 41% in Blackfathom, 29% in Gnomeregan).** Mostly the helper. The sim lent the Peon squad the Black Whelp, whose x2 needs one
  5-orb match, while Work Complete! wants matches of many colours. The Twilight Acolyte (Dark Devotion: Shadow and Holy ATK x1.5, two of the squad's
  colours) is worth 20 points or more. The sim now lends it in Heroic Blackfathom and in Gnomeregan, normal and Heroic (a Blackfathom recruit). The
  Tide Rises changed nothing for the squad (38% with the modifier off). In Gnomeregan the whole modifier cost was the Blight: 48% with it off against 23%,
  and the shorter fuse changed nothing for this squad. Fallout's Blight weight is 0.04 (was 0.15). The Heroic multipliers of both dungeons came down because a x1.1 / x1.05 bump alone
  cost the Kobold and Murloc squads 10 to 20 points: Blackfathom x1.05 / x1, Gnomeregan x1 / x1 (the modifier is the Heroic there).
- **Murloc squad in normal Gnomeregan (93%).** Not an attribute mix: recolouring any single enemy, or all the Nature ones, moved it by at most 2 points.
  The squad's x3 two-colour condition is easy to meet and it rarely loses a floor before Thermaplugg.
  The fix is the final boss: 18,500 HP and 850 ATK (was 15,750 and 770), now more HP than Aku'mai. The ATK stays at 850 or less because the scripted
  Gnomeregan scenario in `tools/qa` cannot win against the bomb frenzy at 900. Murlocs now win 85 to 89% (87% at level 24, still a point or two over the target).
- **Worgen roster in normal Blackfathom (41 to 43%): left as it is.** The roster is the Shadowfang recruits, so its numbers are frozen by the Shadowfang
  rows, and no Blackfathom change moves it without moving the others past the target first. A Frost-neutral dungeon (every Frost enemy recoloured Shadow)
  gets it to 56 to 58%. Taking 10% off the HP and ATK of the three bosses (60 runs) gets it to 57% while the Murlocs and Kobolds go to 87%. Easing Ghamoo-ra and Lady Sarevess gets
  49%, and adding Gelihast 53% with the Kobolds at 89%. Without Rising Water it wins 52%, and the other squads gain as much. The roster has no Fire, its leader is Nature in a Frost dungeon and two of its
  five members are not Worgen, so Lord of the Pack skips them. Swapping the Gravedigger for a Black Whelp, or the Moonwalker helper for one, made it worse (34 to 35%).

Awakenings (#5), measured on the merged tree (feat/pad-parity at af8383b plus awakenings; 30 runs, 160 samples, same seeds; "100 runs" marks rows rerun
at 100). "Before" is af8383b: every mechanic of that tree, no awakenings, the old enemy numbers. Awakenings added 15 to 20 points to the later dungeons and
took 1 to 2 turns off a run, so enemy numbers came up. The orb, combo, time and Skill Boost numbers are the ones the design asks for; halving the open ones
(5+ orb bonus, Heal, the stat awakenings) moved no row past the sim's noise. Changes:
- Base enemy HP x1.2 in Westfall, HP x1.15 / ATK x1.05 in the Deadmines, x1.25 / x1.05 in Shadowfang Keep, x1.2 / x1.05 in Blackfathom Deeps, x1.3 / x1.05
  in Gnomeregan (Arugal 17,938 HP and 751 ATK, Aku'mai 20,400 and 1,108, Thermaplugg 23,976 and 893). Elwynn's enemies are unchanged (the tutorial reads them).
  Shadowfang stops at x1.25: at x1.4 the scripted `shadowfang` scenario (the Kobold squad, about 80% in the sim) lost its run.
- Heroic multipliers: Elwynn x5.2 / x3.8 (was x4.5 / x3.5), Westfall x4 / x1.4 (x4 / x1.35), the Deadmines x2.35 / x1.8 (x2.5 / x1.9; the hazards pass later added 0.15 ATK, so x1.95 today), Shadowfang x1.1 / x1.1
  (x1.25 / x1.15), Blackfathom x1 / x1 (x1.05 / x1). The later Heroics took the normal HP rise on top of the mechanics added since (cave-in, team effects,
  locked and Poison orbs), which cost the Peon* squad 13 to 24 points before these came down.
- Targeted awakening trims for the three rows that rose above 85%: the Shadowfang Moonwalker lost Extend Time, Packleader Nandos has a second Enhanced HP in
  place of Enhanced Combos, the Peon Foreman lost Extend Time, Electrocutioner 6000 lost one Enhanced Nature Orbs.

| Row | Before (af8383b) | After |
|---|---|---|
| Westfall L7, starter squads (Murloc / Kobold / Peon) | 97 / 73 / 60 (12.2 / 14.9 / 11.4) | 83 / 90 / 80 (11.5 / 15.2 / 11.9) |
| Deadmines L12, starter squads | 60 / 100 / 63 (17.1 / 19.2 / 16.5) | 77 / 100 / 77 (16.7 / 18.9 / 16.7) |
| Deadmines L12 with a helper | 100 / 100 / 93 | 100 / 100 / 97 |
| Shadowfang L18, evolved leader + helper | 100 / 83 / 87 (14.7 / 16.0 / 12.4) | 90 / 87 / 87 (13.4 / 16.0 / 13.2) |
| Shadowfang L18, worgen* roster | 83 (13.6) | 73 (14.0); 100 runs: 89 |
| Blackfathom L22, evolved leader + helper | 77 / 77 / 67 (18.1 / 16.2 / 15.2) | 77 / 80 / 70 (15.7 / 16.0 / 15.1) |
| Blackfathom L22, worgen* / gelihast / gnomes | 43 / 93 / 70 | 70 / 100 / 80; 100 runs (worgen*): 65 |
| Gnomeregan L24, evolved leader + helper | 90 / 70 / 80 (13.5 / 17.5 / 12.5) | 90 / 70 / 90 (13.2 / 19.3 / 14.1); 100 runs (Peon*): 78 |
| Gnomeregan L24, worgen* / gelihast / gnomes | 70 / 100 / 73 | 77 / 100 / 93; 100 runs (gnomes): 88 |
| Heroic Elwynn L8 with a helper | 50 / 100 / 53 | 60 / 100 / 67 |
| Heroic Westfall L12 with a helper (starter / evolved leader) | 53, 80, 20 / 97, 100, 87 | 63, 77, 10 / 100, 100, 80 |
| Heroic Deadmines L16 with a helper (starter / evolved) | 37, 67, 30 / 63, 100, 60 | 63, 77, 23 / 73, 100, 73 |
| Heroic Shadowfang L20, evolved leader + helper | 73 / 57 / 83 | 87 / 63 / 83 |
| Heroic Blackfathom L24, evolved leader + helper | 73 / 67 / 80 | 77 / 83 / 83 |
| Heroic Gnomeregan L25, evolved leader + helper | 77 / 73 / 77 | 60 / 70 / 60 |

What is still outside 60 to 85%, and why:
- Outside before too, on the same side: the Kobold squad in normal Deadmines (100), the helper rows of normal Westfall and Deadmines (87 to 100), evolved
  leaders in Heroic Westfall (100), the Kobold* squad in Heroic Deadmines (100), unevolved leaders in the hard dungeons and their Heroics (0 to 63),
  Gelihast with the Tidecaller (100), Murloc* in normal Shadowfang (90; was 100).
- The three rows that rose: worgen* in Shadowfang is 89 at 100 runs (96 before the trims); more worgen trims (Packleader's Enhanced Attack for Enhanced
  Recovery) left it at 88 and took worgen* in Blackfathom to 62. The gnomes in Gnomeregan are 88 at 100 runs; dropping Thermaplugg's Extend Time moved
  them only to 87 to 90 and took the gnomes in Blackfathom from 80 to 57, so it is not done. Peon* in Gnomeregan is back in the band (78 at 100 runs).
- Heroic Gnomeregan is 60 / 70 / 60 against 77 / 73 / 77: its multiplier is already x1 / x1, and a Heroic is never softer than normal
  (`tests/revision4_test.lua`). Undoing part of the normal Gnomeregan HP rise would pull these up and push the gnomes and Peon* rows back over 85.
- Mean turns of a win stay inside 12 to 20 for every evolved row of the hard dungeons and every Deadmines row; Westfall's Murloc and Peon squads win in
  11.5 to 12 turns. The worgen roster in Blackfathom, left at 43% in Revision 7.1, is 65 to 70% now.

Swift medals follow the pooled p25 of bot turns at the recommended level, re-measured on this tree: Elwynn 9 (was 10), Westfall 10, the Deadmines 12 (13),
Shadowfang 13 (14), Blackfathom 14 (15), Gnomeregan 13 (12). The tutorial floor (`tools/sim/tutorial.lua 200`) plays as before: it never clears before
move 3, and the right-hand enemy always hits on move 2.

**Balance pass on the combined tree** (feat/pad-parity at 32b988b: awakenings, every Heroic hazard of #20 to #25, the #52 core rules; 30 runs, 160 samples, same
seeds; "100 runs" marks rows rerun at 100). Normal mode matches the awakenings tables above except Blackfathom (the #52 flood rule moved a few rows by one or two
runs) and the gnomes roster. Two changes, both measured on this tree:
- Mekgineer Thermaplugg lost Extend Time (Enhanced Fire Orbs, Enhanced Nature Orbs, Enhanced Combos). At 100 runs the gnomes go from 88 to 82 in Gnomeregan
  and from 75 to 70 in Blackfathom. (An earlier 30-run reading of 57 in Blackfathom was noise.)
- Heroic Gnomeregan's Fallout drops Blight at 0.02 (was 0.04). Its multiplier is x1 / x1 and cannot go lower (a Heroic is never softer than its normal mode,
  `tests/revision4_test.lua`), and its evolved leaders were at 60 / 70 / 60 after the normal Gnomeregan HP rise. Now 73 / 70 / 80.

| Heroic row, evolved leader + helper (Murloc / Kobold / Peon) | Start of the pass | After |
|---|---|---|
| Westfall L12 / L14 | 100 / 100 / 77; 100 / 100 / 97 | unchanged |
| Deadmines L16 / L18 | 87 / 100 / 73; 97 / 100 / 80 | unchanged |
| Shadowfang L20 / L22 | 87 / 53 / 83; 83 / 60 / 90 | unchanged |
| Blackfathom L24 / L25 | 73 / 87 / 90; 77 / 83 / 83 | 77 / 87 / 90; 80 / 83 / 83 |
| Gnomeregan L25 | 60 / 70 / 60 | 73 / 70 / 80 |

Tried and not kept (measured on this tree):
- Heroic Westfall x4.5 / x1.6: Peon* fell from 77 to 33 at L12 while the evolved Murloc and Kobold rows stayed at 100. The squads are too far apart there for a
  multiplier to fix, so Westfall stays x4 / x1.4. Heroic Deadmines x2.5 / x2.05: evolved Murloc moved from 87 to 97 down to 87 to 90 only, Kobold* stayed 100,
  and the starter rows lost 7 to 27 points. Heroic Blackfathom x1.05: evolved Murloc fell to 53 to 67.
- Shadowfang enemy ATK +10% (100 runs): worgen* 89 to 88, Kobold* 81 to 68.
- The Tormented Spirit without Extend Time (100 runs): worgen* in Shadowfang 87, worgen* in Blackfathom 65 to 56.

Open for a decision: **worgen* in normal Shadowfang stays at 89 (100 runs), over the 85% target.** Every lever measured either leaves it near 88 or costs
another row: Packleader Nandos with Enhanced Recovery for Enhanced Attack (88, and worgen* in Blackfathom 62), the Spirit trim above (87, Blackfathom 56),
Shadowfang ATK +10% (88, Kobold* 68), Shadowfang HP x1.4 (the scripted `shadowfang` scenario loses its run). The worgen roster is the same five creatures in
three dungeons: it is strong in Shadowfang, where it was recruited, and weak in Blackfathom (65 to 70, was 43). Options: accept 89; or trim the roster
(Moonwalker, Darksoul, Spirit) and accept worgen* in Blackfathom near 56 to 62; or give the roster a Blackfathom-only lift (a recruit that suits it there)
and then trim. The Peon* squad in Gnomeregan (78 at 100 runs) and the gnomes (82) are inside the band now.

Still outside 60 to 85% after this pass, all outside before awakenings too: evolved Murloc and Kobold in Heroic Westfall (100) and Kobold* in Heroic Deadmines
(100), evolved Murloc in Heroic Deadmines L18 (97), Kobold* in Heroic Shadowfang (53 to 60), Peon* in Heroic Blackfathom L24 (90), the starter (unevolved)
rows of every Heroic, the normal Kobold Deadmines and helper rows (100), Gelihast with the Tidecaller (100). Swift p25 on this tree matches every threshold
(Elwynn 9, Westfall 10, Deadmines 12, Shadowfang 13, Blackfathom 14, Gnomeregan 13).

**Cave-in (Deadmines Heroic, Revision 8).** Only the Overseer's Heroic pattern changed, so only Heroic Deadmines squads that meet an Overseer on
floors 2 and 4 move. The sim (`sim.lua 30 160 "deadmines heroic"`, same seeds, before and after) changed 2 of 12 rows, each by one run of 30:
kobold+helper L16 67% to 70% (the fastest 25% of wins 15 to 19 turns), kobold+helper L18 83% to 80% (mean winning turns 21.3 to 21.0). No retune.
The normal sim (`sim.lua 30`) is byte-identical before and after.


### Evolution identity tuning (#51)

The opt-in `evolutions` simulator set uses the same 30 seeds, 160 path samples per turn
and fixed five-member rosters before and after tuning. Branches lead Heroic Westfall at
level 12; Hogger and Rhahk'Zor lead Shadowfang at 18, VanCleef and Gelihast lead Blackfathom
at 22, and Thermaplugg leads Gnomeregan at 24. These measure the whole team and the bot's
existing skill policy, not an isolated leader multiplier or optimal human play.

| Form | Win % before / after | Mean winning turns before / after |
|---|---:|---:|
| Elder Wolf | 100 / 100 | 15.7 / 13.0 |
| Winter Wolf | 100 / 100 | 14.0 / 18.2 |
| Deep Miner | 97 / 100 | 17.1 / 19.8 |
| Ember Miner | 97 / 97 | 16.7 / 15.0 |
| Surging Elemental | 90 / 93 | 13.6 / 12.8 |
| Rime Elemental | 90 / 90 | 14.1 / 17.0 |
| Hogger the Dread | 70 / 87 | 27.5 / 24.9 |
| Master VanCleef | 37 / 40 | 22.1 / 21.0 |
| Rhahk'Zor the Huge | 47 / 57 | 22.2 / 21.6 |
| Warlord Gelihast | 83 / 90 | 16.6 / 15.4 |
| Overlord Thermaplugg | 90 / 90 | 12.9 / 12.8 |

The attack branches trade safety for faster clears. Deep Miner's mean HP left rises from
51% to 71%, while Ember Miner's falls from 57% to 37%. The bot waits until below 55% HP
to use any active containing healing, so it holds Deep Seam's orb creation as well as its
heal. It also holds mixed shield/conversion and delay/column skills until all of its existing
gates are met. The table should not be read as the fastest possible use of those skills.
No enemy tuning, default simulator rosters or stacked ATK cap changed.

## Board mechanics (Blackfathom Deeps and Gnomeregan)

Each of the last two dungeons brings a **board** mechanic, something that changes where and how you drag rather than a new number on an enemy.
A Shadowfang victory opens Blackfathom Deeps, and a Blackfathom victory opens Gnomeregan.

**Rising Water (cell effect).** An enemy action floods cells, either whole rows from the bottom or a number of random dry cells, for N moves.
Orbs on a flooded cell still move and swap normally, but they never count toward a match while they sit there, and they break a line. The water
stays put and the orbs move through it. The flood shows on its cells with a turn count and recedes on its own; the intent says what floods and for
how long. Answers: build lines higher up, or drain it (the Blackfathom Sea Witch's Ebb Tide, Lady Sarevess's Frost Volley).

**Volatile Bombs (orb with state).** An enemy action turns N random orbs into bombs with a fuse. A bomb is its own orb type: three or more bombs in
a line clear like any match and are defused, so they deal nothing. Each fuse ticks down once per move, and a bomb that reaches 0 explodes for its
stored damage (ATK x mult when thrown, through the team's shield and damage reduction) and leaves a Blight orb. Fuses travel with their orb through
swaps, gravity and the drag, and the number is drawn on the orb. Answers: match bombs in a line, defuse them (the Mechano-Tank's Defusal Kit, the
Crowd Pummeler's Pummel), and clear the Blight they leave (a Purification Draught, the Leper Gnome's Scrub Down).

**Blackfathom Deeps** (recommended level 22, 6 floors): naga, the Twilight's Hammer and the murlocs of a drowned temple. The Tide Priestess (floor 3)
floods the bottom row and the Twilight Aquamancer (floor 5) six random cells before Aku'mai leans on the water: his opening flood covers the bottom
row, and below half HP he floods two rows. Twilight Lord Kelris's Sleep binds two members at once. Restricted medal: no Frost creatures. Heroic:
The Tide Rises.

**Gnomeregan** (recommended level 24, 6 floors): leper gnomes, irradiated troggs and Thermaplugg's machines. Dark Iron Agents (floors 3 and 5) throw
three bombs on a 3-turn fuse; Thermaplugg throws three on a 4-turn fuse, and below half HP five on a 3-turn fuse. Viscous Fallout spills Blight and
poison. Restricted medal: bring at most 4 creatures (3 before the team of six, #62). Heroic: Fallout.

## Cave-in (Deadmines Heroic)

A Heroic-only board move: the Defias Overseer's **Cave-in** (`cave_in`, an enemy `flood` with `area = "cavein"`). Heroic runs add it to the
Overseer's pattern (`heroicPattern`, swapped in at spawn by Run.floorEnemies). Normal Deadmines runs keep the Overseer's `{ slash, rally }`.

A 5x4 area cannot be centred on the 6x5 board, so the dry 5x4 sits flush bottom-right (cols 2 to 6, rows 2 to 5) and the rubble covers the
top row and the left column:

```
   c:  1 2 3 4 5 6
   r1  X X X X X X      X = buried (under water), . = dry
   r2  X . . . . .
   r3  X . . . . .
   r4  X . . . . .
   r5  X . . . . .
```

That is ten cells on 6x5 (cols + rows - 1 in general, so 12 on a 7x6 board). `Board.caveInCells` returns them with no RNG, so the action draws nothing.
The cells use the Rising Water cell effect (`Board.flood`): matching, gravity, drain and the water overlay all work as described above, and
each cell's count says how many moves it has left. The intent reads "buries the top row and left column, 2 turns" (short form: "top and left, 2 turns").
Two turns is the default; the Heroic tide modifier would lengthen it like any flood, but no Deadmines modifier does.

The rubble is drawn with the water overlay. A `kind = "rubble"` cell effect would need changes to the save string, the map repair and the paint code,
so it waits for a later pass. Answers: match on the dry 5x4, or drain the water with a drain active.

## Creature Book (#36)

The Book nav button opens a grid of every creature in the roster with what the player knows about each one.

- **States.** *Owned*: the creature, or the form it evolved into, is in the collection (so a Tidehunter stays owned after it becomes a
  Tidecaller, and the Tidecaller counts too). *Seen*: `profile.seen[key]` is set. *Unknown*: everything else; the card is a dark tile with
  "???", and neither the card, its tooltip nor the detail panel shows the creature's name, colours, stars or art.
- **What marks a creature seen** (all inside core commits, `Profile.markSeen`): recruiting it (starter squad, drop, contract), meeting it as an
  enemy (every enemy of a spawned floor marks the creature it drops and, when the enemy shares a creature's key such as Lady Sarevess or the
  Crowd Pummeler, itself), and knowing a creature marks every form it evolves into (its tooltip names the next form anyway). A drop lost to
  a defeat was still seen. A save from before the book gets the field rebuilt on load: every owned creature, and every creature that can
  appear in a dungeon with at least one clear.
- **What each state shows.** Seen: name, colours, family, stars, where it appears (only dungeons the profile has opened; an evolved form with
  no floor of its own says what it evolves from). Owned: that plus stats at level 1 and at the level cap, the active and leader skills, the
  evolution requirement or origin, flavor text, and what the player holds ("In your collection: Lv 12, skill 1", or "as Kobold
  Candlekeeper (Lv 14)"). Awakenings get a line of their own in the panel once they exist.
- **Grouping and counts.** All (one list: the starter squads in squad order, each evolution right after its base, then the dungeons in order),
  By family (a creature's first family), By dungeon (the starter squads and their evolutions first, then each dungeon's creatures: those its
  enemies drop and those standing on its floors, plus the evolutions of creatures with no floor anywhere). A creature that drops in two
  dungeons is in both groups, so the dungeon counts do not add up to the total. Every group and the header show "owned / total owned, seen".
  The retired Mine Skeleton is listed (and counted) only while owned, in a Retired group.
- **Where it drops.** The chance shown is the player's current one, pity included (`Describe.dungeonDrops`); a boss reads "100% first
  clear" until the dungeon's first clear, then its repeat chance. The full list (enemies, floors) is the places line's tooltip.
## Board hazards (Heroic: locked orbs and Poison orbs)

Two more things an enemy does to the board. Both reach play through a Heroic spec's `hazards` map, which puts extra actions at the front of one enemy's
pattern in the Heroic version only: the Heroic Defias Watchman (Westfall) opens with Poison Flask, and the Heroic Commander Springvale (Shadowfang
Keep) opens with Chains of Justice. A normal run never sees either, and its RNG stream and sim rows are unchanged.

**Locked orbs (an orb modifier, `board.mods[i].lock`).** A locked orb cannot be picked up, and the held orb cannot move through it: the drag stops at the
lock the way it stops at the board edge (a blocked diagonal slides along the free side). The orb still matches when other orbs or gravity line it up, and
matching it removes the lock. The lock rides with its orb through swaps and falls and survives a colour change; a reroll drops every lock. There is no
timer: a lock lasts until the orb is matched or an Unlock removes it. At most 12 orbs are locked at once (a cast locks as many as still fit, lowest cell
first), which is what guarantees a legal swap always exists. Enemy action `lock{n | of}`: N random unlocked orbs, or every orb of one colour. Answers: match
them, the `unlock` active effect (Spectral Wail) and the Purification Draught, which now also unlocks. In Core a path that starts on a locked orb or enters a
locked cell is rejected by `Game.submitMove` with the reason `"locked"` (no turn, no RNG); the board view never produces one. A locked orb shows a steel ring and
a padlock on its lower right, and the first lock shows a one-time hint.

**Poison orbs (an orb type, `poison`).** Matching Poison counts as a combo (it raises the combo count and multiplier, like Blight and bombs) but never as an
attribute or toward a big match. It costs the team 4% of max HP per orb matched (at least 1), after the move's attacks and heal and before the statuses tick. It is
not an enemy hit, so the team shield and leader damage reduction do not apply, and like the poison status it never takes the team below 1 HP. It is its own event
(`poisonOrbs`), so the poison status counters and the poison defeat cause never include it. Poison never falls from the sky (it is not in `Board.SKY_TYPES`);
only the enemy action `poisonOrbs{n}` makes it, at most 8 on the board at once. Answers: leave them be, or any cleanse (Purification Draught, Scrub Down, Spectral
Wail) turns Blight **and** Poison into Heal; with no Poison on the board a cleanse does exactly what it did before. The orb is a dark gem with a neon green drop.

Heroic effect (sim, 60 runs, 160 samples, the hazard opens the enemy's cycle; noise at 60 runs is about 5 points): Westfall Heroic at levels 12 and 14 moves
by 8 points or less (kobold+helper level 12: 85% to 77%; every other row within 3), and Shadowfang Heroic at level 20 by 7 or less (kobold*+helper 60% to 53%, the
rest within 5). The normal-mode sim rows are byte-identical. No Heroic multiplier was retuned.
## Score ranks (The Proving Grounds, Revision 9, #38)

The Proving Grounds is a training yard, opened by a Shadowfang victory (`openedBy`), with five floors of Shadowfang enemies and no new models or moves.
Every victory is scored from the run's own numbers and given a rank, S, A, B or C. A loss is not scored.

| Part | Points | Cap |
|---|---|---|
| Speed | 40 per turn under 24 turns (24 turns or more: 0) | 960 at 0 turns |
| Combos | 80 per combo in the best move | 640 at 8 combos |
| Damage | 1 per 100 damage dealt | 400 |
| HP left | 400 x HP / max HP at the end | 400 |

Ranks: S from 2,015 points (1,975 until #62), A from 1,820, B from 1,650, C for any other win. The thresholds are measured (balance pass on the combined tree): the sim's
`ranked` mode (`sim.lua 30 160 ranked`) plays the Proving Grounds with the teams a player has when it opens, each starter squad with its Shadowfang
helper (plain and evolved) and the worgen* roster, at levels 19 to 22: 28 teams x 30 runs, every one a win. Their scores: p10 1,611, p25 1,705, p50 1,818,
p75 1,910, p85 1,949, p90 1,988, best 2,200. S is the top 13% of those wins, A the top half, B the top 85%, C any win. The bot plans every move with
160 tries, so a player's scores will run lower: S is a stretch goal on purpose. The four point rules above are still set by hand, and a playtest should
confirm the thresholds. The team-of-six retune (#62) made Shadowfang's enemies stronger and the team bigger: the same
`ranked` run (28 teams, each with an adventurer in slot 6) scores p10 1,596, p25 1,728, p50 1,840, p75 1,920, p85 2,000, p90 2,040,
best 2,200, so S moved to 2,015 to stay the top 13%; A (55% of wins) and B (87%) moved by less than the sim's noise and stay.
Rewards: S 600 gold, A 300, B 150, C 75. Each rank pays its gold once per profile,
the first run that earns it (so the first win pays C, a later B pays 150, and a repeat rank pays nothing). The result shows the score as it counts up, the rank
landing, the four parts and the rank reward. The card shows the best rank and score, and the Next line points at the next rank once a scored win is in.
The personal best is `profile.ranked`; `Ranked.share` is the read a guild-sharing feature will use (#39). The rank's premium currency is a recorded hook, not granted.

## Board hazards 2 (Heroic: dimmed, hidden, cloud, tape, spinner and forced-start)

Six more things an enemy does to the board, all reached through a Heroic spec's `hazards` map like locks and Poison (normal runs never see them, and their sim rows
are unchanged). Each one is about information or reach, not damage.

**Dimmed orbs (#24, the orb modifier `unmatchable`, value = moves left).** A dimmed orb cannot be part of a match: `Board.findCombos` leaves it out, so it
breaks a line exactly like an orb under water (`FFF` with a dimmed middle is no match, `FFFF` with a dimmed end is a match of three). It still moves, swaps
and falls, keeps its other modifiers (a lock, say) and its colour, and its count rides with it. The number drops after every move and the dimming ends at 0
(a cast with `turns = n` blocks exactly the next n moves, like a flood); a reroll drops it. Enemy action `dim{n, turns}`: N random orbs, any type.
Heroic: the Tormented Spirit (Shadowfang) opens with Numbing Chill, four orbs for two moves. The orb is drawn darkened with its count at the foot.

**Clouds (#21, a cell effect, `board.cloud[cell] = moves left`).** An enemy covers a w x h patch of the board (placed at random, cut down to the board if it does not fit) with cloud for N
moves. Like the cover on a hidden orb it is presentation only: the orbs under a cloud still move, swap, fall and match, and the rules are exactly the same with or without it. The cloud
belongs to the cells, not the orbs, so an orb dragged out of the patch is readable again and one dragged in is covered. A cloud tile is drawn over the orbs (and the water) and under tape,
spinners, the start ring and the held orb: the orb in your hand is always drawn, as in the genre. Clouds hide the colours from the hints that would name them (Blight, bomb, Poison) and
from the live combo count; the cloud hint names no colour. One number, in the patch's first cell, counts the moves left. Enemy action `clouds{w, h, turns}`. Heroic: the Dust Devil (Westfall)
opens by kicking up a 3x2 cloud for two moves.

**Hidden orbs (#20, the orb modifier `hidden`, value = moves left).** An enemy covers a few random orbs. The cover is presentation only: the core, the sim and every rule know
the colour, a covered orb moves, swaps, falls and matches like any other, and a match (or a reroll) takes the cover with the orb. The board view draws the cover (`hidden.tga`, a
dark gem with a question mark) in place of the orb's own art, so the colour never shows: not in the sprite, its glow, the ghost that marks a held orb's slot, the strong/weak arrows
over the enemies when you pick it up, or the fuse of a covered bomb. The one-time hints that say "there is a bomb / Poison / Blight here" skip covered orbs, the hide hint names no
colour, and the live combo count for combo shields leaves covered orbs out (so it can only undercount). A covered orb shows what it was as it pops when matched, and when the cover
comes off (after the number of moves it was cast with, ticking once per move). Enemy action `hide{n, turns}`. Heroic: Edwin VanCleef (Deadmines) opens with Smokescreen, five orbs for two
moves. The sim and QA bots see the colours (they read the core), which is a deliberate simplification.

**Tape (#22, a cell effect, `board.tape[cell] = moves left`).** An enemy tapes one or two columns (or rows) for N moves. A taped cell is a wall exactly like a
locked orb: nothing there can be picked up and the held orb cannot enter it (the same wall predicate, `Board.isWall`: the drag stops at the tape, a diagonal slides along
the free side, and `Game.submitMove` rejects a path that touches it with the reason `"taped"`, no turn, no RNG). The tape belongs to the cell: its orbs still match, still
fall, and swap away when something else moves them, and the tape stays put. It counts down once per move and peels off at 0 (a cast with `turns = n` covers exactly the next
n moves); a reroll leaves it. At most two lines are taped at once, and a cast never leaves the board without a legal swap (neither does locking, when tape is on the board).
Enemy action `tape{axis, n, turns}` (random lines). Heroic: the Goblin Engineer (Deadmines) opens with Duct Tape, one column for two moves. Drawn as two crossed strips with
the count in the corner.

**Spinners (#23, a cell effect, `board.spin[cell] = moves left`).** An enemy puts spinners on a few random cells for N moves. While a spinner is on a cell, the orb there advances
one type after **every swap of the move**, so the final type depends only on the board and the path (path length, not time): the same move on the same saved board always gives the same
result, and a `/reload` replays it identically. The cycle is the five attributes and Heal in `Board.ORBS` order: **Fire, Frost, Nature, Holy, Shadow, Heal, then Fire again**. Blight,
bombs and Poison are not in the cycle and stay as they are. The orb keeps its modifiers and its place; the spinner stays on its cell and ticks down once per move (a cast with
`turns = n` covers exactly the next n moves). `Board.applyPath` does the spin after each swap, so the sim, the tutorial calibration and every bot see it; the board view applies the
same rule at each swap of the drag, so the orb flips on screen while you hold it (the held orb too, if you drag it across a spinner), and the committed board is the one on screen.
Enemy action `spinners{n, turns}`. Heroic: the Twilight Aquamancer (Blackfathom) opens with Whirlpool, four cells for three moves. A ring of three arrows marks a spinner, with the count.

**Heroic effect of the second wave** (sim, 40 runs, 160 samples, hazards at the front of the enemy's cycle; the bots read the core, so covers and clouds cost them nothing and any change
comes from the action each hazard displaces). Westfall (levels 12 and 14), Elwynn (8 and 10), Shadowfang (20 and 22) and Blackfathom (24 and 25) stay within the noise of 40 runs (about 5 points):
every row moves 8 points or less (Shadowfang evolved leaders lose up to 8, Blackfathom murloc* gains 8). Deadmines Heroic was the exception: the Engineer's tape and VanCleef's smokescreen each take the
place of an attack, and the pooled win rate went from 61% to 73% (single rows up 12 to 27 points). Its `atkMult` is now 2.05 (was 1.9), which puts the pooled rate at 63% (rows: murloc 43/48,
murloc* 80/88, kobold 65/78, kobold* 100/100, peon 13/20, peon* 63/57 at levels 16/18). The normal-mode sim is byte-identical.

**Fixed start position (#25, the optional run field `run.startCell`).** An enemy marks one random orb a move can start from (not a locked orb or a taped cell, and with at least one free neighbour to swap with) and the team's next move
has to start there. `Game.submitMove` rejects any other path with the reason `"start"` (no turn, no RNG); the board view refuses the press before that (the orb shakes, "Start from
the glow" floats up) and draws a pulsing gold ring on the marked orb. An accepted move uses the mark up, so an enemy can mark again the same turn; an active or a supply leaves it
alone. It carries across floors and a `/reload`. A lock or tape that lands on the marked cell (or walls in all its neighbours) later in the same enemy phase clears the mark (the move would be impossible), and a
saved mark that is no longer such an orb is dropped. Enemy action `forceStart{}`. Heroic: the Stonetusk Boar (Elwynn) opens with Charge. The sim and QA bots begin their paths on the marked cell.

## History

One line per revision, with its reason.
- **Original design:** the pillars, five attributes, the 6x5 drag board, three starter squads and three dungeons.
- **Revision 1 (design critique):** leaders and helper stack (dual leader) and ask something of the board, every starter creature has a source,
  no dead picks, actives start charged, recruit pity, duplicates show their effect, Kobold Tunneler became Frost. Reason: flat multipliers and dead picks.
- **Revision 2 (progression critique, `docs/research/critiques/progression.md`):** contracts, camp XP, catch-up training, evolution at level 12,
  medals, the x8 leader cap. Reason: a starter choice locked out two thirds of the playstyles, rebuilding a team cost about 30 clears, and replay had no goals.
- **Revision 3 (first-hour playtest, `docs/research/critiques/playtest-1.md`):** supplies, a three-move tutorial, earlier 3-combo shields, live shield plates,
  defeat tips by cause, the Next line, an evolve badge. Reason: players missed the shield and absorb rules and had nothing to spend gold on.
- **Revision 3.1 (second playtest, `docs/research/critiques/playtest-2.md`):** tutorial enemies chosen by the leader's attribute, Rhahk'Zor opens behind Ogre Wall,
  hints never cover the board, named recruits. Reason: move 1 read RESIST on some squads and burst teams skipped the shield lesson.
- **Revision 4:** Heroic versions of the three dungeons, with per-dungeon multipliers and a Heroic medal. Reason: a collected team needed somewhere to play. The planned flat
  x1.6 / x1.35 was nearly unlosable, and Westfall's planned Restless Harvest changed nothing against Foe Reaper, so it became Scorched Fields.
- **Revision 5:** Shadowfang Keep: Curse of the Worgen, Veil of Shadow, Shadow Port, Blood Moon, four recruits, the `multiCombo` leader condition. Reason: a fourth dungeon
  built on a mechanic that turns your own resources against you. Blood Moon was first set at half HP and had no measurable effect, so it is 3/4.
- **UI split (no design change):** big screens became folders of small files; 109 of 109 screenshots stayed pixel-identical.
- **Revision 6 (late-game playtest):** "Best with an evolved leader" on hard cards and an evolve-prep Next goal, Packleader Nandos as the use for Arugal's staff,
  Shadowfang preparation advice, enemy action labels in a callout area under the enemy names. Reason: evolution was a hidden power cliff before Heroic,
  labels such as "Shadow Port" rose into the names, the staff had no use and Shadowfang cut healing twice without warning.
- **Saved teams:** five team places with tabs on Team and Home, and the Restricted medal's verdict on the current team. Reason: Restricted medals, Heroic modifiers
  and contracts each want a different team, and every swap meant placing the creatures again.
- **Revision 7:** Blackfathom Deeps and Gnomeregan with the Rising Water and Volatile Bombs board mechanics, eight recruits and two evolved forms, two-member
  binds, threshold patterns (a boss's second phase), second families, The Tide Rises and Fallout, and the noFrost and smallTeam medals. Reason: a collected team
  needed late content that changes the drag itself. Gelihast's leader was first x2.5, x3.25 with Frost and Nature: with a Tidecaller helper that hit the cap on an
  easy two-colour condition and won every sim run in 11 turns, so it now asks for 5 combos. Leper Gnome and Viscous Fallout are Shadow, not Nature, so Frost
  does not double against almost every Gnomeregan enemy.
- **The Candle shop (#45):** a Shop tab on Recruit sells the five evolution materials (2 Candles, the colour you pick) and supply bundles
  (three for 1 Candle), both also earned in play, with a row-kind registry for later upgrade systems (latent tokens, #34, use it). No sixth team slot:
  it would have been the only thing with no way through play. Reason: Candles needed small uses besides the draw that never become a gate.
- **Recruit draws and continues (#43, #44):** Candles buy a draw from a pool of 25 droppable 2-star and 3-star creatures (rates on
  screen, a certain 3-star by the 15th draw, a saved generator) and up to two continues per run after a defeat (full HP, binds and
  team debuffs cleared, no Swift medal). Reason: the earned currency needed its two PAD-shaped uses, a gacha and a second chance.
- **Candles (#42):** one earned currency, paid by ordinary WoW play (a meter for kills, quests, levels and areas; bosses and
  battlegrounds directly, under weekly caps) and by first clears, medals, weekly Heroic wins and the first win of the day.
  Reason: recruit draws and continues need a currency, and it should come from playing, not from a shop. This reverses the old
  "no premium currency" line; there is still no stamina and nothing is sold.
- **Revision 7.1 (balance pass):** the sim lends the Peon squad the Twilight Acolyte instead of the Black Whelp in Heroic Blackfathom and in Gnomeregan; Thermaplugg is 18,500 HP and 850 ATK;
  Fallout's Blight weight is 0.04 and the two Heroics' multipliers are x1.05 / x1 (Blackfathom) and x1 / x1 (Gnomeregan). Gnomeregan's Swift medal is 12 turns (the pooled sim p25 moved from 13). Reason: the Peon squad won 29% of Heroic Gnomeregan
  and 35 to 41% of Heroic Blackfathom, and the Murloc squad 93% of normal Gnomeregan. The Worgen roster's 41% in Blackfathom is left (see the pacing section).
- **Awakenings (#5):** every creature carries 2 to 5 passive awakenings (orb, combo, time, Skill Boost and stat), shown on the Team screen, in tooltips and as
  team totals. Enemy HP (and some ATK) rose in Westfall and later and the Heroic multipliers were retuned, to give back the 15 to 20 points they added; the Swift
  thresholds moved to the new p25 (Elwynn 9, Deadmines 12, Shadowfang 13, Blackfathom 14, Gnomeregan 13).
  Reason: PAD's creatures carry passive skills that make team building richer than the leader alone.
- **Balance pass (combined tree):** Thermaplugg lost Extend Time, Heroic Gnomeregan's Fallout drops Blight at 0.02, and the Proving Grounds ranks are
  measured by the sim (S 1,975, A 1,820, B 1,650). Reason: the gnomes and Heroic Gnomeregan were off the 60 to 85% target, and S was earned by 76% of bot wins.

## Enemy hit rules (damage void, threshold absorb, Resolve)

Enemy actions apply timed `damageVoid`, `damageAbsorb` and `resolve` statuses. Thresholds and durations
are fixed in the intent. The countdown expires after player attacks, like a combo shield.
A combo shield checks first; attribute absorb keeps its existing behaviour. Attribute hits then apply
attribute advantage, shield reduction and DEF (minimum 1). The resulting single hit is checked against
void first, threshold absorb second, and Resolve last. A hit at or above the void threshold deals zero
and shows VOID. A hit carrying `pierce = true` skips only void (the hook for Void Piercer, issue #6).
A hit at or above the damage-absorb threshold heals by that hit's damage, capped at max HP, and shows
ABSORBED. This is separate from attribute absorb: changing colour alone does not bypass it.

Resolve checks HP immediately before each hit: strictly above 50% HP, a lethal hit leaves 1 HP and
shows Resolve! once per enemy per presentation. Exact half HP has no protection. Further hits in the
same move can finish the enemy. Strikes and gravity count as hits. Gravity remains fixed damage
without DEF, attribute advantage, attribute absorb or combo-shield checks, but checks damage void,
threshold absorb and Resolve. Gravity can lower HP below half before a strike. Poison affects the
team only and does not interact with enemy absorb. Tutorial Endure still caps damage afterwards.

Heroic Hogger opens with Last Stand (Resolve, 3 moves). Heroic Defias Watchman opens with Damage Void
(3000, 2 moves); Heroic Foe Reaper 4000 opens with Damage Absorb (3000, 2 moves). Normal encounters
are unchanged. Smaller hits, another target or waiting out the shield provide counters; Resolve also
allows a follow-up hit. The simulation bot scores these rules using the shared final-hit resolver.

### Enemy hit rule pacing sample

30 runs per row, 160 candidate paths, identical seeds, before/after this change. Each row uses a
helper; `*` marks the evolved leader. Elwynn L8 pooled wins remain 68%; Westfall L12 pooled wins
change from 78% to 73%. These pools remain inside the 60-80% Heroic target. Individual squads vary
(as before): the unevolved Peon L12 row falls from 37% to 17%; an evolved leader is a useful counter.
Winning move counts remain in the existing session band. No base HP, ATK or normal-mode tuning changed.

| Heroic team | Win % before | Win % after | Winning moves before | Winning moves after |
|---|---:|---:|---:|---:|
| murloc+helper elwynn heroic L8 | 50 | 50 | 18.5 | 18.5 |
| kobold+helper elwynn heroic L8 | 100 | 100 | 16.6 | 16.6 |
| peon+helper elwynn heroic L8 | 53 | 53 | 15.8 | 15.8 |
| murloc+helper elwynn heroic L10 | 77 | 77 | 18.1 | 18.1 |
| kobold+helper elwynn heroic L10 | 100 | 100 | 15.5 | 15.5 |
| peon+helper elwynn heroic L10 | 83 | 83 | 16.2 | 16.2 |
| murloc+helper westfall heroic L12 | 63 | 53 | 15.4 | 16.1 |
| murloc*+helper westfall heroic L12 | 100 | 100 | 11.2 | 11.5 |
| kobold+helper westfall heroic L12 | 80 | 83 | 17.6 | 18.8 |
| kobold*+helper westfall heroic L12 | 100 | 100 | 12.7 | 14.1 |
| peon+helper westfall heroic L12 | 37 | 17 | 13.0 | 14.4 |
| peon*+helper westfall heroic L12 | 87 | 83 | 12.3 | 13.7 |
| murloc+helper westfall heroic L14 | 93 | 90 | 14.8 | 15.1 |
| murloc*+helper westfall heroic L14 | 100 | 100 | 11.0 | 11.5 |
| kobold+helper westfall heroic L14 | 97 | 97 | 17.3 | 19.0 |
| kobold*+helper westfall heroic L14 | 100 | 100 | 12.6 | 13.5 |
| peon+helper westfall heroic L14 | 50 | 43 | 14.2 | 15.0 |
| peon*+helper westfall heroic L14 | 97 | 97 | 11.7 | 13.2 |

## Enemy actions on the team (#13-16)

Skill Drain delays every active by 2 moves, including ready and bound members. Cooldowns can exceed
cdMax. The skillDelay action also accepts n to select distinct random members with the saved run RNG;
targets are fixed in the intent. Cooldowns still charge once per move. Resist awakenings (#7) roll for bind, Blight, poison and rush, not for these.

Scramble swaps the leader with a random non-helper member for 2 moves. All member state travels with
the card, and the replacement's leader skill applies. The helper stays put. As with an ordinary bound
leader, binding the replacement blocks its attacks and active, but keeps its leader skill. Team max HP
and RCV are recalculated on swap and restoration; current HP is capped, never healed by the change.
Recasts extend the current swap instead of nesting. A one-member team or leader plus helper cannot swap.

Weaken lowers match ATK by 25% for 2 moves. Wither lowers Heal-orb recovery by 25% for 2 moves.
Both multiply with existing buffs, leader effects and Veil; fixed active/supply effects keep their stated
amounts. A recast replaces that debuff's strength and duration. The HP bar shows percentage and moves.

Shadow Shift changes every member's main attribute to Shadow for 1 move. Sub attributes stay unchanged.
Match damage (including the same-attribute sub factor), attribute-filtered attack bonuses, held-orb
highlights and card borders use the changed attribute. Recasts retain the original attribute for expiry.
Starting HP/RCV snapshots stay unchanged by attribute shifts.

All timers tick after the team's attacks and healing, before enemies act, including floor-clearing moves.
The optional statuses persist across floors and reload; swaps restore exactly once on expiry. Damage
recap totals follow the member across swaps. The new Heroic-only preemptives supplement existing ones:
Rhahk'Zor uses Skill Drain, Gilnid uses Scramble, VanCleef uses Weaken, Rethilgore uses Wither and
Baron Silverlaine uses Shadow Shift. Normal content and RNG draws are unchanged.

### Team-effect pacing sample

30 runs per row, 160 candidate paths, identical seeds. The full Heroic sweep was repeated; after the
first sample put evolved Shadowfang L20 at 58%, Shadow Shift was shortened to one move and all
12 Shadowfang rows were rerun. At the recommended preparation levels, evolved leaders with helpers
win 74% in Deadmines L16 and 70% in Shadowfang L20, inside the 60-80% target. Shadowfang L22 wins
73%. No base enemy HP/ATK or normal content changed. Individual squads still vary, especially teams
without an evolved leader. Upper-level Deadmines L18 remains easier (84% evolved, previously 95%).

| Heroic team (helper included) | Win % before | Win % final | Winning moves before | Winning moves final |
|---|---:|---:|---:|---:|
| Evolved Murloc, Deadmines L16 | 87 | 63 | 14.5 | 16.5 |
| Evolved Kobold, Deadmines L16 | 100 | 100 | 13.5 | 15.4 |
| Evolved Peon, Deadmines L16 | 90 | 60 | 13.6 | 14.0 |
| Evolved Murloc, Shadowfang L20 | 77 | 77 | 15.8 | 15.8 |
| Evolved Kobold, Shadowfang L20 | 53 | 53 | 17.1 | 17.0 |
| Evolved Peon, Shadowfang L20 | 67 | 80 | 13.7 | 13.7 |
| Evolved Murloc, Shadowfang L22 | 80 | 87 | 16.2 | 16.3 |
| Evolved Kobold, Shadowfang L22 | 50 | 50 | 16.5 | 16.5 |
| Evolved Peon, Shadowfang L22 | 73 | 83 | 13.0 | 13.6 |

The full normal-mode sweep (102 rows, 30 runs per row, 160 candidate paths) is byte-identical to the
base commit. The new team effects therefore leave the normal-mode balance guard unchanged.
## New active effects (board change, rows and columns, haste, extra combos, no skyfall)

Six active effect kinds, all usable by creatures and by supplies (`Content/Skills.lua` header lists the fields). Creatures that carry them are in
`Content/ActiveFx.lua` (see "Roster" below).

- **`boardChange{types}`**: every orb becomes one of `types`, at equal odds. The new board has no ready match (each orb leaves out the types that
  would finish a line, and a whole-board retry plus a fixed diagonal fallback catch the rare dead end), unless the skill sets `matches = true`. One
  type cannot avoid matches: the board becomes that type, so content uses two or more. It uses the conversion animation. Bomb fuses go with the
  bombs, orb modifiers stay on their cells and water stays where it is.
- **`makeRow{row, type}` / `makeCol{col, type}`**: a whole row (1 = top, -1 = bottom) or column (1 = left, -1 = right) becomes `type`. It is a ready
  match: it clears with the next move, as a full row or column combo (5 or 6 orbs, so a mass attack). Fire at the bottom row pays out like any match.
- **`haste{turns}`**: every other member's cooldown drops by `turns`, never below 0. The user's own cooldown is untouched, and so is the cooldown of a
  member whose own active is a haste, so two of them can never recharge each other in one turn. A haste-only active is refused ("No other skill needs
  charging.") while nothing needs charging, so it is not spent for nothing. Do not confuse it with the enemy action `haste`, which shortens the move timer.
- **`addCombos{n}`**: banks `n` extra combos (stacking). The next move that makes at least one combo adds the bank to its combo count and the bank is spent;
  a move that makes no combo keeps it. The added combos count wherever the combo count does: the combo multiplier (damage and Heal-orb healing),
  leader combo conditions and enemy combo shields. They are listed apart in the `comboTotal` event (`bonus`), the banner says "+2 from skill", and
  `stats.bestCombo` counts real combos only. A "+N combos" chip shows on the team HP bar until it is spent.
- **`noSkyfall{turns}`**: for the next `turns` moves, an orb that falls from the sky never joins a line of 3 with the orbs around it. Each refilled
  cell makes its usual single RNG draw, with the types that would form a line left out (checked in all four directions; flooded cells break a line
  as they do for matching), so a normal board's draws are unchanged and the rule is deterministic. Orbs that fall into line by gravity still cascade;
  only skyfall is tamed. A "Calm sky N" chip counts the turns down.

The timers (`run.status.bonusCombos`, `run.status.noSkyfall = {turns}`) are optional run fields, repaired by `Run.validate`, so no save version changes.

**Roster additions** (five 2-star creatures, `contractOnly`): Harvest Watcher (key `harvest_reaper`; Fire/Nature machine, *Reaping Hour*: board to Fire, Nature and Heal, cooldown 8),
Kobold Gemcutter (*Gem Seam*: bottom row Fire, 6), Tidewall Elemental (*Tide Pillar*: left column Frost, 6), Master Tinker (Gnome, *Overclock Team*: haste 2, 6)
and Wailing Banshee (*Dead Calm*: no skyfall for 2 turns and 2 extra combos, 8). Each reuses an existing creature's model and has a modest leader skill (Master Tinker's Quick Fix is +1 s and x2 ATK at 4+ combos).
No enemy drops them, so no drop table and no RNG stream changed: like the starter-only creatures they are obtained from the contract board (pick one, win three runs).

## Contract leaders (#30-31)

Eight contract-only recruits offer new leader conditions without changing existing creatures:
Murloc Warrior (one Frost row), Red Whelp (six connected Fire orbs), Gnoll Shaman (Nature cross),
Defias Conjurer (Fire L), Footman (HP above 50%), Shadowfang Ragetooth (HP below 50%),
Prowler (150 fixed follow-up damage at three combos), and Murloc Minor Oracle (100 HP auto-heal).
The first six rise to team ATK x2.5 when their condition holds. Warrior, Shaman and Ragetooth
start at x2; Whelp, Conjurer and Footman start at x1.5. Footman also takes
20% less damage above half HP; Ragetooth takes 25% less below half HP. The last two give ATK x2.
All are two-star recruits available through contracts after Westfall. Their models and icons use
verified client assets. Their actives use the existing effect vocabulary.

Rows count full horizontal rows across all cascades, even when touching rows form one combo.
Connected conditions require one combo, not a sum of smaller matches. Shapes read the exact
five-orb cross or L reported by the board. Attribute conditions and recipient filters are separate.
HP comparisons are strict: exactly 50% satisfies neither condition. ATK checks HP before the
team attacks; reduction checks HP before each incoming attack, holding for all hits of that attack.
Follow-ups occur after all member attacks, retarget normally, and can finish a resolved enemy.
They ignore DEF, attribute advantage and shields, but respect phase, attribute absorb (if typed),
damage void, damage absorb, resolve and Endure. They carry a FOLLOW-UP hit tag.
Auto-heal adds flat healing before status ticks and enemy actions on any turn with a match;
it stacks with the helper, caps at max HP, ignores Veil and RCV penalties, and never cures poison.

The simulator's opt-in `leaders` configurations exercise each recruit in Heroic Westfall;
the default configurations and seeds remain unchanged. Footman and Minor Oracle are measured at
level 12, the offensive leaders at 14; Warrior uses a Frost squad and Water Elemental helper.
The other leaders share Peasant, Tinker, Gravedigger and Miner for comparison.

Leader benchmark (30 runs each, 160 path samples, fixed seeds):

| Leader | Heroic Westfall level | Win rate | Mean turns on a win |
|---|---:|---:|---:|
| Murloc Warrior | 14 | 97% | 14.6 |
| Red Whelp | 14 | 60% | 13.7 |
| Gnoll Shaman | 14 | 43% | 12.8 |
| Defias Conjurer | 14 | 57% | 14.1 |
| Footman | 12 | 67% | 14.3 |
| Shadowfang Ragetooth | 14 | 83% | 13.8 |
| Prowler | 14 | 50% | 12.9 |
| Murloc Minor Oracle | 12 | 87% | 16.0 |

Winning turns meet the 12 to 20 target. Win rates remain outside the 60 to 80 band for
several squads: the Frost roster is strong, while the greedy random-path bot seldom makes
a cross. These are small, reproducible benchmark samples, not proof of player win rates.
Minor Oracle's mean boss takes 7.4 turns, slightly above the 4 to 7 target. No existing
leader, dungeon or default sim configuration was retuned.

Balance guard: all 102 default configurations (30 runs, 160 samples each) are byte-identical
to base commit 1d1f4a1. New configurations are opt-in through the `leaders` filter.


### Material evolutions (#35)

33 additional base creatures can evolve, with 36 new forms in `Content/Evolutions.lua`.
Contract-only recruits and existing trophy lines are unchanged. Timber Wolf, Kobold Miner and
Water Elemental offer two forms; Team's Evolve button opens a picker showing both names and
stats at the retained level, with cap and skill descriptions in the Choose button tooltips.
Choosing a form opens the usual cost confirmation. The choice is permanent for that creature.

Each new evolution needs level 12, one material matching its base attribute, and 400 + 200 x
base rarity gold. Materials are Cinder Shard (Fire), Rime Pearl (Frost), Wildheart Seed (Nature),
Dawn Crystal (Holy) and Grave Dust (Shadow). After a dungeon's first normal clear, each cleared
floor of a later Normal or Heroic run has a 20% chance of one material, chosen equally from all
five. Materials are kept only on victory, shown with the other result items, and stored in the
item inventory (maximum 9,999 each). A first-clear run and a run saved before this feature do
not roll materials. Future Candles purchases can use `Game.grantMaterial`; no shop is added here.

Forms retain level, XP, skill level and collection uid. They gain one rarity tier, a higher cap
(20/25/30), stats scaled by 1.6, the same active with one less turn of base cooldown, and the
same leader effects plus family HP x1.1. Second branches use HP/ATK x1.45, RCV x1.9, family
HP x1.15 and an added sub-attribute instead. These growth curves improve all three stats at
every retained level. New forms reserve an empty `awakenings` table. Existing combat stats,
skills and the combat/recruiting RNG stream are unchanged.


### Evolution art and branch comparison (#50)

All 36 material forms now use a display and an icon different from their base creature's.
The choices use classic family upgrades: recoloured murlocs, albino kobolds, dark gnolls,
an adult black drake, worgen and banshee skins, alternate outfits and machine skins. Rime
Elemental uses a white crystal ice elemental. Four keep their base mesh and skin but use
a larger client display: Ore Hauler, Ember Miner, Blazing Elemental and Surging Elemental.
No form needs an unchanged base-display fallback. Icons remain thematic UI symbols.

The Choose a form picker shows each option's icon, retained-level stats, active effects
and cooldown, and leader effects. The cooldown includes the owned creature's skill level.
The leader text shows the different family HP bonuses directly. Full descriptions remain
on the Choose tooltips. Art and text change no combat rules, costs, drops or RNG.
## Enhanced orbs and the actives enhance and attribute change (#8, #29)

**Enhanced orbs** are P&D's plus orbs: the orb modifier `plus` (`Board.PLUS`), drawn as a gold four-point sparkle on the orb's upper left
(`Media/Orbs/plus.tga`; the padlock sits lower right and a bomb's fuse in the centre, so all three can show at once).

- Each enhanced orb in a combo adds 6% (`Combat.PLUS_PCT`) to that combo's weight: `orbFactor(count) x (1 + 0.06 x enhanced)`. This is the
  number every attack of the combo's attribute and every Heal-orb heal already sums, so a main attack, a sub attack (at its own third or tenth)
  and Heal-orb healing all get it. A 3-orb combo with 1 enhanced orb pays 1.06, with 3 pays 1.18. A combo with none is never multiplied, so a
  team without enhanced orbs deals and heals exactly what it did before (the sim rows are byte-identical).
- Only the five attributes and Heal can be enhanced. Like every orb modifier the sparkle rides on its orb through drags and falls, survives a
  type change (a converted orb stays enhanced), and goes when the orb is matched or the board is rerolled. A board change keeps it on its cell.
- The combo label adds "+N enhanced" under "N Combo!", and the card previews split each attack over its combos by the same weight, so the
  numbers that tick up are the real ones. A one-time hint explains the sparkle the first time one is on the board.
- **Enhanced skyfall** (for the "Enhanced <Attribute> Orbs" awakenings, #5): `Combat.plusSkyfall(run)` returns `{ [type] = chance }` or nil,
  and `Game.submitMove` hands it to the resolve. Each refilled orb of a type with a chance above 0 draws one extra `rng:chance` after its type
  draw. A nil table, an empty one or a zero chance draws nothing, so the RNG streams stay as they are. Today it returns nil.
- No supply enhances orbs: the shop is built for exactly five supplies. `enhance{n}` is ready for one when the shop grows.

**Active effects** (`Content/Skills.lua` header):

- **`enhance{of}`**: every orb of `of` (a type or a list) becomes enhanced. No RNG. **`enhance{n}`**: `n` random orbs that can be enhanced and are
  not yet, with one shuffle (like a spawn).
- **`attributeChange{attr, turns, target?}`**: the team (or only the user, `target = "self"`) attacks as `attr` for the next `turns` moves. It uses
  the member state of the enemy action from #16 (`member.attributeChange = {original, turns}`), so it ticks, expires, repairs and shows on the
  card border exactly the same way. A change on top of a change keeps the true original. A member that already is `attr` with no change running
  is left out. HP and RCV never follow the temporary attribute; leader stat multipliers for that attribute do (that is the point of the skill).

**Roster additions** (2-star, `contractOnly`, contract board only): Gnome Jewelcrafter (Holy/Frost Gnome, *Brilliant Cut*: enhance every Holy
orb, cooldown 6; leader *Polished Edge*: Holy ATK x1.5, HP x1.2) and Twilight Flamecaller (Fire/Shadow Twilight, *Kindle the Ranks*: the team
attacks as Fire for 2 turns, cooldown 8; leader *Burning Devotion*: Fire ATK x1.5, RCV x1.2). Each reuses an existing model (Gnome Tinker,
Twilight Acolyte). No drop table and no RNG stream changed.

## Guild helpers (#39)

Other players running the addon lend you their creature as your helper, the way PAD's friend helpers work.

- **What is shared.** Each player shares one creature with the guild: by default the leader of their current team, or
  the creature they chose with "Share next" in the Guild helpers panel (it cycles through the current team; the choice is
  `profile.sharedHelper`, and it falls back to the leader when that creature is gone). Only the creature's key, level and
  skill level travel; the trailing field carries the awakening count (#54, "a3"; empty = all unlocked). The sender's name comes from the game, not the message.
- **Where it travels.** Guildmates use `GUILD` addon messages under the `PzlPeons` prefix. A player's helper goes out a few
  seconds after login, whenever it changes (a new leader, another team, a level gained: the Home and Team screens re-send
  when the share differs from the last one sent), every 10 minutes while unchanged (so guildmates' lists keep it), and
  whenever a guildmate asks ("Ask again" sends one request; the addon also
  asks once after login so late joiners see everyone). Nothing is sent in combat, during a chat lockdown, or more often
  than one message every 5 seconds; a throttled send is retried a few times, then dropped. Friend sharing is described below.
- **What is accepted.** A received record is untrusted: it must carry the current wire version and a creature this build
  knows, its numbers are read within short digit bounds and clamped to that creature's level and skill caps, and every
  stat is recomputed locally. Malformed, oversized (over 240 bytes), unknown and own messages are dropped, and one sender
  is read at most once a second. A helper stays listed for 30 minutes after its last record; the list keeps 40 senders.
  The guild list and the pick live in the session only (a `/reload` empties them; they fill again from the guild).
- **Borrowing.** On Home, the slot-6 card reads "Guild (N)" when every helper on offer is a guildmate and "Helpers"
  once friends or the wandering adventurers are listed too (with #62 the adventurers are always there). It opens the
  Helpers panel. "Borrow" takes one as your helper for the next run (the card then shows it, captioned "Borrowed");
  clicking "Borrowed" again puts it back and leaves slot 6 empty. Helpers come only from friends, guildmates and
  wandering adventurers, never from your own collection. Since #62 the borrowed creature is the sixth member, after
  your own five (before #62 it replaced your own slot 5, which stayed home). Its leader skill applies exactly like a helper's (the x8 cap still
  holds), its stats are its owner's level and skill level, and it is on the run's team snapshot (`borrowed = { from }`,
  no uid), so a `/reload` keeps it. It earns no XP, never joins your collection, and shows "helper from <name>" on the
  results screen ("Half XP, helper from <name>" on a lost run). The pick stays for the next run too, until it is cleared or the helper leaves the list.
- **Medals.** A borrowed helper is part of the team for every medal rule: a Fire helper breaks Elwynn's No Fire rule,
  a fifth body breaks Gnomeregan's small-team rule (at most 4 since #62), and the one-family rule reads its family. The Restricted medal's
  tooltip and the Home preview judge the team with the picked helper, as the run will.
- **Not on the tutorial run.** The first Elwynn run (its calibration assumes your own team) refuses a helper; the panel
  is hidden until that run is done.
- **Balance.** A team with no borrowed helper plays exactly as before: the simulator's 102 rows are byte-identical.
  (Before #62. Since the team of six, the sim lends every row a wandering adventurer: see "A team of six".)

## A team of six: five own creatures and a borrowed helper (#62)

- **Shape.** Slots 1 to 5 are the player's own creatures (slot 1 the leader); slot 6 is the helper, borrowed for one run.
  `Profile.TEAM_SIZE` = 5 own slots, `Profile.HELPER_SLOT` = 6, `Profile.ROW_SIZE` = 6. A run's team is the own five
  (holes closed up) and then the helper, so it has at most six members; a saved run with seven is refused on load.
  The helper is never one of the player's own creatures: the picker offers friends, guildmates and wandering adventurers
  (#61 owns the picker; `ns.Helpers.adventurers` feeds its third group). With no helper picked a run has none.
- **Rows.** Every team row draws the helper at the right end, set apart. Battle: six 62 px cards, 2 px apart, the helper's
  after a 12 px gap on a warmer backing, its footer "Help"; a team with empty own slots keeps the helper in the sixth place and
  dims the empty ones. Home: six 48 px cards 4 px apart, the helper's after 12 px, the awakening chips right of it. Team: five
  slots 14 px apart and the helper's after 24 px; the helper's card shows the picked helper ("Borrowed") or an empty "Helper" (#82: the
  same two captions as Home), and a click opens the helper list on the Dungeons screen. Slot 5 is a plain member everywhere.
- **Wandering adventurers.** Three strangers who lend a creature, so a team can always have a helper. Each is a creature
  the player has seen in the Book: a base form (never an evolved one), not retired, whose level cap is at most 2 under the
  dungeon's recommended level. It comes at that level, one up or down inside its cap, with up to half its skill levels and one
  awakening per five recommended levels unlocked. `opts.heroic` pitches them at the Heroic's recommended level. The three are
  drawn from the profile's own seed and the day: every eligible creature gets a score from (seed, day, dungeon, creature)
  and the lowest three win, so a creature seen later in the day only joins when it beats one of them, and a `/reload` changes
  nothing. The core has no clock: Home stamps the UTC day (`Game.adventurerDay`), which also sets the seed the first time
  (`profile.adventurers = { seed, day }`, optional). Too few eligible creatures: the seen ones with the highest caps step in,
  then the starter squads, so there are always three. Each lender has a name from a fixed list; the battle card says
  "Lent by <name>, a wandering adventurer".
- **Medals.** The Restricted rules judge the whole run team, the helper included, as before. Gnomeregan's small-team rule is
  now at most 4 creatures (it was 3 of 5): in the sim's opt-in `smallteam` rows, four bodies at level 24 win about as often after
  the retune as three did before it (Murloc* 57 against 50; the Kobold* and Peon* squads near 0 either way).
- **Save v9.** Saved teams keep their slots: the creature in slot 5, the helper until v9, is the fifth member now (its leader
  skill no longer applies) and keeps its assist. The one-time helper hint shows again ("Slot 6 holds a helper you borrow for
  each run. Its leader skill also applies."); it is due once the first run is done. A run in progress plays on from its own
  snapshot: a borrowed helper stays its helper, and an own slot-5 helper keeps its leader skill until that run ends.


### Helpers from friends (#61)

Open the helper card after the tutorial to borrow from a friend or guildmate, or choose one of the day's three
wandering adventurers (#62), who are always there. The picker shows online friends first, then cached friends, guildmates and adventurers.
Friend rows show when the addon last received their shared creature. You can borrow a cached helper for seven days
after that update, even while the friend is offline. Lending earns no rewards.

WoW character friends are included automatically. Use Friends in the picker to add or remove Puzzles friends by
character name, or use `Name-Realm` for a different realm. The Puzzles friends list is shared across the account.
Supported player menus also offer Add as Puzzles friend outside combat.
Both players need each other on a friends list to exchange whispers. Guildmates can still share through guild chat.

### A borrow lasts one run (#82)

The picker promised that a helper "goes home after the run", and it never did: a level 2 helper picked at minute 4 was
still in slot 6 at minute 71. Now the pick clears the moment a run starts with it, on every path (`UI.Data.withRunHelper`
wraps the start of a card, a stage, the daily and an event).

Before the next start Home asks which helper goes along, the way PAD asks before each dungeon. The question is the helper
panel itself, titled "Helper for this run", with "Start run" in place of Done and "No helper" in place of Friends. The last
run's helper is already picked again at today's level, so one click on Start run takes it. A guildmate or friend is the same
helper while they are in the roster. A wandering adventurer counts as the same helper while the same creature is on offer,
since the day's three are drawn for the furthest dungeon open and a new frontier brings new lenders. When the last helper
is gone (wave 8) the wandering adventurer on offer whose leader skill suits the team best is picked instead
(`Helpers.adventurerFit`, the sim's own choice; the first on a tie) and the note says so ("Your last helper is not on offer.
Start run takes Water Elemental, Lv 10."), so the main button never starts a run without a helper; "No helper" still does. Before,
nothing was picked: the wave 8 walkthroughs found the bot (and so a new player who clicks the main button) playing Ragefire
Chasm and the Deadmines with slot 6 empty once the frontier passed its first lender, and losing the Deadmines up to 18 times
in a row. Picking the first adventurer instead still lent a Kobold squad a Murloc Coastrunner whose leader skill reaches no
kobold, and it lost Ragefire's last stage 3 and 4 times in a row at level 10 to 12. The balance targets assume a helper that
suits the team (#62).

| Start | Helper |
|---|---|
| A dungeon card, a stage, the daily, an event | Asks first, once the player has borrowed at least once. A player who never borrows is never asked. |
| The same, with a helper already picked on Home | Goes with it. |
| Results, Run again | Takes the last helper again when it is still on offer, otherwise none. Never asks. |
| The tutorial run | No helper, as before. |

The pick and the last helper live in the session, like the roster they point into: after a `/reload` the panel opens with
the first wandering adventurer picked. Slot 6 reads "Helper" when empty and "Borrowed" when picked, on Home and on Team.

### Authored evolution identities (#51)

Generic evolved leaders fold their family HP bonus into a compatible existing stat effect.
Where that stat covers several families, its family scopes are split so other families keep
their old multipliers. Global or attribute-scoped HP remains separate from a family bonus.
For example, Hogger the Dread grants Gnoll HP x1.65 and Beast HP x1.5, with neither repeated.
Deep Miner's own HP is shown once as Kobold HP x1.32. Base leaders are unchanged.

The three branch choices have hand-authored jobs. Their existing stat growth, art, materials,
gold cost and shortened cooldowns stay as built. All numbers below are base skill cooldowns;
retained skill levels shorten them by the usual rule.

| Form | Active | Leader job |
|---|---|---|
| Elder Wolf | Rally the Pack, cd 5: Beast ATK x1.75 for 2 turns and 3 Nature orbs | Beast/Gnoll HP x1.2, Gnoll ATK x1.5, Beast ATK x1.5 rising to x2.25 at 4 combos |
| Winter Wolf | Winter's Guard, cd 5: 40% shield for 2 turns and Fire to Frost | Beast ATK x1.5, HP x1.5, RCV x1.25; team takes 15% less damage |
| Deep Miner | Deep Seam, cd 4: Blight to Fire, 3 Fire orbs, heal 15% max HP | Kobold HP x1.32 and RCV x1.25; team ATK x2 on a 5+ Fire match |
| Ember Miner | Candle Line, cd 4: bottom row becomes Fire | Kobold HP x1.2; Kobold ATK x1.2 rising to x2.4 on a full Fire row |
| Surging Elemental | Surging Tide, cd 4: Fire to Frost and 3 Frost orbs | Frost ATK x2 at 4 combos, team RCV x1.2 and Elemental HP x1.2 |
| Rime Elemental | Icebound Wall, cd 4: delay 1 turn and make the first column Frost | Elemental HP x1.3; Frost ATK x2.25 on a connected 5+ Frost match |

Five bosses get signature active upgrades: Dread Maul hits for ATK x8 and buffs Gnoll ATK
x1.5 for 2 turns; Brotherhood Ambush keeps VanCleef's five Shadow orbs and move-time bonus
and adds an ATK x5 Shadow strike; Quarry Breaker doubles the old slam to ATK x8 while keeping
its delay; Warlord's Command buffs Murloc ATK x1.75 and creates three Nature and three Frost
orbs; Overlord's Orders keeps the move-time and orb effects and charges other eligible actives
by one turn. Haste still excludes the user and other haste skills, preventing a charge loop.

### Integration rule corrections (#52, core)

- Restricted attribute medals use a member's original main attribute while a temporary colour
  change is active. Sub-attributes still count. A temporary change cannot earn or lose a medal.
- Any continue makes the Proving Grounds HP-left contribution zero, even after healing to full.
  Ranked parts carry the reason for the Results line: `HP left 0 (continued)`.
- An active that makes a row or column refuses while that whole line is flooded or covered in
  rubble. One exposed cell permits it. Refusal spends no cooldown or RNG.
- Water and rubble recede once on floor-clearing moves too. Bomb fuses and other board clocks
  stay frozen on those clearing moves.
- Plus points now cap at 30 per stat, 90 total. Each point costs one material of any colour
  plus the existing gold price (50 + 10 per point already in that stat). Spend the most-held
  material first; ties follow the canonical Fire, Frost, Nature, Holy, Shadow material order.
  Limit breaks still require their own colour. Existing saved plus values are clamped to 30.
- Continue preserves the team's own temporary colour change and clears enemy colour changes.
  Older changes without a source retain the old clear-on-continue behavior.
- Only attribute and Heal orbs can be enhanced. Converting one to Blight, Poison or a bomb
  removes its enhancement while keeping unrelated modifiers such as a lock.
- The continue offer exposes a warning when the run team's mean level is at least three below
  the dungeon recommendation (the Heroic recommendation on Heroic runs). Borrowed helpers
  count as bodies; assists do not. Compare the unrounded mean.
- A Candle draw of a full-skill duplicate grants one material matching the drawn creature's
  colour instead of duplicate gold. Ordinary floor and contract duplicates keep their gold rule.

### Integration review, presentation and text (#52)

What the screens say after the integrated review (`docs/research/critiques/2026-11-21-pad-parity-integration.md`).
The rules themselves are in "Integration rule corrections (#52, core)" above.

- **Enemy effects on the team.** Skill Drain, Scramble, Shadow Shift, Weaken and Wither each say what they did in the
  row over the HP bar ("Skills delayed 2 turns", "Leader swapped. Max HP 2,612", "Team attacks as Shadow", "ATK -25%").
  A card's tooltip has one line per state: attacks as another colour and for how long (with its own colour), leading
  or swapped out by Scramble, a skill pushed past its cooldown. A delayed cooldown counts down in red.
- **Team chips.** Weaken (a sword), Wither and the Veil each have their own icon, so a chip that has shrunk to its turn
  count still says which it is. Skill Drain has a chip while any skill is past its cooldown ("Delayed +2", a pocket
  watch), Scramble has one ("Swapped 2"), and so does an attribute change ("As Shadow 1"): a
  debuff when an enemy made it, a buff when the team's own skill did, neutral for a run saved before the core marked
  the source. A second chip row was not built: the HP bar and the board are 10 px apart and a row needs 17, so it
  waits for a battle layout with that room.
- **One-time hints wait for enemy labels.** A hint that would sit in the band over the models is held while an enemy
  label ("Ambush!", an action's name, "ENRAGED!") still plays there, and shows when the last one has gone, about a
  second later. Its flag is spent only when it shows. Hit numbers do not hold a hint back, and the first-run tutorial
  hints are never held.
- **Threshold absorb.** Its plate reads "Heals from hits of 3,000+" ("Heals: hits 3,000+" or "Heals at 3,000+" in a
  narrow column), and the intent and the enemy tooltip use the same words. "Absorbs Fire" keeps its wording, so the two
  rules on Heroic Foe Reaper no longer share a name.
- **Flood counter.** The turn count on a flooded cell is in the lower left corner. The padlock keeps the lower right,
  the sparkle the upper left and a bomb's fuse the centre, so all four can show on one orb.
- **Candles on Results.** A line under gold and XP: "+8 Candles: first clear 3, 3 medals 3, first win today 2". It
  lists each source while they fit, then groups the medals, then says "from N rewards"; its tooltip always lists
  every grant. No line when the run paid none.
- **Materials.** The five items are called materials everywhere, by name. Results says "Material: Rime Pearl x2"
  (a first clear's item is still "Trophy:"). The gold tooltip on Home and Team and the Candle tooltip list all five
  counts once the player holds one, and the Upgrades panel shows them as a row of icons with the creature's own
  material lit. The shop's section is "Materials".
- **Medal chips on Results** are as wide as their text, so "Restricted +450" keeps its gold beside two others.
- **Creature Book.** Three creatures choose between two forms. Once one form is owned the other reads "Branch not
  taken. Yours became Winter Wolf.", shows its full page, and counts as owned, so the book can reach its total. Since
  #74 a duplicate is a spare copy of the base, which can still take the other form; the spare does not reopen the
  branch (wave 6), so the Book's count never drops when a creature joins.
  A seen evolved form says "Evolve Timber Wolf to see its stats, skills and story." (a form is never recruited).
- **Form skill names.** The 36 generated forms have an active and a leader skill name of their own (Black Drake:
  *Drake's Breath*, *Dragon's Feast*). The contract-only Fire/Nature machine is Harvest Watcher (key
  `harvest_reaper`), so the evolved Harvest Golem is the only Harvest Reaper.
- **The Proving Grounds card** shows the next rank and what it takes ("Scored: rank S from 1,700 points" before a
  scored win, then "Best rank A: 1,693 points    S from 1,700"), from the content's thresholds. Its tooltip lists every
  threshold and the weekly Candle.
- **A new best score pays 1 Candle, once a week per ranked dungeon** (`Economy.SOURCES.rankedBest`). "Best" is the
  all-time personal best, and the first scored win counts. The key lives until the weekly reset, so a second best in
  the same week pays nothing. Like the Heroic and daily grants it needs a clock.
- **Small fits.** The MVP line keeps 8% spare room before it shows the share, the guild helpers panel says "You share
  your leader" on its caption, and the Recruit button's tooltip names the shop.
- **Bindings for the core half.** A row or column skill on a fully covered line shows "That line is covered by water
  or rubble." over its card. A continued ranked run's parts line ends "HP left 0 (continued)". The Upgrades rows show
  the core's cap (30) and the material the next point takes. The continue offer has a line for a team three or more
  levels under the recommendation. A draw-pool row at full skill says a copy pays a material.

## Shape awakenings, resists, killers, Awoken Bind and latent awakenings (#6, #7, #17, #34)

### Shape awakenings (#6)

A shape pays nothing by itself; these awakenings make it pay. When one pays, the board calls it out under the combo label
("4 Orbs!", "Row!", "L Heal!", "Void Piercer!", Combat.markShapes marks the combo with `paid`).

| Awakening | Scope | Effect per copy |
|---|---|---|
| Two-Pronged Attack | self | each combo of exactly 4 orbs of the creature's main colour leaves its main attack and hits as an attack of its own, single-target (never a mass attack), x1.5 per copy. Main colour only; the same-colour sub attack still counts every combo |
| Fire / Frost / Nature / Holy / Shadow Row | team | every attack of that colour (main or sub) x(1 + 0.1 x copies x full rows of that colour this turn) |
| L-Shape Heal | team | a Heal combo that is an L heals x(1 + 0.25 x copies), and every bind loses 1 turn per copy |
| Void Piercer | self | when the creature's main colour makes a 3x3 box, its main attack ignores damage void (the hit says PIERCE). Damage absorb and Resolve still apply |

### Resists, killers and Recover Bind (#7)

- Resist Bind (self, 50% per copy: two copies make the creature immune), Resist Blight, Resist Poison and Resist Rush (team, 20% per copy, adding up to
  at most 100%) give a chance to shrug off that enemy action. One roll per action (a bind: one per member, with that member's own chance), drawn
  from the run's generator when the action lands, never when it is shown. A chance of 0 or 100% draws no number, so a team without resists plays
  the same numbers as before. A resisted Blight changes no orb; a resisted poison, rush or bind leaves no status. The battle says "Resisted" over
  the HP bar (team-wide) or above the card (a bind). The intent still shows what the enemy will try.
- Killer <family> (self): the creature's hits on an enemy of that family x3 per copy, after the attribute multiplier and before shields and DEF.
  The hit number is tagged KILLER. Every enemy has a family in `Content/Enemies.lua`: the creature families plus humanoid, demon and trogg. Killers
  exist for Beasts, Undead, Machines, Elementals, Naga and Defias.
- Recover Bind (team): a Heal combo of 5+ orbs takes 2 turns per copy off every bind, after the heal and before the statuses tick.

### Awoken Bind (#17)

An enemy action (`awoken_bind`, "Awoken Bind": awakenings off for 3 moves) that switches off every awakening of the team while it lasts: the per-turn
ones (orbs, combos, time, shapes, resists, killers, Recover Bind). Stat awakenings and Skill Boost act at the start of the run and stay. Latent
awakenings stay on: they are the creature's own training. A recast keeps the longer of the two counts. It ticks with the other team statuses, and any
Heal combo of 5+ orbs (no awakening needed) takes one more turn off. A continue clears it like the other debuffs. The battle shows a red debuff chip
with a greyed awakening icon and the turns left ("Awakenings off 3"), and the team HP tooltip says how to end it sooner.

Heroic Archmage Arugal opens with a 2-move Awoken Bind (`arugal_awoken_bind`, his `heroicTeamAction`): the team's awakenings are off for the first two moves against him (3 moves at first; see Pacing). Normal Shadowfang is unchanged.

### Latent awakenings (#34)

- Every creature has latent slots by rarity: 2, 3 and 4 for 1 to 3 stars, 6 for an evolved 4-star form. A slot holds a latent token:
  Latent HP +3%, Latent Attack +2%, Latent Recovery +6% (that creature), Latent Bind Resist 10% (that creature), Latent Blight / Poison / Rush Resist 5%
  (team-wide, adding to the awakenings'), and Latent Beast / Undead / Machine / Elemental / Naga / Defias Killer x1.5 (that creature; takes 2 slots).
- Tokens drop: when you win a dungeon you have cleared before, each floor has a 10% chance of one, chosen equally from the 13 kinds, on a generator of
  its own (`run.latentRng`, like the materials': it never moves combat, recruit or material numbers). Kept on a victory only, listed with the other items.
- The Candle shop sells the seven one-slot tokens for 2 Candles each (the Upgrades section). Killers only drop.
- On the Team screen a strip of small squares under the portrait shows the slots; a click opens the latent panel: the slots on top (a click on a filled
  slot gives its token back) and every kind of token below with how many you hold (a click puts one in). Changes are refused during a run; a run
  takes the creature's latents at its start. Latents carry through evolution.

### What carries them

Generated evolved forms (`Content/Evolutions.lua`, `ns.FormAwakenings`) get one each on top of their base's list and Enhanced Orbs: Two-Pronged on the
Reef Runner, Deep Miner, Elder Wolf and Defias Enforcer; L-Shape Heal on the Riverpaw Elder and Deep Oracle; Rows on the Surging Elemental (Frost), Ember
Miner (Fire), Electro 9000 (Nature), Twilight Adept (Shadow) and Shire Steward (Holy); Void Piercer on the Blazing Elemental and Black Drake; Recover
Bind on the Moonfang Mender; Machine, Undead and Naga Killer on the Gearmaster, Grave Warden and Warlord Gelihast; Resist Poison, Blight, Bind and Rush on
the Irradiated Veteran, Granite Elemental, Forest Guardian and Restless Wraith. Four recruits swap one entry: the Riverpaw Brute adds Two-Pronged, Hogger
has Beast Killer for Enhanced Attack, Rhahk'Zor Two-Pronged for an Enhanced HP, Ghamoo-ra Resist Bind for an Enhanced HP.

### Pacing

None of these creatures is on a team of the default balance sim (starter squads, their evolved leaders, the helpers and the rosters), so
`sim.lua 30` is byte-identical before and after (checked). The only change the sim sees is Heroic Arugal's opener:
`sim.lua 30 160 "shadowfang heroic"` before and after (win % / mean winning turns; murloc / kobold / peon, each with its helper):

| Heroic Shadowfang | Before | After |
|---|---|---|
| L20 unevolved leader | 40 / 13 / 23 (16.9 / 19.8 / 17.4) | 30 / 10 / 20 (16.9 / 21.3 / 17.5) |
| L20 evolved leader | 87 / 53 / 83 (14.4 / 17.4 / 13.5) | 70 / 43 / 83 (14.8 / 17.4 / 13.8) |
| L22 unevolved leader | 40 / 13 / 23 | 30 / 10 / 20 |
| L22 evolved leader | 83 / 60 / 90 (14.2 / 16.7 / 13.7) | 80 / 57 / 90 (14.5 / 16.8 / 13.9) |

With 3 moves, evolved leaders at the recommended level 20 pooled 65% (from 74%), and the Kobold squad fell from 53 to 43%. Decision: Arugal's
bind lasts 2 moves (`arugal_awoken_bind`). Re-measured on the merged tree (feat/pad-parity at 5bded1f plus this work, same command):

| Heroic Shadowfang, 2 moves | 5bded1f (no Awoken Bind) | With Arugal's 2-move bind |
|---|---|---|
| L20 unevolved leader | 40 / 13 / 23 (16.9 / 19.8 / 17.4) | 30 / 7 / 17 (17.3 / 20.0 / 17.0) |
| L20 evolved leader | 87 / 53 / 83 (14.4 / 17.4 / 13.5) | 80 / 50 / 87 (14.6 / 17.5 / 13.8) |
| L22 unevolved leader | 40 / 13 / 23 | 30 / 7 / 17 |
| L22 evolved leader | 83 / 60 / 90 (14.2 / 16.7 / 13.7) | 80 / 60 / 90 (14.3 / 16.4 / 13.9) |

Pooled, evolved leaders at level 20 are 72% (74% without the bind); the Kobold squad's evolved row is 50%, within a run of 30 of its 53%.

## The turn count (#58)

A move's result counts up on screen in the order Puzzle & Dragons uses. All of it is presentation: the core commits the
turn first, and every number shown comes from its event log.

1. Each combo pops with a ring and a "N Combo!" label. The label grows from 22 pt gold on the first combo to 36 pt
   orange-red from the tenth, and the combo chime climbs the existing `combo` ladder.
2. As a combo lands, each card of its colour hops and counts up by its share of the attack before the combo bonus and
   the leader skills (the attack split over that colour's combos by orb count, as before).
3. When the board settles, "N Combos!" slams in over the board with "x3.25 combo bonus" under it (and "+2 from skill" for
   banked combos). The card numbers pop and race to the value with the combo bonus.
4. "Leader x3" and "Helper x2" stamps land on the leader's and the helper's cards, and every card races to its attack
   total. The event log only carries the two skills multiplied together, so the screen works the split out from the
   leader skills and checks it against every attack. When it cannot match (the x8 cap, for one), a single stamp on the
   leader shows the combined multiplier. No leader multiplier above x1 means no stamp and no second race.
5. The attacks fly. Each enemy shows one number that counts up as the hits land, with a hit flash and a short shake of
   its column. The WEAK!, RESIST, KILLER, PIERCE, BLOCKED, VOID and ABSORBED tags work as before.
6. A turn of 7 or more combos adds a white flash and a short screen shake when the total lands.

Timing at full animation: the race to the combo value starts 0.12 s after the banner and takes 0.35 s, stamps land from
0.5 s at 0.26 s apart, and the last race takes 0.4 s; banner to first hit is about 1.8 s on a 10-combo turn. The animation
setting scales all of it (reduced 0.6, minimal 0.15, about 0.26 s). A click, or a mouse-down on the board, skips to the
end. "Damage numbers" off hides the enemy hit numbers. The screen loops over the battle's cards, so a team of six works
the same way.

## Walking between floors and the boss alert (#59)

After a floor clear the team walks on to the next floor. The stage scrolls past in parallax layers: far wall slow,
middle props faster, floor fastest. The old enemies ride off with the floor, the team cards bob in step, and
"Floor 3 / 6" slides in from the right, holds and slides out. Then the next enemies step in. The walk takes 1.5 s at full
animation, and the floor layer moves one stage width (400 px) per walk.

The layers come from `ns.StageArt[dungeonKey].layers`, each `{ tex, width, height, y, speed }`: `tex` is a file in
`Media/Stage/` (or a full path), `width` and `height` the size it is drawn at, `y` its top below the stage's top, and
`speed` how far it moves per walk as a share of the floor layer's (1 = the floor, 0.25 = a far wall). A dungeon without an
entry scrolls its tinted stage texture, with mirrored copies so the edges meet. The scenery stands where the run's walks
have brought it (floor n is n - 1 walks in), so floor 1 of every run shows the start of each layer, and a /reload keeps the
place.

Before every boss floor, including the mid-dungeon bosses (Deadmines floors 3 and 5, Shadowfang and Blackfathom), the
WARNING plays after the walk: the stage dims, red hazard stripes run along its top and bottom edges with "WARNING  BOSS
BATTLE", the big WARNING pulses three times with an alarm, and "<Boss name> approaches" shows under it. It holds 2.6 s
at full animation. The boss then steps in with a short shake, and the BOSS banner and the boss's Aggro voice play as
before. A floor is a boss floor when its spec in `Content/Dungeons.lua` names a `boss`; the header pip of every such floor
is red, not only the last one. The Proving Grounds has elites and no boss floor, so it has no alert.

All of it is presentation. A click skips it. The reduced setting scales it by 0.6; the minimal setting keeps a 0.25 s
walk and shortens the alert to a 0.35 s red flash with WARNING and one alarm, without the stripes. A close or a /reload
mid-walk shows the committed floor at once.

## Stage scenery (#60)

Each dungeon gets painted scenery behind its enemies in three layers that scroll at different speeds, so walking
between floors feels like moving through a place: a far wall that drifts slowly, props in the middle, and the floor the
enemies stand on, which moves with the camera. The art keeps the stage dark where text sits (names, hit numbers, HP
bars, intents), with the brightest spots (lanterns) small, so the numbers stay readable over them.

Every dungeon is painted, all in the Deadmines' approved style, with its landmark in the first 400 px so floor 1
opens on it:

- **Elwynn Forest:** dusk over oak and pine silhouettes with Northshire Abbey in the distance; oaks, split-rail fences, lamp
  posts, a Goldshire signpost and a hay cart; the Goldshire road (ruts and cobbles) with dark grass and flowers in front.
- **Westfall:** a sky just after sunset over striped fields, a windmill with torn sails and a second one far off; wheat,
  a scarecrow, pumpkins, hay bales, a slumped harvest golem and a farmhouse the Defias burned, still smouldering; a farm
  track with a ploughed field in front.
- **The Deadmines:** layered rock ledges with a timber lintel, posts and braces, hanging lanterns that light the rock round
  them, and a cave mouth onto the cove with the Defias ship at anchor under moonlight; in the middle, Defias banners,
  ore carts, crates, barrels and tools, and a lantern on a crate; the floor is a mine track in ballast with a plank walk
  in front that falls into shadow, with a lifted board, a broken one over a hole, puddles and spilled rubble.
- **Shadowfang Keep:** a grey-blue hall with a vaulted ceiling, gothic windows onto the Silverpine night (a full moon in
  one), cobwebs and cold-flame sconces; worgen banners, armour, candelabras, a coffin and overturned furniture; a dark red
  runner along the flagstones with cracked stones and bones in front.
- **Blackfathom Deeps:** a flooded teal cavern with the drowned temple's great arch (a crescent keystone, a glowing pool
  inside) and broken columns; fluted columns, a fallen priestess of Elune, kelp, coral and glowing mushrooms; drowned
  flagstones with glowing puddles and a step down to submerged sand.
- **Gnomeregan:** riveted steel walls, girders, a pipe bundle, gauges, lamps and two meshing brass cogs, with vents leaking
  a faint green glow; pipe runs with valves, a broken robot, toxic drums, a control panel and a boiler; a bar-grate walkway
  with hazard edging and a puddle of green ooze, then dark deck plates.
- **The Proving Grounds:** a torchlit grandstand with its crowd under a dusk sky, Stormwind banners and the royal box; the
  arena wall with shields, a gatehouse, braziers, training dummies, weapon racks and target butts; raked sand with a chalk
  start line, footprints and straw.
- **Ragefire Chasm (#69):** faceted basalt lit red from below, stalactites, thin lava veins and a lava fall pouring from a
  cleft (floor 1's landmark), an opening onto the lava lake with crust plates and rising embers; basalt columns, the
  Searing Blade's altar with a burning brazier between two cult standards, cooled lava boulders with glowing seams,
  obsidian shards and trogg bones; cracked basalt plates with a crusted lava channel behind the feet line and ash drifts.
- **The Stockade (#69):** grey-brown ashlar with damp streaks, four barred cells in round-arched recesses (the first one's
  door torn open and hanging, floor 1's landmark), torches in iron brackets, chains with shackles; the stocks, an overturned
  table and bench, the riot's barricade of crates under a Defias banner, straw heaps, buckets, a toppled weapon rack and
  barrels; flagstones with an iron drain grate, blown straw and a puddle with a torch glint.
- **The Scarlet Monastery (#85):** one module a wing (`tools/art/stage/scarlet_*.py`, shared pieces in `scarlet_kit.py`): the
  Graveyard at night under the monastery's spires, with graves and a crypt; the Library's dark stacks and arched windows;
  the Armory's weapon racks and forge glow; the Cathedral nave with its stained glass, pews and red runner.
- Speeds: far 0.25, middle 0.6, floor 1 (the battle prototype's ratios). The floor moves one stage width (400 px) per
  walk, so the far wall moves 100 px and the props 240 px.
- The stage's light black shade covers only the plain tinted stage. Painted scenery shows at full strength: it is dark
  where text sits, and the hit numbers read the same with or without the shade over it.

## Stages inside dungeons (#64)

PAD's main progression is Stage Dungeons: short dungeons whose sub-stages open one after another, each paying a Magic
Stone on its first clear (`docs/research/pad_progression.md` 1.2, 1.3). Each chain dungeon here is now a list of stages
(`Content/Dungeons.lua` `stages`, rules in `Core/Stages.lua`):

- **The lead-up stages** are short runs of 3 floors with their own enemies, rewards and recommended level. Stage N+1 opens
  when stage N is cleared; the first stage opens with the dungeon.
- **The main stage** is the last one: the dungeon exactly as it was, with its floors, rewards, medals, Heroic, trophy and
  score untouched. It opens when the stage before it is cleared, and its first clear opens the next dungeon, as before.
  A cleared main stage keeps every lead-up stage of its dungeon open, so nothing earlier can be locked behind it.
- **First clear of a lead-up stage:** its own first-clear XP and gold, 1 Candle (Economy's first-clear source), a 100%
  boss recruit chance and the news line "Next stage open". No medal, trophy or dungeon unlock. Replays pay floor and stage
  rewards like any run. Every victory still adds contract progress and counts for the first win of the day.
- **Saved per stage:** clears and best turns (a continued run sets no best). Medals stay on the main stage.
- **Recruits drop as before.** The lead-up stages reuse their dungeon's own enemies, so they drop the same recruits as
  the main stage. The 23 new enemies (named below) recruit nothing, so the Book and the contracts list stay true.
- **Heroic** is the main stage's only.
- **Save v10:** every lead-up stage of a dungeon a save had already cleared is back-filled `{ clears = 0, backfilled = true }`:
  open (so the chain and the main stage stay reachable and the card keeps playing the main stage) but not cleared. The
  migration grants nothing, and Rank counts none of it. Each back-filled stage still pays its first clear, with its 1
  Candle, XP, gold and 100% boss recruit, on the player's first real win; that win replaces the mark with a real clear
  and does not announce "Next stage open" again. Home shows these stages as open with "First clear: 1 Candle", as for a
  new player. So a veteran can reach all 233 one-time Candles (71 before wave 4, 102 before the zones, 123 before wave 7, 153 before
  wave 9), the 38 stage Candles included. An open dungeon that was not
  cleared starts at its first stage. A run in progress plays on as the main stage.

**Home.** A dungeon card shows its progress as a chip at the start of its info line ("Stage 2/4"). The card plays its
current stage, the first not cleared (the main stage once all are): the info line names it, the drops are that stage's,
and its state line says what the first clear pays. Clicking the chip expands the card into its stage list, which covers
the dungeon list until the chip is clicked again. Each row has the stage number (a tick once won; a veteran's back-filled stage has none), name, floors,
recommended level, best turns or what its first clear pays, and Start, Replay or Locked; the main stage's row carries the
medals. The Heroic face has no chip. The battle header and the results title name a lead-up stage ("Westfall: Jangolode
Mine"), and "Next:" names the next stage of an open dungeon.

| Dungeon | Stages (recommended level) | New enemies, all from shipped art |
|---|---|---|
| Elwynn Forest | Northshire Valley (1), Fargodeep Mine (1), Crystal Lake (1), Elwynn Forest | Defias Thug (Northshire elite), Kobold Tunneler, Goldtooth (Fargodeep boss), Murloc Lurker (Crystal Lake elite) |
| Westfall | The Molsen Farm (4), Jangolode Mine (5), The Longshore (6), Westfall | Harvest Watcher (Molsen Farm elite), Old Murk-Eye (Longshore boss); Jangolode Mine ends on the Defias Watchman |
| The Deadmines | The Mine (9), The Goblin Foundry (10), Ironclad Cove (11), The Deadmines | Mine Spider; Rhahk'Zor ends the Mine; Sneed's Shredder and Gilnid in the Foundry; Mr. Smite, then Captain Greenskin with Cookie in Ironclad Cove |
| Shadowfang Keep | The Courtyard (14), The Halls (15), The Tower (16), Shadowfang Keep | Wailing Guardsman, Tormented Officer, Deathsworn Captain (Courtyard elite), Razorclaw the Butcher (Courtyard boss), Shadowfang Wolfguard, Odo the Blindwatcher (Halls boss), Slavering Worg, Lupine Horror, Fenrus the Devourer (Tower boss) |
| Blackfathom Deeps | The Forgotten Pool (20), Blackfathom Deeps | Aku'mai Snapjaw (elite), Old Serra'kis (boss) |
| Gnomeregan | Hall of Gears (23), Gnomeregan | Mechanized Sentry (boss, throws bombs) |
| Razorfen Downs | The Gong (35), The Bone Pile (36), Glutton's Run (37), Razorfen Downs (38) | Tuten'kash, Mordresh Fire Eye, Glutton, Amnennar the Coldbringer |
| Uldaman | The Dig (37), The Map Chamber (38), Hall of Crafters (38), Uldaman (39); one level lower since the wave 9 balance | Revelosh, Ironaya, Obsidian Sentinel, Ancient Stone Keeper, Galgann Firehammer, Grimlok, Archaedas |
| Zul'Farrak (#91) | The Basilisk Pit (40), The Troll Graveyard (41), The Sacred Pool (41), Zul'Farrak (42) | Antu'sul, Theka the Martyr, Witch Doctor Zum'rah, Hydromancer Velratha, Gahz'rilla, Nekrum and Sezz'ziz, Sergeant Bly, Chief Ukorz Sandscalp |
| Maraudon (#91) | Foulspore Cavern (43), The Wicked Grotto (44), Earth Song Falls (44), Maraudon (45) | Noxxion, Razorlash, Lord Vyletongue, Celebras the Cursed, Landslide, Tinkerer Gizlock, Rotgrip, Princess Theradras |
| The Proving Grounds | one stage | |

Choices against the issue's sketch (kept on purpose):

- The main stages keep their floors and recommended levels, so their balance rows stay exactly as tuned (the sim's
  adventurers are pitched at the recommended level). The Deadmines' bosses are not folded out of its main stage: The Mine
  and The Goblin Foundry meet Rhahk'Zor and Gilnid first, and the full run meets them again.
- Elwynn's lead-up stages are all level 1, because Elwynn's main stage is level 1 and a stage is never harder than the
  dungeon it leads up to. Westfall's run 4 to 6 before its 7, and so on up the chain.

**One-time Candles:** 60 (see "Candles"), 12 draws at 5. The 14 lead-up stages add 14 to the 46 from before.

**Pacing.** Lead-up stages are easier than their main stage, for every squad (`bash tools/sim/par.sh 30 160 stage`, 30
runs a row, at the stage's level with the team the dungeon's own rows use: Elwynn and Westfall plain, the Deadmines with
its helper, Shadowfang and later evolved with a helper):

| Stages | Win % (murloc / kobold / peon) | Main stage target |
|---|---|---|
| Elwynn (3) | 100 / 100 / 100 each | 98 to 100 |
| Westfall (3) | 100 / 100 / 100 each | 95 to 100 |
| The Mine, Foundry, Ironclad Cove | 100 / 100 / 100, 100 / 97 / 100, 100 / 100 / 97 | 85 to 95 |
| The Courtyard, Halls, Tower | 97 / 97 / 97, 97 / 100 / 83, 100 / 100 / 83 | 70 to 85 |
| The Forgotten Pool | 90 / 100 / 87 | 65 to 80 |
| Hall of Gears | 100 / 80 / 97 | 60 to 80 |

A stage takes 3 to 9 turns; its last floor 1 to 4.5. A stage floor pays an eighth to two fifths of a main floor's XP (Elwynn 5 or 10
against 40, Westfall 20 or 25 against 70, Gnomeregan 80 against 210). On first clears alone Elwynn's stages take a new player from
level 1 to 3, and Westfall's main stage is reached at level 8, the Deadmines' at 12 and Shadowfang's at 18, about the recommended
levels the main stages are tuned at. (That was before #69. With Ragefire Chasm's trimmed first clears between Westfall and the
Deadmines the main stages are reached at 8.2, 13.9 (the Deadmines) and 18.8 (Shadowfang); the Stockade's first clears, between
Blackfathom (22.4) and Gnomeregan, bring Gnomeregan's main stage to 30.2 against its recommended 24. See "Ragefire Chasm and the
Stockade".)

Replays the sim does not see: The Mine ends on Rhahk'Zor, so his 25% repeat drop can be farmed in a shorter run than the whole
Deadmines, and every stage win adds 1 contract progress like any other victory. Both are kept on purpose: a 3-star recruit is
still a long farm, and short wins feeding the contract fit PAD's quick stamina runs. The stage names Northshire Valley,
Fargodeep Mine, Crystal Lake, The Molsen Farm and Jangolode Mine come from the research; The Longshore, The Goblin Foundry,
Ironclad Cove, The Forgotten Pool and Hall of Gears are Classic place names from memory, not from repo data.

## Ragefire Chasm and the Stockade (#69)

Two Classic dungeons join the chain where their mobs' levels fit (`docs/research/pad_progression.md` 4.4): **Ragefire
Chasm** after Westfall (recommended 9; Classic mobs 13 to 16) and **the Stockade** after Blackfathom Deeps (recommended 23;
Classic mobs 23 to 29). Westfall now opens Ragefire Chasm, which opens the Deadmines; Blackfathom opens the Stockade, which
opens Gnomeregan. Each is a stage chain like the others (#64). Their content is in `Content/RagefireStockade.lua`, their
dungeon entries in `Content/Dungeons.lua`.

| Dungeon | Stages (recommended level) | Bosses | Recruit | Trophy |
|---|---|---|---|---|
| Ragefire Chasm | The Trogg Tunnels (8), The Searing Blade's Den (8), Ragefire Chasm (9) | Oggleflint, Jergosh the Invoker, then Bazzalan and Taragaman the Hungerer on the main stage | Molten Elemental (2 stars, Fire/Nature), 15% from the Molten Elemental | Searing Blade Grimoire: the Twilight Flamecaller becomes the Twilight Invoker |
| The Stockade | The Long Hall (22), The East Cells (22), The West Cells (23), The Stockade (23) | Targorr the Dread, Kam Deepfury, Hamhock, then Dextren Ward and Bazil Thredd on the main stage (elite Bruegal Ironknuckle) | Defias Insurgent (2 stars, Holy), 15% from the Defias Insurgent | Warden's Key Ring: the Defias Conjurer becomes the Defias Ringleader |

- **Enemies.** 23 new definitions, 12 in Ragefire and 11 in the Stockade, every display verified by
  `tools/extract/build_assets.py`. Five are new meshes (the Earthborer's worm, Bazzalan's satyr, Taragaman's felguard,
  Targorr's light orc warrior, Hamhock's ogre mage); the rest use meshes we already ship, and the Searing Blade Warlock
  brings the verified voidwalker. Colours follow their Classic spells (see "Lore liberties"). Bosses recruit nothing.
- **Cell doors (the Stockade).** Every prisoner opens by locking 2 orbs (*Cell Door*, a preemptive). A match frees a locked
  orb as always, and every lock still on the board opens when the floor is cleared ("The cells open", the dungeon's `cells`
  rule). Below half HP Bazil Thredd locks 6 orbs (*Lockdown*). The Defias Insurgent's *Jailbreak* and the Purification
  Draught unlock every orb, and the card's tip and a first-floor hint say so.
- **Ragefire Chasm** brings poison (Curse of Agony, Immolate, Deadly Poison), Curse of Weakness and Taragaman's *Fire Nova*,
  a x2.6 hit on a 3-turn countdown. Its Heroic uses the restless rule: every countdown is 1 shorter.
- **Save v11.** A profile past an inserted dungeon (the dungeon before it cleared, or the dungeon after it already open)
  finds it open at its first stage. Nothing is granted and no stage record is written, so every first clear, Candle, medal
  and trophy is still there to win, and Rank counts none of it. Nothing the profile had open closes, and a run in progress
  plays on.
- **One-time Candles.** 19 more than the 71 before: 6 from two first clears, 8 from medals, 5 from lead-up stages. With the
  daily dungeons (#67) and Feats (#68) the total was 102, and 123 with the five zones of #70 (see "Candles").
- **Levels on the way (the XP trim; lifted by #83).** With the long game's XP curve the trim below is no longer needed and is gone: a repeat main-stage run pays 525 XP, between Westfall's 470 and the Deadmines' 860, and its stages 135 and 144 (see "Progression and rewards"). As first written Ragefire paid 1,330 XP on first clears (195 and 205 for its stages,
  930 for the main stage), which took a new player from Westfall (level 10.8) to 14.5 at the Deadmines' first stage and 16.1 at
  its main stage, against 10.8 and 12.9 before. The lead's call at integration: a new player should reach the Deadmines at
  about 12 to 13 again. Ragefire now pays 387 XP on first clears: The Trogg Tunnels 57 (3 floors x 9, boss 13, first clear 17),
  The Searing Blade's Den 60 (9, 14, 19) and the main stage 270 (5 floors x 25, boss 45, first clear 100), each about 29% of
  what it was, so the stages keep their share of the main stage. First clears alone (`xpToNext(level) = 30 x level`, every
  team member) now reach The Mine at level 12.0 and the Deadmines' main stage at 13.9. The Deadmines' own lead-up stages pay
  710 XP, about two levels, so the two cannot both sit inside 12 to 13; a smaller total (about 230) would bring the main stage
  to 13.5 but pay less a stage than Elwynn's. A repeat Ragefire run now pays 170 XP against Westfall's 470: Ragefire is for its
  recruit, trophy and Candles, and Westfall stays the better XP farm at that level. Rank EXP follows the same base XP. The
  win rates do not move (every sim row sets its level).
- **Stage art brightness (wave 4).** Ragefire was the darkest stage behind hit numbers (`tools/art/stage_drafts.py`, the hits
  zone's mean luma 25 / 25 / 29 at cameras 0 / 400 / 1300, against 28 to 43 elsewhere). The far layer's ambient light went from
  (158, 112, 102) to (206, 146, 132): 28 / 29 / 33, with the 98th percentile unchanged (112 / 89 / 101), so the lava is no
  brighter and only the basalt lifts. `python -I tools/art/make_stage.py ragefire_far` regenerates it byte for byte.

**Pacing** (`bash tools/sim/par.sh 30 160 "ragefire|stockade|trogg_tunnels|searing_den|long_hall|east_cells|west_cells"`, and
`"ragefire heroic|stockade heroic"`). `docs/research/pad_difficulty.md` sets no band for these two, so their targets are taken
from their neighbours: Ragefire 90 to 97 (between Westfall's 95 to 100 and the Deadmines' 85 to 95) with the squad and its
recruit at L9, the Stockade 60 to 80 (Blackfathom 65 to 80, Gnomeregan 60 to 80) with the evolved leader and recruit at L23.
Every older row of the default and Heroic tables is byte-identical to 7e9e774. The new rows come after them and draw their
adventurers from the chain with the two dungeons in it. The enemies carry the first draft's stats x1.15 HP / x1.1 ATK in
Ragefire and x1.25 / x1.2 in the Stockade, set with `DUNGEON_MULT`: at x1 Ragefire's recruit rows won 100 / 100 / 100 and the
Stockade's evolved rows 97 / 97 / 80; at x1.3 / x1.2 Ragefire fell to 87 / 93 / 87, and at x1.35 / x1.25 the Stockade to
83 / 60 / 60.

| Row (Murloc / Kobold / Peon) | Win % | Turns per win |
|---|---|---|
| Ragefire L9, squad and recruit (the target) | 93 / 90 / 100 | 10.9 / 11.7 / 11.2 |
| Ragefire L8 and L10, squad and recruit | 93 / 93 / 90 and 100 / 93 / 97 | 10.6 to 11.8 |
| Ragefire L9, squad alone | 67 / 70 / 87 | 12.2 / 14.1 / 11.7 |
| The Stockade L23, evolved leader and recruit (the target) | 83 / 60 / 83 | 9.6 / 17.2 / 13.4 |
| The Stockade L22 and L24, evolved | 83 / 67 / 77 and 87 / 53 / 83 | 9.5 to 16.6 |
| The Stockade L23, leader not evolved | 73 / 3 / 27 | |
| Ragefire's stages | 100 / 100 / 100 each | 3.7 to 6.0 |
| The Long Hall, the East Cells, the West Cells | 97 / 100 / 90, 100 / 100 / 100, 97 / 80 / 87 | 4.6 to 9.0 |
| Heroic Ragefire L14 and L16, evolved | 60 / 70 / 47 and 60 / 87 / 60 | 9.3 to 11.4 |
| Heroic Stockade L25, evolved | 90 / 43 / 70 | 10.1 / 17.0 / 12.8 |

Turns per floor sit inside the research's ranges (a normal floor 1.3 to 2.8, an elite or mid boss 2.0 to 3.2, the last boss
2.5 to 4.8). A squad alone in Ragefire sits up to 23 points under the band, as the Deadmines' squads alone do (73 / 83 / 57).
In the Stockade the squads spread as they do in Gnomeregan (93 / 57 / 73): the Murloc squad meets its two-colour x3 easily
and the Kobold squad's Fire-only damage is slow. Without the evolved leader the Kobold and Peon squads hardly win (3 and 27),
which the card's "Best with an evolved leader" says. The Heroics: Ragefire x2.4 / x1.8 (x2.7 / x2.0 put the evolved
leaders at 30 to 43 at L14; the Deadmines' Heroic is x2.35 / x1.95); the Stockade x1 / x1 with The Riot carrying it, like
Gnomeregan's Heroic (80 / 43 / 67).

## Wailing Caverns (#76)

The Druids of the Fang and their deviate beasts, in the caves under the Barrens. The dungeon sits in the chain after
**Shadowfang Keep** and before **Blackfathom Deeps**, recommended at 20, and like its neighbours it is tuned against
evolved leaders with a helper (`hard`). Shadowfang now opens Wailing Caverns, and Wailing Caverns opens Blackfathom. Its
content, its dungeon entry included, is in `Content/WailingCaverns.lua`; `Content/Dungeons.lua` only lists it in
`ns.DungeonOrder` and points Shadowfang's `unlock` at it.

Placement differs from `docs/research/pad_progression.md` 4.4, which put it at about 14 to 15 (between the Deadmines and
Shadowfang). Issue #76 places it between Shadowfang (18) and Blackfathom (22), the range of its Classic mobs' upper half
(19 to 22), and that is what the game does.

| Stage (recommended level) | Floors | Elite and boss |
|---|---|---|
| The Cavern Mouth (18) | raptors and Druids of the Fang; deviates in the stream | **Kresh** (elite, Snap and a shell), **Lady Anacondra** (Thorns Aura, Sleep on two members, Healing Touch below half) |
| The Serpent Pools (19) | crocolisks and vipers in the green water | **Skum** (elite, Chained Bolt), **Lord Pythas** (Thunderclap cuts ATK, Sleep, enrages at half) |
| The Fanglords' Den (19) | druids at their rites, ravagers, a shambler | **Deviate Faerie Dragon** (elite, the rare; Faerie Fire cuts RCV), **Lord Cobrahn** (Serpent Form at 30%) |
| Wailing Caverns (20) | 5 floors | floor 2 **Verdan the Everliving** (*Grasping Vines* lock 3 orbs, enrages at half), floor 4 **Lord Serpentis** (Sleep, Healing Touch, enrages at half), floor 5 **Mutanus the Devourer** (*Devour* x2.2 on a 3-turn countdown, Naralex's Nightmare binds two, Terrify swaps the leader below half), with **Naralex's Awakening** |

- **Snake forms (a transform telegraph).** Below half HP a Druid of the Fang (Lord Cobrahn below 30%) turns its next intent into
  *Serpent Form*, a 2-turn countdown like any telegraph ("Serpent Form: becomes a serpent, ATK x1.3"). When it lands the druid
  becomes a serpent: its model changes where it stands, its ATK rises x1.3 and it bites with poison from then on. The enemy
  action is `transform { form, atkMult }`; an enemy's `forms[form]` gives the display and the pattern (Core/Combat.lua). It
  happens once, draws no RNG, and `e.form` is saved with the run (a form its definition lacks is dropped on load).
- **Naralex's Awakening.** Mutanus's floor has `song = { turns = 6, below = 0.5 }`. When it spawns, the Disciple of Naralex
  stands at the stage's left edge and sings: a chip on the team HP bar and a label under him count the turns left. After
  every move the team survives with Mutanus still standing, the count goes down by 1 if the team's HP is at half or more,
  and holds ("The song falters") if it is lower. At 0 Naralex wakes ("Naralex wakes!") and every enemy left on the floor is
  banished: it falls without a drop roll, and the floor clear wins the run with every reward, the first clear's included.
  Killing Mutanus first wins it the usual way; a move that clears the floor never reaches the song, a team that falls on
  the last count loses, and actives and supplies (no turn passes) never tick it. The state is `run.status.song = { left,
  turns, below }`, set by `Run.startSong` and counted by `Game.tickSong`; it survives a /reload and a continue, and a
  malformed one is dropped on load. It reuses the countdown idea from the enemies' side: the hint, the chip and the singer
  say how to win it.
- **Enemies.** 18 new definitions on 23 new verified displays (`tools/extract/dungeon_assets.json`, each the NPC's Classic
  `ModelId1`, read from the local CASC by `build_assets.py`): the raptors (Deviate Stalker 1746, Deviate Ravager 1747), the
  Deviate Lurker (1752, threshadon), Deviate Crocolisk (2996, crocodile), Deviate Viper (4312, serpent), Deviate Shambler
  (1084) and Verdan (4256, scale 4.5) on bogbeast, the Deviate Dreadfang and Venomwing (3006, 2706, wind serpent), the Deviate
  Faerie Dragon (1267), Skum (4203, thunder lizard), Kresh (5126, sea turtle), Mutanus (4088, murloc, scale 4), and the night
  elves: the Druid of the Fang (4211), Lord Cobrahn, Lord Pythas, Lord Serpentis (4213 to 4215) and Lady Anacondra (4313, the
  first night elf female display we ship). The forms: a druid's serpent wears the Deviate Moccasin's display (4305), Lord
  Cobrahn's the Classic Cobrahn Snake Form (4435). The Disciple of Naralex is the tauren druid (1941, taurenmale_hd); Naralex
  (4216) and Boahn (4212, the Fanglord) are night elves. Every model file was in the local client; no substitute was needed.
- **Recruit and trophy.** The **Druid of the Fang** (2 stars, Nature/Shadow, Humanoid) drops at 15% from the Druid of the Fang
  on the first lead-up stage and on the main stage; *Healing Touch* heals 25% of max HP and cures poison (the caverns' answer);
  *Fang Rites*: Nature HP x1.2, ATK x1.5. Mutanus's **Glowing Shard** (the first clear's trophy) evolves it into the
  **Fanglord** (3 stars, level 12 and 1,200 gold; on Boahn's display): *Serpent Aspect* (Nature ATK x1.5 for 2 turns and 3
  Shadow orbs), *Lords of the Fang* (Nature HP x1.3; Nature humanoids and beasts ATK x2, x3 at 2 or more separate Nature
  combos; the family scope keeps a Lord of the Pack pair at x10 before the x8 cap). Bosses recruit nothing.
- **Medals and Heroic.** Cleared 225, Swift 14 turns (375, the pooled p25 of the medals sim), Restricted *No healers* (375), the Heroic medal 775. The Heroic,
  *Waking Nightmare*, reuses the Deadmines' fog rule (every move 1 second shorter; its one-time hint has its own flag,
  `heroic_nightmare`) with x1.2 HP and x1.15 ATK; the Venomwing opens by spitting 3 Poison orbs and Lord Serpentis in a 3x2
  cloud of mist.
- **Save v12.** A profile already past Wailing Caverns (Shadowfang cleared, or Blackfathom open) finds it open at its first
  stage, with no clear and no stage record. Nothing is granted, nothing it had open closes, and a run in progress plays on.
  (A save from before v8 reaches it through v8's rule, which opens the dungeon a cleared one opens today: a v7 save that beat
  Shadowfang finds Wailing Caverns open and Blackfathom still to win.)
- **One-time Candles.** 10 more: 3 for the first clear, 4 medals (Heroic included), 3 lead-up stages. The total is 153 with #77's 20 (see "Candles").
- **Levels on the way (lifted by #83).** With the long game's XP curve the trim is gone: a repeat main-stage run pays 1,280 XP, between Shadowfang's and Blackfathom's, and the stages 270 to 295. As it was: trimmed from the start, like Ragefire Chasm's after wave 4: first clears pay 515 XP (the stages 65,
  67 and 73, the main stage 310: 5 floors x 30, boss 50, first clear 110), so first clears alone (`xpToNext(level) = 30 x
  level`) reach The Cavern Mouth at 21.7 (Shadowfang's main stage pays 1,730), the main stage at 22.0, and Blackfathom's
  Forgotten Pool and main stage at 22.5 and 23.2 (21.7 and 22.4 before). A repeat main-stage run pays 200 XP against
  Shadowfang's 1,180: the caverns are for the recruit, the trophy and the Candles.
- **Stage art.** `tools/art/stage/wailing_caverns.py`: mossy green rock, a dark vault with dripping stalactites and hanging
  vines, glowing fungus, the great steaming fissure at x 214 (floor 1's landmark), the opening onto the underground lake;
  a steam vent mound breathing a plume, stalagmites, giant cave mushrooms, mossy boulders, root curtains, serpentbloom and
  ferns; a wet mossy floor with a green stream (ragged banks, stones) behind the feet line. Seams 0.61 / 0.32 / 1.35; the
  hits zone's mean luma is 43 / 38 / 33 at cameras 0 / 400 / 1300 (Ragefire's 28 / 29 / 33 is the darkest we ship). `python -I tools/art/make_stage.py wailing_caverns` regenerates it byte for byte.

**Pacing** (`bash tools/sim/par.sh 30 160 "wailing_caverns|cavern_mouth|serpent_pools|fanglords_den"` and `"wailing_caverns
heroic"`). `docs/research/pad_difficulty.md` has no band for it, so the target comes from its neighbours: Shadowfang 70 to
85 and Blackfathom 65 to 80, so 65 to 85 for the evolved leader with a helper at 20. Each squad's helper is its Shadowfang
helper. Every older row of the default and Heroic tables is byte-identical to 9ac6aed; the new rows come after them. The
first draft (Shadowfang-like stats) won 100 / 100 / 97 with 81 to 96% HP left; the main stage's enemies then took x1.4 HP and
x1.35 ATK, Verdan x0.6 / x0.9 of that (his vines and heal made the Peon squad's floor 2 a wall: Grasping Vines went from 4
locks to 3 and his heal came out) and Mutanus x1.45 / x0.88 (so killing him takes about as long as the song, and the song
decides some runs). `DIAG=1` counts the wins Naralex ended: 9 of 27, 6 of 25 and 4 of 23 at L20.

| Row (Murloc / Kobold / Peon) | Win % | Turns per win |
|---|---|---|
| L20, evolved leader with the helper (the target) | 90 / 83 / 77 | 15.1 / 19.2 / 16.1 |
| L18 and L22, evolved | 73 / 77 / 60 and 87 / 83 / 80 | 15.0 to 19.8 |
| L20, leader not evolved | 53 / 23 / 10 | |
| The Cavern Mouth L18, the Serpent Pools L19, the Fanglords' Den L19 | 100 / 100 / 100, 100 / 100 / 93, 100 / 100 / 100 | 6.0 to 10.2 |
| Heroic L22 and L24, evolved | 77 / 60 / 47 and 90 / 60 / 47 | 14.6 to 20.2 |

Turns per floor sit in the research's ranges (a normal floor 1.7 to 3.5, mid bosses 2.5 to 4.3, Mutanus 5.0 to 6.1 with the
song). The squads spread as they do in Gnomeregan and the Stockade: the Murloc squad's 90 is 5 over the band (inside the
sim's noise of about 8 at 30 runs, like Shadowfang's murloc* 93), and the Peon squad's many colours suffer most from the vines. The Heroic is x1.25 / x1.2 since #83 (2-stars grow past 20 now; it was x1.2 / x1.15: x1 / x1 won 87 / 80 / 77, x1.3 / x1.2 67 / 43
/ 40); the Murloc squad's 90 at L24 is over the band's 85 by about the sim's noise.

## Daily dungeons (#67)

PAD's daily pull comes from its weekday dungeons: one material a day, plus coin and XP days (`docs/research/pad_progression.md`
1.5). Ours are the Elemental Invasions. One daily dungeon is live at a time, from one daily reset to the next, and Home shows it at
the top with the time left. The rules are in `Core/Daily.lua`, the content in `Content/Dungeons.lua`'s daily block and the
enemies in `Content/Enemies.lua`'s.

| Day | Daily | Enemies (verified displays) | What it is for | Scenery |
|---|---|---|---|---|
| Monday | Fire Invasion | Living Ember, Blazing Imp, Searing Whelp; boss Flamewaker Herald | Cinder Shards | Ragefire Chasm |
| Tuesday | Frost Invasion | Tidal Surger, Icefin Raider, Brinecaller Siren; boss Frostwave Lord | Rime Pearls | Blackfathom Deeps |
| Wednesday | Nature Invasion | Rumbling Earth, Emerald Whelp, Gale Spirit; boss Earthshaker | Wildheart Seeds | Elwynn Forest |
| Thursday | Holy Invasion | Crackling Gale, Scarlet Zealot; boss Skyfury Tempest | Dawn Crystals | Westfall |
| Friday | Shadow Invasion | Void Invader, Fel Stalker, Shadow Temptress; boss Void Reaver | Grave Dust | Shadowfang Keep |
| Saturday | Treasure Goblin's Vault | Goblin Coinbearer, Vault Shredder; boss Treasure Goblin | gold | Gnomeregan |
| Sunday | Darkmoon Faire | Darkmoon Carnie, Whack-a-Gnoll, Tonk Pilot; boss Sayge | creature XP x2, x3 in the Faire's week; a tome (#87) | The Proving Grounds |

- **The day** is the daily reset period. The UI hands the core the server clock and the client's daily reset (`UI.Data.clock`,
  the clock the Candles use; 15:00 UTC when the client gives none), and the period's date is the UTC date of the reset that
  opened it. Resets fall in the server's morning in every region, so that is the server's date too. Until Monday's reset, on
  Monday morning, Sunday's daily is still live.
- **Two tiers**, each its own one-stage dungeon (`invasion_fire_lesser`, `invasion_fire_greater`, ...) that is not on the
  dungeon list and never a chain step: **Lesser** (2 floors, recommended level 9) opens with a Westfall clear, **Greater** (3
  floors, level 20) with a Shadowfang Keep clear (`ns.DailyGates`). The levels are those of the Deadmines' first stage and the
  Forgotten Pool, the content each clear opens. The Vault has two floors in both tiers. The issue asked for tiers on weekdays;
  the weekend has them too, so a level 9 team and a level 20 team both have a run there.
- **No stamina.** A daily can be run any number of times while it is live. Each win is a normal victory: 1 contract progress,
  Rank EXP and the first win of the day. A daily has no medals, Heroic, trophy or unlock.
- **First clear.** Each tier pays its own first-clear XP and gold. The daily's 1 Candle is paid once, ever, on its first win of
  either tier (key `clear:<daily>`, guarded by both tiers' clears, so a later week never pays it again): 7 one-time Candles.
- **Drops.** An invasion's floors drop the day's essence: 50% a floor on Lesser and 75% on Greater, on every run, first clears
  included, on a stream of its own. It takes the place of a repeat clear's 20% random material. Idols of Awakening roll as on
  every run (75% a floor), which already gives the issue's chance of an Idol. The daily enemies recruit nothing.
- **The Vault.** Its goblins only count their loot and hide behind it (a wait and a 50% shield) and never strike. A repeat run
  pays 800 gold on Lesser and 2,140 on Greater, against 110 and 265 for an invasion. It uses a goblin display we ship: the
  Treasure Goblin's own model has no display id (research 4.9).
- **The Faire** multiplies the creature XP a run pays: x2, and x3 in the Faire's own week (the first seven days of the month, as
  WoW's Faire opens on the month's first Sunday). Rank EXP stays the run's base XP. Rested's +50% comes first and is then
  multiplied. The run keeps the multiplier it started with. **The Faire's tome (#87):** the first win of the day on the Greater
  tier also drops a Greater Tome of Knowledge, a Grand Tome in the Faire's own week, from Adventurer Rank 50 (`Core/Tomes.lua`:
  `faireItems`, once a day, recorded in `profile.faireTomeDay`). The Lesser tier pays none, since a tome is many levels at the early curve.
- **The reset.** A run begun before the reset plays on after it and pays. A Start after the reset is refused ("That daily has
  left").

**Home.** The banner sits in the Continue banner's place, so it gives way while a run is in progress, and shows from the first
Elwynn clear. It has the daily's icon, its name in its element's colour, what it is for ("Cinder Shards", "lots of gold",
"double creature XP"), and the time left ("7h 12m left"); before Westfall it says "opens after Westfall". Clicking it opens the
daily's panel over the dungeon list: the name, "Monday's daily. It leaves at the reset, in 7h 12m.", the blurb, the prize line,
a row per tier (floors, level, what the first clear pays, best turns; Start, Replay or Locked) and the week, today lit. The
banner wakes with a timer when its last shown minute runs out (Home runs no OnUpdate) and changes to the next daily at the
reset on its own.

**Scenery.** Each daily borrows a painted stage (`scenery` in its entry; `Content/StageArt.lua` maps both tiers to it). The Fire
Invasion borrows Ragefire Chasm's lava (#69); it used the Deadmines' rock until Ragefire was painted.

**Pacing** (`bash tools/sim/par.sh 30 160 daily`, 30 runs a row; Lesser with the Deadmines' stage teams at level 9, Greater with
the Forgotten Pool's evolved teams at level 20):

| Daily | Lesser: win % (murloc / kobold / peon), turns, HP left | Greater: win %, turns, HP left |
|---|---|---|
| Fire | 100 / 100 / 100, 4.0 to 4.6, 90 to 97% | 100 / 87 / 100, 5.6 to 7.5, 83 to 89% |
| Frost | 100 / 100 / 100, 3.7 to 4.7, 85 to 99% | 93 / 97 / 100, 6.0 to 6.6, 81 to 87% |
| Nature | 100 / 100 / 100, 3.4 to 5.8, 89 to 99% | 100 / 97 / 100, 4.8 to 10.0, 76 to 96% |
| Holy | 100 / 100 / 97, 4.4 to 5.1, 84 to 97% | 93 / 97 / 97, 5.9 to 7.7, 82 to 89% |
| Shadow | 100 / 100 / 100, 4.3 to 5.0, 90 to 97% | 97 / 93 / 100, 5.8 to 7.5, 78 to 88% |
| Vault | 100 / 100 / 100, 4.7 to 5.3, 100% | 100 / 100 / 100, 3.2 to 6.0, 100% |
| Faire | 100 / 100 / 100, 4.2 to 4.5, 93 to 99% | 93 / 93 / 100, 5.6 to 8.4, 81 to 89% |

Lesser plays a little easier than The Mine (100% with 86 to 90% HP left) and Greater about like the Forgotten Pool (87 to
100% with 70 to 86%), so a team that has just opened a tier can win it. One enemy definition serves both tiers: the floors'
`scale` and `bossScale` (a boss is otherwise unscaled, `Core/Run.lua`) set each tier's numbers.

## Zones (#70)

PAD's Normal dungeons were many short dungeons with sub-dungeons (`docs/research/pad_progression.md` 4.5). Ours are Classic
zones: each zone is a stage chain of 3 or 4 sub-zones, each a 2 or 3 floor stage with a named rare or quest boss at the end. A
zone sits beside the dungeon chain as optional side content: it opens with a chain dungeon's clear and never blocks or opens
anything. The rules are in `Core/Zones.lua`; part A's content (Loch Modan, Silverpine Forest, Redridge Mountains) is in
`Content/Zones.lua`, part B's (Duskwood, the Wetlands) in `Content/ZonesB.lua`. The zones for levels 25 to 40 (#88) are in
`Content/ZonesC.lua` and `Content/ZonesD.lua` (their own section below).

- **Opening.** A zone opens once the chain dungeon just below its level band has a main-stage clear (`opensAfter`). Nothing
  is written to the save: a veteran's zones are open the moment they load. The first clear that opens one says so on
  Results, on the line that names the dungeon it opened ("New dungeon unlocked: Westfall, and 3 zones"; its tooltip names
  the zones), so the results need no extra line.
- **Stages.** As #64's: stage N+1 opens when stage N is cleared, the card plays the first stage not cleared, and the
  battle header, Results and the Continue banner name the stage. A zone's last stage is a sub-zone too ("Loch Modan:
  Mo'grosh Stronghold"), and once it is won the card keeps playing it.
- **Candles.** Each stage's first clear pays 1 Candle; the last stage pays 1 more for the zone (2), in place of a
  dungeon's 3. A zone holds its stage count plus one: Loch Modan 4, Silverpine Forest 4, Redridge Mountains 5, Duskwood 4,
  the Wetlands 4 (21 in all).
- **No medals, Heroic or trophy.** A zone card has no medal icons and no Normal/Heroic switch. Every win still adds
  contract progress, counts for the first win of the day, and pays Rank EXP.
- **Kept out of the chain.** Zones are not in `ns.DungeonOrder`: the "Next:" line, Feats, the bounty posters, the daily
  gates and the adventurers' frontier stay on the chain. The Book lists each zone as a group after the dungeons, a place
  reads "Silverpine Forest: Ambermill", and zone recruits are in the draw pool and the contract picker's drop list.

**Home.** Once a zone is open, the dungeon chain has its own header and zones are grouped under Eastern Kingdoms
and Kalimdor. A header shows the count, a progress summary and a strip of small icons. A tick means cleared, a gold
edge means ready to play and a dim icon means locked. Hover for the name and prerequisite. Each group has its own
Hide/Show button and saves its fold across a reload. Clicking an icon unfolds its group and scrolls to the card.
With all groups folded, the three headers fit together. Before any zone opens, Home shows the chain alone.

| Zone (opens after) | Stages (recommended level): boss | Recruit |
|---|---|---|
| Loch Modan (Elwynn Forest) | Silver Stream Mine (6): Grizlak; Ironband's Excavation Site (8): elite Magosh, Boss Galgosh; Mo'grosh Stronghold (10): elite Emogg the Crusher, Chok'sul | Stonesplinter Seer |
| Silverpine Forest (Elwynn Forest) | The Dead Field (6): Ivar the Foul; Pyrewood Village (8): elite Moonrage Elder, Nightlash; Ambermill (10): Archmage Ataeric | Dalaran Apprentice |
| Redridge Mountains (Ragefire Chasm) | Lakeshire (12): Bellygrub; Lake Everstill (13): Squiddic; Render's Rock (14): Kazon; Stonewatch Keep (16): elite Tharil'zun, Gath'Ilzogg | Blackrock Shadowcaster |
| Duskwood (the Deadmines) | Raven Hill (16): Eliza; The Rotting Orchard (18): Lupos; Roland's Doom (20): Fenros | Nightbane Shadow Weaver (Shadow, 15% from the Shadow Weavers in Roland's Doom) |
| The Wetlands (the Deadmines) | Menethil Harbor (18): Gobbler; Dun Modr (20): Balgaras the Foul; Grim Batol Foothills (22): Chieftain Nek'rosh | Bluegill Oracle (Nature, 15% from the Oracles in Menethil Harbor) |

- **Levels.** Classic's 10 to 20 for Loch Modan and Silverpine and 15 to 27 for Redridge map to our 6 to 10 and 12 to 16
  (`pad_progression.md` 4.2); part B's Duskwood spans 16 to 20 and the Wetlands 18 to 22. The opener is the last chain
  dungeon below the band: Elwynn Forest (1) for the first two, Ragefire Chasm (9) for Redridge, and the Deadmines (12) for
  Duskwood and the Wetlands (Shadowfang Keep, at 18, is not below the Wetlands' first stage). `tests/zones_test.lua` checks
  the rule for every zone.
- **Enemies.** 44 new definitions in part A and 15 in part B, each on its NPC's own Classic display, verified by
  `tools/extract/build_assets.py`. None is a new mesh; the Dalaran mages, the Blackrock orcs, the Dark Iron dwarves of Dun
  Modr and the Dragonmaw orcs are HD humanoids (a client check). Lupos hunts at the edge of the orchard, Fenros holds the
  mine with the Nightbane, Gobbler raids the harbor from Bluegill Marsh, Balgaras holds the approach to the Thandol Span,
  and the Dragonmaw guard the mountain road. The bosses' telegraphs:
  Chok'sul's *Crushing Blow* and Gath'Ilzogg's *Backhand* (two-turn countdowns), Bellygrub's *Rushing Charge*; below half
  HP Archmage Ataeric's *Polymorph* binds two members for a turn.
- **XP.** Zone first clears pay little, so optional zones barely move the main chain's levels:
  - Loch Modan and Silverpine Forest pay 99 XP each.
  - Redridge pays 264.
  - Duskwood and the Wetlands are trimmed to the same scale: about 190 and 210 by floors and first clears, down from 1,030 and 1,160.
  A new player who plays every zone stage once as it opens reaches Westfall's main stage at level 9.0 (8.1 without zones) and the Deadmines' at 15.0 (13.9). These are first clears alone (`xpToNext(level) = 30 x level`). With the trim, Shadowfang's arrival stays near part A's 19.6, so the zones no longer over-level the chain by about 5. That 19.6 is estimated, not re-measured after the trim.
- **Stage art.** `tools/art/stage/loch_modan.py`, `silverpine.py` and `redridge.py` (the Stonewrought Dam, Shadowfang Keep
  over the pines, Lakeshire's bridge on Lake Everstill); `duskwood.py` (Raven Hill graves under tangled trees and Darkshire
  lanterns) and `wetlands.py` (the Dun Modr ruins beyond a reed bank and a Dragonmaw camp).

**Pacing** (`bash tools/sim/par.sh 30 160 "zone:"`). A zone is never harder than the chain dungeon at its level, so each
row plays with that dungeon's team and arrival: Loch Modan and Silverpine's L6 and L8 stages like Westfall's rows (the
squad alone), their L10 last stages like Ragefire's (with the squad's Westfall recruit), Redridge like the Deadmines' rows
(with the Deadmines recruit). Part B's are played by a player who has reached Shadowfang Keep (Duskwood) or Blackfathom
Deeps (the Wetlands): evolved leader and that dungeon's helper on every stage. Every older row of the default and Heroic
tables is byte-identical to 7087c08.

| Row (Murloc / Kobold / Peon) | Win % | Turns per win | The chain at that level |
|---|---|---|---|
| Silver Stream Mine L6, The Dead Field L6 | 100 / 100 / 100 each | 4.5 to 5.3 | Westfall L6: 97 / 100 / 97 |
| Ironband's Excavation Site L8, Pyrewood Village L8 | 100 / 100 / 100 each | 6.0 to 6.7 | Westfall L8: 100 / 100 / 100 |
| Mo'grosh Stronghold L10, Ambermill L10, with the recruit | 100 / 100 / 100 each | 5.6 to 6.8 | Ragefire L10 with the recruit: 100 / 93 / 97 |
| Lakeshire L12, Lake Everstill L13 | 100 / 100 / 100 each | 4.7 to 6.5 | the Deadmines L12 with the recruit: 90 / 93 / 87 |
| Render's Rock L14 | 100 / 100 / 93 | 6.0 to 6.5 | the Deadmines L14, squad alone: 73 / 93 / 57 |
| Stonewatch Keep L16 | 100 / 93 / 97 | 6.4 to 8.7 | |
| Raven Hill L16, evolved with helper | 100 / 100 / 100 | 4.0 to 6.0 | Shadowfang L18, evolved with helper: 93 / 67 / 70 |
| The Rotting Orchard L18 | 100 / 100 / 97 | 4.3 to 5.9 | |
| Roland's Doom L20 | 100 / 97 / 97 | 6.6 to 7.4 | Shadowfang L20, evolved with helper: 93 / 70 / 87 |
| Menethil Harbor L18 | 97 / 100 / 87 | 4.6 to 5.7 | |
| Dun Modr L20 | 100 / 100 / 97 | 4.4 to 6.8 | |
| Grim Batol Foothills L22 | 100 / 100 / 100 | 6.9 to 9.3 | Blackfathom L22, evolved with helper: 70 / 87 / 70 |

A stage's last floor takes 2.0 to 3.8 turns. The first draft's stats won 100 in every row but one (93) with 79 to 99% HP left; the last
stages then took x1.25 HP and x1.35 ATK (Loch Modan, Silverpine) and x1.2 / x1.3 (Stonewatch Keep), the middle stages
x1.1 / x1.2 (Loch Modan and Silverpine) and x1.15 / x1.3 (Redridge). Chok'sul came down to 5,500 HP and 320 ATK when the
squads alone fell to 67 to 97 at L10.

## Kalimdor (#77)

| Place (opens after) | Stages and bosses | Recruit (15%) |
|---|---|---|
| Durotar (Elwynn Forest) | Valley of Trials (2): Sarkoth and elite Felweaver Scornn. Razor Hill (4): Lieutenant Benedict. Thunder Ridge (5): Death Flayer. Drygulch Ravine (6): Zalazane. | Razormane Scout, at Razor Hill and Drygulch Ravine |
| The Barrens (Westfall) | The Crossroads (8): Takk the Leaper. The Stagnant Oasis (10): Hezrul Bloodmark. The Merchant Coast (12): Baron Longshore. Bael Modan (15): Prospector Khazgorm and elite Hagg Taurenbane. | Kolkar Stormer, at the Stagnant Oasis |
| Razorfen Kraul (the Stockade) | The Thorn Gate (23): Roogug. The Bramblewalk (23): Aggem Thorncurse. Death's Head Hall (24): Death Speaker Jargba. Razorfen Kraul (24): Aggem, Jargba, Overlord Ramtusk, Agathelos the Raging and Charlga Razorflank. | Razorfen Totemic, in all four stages |

#83 lifted the Kraul's XP trim: a repeat main-stage run pays 1,800 XP, between the Stockade's and Gnomeregan's, and the stages 380 to 405; the arrival numbers below are from the flat curve before #83 ("Pacing targets" has the long game's). Durotar pays 130 creature XP across its first clears and the Barrens pays 213. With only main-chain first clears, the
uncapped arrival levels are 6.14 for Durotar, 10.82 for the Barrens, 30.24 for the Kraul's first stage and 30.54 for
its main stage (29.65 and 29.96 before Wailing Caverns' 515 XP joined the chain in wave 7). The Kraul pays 528 XP and
moves arrival at Gnomeregan's main stage from 30.82 to 31.39 on that curve (30.24 to 30.83 before Wailing Caverns).
Measured by winning every main-chain stage once, in order, through the real `Game` commits. The real 3-star cap is 25 throughout both late dungeons. The Kraul's main stage opens Gnomeregan.
A save that already cleared the Stockade or unlocked Gnomeregan finds the Kraul open at its first stage. This repair
keeps the existing save version and leaves the Kraul's rewards to earn. Razorflank's Idol evolves a level 18 Razorfen
Totemic into a Razorfen Earthcaller for 1,400 gold. The Kraul awards Cleared, Swift, Restricted and Heroic medals.

Thorn Wall blocks one column for two moves. The orbs in those cells still match and fall. Aggem, Ramtusk and Charlga
raise a wall as they enter. In Heroic (level 28 since #83; 25 before), enemies enrage below 55% HP and Charlga raises a second wall across
a row. Agathelos enrages at half HP in both modes. The two zones add 5 Candles each. The Kraul adds 10 (3 from its
lead-up stages, 3 from the main stage and 4 from medals).

At 30 runs and 160 sampled paths per turn, all 24 zone rows and 9 Kraul lead-up rows won every run. The Kraul's
main stage won 83% / 77% / 77% at level 24 (Murloc / Kobold / Peon), and Heroic won 73% / 57% / 63% at level 25. Since #83
(level 27, enemies x1.2): 73% / 73% / 73%, and Heroic at 28 67% / 57% / 53%.
Kobold clears took about 26 moves in both modes. Murloc and Peon clears took 12 to 20 moves.

**Kobold pace (wave 7, left as is).** The Kobold squad hits with Fire, and Nature resists Fire: the Thorn Gate's and
Bramblewalk's quilboar, Roogug, Aggem and the first floor's Servitors and Totemics are all Nature, and five of the main
stage's six floors are boss floors. Its per-floor pace matches Gnomeregan's (about 3 moves a normal floor, 5 a boss), where
it also runs slow (21 moves). The walls are not the cause: with every thorn wall removed the main stage took 24.0 moves
instead of 25.5 (30 runs, 160 samples), and Heroic 23.5. Closing the gap would mean recolouring the Kraul's quilboar,
which the lore table ties to Nature, or easing every squad's run. It is the colour wheel at work, as in Elwynn, so the
Kobold squad is left alone and Murloc (Frost) is the Kraul's natural counter.

**Lore liberties.** The stages cover routes through each sub-zone and its approaches. Benedict guards nearby Tiragarde
Keep. Zalazane follows the trail inland from the Echo Isles to Drygulch Ravine. The Merchant Coast borrows a Witchwing
patrol from farther north, and Venture Co. mercenaries and Hagg appear on the southern approach to Bael Modan.
Nature covers scorpids, lightning casters and most quilboar. Curses put Zalazane and Jargba in Shadow. Charlga is Holy
for her healing. Physical fighters use the remaining colours to spread the matchups: the Quilguard and Ramtusk are
Frost, Agathelos and Hezrul Fire, and Takk Shadow.

Durotar's stage shows a sandstone canyon and watch post. The Barrens has dry grass, acacias and a Crossroads watchtower.
The Kraul uses dark bramble arches and lamplight. All three use the existing three-layer parallax and feet line.
The new displays are verified from the local Forever client archive. Zhevra uses the client's unicorn mesh and coat.

## The Scarlet Monastery (#85)

The Scarlet Crusade's monastery in Tirisfal Glades joins the chain after Gnomeregan as four chain dungeons, one per wing,
in Classic's order: the first of the level-30-plus band (wave 9). Gnomeregan opens the Graveyard, the Graveyard the
Library, the Library the Armory and the Armory the Cathedral, which opens #86's Razorfen Downs (wave 9 integration; on
#85's own branch the Cathedral ended the chain). The content, the four dungeon entries included, is in `Content/ScarletMonastery.lua`;
`Content/Dungeons.lua` only lists the wings in `ns.DungeonOrder` and points Gnomeregan's `unlock` at the Graveyard. Each
wing is a stage dungeon like #64's and is tuned against evolved teams with a helper (`hard`).

| Wing (recommended) | Lead-up stages (recommended) | Bosses and elites | Recruit (15%) | Trophy |
|---|---|---|---|---|
| Scarlet Graveyard (31) | The Chapel Graves (30): Ironspine. The Torture Chamber (31): elite Azshir the Sleepless, Interrogator Vishas | floor 2 elite Fallen Champion, floor 3 Vishas (Shadow Word: Pain, Interrogate delays two skills), floor 5 Bloodmage Thalnos (Fire Nova, x2.4 on a 3-turn countdown) | Scarlet Sentry (2 stars, Fire) | Thalnos's Bloodstone: the Scarlet Cavalier |
| Scarlet Library (32) | The Hound Gallery (31): Houndmaster Loksey and two hounds. The Stacks (32): elite Scarlet Chaplain | floor 2 Loksey (Bloodlust), floor 3 elite Chaplain (Power Word: Shield), floor 5 Arcanist Doan: below half an Arcane Bubble that needs 5 combos, then Detonation (x2.6 on a 3-turn countdown) | Scarlet Adept (2 stars, Holy) | Doan's Spellbook: the Scarlet High Clerist |
| Scarlet Armory (34) | The Training Grounds (33): elite Scarlet Protector | floor 2 elite Protector (Hammer of Justice), floor 5 Herod (Whirlwind, enrages at 40%) with two Scarlet Trainees waiting | Scarlet Myrmidon (2 stars, Frost) | Herod's Shoulder: the Scarlet Praetorian |
| Scarlet Cathedral (36) | The Chapel Gardens (35): elite Scarlet Champion. The Inquisitor's Cell (35): High Inquisitor Fairbanks | floor 2 elite Champion, floor 5 Scarlet Commander Mograine (Divine Shield below 30%) and High Inquisitor Whitemane | the bosses: Mograine and Whitemane (3 stars) | Mograine's Might and Whitemane's Chapeau: the 4-star pair |

- **Scarlet Zeal** (the wings' twist, a dungeon field `zeal = { per = 0.15 }`). Each Scarlet enemy hits 15% harder for every
  other Scarlet enemy standing with it: two zealots hit x1.15, three x1.3. The intent's numbers include it and a red chip
  beside the HP bar ("Zeal +30%") shows it. When one falls the others' numbers drop on the same move (`intent` events, no
  RNG), so bringing one down first pays. The Graveyard's undead neither give nor take it, so it starts gently there.
- **Herod's Whirlwind**, a new telegraph: a 3-turn countdown, then three hits and four orbs left spinning for two moves
  (an `attack` with `spin`). When Herod falls his two Scarlet Trainees, waiting at the back, rush in (Classic's trainees).
- **Waiting enemies.** A boss floor's `waiting` enemies stand ghosted at the back with a "Waiting / for <name>" plate: they
  cannot be hit or targeted and do not count down (a delay skips them) until the one they wait for falls. Then they step
  in ("Steps in!") with the intent they waited with, and skip the countdown of the move they arrived on.
- **The Cathedral's two phases.** Whitemane waits at the altar while Mograine fights. When he falls she steps in counting
  down **Scarlet Resurrection** from 2 (enemy action `revive`): bring her down within two moves and he stays down; let it
  land and Mograine rises in his slot at half HP with a fresh pattern ("Mograine rises!"), she casts Deep Sleep on three
  members, and the two fight together with zeal. He rises once, and drops nothing the second time (his first-clear recruit
  was rolled when he fell). Her one-time hint says so. Below 30% Mograine raises Divine Shield (5 combos).
- **Heroics** (the Heroic table above): the Graveyard's restless dead, the Library's fog (and Doan's bubble needs 6 combos),
  the Armory's Battle Fervor (the Blood Moon rule) and the Cathedral's **Fervent Zeal**, a new modifier `zealous` that makes
  the zeal 30% an ally.
- **Medals.** Cleared 325 / 350 / 375 / 400 gold; Swift 10 / 12 / 14 / 16 turns (the three squads' mean p25 at the
  recommended level, plus one); Restricted: no Shadow creatures (the Graveyard), no healers (the Library), at most four
  creatures (the Armory), one family (the Cathedral); the Heroic medals 1,050 to 1,200.
- **Recruits and the pair.** One 2-star recruit a wing, the colour of the Scarlet enemy it drops from, each evolved by its
  wing's trophy into a 3-star form (the #76 and #77 precedent), and the Cathedral's bosses, 3-star like Hogger and Nandos:
  certain on the first clear, 25% after. The Cathedral is the one dungeon with two first-clear trophies (`rewards.trophy2`):
  Mograine's Might makes Grand Commander Mograine and Whitemane's Chapeau Grand Inquisitor Whitemane, both 4-star (#83's
  tier: cap 50, six latent slots). Every Scarlet leader is scoped to the Scarlet family (shown "Scarlet"): his are ATK
  (x3, x3.5 at 5+ combos), hers HP and RCV (x1.6, with ATK x2, x2.75 at 5+ combos), so he leads and she helps; the pair is
  x9.6 before the x8 cap, under the x10 every lead and helper pair keeps (`tests/balance_test.lua`).
- **Save.** No version bump: `Profile.repair` opens the Graveyard, at its first stage, for a save with a Gnomeregan clear.
  Nothing is granted and every first clear, Candle, medal and trophy is still to win.
- **One-time Candles.** 35 more: four first clears (12), sixteen medals (16) and seven lead-up stages (7), and 8 a week
  from the four Heroics. With #86 and #88 the totals are 233 once and 51 a week (see "Candles").
- **Displays.** 36 `tools/extract/dungeon_assets.json` rows, each its NPC's Classic ModelId1 read from the local CASC by
  `build_assets.py`; no substitute. The Scarlet humans are HD humanoids; humanfemale_hd (Whitemane, the Beastmaster, the
  Chaplain, the Protector, the Wizard, the Champion), ghost (the Unfettered Spirit), shade (the Haunting Phantasm) and
  hyena (the Tracking Hound) are new meshes. The trophy forms wear Classic Scarlet NPCs that are not enemies here (the
  Scarlet Cavalier, High Clerist and Praetorian); Grand Commander Mograine wears Grand Crusader Dathrohan's display and Grand
  Inquisitor Whitemane her own (the outfits are a client check, docs/CLIENT_CHECKS.md). The Headless Horseman has no row
  in the Classic dump, so he is left out.
- **Stage art.** One module a wing, `tools/art/stage/scarlet_graveyard.py`, `scarlet_library.py`, `scarlet_armory.py` and
  `scarlet_cathedral.py`, with the shared Scarlet pieces in `scarlet_kit.py` (see "Stage scenery").

**Lore liberties.** Colours follow the Classic spells where there are some: Shadow Word: Pain makes Vishas Shadow, Flame
Spike Thalnos Fire, Holy Smite and Heal the Adept Holy, Crusader Strike and Divine Shield Mograine Holy, Psychic Scream and
Curse of Blood Fairbanks Shadow (an undead Inquisitor). Doan's school is Arcane, which we do not have: he is Frost, so the
Library's bosses differ (Loksey Nature). Fighters with only physical attacks are spread over the colours left so no wing is
one colour (the Torturer and Sentry Fire, the Monk and Soldier Nature, the Myrmidon and Centurion Frost, the Gallant and
Trainee Fire, the Abbot Nature). Ironspine, Azshir and the Fallen Champion are Classic rares, fixed here as a stage boss and
two elites. The stage names The Chapel Graves, The Torture Chamber, The Hound Gallery, The Stacks, The Training Grounds,
The Chapel Gardens and The Inquisitor's Cell describe the places; they are not Classic sub-zone names. The recruits drop
from the wings' trash (bosses recruit nothing but the Cathedral's pair); the trophy forms' names are Classic Scarlet ranks.

**Pacing** (`bash tools/sim/par.sh 30 160 "scarlet|chapel_graves|torture_chamber|hound_gallery|the_stacks|training_grounds|chapel_gardens|inquisitors_cell"`).
`docs/research/pad_difficulty.md` sets the band's targets: the carrying rows are `*e+helper`, every own member evolved
(past 30 a 2-star stops at its cap, and the economy model's teams reach Gnomeregan with every starter evolved). Every older
row of the default table is byte-identical to the base (4bfaf5f, 362 lines); the 81 new rows come after them. The first
draft won 87 to 100 at the later wings' levels; the enemies then took x1.12 HP / x1.08 ATK in the Graveyard, x1.22 / x1.12
in the Library, x1.35 / x1.25 in the Armory (Herod's own HP down a sixth first, for the Kobold squad) and x1.5 / x1.4 in
the Cathedral (Mograine and Whitemane 8% less HP after, for the Peon squad).

| Row (Murloc / Kobold / Peon) | Win % | Turns per win |
|---|---|---|
| The Graveyard L31, every member evolved, with the helper (the target 65 to 85) | 67 / 73 / 83 | 10.4 / 15.0 / 10.3 |
| The Library L32 (60 to 80) | 100 / 73 / 73 | 14.5 / 15.5 / 13.0 |
| The Armory L34 (60 to 80) | 93 / 63 / 83 | 11.0 / 21.5 / 14.7 |
| The Cathedral L36 (60 to 80) | 93 / 73 / 60 | 12.0 / 27.6 / 17.2 |
| One level either side of each | 67 to 100 / 63 to 83 / 50 to 90 | |
| Only the leader evolved (the 2-stars at 30) | 50, 57, 87, 63 / 37, 20, 7, 10 / 23, 30, 23, 13 | |
| The seven lead-up stages | 90 to 100 each | 5.3 to 12.1 |
| Heroic L32, L33, L35, L37 | 67, 90, 93, 87 / 57, 37, 47, 73 / 53, 63, 77, 47 | 9.8 to 27.0 |

The squads spread as they do at Gnomeregan: the Murloc squad's two-colour leader runs over the band in the later wings and
the Kobold squad's Fire takes the most turns (Herod, Loksey's floor, and the Cathedral at 28). The Kobold squad's Library
Heroic (37) is the low corner: Loksey's floor under the fog's shorter move. A team with only its leader evolved, the 2-stars
stuck at 30, mostly loses past the Graveyard: the band asks for evolved starters, a limit break, or the wings' own recruits.

**Hours** (the economy model, `bash scripts/lua.sh tools/qa/review78_economy.lua <squad> 20x1 1`, ordinary speed: 13 s a turn
and 30 s a run; seed 1). Each cell is the play hour of the wing's main-stage first clear; the target for the four wings
is hours 12 to 16 (the wave 9 brief; the issue said 13 to 17).

| Wing (recommended) | Kobold | Murloc | Peon | Kobold, following the Next line (`GUIDED=1`) |
|---|---|---|---|---|
| Scarlet Graveyard (31) | 12.45 | 10.97 | 11.27 | 12.73 |
| Scarlet Library (32) | 13.76 | 11.77 | 12.23 | 13.71 |
| Scarlet Armory (34) | 15.35 | 13.27 | 13.54 | 15.44 |
| Scarlet Cathedral (36) | 18.52 | 14.92 | 15.42 | 16.97 |

The Murloc and Peon squads finish the monastery inside the band. The Kobold squad, the slowest at every late dungeon (its
Fire-only runs take the most turns: 28 at the Cathedral), takes its first three wings in the band and the Cathedral 2.5
hours late, after a loss there one level under it. Seeds 1 to 4 of the three squads: the Graveyard 9.27 to 13.57, the
Library 9.85 to 14.07, the Armory 10.72 to 15.35 and the Cathedral 12.02 to 18.52 (Murloc 12.02 to 15.01, Peon 13.84 to
16.30, Kobold 15.77 to 18.52). Eight of the twelve Cathedrals are inside 12 to 16; the Kobold squad's seeds 1, 3 and 4 are
1.8 to 2.5 hours late and Peon's seed 3 is 0.3 late. The wings first stood at 31 / 33 / 35 / 37, as the issue sketched:
Murloc and Peon then cleared the Cathedral at 15.5 and 16.7, and Kobold at 18.8, so the last three moved one level down.
The wings' repeat XP is a fifth above the first draft's (a main-stage run pays 2,300 to 2,820 XP, against Gnomeregan's
2,040), and their first clears are unchanged.

Two changes to the model's player, both in the band only: its hour table has a row per wing, and once the frontier asks for
more than level 30 a team member at its cap gets its limit break when it can be paid (gold and its colour's material)
before Training. Without that rule the Kobold squad's Candle Guard (a 2-star form, cap 30) held the team's average under
the wings for hours and the model never reached the Cathedral in 20 hours. Below the band nothing changed. The earlier
milestones move by up to a third of an hour (Murloc's Gnomeregan 10.62 to 10.28, Peon's Stockade 6.73 to 6.29): the
recruit draw pool holds every recruit from the start, so the new ones change what early draws bring.

## Razorfen Downs and Uldaman (#86)

Each has three lead-up stages and a main stage, listed under "Stages inside dungeons." The Scarlet Cathedral opens the
Downs, and the Downs open Uldaman (wave 9 integration; on #86's own branch Gnomeregan opened the Downs). A save that already cleared the predecessor opens the next dungeon at its first stage with its rewards still to earn.
Uldaman's main stage stays on the Next line until a win, with the same XP replay goal when the team is behind.

- **The Gong.** One Withered Quilguard starts the gong floor. Match 5 or more Holy orbs in a single set to ring the gong
  and bring in Tuten'kash at the end of that turn, with 200 base gold added to the haul. The sentry may still be alive.
  Defeating the sentry also brings in Tuten'kash, with the usual floor gold. Both The Gong and the main stage use the encounter.
- **The vault.** Archaedas calls a Stone Guardian at 70% health and a Stone Steward at 35%. Crossing both thresholds in
  the same turn can wake both. They get their full countdowns on arrival. An awakened construct fights on if Archaedas
  falls. Finishing him before a guardian wakes leaves it dormant. Heroic moves the thresholds to 85% and 60%.
- **Recruits.** Withered Quilguard and Stonevault Brawler have 15% drop rates. Amnennar and Archaedas are three-star
  boss recruits, guaranteed on the first main clear. Amnennar's Phylactery evolves him at level 38 for 2,600 gold.
  The Plates of Uldaman evolve Archaedas at level 40 for 3,000 gold. Each four-star keeps the original boss display
  with a new portrait icon. Each dungeon awards Cleared, Swift, Restricted, and Heroic medals.
- **Colours and art.** Mordresh and Galgann are Fire for their spells, Amnennar is Frost, and the dead sentries are
  Shadow. Glutton's physical attacks use Nature. Troggs are Nature, while Ironaya and Archaedas draw Holy from the
  Titan machinery. The Stone Guardian chills its target, so it is Frost. The Downs use frozen stone, brambles and a bronze gong. Uldaman uses sandstone galleries with
  carved sentinels and inlaid maps. Both use three scrolling layers. Every enemy uses its named Classic display.

### Balance and pacing

In `tools/sim/par.sh 30 160`, the evolved Murloc, Kobold and Peon squads bring Water Elemental, Thermaplugg and VanCleef
respectively, plus a borrowed helper. These are #86's own numbers with only the leader evolved; since the wave 9 integration
the rows evolve every own member and read 100% for every squad ("Wave 9 integration"), and the enemies and Uldaman's level
were retuned after that ("Wave 9 balance"). The lead-ups win 97 to 100% in 4.5 to 9.7 turns on average. The main rows are:

| Dungeon and mode | Wins %, Murloc / Kobold / Peon | Turns per win, Murloc / Kobold / Peon |
|---|---|---|
| Razorfen Downs L38 | 93 / 87 / 60 | 11.9 / 18.4 / 14.6 |
| Razorfen Downs Heroic L39 | 93 / 63 / 77 | 14.0 / 19.6 / 16.0 |
| Uldaman L40 | 93 / 80 / 87 | 14.5 / 27.6 / 19.2 |
| Uldaman Heroic L41 | 83 / 40 / 70 | 14.9 / 29.2 / 20.3 |

The Kobold squad's slower clears in Uldaman come from its Fire attackers working through Nature floors. A
different recruit or helper can give it a second damage colour. Archaedas takes a swing every two turns, so
each guardian can be targeted before the room's damage builds.

The economy model (`review78_economy.lua`, seed 1, twenty one-hour sessions) measures the branch's direct
Gnomeregan-to-Downs chain. Scarlet Monastery's stages and rewards are absent from these numbers.

| Main-stage clear | Target hour | Murloc | Kobold | Peon |
|---|---|---|---|---|
| Razorfen Downs | 16 to 19 | 15.59 | No clear by 20 | 16.65 |
| Uldaman | 17 to 20 | 17.08 | No clear by 20 | 18.45 |

The modeled Kobold squad is still training at team level 35.8 at hour 20. The new-player walkthrough with that squad
reached the Deadmines clear at 45.8 modeled minutes and then offered the XP replay goal.

## Zones for levels 25 to 40 (#88)

Six more zones on the #70 contract, in `Content/ZonesC.lua` (Eastern Kingdoms) and `Content/ZonesD.lua` (Kalimdor). Each opens
after the last chain dungeon below its first stage, as `tests/zones_test.lua` checks, and none opens anything.

| Zone (opens after) | Stages (recommended level): boss | Recruit (15%) |
|---|---|---|
| Hillsbrad Foothills (the Stockade) | The Eastern Strand (25): Lady Zephris. Dun Garok (27): Captain Ironhill. Durnholde Keep (28): Jimmy the Bleeder. | Dun Garok Priest (Holy), at Dun Garok |
| The Stonetalon Mountains (the Stockade) | Windshear Crag (25): Gerenzo Wrenchwhistle. The Charred Vale (26): Sister Riven. Stonetalon Peak (28): Nal'taszar. | Bloodfury Storm Witch (Nature), in the Charred Vale |
| Ashenvale (Razorfen Kraul) | Thistlefur Village (28): Oakpaw. Raynewood Retreat (29): Sharptalon. Satyrnaar (30): Akkrilus. | Xavian Hellcaller (Fire), in Satyrnaar |
| Thousand Needles (Razorfen Kraul) | The Screeching Canyon (29): Harb Foulmountain. The Weathered Nook (31): Rok'Alim the Pounder. The Shimmering Flats (33): elite Vile Sting, the Goblin Racer. | Gravelsnout Surveyor (Frost), at the Weathered Nook |
| The Arathi Highlands (Gnomeregan) | Witherbark Village (31): Zalas Witherbark. Drywhisker Gorge (33): Geomancer Flintdagger. Stromgarde Keep (36): elite Kovork, Lord Falconcrest. | Boulderfist Magus (Frost), in Stromgarde Keep |
| Stranglethorn Vale (Gnomeregan) | Kurzen's Compound (31): Colonel Kurzen. Zul'Kunda (34): Gan'zulah. Mosh'Ogg Ogre Mound (37): Roloch. Gurubashi Arena (40): Tethis, Verifonix, Captain Keelhaul, Fleet Master Firallon. | Kurzen Headshrinker (Shadow), at Kurzen's Compound; Bloodsail Mage (Fire), in the arena |

- **Levels and openers.** Classic's 20 to 45 maps onto our 25 to 40 beside the chain's anchors (the Stockade 24, the Kraul 27,
  Gnomeregan 30, and the Scarlet Monastery from about 31 in #85). Every first stage is 31 or lower, so a chain dungeon at
  31 or above never becomes an opener: Hillsbrad and Stonetalon open after the Stockade, Ashenvale and Thousand Needles after
  the Kraul, Arathi and Stranglethorn after Gnomeregan. If the Scarlet Monastery's first wing lands below 31, the opener test
  names the zones whose opener moves. Each stage is a short run of 2 or 3 floors with a named rare or quest boss at the end.
- **The Gurubashi Arena** (Stranglethorn's last stage) is four boss fights in a row, the only zone stage with more than one
  boss: Tethis with a Young Jungle Stalker, Verifonix with a Bloodsail Swashbuckler, Captain Keelhaul with a Bloodsail Mage,
  and Fleet Master Firallon with a Swashbuckler and a Warlock. Keelhaul rolls three powder kegs onto the board as he enters
  (bombs, the Gnomeregan rule), and Firallon enrages at half HP. Each boss fights at x0.55 to x0.65 HP and ATK and the
  pirates at x0.7, so the four fights take 10 to 15 moves together.
- **The Shimmering Flats** (Thousand Needles' last stage) is a race on the Mirage Raceway. The Goblin Pit Crewmen (the whole first
  floor) and the Goblin Racer on the last mark the starting line as they enter, so the first move must start on a marked orb
  (the forced-start rule, on spawn). The racers then spin three cells (spinners) and hit the nitro (a shorter move timer for
  two moves). Vile Sting waits under the grandstand on the second floor.
- **No new rule.** Both stages use existing enemy actions. The one-time hints for forced starts, spinners and bombs are keyed
  on the action, so they show outside Heroic too.
- **Enemies.** 81 definitions, each on its NPC's own Classic display (`tools/extract/dungeon_assets.json`, verified by
  `build_assets.py`). New meshes, all client checks: the Thistlefur furbolgs, Sharptalon (hippogryph), Akkrilus (doomguard),
  Colonel Kurzen (heavy-armored human), the Bloodsail Swashbuckler's pirate model and the two rocket cars. The Syndicate, Kurzen, Dun Garok, Witherbark,
  Bloodscalp, Bloodsail, Cenarion and Severed humanoids and Harb Foulmountain are HD character models.
- **Colours** follow the rule above: a spell's school where the dump has one (Healing Wave Nature, Shadow Bolt Shadow, Frost
  Nova Frost, Fireball Fire, Holy Smite Holy), the kind's colour for physical fighters (murlocs and naga Frost, ogres Nature,
  rogues Shadow, raptors Fire), and the colours left where a stage would otherwise be one colour. Captain Ironhill, the
  Syndicate Watchman, the Kurzen Jungle Fighter, the Cenarion Caretaker, the Thistlefur Avenger and the Gnome Racer are Frost.
  Colonel Kurzen, Jimmy the Bleeder and the Xavian Rogue are Nature (their blades are poisoned). Lord Falconcrest, Fleet
  Master Firallon, Nal'taszar (its Chain Lightning and Chain Burn would make the Peak Nature and Shadow) and the Severed
  Keeper are Holy; Harb Foulmountain and
  Sharptalon are Fire.
- **Lore liberties.** Lady Zephris, a Daggerspine siren of the Dun Garok coast, ends the Eastern Strand. Jimmy the Bleeder, a
  Syndicate rare near Tarren Mill, holds Durnholde. Geomancer Flintdagger, a Hammerfall rare, leads the Drywhisker Gorge
  kobolds. Captain Keelhaul and Fleet Master Firallon bring their Bloodsail crews from Booty Bay into the arena. Oakpaw, an
  Ashenvale furbolg rare, leads Thistlefur Village, and Akkrilus, called up by the satyrs, holds Satyrnaar. The Goblin
  Racer and Gnome Racer, harmless in Classic, race against you.
- **XP.** A stage pays 94 to 168 XP by floors and first clear (the Kraul's lead-up stages pay about 600), and all 19 first
  clears together pay 2,120, under a tenth of the 21,600 that level 24 asks. Gold sits near the Kraul's stages: 520 to 820
  a first clear.
- **Candles.** 25 once: 1 per stage and 1 more for each zone (Hillsbrad, Arathi, Stonetalon, Ashenvale and Thousand Needles 4,
  Stranglethorn 5).
- **Stage art.** `tools/art/stage/hillsbrad.py`, `arathi.py`, `stranglethorn.py`, `stonetalon.py`, `ashenvale.py` and
  `thousand_needles.py`, on the three-layer parallax and feet line. Stranglethorn's landmark is the arena; Thousand Needles'
  is the needles and their rope bridges, with the raceway further along.

**Pacing** (`bash tools/sim/par.sh 30 160`; the 57 rows are appended at the end, and each of the 362 rows before them is
byte-identical to 4bfaf5f). Each stage plays at its recommended level with the team of a player who has just cleared its
opener: evolved leader and that dungeon's helper (Gnomeregan's for the Kraul, as the Kraul's own rows do). The chain at those
levels, evolved with a helper: the Stockade L24 80 / 73 / 77, the Kraul L27 73 / 73 / 73, Gnomeregan L30 87 / 63 / 73 and L32
87 / 57 / 67. No chain row exists past Gnomeregan L32 yet, so the rows at 33 to 40 are measured against Gnomeregan and need a
recheck against the Scarlet Monastery, Razorfen Downs and Uldaman (#85, #86).

| Stage (Murloc / Kobold / Peon) | Win % | Turns per win |
|---|---|---|
| The Eastern Strand L25 | 100 / 100 / 100 | 4.1 to 6.0 |
| Dun Garok L27 | 100 / 100 / 100 | 4.7 to 5.7 |
| Durnholde Keep L28 | 100 / 100 / 97 | 5.9 to 9.6 |
| Witherbark Village L31 | 100 / 100 / 100 | 4.4 to 5.3 |
| Drywhisker Gorge L33 | 100 / 100 / 100 | 4.2 to 6.2 |
| Stromgarde Keep L36 | 100 / 97 / 97 | 7.0 to 10.2 |
| Kurzen's Compound L31 | 100 / 100 / 100 | 4.1 to 5.8 |
| Zul'Kunda L34 | 100 / 100 / 97 | 4.3 to 6.9 |
| Mosh'Ogg Ogre Mound L37 | 100 / 97 / 97 | 4.5 to 6.4 |
| Gurubashi Arena L40 | 100 / 100 / 100 | 9.8 to 14.5 |
| Windshear Crag L25 | 100 / 100 / 100 | 3.6 to 7.2 |
| The Charred Vale L26 | 100 / 100 / 100 | 4.2 to 6.9 |
| Stonetalon Peak L28 | 100 / 100 / 100 | 6.2 to 10.6 |
| Thistlefur Village L28 | 100 / 100 / 100 | 3.2 to 7.3 |
| Raynewood Retreat L29 | 100 / 100 / 100 | 3.9 to 7.0 |
| Satyrnaar L30 | 100 / 100 / 100 | 6.0 to 9.1 |
| The Screeching Canyon L29 | 100 / 100 / 100 | 3.4 to 6.7 |
| The Weathered Nook L31 | 100 / 100 / 97 | 3.3 to 7.3 |
| The Shimmering Flats L33 | 100 / 100 / 100 | 6.4 to 10.7 |

The first draft lost the arena 40 to 53% of the time and Rok'Alim's and Roloch's stages up to 27%. The arena's bosses then
dropped to x0.55 to x0.65 (x0.7 for the pirates) and Keelhaul's kegs to x0.5 ATK; Rok'Alim took x0.85, Roloch x0.75 and
Gan'zulah x0.85, and the two-turn Pound and Crushing Blow went from x2.2 to x1.8.

**Hours** (the economy model, 20 one-hour sessions, seed 1, before / after). The model reaches the new zones after the Stockade
(its first Hillsbrad stage at hour 8.7) and plays each stage once as it opens. Gnomeregan and Razorfen Kraul move from
11.92 / 9.59 to 11.81 / 9.46 (Kobold), 10.62 / 8.37 to 10.47 / 8.34 (Murloc) and 11.14 / 8.83 to 10.89 / 8.45 (Peon), all
inside their 8 to 12 band. Rows before the Stockade move too, by up to 0.9 hours (the Peon squad's Deadmines, 1.43 to 0.53).
That comes from the draw pool, not zone XP: the seven recruits join it and change what the model draws (Kobold's second
draw is now the Gravelsnout Surveyor instead of the Kolkar Stormer).

## Wave 9 integration (#85, #86, #87, #88)

**The chain.** Gnomeregan opens the Scarlet Graveyard (31), then the Library (32), the Armory (34) and the Cathedral (36);
the Cathedral opens Razorfen Downs (38) and the Downs open Uldaman (39 since the wave 9 balance, 40 before), the chain's end. Orders: Gnomeregan 10, the wings 11
to 14, the Downs 15, Uldaman 16, the Proving Grounds 17. No save version: `Profile.repair` keeps #85's rule (a Gnomeregan
clear opens the Graveyard) and #86's (a clear of the chain link before opens the Downs or Uldaman), so a v13 save past
Gnomeregan finds only the Graveyard open and the other five open one by one, every first clear, Candle, medal and trophy still
to earn (`tests/wave9_chain_test.lua`). #88's six zones keep their openers: every first stage is 31 or under, so no wing
became an opener.

**Clashes the merge exposed.** #85 and #88 both named an enemy action `flame_spike`; #88's (Sister Riven's two-turn spike) is
`riven_flame_spike` now, with the same name on screen. Five enemies shared a portrait with another branch's, so these changed
(every path is in the client listfile): Interrogator Vishas Spell_Shadow_MindRot, Kovork Ability_Warrior_Rampage, the Burning
Ravager Spell_Fire_MeteorStorm, Sister Riven Spell_Fire_Fireball, the Severed Keeper Spell_Holy_SealOfWisdom.

**Candles.** 233 once (153, #85's 35, #86's 20, #88's 25) and 51 a week (sixteen Heroics), see "Candles".

**The sim rows.** #86's Downs and Uldaman rows evolved only the leader, so the Kobold squad fielded its 1-star Vermin at its
cap of 15 there; they now evolve every own member, #85's convention for the band (`*e`). With that, both dungeons are 100%
for all three squads in 10 to 19 turns, against the Cathedral's 50 to 93%: #86 tuned them against the leader-only teams. Not
retuned in this pass (the brief asked for the Kobold line and small reward tunes). For the follow-up, `DUNGEON_MULT` sizes
it: enemies x1.5 HP / x1.3 ATK leave them at 87 to 100%; x1.9 / x1.6 give 87, 60, 90, 83 (Murloc), 63, 57, 83, 77 (Kobold)
and 87, 57, 57, 50 (Peon) for the Downs, its Heroic, Uldaman and its Heroic. The follow-up is "Wave 9 balance" below.

### The Kobold squad's late game (the lead's call)

From level 30 the Kobold squad played slower than the others on every floor (2.6 to 4.0 turns a floor and 13 to 28 a run in
the wings, against 1.8 to 2.4 and 10 to 18), lost the Library and Armory Heroics more than half the time, and in the economy
model reached the Cathedral 0.6 to 1.8 hours late on three seeds of four. Candle Is Mine! raises only Fire Kobolds, and the
Library's hounds and Uldaman's troggs are Nature, which Fire hits at half; the squad's one Frost hitter, the Tunnel Warden,
got no leader ATK at all. The fix stays in the Kobold line: the Tunnel Warden (Frost) takes Fire as its second colour, so the
leader's x2 (x3 at a 4+ Fire combo) reaches its Frost hits, and the Candle Guard (Fire) takes Frost, a third of its ATK on
Frost matches (`ns.FormSubs` in `Content/Evolutions.lua`; new flavor lines say why). No enemy, leader or base creature moves.

Tried and dropped: the Warden's Fire alone (the Graveyard Heroic fell to 39%), the Guard's Frost alone (no gain beyond the
noise; one economy seed lost the Cathedral seven times running), and a flat Kobold ATK x1.3 or x1.5 on the leader (main
stages 80 to 97%, turns still 21 to 24 at the Cathedral). The Kobold wings at 100 runs a row, before / after:

| Kobold row (every member evolved, helper) | Win % | Turns per win |
|---|---|---|
| The Graveyard L30, L31, L32 | 64, 73, 77 / 75, 83, 85 | 14.1 to 14.8 / 13.6 to 13.9 |
| The Library L31, L32, L33 | 72, 78, 78 / 83, 86, 88 | 16.8 to 17.5 / 15.6 to 16.0 |
| The Armory L33, L34, L35 | 69, 70, 73 / 71, 86, 84 | 21.6 to 22.5 / 19.3 to 19.6 |
| The Cathedral L35, L36, L37 | 64, 65, 68 / 68, 69, 76 | 26.6 to 26.8 / 23.5 to 24.5 |
| Heroics: Graveyard, Library, Armory, Cathedral | 48, 44, 56, 67 / 54, 61, 69, 67 | 20.8 / 18.9 on average |
| Pooled | main 70.9 / 79.5, Heroic 53.8 / 62.8 | 20.1 / 18.2 |

Every Kobold Heroic is now inside 50 to 70; the main stages pool at the band's top (79.5), with the Graveyard, Library and
Armory at 83 to 88 at their own level. The Downs and Uldaman are 100% for every squad either way (above). Rows that changed
in `bash tools/sim/par.sh 30 160`: the 33 Kobold `*e` rows (the wings, their lead-ups, the Downs and Uldaman) and #86's 20
Murloc and Peon rows (now `*e`). Every row from 4bfaf5f (362) is byte-identical, and every Murloc and Peon `*e` row matches
the table before the fix, so no borrowed adventurer carries the change elsewhere.

Earlier on: the economy model's Kobold team evolves the Candle Guard at about 0.4 hours and the Warden by 0.4 to 1.6, so its
early rows move a little: Shadowfang Keep 3.07, 3.34, 3.41, 3.07 before and 2.96, 3.13, 3.36, 2.94 after (two seeds now a few
minutes under 3), the Stockade and Blackfathom 0.2 to 0.5 earlier, Gnomeregan 0.6 to 0.9 earlier. The new-player walkthrough
(Kobold, seed 7801, `R78_UNTIL=deadmines`) reached Westfall at team level 7.4, Ragefire Chasm at 10.0 and the Deadmines at
12.0, cleared the Deadmines at minute 39.4 and lost no run.

### The whole chain's hours

The economy model (`bash scripts/lua.sh tools/qa/review78_economy.lua <squad> 25x1 <seed>`, #87's tome policy, ordinary speed:
13 s a turn, 30 s a run), the play hour of each main stage's first clear (the later of a pair), seeds 1 to 4:

| Milestone (target) | Murloc | Kobold | Peon |
|---|---|---|---|
| Westfall (under 0.5) | 0.21, 0.21, 0.20, 0.23 | 0.25, 0.23, 0.25, 0.21 | 0.23, 0.23, 0.24, 0.23 |
| The Deadmines (about 0.5) | 0.44, 0.45, 0.48, 0.48 | 0.51, 0.52, 0.54, 0.51 | 1.45, 0.49, 0.51, 0.59 |
| Shadowfang Keep (3 to 4) | 2.98, 3.06, 3.24, 2.92 | 2.96, 3.13, 3.36, 2.94 | 3.26, 3.15, 3.03, 2.83 |
| Blackfathom Deeps / the Stockade (5 to 8) | 6.58, 6.27, 6.83, 6.36 | 6.51, 6.47, 7.00, 6.17 | 6.64, 7.41, 6.27, 5.89 |
| Gnomeregan / Razorfen Kraul (8 to 12) | 10.80, 10.61, 11.43, 10.40 | 11.14, 11.39, 11.12, 10.06 | 11.08, 11.48, 10.74, 9.63 |
| The Scarlet Monastery, the Cathedral (12 to 16) | 14.83, 15.44, 15.52, 14.18 | 15.62, 16.36, 15.50, 14.39 | 15.41, 16.29, 14.98, 13.00 |
| Razorfen Downs (16 to 20) | 15.59, 16.13, 16.42, 15.27 | 16.79, 18.83, 17.99, 15.50 | 16.35, 18.01, 16.01, 14.61 |
| Uldaman (16 to 20) | 17.25, 18.05, 18.25, 16.91 | 20.41, 22.15, 20.52, 17.91 | 18.34, 20.05, 18.04, 15.75 |

Before the Kobold fix its Cathedral was 16.63, 17.75, 16.73, 15.40 and its Uldaman 21.75, 23.22, 22.13, 19.35; Murloc and
Peon are unchanged. Out of band: Shadowfang up to 10 minutes early on five runs; the Cathedral about 0.3 late on two (Kobold 2, Peon
2); the Downs 0.4 to 1.4 early on four (Murloc 1 and 4, Kobold 4, Peon 4), right after a quick Cathedral; Uldaman late on
three Kobold seeds (0.4 to 2.2) and Peon 2 (0.05), early on Peon 4 (0.25). No XP or reward tune. The replay the model (and the Next line) farms
is the cleared stage with the best XP a minute among those a level under the team (`Goals.replayStage`): the Cathedral's main
stage (2,820 XP a run) until the team is 39, because the Downs' (2,480) only qualifies then, when Uldaman is already the stage
to try. So a Downs tune cannot move Uldaman, and a Cathedral one moves every squad's Downs and Uldaman together. The Kobold squad still loses time to slower
farms (about 22 turns a Cathedral replay against 16 to 17), and the easy Downs and Uldaman (above) leave little between the
Cathedral and the chain's end.

### Wave 9 balance: the Downs and Uldaman retuned (the lead's call)

With every member evolved both dungeons were 100% wins for every squad, easier than the Cathedral before them. The targets
(`docs/research/pad_difficulty.md`, the level-30-plus band): main stages 60 to 80% for all three squads at the recommended
level, Heroics 50 to 70, lead-up stages 85 to 100 and easier than their main stage, turns about the Cathedral's (12, 24 and
17 a win for Murloc, Kobold and Peon). Every enemy is new to these two dungeons, so the content numbers moved
(`Content/DownsUldaman.lua`, from #86's: HP rounded to 50, ATK to 5):

- **The Downs:** every enemy x1.95 HP and x1.6 ATK. The Heroic keeps x1.12 / x1.12.
- **Uldaman:** every enemy x1.95 HP and x1.55 ATK, except Galgann Firehammer and Grimlok at x0.85 of that ATK (the Peon squad
  died to attrition on their floors and nowhere else), Archaedas x1.15 HP and x1.24 ATK on top (x2.24 / x1.93 in all), and the
  Stone Guardian and Steward x2.2 HP and x1.8 ATK (`DUNGEON_MULT` skips guardians, so the integration's x1.9 / x1.6 left them
  at #86's numbers). The Heroic comes down to x1 / x1 (x1.07 / x1.05), so Vault Alarm carries it.
- **Uldaman's level is 39** (40 before), its lead-ups 37, 38, 38 and its Heroic 40, one level each (the reason is below).
  The Dig (37) now sits a level under the Downs' main stage (38).
- **Swift medals,** the Scarlet wings' rule (the three squads' mean p25 at the recommended level, plus one): the Downs 14
  (12 before), Uldaman 19 (14).
- **Signature mechanics.** The gong (5 Holy orbs ring it) and Archaedas's guardians (70% and 35%, Heroic 85% and 60%) are
  unchanged; `tests/downs_uldaman_test.lua` and the `downs86` scenarios still pass. A tougher sentry makes ringing the gong
  more often the way Tuten'kash arrives.

Win % and turns per win, Murloc / Kobold / Peon, `*e+helper` rows, before at 30 runs (`par.sh 30 160` at d457305) and after at
100 runs (`sim.lua 100 160` with the stage keys as the
filter), before (wave 9 integration) and after:

| Row | Before | After | Turns after |
|---|---|---|---|
| Razorfen Downs L38 | 100 / 100 / 100 | 80 / 69 / 74 | 13.7 / 17.8 / 13.9 |
| Razorfen Downs Heroic L39 | 100 / 100 / 100 | 65 / 62 / 53 | 15.0 / 18.5 / 14.4 |
| Uldaman L39 (L40 before) | 100 / 100 / 100 | 79 / 81 / 62 | 15.9 / 27.4 / 18.8 |
| Uldaman Heroic L40 (L41 before) | 100 / 100 / 100 | 72 / 73 / 63 | 16.5 / 26.7 / 18.2 |
| The Downs' lead-ups (L35 to L37) | 100 everywhere | 93 to 100 | 5.5 to 8.9 |
| Uldaman's lead-ups (L37, L38, L38) | 100 everywhere | 100 | 5.2 to 9.9 |

Kobold's Uldaman main stage and both Uldaman Heroics sit 1 to 3 points over their band, inside the sim's noise at 100 runs
(about 5 points either way). The `par.sh 30 160` table changes only its 30 Downs and Uldaman rows (lines 444 to 473); its
other 500 lines are byte-identical.

Tried and dropped: a flat x1.9 / x1.6 on Uldaman (91 / 84 / 62, the Heroic 80 / 78 / 42); x2.2 HP (Kobold to 29 turns and Peon
to 39%); softening Galgann and Grimlok by HP instead of ATK (Murloc and Kobold back up to 88 and 87). The squads part on Uldaman's last
three floors: Murloc dies only to Archaedas, Peon wears down from Galgann on.

**Kobold's Uldaman.** The retune alone made every squad later. The model arrives at each main stage a level under it and a
first-try loss there makes it farm half a level, so Kobold seed 2 lost its first try at the Downs (18.83 to 20.99). The model
then farms the Cathedral for the last level: the Downs' replay pays 2,480 XP for 18 nominal turns against the Cathedral's
2,820, so letting the Downs qualify as soon as it is cleared would change nothing without more XP on it, and that rule
would move every earlier replay too. Lowering Uldaman to 39 lets every squad try it a level sooner. The economy model
(`review78_economy.lua <squad> 25x1 <seed>`, seeds 1 to 4), each main stage's first clear in play hours:

| Squad, row (16 to 20) | Before (d457305) | Retune at L40 (Archaedas ATK 2,470) | Retune at L39 (this tree) |
|---|---|---|---|
| Murloc, the Downs | 15.59, 16.13, 16.42, 15.27 | 15.69, 16.14, 16.43, 15.40 | 15.69, 16.14, 16.43, 15.40 |
| Murloc, Uldaman | 17.25, 18.05, 18.25, 16.91 | 17.37, 18.14, 18.29, 17.39 | 16.59, 16.83, 17.59, 16.12 |
| Kobold, the Downs | 16.79, 18.83, 17.99, 15.50 | 16.87, 20.99, 17.85, 15.50 | 16.87, 20.99, 17.85, 15.50 |
| Kobold, Uldaman | 20.41, 22.15, 20.52, 17.91 | 20.28, 22.63, 20.67, 18.43 | 19.42, 21.36, 20.26, 17.98 |
| Peon, the Downs | 16.35, 18.01, 16.01, 14.61 | 16.91, 17.93, 15.76, 14.46 | 16.91, 17.93, 15.76, 14.46 |
| Peon, Uldaman | 18.34, 20.05, 18.04, 15.75 | 18.51, 20.71, 18.13, 16.45 | 17.40, 18.69, 17.22, 15.31 |

Every row before the Downs is identical to the hundredth on all twelve runs. Uldaman's targets: the wave 9 brief's 16 to 20
(the model's hour table still prints #86's 17 to 20, so Murloc's 16.59, 16.83 and 16.12 read "early" there). Kobold is in on
seeds 1 and 4 and late on 2 (21.36) and 3 (20.26, an Uldaman loss at team level 37.6 then half a level of farm); seed 2's
Cathedral is already late (16.36), so 20 was out of its reach. Peon 2's Uldaman comes into the band (20.05 to 18.69). The
cost: Peon 4's Uldaman goes further early (15.75 to 15.31, after a 13.00 Cathedral), and Peon 3's Downs drops under 16 (16.01
to 15.76). What is left is Kobold's: about 1.4 hours a level of Cathedral farm at 22 turns a run. Any further pull has to
be Kobold-only (its farm speed), since Murloc 4 and Peon 4 already sit at the early edge.

## Zul'Farrak and Maraudon (#91)

The endgame starts after the 15 to 20 hour chain. Uldaman opens Zul'Farrak (42) and Zul'Farrak opens Maraudon (45), which
opens #92's Sunken Temple (orders 17 and 18; the whole chain is under "Wave 10 integration"). Both are content for the 4-star tier: the teams that reach
them have every starter evolved, limit breaks and 4-star leaders. The content is in `Content/ZulFarrakMaraudon.lua`, the ally
rules in `Core/Allies.lua`. No save version: `Profile.repair` opens Zul'Farrak for a save that has cleared Uldaman, and
Maraudon after Zul'Farrak, at the first stage with every first clear, Candle, medal and trophy still to earn.

**Zul'Farrak** (Tanaris): The Basilisk Pit (40, Antu'sul and his basilisks), The Troll Graveyard (41, Theka the Martyr and
Witch Doctor Zum'rah), The Sacred Pool (41, Hydromancer Velratha and Gahz'rilla) and the main stage (42), seven floors:

1. Antu'sul with a Sul'lithuz Sandcrawler.
2. Theka the Martyr, who shells up as a scarab at 35% health.
3. Witch Doctor Zum'rah, who raises a Zul'Farrak Zombie at 70% and a Dead Hero at 35% (Heroic 85% and 60%; the
   guardians rule from Uldaman).
4. **The Mallet.** Velratha guards the sacred pool alone. When she falls, the Mallet of Zul'Farrak strikes the gong and
   Gahz'rilla rises from the water on the same floor ("The Mallet rings!"). A kill by an active calls her too.
5. **The Sergeant Bly stairs.** "Hold the stairs!" Sandfury trolls come down in three waves: an Axe Thrower and a Blood
   Drinker, then a Witch Doctor and a Shadowhunter, then Nekrum Gutchewer and Shadowpriest Sezz'ziz ("The last wave!"). A wave
   comes two turns after the one before, or at once when nobody is standing. It takes the places of fallen trolls first, and
   it waits on the stairs while the stage's three places are full, so the floor is a hold: kill fast or the stage stays
   crowded. Sergeant Bly's crew fights beside the team for the whole floor (a chip on the HP bar): after every move one of
   them, in turn (Bly's Shield Bash, Raven's Backstab, Oro's Shadow Bolt, Murta's Smite, Weegli's Bomb), takes 8% of its max
   HP from the troll with the most HP. The crew never lands a kill, so every drop roll is the team's.
6. **The double-cross.** The next floor opens on "Bly turns on you!": Sergeant Bly, Raven and Murta Grimgut want Ukorz's
   treasure for themselves (Weegli has gone off to blow the door).
7. Chief Ukorz Sandscalp and Ruuzlu, his executioner.

**Maraudon** (Desolace): the three wings are the lead-up stages. Foulspore Cavern (43, the orange crystals: Razorlash, then
Noxxion, who splits off a Noxxious Scion at 50%), The Wicked Grotto (44, the purple crystals: Lord Vyletongue, then Celebras
the Cursed) and Earth Song Falls (44, the inner falls: Landslide, then Tinkerer Gizlock). The main stage (45; "about 46" in the issue, see the hours below) has seven floors:
Noxxion, Razorlash with a Celebrian Dryad, Vyletongue with a Putridus Satyr, Celebras, Landslide with a Theradrim Shardling,
Gizlock with Rotgrip, and Princess Theradras.

- **The corrupted waters.** In every Maraudon stage one orb turns to Poison after each move while enemies stand. The board
  still holds at most 8 Poison orbs (the cap enemies obey). Matching Poison hurts as it does anywhere (4% of max HP an orb,
  never below 1 HP).
- **Celebras redeemed.** When Celebras the Cursed falls he is redeemed where he stood: his model rises as Celebras the
  Redeemed, "Celebras is redeemed!" shows, every Poison orb on the board turns to Heal, and the water runs clean for the
  rest of the run. He stays as an ally (a chip on the HP bar) and heals the team 5% of its max HP after every move. The
  Wicked Grotto ends on him, so its first clear brings him as a recruit, with his redemption as the last thing that happens.
- **Heroic, Foul Waters:** the water stays poisoned after Celebras is free (he still clears the board once and heals).
  Theradras opens with Repulsive Gaze. Zul'Farrak's Heroic is **Scorching Sands**: a quarter fewer Heal orbs fall (the
  Westfall rule, with its own hint), and Gahz'rilla opens with Freeze Solid.

**Recruits.**

| Creature | Source | Evolution |
|---|---|---|
| Sandfury Witch Doctor (2 stars, Nature/Shadow; *Healing Ward*: heal 20% and 3 Heal orbs; *Voodoo Rites*: Nature HP x1.2, RCV x1.25, ATK x1.35) | 15%, on the stairs and in The Sacred Pool | |
| Gahz'rilla (3 stars, Frost/Nature, Beast; *Freeze Solid*: delay 1 and 4 Frost orbs; *Pool Terror*: Beast HP x1.25, ATK x1.6) | the Mallet's floor (The Sacred Pool, the main stage) | the Mallet of Zul'Farrak, level 42, 3,400 gold: **Gahz'rilla, Sacred Hydra** (4 stars; *Hydra Storm*; *Sacred Hydra*: Beast HP x1.3, ATK x2, x2.6 at 5+ combos) |
| Celebrian Dryad (2 stars, Holy/Nature, Beast; *Moonfire*: a x3 Holy strike and 3 Holy orbs; *Grove Ward*: Holy HP x1.2, ATK x1.5) | 15%, The Wicked Grotto, Earth Song Falls and Razorlash's floor | |
| Celebras the Redeemed (3 stars, Nature/Holy, Elemental; *Cleansing Waters*: cleanse and heal 25%; *Redeemed Grove*: Nature HP x1.35, RCV x1.4) | Celebras the Cursed (The Wicked Grotto, the main stage) | #105 (wave 11): level 45 (held at the 3-star cap of 40, as Theradras's is), the Scepter of Celebras (Maraudon's second first-clear trophy) and 4,000 gold: **Celebras, Keeper of the Grove** (4 stars, his base's stats x1.6, Enhanced Nature Orbs added; *Clear Waters*: cleanse and heal 30%, cooldown 5; *Clean Falls*: Elemental HP x1.35, RCV x1.4, ATK x2, x2.6 at 5 combos). See "#105 and #106" |
| Princess Theradras (3 stars, Nature/Holy, Elemental; *Boulder*: a x5 Nature strike and 4 Nature orbs; *Earthen Kin*: Elemental HP x1.25, ATK x1.6) | Maraudon's last floor | the Gemshard Heart, level 45, 4,000 gold: **Theradras, Stone Queen** (4 stars; *Earthen Wrath*; *Stone Queen*: Elemental HP x1.35, ATK x2, x2.6 at 5+ combos) |

Every leader is family- or colour-scoped, so each lead and helper pair stays under the x8 cap's check (`tests/balance_test.lua`).
Each dungeon has Cleared, Swift (Zul'Farrak 24 turns, Maraudon 23: the squads' mean p25 at the recommended level, plus one),
Restricted (Zul'Farrak no healers, Maraudon no Shadow) and Heroic medals.

**Candles.** 20 once, as the Downs and Uldaman: two first clears (6), eight medals (8), six lead-up stages (6), and 4 a week
from the two Heroics. With all of wave 10 the totals are 274 once and 61 a week (see "Candles").

**Colours and lore liberties.** Colours follow the Classic spells where they have one: Antu'sul's Earth Shock is Nature,
Zum'rah and Sezz'ziz cast Shadow, Gahz'rilla is Frost (Freeze Solid, Icicle), Noxxion's poison is Nature, Vyletongue's satyrs
Shadow, Celebras's Wrath Nature, the Theradrim earth Holy (the crystal light) and Theradras Nature. Velratha is Nature for her
Healing Wave though she is a hydromancer, so the pool's floor is not two Frost enemies for Fire. Physical fighters are spread
over the colours left so no floor is one colour (the trolls Fire, Shadow, Nature and Holy, Ukorz Fire, Ruuzlu Shadow,
Bly Fire, Rotgrip Frost, Razorlash Fire though he is a lasher). Celebras is in the elemental family (there is no demigod
family; keepers are bound to the land like Theradras), the Dryad is a Beast (half deer), Murta Grimgut is a dwarf, Gizlock a
goblin. Celebras recruits as Celebras the Redeemed: the recruit is the creature he becomes when he falls. Bly's crew is
presentation, not creatures: Oro and Weegli fight only on the stairs. The stage names The Basilisk Pit, The Troll Graveyard and
The Sacred Pool describe the places; Foulspore Cavern, The Wicked Grotto and Earth Song Falls are Classic sub-zone names, from
memory. The Bly event's order (the stairs, then the crew turning) follows Classic; the floors compress it.

**Models and art.** Every enemy and recruit uses its own named Classic display, each verified through `build_assets.py` (36
new displays: HD troll and human characters, the hydra, the keeper of the grove twice, the mountain giant, satyrs, lashers, a
crocolisk, the earth elemental shardling and Theradras's tharazun model). No display is substituted. Two painted stages:
Zul'Farrak's desert city at sunset (`tools/art/stage/zul_farrak.py`: the great stepped pyramid in the stairs floor's window,
Bly's open cages on its steps, the gong and the sacred pool on the Mallet's floor, burial mounds for the graveyard, tiki poles
and lit braziers) and Maraudon's crystal caves (`maraudon.py`: orange and purple crystals, the poisoned Earth Song Falls on
Theradras's floor, a twisted tree on Celebras's, glowing fungus and green pools on the floor). Both pass the stage drafts'
seam and contrast budgets.

### Balance and pacing

On #91's branch (the merged tree's rows and the wave 10 tuning are under "Wave 10 integration"): the endgame rows
(`tools/sim/sim.lua`, appended after every other row) use evolved, limit-broken teams: every own member
evolved (`*e`), limit-broken as far as the row's level needs (`limit = 10`), the squad's 4-star leader, its late recruit
as the fifth member (Water Elemental, Thermaplugg, VanCleef, all evolved) and an adventurer. The economy model's teams
arrive a level or two under each dungeon with one limit break each (Murloc seed 1: team L40.6 at Zul'Farrak, L43.6 at
Maraudon) and win anyway, as #78 found the model plays above the sim's rows. The targets are
`docs/research/pad_difficulty.md`'s late band: main stages 60 to 80%, Heroics 50 to 70, lead-ups 85 to 100. The filter is
`"zul_farrak|maraudon|basilisk_pit|troll_graveyard|sacred_pool|foulspore_cavern|wicked_grotto|earth_song_falls"`. Win % and
turns per win, Murloc / Kobold / Peon, 100 runs a row:

| Row | Win % | Turns per win |
|---|---|---|
| Zul'Farrak's lead-ups (L40, L41, L41) | 100 everywhere | 5.6 to 9.9 |
| Zul'Farrak L41 / L42 / L43 | 81 / 88 / 68, 78 / 91 / 72, 85 / 89 / 68 | 22.9 / 32.6 / 27.0 at L42 |
| Zul'Farrak Heroic L43 | 67 / 65 / 54 | 24.0 / 30.7 / 27.5 |
| Maraudon's lead-ups (L43, L44, L44) | 96 to 100 | 6.6 to 11.5 |
| Maraudon L44 / L45 / L46 | 87 / 75 / 59, 88 / 75 / 61, 86 / 79 / 64 | 20.3 / 34.2 / 26.0 at L45 |
| Maraudon Heroic L46 | 71 / 76 / 38 | 23.2 / 42.5 / 31.1 |

Outside the bands, kept and named (100 runs, `DIAG=1` for the causes):

- The Kobold squad's Zul'Farrak, 91 (11 over). It is the slowest squad there (32.6 turns) and the hardest to wear down: its
  nine losses are four on Zum'rah's floor (big hits and attrition), four on Ukorz's (attrition) and one at the pool. A harder Ukorz would cost the
  Murloc and Peon squads, who lose most of their runs on his floor, more than the Kobolds.
- The Murloc squad's Maraudon, 88: inside the +15 its two-colour leader is allowed (Frost against a Nature dungeon).
- The Peon squad's Maraudon Heroic, 38. It loses to attrition on floors 2 to 4, before Celebras: 15, 17 and 10 of its 62
  losses. Foul Waters' lasting water costs it about 11 points after him (49 with the water clean again, but the Murloc squad
  then wins 84); the Heroic keeps the lasting water as its twist.

Every older row of `bash tools/sim/par.sh 30 160` (530) is byte-identical to the base commit's.

How it got there, from the first skeleton (every enemy new, so the content numbers moved):

- Zum'rah acted every turn and killed most runs on floor 3; he acts every two turns now. Ukorz lost the enrage he had at 30%
  (his ATK is 1,950, from 2,500) and Ruuzlu became Shadow (Frost made the Kobold squad's last floor easy). The Shadowhunter,
  the Dead Hero and Velratha left Frost so Fire is not doubled on three floors.
- The stairs came down from four waves to three, and only Nekrum takes the boss scale, to bring the turns down to the late
  band's 25 to 40.
- Maraudon's Peon squad died on Vyletongue's floor to attrition and poison: Vyletongue acts every two turns, his satyr stands
  alone, Putrid Breath and Toxic Bolt poison for 0.3 of ATK, and Theradras hits softer. Razorlash became Fire so the
  dungeon is not all Nature.
- The first Foul Waters turned two orbs a move and the Heroic read 82 / 45 / 33: it now keeps one orb a move going after
  Celebras is free, at x1.05 / x1.05. Zul'Farrak's Heroic is x1.06 / x1.06 on top of Scorching Sands. Halving the Heal orbs
  (Westfall's rate) left the Peon squad at 38 (it lost 30 runs on Ukorz's floor); with three quarters it reads 67 / 65 / 54,
  and with no change to the Heal orbs 72 / 79 / 59.

**Hours.** The economy model (`bash scripts/lua.sh tools/qa/review78_economy.lua <squad> 30x1 <seed>`, thirty one-hour
sessions, the ordinary player), the play hour of each main stage's first clear, seeds 1 to 4:

| Squad, row (target) | Seed 1 | Seed 2 | Seed 3 | Seed 4 |
|---|---|---|---|---|
| Murloc: Uldaman, Zul'Farrak (20 to 24), Maraudon (24 to 28) | 16.52, 19.70, 23.20 | 16.62, 19.85, 24.42 | 19.27, 25.40, 29.40 | 17.18, 19.87, 23.12 |
| Kobold: the same | 20.79, 23.65, 29.80 | 20.25, 22.93, 27.10 | 19.66, 24.37, 30.17 | 19.00, 22.15, 26.78 |
| Peon: the same | 17.27, 21.00, 23.95 | 17.02, 21.18, 25.02 | 19.80, 23.13, 27.73 | 16.64, 19.91, 22.17 |

Zul'Farrak is in its band on seven runs of twelve; the four early ones (19.7 to 19.9) follow an early Uldaman (16.5 to 17.2),
and the two late ones are Kobold 3 (24.37) and Murloc 3 (25.40, after a late Cathedral at 16.61). Maraudon is in on five; early on four
(22.2 to 24.0, the same fast seeds and Peon 1), late on three (29.4 to 30.2, after a late Uldaman or Zul'Farrak); every run
clears it by hour 30.2. The model tries a main
stage a level under it and reaches Zul'Farrak at about level 41, so Maraudon at 46 left three of twelve runs without a clear
by hour 30; at 45 (its lead-ups 43, 44, 44, its Heroic 46) the gap from Zul'Farrak to Maraudon is 2.3 to 6.2 hours. The
replay XP the model farms between them is the Cathedral's until the team is 43, then Zul'Farrak's main stage (560 a floor
and 1,200 for Ukorz, so about 5,100 a run against Uldaman's 3,180). Uldaman's own hours here differ from the
"Wave 9 balance" table on some seeds (Murloc 3: 19.27 against 17.59). That run was not repeated at the base commit; the most
likely cause is the five new recruits changing the model's draws and contracts, so read the endgame rows against the
Uldaman hour on the same line.

## The Sunken Temple and Blackrock Depths (#92)

Maraudon opens the Temple (orders 19 and 20 since the wave 10 merge). Each main clear opens the next dungeon.
A repaired veteran save reads the same chain links and opens the next card at its first stage. It keeps its save version and earns
the stages, trophies, medals and Candles by playing. Blackrock Depths is the chain's finale.

| Dungeon | Stages in order | Main stage bosses | Trophy evolution |
|---|---|---|---|
| The Sunken Temple | Statue Circle (46), Atal'ai Sanctum (46), Dreaming Vault (47), main (48) | Atal'alarion, Jammal'an the Prophet and Ogom the Wretched, Weaver and Dreamscythe, Hazzas and Morphaz, Shade of Eranikus, Avatar of Hakkar | Shade of Eranikus becomes **Eranikus, Emerald Shade** with the Seal of the Sunken Temple |
| Blackrock Depths | Detention Block (48), Ring of Law (48), Grim Guzzler (49), Lyceum (49), Imperial Seat (50) | High Interrogator Gerstahn, a Ring challenger, Plugger Spazzring and Hurley Blackbreath, Lord Incendius, Emperor Dagran Thaurissan and Princess Moira | **Thaurissan, Dark Iron Emperor** with the Imperial Seal and **Incendius, Forge Lord** with the Ember of Incendius |

- **Statue circle.** Nature, Frost and Holy light three statues in that order, one per committed move. An out-of-order
  match leaves the current step intact. The floor stays open after the sentry falls. Atal'alarion arrives on the third
  match with his full countdown. The order holds in Heroic.
- **Blood of Hakkar.** Each move without a Heal match fills one mark. A Heal match drains the counter even at full team
  health. At three marks (two on Heroic) the Avatar strikes in addition to his usual pattern, and the counter empties.
  Siphon Flame turns Fire orbs into Shadow. Bloodfire Ward absorbs Fire near half health and opens the Heroic fight.
- **Ring of Law.** The gate draws Gorosh the Dervish, Grizzle, Eviscerator or Ok'thor the Breaker from the run RNG. Each has
  its own attack pattern. The selected challenger and its intent are stored with the run.
- **Imperial Seat.** Moira begins untargetable. If Dagran falls by the fifth move (third on Heroic), including to an active,
  she stands down. Otherwise she joins and restores up to 22% of Dagran's max HP. She can be targeted and starts her
  countdown on the next move. At half health Dagran shifts from Avatar of Flame to his Ironfoe pattern.
  On Heroic, Incendius also opens the Lyceum fight with Fire absorb.

The lead-up versions of Eranikus and Incendius can drop the same 3-star recruits as the main route. The main first clears
pay the trophies once. All three forms evolve at level 40, cap at 50 and have six latent slots. Eranikus plays Shadow/Nature
and delays enemies, Incendius plays Fire/Shadow with Fire generation and a Fire buff, and Dagran plays Fire/Holy with a shield.
Their recruits come from encounters. The seven lead-up first clears, two main first clears and eight medals add 21 one-time
Candles and the two weekly Heroics 4 a week (274 once and 61 a week with all of wave 10).
Swift takes 23 turns in the Temple and 17 in the Depths (22 and 15 before the wave 10 balance: the squads' mean p25 plus one). Restricted allows four creatures including the helper.

The Temple targets hours 28 to 32 and Blackrock Depths hours 32 to 36 in the economy model. The balance sim uses evolved
starter squads, with limit breaks to reach the stage's level, their late recruit and a borrowed adventurer. Lead-up stages
aim for 85 to 100% wins, main stages for 60 to 80% and the Temple Heroic for 50 to 70%, following the late bands in
`docs/research/pad_difficulty.md`. Blackrock Depths Heroic aims for 40 to 60% as the final challenge.

Balance sample on #92's branch, 30 runs per row and 160 candidate paths per move (the merged tree's 100-run rows and the
wave 10 tuning are under "Wave 10 integration"). Values are win percent and mean turns on a win.

| Route | Murloc | Kobold | Peon |
|---|---:|---:|---:|
| Temple, L48 | 87% / 25.0 | 100% / 30.5 | 83% / 25.4 |
| Temple Heroic, L49 | 50% / 26.9 | 100% / 32.6 | 50% / 27.1 |
| Depths, L50 | 87% / 17.1 | 93% / 21.8 | 53% / 18.2 |
| Depths Heroic, L50 | 50% / 15.7 | 83% / 25.2 | 27% / 18.9 |

The Heroics pool at 67% and 53%. The Kobold squad clears the Temple readily once geared and takes the longest there.
The Peon squad's Depths losses concentrate in the Lyceum and the Imperial Seat. Lead-up stages are short, with higher
win rates than their full routes. The Ring's repeat payout is 2,050 XP so it can serve as a short farm before a throne retry.

Economy runs with one-hour sessions, seeds 1 and 4, at 13 seconds per turn and 30 seconds per run. Hours are first clears.

| Squad | Temple, target 28 to 32 h | Depths, target 32 to 36 h |
|---|---:|---:|
| Murloc | 28.73 / 25.37 | 34.01 / 28.77 |
| Kobold | 36.32 / 34.20 | 42.58 / 38.90 |
| Peon | 29.90 / 26.04 | 33.13 / 29.48 |

The medians are 29.32 and 33.57 hours on this branch's direct route from Uldaman. The faster seed-4 Murloc and Peon
routes arrive early. Kobold runs spend longer farming after Uldaman and arrive late on both seeds. Recheck after the
Zul'Farrak and Maraudon insertion changes the route and adds replay options.

**Lore and art.** The statue colors replace the Classic room's directional order. Jammal'an's rites and the sentry's stone
duty read as Holy, while Ogom, Eranikus and Hakkar use Shadow. Each drake has a color tied to its attack pattern.
The Firelord's elemental lieutenant fights at the Lyceum gates in this route. The miners' stone, guard iron, ring grates
and furnace rooms use painted parallax layers. The Temple gets flooded masonry, a row of carved idols and Hakkar's blood altar.
Each display is checked against the local client files, including the Classic display shared by Atal'alarion and Grizzle.

## The Innkeeper's Ledger and holiday events (#73)

PAD brings players back with login bonuses and limited-time events (`docs/research/pad_progression.md` 1.1 and 1.7). Ours are
the Innkeeper's Ledger and three of WoW's own holidays. The rules are in `Core/Ledger.lua` and `Core/Events.lua`, the event
content in `Content/Events.lua`.

**The day** is the daily reset period, as for the daily dungeons (#67): the UI hands the core the server clock
(`UI.Data.clock`), and the period's date is the UTC date of the reset that opened it. `C_Calendar` is not used: the clock
the Candles already trust is enough to place a holiday. QA moves the emulator's server clock to show each event; no
override exists in the addon.

### The Innkeeper's Ledger

The first time Home shows in a daily period (the window's first open of the WoW day), the ledger stamps its next line and
pays it. The stamp is a commit: the reward is saved before the page plays, so closing the window or a `/reload` during the
stamp loses nothing and stamps nothing twice.

| Day | Pays |
|---|---|
| 1 | 250 gold |
| 2 | 2 Minor Healing Potions |
| 3 | an essence, the next colour each page (Fire on page 1, Frost on page 2, ...) |
| 4 | 500 gold |
| 5 | an Idol of Awakening (200 gold instead when the profile holds the most it can) |
| 6 | 2 Elixirs of the Mongoose |
| 7 | 1 Candle |

- A missed day pauses the ledger: the next stamp is the next line, whenever it comes. It never resets. After day 7 the page
  turns and day 1 comes again.
- Supplies over the bag's limit are not paid. A saved stamp day one day ahead of the clock counts as today (clock jitter);
  one further ahead is ignored, so a clock that was once wrong never locks the ledger.
- **The day (wave 6).** The day comes from the client's daily reset, or the reset saved with the last stamp when the client
  gives none (15:00 UTC before the first). The stamp saves its time and its reset. The next stamp waits until 24 hours
  have passed since the last one and today's day began after it, so a reset hint that is missing at one open and present
  at the next never stamps twice in one day. A stamp taken just before a reset holds the next one until the 24 hours are
  up; the ledger pauses, so no line is lost.
- **Candles.** Day 7 pays Economy's `ledger` source in a weekly family of its own (a guard cap of 2). A page needs seven
  different days, so it pays at most one Candle a week. It is repeatable, so it is in the weekly budget and not in the one-time total.
- **The page.** An inn ledger over the window: a parchment page in a leather frame under a lamp's glow, seven day cells (day
  7 a double gold cell), and the innkeeper's red wax seal (`tools/art/make_ledger.py`, a tankard pressed into the wax) on
  every stamped day. Today's seal comes down big and faint, lands with a ring of dust, a shake of the cell and a coin sound,
  and the reward rises out of the cell. A click skips to the end; a click after that, or Continue, closes the page.
- The scenarios written before the ledger run with its daily stamp off (`tools/qa/lib.mjs`, an in-memory patch of
  `UIL.AUTO`); the ledger's own scenarios turn it on.

### Seasonal events

Each event has a date window, a three-stage dungeon (#64's stage chain), a limited recruit, a gift on every win and a Home
banner. An event is live on every day whose date falls inside its window, both ends included; it arrives and leaves at the
daily reset, with Home open, like a daily dungeon.

| Event | Window | Stages (level): boss | Recruit |
|---|---|---|---|
| Hallow's End | Oct 18 to Nov 1 | Agamand Mills (9): Devlin Agamand; Brill Graveyard (14): Bayne; The Wickerman (20): elite Shrieking Banshee, Wickerman Guardian | Shrieking Banshee (3 stars, Shadow/Frost) |
| Feast of Winter Veil | Dec 16 to Jan 2 | The Snowy Road (9): Strange Snowman; Alterac Foothills (14): Alterac Yeti; The Greench's Lair (20): elite Alterac Yeti, The Abominable Greench | Metzen the Reindeer (3 stars, Frost/Holy) |
| Lunar Festival | the day before the lunar new year, for two weeks | Nighthaven (9): Moonkin Oracle; The Barrow Dens (14): Moonkin Matriarch; Lake Elune'ara (20): elite Moonkin Matriarch, Omen | Elder Stormbrow (3 stars, Holy/Nature) |

- **Windows.** Hallow's End and Winter Veil are WoW's fixed dates (the issue's "about Dec 15" is WoW's Dec 16). WoW's Lunar
  Festival opens the day before the lunar new year and runs two weeks (2025: Jan 28 to Feb 11; 2026: Feb 16 to Mar 2). The
  lunar new year comes from a table for 2024 to 2040 (`Events.LUNAR_NEW_YEAR`, from published Chinese calendars); a year
  outside it has no Lunar Festival rather than a guessed one. A Winter Veil that crosses New Year belongs to the year it
  started.
- **Opening.** An event dungeon opens with a Westfall clear, like a Lesser daily; its banner shows from the first Elwynn
  clear ("opens after Westfall" until then). Its stages open in order and stay open from year to year.
- **A run** carries its event and year from its start (`run.event`): begun inside the window, it plays on and pays after
  the window closes. A Start after the window is refused ("That festival has ended").
- **Candles.** Each stage's first win of an event year pays 1 Candle, the last stage 2: 4 an event, 12 a year. They go
  through Economy's `event` source, in a weekly family of its own (a guard cap of 8), and are guarded twice: by
  `profile.events[key] = { year, won }` and by a Candle key that lives 400 days. A stage won this year shows a tick. Event
  stages never pay the one-time first-clear Candle, so the one-time total stays 123 (153 since wave 7). #94 adds six more events on the same rules ("Six more holidays" below), 36 a year in all. Each stage's first clear (ever) still
  pays its first-clear XP and gold.
- **The recruit** is the boss's drop: 100% on the first win of the last stage, then the usual repeat chance. It is
  `limited`: never in the draw pool or the contract list, and the Book lists it (under its festival) once seen, so "See
  every creature" never waits a year. It comes back with its event every year.
- **The gift.** Every win brings one, on its own random stream: Hallow's End a Treat Bag (gold, an essence or an Idol),
  Winter Veil a Gaily Wrapped Present (the same, more generous), the Lunar Festival the elders' coins (40 gold a floor).
  Results names it. The elder coins are gold, so the issue's "Elder coins" adds no currency without a use.
- **Presents as orbs.** The Greench opens by wrapping 3 orbs (*Gift Wrap*, the Stockade's lock action) and wraps 3 more
  in his pattern. A wrapped orb is a locked orb: a match frees it. It wears the usual padlock; a ribbon skin is not built.
- **Displays.** Every enemy and recruit is its Classic NPC's own display, verified by `tools/extract/build_assets.py` (25
  new). The Headless Horseman has a model file in this client but no model-data row pointing at it (the Treasure Goblin's
  case, research 4.9), so there is no display for `SetDisplayInfo`; the Wickerman Guardian holds Hallow's End. The HD
  humanoids (Elder Stormbrow, the Undead Reveler) are a client check.
- **Home.** While an event is live its banner shares the top row with the daily's: the daily on the left, the event on the
  right, each with its name over its time left. The banner wears the festival's two colours, a ribbon edge, a pulsing glow
  behind its icon and a few twinkling sparks (looping alpha animations, no OnUpdate); the tooltip names the recruit and the
  Candles left this year. Clicking it opens the event's panel over the dungeon list: the dates and days left, the recruit,
  the gift and the three stages with Start, Replay or Locked and what each pays this year.
- **Scenery.** `tools/art/stage/hallows_end.py` (Tirisfal under a harvest moon, Brill's roofs, the burning Wickerman,
  jack-o'-lanterns), `winter_veil.py` (Alterac peaks at night, a lit Winter Veil tree with presents, the Greench's cave) and
  `lunar_festival.py` (Moonglade under fireworks, red lanterns, the elders' shrine).

**Pacing** (`bash tools/sim/par.sh 30 160 "event:"`). Each stage at its level with the team a player brings there: the L9
stage like a Lesser daily (the Deadmines' stage teams, plain leader and helper), the L14 stage like Shadowfang's Courtyard
(evolved leader and helper) and the L20 last stage like a Greater daily (the Forgotten Pool's evolved teams). One set of
enemy numbers serves all three stages through each floor's `scale` and `bossScale` (1.3 / 1.2, 2.3 / 1.8, 3.3 / 2.5), as the
daily tiers do; an elite that is a stage boss elsewhere takes the boss scale. Every older row of the default and Heroic
tables is byte-identical to 6e56bd0.

| Row (Murloc / Kobold / Peon) | Win % | Turns per win |
|---|---|---|
| Agamand Mills, The Snowy Road, Nighthaven (L9) | 100 / 100 / 100 each | 5.8 to 7.6 |
| Brill Graveyard, Alterac Foothills (L14) | 100 / 100 / 100 each | 4.8 to 6.5 |
| The Barrow Dens (L14) | 100 / 93 / 100 | 4.7 to 8.9 |
| The Wickerman (L20) | 100 / 100 / 100 | 7.0 to 10.5 |
| The Greench's Lair (L20) | 97 / 100 / 97 | 7.8 to 9.3 |
| Lake Elune'ara (L20) | 100 / 83 / 97 | 6.7 to 10.6 |

The last stages play about like a Greater daily (87 to 100%), a little harder for the Kobold squad against Omen. Their XP
sits a little under the daily tiers at the same levels: an event is for its Candles, gift and recruit.

## Ranking Tournaments (#93)

PAD's Ranking Dungeons (`docs/research/pad_progression.md` 1.1 and 1.3) score every clear of a limited dungeon and rank it
against every other player. Ours runs each week, scores the way the Proving Grounds do, and ranks you against the guildmates
and friends whose scores your client has heard. There is no server. The rules are in `Core/Tournament.lua`, the content in
`Content/Tournament.lua`, the transport in `UI/TournamentNet.lua` and the Home card, panel and board in
`UI/Screens/Home/Tournament.lua`.

**The week.** Its number is the Tuesday 15:00 UTC grid week nearest the end of the current week. The end comes from
`Economy.weekEnd`: the client's own weekly reset when it reports a believable one, Tuesday 15:00 UTC otherwise. Everyone on one
realm shares a reset, so everyone gets the same number; a region whose reset is within three and a half days of Tuesday 15:00
gets the same number with or without the hint.

**The dungeon** is one entry, `ns.Dungeons.tournament` (`kind = "tournament"`), outside the chain: no medals, Heroic, trophy,
unlock or first-clear pay. It opens with a Shadowfang Keep clear, like the Proving Grounds. Each week a seed made from the
week number alone draws two trash themes from thirteen (Elwynn wildlife, Riverpaw gnolls, Defias raiders, Ragefire troggs, the
Searing Blade, the Deadmines crew, Shadowfang's worgen and haunts, and the five daily-dungeon hosts), one of four elites, one of
fifteen bosses from Elwynn to Shadowfang Keep and the daily dungeons, and a team rule. Every week has five floors: theme A, theme
B, the elite with theme A, theme B again, and the boss with one add.

- Every enemy is reshaped as it spawns (`Tournament.shape`, called from `Run.scaledEnemy`) to its floor's strength in
  `ns.TournamentShape`: the Proving Grounds' floors (pool average times the floor's scale), and a boss a bit stronger than
  Rethilgore. A pool enemy keeps its share of its pool's average HP and ATK. An Elwynn wolf and a Shadowfang worg hit about
  equally hard here, so one week's score means what another week's does. The patterns and abilities are the enemies' own.
- A tournament enemy never recruits, the boss included, so the tournament is no way to farm a recruit early. Floor drops and
  Idols of Awakening roll as on any run. Every enemy was met before Shadowfang Keep, so the tournament spoils nothing.
- **The rule**: one week in three is open ("Any team"); the others use a Restricted medal's rule, No Fire or No healers,
  helper included. It is checked once, at Start (`tournamentRule`), and the panel names the creatures that break it. Small
  Team (four bodies) is left out, because it would move every score of that week. One family was in #93's rotation and left
  it at the wave 10 merge (the lead's call): its weeks won an S grade 5% of the time against 13% in open weeks, since most
  teams lose most of their members to it. No Frost and No Shadow left at #95 for the same reason (below).
- A run carries its week (`run.tournament = { week, rule, draw }`). `Stages.ofRun` reinstalls that week's floors, so a run that
  crosses the reset, or resumes after a `/reload` in the next week, plays and scores the dungeon it began.

**The score** is `Ranked.parts`, the Proving Grounds' four parts unchanged: 40 a turn under 24, 80 a combo in the best move up to
8, 1 per 100 damage up to 400, and up to 400 for HP left. The most is 2,400. A run that used a continue is not scored, though it
still pays its XP and gold. The best score of the week counts. A win whose week was already closed on Home is not scored.

**Grades and prizes.** Grades follow fixed thresholds, never rank, because ranking against five guildmates is not fair:

| Grade | Score | Prize, once a week |
|---|---|---|
| S | 2,015 | 16 Commendations, 1 Candle and the Champion title |
| A | 1,820 | 12 Commendations, 1 Candle |
| B | 1,650 | 8 Commendations |
| C | any win | 4 Commendations |

Reaching a grade pays its prize and the prizes below it that the week has not paid yet: 40 Commendations and 2 Candles at most.
The Champion title counts the weeks with an S (`profile.tournament.champion`). It shows as a badge on the board, on your row
and, through the wire, on your guildmates' boards.

**Candle effect.** The A and S Candles come from a new weekly family, "tournament", capped at 2. Each has a key per week and grade,
and a grade's Candle counts as claimed only once it is paid, so a win without a clock, or against a full balance, leaves it to
the next win that week. The one-time total does not move; the weekly total gains 2 (61 with all of wave 10, see "Candles").

**The board.** Scores travel on a prefix of their own, `PzlPeonsT`, so a score never takes a helper record's place in the
per-sender rate limit. They follow the helper transport's rules (#39, #61; `HelperNet.Shared`): one send gap for both
transports, nothing in combat or under chat lockdown, throttled sends retried, and whispers only to and from WoW or Puzzles
friends who are online.

- Wire: `S:<v>:<week>:<score>:<extra>` (a best score; extra `c<n>` = Champion weeks, display only) and `Q:<v>:<week>` (please
  send yours). `<v>` is 1, or 2 from week 2972 (#101, below). Your score goes to the guild and to online friends when it changes and at login. A request goes out at login and
  when the panel opens (at most once a minute). A guildmate's request is answered after a short delay, a friend's by whisper.
- What is read is checked like a helper record. The sender's name is display text only, one message a second per sender, own
  messages dropped, the week must be the receiver's, and the score a whole number from 0 to 2,400. The grade is never read from
  the wire. A lower score from someone already on the board is an old message and changes nothing. The board keeps 50 names,
  and once it is full a score below the lowest is not filed.
- The board is saved (`profile.tournament.board`), so it survives a `/reload` and a relog, and it is cleared when the week rolls over.

**The rule and boss draw from week 2972 (#101).** The first draw took the rule and the boss from each week's own seed, and
neighbouring weeks' seeds sit close together. A week repeated the week before's rule 74% of the time (chance is 33%) and its
boss 30% (7%). The coming year had 23 to 27 No Fire weeks of 52, six in a row from Dec 22 to Feb 2, and those weeks bar the
all-Fire Kobold squad. From week 2972 (it starts Tuesday 2026-12-15 15:00 UTC; `Tournament.DRAW_FROM`, one constant) the rule
and the boss come from shuffled blocks (`Tournament.drawn`):

- The weeks from 2972 split into blocks of three for the rules and fifteen for the bosses. Each block is a shuffle of the whole
  list from the block's own seed, so each rule takes exactly one week in three and each boss one week in fifteen. When a block
  would open with the entry the block before ends on, its first two swap. The swap never moves a block's last entry, so a week
  needs only its own block's seed and the one before's; nothing walks from 2972. Block 0 checks against week 2971's first draw.
- The themes, elite and boss add still come from the week's own seed, so only the rule and the boss change.
- Over 520 weeks no rule or boss repeats the week before's, and each rule takes 33%. No Fire is never two weeks in a row.

**Mixed versions (#101).** Every client derives the week's dungeon from the week number, so guildmates agree only if they run
the same draw. The plan is a cutover week plus the wire version:
- Before week 2972 the new build makes the first draw exactly (`tests/tournament_draw_test.lua` runs a frozen copy of the old
  code beside the new one over the 520 weeks before it). Old and new clients build the same dungeon and send `S:1`/`Q:1`, so
  their boards are shared as before.
- From week 2972 a message carries version 2 (`Tournament.wireVersion(week)`). An old client reads version 1 only, so it drops
  every new client's message for those weeks. A new client drops a version 1 message for those weeks, since its sender
  played the old draw's dungeon. Old and new clients keep separate boards from then on, and no board mixes scores from two
  dungeons. The format is unchanged apart from the number, so the old client's own version check is what keeps it out.
- A save from an old client can hold a week from 2972 on: its best and board were scored in the old draw's dungeon. New records
  carry `draw = 2` (`profile.tournament.draw`, optional, no save bump). Load repair drops the best, grade and board of a record
  without it for such a week. The grades it paid stay paid, so nothing pays twice, and it is never sent. A run started by an
  old client in such a week (`run.tournament` without `draw`) finishes but is not scored ("not scored. The addon updated
  during this run").
- Moving the cutover means changing `DRAW_FROM`. The test pins it to 2972, so a move has to update the test too.

**When the team breaks the rule (#101).** The panel adds a row under the rule line: "Needs: no Fire creature, helper
included." and a button. If a saved team meets the rule with the same helper, the button reads "Use Team 2" and switches to it
(`D.switchTeam`). If no saved team meets it, "Build a team" opens Team. If only the borrowed helper breaks the rule, "Change
helper" opens the helper list. The row pushes the grade chips and the board down, and the board then shows five rows instead
of six. During a run the row is hidden, since teams cannot change.

**The week's end.** The first look in a new week (Home, a heard score, or a Start) closes the old week and keeps your place on
its board (one plus the scores above yours). The panel then shows "Last week: 1st of 6". A place pays nothing (1.0). Until
1.0, first of five or more paid 300 gold and 10 Commendations; it went because every other score on the board comes over the
wire, where a one-line `/script` can send any number, so a forged score could take the bonus from an honest player. A save
that was paid before keeps its "First place paid ..." line for that week.

**Hidden players (1.0).** A right-click on another player's row asks "Hide <name>?". Hiding takes their entry off the board
now and drops their scores from then on (`Tournament.hear` returns "hidden"), every week, until the player shows them again.
"Hidden (N)" sits left of Ask again when anyone is hidden: its tooltip names up to ten, and a click asks "Show hidden
players?" and clears the list. A shown player's score returns the next time they send it, or on Ask again (once a minute).
The list is `profile.tournament.hidden = { [norm] = name }`, at most 50, kept through the week's end and a draw change, and
cleaned by `Tournament.repair` like the board (an optional field, so no save version change).

**Home** (from the Shadowfang clear, with no run in progress): the card sits at the right of the banner row. It fills the row
alone or takes half of it beside the daily banner, and shows your best grade and score, your place, or the time left to the
reset. Beside the daily and a holiday banner it is a 44 px icon tile with your best grade on its corner, so the other two keep
room for their names; its tooltip has the rest. Clicking it opens the panel over the dungeon list: the week's
themes and boss, the rule (with who breaks it), four grade chips (ticked once paid; the tooltip has the prize), the board
(top six, your row kept on it, Friend or Guild, Champion badges), Ask again and Start. Results reuses the Proving Grounds'
score box ("Grade A, 1,888 points"), with a news line for your board place and one for the prizes this win paid
("Grades C to S: 40 Commendations and 2 Candles"), and "Tournament Champion this week!" for an S.

**Balance** (`bash tools/sim/par.sh 30 160 tournament | python -I tools/sim/tournament_scores.py`): ten weeks from the week of
2025-11-25, with the Proving Grounds' teams (each squad with its Shadowfang helper, plain and evolved, and the worgen roster) at
levels 20 and 24, 30 runs a row. In a rule week a team plays without its offenders (the helper too). That is a worst case,
since a player brings substitutes. Rows win 93 to 100% in open weeks. In No Fire weeks the Kobold squad keeps only its
Tunneler and wins none of its runs (it falls on floors 2 and 3), and the Peon squad with its plain leader wins 23 to 50%,
losing on the last two floors; the Murloc squad and the worgen roster win 87 to 100%.

| Weeks | Wins | p25 | p50 | p75 | p90 | S | A | B |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Open (4) | 1,674 | 1,720 | 1,840 | 1,960 | 2,040 | 13% | 58% | 85% |
| No Fire (2) | 492 | 1,659 | 1,800 | 1,920 | 2,040 | 12% | 45% | 76% |
| No healers (4) | 1,633 | 1,661 | 1,800 | 1,920 | 2,000 | 9% | 46% | 76% |

The table is #95's rotation (open, No Fire and No healers, a week in three each); the open weeks are the same four as
before. The wave 10 tree's ten weeks drew No Frost twice (S 6%) and No Shadow three times (S 7%); #93's own run had a One
family week at S 5%, A 18%, B 42%.

**Which rules stay (#95, the lead's call).** Each rule over the same ten weeks (`TOURNAMENT_RULE=<rule> bash
tools/sim/par.sh 30 160 tournament`), so the dungeons are the same and only the rule differs. A rule stays when its S share
is within about 3 points of the open weeks':

| Rule on all ten weeks | Wins | S | A | B |
|---|---:|---:|---:|---:|
| Any team | 4,173 | 12% | 54% | 83% |
| No Fire (stays) | 2,495 | 12% | 46% | 74% |
| No healers (stays) | 4,115 | 11% | 50% | 79% |
| No Frost (left) | 2,666 | 4% | 34% | 64% |
| No Shadow (left) | 2,907 | 6% | 32% | 60% |

No Fire weeks lose more runs (the Kobold starter squad cannot win them without substitutes), but the wins grade like open
weeks'. Counted per run instead of per win, an S comes 7.1% of the time in No Fire weeks, 10.6% in No healers weeks and 11.8%
in open weeks; the rule kept No Fire on the share of wins, as the issue measured it.

The open weeks land on the Proving Grounds' own curve (S 13%, A 55%, B 87%), so its thresholds carry over unchanged. A rule week
is harder for a team that loses members to it. The grades stay fixed anyway, as the issue asks.

**Not built.** A global board (there are no servers). Rule weeks for one family by name ("Murlocs only"): that would bar two of
the three starter squads outright, and the generic One family rule was dropped as too harsh (above). A board history beyond
last week's line.

### Six more holidays (#94)

Six more of WoW's holidays run on the same framework (`Content/Events2.lua`; the window rules are in `Core/Events.lua`), so the
year has a festival most months. Each is a three-stage dungeon, a limited 3-star recruit, a gift on every win and a Home banner,
and pays 4 Candles per event year (1, 1 and 2). `ns.EventOrder` lists all nine; its order is also the banner's priority when two
run at once.

| Event | Window (the rule) | Stages (level): boss | Recruit |
|---|---|---|---|
| Love is in the Air | the first Monday on or after Feb 3, for 14 days | The Apothecarium (9): Apothecary Baxter; Perfume Cellar (14): Apothecary Frye; The Laboratory (20): elite Frye, Apothecary Hummel | Peddlefeet (3 stars, Holy/Shadow) |
| Noblegarden | Easter Monday for a week (Easter + 1 to Easter + 8) | Elwynn Meadow (9): Meadow Thief; Stonefield Farm (14): Mega Rabbit; The Egg Grove (20): elite Mega Rabbit, The Evil Rabbit | Noblegarden Bunny (3 stars, Nature/Holy) |
| Children's Week | the first Monday on or after Apr 27, for 7 days | Orphanage Yard (9): Rusty Toy Golem; The Toy Shop (14): Battle Chicken; The Play Field (20): elite Rusty Toy Golem, Clockwork Dragonling | Mechanical Squirrel (3 stars, Frost/Nature) |
| Midsummer Fire Festival | Jun 21 to Jul 5 | The Bonfire Hills (9): Ahunite Coldwave; The Melt Pool (14): Ahunite Frostwind Lord; Ahune's Throne (20): elite Frostwind Lord, Ahune, the Frost Lord | Festival Flamekeeper (3 stars, Fire/Frost) |
| Brewfest | Sep 20 to Oct 6 | The Distillery (9): Dark Iron Brewmaster; Festival Tent (14): Dark Iron Brewmaiden; Direbrew Hollow (20): elite Brewmaiden, Coren Direbrew | Brewfest Ram (3 stars, Shadow/Fire) |
| Pilgrim's Bounty | the Sunday before US Thanksgiving to the Sunday after (Thanksgiving - 4 to + 3) | The Cranberry Bog (9): Gobbler Gus; The Pumpkin Patch (14): Patch Watcher; The Feast Table (20): elite Patch Watcher, Old Tom, King of the Flock | Plump Turkey (3 stars, Fire/Nature) |

- **Dates follow WoW's own rules.** Blizzard sets each year's dates by hand, and they differ between retail and Classic. So each window is
  a rule fitted to every retail window found, not a table of years that would run out. `tests/events2_test.lua` pins every date below:
  - Love is in the Air: Feb 6 to 20 2023 (a Monday: [Wowhead's 2023 guide](https://www.wowhead.com/news=331335/love-is-in-the-air-2023-guide-and-holiday-updates)
    was posted that day; the Feb 20 end is from a search listing, not read on the page), Feb 5 to 19 2024
    ([Blizzard](https://worldofwarcraft.blizzard.com/en-us/news/24064535); the post gives no year, and it mentions Wrath Classic and Feb 5 was a
    Monday in 2024), Feb 3 to 17 2025 (the last day is
    [Wowhead's](https://www.wowhead.com/news=371093/last-day-for-love-is-in-the-air-2025-event-ends-feb-17th)), Feb 9 to 23 2026
    ([Warcraft Wiki](https://warcraft.wiki.gg/wiki/Love_is_in_the_Air)). The wiki's old fixed "Feb 7 to 20" is the 2006 launch.
  - Noblegarden: Apr 1 to 8 2024 ([Blizzard's weekly news](https://worldofwarcraft.blizzard.com/en-us/news/24078327)), Apr 21 to 28
    ([Blizzard](https://worldofwarcraft.blizzard.com/en-gb/news/10045863), posted Apr 21 with no year; its links point at 2014, when Easter was
    Apr 20, and 2025 has the same dates), Apr 6 to 13 2026
    ([Warcraft Wiki](https://warcraft.wiki.gg/wiki/Noblegarden)). Each starts the Monday after Western Easter (Mar 31 2024, Apr 20 2025,
    Apr 5 2026). The wiki's prose says "starts on Easter Sunday", but its own dates and Blizzard's start a day later. Classic runs it on
    Easter Sunday alone.
  - Children's Week: Apr 29 to May 6 2024 (an Icy Veins guide, seen in a search listing only: the page refused the fetch; Blizzard then extended
    it a week), Apr 28 to May 5 2025
    ([Blizzard](https://news.blizzard.com/en-gb/article/24194664/befriend-the-orphans-of-azeroth-during-children-s-week)), Apr 27 to May 4 2026
    ([Warcraft Wiki](https://warcraft.wiki.gg/wiki/Children%27s_Week)). Classic runs two weeks; we keep retail's one. Two fully read
    sources (2025, 2026) and one listing (2024) back the Monday rule; an undated Blizzard post ("Apr 30 to May 7") fits it only if it is 2018, so it is not counted.
  - Midsummer Fire Festival and Brewfest are fixed dates: Jun 21 to Jul 5 and Sep 20 to Oct 6
    ([Midsummer](https://warcraft.wiki.gg/wiki/Midsummer_Fire_Festival), [Brewfest](https://warcraft.wiki.gg/wiki/Brewfest); Blizzard's blog
    gives the same Brewfest dates). Older guides end them a day early (Jul 4, Oct 5).
  - Pilgrim's Bounty: Nov 20 to 27 2022 ([Gamewatcher](https://www.gamewatcher.com/world-of-warcraft-pilgrims-bounty-2022-event-start-end-dates), retail), Nov 19 to 26 2023
    ([Blizzard](https://worldofwarcraft.blizzard.com/en-us/news/24029405)), Nov 23 to 30 2025 ([Warcraft Tavern](https://warcrafttavern.com/wow/guides/pilgrims-bounty-guide); a Warcraft Secrets
    guide agrees by its title, and one other guide says Nov 24 to Dec 1), Nov 22 to 29 2026 ([Warcraft Wiki](https://warcraft.wiki.gg/wiki/Pilgrim%27s_Bounty)). Thanksgiving
    fell on Nov 24 2022, Nov 23 2023, Nov 27 2025 and Nov 26 2026, so each window starts the Sunday before. Older years started on a Monday
    (Wowhead's 2013 guide: Nov 25 to Dec 2), Classic starts later in the week (Nov 22 to 28 in 2022), and a Nov 26 to Dec 3 2024 listing looks
    like Classic's; we follow the current retail Sunday start.
  - The rules are weekday, Easter and Thanksgiving arithmetic on the date the daily reset opens (`Events.easter`, `Events.thanksgiving`,
    `Events.weekdayOnOrAfter`; integer maths only, so Lua 5.1 and the emulator agree). They answer for any year; the Lunar Festival's table
    ends in 2040. Tests check Easter and Thanksgiving for 1990 to 2060, and each rule's weekday, length and season for 2000 to 2060.
- **Two festivals at once.** The Lunar Festival and Love is in the Air share about 140 days across 2024 to 2040 (every year but one);
  Noblegarden and Children's Week share 3 days (2038 is one of those years). A third never joins: `tests/events2_test.lua` walks every day
  of those years. Home gives the first event in `ns.EventOrder` the banner and puts a "+1" over its icon. The banner's tooltip names the
  other, and the open panel has an "Also: <other>" button that swaps the panel and the banner to it. Start, the yearly Candles and the gift
  work for either, and the choice is kept while both run. Two events' 8 Candles fill the event family's weekly guard cap (8) exactly.
- **Opening, runs, recruits and gifts** are #73's: an event dungeon opens with a Westfall clear, a run carries its event year, and each
  recruit drops only from its dungeon's last boss (100% on the first win, then the usual repeat chance). A limited recruit shares its boss's
  main colour, except Ahune (Frost) who drops the Fire Flamekeeper, listed in `tests/content_test.lua` beside the two older exceptions.
- **Twists** use the enemy actions the game already has, so there is no new board rule, orb type or playback:
  - Love is in the Air: *Perfume Spray* turns every Frost orb into a Heart (a buff; Hummel opens with it) and *Cologne Cloud* blights 3 orbs
    (a debuff). Each boss uses one or both.
  - Noblegarden: *Egg Hunt* hides 5 orbs for two moves, the eggs among the orbs, and the gift is the hunt's bonus gold: 55 gold a floor,
    over the Lunar Festival's 40. Egg orbs that pay gold from the board would need a new orb type and a payout in the core; this keeps the
    gold and drops the orb.
  - Children's Week is the gentle one. Its toys hit for about 20% less than the other events' foes at the same level, its worst effect is a
    *Confetti Cannon* that dims 3 orbs, and the last boss is a wind-up dragon. The orphans are the setting in each stage's text, not a team
    mechanic.
  - Midsummer: Ahune and his Frostwind Lord freeze 3 orbs with *Ice Block*, and the flame-keepers' *Keeper's Flame* turns every Frost orb to
    Fire. Fire orbs freeing locks on their own would change the lock rule for every dungeon, so any match frees a lock as before.
  - Brewfest: *Hops Haze* sets 4 orbs spinning for 3 moves (the board is drunk) and *Keg Toss* drops two light bombs with a long fuse (the trash mobs and the Brewmaiden). Coren's *Direbrew Kegs* drop three heavier ones, and he opens with the haze. The kegs were first three heavy ones on every trash mob: a QA run lost to bombs it never defused (one toss was 37% of a Level 22 team's HP), so only the last boss throws those.
  - Pilgrim's Bounty: *Bountiful Table* feeds the team by turning every Nature orb into a Heart, and *Cranberry Splat* dims 4 orbs. Old Tom
    opens with the table.
- **Displays** (`tools/extract/dungeon_assets.json`, 28 new keys; each is CDI to CMD to a model in this client's files). Not every NPC in the
  issue has a display here, so: Apothecary Hummel, Baxter and Frye wear Forsaken apothecary displays (Faranell's, Renferrel's and Lydon's);
  Ahune wears the Ice Giant's; Coren Direbrew and the Dark Iron brewers wear Dark Iron dwarf displays; there is no turkey display row
  (`turkey.m2` has a model row and no display row, the Headless Horseman's case), so the wild turkeys wear the Ancona and Prairie Chicken
  displays. Peddlefeet is Classic NPC 16075, Kwee Q. Peddlefeet. Children's Week's toys are Classic NPCs (the Mechanical Chicken, Squirrel
  and Dragonling, the Rusty Harvest Golem, the Battle Chicken); the Evil, Good and Mega Rabbits and the Ram are their own. The HD humanoids
  and the tiny models (rabbits, chickens, the squirrel) are a client check.
- **Scenery.** Six painters in `tools/art/stage/`, through the same three-layer pipeline: `love_is_in_the_air.py` (a rose-lit laboratory
  yard with flasks and heart garlands), `noblegarden.py` (a Goldshire meadow at dusk with painted eggs), `childrens_week.py` (an orphanage
  play yard with toys and bunting), `midsummer.py` (a bonfire hill with ribbon poles that meets a glacier wall), `brewfest.py` (a timbered
  beer hall with kegs and bunting) and `pilgrims_bounty.py` (a long feast table under bare oaks).
- **Candles: the yearly budget goes from 12 to 36.** Nine events, 4 each. Neither the one-time total nor the weekly cap moves: events
  repeat, so they sit in the event family, up to 4 in a week with one festival live and up to 8 on the days two overlap.

**Pacing** (`bash tools/sim/par.sh 30 160 "event:"`). The rows are appended after every older row: the full `par.sh 30 160` table (530 rows at 50c8f31) is byte-identical
through its last old row, followed by these 54 (Brewfest's nine rows were re-run after its kegs were lightened). The same three stage teams as #73's events (a Deadmines team at 9, an evolved Shadowfang team at 14, an evolved Blackfathom
team at 20), on a day inside each window.

| Event: stages at L9, L14, L20 (Murloc / Kobold / Peon win %) | Turns per win |
|---|---|
| Love is in the Air: 100 / 100 / 100 each | 5.6 to 7.7, 4.6 to 7.4, 7.6 to 9.6 |
| Noblegarden: L9 100 each; L14 100 / 100 / 97; L20 100 / 97 / 100 | 5.1 to 7.9, 5.2 to 6.8, 6.8 to 11.8 |
| Children's Week: 100 / 100 / 100 each | 5.6 to 6.4, 4.4 to 5.6, 6.9 to 9.4 |
| Midsummer: L9 and L14 100 each; L20 100 / 100 / 97 | 6.2 to 6.9, 5.7 to 6.4, 7.8 to 8.8 |
| Brewfest: 100 each at all three levels | 6.0 to 7.1, 4.6 to 7.6, 7.1 to 10.0 |
| Pilgrim's Bounty: L9 97 / 100 / 100; L14 100 each; L20 100 each | 5.9 to 7.4, 4.6 to 8.2, 7.0 to 11.2 |

They sit with #73's three (97 to 100% and a Kobold 83% on Lake Elune'ara). Children's Week plays shortest, as it should: its stages end in
4.4 to 9.4 turns against 4.6 to 11.8 for the others.

### Late rewards (#102)

From the second whole-game review (finding 8): a level-47 team cleared the holiday stages (levels 9 to 20) in 3 to 7 moves,
their recruits joined at level 1, a present held 200 gold for a player with 43,533, the Quartermaster sold Idols to a player
with every awakening open, and the Tomes panel had nothing to feed once the team hit level 50.

**The Greater tier.** Every holiday has a second tier, the way the dailies have Lesser and Greater. Each event has two
dungeons (`spec.tiers`): the Lesser (the event as above) and the Greater (`<event dungeon>_greater`, `tier = "greater"`).
The Greater has the same three stages, enemies and layout, scaled to levels 30, 35 and 40, and opens with a Gnomeregan
clear (`ns.EventGates.greater`; Gnomeregan's recommended level is 30). It keeps its own stage progress, clears, best turns
and first-clear XP and gold. Its XP and gold sit a little under the chain's lead-up stages at the same levels.

| Greater stage | Level | Scale (boss) | Floor XP / gold | Boss XP / gold | First clear XP / gold |
|---|---:|---|---|---|---|
| First | 30 | 5.0 (4.0) | 115 / 48 | 175 / 135 | 190 / 340 |
| Second | 35 | 7.0 (5.6) | 140 / 56 | 215 / 160 | 240 / 400 |
| Last | 40 | 8.0 (6.2) | 165 / 68 | 250 / 205 | 420 / 500 |

- **Candles.** The Greater tier pays none: no yearly Candle and no first-clear Candle. The Lesser tier still holds the
  year's 36, and `Events.yearCandles` counts only it.
- **The gift.** Its gold is 5 times the Lesser's (`giftMult`): a Winter Veil present holds 1,000 gold, the elders pay 200
  a floor. Essences and Idols are unchanged.
- **The recruit.** The limited recruit won on the Greater tier joins at level 30 (`recruitLevel`), not 1. A duplicate
  levels nothing (it raises the skill as before), and a Lesser win still joins at level 1.
- **Home.** The event panel has two tabs over the stage rows, "Lesser Lv 9 to 20" and "Greater Lv 30 to 40" ("Locked"
  until Gnomeregan). A Greater stage row shows its first clear's gold where the Lesser row shows the year's Candles. The
  Greater tier plays on the festival's painted stage.

**Balance** (`bash tools/sim/par.sh 30 160 "greater L30|greater L35|greater L40"`). The 81 rows are appended after every
older row, so the rest of the table is byte-identical. Each stage is played by the chain's team at that level: the L30 stage
like the Scarlet wings' rows (Gnomeregan's helper), the L35 stage like Razorfen Downs' (the late recruit), the L40 stage
like Zul'Farrak's (the late recruit, limit-broken), every own member evolved.

| Greater stages (nine events, three squads) | Win % (lowest / mean) | Turns per win |
|---|---|---|
| L30 | 100 / 100 | 4.5 to 7.1 |
| L35 | 90 / 99.1 | 4.4 to 7.9 |
| L40 | 90 / 98.1 | 6.5 to 10.1 |

The chain at the same levels: the Chapel Graves (L30) 100%, the Gong (L35) 100% and the Bone Pile (L36) 90 to 97%, the
Basilisk Pit (L40) 100%.

**The Quartermaster's Idol.** The Idol row (`whileLocked` in `Content/Quartermaster.lua`) shows only while some owned
creature still has a locked awakening. With every awakening open it leaves the list, and it comes back with the next
creature that has one locked.

**Tomes at the cap.** When the creature in the Tomes panel is at its level cap, a "Feed a bench creature" button turns the
panel to a creature off the active team that can still take XP (the highest level with room, then the rarest).

## Wave 10 integration (#91, #92, #93, #94)

**The chain.** Uldaman opens Zul'Farrak (42), then Maraudon (45), the Sunken Temple (48) and Blackrock Depths (50), the
chain's end; the Proving Grounds follow. Orders: Uldaman 16, Zul'Farrak 17, Maraudon 18, the Temple 19, the Depths 20, the
Proving Grounds 21. No save version: `Profile.repair` reads the four chain links (#91's and #92's repairs together), so a v13
save past Uldaman finds only Zul'Farrak open and the other three open one by one, every first clear, Candle, medal and trophy
still to earn (`tests/wave10_chain_test.lua`).

**Clashes the merge exposed.** The auto-merge kept both branches' `unlock` lines on Uldaman (Lua takes the second, the
Temple's); Uldaman opens Zul'Farrak and Maraudon opens the Temple now. `Run.reinforce` takes #91's waves and the Mallet and
#92's statue circle and Ring pool in one function. Morphaz shared Noxxion's portrait (Spell_Nature_Acid_01) and has
Ability_Creature_Poison_02. Gahz'rilla Slam's icon (Ability_Hunter_Pet_TurtleCrush) is not in the client's listfile; it is
Ability_Hunter_Pet_Turtle. `tools/check_paths.py` read StageArt's literal entries only, so the 96 layers #91, #92 and #94
build in loops went unchecked; it reads the loops now (147 layers, 0 bad). The `zones` scenarios scrolled to the top of Home
in at most 20 steps, too few with twenty-one chain cards.

**Candles.** 274 once (233, #91's 20, #92's 21), 61 a week (51, #91's and #92's four Heroics, #93's tournament family of 2)
and 36 a year from the nine holidays (#94), see "Candles". `tests/wave10_chain_test.lua` derives all three from content.

**Ranking Tournaments (the lead's call).** One family left the rule rotation; see "Ranking Tournaments".

**Home with every banner.** The daily, a festival with its "+1" and the tournament tile fit the top row at UI scale 1.0
and 0.64 (`tools/qa/shots_home_wave10.mjs` asserts the rectangles). A half or third festival banner hides its ribbon lines,
which crossed the stacked name.

### Wave 10 balance: the endgame's squads (the lead's call)

The targets (`docs/research/pad_difficulty.md`, the late bands): main stages 60 to 80% at the recommended level, Heroics
50 to 70, Blackrock Depths' Heroic 40 to 60, lead-up stages 85 to 100. The rows are the endgame's `*e+helper` rows at 100
runs (`DIAG=1 bash tools/sim/par.sh 100 160 "<the four dungeons' keys and their stage keys>"`), Murloc / Kobold / Peon.
Rule for every change: every row through Uldaman stays byte-identical and the main chain's hours through Uldaman do not move.

**What the squads die to (`DIAG=1`).** The Murloc squad has the least team HP (6.9k to 7.6k) and dies to big hits: Zum'rah
and Ukorz in Zul'Farrak, Landslide in Maraudon, Hakkar's blood in the Temple, the Emperor in the Depths. The Peon squad has
the most (9.0k to 10.8k) and wears down: Ukorz's floor, Maraudon's second and third floors, the Lyceum and the Emperor. The
Kobold squad almost never dies. Process-local trials (100 runs, nothing committed) found why:

- The wave 9 Fire and Frost subs are not it: without them the Temple reads 100 / 97 and the Depths 95 / 77 for Kobold, as
  before; the squad is only slower.
- The Tunnel Warden's active, a 50% shield for 2 turns, is most of it: at 25% (measured on a trial tree with an earlier,
  stronger Captain and no decree) Kobold's Zul'Farrak goes from 96 to 88, Maraudon 86 to 76, the Depths 97 to 87 and their
  Heroic 81 to 66. In the Temple the Ore Hauler's Heal orbs also keep Hakkar's blood clock empty, so it stays at 98.
- Enemy numbers move the other squads more: every Temple enemy's ATK x1.15 takes Murloc from 80 to 71 (Heroic 60 to 42),
  Peon 82 to 76 (57 to 42) and Kobold 100 to 97 (94 to 82). Fire wards on Jammal'an and Eranikus left Kobold at 99: the
  bot stops matching Fire for two turns.

The Warden's shield is a level-12 skill: trimming it moves wave 9's Kobold rows and the Kobold squad's whole chain, so it is
left for a decision (see NOTES.md; #95 took it, "Endgame balance (#95)" below). What this pass changed:

- **The Candle Captain** (the pacing below): the Candle Guard's late step at its limit-broken cap. The Captain is x1.03 of the
  Guard's stats at the retained level and keeps its 3-turn strike; at x1.1 with a 2-turn strike every Kobold endgame row
  rose 5 to 17 points with the same borrowed helper.
- **Emperor Thaurissan's Imperial Decree**, a fourth action in his opening pattern (above half health; his Ironfoe pattern
  below half is unchanged): every skill waits 2 turns. Kobold loses its shield and Heal orbs for a while, and above half he
  hits on two actions of four instead of two of three (Avatar of Flame is his shield), where Peon wore down. Swift in the
  Depths is 17 turns now and in the Temple 23 (the squads' mean p25 plus one; 15 and 22 before).

Tried and dropped: Landslide's hit at x2.8 (Murloc's Maraudon 88 to 87), Stoke the Forge for 1 turn (Peon's Depths
Heroic stayed at 29: the "absorb" cause only means one hit was absorbed on the floor), Ironfoe at x0.7 (Murloc's Depths 83
to 72 but Peon 64 to 55), Theradras as Holy and Celebras as Shadow (faster runs, the same wins: the squads die on other
floors), Velratha, the Shadowhunter and Nekrum out of Nature (no change), Gerstahn's interrogation alone (no change) and a
hex in Vyletongue's pattern (no change).

Win % at 100 runs, Murloc / Kobold / Peon, before (the merged tree, c947bb9) and after (this tree), turns per win after:

| Row (target) | Before | After | Turns after |
|---|---|---|---|
| Zul'Farrak L42 (60 to 80) | 78 / 91 / 72 | 78 / 92 / 72 | 22.9 / 31.4 / 27.0 |
| Zul'Farrak Heroic L43 (50 to 70) | 67 / 65 / 54 | 67 / 75 / 54 | 24.0 / 30.0 / 27.5 |
| Maraudon L45 (60 to 80) | 88 / 75 / 61 | 88 / 82 / 61 | 20.3 / 34.0 / 26.0 |
| Maraudon Heroic L46 (50 to 70) | 71 / 76 / 38 | 71 / 76 / 38 | 23.2 / 41.1 / 31.1 |
| The Sunken Temple L48 (60 to 80) | 80 / 100 / 82 | 80 / 100 / 82 | 25.2 / 29.0 / 25.3 |
| The Sunken Temple Heroic L49 (50 to 70) | 60 / 95 / 57 | 60 / 93 / 57 | 26.1 / 31.4 / 26.5 |
| Blackrock Depths L50 (60 to 80) | 83 / 95 / 64 | 85 / 97 / 72 | 17.9 / 22.2 / 21.4 |
| Blackrock Depths Heroic L50 (40 to 60) | 54 / 85 / 29 | 59 / 68 / 37 | 17.8 / 23.5 / 22.0 |
| The lead-up stages (85 to 100) | 96 to 100 | 96 to 100 | |

Changed rows: every Kobold endgame row (the Captain) and the six Depths rows (the decree); every Murloc and Peon row
outside the Depths is byte-identical, and so is every row through Uldaman (`bash tools/sim/par.sh 30 160`: the first 530
lines match 50c8f31's). Still out, with their causes: the Kobold squad nearly everywhere (the shield and Heal orbs, above;
the Captain adds 7 to 10 in Zul'Farrak's Heroic and Maraudon), Murloc's Maraudon (88; Frost against three Nature bosses, and
its losses are on Vyletongue's and Landslide's floors, which colour does not move) and Depths (85, inside the noise of 100
runs from 80), Peon's two late Heroics (38 and 37: no defensive active, and the lasting Foul Waters keep Poison on its board
in Maraudon), and Peon's Temple (82, 2 over).

### Wave 10 pacing: the whole chain's hours

The economy model (`bash scripts/lua.sh tools/qa/review78_economy.lua <squad> 45x1 <seed>`, seeds 1 to 4, ordinary speed:
13 s a turn, 30 s a run). Forty-five one-hour sessions instead of thirty, since thirty stop at hour 30, before the Depths'
32 to 36; the first 30 hours of a 45x1 run match a 30x1 run to the hundredth (Kobold seed 1, through Maraudon).

**What the merge moved, before any tuning.** The base (50c8f31, `25x1`) reproduces the wave 9 table to the hundredth. The
merged tree (c947bb9) moves every run's main-chain hours, most by minutes and a few by hours, both ways (Murloc 3's Uldaman
17.59 to 19.60, Kobold 1's Downs 16.87 to 20.72; Kobold 2's Uldaman 21.36 to 20.25, Peon 2's 18.69 to 17.02). The likely
cause: the new recruits are in the Candle draw pool from the first draw (a drop anywhere makes a creature eligible), so the
draws, contracts and teams differ from early on. Nothing was tuned for it. Through Uldaman, base / merged:

| Run | The Cathedral | The Downs | Uldaman |
|---|---|---|---|
| Murloc 1 | 14.83 / 14.67 | 15.69 / 15.78 | 16.59 / 16.52 |
| Murloc 2 | 15.44 / 15.00 | 16.14 / 16.16 | 16.83 / 16.62 |
| Murloc 3 | 15.52 / 17.88 | 16.43 / 19.40 | 17.59 / 19.60 |
| Murloc 4 | 14.18 / 15.14 | 15.40 / 15.58 | 16.12 / 17.18 |
| Kobold 1 | 15.62 / 16.19 | 16.87 / 20.72 | 19.42 / 20.93 |
| Kobold 2 | 16.36 / 16.14 | 20.99 / 17.64 | 21.36 / 20.25 |
| Kobold 3 | 15.50 / 15.98 | 17.85 / 17.63 | 20.26 / 19.66 |
| Kobold 4 | 14.39 / 14.76 | 15.50 / 18.79 | 17.98 / 19.00 |
| Peon 1 | 15.41 / 15.40 | 16.91 / 16.56 | 17.40 / 17.27 |
| Peon 2 | 16.29 / 15.31 | 17.93 / 16.80 | 18.69 / 17.02 |
| Peon 3 | 14.98 / 16.27 | 15.76 / 16.80 | 17.22 / 18.91 |
| Peon 4 | 13.00 / 13.09 | 14.46 / 14.52 | 15.31 / 16.64 |

**The Candle Captain's hours.** The late step changes Kobold's runs only, from the hour its Guard reaches 40 (after
Uldaman); every Murloc and Peon run and every hour through Uldaman is identical to the hundredth. Kobold, before / after:

| Seed | Maraudon | The Sunken Temple | Blackrock Depths |
|---|---|---|---|
| 1 | 29.28 / 28.71 | 37.03 / 33.72 | 41.69 / 37.09 |
| 2 | 27.10 / 26.75 | 35.83 / 30.81 | 42.29 / 33.76 |
| 3 | 33.58 / 29.48 | 44.88 / 37.42 | not by 45 / 42.69 |
| 4 | 26.78 / 25.50 | 35.18 / 30.76 | 41.50 / 34.40 |

**The whole chain** (this tree), each main stage's first clear in play hours:

| Run | The Cathedral | The Downs | Uldaman | Zul'Farrak (20 to 24) | Maraudon (24 to 28) | The Temple (28 to 32) | The Depths (32 to 36) |
|---|---|---|---|---|---|---|---|
| Murloc 1 | 14.67 | 15.78 | 16.52 | 19.70 | 23.20 | 28.04 | 30.82 |
| Murloc 2 | 15.00 | 16.16 | 16.62 | 19.61 | 23.90 | 27.46 | 31.54 |
| Murloc 3 | 17.88 | 19.40 | 19.60 | 24.35 | 29.63 | 36.06 | 41.70 |
| Murloc 4 | 15.14 | 15.58 | 17.18 | 19.87 | 23.12 | 26.96 | 29.92 |
| Kobold 1 | 16.19 | 20.72 | 20.93 | 23.89 | 28.71 | 33.72 | 37.09 |
| Kobold 2 | 16.14 | 17.64 | 20.25 | 22.91 | 26.75 | 30.81 | 33.76 |
| Kobold 3 | 15.98 | 17.63 | 19.66 | 24.30 | 29.48 | 37.42 | 42.69 |
| Kobold 4 | 14.76 | 18.79 | 19.00 | 22.15 | 25.50 | 30.76 | 34.40 |
| Peon 1 | 15.40 | 16.56 | 17.27 | 21.00 | 23.95 | 29.73 | 37.28 |
| Peon 2 | 15.31 | 16.80 | 17.02 | 21.18 | 25.02 | 29.47 | 32.35 |
| Peon 3 | 16.27 | 16.80 | 18.91 | 25.85 | 28.36 | 33.41 | 40.72 |
| Peon 4 | 13.09 | 14.52 | 16.64 | 19.91 | 22.17 | 27.84 | 30.22 |

Against the targets: Zul'Farrak is in band on five runs (early: Murloc 1, 2 and 4 and Peon 4, 19.6 to 19.9; late: Murloc
3, Kobold 3 and Peon 3, 24.3 to 25.9), Maraudon on three (early: Murloc 1, 2 and 4 and Peon 1 and 4, 22.2 to 23.9; late:
Murloc 3, Kobold 1 and 3 and Peon 3, 28.4 to 29.6), the Temple on five (early: Murloc 2 and 4 and Peon 4, 27.0 to 27.8;
late: Murloc 3, Kobold 1 and 3 and Peon 3, 33.4 to 37.4) and the Depths on three (early: Murloc 1, 2 and 4 and Peon 4, 29.9
to 31.5; late: Murloc 3, Kobold 1 and 3 and Peon 1 and 3, 37.1 to 42.7). Kobold 2 and 4 now land the Temple and the Depths
in band. The squads arrive apart and stay apart: the fast seeds come off an early Uldaman (16.5 to 17.2) and the late ones off
a late one (Murloc 3 19.60, Kobold 1 20.93, Peon 3 18.91, all moved by the merge above) or a slow farm. Every squad farms
Zul'Farrak's main stage from level 43 (`Goals.replayStage`: it pays 5,120 XP a run, Maraudon's 3,750), the Kobold squad at
about 31 turns a run against 23 and 27. No XP or reward tune was made: one would move every squad's hours together.

**The early game.** The new-player walkthrough (`R78_UNTIL=deadmines node tools/qa/review78_newplayer.mjs <out> kobold
7801`) reached Westfall at team level 7.4, Ragefire Chasm at 10.0 and the Deadmines at 12.0, and cleared the Deadmines at
minute 45.5 with one loss (Ragefire, a big hit), against wave 9's 39.4 and none: the draw pool again (its recruits differ
from the first draw). No early number was tuned.

## Endgame balance (#95)

The lead's four calls on the rows wave 10 left out of band (issue #95). Every number is at 100 runs
(`DIAG=1 bash tools/sim/par.sh 100 160 "<the four dungeons' keys and their stage keys>"`), Murloc / Kobold / Peon, before
(ea288ac) and after. The new sim knobs (`ACTIVE`, `ACTIVE_FX`, `ENEMY_PATTERN`, `CREATURE`, `TOURNAMENT_RULE`) and the
economy model's `REPLAY_XP` change nothing unless set.

| Row (target) | Before | After | Turns per win after |
|---|---|---|---|
| Zul'Farrak L42 (60 to 80) | 78 / 92 / 72 | 78 / 90 / 72 | 22.9 / 31.5 / 27.0 |
| Zul'Farrak Heroic L43 (50 to 70) | 67 / 75 / 54 | 67 / 70 / 54 | 24.0 / 29.8 / 27.5 |
| Maraudon L45 (60 to 80) | 88 / 82 / 61 | 81 / 74 / 69 | 20.1 / 35.1 / 24.4 |
| Maraudon Heroic L46 (50 to 70) | 71 / 76 / 38 | 64 / 55 / 61 | 22.8 / 41.7 / 26.4 |
| The Sunken Temple L48 (60 to 80) | 80 / 100 / 82 | 80 / 100 / 84 | 25.2 / 28.8 / 25.1 |
| The Sunken Temple Heroic L49 (50 to 70) | 60 / 93 / 57 | 60 / 90 / 57 | 26.1 / 31.5 / 25.8 |
| Blackrock Depths L50 (60 to 80) | 85 / 97 / 72 | 85 / 96 / 68 | 17.9 / 22.4 / 20.5 |
| Blackrock Depths Heroic L50 (40 to 60) | 59 / 68 / 37 | 59 / 66 / 47 | 17.8 / 22.9 / 21.9 |
| The lead-up stages (85 to 100) | 96 to 100 | 96 to 100 | |

Still out, with their causes: Kobold's Zul'Farrak (90), Temple (100, Heroic 90) and Depths (96, Heroic 66), which no shield
trim the early bands allow can reach (below); Murloc's Maraudon at 81 and Depths at 85, and Peon's Temple at 84, all within
the 100-run noise of 80.

**1. The Tunnel Warden's shield: 40%.** The trim costs the Scarlet wings far more than the endgame, so the early bands set it.
Kobold rows at 50% (before), 40% (this tree) and 25%, with a 1-turn shield and a 9-turn cooldown also tried:

| Kobold row (target) | 50% | 40% | 25% | 50%, 1 turn | 50%, cooldown 9 |
|---|---|---|---|---|---|
| The Graveyard L31 (65 to 85) / Heroic L32 (50 to 70) | 83 / 54 | 78 / 50 | 77 / 44 | 75 / 45 | 72 / 37 |
| The Library L32 (60 to 80) / Heroic L33 | 86 / 61 | 83 / 54 | 77 / 46 | 80 / 45 | 83 / 67 |
| The Armory L34 / Heroic L35 | 86 / 69 | 82 / 56 | 67 / 44 | 82 / 56 | 66 / 50 |
| The Cathedral L36 / Heroic L37 | 69 / 67 | 61 / 58 | 49 / 49 | 56 / 54 | 48 / 50 |
| Razorfen Downs L38 / Heroic L39 | 69 / 62 | 65 / 58 | 60 / 50 | 63 / 53 | 63 / 53 |
| Uldaman L39 / Heroic L40 | 81 / 73 | 66 / 70 | 62 / 59 | 73 / 61 | 77 / 64 |
| Zul'Farrak L42 / Heroic L43 | 92 / 75 | 90 / 70 | 84 / 70 | 92 / 73 | 93 / 66 |
| Maraudon L45 / Heroic L46 (before Landslide, below) | 82 / 76 | 82 / 68 | 67 / 62 | 82 / 76 | 80 / 81 |
| The Temple L48 / Heroic L49 | 100 / 93 | 100 / 90 | 98 / 90 | 99 / 90 | 98 / 90 |
| The Depths L50 / Heroic L50 | 97 / 68 | 96 / 66 | 92 / 60 | 97 / 67 | 96 / 64 |

At 40% the Graveyard Heroic sits on its floor (50) and every other early Kobold row stays in its band, or comes closer where
it was over (the Library 86 to 83, the Armory 86 to 82); the Library's, Armory's and Cathedral's Heroics drop to 54, 56 and
58. At 25% the Cathedral and four Heroics fall out. Shore Up now shields 40% for 2 turns every 6 against Dig In's 50% every
7: about 7% less a turn (0.133 of each hit against 0.143), so the evolved skill is a little under its base. In the endgame
the trim's own gain is the Heroics: Zul'Farrak's (75 to 70) and, with Landslide, Maraudon's (69 at 50% to 55 at 40%; its
main stage reads 75 and 74, `ACTIVE=kobold_tunneler_ascended_call.reduce=0.5` on this tree). What the trim cannot reach: the Temple, where Kobold never dies on the main stage (its Ore Hauler's Heal orbs keep
Hakkar's blood empty; 98 even at 25%), the Depths (92 at 25%) and Zul'Farrak's main stage (84 at 25%).

**2. Peon's attrition: the Shire Marshal.** Peon lost Maraudon to attrition on floors 2 and 3, where the corrupted waters put
Poison orbs on the board after every move (for the whole run in the Heroic), and the Depths Heroic on Incendius's floor and
to the Emperor's big hits. The fix is a late evolution in the Peon line: after one limit break, at 45, the Shire Steward
steps to the Shire Marshal (4 stars, a Dawn Crystal and 2,000 gold; `evolveAtCap = 5`, the Candle Guard's rule with the
levels past the cap as a number). Its skill, Muster the Shire, is Call to Arms (Team ATK x1.5 for 2 turns, cooldown 5) and
turns every Poison orb Holy; only Maraudon makes Poison orbs in the endgame, so elsewhere it is Call to Arms. Its range is
the Steward's x1.19: a tenth above it at 45 and a sixth at 50, since a 4-star grows at the full rate to 50 where limit
levels grow at a quarter. That growth carries the Depths Heroic. Peon trials (the Steward's skill replaced or extended):

| Peon trial | Maraudon L45 / Heroic | Temple L48 / Heroic | Depths L50 / Heroic |
|---|---|---|---|
| Before | 61 / 38 | 82 / 57 | 72 / 37 |
| A 30% heal and 3 Heal orbs, cooldown 6 (on the Grave Warden) | 91 / 78 | 100 / 96 | 100 / 87 |
| A 30% shield for 2 turns, cooldown 6 (on the Grave Warden) | 64 / 40 | 94 / 90 | 87 / 53 |
| Call to Arms and Poison to Heal (the Steward's stats) | 87 / 78 | 82 / 57 | 72 / 37 |
| Call to Arms and Poison to Holy (the Steward's stats) | 77 / 64 | | |
| The Marshal at 45, x1.11 (just above the Steward there) | 63 / 55 | 83 / 57 | 74 / 36 |
| The Marshal at 45, x1.19 (this tree) | 69 / 61 | 84 / 57 | 68 / 47 |

Replacing the Grave Warden's Open Grave (Heal to Shadow) lifts the Temple by itself (Heal orbs drain Hakkar's blood), so the
step went on the Steward. At 40, the Steward's own cap, the step came before Uldaman fell on one economy seed (Peon 4's
Uldaman 16.64 to 16.62), so it waits for a limit break; no Peon row or hour through Zul'Farrak moves now.

**3. Murloc's Maraudon: Landslide at x1.25.** The colour matchup is a small part of it: with every Maraudon enemy made Holy
(no edge for Frost or Nature anywhere), Murloc's Maraudon read 81 / 81 / 86 at L44 to L46 and its Heroic 68, against 87 /
88 / 86 and 71. Murloc dies to big hits on Landslide's and Gizlock's floors (it has the least HP), and any colour that slows
it there speeds up Kobold's Fire. Trials, Murloc at L44 / L45 / L46 and Heroic, Kobold and Peon at L45 and Heroic:

| Maraudon trial | Murloc | Kobold | Peon |
|---|---|---|---|
| Before (with the trim and the Marshal at 40) | 87 / 88 / 86, 71 | 82 / 68 | 79 / 70 |
| A Frost ward in Landslide's pattern | 91 / 91 / 89, 83 | 86 / 75 | 85 / 74 |
| Landslide Frost | 84 / 83 / 81, 77 | 87 / 71 | 78 / 65 |
| Gizlock Frost | 86 / 87 / 87, 61 | 84 / 70 | 81 / 67 |
| Gizlock Shadow | 88 / 88 / 88, 66 | 84 / 68 | 80 / 68 |
| Landslide Frost and Gizlock Shadow | 82 / 83 / 82, 69 | 86 / 72 | 76 / 66 |
| Landslide, Gizlock and Rotgrip ATK x1.15 | 87 / 86 / 86, 68 | 79 / 60 | 76 / 62 |
| Landslide HP and ATK x1.2 | 81 / 84 / 83, 66 | 74 / 57 | 69 / 61 |
| Landslide HP and ATK x1.25 | 81 / 81 / 79, 64 | 74 / 55 | 69 / 61 |

A ward in a pattern costs the boss an attack, so it made the floor easier. Landslide's x1.25 is on the main stage's floor 5
only (`bossScale = 1.25`), so his Earth Song Falls keeps its numbers (96 / 97 / 97). It lands on every squad, and every
squad was at or over Maraudon's top: it brings Kobold's Maraudon into band too (82 to 74, Heroic 68 to 55).

**4. Tournaments.** No Frost and No Shadow left the rotation; No Fire and No healers stay ("Ranking Tournaments", above).

**Swift medals** stay: the squads' p25 at the recommended level is 16 / 29 / 25 in Zul'Farrak (24), 13 / 31 / 22 in Maraudon
(23), 18 / 25 / 22 in the Temple (23) and 12 / 19 / 17 in the Depths (17).

**Changed `par.sh 30 160` rows** (659 lines against ea288ac, 65 changed):

- 49 Kobold `*e` rows, the Warden in each: the four Scarlet wings at all three levels and their Heroics, and the stages
  `hound_gallery`, `the_stacks`, `training_grounds`, `chapel_gardens`, `inquisitors_cell`; `bone_pile`, `gluttons_run`, the
  Downs and its Heroic; `the_dig`, `map_chamber`, `hall_of_crafters`, Uldaman and its Heroic; Zul'Farrak at L41 to L43 and
  its Heroic (not its lead-ups); `foulspore_cavern`, `wicked_grotto`, `earth_song_falls`, Maraudon at L44 to L46 and its
  Heroic; `statue_circle`, `atalai_sanctum`, the Temple and its Heroic; `grim_guzzler`, `the_lyceum`, the Depths and its Heroic.
- 4 Murloc rows (Landslide): Maraudon at L44 to L46 and its Heroic.
- 12 Peon rows (Landslide, and the Marshal from 45): Maraudon at L44 to L46 and its Heroic; `atalai_sanctum`, `dreaming_vault`,
  the Temple and its Heroic; `grim_guzzler`, `the_lyceum`, the Depths and its Heroic.

Every other row is byte-identical: every Murloc and Peon row through Zul'Farrak, their `earth_song_falls` and other lead-ups
under 46, and every row of the other rosters.

### #95 pacing: the endgame's hours

The economy model (`bash scripts/lua.sh tools/qa/review78_economy.lua <squad> 45x1 <seed>`, seeds 1 to 4), each main stage's
first clear in play hours, before (ea288ac, which reproduces "Wave 10 pacing" to the hundredth) / after:

| Run | Uldaman | Zul'Farrak (20 to 24) | Maraudon (24 to 28) | The Temple (28 to 32) | The Depths (32 to 36) |
|---|---|---|---|---|---|
| Murloc 1 | 16.52 | 19.70 | 23.20 | 28.04 | 30.82 |
| Murloc 2 | 16.62 | 19.61 | 23.90 / 23.87 | 27.46 / 27.33 | 31.54 / 31.47 |
| Murloc 3 | 19.60 | 24.35 | 29.63 | 36.06 | 41.70 / 43.26 |
| Murloc 4 | 17.18 | 19.87 | 23.12 | 26.96 | 29.92 / 29.87 |
| Kobold 1 | 20.93 / 21.69 | 23.89 / 23.88 | 28.71 / 29.60 | 33.72 / 33.68 | 37.09 / 36.97 |
| Kobold 2 | 20.25 / 19.88 | 22.91 / 23.65 | 26.75 / 27.15 | 30.81 / 31.75 | 33.76 / 34.97 |
| Kobold 3 | 19.66 / 18.77 | 24.30 / 22.93 | 29.48 / 28.81 | 37.42 / 34.36 | 42.69 / 38.38 |
| Kobold 4 | 19.00 / 18.89 | 22.15 / 20.93 | 25.50 / 26.23 | 30.76 / 30.06 | 34.40 / 33.83 |
| Peon 1 | 17.27 | 21.00 | 23.95 | 29.73 / 28.56 | 37.28 / 34.09 |
| Peon 2 | 17.02 | 21.18 | 25.02 | 29.47 / 28.12 | 32.35 / 30.67 |
| Peon 3 | 18.91 | 25.85 | 28.36 / 28.95 | 33.41 / 34.36 | 40.72 / 37.17 |
| Peon 4 | 16.64 | 19.91 | 22.17 | 27.84 / 26.91 | 30.22 / 29.57 |

Every Murloc and Peon hour through Zul'Farrak is the same to the hundredth. Kobold's moves from the Cathedral on, since the
model evolves the Tunneler in its first hours (its Cathedral 16.32, 15.48, 16.27, 14.66 against 16.19, 16.14, 15.98, 14.76;
its Downs 18.65, 17.00, 17.49, 18.67 against 20.72, 17.64, 17.63, 18.79). The late seeds came in by 3.5 to 4.3 hours for
Kobold 3 and Peon 3 (38.38 and 37.17) and Peon 1 lands in band (34.09). Murloc 3 went the other way (43.26): Landslide is
Murloc's only change, and it cost that seed 1.56 hours between the Temple (36.06, unchanged) and the Depths. That seed was
already the slowest: its fifth member is an unevolved 3-star that trails the team (level 41 at Maraudon), and it loses 75
of its 525 farm runs against Murloc 1's 6 of 866. Two Kobold hours before Zul'Farrak got worse: seed 3's Cathedral (15.98
to 16.27, now past the band's 16) and seed 1's Uldaman (20.93 to 21.69, late before).

**No XP tune.** A trial with every endgame stage's floor and boss XP at x1.25 (`REPLAY_XP`, on this tree with the Marshal at
x1.11) brought the late seeds 0.6 to 2.7 hours earlier (Murloc 3 43.26 to 40.78, Kobold 3 38.38 to 37.74, Peon 3 to 34.26)
and the early ones with them (Kobold 4 33.83 to 30.85, out of the band; Murloc 1, 2 and 4 to 29.7 to 30.2; Peon 4 to
28.65). The Depths runs in band stay at three of twelve, so the tune would only spread the squads further from the band's
early side. Nothing through Uldaman moved in the trial.

### Review 2: Celebras's form

**Why seed 3 is late in every squad.** The economy model's draws use the seed alone (`SEED * 31 + 7`), so seed 3 of every
squad draws the same creatures, and its first draw is Celebras the Redeemed. As the first 3-star he takes slot 5 and keeps
it all game (the model only swaps slot 5 for a higher rarity, and nothing better comes). He was the one 3-star in the draw
pool with no 4-star form (the other 14 all evolve), one of its weakest attackers (ATK 70 to 210, tied with Rhahk'Zor; only
Ghamoo-ra is lower) and the only one with no awakening for an attack colour (his orb awakening is Enhanced Heal), so he stays a 3-star capped at 40, then 45 after a 25,200-gold limit break, and never gets the second
(50,400 gold and 10 Nature essences): the Murloc trace holds him at 45/45 from hour 33 to the end. Seeds 1, 2 and 4 draw
Wolf Master Nandos, Archaedas and Edwin VanCleef, who evolve to 4-stars (cap 50). Swapping the draw streams (the model's
`DRAW_SEED`) moves the whole gap with the draws: seed 1's boards with seed 3's draws reach the Depths at 37.19 (Murloc,
30.82 before) and 39.74 (Peon, 34.09); seed 3's boards with seed 1's draws at 35.57 (Murloc, 43.26) and 31.29 (Peon, 37.17).
Murloc 3 loses 89 runs against 11 to 36 for the other Murloc seeds, 75 of them farm runs (37 at the Scarlet Cathedral, 27 in
Zul'Farrak), and its farm runs take more turns from the first hour (10.1 a run at the Deadmines against 8.2 to 8.6).

**A model artifact on top.** The model (and the balance sim, `tools/sim/sim.lua`, which has the same rule) presses a skill
only when every effect's own condition holds, and Cleansing Waters (cleanse, then heal 25%) needs the team below 55% *and*
poisoned or with 3 Blight orbs. That is rare outside Maraudon, so the model almost never uses Celebras's skill. A player heals
when the team is low. `SKILL_GATE=any` in the economy model lets either condition press it; it changes only skills that both
cleanse and heal (Cleansing Waters and the Scarlet Adept's Flash Heal). The sim still reads the old rule.

**The fix: a 4-star form** (the review's candidate; #105 replaced it with a level 45 trophy step, see "#105 and #106" below). Celebras evolves the way the generated boss forms do (Edwin VanCleef's, Hogger's): a Nature
essence at level 12 and 1,000 gold, into Celebras, Keeper of the Grove (4 stars, cap 50, his stats x1.6, Enhanced Nature
Orbs added; Clear Waters: cleanse and heal 30%, cooldown 5; Grove Reborn: his leader skill with the forms' Elemental HP
x1.1). He keeps his model; the icon is Spell_Nature_Tranquility. The model evolves him at hour 0.4 (Peon) to 1.0 in seed 3.
No sim row has Celebras, and the default sim table (`PAR=6 bash tools/sim/par.sh 30 160`) is byte-identical to 97f421e's (659
lines).

**Hours** (the economy model, `45x1`, ordinary speed). Seeds 1, 2 and 4 of all three squads are byte-identical to 97f421e with
the form (the whole report, not only the hour table), so only seed 3 moves. The model's `SKILL_GATE=any` leaves 8 of those 9
runs byte-identical and Murloc 2's hour table identical (it differs from hour 44.04, in a Heroic after the chain). Seed 3, each
main stage's first clear in play hours: before / with the form / `SKILL_GATE=any` without the form / both:

| Run | Shadowfang (3 to 4) | Cathedral (12 to 16) | Downs (16 to 19) | Uldaman (17 to 20) | Zul'Farrak (20 to 24) | Maraudon (24 to 28) | Temple (28 to 32) | Depths (32 to 36) | Losses |
|---|---|---|---|---|---|---|---|---|---|
| Murloc 3 | 3.29 / 3.25 / 3.09 / 3.12 | 17.88 / 15.82 / 16.74 / 15.51 | 19.40 / 17.03 / 17.32 / 16.96 | 19.60 / 18.21 / 18.52 / 18.29 | 24.35 / 22.86 / 23.07 / 22.55 | 29.63 / 27.48 / 27.58 / 25.28 | 36.06 / 32.40 / 33.58 / 31.37 | 43.26 / 37.42 / 38.04 / 37.55 | 89 / 45 / 36 / 22 |
| Kobold 3 | 3.22 / 3.21 / 3.32 / 3.22 | 16.27 / 15.43 / 15.63 / 15.39 | 17.49 / 17.62 / 17.71 / 17.70 | 18.77 / 19.94 / 19.30 / 19.03 | 22.93 / 23.41 / 23.84 / 22.75 | 28.81 / 28.13 / 28.66 / 27.52 | 34.36 / 32.99 / 35.03 / 31.44 | 38.38 / 38.53 / 40.68 / 34.58 | 44 / 20 / 19 / 7 |
| Peon 3 | 3.81 / 3.17 / 3.04 / 3.05 | 16.27 / 15.22 / 16.17 / 15.07 | 16.80 / 16.66 / 16.97 / 16.61 | 18.91 / 18.25 / 17.69 / 17.43 | 25.85 / 24.33 / 21.99 / 21.41 | 28.95 / 27.14 / 26.02 / 25.41 | 34.36 / 31.28 / 31.05 / 29.42 | 37.17 / 35.48 / 34.69 / 31.79 | 72 / 45 / 32 / 8 |

Seed 3 moves from Celebras's evolution on (hour 0.4 to 1.0; with the skill rule alone, from his first heal), and every
row before the Scarlet wings stays in its band (Shadowfang 3.04 to 3.32; Westfall, Ragefire and the Deadmines within 0.02).
The form alone brings all three Cathedrals into band (15.22 to 15.82), Murloc 3's Downs, Uldaman, Zul'Farrak and Maraudon
(its Temple, 32.40, misses by 0.4), and Peon 3's Maraudon, Temple and Depths (its Zul'Farrak, 24.33, misses by 0.3). With the model's skill rule as well, Murloc 3 is in band everywhere but the Depths, Peon 3's Depths comes in
early (31.79), and Kobold 3 lands its Depths (34.58), which is the Kobold endgame's own review, not tuned here.

**What is left: Murloc 3's Depths (37.42).** The Temple to the Depths takes Murloc 3 about 5 to 6 hours against 2.8 to 4.1
for the other Murloc seeds. Its 3-star Murlocs reach 45/45 and wait there for a second limit break (50,400 gold
each), while the 4-stars level past 50 (the Depths' arrival line with the form: 4*L52, 3*L50, 3*L45, 3*L45, 4*L51),
so the team average the chain waits on (`Goals.farBehind`) climbs on two members. Limit-break gold holds it there: with
every limit break at half price (`PROG="LIMIT_GOLD=0.25"`, on this tree) Murloc 3 takes 1.4 hours from the Temple (31.32) to
the Depths (32.68, in band; it arrives with 4*L50, 3*L49, 3*L48, 3*L47, 4*L49), but Murloc 1 moves too, from Maraudon on (its
Depths 30.82 to 29.81, further early), the same spread the endgame XP trial ("#95 pacing") gave. A catch-up aimed at the
members furthest under the team (a limit break or bonus XP below the team's average) was not run. Limit breaks in the Next line's order (lowest member first, the
model's `LB_ORDER=lowest`) change nothing: the report is byte-identical, because the cheaper 4-star breaks are the only ones
affordable when they happen. Nothing here touches it.

**Kobold 1's Uldaman (21.69).** Not Celebras (seed 1 draws Nandos). Its Candle Guard (a 2-star form, cap 30) sits at its 35
cap from hour 16.5 to 19.5 waiting for its second limit break (31,000 gold) and trails the team by two to three levels from
then on (L37 at Uldaman against 39 and 40). The team arrives at L37.8, loses at 20.17, and the model then waits half a level
before trying again, 1.5 hours at level 38. `RETRY_RUNS=3` (try again after three other runs) clears it at 20.60, still
late. It would also move most other runs: by the baselines' counts of farm runs after a loss, 9 of the 12 wait longer than
three runs somewhere (inferred, not run). It stays a model knob.

The model's new knobs (`TRACE`, `DRAW_SEED`, `SKILL_GATE`, `LB_ORDER`, `RETRY_RUNS`, and the sim's `CREATURE`, `ACTIVE_FX`
with `AWAKEN` and `FORM` for content trials) change nothing unless set. Trials that did not make the tree, Murloc 3's Depths:
Celebras's ATK x1.11 and Enhanced Nature Orbs (38.79), and the form at 45 with a Maraudon item, with the skill rule (37.07,
identical to the rule alone through Maraudon).

### #105 and #106: the draw and the endgame's hours (wave 11)

**What shipped.**
- **Draws prefer creatures the player does not own** (#106; "Draws prefer what you lack" in "Recruit draws").
- **Celebras's form comes like his Maraudon peers'.** Celebras evolves at level 45 as written, which
  `Progression.evolveLevel` holds at the 3-star cap of 40, as it does for Theradras (45) and Gahz'rilla (42). He also needs
  4,000 gold and the Scepter of Celebras, a new trophy that Maraudon's first clear pays as its second (`rewards.trophy2`).
  This replaces review 2's level-12 Nature-essence step. As a trophy form his leader skill follows the trophy-form rules in
  `tests/balance_test.lua`. It is Clean Falls: Elemental HP x1.35, RCV x1.4, and Elemental ATK x2, x2.6 at 5+ combos (one
  scope, so Home's two-line helper line holds it).
- **Every drawable 3-star has a 4-star form** (`tests/wave11_celebras_test.lua`).
- **The skill gate is the default.** `SKILL_GATE=any` becomes the economy model's default, and the sim bot
  (`tools/sim/sim.lua`) gets the same rule: a heal or a cleanse is reason enough to press a skill. `SKILL_GATE=all` is the
  old rule in both. The default sim table (`PAR=4 bash tools/sim/par.sh 30 160`) is byte-identical to a40b86c's (659 lines).

**What did not ship: the pool that grows with progress.** A new player's pool would be Elwynn's Hogger and Murloc Forager,
so every seed's first 3-star is Hogger, whose 4-star form comes at level 12. In the 12 default-stream runs the early chain
ran ahead of its bands. Murloc 2's Downs moved from 16.16 to 14.78 and its Uldaman from 16.62 to 14.90. Peon 1's moved from
16.56 to 15.10 and 17.27 to 16.03. Six of the eight Murloc and Peon runs, and Kobold 4's Downs (18.67 to 15.79), ended
further out than at the base, which fails #106's acceptance gate, so the gate was reverted. Shadowfang came earlier too
(in its 3 to 4 band on 2 runs of 12, against 8 at the base).

**Hours.** The economy model (`45x1`), each milestone's first clear in play hours, as median [range] (runs in band).
- **Base:** a40b86c, one draw stream per seed (12 runs).
- **Gated:** the four commits with the pool gate, one stream (12 runs).
- **Shipped:** three draw streams per seed: the default and `DRAW_SEED` = seed + 10 and seed + 20 (36 runs).

| Squad | Milestone (target) | Base | Gated | Shipped |
|---|---|---|---|---|
| Kobold | Cathedral (12 to 16) | 15.46 [14.66..16.32] 3/4 | 15.08 [14.50..15.54] 4/4 | 15.77 [14.43..18.84] 8/12 |
| Kobold | Downs (16 to 19) | 18.13 [17.00..18.67] 4/4 | 16.62 [15.79..16.78] 3/4 | 17.59 [15.72..21.85] 9/12 |
| Kobold | Uldaman (17 to 20) | 19.91 [18.89..21.69] 3/4 | 18.63 [17.48..19.19] 4/4 | 19.68 [17.14..22.31] 7/12 |
| Kobold | Zul'Farrak (20 to 24) | 23.53 [20.93..23.88] 4/4 | 22.77 [22.45..23.39] 4/4 | 23.25 [20.82..28.85] 9/12 |
| Kobold | Maraudon (24 to 28) | 27.64 [26.23..29.60] 2/4 | 28.09 [26.32..30.53] 2/4 | 28.20 [24.49..36.18] 5/12 |
| Kobold | Temple (28 to 32) | 32.37 [30.06..33.68] 2/4 | 32.06 [30.23..32.63] 2/4 | 31.90 [28.42..38.97] 7/12 |
| Kobold | Depths (32 to 36) | 36.12 [33.79..41.70] 2/4 | 35.45 [33.17..38.08] 3/4 | 36.24 [31.09..41.80] 4/12 |
| Murloc | Cathedral | 15.07 [14.67..15.82] 4/4 | 13.67 [12.93..13.86] 4/4 | 15.11 [12.58..16.61] 11/12 |
| Murloc | Downs | 15.97 [15.58..17.03] 2/4 | 15.34 [14.65..16.29] 1/4 | 16.38 [13.91..20.52] 7/12 |
| Murloc | Uldaman | 16.90 [16.52..18.21] 2/4 | 15.70 [14.90..17.47] 1/4 | 17.08 [15.16..20.77] 5/12 |
| Murloc | Zul'Farrak | 19.79 [19.61..22.86] 1/4 | 18.41 [17.73..18.80] 0/4 | 20.79 [18.32..23.08] 8/12 |
| Murloc | Maraudon | 23.54 [23.12..27.48] 1/4 | 21.77 [20.29..22.52] 0/4 | 23.95 [20.89..29.51] 5/12 |
| Murloc | Temple | 27.68 [26.96..32.40] 1/4 | 25.96 [25.27..27.76] 0/4 | 28.12 [23.89..32.92] 5/12 |
| Murloc | Depths | 31.14 [29.87..37.42] 0/4 | 30.33 [28.22..33.72] 1/4 | 31.34 [28.04..36.31] 4/12 |
| Peon | Cathedral | 15.27 [13.09..15.40] 4/4 | 14.63 [13.95..15.41] 4/4 | 15.48 [13.36..16.66] 9/12 |
| Peon | Downs | 16.61 [14.52..16.80] 3/4 | 15.52 [15.10..15.97] 0/4 | 16.12 [14.19..18.22] 7/12 |
| Peon | Uldaman | 17.14 [16.64..18.25] 3/4 | 16.96 [16.03..18.53] 2/4 | 17.44 [15.47..20.23] 7/12 |
| Peon | Zul'Farrak | 21.09 [19.91..24.33] 2/4 | 21.38 [19.63..24.89] 2/4 | 21.30 [18.17..23.87] 10/12 |
| Peon | Maraudon | 24.48 [22.17..27.14] 2/4 | 24.87 [23.41..28.67] 2/4 | 25.39 [22.58..29.04] 7/12 |
| Peon | Temple | 28.34 [26.91..31.28] 3/4 | 28.92 [28.63..30.23] 4/4 | 29.31 [25.96..32.27] 7/12 |
| Peon | Depths | 32.38 [29.57..35.48] 2/4 | 32.11 [31.44..33.03] 2/4 | 32.63 [27.90..36.36] 7/12 |

The shipped tree fails the gate as well, in both directions. On its default stream, against the same runs at the base,
seed 3 is late again: Celebras is still its first draw, and his form now waits for Maraudon (Murloc 3's Cathedral 15.82 to
16.61, Downs 17.03 to 20.52, Uldaman 18.21 to 20.77; Peon 3's Cathedral 15.22 to 16.55). Some other seeds come in a little
early (Murloc 2's Downs 15.75, Peon 4's Downs 14.19 and Uldaman 15.47, Kobold 4's Downs 15.72). Those early runs come from prefer-unowned: Kobold 4 and Peon 4 with the old skill rule (`SKILL_GATE=all`) are byte-identical over 45 hours. The Cathedral, Downs and
Uldaman are in band on 28 of 36 at the base, 23 of 36 gated, 23 of 36 on the shipped default stream and 70 of 108 over
the three streams. The Depths are in band on 4 of 12 at the base, 6 of 12 gated and 15 of 36 shipped. The other draw
streams spread the hours far wider than the rules do: Kobold 1's Depths are 36.68, 41.80 and 36.76 on its three streams,
and Kobold 4's 31.78, 37.63 and 40.55.

**Draws** (all runs of a configuration pooled; new creatures from draws and the duplicate share).
- **Base:** 10 to 15 new creatures from draws over 45 hours. Duplicates were 28% in hour 1, 58 to 74% in hours 2 to 5, and
  100% from hour 6.
- **Shipped:** 18 to 23 new creatures from draws. Duplicates were 0% in hours 1 to 3, 1% in hour 4, 74% in hour 5 and 98 to
  100% from hour 6. The pool is owned by hour 5 to 6, since draws, contracts and drops fill it together.
- **Gated:** 14 to 17 new creatures, and duplicates from hour 2, while the pool still held only the open dungeons'
  recruits.
- **Commendations from releases** over 45 hours: median 3,525 [3,285..5,088] at the base and 3,815 [3,034..5,392] shipped.

**When Celebras arrives.**
- **Base:** by draw. Seed 3 drew him at 0.04 h, seeds 2 and 4 at 10.3 to 13.1 h, and seed 1 at 43 to 44 h.
- **Shipped:** seed 3's default stream still draws him first (0.04 h, and 0.09 to 0.11 h on its seed + 20 stream). He
  evolves at the Maraudon clear that pays the Scepter (26.7 to 30.6 h). In the other runs he comes by contract at 3.96 to
  5.25 h, or by draw at about 4.1 h on three runs.
- **Contracts list every creature and do not read the draw pool.** Once draws own the 2-stars sooner, the model's contract
  rule (the first unowned creature by rarity, then name) reaches the 3-stars by hour 4 to 5, and Celebras with them. Off
  seed 3 he sits on the bench, because the model only gives slot 5 to a higher rarity and an evolved 4-star already holds
  it, so he does not evolve.

**Not done.**
- The catch-up for a trailing member (#105's fourth decision) is deferred until this lands.
- A save that already cleared Maraudon never gets the Scepter, which is a first-clear trophy, so its Celebras cannot evolve.
  A one-time repair in `Core/Save.lua` that grants the Scepter to a profile with a Maraudon clear and none in its bag would
  close it. That file is outside this ticket.

**The form's cost on seed 3 (lead, measured after the merge).** Seed 3's default draw stream draws Celebras first. Against the fair base (the review's level-12 form, `SKILL_GATE=any`) and prefer-unowned with that level-12 form, the level-45 form costs about 3 hours on two squads:

| Seed 3 | Base, level-12 form | Prefer-unowned, level-12 form | Shipped, level-45 form |
|---|---|---|---|
| Kobold, the Depths | 34.40 | 36.33 | 39.21 |
| Murloc, the Downs / Uldaman / the Depths | 16.96 / 18.29 / 37.55 | 17.18 / 18.21 / 36.67 | 20.52 / 20.77 / 36.31 |
| Peon, the Depths | 31.79 | 31.80 | 34.73 |

The level-45 form stays: four other drawable 3-stars (Amnennar at 38, Archaedas, Gahz'rilla and Theradras at 40) already wait for their dungeon's trophy, and a cheap step for Celebras alone would make him the exception. Over all 36 runs the shipped tree is level with the fair base (in-band counts above). The general fix, keeping the late-trophy bosses out of the draw until their dungeon opens, is #113.

### #107: measured, not shipped (wave 11)

Review 2 found that the stretch from Uldaman's first clear to the Depths' is two stages on repeat: Zul'Farrak's main stage
and the Scarlet Cathedral. #107 measured fixes for it on top of wave 11's first phase (bfdb996). None passed the ticket's
rules, so the game is unchanged. The measured trees are the commits "#107 (a)", "#107 (b)" and "#107 (a')" on the wave 11
phase 2 branch (bd898c8, da1ca32 and a7ade4c before any squash).

**(a) The rotation** ("#107 (a)").
- The replay goal offered every cleared stage within 15% of the best XP a minute and named the one played least today,
  ties to the best.
- The first win of the day in each dungeon (not a first clear) paid 25% more creature XP and no Candles. A dungeon with no
  win today counted that 25% toward the band, so an older dungeon got one visit a day. The best stage's plain XP a minute
  set the bar.
- A dungeon's Heroic joined while its weekly Candle was still to win and it had not been played that day. Today's daily
  joined until it was won that day; in the endgame it never pays enough.
- Today's plays and wins lived in an optional `profile.replayDay`, repaired on load. The economy model played the
  rotation's pick.
- **It opened only once Uldaman's main stage was cleared, which narrows the ticket.** Before that, the line named the one
  best stage and no win paid the bonus. In 3-run pilots with the rotation open from the start, Uldaman came earlier in all
  9 runs, by up to 2.5 h and with no bonus too. Those pilots also had the Heroic and daily joins before Uldaman, so which
  part moved it is not known. With the gate, every run's lines up to its baseline Uldaman clear are byte-identical, 36 of 36
  in every variant.

**(a') The rotation with a bonus that cannot speed the climb** ("#107 (a')", measured after (a) and (b)).
- (a) broke the brief's own rule for the bonus, "it must not speed the chain". After Uldaman its bonus was 10% of all
  creature XP, and only 17% of it paid for a visit to another dungeon. The rest landed on runs the model plays anyway: 37%
  on its weekly Heroics, and most of the remainder on the best stage's own dungeon and the daily.
- In (a') the bonus pays only on a visit: a replay of a cleared stage in a dungeon other than the best stage's. It is cut
  so the visit's XP a minute (the line's estimate) is no more than the best stage's, and a visit's score toward the band is
  capped the same way.
- The Heroic and daily joins are off. Inside the window a rotation Heroic lost 40 of its 116 runs in (a), against the
  replay goal's near-certain win.

**(b) The XP reshuffle** ("#107 (b)", on top of (a)).
- Each of Zul'Farrak's and Maraudon's lead-up stages gained the same replay XP (bossXp): 625 and 325. The main stage lost
  the sum. That is the smallest move that puts each lead-up at 85% of its own main stage's XP a minute.
- Zul'Farrak's main stage fell from 213 XP a turn to 135, and Maraudon's from 156 to 116.
- **It is not replay XP only.** The main stages' floorXp fell (Zul'Farrak 560 to 300, Maraudon 410 to 260), which also
  lowers the XP of a lost run, and a Heroic pays 1.5 times the main stage. Maraudon's first clears kept their totals stage
  by stage. Zul'Farrak's lead-up first clears rose by 165 to 205 XP each, since a first clear cannot pay less than the new
  replay, and its main stage's first clear fell by 555, so the dungeon's first clears keep their total.
- A same-total move cannot bring a dungeon's lead-ups into the band. A rotation over a dungeon's stages pays their pooled XP
  a minute, which the move does not change (Zul'Farrak's is about 108). With the Cathedral still paying 157, the farm from
  level 43 went back to the Scarlet wings.

**Hours** (the economy model, `45x1`, 3 squads, seeds 1 to 4, 3 draw streams: 36 runs each).
- The Cathedral, the Downs and Uldaman are identical to the base in every variant.
- Each cell is the median [range] of the first clear in play hours, then the runs in band out of 12. In (a'), Kobold 1's
  +10 stream never cleared Maraudon in 45 hours: Kobold's Maraudon, Temple and Depths there are over 11 runs.

| Squad | Milestone (target) | Base | (a) | (a)+(b) | (a') |
|---|---|---|---|---|---|
| Kobold | Zul'Farrak (20 to 24) | 23.25 [20.82..28.85] 9 | 22.81 [20.38..26.87] 10 | 22.81 [20.37..26.87] 10 | 23.23 [20.36..29.04] 10 |
| Kobold | Maraudon (24 to 28) | 28.20 [24.49..36.18] 5 | 26.54 [23.69..31.81] 5 | 26.59 [23.77..40.33] 9 | 26.92 [23.97..29.72] 6 |
| Kobold | Temple (28 to 32) | 31.90 [28.42..38.97] 7 | 31.03 [27.26..36.80] 8 | 30.85 [27.52..40.55] 7 | 31.98 [28.45..35.96] 6 |
| Kobold | Depths (32 to 36) | 36.24 [31.09..41.80] 4 | 34.69 [30.28..39.49] 8 | 36.09 [30.71..41.63] 4 | 35.91 [32.27..39.37] 6 |
| Murloc | Zul'Farrak | 20.79 [18.32..23.08] 8 | 20.25 [17.43..23.01] 7 | 20.28 [17.43..23.01] 7 | 20.61 [17.87..22.95] 8 |
| Murloc | Maraudon | 23.95 [20.89..29.51] 5 | 23.52 [20.70..27.53] 4 | 23.69 [20.59..29.39] 4 | 23.98 [21.04..28.56] 5 |
| Murloc | Temple | 28.12 [23.89..32.92] 5 | 27.56 [23.69..31.48] 6 | 28.57 [24.43..32.52] 6 | 28.36 [24.11..32.38] 6 |
| Murloc | Depths | 31.34 [28.04..36.31] 4 | 30.20 [25.81..34.75] 2 | 30.92 [28.25..36.70] 3 | 31.45 [28.67..35.52] 6 |
| Peon | Zul'Farrak | 21.30 [18.17..23.87] 10 | 20.95 [18.35..22.46] 8 | 20.60 [18.36..22.78] 8 | 20.81 [18.52..22.82] 8 |
| Peon | Maraudon | 25.39 [22.58..29.04] 7 | 25.05 [22.08..26.17] 8 | 24.86 [21.73..27.55] 8 | 25.08 [22.32..27.62] 8 |
| Peon | Temple | 29.31 [25.96..32.27] 7 | 27.93 [25.31..29.87] 6 | 28.89 [25.24..30.13] 7 | 28.29 [25.20..30.30] 7 |
| Peon | Depths | 32.63 [27.90..36.36] 7 | 31.02 [28.32..33.57] 3 | 31.69 [27.79..34.50] 5 | 31.95 [27.94..34.23] 6 |

| All 36 runs | Base | (a) | (a)+(b) | (a') |
|---|---|---|---|---|
| Depths reached | 36 | 36 | 36 | 35 |
| Depths range | 27.90 to 41.80 (13.90 h) | 25.81 to 39.49 (13.68 h) | 27.79 to 41.63 (13.84 h) | 27.94 to over 45 |
| Depths IQR (35 or 36 runs) | 4.72 h | 3.66 h | 4.93 h | 4.64 h |
| Depths clears earlier than the base | | 33, median -1.57 h | 24, median -0.43 h | 22 of 35, median -0.46 h |
| In band: Zul'Farrak, Maraudon, Temple, Depths | 27, 17, 19, 15 (78) | 25, 17, 20, 13 (75) | 25, 21, 20, 12 (78) | 26, 19, 19, 18 (82) |
| Replays, Uldaman to Depths: share of play time | 77.2% | 75.9% | 77.1% | 77.3% |
| Replay hours a run (median) | 11.78 | 10.38 | 11.44 | 11.49 |
| Stages that make 80% of the replays | 2 | 4 | 6 | 4 |
| Largest replay shares | Zul'Farrak 59%, Cathedral 41% | Zul'Farrak 48%, Cathedral 15%, Armory 12%, Downs 8% | Cathedral 21%, Downs 17%, Armory 16%, Zul'Farrak 13% | Zul'Farrak 48%, Cathedral 16%, Armory 12%, Downs 8% |
| Replays lost in that stretch | 460 | 356 | 457 | 420 |

**Why none ships.**
- **(a) is mostly a shift.** Thirty-three of 36 Depths clears came earlier, by a median of 1.6 h. The range and the IQR
  narrowed, but the endgame's in-band count fell from 78 to 75, and the Depths' from 15 to 13. The early squads (Murloc and
  Peon) left the band, and Kobold entered it.
- **(a)+(b) slows the farm again without narrowing it.** The IQR widened to 4.93 h and the count stayed at 78. The
  rotation's share went to the Cathedral, the Downs and the Armory: wings from ten levels before, the opposite of (b)'s goal.
- **(a') is the closest, and fails on its slowest run.** It is not a shift (median -0.46 h over the 35), the in-band count rose to 82
  and the Depths' to 18, and the IQR narrowed a little. But Kobold 1 on its +10 stream, the base's slowest run (Depths at
  41.80), never cleared Maraudon in 45 hours: it lost the main stage 9 times from hour 33.4. So the spread widened where it
  matters most. With 35 runs the IQR gain (0.08 h) is far inside the runs' scatter.
- **What a next try could start from.** (a') with the gate at Uldaman keeps every hour through Uldaman as it is and does
  not shift the endgame. Its weak point is the weak team that loses a main stage again and again. That team may need the
  catch-up for a trailing member that #105 deferred more than a different farm. A reshuffle that keeps the farm in the
  dungeon the player is in would also have to lower the Scarlet wings' replay XP, which slows the whole late chain.

## Review 2: the Tunnel Breaker

The Kobold squad won the endgame too often: at 300 runs (`DIAG=1 PAR=6 bash tools/sim/par.sh 300 160 "<rows>"`, the
`kobold*e+helper` rows, no "heroic" in the filter) Zul'Farrak's main stage 89 (Heroic 68), the Sunken Temple 100 (92) and
Blackrock Depths 96 (66), against 60 to 80 (Heroics 50 to 70, the Depths' 40 to 60). The rule for a fix: every Murloc and
Peon row of `par.sh 30 160` and every Kobold row through Uldaman stays byte-identical, and so does every hour through Uldaman.

**What carries the squad.** Screens with the sim's knobs at 100 runs, about 5 points of noise (Zul'Farrak / Heroic, the Temple / Heroic, the Depths /
Heroic, Maraudon L45 / Heroic where run):

| Kobold trial | Zul'Farrak | Temple | Depths | Maraudon |
|---|---|---|---|---|
| This tree (300 runs) | 89 / 68 | 100 / 92 | 96 / 66 | |
| Shore Up's shield at 0 | 74 / 56 | 98 / 79 | 83 / 46 | 56 / 41 |
| Big Haul without its Heal orbs | 78 / 61 | 97 / 72 | 81 / 45 | 45 / 31 |
| Both | 66 / 39 | 85 / 55 | 68 / 35 | |
| Big Haul with Fire orbs for Heal orbs | 90 / 79 | 92 / 76 | 96 / 51 | 64 / 53 |
| Shore Up replaced by a 4x Frost strike and 3 Fire orbs | 72 / 50 | 88 / 80 | 77 / 43 | 68 / 45 |

The shield and the Heal orbs carry Zul'Farrak and the Depths. The Temple is high for every squad (Murloc 80, Peon 84) and
reads 85 for Kobold even without both, so no Kobold change brings its main stage to 80.

**Enemy answers fail the rule.** An attack flag that goes through the team's damage shield (`pierce`, on an action or a
whole enemy) and a Temple rule that lets no skill make Heal orbs moved the Kobold rows (pierce on Zum'rah's and Ukorz's
floors: Zul'Farrak 75 / 54; on every Depths enemy: 82 / 42; on every Temple enemy but Hakkar, with the Heal rule: 79 to 82 /
44 to 49), but the Murloc and Peon rows moved too (`par.sh 30 160`: Murloc's Zul'Farrak L43 83 to 77, Peon's Heroic 60 to
53, and their Temple and Depths rows). Their sixth slot, the borrowed adventurer, brings shields of its own. These screens
ran before the balance bot learned to hold a shield-only skill against a piercing hit, so they are rough. Pierce only on
the bosses' own big hits (Ukorz's Cleave, Ironfoe, Lava Burst and the others) did little (84 / 67, 97 / 88, 94 / 63): the
squad dies to attrition, not to one hit.

**The late line.** Any Kobold step at or under 46 reaches Maraudon, whose rows are in band (74 / 55): both answers above
take its Heroic to 31 to 45. At 300 runs the strike skill at 42 would bring Zul'Farrak in (L42 89 to 71, L43 92 to 74,
Heroic 68 to 51) but take Maraudon's L44 to L46 from 69 to 72 down to 60 to 62 and its Heroic from 57 to 43. The Captain's step adds little either way (wave 10). So the step waits for 48, past Maraudon
and the Temple's lead-ups: after both limit breaks the Tunnel Warden steps to the **Tunnel Breaker** (4 stars, a Rime
Pearl and 2,000 gold; `evolveAtCap = 8`). Its skill, Rockfall (named apart from the Deadmines Heroic's Cave-in hazard), is a 4x Frost strike and 3 Fire orbs at Shore Up's cooldown,
with no shield. Its range is the Warden's x1.06: just above it at 48 (1,510 HP and 354 ATK against 1,484 and 348) and 4%
above at 50. Its art (#104) is its own, verified by `tools/extract/build_evolution_art.py`: display 129961, the current
client's later kobold model (`creature/koboldmale`) with the pale body skin, and the hammer portrait (inv_hammer_19). The
classic kobold mesh has two skins, and the albino displays it has left (163, 2299) are smaller than the Warden's 1.5 and
already belong to roster creatures (the Kobold Geomancer, Goldtooth), so no classic display fits. 129961 has no Classic NPC,
as the Candle Captain's 2152 has none; its model carries every animation the battle plays.

Win % at 300 runs, before / after (the knob trial of the same skill read 93 / 79 and 84 / 48):

| Kobold row (target) | Before | After |
|---|---|---|
| Zul'Farrak L42 (60 to 80) / Heroic L43 (50 to 70) | 89 / 68 | 89 / 68 (no step at 42) |
| The Sunken Temple L48 (60 to 80) / Heroic L49 (50 to 70) | 100 / 92 | 92 / 80 |
| Blackrock Depths L50 (60 to 80) / Heroic L50 (40 to 60) | 96 / 66 | 85 / 49 |
| The Depths' lead-ups L48 and L49, the Dreaming Vault L47 (85 to 100) | 100 | 100 |

At 30 runs the Depths' Heroic reads 30 (49 at 300). Changed `par.sh 30 160` rows (659 lines against 945a7d9, 8 changed), all Kobold: the Temple and its Heroic,
`detention_block`, `ring_of_law`, `grim_guzzler`, `the_lyceum`, the Depths and its Heroic. Every Murloc and Peon row and
every other Kobold row is byte-identical.

Still out: Kobold's Zul'Farrak (89, no step can reach it without Maraudon), the Temple (92 and 80: the closest any
Kobold-only change gets) and the Depths' main stage (85). The step is a player's choice; a player who keeps the Warden
keeps the old numbers.

**Hours.** Kobold seeds 1 to 4 (`bash scripts/lua.sh tools/qa/review78_economy.lua kobold 45x1 <seed>`): every first clear
through the Temple is the same to the hundredth; the Warden steps at 32.4 to 35.0 hours, after the Temple. The Depths:
36.97 / 37.19, 34.97 / 35.05, 38.38 / 38.80 and 33.83 / 33.79. Murloc and Peon do not have the step (Murloc 1 and Peon 1
match to the hundredth over 45 hours). In every run one early line's `ess` column and the "draw" and "run" rows of the
essence flows differ by 3 essences, from setting the Warden's `evolveItem`; the essences held, every other line and every
hour are the same.

**The accepted spread (#104, wave 11).** The Breaker ships as it is, and the Kobold squad is the easiest squad in the late
endgame. Kobold's endgame main stages may sit up to 15 points over the 60 to 80 band, as the squads already spread past
level 30 (`docs/research/pad_difficulty.md`, "Targets", the level-30-plus band: the Murloc squad's two-colour leader runs
up to 15 points over a band, and the Kobold squad takes the most turns, about 31 a run against Murloc's 23 and Peon's 27).
With the Breaker, Kobold reads Zul'Farrak 89, the Sunken Temple 92 and Blackrock Depths 85, all within that allowance.
Its first clear of the Temple, made before the Breaker exists (the Warden reaches 48 at 32.4 to 35.0 hours, after it),
reads 100: 20 over the band, the one Kobold row past the allowance, accepted with it. Zul'Farrak's Heroic (68) and the
Depths' (49) are in their bands; the Temple's (80) is 10 over 50 to 70 but under the Heroics' ceiling of 85. Enemy answers that would pull Kobold into band were ruled out because they
moved the Murloc and Peon rows 6 to 7 points; the Breaker leaves every other row of `par.sh 30 160` byte-identical.
