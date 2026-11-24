local T, ns = ...
-- Revision 5: Shadowfang Keep. The three curse mechanics (Curse of the Worgen converts orbs, Shadow Port
-- puts an enemy out of reach, Veil of Shadow weakens Heal-orb healing), the multiCombo leader condition,
-- the Blood Moon Heroic modifier, the noShadow medal rule, the dungeon's content, and the v5 -> v6 save
-- migration (Shadowfang opens for a profile that already cleared the Deadmines).
local Game, Board, Util, Save, Combat, Run, RNG, Skills, Describe =
  ns.Game, ns.Board, ns.Util, ns.Save, ns.Combat, ns.Run, ns.RNG, ns.Skills, ns.Describe

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path -- lines up Fire, Frost and Holy

ns.EnemyActions.t_hit = { action = "attack", name = "Hit", mult = 1 }
ns.Leaders.t_none = { name = "None", effects = {} }

local function ofType(events, t)
  local out = {}
  for _, e in ipairs(events) do if e.type == t then out[#out + 1] = e end end
  return out
end

local function member(attr, atk, extra)
  local m = { key = "murloc_tidehunter", attr = attr, atk = atk, hp = 100, rcv = 10, family = "murloc",
    leader = "t_none", cd = 0, cdMax = 3, bound = 0 }
  for k, v in pairs(extra or {}) do m[k] = v end
  return m
end

local function enemy(attr, hp, extra)
  local e = { key = "kobold_vermin", attr = attr, hp = hp, maxHp = hp, atk = 100, def = 0, cd = 2, cdMax = 2,
    step = 1, pattern = { "t_hit" }, status = {}, dead = false }
  for k, v in pairs(extra or {}) do e[k] = v end
  return e
end

local function mkRun(team, enemies)
  local run = { team = team, enemies = enemies, status = { buffs = {} }, hp = 1000, maxHp = 1000, rcv = 100,
    board = Board.fill(Board.new(6, 5), RNG.new(3)), earned = { xp = 0, gold = 0, drops = {}, items = {} } }
  local rng = RNG.new(1)
  for _, e in ipairs(enemies) do
    if not e.intent then e.intent = Combat.makeIntent(run, e, rng) end
  end
  return run
end

local function summary(list)
  local out = {}
  for _, c in ipairs(list) do out[#out + 1] = { type = c[1], count = c[2] } end
  return Combat.summarize(out)
end

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  for _, k in ipairs(ns.DungeonOrder) do
    db.profile.dungeons[k] = db.profile.dungeons[k] or { clears = 0 }
    db.profile.dungeons[k].unlocked = true
  end
  return db
end

-- Makes the next move kill the current floor (one living enemy at 1 HP, a 3-combo board).
local function winFloor(db)
  local run = db.run
  local first = true
  for _, e in ipairs(run.enemies) do
    if not e.dead then
      if first then
        e.hp, e.def, e.status, first = 1, 0, {}, false
        e.recruit, e.endure = nil, nil
      else
        e.dead, e.hp = true, 0
      end
    end
  end
  run.board = Board.fromRows(TUTORIAL_BOARD)
  return Game.submitMove(db, TUTORIAL_PATH)
end

local function winRun(db, dungeon, seed, opts)
  T.openStages(db.profile) -- #64: these wins are the dungeons' main stages
  local run, why = Game.startRun(db, dungeon, seed or 5, opts)
  assert(run, why)
  while db.run do winFloor(db) end
  return db.lastResult
end

-- A 1-swap path that creates no match on the current board.
local function idlePath(board)
  for i = 1, 29 do
    if i % 6 ~= 0 then
      local b = Board.copy(board)
      Board.applyPath(b, { i, i + 1 })
      if #Board.findCombos(b) == 0 then return { i, i + 1 } end
    end
  end
  error("no idle path")
end

local function fixedRun(db, enemies)
  local run = db.run
  run.enemies = enemies
  local rng = RNG.new(9)
  for _, e in ipairs(enemies) do e.intent = Combat.makeIntent(run, e, rng) end
  run.target = nil
end

------------------------------------------------------------------------ Curse of the Worgen (convert)

T.test("curse: the intent names the orbs (no count), and landing turns every Heal orb to Shadow without RNG", function()
  local e = enemy("shadow", 1000, { pattern = { "curse_of_the_worgen" } })
  local run = mkRun({ member("fire", 100) }, { e })
  local it = e.intent
  T.eq(it.action, "convert")
  T.eq(it.from, "heal")
  T.eq(it.to, "shadow")
  T.eq(it.n, nil, "no count in the preview: the board changes before it lands")
  T.eq(Describe.intent(it), "Curse of the Worgen: every Heal orb turns Shadow")
  run.board = Board.fromRows({ "HHFDIF", "IFFDIH", "HIIFFI", "INLFLL", "FFLHNI" })
  local heals = Board.counts(run.board).heal
  local shadows = Board.counts(run.board).shadow or 0
  local rng = RNG.new(77)
  local events = {}
  Combat.enemyAct(run, 1, rng, events)
  T.eq(rng.state, RNG.new(77).state, "no RNG drawn")
  local ev = events[1]
  T.eq(ev.type, "enemyAction")
  T.eq(ev.action, "convert")
  T.eq(ev.from, "heal")
  T.eq(ev.to, "shadow")
  T.eq(#ev.changed, heals)
  T.eq(Board.counts(run.board).heal, nil)
  T.eq(Board.counts(run.board).shadow, shadows + heals)
  for _, i in ipairs(ev.changed) do T.eq(run.board.cells[i], "shadow") end
  -- With no Heal orbs it still resolves (an empty change list).
  e.intent = Combat.makeIntent(run, e, rng)
  events = {}
  Combat.enemyAct(run, 1, rng, events)
  T.eq(events[1].changed, {})
end)

------------------------------------------------------------------------ Shadow Port (phase)

T.test("shadow port: a phased enemy cannot be targeted, selected or hit, by attacks, mass attacks or actives", function()
  local a = enemy("fire", 5000, { pattern = { "shadow_port" } })
  local b = enemy("fire", 5000)
  local run = mkRun({ member("frost", 100), member("frost", 100, { key = "kobold_tunneler" }) }, { a, b })
  T.eq(a.intent.action, "phase")
  T.eq(a.intent.turns, 1)
  T.eq(Describe.intent(a.intent), "Shadow Port: can't be hit, 1 turn")
  local events = {}
  Combat.enemyAct(run, 1, RNG.new(1), events)
  T.eq(events[1].status, { phased = { turns = 1 } })
  T.eq(a.status.phased, { turns = 1 })
  T.eq(Combat.targetable(a), false)
  T.eq(Describe.enemyStatus(a), { "Out of reach: can't be hit (1 turn)" })
  run.target = 1
  T.eq(Combat.currentTarget(run), 2, "the selection skips the phased enemy")
  T.eq(run.target, 1, "and is kept for when it returns")
  -- Single-target and mass attacks.
  events = {}
  Combat.applyAttacks(run, summary({ { "frost", 5 } }), RNG.new(1), events)
  local attacks = ofType(events, "attack")
  T.ok(#attacks > 0)
  for _, ev in ipairs(attacks) do
    for _, t in ipairs(ev.targets) do T.eq(t.enemy, 2, "only the reachable enemy is hit") end
  end
  T.eq(a.hp, 5000)
  -- Actives: gravity and strike pass it by.
  local fx = Skills.applyEffects(run, { { kind = "gravity", pct = 0.5 }, { kind = "strike", atkMult = 1 } }, RNG.new(2),
    run.team[1])
  T.eq(#fx[1].targets, 1)
  T.eq(fx[1].targets[1].enemy, 2)
  T.eq(fx[2].targets[1].enemy, 2)
  T.eq(a.hp, 5000)
  -- When it is the only one left, the turn's attacks find nothing: no attack events, no error.
  b.dead, b.hp = true, 0
  T.eq(Combat.currentTarget(run), nil)
  events = {}
  Combat.applyAttacks(run, summary({ { "frost", 3 }, { "frost", 5 } }), RNG.new(1), events)
  T.eq(#ofType(events, "attack"), 0)
  fx = Skills.applyEffects(run, { { kind = "strike", atkMult = 3 } }, RNG.new(2), run.team[1])
  T.eq(fx[1].targets, {})
  -- A strike-only active is refused while nothing can be hit; one that also does something else is not.
  run.team[1].active, run.team[1].cd = "savage_rend", 0
  T.eq({ Skills.canUse(run, 1) }, { false, "noTarget" })
  run.team[1].active = "rhahkzor_slam" -- strike + delay
  T.eq(Skills.canUse(run, 1), true)
  -- It ticks out at step 4: exactly one move out of reach.
  events = {}
  Combat.tickStatuses(run, events)
  local tick = ofType(events, "statusTick")
  T.eq(tick[#tick], { type = "statusTick", what = "phased", expired = true, enemy = 1 })
  T.eq(Combat.targetable(a), true)
end)

T.test("shadow port in a real turn: the next move cannot touch Arugal, his adds take the hits, he still acts", function()
  local db = newDb("kobold")
  Game.startRun(db, "shadowfang", 3)
  db.run.floor = 6
  local arugal = Run.makeEnemy("archmage_arugal", 1, false)
  local add = Run.makeEnemy("arugal_voidwalker", 1, false)
  arugal.pattern, arugal.step = { "shadow_port", "t_hit" }, 1
  arugal.thresholds = nil
  fixedRun(db, { add, arugal })
  arugal.cd = 1
  add.cd = 9
  Game.setTarget(db, 2)
  T.eq(db.run.target, 2)
  -- Move 1: the port lands at the end of the turn.
  local events = Game.submitMove(db, idlePath(db.run.board))
  local port
  for _, ev in ipairs(ofType(events, "enemyAction")) do if ev.enemy == 2 then port = ev end end
  T.eq(port.action, "phase")
  T.eq(arugal.status.phased, { turns = 1 })
  Game.setTarget(db, 2)
  T.eq(db.run.target, nil, "a phased enemy cannot be selected")
  -- Move 2: a strong move hits only the voidwalker; Arugal's countdown still runs and he acts.
  arugal.cd = 1
  local hpBefore = arugal.hp
  db.run.board = Board.fromRows(TUTORIAL_BOARD)
  events = Game.submitMove(db, TUTORIAL_PATH)
  T.eq(arugal.hp, hpBefore, "no damage while phased")
  for _, ev in ipairs(ofType(events, "attack")) do
    for _, t in ipairs(ev.targets) do T.eq(t.enemy, 1) end
  end
  local ticks = {}
  for _, ev in ipairs(ofType(events, "statusTick")) do if ev.what == "phased" then ticks[#ticks + 1] = ev end end
  T.eq(#ticks, 1)
  T.eq(ticks[1].enemy, 2)
  local acted = false
  for _, ev in ipairs(ofType(events, "enemyAction")) do if ev.enemy == 2 then acted = true end end
  T.ok(acted, "he acts while out of reach")
  T.eq(Combat.targetable(arugal), true, "back in reach for move 3")
end)

------------------------------------------------------------------------ Veil of Shadow (veil)

T.test("veil: Heal-orb healing is cut for two moves; actives, supplies and their previews are not", function()
  local e = enemy("frost", 1000, { pattern = { "veil_of_shadow" } })
  local run = mkRun({ member("fire", 100) }, { e })
  T.eq(e.intent.action, "veil")
  T.eq(e.intent.mult, 0.5)
  T.eq(e.intent.turns, 2)
  T.eq(Describe.intent(e.intent), "Veil of Shadow: Heal orbs heal 50% less, 2 turns")
  local s = summary({ { "heal", 3 } })
  local before = Combat.planHeal(run, s)
  local events = {}
  Combat.enemyAct(run, 1, RNG.new(1), events)
  T.eq(events[1].status, { veil = { mult = 0.5, turns = 2 } })
  T.eq(Combat.healOrbMult(run), 0.5)
  T.eq(Combat.planHeal(run, s), math.floor(before * 0.5))
  T.eq(Describe.teamStatus(run), { "Veiled: Heal orbs heal 50% less (2 turns)" })
  -- Actives and supplies heal their full, previewed amount.
  run.hp = 100
  local fx = Skills.applyEffects(run, { { kind = "heal", rcvMult = 2 } }, RNG.new(1))
  T.eq(fx[1].amount, 200)
  T.eq(Describe.activeEffects("forage", nil, run.rcv), "Heal 200 HP. Cure poison.")
  -- Two moves, then it ticks out.
  events = {}
  Combat.tickStatuses(run, events)
  T.eq(run.status.veil, { mult = 0.5, turns = 1 })
  events = {}
  Combat.tickStatuses(run, events)
  T.eq(run.status.veil, nil)
  local found = false
  for _, ev in ipairs(ofType(events, "statusTick")) do if ev.what == "veil" and ev.expired then found = true end end
  T.ok(found, "statusTick what=veil")
  T.eq(Combat.healOrbMult(run), 1)
  T.eq(Combat.healOrbMult(nil), 1)
end)

------------------------------------------------------------------------ multiCombo leaders

T.test("multiCombo: separate combos of one attribute (cascades count); the worgen leaders", function()
  local function x(leader, memberKey, list)
    local c = ns.Creatures[memberKey]
    local m = { key = memberKey, attr = c.attr, sub = c.sub, family = c.family }
    return Skills.staticMults(ns.Leaders[leader], m) * Skills.condAtkMult(ns.Leaders[leader], m, summary(list))
  end
  -- Master of the Pack: Worgen ATK x2.5, x3.5 at 2+ Shadow combos (tuned up from x2/x3 by the sim)
  T.eq(x("master_of_the_pack", "shadowfang_darksoul", { { "shadow", 5 } }), 2.5, "one big combo is not two")
  T.eq(x("master_of_the_pack", "shadowfang_darksoul", { { "shadow", 3 }, { "shadow", 3 } }), 3.5)
  T.eq(x("master_of_the_pack", "wolf_master_nandos", { { "shadow", 3 }, { "shadow", 3 } }), 3.5, "a Nature worgen too")
  T.eq(x("master_of_the_pack", "tormented_spirit", { { "shadow", 3 }, { "shadow", 3 } }), 1, "not a worgen")
  -- Moonlit Hunt: Shadow ATK x2 at 2+ Shadow combos, for any Shadow creature (main or sub)
  T.eq(x("moonlit_hunt", "forsaken_gravedigger", { { "shadow", 3 } }), 1)
  T.eq(x("moonlit_hunt", "forsaken_gravedigger", { { "shadow", 3 }, { "shadow", 4 } }), 2)
  T.eq(x("moonlit_hunt", "tormented_spirit", { { "shadow", 3 }, { "shadow", 4 } }), 2, "a Shadow sub counts")
  T.eq(x("moonlit_hunt", "murloc_oracle", { { "shadow", 3 }, { "shadow", 4 } }), 1)
  T.eq(Describe.leaderEffects("master_of_the_pack"), "Worgen HP x1.3. Worgen ATK x2.5, x3.5 at 2+ separate Shadow combos.")
  T.eq(Describe.leaderEffects("moonlit_hunt"), "Shadow ATK x2 at 2+ separate Shadow combos.")
  T.eq(Describe.leaderAffinity("master_of_the_pack"), { "Worgen" })
  local conds = Skills.conditions(ns.Leaders.master_of_the_pack, summary({ { "shadow", 3 }, { "shadow", 3 } }))
  T.eq(#conds, 1)
  T.ok(conds[1].met)
end)

T.test("the new recruits: actives, leaders and text", function()
  T.eq(Describe.activeEffects("dark_mending"), "Turn Shadow orbs into Heal.")
  T.eq(Describe.activeEffects("spectral_wail"), "Delay all enemies by 1 turn. Turn Blight and Poison orbs into Heal and cure poison. Unlock every locked orb.")
  T.eq(Describe.activeEffects("moonlit_prowl"), "Create 4 Shadow orbs.")
  T.eq(Describe.activeEffects("call_of_the_pack"), "Worgen ATK x1.5 for 2 turns. Create 3 Shadow orbs.")
  T.eq(Describe.leaderEffects("twilight_pact"), "Worgen HP x1.3, RCV x1.5. Heal x1.25.")
  T.eq(Describe.leaderEffects("chill_of_the_grave"), "+1 s move time. Take 15% less damage.")
  T.eq(Describe.family("worgen"), "Worgen")
  T.eq(Describe.familyPlural("worgen"), "Worgen")
  -- Dark Mending is the answer to the curse: it turns Shadow back into Heal.
  local run = mkRun({ member("fire", 100) }, { enemy("fire", 100) })
  run.board = Board.fromRows({ "DDHFIF", "IFFDIH", "HIIFFI", "INLFLL", "FFLHNI" })
  local shadows = Board.counts(run.board).shadow
  local fx = Skills.applyEffects(run, ns.Actives.dark_mending.effects, RNG.new(1))
  T.eq(#fx[1].changed, shadows)
  T.eq(Board.counts(run.board).shadow, nil)
  T.eq(ns.Creatures.wolf_master_nandos.rarity, 3)
  T.eq(ns.Progression.contractNeed("wolf_master_nandos"), 5)
end)

------------------------------------------------------------------------ Blood Moon (Heroic): enrage below three quarters of max HP

T.test("blood moon: every Heroic Shadowfang enemy enrages below half HP, once; normal runs are untouched", function()
  local db = newDb("peon")
  db.profile.medals.shadowfang = { cleared = true }
  T.eq(Game.heroicUnlocked(db, "shadowfang"), true)
  local run = Game.startRun(db, "shadowfang", 11, { heroic = true })
  T.eq(run.modifier.key, "bloodmoon")
  T.eq(Describe.modifier(run),
    "Blood Moon: Every enemy enrages the first time it drops below three quarters of its HP. Finish what you start.")
  for _, e in ipairs(run.enemies) do
    local n = 0
    local own = ns.Enemies[e.key].thresholds
    local ownEnrage = false
    for _, th in ipairs(own or {}) do if th.enrage then ownEnrage = true end end
    for _, th in ipairs(e.thresholds or {}) do
      if th.enrage then n = n + 1; T.eq(th.below, ownEnrage and th.below or 0.75) end
    end
    T.eq(n, 1, e.key .. " has one enrage threshold")
  end
  -- It fires like any enrage threshold: the next intent is computed with x1.5 ATK.
  local e = run.enemies[1]
  local before = e.intent.amount
  e.hp = math.floor(e.maxHp * 0.7)
  local events = {}
  Combat.checkThresholds(run, events)
  T.eq(events[1], { type = "enemyStatus", enemy = 1, status = "enraged", mult = Combat.ENRAGE_MULT })
  T.ok(e.status.enraged)
  if e.intent.action == "attack" then
    Combat.refreshDirty(run, RNG.new(1), events)
    T.ok(e.intent.amount > before)
  end
  -- Nandos already enrages: he keeps exactly one threshold of that kind.
  local nandos = Run.makeEnemy("wolf_master_nandos", 1, false)
  Combat.applyBloodmoon(run, nandos)
  local n = 0
  for _, th in ipairs(nandos.thresholds) do if th.enrage then n = n + 1 end end
  T.eq(n, 1)
  -- A normal run adds nothing.
  local db2 = newDb("peon")
  local normal = Game.startRun(db2, "shadowfang", 11)
  T.eq(normal.modifier, nil)
  for _, en in ipairs(normal.enemies) do
    T.eq(en.thresholds, ns.Enemies[en.key].thresholds and Util.deepCopy(ns.Enemies[en.key].thresholds) or nil, en.key)
  end
end)

------------------------------------------------------------------------ medals

T.test("noShadow: no member with Shadow as main or sub; offenders are named", function()
  local P = ns.Progression
  local function team(keys)
    local out = {}
    for _, k in ipairs(keys) do
      local c = ns.Creatures[k]
      out[#out + 1] = { key = k, attr = c.attr, sub = c.sub, family = c.family, active = c.active }
    end
    return out
  end
  T.eq(P.RESTRICTIONS.noShadow(team({ "murloc_tidehunter", "kobold_geomancer" })), true)
  T.eq(P.RESTRICTIONS.noShadow(team({ "murloc_tidehunter", "black_whelp" })), false, "a Shadow sub counts")
  local off = P.restrictionOffenders("noShadow", team({ "murloc_tidehunter", "forsaken_gravedigger", "wolf_master_nandos" }))
  T.eq(#off, 2)
  T.eq(off[1].key, "forsaken_gravedigger")
  T.eq(off[2].key, "wolf_master_nandos")
  T.eq(Describe.medalDesc("shadowfang", "restricted"), "No Shadow creatures (main or sub attribute, helper included)")
  T.eq(Describe.medalDesc("shadowfang", "swift"), "Win in 12 turns or fewer")
  -- A Murloc team wins it; the Peon crew (Forsaken Gravedigger) does not.
  local db = newDb("murloc")
  local rw = winRun(db, "shadowfang", 21)
  local ids = {}
  for _, m in ipairs(rw.medals) do ids[m.id] = true end
  T.ok(ids.cleared and ids.restricted, "cleared and restricted")
  local db2 = newDb("peon")
  rw = winRun(db2, "shadowfang", 21)
  ids = {}
  for _, m in ipairs(rw.medals) do ids[m.id] = true end
  T.ok(ids.cleared and not ids.restricted)
  local missed
  for _, m in ipairs(rw.medalsMissed) do if m.id == "restricted" then missed = m end end
  T.eq(missed.got, { "Forsaken Gravedigger" })
end)

------------------------------------------------------------------------ content

T.test("content: Shadowfang Keep is the 4th dungeon, after the Deadmines, with its beats and recruits", function()
  local d = ns.Dungeons.shadowfang
  -- #69: Ragefire Chasm comes before the Deadmines, so Shadowfang is 5th in the list; it still follows the Deadmines.
  T.eq(ns.DungeonOrder[5], "shadowfang")
  T.eq(d.order, 5)
  T.eq(d.recommended, 18)
  T.eq(#d.floors, 6)
  T.eq(ns.Dungeons.deadmines.unlock, "shadowfang")
  T.eq(d.unlock, "wailing_caverns", "#76: Wailing Caverns comes next, then Blackfathom Deeps")
  local bosses, elites = {}, {}
  for f, spec in ipairs(d.floors) do
    if spec.boss then bosses[#bosses + 1] = spec.boss end
    if spec.elite then elites[#elites + 1] = f end
  end
  T.eq(bosses, { "baron_silverlaine", "wolf_master_nandos", "archmage_arugal" })
  T.eq(elites, { 2, 4 })
  T.eq(d.medals.restricted.rule, "noShadow")
  T.eq(d.heroic.modifier.key, "bloodmoon")
  T.eq(ns.Items[d.rewards.trophy].kind, "trophy")
  -- The curse is taught first: Rethilgore (floor 2 elite) opens with it, two moves ahead.
  T.eq(ns.Enemies.rethilgore.pattern[1], "curse_of_the_worgen")
  T.eq(ns.Enemies.rethilgore.cd, 2)
  -- Arugal carries the curse and Shadow Port, and curses again below half HP.
  local ap = {}
  for _, k in ipairs(ns.Enemies.archmage_arugal.pattern) do ap[k] = true end
  T.ok(ap.curse_of_the_worgen and ap.shadow_port)
  T.eq(ns.Enemies.archmage_arugal.thresholds[1].action, "curse_of_the_worgen", "never a second port in a row")
  T.eq(ns.Enemies.baron_silverlaine.pattern[1], "veil_of_shadow")
  -- Each new recruit drops here; Nandos is the floor-5 boss (100% on the first clear).
  local drops = {}
  for _, r in ipairs(Describe.dungeonDrops("shadowfang", nil)) do drops[r.key] = r end
  for _, k in ipairs({ "shadowfang_moonwalker", "shadowfang_darksoul", "tormented_spirit", "wolf_master_nandos" }) do
    T.ok(drops[k], k .. " drops in Shadowfang")
  end
  T.eq(drops.wolf_master_nandos.chance, 1)
  T.ok(drops.wolf_master_nandos.boss)
  -- Every Shadowfang enemy and creature has a verified display (camelCase key in AssetIds, no UI alias needed).
  for _, list in ipairs({ ns.Enemies, ns.Creatures }) do
    for key, def in pairs(list) do
      if ns.Dungeons.shadowfang and (def.asset or ""):find("^[a-z_]+$") then
        local camel = def.asset:gsub("_(%w)", function(ch) return ch:upper() end)
        local wanted = { shadowfang_moonwalker = 1, shadowfang_darksoul = 1, tormented_spirit = 1, bleak_worg = 1,
          haunted_servitor = 1, rethilgore = 1, baron_silverlaine = 1, commander_springvale = 1, wolf_master_nandos = 1,
          archmage_arugal = 1, arugal_voidwalker = 1 }
        if wanted[def.asset] then
          local a = ns.AssetIds.creatures[camel]
          T.ok(a and type(a.display) == "number", key .. " asset " .. camel)
        end
      end
    end
  end
end)

T.test("a full Shadowfang win: first clear pays the trophy and Nandos, and opens the next dungeon", function()
  local db = newDb("kobold")
  db.profile.dungeons.shadowfang = { unlocked = true, clears = 0 }
  db.profile.dungeons.blackfathom, db.profile.dungeons.wailing_caverns = nil, nil
  local rw = winRun(db, "shadowfang", 31)
  T.eq(rw.result, "victory")
  T.eq(rw.firstClear, true)
  T.eq(T.noIdols(rw.items), { "arugal_staff" })
  T.eq(rw.unlocked, "wailing_caverns", "#76: Wailing Caverns comes between Shadowfang and Blackfathom")
  local d = ns.Dungeons.shadowfang
  T.eq(rw.xp, #d.floors * d.rewards.floorXp + d.rewards.bossXp + d.rewards.firstClearXp)
  T.eq(db.profile.dungeons.shadowfang.clears, 1)
end)

------------------------------------------------------------------------ unlock and save v6

T.test("a Deadmines victory unlocks Shadowfang; before that it is locked", function()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  T.eq(ns.Profile.isUnlocked(db.profile, "shadowfang"), false)
  T.eq(select(2, Game.startRun(db, "shadowfang", 1)), "locked")
  db.profile.dungeons.deadmines = { unlocked = true, clears = 0 }
  local rw = winRun(db, "deadmines", 41)
  T.eq(rw.unlocked, "shadowfang")
  T.eq(ns.Profile.isUnlocked(db.profile, "shadowfang"), true)
  local goal = Game.nextGoal(db)
  T.ok(goal.kind ~= "dungeon" or goal.unlocks ~= "shadowfang", "Shadowfang is no longer the locked goal")
end)

T.test("v5 -> v6: Shadowfang opens for a save that cleared the Deadmines, stays locked otherwise; runs untouched", function()
  local function v5(clears)
    local db = Game.init(nil)
    Game.chooseStarter(db, "peon"); T.openStages(db.profile)
    db.profile.tutorial.drag = true
    db.profile.dungeons.westfall = { unlocked = true, clears = 2 }
    db.profile.dungeons.deadmines = { unlocked = true, clears = clears, best = clears > 0 and 14 or nil }
    db.profile.dungeons.shadowfang = nil
    Game.startRun(db, "westfall", 5)
    db.version = 5
    return db
  end
  local cleared = v5(1)
  local saved = Util.deepCopy(cleared)
  local m = Game.init(Util.deepCopy(saved))
  T.eq(m.version, Save.CURRENT)
  T.ok(Save.CURRENT >= 6, "v6 or later (saved teams add v7)")
  T.eq(m.profile.dungeons.shadowfang, { unlocked = true, clears = 0 })
  T.eq(m.run, saved.run, "the run in progress is untouched")
  T.eq(m.profile.gold, saved.profile.gold, "nothing granted")
  local fresh = v5(0)
  m = Game.init(fresh)
  T.eq(m.profile.dungeons.shadowfang, nil)
  T.eq(ns.Profile.isUnlocked(m.profile, "shadowfang"), false)
  -- Migrating twice changes nothing more.
  local again = Save.migrate(Util.deepCopy(m))
  T.eq(again.profile, m.profile)
  -- A garbage dungeons table does not break the migration.
  local junk = Save.migrate({ version = 5, profile = { dungeons = { deadmines = "x" } } })
  T.eq(junk.version, Save.CURRENT)
  T.eq(junk.profile.dungeons.shadowfang, nil)
end)
