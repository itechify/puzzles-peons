local T, ns = ...
-- Shape awakenings (#6): Two-Pronged Attack, Row, L-Shape Heal, Void Piercer; the board callout marks; Awoken Bind.
local Awaken, Combat, Game, Board = ns.Awaken, ns.Combat, ns.Game, ns.Board

ns.Leaders.t_none = ns.Leaders.t_none or { name = "None", effects = {} }

local function member(attr, atk, list, extra)
  local m = { key = "murloc_tidehunter", attr = attr, atk = atk, hp = 100, rcv = 10, family = "murloc",
    leader = "t_none", cd = 0, cdMax = 3, bound = 0, awakenings = list }
  for k, v in pairs(extra or {}) do m[k] = v end
  return m
end

local function mkRun(team, enemies)
  return { team = team, enemies = enemies or {}, status = { buffs = {} }, hp = 1000, maxHp = 1000, rcv = 100, turn = 1 }
end

-- combos: { {type, count, extra fields...} }
local function summary(list)
  local out = {}
  for _, c in ipairs(list) do
    local combo = { type = c[1], count = c[2] }
    for k, v in pairs(c[3] or {}) do combo[k] = v end
    combo.shape = combo.shape or Board.shapeOf(combo)
    out[#out + 1] = combo
  end
  return Combat.summarize(out), out
end

------------------------------------------------------------------------ Two-Pronged Attack

T.test("Two-Pronged Attack: a 4-orb combo of its colour hits apart, single-target, x1.5 per copy", function()
  local s = summary({ { "fire", 4 }, { "fire", 5 }, { "heal", 3 } })
  local combo = Combat.comboMult(3)
  local plain = Combat.planAttacks(mkRun({ member("fire", 100) }), s)
  T.eq(#plain, 1)
  T.eq(plain[1].mass, true, "without it the 5-orb combo makes the whole attack a mass attack")
  local run = mkRun({ member("fire", 100, { "two_pronged" }) })
  local plan = Combat.planAttacks(run, s)
  T.eq(#plan, 2, "the 4-orb combo leaves the main attack")
  T.near(plan[1].raw, 100 * Combat.orbFactor(5) * combo, 1e-9)
  T.eq(plan[1].mass, true)
  T.near(plan[2].raw, 100 * Combat.orbFactor(4) * 1.5 * combo, 1e-9)
  T.eq(plan[2].mass, false, "the Two-Pronged part is single-target")
  T.eq(plan[2].shape, "four")
  T.near(plan[2].breakdown.awaken, 1.5, 1e-9)
  run.team[1].awakenings = { "two_pronged", "two_pronged" }
  T.near(Combat.planAttacks(run, s)[2].raw, 100 * Combat.orbFactor(4) * 2.25 * combo, 1e-9, "two copies: x2.25")
end)

T.test("Two-Pronged Attack: only exactly 4 orbs, only its own creature, never a phantom hit", function()
  local run = mkRun({ member("fire", 100, { "two_pronged" }), member("fire", 100) })
  -- Only 4-orb combos: no main attack at all (no float residue becomes a 1-damage hit).
  local plan = Combat.planAttacks(run, summary({ { "fire", 4 } }))
  T.eq(#plan, 2)
  T.eq(plan[1].shape, "four")
  T.near(plan[1].raw, 100 * Combat.orbFactor(4) * 1.5, 1e-9)
  T.near(plan[2].raw, 100 * Combat.orbFactor(4), 1e-9, "the creature without it is unchanged")
  -- 3 and 5 orbs: nothing to split.
  plan = Combat.planAttacks(run, summary({ { "fire", 3 }, { "fire", 5 } }))
  T.eq(#plan, 2)
  T.near(plan[1].raw, plan[2].raw, 1e-9)
  -- A same-colour sub attack keeps its tenth of the whole main factor.
  local m = member("fire", 100, { "two_pronged" }, { sub = "fire" })
  plan = Combat.planAttacks(mkRun({ m }), summary({ { "fire", 4 }, { "fire", 3 } }))
  T.eq(#plan, 3)
  T.near(plan[3].raw, 100 * (Combat.orbFactor(4) + Combat.orbFactor(3)) * 0.1 * Combat.comboMult(2), 1e-9)
end)

------------------------------------------------------------------------ Row

T.test("Row: each full row of its colour adds 10% per copy to that colour's attacks, team-wide", function()
  local s = summary({ { "fire", 6, { fullRow = true, fullRows = 1 } }, { "frost", 3 } })
  local team = { member("fire", 100), member("frost", 100), member("frost", 100, nil, { sub = "fire" }) }
  local plain = Combat.planAttacks(mkRun(team), s)
  team[2].awakenings = { "row_fire" }
  local plan = Combat.planAttacks(mkRun(team), s)
  T.near(plan[1].raw, plain[1].raw * 1.1, 1e-9, "the Fire attacker gets it from a teammate's copy")
  T.near(plan[2].raw, plain[2].raw, 1e-9, "Frost is unchanged")
  T.near(plan[4].raw, plain[4].raw * 1.1, 1e-9, "a Fire sub attack gets it too")
  -- Two rows, two copies: 1 + 0.1 x 2 x 2.
  local s2 = summary({ { "fire", 12, { fullRow = true, fullRows = 2 } } })
  team[3].awakenings = { "row_fire" }
  local p0 = Combat.planAttacks(mkRun({ member("fire", 100) }), s2)
  local p2 = Combat.planAttacks(mkRun({ member("fire", 100), team[2], team[3] }), s2)
  T.near(p2[1].raw, p0[1].raw * 1.4, 1e-9)
  T.eq(Awaken.rowMult({ row_fire = 1 }, "fire", 0), 1, "no row: x1")
end)

------------------------------------------------------------------------ L-Shape Heal

T.test("L-Shape Heal: an L of Heal orbs heals 25% more per copy and shortens binds by 1", function()
  local s = summary({ { "heal", 5, { L = true } }, { "heal", 3 } })
  local plainAmt = Combat.planHeal(mkRun({ member("fire", 100) }), s)
  local run = mkRun({ member("fire", 100, { "l_heal" }), member("fire", 100, nil, { bound = 3 }) })
  local amt = Combat.planHeal(run, s)
  T.eq(plainAmt, math.floor(100 * (Combat.orbFactor(5) + Combat.orbFactor(3)) * Combat.comboMult(2)))
  T.eq(amt, math.floor(100 * (Combat.orbFactor(5) * 1.25 + Combat.orbFactor(3)) * Combat.comboMult(2)))
  local events = {}
  Combat.applyUnbind(run, s, events)
  T.eq(run.team[2].bound, 2)
  T.eq(events[1].type, "unbind"); T.eq(events[1].turns, 1); T.eq(events[1].slots, { { slot = 2, bound = 2 } })
  -- A 5-orb Heal combo that is not an L: no L bonus, no unbind without Recover Bind.
  local s5 = summary({ { "heal", 5 } })
  local ev2 = {}
  Combat.applyUnbind(run, s5, ev2)
  T.eq(#ev2, 0); T.eq(run.team[2].bound, 2)
end)

------------------------------------------------------------------------ Void Piercer

T.test("Void Piercer: a 3x3 box of its colour carries pierce; the void lets that hit through", function()
  local s = summary({ { "fire", 9, { box = true } } })
  local enemy = { key = "kobold_vermin", hp = 50000, maxHp = 50000, def = 0, attr = "frost",
    status = { damageVoid = { threshold = 100, turns = 2 } } }
  local run = mkRun({ member("fire", 300, { "void_piercer" }), member("fire", 300) }, { enemy })
  local plan = Combat.planAttacks(run, s)
  T.eq(plan[1].pierce, true); T.eq(plan[1].shape, "box")
  T.eq(plan[2].pierce, nil)
  local events = {}
  Combat.applyAttacks(run, s, ns.RNG.new(1), events)
  T.ok(events[1].targets[1].amount > 0 and not events[1].targets[1].voided, "the piercer's hit lands")
  T.eq(events[1].pierce, true)
  T.eq(events[2].targets[1].voided, true, "the other one is voided")
  -- Without a box nothing pierces.
  T.eq(Combat.planAttacks(run, summary({ { "fire", 5 } }))[1].pierce, nil)
end)

------------------------------------------------------------------------ the board callout and the guard

T.test("markShapes marks the combos whose shape pays, and only those", function()
  local run = mkRun({ member("fire", 100, { "two_pronged", "void_piercer" }), member("frost", 100, { "row_holy", "l_heal" }) })
  local _, combos = summary({ { "fire", 4 }, { "frost", 4 }, { "holy", 6, { fullRow = true, fullRows = 1 } },
    { "nature", 6, { fullRow = true, fullRows = 1 } }, { "heal", 5, { L = true } }, { "fire", 9, { box = true } } })
  T.eq(Combat.markShapes(run, combos), 4)
  T.eq({ combos[1].paid, combos[2].paid, combos[3].paid, combos[4].paid, combos[5].paid, combos[6].paid },
    { "four", nil, "row", nil, "L", "box" })
  -- A bound creature's own shapes do not pay; an Awoken Bind turns every one off.
  local _, c2 = summary({ { "fire", 4 } })
  run.team[1].bound = 1
  T.eq(Combat.markShapes(run, c2), 0)
  run.team[1].bound = 0
  run.status.awokenBind = { turns = 1 }
  local _, c3 = summary({ { "fire", 4 }, { "heal", 5, { L = true } } })
  T.eq(Combat.markShapes(run, c3), 0)
end)

T.test("an Awoken Bind turns every shape awakening off", function()
  local s = summary({ { "fire", 4 }, { "fire", 9, { box = true } }, { "fire", 6, { fullRow = true, fullRows = 1 } } })
  local run = mkRun({ member("fire", 100, { "two_pronged", "void_piercer", "row_fire" }) })
  local on = Combat.planAttacks(run, s)
  T.eq(#on, 2)
  run.status.awokenBind = { turns = 2 }
  local off = Combat.planAttacks(run, s)
  local plain = Combat.planAttacks(mkRun({ member("fire", 100) }), s)
  T.eq(#off, 1); T.near(off[1].raw, plain[1].raw, 1e-9); T.eq(off[1].pierce, nil)
  local hs = summary({ { "heal", 5, { L = true } } })
  local lr = mkRun({ member("fire", 100, { "l_heal" }) })
  local withL = Combat.planHeal(lr, hs)
  lr.status.awokenBind = { turns = 1 }
  T.ok(Combat.planHeal(lr, hs) < withL, "L-Shape Heal is off too")
end)

T.test("a real move: Two-Pronged Attack marks the board's combo and makes its own attack event", function()
  local db = Game.init(nil)
  Game.chooseStarter(db, "kobold"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  Game.startRun(db, "elwynn", 31)
  local run = db.run
  for _, e in ipairs(run.enemies) do e.hp, e.maxHp = 100000, 100000 end
  local fire = run.team[1].attr
  run.team[1].awakenings = { "two_pronged" }
  -- Row 1 "FFLFFN": swapping cells 3 and 4 makes "FFFLFN"? Use a board where moving one orb makes exactly 4.
  run.board = Board.fromRows({ "FFFLFN", "DINLDH", "NLDINL", "DINLDI", "LDINLD" })
  local events = Game.submitMove(db, { 5, 4 })
  local board = events[1]
  local paid
  for _, step in ipairs(board.steps) do
    for _, c in ipairs(step.combos) do if c.type == fire and c.count == 4 then paid = c.paid end end
  end
  T.eq(fire, "fire")
  T.eq(paid, "four", "the 4-orb combo is marked for the callout")
  local four
  for _, ev in ipairs(events) do if ev.type == "attack" and ev.shape == "four" then four = ev end end
  T.ok(four and four.slot == 1 and not four.mass, "the Two-Pronged attack event")
end)

T.test("balance guard: a team without the new awakenings plans exactly the old numbers", function()
  local s = summary({ { "fire", 4 }, { "fire", 9, { box = true } }, { "fire", 6, { fullRow = true, fullRows = 1 } },
    { "heal", 5, { L = true } } })
  local run = mkRun({ member("fire", 123, { "enhanced_fire" }) })
  local plan = Combat.planAttacks(run, s)
  T.eq(#plan, 1)
  local f = 0
  for _, n in ipairs({ 4, 9, 6 }) do f = f + Combat.orbFactor(n) * Awaken.orbMult({ enhanced_fire = 1 }, "fire", n) end
  T.eq(plan[1].raw, 123 * f * Combat.comboMult(4))
  T.eq(plan[1].pierce, nil); T.eq(plan[1].shape, nil); T.eq(plan[1].killers, nil)
  local events = {}
  Combat.applyUnbind(run, s, events)
  T.eq(#events, 0, "no unbind event without Recover Bind, L-Shape Heal or an Awoken Bind")
end)

T.test("content: every new awakening is carried by some creature; Heroic Arugal opens with Awoken Bind", function()
  local carried = {}
  for _, c in pairs(ns.Creatures) do
    for _, k in ipairs(c.awakenings or {}) do carried[k] = true end
  end
  for _, k in ipairs({ "two_pronged", "row_fire", "row_frost", "row_nature", "row_holy", "row_shadow", "l_heal",
    "void_piercer", "resist_bind", "resist_blight", "resist_poison", "resist_haste", "recover_bind",
    "killer_beast", "killer_undead", "killer_mechanical", "killer_naga" }) do
    T.ok(carried[k], k .. " is on a creature")
  end
  T.eq(ns.Enemies.archmage_arugal.heroicTeamAction, "arugal_awoken_bind")
  -- A Heroic Shadowfang run reaching Arugal starts his floor with the awakenings off.
  local db = Game.init(nil)
  Game.chooseStarter(db, "kobold"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  db.profile.dungeons.shadowfang = { unlocked = true, clears = 1 }
  T.ok((Game.startRun(db, "shadowfang", 9)))
  local run = db.run
  run.heroic, run.modifier = true, ns.Util.deepCopy(ns.Dungeons.shadowfang.heroic.modifier)
  run.floor = #ns.Dungeons.shadowfang.floors
  local events = {}
  ns.Run.spawnFloor(run, ns.RNG.new(run.rng), events)
  local cast
  for _, ev in ipairs(events) do if ev.type == "enemyAction" and ev.action == "awokenBind" then cast = ev end end
  T.ok(cast and cast.preemptive, "Arugal casts it as he appears")
  T.eq(run.status.awokenBind, { turns = 2 })
  T.eq(Awaken.totals(run).latent_hp, nil)
  T.eq(next(Awaken.totals(run)), nil, "the team's awakenings are off")
end)
