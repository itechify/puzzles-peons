local ADDON, ns = ...
-- Run construction: team snapshot, floor spawning, validation. Pure.
-- A run holds only plain tables (no references to Content tables), so it survives SavedVariables.

local Run = {}
ns.Run = Run

local floor = math.floor
local Util = ns.Util

Run.COLS, Run.ROWS = 6, 5

-- Actives start a run partly charged: cd = max(1, cdMax - START_CHARGE).
Run.START_CHARGE = 2

function Run.startCd(cdMax)
  return math.max(1, (cdMax or 0) - Run.START_CHARGE)
end

-- Snapshot of one collection entry as a team member.
function Run.member(entry)
  local c = ns.Creatures[entry.key]
  local s = ns.Progression.stats(entry.key, entry.level)
  local cdMax = ns.Progression.cdMax(c.active, entry.skill or 0)
  return {
    uid = entry.uid, key = entry.key, level = entry.level or 1, skill = entry.skill or 0,
    hp = s.hp, atk = s.atk, rcv = s.rcv,
    attr = c.attr, sub = c.sub, family = c.family,
    active = c.active, leader = c.leader, cd = Run.startCd(cdMax), cdMax = cdMax, bound = 0,
  }
end

-- Members for a list of uids (leader first). Missing uids are skipped. helperUid (optional) is
-- the slot-5 helper: its member is flagged `helper = true` and its leader skill also applies.
function Run.members(profile, uids, helperUid)
  local out = {}
  for _, uid in ipairs(uids) do
    local entry = profile.collection[uid]
    if entry and ns.Creatures[entry.key] then
      local m = Run.member(entry)
      if helperUid ~= nil and uid == helperUid and #out > 0 then m.helper = true end
      out[#out + 1] = m
    end
  end
  return out
end

-- The members of a profile team (leader first, helper flagged).
function Run.teamMembers(profile, teamIdx)
  return Run.members(profile, ns.Profile.teamUids(profile, teamIdx), ns.Profile.helperUid(profile, teamIdx))
end

-- Team totals under the leader and helper static multipliers: maxHp, rcv (both integers).
function Run.teamTotals(members)
  local defs = ns.Skills.teamLeaderDefs(members)
  local hp, rcv = 0, 0
  for _, m in ipairs(members) do
    local _, hm, rm = ns.Skills.staticMults(defs, m)
    hp = hp + floor(m.hp * hm)
    rcv = rcv + m.rcv * rm
  end
  return hp, floor(rcv + 0.5)
end

-- One enemy instance. scale multiplies HP and ATK. firstClear: bosses drop at 100%.
function Run.makeEnemy(key, scale, firstClear)
  local d = ns.Enemies[key]
  scale = scale or 1
  local hp = floor(d.hp * scale + 0.5)
  local dropRate = d.dropRate
  if d.boss and d.recruit then dropRate = firstClear and 1 or ns.BOSS_REPEAT_DROP end
  local e = {
    key = key, name = d.name, attr = d.attr, boss = d.boss or nil,
    hp = hp, maxHp = hp, atk = floor(d.atk * scale + 0.5), def = d.def or 0,
    cd = d.cd or 2, cdMax = d.cd or 2, step = 1, dead = false,
    pattern = Util.deepCopy(d.pattern), thresholds = d.thresholds and Util.deepCopy(d.thresholds) or nil,
    recruit = d.recruit, dropRate = dropRate, chance = d.recruit and dropRate or nil,
    status = {},
  }
  return e
end

-- Picks and builds the enemies of the run's current floor. Returns the list (without intents).
function Run.floorEnemies(run, rng, firstClear)
  local dungeon = ns.Dungeons[run.dungeon]
  local spec = dungeon.floors[run.floor]
  local keys, scales = {}, {}
  if run.floor == 1 and run.tutorial and dungeon.tutorial then
    for _, k in ipairs(dungeon.tutorial.enemies) do
      keys[#keys + 1] = k
      scales[#scales + 1] = dungeon.tutorial.scale or 1
    end
  elseif spec.boss then
    for _, k in ipairs(spec.adds or {}) do
      keys[#keys + 1] = k
      scales[#scales + 1] = spec.scale or 1
    end
    -- The boss stands in the middle when there are adds on both sides, else first.
    table.insert(keys, (#keys >= 2) and 2 or 1, spec.boss)
    table.insert(scales, (#scales >= 2) and 2 or 1, 1)
  else
    local n = rng:int(spec.count[1], spec.count[2])
    for _ = 1, n do
      keys[#keys + 1] = spec.pool[rng:int(1, #spec.pool)]
      scales[#scales + 1] = spec.scale or 1
    end
  end
  local out = {}
  for k, key in ipairs(keys) do out[k] = Run.makeEnemy(key, scales[k], firstClear) end
  return out
end

-- Spawns the current floor: enemies, preemptive actions, intents. Appends floorStart (and any
-- preemptive enemyAction / intent) events.
function Run.spawnFloor(run, rng, events, firstClear)
  run.enemies = Run.floorEnemies(run, rng, firstClear)
  run.target = nil
  local Combat = ns.Combat
  Combat.refreshChances(run)
  for _, e in ipairs(run.enemies) do
    Combat.setNextIntent(run, e, rng)
    local d = ns.Enemies[e.key]
    if d.firstCd then e.cd = d.firstCd end
  end
  events[#events + 1] = { type = "floorStart", floor = run.floor, floors = run.floors,
    enemies = Util.deepCopy(run.enemies) }
  for i, e in ipairs(run.enemies) do
    local d = ns.Enemies[e.key]
    if d.preemptive then
      local keepIntent, keepCd = e.intent, e.cd
      e.override = d.preemptive
      e.intent = Combat.makeIntent(run, e, rng)
      Combat.enemyAct(run, i, rng, events, true)
      e.intent, e.cd = keepIntent, keepCd
      events[#events + 1] = { type = "intent", enemy = i, intent = Util.deepCopy(e.intent), cd = e.cd }
    end
  end
end

-- A new run (state only; Game.startRun handles ids, the profile and events).
function Run.new(profile, dungeonKey, seed, opts)
  opts = opts or {}
  local dungeon = ns.Dungeons[dungeonKey]
  local team = Run.teamMembers(profile)
  local maxHp, rcv = Run.teamTotals(team)
  local run = {
    id = opts.id, dungeon = dungeonKey, floor = 1, floors = #dungeon.floors, turn = 0,
    rng = ns.RNG.new(seed).state, seed = seed,
    tutorial = opts.tutorial and { step = 1 } or nil,
    hp = maxHp, maxHp = maxHp, rcv = rcv,
    team = team, target = nil, enemies = {},
    status = { buffs = {} },
    earned = { xp = 0, gold = 0, drops = {}, items = {}, floors = 0 },
    pity = ns.Profile.pityCopy(profile), misses = {},
    firstClear = opts.firstClear or nil,
  }
  local rng = ns.RNG.new(run.rng)
  if run.tutorial and dungeon.tutorial then
    run.board = ns.Board.fromRows(dungeon.tutorial.board)
    run.tutorial.path = Util.copy(dungeon.tutorial.path)
  else
    run.board = ns.Board.fill(ns.Board.new(Run.COLS, Run.ROWS), rng)
  end
  run.rng = rng.state
  return run
end

------------------------------------------------------------------------ validation

local VALID_ORB = {}
for _, t in ipairs({ "fire", "frost", "nature", "holy", "shadow", "heal", "blight" }) do VALID_ORB[t] = true end

-- Is this run structurally sound enough to resume? Returns ok, reason.
function Run.validate(run)
  if type(run) ~= "table" then return false, "notTable" end
  if type(run.id) ~= "string" then return false, "id" end
  if not (ns.Dungeons and ns.Dungeons[run.dungeon]) then return false, "dungeon" end
  local d = ns.Dungeons[run.dungeon]
  if type(run.floor) ~= "number" or run.floor < 1 or run.floor > #d.floors then return false, "floor" end
  if type(run.rng) ~= "number" then return false, "rng" end
  if type(run.hp) ~= "number" or type(run.maxHp) ~= "number" or run.hp <= 0 then return false, "hp" end
  if type(run.rcv) ~= "number" then return false, "rcv" end
  if type(run.turn) ~= "number" then return false, "turn" end
  if run.floors ~= #d.floors then return false, "floors" end
  local b = run.board
  if type(b) ~= "table" or b.cols ~= Run.COLS or b.rows ~= Run.ROWS or type(b.cells) ~= "table" then
    return false, "board"
  end
  for i = 1, Run.COLS * Run.ROWS do
    if not VALID_ORB[b.cells[i]] then return false, "board" end
  end
  if type(run.team) ~= "table" or #run.team == 0 then return false, "team" end
  for _, m in ipairs(run.team) do
    if type(m) ~= "table" or not ns.Creatures[m.key] then return false, "team" end
    for _, f in ipairs({ "hp", "atk", "rcv" }) do
      if type(m[f]) ~= "number" then return false, "team" end
    end
    if m.active and not ns.Actives[m.active] then return false, "team" end
    m.cd = tonumber(m.cd) or 0
    m.cdMax = tonumber(m.cdMax) or 0
    m.bound = tonumber(m.bound) or 0
  end
  if type(run.enemies) ~= "table" or #run.enemies == 0 then return false, "enemies" end
  local living = 0
  for _, e in ipairs(run.enemies) do
    if type(e) ~= "table" or not ns.Enemies[e.key] then return false, "enemies" end
    for _, f in ipairs({ "hp", "maxHp", "atk", "step", "cdMax" }) do
      if type(e[f]) ~= "number" then return false, "enemies" end
    end
    if type(e.pattern) ~= "table" or #e.pattern == 0 then return false, "enemies" end
    for _, k in ipairs(e.pattern) do if not ns.EnemyActions[k] then return false, "enemies" end end
    if not e.dead then
      living = living + 1
      if type(e.intent) ~= "table" or not ns.EnemyActions[e.intent.key] then return false, "intent" end
      if type(e.cd) ~= "number" then return false, "enemies" end
    end
    if type(e.status) ~= "table" then e.status = {} end
  end
  if living == 0 then return false, "enemies" end
  if type(run.status) ~= "table" then run.status = {} end
  if type(run.status.buffs) ~= "table" then run.status.buffs = {} end
  if type(run.earned) ~= "table" then run.earned = {} end
  run.earned.xp = tonumber(run.earned.xp) or 0
  run.earned.gold = tonumber(run.earned.gold) or 0
  if type(run.earned.drops) ~= "table" then run.earned.drops = {} end
  if type(run.earned.items) ~= "table" then run.earned.items = {} end
  if type(run.pity) ~= "table" then run.pity = {} end
  if type(run.misses) ~= "table" then run.misses = {} end
  return true
end
