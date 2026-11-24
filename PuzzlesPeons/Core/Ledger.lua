local ADDON, ns = ...
-- The Innkeeper's Ledger (#73): a daily login bonus. Pure: no WoW API and no clock of its own; the UI passes the clock
-- (UI.Data.clock), and Core/Daily.lua turns it into the daily period (the "WoW day", from one daily reset to the next).
--
-- The first time the window opens in a daily period, the ledger stamps its next line and pays it. Seven lines make a
-- week of the ledger: days 1 to 6 pay gold, supplies, an essence or an Idol of Awakening, and day 7 pays a Candle.
-- A missed day pauses the ledger (the next stamp is simply the next line); it never resets it. After day 7 the ledger
-- turns its page and starts again at day 1, and the essence on day 3 moves to the next colour.
--
-- State: profile.ledger = { stamps = <lines stamped, ever>, day = <the day number of the last stamp> } (optional, nil
-- until the first stamp). The stamp is a commit like any other: the reward is in the profile before the panel plays.
--
-- Candles: day 7 pays Economy's "ledger" source, keyed by the day, inside its own weekly family (a guard cap of 2). A page
-- needs seven different days, so it pays at most one Candle a week. It is repeatable, so it adds nothing to DESIGN's one-time
-- total (123); DESIGN's weekly budget counts it.

local Ledger = {}
ns.Ledger = Ledger

local floor = math.floor

Ledger.DAYS = 7
-- The essence a page's day 3 pays, by page: the colours in ns.MaterialOrder in turn.
-- Each line: kind = "gold" (amount), "supply" (item, amount), "essence" (amount), "idol" (amount), "candle" (amount).
Ledger.LINES = {
  { kind = "gold", amount = 250 },
  { kind = "supply", item = "minor_healing_potion", amount = 2 },
  { kind = "essence", amount = 1 },
  { kind = "gold", amount = 500 },
  { kind = "idol", amount = 1 },
  { kind = "supply", item = "elixir_of_the_mongoose", amount = 2 },
  { kind = "candle", amount = 1 },
}
-- What an Idol line pays instead when the profile cannot hold another Idol.
Ledger.IDOL_FALLBACK_GOLD = 200
-- A saved stamp day this far ahead of the clock is clock jitter (the day counts as stamped); further ahead, the clock is
-- believed and the ledger stamps today, so a clock that was once wrong never locks the ledger.
Ledger.BACKSTEP_DAYS = 1

local function int(v, lo)
  local n = tonumber(v)
  if not n or n ~= n or n == math.huge or n == -math.huge then return lo end
  n = floor(n)
  if n < lo then n = lo end
  return n
end

-- Cleans profile.ledger in place; nil for anything that is not a table.
function Ledger.repair(t)
  if type(t) ~= "table" then return nil end
  t.stamps = int(t.stamps, 0)
  local d = tonumber(t.day)
  t.day = (d and d == d and d > 0 and d < 1e7) and floor(d) + 0.0 or nil
  return t
end

