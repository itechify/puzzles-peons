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
- **Shapes:** each combo records its shape: `four` (exactly 4 orbs), `row` (a full row), `L` (two lines of 3 sharing a corner, 5 orbs),
  `cross` (a plus of 5) or `box` (a 3x3 square), plus `fullCol`. Shapes pay nothing by themselves; awakenings and leader skills read them.
- **Orb modifiers:** an orb can carry modifiers (`board.mods`: enhanced, locked, hidden and the like, added by later mechanics). They
  move with the orb, survive a type change and go when the orb is matched.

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
- Families: murloc, kobold, peon (peon, peasant, laborer-type folk), gnoll, beast, elemental, undead, defias, dragonkin, worgen, naga,
  twilight (the Twilight's Hammer), gnome and mechanical (shown as Machine). A creature may have a second family that leader skills also
  count: the Peon squad's Gnome Tinker is a Peon and a Gnome, and Mekgineer Thermaplugg a Gnome and a Machine. The one-family medal
  reads the first family only.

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
| `flood` | Rising Water: the bottom rows, or N random dry cells, are under water for N moves (see "Board mechanics") |
| `bombs` | Volatile Bombs: N random orbs become bombs with a fuse; each one left when its fuse runs out explodes (see "Board mechanics") |
| `enrage` (threshold) | ATK x1.5 once, below a HP fraction |
| `pattern` (threshold) | a second phase: below a HP fraction the enemy plays its threshold action, then a new cycle (Aku'mai, Thermaplugg) |

Elite enemies (a floor's `elite`) always spawn first. The tutorial floor uses `endure`: an enemy that cannot drop below 1 HP
until a given move.

## Awakenings

Every creature carries 2 to 5 awakenings, passive skills listed in `Content/Creatures.lua` (`awakenings`) and defined in `Content/Awakenings.lua`.
An evolved form has more than the creature it evolves from. A key can appear twice on one creature, and the copies add up. Awakenings are always on:
they do not depend on level, slot or leader. Some count for the whole team: every copy on any of the five members (helper included) adds to the
team's total, and the total helps everyone. The rest help only the creature that carries them.

| Awakening | Scope | Effect per copy |
|---|---|---|
| Enhanced Fire / Frost / Nature / Holy / Shadow Orbs | team | each combo of that orb deals x(1 + 0.05 x copies), x(1 + 0.10 x copies) for a combo of 5+ orbs; it reaches main and sub attacks alike |
| Enhanced Heal Orbs | team | each Heal combo heals x(1 + 0.10 x copies), x(1 + 0.20 x copies) at 5+ orbs |
| Enhanced Combos | self | that creature's attacks x1.5 per copy on a turn of 7+ combos |
| Extend Time | team | +0.5 s of move time |
| Skill Boost | team | every active starts the run 1 turn more charged, never ready before the first move (start cooldown at least 1) |
| Enhanced HP / Attack / Recovery | self | that creature's HP +10% / ATK +10% / RCV +20%, fixed when the run starts |

Orb and combo awakenings multiply the attack after the combo multiplier and are not leader multipliers, so the x8 leader cap does not limit them. A bound
member's awakenings still count (a bind stops its attacks and its active, nothing else). Awoken Bind (#17, not built yet) will switch off the per-turn ones
(orbs, combos, time) while it lasts. Stat awakenings and Skill Boost act once at the start of the run, so it will not touch those.

Where they show: icons with a tooltip each at the right of the creature's attribute line on the Team screen, a list in every creature tooltip, and the team's
totals (one icon per awakening with its copies, team-wide ones first) in the Team header and right of the cards in Home's team panel. The Team and Home
totals line's move time includes Extend Time.

## Actives and leaders

Active skills cost no turn. Each has a cooldown in turns that ticks once per player turn and carries across floors. Actives start a
run partly charged: cooldown `max(1, cd - 2)`. A **skill level** from duplicates lowers the cooldown by 1 per level (maximum 2
levels, cooldown never below 2). A duplicate of a creature at its skill cap converts to gold (50 x rarity).

Active effects (combinable): `convert`, `spawn`, `delay`, `shield`, `heal` / `healPct`, `cure`, `buff` (by attribute or family),
`moveTime`, `cleanse` (Blight to Heal and cure poison), `gravity` (percent of current HP to all enemies), `strike` (fixed attack at
the target, attribute applies), `reroll` (new board), `drain` (every flooded cell dries), `defuse` (every bomb becomes an orb, Fire by
default). Supplies reuse this vocabulary.

Leader effects: `stat` (static multipliers by family or attribute), `combos` (n combos), `bigMatch` (a combo of n+ orbs),
`rainbow` (n+ attributes matched; Heal and Blight never count), `attrsAll` (every listed type matched), `multiCombo` (n+ separate combos
of one attribute), `moveTime`, `damageReduction`, `healMult`. Conditional effects have a `base` (the multiplier when the
condition fails), so "x1.5, rising to x2.5" is one effect. Each leader skill names the members it affects.

## Roster (`Content/Creatures.lua`)

46 entries: 3 starter squads (4 starters + 1 evolved form each), 15 recruits, 4 Shadowfang recruits and 1 evolved form, 4 Blackfathom recruits
and 1 evolved form, 4 Gnomeregan recruits and 1 evolved form, and 1 retired creature (Mine Skeleton: it no longer drops but saves that own one
keep a working creature). Evolved forms are not contract targets.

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
| Ghamoo-ra (3 stars) | Blackfathom floor-2 boss (Beast, Nature; *Ancient Shell*: team HP x1.3, 30% less damage; *Shell Ward*: 60% shield for 2 turns) |
| Gelihast (3 stars) | Blackfathom floor-4 boss (Murloc, Frost/Nature; *Murloc Warlord*: Murloc HP x1.3, ATK x2.5, x3.25 at 5+ combos; *Warlord's Rally*: Murloc ATK x1.5 for 2 turns and 3 Nature orbs). The late-game Murloc leader: with the Tidecaller as helper a Murloc reaches the x8 cap |
| Blackfathom Sea Witch | Blackfathom: Sea Witch 12%, Lady Sarevess elite 20% (Naga, Frost/Shadow; *Ebb Tide*: drain the water and 3 Frost orbs; *Siren Song*: Frost ATK x1.5, Heal x1.25). Evolves to **Lady Sarevess** (needs the Fathom Core, level 12, 1,200 gold; *Call of the Deep*: Naga and Murloc HP x1.3, ATK x2, x3 with Frost and Nature; *Frost Volley*: drain and a x5 Frost strike) |
| Twilight Acolyte | Blackfathom: Acolyte 15%, Twilight Lord Kelris elite 20% (Twilight, Shadow/Holy; *Twilight Rite*: Frost to Shadow; *Dark Devotion*: Shadow and Holy ATK x1.5) |
| Electrocutioner 6000 (3 stars) | Gnomeregan floor-4 boss (Machine, Nature; *Megavolt*: 20% of every enemy's current HP; *High Voltage*: Nature ATK x1.5, x2.5 at 4+ combos) |
| Mekgineer Thermaplugg (3 stars) | Gnomeregan final boss (Gnome and Machine, Fire/Nature; *King of Gnomeregan*: Gnome and Machine ATK x2, x2.5 at 5+ combos, 15% less damage; *Overdrive*: +2 s, 3 Fire and 3 Nature orbs) |
| Mechano-Tank | Gnomeregan: Mechano-Tank 15%, Crowd Pummeler 9-60 elite 20% (Machine, Fire; *Defusal Kit*: every bomb and Blight orb to Fire; *Armor Plating*: Machine HP x1.5, 10% less damage). Evolves to **Crowd Pummeler 9-60** (needs Thermaplugg's Gyro-Core, level 12, 1,400 gold; *Pummel Protocol*: Machine HP x1.3, ATK x2, x3 at 4+ combos; *Pummel*: defuse and a x5 Fire strike) |
| Leper Gnome | Gnomeregan: Leper Gnome 15% (Gnome, Nature/Shadow; *Scrub Down*: cleanse and 3 Nature orbs; *Survivors*: Gnome HP x1.5, RCV x1.5) |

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
| Blackfathom Deeps | 6 | 22 | Floor 2 **Ghamoo-ra** (opens behind Shell Guard, Shell Crush), floor 3 elite **Lady Sarevess** (three-hit Frost Arrows) with a Tide Priestess that floods the bottom row, floor 4 **Gelihast** (Net), floor 5 elite **Twilight Lord Kelris** (Sleep binds two members), floor 6 **Aku'mai** (floods the bottom row, two rows below half HP, frenzies below a quarter) |
| Gnomeregan | 6 | 24 | Floor 2 **Grubbis** with Chomper, floor 3 elite **Viscous Fallout** (Radiation Burst Blight, Irradiate poison) beside Dark Iron Agents that throw bombs, floor 4 **Electrocutioner 6000** (Megavolt, Chain Bolt), floor 5 elite **Crowd Pummeler 9-60** (four-hit Pummel), floor 6 **Mekgineer Thermaplugg** (bombs on a 4-turn fuse, then five on a 3-turn fuse below half HP) |

The lessons are staged: countdowns and mass attacks (Hogger), reading intents and switching colours (Foe Reaper), combo shields at 3
before VanCleef asks for 4, and in Shadowfang an enemy that turns your own healing against you. Arugal's *Shadow Port* lands at the end of
a move and makes him unreachable for exactly the next move, which is also the move before his biggest hit (Thundershock x2.6). The card, the Start
tooltip and the first floor's hint say what helps: a Minor Healing Potion heals in full under the veil, and Shadowfang Darksoul turns Shadow back into
Heal. (No Shadowfang enemy makes Blight, so the Purification Draught is not suggested.) Normal Shadowfang
is tuned against evolved leaders with a helper, so every starter should have evolved by then. Blackfathom Deeps and Gnomeregan are tuned the
same way, and each brings a board mechanic (next section). Gnomeregan's recommended level is 24, not the 26 once planned, because 25 is the
level cap: a 3-star stops at 25 and a 2-star at 20, so a recommended level above 24 would leave no room for its Heroic.

**Heroic versions** unlock with a dungeon's Cleared medal. Same floors and enemies with scaled stats, one visible modifier, x1.5 XP and
gold, +2 contract progress on a victory, a 50% boss recruit chance after the first clear, and a Heroic medal. They are never a first clear and give no trophy.

| Dungeon | Modifier | HP / ATK | Recommended | Medal gold |
|---|---|---|---|---|
| Elwynn | **Kobold Candlesmoke**: Blight orbs fall in at 0.6 weight | x5.2 / x3.8 | 8 | 150 |
| Westfall | **Scorched Fields**: Heal orbs fall half as often | x4.15 / x1.45 | 12 | 300 |
| Deadmines | **Fog of the Foundry**: -1 s move time, boss combo shields need +1 combo | x2.5 / x1.9 | 16 | 500 |
| Shadowfang | **Blood Moon**: every enemy enrages the first time it drops below 3/4 HP | x1.25 / x1.15 | 20 | 700 |
| Blackfathom | **The Tide Rises**: every flood lasts one turn longer | x1.05 / x1 | 24 | 850 |
| Gnomeregan | **Fallout**: Blight falls in at 0.04 weight, and every bomb fuse is 1 turn shorter (never below 1) | x1 / x1 | 25 | 1,000 |

The multipliers are per dungeon, set from the balance sim, not a flat x1.6 / x1.35. Shadowfang's is small because its normal
numbers are already tuned for evolved leaders, and Blackfathom's and Gnomeregan's are smaller still because their modifiers do more: a x1.1 / x1.05
bump alone cost the sim's Kobold and Murloc squads 10 to 20 points, and Fallout's Blight cost the Peon squad 25 (Revision 7.1: the Blackfathom Heroic is x1.05 / x1 and
Gnomeregan's x1 / x1, so its modifier is the whole Heroic). The Tide Rises adds a turn rather than a row because the count on every flooded cell
shows it, and it works the same for the Aquamancer's random cells. A spare modifier `restless` (enemy countdowns 1 lower) exists in the engine
but no dungeon uses it.

## Progression and rewards

- **XP and gold:** per floor cleared, plus a boss bonus and a first-clear bonus on a win. Defeat or abandon keeps 50% of floor
  XP and gold. All numbers are per dungeon in `Content/Dungeons.lua` (`rewards`). XP goes to every team member; `xpToNext(level) = 30 x level`.
- **Camp XP:** every owned creature that is not on the run's team gets 30% of the run's XP, so a bench catches up while you play.
- **Training:** gold buys an instant level. The price is `20 + 15 x level`, or the catch-up price `10 + 5 x level` for a creature
  more than 2 levels below the collection's highest. Training keeps the XP already earned toward the next level.
- **Evolution:** a starter leader at level 12 plus its trophy and gold becomes its evolved form, keeping level, XP and skill.
  The trophy is cross-dungeon: Tidehunter needs Foe Reaper Core (Westfall), Geomancer Hogger's Paw (Elwynn), Orc Peon VanCleef's Bandana (Deadmines).
  Trophies drop on a dungeon's first normal clear only. Shadowfang's Arugal's Gnarled Staff evolves Wolf Master Nandos into Packleader Nandos by the same
  rule (level 12, the staff, 1,000 gold). Blackfathom's Fathom Core evolves the Blackfathom Sea Witch into Lady Sarevess (1,200 gold), and Gnomeregan's
  Thermaplugg's Gyro-Core evolves the Mechano-Tank into Crowd Pummeler 9-60 (1,400 gold). The dungeon cards and the Results trophy line name the creature a trophy evolves.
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
  | Elwynn | 10 turns | no Fire creatures (main or sub, helper included) | 50 / 75 / 75 |
  | Westfall | 10 | one family only | 100 / 150 / 150 |
  | Deadmines | 13 | no healers (no creature whose active heals) | 150 / 250 / 250 |
  | Shadowfang | 14 | no Shadow creatures | 200 / 350 / 350 |
  | Blackfathom | 15 | no Frost creatures | 250 / 400 / 400 |
  | Gnomeregan | 12 | bring at most 3 creatures (helper included) | 300 / 450 / 450 |

- **Supplies** (a gold sink with tactical choice): buy with gold, bring up to 2 on a run, use one for no turn; used ones are consumed
  and unused ones return to the bag. Minor Healing Potion 60 g (heal 30% max HP), Elixir of the Mongoose 90 g (team ATK x1.5, 2 turns),
  Swiftness Potion 50 g (+2 s, 2 turns), Purification Draught 70 g (Blight to Heal, cure poison), Frost Oil 80 g (delay all enemies 1).
- **Next goal:** Home always shows one "Next:" line (an evolve ready; then, when Shadowfang, Blackfathom Deeps or Gnomeregan is open and uncleared or every dungeon is open and a Heroic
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

Awakenings (#5, 30 runs, 160 samples, same seeds; rows marked 100 were rerun at 100 runs). Every creature's awakenings added about 15 to 20 points to
the later dungeons' rows and took 1 to 2 turns off a run, so enemy numbers came up. The orb, combo, time and Skill Boost numbers are the ones the design asks
for. Halving the open ones (5+ orb bonus, Heal, the stat awakenings) moved no row past the sim's noise. Changes: base enemy HP x1.2 in Westfall, HP x1.15
and ATK x1.05 in the Deadmines, HP x1.25 / ATK x1.05 in Shadowfang Keep, HP x1.2 / ATK x1.05 in Blackfathom Deeps, HP x1.3 / ATK x1.05 in Gnomeregan
(Arugal 17,938 HP and 751 ATK, Aku'mai 20,400 and 1,108, Thermaplugg 23,976 and 893; the scripted Gnomeregan scenario still wins at 893). Shadowfang stops at
x1.25 because the scripted `shadowfang` scenario (the Kobold squad, about 80% in the sim) lost at x1.4. Elwynn's enemies are unchanged (the tutorial floor reads
them). Elwynn's Heroic is x5.2 / x3.8 (was x4.5 / x3.5) and Westfall's x4.15 / x1.45 (was x4 / x1.35). Before -> after, win% (mean turns of a win):

| Row | Before | After |
|---|---|---|
| Westfall L7, starter squads (Murloc / Kobold / Peon) | 97 / 73 / 60 (12.2 / 14.9 / 11.4) | 83 / 90 / 80 (11.5 / 15.2 / 11.9) |
| Deadmines L12, starter squads | 60 / 100 / 63 (17.1 / 19.2 / 16.5) | 77 / 100 / 77 (16.7 / 18.9 / 16.7) |
| Deadmines L12 with a helper | 100 / 100 / 93 | 100 / 100 / 97 |
| Shadowfang L18, evolved leader + helper | 100 / 83 / 87 (14.7 / 16.0 / 12.4) | 90 / 87 / 90 (13.4 / 16.0 / 13.5); 100 runs: 92 / 81 / 86 |
| Shadowfang L18, worgen* roster | 83 (13.6) | 97 (13.0); 100 runs: 96 |
| Blackfathom L22, evolved leader + helper | 77 / 77 / 67 (18.1 / 16.2 / 15.2) | 77 / 80 / 73 (15.7 / 16.0 / 14.7) |
| Blackfathom L22, worgen* / gelihast / gnomes | 43 / 93 / 70 | 70 / 100 / 80 |
| Gnomeregan L24, evolved leader + helper | 90 / 70 / 80 (13.5 / 17.5 / 12.5) | 90 / 70 / 90 (13.2 / 19.3 / 14.0); 100 runs: 84 / 70 / 78 |
| Gnomeregan L24, worgen* / gelihast / gnomes | 70 / 100 / 73 | 87 / 100 / 93; 100 runs (gnomes): 85 |
| Heroic Elwynn L8 with a helper | 50 / 100 / 53 | 60 / 100 / 67 |
| Heroic Westfall L12 with a helper (starter / evolved leader) | 63, 80, 37 / 100, 100, 87 | 63, 90, 30 / 100, 100, 93 |
| Heroic Deadmines L16 with a helper (starter / evolved) | 37, 67, 27 / 87, 100, 90 | 57, 73, 37 / 97, 100, 77 |
| Heroic Shadowfang L20, evolved leader + helper | 77 / 53 / 67 | 83 / 50 / 77 |
| Heroic Blackfathom L24, evolved leader + helper | 73 / 67 / 80 | 60 / 83 / 67 |
| Heroic Gnomeregan L25, evolved leader + helper | 77 / 73 / 77 | 60 / 70 / 67 |

Outside 60 to 85% after the change, all but the last two also outside before: the Kobold squad in normal Deadmines (100) and Westfall with a helper (100), the
helper rows of normal Westfall and Deadmines (87 to 100), evolved leaders in Heroic Westfall (93 to 100) and Heroic Deadmines (Murloc 97, Kobold 100), unevolved
leaders in the hard dungeons and their Heroics (0 to 57), Gelihast with the Tidecaller (100), Kobold* Shadowfang Heroic (50); new or wider: Murloc* in normal
Shadowfang (90 to 92, was 100), the worgen* roster in Shadowfang (96, was 83), the Peon* squad and the gnomes in Gnomeregan (90 to 93 at 30 runs, 78 and 85
at 100). Runs got shorter where the team got stronger: mean turns of a win stay inside 12 to 20 for every evolved row of the hard dungeons and every Deadmines
row; Westfall's Murloc and Peon squads win in 11.5 to 12 turns (12.2 and 11.4 before). The worgen roster in Blackfathom, left at 43% in Revision 7.1, is 70% now.

The Swift medal's pooled p25 moved by a turn in five dungeons (Elwynn 9, Westfall 10, Deadmines 12, Shadowfang 13, Blackfathom 14, Gnomeregan 13, against
thresholds of 10, 10, 13, 14, 15 and 12). That shift is systematic, not noise. The thresholds are unchanged for now, pending a decision: following p25 would
make Elwynn, the Deadmines, Shadowfang and Blackfathom one turn harder and Gnomeregan one turn easier. The tutorial floor (`tools/sim/tutorial.lua 200`)
plays as before: it never clears before move 3, and the right-hand enemy always hits on move 2.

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
poison. Restricted medal: bring at most 3 creatures. Heroic: Fallout.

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
- **Revision 7.1 (balance pass):** the sim lends the Peon squad the Twilight Acolyte instead of the Black Whelp in Heroic Blackfathom and in Gnomeregan; Thermaplugg is 18,500 HP and 850 ATK;
  Fallout's Blight weight is 0.04 and the two Heroics' multipliers are x1.05 / x1 (Blackfathom) and x1 / x1 (Gnomeregan). Gnomeregan's Swift medal is 12 turns (the pooled sim p25 moved from 13). Reason: the Peon squad won 29% of Heroic Gnomeregan
  and 35 to 41% of Heroic Blackfathom, and the Murloc squad 93% of normal Gnomeregan. The Worgen roster's 41% in Blackfathom is left (see the pacing section).
- **Awakenings (#5):** every creature carries 2 to 5 passive awakenings (orb, combo, time, Skill Boost and stat), shown on the Team screen, in tooltips and as
  team totals. Enemy HP (and some ATK) rose in Westfall and later, and the Elwynn and Westfall Heroic multipliers rose, to give back the 15 to 20 points they added.
  Reason: PAD's creatures carry passive skills that make team building richer than the leader alone.
