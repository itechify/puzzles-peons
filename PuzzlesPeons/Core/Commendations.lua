local ADDON, ns = ...
-- #74: validate releases and Quartermaster purchases before changing the profile.
local C = { SOFT_LIMIT = 100 }
ns.Commendations = C

local Profile = ns.Profile
local floor = math.floor
local WEEK = ns.Economy.WEEK
local RESET = 5 * ns.Economy.DAY + 15 * 3600 -- Tuesday 15:00 UTC

local function balance(profile)
  local n = tonumber(profile.commendations)
  return n and n > 0 and n < math.huge and floor(n) or 0
end

function C.balance(db)
  return balance(db.profile)
end

local function releaseValue(entry)
  local rarity = ns.Creatures[entry.key].rarity or 1
  local levels = (entry.level or 1) - 1
  local base = rarity < 3 and 1 or 12 + 2 * (rarity - 3)
  return 25 * rarity + 5 * levels, base + floor(levels / 5)
end

local function releaseIndex(db)
  local p = db.profile
  local lines, protected = {}, {}
  for _, entry in pairs(p.collection) do
    if ns.Creatures[entry.key] then
      local line = Profile.lineRoot(entry.key)
      lines[line] = (lines[line] or 0) + 1
    end
  end
  for teamIdx, team in pairs(p.teams) do
    for slot = 1, Profile.TEAM_SIZE do
      local member = team[slot]
      local assist = ns.TeamConfig.assistUid(p, teamIdx, slot)
      if member then protected[member] = "releaseTeam" end
      if assist then protected[assist] = "releaseTeam" end
    end
  end
  if p.sharedHelper then protected[p.sharedHelper] = "releaseHelper" end
  return lines, protected, p.contract and Profile.lineRoot(p.contract.key)
end

local function refusal(db, entry, line, lines, protected, contract)
  if db.run then return "inRun" end
  if not line then return "unknown" end
  if protected[entry.uid] then return protected[entry.uid] end
  if line == contract then return "releaseContract" end
  if lines[line] <= 1 then return "releaseLast" end
end

local function quote(db, uids, lines, protected, contract)
  local seen, removed, gold, commendations, count = {}, {}, 0, 0, 0
  for i in pairs(uids) do
    if type(i) ~= "number" or i < 1 or i > #uids or i ~= floor(i) then return nil, "releaseSelection" end
    count = count + 1
  end
  if count == 0 or count ~= #uids then return nil, "releaseSelection" end
  for _, uid in ipairs(uids) do
    if type(uid) ~= "number" or seen[uid] then return nil, "releaseSelection" end
    local entry = db.profile.collection[uid]
    local line = entry and ns.Creatures[entry.key] and Profile.lineRoot(entry.key)
    local reason = refusal(db, entry, line, lines, protected, contract)
    if reason then return nil, reason end
    local n = (removed[line] or 0) + 1
    if n >= lines[line] then return nil, "releaseLast" end
    local g, c = releaseValue(entry)
    gold, commendations = gold + g, commendations + c
    removed[line], seen[uid] = n, true
  end
  return { type = "release", count = count, gold = gold, commendations = commendations }, seen, removed
end

-- The current quote and per-creature availability for adding to this selection.
function C.releaseOptions(db, uids)
  local lines, protected, contract = releaseIndex(db)
  local offer, seen, removed = quote(db, uids, lines, protected, contract)
  if not offer then seen, removed = {}, {} end
  for line, n in pairs(removed) do lines[line] = lines[line] - n end
  local out = {}
  for _, uid in ipairs(Profile.uids(db.profile)) do
    local entry = db.profile.collection[uid]
    if ns.Creatures[entry.key] then
      local gold, commendations = releaseValue(entry)
      local line = Profile.lineRoot(entry.key)
      local reason
      if not seen[uid] then reason = refusal(db, entry, line, lines, protected, contract) end
      out[#out + 1] = { uid = uid, key = entry.key, level = entry.level, gold = gold, commendations = commendations,
        reason = reason, selected = seen[uid] == true }
    end
  end
  return out, offer
end

