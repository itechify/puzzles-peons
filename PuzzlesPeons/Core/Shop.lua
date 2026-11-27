local ADDON, ns = ...
-- The Candle shop: the other things Candles buy (after recruit draws and continues). Pure, and a commit
-- layer like Core/Economy and Core/Draws: Shop.buy changes db synchronously and returns an event log, and
-- a refusal returns false plus a reason and changes nothing (no Candle spent).
--
-- What is for sale is data: ns.ShopRows (Content/Shop.lua), one row per offer, with its price. What a row
-- *does* is its kind, and kinds are a registry, so a later system adds its own without touching this file
-- or the shop screen:
--
--   ns.Shop.register("latent", {
--     describe = function(row) return { name = "...", icon = "...", detail = "..." } end,   -- what the row sells
--     have     = function(db, row) return n end,            -- how many the player holds (nil: nothing to count)
--     check    = function(db, row) return true end,         -- or false, reason: is there room, is it unlocked
--     grant    = function(db, row) end,                     -- gives it; only ever called after check passed
--   })
--   ns.Shop.addRow({ key = "latent_token", kind = "latent", price = 4, section = "upgrades",
--     how = "Also earned by ..." })
--
-- Both calls work whatever the load order: rows and kinds are looked up when the shop is listed or bought
-- from, never when a file loads. Every row must say how the same thing is earned without Candles (`how`):
-- Candles are a shortcut, never the only way.
--
-- Two kinds ship: "material" (evolution materials, through Game.grantMaterial) and "supply" (a bundle of
-- one supply into the bag).

local Shop = {}
ns.Shop = Shop

local floor = math.floor

Shop.MATERIAL_MAX = 9999   -- the ceiling Game.grantMaterial clamps at: a purchase past it is refused instead

local kinds = {}

-- Registers (or replaces) a row kind. See the header for the handler's fields.
function Shop.register(kind, handler)
  if type(kind) ~= "string" or type(handler) ~= "table" then return false end
  kinds[kind] = handler
  return true
end

function Shop.kind(kind)
  return kinds[kind]
end

