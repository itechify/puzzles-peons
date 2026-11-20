# Puzzles & Peons: game design

The goal is a short, replayable orb-matching RPG that keeps the feel of Puzzle & Dragons: plan, then drag one orb
through the board in a single gesture, then watch the combos and cascades pay off. The theme comes from Warcraft: you collect
murlocs, kobolds, gnolls, elementals, undead, beasts, dragonkin and Defias, and their abilities follow who they are.

Design pillars:
1. **The drag is the game.** It must be responsive and readable, and the time pressure should be fair.
2. **Readable cause and effect.** Every match shows which creature it fired, and every enemy shows what it will do and when.
3. **Short sessions.** A dungeon takes 5 to 8 minutes. You can leave at any moment and return to the exact same state.
4. **New creatures mean new strategies.** Leaders, actives and families change *how* you play, not only how big the numbers get.

## Orbs (attributes)

| Orb | Key | Colour | Symbol | Theme |
|---|---|---|---|---|
| Fire | `fire` | red-orange | flame | Fire magic, explosives, candles |
| Frost | `frost` | ice blue | snowflake / crystal | Frost and water magic, the tides |
| Nature | `nature` | green | leaf / lightning | Earth, storms, beasts, poison |
| Holy | `holy` | gold | sun / radiant star | The Light |
| Shadow | `shadow` | violet | skull / void eye | Shadow, death, fel and curses |
| Heal | `heal` | pink-white | heart-cross | Restoration. Heals the team and attacks nothing |
| Blight | `blight` | sickly grey-green | plague skull | A jammer. Enemies create it. It matches and clears but does nothing |

**Advantage cycle:** Fire beats Frost (melts), Frost beats Nature (freezes), Nature beats Fire (smothers).
Holy and Shadow each beat the other. Advantage deals ×2, disadvantage deals ×0.5. The battle UI shows this as a small
"strong/weak" arrow over each enemy while you aim.

## Board and the move

- The board has 6 columns × 5 rows. A new board never contains a ready match.
- **Pick up** any orb with the left mouse button. As the cursor moves, the held orb swaps with each cell it enters,
  diagonals included. Moving back over a cell swaps back.
