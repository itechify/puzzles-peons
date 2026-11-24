local T, ns = ...
local C, U = ns.Combat, ns.Util
local function setup()
  local db = ns.Game.init(nil)
  ns.Game.chooseStarter(db, "kobold"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  ns.Game.startRun(db, "elwynn", 19)
  return db, db.run
end
local function act(r, key, slots)
  local e = r.enemies[1]
  e.override = key
  e.intent = C.makeIntent(r, e, ns.RNG.new(42))
  if slots then e.intent.slots = slots end
  -- Exercise arbitrary durations separately from the short Heroic content tuning.
  if key == "shadow_team" then e.intent.turns = 2 end
  local events = {}
  C.enemyAct(r, 1, ns.RNG.new(7), events)
  return events[1]
end
T.test("delay raises ready and cooling bound actives above maximum; reload preserves it", function()
  local db, r = setup()
  for _, m in ipairs(r.team) do m.cd, m.bound = 0, 2 end
  local ev = act(r, "skill_drain")
  for _, m in ipairs(r.team) do T.eq(m.cd, 2) end
  T.eq(ev.team[1].cd, 2)
  r.team[1].cd = r.team[1].cdMax + 8
  T.ok(ns.Run.validate(r))
  T.eq(ns.Game.init(U.deepCopy(db)).run.team[1].cd, r.team[1].cd)
  C.tickStatuses(r, {})
  T.eq(r.team[2].cd, 1)
end)
T.test("random delay picks unique members using saved RNG", function()
  local _, r = setup()
  ns.EnemyActions.random_delay_test = { action = "skillDelay", name = "Delay", n = 2, amount = 3 }
  r.enemies[1].override = "random_delay_test"
  local a, b = ns.RNG.new(r.rng), ns.RNG.new(r.rng)
  local x, y = C.makeIntent(r, r.enemies[1], a), C.makeIntent(r, r.enemies[1], b)
  T.eq(x, y); T.eq(a.state, b.state); T.eq(#x.slots, 2); T.ok(x.slots[1] ~= x.slots[2])
end)
T.test("swap follows members, helper stays, bind suppresses attacks but keeps leader skill; expires after reload and floor", function()
  local db, r = setup()
  r.team[#r.team].helper = true
  local orig, replacement = r.team[1].uid, r.team[2].uid
  r.team[2].bound, r.team[2].cd = 3, 9
  local ev = act(r, "scramble_leader", {2})
  T.eq(ev.swapSlot, 2); T.eq(r.team[1].uid, replacement); T.eq(r.team[1].cd, 9)
  T.eq(ns.Skills.leaderDefs(r)[1], ns.Leaders[r.team[1].leader])
  for _, attack in ipairs(C.planAttacks(r, C.summarize({{type=r.team[1].attr,count=3}}))) do T.ok(attack.slot ~= 1) end
  db = ns.Game.init(U.deepCopy(db)); r = db.run
  T.eq(r.team[1].uid, replacement)
  r.floor = 2; ns.Run.spawnFloor(r, ns.RNG.new(9), {}, false)
  T.eq(r.team[1].uid, replacement)
  C.tickStatuses(r, {}); T.eq(r.status.leaderSwap.turns, 1)
  C.tickStatuses(r, {}); T.eq(r.team[1].uid, orig); T.eq(r.status.leaderSwap, nil)
end)
T.test("swap recast refreshes without nesting and never chooses helper", function()
  local _, r = setup(); r.team[#r.team].helper = true
  for seed = 1, 20 do
    r.enemies[1].override = "scramble_leader"
    local it = C.makeIntent(r, r.enemies[1], ns.RNG.new(seed))
    T.ok(it.slots[1] > 1 and not r.team[it.slots[1]].helper)
  end
  act(r, "scramble_leader", {2}); local uid = r.team[1].uid
  act(r, "scramble_leader", {3}); T.eq(r.team[1].uid, uid)
  C.tickStatuses(r, {}); C.tickStatuses(r, {}); T.eq(r.status.leaderSwap, nil)
end)
T.test("ATK and RCV down multiply separately, persist over reload and floor, expire", function()
  local db, r = setup()
  local summary = C.summarize({{type=r.team[1].attr,count=3}, {type="heal",count=3}})
  local atk, heal = C.planAttacks(r, summary)[1].raw, C.planHeal(r, summary)
  act(r, "weaken_team"); act(r, "wither_team")
  T.near(C.planAttacks(r, summary)[1].raw, atk * 0.75)
  -- The Kobold squad carries an Enhanced Heal Orbs (#5): heal combos x1.1, before every other factor.
  T.eq(C.planHeal(r, summary), math.floor(r.rcv * ns.Awaken.orbMult(ns.Awaken.totals(r), "heal", 3) * C.comboMult(summary.total) * ns.Skills.healMult(ns.Skills.leaderDefs(r)) * 0.75))
  db = ns.Game.init(U.deepCopy(db)); r = db.run
  r.floor = 2; ns.Run.spawnFloor(r, ns.RNG.new(9), {}, false)
  T.eq(r.status.atkDown.reduce, 0.25); T.eq(r.status.rcvDown.turns, 2)
  C.tickStatuses(r, {}); C.tickStatuses(r, {})
  T.eq(r.status.atkDown, nil); T.eq(r.status.rcvDown, nil)
end)
T.test("attribute changes main only, uses changed matches and same-attribute sub factor; reload, bind, floor and expiry", function()
  local db, r = setup(); local m = r.team[1]; local original = m.attr
  m.sub = "shadow"; m.bound = 1
  act(r, "shadow_team", {1})
  T.eq(m.attr, "shadow"); T.eq(m.sub, "shadow")
  local summary = C.summarize({{type="shadow",count=3}})
  for _, a in ipairs(C.planAttacks(r, summary)) do T.ok(a.slot ~= 1) end
  db = ns.Game.init(U.deepCopy(db)); r = db.run; m = r.team[1]
  r.floor = 2; ns.Run.spawnFloor(r, ns.RNG.new(9), {}, false)
  C.tickStatuses(r, {})
  local plan = C.planAttacks(r, summary)
  T.eq(plan[1].attr, "shadow"); T.near(plan[2].raw, plan[1].raw * 0.1)
  act(r, "shadow_team", {1}); C.tickStatuses(r, {}); C.tickStatuses(r, {})
  T.eq(m.attr, original); T.eq(m.attributeChange, nil)
end)
T.test("repair rejects malformed team effects without migration", function()
  local _, r = setup()
  act(r, "scramble_leader", {2}); local uid = r.team[2].uid
  r.status.leaderSwap.turns = 0
  r.status.atkDown = {reduce=0/0,turns=2}
  r.status.rcvDown = {reduce=2,turns=2}
  r.team[1].attributeChange = "bad"
  T.ok(ns.Run.validate(r)); T.eq(r.team[1].uid, uid)
  T.eq(r.status.leaderSwap,nil); T.eq(r.status.atkDown,nil); T.eq(r.status.rcvDown,nil)
end)
T.test("defeat recap credits the original attacker after swap, keeps lethal cause", function()
  local db, r = setup(); local uid, key = r.team[1].uid, r.team[1].key
  -- Establish slot-1 damage, then move that member. Enemy actions are tracked in event order.
  r.stats = {damage={[1]=100000}, totalDamage=100000}
  r.enemies = {r.enemies[1]}; r.enemies[1].hp = 1000000; r.enemies[1].maxHp = 1000000
  r.enemies[1].endure = nil
  r.enemies[1].override = "scramble_leader"; r.enemies[1].cd = 1
  r.enemies[1].intent = C.makeIntent(r,r.enemies[1],ns.RNG.new(1)); r.enemies[1].intent.slots = {2}
  ns.Game.submitMove(db,{1,2})
  T.eq(r.team[2].uid, uid)
  r.hp = 1; r.enemies[1].cd = 1; r.enemies[1].intent = {action="attack",key="bite",text="Bite",amount=99999,hits=1}
  ns.Game.submitMove(db,{1,2})
  T.eq(db.lastResult.result,"defeat"); T.eq(db.lastResult.recap.mvp.key,key)
  T.eq(db.lastResult.recap.mvp.uid,uid); T.eq(db.lastResult.recap.lastHit.text,"Bite")
end)

for _, key in ipairs({ "skill_drain", "scramble_leader", "weaken_team", "wither_team", "shadow_team" }) do
  T.test(key .. " survives a clearing move and defeat recap", function()
    local db, r = setup()
    act(r, key, {2})
    local before = U.deepCopy(r.team)
    r.enemies = {r.enemies[1]}; r.enemies[1].hp, r.enemies[1].def, r.enemies[1].endure = 1, 0, nil
    -- Existing matches plus a legal swap ensure damage of every attribute, regardless of the team effect.
    r.board = ns.Board.fromRows({"FFFIII", "NNNLLL", "DDDHHH", "FINLDH", "INLDHF"})
    ns.Game.submitMove(db, {25,26})
    T.eq(r.floor, 2)
    if key == "skill_drain" then T.eq(r.team[2].cd, math.max(0, before[2].cd - 1))
    elseif key == "scramble_leader" then T.eq(r.status.leaderSwap.turns, 1)
    elseif key == "shadow_team" then T.eq(r.team[2].attributeChange.turns, 1)
    else T.ok(r.status[key == "weaken_team" and "atkDown" or "rcvDown"]) end
    r.hp = 1
    r.enemies = {r.enemies[1]}; local e = r.enemies[1]
    e.hp, e.maxHp, e.cd, e.endure = 999999, 999999, 1, nil
    e.intent = {action="attack",key="bite",text="Bite",amount=99999,hits=1}
    r.board = ns.Board.fromRows({"FINLDH", "INLDHF", "NLDHFI", "LDHFIN", "DHFINL"})
    ns.Game.submitMove(db, {1,2})
    T.eq(db.lastResult.result, "defeat"); T.eq(db.lastResult.recap.lastHit.text, "Bite")
    T.ok(db.lastResult.recap.cause)
  end)
end

T.test("team penalties multiply with buffs and Veil; absent statuses keep normal formulas", function()
  local _, r = setup()
  local summary = C.summarize({{type=r.team[1].attr,count=3},{type="heal",count=3}})
  r.status.buffs = {{atkMult=2,turns=4}}
  r.status.veil = {mult=0.5,turns=4}
  local atk = C.planAttacks(r,summary)[1].raw
  act(r,"weaken_team"); act(r,"wither_team")
  T.near(C.planAttacks(r,summary)[1].raw, atk * 0.75)
  T.eq(C.planHeal(r,summary), math.floor(r.rcv * ns.Awaken.orbMult(ns.Awaken.totals(r), "heal", 3) * C.comboMult(2) * ns.Skills.healMult(ns.Skills.leaderDefs(r)) * 0.5 * 0.75))
  r.status = nil
  T.ok(#C.planAttacks(r,summary) > 0)
  T.ok(C.planHeal(r,summary) > 0)
end)

T.test("attribute shifts do not change static totals when a simultaneous swap restores", function()
  local _, r = setup()
  ns.Leaders.team_effect_test = {effects={{kind="stat",attr="fire",hp=2,rcv=2}}}
  r.team[1].leader = "team_effect_test"
  local hp, rcv = ns.Run.teamTotals(r.team)
  act(r,"shadow_team")
  act(r,"scramble_leader",{2})
  C.tickStatuses(r,{}); C.tickStatuses(r,{})
  T.eq(r.maxHp,hp); T.eq(r.rcv,rcv)
end)
