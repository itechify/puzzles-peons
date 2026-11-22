local T, ns = ...
-- Leader balance (Revision 1): the slot-1 leader and the slot-5 helper multiply, so every pair a
-- single save can own is enumerated and its best-case ATK multiplier must stay near x6-8.
-- Revision 2: contracts let one save own every creature line, and Skills.LEADER_ATK_CAP (x8) clamps
-- the stacked multiplier, so the few pairs that would exceed it (e.g. Work Complete + You No Take
-- Candle on a Fire Peon) are capped instead of retuned.
local Skills, Combat = ns.Skills, ns.Combat

local CAP, TOP_MIN = 8, 6

local function sortedKeys(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  table.sort(out)
  return out
end

-- A turn that meets every leader condition: all five attributes (plus Heal) in 6-orb combos.
local function saturated()
  local list = {}
  for _, t in ipairs({ "fire", "frost", "nature", "holy", "shadow", "heal" }) do
    list[#list + 1] = { type = t, count = 6 }
    list[#list + 1] = { type = t, count = 6 }
  end
  return Combat.summarize(list)
end

-- Creatures one save can own. Since contracts (Revision 2) target any non-evolved creature, that is
-- every creature line: all creatures, evolutions and retired ones (old saves may still own them).
local function obtainable()
  return sortedKeys(ns.Creatures)
end

-- One creature line (a creature and its evolution) cannot be owned twice.
local function sameLine(a, b)
  local ca, cb = ns.Creatures[a], ns.Creatures[b]
  return a == b or ca.evolvesTo == b or cb.evolvesTo == a
end

local function asMember(key)
  local c = ns.Creatures[key]
  return { key = key, attr = c.attr, sub = c.sub, family = c.family, family2 = c.family2, leader = c.leader }
end

-- The uncapped stacked multiplier (what the leader effects alone give).
local function atkMult(defs, member, summary)
  return Skills.staticMults(defs, member) * Skills.condAtkMult(defs, member, summary)
end

-- Every ordered lead/helper pair of different creature lines, on every member: calls
-- fn(lead, helper, memberKey, uncapped, capped).
local function eachPair(summary, fn)
  local keys = obtainable()
  for _, lead in ipairs(keys) do
    for _, helper in ipairs(keys) do
      if not sameLine(lead, helper) then
        local defs = { ns.Leaders[ns.Creatures[lead].leader], ns.Leaders[ns.Creatures[helper].leader] }
        for _, m in ipairs(keys) do
          local member = asMember(m)
          fn(lead, helper, m, atkMult(defs, member, summary), (Skills.leaderAtk(defs, member, summary)))
        end
      end
    end
  end
end

T.test("every obtainable lead/helper pair stays at or under x8 ATK, and the best pairs reach x6+", function()
  T.eq(Skills.LEADER_ATK_CAP, CAP)
  local best, over, wild = 0, {}, {}
  eachPair(saturated(), function(lead, helper, m, raw, capped)
    if capped > best then best = capped end
    if capped > CAP + 1e-9 then over[#over + 1] = string.format("%s + %s on %s: x%.2f", lead, helper, m, capped) end
    -- The cap is a safety net, not the tuning: no pair may need it by much.
    if raw > 10 + 1e-9 then wild[#wild + 1] = string.format("%s + %s on %s: x%.2f", lead, helper, m, raw) end
  end)
  T.ok(#over == 0, "pairs over the cap:\n  " .. table.concat(over, "\n  ", 1, math.min(#over, 12)))
  T.ok(#wild == 0, "pairs far over the cap before clamping:\n  " .. table.concat(wild, "\n  ", 1, math.min(#wild, 12)))
  T.ok(best >= TOP_MIN, string.format("best pair only reaches x%.2f", best))
end)

T.test("the leader ATK cap clamps the stacked multiplier in real attacks", function()
  -- Foreman (Work Complete x4 at 5 attributes) + Geomancer helper (Fire x2.5 at a 4+ Fire combo)
  -- on the Gnome Tinker (a Fire Peon): x10 uncapped.
  local function member(key, slot)
    local m = asMember(key)
    m.atk, m.hp, m.rcv, m.bound = 100, 100, 10, 0
    if slot == 5 then m.helper = true end
    return m
  end
  local run = { team = { member("peon_foreman"), member("gnome_tinker"), member("kobold_geomancer", 5) }, status = {} }
  local sum = Combat.summarize({ { type = "fire", count = 4 }, { type = "frost", count = 3 }, { type = "nature", count = 3 },
    { type = "holy", count = 3 }, { type = "shadow", count = 3 } })
  T.eq(atkMult(Skills.leaderDefs(run), run.team[2], sum), 10)
  local plan = Combat.planAttacks(run, sum)
  for _, a in ipairs(plan) do
    if a.slot == 2 and not a.sub then T.eq(a.breakdown.leader, 8) end
  end
end)

T.test("each evolved leader beats the Hogger-class leaders (flat x2 for a family)", function()
  local hogger = ns.Leaders.big_bad_hogger
  local hoggerAtk = atkMult(hogger, asMember("hogger"), Combat.summarize({}))
  local sum = saturated()
  for _, key in ipairs(sortedKeys(ns.Creatures)) do
    local c = ns.Creatures[key]
    if c.evolvedFrom and ns.Items[ns.Creatures[c.evolvedFrom].evolveItem].kind == "trophy" then
      local def = ns.Leaders[c.leader]
      local base = ns.Leaders[ns.Creatures[c.evolvedFrom].leader]
      local m = asMember(key)
      local unmet = atkMult(def, m, Combat.summarize({ { type = c.attr, count = 3 } }))
      local met = atkMult(def, m, sum)
      T.ok(unmet >= hoggerAtk, key .. " unmet x" .. unmet .. " >= Hogger x" .. hoggerAtk)
      T.ok(met > hoggerAtk + 0.5, key .. " met x" .. met .. " clearly beats Hogger x" .. hoggerAtk)
      T.ok(met > atkMult(base, m, sum), key .. " beats its unevolved leader")
      local _, hp = Skills.staticMults(def, m)
      T.ok(hp >= 1.3, key .. " HP x" .. hp)
    end
  end
end)

T.test("Revision 1 leader numbers", function()
  local function x(leader, memberKey, list)
    local combos = {}
    for _, c in ipairs(list) do combos[#combos + 1] = { type = c[1], count = c[2] } end
    return atkMult(ns.Leaders[leader], asMember(memberKey), Combat.summarize(combos))
  end
  -- Mrglglgl!: Murloc x1.5, x2.5 with Frost and Nature
  T.eq(x("mrglglgl", "murloc_forager", { { "frost", 3 } }), 1.5)
  T.eq(x("mrglglgl", "murloc_forager", { { "frost", 3 }, { "nature", 3 } }), 2.5)
  T.eq(x("mrglglgl", "timber_wolf", { { "frost", 3 }, { "nature", 3 } }), 1)
  -- You No Take Candle!: Fire x2.5 at a 4+ Fire combo
  T.eq(x("you_no_take_candle", "kobold_vermin", { { "fire", 3 }, { "holy", 5 } }), 1)
  T.eq(x("you_no_take_candle", "kobold_vermin", { { "fire", 4 } }), 2.5)
  T.eq(x("you_no_take_candle", "kobold_laborer", { { "fire", 4 } }), 2.5, "a Fire sub attribute counts")
  -- Zug Zug: 3/4/5 attributes -> x1.5/x2.5/x3.5; Heal never counts
  local peon = "human_peasant"
  T.eq(x("zug_zug", peon, { { "fire", 3 }, { "holy", 3 }, { "heal", 3 } }), 1)
  T.eq(x("zug_zug", peon, { { "fire", 3 }, { "holy", 3 }, { "frost", 3 } }), 1.5)
  T.eq(x("zug_zug", peon, { { "fire", 3 }, { "holy", 3 }, { "frost", 3 }, { "nature", 3 } }), 2.5)
  T.eq(x("zug_zug", peon, { { "fire", 3 }, { "holy", 3 }, { "frost", 3 }, { "nature", 3 }, { "shadow", 3 } }), 3.5)
  -- Elemental Fury (Revision 2): Elemental x1.5, x3.5 with Fire + Frost + Nature
  T.eq(x("elemental_fury", "water_elemental", { { "fire", 3 }, { "frost", 3 } }), 1.5)
  T.eq(x("elemental_fury", "water_elemental", { { "fire", 3 }, { "frost", 3 }, { "nature", 3 } }), 3.5)
  T.eq(x("elemental_fury", "murloc_oracle", { { "fire", 3 }, { "frost", 3 }, { "nature", 3 } }), 1)
  -- Pack Hunter: Beast and Gnoll x1.5
  T.eq(x("pack_hunter", "hogger", {}), 1.5)
  T.eq(x("pack_hunter", "timber_wolf", {}), 1.5)
  -- Dragon's Hunger: x2 at 5+ orbs
  T.eq(x("dragons_hunger", "murloc_oracle", { { "holy", 4 } }), 1)
  T.eq(x("dragons_hunger", "murloc_oracle", { { "holy", 5 } }), 2)
end)