-- The essence a page pays (page 1 = the first colour).
function Ledger.essence(page)
  local order = ns.MaterialOrder or {}
  if #order == 0 then return nil end
  return order[((page - 1) % #order) + 1]
end

-- One line of a page, filled in: { day, kind, amount, item }.
function Ledger.line(day, page)
  local src = Ledger.LINES[day]
  if not src then return nil end
  local out = { day = day, kind = src.kind, amount = src.amount, item = src.item }
  if src.kind == "essence" then out.item = Ledger.essence(page or 1) end
  if src.kind == "idol" then out.item = ns.Awoken and ns.Awoken.ITEM or "idol_of_awakening" end
  return out
end

local function state(p)
  return type(p) == "table" and type(p.ledger) == "table" and p.ledger or nil
end

-- Where the ledger stands: { stamps, page (1 for the first week), next (the line the next stamp takes, 1..7), done (the
-- lines of this page already stamped), today (true when today's stamp is spent), lines = { line, ... } with `stamped` }.
-- clock is optional; without one `today` is false.
function Ledger.view(p, clock)
  local s = state(p)
  local stamps = s and s.stamps or 0
  local today = false
  local date = clock and ns.Daily and ns.Daily.date(clock) or nil
  if date and s and s.day then
    local ahead = s.day - date.day
    today = ahead >= 0 and ahead <= Ledger.BACKSTEP_DAYS
  end
  -- The page on show: the one the next stamp goes on, except right after a page is finished today (day 7 still shows).
  local done = stamps % Ledger.DAYS
  local page = floor(stamps / Ledger.DAYS) + 1
  if today and done == 0 and stamps > 0 then done, page = Ledger.DAYS, page - 1 end
  local lines = {}
  for day = 1, Ledger.DAYS do
    local l = Ledger.line(day, page)
    l.stamped = day <= done
    lines[day] = l
  end
  return { stamps = stamps, page = page, done = done, next = (stamps % Ledger.DAYS) + 1, today = today, lines = lines }
end

-- Is a stamp due? true, or false and a reason: "noProfile", "noStarter", "noClock", "stamped" (today's is spent).
function Ledger.due(p, clock)
  if type(p) ~= "table" then return false, "noProfile" end
  if not p.starter then return false, "noStarter" end
  local date = ns.Daily and ns.Daily.date(clock) or nil
  if not date then return false, "noClock" end
  local s = state(p)
  if s and s.day then
    local ahead = s.day - date.day
    if ahead >= 0 and ahead <= Ledger.BACKSTEP_DAYS then return false, "stamped" end
  end
  return true
end

-- Pays one line into the profile. Returns what was paid: { gold, items = { key, ... }, supplies = { key = n }, candles }.
local function pay(db, line, dayNumber, clock, events)
  local p = db.profile
  local paid = { gold = 0, items = {}, supplies = {}, candles = 0 }
  if line.kind == "gold" then
    p.gold = (tonumber(p.gold) or 0) + line.amount
    paid.gold = line.amount
  elseif line.kind == "supply" then
    if type(p.bag) ~= "table" then p.bag = {} end
    local have = tonumber(p.bag[line.item]) or 0
    local max = ns.Profile and ns.Profile.BAG_MAX or 99
    local add = math.max(0, math.min(line.amount, max - have))
    if add > 0 then p.bag[line.item] = have + add; paid.supplies[line.item] = add end
  elseif line.kind == "essence" then
    if line.item and ns.Game and ns.Game.grantMaterial(db, line.item, line.amount) then
      for _ = 1, line.amount do paid.items[#paid.items + 1] = line.item end
    end
  elseif line.kind == "idol" then
    local got = ns.Awoken and ns.Awoken.grant(p, line.amount) or 0
    for _ = 1, got do paid.items[#paid.items + 1] = line.item end
    if got == 0 then
      p.gold = (tonumber(p.gold) or 0) + Ledger.IDOL_FALLBACK_GOLD
      paid.gold = Ledger.IDOL_FALLBACK_GOLD
    end
  elseif line.kind == "candle" and ns.Economy then
    local key = "ledger:" .. string.format("%d", dayNumber)
    for _, ev in ipairs(ns.Economy.grant(db, "ledger", key, line.amount, clock, { detail = "day 7" })) do
      events[#events + 1] = ev
      if ev.type == "currency" then paid.candles = paid.candles + ev.amount end
    end
  end
  return paid
end

-- Stamps today's line and pays it. Returns events ({ type = "ledgerStamp", day (1..7), page, line, paid, dayNumber }
-- first, then any Candle events), or nil and a reason (Ledger.due's).
function Ledger.stamp(db, clock)
  local p = type(db) == "table" and db.profile or nil
  local ok, why = Ledger.due(p, clock)
  if not ok then return nil, why end
  local date = ns.Daily.date(clock)
  local s = state(p) or { stamps = 0 }
  p.ledger = s
  local day = (s.stamps % Ledger.DAYS) + 1
  local page = floor(s.stamps / Ledger.DAYS) + 1
  local line = Ledger.line(day, page)
  s.stamps = s.stamps + 1
  s.day = date.day
  local events = {}
  local paid = pay(db, line, date.day, clock, events)
  table.insert(events, 1, { type = "ledgerStamp", day = day, page = page, line = line, paid = paid, dayNumber = date.day })
  return events
end
