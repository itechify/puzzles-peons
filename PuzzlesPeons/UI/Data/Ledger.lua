local ADDON, ns = ...
-- ns.UI.Data: the Innkeeper's Ledger (#73, Core/Ledger.lua) for its panel (UI/Ledger.lua). The clock is UI.Data.clock.
local UI = ns.UI
local D = UI.Data
local fmtInt = ns.Util.fmtInt

-- One line as the panel shows it: { day, kind, icon, amount ("250", "x2", ""), name ("Gold", "Minor Healing Potion"),
-- short (the words under the cell), stamped }.
local function lineView(l)
  local out = { day = l.day, kind = l.kind, stamped = l.stamped, item = l.item, count = l.amount }
  if l.kind == "gold" then
    out.icon, out.name, out.amount, out.short = D.itemIcon("gold"), "Gold", fmtInt(l.amount), fmtInt(l.amount) .. " gold"
  elseif l.kind == "supply" then
    local s = ns.Supplies and ns.Supplies[l.item]
    out.icon, out.name = s and s.icon or D.itemIcon("gold"), s and s.name or l.item
    out.amount, out.short = "x" .. fmtInt(l.amount), fmtInt(l.amount) .. " potions"
    if l.item == "elixir_of_the_mongoose" then out.short = fmtInt(l.amount) .. " elixirs" end
  elseif l.kind == "essence" or l.kind == "idol" then
    out.icon, out.name = D.itemIcon(l.item), D.itemName(l.item)
    out.amount = l.amount > 1 and ("x" .. fmtInt(l.amount)) or ""
    out.short = l.kind == "idol" and "an Idol" or "an essence"
  elseif l.kind == "candle" then
    local cur = D.currency and D.currency() or nil
    out.icon, out.name = cur and cur.icon or D.itemIcon("gold"), l.amount == 1 and "Candle" or "Candles"
    out.amount, out.short = "", fmtInt(l.amount) .. (l.amount == 1 and " Candle" or " Candles")
  end
  return out
end

-- The ledger's page as the panel shows it: { page, done, next, today, lines = { line view x7 } }, or nil without a
-- core or a starter.
function D.ledger(clock)
  local L, p = ns.Ledger, D.profile()
  if not (L and p and p.starter) then return nil end
  local v = L.view(p, clock or D.clock())
  local out = { page = v.page, done = v.done, next = v.next, today = v.today, stamps = v.stamps, lines = {} }
  for i, l in ipairs(v.lines) do out.lines[i] = lineView(l) end
  return out
end

-- Is today's stamp still to come? (The window's first open of the day stamps it.)
function D.ledgerDue()
  local L, p = ns.Ledger, D.profile()
  if not (L and p) then return false end
  return (L.due(p, D.clock())) == true
end

-- Stamps today's line (a core commit, saved before the panel plays). Returns the stamp event and the line's view, or
-- nil and the reason code.
function D.stampLedger()
  local ev, events = D.game("stampLedger", D.clock())
  if not ev then return nil, events end
  local l = ev.line
  l.stamped = true
  return ev, lineView(l)
end

-- What a stamp paid, in words: "250 gold", "2 Minor Healing Potions", "a Cinder Shard", "1 Candle".
function D.ledgerPaidText(ev)
  if not ev then return "" end
  local paid, line = ev.paid or {}, ev.line or {}
  if line.kind == "candle" then
    if (paid.candles or 0) > 0 then return ns.Describe.candles(paid.candles) end
    return "a Candle (this week's is already paid)"
  end
  if line.kind == "supply" then
    local n = 0
    for _, v in pairs(paid.supplies or {}) do n = n + v end
    local s = ns.Supplies and ns.Supplies[line.item]
    if n == 0 then return "nothing: your bag is full of them" end
    return fmtInt(n) .. " " .. (s and s.name or line.item) .. (n == 1 and "" or "s")
  end
  if (paid.gold or 0) > 0 and #(paid.items or {}) == 0 then return fmtInt(paid.gold) .. " gold" end
  if #(paid.items or {}) > 0 then
    local it = paid.items[1]
    local name = D.itemName(it)
    local article = name:find("^[AEIOUaeiou]") and "an " or "a "
    return (#paid.items == 1 and (article .. name) or (fmtInt(#paid.items) .. " x " .. name))
  end
  return ""
end
