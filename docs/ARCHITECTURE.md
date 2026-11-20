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
      status = { shield = nil|{turns,reduce}, absorb = nil|{attr,turns}, comboShield = nil|{combos,turns}, enraged = bool } },
  },
  status = { shield = nil|{reduce,turns}, poison = nil|{dmg,turns}, haste = nil|{seconds,turns},
             moveBonus = nil|{seconds,turns}, buffs = { {attr|family, atkMult, turns} } },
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

- `{type="runStart", runId=, dungeon=, board=<serialized>, hp=, maxHp=, tutorial=true|nil}`: first event of `startRun`.
- `{type="board", before=<serialized board after the path>, steps=<Board.resolve steps>, after=<serialized final board>, swaps=n}`: the board view animates the matches.
  Each combo in `steps[k].combos[j]` has `.n` = its running combo number (1-based across cascades).
- `{type="comboTotal", combos=n, mult=x}`
- `{type="attack", slot=s, attr=, raw=n, targets={ {enemy=i, amount=n, hp=hpAfter, mult="weak"|"strong"|nil, absorbed=bool, nullified=bool, killed=bool} }, mass=bool, sub=bool, breakdown={combo=x, leader=x, cond=x, buff=x}, leaderFired=true|nil}`. `leader` is every leader/helper multiplier together; `cond` is the board-conditional part; `leaderFired` means a condition was met this turn.
  `raw` = damage before attribute, shields and DEF. For `absorbed` targets `amount` is the HP the enemy *gained*.
- `{type="heal", amount=n, hp=hpAfter, cured=bool}`: only when a Heal combo was matched.
- `{type="enemyDefeated", enemy=i, drop=nil|creatureKey, chance=nil|p}`: `chance` is the drop chance that was rolled,
  recruit pity included (nil when the enemy recruits nothing).
- `{type="enemyStatus", enemy=i, status="enraged", mult=1.5}` · `{type="enemyStatus", enemy=i, status="threshold", action=key}`:
  an HP threshold fired. It changes what the enemy does *next*, never what lands this turn; a refreshed `intent` follows.
- `{type="statusTick", what="poison", amount=n, hp=hpAfter, expired=bool}` (poison never takes the team below 1 HP) ·
  `{type="statusTick", what="shield"|"haste"|"moveBonus"|"buff"|"bind"|"enemyShield"|"absorb"|"comboShield", expired=true, slot=|enemy=|attr=|family=}`
- `{type="cooldowns", cds={ [slot]=cd, ... }}`: active cooldowns after this turn's tick.
- `{type="countdown", enemy=i, cd=n}`
- `{type="enemyAction", enemy=i, action=, key=, text=, preemptive=true|nil, hp=teamHpAfter, ...}` with, by action:
  attack `hits={dmg1, ...}` (after the team shield and leader reduction); blight `changed={cells}, to="blight"`;
  poison/bind/shield/absorb/comboShield/haste `status={<name>={...}}` (bind also `slot=`); heal `amount=, enemyHp=`.
- `{type="intent", enemy=i, intent={...}, cd=n}`: the enemy's new intent and countdown. Intent fields:
  `{key, action, text, icon, amount=, hits=, n=, turns=, slot=, attr=, combos=, reduce=, seconds=, pct=, override=true|nil}`.
  `intent.amount` is per hit and **pre-mitigation** (before the team shield and leader damage reduction).
- `{type="active", slot=s, skill=key, cd=n, hp=teamHp, effects={...}}` with effect records
  `{kind="convert", from=, to=, changed={cells}}`, `{kind="spawn", to=, changed=}`, `{kind="delay", turns=, enemies={ {enemy=i, cd=n} }}`,
  `{kind="shield", reduce=, turns=}`, `{kind="heal", amount=, hp=}`, `{kind="cure", cured=bool}`, `{kind="cleanse", to="heal", changed=, cured=}`,
  `{kind="buff", attr=|family=, atkMult=, turns=}`, `{kind="moveTime", seconds=, turns=}`,
  `{kind="gravity", pct=, targets={ {enemy, amount, hp, killed} }}`, `{kind="strike", attr=, targets={<attack target>}}`,
  `{kind="reroll", board=<serialized>}`. `enemyDefeated` (and possibly `floorClear`...) events follow it.
- `{type="floorClear", floor=n, floors=n, xp=runXpSoFar, gold=runGoldSoFar}` · `{type="floorStart", floor=n, floors=n, enemies=<copy>}`
- `{type="victory", result="victory", rewards=...}` · `{type="defeat", result="defeat"|"abandoned", rewards=...}`. `rewards` (also stored as
  `db.lastResult`) = `{result, runId, dungeon, floor, floors, turns, hp, maxHp, xp, gold, firstClear, levelUps={ {uid,key,from,level} },
  recruits={ {uid,key,duplicate,skill,gold?} }, items={keys}, unlocked=dungeonKey|nil, lostDrops={keys}|nil, corrupt=true|nil}`.
- `{type="levelUp", uid=, key=, level=, from=, cost=?, catchUp=true|nil}` (`cost` when from Training; `catchUp` when the
  Revision 2 catch-up price applied) · `{type="recruit", uid=, key=, duplicate=bool, skill=n, gold=?, cdFrom=?, cdTo=?, starter=true|nil}`:
  a duplicate below its skill cap raises the skill level and carries the active's base cooldown and its new one (`cdFrom`, `cdTo`;
  `Describe.recruit` renders "Skill Lv 2: cd 5->3"). At the cap (`Progression.skillCap`) it becomes `gold` (50 × rarity) instead.
  `rewards.recap = { bestCombo, totalDamage, bestHit, lowestHp, mvp={slot,key,uid,damage}, lastHit={enemy=name, text, key=actionKey, hits=n, amount, floor, boss} }`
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
