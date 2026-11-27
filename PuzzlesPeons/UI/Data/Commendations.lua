local ADDON, ns = ...
local UI, C = ns.UI, ns.Commendations
local D = UI.Data
local fmt = ns.Util.fmtThousands

D.RELEASE_SOFT_LIMIT = C.SOFT_LIMIT

local REASONS = {
  releaseLast = "Last of its line",
  releaseTeam = "On a saved team",
  releaseHelper = "Shared as your helper",
  releaseContract = "Active contract",
  releaseSelection = "Pick creatures to release.",
  noCommendations = "You need more Commendations.",
  quartermasterRotated = "This offer is no longer available.",
  quartermasterStock = "Sold out until the weekly reset.",
  rankLocked = "Your Adventurer Rank is too low for this.",
  full = "You cannot hold any more of these.",
}

function D.commendationReason(code)
  return REASONS[code] or D.reason(code)
end

function D.commendationAmount(amount)
  return fmt(amount) .. (amount == 1 and " Commendation" or " Commendations")
end

function D.releaseRewards(offer)
  return fmt(offer.gold) .. " gold and " .. D.commendationAmount(offer.commendations)
end

-- The release list: the copies that can go first, then the kept ones (#110: the list opened on rows nobody can release),
-- each group in the core's order. Returns rows, offer, balance, and how many rows are kept.
function D.releaseOptions(uids)
  local all, offer = C.releaseOptions(ns.db, uids)
  local rows, kept = {}, {}
  for _, row in ipairs(all) do
    if row.reason then kept[#kept + 1] = row else rows[#rows + 1] = row end
  end
  local nKept = #kept
  for _, row in ipairs(kept) do rows[#rows + 1] = row end
  for _, row in ipairs(rows) do
    row.name, row.icon = D.name(row.key), D.icon(row.key)
    -- Wave 6: the short form ("Lv 40 | 295 gold, 21 Commendations"), so a level-40 4-star's payout clears the button.
    row.detail = "Lv " .. fmt(row.level) .. " | " ..
      (row.reason and D.commendationReason(row.reason) or (fmt(row.gold) .. " gold, " .. D.commendationAmount(row.commendations)))
    if row.reason then row.reason = D.commendationReason(row.reason) end
  end
  return rows, offer, C.balance(ns.db), nKept
end

function D.releaseCreatures(uids)
  local ok, result = D.game("releaseCreatures", uids)
  if not ok then return nil, D.commendationReason(result) end
  return result[1]
end

function D.quartermasterWeek()
  return C.week(D.now())
end

-- #102: does any owned creature still have a locked awakening? (An Idol of Awakening has a use.)
function D.anyAwakeningLocked()
  local p = D.profile()
  if not (p and ns.Awoken and type(p.collection) == "table") then return true end
  for _, e in pairs(p.collection) do
    if type(e) == "table" and not ns.Awoken.full(e) then return true end
  end
  return false
end

-- #102: the content rows marked `whileLocked` (the Idol), by item key.
local function whileLocked()
  local out = {}
  for _, row in ipairs(ns.Quartermaster and ns.Quartermaster.permanent or {}) do
    if row.whileLocked then out[row.item] = true end
  end
  return out
end

function D.quartermasterItems()
  local rows, week = C.shop(ns.db, D.now())
  -- #102: the Idol row hides while every owned creature's awakenings are all open, and comes back when one is locked.
  local hide = whileLocked()
  if next(hide) and not D.anyAwakeningLocked() then
    local kept = {}
    for _, row in ipairs(rows) do if not hide[row.key] then kept[#kept + 1] = row end end
    rows = kept
  end
  -- Three groups, in this order: what is always in stock, this week's boss recruit, and (#87) the veteran stock: a tier for each
  -- Adventurer Rank, a few a week. The boss stays above the veteran stock so a longer stock never pushes it off the list.
  local always, boss, veteran = {}, {}, {}
  for _, row in ipairs(rows) do
    local creature = row.kind == "creature"
    local name = creature and D.name(row.key) or D.itemName(row.key)
    local icon = creature and D.icon(row.key) or D.itemIcon(row.key)
    local detail = creature and "Level 1 recruit" or
      (row.kind == "material" and "Material" or row.kind == "tome" and "Feeds a creature XP" or "Unlocks one awakening")
    local reason = row.reason and D.commendationReason(row.reason)
    if row.kind == "tome" then
      local xp = ns.Tomes and ns.Tomes.xp(row.key) or 0
      detail = fmt(xp) .. " XP | " .. fmt(row.left or 0) .. " of " .. fmt(row.weekly or 0) .. " left"
      if row.reason == "rankLocked" then
        detail = "Opens at Rank " .. fmt(row.rank)
        reason = "Opens at Adventurer Rank " .. fmt(row.rank) .. "."
      end
    end
    local group = row.week and boss or row.rank and veteran or always
    group[#group + 1] = { key = row.key, week = row.week, name = name, icon = icon, count = 1,
      detail = detail, have = row.have, button = D.commendationAmount(row.price), buttonW = 116, enabled = row.enabled, reason = reason,
      buyTip = "Spend " .. D.commendationAmount(row.price) .. " for one " .. name .. ".",
      tip = { "Costs " .. D.commendationAmount(row.price) .. ".",
        row.week and "Boss stock changes Tuesday at 15:00 UTC."
          or (row.kind == "tome" and "The week's stock resets Tuesday at 15:00 UTC.")
          or detail .. "." } }
  end
  local out = { { head = "Always in stock" } }
  for _, item in ipairs(always) do out[#out + 1] = item end
  if #boss > 0 then
    out[#out + 1] = { head = "This week's boss recruit" }
    for _, item in ipairs(boss) do out[#out + 1] = item end
  end
  if #veteran > 0 then
    out[#out + 1] = { head = "Veteran stock" }
    for _, item in ipairs(veteran) do out[#out + 1] = item end
  end
  return out, D.commendationAmount(C.balance(ns.db)), week
end

function D.buyQuartermaster(key, week)
  local ok, result = D.game("buyQuartermaster", key, D.now(), week)
  if not ok then return nil, D.commendationReason(result) end
  if UI.RefreshNav then UI.RefreshNav() end
  return true
end
