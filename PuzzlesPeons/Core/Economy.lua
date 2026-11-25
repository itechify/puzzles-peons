local ADDON, ns = ...
-- The earned currency (Candles): balance, the world meter, weekly caps, idempotency keys and the
-- ledger of recent earnings. Pure: no WoW API and no clock of its own. A commit layer like Core/Game:
-- every function changes db synchronously and returns an event log, and a refusal returns an empty
-- list plus a reason and changes nothing.
--
-- State lives in db.profile.economy (account-wide, nil until the first grant):
--   { balance, earned, spent, meter, serial, told, clock, keys = { [key] = expiry }, keyCount,
--     week = { ends, used = { [family] = n }, told = { [family] = true } },
--     log = { { n, t, a, s, d } } }       -- newest last; a = amount, s = source, d = detail
--
-- `now` is epoch seconds (the UI passes GetServerTime()), or { now, weekEnds, dayEnds } when the caller
-- knows the client's reset times, or nil. Without a clock nothing expires or rolls over and the sources
-- marked `clock = true` are refused, so a caller that has none (tests, the simulator) still gets the
-- one-time grants.
--
-- Every key has an expiry, the end of the period it guards, so pruning only ever drops keys that could
-- no longer block anything. Callers build keys with string.format("%d", ...), never `..` on a number
-- (Lua 5.3 writes a float id as "101.0").

local Economy = {}
ns.Economy = Economy

local floor = math.floor

Economy.NAME, Economy.NAME_ONE = "Candles", "Candle"
Economy.ICON = "kobold"        -- a Theme.Icon key: the verified candle icon
Economy.METER = 100            -- meter points that pay one Candle
Economy.MAX_BALANCE = 99999
-- What Candles buy, in one place: a recruit draw (Core/Draws.lua) and a continue after a defeat
-- (Game.continueRun).
Economy.PRICE = { draw = 5, continue = 2 }
Economy.LOG_MAX = 30
Economy.KEYS_MAX = 2000

local DAY, WEEK = 86400, 604800
Economy.DAY, Economy.WEEK = DAY, WEEK
-- Fallback resets when the caller gives none: 15:00 UTC every day, and Tuesday 15:00 UTC for the week.
-- (Epoch 0 was a Thursday, so the first Tuesday 15:00 is 5 days and 15 hours in.)
local DAY_OFFSET, WEEK_OFFSET = 15 * 3600, 5 * DAY + 15 * 3600
local SLACK = 3600             -- a reset hint may be this far past one period away
local BACKSTEP = DAY           -- a clock this far behind the last one seen is treated as jitter

