local T, ns = ...
local C, S, R = ns.Combat, ns.Skills, ns.RNG
local function run(st, hp)
  return { turn = 1, hp = 100, maxHp = 100, rcv = 0, status = { buffs = {} }, team = {},
    enemies = { { hp = hp or 800, maxHp = 1000, attr = "fire", atk = 10, def = 0, status = st or {}, pattern = { "pickaxe" }, step = 1, cdMax = 2 } } }
end
T.test("void uses inclusive mitigated per-hit threshold and explicit pierce hook", function()
  local r = run({ damageVoid = { threshold = 100, turns = 2 } })
  T.eq(C.hitEnemy(r, 1, 99, "fire").amount, 99)
  T.ok(C.hitEnemy(r, 1, 100, "fire").voided)
  T.eq(r.enemies[1].hp, 701)
  T.eq(C.hitEnemy(r, 1, 100, "fire", nil, { pierce = true }).amount, 100)
  r.enemies[1].status.shield = { reduce = 0.5, turns = 2 }
  T.eq(C.hitEnemy(r, 1, 150, "fire").amount, 75)
end)
T.test("combo shield precedes void and threshold absorb", function()
  local r = run({ comboShield = { combos = 3, turns = 2 }, damageVoid = { threshold = 100, turns = 2 }, damageAbsorb = { threshold = 50, turns = 2 } })
  local t = C.hitEnemy(r, 1, 100, "fire", { total = 2 })
  T.ok(t.nullified); T.ok(not t.voided); T.eq(r.enemies[1].hp, 800)
  T.ok(C.hitEnemy(r, 1, 100, "fire", { total = 3 }).voided)
end)
T.test("threshold absorb is distinct from attribute absorb; capped healing", function()
  local r = run({ damageAbsorb = { threshold = 100, turns = 2 } }, 950)
  local t = C.hitEnemy(r, 1, 100, "fire")
  T.ok(t.damageAbsorbed and t.absorbed); T.eq(t.amount, 50); T.eq(t.hp, 1000)
  T.eq(C.hitEnemy(r, 1, 99, "fire").amount, 99)
end)
T.test("gravity is fixed damage but respects threshold absorb and resolve", function()
  local r = run({ damageAbsorb = { threshold = 100, turns = 2 } })
  local fx = S.applyEffects(r, { { kind = "gravity", pct = 0.25 } }, R.new(1), {}, {})
  T.ok(fx[1].targets[1].damageAbsorbed); T.eq(r.enemies[1].hp, 1000)
  r.enemies[1].status = { resolve = { threshold = 0.5, turns = 2 } }
  fx = S.applyEffects(r, { { kind = "gravity", pct = 1 } }, R.new(1), {}, {})
  T.ok(fx[1].targets[1].resolved); T.eq(r.enemies[1].hp, 1)
end)
T.test("resolve stops overkill above half; follow-up and exact half can kill", function()
  local r = run({ resolve = { threshold = 0.5, turns = 3 } })
  local t = C.hitEnemy(r, 1, 5000, "fire")
  T.ok(t.resolved); T.ok(not t.killed); T.ok(not t.overkill); T.eq(t.hp, 1)
  t = C.hitEnemy(r, 1, 10, "fire"); T.ok(t.killed); T.ok(not t.resolved)
  r.enemies[1].hp = 500
  t = C.hitEnemy(r, 1, 1000, "fire"); T.ok(t.killed); T.ok(not t.resolved)
end)
T.test("strike respects resolve and gravity can lower HP below its gate", function()
  local r = run({ resolve = { threshold = 0.5, turns = 3 } })
  S.applyEffects(r, { { kind = "gravity", pct = 0.5 } }, R.new(1), {}, {})
  T.eq(r.enemies[1].hp, 400)
  local fx = S.applyEffects(r, { { kind = "strike", atkMult = 10 } }, R.new(1), { atk = 100, attr = "fire" }, {})
  T.ok(fx[1].targets[1].killed)
end)
T.test("new statuses tick and emit expiry events; poison remains team damage", function()
  local r = run({ damageVoid = { threshold = 100, turns = 1 }, damageAbsorb = { threshold = 100, turns = 1 }, resolve = { threshold = 0.5, turns = 1 } })
  r.status.poison = { dmg = 20, turns = 1 }
  local ev = {}; C.tickStatuses(r, ev)
  T.eq(r.hp, 80); T.eq(r.enemies[1].hp, 800); T.eq(r.enemies[1].status, {})
  local expired = {}; for _, e in ipairs(ev) do if e.expired then expired[e.what] = true end end
  T.ok(expired.damageVoid and expired.damageAbsorb and expired.resolve)
end)
T.test("new intents apply honest thresholds and durations", function()
  for _, key in ipairs({ "damage_void", "damage_absorb", "last_stand" }) do
    local r = run(); local e = r.enemies[1]; e.override = key
    e.intent = C.makeIntent(r, e, R.new(1)); local it = ns.Util.deepCopy(e.intent)
    local ev = {}; C.enemyAct(r, 1, R.new(1), ev)
    T.eq(e.status[it.action], { threshold = it.threshold, turns = it.turns })
    T.eq(ev[1].status[it.action], e.status[it.action])
  end
end)
T.test("run repair drops malformed optional rule statuses and keeps valid ones", function()
  local db = ns.Game.init(nil)
  ns.Game.chooseStarter(db, "kobold"); T.openStages(db.profile)
  ns.Game.startRun(db, "elwynn", 12)
  local r = db.run
  r.enemies[1].status.damageVoid = { threshold = "oops", turns = 1 }
  r.enemies[1].status.damageAbsorb = { threshold = 100, turns = -1 }
  r.enemies[1].status.resolve = { threshold = 0.5, turns = 2 }
  T.ok(ns.Run.validate(r))
  T.eq(r.enemies[1].status.damageVoid, nil); T.eq(r.enemies[1].status.damageAbsorb, nil)
  T.eq(r.enemies[1].status.resolve, { threshold = 0.5, turns = 2 })
end)