- **The move window** starts on the *first swap*, not on pickup, so you can pick up and think. The standard window is 6.0 s (PAD's current base),
  with an options setting of Relaxed 8 s / Standard 6 s / Brisk 4.5 s. Some skills and leaders add time.
- The move ends on mouse release or when the timer expires. If the cursor leaves the board, the held orb clamps to the
  nearest edge cell instead of ending the move, because mouse drift is common and ending a move by accident feels bad.
  Releasing with no swaps cancels the move, so no turn passes.
- **Resolution:** find matches → clear → gravity → skyfall refill → repeat while new matches form (cascades).
  - A match is a line of 3+ same-type orbs, horizontal or vertical.
  - Matched orbs of one type that touch orthogonally form **one combo** (an L, a T or stacked lines).
  - Skyfall is random (seeded) and can cascade. Each cascade is another combo.

## Team

- There are 5 slots. **Slot 1 is the leader**, and its leader skill applies.
- Team HP is the sum of member HP and Team RCV is the sum of member RCV, then leader multipliers apply.
- Each creature has a main attribute, an optional sub attribute, a family, ATK/HP/RCV, an active skill and a leader skill.

## Damage and healing (per turn)

For each creature and each combo of its **main** attribute:
`base = ATK × (1 + 0.25 × (orbs − 3))`.
Its **sub** attribute, if any, deals 1/3 of that amount (1/10 when sub == main).

Then multiply the creature's sum by:
- **Combo multiplier** `1 + 0.25 × (totalCombos − 1)`, where totalCombos counts all combos of every type including cascades.
- Leader multipliers (conditional, see below) and active buffs.
- **Attribute multiplier** against the target: ×2, ×1 or ×0.5.

Finally subtract the target's DEF, with a minimum of 1 damage when the hit lands.

Targeting:
- Each creature attacks the current target: the player-selected enemy, or else the leftmost living enemy.
- **Mass attack:** if any combo of the creature's attribute has 5+ orbs, its whole attack hits *every* enemy, each calculated separately.
- Damage beyond an enemy's HP is lost. When the target dies, the remaining attackers retarget to the next living enemy in order.

Healing: for each Heal combo, `teamRCV × (1 + 0.25 × (orbs − 3))`, × the combo multiplier, × the heal multipliers.
HP cannot exceed max. Matching 4+ heal orbs also cures poison.

Order of play inside a turn:
1. Board resolution.
2. Team attacks in slot order. The leader goes first, and hits are presented one after another.
3. The team heals.
4. Statuses tick (poison damage, the turn count of shields and buffs).
5. Enemy countdowns decrement. Enemies at 0 act in left-to-right order, then reset their countdown.
6. Defeat check.
7. Floor clear → next floor.

## Enemies

- Each enemy has HP, ATK, DEF, an attribute, and a **countdown** (turns until it acts, shown as a big number beside it).
- Its **intent is always visible**: the icon and text of its next action ("Bite 180", "Plague: 3 Blight orbs", "Ward: absorbs Fire").
- Actions:
  - `attack`: ATK × mult, optionally multiple hits.
  - `blight`: converts N random orbs to Blight.
  - `poison`: X damage per turn for N turns.
  - `bind`: a team member cannot attack or use its active for N turns.
  - `shield`: the enemy takes −50% damage for N turns.
  - `absorb`: the enemy is healed instead of damaged by one attribute for N turns.
  - `comboShield`: damage is nullified unless the turn reaches N+ combos.
  - `enrage`: ATK ×1.5 below 50% HP, triggered once.
  - `haste`: the move window shrinks by N seconds for M turns.
  - `heal`: the enemy restores a % of its HP.
  - `preemptive`: an action taken on spawn.
- A pattern is a cyclic list of actions, plus optional HP-threshold overrides that fire once.

Status rules: an action's numbers are fixed when its intent is shown, so the preview is honest and never lies.

## Actives and leaders

Active skills cost no turn. Each has a cooldown in turns that starts at the full cooldown when a run begins, ticks once
per player turn and carries across floors. A **skill level** (from duplicates) reduces the cooldown by 1 per level, down to a floor.

Effect vocabulary (combinable):
`convert{from,to}`, `spawn{type,n}`, `delay{turns}`, `shield{reduce,turns}`, `heal{rcvMult}` / `healPct`,
`buff{attr|family, atkMult, turns}`, `moveTime{seconds, turns}`, `cleanse` (blight→heal, cures poison),
`gravity{pct}` (% current HP to all enemies), `strike{atkMult}` (fixed attack on the target, attribute applies),
`reroll` (new board).

Leader conditions:
- `family` (ATK/HP/RCV × for a family)
- `attr` (× for an attribute)
- `combos ≥ N` (ATK × when the turn reaches N combos, optionally scaling)
- `bigMatch ≥ N` (ATK × when any combo has N+ orbs)
- `rainbow ≥ N` (ATK × when N+ different attributes are matched)
- `moveTime +s`, `damageReduction pct`, `healMult`

## Families (synergy tags)

Murloc, Kobold, Gnoll, Beast, Elemental, Undead, Dragonkin, Defias, Peon (the working folk: peon, peasant, laborer).

## Roster (first milestone, about 18 creatures)

Rarity sets the level cap: ★1 = 15, ★2 = 20, ★3 = 25.

**Starter squads.** You pick one; each is four creatures, leader first:
- **Murloc Tide** (family stacking). The leader is the Murloc Tidehunter (Frost, ★2). Leader skill *Mrglglgl!*: Murloc ATK ×2 and HP ×1.3.
  Active *Tide Call*: create 4 Frost orbs (cd 5). With: Murloc Forager (Nature, active *Forage*: heal 4× RCV and cure poison, cd 4),
  Murloc Oracle (Frost/Nature, active *Frost Shock*: delay all enemies by 1 turn, cd 6), Murloc Coastrunner (Nature, active *Riptide*: convert Heal→Nature, cd 5).
- **Kobold Candle Crew** (long paths, big fire matches). The leader is the Kobold Geomancer (Fire, ★2). Leader skill *You No Take Candle!*: +1.5 s move time and Fire ATK ×1.75.
  Active *Fire Ward*: convert Nature→Fire (cd 5). With: Kobold Tunneler (Nature, active *Dig In*: 50% shield for 2 turns, cd 7),
  Kobold Vermin (Fire, active *Candle Flare*: strike ×3 Fire, cd 4), Kobold Laborer (Holy/Fire, active *Haul*: Blight→Heal and +3 Heal orbs, cd 5).
- **Peon Work Crew** (rainbow: many attributes). The leader is the Orc Peon (Nature, ★2). Leader skill *Zug Zug*: ATK ×2.5 when 3+ attributes are matched, and RCV ×1.5.
  Active *Work Work*: +2 s move time next turn and create 2 orbs each of Fire and Holy (cd 5). With: Human Peasant (Holy, active *More Work?*: heal 3× RCV, cd 3),
  Gnome Tinker (Fire/Frost, active *Overclock*: convert Shadow→Fire, cd 5), Forsaken Gravedigger (Shadow, active *Exhume*: convert Heal→Shadow, cd 5).

**Recruitable** (dropped by defeated enemies):
- Kobold Miner (Fire), Timber Wolf (Nature, Beast; leader *Pack Hunter*: Beast ATK ×2), Young Forest Bear (Nature, Beast; active *Thick Hide*: 40% shield for 3 turns)
- Riverpaw Mystic (Nature/Holy, Gnoll; active *Healing Wave*: heal 5× RCV), Riverpaw Brute (Nature, Gnoll)
- Hogger (Nature, Gnoll, ★3; leader *Big Bad Hogger*: Gnoll and Beast HP ×1.5 and ATK ×2; active *Savage Rend*: strike ×6)
- Harvest Golem (Fire/Nature; active *Thresh*: reroll the board)
- Defias Bandit (Shadow, Defias; leader *Brotherhood*: Defias ATK ×2 and +1 s), Defias Pillager (Fire/Shadow; active *Fireball*: strike ×5 Fire)
- Fire, Water and Earth Elementals (Fire / Frost / Nature, Elemental; leader *Elemental Fury*: rainbow 3+ ATK ×3)
- Black Whelp (Fire/Shadow, Dragonkin; leader *Dragon's Hunger*: ATK ×2.5 when matching 5+ orbs; active *Flame Breath*: gravity 15%)
- Skeleton (Shadow, Undead), Rhahk'Zor (Nature, ★3), Edwin VanCleef (Shadow, Defias, ★3; leader *The Brotherhood Rises*: ATK ×3 at 5+ combos)

## Dungeons

Each dungeon is a fixed sequence of floors. Each floor picks its enemies from a small pool by the run's seed. Bosses are fixed.
Team HP, active cooldowns and statuses carry between floors. Floors do not heal you.

1. **Elwynn Forest**, 4 floors. Kobolds, wolves and a boar. Boss **Hogger**: big telegraphed *Savage Maul* (×3 ATK on a 3-turn
   countdown), *Enrage* at 50%. It teaches countdowns, mass attacks and healing. The first floor is the guided tutorial.
2. **Westfall**, 5 floors. Harvest golems, Riverpaw gnolls, Defias trappers. Boss **Foe Reaper 4000**: *Overheat* absorbs Fire
   for 2 turns, telegraphed. It teaches reading intents and switching colours.
3. **The Deadmines**, 6 floors. Defias, goblins, Rhahk'Zor (floor 3 mini-boss), Gilnid (floor 5: *Molten Slag* creates Blight orbs),
   and the final boss **Edwin VanCleef**: a *combo shield* (damage only lands at 4+ combos) plus multi-hit *Blade Flurry*. It
   tests everything.

A full clear unlocks the next dungeon. Clears are repeatable for XP, gold, drops and duplicates.

## Rewards and progression

- **XP** goes to every team member at the end of a run: per floor cleared, with a bonus for a boss and the first clear. Defeat
  keeps 50% of the floor XP. Levels raise stats linearly from the level-1 values to the max-level values.
- **Gold** pays for evolutions and for *Training*, an instant level-up that costs gold and is the catch-up path for a new recruit.
- **Recruits**: each defeated recruitable enemy has a drop chance, shown on its card (normal 12–20%, boss 100% on the
  first clear and 25% afterwards). A duplicate gives the existing creature a **skill level**: −1 active cooldown, up to −2.
- **Evolution**: a starter leader at max level, plus the trophy from its dungeon's boss, evolves into a stronger form
  with an upgraded leader skill. For example Murloc Tidehunter → **Murloc Tidecaller** (Murloc ATK ×2.5, HP ×1.5).
  Trophies: Hogger's Trophy Paw, a Foe Reaper Core and VanCleef's Bandana.
- There are no energy timers, dailies or premium currency.

## Pacing targets (balance tests check these)

- A normal floor takes 1–3 turns and a boss 4–7 turns, so a full dungeon is 12–20 turns, about 5–8 minutes.
- A greedy bot using a fresh starter clears Elwynn ≥ 80% of the time, with Westfall needing roughly level 6–8 and the Deadmines roughly level 12+.

## Revision 1 (after the design critique; these override the sections above)

1. **Dual leader.** Slot 5 is the *helper*, and its leader skill also applies, multiplied with slot 1's. Balance caps the stacked ATK at about ×6–8.
2. **Leaders ask something of the board**, rather than being flat always-on multipliers:
   - *Mrglglgl!*: Murloc ATK ×1.5, rising to ×2.5 when Frost and Nature are both matched; HP ×1.3.
   - *You No Take Candle!*: +1.5 s; Fire ATK ×2.5 when a Fire combo has 4+ orbs.
   - *Zug Zug* scales with the number of attributes matched: 3 → ×1.5, 4 → ×2.5, 5 → ×3.5. RCV ×1.5.
   - *Elemental Fury*: Elemental ATK ×3 when Fire, Frost and Nature are all matched.
   - *Pack Hunter*: Beast and Gnoll ATK ×1.5 (pairs with Hogger).
   - *Dragon's Hunger*: ATK ×2 at 5+ orbs.
   - Heal and Blight never count toward rainbow conditions.
3. **Kobold squad fix:** the Kobold Tunneler becomes Frost, so the squad has an answer to Nature enemies. Re-check every starter against each dungeon's attributes.
4. **No dead picks:**
   - Riverpaw Brute gets *Rampage*: Gnoll ATK ×1.5 for 2 turns (cd 6).
   - Kobold Miner gets *Mine Gems*: Blight→Fire (cd 5).
   - The Human Peasant's active becomes *Rally*: team ATK ×1.5 for 2 turns (cd 6).
   - Murloc Forager: heal 2× RCV and cure.
5. **Actives start charged** at max(1, cd − 2).
6. **Every creature has a source.** The Elemental trio drops in Westfall and the Black Whelp in the Deadmines. Skeleton is cut.
7. **Recruit pity:** +5% drop chance per miss for each recruitable, reset when it drops. Dungeon cards show their likely drops.
8. **Duplicates** show their effect ("Skill Lv 2: cd 5→3"). Once a creature is at max skill, a duplicate converts to gold.
9. **Medals per dungeon** (a later iteration). Each pays gold once: Cleared, Swift (≤ N turns), and Restricted (for example "no Fire creatures").
10. **Trophies** come from the first clear only. Evolution for milestone 1 can ship for one leader, Tidehunter → Tidecaller, and the evolved
    leader skill must beat the Hogger-class leaders.

### Revision 1 as implemented (deviations and clarifications)

- **Zug Zug and Work Complete! apply to Peons** (the whole starter squad is Peon). Revision 1 doesn't say whom Zug Zug
  multiplies. Applied to the whole team, Zug Zug ×3.5 with an Elemental Fury helper gives Elementals ×10.5, beyond the ×6–8
  stacking target. Scoping it keeps every Revision 1 number unchanged without a hard clamp. For the same reason, *Candle Is Mine!*
  is Kobold Fire, and *The Brotherhood Rises* is "Defias ATK ×1.5, ×3 at 5+ combos". `tests/balance_test.lua` enumerates every
  lead and helper pair one save can own: the best reach ×6–8 and none exceed ×8. The alternative is team-wide Zug Zug plus an
  ×8 clamp on stacked leader ATK.
- **Elemental Fury is the Fire Elemental's alone.** The Water Elemental leads with *Rising Tide* (Frost ATK ×2 at 4+ combos) and the
  Earth Elemental with *Bedrock* (Elemental HP ×1.5, 15% less damage). Two Elemental Furies would stack to ×9, and the trio
  would otherwise be redundant picks.
- **Evolved leaders** (all three evolutions kept) match Hogger's flat ×2 when their condition fails and beat it when it holds:
  *Mrglglgl Tide!* Murloc ×2 → ×3 with Frost and Nature, HP ×1.5. *Candle Is Mine!* Kobold Fire ×2 → ×3 at a 4+ Fire combo.
  *Work Complete!* Peon ×2 → ×2.5 / ×3.5 / ×4 at 3 / 4 / 5 attributes.
- **Skeleton is retired, not deleted.** It no longer drops (the Mine Skeleton stays as a non-recruitable enemy), but saves that own one
  keep a working creature.
- **Pity on defeat:** misses still count, and a drop lost to defeat does not reset its pity.
- **Duplicates** stop at the skill level where the cooldown stops falling (cooldown floor 2). After that they pay 50 × rarity gold.
- **Pacing:** the Deadmines keep six floors so in-progress saves stay valid. They are shorter because floors 1 and 4 hold 1–2
  enemies, pool and add scale is lower, and the three bosses have less HP.

## Revision 2: reasons to experiment (from the progression critique, measured with the sim)

The problems: a starter choice locked out two thirds of the playstyles (starter-only creatures have no source). Rebuilding a team
cost about 6,000 gold (≈30 Westfall clears). Targeted drops could take 12–16 clears at the 95th percentile, and replay had no goals.

1. **Recruitment contracts** (unlock after the first Westfall clear). On the Home screen, pick one *contract target*
   from every non-evolved creature (starter-only creatures included). Each victory in any dungeon adds 1 progress. At 3
   (5 for a ★3 boss creature) the creature joins, or a duplicate gives a skill level or gold as usual. Then pick the next one.
   Random drops and pity stay as a bonus. Dungeon cards show "encounter chance" separately from "expected clears".
2. **Camp XP.** Every owned creature that is not on the team gets 30% of the run's XP, so a bench catches up while you
   play. There is no extra UI. The results screen shows "Camp: +N XP to 7 creatures".
3. **Cheaper catch-up training.** Below (the collection's highest level − 2), training costs `10 + 5 × level` gold. Training
   keeps the XP already earned toward the next level, fixing the bug where it reset it.
4. **Evolution at level 12 plus trophy** (was the max level), with the current gold costs. The evolved form keeps level, XP and skill.
5. **Tuning:**
   - *Elemental Fury*: Elemental ATK ×1.5, rising to ×3.5 when Fire, Frost and Nature are matched. This cuts the 27-turn Deadmines clears.
   - *Mine Gems*: convert Blight to Fire **and** create 3 Fire orbs, so it is useful where it's recruited (Elwynn).
6. **Medals per dungeon**, each paying gold once and one contract progress:
   - **Cleared**: win the dungeon.
   - **Swift**: win in ≤ N turns, with N per dungeon from the sim (about the 25th percentile of bot turns).
   - **Restricted**: win under a dungeon-specific rule shown on the card, such as Elwynn "no Fire creatures",
     Westfall "one family only" and the Deadmines "no Heal-orb healers"
     (no creature whose active heals).
   Medals are evaluated inside the commit from the run's team and turn count, and shown on the dungeon cards and results.
7. **Teach the helper.** The first time a profile owns 5+ creatures, Home and Team show a one-time hint: "Slot 5 is your
   Helper: its leader skill also applies". Each leader and helper skill names the members it affects.

Next milestone (not now): Heroic versions of the three dungeons, with visible tactical modifiers and guaranteed contract progress.

- **Leader ATK cap ×8** (`Skills.LEADER_ATK_CAP`). With contracts a save can own every leader line; a few leader×helper pairs reached ×8.75–×10. The breakdown reports the capped value.

## Revision 3: the first hour (from the playtest, `_scratch/playtest/REPORT.md`)

1. **Rules you can't miss.** A combo-shielded enemy shows a banner on its portrait: "Needs 4 combos (you have N)", with N live
   during the drag and after the board resolves. A comboShield with combos 3 is introduced earlier, on Westfall floor 4
   (an elite) and on Rhahk'Zor, so VanCleef's 4 isn't a surprise. Absorb gets the same treatment ("Absorbs Fire").
2. **A tutorial that teaches over three moves.** Floor 1 of the first run lasts 2–3 moves: a scripted board, weak but
   sturdier enemies, and one enemy hit that lands on move 2 (countdown 2) so the heal hint has something to heal. Hints 2 and 3
   then show. The hint banner never covers enemy portraits, and the floating "Recruit!" never collides with names.
3. **Supplies: a gold sink with tactical choice.** Before a run, bring up to **2 supplies**, bought with gold and kept in the bag.
   Using one costs no turn, like an active. Supplies are consumed on use, and unused ones go back to the bag at the end of the run.
   - *Minor Healing Potion* (60 g): heal 30% max HP.
   - *Elixir of the Mongoose* (90 g): team ATK ×1.5 for 2 turns.
   - *Swiftness Potion* (50 g): +2 s move time for 2 turns.
   - *Purification Draught* (70 g): Blight → Heal orbs and cure poison.
   - *Frost Oil* (80 g): delay all enemies by 1 turn.
4. **The defeat tip names the cause.** The recap classifies why the team fell:
   - `comboShield`: a shielded enemy took 0 damage on 2 or more turns.
   - `absorb`: damage was absorbed.
   - `bigHit`: one action took ≥ 40% of max HP.
   - `poison`.
   - `attrition`: anything else.
   The results tip is written for that cause. The lost-recruits line becomes "These recruits got away. Win to keep the ones you find."
5. **Always a next goal.** Home shows one "Next:" line from `Game.nextGoal(db)`. In priority order: an evolve that is ready, an unspent
   pile of gold (suggest Supplies or Training), the next locked dungeon, a missing medal (with its rule), then the contract. The
   Team nav button shows a badge when an evolve is ready. Results show what the unearned medals need ("Swift: 10 turns or fewer, you took 13").
6. **Smarter contract picks.** Picker cards say where a creature also drops ("Drops in Westfall, 15%"), so the player can prefer the
   ones that don't.
7. **Small fixes.** A helper whose skill affects only itself says "Works best with: Gnolls, Beasts". "Pick below" no longer shows
   under a filled slot after evolving.

## Revision 4 (planned): Heroic dungeons

Purpose: give a collected team somewhere purposeful to play. Each Heroic changes *how* you solve the board; it's not a stat check.
- **Unlock:** a dungeon's Heroic opens after its normal Cleared medal. The card gets a Normal/Heroic toggle.
- **Same floors and enemies,** with HP ×1.6, ATK ×1.35, plus one **visible modifier** shown on the card, in the battle header
  and in a one-time hint:
  - *Elwynn Heroic, "Kobold Candlesmoke":* skyfall includes Blight orbs (weight 0.6 of a normal orb), so clearing junk matters.
  - *Westfall Heroic, "Restless Harvest":* enemy countdowns are 1 lower (minimum 1), so tempo, delays and heals matter.
  - *Deadmines Heroic, "Fog of the Foundry":* move time −1 s and every boss shield needs +1 combo. This one rewards planning.
- **Rewards:** XP and gold ×1.5, +2 contract progress on victory (instead of 1), boss recruit chance 50% after the first clear, and a
  *Heroic* medal per dungeon (gold, once). The medal shows on the card next to the other three.
- The balance target is that a level-appropriate team with a sensible leader/helper wins 60–80% (sim), and the modifier is the
  thing players talk about.

## Revision 3.1 (second playtest)
- The tutorial floor picks its enemy pair from the leader's attribute (`Dungeons.elwynn.tutorial.enemiesBy`), so move 1 never reads RESIST.
- Rhahk'Zor opens behind Ogre Wall (a preemptive 3-combo shield), so burst teams still meet the lesson before VanCleef.
- Hints sit in the stage and never cover the board while you plan. Bring replaces an out-of-stock slot. Recruits are named on results.
  Defeat tips mention an unused potion that would have saved you and the team's own shield skill.

## Revision 4 as built (Heroic)
- The multipliers are set per dungeon from the sim (the planned ×1.6 / ×1.35 was nearly unlosable). Elwynn uses HP ×4.5 / ATK ×3.5,
  Westfall ×4 / ×1.35, and the Deadmines ×2.5 / ×1.9. The recommended levels are 8, 12 and 16.
- Westfall's modifier is **Scorched Fields** (Heal orbs fall half as often). *Restless Harvest* was dropped because Foe Reaper's
  countdown is already 1, so it changed nothing in the fight where Westfall runs are lost. `restless` stays in the engine as a spare.
- Sim: at the recommended levels, pooled win rates are about 70% / 75% / 64%. Evolved leaders clear Westfall Heroic almost always,
  which rewards evolving. Peon rows are low partly because the sim lends them the Kobold Miner as helper.

## Revision 5 (planned): Shadowfang Keep
A fourth dungeon after the Deadmines, recommended around level 18, 6 floors, with worgen, Arugal's undead servants and the Keep's ghosts.
Its theme is curses: a mechanic that turns your own resources against you, readable and telegraphed. For example, *Curse of the Worgen* turns
the Heal orbs on the board into Shadow orbs, and Archmage Arugal's *Shadow Port* makes him untargetable for one turn while his adds act.
It adds 3–4 recruitable creatures (a worgen family leader, a ghost or banshee, a Shadowfang "dark" healer) that open new team ideas, plus
medals and a Heroic version. Pacing follows the existing targets.

## Revision 5 as built: Shadowfang Keep
- Shadowfang Keep is the 4th dungeon, recommended at level 18, unlocked by a Deadmines victory, 6 floors. Rethilgore (elite) opens with Curse of the Worgen
  (Heal orbs turn to Shadow). Baron Silverlaine casts Veil of Shadow (Heal-orb healing halved). Springvale binds and heals.
  Nandos enrages. Archmage Arugal uses the curse, Void Bolt, Shadow Port (out of reach for one move, the move before his
  biggest hit) and Thundershock.
- New recruits: Shadowfang Moonwalker, Shadowfang Darksoul (Shadow to Heal, which undoes the curse), Tormented Spirit, and Wolf Master Nandos (★3 worgen leader).
  The new leader condition `multiCombo` pays for 2+ separate combos of one attribute.
- Medals: Swift is 14 turns. Restricted is "No Shadow creatures". Heroic is **Blood Moon** (every enemy enrages the first time it drops below 3/4 HP),
  with HP ×1.25 and ATK ×1.15, because normal Shadowfang is already tuned against evolved leaders.
- Balance at L18: an evolved leader plus helper wins 82–94% and an unevolved leader plus helper 26–66%. The dungeon expects an evolved leader,
  and all three trophies exist by then. Master of the Pack was raised to ×2.5 / ×3.5 so the worgen team wins about 53% at L18 and 76% at L20.