-- Adds a row to the shop (a row with the same key is replaced). Returns the row.
function Shop.addRow(row)
  ns.ShopRows = ns.ShopRows or {}
  for i, r in ipairs(ns.ShopRows) do
    if r.key == row.key then
      ns.ShopRows[i] = row
      return row
    end
  end
  ns.ShopRows[#ns.ShopRows + 1] = row
  return row
end

local function findRow(key)
  for _, row in ipairs(ns.ShopRows or {}) do
    if row.key == key then return row end
  end
  return nil
end

local function count(row)
  local n = floor(tonumber(row.count) or 1)
  return n >= 1 and n or 1
end

------------------------------------------------------------------------ the two shipped kinds

-- "Evolves, upgrades Fire." (the row is 220 px): the colour of the creatures that evolve with this material (limit break
-- and plus points take the same essence, Progression.upgradeMaterial).
local function materialUse(itemKey)
  local attr
  for _, key in ipairs(ns.Util.keys(ns.Creatures or {})) do
    local c = ns.Creatures[key]
    if c.evolveItem == itemKey then attr = c.attr break end
  end
  local info = attr and ns.Orbs and ns.Orbs.info and ns.Orbs.info[attr]
  if not info then return "Used to evolve creatures." end
  return "Evolves, upgrades " .. info.name .. "."
end

Shop.register("material", {
  describe = function(row)
    local item = ns.Items and ns.Items[row.item]
    return { name = item and item.name or tostring(row.item), icon = item and item.icon or nil,
      detail = materialUse(row.item) }
  end,
  have = function(db, row)
    local items = db.profile.items
    return type(items) == "table" and tonumber(items[row.item]) or 0
  end,
  check = function(db, row)
    local item = ns.Items and ns.Items[row.item]
    if not item or item.kind ~= "material" then return false, "unknown" end
    local items = db.profile.items
    local have = type(items) == "table" and tonumber(items[row.item]) or 0
    if have + count(row) > Shop.MATERIAL_MAX then return false, "full" end
    return true
  end,
  grant = function(db, row)
    ns.Game.grantMaterial(db, row.item, count(row))
  end,
})

Shop.register("supply", {
  describe = function(row)
    local s = ns.Supplies and ns.Supplies[row.item]
    local n = count(row)
    -- The discount is against the gold price on Home, so the row says what the bundle costs there. The shop puts
    -- "You have N." in front, so the line names who sells it to keep the price from reading as gold held.
    local detail = s and ("Supplies sells " .. string.format("%d", n) .. " for " ..
      ns.Util.fmtThousands((s.cost or 0) * n) .. " gold.") or ""
    return { name = s and s.name or tostring(row.item), icon = s and s.icon or nil, detail = detail }
  end,
  have = function(db, row)
    local bag = db.profile.bag
    return type(bag) == "table" and tonumber(bag[row.item]) or 0
  end,
  check = function(db, row)
    if not (ns.Supplies and ns.Supplies[row.item]) then return false, "unknown" end
    local bag = db.profile.bag
    local have = type(bag) == "table" and tonumber(bag[row.item]) or 0
    -- A bundle that only partly fits is refused, never cut short.
    if have + count(row) > ns.Profile.BAG_MAX then return false, "full" end
    return true
  end,
  grant = function(db, row)
    local p = db.profile
    if type(p.bag) ~= "table" then p.bag = {} end
    p.bag[row.item] = (tonumber(p.bag[row.item]) or 0) + count(row)
  end,
})

------------------------------------------------------------------------ listing and buying

local function price(row)
  local n = tonumber(row.price)
  if not n or n ~= floor(n) or n < 1 then return nil end
  return n
end

-- A row is for sale when it has a key, a registered kind, a whole positive price and its `how`.
function Shop.valid(row)
  return type(row) == "table" and type(row.key) == "string" and kinds[row.kind] ~= nil and price(row) ~= nil
    and type(row.how) == "string" and row.how ~= ""
end

-- What the shop screen shows, in ns.ShopRows order: { key, kind, section, name, icon, detail, count, price,
-- have, how, affordable, blocked } per row. `blocked` is the reason a purchase would be refused before the
-- price is looked at ("full", "unknown"), or nil. Rows that are not valid are left out. Creates nothing.
function Shop.list(db)
  local out = {}
  local p = type(db) == "table" and db.profile or nil
  if type(p) ~= "table" then return out end
  local balance = ns.Economy.balance(db)
  for _, row in ipairs(ns.ShopRows or {}) do
    if Shop.valid(row) then
      local kind = kinds[row.kind]
      local d = kind.describe and kind.describe(row) or {}
      local ok, why = true, nil
      if kind.check then ok, why = kind.check(db, row) end
      out[#out + 1] = { key = row.key, kind = row.kind, section = row.section, name = d.name or row.key,
        icon = d.icon, detail = d.detail, count = count(row), price = price(row),
        have = kind.have and kind.have(db, row) or nil, how = row.how,
        affordable = balance >= price(row), blocked = (not ok) and (why or "blocked") or nil }
    end
  end
  return out
end

-- Buys one row. Check first (the row, its kind, room for what it gives, the Candles), then spend and grant
-- in the same call. now: the clock for the ledger (optional).
-- Returns true, events: the spend ({ type = "currencySpend", ... }), then
--   { type = "shopBuy", key, kind, item, count, price, balance, have }
-- or false, "noProfile" | "unknownRow" | "unknownKind" | "funds", or the kind's own reason ("full", "unknown").
function Shop.buy(db, key, now)
  local p = type(db) == "table" and db.profile or nil
  if type(p) ~= "table" then return false, "noProfile" end
  local row = findRow(key)
  if not row then return false, "unknownRow" end
  local kind = kinds[row.kind]
  if not kind or not Shop.valid(row) then return false, "unknownKind" end
  if kind.check then
    local ok, why = kind.check(db, row)
    if not ok then return false, why or "blocked" end
  end
  local cost = price(row)
  if not ns.Economy.canAfford(db, cost) then return false, "funds" end
  local d = kind.describe and kind.describe(row) or {}
  local n = count(row)
  local label = (d.name or row.key) .. (n > 1 and (" x" .. ns.Util.fmtInt(n)) or "")
  local ok, spent = ns.Economy.spend(db, cost, label, now)
  if not ok then return false, spent end
  kind.grant(db, row)
  local events = {}
  for i = 1, #spent do events[#events + 1] = spent[i] end
  events[#events + 1] = { type = "shopBuy", key = row.key, kind = row.kind, item = row.item, count = n, price = cost,
    balance = ns.Economy.balance(db), have = kind.have and kind.have(db, row) or nil }
  return true, events
end
