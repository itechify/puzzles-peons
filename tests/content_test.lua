local T, ns = ...
-- Revision 9: the chain of dungeons these checks were written for. The score-ranked Proving Grounds has no
-- boss, Heroic or full medal set; tests/ranked_test.lua checks it.
local function chainOrder()
  local out = {}
  for _, k in ipairs(ns.DungeonOrder) do if not ns.Dungeons[k].ranked then out[#out + 1] = k end end
  return out
end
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
    T.ok(ORB[c.attr] and c.attr ~= "heal" and c.attr ~= "blight" and c.attr ~= "bomb", key .. " attr")
    T.ok(c.sub == nil or (ORB[c.sub] and c.sub ~= "bomb"), key .. " sub")
    T.ok(ns.Actives[c.active], key .. " active " .. tostring(c.active))
    T.ok(ns.Leaders[c.leader], key .. " leader " .. tostring(c.leader))
    T.ok(c.maxLevel == ns.RarityCap[c.rarity], key .. " maxLevel")
    for _, stat in ipairs({ "hp", "atk", "rcv" }) do
      T.ok(c[stat][1] > 0 and c[stat][2] > c[stat][1], key .. " " .. stat)
    end
    if c.evolvesTo then
      T.ok(ns.Creatures[c.evolvesTo], key .. " evolvesTo")
      T.ok(ns.Items[c.evolveItem] and (ns.Items[c.evolveItem].kind == "trophy" or ns.Items[c.evolveItem].kind == "material"), key .. " evolveItem")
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
  local ACTION = { skillDelay = true, leaderSwap = true, atkDown = true, rcvDown = true, attributeChange = true, attack = true, blight = true, poison = true, bind = true, shield = true, absorb = true,
    comboShield = true, haste = true, heal = true, wait = true, convert = true, phase = true, veil = true,
    flood = true, bombs = true, damageVoid = true, damageAbsorb = true, resolve = true, lock = true, poisonOrbs = true, dim = true, hide = true, clouds = true, tape = true, spinners = true, forceStart = true, awokenBind = true,
    transform = true, -- #76: the snake forms
    revive = true } -- #85: Scarlet Resurrection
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
    if e.heroicTeamAction then T.ok(ns.EnemyActions[e.heroicTeamAction], key .. " heroic team action") end
    if e.heroicPreemptive then T.ok(ns.EnemyActions[e.heroicPreemptive], key .. " heroic preemptive") end
    if e.preemptive then T.ok(ns.EnemyActions[e.preemptive], key .. " preemptive") end
    for _, th in ipairs(e.thresholds or {}) do
      T.ok(th.below > 0 and th.below < 1, key .. " threshold")
      T.ok(th.enrage or ns.EnemyActions[th.action] or (th.pattern and #th.pattern > 0), key .. " threshold action")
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

T.test("dungeons: floors resolve, final bosses are fixed, unlocks chain, trophies exist", function()
  local expected = { elwynn = { 4, "hogger" }, westfall = { 5, "foe_reaper_4000" }, deadmines = { 6, "edwin_vancleef" },
    shadowfang = { 6, "archmage_arugal" }, blackfathom = { 6, "akumai" }, gnomeregan = { 6, "mekgineer_thermaplugg" },
    ragefire = { 5, "taragaman_the_hungerer" }, stockade = { 5, "bazil_thredd" },
    wailing_caverns = { 5, "mutanus_the_devourer" }, razorfen_kraul = { 6, "charlga_razorflank" }, -- #76, #77
    scarlet_graveyard = { 5, "bloodmage_thalnos" }, scarlet_library = { 5, "arcanist_doan" }, -- #85
    scarlet_armory = { 5, "herod" }, scarlet_cathedral = { 5, "scarlet_commander_mograine" },
    razorfen_downs = { 5, "amnennar" }, uldaman = { 7, "archaedas" }, -- #86
    zul_farrak = { 7, "chief_ukorz_sandscalp" }, maraudon = { 7, "princess_theradras" }, -- #91
    sunken_temple = { 6, "avatar_hakkar" }, blackrock_depths = { 5, "emperor_thaurissan" }, -- #92
  }
  for _, key in ipairs(chainOrder()) do
    local d = ns.Dungeons[key]
    T.eq(#d.floors, expected[key][1], key .. " floors")
    T.eq(d.floors[#d.floors].boss, expected[key][2], key .. " boss")
    for f, spec in ipairs(d.floors) do
      if spec.boss or spec.bossPool then
        for _, boss in ipairs(spec.bossPool or { spec.boss }) do
          T.ok(ns.Enemies[boss] and ns.Enemies[boss].boss, key .. " floor " .. f .. " boss " .. boss)
        end
        for _, a in ipairs(spec.adds or {}) do T.ok(ns.Enemies[a], a) end
        for _, a in ipairs(spec.waiting or {}) do T.ok(ns.Enemies[a], key .. " waiting " .. a) end -- #85
      else
        T.ok(spec.count[1] >= 1 and spec.count[2] >= spec.count[1], key .. " count")
        for _, p in ipairs(spec.pool) do T.ok(ns.Enemies[p], key .. " pool " .. p) end
        if spec.elite then
          T.ok(ns.Enemies[spec.elite] and ns.Enemies[spec.elite].elite, key .. " floor " .. f .. " elite")
        end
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
  for attr, pair in pairs(tut.enemiesBy or {}) do
    T.eq(#pair, #tut.enemies, attr .. " pair keeps the floor size")
    for _, e in ipairs(pair) do T.ok(ns.Enemies[e], e) end
  end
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
  -- Threshold and preemptive actions are not in the pattern (Rhahk'Zor's Ogre Wall, Revision 3).
  for _, key in ipairs(sortedKeys(ns.Enemies)) do
    local d = ns.Enemies[key]
    local extra = { d.preemptive }
    for _, th in ipairs(d.thresholds or {}) do extra[#extra + 1] = th.action end
    for _, a in ipairs(extra) do
      T.ok(ns.EnemyActions[a], key .. " action " .. a)
      local e = ns.Run.makeEnemy(key, 1, true)
      e.override = a
      cleanText(Describe.intent(ns.Combat.makeIntent(run, e, RNG.new(2)), run), key .. "/" .. a)
    end
  end
  -- Supplies (Revision 3).
  for _, key in ipairs(sortedKeys(ns.Supplies)) do
    cleanText(Describe.supply(key), key)
    cleanText(ns.Supplies[key].desc, key .. " desc")
  end
  for _, key in ipairs(sortedKeys(ns.Leaders)) do
    for _, name in ipairs(Describe.leaderAffinity(key)) do cleanText(name, key .. " affinity") end
  end
  T.eq(Describe.intent({ action = "attack", text = "Savage Maul", amount = 540, hits = 1 }), "Savage Maul: 540 dmg")
  T.eq(Describe.intent({ action = "attack", text = "Blade Flurry", amount = 96, hits = 4 }), "Blade Flurry: 4x 96 dmg")
  T.eq(Describe.intent({ action = "blight", text = "Molten Slag", n = 5 }), "Molten Slag: 5 Blight orbs")
  T.eq(Describe.intent({ action = "absorb", text = "Overheat", attr = "fire", turns = 2 }), "Overheat: absorbs Fire, 2 turns")
  T.eq(Describe.leader("mrglglgl"),
    "Mrglglgl!: Murloc HP x1.3. Murloc ATK x1.5, x2.5 when Frost and Nature are both matched.")
  T.eq(Describe.leaderEffects("zug_zug"), "Peon ATK x1.5 / x2.5 / x3.5 at 3 / 4 / 5 attributes matched. Team RCV x1.5.")
  T.eq(Describe.leaderEffects("you_no_take_candle"), "+1.5 s move time. Fire ATK x2.5 when a Fire combo has 4+ orbs.")
  T.eq(Describe.leaderEffects("elemental_fury"), "Elemental ATK x1.5, x3.5 when Fire, Frost and Nature are all matched.")
  T.eq(Describe.leaderEffects("pack_hunter"), "Beast and Gnoll ATK x1.5.")
  T.eq(Describe.leaderEffects("dragons_hunger"), "Team ATK x2 when a combo has 5+ orbs.")
  T.eq(Describe.activeEffects("rally"), "Team ATK x1.5 for 2 turns.")
  T.eq(Describe.activeEffects("rampage"), "Gnoll ATK x1.5 for 2 turns.")
  T.eq(Describe.activeEffects("mine_gems"), "Turn Blight orbs into Fire. Create 3 Fire orbs.")
  T.eq(Describe.active("tide_call"), "Tide Call: Create 4 Frost orbs. Cooldown 5.")
  T.eq(Describe.active("tide_call", { skill = 2 }), "Tide Call: Create 4 Frost orbs. Cooldown 3.")
  local lines = Describe.teamStatus({ status = { poison = { dmg = 30, turns = 2 }, shield = { reduce = 0.5, turns = 1 },
    buffs = { { family = "beast", atkMult = 1.5, turns = 2 }, { atkMult = 1.5, turns = 1 } } },
    team = { { key = "orc_peon", bound = 1 } } })
  T.eq(lines, { "Poisoned: 30/turn (2 turns)", "Shielded: 50% less damage (1 turn)",
    "Empowered: Beast ATK x1.5 (2 turns)", "Empowered: Team ATK x1.5 (1 turn)", "Bound: Orc Peon (1 turn)" })
  T.eq(Describe.enemyStatus({ status = { comboShield = { combos = 4, turns = 3 }, enraged = true } }),
    { "Immune below 4 combos (3 turns)", "Enraged: ATK x1.5" })
  local peon = ns.Creatures.orc_peon
  T.eq(Describe.statLine("orc_peon", 1), "Lv 1  HP " .. peon.hp[1] .. "  ATK " .. peon.atk[1] .. "  RCV " .. peon.rcv[1])
  T.eq(Describe.activeEffects("forage", nil, 110), "Heal 220 HP. Cure poison.")
  T.eq(Describe.activeEffects("forage"), "Heal x2 team RCV. Cure poison.")
end)

T.test("progression: linear stats, XP curve, cooldown floor", function()
  local P = ns.Progression
  local c = ns.Creatures.orc_peon
  T.eq(P.stats("orc_peon", 1).atk, c.atk[1])
  -- #83: the range ends at the stat level (20, the 2-star cap before #83) and grows on at that slope to the cap (30).
  T.eq(P.statLevel("orc_peon"), 20)
  T.eq(P.stats("orc_peon", 20).atk, c.atk[2])
  T.eq(P.stats("orc_peon", c.maxLevel).atk, math.floor(c.atk[1] + (c.atk[2] - c.atk[1]) * (29 / 19) + 0.5))
  T.eq(P.stats("orc_peon", 99), P.stats("orc_peon", c.maxLevel))
  local entry = { key = "orc_peon", level = 1, xp = 0 }
  local levels = P.addXp(entry, P.xpToNext(1) + P.xpToNext(2) + 5)
  T.eq(levels, { 2, 3 })
  T.eq(entry.xp, 5)
  entry.level = c.maxLevel
  T.eq(P.addXp(entry, 100000), {})
  T.eq(entry.xp, 0)
  T.eq(P.cdMax("tide_call", 0), 5)
  T.eq(P.cdMax("tide_call", 2), 3)
  ns.Actives.t_short = { name = "Short", cd = 3, effects = {} }
  T.eq(P.cdMax("t_short", 2), 2, "never below the floor")
end)

-- Enemy keys that can appear in a dungeon run: floor pools, elites, boss adds and bosses (not the tutorial).
-- #70: and every stage of a zone (a zone's recruit may live in one of its earlier stages).
local function reachableEnemies()
  local set = {}
  local function scan(dk, floors)
    for _, spec in ipairs(floors) do
      if spec.boss then set[spec.boss] = dk end
      if spec.elite then set[spec.elite] = dk end
      for _, k in ipairs(spec.adds or {}) do set[k] = dk end
      for _, k in ipairs(spec.pool or {}) do set[k] = dk end
      for _, k in ipairs(spec.waiting or {}) do set[k] = dk end -- #85: Whitemane and Herod's trainees
    end
  end
  for _, dk in ipairs(ns.DungeonOrder) do scan(dk, ns.Dungeons[dk].floors) end
  for _, dk in ipairs(ns.Zones.order()) do
    for _, s in ipairs(ns.Stages.list(dk)) do scan(dk, s.floors) end
  end
  -- #73: the holiday events' stages (their limited recruits drop only there).
  for _, dk in ipairs(ns.Events.dungeons()) do
    for _, s in ipairs(ns.Stages.list(dk)) do scan(dk, s.floors) end
  end
  return set
end

T.test("every creature has a source: starters, evolutions, or the recruit of a reachable enemy", function()
  local reach = reachableEnemies()
  local starter = {}
  for _, k in ipairs(ns.Starters.order) do
    for _, m in ipairs(ns.Starters[k].members) do starter[m] = true end
  end
  local dropped = {}
  for ek, dk in pairs(reach) do
    local e = ns.Enemies[ek]
    if e.recruit then dropped[e.recruit] = dk end
  end
  for _, key in ipairs(sortedKeys(ns.Creatures)) do
    local c = ns.Creatures[key]
    if not starter[key] and not c.evolvedFrom and not c.retired then
      if c.contractOnly then
        -- Contract-only creatures (Content/ActiveFx.lua) come from the contract board, never from a drop.
        T.ok(not dropped[key], key .. " is contract-only but also drops")
        T.ok(ns.Progression.contractable(key), key .. " must be a contract target")
      else
        T.ok(dropped[key], key .. " is not the recruit of any enemy reachable in a dungeon")
      end
    end
    if c.retired then T.ok(not dropped[key], key .. " is retired but still drops") end
  end
  T.eq(dropped.fire_elemental, "westfall")
  T.eq(dropped.water_elemental, "westfall")
  T.eq(dropped.earth_elemental, "westfall")
  T.eq(dropped.black_whelp, "deadmines")
  T.eq(dropped.skeleton, nil, "Skeleton is cut")
end)

T.test("base creatures and enemies have distinct icons; forms may keep their base portrait", function()
  local byIcon = {}
  for _, key in ipairs(sortedKeys(ns.Creatures)) do
    local icon = ns.Creatures[key].icon
    local base = ns.Creatures[key].evolvedFrom
    T.ok(not byIcon[icon] or (base and ns.Creatures[base].icon == icon), key .. " shares its icon with " .. tostring(byIcon[icon]))
    if not ns.Creatures[key].evolvedFrom then byIcon[icon] = key end
  end
  local enemyIcon = {}
  for _, key in ipairs(sortedKeys(ns.Enemies)) do
    local e = ns.Enemies[key]
    T.ok(not enemyIcon[e.icon], key .. " shares its icon with enemy " .. tostring(enemyIcon[e.icon]))
    enemyIcon[e.icon] = key
    -- An enemy may wear the icon of the creature it is (same model, or the creature it recruits).
    local owner = byIcon[e.icon]
    if owner then
      T.ok(owner == e.recruit or ns.Creatures[owner].asset == e.asset,
        key .. " uses " .. owner .. "'s icon but is not that creature")
    end
  end
end)

-- Lore pass: the recruit that drops is the creature you fought, with its colour (docs/DESIGN.md, Roster). Two drops cross to a
-- different creature with another main colour; an enemy with the recruit's own key also shares its family.
T.test("a recruit's main colour matches the enemy it drops from", function()
  -- #94: Ahune (Frost) drops the Festival Flamekeeper (Fire), the keeper who lights the fires he comes to put out.
  local cross = { murloc_streamrunner = "murloc_forager", rethilgore = "shadowfang_moonwalker", ahune = "festival_flamekeeper" }
  for _, key in ipairs(sortedKeys(ns.Enemies)) do
    local e = ns.Enemies[key]
    local c = e.recruit and ns.Creatures[e.recruit]
    if c then
      if cross[key] then
        T.eq(cross[key], e.recruit, key .. " still drops " .. cross[key])
        T.ok(c.attr ~= e.attr, key .. " is still an exception (else drop it from the list)")
      else
        T.eq(c.attr, e.attr, key .. " drops " .. e.recruit .. " of its own main colour")
      end
      if key == e.recruit then
        T.ok(c.family == e.family or c.family2 == e.family, key .. " recruit shares the enemy's family")
      end
    end
  end
  T.eq(ns.Creatures.harvest_golem.family, "mechanical", "Harvest Golems are machines")
  T.eq(ns.Creatures.harvest_reaper.family, "mechanical", "so is the Harvest Watcher")
end)

T.test("no dead picks: every creature has its own active and leader skill", function()
  local actives, leaders = {}, {}
  for _, key in ipairs(sortedKeys(ns.Creatures)) do
    local c = ns.Creatures[key]
    if not c.retired then
      local a = ns.Actives[c.active]
      T.ok(a and #a.effects > 0, key .. " active has effects")
      T.ok(not actives[c.active], key .. " shares active " .. c.active .. " with " .. tostring(actives[c.active]))
      T.ok(not leaders[c.leader], key .. " shares leader " .. c.leader .. " with " .. tostring(leaders[c.leader]))
      actives[c.active], leaders[c.leader] = key, key
    end
  end
  T.eq(ns.Creatures.kobold_tunneler.attr, "frost")
  T.eq(ns.Actives[ns.Creatures.riverpaw_brute.active].effects[1], { kind = "buff", family = "gnoll", atkMult = 1.5, turns = 2 })
  T.eq(ns.Actives[ns.Creatures.riverpaw_brute.active].cd, 6)
  T.eq(ns.Actives[ns.Creatures.kobold_miner.active].effects[1], { kind = "convert", from = "blight", to = "fire" })
  T.eq(ns.Actives[ns.Creatures.kobold_miner.active].cd, 5)
  T.eq(ns.Actives[ns.Creatures.human_peasant.active].effects[1], { kind = "buff", atkMult = 1.5, turns = 2 })
  T.eq(ns.Actives[ns.Creatures.human_peasant.active].cd, 6)
  T.eq(ns.Actives[ns.Creatures.murloc_forager.active].effects, { { kind = "heal", rcvMult = 2 }, { kind = "cure" } })
end)

T.test("evolution card text names the level, trophy and gold", function()
  T.eq({ Describe.evolveNeeds("murloc_tidehunter") }, { "Needs: level 12 + Foe Reaper Core", "600 gold" })
  T.eq(Describe.evolveNeeds("skeleton"), nil)
  T.eq({ Describe.skillLevel("murloc_tidehunter", 2) }, { "Skill Lv 2: cd 5->3", true })
  T.eq({ Describe.skillLevel("murloc_tidehunter", 1) }, { "Skill Lv 1: cd 5->4", false })
  T.eq(Describe.skillLevel("murloc_tidehunter", 0), nil)
  T.eq(Describe.recruit({ duplicate = true, skill = 2, cdFrom = 5, cdTo = 3 }), "Skill Lv 2: cd 5->3")
  T.eq(Describe.recruit({ duplicate = true, skill = 2, gold = 100 }), "Max skill: +100 gold")
  T.eq(Describe.recruit({ duplicate = false }), "New recruit")
end)

T.test("dungeon likely drops: every recruit with its chance, boss first on a first clear", function()
  local drops = Describe.dungeonDrops("elwynn", nil)
  T.eq(drops[1].key, "hogger")
  T.eq(drops[1].chance, 1)
  T.ok(drops[1].boss and drops[1].firstClear)
  local keys = {}
  for _, r in ipairs(drops) do keys[r.key] = r end
  for _, k in ipairs({ "kobold_vermin", "kobold_miner", "timber_wolf", "young_forest_bear", "murloc_forager", "riverpaw_brute" }) do
    T.ok(keys[k], "elwynn drops " .. k)
  end
  local p = ns.Profile.new()
  p.dungeons.elwynn.clears = 1
  p.pity = { timber_wolf = 3 }
  local again = Describe.dungeonDrops("elwynn", p)
  local wolf, hog
  for _, r in ipairs(again) do
    if r.key == "timber_wolf" then wolf = r end
    if r.key == "hogger" then hog = r end
  end
  T.near(wolf.chance, ns.Enemies.timber_wolf.dropRate + 0.15, 1e-9)
  T.eq(wolf.pity, 3)
  T.eq(hog.chance, ns.BOSS_REPEAT_DROP)
  T.eq(again[1].key, "timber_wolf", "pity can lift a recruit above the boss")
  cleanText(Describe.dropsLine(again), "drops line")
  T.ok(Describe.dropsLine(again):find("^Likely drops: Timber Wolf 30%%"), Describe.dropsLine(again))
end)

-- Names a player sees side by side (#52): two creatures never share a name, and a form's skills are never
-- just the form's own name ("Black Drake. Active: Black Drake. Leader skill: Black Drake.").
T.test("creature names are unique", function()
  local byName = {}
  for key, c in pairs(ns.Creatures) do
    T.ok(type(c.name) == "string" and c.name ~= "", key .. " has a name")
    T.ok(not byName[c.name], "two creatures are named " .. c.name .. ": " .. tostring(byName[c.name]) .. " and " .. key)
    byName[c.name] = key
  end
end)

T.test("no skill of an evolved form is named after the creature, and form skills keep a name of their own", function()
  local forms = 0
  for key, c in pairs(ns.Creatures) do
    if c.evolvedFrom then
      forms = forms + 1
      local base = ns.Creatures[c.evolvedFrom]
      local active, leader = ns.Actives[c.active], ns.Leaders[c.leader]
      T.ok(active.name ~= c.name, key .. ": the active skill is named after the creature")
      T.ok(leader.name ~= c.name, key .. ": the leader skill is named after the creature")
      -- The form's skills are upgrades, so they do not reuse the base's names either.
      T.ok(active.name ~= ns.Actives[base.active].name, key .. ": the active keeps the base's name " .. active.name)
      T.ok(leader.name ~= ns.Leaders[base.leader].name, key .. ": the leader skill keeps the base's name " .. leader.name)
      cleanText(active.name, key .. " active name")
      cleanText(leader.name, key .. " leader name")
      T.ok(#active.name <= 22 and #leader.name <= 22, key .. ": a skill name is over 22 characters")
    end
  end
  T.ok(forms >= 42, "every evolved form was checked (" .. forms .. ")")
end)

T.test("skill names are unique among actives and among leader skills", function()
  for label, list in pairs({ active = ns.Actives, leader = ns.Leaders }) do
    local seen = {}
    for key, def in pairs(list) do
      T.ok(not seen[def.name], "two " .. label .. " skills are named " .. tostring(def.name) .. ": " .. tostring(seen[def.name]) .. " and " .. key)
      seen[def.name] = key
    end
  end
end)
