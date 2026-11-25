local ADDON, ns = ...
-- #68: weekly posters use the same reset and cap bookkeeping as Candle earnings.
-- #80: a bounty pays 1 Candle, GOLD and MATERIALS of the current leader's colour (Progression.leaderMaterial); it paid an
-- Idol of Awakening in place of the materials before #80.
local Bounties = { COUNT = 3, GOLD = 100, MATERIALS = 2 }
ns.Bounties = Bounties

local fallback = { "clear", "patrol", "combo" }

local kinds = {
  proving = { kind = "rank", dungeon = "proving_grounds", need = 1 },
  murloc = { kind = "murloc", need = 3 },
  holy = { kind = "holy", need = 1 },
  damage = { kind = "damage", need = 10000 },
  clear = { kind = "clear", need = 1 },
  patrol = { kind = "clear", need = 3 },
  combo = { kind = "combo", need = 4 },
}

local function definition(id)
  if kinds[id] then return kinds[id] end
  local kind, key = id:match("^(%a+):(.+)$")
  local d = key and ns.Dungeons[key]
  if (kind == "swift" or kind == "restricted") and d and d.medals and d.medals[kind] then
    return { kind = kind, dungeon = key, need = 1 }
  end
end

local function eligible(p)
  local pool, members = {}, {}
  local murloc, holy
  for _, e in pairs(p.collection) do
    local m = ns.Creatures[e.key]
    if m then
      members[#members + 1] = { m }
      if m.family == "murloc" then murloc = true end
      if ns.Progression.holyTeam(members[#members]) then holy = true end
    end
  end
  if murloc then pool[#pool + 1] = "murloc" end
  if holy then pool[#pool + 1] = "holy" end
  -- The ranked dungeon is the first endgame option. Hold back the damage poster until it opens.
  if ns.Profile.isUnlocked(p, "proving_grounds") then
    pool[#pool + 1] = "proving"
    pool[#pool + 1] = "damage"
  end
  for _, key in ipairs(ns.DungeonOrder) do
    local d = ns.Dungeons[key]
    if ns.Stages.isOpen(p, key, key) and d.medals then
      if d.medals.swift then pool[#pool + 1] = "swift:" .. key end
      if d.medals.restricted then
        local rule = ns.Progression.RESTRICTIONS[d.medals.restricted.rule]
        for _, team in ipairs(members) do
          if rule and rule(team) then
            pool[#pool + 1] = "restricted:" .. key
            break
          end
        end
      end
    end
  end
  return pool
end

local function valid(board)
  if type(board) ~= "table" or type(board.ends) ~= "number" or board.ends <= 0
    or board.ends >= math.huge or board.ends ~= board.ends or type(board.rows) ~= "table" then return false end
  local seen = {}
  for i = 1, Bounties.COUNT do
    local r = board.rows[i]
    local id = type(r) == "table" and r.id
    local spec = type(id) == "string" and definition(id)
    if not spec or seen[id] then return false end
    if type(r.progress) ~= "number" or r.progress ~= math.floor(r.progress)
      or r.progress < 0 or r.progress > spec.need then return false end
    seen[id] = true
  end
  return true
end

-- Freeze the draw on first visit or play in the week. Progress made after that affects the next draw.
function Bounties.board(db, now)
  local p = db.profile
  if not p.starter then return nil end
  local board = valid(p.bounties) and p.bounties or nil
  local ends, t = ns.Economy.weekEnd(db, now, board and board.ends)
  if not ends then return nil end
  if board and t < board.ends then
    board.ends = ends -- accept a corrected server clock without issuing another set
    return board
  end
  local pool = eligible(p)
  local rng = ns.RNG.new(ns.RNG.seedFrom("bounties", ns.Util.fmtInt(ends)))
  local rows = {}
  for i = 1, Bounties.COUNT do
    -- Starter squads may lack the right family, element or unlocked main stage.
    local id = #pool > 0 and table.remove(pool, rng:int(1, #pool)) or fallback[i]
    rows[i] = { id = id, progress = 0 }
  end
  board = { ends = ends, rows = rows }
  p.bounties = board
  return board
end

-- The first visit posts the board. After that, play also refreshes it on reset.
function Bounties.active(db, now)
  if db.profile.bounties then return Bounties.board(db, now) end
end

local function advance(db, row, spec, progress, events, now, reward)
  local before = row.progress
  row.progress = math.min(spec.need, progress)
  if before >= spec.need or row.progress < spec.need then return end
  db.profile.gold = db.profile.gold + Bounties.GOLD
  local item = ns.Progression.leaderMaterial(db.profile)
  local before = item and (db.profile.items[item] or 0) or 0
  if item then ns.Game.grantMaterial(db, item, Bounties.MATERIALS) end
  local mats = item and ((db.profile.items[item] or 0) - before) or 0
  if reward then
    reward.gold = reward.gold + Bounties.GOLD
    for _ = 1, mats do reward.items[#reward.items + 1] = item end
  end
  -- #87: from rank 20, a Minor Tome for each poster and a Greater Tome for the last of the three (Core/Tomes.lua).
  local tomes = ns.Tomes and ns.Tomes.bountyPrizes(db, db.profile.bounties) or {}
  if reward then for _, key in ipairs(tomes) do reward.items[#reward.items + 1] = key end end
  events[#events + 1] = { type = "bounty", id = row.id, gold = Bounties.GOLD, idols = 0, item = mats > 0 and item or nil,
    materials = mats, tomes = #tomes > 0 and tomes or nil }
  local clock = { now = type(now) == "table" and now.now or now, weekEnds = db.profile.bounties.ends }
  for _, ev in ipairs(ns.Economy.earn(db, "bounty", "bounty:" .. row.id, clock, { detail = row.id })) do
    events[#events + 1] = ev
  end
end

-- Both turn posters use the resolved move. Damage is the same landed orb-attack damage used by the
-- combat recap. Skill casts are separate actions and cannot pad the total across moves.
function Bounties.move(db, events, damage, combos, now)
  local board = Bounties.active(db, now)
  if not board then return end
  for _, row in ipairs(board.rows) do
    local spec = definition(row.id)
    local value = spec.kind == "damage" and damage or spec.kind == "combo" and combos
    if value and value > row.progress then advance(db, row, spec, value, events, now) end
  end
end

function Bounties.win(db, board, run, rewards, medals, events, now)
  if not board then return end
  local slot = run.status and run.status.leaderSwap and run.status.leaderSwap.slot or 1
  local leader = run.team and run.team[slot]
  local earned = {}
  for _, id in ipairs(medals) do earned[id] = true end
  for _, row in ipairs(board.rows) do
    local spec = definition(row.id)
    local kind = spec.kind
    if row.progress < spec.need and (not spec.dungeon or spec.dungeon == run.dungeon) then
      local met = kind == "clear"
        or (kind == "murloc" and leader and leader.family == "murloc")
        or (kind == "holy" and ns.Progression.holyTeam(run.team or {}))
        or (kind == "rank" and rewards.ranked and rewards.ranked.rank == "S")
        or earned[kind]
      if met then advance(db, row, spec, row.progress + 1, events, now, rewards) end
    end
  end
end

Bounties.definition = definition
