# Puzzles & Peons: game design (current)

One coherent description of the game as built. When this file and the code disagree, the code wins (`PuzzlesPeons/Content/*.lua`,
`PuzzlesPeons/Core/*.lua`); fix this file. Module contracts live in `ARCHITECTURE.md`, open work in `NOTES.md`.
How the design got here is in "History" at the end, and the playtest and critique reports are in `docs/research/critiques/`.

A short, replayable orb-matching RPG that keeps the feel of Puzzle & Dragons: plan, drag one orb through the board in a single
gesture, then watch the combos and cascades pay off. The theme is Warcraft: you collect murlocs, kobolds, gnolls, elementals,
undead, worgen, beasts, dragonkin and Defias, and their abilities follow who they are.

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

Advantage cycle: Fire beats Frost, Frost beats Nature, Nature beats Fire; Holy and Shadow beat each other. Advantage deals
x2, disadvantage x0.5 (`Orbs.mult`). The battle UI shows a strong/weak arrow over each enemy while you aim. Normal skyfall draws the
six real orbs at equal weight and never Blight.

## Board and the move

- The board is 6 columns x 5 rows. A new board never contains a ready match.
- **Pick up** any orb with the left mouse button. As the cursor moves, the held orb swaps with every cell it enters, diagonals
  included; moving back swaps back.
- The **move timer** starts on the first swap, not on pickup, so you can pick up and think. Base time is 6 s (Standard); the
  Settings choice is Relaxed 8 s, Standard 6 s or Brisk 4.5 s. Leaders, actives, supplies and haste change it, with a floor of 2 s.
- The move ends on release or when the timer expires. If the cursor leaves the board the held orb clamps to the nearest edge
  cell. Releasing with no swap cancels the move, so no turn passes.
- **Resolution:** find matches, clear, gravity, seeded skyfall refill, repeat while new matches form (cascades). A match is a
  line of 3+ orbs of one type; matched orbs of one type that touch orthogonally are **one combo** (an L, a T, stacked lines). Every
  cascade adds combos.

## Team

- Five slots. **Slot 1 is the leader. Slot 5 is the helper**: its leader skill also applies and multiplies with the leader's.
  The stacked ATK multiplier is capped at x8 (`Skills.LEADER_ATK_CAP`).
- Team HP is the sum of member HP and team RCV the sum of RCV, after leader multipliers. Empty slots are allowed.
- **Saved teams:** up to five, numbered Team 1 to Team 5. One is the current team, the one dungeons take. On the Team screen a row of five tabs
  switches between them; "+" on a free place saves a copy of the current team there and switches to it, and Clear frees the current team's place
  (the last team cannot be cleared). Home has tabs for the saved teams in its team panel once a second team exists. Teams are locked during a run.
  The same creature can be on several teams. Teams have no names: a tab shows the team's number, and on the Team screen its leader's icon.
- A creature has a main attribute, an optional sub attribute, a family, HP/ATK/RCV (linear from level 1 to its cap), one active
  skill and one leader skill. Rarity sets the level cap: 1 star 15, 2 stars 20, 3 stars 25.
- Families: murloc, kobold, peon (peon, peasant, laborer-type folk), gnoll, beast, elemental, undead, defias, dragonkin, worgen.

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
| `bind` | a team member cannot attack or use its active for N turns |
| `shield` | the enemy takes less damage for N turns |
| `absorb` | one attribute heals the enemy instead of hurting it for N turns |
| `comboShield` | damage is nullified unless the turn reaches N+ combos |
| `haste` | the move timer shrinks for M turns |
| `heal` | the enemy restores a share of its HP |
| `convert` | every orb of one type on the board becomes another (Curse of the Worgen: Heal to Shadow) |
| `phase` | Shadow Port: the enemy cannot be hit or selected for N moves, but still counts down and acts |
| `veil` | Veil of Shadow: Heal-orb healing is multiplied by 0.5 for N moves (actives and supplies are not affected) |
| `enrage` (threshold) | ATK x1.5 once, below a HP fraction |

