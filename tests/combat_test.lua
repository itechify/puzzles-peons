local T, ns = ...
-- Combat formulas and enemy behaviour on hand-built runs (independent of Content numbers).
local Combat, Board, RNG = ns.Combat, ns.Board, ns.RNG

-- Test-only content (ns is a fresh namespace per test file).
ns.EnemyActions.t_hit = { action = "attack", name = "Hit", mult = 1 }
ns.EnemyActions.t_flurry = { action = "attack", name = "Flurry", mult = 0.5, hits = 3 }
ns.EnemyActions.t_big = { action = "attack", name = "Big", mult = 3, cd = 3 }
ns.EnemyActions.t_blight = { action = "blight", name = "Plague", n = 4 }
ns.EnemyActions.t_poison = { action = "poison", name = "Venom", mult = 0.5, turns = 2 }
ns.EnemyActions.t_bind = { action = "bind", name = "Net", turns = 2 }
ns.EnemyActions.t_shield = { action = "shield", name = "Guard", reduce = 0.5, turns = 1 }
ns.EnemyActions.t_absorb = { action = "absorb", name = "Ward", attr = "fire", turns = 2 }
ns.EnemyActions.t_cshield = { action = "comboShield", name = "Cloak", combos = 3, turns = 1 }
ns.EnemyActions.t_haste = { action = "haste", name = "Rush", seconds = 1.5, turns = 1 }
ns.EnemyActions.t_heal = { action = "heal", name = "Mend", pct = 0.25 }
ns.Leaders.t_none = { name = "None", effects = {} }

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