T.test("Heroic preemptives belong to existing bosses and elites; normal spawns keep their rules", function()
  for _, spec in ipairs({ { "elwynn", 4, "hogger", "resolve" }, { "westfall", 4, "defias_watchman", "damageVoid" }, { "westfall", 5, "foe_reaper_4000", "damageAbsorb" } }) do
    local db = ns.Game.init(nil); ns.Game.chooseStarter(db, "kobold"); T.openStages(db.profile)
    ns.Game.startRun(db, "elwynn", 12)
    local r = db.run; r.dungeon, r.floor, r.heroic = spec[1], spec[2], true
    local events = {}; ns.Run.spawnFloor(r, R.new(12), events, false)
    local found
    for _, e in ipairs(r.enemies) do if e.key == spec[3] then found = e end end
    T.ok(found and found.status[spec[4]])
    r.heroic = nil; ns.Run.spawnFloor(r, R.new(12), {}, false)
    for _, e in ipairs(r.enemies) do T.ok(not e.status[spec[4]]) end
  end
end)
T.test("defeat recap names threshold rules and resolve separately", function()
  for _, cause in ipairs({ "damageVoid", "damageAbsorb", "resolve" }) do
    local db = ns.Game.init(nil); ns.Game.chooseStarter(db, "kobold"); T.openStages(db.profile)
    db.profile.tutorial.drag = true
    ns.Game.startRun(db, "elwynn", 12)
    local r = db.run; local e = r.enemies[1]
    r.team = { r.team[1] }; r.team[1].atk = 1000
    r.enemies = { e }; e.hp, e.maxHp, e.atk, e.endure = 10, 10, 100000, nil
    e.status = { [cause] = { threshold = cause == "resolve" and 0.5 or 1, turns = 9 } }
    e.cd = cause == "damageVoid" and 2 or 1
    e.cdMax, e.pattern, e.step = 1, { "bite" }, 1
    e.intent = C.makeIntent(r, e, R.new(2))
    while db.run do
      db.run.board = ns.Board.fromRows({ "INLDIN", "LDINLD", "NLDINL", "DINLDI", "FFHFNL" })
      ns.Game.submitMove(db, { 28, 27 })
    end
    T.eq(db.lastResult.result, "defeat")
    T.eq(db.lastResult.recap.cause, cause)
  end
end)
