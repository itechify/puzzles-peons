# Architecture and module contracts

```
SavedVariables PuzzlesPeonsDB ── Core/Save (migrate) ──> db
                                                   │
UI (screens) ── calls ──> Core/Game (commit layer: the only code that mutates db)
     ▲                         │ uses Run / Combat / Skills / Progression / Board / RNG
     └──── event log ◄─────────┘
```

**Golden rule:** UI never mutates game state. It calls a `Game.*` function, which mutates `db` synchronously
(the commit) and returns an **event log**. The UI then *presents* the log. Presentation can be skipped at any time
(`Sequencer:FinishAll()`) and then re-syncs widgets from state. Reloading mid-presentation shows the committed
state. Rewards are granted inside the commit and guarded by `run.id` (`profile.claimed[run.id]`).

## Load order (TOC)
`Core/Util, RNG, Board, DragPath, Combat, Skills, Run, Profile, Progression, Save, Describe, Game` →
`Content/AssetIds, Orbs, Skills, Creatures, Enemies, Dungeons, Items` → `UI/Theme, Widgets, Sequencer, OrbArt,
BoardView, MainFrame, Screens/*` → `Main.lua`. Content files only *define* tables. Core functions read `ns.Content*`
lazily at call time, so the load order between Core and Content is free.

## Data shapes

### Board (`Core/Board.lua`, done)
`{ cols=6, rows=5, cells={ [i]="fire"|... } }`, where `i = (r-1)*cols + c` and r=1 is the top row. API: see the file header.
`Board.resolve(b, rng, opts)` returns `{ steps = { {combos, falls, spawns}, ... }, combos = {...} }`.

### Run (resumable dungeon state, stored at `db.run`; plain tables only)
```lua
run = {
  id = "r12",                 -- unique per run (profile.nextRunId)
  dungeon = "elwynn", floor = 1, floors = 4, turn = 0,
  rng = 123456,               -- RNG state number (RNG.new(run.rng) ... run.rng = r.state)
  tutorial = nil | { step = 1 },
  board = { cols=6, rows=5, cells={...} },
  hp = 1800, maxHp = 1800, rcv = 110,
  team = {                    -- snapshot at run start, slot 1 = leader
    { uid = 3, key = "murloc_tidehunter", level = 5, hp = 420, atk = 95, rcv = 30,
      attr = "frost", sub = nil, family = "murloc",
      active = "tide_call", cd = 5, cdMax = 5, bound = 0 },
  },
  target = nil | enemyIndex,
  enemies = {
    { key = "kobold_vermin", hp = 350, maxHp = 350, atk = 120, def = 0, attr = "fire",
      cd = 2, cdMax = 2, step = 1, dead = false,
      intent = { action = "attack", text = "Bite", icon = "...", amount = 120, hits = 1 },
      status = { shield = nil|{turns,reduce}, absorb = nil|{attr,turns}, comboShield = nil|{combos,turns}, enraged = bool,
                 phased = nil|{turns} } },   -- phased: Revision 5
  },
  status = { shield = nil|{reduce,turns}, poison = nil|{dmg,turns}, haste = nil|{seconds,turns},
             moveBonus = nil|{seconds,turns}, buffs = { {attr|family, atkMult, turns} },
             veil = nil|{mult,turns} },     -- veil: Revision 5
  earned = { xp = 0, gold = 0, drops = { "timber_wolf" }, items = {} },
  result = nil | "victory" | "defeat" | "abandoned",
}
```

### Profile (stored at `db.profile`)
```lua
profile = {
  starter = nil | "murloc" | "kobold" | "peon",
  gold = 0, nextUid = 1, nextRunId = 1,
  collection = { [uid] = { uid=, key=, level=1, xp=0, skill=0, acquired=<runId or 0> } },
  teams = { { 1, 2, 3, 4, nil } }, activeTeam = 1,   -- uids by slot
  items = { hogger_paw = 1 },
  dungeons = { elwynn = { unlocked = true, clears = 0, best = nil } },
  claimed = { r12 = true },
  tutorial = { drag = false, active = false, target = false },
}
```

### db (SavedVariables `PuzzlesPeonsDB`)
```lua
db = { version = Save.CURRENT, settings = {...}, profile = profile, run = run|nil, lastResult = rewards|nil, window = {...} }
settings = { sound = true, anim = "full"|"reduced"|"minimal", moveTime = "standard"|"relaxed"|"brisk",
             combat = "hide"|"stay", reopenAfterCombat = false, scale = 1.0, showDamageNumbers = true }
```
`Save.migrate(db)` takes nil or any older version and returns a valid current db, never wiping existing data.
Unknown fields are preserved.

## Core/Game API (commit layer, pure, takes db)
| Function | Returns |
|---|---|
| `Game.init(db)` | db (migrated); repairs invalid run/profile |
| `Game.chooseStarter(db, starterKey)` | events (`{type="recruit",...}` ×4) |
| `Game.startRun(db, dungeonKey, seed?)` | run, events (`floorStart`) |
| `Game.useActive(db, slot)` | ok, events or false, reason |
| `Game.setTarget(db, enemyIndex)` | — |
| `Game.moveTime(db)` | seconds for this turn (settings + leader + statuses) |
| `Game.submitMove(db, path)` | events. Applies the path, resolves, attacks, enemy turn, floor change, and on victory/defeat claims rewards into the profile and sets `db.lastResult` and `db.run = nil` |
| `Game.abandonRun(db)` | events (defeat-like result, 50% floor XP) |
| `Game.ackResult(db)` | clears `db.lastResult` |
| `Game.train(db, uid)` / `Game.evolve(db, uid)` / `Game.setTeamSlot(db, teamIdx, slot, uid)` | ok, reason |
| `Game.teamPreview(db, teamIdx)` | `{ hp, rcv, members={...stats}, leaderText }` |

## Event log (returned by Game.*; presented in order)
Each event is a table with `type`. Events are copies: changing one never changes `db`. Numbers in events are the
values *after* that step, so the UI can present them without reading the final state.

Turn order inside `submitMove`: `board`, `comboTotal`, `attack`/`enemyDefeated` (slot order), `enemyStatus`
(thresholds), `heal`, `statusTick`/`cooldowns` (step 4), `countdown` ×living enemies, then per acting enemy
`enemyAction` + `intent`, then `intent` for enemies refreshed without acting, `statusTick{what="shield"}` (end of
turn), and finally `defeat`, or `floorClear` + (`floorStart` + preemptives | `victory` + `levelUp`/`recruit`).

- `{type="runStart", runId=, dungeon=, board=<serialized>, hp=, maxHp=, tutorial=true|nil, heroic=true|nil, modifier=<copy>|nil}`:
  first event of `startRun` (`heroic`/`modifier`: Revision 4, a Heroic run).
