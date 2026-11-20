local T, ns = ...
-- Leader balance (Revision 1): the slot-1 leader and the slot-5 helper multiply, so every pair a
-- single save can own is enumerated and its best-case ATK multiplier must stay near x6-8.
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

-- Creatures one save can own: its starter squad, the squad leader's evolution, every recruit
-- that drops in a dungeon, and retired creatures (old saves may still own them).
local function obtainable(starterKey)
  local set = {}
  local squad = ns.Starters[starterKey]
  for _, k in ipairs(squad.members) do set[k] = true end
  local evo = ns.Creatures[squad.leader].evolvesTo
  if evo then set[evo] = true end
  for _, e in pairs(ns.Enemies) do if e.recruit then set[e.recruit] = true end end
  for k, c in pairs(ns.Creatures) do if c.retired then set[k] = true end end
  return sortedKeys(set)
end

-- One creature line (a creature and its evolution) cannot be owned twice.
local function sameLine(a, b)
  local ca, cb = ns.Creatures[a], ns.Creatures[b]
  return a == b or ca.evolvesTo == b or cb.evolvesTo == a
end

local function asMember(key)
  local c = ns.Creatures[key]
  return { key = key, attr = c.attr, sub = c.sub, family = c.family, leader = c.leader }
end

local function atkMult(defs, member, summary)
  return Skills.staticMults(defs, member) * Skills.condAtkMult(defs, member, summary)
end

T.test("every obtainable lead/helper pair stays at or under x8 ATK, and the best pairs reach x6+", function()
  local sum = saturated()
  local best, over = 0, {}
  for _, starter in ipairs(ns.Starters.order) do
    local keys = obtainable(starter)
    for _, lead in ipairs(keys) do
      for _, helper in ipairs(keys) do
        if not sameLine(lead, helper) then
          local defs = { ns.Leaders[ns.Creatures[lead].leader], ns.Leaders[ns.Creatures[helper].leader] }
          for _, m in ipairs(keys) do
            local x = atkMult(defs, asMember(m), sum)
            if x > best then best = x end
            if x > CAP + 1e-9 then
              over[#over + 1] = string.format("%s + %s on %s: x%.2f", lead, helper, m, x)
            end
          end
        end
      end
    end
  end
  T.ok(#over == 0, "pairs over the cap:\n  " .. table.concat(over, "\n  ", 1, math.min(#over, 12)))
  T.ok(best >= TOP_MIN, string.format("best pair only reaches x%.2f", best))
end)

T.test("each evolved leader beats the Hogger-class leaders (flat x2 for a family)", function()
  local hogger = ns.Leaders.big_bad_hogger
  local hoggerAtk = atkMult(hogger, asMember("hogger"), Combat.summarize({}))
  local sum = saturated()
  for _, key in ipairs(sortedKeys(ns.Creatures)) do
    local c = ns.Creatures[key]
    if c.evolvedFrom then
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
  -- Elemental Fury: Fire + Frost + Nature
  T.eq(x("elemental_fury", "water_elemental", { { "fire", 3 }, { "frost", 3 } }), 1)
  T.eq(x("elemental_fury", "water_elemental", { { "fire", 3 }, { "frost", 3 }, { "nature", 3 } }), 3)
  -- Pack Hunter: Beast and Gnoll x1.5
  T.eq(x("pack_hunter", "hogger", {}), 1.5)
  T.eq(x("pack_hunter", "timber_wolf", {}), 1.5)
  -- Dragon's Hunger: x2 at 5+ orbs
  T.eq(x("dragons_hunger", "murloc_oracle", { { "holy", 4 } }), 1)
  T.eq(x("dragons_hunger", "murloc_oracle", { { "holy", 5 } }), 2)
end)
