local T, ns = ...
-- The battle's pacing rules (#58 turn count, #59 walk between floors): UI/Screens/Battle/PaceRules.lua is pure, so it is
-- loaded here beside the core and fed real attack events from Combat.applyAttacks.
local root = (arg and arg[0] or ""):gsub("[/\\]?tests[/\\]run%.lua$", "")
if root == "" then root = "." end
local chunk = assert(loadfile(root .. "/PuzzlesPeons/UI/Screens/Battle/PaceRules.lua"))
chunk("PuzzlesPeons", ns)
local Pace = ns.BattleUI.Pace
local C = ns.Combat

ns.Leaders.t_pace_lead = { name = "Lead", effects = { { kind = "stat", attr = "fire", atk = 3 } } }
ns.Leaders.t_pace_help = { name = "Help", effects = { { kind = "combos", n = 3, atk = 2 } } }
ns.Leaders.t_pace_none = { name = "None", effects = {} }
ns.Leaders.t_pace_big = { name = "Big", effects = { { kind = "stat", atk = 4 } } }
ns.Leaders.t_pace_follow = { name = "Follow", effects = { { kind = "followUp", n = 2, amount = 150 } } }

local function member(attr, atk, leader, extra)
  local m = { key = "murloc_tidehunter", attr = attr, atk = atk, hp = 100, rcv = 10, family = "murloc", leader = leader,
    cd = 0, cdMax = 3, bound = 0 }
  for k, v in pairs(extra or {}) do m[k] = v end
  return m
end

local function run(team)
  return { hp = 80, maxHp = 100, rcv = 10, turn = 3, status = {}, team = team,
    enemies = { { key = "kobold_vermin", hp = 1e9, maxHp = 1e9, attr = "holy", def = 0, status = {}, cd = 99 } } }
end

local function attackEvents(r, combos)
  local ev = {}
  C.applyAttacks(r, C.summarize(combos), ns.RNG.new(1), ev)
  return ev
end

local FIVE = { { type = "fire", count = 3 }, { type = "fire", count = 4 }, { type = "frost", count = 3 },
  { type = "nature", count = 3 }, { type = "heal", count = 3 } }

local function team6()
  return { member("fire", 100, "t_pace_lead"), member("frost", 80, "t_pace_none"), member("nature", 90, "t_pace_none"),
    member("fire", 70, "t_pace_none"), member("holy", 60, "t_pace_none"), member("frost", 50, "t_pace_help", { helper = true }) }
end