- `{type="board", before=<serialized board after the path>, steps=<Board.resolve steps>, after=<serialized final board>, swaps=n}`: the board view animates the matches.
  Each combo in `steps[k].combos[j]` has `.n` = its running combo number (1-based across cascades).
- `{type="comboTotal", combos=n, mult=x}`
- `{type="attack", slot=s, attr=, raw=n, targets={ {enemy=i, amount=n, hp=hpAfter, mult="weak"|"strong"|nil, absorbed=bool, nullified=bool, killed=bool} }, mass=bool, sub=bool, breakdown={combo=x, leader=x, cond=x, buff=x}, leaderFired=true|nil}`. `leader` is every leader/helper multiplier together; `cond` is the board-conditional part; `leaderFired` means a condition was met this turn.
  `raw` = damage before attribute, shields and DEF. For `absorbed` targets `amount` is the HP the enemy *gained*.
  Revision 5: a phased enemy is never in `targets` (mass attacks skip it, single attacks retarget), and an attack
  with nothing to hit (every living enemy phased) emits no `attack` event at all.
- `{type="heal", amount=n, hp=hpAfter, cured=bool}`: only when a Heal combo was matched.
- `{type="enemyDefeated", enemy=i, drop=nil|creatureKey, chance=nil|p}`: `chance` is the drop chance that was rolled,
  recruit pity included (nil when the enemy recruits nothing).
- `{type="enemyStatus", enemy=i, status="enraged", mult=1.5}` · `{type="enemyStatus", enemy=i, status="threshold", action=key}`:
  an HP threshold fired. It changes what the enemy does *next*, never what lands this turn; a refreshed `intent` follows.
- `{type="statusTick", what="poison", amount=n, hp=hpAfter, expired=bool}` (poison never takes the team below 1 HP) ·
  `{type="statusTick", what="shield"|"haste"|"moveBonus"|"buff"|"bind"|"enemyShield"|"absorb"|"comboShield", expired=true, slot=|enemy=|attr=|family=}`
  Revision 5 adds `what="veil"` (team) and `what="phased"` (with `enemy=`), both `expired=true`.
- `{type="cooldowns", cds={ [slot]=cd, ... }}`: active cooldowns after this turn's tick.
- `{type="countdown", enemy=i, cd=n}`
- `{type="enemyAction", enemy=i, action=, key=, text=, preemptive=true|nil, hp=teamHpAfter, ...}` with, by action:
  attack `hits={dmg1, ...}` (after the team shield and leader reduction); blight `changed={cells}, to="blight"`;
  poison/bind/shield/absorb/comboShield/haste `status={<name>={...}}` (bind also `slot=`); heal `amount=, enemyHp=`.
  Revision 5: convert `changed={cells}, from=, to=` (every `from` orb became `to`; the list may be empty);
  phase `status={phased={turns=n}}` (the acting enemy is out of reach); veil `status={veil={mult=x, turns=n}}` (on the team).
- `{type="intent", enemy=i, intent={...}, cd=n}`: the enemy's new intent and countdown. Intent fields:
  `{key, action, text, icon, amount=, hits=, n=, turns=, slot=, attr=, combos=, reduce=, seconds=, pct=, from=, to=, mult=, override=true|nil}`
  (`from`/`to`: convert, Revision 5, with no count because the board changes before it lands; `mult`: veil).
  `intent.amount` is per hit and **pre-mitigation** (before the team shield and leader damage reduction).
- `{type="active", slot=s, skill=key, cd=n, hp=teamHp, effects={...}}` with effect records
  `{kind="convert", from=, to=, changed={cells}}`, `{kind="spawn", to=, changed=}`, `{kind="delay", turns=, enemies={ {enemy=i, cd=n} }}`,
  `{kind="shield", reduce=, turns=}`, `{kind="heal", amount=, hp=}`, `{kind="cure", cured=bool}`, `{kind="cleanse", to="heal", changed=, cured=}`,
  `{kind="buff", attr=|family=, atkMult=, turns=}`, `{kind="moveTime", seconds=, turns=}`,
  `{kind="gravity", pct=, targets={ {enemy, amount, hp, killed} }}`, `{kind="strike", attr=, targets={<attack target>}}`,
  `{kind="reroll", board=<serialized>}`. `enemyDefeated` (and possibly `floorClear`...) events follow it.
- `{type="floorClear", floor=n, floors=n, xp=runXpSoFar, gold=runGoldSoFar}` (a Heroic run: the totals already ×`rewardMult`, floored) · `{type="floorStart", floor=n, floors=n, enemies=<copy>}`
- `{type="victory", result="victory", rewards=...}` · `{type="defeat", result="defeat"|"abandoned", rewards=...}`. `rewards` (also stored as
  `db.lastResult`) = `{result, runId, dungeon, floor, floors, turns, hp, maxHp, xp, gold, firstClear, levelUps={ {uid,key,from,level} },
  recruits={ {uid,key,duplicate,skill,gold?} }, items={keys}, unlocked=dungeonKey|nil, lostDrops={keys}|nil, corrupt=true|nil}`.