-- Weekly caps by source family, for the whole account (the db is account-wide, so alts share them).
Economy.CAPS = { world = 100, dungeon = 20, raid = 16, pvp = 6, bounty = 3 }
Economy.FAMILIES = { "world", "dungeon", "raid", "pvp", "bounty" }
-- #73: the Innkeeper's Ledger (its day 7, Core/Ledger.lua) and the holiday events' yearly first clears (Core/Events.lua).
-- Repeatable sources in weekly families of their own. Their own rules already hold them to one ledger Candle a week (a page
-- takes seven days) and 4 an event a year (its stages, once each); the caps sit above that as a guard, so the "weekly limit
-- reached" toast never shows in normal play.
Economy.CAPS.ledger, Economy.CAPS.event = 2, 8
Economy.FAMILIES[#Economy.FAMILIES + 1] = "ledger"
Economy.FAMILIES[#Economy.FAMILIES + 1] = "event"
-- #93: the Ranking Tournament's grade prizes (A and S, 1 Candle each, once a week; Core/Tournament.lua). The cap is the
-- whole of it: 2 a week.
Economy.CAPS.tournament = 2
Economy.FAMILIES[#Economy.FAMILIES + 1] = "tournament"

-- points: feeds the meter (Economy.feed). amount: paid at once (Economy.grant).
-- life: how long the key blocks a repeat, in seconds, or "day" / "week" (until that reset).
-- clock = true: refused without a clock, because the key only means something inside its period.
Economy.SOURCES = {
  kill = { points = 2 },                       -- a kill that gave experience (no key: paired in the UI)
  instanceKill = { points = 1 },               -- the same inside a dungeon or raid
  quest = { points = 25, keyed = true, life = WEEK },
  area = { points = 10, keyed = true, life = WEEK },
  level = { points = 40, keyed = true, life = WEEK },
  meter = { amount = 1, family = "world" },    -- a full meter (paid by feed, never by a caller)
  boss = { amount = 1, family = "dungeon", life = "day" },
  raidBoss = { amount = 2, family = "raid", life = "day" },
  battleground = { amount = 1, family = "pvp", life = 600 },
  firstClear = { amount = 3, life = WEEK },    -- once ever: guarded by the dungeon's clear count
  medal = { amount = 1, life = WEEK },         -- once ever: guarded by profile.medals
  heroic = { amount = 2, life = "week", clock = true },   -- each dungeon's Heroic, once a week
  daily = { amount = 2, life = "day", clock = true },     -- the first win of the day
  -- A new personal best in a score-ranked dungeon (#52), once a week per dungeon: the score keeps a purpose
  -- after its four rank rewards are collected.
  rankedBest = { amount = 1, life = "week", clock = true },
  bounty = { amount = 1, family = "bounty", life = "week", clock = true }, -- #68
  ledger = { amount = 1, family = "ledger", life = "week", clock = true }, -- #73: the ledger's day 7
  event = { amount = 1, family = "event", clock = true },                  -- #73: an event stage, once a year (own key life)
  tournament = { amount = 1, family = "tournament", clock = true },        -- #93: a tournament grade, once a week (own key life)
}

function Economy.new()
  return { balance = 0, earned = 0, spent = 0, meter = 0, serial = 0, told = 0,
    keys = {}, keyCount = 0, week = { ends = 0, used = {}, told = {} }, log = {} }
end

------------------------------------------------------------------------ state and repair

local function int(v, lo, hi)
  local n = tonumber(v)
  if not n or n ~= n then n = lo end
  n = floor(n)
  if n < lo then n = lo end
  if hi and n > hi then n = hi end
  return n
end

-- Cleans a saved economy table in place: integers in range, well-formed keys, week and log.
-- Unknown fields, sources and families from a newer build are kept. Returns the table, or nil for
-- anything that is not a table (nil = no Candles yet).
function Economy.repair(e)
  if type(e) ~= "table" then return nil end
  e.balance = int(e.balance, 0, Economy.MAX_BALANCE)
  e.earned = int(e.earned, 0)
  e.spent = int(e.spent, 0)
  e.meter = int(e.meter, 0, Economy.METER - 1)
  e.serial = int(e.serial, 0)
  if e.clock ~= nil then
    local c = tonumber(e.clock)
    e.clock = (c and c == c and c > 0) and c or nil
  end
  if type(e.keys) ~= "table" then e.keys = {} end
  local count = 0
  for k, v in pairs(e.keys) do
    local n = tonumber(v)
    if type(k) ~= "string" or not n or n ~= n then e.keys[k] = nil else e.keys[k] = n; count = count + 1 end
  end
  e.keyCount = count
  local w = e.week
  if type(w) ~= "table" then w = {}; e.week = w end
  local ends = tonumber(w.ends)
  w.ends = (ends and ends == ends and ends > 0) and ends or 0
  if type(w.used) ~= "table" then w.used = {} end
  for k, v in pairs(w.used) do
    if type(k) ~= "string" then w.used[k] = nil else w.used[k] = int(v, 0) end
  end
  if type(w.told) ~= "table" then w.told = {} end
  for k, v in pairs(w.told) do
    if type(k) ~= "string" or v ~= true then w.told[k] = nil end
  end
  local log, top = {}, 0
  for _, entry in ipairs(type(e.log) == "table" and e.log or {}) do
    if type(entry) == "table" and type(entry.s) == "string" and tonumber(entry.a) then
      entry.n = int(entry.n, 0)
      entry.a = floor(tonumber(entry.a))
      entry.t = tonumber(entry.t) or 0
      if entry.d ~= nil and type(entry.d) ~= "string" then entry.d = nil end
      log[#log + 1] = entry
      if entry.n > top then top = entry.n end
    end
  end
  while #log > Economy.LOG_MAX do table.remove(log, 1) end
  e.log = log
  if e.serial < top then e.serial = top end
  e.told = int(e.told, 0, e.serial)
  return e
end

local function state(db, create)
  local p = type(db) == "table" and db.profile or nil
  if type(p) ~= "table" then return nil end
  local e = p.economy
  if type(e) ~= "table" or type(e.keys) ~= "table" or type(e.week) ~= "table" or type(e.log) ~= "table" then
    if e == nil and not create then return nil end
    e = Economy.repair(type(e) == "table" and e or Economy.new())
    p.economy = e
  end
  return e
end

local function float(v)
  local n = tonumber(v)
  return n and n + 0.0 or nil
end

local function clockOf(now)
  if type(now) == "table" then return float(now.now), float(now.weekEnds), float(now.dayEnds) end
  return float(now), nil, nil
end

-- The next reset after t on a fixed grid, or the caller's hint when it is a believable one.
local function periodEnd(t, hint, len, offset)
  if hint and hint > t and hint <= t + len + SLACK then return hint end
  -- (+ 0.0: float arithmetic, because Fengari's integers are 32-bit and epoch seconds are close to that.)
  return (floor((t - offset) / len) + 0.0) * len + offset + len
end
Economy._periodEnd = periodEnd

-- Notes the clock. A clock a little behind the last one seen is jitter between time sources and is
-- held at the last one, so nothing expires twice; one far behind is believed (the earlier one was wrong).
local function tick(e, t)
  if not t or t ~= t or t <= 0 then return nil end
  local last = e.clock
  if last and t < last and last - t <= BACKSTEP then t = last end
  e.clock = t
  return t
end

local function prune(e, t)
  local count = 0
  for k, exp in pairs(e.keys) do
    if exp <= t then e.keys[k] = nil else count = count + 1 end
  end
  e.keyCount = count
end

-- The current week, rolled over when the clock has passed its end. A stored end that is impossibly far
-- ahead (a clock that was wrong once) is replaced, but what was already paid this week still counts.
local function weekOf(e, t, hint)
  local w = e.week
  if not t then return w end
  if t >= w.ends then
    w.ends = periodEnd(t, hint, WEEK, WEEK_OFFSET)
    w.used, w.told = {}, {}
    prune(e, t)
  elseif w.ends > t + WEEK + SLACK then
    w.ends = periodEnd(t, hint, WEEK, WEEK_OFFSET)
  end
  return w
end

-- #68: share the persisted server reset and clock correction with the weekly board.
function Economy.weekEnd(db, now, savedEnd)
  local t, hint = clockOf(now)
  if not (t and t == t and t > 0) then return nil end
  local e = state(db, false)
  if e and e.clock and t < e.clock and e.clock - t <= BACKSTEP then t = e.clock end
  local ends = e and e.week.ends
  if not ends or ends == 0 then ends = savedEnd end
  return periodEnd(t, ends and ends > t and ends or hint, WEEK, WEEK_OFFSET), t
end

local function blocked(e, key, t)
  local exp = e.keys[key]
  if exp == nil then return false end
  return (not t) or exp > t
end

-- When a key written now stops blocking.
local function expiry(e, w, spec, t, dayHint, life)
  life = life or (spec and spec.life) or WEEK
  local base = t or e.clock or 0
  if life == "week" then return (t and w.ends > t) and w.ends or base + WEEK end
  if life == "day" then return t and periodEnd(t, dayHint, DAY, DAY_OFFSET) or base + DAY end
  return base + (tonumber(life) or WEEK)
end

-- Is there room for one more key? Expired keys go first; a table that is still full refuses the grant,
-- so a live key is never dropped to make room.
local function keyRoom(e, key, t)
  if e.keys[key] ~= nil then return true end
  if (e.keyCount or 0) < Economy.KEYS_MAX then return true end
  if t then prune(e, t) end
  return e.keyCount < Economy.KEYS_MAX
end

local function setKey(e, key, exp)
  if e.keys[key] == nil then e.keyCount = (e.keyCount or 0) + 1 end
  e.keys[key] = exp
end

local function record(e, t, amount, source, detail)
  e.serial = e.serial + 1
  local entry = { n = e.serial, t = t or e.clock or 0, a = amount, s = source }
  if type(detail) == "string" and detail ~= "" then entry.d = detail:sub(1, 60) end
  e.log[#e.log + 1] = entry
  while #e.log > Economy.LOG_MAX do table.remove(e.log, 1) end
  return entry
end

-- The one-time "weekly limit reached" notice of a family (a zero-amount ledger entry, so the toast
-- layer finds it like any other).
local function capNotice(e, w, family, t, events)
  if w.told[family] then return end
  w.told[family] = true
  local entry = record(e, t, 0, "cap", family)
  events[#events + 1] = { type = "currencyCap", family = family, n = entry.n }
end

-- Adds `amount` to the balance, inside the family's weekly cap and the balance ceiling. Returns what
-- was paid (0 when the cap or the ceiling left no room).
local function credit(e, w, source, family, amount, t, detail, events)
  local cap = family and Economy.CAPS[family] or nil
  if cap then
    local room = cap - (w.used[family] or 0)
    if room <= 0 then
      capNotice(e, w, family, t, events)
      return 0, "capped"
    end
    if amount > room then amount = room end
  end
  local space = Economy.MAX_BALANCE - e.balance
  if space <= 0 then return 0, "full" end
  if amount > space then amount = space end
  e.balance = e.balance + amount
  e.earned = e.earned + amount
  if cap then w.used[family] = (w.used[family] or 0) + amount end
  local entry = record(e, t, amount, source, detail)
  events[#events + 1] = { type = "currency", amount = amount, source = source, detail = entry.d,
    balance = e.balance, family = family, n = entry.n }
  if cap and w.used[family] >= cap then capNotice(e, w, family, t, events) end
  return amount
end

------------------------------------------------------------------------ earning

-- Rank and Feat milestones have permanent guards in their own commits.
function Economy.grantMilestone(profile, source, amount, detail, now)
  if amount <= 0 then return nil end
  local e = state({ profile = profile }, true)
  local t = tick(e, (clockOf(now)))
  local events = {}
  credit(e, e.week, source, nil, amount, t, detail, events)
  return events[1]
end

function Economy.grantRank(profile, source, amount, rank, now)
  return Economy.grantMilestone(profile, source, amount, string.format("%d", rank), now)
end

-- Pays `amount` for `source`, once per `key` while the key lives. opts: { detail, life }.
-- Returns events ({ type = "currency", amount, source, detail, balance, family, n } and, when a weekly
-- cap is reached, { type = "currencyCap", family, n }), or an empty list (a cap notice at most) plus a
-- reason: "badAmount", "badSource", "badKey", "noProfile", "noClock", "duplicate", "capped", "full",
-- "keysFull".
function Economy.grant(db, source, key, amount, now, opts)
  opts = opts or {}
  amount = floor(tonumber(amount) or 0)
  if amount < 1 then return {}, "badAmount" end
  if type(source) ~= "string" or source == "" or source == "cap" or source == "spend" then return {}, "badSource" end
  if type(key) ~= "string" or key == "" then return {}, "badKey" end
  if type(db) ~= "table" or type(db.profile) ~= "table" then return {}, "noProfile" end
  local t, weekHint, dayHint = clockOf(now)
  local spec = Economy.SOURCES[source]
  -- Refused before any state is made: a clockless win must not leave an empty table behind.
  if spec and spec.clock and not (t and t == t and t > 0) then return {}, "noClock" end
  local e = state(db, true)
  t = tick(e, t)
  local w = weekOf(e, t, weekHint)
  if blocked(e, key, t) then return {}, "duplicate" end
  if not keyRoom(e, key, t) then return {}, "keysFull" end
  local events = {}
  local paid, why = credit(e, w, source, spec and spec.family, amount, t, opts.detail, events)
  if paid == 0 then return events, why end
  setKey(e, key, expiry(e, w, spec, t, dayHint, opts.life))
  return events
end

-- Adds a source's points to the meter; every full meter pays one Candle (source "meter", family
-- "world"). Keyed sources (quest, area, level) count once per key. opts: { count } for several
-- unkeyed kills at once. Returns events ({ type = "currencyMeter", points, meter } first, then one
-- "currency" per Candle), or an empty list (a cap notice at most) plus a reason: "badSource",
-- "badKey", "noProfile", "duplicate", "capped", "keysFull".
function Economy.feed(db, source, key, now, opts)
  opts = opts or {}
  local spec = Economy.SOURCES[source]
  if not spec or not spec.points then return {}, "badSource" end
  if spec.keyed and (type(key) ~= "string" or key == "") then return {}, "badKey" end
  local e = state(db, true)
  if not e then return {}, "noProfile" end
  local t, weekHint, dayHint = clockOf(now)
  t = tick(e, t)
  local w = weekOf(e, t, weekHint)
  if spec.keyed and blocked(e, key, t) then return {}, "duplicate" end
  local events = {}
  local cap = Economy.CAPS.world
  if (w.used.world or 0) >= cap then
    capNotice(e, w, "world", t, events)
    return events, "capped"
  end
  if spec.keyed then
    if not keyRoom(e, key, t) then return {}, "keysFull" end
    setKey(e, key, expiry(e, w, spec, t, dayHint))
  end
  local points = spec.points * math.max(1, floor(tonumber(opts.count) or 1))
  e.meter = e.meter + points
  events[1] = { type = "currencyMeter", points = points, meter = e.meter }
  while e.meter >= Economy.METER do
    local paid = credit(e, w, "meter", "world", 1, t, nil, events)
    if paid == 0 then
      e.meter = Economy.METER - 1   -- no room: the meter waits full
      break
    end
    e.meter = e.meter - Economy.METER
  end
  events[1].meter = e.meter
  return events
end

-- One entry point for a known source: feeds the meter or pays the source's amount.
function Economy.earn(db, source, key, now, opts)
  local spec = Economy.SOURCES[source]
  if not spec then return {}, "badSource" end
  if spec.points then return Economy.feed(db, source, key, now, opts) end
  return Economy.grant(db, source, key, spec.amount, now, opts)
end

------------------------------------------------------------------------ spending and reading

-- Takes `amount` from the balance. `reason` is a short text for the ledger. Returns true, events
-- ({ type = "currencySpend", amount, reason, balance, n }) or false, "badAmount" | "noProfile" | "funds".
function Economy.spend(db, amount, reason, now)
  local n = tonumber(amount)
  if not n or n ~= floor(n) or n < 1 then return false, "badAmount" end
  local e = state(db, false)
  if not e then
    if type(db) ~= "table" or type(db.profile) ~= "table" then return false, "noProfile" end
    return false, "funds"
  end
  if e.balance < n then return false, "funds" end
  local t = tick(e, (clockOf(now)))
  e.balance = e.balance - n
  e.spent = e.spent + n
  local entry = record(e, t, -n, "spend", type(reason) == "string" and reason or nil)
  -- A spend is the player's own doing: nothing to announce.
  if e.told == entry.n - 1 then e.told = entry.n end
  return true, { { type = "currencySpend", amount = n, reason = entry.d, balance = e.balance, n = entry.n } }
end

function Economy.balance(db)
  local e = state(db, false)
  return e and e.balance or 0
end

function Economy.canAfford(db, amount)
  local n = tonumber(amount)
  return n ~= nil and n >= 0 and Economy.balance(db) >= n
end

-- Ledger entries the player has not been told about yet (oldest first), and the serial to pass to
-- markSeen once they have been shown. Spends are never listed.
function Economy.unseen(db)
  local e = state(db, false)
  local out = {}
  if not e then return out, 0 end
  for _, entry in ipairs(e.log) do
    if entry.n > e.told and entry.a >= 0 then
      out[#out + 1] = { n = entry.n, t = entry.t, amount = entry.a, source = entry.s, detail = entry.d }
    end
  end
  return out, e.serial
end

function Economy.markSeen(db, serial)
  local e = state(db, false)
  if not e then return end
  local n = floor(tonumber(serial) or 0)
  if n > e.serial then n = e.serial end
  if n > e.told then e.told = n end
end

-- A read-only picture for the UI: { balance, earned, spent, meter, meterSize, weekEnds,
-- caps = { { family, used, max } }, log = { { n, t, amount, source, detail } } (newest first) }.
-- With a clock past the week's end the caps read 0, as the next grant would find them.
function Economy.summary(db, now)
  local e = state(db, false)
  local t = (clockOf(now))
  local out = { balance = 0, earned = 0, spent = 0, meter = 0, meterSize = Economy.METER, caps = {}, log = {} }
  local used, ends = {}, nil
  if e then
    out.balance, out.earned, out.spent, out.meter = e.balance, e.earned, e.spent, e.meter
    if not (t and t >= e.week.ends) then used, ends = e.week.used, e.week.ends end
    for i = #e.log, 1, -1 do
      local entry = e.log[i]
      out.log[#out.log + 1] = { n = entry.n, t = entry.t, amount = entry.a, source = entry.s, detail = entry.d }
    end
  end
  if ends and ends > 0 then out.weekEnds = ends end
  for _, family in ipairs(Economy.FAMILIES) do
    out.caps[#out.caps + 1] = { family = family, used = used[family] or 0, max = Economy.CAPS[family] }
  end
  return out
end