local function combos(list)
  local out = {}
  for _, c in ipairs(list) do out[#out + 1] = { type = c[1], count = c[2] } end
  return Combat.summarize(out)
end

local function ofType(events, t)
  local out = {}
  for _, e in ipairs(events) do if e.type == t then out[#out + 1] = e end end
  return out
end

T.test("combo multiplier and orb-count bonus", function()
  T.eq(Combat.comboMult(1), 1)
  T.eq(Combat.comboMult(3), 1.5)
  T.eq(Combat.comboMult(5), 2)
  T.eq(Combat.orbFactor(3), 1)
  T.eq(Combat.orbFactor(4), 1.25)
  T.eq(Combat.orbFactor(5), 1.5)
  local s = combos({ { "fire", 3 }, { "fire", 4 }, { "heal", 3 }, { "blight", 3 } })
  T.eq(s.total, 4)
  T.eq(s.distinct, 1, "Heal and Blight are not attributes for rainbow")
  T.eq(s.maxByType.fire, 4)
end)

T.test("attack = ATK x orb factors x combo mult x attribute, minus DEF", function()
  local run = mkRun({ member("fire", 100) }, { enemy("frost", 5000, { def = 25 }) })
  local events = {}
  -- fire 3 + fire 4 = factor 2.25; 3 combos -> x1.5; fire vs frost x2
  Combat.applyAttacks(run, combos({ { "fire", 3 }, { "fire", 4 }, { "heal", 3 } }), RNG.new(1), events)
  local a = ofType(events, "attack")
  T.eq(#a, 1)
  T.eq(a[1].raw, 337)
  T.eq(a[1].targets[1].amount, 650) -- 337.5 x 2 - 25
  T.eq(a[1].targets[1].mult, "strong")
  T.eq(a[1].targets[1].hp, 4350)
  T.eq(run.enemies[1].hp, 4350)

  local weak = mkRun({ member("fire", 100) }, { enemy("nature", 5000) })
  events = {}
  Combat.applyAttacks(weak, combos({ { "fire", 3 } }), RNG.new(1), events)
  T.eq(events[1].targets[1].amount, 50)
  T.eq(events[1].targets[1].mult, "weak")
end)

T.test("DEF never reduces a landed hit below 1", function()
  local run = mkRun({ member("holy", 10) }, { enemy("fire", 500, { def = 999 }) })
  local events = {}
  Combat.applyAttacks(run, combos({ { "holy", 3 } }), RNG.new(1), events)
  T.eq(events[1].targets[1].amount, 1)
end)

T.test("sub attribute deals a third (a tenth when equal to main), as a separate attack", function()
  local run = mkRun({ member("fire", 90, { sub = "frost" }) }, { enemy("holy", 5000) })
  local plan = Combat.planAttacks(run, combos({ { "fire", 3 }, { "frost", 3 } }))
  T.eq(#plan, 2)
  T.near(plan[1].raw, 90 * 1.25)
  T.eq(plan[1].sub, false)
  T.near(plan[2].raw, 90 / 3 * 1.25)
  T.eq(plan[2].attr, "frost")
  T.eq(plan[2].sub, true)

  run.team[1].sub = "fire"
  plan = Combat.planAttacks(run, combos({ { "fire", 3 } }))
  T.eq(#plan, 2)
  T.near(plan[2].raw, 9)
end)

T.test("a 5+ orb combo makes that attribute's whole attack hit every enemy", function()
  local run = mkRun({ member("fire", 100) }, { enemy("frost", 5000), enemy("nature", 5000), enemy("holy", 5000) })
  local events = {}
  Combat.applyAttacks(run, combos({ { "fire", 5 } }), RNG.new(1), events)
  local a = ofType(events, "attack")[1]
  T.eq(a.mass, true)
  T.eq(#a.targets, 3)
  T.eq(a.targets[1].amount, 300) -- 150 x2
  T.eq(a.targets[2].amount, 75)  -- 150 x0.5
  T.eq(a.targets[3].amount, 150)
end)

T.test("overkill is lost and later attackers retarget to the next living enemy", function()
  local run = mkRun({ member("fire", 100), member("fire", 100) }, { enemy("holy", 40), enemy("holy", 1000) })
  local events = {}
  Combat.applyAttacks(run, combos({ { "fire", 3 } }), RNG.new(1), events)
  T.eq(events[1].type, "attack")
  T.eq(events[1].targets[1].enemy, 1)
  T.eq(events[1].targets[1].amount, 40)
  T.eq(events[2].type, "enemyDefeated")
  T.eq(events[2].enemy, 1)
  T.eq(events[3].type, "attack")
  T.eq(events[3].targets[1].enemy, 2)
  T.eq(events[3].targets[1].hp, 900)
  T.ok(run.enemies[1].dead)
end)

T.test("the selected target is attacked first; a dead selection falls back to the leftmost", function()
  local run = mkRun({ member("fire", 100) }, { enemy("holy", 1000), enemy("holy", 1000) })
  run.target = 2
  local events = {}
  Combat.applyAttacks(run, combos({ { "fire", 3 } }), RNG.new(1), events)
  T.eq(events[1].targets[1].enemy, 2)
  run.enemies[2].dead = true
  T.eq(Combat.currentTarget(run), 1)
end)

T.test("heal = RCV x orb factors x combo mult, capped; 4+ heal orbs cure poison", function()
  local run = mkRun({ member("fire", 100) }, { enemy("holy", 1000) })
  run.hp = 100
  run.status.poison = { dmg = 10, turns = 3 }
  local events = {}
  Combat.applyHeal(run, combos({ { "heal", 3 }, { "fire", 3 } }), events)
  T.eq(events[1].amount, 125) -- 100 x 1 x 1.25
  T.eq(events[1].cured, false)
  T.ok(run.status.poison, "3 heal orbs do not cure")
  events = {}
  Combat.applyHeal(run, combos({ { "heal", 4 }, { "heal", 3 }, { "fire", 3 } }), events)
  T.eq(events[1].amount, 337) -- 100 x 2.25 x 1.5
  T.eq(events[1].cured, true)
  T.eq(run.status.poison, nil)
  run.hp = 990
  events = {}
  Combat.applyHeal(run, combos({ { "heal", 3 } }), events)
  T.eq(run.hp, 1000)
  T.eq(events[1].amount, 10)
end)

T.test("countdowns tick, enemies at 0 act left to right, then reset to the next action's countdown", function()
  local e1 = enemy("holy", 1000, { cd = 2, pattern = { "t_hit", "t_big" } })
  local e2 = enemy("holy", 1000, { cd = 1 })
  local e3 = enemy("holy", 1000, { cd = 1 })
  local run = mkRun({ member("fire", 100) }, { e1, e2, e3 })
  local events = {}
  Combat.enemyPhase(run, RNG.new(1), events)
  local seq = {}
  for _, ev in ipairs(events) do seq[#seq + 1] = ev.type .. (ev.enemy or "") end
  T.eq(seq, { "countdown1", "countdown2", "countdown3", "enemyAction2", "intent2", "enemyAction3", "intent3" })
  T.eq(run.hp, 800)
  T.eq(e2.cd, 2)
  -- e1 acts next turn (Hit) and its next action is the 3-turn Big
  events = {}
  Combat.enemyPhase(run, RNG.new(1), events)
  T.eq(e1.intent.key, "t_big")
  T.eq(e1.cd, 3)
  T.eq(e1.intent.amount, 300)
end)

T.test("multi-hit attacks respect the team shield and leader damage reduction", function()
  ns.Leaders.t_dr = { name = "DR", effects = { { kind = "damageReduction", pct = 0.2 } } }
  local e = enemy("holy", 1000, { cd = 1, pattern = { "t_flurry" } })
  local run = mkRun({ member("fire", 100, { leader = "t_dr" }) }, { e })
  run.status.shield = { reduce = 0.5, turns = 1 }
  local events = {}
  Combat.enemyPhase(run, RNG.new(1), events)
  local act = ofType(events, "enemyAction")[1]
  T.eq(act.hits, { 20, 20, 20 }) -- 50 x 0.5 x 0.8
  T.eq(act.hp, 940)
  -- a 1-turn shield applied before the move covers this turn's enemy phase, then expires
  events = {}
  Combat.tickEndOfTurn(run, events)
  T.eq(run.status.shield, nil)
end)

T.test("blight converts N orbs; poison ticks next turn and never kills", function()
  local e = enemy("holy", 1000, { cd = 1, cdMax = 1, pattern = { "t_blight", "t_poison" } })
  local run = mkRun({ member("fire", 100) }, { e })
  local events = {}
  Combat.enemyPhase(run, RNG.new(9), events)
  local act = ofType(events, "enemyAction")[1]
  T.eq(#act.changed, 4)
  T.eq(act.to, "blight")
  T.eq(Board.counts(run.board).blight, 4)
  events = {}
  Combat.enemyPhase(run, RNG.new(9), events) -- poison 50/turn for 2 turns
  T.eq(run.status.poison.dmg, 50)
  run.hp = 30
  events = {}
  Combat.tickStatuses(run, events)
  T.eq(run.hp, 1)
  T.eq(ofType(events, "statusTick")[1].what, "poison")
  Combat.tickStatuses(run, events)
  T.eq(run.status.poison, nil)
end)

T.test("bind: the bound member cannot attack or use its active until it wears off", function()
  local e = enemy("holy", 1000, { cd = 1, pattern = { "t_bind" } })
  local run = mkRun({ member("fire", 100, { active = "tide_call", cd = 0 }), member("fire", 100, { active = "tide_call", cd = 0 }) }, { e })
  local slot = e.intent.slot
  T.ok(slot == 1 or slot == 2, "intent names the slot up front")
  local events = {}
  Combat.enemyPhase(run, RNG.new(1), events)
  T.eq(run.team[slot].bound, 2)
  local plan = Combat.planAttacks(run, combos({ { "fire", 3 } }))
  T.eq(#plan, 1)
  T.ok(plan[1].slot ~= slot)
  T.eq(select(2, ns.Skills.canUse(run, slot)), "bound")
  Combat.tickStatuses(run, {})
  Combat.tickStatuses(run, {})
  T.eq(run.team[slot].bound, 0)
  T.ok(ns.Skills.canUse(run, slot))
end)

T.test("enemy shield halves damage, absorb heals, combo shield nullifies below N combos", function()
  local run = mkRun({ member("fire", 100) }, { enemy("holy", 1000, { status = { shield = { reduce = 0.5, turns = 1 } } }) })
  local events = {}
  Combat.applyAttacks(run, combos({ { "fire", 3 } }), RNG.new(1), events)
  T.eq(events[1].targets[1].amount, 50)

  run = mkRun({ member("fire", 100) }, { enemy("holy", 1000, { hp = 500, status = { absorb = { attr = "fire", turns = 2 } } }) })
  events = {}
  Combat.applyAttacks(run, combos({ { "fire", 3 } }), RNG.new(1), events)
  T.eq(events[1].targets[1].absorbed, true)
  T.eq(run.enemies[1].hp, 600)

  run = mkRun({ member("fire", 100) }, { enemy("holy", 1000, { status = { comboShield = { combos = 3, turns = 1 } } }) })
  events = {}
  Combat.applyAttacks(run, combos({ { "fire", 3 }, { "heal", 3 } }), RNG.new(1), events)
  T.eq(events[1].targets[1].nullified, true)
  T.eq(run.enemies[1].hp, 1000)
  events = {}
  Combat.applyAttacks(run, combos({ { "fire", 3 }, { "heal", 3 }, { "frost", 3 } }), RNG.new(1), events)
  T.eq(events[1].targets[1].amount, 150)
end)

T.test("enemy status actions apply for N player turns and then expire", function()
  local e = enemy("holy", 1000, { cd = 1, cdMax = 1, pattern = { "t_shield", "t_absorb", "t_cshield", "t_haste", "t_heal" } })
  local run = mkRun({ member("fire", 100) }, { e })
  local rng = RNG.new(1)
  Combat.enemyPhase(run, rng, {})
  T.eq(e.status.shield.reduce, 0.5)
  Combat.tickStatuses(run, {})
  T.eq(e.status.shield, nil)
  Combat.enemyPhase(run, rng, {})
  T.eq(e.status.absorb.attr, "fire")
  Combat.enemyPhase(run, rng, {})
  T.eq(e.status.comboShield.combos, 3)
  local before = Combat.moveTime(run, "standard")
  Combat.enemyPhase(run, rng, {})
  T.eq(Combat.moveTime(run, "standard"), before - 1.5)
  e.hp = 500
  local events = {}
  Combat.enemyPhase(run, rng, events)
  T.eq(e.hp, 750)
  T.eq(ofType(events, "enemyAction")[1].amount, 250)
end)

T.test("enrage and threshold overrides never change what lands this turn", function()
  local e = enemy("holy", 1000, { cd = 1, pattern = { "t_hit" },
    thresholds = { { below = 0.5, enrage = true }, { below = 0.3, action = "t_big" } } })
  local run = mkRun({ member("fire", 1000) }, { e })
  T.eq(e.intent.amount, 100)
  local events = {}
  e.hp = 250 -- the player's attack took it below both thresholds
  Combat.checkThresholds(run, events)
  T.eq(#ofType(events, "enemyStatus"), 2)
  Combat.enemyPhase(run, RNG.new(1), events)
  T.eq(ofType(events, "enemyAction")[1].hits, { 100 }, "the shown intent lands unchanged")
  T.eq(e.intent.key, "t_big", "the override is next")
  T.eq(e.intent.amount, 450, "enraged x1.5")
  T.eq(e.cd, 3)
  -- thresholds fire once
  events = {}
  Combat.checkThresholds(run, events)
  T.eq(#events, 0)
  -- the override acts once, then the pattern resumes
  e.cd = 1
  Combat.enemyPhase(run, RNG.new(1), {})
  T.eq(e.intent.key, "t_hit")
end)

T.test("a threshold on an enemy that does not act this turn refreshes its intent before the next move", function()
  local e = enemy("holy", 1000, { cd = 3, pattern = { "t_hit" }, thresholds = { { below = 0.5, enrage = true } } })
  local run = mkRun({ member("fire", 100) }, { e })
  e.hp = 400
  local events = {}
  Combat.checkThresholds(run, events)
  Combat.enemyPhase(run, RNG.new(1), events)
  T.eq(e.cd, 2)
  T.eq(e.intent.amount, 150)
  T.eq(ofType(events, "intent")[1].intent.amount, 150)
end)

T.test("leader conditions: family, attribute, combos, bigMatch, rainbow, move time", function()
  ns.Leaders.t_family = { name = "F", effects = { { kind = "stat", family = "murloc", atk = 2, hp = 1.5 } } }
  ns.Leaders.t_attr = { name = "A", effects = { { kind = "stat", attr = "frost", atk = 3 } } }
  ns.Leaders.t_combos = { name = "C", effects = { { kind = "combos", n = 3, atk = 2, step = 0.5, max = 3 } } }
  ns.Leaders.t_big = { name = "B", effects = { { kind = "bigMatch", n = 5, atk = 2.5 } } }
  ns.Leaders.t_rainbow = { name = "R", effects = { { kind = "rainbow", n = 3, atk = 2.5 } } }
  ns.Leaders.t_time = { name = "T", effects = { { kind = "moveTime", seconds = 1.5 } } }
  local function raw(leader, team, list)
    team[1].leader = leader
    local run = mkRun(team, { enemy("holy", 1000) })
    local plan = Combat.planAttacks(run, combos(list))
    local out = {}
    for _, p in ipairs(plan) do out[#out + 1] = p.raw end
    return out, run
  end
  local out, run = raw("t_family", { member("fire", 100), member("fire", 100, { family = "beast" }) }, { { "fire", 3 } })
  T.eq(out, { 200, 100 })
  T.eq(select(1, ns.Run.teamTotals(run.team)), 250)
  out = raw("t_attr", { member("fire", 100), member("nature", 100, { sub = "frost" }) }, { { "fire", 3 }, { "nature", 3 } })
  T.eq(out, { 125, 375 }, "matches the sub attribute too")
  out = raw("t_combos", { member("fire", 100) }, { { "fire", 3 }, { "heal", 3 } })
  T.eq(out, { 125 }, "below 3 combos")
  out = raw("t_combos", { member("fire", 100) }, { { "fire", 3 }, { "heal", 3 }, { "holy", 3 }, { "shadow", 3 } })
  T.eq(out, { 437.5 }, "4 combos: x(2 + 0.5) x1.75")
  out = raw("t_combos", { member("fire", 100) }, { { "fire", 3 }, { "heal", 3 }, { "holy", 3 }, { "shadow", 3 }, { "frost", 3 }, { "nature", 3 } })
  T.eq(out, { 675 }, "capped at x3, x2.25 combo mult")
  out = raw("t_big", { member("fire", 100) }, { { "fire", 4 } })
  T.eq(out, { 125 })
  out = raw("t_big", { member("fire", 100) }, { { "holy", 5 }, { "fire", 3 } })
  T.eq(out, { 312.5 }, "any 5+ combo counts")
  out = raw("t_rainbow", { member("fire", 100) }, { { "fire", 3 }, { "heal", 3 }, { "blight", 3 } })
  T.eq(out, { 150 }, "blight does not count")
  out = raw("t_rainbow", { member("fire", 100) }, { { "fire", 3 }, { "heal", 3 }, { "holy", 3 } })
  T.eq(out, { 150 }, "Heal does not count")
  out = raw("t_rainbow", { member("fire", 100) }, { { "fire", 3 }, { "frost", 3 }, { "holy", 3 } })
  T.eq(out, { 375 })
  local _, r = raw("t_time", { member("fire", 100) }, { { "fire", 3 } })
  T.eq(Combat.moveTime(r, "standard"), 7.5)
  T.eq(Combat.moveTime(r, "brisk"), 6)
  r.status.haste = { seconds = 9, turns = 1 }
  T.eq(Combat.moveTime(r, "standard"), Combat.MIN_MOVE_TIME)
end)

T.test("defeated enemies roll drops from the run RNG", function()
  local run = mkRun({ member("fire", 1000) }, { enemy("frost", 10, { recruit = "timber_wolf", dropRate = 1 }) })
  local events = {}
  Combat.applyAttacks(run, combos({ { "fire", 3 } }), RNG.new(1), events)
  T.eq(ofType(events, "enemyDefeated")[1].drop, "timber_wolf")
  T.eq(run.earned.drops, { "timber_wolf" })
end)

T.test("dual leader: the helper's leader skill multiplies with the leader's", function()
  ns.Leaders.t_lead = { name = "L", effects = { { kind = "stat", family = "murloc", atk = 2, hp = 1.5 },
    { kind = "damageReduction", pct = 0.2 }, { kind = "moveTime", seconds = 1 } } }
  ns.Leaders.t_help = { name = "H", effects = { { kind = "attrsAll", attrs = { "fire", "holy" }, base = 1.5, atk = 3 },
    { kind = "damageReduction", pct = 0.5 }, { kind = "moveTime", seconds = 0.5 }, { kind = "stat", hp = 2 } } }
  local function team(helperFlag)
    return { member("fire", 100, { leader = "t_lead" }), member("holy", 100, { family = "beast" }),
      member("frost", 100, { leader = "t_help", helper = helperFlag }) }
  end
  local run = mkRun(team(true), { enemy("nature", 1000) })
  local defs = ns.Skills.leaderDefs(run)
  T.eq(#defs, 2)
  T.eq(ns.Skills.helperOf(run.team), run.team[3])
  local plan = Combat.planAttacks(run, combos({ { "fire", 3 } }))
  T.eq(plan[1].raw, 300, "leader x2 x helper base x1.5")
  plan = Combat.planAttacks(run, combos({ { "fire", 3 }, { "holy", 3 } }))
  T.eq({ plan[1].raw, plan[2].raw }, { 100 * 2 * 3 * 1.25, 100 * 3 * 1.25 }, "condition met: x2 x3, x combo mult")
  T.near(ns.Skills.damageReduction(defs), 0.6, 1e-9)
  T.eq(Combat.moveTime(run, "standard"), 7.5)
  -- HP: the leader's murloc x1.5 and the helper's team x2 multiply
  local hp = ns.Run.teamTotals(run.team)
  T.eq(hp, 100 * 1.5 * 2 + 100 * 2 + 100 * 1.5 * 2)
  -- without the helper flag only the leader applies
  local solo = mkRun(team(nil), { enemy("nature", 1000) })
  T.eq(#ns.Skills.leaderDefs(solo), 1)
  T.eq(Combat.planAttacks(solo, combos({ { "fire", 3 }, { "holy", 3 } }))[1].raw, 100 * 2 * 1.25)
  -- the leader itself is never its own helper
  local self = mkRun({ member("fire", 100, { leader = "t_lead", helper = true }) }, { enemy("nature", 1000) })
  T.eq(#ns.Skills.leaderDefs(self), 1)
end)

T.test("conditional leaders: base value, scaling rainbow, attrsAll", function()
  ns.Leaders.t_scale = { name = "S", effects = { { kind = "rainbow", n = 3, atk = 1.5, step = 1, max = 3.5, base = 1.2 } } }
  local run = mkRun({ member("fire", 100, { leader = "t_scale" }) }, { enemy("holy", 100000) })
  local function raw(list) return Combat.planAttacks(run, combos(list))[1].raw / Combat.comboMult(#list) end
  T.near(raw({ { "fire", 3 }, { "heal", 3 }, { "blight", 3 } }), 120, 1e-9)
  T.near(raw({ { "fire", 3 }, { "frost", 3 }, { "nature", 3 } }), 150, 1e-9)
  T.near(raw({ { "fire", 3 }, { "frost", 3 }, { "nature", 3 }, { "holy", 3 } }), 250, 1e-9)
  T.near(raw({ { "fire", 3 }, { "frost", 3 }, { "nature", 3 }, { "holy", 3 }, { "shadow", 3 } }), 350, 1e-9)
  local conds = ns.Skills.conditions(ns.Skills.leaderDefs(run), combos({ { "fire", 3 }, { "frost", 3 }, { "nature", 3 } }))
  T.eq(#conds, 1)
  T.eq(conds[1].met, true)
  T.eq(conds[1].mult, 1.5)
end)

T.test("recruit pity: each miss adds 5% for that creature; a drop resets it", function()
  local function fight(pity, rate, seed)
    local run = mkRun({ member("fire", 1000) }, { enemy("frost", 10, { recruit = "timber_wolf", dropRate = rate }) })
    run.pity = pity
    local events = {}
    Combat.applyAttacks(run, combos({ { "fire", 3 } }), RNG.new(seed), events)
    return run, ofType(events, "enemyDefeated")[1]
  end
  -- RNG.new(12345)'s first roll is about 0.097
  local run, ev = fight({}, 0.0001, 12345)
  T.eq(ev.drop, nil)
  T.eq(run.pity.timber_wolf, 1)
  T.eq(run.misses.timber_wolf, 1)
  T.near(ev.chance, 0.0001, 1e-12)
  run, ev = fight({ timber_wolf = 1 }, 0.0001, 12345)
  T.near(ev.chance, 0.0501, 1e-9)
  T.eq(ev.drop, nil)
  T.eq(run.pity.timber_wolf, 2)
  run, ev = fight({ timber_wolf = 2 }, 0.0001, 12345)
  T.near(ev.chance, 0.1001, 1e-9)
  T.eq(ev.drop, "timber_wolf", "the same roll lands once pity lifts the chance past it")
  run, ev = fight({ timber_wolf = 30 }, 0.15, 12345)
  T.eq(ev.chance, 1, "capped at 100%")
  T.eq(ev.drop, "timber_wolf")
  T.eq(run.pity.timber_wolf, 0)
  T.eq(run.misses.timber_wolf, nil)
  -- the shown chance of living enemies follows pity
  local e = enemy("frost", 10, { recruit = "timber_wolf", dropRate = 0.15 })
  local r2 = mkRun({ member("fire", 1) }, { e })
  r2.pity = { timber_wolf = 2 }
  Combat.refreshChances(r2)
  T.near(e.chance, 0.25, 1e-9)
  T.eq(ns.Describe.dropChance(e), "Recruit Timber Wolf: 25% (+10% pity)")
  T.eq(ns.Describe.dropChance(e, { pity = {} }), "Recruit Timber Wolf: 15%")
end)

T.test("intentDamage matches what the attack deals, shield included; overkill is reported", function()
  local db = ns.Game.init(nil)
  ns.Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  ns.Game.startRun(db, "elwynn", 3)
  local run = db.run
  local it = { action = "attack", amount = 100, hits = 2, text = "Bite" }
  local base = ns.Combat.intentDamage(run, it)
  run.status.shield = { reduce = 0.5, turns = 1 }
  T.ok(ns.Combat.intentDamage(run, it) < base, "shield lowers the expected damage")
  run.status.shield = nil
  local e = run.enemies[1]
  e.hp, e.def, e.status = 10, 0, {}
  local res = ns.Combat.hitEnemy(run, 1, 500, "holy", { total = 1 })
  T.eq(res.amount, 10)
  T.ok(res.overkill and res.overkill > 0, "overkill reported")
  -- the same numbers the enemy phase applies
  run.hp = 100000
  e.intent = { action = "attack", amount = 77, hits = 3, text = "x" }
  e.hp = 50
  local expected = ns.Combat.intentDamage(run, e.intent)
  local before = run.hp
  ns.Combat.enemyAct(run, 1, ns.RNG.new(1), {})
  T.eq(before - run.hp, expected)
end)
