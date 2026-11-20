local T, ns = ...
-- Content integrity: every reference resolves, every entry has its presentation fields, the tutorial
-- works, and every description renders without Lua-version-specific number formatting.
local Board, RNG, Describe = ns.Board, ns.RNG, ns.Describe

local function sortedKeys(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  table.sort(out)
  return out
end

local function presentable(kind, key, d)
  T.ok(type(d.name) == "string" and d.name ~= "", kind .. " " .. key .. " name")
  T.ok(type(d.flavor) == "string" and #d.flavor > 10, kind .. " " .. key .. " flavor")
  T.ok(type(d.asset) == "string" and d.asset:match("^[a-z0-9_]+$"), kind .. " " .. key .. " asset key")
  T.ok(type(d.icon) == "string" and d.icon:find("^Interface\\Icons\\"), kind .. " " .. key .. " icon")
end

local ORB = {}
for _, t in ipairs(Board.ALL_TYPES) do ORB[t] = true end

T.test("creatures reference real skills, items and evolutions", function()
  for _, key in ipairs(sortedKeys(ns.Creatures)) do
    local c = ns.Creatures[key]
    presentable("creature", key, c)
    T.ok(ORB[c.attr] and c.attr ~= "heal" and c.attr ~= "blight", key .. " attr")
    T.ok(c.sub == nil or ORB[c.sub], key .. " sub")
    T.ok(ns.Actives[c.active], key .. " active " .. tostring(c.active))
    T.ok(ns.Leaders[c.leader], key .. " leader " .. tostring(c.leader))
    T.ok(c.maxLevel == ns.RarityCap[c.rarity], key .. " maxLevel")
    for _, stat in ipairs({ "hp", "atk", "rcv" }) do
      T.ok(c[stat][1] > 0 and c[stat][2] > c[stat][1], key .. " " .. stat)
    end
    if c.evolvesTo then
      T.ok(ns.Creatures[c.evolvesTo], key .. " evolvesTo")
      T.ok(ns.Items[c.evolveItem] and ns.Items[c.evolveItem].kind == "trophy", key .. " evolveItem")
    end
  end
end)

T.test("three starter squads of four, each leader evolves with a different trophy", function()
  T.eq(#ns.Starters.order, 3)
  local trophies = {}
  for _, k in ipairs(ns.Starters.order) do
    local s = ns.Starters[k]
    T.eq(#s.members, 4)
    T.eq(s.members[1], s.leader)
    for _, m in ipairs(s.members) do T.ok(ns.Creatures[m], m) end
    local evo = ns.Creatures[s.leader].evolveItem
    T.ok(evo and not trophies[evo], "unique trophy")
    trophies[evo] = true
  end
end)

T.test("enemies reference real actions and recruits; every action is well formed", function()
  local ACTION = { attack = true, blight = true, poison = true, bind = true, shield = true, absorb = true,
    comboShield = true, haste = true, heal = true, wait = true }
  for _, key in ipairs(sortedKeys(ns.EnemyActions)) do
    local a = ns.EnemyActions[key]
    T.ok(ACTION[a.action], key .. " action")
    T.ok(type(a.name) == "string" and type(a.icon) == "string", key .. " name/icon")
  end
  local recruitable = {}
  for _, key in ipairs(sortedKeys(ns.Enemies)) do
    local e = ns.Enemies[key]
    presentable("enemy", key, e)
    T.ok(ORB[e.attr], key .. " attr")
    T.ok(#e.pattern > 0, key .. " pattern")
    for _, a in ipairs(e.pattern) do T.ok(ns.EnemyActions[a], key .. " pattern " .. a) end
    if e.preemptive then T.ok(ns.EnemyActions[e.preemptive], key .. " preemptive") end
    for _, th in ipairs(e.thresholds or {}) do
      T.ok(th.below > 0 and th.below < 1, key .. " threshold")
      T.ok(th.enrage or ns.EnemyActions[th.action], key .. " threshold action")
    end
    if e.recruit then
      T.ok(ns.Creatures[e.recruit], key .. " recruit")
      T.ok(e.boss or (e.dropRate >= 0.12 and e.dropRate <= 0.2), key .. " drop rate 12-20%")
      recruitable[e.recruit] = true
    end
  end
  T.ok(recruitable.hogger and recruitable.edwin_vancleef, "boss recruits")
  local n = 0
  for _ in pairs(recruitable) do n = n + 1 end
  T.ok(n >= 10, "at least 10 recruitable creatures")
end)

T.test("dungeons: floors resolve, bosses are fixed, unlocks chain, trophies exist", function()
  local expected = { elwynn = { 4, "hogger" }, westfall = { 5, "foe_reaper_4000" }, deadmines = { 6, "edwin_vancleef" } }
  for _, key in ipairs(ns.DungeonOrder) do
    local d = ns.Dungeons[key]
    T.eq(#d.floors, expected[key][1], key .. " floors")
    T.eq(d.floors[#d.floors].boss, expected[key][2], key .. " boss")
    for f, spec in ipairs(d.floors) do
      if spec.boss then
        T.ok(ns.Enemies[spec.boss] and ns.Enemies[spec.boss].boss, key .. " floor " .. f .. " boss")
        for _, a in ipairs(spec.adds or {}) do T.ok(ns.Enemies[a], a) end
      else
        T.ok(spec.count[1] >= 1 and spec.count[2] >= spec.count[1], key .. " count")
        for _, p in ipairs(spec.pool) do T.ok(ns.Enemies[p], key .. " pool " .. p) end
      end
    end
    if d.unlock then T.ok(ns.Dungeons[d.unlock], key .. " unlock") end
    T.ok(ns.Items[d.rewards.trophy], key .. " trophy")
  end
  T.eq(ns.Dungeons.deadmines.floors[3].boss, "rhahkzor")
  T.eq(ns.Dungeons.deadmines.floors[5].boss, "gilnid")
end)

T.test("the tutorial board has no ready match and its path makes 2+ combos", function()
  local tut = ns.Dungeons.elwynn.tutorial
  local b = Board.fromRows(tut.board)
  T.eq(#Board.findCombos(b), 0)
  for k = 2, #tut.path do T.ok(Board.adjacent(b, tut.path[k - 1], tut.path[k]), "adjacent step") end
  Board.applyPath(b, tut.path)
  local res = Board.resolve(b, RNG.new(1), { noSkyfall = true })
  T.ok(#res.combos >= 2)
  T.ok(#tut.hints >= 2)
  for _, e in ipairs(tut.enemies) do T.ok(ns.Enemies[e]) end
end)

local function cleanText(s, what)
  T.ok(type(s) == "string" and s ~= "", what .. " is text")
  T.ok(not s:find("nil"), what .. " has no nil: " .. s)
  T.ok(not s:find("%d%.0[^%d]") and not s:find("%d%.0$"), what .. " has no 5.3-style floats: " .. s)
  T.ok(not s:find("%d%.%d%d%d"), what .. " has no long decimals: " .. s)
end

T.test("descriptions render for every active, leader, intent and creature", function()
  for _, key in ipairs(sortedKeys(ns.Actives)) do
    cleanText(Describe.active(key), key)
    cleanText(Describe.active(key, { skill = 2, member = { atk = 123.4, rcv = 45.6 } }), key)
  end
  for _, key in ipairs(sortedKeys(ns.Leaders)) do cleanText(Describe.leader(key), key) end
  local run = { team = { { key = "orc_peon" }, { key = "human_peasant" } } }
  for _, key in ipairs(sortedKeys(ns.Enemies)) do
    local e = ns.Run.makeEnemy(key, 1.3, true)
    for _, a in ipairs(e.pattern) do
      e.override = a
      local intent = ns.Combat.makeIntent(run, e, RNG.new(2))
      cleanText(Describe.intent(intent, run), key .. "/" .. a)
    end
  end
  for _, key in ipairs(sortedKeys(ns.Creatures)) do
    for _, line in ipairs(Describe.creature(key, 7, 1)) do cleanText(line, key) end
  end
  T.eq(Describe.intent({ action = "attack", text = "Savage Maul", amount = 540, hits = 1 }), "Savage Maul: 540 dmg")
  T.eq(Describe.intent({ action = "attack", text = "Blade Flurry", amount = 96, hits = 4 }), "Blade Flurry: 4x 96 dmg")
  T.eq(Describe.intent({ action = "blight", text = "Molten Slag", n = 5 }), "Molten Slag: 5 Blight orbs")
  T.eq(Describe.intent({ action = "absorb", text = "Overheat", attr = "fire", turns = 2 }), "Overheat: absorbs Fire, 2 turns")
  T.eq(Describe.leader("mrglglgl"), "Mrglglgl!: Murloc ATK x2, HP x1.3.")
  T.eq(Describe.active("tide_call"), "Tide Call: Create 4 Frost orbs. Cooldown 5.")
  T.eq(Describe.active("tide_call", { skill = 2 }), "Tide Call: Create 4 Frost orbs. Cooldown 3.")
  local lines = Describe.teamStatus({ status = { poison = { dmg = 30, turns = 2 }, shield = { reduce = 0.5, turns = 1 },
    buffs = { { family = "beast", atkMult = 1.5, turns = 2 } } }, team = { { key = "orc_peon", bound = 1 } } })
  T.eq(lines, { "Poisoned: 30/turn (2 turns)", "Shielded: 50% less damage (1 turn)",
    "Empowered: Beast ATK x1.5 (2 turns)", "Bound: Orc Peon (1 turn)" })
  T.eq(Describe.enemyStatus({ status = { comboShield = { combos = 4, turns = 3 }, enraged = true } }),
    { "Immune below 4 combos (3 turns)", "Enraged: ATK x1.5" })
  local peon = ns.Creatures.orc_peon
  T.eq(Describe.statLine("orc_peon", 1), "Lv 1  HP " .. peon.hp[1] .. "  ATK " .. peon.atk[1] .. "  RCV " .. peon.rcv[1])
  T.eq(Describe.activeEffects("forage", nil, 110), "Heal 440 HP. Cure poison.")
  T.eq(Describe.activeEffects("forage"), "Heal x4 team RCV. Cure poison.")
end)

T.test("progression: linear stats, XP curve, cooldown floor", function()
  local P = ns.Progression
  local c = ns.Creatures.orc_peon
  T.eq(P.stats("orc_peon", 1).atk, c.atk[1])
  T.eq(P.stats("orc_peon", c.maxLevel).atk, c.atk[2])
  T.eq(P.stats("orc_peon", 99).atk, c.atk[2])
  local entry = { key = "orc_peon", level = 1, xp = 0 }
  local levels = P.addXp(entry, P.xpToNext(1) + P.xpToNext(2) + 5)
  T.eq(levels, { 2, 3 })
  T.eq(entry.xp, 5)
  entry.level = c.maxLevel
  T.eq(P.addXp(entry, 100000), {})
  T.eq(entry.xp, 0)
  T.eq(P.cdMax("tide_call", 0), 5)
  T.eq(P.cdMax("tide_call", 2), 3)
  T.eq(P.cdMax("more_work", 2), 2, "never below the floor")
end)