function ns.Game.releaseCreatures(db, uids)
  if db.run then return false, "inRun" end
  if type(uids) ~= "table" then return false, "releaseSelection" end
  local offer, why = quote(db, uids, releaseIndex(db))
  if not offer then return false, why end
  local p = db.profile
  for _, uid in ipairs(uids) do p.collection[uid] = nil end
  p.gold = p.gold + offer.gold
  p.commendations = C.balance(db) + offer.commendations
  offer.balance = p.commendations
  return true, { offer }
end

function C.week(now)
  if type(now) == "number" and now > 0 and now < math.huge then return floor((now - RESET) / WEEK) end
end

local function stock(week)
  local rows = {}
  for _, row in ipairs(ns.Quartermaster.permanent) do rows[#rows + 1] = row end
  local rotation = ns.Quartermaster.rotation
  if week then rows[#rows + 1] = rotation[week % #rotation + 1] end
  return rows
end

-- #87: the veteran stock. A row may carry `rank` (the Adventurer Rank that opens it) and `weekly` (how many of it the
-- Quartermaster sells in a week, counted from the Tuesday reset like the rotation). profile.qmBought = { week, [item] = n }.
local function boughtThisWeek(p, week, item)
  local b = p.qmBought
  return type(b) == "table" and week ~= nil and b.week == week and floor(tonumber(b[item]) or 0) or 0
end
local function stockLeft(p, week, row)
  if not row.weekly then return nil end
  if not week then return 0 end
  return math.max(0, row.weekly - boughtThisWeek(p, week, row.item))
end
function C.repair(profile)
  local n = balance(profile)
  profile.commendations = n > 0 and n or nil
  local b = profile.qmBought
  if b ~= nil then
    local w = type(b) == "table" and tonumber(b.week) or nil
    if not (w and w == floor(w)) then profile.qmBought = nil
    else
      local out = { week = w }
      for k, v in pairs(b) do
        local n2 = tonumber(v)
        if k ~= "week" and type(k) == "string" and n2 and n2 >= 1 and n2 < math.huge then out[k] = floor(n2) end
      end
      profile.qmBought = out
    end
  end
end

local function check(db, row, week)
  if row.rank and ns.Tomes and ns.Tomes.rank(db.profile) < row.rank then return false, "rankLocked" end
  if row.weekly and stockLeft(db.profile, week, row) < 1 then return false, "quartermasterStock" end
  if row.kind == "creature" then
    -- #73's holiday recruits (`limited`) come only with their event: never for sale, whatever the stock says.
    if not ns.Creatures[row.item] or ns.Creatures[row.item].limited then return false, "unknown" end
  else
    local ok, why = ns.Shop.kind(row.kind).check(db, row)
    if not ok then return false, why end
  end
  if C.balance(db) < row.price then return false, "noCommendations" end
  return true
end

function C.shop(db, now)
  local week = C.week(now)
  local rows = {}
  for _, row in ipairs(stock(week)) do
    local enabled, reason = check(db, row, week)
    local have
    if row.kind ~= "creature" then have = ns.Shop.kind(row.kind).have(db, row) end
    rows[#rows + 1] = { key = row.item, kind = row.kind, price = row.price, have = have,
      week = row.rotating and week or nil, enabled = enabled, reason = reason,
      rank = row.rank, weekly = row.weekly, left = stockLeft(db.profile, week, row) }
  end
  return rows, week
end

function ns.Game.buyQuartermaster(db, key, now, shownWeek)
  local week = C.week(now)
  for _, row in ipairs(stock(week)) do
    if row.item == key then
      if row.rotating and shownWeek ~= week then return false, "quartermasterRotated" end
      local ok, why = check(db, row, week)
      if not ok then return false, why end
      local uid
      if row.kind == "creature" then
        uid = Profile.addCreature(db.profile, row.item, "quartermaster")
      else
        ns.Shop.kind(row.kind).grant(db, row)
      end
      db.profile.commendations = C.balance(db) - row.price
      if row.weekly and week then
        local b = db.profile.qmBought
        if type(b) ~= "table" or b.week ~= week then b = { week = week }; db.profile.qmBought = b end
        b[row.item] = boughtThisWeek(db.profile, week, row.item) + 1
      end
      return true, { { type = "quartermasterBuy", key = key, kind = row.kind, uid = uid,
        price = row.price, balance = db.profile.commendations } }
    end
  end
  return false, "quartermasterRotated"
end
