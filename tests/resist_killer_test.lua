local T, ns = ...
-- Resists, killers and Recover Bind (#7), and the Awoken Bind enemy action (#17).
local Awaken, Combat, Game, Board, RNG, Run = ns.Awaken, ns.Combat, ns.Game, ns.Board, ns.RNG, ns.Run

ns.Leaders.t_none = ns.Leaders.t_none or { name = "None", effects = {} }

local function member(attr, atk, list, extra)
  local m = { key = "murloc_tidehunter", attr = attr, atk = atk, hp = 100, rcv = 10, family = "murloc",
    leader = "t_none", cd = 0, cdMax = 3, bound = 0, awakenings = list }
  for k, v in pairs(extra or {}) do m[k] = v end
  return m
end

local function enemy(key, extra)
  local e = { key = key, hp = 100000, maxHp = 100000, atk = 100, def = 0, attr = "nature", cd = 1, cdMax = 1, step = 1,
    pattern = { "pickaxe" }, status = {} }
  for k, v in pairs(extra or {}) do e[k] = v end
  return e
end

local function mkRun(team, enemies)
  return { team = team, enemies = enemies or { enemy("timber_wolf") }, status = { buffs = {} }, hp = 1000, maxHp = 1000,
    rcv = 100, turn = 1, board = Board.fromRows({ "FFLFNI", "DINLDH", "NLDINL", "DINLDI", "LDINLD" }) }
end

local function summary(list)
  local out = {}
  for _, c in ipairs(list) do out[#out + 1] = { type = c[1], count = c[2] } end
  return Combat.summarize(out)
end

-- Performs an intent built from an action spec on enemy 1 and returns the event.
local function act(run, spec, rng, extra)
  local it = { action = spec.action, key = "t", text = spec.name or "T" }
  for k, v in pairs(spec) do it[k] = v end
  for k, v in pairs(extra or {}) do it[k] = v end
  run.enemies[1].intent = it
  local events = {}
  Combat.enemyAct(run, 1, rng or RNG.new(7), events)
  return events[#events], events
end

------------------------------------------------------------------------ families and killers

T.test("every enemy has a family; killers name families that enemies have", function()
  local have = {}
  for key, e in pairs(ns.Enemies) do
    T.ok(type(e.family) == "string" and e.family ~= "", key .. " has a family")
    have[e.family] = true
  end
  for _, f in ipairs(ns.KillerFamilies) do T.ok(have[f], "some enemy is a " .. f) end
  for k, a in pairs(ns.Awakenings) do
    if a.kind == "killer" then T.ok(have[a.family], k .. " names a real enemy family") end
  end
end)

T.test("Killer: x3 per copy on its family, on every target of a mass attack, only for its holder", function()
  local s = summary({ { "fire", 5 } })
  local wolf, kobold = enemy("timber_wolf"), enemy("kobold_vermin")
  local run = mkRun({ member("fire", 100, { "killer_beast" }), member("fire", 100) }, { wolf, kobold })
  T.eq(Combat.enemyFamily(wolf), "beast")
  local events = {}
  Combat.applyAttacks(run, s, RNG.new(1), events)
  local a1, a2 = events[1], events[2]
  T.eq(a1.targets[1].killer, true); T.eq(a1.targets[2].killer, nil)
  T.eq(a1.targets[1].amount, a1.targets[2].amount * 3, "x3 on the beast, x1 on the kobold")
  T.eq(a2.targets[1].killer, nil)
  T.eq(a2.targets[1].amount, a2.targets[2].amount, "the holder's teammate is unchanged")
  -- Two copies multiply.
  T.eq(Awaken.killers(run, member("fire", 1, { "killer_beast", "killer_beast" })).beast, 9)
  T.eq(Awaken.killers(run, member("fire", 1, { "enhanced_fire" })), nil)
  -- Under an Awoken Bind a killer awakening is off, a latent killer is not.
  run.status.awokenBind = { turns = 1 }
  T.eq(Awaken.killers(run, member("fire", 1, { "killer_beast" })), nil)
  T.eq(Awaken.killers(run, member("fire", 1, nil, { latents = { "latent_killer_beast" } })).beast, 1.5)
end)

------------------------------------------------------------------------ resists

T.test("resist chances: team-wide copies add up and cap at 100%; Resist Bind counts only on its own creature", function()
  local a, b = member("fire", 1, { "resist_poison", "resist_bind" }), member("fire", 1, { "resist_poison" })
  local run = mkRun({ a, b })
  T.near(Awaken.resistChance(run, "poison"), 0.4, 1e-12)
  T.eq(Awaken.resistChance(run, "blight"), 0)
  T.near(Awaken.resistChance(run, "bind", a), 0.5, 1e-12)
  T.eq(Awaken.resistChance(run, "bind", b), 0)
  for i = 1, 6 do run.team[#run.team + 1] = member("fire", 1, { "resist_poison" }) end
  T.eq(Awaken.resistChance(run, "poison"), 1)
  run.status.awokenBind = { turns = 1 }
  T.eq(Awaken.resistChance(run, "poison"), 0, "an Awoken Bind turns resists off")
  a.latents = { "latent_resist_poison" }
  T.near(Awaken.resistChance(run, "poison"), 0.05, 1e-12, "a latent resist stays on")
end)

T.test("resists: no number is drawn at 0% or 100%; a roll in between uses the run's generator", function()
  local run = mkRun({ member("fire", 1) })
  local rng = RNG.new(42)
  local s0 = rng.state
  T.eq(Combat.resists(run, rng, "poison"), false)
  T.eq(rng.state, s0, "no resist: the stream is untouched")
  run.team[1].awakenings = { "resist_poison", "resist_poison", "resist_poison", "resist_poison", "resist_poison" }
  T.eq(Combat.resists(run, rng, "poison"), true)
  T.eq(rng.state, s0, "a certain resist draws nothing")
  run.team[1].awakenings = { "resist_poison" }
  local got = { Combat.resists(run, rng, "poison") }
  T.ok(rng.state ~= s0, "a 20% chance draws one number")
  local again = RNG.new(42)
  T.eq(got[1], again:chance(0.2), "the same draw the generator gives")
end)

T.test("Resist Poison / Blight / Rush: a resisted action changes nothing and says so", function()
  local spec = { action = "poison", amount = 30, turns = 3 }
  local run = mkRun({ member("fire", 1, { "resist_poison", "resist_poison", "resist_poison", "resist_poison", "resist_poison" }) })
  local ev = act(run, spec)
  T.eq(ev.resisted, true); T.eq(run.status.poison, nil); T.eq(ev.status, nil)
  run.team[1].awakenings = nil
  ev = act(run, spec)
  T.eq(ev.resisted, nil); T.eq(run.status.poison, { dmg = 30, turns = 3 })
  -- Blight: resisted, the board keeps every orb.
  run.team[1].awakenings = { "resist_blight", "resist_blight", "resist_blight", "resist_blight", "resist_blight" }
  local before = Board.serialize(run.board)
  ev = act(run, { action = "blight", n = 3 })
  T.eq(ev.resisted, true); T.eq(#ev.changed, 0); T.eq(Board.serialize(run.board), before)
  -- Rush (haste).
  run.team[1].awakenings = { "resist_haste", "resist_haste", "resist_haste", "resist_haste", "resist_haste" }
  ev = act(run, { action = "haste", seconds = 2, turns = 2 })
  T.eq(ev.resisted, true); T.eq(run.status.haste, nil)
end)

T.test("Resist Bind: each member rolls with its own chance; the event lists who shrugged it off", function()
  local free = member("fire", 1, { "resist_bind", "resist_bind" })
  local run = mkRun({ member("fire", 1), free, member("fire", 1) })
  local ev = act(run, { action = "bind", turns = 3 }, nil, { slot = 2 })
  T.eq(ev.resisted, { 2 }); T.eq(ev.slot, nil); T.eq(ev.status, nil); T.eq(free.bound, 0)
  ev = act(run, { action = "bind", turns = 3 }, nil, { slot = 1, slots = { 1, 2, 3 } })
  T.eq(ev.resisted, { 2 }); T.eq(ev.slot, 1); T.eq(ev.slots, { 1, 3 })
  T.eq(ev.status.binds, { { slot = 1, turns = 3 }, { slot = 3, turns = 3 } })
  T.eq({ run.team[1].bound, run.team[2].bound, run.team[3].bound }, { 3, 0, 3 })
  -- Without resists the event has exactly its old shape.
  local plainRun = mkRun({ member("fire", 1), member("fire", 1) })
  ev = act(plainRun, { action = "bind", turns = 2 }, nil, { slot = 2 })
  T.eq(ev.resisted, nil); T.eq(ev.slot, 2); T.eq(ev.status, { bind = { slot = 2, turns = 2 } })
end)

------------------------------------------------------------------------ Recover Bind

T.test("Recover Bind: a Heal combo of 5+ shortens every bind by 2 per copy; 4 orbs do nothing", function()
  local run = mkRun({ member("fire", 1, { "recover_bind" }), member("fire", 1, nil, { bound = 3 }), member("fire", 1, nil, { bound = 1 }) })
  local events = {}
  Combat.applyUnbind(run, summary({ { "heal", 4 } }), events)
  T.eq(#events, 0); T.eq(run.team[2].bound, 3)
  Combat.applyUnbind(run, summary({ { "heal", 5 } }), events)
  T.eq(events[1].turns, 2)
  T.eq(events[1].slots, { { slot = 2, bound = 1 }, { slot = 3, bound = 0 } })
  T.eq({ run.team[2].bound, run.team[3].bound }, { 1, 0 })
end)

------------------------------------------------------------------------ Awoken Bind (#17)

T.test("Awoken Bind: the intent, the status, the tick and a recast that keeps the longer one", function()
  local spec = ns.EnemyActions.awoken_bind
  T.eq(spec.action, "awokenBind")
  local run = mkRun({ member("fire", 1, { "extend_time" }) })
  local it = Combat.makeIntent(run, enemy("twilight_lord_kelris", { pattern = { "awoken_bind" } }), RNG.new(1))
  T.eq({ it.action, it.turns }, { "awokenBind", 3 })
  T.eq(ns.Describe.intent(it), "Awoken Bind: awakenings off, 3 turns")
  local ev = act(run, spec)
  T.eq(run.status.awokenBind, { turns = 3 }); T.eq(ev.status, { awokenBind = { turns = 3 } })
  T.eq(Combat.moveTime(run, "standard"), 6, "Extend Time is off")
  run.status.awokenBind.turns = 5
  act(run, spec)
  T.eq(run.status.awokenBind.turns, 5, "a recast never shortens it")
  local events = {}
  run.status.awokenBind.turns = 1
  Combat.tickStatuses(run, events)
  T.eq(run.status.awokenBind, nil)
  local tick
  for _, e in ipairs(events) do if e.what == "awokenBind" then tick = e end end
  T.eq(tick and tick.expired, true)
  T.eq(Combat.moveTime(run, "standard"), 6.5, "back on")
end)

T.test("Awoken Bind: a Heal combo of 5+ takes a turn off, with no awakening needed", function()
  local run = mkRun({ member("fire", 1) })
  run.status.awokenBind = { turns = 2 }
  local events = {}
  Combat.applyUnbind(run, summary({ { "heal", 4 } }), events)
  T.eq(#events, 0); T.eq(run.status.awokenBind.turns, 2)
  Combat.applyUnbind(run, summary({ { "heal", 5 } }), events)
  T.eq(events[1].awokenBind, 1); T.eq(run.status.awokenBind.turns, 1)
  Combat.applyUnbind(run, summary({ { "heal", 6 } }), events)
  T.eq(events[2].awokenBind, 0); T.eq(run.status.awokenBind, nil)
end)

T.test("Awoken Bind: a whole move turns the awakenings off for exactly its turns, then they return", function()
  local db = Game.init(nil)
  Game.chooseStarter(db, "kobold"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  Game.startRun(db, "elwynn", 31)
  local run = db.run
  for _, e in ipairs(run.enemies) do e.hp, e.maxHp, e.cd = 100000, 100000, 9 end
  for _, m in ipairs(run.team) do m.awakenings = { "enhanced_fire", "enhanced_fire" } end
  run.status.awokenBind = { turns = 1 }
  run.board = Board.fromRows({ "FFLFNI", "DINLDH", "NLDINL", "DINLDI", "LDINLD" })
  local events = Game.submitMove(db, { 4, 3 })
  local a
  for _, ev in ipairs(events) do if ev.type == "attack" and not a then a = ev end end
  T.eq(a.breakdown.awaken, nil, "off during the bound move")
  T.eq(db.run.status.awokenBind, nil, "it ticked out")
  -- Continue clears it as a debuff.
  db.run.status.awokenBind = { turns = 2 }
  db.run.hp, db.run.downed = 0, true
  ns.Economy.grant(db, "gift", "test", 5, 1000)
  T.eq((Game.continueRun(db, 1000)), true)
  T.eq(db.run.status.awokenBind, nil, "a continue clears it")
end)

T.test("Run.validate repairs a malformed Awoken Bind and member latents without dropping the run", function()
  local db = Game.init(nil)
  Game.chooseStarter(db, "peon"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  Game.startRun(db, "elwynn", 5)
  local run = db.run
  run.status.awokenBind = { turns = "x" }
  run.team[1].latents = { "latent_hp", 4, "from_a_newer_build" }
  run.latentRng = -3
  T.eq(Run.validate(run), true)
  T.eq(run.status.awokenBind, nil)
  T.eq(run.team[1].latents, { "latent_hp", "from_a_newer_build" })
  T.eq(run.latentRng, nil)
  run.status.awokenBind = { turns = 2.7 }
  T.eq(Run.validate(run), true)
  T.eq(run.status.awokenBind, { turns = 2 })
end)