T.test("card stages: base x combo x leader = total, every number from the events", function()
  local ev = attackEvents(run(team6()), FIVE)
  local st = Pace.slotStages(ev)
  local mult = C.comboMult(#FIVE)
  for _, e in ipairs(ev) do
    local s = st[e.slot]
    T.near(s.total, e.raw)   -- one attack per slot here
    T.near(s.combo, e.raw / e.breakdown.leader)
    T.near(s.base, e.raw / (e.breakdown.leader * mult))
    T.near(s.leader, e.breakdown.leader)
  end
  T.eq(st[5], nil, "a Holy member with no Holy combo has no number")
end)

T.test("a follow-up hit counts at x1 and never sets the slot's leader multiplier", function()
  local r = run({ member("fire", 100, "t_pace_follow") })
  local ev = attackEvents(r, { { type = "fire", count = 3 }, { type = "heal", count = 3 } })
  local st = Pace.slotStages(ev)
  local main, follow = ev[1], ev[2]
  T.eq(follow.followUp, true)
  T.near(st[1].total, main.raw + follow.raw)
  T.near(st[1].base, main.raw / C.comboMult(2) + follow.raw)
  T.near(st[1].leader, 1)
end)

T.test("the live shares (baseOf) add up to the base stage", function()
  local ev = attackEvents(run(team6()), FIVE)
  local st = Pace.slotStages(ev)
  local sum = {}
  for _, e in ipairs(ev) do sum[e.slot] = (sum[e.slot] or 0) + Pace.baseOf(e) end
  for slot, v in pairs(sum) do T.near(v, st[slot].base) end
end)

T.test("stamps: the leader and the helper apart, on their own cards, matching the events", function()
  local team = team6()
  local ev = attackEvents(run(team), FIVE)
  local stamps = Pace.stamps(team, FIVE, 0, 0.8, Pace.slotStages(ev))
  T.eq(#stamps, 2)
  T.eq(stamps[1].slot, 1); T.eq(stamps[1].label, "Leader"); T.near(stamps[1].mult, 3)
  T.eq(stamps[2].slot, 6, "the helper is found by its flag, not by slot 5"); T.eq(stamps[2].label, "Helper")
  T.near(stamps[2].mult, 2)
end)

T.test("stamps: no condition met and no static boost means no stamp; banked combos count toward a combos skill", function()
  local team = team6()
  team[1].leader = "t_pace_none"
  local two = { { type = "fire", count = 3 }, { type = "frost", count = 3 } }
  local ev = attackEvents(run(team), two)
  T.eq(#Pace.stamps(team, two, 0, 0.8, Pace.slotStages(ev)), 0)
  -- With 1 banked combo the core counted 3 combos: the helper's x2 fired.
  local r = run(team)
  local s = C.summarize(two)
  s.total = s.total + 1
  local ev2 = {}
  C.applyAttacks(r, s, ns.RNG.new(1), ev2)
  local stamps = Pace.stamps(team, two, 1, 0.8, Pace.slotStages(ev2))
  T.eq(#stamps, 1); T.eq(stamps[1].label, "Helper"); T.near(stamps[1].mult, 2)
end)

T.test("stamps: when the split does not match the events (the x8 cap), one combined stamp on the leader", function()
  local team = team6()
  team[1].leader = "t_pace_big"
  team[6].leader = "t_pace_lead"
  -- x4 everyone and x3 Fire: Fire members reach x12, capped at x8, so the split cannot be shown.
  local ev = attackEvents(run(team), FIVE)
  local st = Pace.slotStages(ev)
  T.near(st[1].leader, 8)
  local stamps = Pace.stamps(team, FIVE, 0, 0.8, st)
  T.eq(#stamps, 1); T.eq(stamps[1].slot, 1); T.eq(stamps[1].label, "Leader"); T.near(stamps[1].mult, 8)
end)

T.test("combo labels grow and heat up, capped from the 10th", function()
  local s1, _, g1, b1 = Pace.comboStyle(1)
  local s5, _, g5 = Pace.comboStyle(5)
  local s10, _, g10, b10 = Pace.comboStyle(10)
  local s20 = Pace.comboStyle(20)
  T.eq(s1, 22); T.eq(s10, 36); T.eq(s20, 36)
  T.ok(s5 > s1 and s10 > s5)
  T.ok(g1 > g5 and g5 > g10 and b10 < b1, "hotter (less green and blue) as the count climbs")
  T.eq(Pace.bigTurn(6), false); T.eq(Pace.bigTurn(7), true)
end)

T.test("boss floors are every floor whose spec names a boss, mid-dungeon bosses included", function()
  local set = Pace.bossFloors(ns.Dungeons.deadmines)
  T.eq(set, { [3] = true, [5] = true, [6] = true })
  T.eq(Pace.bossFloors(ns.Dungeons.elwynn)[#ns.Dungeons.elwynn.floors], true)
  -- The Proving Grounds has elites, not bosses (Content/Dungeons.lua): no red pip, no alert.
  T.eq(Pace.bossFloors(ns.Dungeons.proving_grounds), {})
  for _, key in ipairs({ "westfall", "shadowfang", "blackfathom", "gnomeregan" }) do
    local d = ns.Dungeons[key]
    T.eq(Pace.bossFloors(d)[#d.floors], true, key .. "'s last floor is a boss floor")
  end
  T.eq(Pace.bossFloors(nil), {})
end)

T.test("walk and alert times follow the animation setting; minimal keeps a brief flash", function()
  local full, reduced, minimal = Pace.walkTimes(1, "full", true), Pace.walkTimes(0.6, "reduced", true), Pace.walkTimes(0.15, "minimal", true)
  T.near(full.walk, 1.5); T.near(full.alert, 2.6)
  T.near(reduced.walk, 0.9); T.near(reduced.alert, 1.56)
  T.eq(minimal.minimal, true); T.ok(minimal.alert > 0 and minimal.alert <= 0.5)
  T.eq(Pace.walkTimes(1, "full", false).alert, 0)
end)

T.test("layer offsets stay in (-width, 0] and the floor layer moves one stage width per walk", function()
  for _, w in ipairs({ 256, 400, 512 }) do
    for p = 0, 1, 0.05 do
      local x = Pace.layerOffset(1, p, w)
      T.ok(x <= 0 and x > -w, "offset " .. x .. " at " .. p)
    end
  end
  T.near(Pace.layerOffset(1, 1, 512), -Pace.WALK_DISTANCE)
  T.near(Pace.layerOffset(0.25, 1, 512), -Pace.WALK_DISTANCE * 0.25)
  T.near(Pace.layerOffset(1, 0, 512), 0)
  T.ok(math.abs(Pace.layerOffset(0.5, 0.5, 512)) < math.abs(Pace.layerOffset(1, 0.5, 512)), "slow layers move less")
  -- The next walk starts where the last one ended.
  T.near(Pace.layerOffset(0.6, 0, 800, 1), Pace.layerOffset(0.6, 1, 800, 0))
  T.near(Pace.layerOffset(1, 1, 256, 2), -((3 * Pace.WALK_DISTANCE) % 256))
end)

T.test("count-up eases from the start value to the end value", function()
  T.eq(Pace.countValue(10, 50, 0), 10)
  T.eq(Pace.countValue(10, 50, 1), 50)
  T.ok(Pace.countValue(0, 100, 0.5) > 50, "fast first")
end)
