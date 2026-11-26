local ADDON, ns = ...
-- ns.UI.Data: Candles (Core/Economy.lua). The clock the core is given, the balance and its tooltip, earning
-- from the world (UI/Earn.lua calls D.earn) and the ledger entries the toasts have not shown yet.
local UI = ns.UI
local D = UI.Data

local WEEK, DAY = 604800, 86400

local function seconds(fn, period)
  if type(fn) ~= "function" then return nil end
  local ok, left = pcall(fn)
  -- The client can answer 0 or nonsense just after login: only a time inside the period is believed.
  if ok and type(left) == "number" and left > 0 and left <= period then return left end
  return nil
end

-- Server time in epoch seconds, or nil when the client has no clock to give.
function D.now()
  if type(GetServerTime) ~= "function" then return nil end
  local ok, t = pcall(GetServerTime)
  if ok and type(t) == "number" and t > 0 then return t end
  return nil
end

-- The clock Core/Economy takes: the time, and the client's own weekly and daily resets when it knows them
-- (the core falls back to fixed UTC resets). nil without a clock.
function D.clock()
  local now = D.now()
  if not now then return nil end
  local clock = { now = now }
  if C_DateAndTime then
    local week = seconds(C_DateAndTime.GetSecondsUntilWeeklyReset, WEEK)
    local day = seconds(C_DateAndTime.GetSecondsUntilDailyReset, DAY)
    if week then clock.weekEnds = now + week end
    if day then clock.dayEnds = now + day end
  end
  return clock
end

local function economy()
  local E = ns.Economy
  if E and ns.db and type(ns.db.profile) == "table" then return E end
  return nil
end

function D.hasCurrency()
  return economy() ~= nil
end

-- { name, icon, balance, text, meter, meterSize } for the window header.
function D.currency()
  local E = economy()
  local out = { name = E and E.NAME or "Candles", icon = ns.Theme.Icon(E and E.ICON or "kobold"),
    balance = 0, meter = 0, meterSize = E and E.METER or 100 }
  if E then
    local s = E.summary(ns.db, D.now())
    out.balance, out.meter, out.meterSize = s.balance, s.meter, s.meterSize
  end
  out.text = ns.Util.fmtThousands(out.balance)
  return out
end

local LINE_COLOR = { how = "text", meter = "goldBright", caps = "dim", head = "gold", entry = "text", none = "dim" }

-- Title and body of the balance's tooltip: what Candles are, the meter, this week's limits and the last
-- few earnings.
function D.currencyTip()
  local E = economy()
  local Describe = ns.Describe
  if not (E and Describe and Describe.currencyLines) then return "Candles", nil end
  local now = D.now()
  local s = E.summary(ns.db, now)
  local body = {}
  for _, line in ipairs(Describe.currencyLines(s, now)) do
    body[#body + 1] = { line.text, LINE_COLOR[line.kind] or "text" }
    -- The materials the shop sells, right under the meter (#52).
    if line.kind == "meter" then
      local materials = D.materialsLine and D.materialsLine() or nil
      if materials then body[#body + 1] = { materials, "gold" } end
    end
  end
  return E.NAME .. ": " .. ns.Util.fmtThousands(s.balance), body
end

-- A few words for one grant on the results line: "first clear", "Swift medal", "Heroic win", "first win today",
-- "new best score".
local SOURCE_SHORT = { firstClear = "first clear", heroic = "Heroic win", daily = "first win today", rankedBest = "new best score",
  rank = "rank", event = "holiday", ledger = "ledger", -- #73
  tournament = "tournament grade" } -- #93
function D.candleSourceShort(grant)
  local source = type(grant) == "table" and grant.source or nil
  if source == "medal" then
    local id = tostring(grant.detail or ""):match("^.-:(.+)$")
    local name = id and ns.MedalNames and ns.MedalNames[id] or nil
    return name and (name .. " medal") or "medal"
  end
  return SOURCE_SHORT[source] or tostring(source or "")
end

-- The sources of a result's Candles in one line, in as many words as `level` allows:
-- 1 "first clear 3, Cleared medal 1, Swift medal 1, first win today 2", 2 several medals as one ("medals 2"; a
-- single one keeps its name, #53) and "first win 2" for the day's win, 3 "from 4 rewards". candles = D.result().candles.
function D.candleSources(candles, level)
  local fmtInt = ns.Util.fmtInt
  local grants = candles and candles.grants or {}
  if level >= 3 then return "from " .. fmtInt(#grants) .. (#grants == 1 and " reward" or " rewards") end
  local parts, medals, medalSum, medalAt, medalName = {}, 0, 0, nil, nil
  for _, g in ipairs(grants) do
    if level == 2 and g.source == "medal" then
      medals, medalSum, medalName = medals + 1, medalSum + g.amount, medalName or g.short
      if not medalAt then
        medalAt = #parts + 1
        parts[medalAt] = ""
      end
    else
      local short = (level == 2 and g.source == "daily") and "first win" or g.short
      parts[#parts + 1] = short .. " " .. fmtInt(g.amount)
    end
  end
  if medalAt then
    parts[medalAt] = (medals == 1 and (medalName .. " ") or "medals ") .. fmtInt(medalSum)
  end
  return table.concat(parts, ", ")
end

-- One line for chat (/pp candles).
function D.currencyLine()
  local E = economy()
  if not E then return nil end
  local s = E.summary(ns.db, D.now())
  return ns.Describe.candles(s.balance) .. ". Next one from kills and quests: " .. ns.Util.fmtInt(s.meter) .. " / " ..
    ns.Util.fmtInt(s.meterSize) .. "."
end

-- Something the player did in the world (UI/Earn.lua): commits it, then lets the header and the toasts
-- catch up. Returns the core's events and reason.
function D.earn(source, key, opts)
  local E = economy()
  if not E then return {}, "noCore" end
  local events, reason = E.earn(ns.db, source, key, D.clock(), opts)
  if #events > 0 then
    -- Poke repaints the header (the meter line moves with every kill while the window is open) and
    -- starts a toast when a Candle or a weekly limit is waiting for one.
    if ns.Toasts then ns.Toasts.Poke() elseif UI.RefreshCurrency then UI.RefreshCurrency() end
  end
  return events, reason
end

-- Is there anything the toasts have not shown yet?
function D.toastsWaiting()
  local E = economy()
  return E ~= nil and #E.unseen(ns.db) > 0
end

-- What the toasts still have to show: a list of { title, text, amount | cap }, and the serial to hand back
-- to D.toastsSeen once they are queued.
function D.toasts()
  local E = economy()
  if not (E and ns.Describe and ns.Describe.currencyToasts) then return {}, 0 end
  local entries, serial = E.unseen(ns.db)
  if #entries == 0 then return {}, serial end
  return ns.Describe.currencyToasts(entries), serial
end

function D.toastsSeen(serial)
  local E = economy()
  if E then E.markSeen(ns.db, serial) end
end