- `{type="levelUp", uid=, key=, level=, from=, cost=?, catchUp=true|nil}` (`cost` when from Training; `catchUp` when the
  Revision 2 catch-up price applied) · `{type="recruit", uid=, key=, duplicate=bool, skill=n, gold=?, cdFrom=?, cdTo=?, starter=true|nil}`:
  a duplicate below its skill cap raises the skill level and carries the active's base cooldown and its new one (`cdFrom`, `cdTo`;
  `Describe.recruit` renders "Skill Lv 2: cd 5->3"). At the cap (`Progression.skillCap`) it becomes `gold` (50 × rarity) instead.
  `rewards.recap = { bestCombo, totalDamage, bestHit, lowestHp, mvp={slot,key,uid,damage}, lastHit={enemy=name, text, key=actionKey, hits=n, amount, hpBefore, floor, boss} }`
  explains the run (folded from each move's events into `run.stats`).
  `rewards.recruits` entries carry the same fields. `rewards.items` holds the dungeon trophy on the first clear only.
- `{type="evolve", uid=, from=oldKey, key=newKey}` (from `Game.evolve`)

Revision 1 additions (all optional fields, so a presenter written for the old log keeps working):
- `enemyDefeated.chance`, `recruit.cdFrom`/`cdTo` (above). No new event types.
- State the events refer to: `run.team[i].helper = true` marks the slot-5 helper, whose leader skill multiplies with
  the leader's (`Skills.leaderDefs(run)`). `run.pity` / `profile.pity` = `{ [creatureKey] = misses since its last drop }`;
  each miss adds 5% (`Combat.PITY_STEP`). `run.misses` counts this run's misses: a victory commits `run.pity`, and a defeat or
  abandon adds only `run.misses` (the lost drops never reset pity). Enemy instances carry `chance` (current drop chance with
  pity), kept up to date for living enemies, so a `floorStart` copy shows it. Actives start a run at `max(1, cdMax - 2)`.
- Read-only helpers for presenters: `Game.teamPreview` adds `helper`, `helperName`, `helperText`, `helperSlot`, `helperUid`;
  `Game.likelyDrops(db, dungeonKey)` → `Describe.dungeonDrops` (`{key, name, chance, base, pity, boss, firstClear, owned,
  skill, maxed, enemies, floors}`, best first) and `Describe.dropsLine(list)`; `Describe.dropChance(e, run?)`,
  `Describe.skillLevel(key, skill)`, `Describe.recruit(r)`, `Describe.evolveNeeds(key)`; `Skills.conditions(defs, summary)`
  says which leader conditions a turn met.
- Revision 2 (optional fields again, no new event types): a `recruit` event with `contract=true` follows `victory` when a
  contract completed (its fields mirror `rewards.contract.recruit`). Camp XP level-ups and medals are not events; they are
  only in `rewards.camp` / `rewards.medals`.
- Revision 3 (one new event type; every other change is an optional field):
  - `{type="supply", index=i, key=supplyKey, effects={...}, hp=teamHp}` from `Game.useSupply`: effect records exactly as in
    `active` events, followed by the same events an active can produce. No turn passes.
  - Attack and strike target records may carry `need = n` (when `nullified`: the combos the shield asked for) and
    `endured = true` (the hit was capped so the enemy kept 1 HP; only the tutorial's right-hand enemy endures, through move 2).
  - Enemy instances (and `floorStart` copies) may carry `elite = true` and `endure = n` (cannot drop below 1 HP while
    `run.turn <= n`, `Combat.endureCap`).
  - `rewards` gains `supplies`, `medalsMissed`, `recap.cause` and `recap.causeInfo` (see "Revision 3 as implemented").
    `recap.totalDamage` and the MVP no longer count HP an enemy gained from an absorbed hit as damage.
- Save v2 (`Save.MIGRATIONS[2]`): adds `profile.pity`, and a v1 run in progress re-snapshots each member's creature fields
  (reworked actives, the Tunneler's attribute), flags its slot-5 helper, gains `pity`/`misses`, and its spawned enemies stop
  recruiting retired creatures (the Skeleton).

Rejected calls return an empty event list plus a reason (`submitMove`: `"noRun"`, `"noSwap"`, `"badPath"`; no turn
passes and no RNG is drawn). `useActive`/`train`/`evolve`/`setTeamSlot` return `false, reason`.

## Content
- `Content/Orbs.lua`: `ns.Orbs.info[type] = {name, color={r,g,b}, glow={r,g,b}, icon, short}`; `ns.Orbs.mult(atkAttr, defAttr)`.
- `Content/Creatures.lua`: `ns.Creatures[key] = { name, family, attr, sub, rarity, maxLevel, hp={l1,max}, atk={...}, rcv={...},
  active=skillKey, leader=leaderKey, evolvesTo=, evolveItem=, asset=<AssetIds.creatures key>, icon=<fallback path>, flavor }`
- `Content/Enemies.lua`: `ns.Enemies[key] = { name, attr, hp, atk, def, cd, pattern={...}, preemptive=, thresholds={...},
  recruit=creatureKey, dropRate=, asset=, icon=, boss=bool }`
- `Content/Skills.lua`: `ns.Actives[key]`, `ns.Leaders[key]`, `ns.EnemyActions[key]` (effect specs and text templates).
- `Content/Dungeons.lua`: `ns.Dungeons[key] = { name, zone, order, recommended, floors = { {pool={keys}, count={min,max}} | {boss=key} }, unlock=, rewards={...}, art={...} }`
- `Content/AssetIds.lua`: verified client IDs (display IDs, anims, sounds, icons); written by the extraction tool.

## UI contracts
- `ns.Theme` (UI/Theme.lua): colours, fonts, and `Theme.ApplyBackdrop(frame, style)`.
- `ns.Sequencer`: `seq = Sequencer.new(owner)`; `seq:Add(fn, duration)` and `seq:Wait(t)`; `seq:Run(onDone)`; `seq:FinishAll()` runs
  every remaining step with `instant=true`; `seq:Clear()`. Driven by one OnUpdate that is removed when idle.
- `ns.BoardView.new(parent, opts)` returns a view: `:SetBoard(board)`, `:SetInputEnabled(b)`, `:SetMoveTime(s)`,
  callbacks `onMoveFinished(path)`, `onPickup()`, `onSwap(n)`. `:PlaySteps(steps, opts, onCombo, onDone)`,
  `:PlayChanged(changedCells, toType, onDone)`, `:CancelDrag()` (restores the board if no swap happened; returns the path or nil),
  `:IsDragging()`, `:FinishAnimations()`. `OnUpdate` runs only while dragging or animating.
- Screens: `ns.Screens[name] = { create(parent) -> frame, show(frame, ...), hide(frame) }`. `ns.UI.Show(name, ...)` switches.
  Screens: `home`, `starter`, `team`, `dungeons`, `battle`, `results`, `settings`.
- Window geometry: `MainFrame` exposes `frame.content`, 400 × 660 px (unscaled). The battle screen lays out top to bottom: a
  scene of about 250 px (enemies), a team strip of about 74 px, a team HP bar of about 18 px, and the board at 6 × 5 cells of 64 px = 384 × 320.
- The window is `PuzzlesPeonsFrame` (in `UISpecialFrames`). It is movable by its title bar, scaled with a corner grip from `UI.MinScale()`
  (so a board cell is ≥ 36 physical px) up to 1.4,
  and its position and scale are saved.

## Interruption policy
- **Hide during a drag:** a deliberate close (button or Esc) after ≥1 swap commits the move (`Game.submitMove`) and its
  presentation is skipped. With no swap, the drag is cancelled. An involuntary hide (combat auto-hide) cancels the drag and restores the board.
- **Hide during presentation:** `Sequencer:FinishAll()`, then sync. The state was already committed.
- **Combat** (`PLAYER_REGEN_DISABLED`) hides the window when `settings.combat == "hide"`, prints one chat line, and does not
  reopen unless `reopenAfterCombat` is set. Hidden frames have no OnUpdate.
- `/reload` mid-run: `db.run` is restored and the battle screen rebuilds from it. A pending `db.lastResult` shows the results screen.

## Input and pacing contracts (after the polish pass)
- `DragPath.moveTo` steps exactly where the gesture crosses a hysteresis or corner line (CORNER 0.33, MARGIN 0.12), so the same
  gesture gives the same swaps however it is sampled. On release, BoardView samples the final cursor position before ending the move.
- The move timer is a deadline (`GetTime()` at the first swap plus the move time), and expiry is checked before new movement counts.
- Animation intensity comes from `Theme.ANIM = { full = 1, reduced = 0.6, minimal = 0.15 }` (read by BoardView, Battle and Settings).
  The measured input lock after a move is about 2 s at full, 1.2 s reduced and 0.4 s minimal (`tools/qa/playthrough.mjs`).
- A mouse-down on the board during presentation fast-forwards it and starts the drag. Per-frame loops are pcall-guarded.
- `Combat.intentDamage(run, intent)` is the mitigated damage an attack intent would deal now, used for lethal warnings.

## Revision 2 contract (contracts, camp XP, medals)
Core (pure, in `Core/Game.lua` / `Core/Progression.lua` / `Core/Describe.lua`; data in `Content/Dungeons.lua`). As implemented:
- `profile.contract = nil | { key = creatureKey, progress = n, need = 3|5 }`, plus `profile.medals = { [dungeonKey] = { cleared = true, swift = true, restricted = true } }`.
  `Profile.repair` keeps an unknown (newer build's) contract key but never advances it.
- `Game.contractsUnlocked(db)` → bool (`profile.dungeons.westfall.clears >= 1`).
- `Game.contractOptions(db)` → list of `{ key, name, need, owned = bool, skill = n, skillCap = n, rarity }`, sorted by rarity then name.
  Every creature that is not an evolved form and not retired (`Progression.contractable`), starter-only creatures included.
  `owned`/`skill` describe the owned creature line (an evolved form counts); `need` is `Progression.contractNeed(key)` (5 for ★3, else 3).
- `Game.setContract(db, key)` → `true` or `false, reason` (`"locked"`, `"unknown"`, `"notContractable"`). Picking the current
  target again keeps its progress; switching starts at 0, and the UI must confirm it.
- `Game.dungeonMedals(db, dungeonKey)` → list of `{ id = "cleared"|"swift"|"restricted", name, desc, gold, earned = bool }` in
  `ns.MedalOrder`. `desc` comes from `Describe.medalDesc(dungeonKey, id)`: "Win the dungeon", "Win in N turns or fewer", or the rule text.
- `Game.trainCost(db, uid)` → `cost, catchUp` (nil at the cap or for an unknown uid). **Use this for the Train button**: the one-argument
  `Progression.trainCost(level)` still works but always returns the normal price. Catch-up: below `Progression.highestLevel(profile) - 2`
  the price is `10 + 5 × level` (`Progression.trainCost(level, highest)`, `Progression.trainCostFor(profile, entry)`). Training keeps the XP
  already earned toward the next level (cleared only on reaching the cap).
- Evolution: `Progression.evolveLevel(key)` (12, `Progression.EVOLVE_LEVEL`, or the cap if lower; nil when the creature does not evolve).
  `canEvolve` still returns the reason code `"notMaxLevel"` for a low level (the UI should word it as "level 12").
  `Describe.evolveNeeds(key)` → "Needs: level 12 + Foe Reaper Core", "600 gold". The evolved form keeps level, XP and skill.
- `rewards` (`db.lastResult`) gains:
  - `contract = { key, progress, need, gained, completed = bool, recruit = <recruit entry>|nil }`, present when a contract advanced
    (victories only). `gained` = 1 for the victory + 1 per new medal; progress past `need` is dropped. On completion the creature joins
    through `Profile.recruit` (new, duplicate skill level, or gold at the skill cap), `profile.contract` becomes nil, and the recruit is
    *not* repeated in `rewards.recruits`.
  - `camp = { xp = n, count = n, levelUps = { {uid, key, from, level} } }`, always present. `xp = floor(rewards.xp × 0.3)` (victory or
    defeat, the same XP the team got); `count` = owned creatures off the run's team (by `run.team` uids) below their cap. Creatures
    recruited by this run join after camp XP.
  - `medals = { {id, name, gold, dungeon} }`, newly earned only (empty on defeat). Medal gold is added to `profile.gold` but **not**
    included in `rewards.gold`.
- Medals are judged in the commit by `Progression.medalsMet(dungeonKey, run)` from `run.team` (the start-of-run snapshot, helper
  included, empty slots absent) and `run.turn`. Content: `ns.Dungeons[key].medals = { cleared = {gold}, swift = {turns, gold},
  restricted = {rule, text, gold} }`, rule ids in `Progression.RESTRICTIONS`: `noFire` (no member with Fire as main or sub attribute),
  `oneFamily`, `noHealers` (no member whose active has a `heal`/`healPct` effect). Swift N: Elwynn 10, Westfall 10, the Deadmines 13
  (`bash scripts/lua.sh tools/sim/sim.lua 40 160 medals`, pooled 25th percentile at the recommended level).
- Contract progress, medals and camp XP are all granted inside `finishRun`, after the `profile.claimed[run.id]` guard.
- `Describe.contractLine(contract)` gives "Murloc Tidehunter: 2 / 3 victories".
- Leader cap: `Skills.LEADER_ATK_CAP = 8` clamps the stacked leader × helper ATK multiplier (`Skills.leaderAtk`; `attack.breakdown.leader`
  is the capped value). Contracts make every creature line ownable by one save, and a few pairs would otherwise stack to ×8.75–×10.
- Save v3 (`Save.MIGRATIONS[3]`): adds `profile.medals = {}` (no retroactive medals or gold: a dungeon cleared before v3 earns Cleared
  on its next win); a run in progress is unchanged.
UI (shell): a Home contract panel (current target and progress, a "Choose contract" picker with owned and skill info, a locked state
explaining "Clear Westfall to unlock contracts"), three medal icons per dungeon card with tooltips, and Results lines for contract progress,
camp XP and new medals. There is also a one-time helper hint when the collection reaches 5 creatures (`profile.tutorial.helperHint`; UI-owned flag).

## Revision 3 contract (supplies, goals, causes)
- `profile.bag = { [supplyKey] = count }`, `profile.loadout = { supplyKey, supplyKey }` (max 2; the UI edits it with Game calls).
  `run.supplies = { {key=, used=false}, ... }` is copied from the loadout at run start and removed from the bag. At the
  end of the run, unused supplies return to the bag inside the guarded commit.
- `ns.Supplies[key] = { name, icon, cost, effects = { <active effect specs> }, desc }` (Content/Items.lua). Effects use the
  active-skill vocabulary (heal pct, buff, moveTime, cleanse, delay).
- `Game.buySupply(db, key, n)` → `true` or `false, reason`. `Game.setLoadout(db, {k1, k2})` → `true` or `false, reason`.
  `Game.useSupply(db, index)` → `true, events` (event `{type="supply", index, key, effects}` plus the same follow-up events as an
  active) or `false, reason`. It costs no turn.
- `rewards.recap.cause = "comboShield"|"absorb"|"bigHit"|"poison"|"attrition"` (defeat only), `rewards.medalsMissed = { {id, name, desc, need, got} }`.
- `Game.nextGoal(db)` → `{ kind = "evolve"|"gold"|"dungeon"|"medal"|"contract"|"none", text, target }` (target: uid or dungeonKey).
- `Game.contractOptions` entries gain `drops = { {dungeon=key, chance=p} }`.
- Enemy statuses: `status.comboShield = {combos, turns}` (already); the UI computes "you have N" from the live combo count.

### Revision 3 as implemented (core details; the lines above are unchanged)
Everything below only adds optional fields and reason codes; nothing above is renamed.
- **Supplies data**: `ns.Supplies[key] = { key, name, icon, cost, effects, desc }` and `ns.SupplyOrder` (display order):
  `minor_healing_potion` (60 g, `healPct 0.3`), `elixir_of_the_mongoose` (90 g, team `buff ×1.5, 2 turns`),
  `swiftness_potion` (50 g, `moveTime +2 s, 2 turns`), `purification_draught` (70 g, `cleanse`), `frost_oil` (80 g, `delay 1`).
  `Describe.supply(key)` → "Minor Healing Potion: Heal 30% of max HP." (same wording as actives).
- **Bag and loadout**: `profile.bag[key]` is a non-negative integer, at most `Profile.BAG_MAX` (99); `profile.loadout` is a list
  of at most `Profile.LOADOUT_MAX` (2) keys, the same key may appear twice. The loadout is a *preference*: it is kept when the bag
  runs out, and `startRun` brings only what the bag holds (in loadout order). `Game.supplies(db)` → list in `ns.SupplyOrder` of
  `{ key, name, icon, cost, desc, count, loadout = n }` (`loadout` = times it is in the loadout) for the shop and picker.
- `Game.buySupply(db, key, n)`: `n` defaults to 1. Reasons: `"unknown"`, `"badCount"` (not a positive integer), `"gold"`, `"full"`
  (would pass `BAG_MAX`). Spends `cost × n` gold.
- `Game.setLoadout(db, list)`: `list` = `{}` (clear), `{k1}` or `{k1, k2}`. Reasons: `"badLoadout"` (not a table), `"tooMany"`,
  `"unknown"`, `"notOwned"` (the bag holds fewer than the number of times a key is listed). A run in progress is unaffected.
- `Game.startRun` copies the loadout into `run.supplies = { {key, used=false} }` and takes them from the bag, only after every
  rejection has passed (a rejected start never touches the bag).
- `Game.useSupply(db, index)`: reasons `"noRun"`, `"badIndex"`, `"used"`, `"unknown"` (a supply this build does not know).
  Returns `true, events` with `{type="supply", index=i, key=, effects={...}, hp=teamHp}` first (effect records exactly as in
  `active` events), then the same follow-ups an active can produce (`enemyStatus`, `intent`, `enemyDefeated`, `floorClear`...).
  The entry stays in `run.supplies` with `used = true`. No turn passes and no cooldown ticks.
- `rewards.supplies = { used = {keys}, returned = {keys} }` (present on every result committed by this build; a v3 result
  still pending in `db.lastResult` after the upgrade has neither `supplies` nor `medalsMissed`, so read both defensively). Unused supplies go back to the bag inside
  `finishRun`, after the `profile.claimed[run.id]` guard, so a second finish (double call, reload, corrupt-run repair) returns nothing.
- `profile.lastSpend` = the value of `profile.nextRunId` when gold was last spent (train, evolve, buySupply); `nextGoal` reads it.
- **Save v4** (`Save.MIGRATIONS[4]`): adds `profile.bag = {}`, `profile.loadout = {}`; a run in progress gains `run.supplies = {}`.
- **Defeat cause** (`rewards.recap.cause`, only when `result == "defeat"`; nil on victory and abandon). Judged from the floor the team
  fell on (per-enemy counters reset at each `floorStart`, because enemy indices repeat). Precedence is the DESIGN order:
  1. `comboShield`: one enemy had hits nullified by its combo shield on 2+ separate turns (an active's strike counts).
  2. `absorb`: at least one hit was absorbed on that floor.
  3. `bigHit`: one enemy action dealt ≥ 40% of max HP (all hits of the action together).
  4. `poison`: poison ticks on that floor added up to ≥ 15% of max HP (narrowed: a single small tick is not the cause).
  5. `attrition`: anything else.
  `rewards.recap.causeInfo` (optional detail for the tip): comboShield `{enemy=name, key=enemyKey, turns=n, combos=need}`,
  absorb `{enemy=name, key=, attr=, turns=n, amount=hpGained}`, bigHit `{enemy=name, key=, text=actionName, amount=, pct=0..1}`,
  poison `{amount=, ticks=n}`, attrition `{}`.
- **Missed medals** (`rewards.medalsMissed`, present for every result this build commits, possibly empty): the dungeon's medals the profile still lacks
  after the commit, in `ns.MedalOrder`, as `{ id, name, desc, need, got, met }`. `met` = whether this run met the medal's own condition
  (a defeat can meet Swift's turn count or Restricted's rule and still miss the medal because only a win earns it).
  - `cleared`: `need`, `got` nil (listed after a defeat or abandon only).
  - `swift`: `need = N` turns, `got = run.turn` (turns played, also on a defeat).
  - `restricted`: `need` = the rule text, `got` = list of the offending members' creature names (empty when the team met the rule).
    Offenders: `noFire` members with Fire as main or sub; `oneFamily` members whose family differs from the leader's (slot 1);
    `noHealers` members whose active heals. `Progression.restrictionOffenders(rule, team)` returns the member list.
- **`Game.nextGoal(db)`** → `{ kind, text, target, ... }`. `target` is only ever a uid (evolve), a dungeonKey (dungeon, medal) or nil.
  Priority: `evolve` (an owned creature can evolve now; `target` = uid, `key` = its creature key) → `gold` (`profile.gold` ≥
  `Game.GOAL_GOLD` (300) and no gold spent in the last `Game.GOAL_RECENT_RUNS` (2) runs; `gold` = amount; text suggests Supplies or
  Training) → `dungeon` (the next locked dungeon: `target` = the unlocked dungeon to clear, `unlocks` = the locked one) → `medal`
  (first unlocked dungeon in order with an unearned medal: `target` = dungeonKey, `medal` = id) → `contract` (contracts unlocked:
  `contract` = the target creature key or nil when none is picked) → `none`. No starter yet → `{kind="none", text=""}`.
- **`Game.contractOptions`** entries gain `drops = { {dungeon=key, chance=p} }` in `ns.DungeonOrder`, empty when the creature never
  drops. `chance` = the best base drop chance in that dungeon *without pity*; for a boss it is the real current value (1 before the
  profile's first clear of that dungeon, `ns.BOSS_REPEAT_DROP` after).
- **`Describe.leaderAffinity(leaderKey)`** → list of display names the leader skill filters on, in effect order, deduplicated:
  plural family names ("Gnolls", "Beasts", "Undead", "Defias") and attribute names ("Fire"). Empty when every effect applies to the
  whole team (or the key is unknown).
- **Elite enemies**: a pool floor may name `elite = enemyKey`, which always spawns first (leftmost) next to `count` pool picks. The
  instance (and so the `floorStart` copy) carries `elite = true`. Westfall floor 4: the Defias Watchman (`defias_watchman`) whose
  first intent is Smoke Bomb (`comboShield` 3 combos, 2 turns, countdown 1, so it is telegraphed for one move before it lands).
  Rhahk'Zor gains a threshold phase below 60% HP: Ogre Wall (`comboShield` 3 combos, 2 turns), announced by the usual
  `enemyStatus{status="threshold"}` + `intent`.
- **Tutorial** (`ns.Dungeons.elwynn.tutorial`, same `board`, `path`, `enemies`, `hints` fields): adds `hpScale`, `atkScale`
  (`scale` remains the fallback for both), `firstCd = { cd per enemy }`, `endure = { turns per enemy }` and `leftHp`/`rightHp`.
  The scripted move's damage differs 3–5× between squads and with skyfall, so `Run.calibrateTutorial` sizes the two enemies' HP
  from an exact dry run of that move at spawn (same board, path and RNG state): the left enemy keeps `leftHp` (1.1) × what the
  scripted move does to it, the right one gets `rightHp` (0.3) × a whole move's damage. Result for every squad and seed: the
  scripted move never clears floor 1; the right-hand Timber Wolf (countdown 2, endures through move 2) always hits on move 2 for
  about 10% of max HP; hints 2 and 3 always show before moves 2 and 3 (`run.tutorial.step`, unchanged mechanism); the floor
  can never end before move 3; eight idle moves leave every squad above 35% HP. How often it ends *on* move 3 depends on play
  (`bash scripts/lua.sh tools/sim/tutorial.lua 200`): 68–86% for a strong bot, about 50% for a middling one, about 25% for a
  weak one; the QA playthrough's planner averages 3.1–3.4 moves on floor 1 and leaves it with about 95% HP.
- Westfall floor 4 is the elite plus one pool pick (was 2–3 pool picks), which keeps the sim's Westfall win rates at the
  recommended level within noise of Revision 2 (100-run comparison in the Revision 3 report).

## UI additions (Revision 3)
- Home: a `Supplies` header button opens the shop modal (bag, buy, two loadout slots). The `Next:` line comes from `Game.nextGoal` and
  is clickable. The Team nav badge (`UI.RefreshNav()`) shows when an evolve is ready.
- Battle: combo-shield and absorb plates on enemy portraits (with a live combo count while dragging). Supply buttons sit at the ends
  of the team HP bar and play their effects through the active-skill presentation path.
- Results: a defeat tip chosen from `recap.cause`/`causeInfo`, medals still to earn (`medalsMissed`), and a supplies line.

## Revision 4 contract (Heroic dungeons)
- `Content/Dungeons.lua`: `dungeon.heroic = { modifier = { key, name, text }, hpMult = 1.6, atkMult = 1.35, rewardMult = 1.5,
  contractGain = 2, bossDrop = 0.5, medal = { gold } }`. The modifier keys are `blightSkyfall` (with `weight`), `scorched` (Heal skyfall × `heal`; Westfall), `restless` (spare, unused: countdowns −1,
  minimum 1) and `fog` (move time −1 s, boss combo shields +1).
- `Game.heroicUnlocked(db, key)` → bool (after that dungeon's Cleared medal). `Game.startRun(db, key, seed, { heroic = true })`
  sets `run.heroic = true`. `run.modifier = { key, name, text }` is copied so the UI can show it.
- `Game.dungeonMedals(db, key)` lists a 4th medal `{ id = "heroic", ... }` when the dungeon has a heroic version.
  `profile.medals[key].heroic`, and `rewards.heroic = true`.
- `Describe.modifier(run or dungeon)` gives a one-line explanation. Heroic runs show the modifier in the battle header and once as a hint
  (`profile.tutorial["heroic_" .. key]`).

### Revision 4 as implemented (core details; the lines above are unchanged)
Everything below only adds optional fields and reason codes; nothing above is renamed.
- **Data** (`Content/Dungeons.lua`, every dungeon): `heroic = { modifier, recommended, hpMult, atkMult, rewardMult = 1.5,
  contractGain = 2, bossDrop = 0.5, medal = { gold } }`. Modifier params: `blightSkyfall { weight = 0.6 }`, `restless { cd = 1 }`,
  `fog { seconds = 1, combos = 1 }`. `recommended` = the Heroic's team level (Elwynn 8, Westfall 12, Deadmines 16).
  **Balance deviation:** at the DESIGN level bands, ×1.6 HP / ×1.35 ATK lose almost no runs and last 6-12 moves, so
  `hpMult`/`atkMult` are per dungeon: Elwynn 4.5 / 3.5, Westfall 4 / 1.35, Deadmines 2.5 / 1.9
  (`bash scripts/lua.sh tools/sim/sim.lua 100 160 heroic`). UI text should come from `Describe.heroic`, never a literal.
  `ns.MedalNames.heroic = "Heroic"`; `ns.MedalOrder` stays the three normal medals.
- **Run**: `run.heroic = true` and `run.modifier` = a deep copy of the dungeon's modifier (params included) on a Heroic run; both
  nil otherwise. `Run.heroicSpec(run)` → the dungeon's `heroic` table or nil. `Run.validate` drops a non-`true` flag and the
  modifier with it, re-copies a lost modifier, and rejects (`"heroic"`, the run is abandoned safely) a Heroic run of a dungeon
  without one. Heroic runs never have a tutorial floor and are never a first clear (`run.firstClear` nil).
- **Stats**: every enemy (pool picks, elites, adds and the boss) spawns with HP ×`hpMult` and ATK ×`atkMult` on top of the floor's
  `scale` (`Run.makeEnemy(key, scale × hpMult, firstClear, scale × atkMult, bossDrop)`), so `floorStart` copies and every intent
  show the scaled numbers. A recruiting boss drops at `bossDrop` (pity still adds).
- **Modifiers** (`Core/Combat.lua`; each reads `Combat.modifier(run)`, nil-safe for hand-built runs and `moveTime(nil)`):
  - `Combat.skyfallWeights(run)` → nil, or the default weights plus `blight = weight`. `submitMove` passes it to
    `Board.resolve(..., { weights })`; nil keeps a normal run's RNG stream identical. Floor boards and rerolls stay clean.
  - `Combat.countdown(run, cd)` → `max(1, cd − modifier.cd)` under `restless`, else `cd`. Applied in `Combat.setNextIntent` (every
    reset) and to a spawn's `firstCd` in `Run.spawnFloor`, once each. Delays from actives and supplies add on top.
  - `fog`: `Combat.moveTime` subtracts `seconds` before the `MIN_MOVE_TIME` clamp; `Combat.makeIntent` adds `combos` to a
    **boss's** `comboShield` intent (preemptive, pattern and threshold alike), and the status copies the intent: Rhahk'Zor's
    Ogre Wall 4, VanCleef's Cloak of Shadows 5. Non-boss shields (the Westfall elite's Smoke Bomb) are unchanged.
- **`Game.heroicUnlocked(db, key)`** → true when the dungeon has `heroic` and `profile.medals[key].cleared == true` (clears alone do
  not count). **`Game.startRun(db, key, seed, opts)`**: `opts.heroic == true` → refused with `"heroicLocked"` (also for a dungeon
  without a Heroic version) after `"runInProgress"`, `"unknownDungeon"` and `"locked"`, before `"noTeam"`; a refusal spends no run
  id and leaves the bag alone. `opts` nil or `heroic = false` is a normal run.
- **Rewards** (`finishRun`, inside the claimed guard): the run's final `xp`/`gold` (victory, defeat share or abandon) ×`rewardMult`,
  floored, once; camp XP follows from `xp`; medal and duplicate gold are not scaled. `rewards.heroic = true` (nil on normal runs),
  `rewards.firstClear = false`, no trophy. A Heroic victory increments `profile.dungeons[key].heroicClears` and lowers `heroicBest`
  (turns) and never touches `clears`/`best` (first clear and the contract unlock read those). Normal medals are judged as on any
  victory (a Heroic win can earn Swift or Restricted), and the Heroic medal is added once: `{ id = "heroic", name = "Heroic", gold,
  dungeon, heroic = true }` with its gold. Contract gain = `contractGain` (2) + new medals.
- **Medals**: `Game.dungeonMedals` appends `{ id = "heroic", name, desc = "Win the Heroic version", gold, earned, heroic = true,
  unlocked = Game.heroicUnlocked(...) }`. `rewards.medalsMissed` lists the Heroic medal (`{id, name, desc, met = false}`) only for a
  Heroic run. `Game.nextGoal` skips the Heroic medal (its order and texts are unchanged).
- **Describe**: `Describe.modifier(x)` → `"<name>: <text>"` for a Heroic run, a Heroic result (`heroic = true, dungeon`), a dungeon
  definition or key; `""` for a normal run or a dungeon without Heroic. `Describe.heroic(dungeon or key)` → `"Enemy HP x4.5 and attack
  x3.5. XP and gold x1.5."`. `Describe.medalDesc(key, "heroic")` → `"Win the Heroic version"`.
- **Save v5** (`Save.MIGRATIONS[5]`): the profile gains only optional fields, written by the first Heroic win
  (`dungeons[key].heroicClears`/`heroicBest`, `medals[key].heroic`; read them as `tonumber(x) or 0` / nil). A v4 run in progress
  stays normal (stray `heroic`/`modifier` are dropped) and finishes with ×1 rewards. `Profile.repair` normalizes `heroicClears` and
  `heroicBest` when present. `profile.tutorial["heroic_" .. key]` is UI-owned and not defaulted (nil = not shown yet).

## UI additions (Revision 4)
- Home cards whose Heroic is open get a Normal/Heroic switch. The Heroic face shows the modifier and the Heroic recommended level,
  Start passes `{ heroic = true }`, and a fourth medal icon appears. Battle shows "Heroic: <modifier>" in the header and a one-time hint
  (`profile.tutorial["heroic_" .. modifier.key]`). Results show a Heroic badge and the ×1.5. The UI applies `bossDrop` and pity itself
  in the Heroic drop tooltip, since `Game.likelyDrops` has no Heroic option.

## Revision 5 contract (Shadowfang Keep)
A fourth dungeon, `shadowfang`, after the Deadmines. Everything below adds content, optional fields, enemy actions and
statuses; there is no new event type and nothing above is renamed.
- `ns.DungeonOrder = { "elwynn", "westfall", "deadmines", "shadowfang" }`. `ns.Dungeons.deadmines.unlock = "shadowfang"`, so a
  Deadmines victory sets `rewards.unlocked = "shadowfang"` the first time. Shadowfang unlocks nothing.
- Three new enemy actions (`ns.EnemyActions[key].action`), each with an honest intent and an `enemyAction` event (see the event log):
  - `convert { from, to }`: every `from` orb on the board becomes `to`. Curse of the Worgen is Heal to Shadow. The intent has
    `from`/`to` and no count. The event carries `changed`, `from`, `to`, so a presenter that plays `changed` with `to` (as the
    Blight path does) already shows it. No RNG is drawn.
  - `phase { turns }`: Shadow Port. Sets `enemy.status.phased = { turns }`. A phased enemy is alive and still counts down and
    acts, but the team cannot hit or select it: `Combat.targetable(e)` is false, `Combat.currentTarget` skips it (the player's
    `run.target` is kept for later), mass attacks, gravity and strikes pass it by, and `Game.setTarget` on it clears the target.
    It ticks at step 4 like the other enemy statuses (`statusTick{what="phased", enemy=i, expired=true}`), so `turns = 1`
    means exactly the team's next move. When every living enemy is phased, that move's attacks emit no `attack` events,
    and `Game.useActive` refuses an active whose effects are all `strike`/`gravity` with the new reason `"noTarget"`
    (`Skills.canUse`), so it is not spent for nothing. An active that also does something else still works.
  - `veil { mult, turns }`: Veil of Shadow. Sets `run.status.veil = { mult, turns }`. Heal-orb healing (`Combat.planHeal`) is
    multiplied by `Combat.healOrbMult(run)` while it lasts. Actives, supplies and leader text are not affected, so every heal
    the UI previews stays true. It ticks at step 4 (`statusTick{what="veil", expired=true}`), so `turns = 2` covers two moves.
- Statuses for the UI: `Describe.enemyStatus(e)` adds "Out of reach: can't be hit (1 turn)"; `Describe.teamStatus(run)` adds
  "Veiled: Heal orbs heal 50% less (2 turns)". `Describe.intent` renders "Curse of the Worgen: every Heal orb turns Shadow",
  "Shadow Port: can't be hit, 1 turn" and "Veil of Shadow: Heal orbs heal 50% less, 2 turns".
- A new leader condition, `multiCombo { attr, n, atk, base?, family/families/forAttr? }`: ATK x when the turn has `n`+ separate
  combos of `attr` (cascades count; one big combo is one). In `Skills.CONDITIONAL`, so `Skills.conditions` lists it.
  `Describe.leader` gives "Worgen ATK x2, x3 at 2+ separate Shadow combos".
- A new family, `worgen` ("Worgen", plural "Worgen").
- A new restricted-medal rule, `noShadow` (no member with Shadow as main or sub attribute; `Progression.RESTRICTIONS` and
  `OFFENDERS`).
- A new Heroic modifier, `bloodmoon { below }`: every enemy of a Heroic run gets an enrage threshold at `below` (0.75) of its max
  HP at spawn (`Combat.applyBloodmoon`, called by `Run.floorEnemies`), unless it already enrages. It fires through the existing
  `enemyStatus{status="enraged"}` path. No RNG.
- Save v6.

### Revision 5 as implemented
- **Floors** (`ns.Dungeons.shadowfang`, recommended 18, Heroic 20): 1 pool (Shadowfang Moonwalker, Bleak Worg, Tormented
  Spirit, 2 picks); 2 elite **Rethilgore** + 1 pick (Moonwalker, Darksoul, Haunted Servitor); 3 boss **Baron Silverlaine** +
  Haunted Servitor; 4 elite **Commander Springvale** + 1 pick (Darksoul, Spirit, Worg); 5 boss **Wolf Master Nandos** + Bleak
  Worg; 6 boss **Archmage Arugal** between two of Arugal's Voidwalkers. Rewards 150/280/550 XP, 55/200/700 gold (floor, boss,
  first clear), trophy `arugal_staff` (first clear; no evolution uses it yet).
- **Mechanics in the fights**:
  - Rethilgore (floor 2) opens with Curse of the Worgen on a countdown of 2, so the curse is shown two moves before it first lands.
    Shadowfang Darksouls repeat it, and Arugal opens with it.
  - Silverlaine opens with Veil of Shadow (countdown 1), and casts it again below half HP (threshold override).
  - Arugal's pattern is Curse, Void Bolt, Shadow Port, Thundershock (x2.6). The port lands at the end of a move. Thundershock is
    then on a countdown of 1, so the move he spends out of reach is the move before his biggest hit: kill a voidwalker, heal or
    shield. Below half HP he casts the curse again (a threshold Shadow Port could land right after the pattern's
    port and keep him out of reach for two moves in a row).
  - Springvale binds one member (Hammer of Justice) and heals 20% (Holy Light). Nandos enrages below half.
- **Recruits** (`ns.Creatures`): Shadowfang Moonwalker (2-star Worgen, Shadow/Nature; Moonlit Prowl: 4 Shadow orbs; Moonlit
  Hunt: Shadow ATK x2 at 2+ Shadow combos), Shadowfang Darksoul (2-star Worgen, Shadow/Holy; Dark Mending: Shadow to Heal,
  the answer to the curse; Twilight Pact: Worgen HP x1.3, RCV x1.5, Heal x1.25), Tormented Spirit (2-star Undead,
  Frost/Shadow; Spectral Wail: delay 1 and cleanse; Chill of the Grave: +1 s, 15% less damage), Wolf Master Nandos (3-star
  Worgen, Nature/Shadow, floor-5 boss drop, 100% on the first clear; Call of the Pack: Worgen ATK x1.5 for 2 turns and 3
  Shadow orbs; Master of the Pack: Worgen HP x1.3, Worgen ATK x2.5, x3.5 at 2+ Shadow combos). All four are contract targets.
  The best obtainable lead/helper pairs stay at or under x8 (`tests/balance_test.lua`; Nandos plus Moonwalker reaches x6).
- **Medals**: Cleared 200 g, Swift 14 turns 350 g (the pooled p25 of `sim.lua ... medals`, which for Shadowfang also pools
  evolved leaders), Restricted `noShadow` 350 g. Heroic: Blood Moon at 0.75, HP x1.25, ATK x1.15, x1.5 rewards, +2 contract,
  medal 700 g. Blood Moon was first set at half HP; a 100-run A/B showed no change in win rate (most enemies fell from above
  half to dead before the enrage counted). At three quarters it costs evolved teams about 5-9 points, so bursting an enemy
  from full to dead in one or two moves matters.
  **Balance deviation:** Shadowfang's normal numbers are tuned against evolved leaders with a helper (every starter can evolve
  once the Deadmines trophy is in hand), so its Heroic adds far less than the other three dungeons' (the Revision 4 floor of
  x1.6 / x1.35 would put evolved teams near 30%). `tests/revision4_test.lua` holds Shadowfang to x1.2 / x1.1.
- **Assets**: every Shadowfang enemy and creature `asset` key is the snake_case form of a verified `ns.AssetIds.creatures`
  entry (camelCase), so `Models.Entry` resolves them without a UI alias. Evidence: `docs/research/assets.md`.
- **Save v6** (`Save.MIGRATIONS[6]`): for every dungeon with `clears >= 1` whose `unlock` target is not open, it opens that
  target (`{ unlocked = true, clears = 0 }`). A save that cleared the Deadmines before this build finds Shadowfang open, with no
  `rewards.unlocked` notice and nothing granted; a save that has not cleared it still has to. A run in progress is untouched.
- **Sim** (`tools/sim/sim.lua`): the bot treats phased enemies as out of play and uses Dark Mending (Shadow to Heal) only when
  it is hurt and has 4+ Shadow orbs. Knobs: `DUNGEON_MULT="shadowfang=hp/atk"` scales a dungeon's enemies and
  `HEROIC_NOMOD="shadowfang"` turns its Heroic modifier off for an A/B. Normal rows for the other dungeons are byte-identical
  to Revision 4.

## UI additions (Revision 5)
- Home's dungeon list (`UI/Screens/Home/List.lua`) shows three cards at a time. It scrolls one card per wheel notch, with a rail and
  "N more" edge tabs, and opens on the newest open dungeon or the run in progress.
- `UI/Screens/Battle/Shadow.lua` presents the Shadowfang mechanics: the curse intent, phased enemies (ghosted, an "Out of reach" plate,
  no target), the Veiled chip and "VEILED -50%" heal numbers, and Blood Moon enrage marks on HP bars.
