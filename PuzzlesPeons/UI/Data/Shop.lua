local ADDON, ns = ...
-- ns.UI.Data: the Candle shop (Core/Shop.lua) for the Recruit screen's Shop tab. Rows are painted from
-- what the core lists (name, icon, detail, count, price, what the player holds), so a row kind a later
-- system registers shows up here without any change to the screen.
local UI = ns.UI
local D = UI.Data
local fmtInt = ns.Util.fmtInt

local function shop()
  local Shop = ns.Shop
  if Shop and ns.Economy and ns.db and type(ns.db.profile) == "table" then return Shop end
  return nil
end

function D.shopOn()
  return shop() ~= nil
end

D.SHOP_NOTE = "All of this is also earned by playing. Tooltips say how."

-- Why a row cannot be bought, as a sentence. nil when it can.
local function refusal(row, balance)
  if row.blocked == "full" then return "You cannot hold any more of these." end
  if row.blocked then return "Not available right now." end
  if not row.affordable then
    return "You need " .. ns.Describe.candles(row.price) .. " and have " .. fmtInt(balance) .. "."
  end
  return nil
end

-- The shop as the list shows it: section headings and rows in one flat list.
-- A heading is { head = name }. A row is { key, name, icon, count, detail, have, price, button, enabled,
-- reason, tip = { lines } }. nil when this core has no shop.
function D.shopItems()
  local Shop = shop()
  if not Shop then return nil end
  local balance = ns.Economy.balance(ns.db)
  local rows = Shop.list(ns.db)
  local sections, order, known = {}, {}, {}
  for _, s in ipairs(ns.ShopSections or {}) do
    sections[s.key] = { name = s.name, rows = {} }
    order[#order + 1] = s.key
    known[s.key] = true
  end
  local fallback = order[#order]
  -- Latent tokens show once latent slots have opened (progressive disclosure, #53: UI/Data/Features.lua).
  local tokensOpen = D.featureOpen == nil or D.featureOpen("latents")
  for _, row in ipairs(rows) do
    local key = known[row.section] and row.section or fallback
    if key and (tokensOpen or row.kind ~= "latent") then table.insert(sections[key].rows, row) end
  end
  local out = {}
  for _, key in ipairs(order) do
    local s = sections[key]
    if #s.rows > 0 then
      out[#out + 1] = { head = s.name }
      for _, row in ipairs(s.rows) do
        local reason = refusal(row, balance)
        local tip = {}
        if row.detail and row.detail ~= "" then tip[#tip + 1] = row.detail end
        if row.have then tip[#tip + 1] = { "You have " .. fmtInt(row.have) .. ".", "dim" } end
        tip[#tip + 1] = { row.how, "goldBright" }
        if reason then tip[#tip + 1] = { reason, "bad" } end
        out[#out + 1] = { key = row.key, name = row.name, icon = row.icon or ns.Theme.Icon("unknown"), count = row.count,
          detail = row.detail or "", have = row.have, price = row.price, button = ns.Describe.candles(row.price),
          enabled = reason == nil, reason = reason, tip = tip }
      end
    end
  end
  return out
end

-- Buys one row. Returns true, or nil plus a sentence. Committed when this returns.
function D.shopBuy(key)
  local Shop = shop()
  if not Shop then return nil, D.reason("noCore") end
  local ok, events = Shop.buy(ns.db, key, D.clock())
  if not ok then
    if events == "full" then return nil, "You cannot hold any more of these." end
    return nil, D.reason(events)
  end
  -- A material can make an evolution ready: the header balance and the Team badge follow at once.
  if UI.RefreshCurrency then UI.RefreshCurrency() end
  if UI.RefreshNav then UI.RefreshNav() end
  return true
end