Elite enemies (a floor's `elite`) always spawn first. The tutorial floor uses `endure`: an enemy that cannot drop below 1 HP
until a given move.

## Actives and leaders

Active skills cost no turn. Each has a cooldown in turns that ticks once per player turn and carries across floors. Actives start a
run partly charged: cooldown `max(1, cd - 2)`. A **skill level** from duplicates lowers the cooldown by 1 per level (maximum 2
levels, cooldown never below 2). A duplicate of a creature at its skill cap converts to gold (50 x rarity).

Active effects (combinable): `convert`, `spawn`, `delay`, `shield`, `heal` / `healPct`, `cure`, `buff` (by attribute or family),
`moveTime`, `cleanse` (Blight to Heal and cure poison), `gravity` (percent of current HP to all enemies), `strike` (fixed attack at
the target, attribute applies), `reroll` (new board). Supplies reuse this vocabulary.

Leader effects: `stat` (static multipliers by family or attribute), `combos` (n combos), `bigMatch` (a combo of n+ orbs),
`rainbow` (n+ attributes matched; Heal and Blight never count), `attrsAll` (every listed type matched), `multiCombo` (n+ separate combos
of one attribute), `moveTime`, `damageReduction`, `healMult`. Conditional effects have a `base` (the multiplier when the
condition fails), so "x1.5, rising to x2.5" is one effect. Each leader skill names the members it affects.

## Roster (`Content/Creatures.lua`)

36 entries: 3 starter squads (4 starters + 1 evolved form each), 15 recruits, 4 Shadowfang recruits, 1 evolved Shadowfang form and 1 retired creature
(Mine Skeleton: it no longer drops but saves that own one keep a working creature). Evolved forms are not contract targets.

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
- **Peon Work Crew**: Orc Peon (Nature, leader *Zug Zug*: Peon ATK x1.5 at 3 attributes matched, x2.5 at 4, x3.5 at 5, RCV x1.5;
  active *Work Work*: +2 s and 2 Fire plus 2 Holy orbs), Human Peasant (Holy, *Rally*: team ATK x1.5 for 2 turns), Gnome Tinker
  (Fire/Frost, *Overclock*: Shadow to Fire), Forsaken Gravedigger (Shadow, *Exhume*: Heal to Shadow). Evolves to **Peon Foreman**
  (needs VanCleef's Bandana, level 12, 800 gold; *Work Complete!*: Peon ATK x2, x2.5 / x3.5 / x4 at 3 / 4 / 5 attributes).

Zug Zug and Work Complete! apply to Peons only, and Candle Is Mine! to Kobold Fire, because applied team-wide they stack past the x8
cap with an Elemental Fury helper. `tests/balance_test.lua` enumerates every lead and helper pair one save can own and checks the cap.
The evolved leaders match Hogger's flat x2 when their condition fails and beat it when it holds.

**Recruits and where they drop** (chance per defeated enemy, before pity; bosses are certain on a first clear):

| Creature | Source |
|---|---|
| Kobold Vermin / Kobold Miner | Elwynn: Kobold Vermin 15% / Kobold Worker 15% (Miner: *Mine Gems*, Blight to Fire plus 3 Fire orbs) |
| Timber Wolf, Young Forest Bear | Elwynn: Timber Wolf 15%, Young Forest Bear 12% (beasts; Wolf leads *Pack Hunter*: Beast and Gnoll ATK x1.5) |
| Murloc Forager | Elwynn: Murloc Streamrunner 15% |
| Riverpaw Brute | Elwynn: Riverpaw Runt 12%; Westfall: Brute 15% (*Rampage*: Gnoll ATK x1.5 for 2 turns) |
| Hogger (3 stars) | Elwynn boss (*Big Bad Hogger*: Gnoll and Beast HP x1.5, ATK x2; *Savage Rend*: strike x6) |
| Harvest Golem, Riverpaw Mystic | Westfall: 12% each (Golem: *Thresh*, reroll; Mystic: *Healing Wave*, heal 5x RCV) |
| Defias Bandit | Westfall: Trapper 15%, Watchman elite 20%; Deadmines: Overseer 12% (*Brotherhood*: Defias ATK x2, +1 s) |
| Murloc Coastrunner | Westfall 15% |
| Fire / Water / Earth Elemental | Westfall: Defias Evoker / Brine Elemental / Dust Devil, 12% each (Fire leads *Elemental Fury*: Elemental ATK x1.5, x3.5 with Fire, Frost and Nature matched; Water *Rising Tide*; Earth *Bedrock*) |
| Defias Pillager, Black Whelp | Deadmines 12% each (Whelp leads *Dragon's Hunger*: ATK x2 at a 5+ orb combo) |
| Rhahk'Zor, Edwin VanCleef (3 stars) | Deadmines bosses (VanCleef leads *The Brotherhood Rises*: Defias ATK x1.5, x3 at 5+ combos) |
| Shadowfang Moonwalker | Shadowfang: Moonwalker 15%, Rethilgore elite 20% (*Moonlit Hunt*: Shadow ATK x2 at 2+ separate Shadow combos) |
| Shadowfang Darksoul | Shadowfang 12% (*Dark Mending*: Shadow to Heal, the answer to the curse; *Twilight Pact*: Worgen HP x1.3, RCV x1.5, Heal x1.25) |
| Tormented Spirit | Shadowfang 15% (*Spectral Wail*: delay 1 and cleanse; *Chill of the Grave*: +1 s, 15% less damage) |
| Wolf Master Nandos (3 stars) | Shadowfang floor-5 boss (*Master of the Pack*: Worgen HP x1.3, ATK x2.5, x3.5 at 2+ Shadow combos). Evolves to **Packleader Nandos** (needs Arugal's Gnarled Staff, level 12, 1,000 gold; *Lord of the Pack*: Worgen HP x1.5, ATK x3, x4 at 2+ Shadow combos; *Lupine Howl*: delay every enemy 1 and 5 Shadow orbs, cooldown 7) |

Foe Reaper 4000 and Gilnid drop nothing. Recruit **pity**: each miss adds 5% to that creature's chance until it drops. A defeat or
abandon keeps its misses but never resets pity.

## Dungeons (`Content/Dungeons.lua`)

A dungeon is a fixed sequence of floors; a floor draws enemies from a small pool by the run seed, and bosses and elites are fixed.
Team HP, cooldowns and statuses carry over; floors do not heal you. A win unlocks the next dungeon, and clears are repeatable.

| Dungeon | Floors | Recommended | Boss and mechanics |
|---|---|---|---|
| Elwynn Forest | 4 | level 1 | **Hogger**: telegraphed *Savage Maul* (x3 ATK, 3-turn countdown), enrages at 50%. Floor 1 of the first run is the guided tutorial |
| Westfall | 5 | 7 | Floor 4 elite **Defias Watchman** opens with Smoke Bomb (3-combo shield). **Foe Reaper 4000**: *Overheat* absorbs Fire, then *Oil Spill* makes Blight |
| The Deadmines | 6 | 12 | Floor 3 **Rhahk'Zor** (opens behind a 3-combo Ogre Wall, enrages at 50%), floor 5 **Gilnid** (*Molten Slag* Blight, poison), floor 6 **Edwin VanCleef** (4-combo Cloak of Shadows, multi-hit *Blade Flurry*, Kidney Shot) |
| Shadowfang Keep | 6 | 18 | Floor 2 elite **Rethilgore** (Curse of the Worgen), floor 3 **Baron Silverlaine** (Veil of Shadow), floor 4 elite **Springvale** (binds, heals), floor 5 **Wolf Master Nandos**, floor 6 **Archmage Arugal** (curse, Void Bolt, Shadow Port, Thundershock) |

The lessons are staged: countdowns and mass attacks (Hogger), reading intents and switching colours (Foe Reaper), combo shields at 3
before VanCleef asks for 4, and in Shadowfang an enemy that turns your own healing against you. Arugal's *Shadow Port* lands at the end of
a move and makes him unreachable for exactly the next move, which is also the move before his biggest hit (Thundershock x2.6). The card, the Start
tooltip and the first floor's hint say what helps: a Minor Healing Potion heals in full under the veil, and Shadowfang Darksoul turns Shadow back into
Heal. (No Shadowfang enemy makes Blight, so the Purification Draught is not suggested.) Normal Shadowfang
is tuned against evolved leaders with a helper, so every starter should have evolved by then.

**Heroic versions** unlock with a dungeon's Cleared medal. Same floors and enemies with scaled stats, one visible modifier, x1.5 XP and
gold, +2 contract progress on a victory, a 50% boss recruit chance after the first clear, and a Heroic medal. They are never a first clear and give no trophy.

| Dungeon | Modifier | HP / ATK | Recommended | Medal gold |
|---|---|---|---|---|
| Elwynn | **Kobold Candlesmoke**: Blight orbs fall in at 0.6 weight | x4.5 / x3.5 | 8 | 150 |
| Westfall | **Scorched Fields**: Heal orbs fall half as often | x4 / x1.35 | 12 | 300 |
| Deadmines | **Fog of the Foundry**: -1 s move time, boss combo shields need +1 combo | x2.5 / x1.9 | 16 | 500 |
| Shadowfang | **Blood Moon**: every enemy enrages the first time it drops below 3/4 HP | x1.25 / x1.15 | 20 | 700 |

The multipliers are per dungeon, set from the balance sim, not a flat x1.6 / x1.35. Shadowfang's is small because its normal
numbers are already tuned for evolved leaders. A spare modifier `restless` (enemy countdowns 1 lower) exists in the engine but no dungeon uses it.

## Progression and rewards

- **XP and gold:** per floor cleared, plus a boss bonus and a first-clear bonus on a win. Defeat or abandon keeps 50% of floor
  XP and gold. All numbers are per dungeon in `Content/Dungeons.lua` (`rewards`). XP goes to every team member; `xpToNext(level) = 30 x level`.
- **Camp XP:** every owned creature that is not on the run's team gets 30% of the run's XP, so a bench catches up while you play.
- **Training:** gold buys an instant level. The price is `20 + 15 x level`, or the catch-up price `10 + 5 x level` for a creature
  more than 2 levels below the collection's highest. Training keeps the XP already earned toward the next level.
- **Evolution:** a starter leader at level 12 plus its trophy and gold becomes its evolved form, keeping level, XP and skill.
  The trophy is cross-dungeon: Tidehunter needs Foe Reaper Core (Westfall), Geomancer Hogger's Paw (Elwynn), Orc Peon VanCleef's Bandana (Deadmines).
  Trophies drop on a dungeon's first normal clear only. Shadowfang's Arugal's Gnarled Staff evolves Wolf Master Nandos into Packleader Nandos by the same
  rule (level 12, the staff, 1,000 gold). The dungeon cards and the Results trophy line name the creature a trophy evolves.
- **Evolved leader before hard content (Revision 6):** the Shadowfang card and every Heroic face say "Best with an evolved leader" while the team's leader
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
  | Elwynn | 10 turns | no Fire creatures (main or sub, helper included) | 50 / 75 / 75 |
  | Westfall | 10 | one family only | 100 / 150 / 150 |
  | Deadmines | 13 | no healers (no creature whose active heals) | 150 / 250 / 250 |
  | Shadowfang | 14 | no Shadow creatures | 200 / 350 / 350 |

- **Supplies** (a gold sink with tactical choice): buy with gold, bring up to 2 on a run, use one for no turn; used ones are consumed
  and unused ones return to the bag. Minor Healing Potion 60 g (heal 30% max HP), Elixir of the Mongoose 90 g (team ATK x1.5, 2 turns),
  Swiftness Potion 50 g (+2 s, 2 turns), Purification Draught 70 g (Blight to Heal, cure poison), Frost Oil 80 g (delay all enemies 1).
- **Next goal:** Home always shows one "Next:" line (an evolve ready; then, when Shadowfang is open and uncleared or every dungeon is open and a Heroic
  is unwon, what the unevolved leader's evolution still needs if its trophy is in the bag; unspent gold, the next locked dungeon, a missing medal, then the
  contract). Defeat recaps name the cause (combo shield, absorb, one big hit, poison, attrition) and the tip is written for it.
- There are no energy timers, dailies or premium currency.

## Pacing targets

A normal floor takes 1 to 3 turns and a boss 4 to 7, so a full dungeon is 12 to 20 turns, about 5 to 8 minutes. A level-appropriate team
with a sensible leader and helper should win Heroic runs roughly 60 to 80% of the time. These are measured by the balance sim
(`bash scripts/lua.sh tools/sim/sim.lua [runs] [samples] [filter]`, same seeds every run), not by the unit tests; `tests/balance_test.lua` only
checks the leader multiplier cap. Figures last measured with the sim (Revision 4 and 5; rerun before relying on them): Heroic pooled win rates at the
recommended levels about 70% Elwynn, 75% Westfall and 64% Deadmines; Shadowfang at level 18 about 82 to 94% for an evolved leader plus helper
and 26 to 66% unevolved. Revision 6 (30 runs, 160 samples): the worgen roster wins 57% at 18 and 77% at 20 with Wolf Master Nandos, 83% and 90%
with Packleader Nandos.

## Next content (planned): Blackfathom Deeps and Gnomeregan

Two dungeons after Shadowfang Keep. Each one brings a new **board** mechanic, something that changes where and how you drag rather than a
new number on an enemy. Unlock chain: a Shadowfang victory opens Blackfathom Deeps, and a Blackfathom victory opens Gnomeregan.

**Board mechanic 1, Rising Water (cell effect).** An enemy action floods cells (whole rows from the bottom, or a set of cells) for N turns.
Orbs on a flooded cell still move and swap normally, but they never count toward a match while they sit there. The water stays put and the
orbs move through it. The flood shows on its cells with a turn count and recedes on its own. The intent says what floods and for how long.

**Board mechanic 2, Volatile Bombs (orb with state).** An enemy action turns N random orbs into bombs with a fuse (for example 3). A bomb is its own
orb type: three or more bombs in a line clear like any match and are defused, so they deal nothing. Each fuse ticks down once per player turn,
and a bomb that reaches 0 explodes for a set amount of team damage and leaves a Blight orb. Fuses travel with their orb through swaps, gravity
and the drag, and the number is drawn on the orb.

**Blackfathom Deeps** (recommended about level 22, 6 floors): naga, the Twilight's Hammer, and murlocs.
- Enemies: Blackfathom Myrmidon, Sea Witch, Tide Priestess, Twilight Acolyte, Twilight Aquamancer, Murkshallow Snapclaw, Aku'mai Fisher.
- Bosses:
  - **Ghamoo-ra**: an armoured turtle that shields itself.
  - **Lady Sarevess**: multi-hit frost arrows.
  - **Gelihast**: the murloc warlord, who nets a member.
  - **Twilight Lord Kelris**: Sleep binds two members.
  - **Aku'mai** (final): floods the bottom row, and two rows below half HP, then frenzies.
- Recruits, about 4. Gelihast is a ★3 Murloc leader (the late-game home for the Murloc squad). The rest are a naga Sea Witch whose active drains a flood,
  Ghamoo-ra as a sturdy damage-reduction leader, and a Twilight caster.
- Heroic modifier: *The Tide Rises* (every flood is one row deeper, or lasts one turn longer).
- Restricted medal: no Frost creatures.

**Gnomeregan** (recommended about level 26, 6 floors): leper gnomes, irradiated troggs and Thermaplugg's machines.
- Enemies: Leper Gnome, Irradiated Pillager, Caverndeep Burrower, Mechano-Tank, Dark Iron Agent (who throws bombs).
- Bosses:
  - **Grubbis** and Chomper.
  - **Viscous Fallout**: radiation, meaning Blight and poison.
  - **Electrocutioner 6000**.
  - **Crowd Pummeler 9-60**: multi-hit.
  - **Mekgineer Thermaplugg** (final): bombs, with more and shorter fuses below half HP.
- Recruits, about 4:
  - Mekgineer Thermaplugg, a ★3 leader for gnomes and machines (the Peon squad's Gnome Tinker gets a family).
  - A Mechano-Tank whose active defuses bombs and Blight into Fire.
  - Electrocutioner 6000, whose active does gravity damage.
  - A Leper Gnome.
- Heroic modifier: *Fallout* (Blight falls in, and fuses are 1 shorter).
- Restricted medal: bring at most 3 creatures.

Both dungeons follow the pacing targets, get medals, a Heroic version, contracts for their recruits, verified creature models and sim rows.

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
