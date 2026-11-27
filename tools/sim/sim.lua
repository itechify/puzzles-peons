-- Balance simulator: plays dungeons headlessly through the real Game.* commit path with a greedy bot.
-- Usage: bash scripts/lua.sh tools/sim/sim.lua [runs] [samples] [filter]
--        bash tools/sim/par.sh [runs] [samples] [filter]   (the same table from parallel processes, byte for byte)
-- A team of six (#62): every row borrows a wandering adventurer for slot 6 (Helpers.adventurers, drawn from what the
-- profile has seen on the way to the dungeon, a different day each run, the one whose leader skill suits the team
-- best; NOADV=1 plays without one). Configurations: each starter squad (4 own creatures) and the squad with a recruit
-- as its fifth own member ("+helper": the slot-5 helper until #62, now a plain member), plus recruited rosters of five
-- ("elemental": Fire Elemental lead, Harvest Golem, Water Elemental, Riverpaw Mystic, Earth Elemental; the
-- progression critique's team).
--   runs     runs per configuration (default 40)
--   samples  random drag paths tried per turn (default 160)
--   filter   only configurations whose label contains this text (e.g. "westfall"), or "medals":
--            the Swift medal table (turn percentiles of every squad at each dungeon's recommended
--            level, pooled; Revision 2 picks Swift N at about the pooled 25th percentile), or any
--            filter containing "heroic" (Revision 4): the Heroic configurations, each squad with its
--            helper at two levels per dungeon, with the starter leader and with its evolved form
--            ("murloc*"), e.g. "heroic", "westfall heroic", "*+helper deadmines heroic L18"
--            Revision 5: "shadowfang" (normal rows at L16-20, plain, with a helper, evolved, and the
--            "worgen" roster of the new recruits) and "shadowfang heroic"
--            Blackfathom and Gnomeregan: "blackfathom" / "gnomeregan" (each squad with its helper, plain and
--            evolved, around the recommended level, and the rosters of the new recruits: "gelihast", "gnomes")
--            and "blackfathom heroic" / "gnomeregan heroic". Levels stop at the rarity caps (#83: 1-star 15, 2-star 30, 3-star 40),
--            so an L35 row has every 2-star member at 30.
-- Columns: win%, mean turns of a win, p25/p50 turns of wins, mean turns per normal floor,
-- mini-boss and boss floor, mean HP left on a win, and the floors where losses happened.
-- Same seeds every invocation, so tables are comparable between tuning passes.
local root = (arg and arg[0] or ""):gsub("[/\\]?tools[/\\]sim[/\\]sim%.lua$", "")
if root == "" then root = "." end
local loadCore = assert(loadfile(root .. "/tests/loader.lua"))(root)
local ns = loadCore()
local Board, RNG, Combat, Game, Util = ns.Board, ns.RNG, ns.Combat, ns.Game, ns.Util

-- Tuning knob (Revision 4): HEROIC_MULT="elwynn=4/3.5,westfall=3/2" overrides those dungeons' heroic
-- hpMult/atkMult for this process only (content is not touched).
for d, hp, atk in (os.getenv("HEROIC_MULT") or ""):gmatch("([%a_]+)=([%d%.]+)/([%d%.]+)") do -- #76: keys with "_"
  local h = ns.Dungeons[d] and ns.Dungeons[d].heroic
  if h then h.hpMult, h.atkMult = tonumber(hp), tonumber(atk) end
end
-- Tuning knob (Revision 5): DUNGEON_MULT="shadowfang=2.5/1.9" multiplies the base HP/ATK of every enemy that
-- appears on those dungeons' floors, for this process only. #83: its lead-up stages' floors too (a stage moves with its
-- dungeon; the late dungeons share no enemy with any other).
for d, hp, atk in (os.getenv("DUNGEON_MULT") or ""):gmatch("([%a_]+)=([%d%.]+)/([%d%.]+)") do -- #76: keys with "_"
  local seen = {}
  local all = {}
  for _, spec in ipairs(ns.Dungeons[d] and ns.Dungeons[d].floors or {}) do all[#all + 1] = spec end
  for _, st in ipairs(ns.Dungeons[d] and ns.Dungeons[d].stages or {}) do
    for _, spec in ipairs(st.floors or {}) do all[#all + 1] = spec end
  end
  for _, spec in ipairs(all) do
    local keys = { spec.boss, spec.elite }
    for _, k in ipairs(spec.adds or {}) do keys[#keys + 1] = k end
    for _, k in ipairs(spec.pool or {}) do keys[#keys + 1] = k end
    for _, k in pairs(keys) do
      local e = ns.Enemies[k]
      if e and not seen[k] then
        seen[k] = true
        e.hp, e.atk = math.floor(e.hp * tonumber(hp) + 0.5), math.floor(e.atk * tonumber(atk) + 0.5)
      end
    end
  end
end
-- Tuning knob (Revision 7.1): ENEMY="dark_iron_agent.attr=shadow,grubbis.hp=1.1,grubbis.atk=0.95" changes single
-- enemies for this process only: attr= replaces the attribute, hp= and atk= multiply the base stat.
for k, field, v in (os.getenv("ENEMY") or ""):gmatch("([%w_]+)%.(%a+)=([%w%.]+)") do
  local e = ns.Enemies[k]
  if e then
    if field == "attr" then e.attr = v
    elseif field == "hp" or field == "atk" then e[field] = math.floor(e[field] * tonumber(v) + 0.5) end
  end
end
-- Tuning knob (#95): ENEMY_PATTERN="landslide=mara_knock_away+mara_landslide+absorb_frost" replaces enemies' patterns for this
-- process only. An "absorb_<attr>" step that is not an action yet becomes a 2-turn ward against that colour.
for k, list in (os.getenv("ENEMY_PATTERN") or ""):gmatch("([%w_]+)=([%w_%+]+)") do
  local e = ns.Enemies[k]
  if e then
    local pattern = {}
    for a in list:gmatch("[%w_]+") do
      local attr = a:match("^absorb_(%a+)$")
      if attr and not ns.EnemyActions[a] then
        ns.EnemyActions[a] = { action = "absorb", name = "Ward", attr = attr, turns = 2, icon = "Interface\\Icons\\Spell_Frost_FrostArmor" }
      end
      pattern[#pattern + 1] = a
    end
    e.pattern = pattern
  end
end
-- Tuning knob (Revision 5): HEROIC_MODPARAM="shadowfang.below=0.75" sets one numeric heroic modifier parameter.
for d, k, v in (os.getenv("HEROIC_MODPARAM") or ""):gmatch("(%a+)%.(%a+)=([%d%.]+)") do
  local h = ns.Dungeons[d] and ns.Dungeons[d].heroic
  if h and h.modifier then h.modifier[k] = tonumber(v) end
end
-- Balance guard (#5): NO_AWAKEN=1 takes every creature's awakenings away for this process, so the table must
-- match the one from before awakenings byte for byte.
if os.getenv("NO_AWAKEN") == "1" then
  for _, c in pairs(ns.Creatures) do c.awakenings = nil end
end
-- Tuning knob (#5): AWAKEN="enhanced_fire.pct=0.04,extend_time.seconds=0.25" sets awakening parameters, and
-- AWAKEN_LIST="hogger=enhanced_nature+atk_plus" replaces creatures' lists, for this process only.
for k, field, v in (os.getenv("AWAKEN") or ""):gmatch("([%w_]+)%.(%a+)=([%d%.]+)") do
  local a = ns.Awakenings[k]
  if a then a[field] = tonumber(v) end
end
for k, list in (os.getenv("AWAKEN_LIST") or ""):gmatch("([%w_]+)=([%w_%+]*)") do
  local c = ns.Creatures[k]
  if c then
    local keys = {}
    for a in list:gmatch("[%w_]+") do keys[#keys + 1] = a end
    c.awakenings = #keys > 0 and keys or nil
  end
end
-- A/B knob (Revision 5): HEROIC_NOMOD="shadowfang" turns those dungeons' heroic modifier off (same HP/ATK).
for d in (os.getenv("HEROIC_NOMOD") or ""):gmatch("(%a+)") do
  local h = ns.Dungeons[d] and ns.Dungeons[d].heroic
  if h then h.modifier = { key = "none", name = "None", text = "" } end
end
-- Tuning knob (#95): ACTIVE="kobold_tunneler_ascended_call.reduce=0.25,kobold_tunneler_ascended_call.cd=7" sets an active
-- skill's cooldown (cd) or a numeric field of each of its effects that has it, for this process only.
for k, field, v in (os.getenv("ACTIVE") or ""):gmatch("([%w_]+)%.(%a+)=([%d%.]+)") do
  local a = ns.Actives[k]
  if a and field == "cd" then a.cd = tonumber(v)
  elseif a then
    for _, e in ipairs(a.effects or {}) do if e[field] ~= nil then e[field] = tonumber(v) end end
  end
end
-- Tuning knob (#95): CREATURE="human_peasant_marshal.hp=1.07,human_peasant_marshal.atk=1.07" multiplies both ends of a
-- creature's stat range for this process only.
for k, stat, v in (os.getenv("CREATURE") or ""):gmatch("([%w_]+)%.(%a+)=([%d%.]+)") do
  local c = ns.Creatures[k]
  if c and type(c[stat]) == "table" then
    c[stat] = { math.floor(c[stat][1] * tonumber(v) + 0.5), math.floor(c[stat][2] * tonumber(v) + 0.5) }
  end
end
-- Tuning knob (#95): ACTIVE_FX="human_peasant_ascended_call:healPct pct=0.3;cure;cd=7" replaces an active's effects (and with
-- "cd=N" its cooldown) for this process only, to try a skill before content has it. Entries are separated by "|".
for entry in (os.getenv("ACTIVE_FX") or ""):gmatch("[^|]+") do
  local key, rest = entry:match("^([%w_]+):(.*)$")
  local a = key and ns.Actives[key]
  if a then
    local effects = {}
    for item in rest:gmatch("[^;]+") do
      local cd = item:match("^%s*cd=(%d+)%s*$")
      if cd then a.cd = tonumber(cd)
      else
        local e = { kind = item:match("^%s*([%a]+)") }
        for f, v in item:gmatch("([%a]+)=([%w%.]+)") do e[f] = tonumber(v) or v end
        effects[#effects + 1] = e
      end
    end
    a.effects = effects
  end
end

-- Awakening unlocks (#54): AWOKEN=full (the default: every awakening unlocked, so the table is the one from before
-- #54), AWOKEN=<n> (every member has its first n unlocked), AWOKEN=arrival (what a normal player has unlocked on
-- reaching that dungeon at that level: see arrivalCounts below and DESIGN.md "Unlocking awakenings"). Heroic rows
-- stay on full under arrival: Heroic assumes a fed team.
local AWOKEN = os.getenv("AWOKEN") or "full"

-- #105: the skill gate. A skill's heal and cleanse effects each give a reason to press it (either is enough), as the
-- economy model does by default (tools/qa/review78_economy.lua): a cleanse-and-heal skill (Celebras's Cleansing Waters,
-- the Scarlet Adept's Flash Heal) is pressed when the team is low, not only when it is low and poisoned.
-- SKILL_GATE=all is the old rule (every effect's reason at once).
local SKILL_GATE_ANY = os.getenv("SKILL_GATE") ~= "all"

-- A team of six (#62): NOADV=1 leaves slot 6 empty (no borrowed helper), to see what the adventurer is worth.
local NOADV = os.getenv("NOADV") == "1"
-- Parallel shards (tools/sim/par.sh): SHARD="k/n" plays only every n-th matching row, starting at the k-th, and prefixes
-- each row with "@<row number><tab>" so the shards can be merged back into one table in order.
local SHARD_K, SHARD_N = (os.getenv("SHARD") or ""):match("^(%d+)/(%d+)$")
SHARD_K, SHARD_N = tonumber(SHARD_K), tonumber(SHARD_N)

local RUNS = tonumber(arg and arg[1]) or 40
local SAMPLES = tonumber(arg and arg[2]) or 160
local FILTER = arg and arg[3]
-- A filter may list several alternatives separated by "|" (a row is kept when its label contains any of them).
local function labelMatches(label)
  if not FILTER then return true end
  for term in (FILTER .. "|"):gmatch("([^|]*)|") do
    if term ~= "" and label:find(term, 1, true) then return true end
  end
  return false
end

------------------------------------------------------------------------ bot

local DIRS = { { -1, -1 }, { 0, -1 }, { 1, -1 }, { -1, 0 }, { 1, 0 }, { -1, 1 }, { 0, 1 }, { 1, 1 } }

-- maxLen: longest path the bot tries; it scales with the move window (14 steps at the standard 5 s).
local function randomPath(b, rng, maxLen, forced)
  local n = Board.size(b)
  -- A forced start (#25) is the one cell the move may begin on; the draw is skipped only then.
  local start = forced or rng:int(1, n)
  -- Locked orbs (#18) and taped cells (#22) cannot be picked up or entered. These draws happen only on a board with walls, so a
  -- run without them draws exactly what it always did.
  while Board.isWall(b, start) do start = rng:int(1, n) end
  local len = rng:int(4, maxLen or 14)
  local path = { start }
  local prev
  local cur = start
  for _ = 1, len do
    local c, r = Board.cr(b, cur)
    local opts = {}
    for _, d in ipairs(DIRS) do
      local nc, nr = c + d[1], r + d[2]
      if Board.inBounds(b, nc, nr) then
        local j = Board.idx(b, nc, nr)
        if j ~= prev and not Board.isWall(b, j) then opts[#opts + 1] = j end
      end
    end
    if #opts == 0 then break end
    local nxt = opts[rng:int(1, #opts)]
    path[#path + 1] = nxt
    prev, cur = cur, nxt
  end
  return path
end

-- Expected value of a set of combos for this run (leader-aware via Combat.planAttacks).
local function scoreCombos(run, combos, goal)
  local summary = Combat.summarize(combos)
  local plan = Combat.planAttacks(run, summary)
  local remaining, totalHp = {}, 0
  for i, e in ipairs(run.enemies) do
    -- A phased enemy (Revision 5, Shadow Port) cannot be hit this move: it counts as out of play.
    remaining[i] = Combat.targetable(e) and e.hp or 0
    totalHp = totalHp + remaining[i]
  end
  local target = Combat.currentTarget(run)
  local dealt, kills = 0, 0
  local function hit(i, a)
    local e = run.enemies[i]
    if remaining[i] <= 0 then return end
    local st = e.status or {}
    if not a.followUp and st.comboShield and summary.total < st.comboShield.combos then return end
    local am = ns.Orbs.mult(a.attr, e.attr)
    if st.absorb and st.absorb.attr == a.attr then
      dealt = dealt - a.raw * am
      return
    end
    local d = a.raw * (a.followUp and 1 or am)
    if not a.followUp and st.shield then d = d * (1 - st.shield.reduce) end
    d = math.max(1, d - (a.followUp and 0 or (e.def or 0)))
    if st.damageVoid or st.damageAbsorb or st.resolve then
      local proxy = { hp = remaining[i], maxHp = e.maxHp, status = st }
      local t = Combat.finishHit({ enemies = { proxy }, turn = run.turn }, 1, math.floor(d), nil, a)
      if t.absorbed then dealt = dealt - t.amount else dealt = dealt + t.amount end
      remaining[i] = proxy.hp
      if t.killed then kills = kills + 1 end
      return
    end
    if d >= remaining[i] then
      dealt = dealt + remaining[i]
      remaining[i] = 0
      kills = kills + 1
    else
      dealt = dealt + d
      remaining[i] = remaining[i] - d
    end
  end
  for _, a in ipairs(plan) do
    if a.mass then
      for i = 1, #run.enemies do hit(i, a) end
    else
      if not target or remaining[target] <= 0 then
        target = nil
        for i = 1, #run.enemies do if remaining[i] > 0 then target = i break end end
      end
      if target then hit(target, a) end
    end
  end
  local heal = Combat.planHeal(run, summary)
  local missing = run.maxHp - run.hp
  local used = math.min(heal, missing)
  local frac = run.hp / run.maxHp
  local w = frac < 0.4 and 2.5 or (frac < 0.7 and 1 or 0.15)
  local defused = 0
  if summary.orbs.bomb and run.board.meta then
    local sum, n = 0, 0
    for _, m in pairs(run.board.meta) do sum, n = sum + (m.dmg or 0), n + 1 end
    if n > 0 then defused = summary.orbs.bomb * (sum / n) / run.maxHp * 100 * 1.2 end
  end
  -- Poison orbs (#19): matching them costs HP, so the bot counts the damage against the move.
  local poisoned = 0
  if summary.orbs.poison then
    poisoned = summary.orbs.poison * math.max(1, math.floor(run.maxHp * Combat.POISON_ORB_PCT)) / run.maxHp * 100 * 1.5
  end
  local mechanic = goal and summary.byType[goal] and (goal == "heal" and 40 or 130) or 0
  return (dealt / math.max(1, totalHp)) * 100 + kills * 15 + (used / run.maxHp) * 100 * w + summary.total * 1.5 + defused + mechanic
    - poisoned
end

local function choosePath(db, rng)
  local run = db.run
  local goal = run.endgame and ns.TempleDepths.priorityMatch(run) -- #92
  local maxLen = math.floor(14 * Game.moveTime(db) / 5 + 0.5)
  local best, bestScore
  for _ = 1, SAMPLES do
    local path = randomPath(run.board, rng, maxLen, run.startCell)
    local b = Board.copy(run.board)
    Board.applyPath(b, path)
    local res = Board.resolve(b, rng, { noSkyfall = true })
    local s = scoreCombos(run, res.combos, goal)
    if not bestScore or s > bestScore then best, bestScore = path, s end
  end
  return best
end

local function incomingThisTurn(run)
  local dmg = 0
  for _, e in ipairs(run.enemies) do
    if not e.dead and e.cd <= 1 and e.intent and e.intent.action == "attack" then
      dmg = dmg + e.intent.amount * (e.intent.hits or 1)
    end
  end
  return dmg
end

local function useActives(db)
  local run = db.run
  for slot = 1, #run.team do
    run = db.run
    if not run then return end
    local m = run.team[slot]
    if ns.Skills.canUse(run, slot) then
      local def = ns.Actives[m.active]
      -- Does it also create orbs of the colour it converts Blight into (Mine Gems)? Not Heal (Haul).
      local spawns = {}
      for _, e in ipairs(def.effects) do if e.kind == "spawn" and e.type ~= "heal" then spawns[e.type] = true end end
      local frac = run.hp / run.maxHp
      local incoming = incomingThisTurn(run)
      local use = true
      -- #105 (SKILL_GATE): nil while no heal or cleanse effect has spoken, then whether any of them wants the press.
      local rescue
      local function gate(ok)
        if SKILL_GATE_ANY then rescue = rescue or ok else use = use and ok end
      end
      for _, e in ipairs(def.effects) do
        if e.kind == "heal" or e.kind == "healPct" then gate(frac < 0.55)
        elseif e.kind == "shield" then use = use and incoming >= run.hp * 0.3
        elseif e.kind == "delay" then use = use and incoming > 0
        elseif e.kind == "cure" then use = use and (run.status.poison ~= nil or frac < 0.55)
        elseif e.kind == "cleanse" then gate((Board.counts(run.board).blight or 0) >= 3 or run.status.poison ~= nil)
        elseif e.kind == "convert" and e.from == "poison" then -- #95: rides along with the skill's other effects, no gate
        elseif e.kind == "convert" then
          local counts = Board.counts(run.board)
          local from = type(e.from) == "table" and e.from or { e.from }
          local n = 0
          for _, t in ipairs(from) do n = n + (counts[t] or 0) end
          -- Blight -> X that also creates X orbs (Mine Gems) is always worth it; the gates below wait
          -- for enough orbs to convert.
          if not (e.from == "blight" and spawns[e.to]) then
            if e.from == "heal" or e.to ~= "heal" then use = use and n >= 3 end
            if e.from == "heal" then use = use and frac > 0.6 end
            if e.from == "blight" then use = use and (n >= 2 or frac < 0.6) end
            -- Shadow -> Heal (Dark Mending, Revision 5): spends attack orbs, so only when hurt and
            -- there are enough to matter.
            if e.to == "heal" and e.from ~= "blight" then use = use and n >= 4 and frac < 0.6 end
          end
        elseif e.kind == "reroll" then use = use and true
        elseif e.kind == "buff" then use = use and Combat.alive(run) > 0
        end
      end
      if rescue == false then use = false end
      -- Board mechanics (Blackfathom, Gnomeregan): these decide on their own, whatever the other effects say.
      for _, e in ipairs(def.effects) do
        if e.kind == "drain" then
          local n = 0
          for _ in pairs(run.board.fx or {}) do n = n + 1 end
          use = n >= 6
        elseif e.kind == "defuse" then
          local n, soon = 0, false
          for _, m in pairs(run.board.meta or {}) do n = n + 1; if (m.fuse or 9) <= 1 then soon = true end end
          use = n >= 2 or soon
        end
      end
      if use then Game.useActive(db, slot) end
    end
  end
end

------------------------------------------------------------------------ runner

-- What the profile has seen in the Book on the way to a row's dungeon (#62: the adventurers are drawn from it): every
-- enemy and recruit of the dungeons before it on the normal path, and of the dungeon itself for an Elwynn row (the
-- tutorial run met them) and a Heroic one (it needs a clear). The Proving Grounds follow Shadowfang.
local SEEN_PATH = { "elwynn", "westfall", "deadmines", "shadowfang", "blackfathom", "gnomeregan" }
-- #69: the chain with Ragefire Chasm and the Stockade, for their own rows only. SEEN_PATH stays as it was, so every
-- older row keeps the adventurers it drew before the two dungeons were inserted.
local SEEN_PATH_69 = { "elwynn", "westfall", "ragefire", "deadmines", "shadowfang", "blackfathom", "stockade", "gnomeregan" }
-- #76: the chain with Wailing Caverns too, for its own rows only (the older rows keep their paths).
local SEEN_PATH_76 = { "elwynn", "westfall", "ragefire", "deadmines", "shadowfang", "wailing_caverns", "blackfathom",
  "stockade", "gnomeregan" }
-- #77: only the Kraul rows use the inserted chain as their arrival history. Wave 7 merge: it stays without Wailing
-- Caverns, so the Kraul rows keep the adventurers #77 measured them with.
local KRAUL_PATH = { "elwynn", "westfall", "ragefire", "deadmines", "shadowfang", "blackfathom", "stockade", "razorfen_kraul" }
-- #85: the Scarlet rows arrive through the whole chain, Gnomeregan and the wings before theirs.
local SCARLET_PATH = { "elwynn", "westfall", "ragefire", "deadmines", "shadowfang", "wailing_caverns", "blackfathom",
  "stockade", "razorfen_kraul", "gnomeregan", "scarlet_graveyard", "scarlet_library", "scarlet_armory", "scarlet_cathedral" }
local function seeArrival(p, cfg)
  local stop = cfg.dungeon == "proving_grounds" and "blackfathom" or cfg.dungeon
  local inclusive = cfg.heroic or cfg.dungeon == "elwynn"
  if cfg.endgame then inclusive = false end -- #92: use the same arrival helper pool in Normal and Heroic.
  local path = (cfg.dungeon == "ragefire" or cfg.dungeon == "stockade") and SEEN_PATH_69 or SEEN_PATH
  if cfg.dungeon == "wailing_caverns" then path = SEEN_PATH_76 end
  if cfg.dungeon == "razorfen_kraul" then path = KRAUL_PATH end
  if (cfg.dungeon or ""):find("^scarlet_") then path = SCARLET_PATH end -- #85
  -- #86: only the new rows see the full chain at their arrival.
  if cfg.dungeon == "razorfen_downs" or cfg.dungeon == "uldaman" then path = ns.DungeonOrder end
  if cfg.dungeon == "zul_farrak" or cfg.dungeon == "maraudon" then path = ns.DungeonOrder end -- #91 likewise
  if cfg.dungeon == "sunken_temple" or cfg.dungeon == "blackrock_depths" then path = ns.DungeonOrder end -- #92
  for _, d in ipairs(path) do
    if d == stop and not inclusive then break end
    for _, spec in ipairs(ns.Dungeons[d].floors) do
      local keys = { spec.boss, spec.elite }
      for _, k in ipairs(spec.adds or {}) do keys[#keys + 1] = k end
      for _, k in ipairs(spec.pool or {}) do keys[#keys + 1] = k end
      for _, k in pairs(keys) do
        local e = ns.Enemies[k]
        if e then ns.Profile.markSeen(p, e.recruit) end
        ns.Profile.markSeen(p, k)
      end
    end
    if d == stop then break end
  end
end

local function setupDb(starter, level, dungeonKey, helper, roster, evolve, heroic, keep, evolveAll, endgame, late)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter)
  db.profile.tutorial.drag = true
  if roster then
    local p = db.profile
    p.collection, p.teams[1], p.nextUid = {}, {}, 1
    for i, key in ipairs(roster) do p.teams[1][i] = ns.Profile.addCreature(p, key, 0) end
  elseif helper then
    -- The recruit is the squad's fifth own member (#62; it was the slot-5 helper before).
    local uid = ns.Profile.addCreature(db.profile, helper, 0)
    db.profile.teams[1][5] = uid
  end
  -- keep (the opt-in "smallteam" rows): only the first `keep` own slots stay on the team.
  if keep then
    for slot = keep + 1, ns.Profile.TEAM_SIZE do db.profile.teams[1][slot] = nil end
  end
  -- After the roster: a roster's leader evolves too ("worgen*": Packleader Nandos).
  if evolve then
    local lead = db.profile.collection[db.profile.teams[1][1]]
    lead.key = ns.Creatures[lead.key].evolvesTo or lead.key
  end
  -- #85 (the level-30-plus rows): every own member takes its one evolution, as the economy model's teams have by
  -- Gnomeregan (evolved starters are 3-star, cap 40), so a row at L37 is not a team of 2-stars capped at 30.
  if evolveAll then
    for slot = 2, ns.Profile.TEAM_SIZE do
      local e = db.profile.collection[db.profile.teams[1][slot] or -1]
      local c = e and ns.Creatures[e.key]
      if c and c.evolvesTo and not c.evolutionChoices then e.key = c.evolvesTo end
    end
  end
  -- Wave 10: the endgame rows (#91's `limit`, #92's `endgame`) take a squad's late step (`evolveAtCap`: the Candle Guard's
  -- Candle Captain, Content/Evolutions.lua; #95: the Shire Steward's Shire Marshal from level 45), as the economy model's
  -- team does after Uldaman. No other row has `late`.
  if late then
    for slot = 2, ns.Profile.TEAM_SIZE do
      local e = db.profile.collection[db.profile.teams[1][slot] or -1]
      local c = e and ns.Creatures[e.key]
      -- #95: only once the row's level reaches the step (the Shire Steward's at 45; the Guard's 40 is under every row).
      if c and c.evolveAtCap and level >= ns.Progression.evolveLevel(e.key) then e.key = c.evolvesTo end
    end
  end
  for _, e in pairs(db.profile.collection) do
    local cap = ns.Creatures[e.key].maxLevel
    if endgame and level > cap then e.limitBreak = math.min(10, math.ceil((level - cap) / 5) * 5) end -- #92
    e.level = math.min(level, cap + (e.limitBreak or 0))
  end
  for _, k in ipairs(ns.DungeonOrder) do
    db.profile.dungeons[k] = db.profile.dungeons[k] or { clears = 0 }
    db.profile.dungeons[k].unlocked = true
    if heroic then -- Heroic needs the Cleared medal (and has cleared the dungeon before)
      db.profile.dungeons[k].clears = math.max(1, db.profile.dungeons[k].clears or 0)
      db.profile.medals[k] = { cleared = true }
    end
    -- #64: the main stage opens once its lead-up stages are cleared. Only their records are written, never `clears`,
    -- so a main-stage row is still its dungeon's first clear (the boss drop, no materials) and plays as before.
    ns.Stages.markCleared(db.profile.dungeons[k], k)
  end
  seeArrival(db.profile, { dungeon = dungeonKey, heroic = heroic, endgame = endgame })
  return db
end

-- How well a helper's leader skill suits the team (#62), the way a player reads the picker: for each member (the helper
-- too), the product of the skill's ATK and HP multipliers that reach it (a conditional one counted at its first tier,
-- as if met). Higher is better.
local function helperFit(db, rec)
  local def = ns.Leaders[ns.Creatures[rec.key].leader]
  local members = ns.Run.teamMembers(db.profile, nil, ns.Helpers.sanitize(rec))
  local total = 0
  for _, m in ipairs(members) do
    local v = 1
    for _, e in ipairs(def and def.effects or {}) do
      if e.kind == "stat" and ns.Skills.matches(e, m) then
        v = v * (e.atk or 1) * (e.hp or 1)
      elseif ns.Skills.CONDITIONAL[e.kind] and e.atk
        and ns.Skills.matches({ family = e.family, families = e.families, attr = e.forAttr }, m) then
        v = v * e.atk
      end
    end
    total = total + v
  end
  return total
end

-- The adventurer a row borrows on run k (#62): the day's three for the dungeon (a fixed seed, day k, so the rows
-- average over many draws), and of those the best fit (the first on a tie). nil with NOADV=1.
local ADV_SEED = 4242
local function adventurerFor(db, cfg, k)
  if NOADV or cfg.noadv then return nil end
  db.profile.adventurers = { seed = ADV_SEED, day = k }
  local best, bestFit
  for _, rec in ipairs(ns.Helpers.adventurers(db.profile, cfg.dungeon, cfg.heroic and { heroic = true } or nil)) do
    local f = helperFit(db, rec)
    if not bestFit or f > bestFit + 1e-9 then best, bestFit = rec, f end
  end
  return best
end

-- Sets every collection entry's unlock count for the AWOKEN mode (#54). After setupDb, so an evolved leader is
-- capped at its new form's list like Game.evolve does.
local arrivalCounts -- defined below the configurations
local function applyAwoken(db, cfg)
  local p = db.profile
  local n = tonumber(AWOKEN)
  local counts = (AWOKEN == "arrival" and not cfg.heroic) and arrivalCounts(db, cfg) or nil
  for _, uid in ipairs(ns.Profile.uids(p)) do
    local e = p.collection[uid]
    if counts then e.awoken = counts[uid] or 0
    elseif n then e.awoken = n
    else e.awoken = nil end
    ns.Awoken.repair(e)
  end
end

local function pad(s, n) s = tostring(s); return s .. string.rep(" ", math.max(0, n - #s)) end
local function f1(x) return string.format("%.1f", x) end

-- A realistic helper per squad and dungeon: a recruit from an earlier dungeon whose leader skill
-- helps that squad (Kobold Miner: x2 at a 5+ Fire combo; Water Elemental: Frost x2 at 4+ combos).
local HELPERS = {
  westfall = { murloc = "kobold_miner", kobold = "kobold_miner", peon = "kobold_miner" },
  deadmines = { murloc = "water_elemental", kobold = "kobold_miner", peon = "kobold_miner" },
  -- Revision 5: helpers that are not capped below the level band (the Kobold Miner is 1-star, cap 15).
  -- Water Elemental: Frost x2 at 4+ combos; Black Whelp: x2 at a 5+ orb combo (Kobold Fire, Peon rainbow).
  shadowfang = { murloc = "water_elemental", kobold = "black_whelp", peon = "black_whelp" },
  blackfathom = { murloc = "water_elemental", kobold = "black_whelp", peon = "black_whelp" },
  -- Revision 7.1: the Whelp's x2 needs one 5-orb match, which fights Work Complete!'s many-colour matches (a Peon squad
  -- with it won 57% here and 29% in Heroic). The Twilight Acolyte (Dark Devotion: Shadow and Holy ATK x1.5, two of the
  -- squad's colours) is a Blackfathom recruit, so it is in hand by Gnomeregan.
  gnomeregan = { murloc = "water_elemental", kobold = "black_whelp", peon = "twilight_acolyte" },
  -- #69: Ragefire Chasm comes right after Westfall, so its helpers are the Deadmines' (Westfall recruits); the Stockade
  -- comes after Blackfathom Deeps, so its helpers are Gnomeregan's (the Acolyte is a Blackfathom recruit).
  ragefire = { murloc = "water_elemental", kobold = "kobold_miner", peon = "kobold_miner" },
  stockade = { murloc = "water_elemental", kobold = "black_whelp", peon = "twilight_acolyte" },
  -- #76: Wailing Caverns comes right after Shadowfang Keep, so its helpers are Shadowfang's.
  wailing_caverns = { murloc = "water_elemental", kobold = "black_whelp", peon = "black_whelp" },
}
-- Heroic helpers that differ from the normal dungeon's: Heroic needs the Cleared medal, so the dungeon's own recruits are
-- in the collection by then. Blackfathom's normal row keeps the Whelp (the Acolyte would make it 88%, and it is only a
-- 15% drop on the floor that first needs it).
local HEROIC_HELPERS = {
  blackfathom = { peon = "twilight_acolyte" },
}

-- Tuning knob (Revision 7.1): HELPER="gnomeregan.peon=ghamoo_ra,blackfathom.peon=twilight_acolyte" swaps the helper
-- a squad is lent in those dungeons, for this process only (to test whether a low row is the helper's fault).
for d, s, k in (os.getenv("HELPER") or ""):gmatch("(%a+)%.(%a+)=([%w_]+)") do
  if HELPERS[d] then HELPERS[d][s] = k end
  if HEROIC_HELPERS[d] then HEROIC_HELPERS[d][s] = k end
end

local ROSTERS = {
  elemental = { "fire_elemental", "harvest_golem", "water_elemental", "riverpaw_mystic", "earth_elemental" },
  -- Revision 5: a team of the Shadowfang recruits (Nandos leads, the Moonwalker helps).
  worgen = { "wolf_master_nandos", "shadowfang_darksoul", "tormented_spirit", "forsaken_gravedigger", "shadowfang_moonwalker" },
  -- Blackfathom: Gelihast leads the Murloc squad with the Tidecaller as helper (the late-game Murloc home).
  gelihast = { "gelihast", "murloc_oracle", "murloc_forager", "murloc_coastrunner", "murloc_tidecaller" },
  -- The same comparison as murloc*+helper (the squad's members and its Water Elemental helper) with Gelihast leading
  -- instead of the Tidecaller: does the new leader beat the evolved one on equal terms?
  gelihastw = { "gelihast", "murloc_forager", "murloc_oracle", "murloc_coastrunner", "water_elemental" },
  -- Gnomeregan: Thermaplugg leads gnomes and machines (the Gnome Tinker counts), Electrocutioner 6000 helps.
  gnomes = { "mekgineer_thermaplugg", "mechano_tank", "leper_gnome", "gnome_tinker", "electrocutioner_6000" },
}

local CONFIGS = {}
local MEDALS = FILTER == "medals"
-- Score-ranked dungeon (#38): FILTER "ranked" plays the Proving Grounds with the teams a player has when it opens (a Shadowfang
-- clear): each squad with its Shadowfang helper, plain and evolved, and the worgen* roster, at levels 19 to 22. It prints the pooled
-- score percentiles of the wins, the numbers the S/A/B thresholds (Content/Dungeons.lua, ranked.ranks) are set from.
local RANKED = FILTER == "ranked"
-- #93: FILTER "tournament" plays ten weeks of the Ranking Tournament (from the week of 2025-11-25) with the Proving Grounds'
-- teams (each squad with its Shadowfang helper, plain and evolved, and the worgen roster) at levels 20 and 24. A team the
-- week's rule bars is skipped ("barred"). Each row also prints its wins' scores ("scores:"), for the grade thresholds
-- (Content/Tournament.lua, ns.TournamentGrades): bash tools/sim/par.sh 30 160 tournament | python tools/sim/tournament_scores.py
local TOURNAMENT = FILTER == "tournament"
local HEROIC = FILTER ~= nil and FILTER:find("heroic", 1, true) ~= nil
-- Heroic (Revision 4): two levels per dungeon inside the DESIGN band (Elwynn 8-10, Westfall 12-14,
-- Deadmines 16-18), every squad with a helper it could own by then (the Deadmines helpers: Water
-- Elemental for Murlocs, Kobold Miner otherwise), with the starter leader and, from the evolve level
-- on, its evolved form ("*").
local HEROIC_LEVELS = { elwynn = { 8, 10 }, westfall = { 12, 14 }, deadmines = { 16, 18 }, shadowfang = { 20, 22 },
  blackfathom = { 24, 25 }, gnomeregan = { 31 } } -- #83: Gnomeregan's Heroic moved with it (25 before)
-- #69: the inserted dungeons' Heroic levels. Their rows come after every other Heroic row, so those keep their order.
local HEROIC_LEVELS_69 = { ragefire = { 14, 16 }, stockade = { 26 } } -- #83: the Stockade's Heroic moved with it (25)
-- #76: Wailing Caverns' Heroic rows come after #69's, so every older row keeps its place.
local HEROIC_LEVELS_76 = { wailing_caverns = { 22, 24 } }
-- #86: late recruits for both new dungeons. The Kobold and Peon squads bring earlier boss recruits.
local LATE_DUNGEONS = { "razorfen_downs", "uldaman" }
local LATE_RECRUIT = { murloc = "water_elemental", kobold = "mekgineer_thermaplugg", peon = "edwin_vancleef" }
-- #92: append to either table so the existing rows keep their order and seeds.
local function appendEndgame(heroicsOnly)
  for _, dungeon in ipairs({ "sunken_temple", "blackrock_depths" }) do
    for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
      local function add(level, stage, heroic)
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = dungeon, stage = stage, heroic = heroic,
          level = level, helper = LATE_RECRUIT[starter], evolve = true, evolveAll = true, endgame = true }
      end
      if not heroicsOnly then
        for _, st in ipairs(ns.Stages.list(dungeon)) do add(st.recommended, not st.main and st.key or nil) end
      end
      add(ns.Dungeons[dungeon].heroic.recommended, nil, true)
    end
  end
end
local HEROIC_ORDER = {}
for _, d in ipairs(ns.DungeonOrder) do
  if not HEROIC_LEVELS_69[d] and not HEROIC_LEVELS_76[d] then HEROIC_ORDER[#HEROIC_ORDER + 1] = d end
end
for _, d in ipairs({ "ragefire", "stockade" }) do HEROIC_ORDER[#HEROIC_ORDER + 1] = d; HEROIC_LEVELS[d] = HEROIC_LEVELS_69[d] end
for _, d in ipairs({ "wailing_caverns" }) do HEROIC_ORDER[#HEROIC_ORDER + 1] = d; HEROIC_LEVELS[d] = HEROIC_LEVELS_76[d] end
if HEROIC then
  for _, d in ipairs(HEROIC_ORDER) do
    -- Revision 9: a dungeon without a Heroic version (the ranked Proving Grounds) has no levels here.
    for _, level in ipairs(HEROIC_LEVELS[d] or {}) do
      for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
        -- an evolved leader only where it could be evolved (Progression.evolveLevel, 12)
        local lead = ns.Starters[starter].leader
        local canEvolve = level >= ns.Progression.evolveLevel(lead)
        for _, evolve in ipairs({ false, true }) do
          if canEvolve or not evolve then
            CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = d, level = level, heroic = true,
              helper = (HEROIC_HELPERS[d] and HEROIC_HELPERS[d][starter])
                or (ns.Dungeons[d].hard and HELPERS[d] or HELPERS.deadmines)[starter], evolve = evolve or nil }
          end
        end
      end
    end
  end
  for _, dungeon in ipairs(LATE_DUNGEONS) do
    for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
      CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = dungeon, heroic = true,
        level = ns.Dungeons[dungeon].heroic.recommended, helper = LATE_RECRUIT[starter], evolve = true }
    end
  end
  appendEndgame(true)
elseif RANKED then
  for _, level in ipairs({ 19, 20, 21, 22 }) do
    for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
      for _, evolve in ipairs({ false, true }) do
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = "proving_grounds", level = level,
          helper = HELPERS.shadowfang[starter], evolve = evolve or nil }
      end
    end
    CONFIGS[#CONFIGS + 1] = { starter = "peon", roster = ROSTERS.worgen, name = "worgen", dungeon = "proving_grounds",
      level = level, evolve = true }
  end
  FILTER = nil
elseif TOURNAMENT then
  local week0 = ns.Tournament.week(nil, 1764072000).id
  -- #95: TOURNAMENT_RULE="noFire" plays all ten weeks under that rule (any Progression.RESTRICTIONS id, or "open"), so each
  -- rule's grade rates come from the same ten dungeons as the open weeks'. The week's cached build carries it, so the run's
  -- Start check and stamp agree with the sim's trimming.
  local forced = os.getenv("TOURNAMENT_RULE")
  if forced then
    for w = week0, week0 + 9 do
      ns.Tournament.build(w).rule = ns.Tournament.rule(forced) or { id = forced, name = forced, text = forced }
    end
  end
  for w = week0, week0 + 9 do
    local now = 1764072000 + (w - week0) * 604800
    for _, level in ipairs({ 20, 24 }) do
      for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
        for _, evolve in ipairs({ false, true }) do
          CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = "tournament", arrive = "proving_grounds", level = level,
            helper = HELPERS.shadowfang[starter], evolve = evolve or nil, tournament = w, now = now }
        end
      end
      CONFIGS[#CONFIGS + 1] = { starter = "peon", roster = ROSTERS.worgen, name = "worgen", dungeon = "tournament",
        arrive = "proving_grounds", level = level, evolve = true, tournament = w, now = now }
    end
  end
  FILTER = nil
elseif MEDALS then
  -- Each dungeon at its recommended level: every squad alone and with its helper (Elwynn: alone).
  for _, d in ipairs(ns.DungeonOrder) do
    local level = ns.Dungeons[d].recommended
    for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
      CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = d, level = level }
      if HELPERS[d] then
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = d, level = level, helper = HELPERS[d][starter] }
      end
      -- Revision 5: by Shadowfang every starter leader can be evolved (the Deadmines trophy is in hand).
      if ns.Dungeons[d].hard then
        -- #83: Razorfen Kraul (#77) has no HELPERS entry (its rows borrow Gnomeregan's), which stopped this table there.
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = d, level = level, helper = (HELPERS[d] or HELPERS.gnomeregan)[starter],
          evolve = true }
      end
    end
  end
  FILTER = nil
else
  for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
    for _, c in ipairs({
      { "elwynn", 1 }, { "elwynn", 3 },
      { "westfall", 4 }, { "westfall", 6 }, { "westfall", 7 }, { "westfall", 8 },
      { "deadmines", 9 }, { "deadmines", 12 }, { "deadmines", 14 },
    }) do
      CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = c[1], level = c[2] }
    end
    for _, c in ipairs({ { "westfall", 6 }, { "deadmines", 12 } }) do
      CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = c[1], level = c[2], helper = HELPERS[c[1]][starter] }
    end
  end
  for _, name in ipairs({ "elemental" }) do
    for _, c in ipairs({ { "westfall", 6 }, { "deadmines", 12 } }) do
      CONFIGS[#CONFIGS + 1] = { starter = "peon", roster = ROSTERS[name], name = name, dungeon = c[1], level = c[2] }
    end
  end
  -- Revision 5: Shadowfang Keep (recommended 18). Each squad alone at 18, with its helper at 16/18/20, and
  -- with its evolved leader ("*", evolve level 12) and helper at 16/18/20; then the worgen roster.
  for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
    CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = "shadowfang", level = 18 }
    for _, evolve in ipairs({ false, true }) do
      for _, level in ipairs({ 16, 18, 20 }) do
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = "shadowfang", level = level,
          helper = HELPERS.shadowfang[starter], evolve = evolve or nil }
      end
    end
  end
  -- The worgen roster with Wolf Master Nandos, then with Packleader Nandos ("worgen*", Arugal's staff).
  for _, evolve in ipairs({ false, true }) do
    for _, level in ipairs({ 16, 18, 20 }) do
      CONFIGS[#CONFIGS + 1] = { starter = "peon", roster = ROSTERS.worgen, name = "worgen", dungeon = "shadowfang", level = level,
        evolve = evolve or nil }
    end
  end
  -- Blackfathom Deeps (recommended 22) and Gnomeregan (30 since #83; 24 before): each squad with its helper, its leader
  -- plain at the recommended level and evolved two levels either side; then the new recruit rosters.
  for _, dl in ipairs({ { "blackfathom", { 20, 22, 24 } }, { "gnomeregan", { 28, 30, 32 } } }) do
    local d, levels = dl[1], dl[2]
    for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
      CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = d, level = levels[2], helper = HELPERS[d][starter] }
      for _, level in ipairs(levels) do
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = d, level = level, helper = HELPERS[d][starter], evolve = true }
      end
    end
    for _, name in ipairs({ "worgen", "gelihast", "gelihastw", "gnomes" }) do
      for _, level in ipairs({ levels[2], levels[3] }) do
        CONFIGS[#CONFIGS + 1] = { starter = "peon", roster = ROSTERS[name], name = name, dungeon = d, level = level,
          evolve = (name == "worgen") or nil }
      end
    end
  end
  -- #64: the lead-up stages (Core/Stages.lua), after every row above so those rows keep their numbers. Each squad at the
  -- stage's recommended level, with the team the dungeon's own rows use: Elwynn and Westfall plain, the Deadmines with
  -- its helper, Shadowfang and later evolved with a helper. A stage is a first clear. Labels read "stage:<key>" (the
  -- filter "stage" picks them alone): bash tools/sim/par.sh 30 160 stage.
  local STAGE_TEAM = { elwynn = "plain", westfall = "plain", deadmines = "helper", shadowfang = "evolved",
    blackfathom = "evolved", gnomeregan = "evolved" }
  for _, d in ipairs(ns.DungeonOrder) do
    for _, st in ipairs(ns.Stages.list(d)) do
      if not st.main and STAGE_TEAM[d] then
        for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
          local team = STAGE_TEAM[d]
          CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = d, stage = st.key, level = st.recommended,
            helper = team ~= "plain" and HELPERS[d][starter] or nil, evolve = team == "evolved" or nil }
        end
      end
    end
  end
  -- #69: Ragefire Chasm (recommended 9, between Westfall and the Deadmines) and the Stockade (23, between Blackfathom
  -- and Gnomeregan), after every row above so those rows keep their numbers. Ragefire: each squad alone at 9 and with
  -- its recruit (a Westfall one) at 8 / 9 / 10. The Stockade: each squad with its helper, its leader plain at 23 and
  -- evolved at 22 / 23 / 24. Then their lead-up stages, at the stage's level with the team the dungeon's rows use.
  -- Filter "ragefire|stockade" picks them alone.
  for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
    CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = "ragefire", level = 9 }
    for _, level in ipairs({ 8, 9, 10 }) do
      CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = "ragefire", level = level, helper = HELPERS.ragefire[starter] }
    end
  end
  for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
    -- #83: the Stockade moved to 24 (23 before), its rows with it.
    CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = "stockade", level = 24, helper = HELPERS.stockade[starter] }
    for _, level in ipairs({ 23, 24, 25 }) do
      CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = "stockade", level = level, helper = HELPERS.stockade[starter],
        evolve = true }
    end
  end
  for _, dt in ipairs({ { "ragefire", "helper" }, { "stockade", "evolved" } }) do
    local d, team = dt[1], dt[2]
    for _, st in ipairs(ns.Stages.list(d)) do
      if not st.main then
        for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
          CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = d, stage = st.key, level = st.recommended,
            helper = HELPERS[d][starter], evolve = team == "evolved" or nil }
        end
      end
    end
  end
  -- #67: the daily dungeons (Core/Daily.lua), after the stage rows. Each tier at its recommended level with the team a
  -- player brings when it opens: Lesser (a Westfall clear) like the Deadmines' stage rows (plain leader, helper), Greater
  -- (a Shadowfang clear) like the Forgotten Pool's (evolved leader, helper). `arrive` is the dungeon whose arrival model
  -- (the Book seen, the adventurers, the awakenings) the row uses; `now` is a clock on the daily's own weekday (the
  -- Faire outside its week, so x2 creature XP). Labels read "daily:<key>" (the filter "daily" picks them alone).
  local DAILY_MON = 1795392000 + 18 * 3600   -- 2026-11-23 18:00 UTC, a Monday after the reset
  for _, key in ipairs(ns.DailyOrder or {}) do
    local spec = ns.DailyDungeons[key]
    for _, tier in ipairs({ "lesser", "greater" }) do
      local arrive = tier == "lesser" and "deadmines" or "blackfathom"
      for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = spec.tiers[tier], daily = true, arrive = arrive,
          level = ns.Dungeons[spec.tiers[tier]].recommended, now = DAILY_MON + (spec.weekday - 1) * 86400,
          helper = HELPERS[arrive][starter], evolve = tier == "greater" or nil }
      end
    end
  end
  -- #70: the zones (Core/Zones.lua), after every row above so those rows keep their numbers. Each stage at its
  -- recommended level with the team of the chain dungeon at that level (`arrive`: its Book, adventurers and awakenings),
  -- so "easier than or equal to the main dungeon at that level" compares row to row: Loch Modan and Silverpine open with
  -- Elwynn, and their L6 and L8 stages are played as Westfall's rows are (each squad alone), their L10 last stage as
  -- Ragefire's (with its Westfall recruit); Redridge opens with Ragefire and is played as the Deadmines' rows are (with
  -- its Deadmines recruit). Labels read "zone:<stage>" (the zone's key for its last stage); the filter "zone:" picks them.
  -- Part B's Duskwood and the Wetlands (both open after the Deadmines) are played by a player who has reached Shadowfang
  -- and Blackfathom Deeps: evolved leader and that dungeon's helper on every stage.
  local ZONE_TEAM = { loch_modan = { arrive = "westfall", helper = "ragefire", helperFrom = 9 },
    silverpine = { arrive = "westfall", helper = "ragefire", helperFrom = 9 },
    redridge = { arrive = "deadmines", helper = "deadmines", helperFrom = 1 },
    duskwood = { arrive = "shadowfang", helper = "shadowfang", helperFrom = 1, evolve = true },
    wetlands = { arrive = "blackfathom", helper = "blackfathom", helperFrom = 1, evolve = true } }
  for _, z in ipairs(ns.Zones.order()) do
    local t = ZONE_TEAM[z]
    for _, st in ipairs(t and ns.Stages.list(z) or {}) do
      local helped = st.recommended >= t.helperFrom
      for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = z, zone = true, stage = (not st.main) and st.key or nil,
          level = st.recommended, arrive = t.arrive, helper = helped and HELPERS[t.helper][starter] or nil,
          evolve = t.evolve }
      end
    end
  end
  -- #73: the holiday events (Core/Events.lua), after every row above so those rows keep their numbers. Each stage at its
  -- recommended level with the team a player brings to that level: the L9 stage like a Lesser daily (the Deadmines'
  -- stage teams, plain leader and helper), the L14 stage like Shadowfang's Courtyard (evolved leader, Shadowfang helper)
  -- and the L20 last stage like a Greater daily (the Forgotten Pool's evolved teams). `now` is a day inside the window.
  -- Labels read "event:<stage>" (the event dungeon's key for its last stage); the filter "event:" picks them.
  local EVENT_DAY = { hallows_end = { 2026, 10, 25 }, winter_veil = { 2026, 12, 20 }, lunar_festival = { 2027, 2, 10 } }
  local EVENT_TEAM = { { arrive = "deadmines" }, { arrive = "shadowfang", evolve = true },
    { arrive = "blackfathom", evolve = true } }
  for _, key in ipairs(ns.EventOrder or {}) do
    local spec, d = ns.EventDefs[key], EVENT_DAY[key]
    -- #94: the six later holidays have their own rows at the end of this table, so these keep their numbers.
    local now = d and ns.Events._dayOf(d[1], d[2], d[3]) * 86400 + 18 * 3600
    for i, st in ipairs(d and ns.Stages.list(spec.dungeon) or {}) do
      local t = EVENT_TEAM[i]
      for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = spec.dungeon, event = true, stage = (not st.main) and st.key or nil,
          level = st.recommended, arrive = t.arrive, helper = HELPERS[t.arrive][starter], evolve = t.evolve, now = now }
      end
    end
  end
  -- #76: Wailing Caverns (recommended 20, between Shadowfang Keep and Blackfathom Deeps), after every row above so those
  -- rows keep their numbers. Each squad with its helper, its leader plain at 20 and evolved at 18 / 20 / 22 (the target
  -- is the evolved row at 20, like its neighbours'); then the lead-up stages at their levels, evolved with the helper.
  -- Filter "wailing_caverns|cavern_mouth|serpent_pools|fanglords_den" picks them alone.
  for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
    CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = "wailing_caverns", level = 20,
      helper = HELPERS.wailing_caverns[starter] }
    for _, level in ipairs({ 18, 20, 22 }) do
      CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = "wailing_caverns", level = level,
        helper = HELPERS.wailing_caverns[starter], evolve = true }
    end
  end
  for _, st in ipairs(ns.Stages.list("wailing_caverns")) do
    if not st.main then
      for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = "wailing_caverns", stage = st.key, level = st.recommended,
          helper = HELPERS.wailing_caverns[starter], evolve = true }
      end
    end
  end
  -- #77: append rows so the baseline keeps its order and teams. The Barrens spans the Deadmines' level band.
  for _, z in ipairs({ "durotar", "barrens" }) do
    local arrive = z == "durotar" and "westfall" or "deadmines"
    for _, st in ipairs(ns.Stages.list(z)) do
      for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = z, zone = true, stage = not st.main and st.key or nil,
          level = st.recommended, arrive = arrive, helper = z == "barrens" and HELPERS[arrive][starter] or nil }
      end
    end
  end
  for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
    local helper = HELPERS.gnomeregan[starter]
    for _, st in ipairs(ns.Stages.list("razorfen_kraul")) do
      CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = "razorfen_kraul", stage = not st.main and st.key or nil,
        level = st.recommended, helper = helper, evolve = true }
    end
    CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = "razorfen_kraul", heroic = true,
      level = ns.Dungeons.razorfen_kraul.heroic.recommended, helper = helper, evolve = true } -- #83: 28 (25 before)
  end
  -- #85: the Scarlet Monastery's four wings, after every row above so those rows keep their numbers. The team carries
  -- the level-30-plus band (docs/research/pad_difficulty.md): every own member evolved ("*e": the leader to its trophy
  -- form, the rest to their one form, as the economy model's teams are by Gnomeregan) with Gnomeregan's helper and an
  -- adventurer. Each wing: its lead-up stages at their level, the main stage one level either side of its own, the
  -- main stage with only the leader evolved ("*", the 2-stars capped at 30), and the Heroic. Filter "scarlet|stage:"
  -- with the stage keys (bash tools/sim/par.sh 30 160 "scarlet|chapel_graves|torture_chamber|hound_gallery|the_stacks|training_grounds|chapel_gardens|inquisitors_cell").
  for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
    local helper = HELPERS.gnomeregan[starter]
    for _, wing in ipairs({ "scarlet_graveyard", "scarlet_library", "scarlet_armory", "scarlet_cathedral" }) do
      local d = ns.Dungeons[wing]
      for _, st in ipairs(ns.Stages.list(wing)) do
        if not st.main then
          CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = wing, stage = st.key, level = st.recommended,
            helper = helper, evolve = true, evolveAll = true }
        end
      end
      for _, dl in ipairs({ -1, 0, 1 }) do
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = wing, level = d.recommended + dl, helper = helper,
          evolve = true, evolveAll = true }
      end
      CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = wing, level = d.recommended, helper = helper, evolve = true }
      CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = wing, heroic = true, level = d.heroic.recommended,
        helper = helper, evolve = true, evolveAll = true }
    end
  end
  -- #86: append each stage and Heroic. Leave every older row's index and encounter seed alone.
  -- Wave 9 integration: every own member evolved (`evolveAll`, #85's convention for the level-30-plus band). With the
  -- leader alone evolved, the Kobold squad fielded its 1-star Vermin at its cap of 15 in a level-38 dungeon.
  for _, dungeon in ipairs(LATE_DUNGEONS) do
    for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
      local helper = LATE_RECRUIT[starter]
      for _, st in ipairs(ns.Stages.list(dungeon)) do
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = dungeon, stage = not st.main and st.key or nil,
          level = st.recommended, helper = helper, evolve = true, evolveAll = true }
      end
      CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = dungeon, heroic = true,
        level = ns.Dungeons[dungeon].heroic.recommended, helper = helper, evolve = true, evolveAll = true }
    end
  end
  -- #88: the zones for levels 25 to 40, appended so every row above keeps its numbers. Each stage at its recommended
  -- level, played by a player who has just cleared the zone's opener (`arrive`: its Book, adventurers and awakenings),
  -- evolved leader and that dungeon's helper (the Kraul borrows Gnomeregan's, as its own rows do). "Easier than or equal
  -- to the chain at that level" compares with the Stockade's, the Kraul's and Gnomeregan's evolved rows; past
  -- Gnomeregan L32 there is no chain row at this base. Their labels read "zone:<stage>" like the other zones'; the filter
  -- "zone:eastern_strand|zone:dun_garok|zone:hillsbrad|..." (every stage key of the six) picks them alone.
  local ZONE88 = { { "hillsbrad", "stockade" }, { "stonetalon", "stockade" }, { "ashenvale", "razorfen_kraul" },
    { "thousand_needles", "razorfen_kraul" }, { "arathi", "gnomeregan" }, { "stranglethorn", "gnomeregan" } }
  for _, za in ipairs(ZONE88) do
    local z, arrive = za[1], za[2]
    local helpers = HELPERS[arrive == "razorfen_kraul" and "gnomeregan" or arrive]
    for _, st in ipairs(ns.Stages.list(z)) do
      for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = z, zone = true,
          stage = not st.main and st.key or nil, level = st.recommended, arrive = arrive, helper = helpers[starter],
          evolve = true }
      end
    end
  end
  -- #91: Zul'Farrak and Maraudon, appended so every row above keeps its numbers. The endgame team: every own member
  -- evolved ("*e"), limit-broken as far as the row's level needs (`limit = 10`), the squad's late recruit as its fifth member
  -- and an adventurer, at each stage's level, the main stage a level either side of its own, and the Heroic.
  -- Filter: "zul_farrak|maraudon|basilisk_pit|troll_graveyard|sacred_pool|foulspore_cavern|wicked_grotto|earth_song_falls".
  for _, dungeon in ipairs({ "zul_farrak", "maraudon" }) do
    for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
      local helper = LATE_RECRUIT[starter]
      local d = ns.Dungeons[dungeon]
      for _, st in ipairs(ns.Stages.list(dungeon)) do
        if not st.main then
          CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = dungeon, stage = st.key, level = st.recommended,
            helper = helper, evolve = true, evolveAll = true, limit = 10 }
        end
      end
      for _, dl in ipairs({ -1, 0, 1 }) do
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = dungeon, level = d.recommended + dl, helper = helper,
          evolve = true, evolveAll = true, limit = 10 }
      end
      CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = dungeon, heroic = true, level = d.heroic.recommended,
        helper = helper, evolve = true, evolveAll = true, limit = 10 }
    end
  end
  appendEndgame(false)
  -- #94: the six more holidays (Content/Events2.lua), appended after every row above so each older row keeps its index and
  -- its seeds. The same three stage teams as #73's events (a plain Deadmines team at L9, an evolved Shadowfang team at L14,
  -- an evolved Blackfathom team at L20), a day inside each window. Labels read "event:<stage>"; the filter
  -- "event:apothecarium|event:valentine_cellar|..." (or the dungeon keys of the last stages) picks them alone.
  local EVENT94_DAY = { love_is_in_the_air = { 2026, 2, 12 }, noblegarden = { 2026, 4, 8 }, childrens_week = { 2026, 4, 29 },
    midsummer = { 2026, 6, 25 }, brewfest = { 2026, 9, 25 }, pilgrims_bounty = { 2026, 11, 24 } }
  for _, key in ipairs({ "love_is_in_the_air", "noblegarden", "childrens_week", "midsummer", "brewfest", "pilgrims_bounty" }) do
    local spec, d = ns.EventDefs[key], EVENT94_DAY[key]
    local now = ns.Events._dayOf(d[1], d[2], d[3]) * 86400 + 18 * 3600
    for i, st in ipairs(ns.Stages.list(spec.dungeon)) do
      local t = EVENT_TEAM[i]
      for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = spec.dungeon, event = true, stage = (not st.main) and st.key or nil,
          level = st.recommended, arrive = t.arrive, helper = HELPERS[t.arrive][starter], evolve = t.evolve, now = now }
      end
    end
  end
  -- #102: every holiday's Greater tier (levels 30, 35 and 40), appended after every row above so each older row keeps its
  -- index and its seeds. Each stage with the chain's team at that level: the L30 stage like the Scarlet wings' rows
  -- (Gnomeregan's helper), the L35 stage like Razorfen Downs' (the late recruit), the L40 stage like Zul'Farrak's (the
  -- late recruit, limit-broken), every own member evolved. Labels read "event:<stage>_greater" (the Greater dungeon's
  -- key for its last stage); the filter "_greater" picks them alone.
  local GREATER_TEAM = { { arrive = "gnomeregan" }, { arrive = "scarlet_cathedral", late = true },
    { arrive = "zul_farrak", late = true, limit = 10 } }
  for _, key in ipairs(ns.EventOrder or {}) do
    local spec, d = ns.EventDefs[key], EVENT_DAY[key] or EVENT94_DAY[key]
    local gk = spec.tiers and spec.tiers.greater
    local now = d and ns.Events._dayOf(d[1], d[2], d[3]) * 86400 + 18 * 3600
    for i, st in ipairs((d and gk) and ns.Stages.list(gk) or {}) do
      local t = GREATER_TEAM[i]
      for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
        CONFIGS[#CONFIGS + 1] = { starter = starter, dungeon = gk, event = true, stage = (not st.main) and st.key or nil,
          level = st.recommended, arrive = t.arrive, helper = t.late and LATE_RECRUIT[starter] or HELPERS.gnomeregan[starter],
          evolve = true, evolveAll = true, limit = t.limit, now = now }
      end
    end
  end
end

-- Extra configurations are opt-in so the normal balance table stays identical.
if FILTER and FILTER:find("leaders", 1, true) then
  for _, key in ipairs({ "murloc_warrior", "red_whelp", "gnoll_shaman", "defias_conjurer",
    "footman", "shadowfang_ragetooth", "prowler", "murloc_minor_oracle" }) do
    CONFIGS[#CONFIGS + 1] = { name = "leaders " .. key, starter = "peon", dungeon = "westfall",
      level = (key == "footman" or key == "murloc_minor_oracle") and 12 or 14, heroic = true,
      roster = key == "murloc_warrior" and
        { key, "murloc_oracle", "murloc_tidehunter", "murloc_forager", "water_elemental" } or
        { key, "human_peasant", "gnome_tinker", "forsaken_gravedigger", "kobold_miner" } }
  end
end

-- #48: the leaders that grant a 7x6 board. Opt-in ("wide"), so the default rows stay byte-identical. The Peon Work Crew with the new
-- leader in front (the Peasant, Tinker and Gravedigger behind it) at Westfall L6 and Deadmines L12, once per leader: the plain
-- "peon westfall L6" (57%) and "peon deadmines L12" (63%) rows are what it is measured against. WIDE=off strips the board-size effect (the control: the
-- same team and the same multipliers on 6x5); WIDE_STAT="wide_survey=atk:0.9,open_cavern=atk:1.1/hp:0.85" replaces a leader's stat
-- numbers for this process only (to tune what the bigger board costs).
if FILTER and FILTER:find("wide", 1, true) then
  for key, spec in (os.getenv("WIDE_STAT") or ""):gmatch("([%w_]+)=([%w_:%./]+)") do
    local def = ns.Leaders[key]
    for _, e in ipairs(def and def.effects or {}) do
      if e.kind == "stat" then
        for field, v in spec:gmatch("(%a+):([%d%.]+)") do e[field] = tonumber(v) end
      end
    end
  end
  -- WIDE=control: the leaders become plain x1.5 ATK leaders for their creature's attribute on the normal 6x5 board (what a typical
  -- contract leader gives): the team the wide leader has to match.
  if os.getenv("WIDE") == "control" then
    ns.Leaders.wide_survey.effects = { { kind = "stat", attr = "frost", atk = 1.5 } }
    ns.Leaders.open_cavern.effects = { { kind = "stat", attr = "fire", atk = 1.5 } }
  end
  if os.getenv("WIDE") == "off" then
    for _, key in ipairs({ "wide_survey", "open_cavern" }) do
      local keep = {}
      for _, e in ipairs(ns.Leaders[key].effects) do if e.kind ~= "boardSize" then keep[#keep + 1] = e end end
      ns.Leaders[key].effects = keep
    end
  end
  for _, key in ipairs({ "gnome_surveyor", "kobold_trailblazer" }) do
    for _, d in ipairs({ { "westfall", 6 }, { "deadmines", 12 } }) do
      CONFIGS[#CONFIGS + 1] = { name = "wide " .. key, starter = "peon", dungeon = d[1], level = d[2],
        roster = { key, "human_peasant", "gnome_tinker", "forsaken_gravedigger" } }
    end
  end
end

-- #62: the Gnomeregan Restricted medal (smallTeam: Progression.SMALL_TEAM bodies at most, the helper included). Opt-in
-- ("smallteam"): each evolved squad at Gnomeregan's recommended level (30 since #83) with its first two or three own creatures, with an adventurer ("+adv")
-- and without one (NOADV=1 plays every row without one).
if FILTER and FILTER:find("smallteam", 1, true) then
  for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
    for _, keep in ipairs({ 2, 3, 4 }) do
      for _, adv in ipairs({ true, false }) do
        CONFIGS[#CONFIGS + 1] = { name = "smallteam " .. starter .. " " .. keep .. (adv and "+adv" or ""), starter = starter,
          dungeon = "gnomeregan", level = ns.Dungeons.gnomeregan.recommended, evolve = true, keep = keep, noadv = not adv or nil }
      end
    end
  end
end

-- The p-th percentile (0..1) of a list of numbers (nearest rank). nil when empty.
-- #51: same seeds/rosters before and after identity tuning. Opt-in; default rows stay unchanged.
if FILTER and FILTER:find("evolutions", 1, true) then
  local specs = {
    { "timber_wolf_ascended", "westfall", 12, true, "young_forest_bear", "riverpaw_brute", "riverpaw_mystic", "hogger" },
    { "winter_wolf", "westfall", 12, true, "young_forest_bear", "riverpaw_brute", "riverpaw_mystic", "hogger" },
    { "kobold_miner_ascended", "westfall", 12, true, "kobold_vermin", "kobold_tunneler", "kobold_laborer", "kobold_geomancer" },
    { "ember_miner", "westfall", 12, true, "kobold_vermin", "kobold_tunneler", "kobold_laborer", "kobold_geomancer" },
    { "water_elemental_ascended", "westfall", 12, true, "murloc_oracle", "murloc_forager", "murloc_coastrunner", "murloc_tidehunter" },
    { "rime_elemental", "westfall", 12, true, "murloc_oracle", "murloc_forager", "murloc_coastrunner", "murloc_tidehunter" },
    { "hogger_ascended", "shadowfang", 18, false, "young_forest_bear", "timber_wolf", "riverpaw_mystic", "riverpaw_brute" },
    { "edwin_vancleef_ascended", "blackfathom", 22, false, "defias_bandit", "defias_pillager", "rhahkzor", "black_whelp" },
    { "rhahkzor_ascended", "shadowfang", 18, false, "human_peasant", "gnome_tinker", "forsaken_gravedigger", "edwin_vancleef" },
    { "gelihast_ascended", "blackfathom", 22, false, "murloc_forager", "murloc_oracle", "murloc_coastrunner", "water_elemental" },
    { "mekgineer_thermaplugg_ascended", "gnomeregan", 24, false, "gnome_tinker", "leper_gnome", "mechano_tank", "electrocutioner_6000" },
  }
  for _, s in ipairs(specs) do
    CONFIGS[#CONFIGS + 1] = { name = "evolutions " .. s[1], starter = "peon", dungeon = s[2], level = s[3],
      heroic = s[4] or nil, roster = { s[1], s[5], s[6], s[7], s[8] } }
  end
end

-- The arrival model (#54; DESIGN.md "Unlocking awakenings"): the awakenings a normal player has unlocked on reaching
-- cfg.dungeon at cfg.level. Deterministic (no randomness, so a row is comparable between tuning passes):
--  1. Victories: the dungeons in order, each won once (its first clear) before the next one opens, then repeat wins of
--     the last one cleared until the team has the XP of the row's level. Victory XP only (no training, no defeat XP).
--     An Elwynn row arrives with no victories.
--  2. Idols: floor(victories x the drop chance), the expected drops rounded down (#80: one roll a won run, a main stage's
--     chance; it was floors won x 0.75). AWAKEN_CHANCE=0.5 overrides Awoken.CHANCE for this process (tuning).
--  3. Duplicates: each member's line's expected recruit drops over those victories (base drop rates, no pity, rounded
--     down); a creature recruited on the way, not a starter, spends its first drop joining.
--  4. Each member starts from its duplicates; then the idols are fed in slot order (leader first, helper last), each
--     member up to its form's list. A roster row (recruits from later dungeons) first spends what the starter squad
--     took while it was the team: the squad's whole list, or every idol when there were fewer.
local NORMAL_PATH = { "elwynn", "westfall", "deadmines", "shadowfang", "blackfathom", "gnomeregan" }
local CHANCE = tonumber(os.getenv("AWAKEN_CHANCE")) or ns.Awoken.CHANCE
local function xpFor(level)
  local x = 0
  for l = 1, level - 1 do x = x + ns.Progression.xpToNext(l) end
  return x
end
local function winXp(d, first)
  local r = ns.Dungeons[d].rewards
  return #ns.Dungeons[d].floors * r.floorXp + r.bossXp + (first and r.firstClearXp or 0)
end
-- The dungeon of each victory on the way to `dungeon` at `level`.
local function arrivalWins(dungeon, level)
  local wins, xp, last = {}, 0, nil
  for _, d in ipairs(dungeon == "razorfen_kraul" and KRAUL_PATH or NORMAL_PATH) do -- #77
    if d == dungeon then break end
    wins[#wins + 1] = d
    xp = xp + winXp(d, true)
    last = d
  end
  while last and xp < xpFor(level) do
    wins[#wins + 1] = last
    xp = xp + winXp(last, false)
  end
  return wins
end
-- { [creatureKey] = expected recruit drops } of one normal victory in dungeon d.
local dropCache = {}
local function dropsPerWin(d)
  if dropCache[d] then return dropCache[d] end
  local out = {}
  local function add(enemyKey, n)
    local e = ns.Enemies[enemyKey]
    if e and e.recruit and (e.dropRate or 0) > 0 then out[e.recruit] = (out[e.recruit] or 0) + n * e.dropRate end
  end
  for _, spec in ipairs(ns.Dungeons[d].floors) do
    if spec.boss then add(spec.boss, 1) end
    if spec.elite then add(spec.elite, 1) end
    for _, k in ipairs(spec.adds or {}) do add(k, 1) end
    if spec.pool and spec.count then
      for _, k in ipairs(spec.pool) do add(k, (spec.count[1] + spec.count[2]) / 2 / #spec.pool) end
    end
  end
  dropCache[d] = out
  return out
end
local arrivalShown = {}
arrivalCounts = function(db, cfg)
  local p = db.profile
  local wins = arrivalWins(cfg.dungeon, cfg.level)
  local floors, drops = 0, {}
  for _, d in ipairs(wins) do
    floors = floors + #ns.Dungeons[d].floors
    for k, n in pairs(dropsPerWin(d)) do drops[k] = (drops[k] or 0) + n end
  end
  local idols = math.floor(#wins * CHANCE + 1e-9)
  local starter, squad = {}, 0
  for _, k in ipairs(ns.Starters[cfg.starter].members) do starter[k] = true; squad = squad + ns.Awoken.max(k) end
  if cfg.roster then idols = math.max(0, idols - squad) end
  local counts, slots = {}, {}
  for slot = 1, ns.Profile.TEAM_SIZE do
    local uid = p.teams[1][slot]
    local e = uid and p.collection[uid]
    if e then
      local c = ns.Creatures[e.key]
      local line = c.evolvedFrom or e.key
      local d = drops[line] or 0
      if not (starter[line] and not cfg.roster) then d = d - 1 end
      counts[uid] = math.min(ns.Awoken.max(e.key), math.max(0, math.floor(d + 1e-9)))
      slots[#slots + 1] = uid
    end
  end
  for _, uid in ipairs(slots) do
    local room = ns.Awoken.max(p.collection[uid].key) - counts[uid]
    local feed = math.min(room, idols)
    counts[uid], idols = counts[uid] + feed, idols - feed
  end
  -- ARRIVAL_DEBUG=1 prints each row's model once: victories, floors, and each member's count of its list.
  if os.getenv("ARRIVAL_DEBUG") and not arrivalShown[cfg] then
    arrivalShown[cfg] = true
    local parts = {}
    for _, uid in ipairs(slots) do
      local e = p.collection[uid]
      parts[#parts + 1] = e.key .. " " .. counts[uid] .. "/" .. ns.Awoken.max(e.key)
    end
    print(string.format("  arrival %s L%d: %d wins (%s), %d floors, idols left %d: %s", cfg.dungeon, cfg.level, #wins,
      table.concat(wins, ","), floors, idols, table.concat(parts, ", ")))
  end
  return counts
end

local function percentile(list, p)
  if #list == 0 then return nil end
  local s = {}
  for i, v in ipairs(list) do s[i] = v end
  table.sort(s)
  local k = math.max(1, math.min(#s, math.ceil(p * #s)))
  return s[k]
end
local pooled = {} -- [dungeon] = turns of every win (medals mode)
local shardRow = 0 -- rows matched so far (SHARD)
local scores = {} -- ranked mode: the score of every win

print(string.format("runs=%d samples=%d", RUNS, SAMPLES) .. (NOADV and " (no adventurer)" or ""))
local configWidth = FILTER and FILTER:find("evolutions", 1, true) and 70 or
  (FILTER and (FILTER:find("leaders", 1, true) or FILTER:find("wide", 1, true) or FILTER:find("smallteam", 1, true)) and 58 or 31)
print(pad("config", configWidth) .. pad("win%", 7) .. pad("turns", 7) .. pad("p25", 6) .. pad("p50", 6) .. pad("floor", 7)
  .. pad("mini", 7) .. pad("boss", 7) .. pad("hpLeft", 8) .. pad("diedOn", 10))
for _, cfg in ipairs(CONFIGS) do
  local label = (cfg.name or cfg.starter) .. (cfg.evolve and "*" or "") .. (cfg.evolveAll and "e" or "")
    .. (cfg.helper and "+helper" or "") .. " "
    .. (cfg.zone and ("zone:" .. (cfg.stage or cfg.dungeon)) or (cfg.event and ("event:" .. (cfg.stage or cfg.dungeon)))
      or (cfg.stage and ("stage:" .. cfg.stage))
      or (cfg.daily and ("daily:" .. cfg.dungeon)) or (cfg.tournament and string.format("tournament:%d", cfg.tournament))
      or cfg.dungeon)
    .. (cfg.heroic and " heroic" or "") .. " L" .. cfg.level
  local mine = labelMatches(label)
  if mine and SHARD_N then
    shardRow = shardRow + 1
    mine = (shardRow - 1) % SHARD_N + 1 == SHARD_K
  end
  if mine then
    local wins, turnSum, normalTurns, normalN, bossTurns, bossN, hpSum = 0, 0, 0, 0, 0, 0, 0
    local miniTurns, miniN = 0, 0
    local died = {}
    local startHp
    local causes = {} -- DIAG=1: "F<floor>/<cause>" counts of the defeats (Game's recap)
    local songWins = 0 -- DIAG=1: #76, wins Naralex's song ended (Mutanus banished, not killed)
    local winTurns = {}
    local barred, rowScores, rowRule, trimmed = false, {}, nil, nil -- #93
    -- #64: the row's stage (nil = the main stage, the dungeon's own floors).
    local floorList = ns.Stages.get(cfg.dungeon, cfg.stage).floors
    local nFloors = #floorList
    local bossFloors = {}
    -- "mini" = mid-dungeon bosses and elite floors (Revision 3: Westfall floor 4).
    for f, spec in ipairs(floorList) do if spec.boss or spec.elite or spec.bossPool then bossFloors[f] = true end end -- #92
    for k = 1, RUNS do
      local seed = 1000 + k * 7919
      -- #67: a daily row arrives as a player of its `arrive` dungeon does (acfg), and its gates are cleared.
      local acfg = cfg.arrive and setmetatable({ dungeon = cfg.arrive }, { __index = cfg }) or cfg
      local db = setupDb(cfg.starter, cfg.level, acfg.dungeon, cfg.helper, cfg.roster, cfg.evolve, cfg.heroic, cfg.keep,
        cfg.evolveAll, cfg.endgame, (cfg.endgame or cfg.limit) and true or nil)
      -- #91: the endgame rows' members are limit-broken (`limit`: 5 or 10 levels over their rarity cap) and take the
      -- row's level up to that cap. The economy model's teams reach these dungeons a level or two under them with one
      -- break each, so a row at its level stands for a player who has trained to it.
      if cfg.limit then
        for _, e in pairs(db.profile.collection) do
          e.limitBreak = cfg.limit
          e.level = math.min(cfg.level, ns.Progression.levelCap(e))
        end
      end
      applyAwoken(db, acfg)
      -- #70: a zone row's zone is open (its opener cleared) with the stages before the row's own cleared.
      if cfg.zone or cfg.event then -- #73: an event row the same, inside its window (opts.now below)
        db.profile.dungeons[cfg.dungeon] = { unlocked = true, clears = 0 }
        ns.Stages.markCleared(db.profile.dungeons[cfg.dungeon], cfg.dungeon)
      end
      -- #64: a stage row plays that stage as its first clear (the stages before it stay cleared).
      if cfg.stage then db.profile.dungeons[cfg.dungeon].stages[cfg.stage] = nil end
      local opts = { heroic = cfg.heroic and true or nil, helper = adventurerFor(db, acfg, k), stage = cfg.stage }
      if cfg.daily then
        for _, gate in pairs(ns.DailyGates) do db.profile.dungeons[gate].clears = 1 end
        opts.now = cfg.now
      end
      if cfg.event then opts.now = cfg.now end
      if cfg.tournament then -- #93: the row's week; a team its rule bars plays nothing
        opts.now = cfg.now
        db.profile.dungeons.shadowfang = db.profile.dungeons.shadowfang or { unlocked = true, clears = 1 }
        db.profile.dungeons.shadowfang.clears = math.max(1, db.profile.dungeons.shadowfang.clears or 0)
        -- A team the rule bars plays without its offenders (the helper too), as a player with no spares would; a team
        -- left empty is barred.
        local rule = ns.Tournament.build(cfg.tournament).rule.id
        rowRule = rule
        local members = ns.Run.teamMembers(db.profile, nil, opts.helper and Game.helperRecord(opts.helper))
        local ok, offenders = ns.Tournament.teamAllowed(rule, members)
        if not ok then
          local team = db.profile.teams[db.profile.activeTeam]
          for _, m in ipairs(offenders) do
            if m.helper then opts.helper = nil end
            for slot = 1, 6 do if m.uid and team[slot] == m.uid then team[slot] = nil end end
          end
          members = ns.Run.teamMembers(db.profile, nil, opts.helper and Game.helperRecord(opts.helper))
          trimmed = #members
          if #members == 0 or not ns.Tournament.teamAllowed(rule, members) then
            barred = true
            break
          end
        end
      end
      assert(Game.startRun(db, cfg.dungeon, seed, opts))
      if k == 1 then startHp = db.run.maxHp end
      local bot = RNG.new(seed * 7 + 3)
      local turns, floorStart, guard = 0, 0, 0
      local lastHpFrac = 0
      while db.run and guard < 300 do
        guard = guard + 1
        useActives(db)
        if not db.run then break end
        lastHpFrac = db.run.hp / db.run.maxHp
        local events = Game.submitMove(db, choosePath(db, bot))
        turns = turns + 1
        for _, ev in ipairs(events) do
          if ev.type == "naralexWakes" then songWins = songWins + 1 end
          if ev.type == "floorClear" then
            local t = turns - floorStart
            floorStart = turns
            if ev.floor == nFloors then bossTurns = bossTurns + t; bossN = bossN + 1
            elseif bossFloors[ev.floor] then miniTurns = miniTurns + t; miniN = miniN + 1
            else normalTurns = normalTurns + t; normalN = normalN + 1 end
          end
        end
        if db.run then lastHpFrac = db.run.hp / db.run.maxHp end
      end
      local res = db.lastResult
      if res and res.result == "victory" then
        if RANKED and res.ranked then scores[#scores + 1] = res.ranked.score end
        if TOURNAMENT and res.tournament and res.tournament.score then rowScores[#rowScores + 1] = res.tournament.score end
        wins = wins + 1
        turnSum = turnSum + turns
        winTurns[#winTurns + 1] = turns
        pooled[cfg.dungeon] = pooled[cfg.dungeon] or {}
        table.insert(pooled[cfg.dungeon], turns)
        hpSum = hpSum + res.hp / res.maxHp
      else
        local f = res and res.floor or 0
        died[f] = (died[f] or 0) + 1
        if os.getenv("DIAG") then
          local ck = "F" .. f .. "/" .. tostring(res and res.recap and res.recap.cause or "?")
          causes[ck] = (causes[ck] or 0) + 1
        end
      end
    end
    local diedTxt = {}
    for f = 1, nFloors do if died[f] then diedTxt[#diedTxt + 1] = "F" .. f .. ":" .. died[f] end end
    local tag = SHARD_N and ("@" .. string.format("%d", shardRow) .. "	") or ""
    local late = cfg.dungeon == "razorfen_downs" or cfg.dungeon == "uldaman" -- #86
      or cfg.dungeon == "zul_farrak" or cfg.dungeon == "maraudon" or cfg.endgame -- #91, #92
    if barred then diedTxt = { "barred" } end
    print(tag .. pad(label, (cfg.daily or cfg.event or cfg.tournament) and math.max(configWidth, 50) or ((cfg.dungeon == "wailing_caverns" or late) and math.max(configWidth, 44)) or ((cfg.stage or cfg.zone) and math.max(configWidth, 40)) or configWidth) .. pad(string.format("%d", math.floor(wins / RUNS * 100 + 0.5)), 7)
      .. pad(wins > 0 and f1(turnSum / wins) or "-", 7)
      .. pad(wins > 0 and string.format("%d", percentile(winTurns, 0.25)) or "-", 6)
      .. pad(wins > 0 and string.format("%d", percentile(winTurns, 0.5)) or "-", 6)
      .. pad(normalN > 0 and f1(normalTurns / normalN) or "-", 7)
      .. pad(miniN > 0 and f1(miniTurns / miniN) or "-", 7)
      .. pad(bossN > 0 and f1(bossTurns / bossN) or "-", 7)
      .. pad(wins > 0 and (string.format("%d", math.floor(hpSum / wins * 100 + 0.5)) .. "%") or "-", 8)
      .. table.concat(diedTxt, " "))
    if TOURNAMENT then
      local parts = {}
      for i, v in ipairs(rowScores) do parts[i] = string.format("%d", v) end
      print(tag .. "scores[" .. tostring(rowRule) .. (trimmed and string.format(":%d", trimmed) or "") .. "]: "
        .. table.concat(parts, ","))
    end
    if os.getenv("DIAG") then
      local keys = {}
      for k in pairs(causes) do keys[#keys + 1] = k end
      table.sort(keys)
      for i, k in ipairs(keys) do keys[i] = k .. ":" .. causes[k] end
      print(tag .. string.format("    team HP %d; causes: %s", math.floor(startHp or 0), table.concat(keys, " "))
        .. (songWins > 0 and string.format("; Naralex woke in %d wins", songWins) or ""))
    end
  end
end

if RANKED and not SHARD_N then
  print("")
  print(string.format("Ranked score of every win (%d wins): p10=%s p25=%s p50=%s p75=%s p85=%s p90=%s max=%s", #scores,
    tostring(percentile(scores, 0.1)), tostring(percentile(scores, 0.25)), tostring(percentile(scores, 0.5)),
    tostring(percentile(scores, 0.75)), tostring(percentile(scores, 0.85)), tostring(percentile(scores, 0.9)),
    tostring(percentile(scores, 1))))
  local def = ns.Dungeons.proving_grounds
  for _, r in ipairs(def.ranked.ranks) do
    local n = 0
    for _, v in ipairs(scores) do if v >= r.min then n = n + 1 end end
    print(string.format("  rank %s (min %d): %d%% of wins", r.id, r.min, math.floor(n / math.max(1, #scores) * 100 + 0.5)))
  end
end

if MEDALS and not SHARD_N then
  print("")
  print("Swift medal: pooled turns of every win above (p25 is the suggested N; Content/Dungeons.lua medals.swift.turns)")
  for _, d in ipairs(ns.DungeonOrder) do
    local list = pooled[d] or {}
    local cur = ns.Dungeons[d].medals and ns.Dungeons[d].medals.swift
    print(string.format("%-10s wins=%-4d p10=%-4s p25=%-4s p50=%-4s current N=%s", d, #list,
      tostring(percentile(list, 0.1)), tostring(percentile(list, 0.25)), tostring(percentile(list, 0.5)),
      cur and string.format("%d", cur.turns) or "-"))
  end
end
