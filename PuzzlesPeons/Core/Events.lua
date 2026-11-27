local ADDON, ns = ...
-- Seasonal holiday events (#73): Hallow's End, the Feast of Winter Veil and the Lunar Festival. Pure: no WoW API and no
-- clock of its own. The UI passes the clock (UI.Data.clock: { now, weekEnds, dayEnds }), the same one the dailies and
-- the Candles take, and Core/Daily.lua turns it into the daily period's date.
--
-- Content (Content/Events.lua):
--   ns.EventOrder        the event keys, in calendar order from autumn
--   ns.EventDefs[key]    { key, title, short, dungeon (its ns.Dungeons key), window, icon, colors, blurb, recruit,
--                          gift, theme }
--     window = { from = { month, day }, to = { month, day } }   a fixed window; `to` before `from` wraps into January
--            | { lunar = true, before = n, after = n }          the lunar new year (Events.LUNAR_NEW_YEAR) - before to + after
--            | { easter = true, from = n, to = n }              Western Easter Sunday + from to + to days (#94)
--            | { weekday = d, on = { month, day }, days = n }   the first weekday d (0 = Sunday) on or after that date, then n days (#94)
--            | { thanksgiving = true, from = n, to = n }        the US Thanksgiving (4th Thursday of November) + from to + to days (#94)
--   ns.Dungeons[key]     the event dungeon: an ordinary staged dungeon (#64) with `kind = "event"` and `event = <key>`. It is
--                        not in ns.DungeonOrder and not a zone, so it is never a chain step, never on the dungeon list, has
--                        no medals, Heroic, trophy or unlock, and the chain's Feats, bounties and sim rows never see it.
--
-- The rules:
--   * The day. An event is live on every daily period whose date (Daily.date: the UTC date of the reset that opened
--     it) falls inside its window, both ends included. It arrives and leaves at the daily reset, like a daily dungeon.
--   * Opening. The event dungeon opens with a Westfall clear (Events.GATE), the same as a Lesser daily; its stages open
--     one after another (#64). Stage progress is kept for good, so next year's event starts where this one stopped.
--   * A run begun inside the window plays on and pays after it closes. Its event year is stamped at the start (run.event),
--     so a Winter Veil run that crosses New Year pays for the year it began in.
--   * Candles, once per stage per event year (not once ever): Events.STAGE_CANDLES for a lead-up stage, Events.FINAL_CANDLES
--     for the last. Economy's "event" source and weekly family. Guarded twice: profile.events[key] = { year, won = { [stage]
--     = true } } and an Economy key that lives past the next window. They are repeatable, so they add nothing to DESIGN's
--     one-time total (123).
--   * The recruit is limited: it drops only in its event dungeon (100% on the boss stage's first win, like any boss's
--     recruit, then its dropRate), so it comes back each year with the event. It is not in the draw pool or the contract
--     list (Creatures `limited = <event key>`; Progression.contractable, Book.appearances only scan the chain and zones).
--   * A gift on every win (Events.rollGift, on its own stream): gold or an item, flavoured by the event.
--   * #102, two tiers, the way the daily dungeons have Lesser and Greater. Each event has two dungeons (spec.tiers): the
--     Lesser (spec.dungeon, everything above) and the Greater (`tier = "greater"`), the same stages scaled to levels 30 to
--     40. The Greater opens with its own gate (ns.EventGates.greater), keeps its own stage progress, clears and first-clear
--     XP and gold, and pays no yearly Candles (the Lesser holds the year's budget). Its gift's gold is multiplied by the
--     dungeon's `giftMult`, and the limited recruit won there (not a duplicate) joins at its `recruitLevel`.

local Events = {}
ns.Events = Events

local floor = math.floor

Events.KIND = "event"
-- The clear that opens every event dungeon: the same as a Lesser daily (ns.DailyGates.lesser). #102: the Greater tier's
-- is ns.EventGates.greater (Events.gate).
Events.GATE = "westfall"
Events.TIERS = { "lesser", "greater" }
Events.STAGE_CANDLES = 1
Events.FINAL_CANDLES = 2
-- How long an event's Candle keys block a repeat: a little past a year, so next year's window (a new key) pays again.
Events.KEY_LIFE = 400 * 86400

-- The lunar new year (the first day of the first lunar month), by year: month, day. From published Chinese calendar
-- tables (2024 to 2040, checked against two sources; see DESIGN "Seasonal events"). A year outside the table has no Lunar
-- Festival rather than a guessed one.
Events.LUNAR_NEW_YEAR = {
  [2024] = { 2, 10 }, [2025] = { 1, 29 }, [2026] = { 2, 17 }, [2027] = { 2, 6 }, [2028] = { 1, 26 },
  [2029] = { 2, 13 }, [2030] = { 2, 3 }, [2031] = { 1, 23 }, [2032] = { 2, 11 }, [2033] = { 1, 31 },
  [2034] = { 2, 19 }, [2035] = { 2, 8 }, [2036] = { 1, 28 }, [2037] = { 2, 15 }, [2038] = { 2, 4 },
  [2039] = { 1, 24 }, [2040] = { 2, 12 },
}

-- Days since 1970-01-01 of a civil date (H. Hinnant's days_from_civil; floats only, so Fengari's 32-bit integers never
-- overflow). Core/Daily.lua has the inverse.
local function dayOf(y, m, d)
  y = m <= 2 and y - 1 or y
  local era = floor(y / 400)
  local yoe = y - era * 400
  local mp = m > 2 and m - 3 or m + 9
  local doy = floor((153 * mp + 2) / 5) + d - 1
  local doe = yoe * 365 + floor(yoe / 4) - floor(yoe / 100) + doy
  return era * 146097 + doe - 719468 + 0.0
end
Events._dayOf = dayOf

-- The weekday of a day number: 0 = Sunday .. 6 = Saturday (1970-01-01 was a Thursday).
local function weekdayOf(day)
  return floor((day + 4) % 7)
end
Events._weekdayOf = weekdayOf

-- #94: Western (Gregorian) Easter Sunday of a year, as a day number: the anonymous Gregorian algorithm (Meeus/Jones/Butcher).
-- Integer maths only (floor and %), so Lua 5.1 and Fengari agree.
local function easterOf(y)
  local a = y % 19
  local b = floor(y / 100)
  local c = y % 100
  local d = floor(b / 4)
  local e = b % 4
  local f = floor((b + 8) / 25)
  local g = floor((b - f + 1) / 3)
  local h = (19 * a + b - d - g + 15) % 30
  local i = floor(c / 4)
  local k = c % 4
  local l = (32 + 2 * e + 2 * i - h - k) % 7
  local m = floor((a + 11 * h + 22 * l) / 451)
  local month = floor((h + l - 7 * m + 114) / 31)
  local day = (h + l - 7 * m + 114) % 31 + 1
  return dayOf(y, month, day)
end
Events.easter = easterOf

-- The US Thanksgiving of a year (the fourth Thursday of November), as a day number.
local function thanksgivingOf(y)
  local first = dayOf(y, 11, 1)
  return first + (4 - weekdayOf(first)) % 7 + 21
end
Events.thanksgiving = thanksgivingOf

-- The first `weekday` (0 = Sunday) on or after a civil date, as a day number.
local function weekdayOnOrAfter(y, m, d, weekday)
  local day = dayOf(y, m, d)
  return day + (weekday - weekdayOf(day)) % 7
end
Events.weekdayOnOrAfter = weekdayOnOrAfter

------------------------------------------------------------------------ content lookups

-- Is this dungeon key an event dungeon?
function Events.isEvent(dungeonKey)
  local d = type(dungeonKey) == "string" and ns.Dungeons and ns.Dungeons[dungeonKey] or nil
  return type(d) == "table" and d.kind == Events.KIND and type(d.event) == "string"
    and ns.EventDefs ~= nil and ns.EventDefs[d.event] ~= nil
end

-- The spec of an event: by its key, or by its dungeon's key. nil otherwise.
function Events.spec(key)
  local all = ns.EventDefs
  if type(key) ~= "string" or type(all) ~= "table" then return nil end
  if all[key] then return all[key] end
  if Events.isEvent(key) then return all[ns.Dungeons[key].event] end
  return nil
end

-- #102: the tier of an event dungeon: "lesser" | "greater", nil for a key that is not an event's.
function Events.tierOf(dungeonKey)
  if not Events.isEvent(dungeonKey) then return nil end
  return ns.Dungeons[dungeonKey].tier == "greater" and "greater" or "lesser"
end

-- #102: is this an event's Greater tier?
function Events.isGreater(dungeonKey)
  return Events.tierOf(dungeonKey) == "greater"
end

-- #102: the dungeon key of an event's tier (by event key or either tier's dungeon key), or nil.
function Events.tierDungeon(key, tier)
  local spec = Events.spec(key)
  if not spec then return nil end
  if tier == "greater" then return spec.tiers and spec.tiers.greater or nil end
  return spec.dungeon
end

-- #102: the clear that opens a tier ("lesser" when nil).
function Events.gate(tier)
  local gates = ns.EventGates
  if type(gates) == "table" and gates[tier or "lesser"] then return gates[tier or "lesser"] end
  return tier ~= "greater" and Events.GATE or nil
end

------------------------------------------------------------------------ the calendar

-- The window of the occurrence that starts in `year`: first day, last day (day numbers), or nil (a lunar year outside
-- the table, or a spec without a window).
function Events.window(spec, year)
  local w = type(spec) == "table" and spec.window or nil
  if type(w) ~= "table" or type(year) ~= "number" then return nil end
  if w.lunar then
    local ny = Events.LUNAR_NEW_YEAR[year]
    if not ny then return nil end
    local day = dayOf(year, ny[1], ny[2])
    return day - (tonumber(w.before) or 0), day + (tonumber(w.after) or 0)
  end
  -- #94: the moving holidays. Each is a rule that gives the same dates for any year, with no table to run out.
  if w.easter then
    local e = easterOf(year)
    return e + (tonumber(w.from) or 0), e + (tonumber(w.to) or 0)
  elseif w.thanksgiving then
    local t = thanksgivingOf(year)
    return t + (tonumber(w.from) or 0), t + (tonumber(w.to) or 0)
  elseif w.weekday and type(w.on) == "table" then
    local first = weekdayOnOrAfter(year, w.on[1], w.on[2], w.weekday)
    return first, first + (tonumber(w.days) or 0)
  end
  local from, to = w.from, w.to
  local first = dayOf(year, from[1], from[2])
  local toYear = (to[1] < from[1] or (to[1] == from[1] and to[2] < from[2])) and year + 1 or year
  return first, dayOf(toYear, to[1], to[2])
end

-- The occurrence of an event live on this date (Daily.date's table): { spec, year (the year it started), first, last
-- (day numbers), daysLeft (whole periods after today), left (seconds to the reset that closes it) }, or nil.
function Events.liveOn(spec, date)
  if type(date) ~= "table" or type(date.day) ~= "number" then return nil end
  for _, y in ipairs({ date.year - 1, date.year }) do
    local first, last = Events.window(spec, y)
    if first and date.day >= first and date.day <= last then
      local daysLeft = last - date.day
      return { spec = spec, key = spec.key, year = y, first = first, last = last, daysLeft = daysLeft,
        left = daysLeft * 86400 + (tonumber(date.left) or 0) }
    end
  end
  return nil
end

-- Every event live at this clock, in ns.EventOrder, and the date. {} and nil without a clock.
function Events.live(clock)
  local out = {}
  local date = ns.Daily and ns.Daily.date(clock) or nil
  if not date then return out, nil end
  for _, key in ipairs(ns.EventOrder or {}) do
    local o = Events.liveOn(ns.EventDefs[key], date)
    if o then out[#out + 1] = o end
  end
  return out, date
end

-- The first event live at this clock (the banner shows it), and the date. nil without one.
function Events.current(clock)
  local list, date = Events.live(clock)
  return list[1], date
end

-- Is this event live at the clock? Its occurrence, or nil.
function Events.liveNow(key, clock)
  local spec = Events.spec(key)
  if not spec then return nil end
  local date = ns.Daily and ns.Daily.date(clock) or nil
  return date and Events.liveOn(spec, date) or nil
end

-- The next event to start after this clock's date: { spec, key, year, first, last, daysUntil }, or nil.
function Events.upcoming(clock)
  local date = ns.Daily and ns.Daily.date(clock) or nil
  if not date then return nil end
  local best
  for _, key in ipairs(ns.EventOrder or {}) do
    local spec = ns.EventDefs[key]
    for _, y in ipairs({ date.year, date.year + 1 }) do
      local first, last = Events.window(spec, y)
      if first and first > date.day and (not best or first < best.first) then
        best = { spec = spec, key = key, year = y, first = first, last = last, daysUntil = first - date.day }
      end
    end
  end
  return best
end

-- The civil date of a day number: year, month, day of the month.
function Events.civil(day)
  return ns.Daily._civil(day)
end

------------------------------------------------------------------------ opening and starting

local function cleared(p, key)
  local prog = type(p) == "table" and type(p.dungeons) == "table" and p.dungeons[key] or nil
  return type(prog) == "table" and (tonumber(prog.clears) or 0) >= 1
end

-- Is the event dungeon open for the profile (its tier's gate cleared)? Read, never written, like a zone; the window is
-- checked separately (Events.canStart), so Stages.isOpen works without a clock. (A stored `unlocked` flag also opens it,
-- for set-ups such as the sim's.)
function Events.isOpen(p, dungeonKey)
  if not Events.isEvent(dungeonKey) then return false end
  local own = type(p) == "table" and type(p.dungeons) == "table" and p.dungeons[dungeonKey] or nil
  if type(own) == "table" and own.unlocked == true then return true end
  local gate = Events.gate(Events.tierOf(dungeonKey))
  return gate ~= nil and cleared(p, gate)
end

-- Can a run of this event dungeon start now? true, or false and a reason: "noClock", "eventOver" (outside its window),
-- "eventLocked" (Westfall not cleared), "eventTierLocked" (#102: the Greater tier's gate not cleared). Stage order is
-- Stages.isOpen's, asked by Game.startRun after this.
function Events.canStart(p, dungeonKey, clock)
  if not Events.isEvent(dungeonKey) then return false, "unknownDungeon" end
  local date = ns.Daily and ns.Daily.date(clock) or nil
  if not date then return false, "noClock" end
  if not Events.liveOn(Events.spec(dungeonKey), date) then return false, "eventOver" end
  if not Events.isOpen(p, dungeonKey) then return false, Events.isGreater(dungeonKey) and "eventTierLocked" or "eventLocked" end
  return true
end

-- What a run carries from its start (run.event): { key, year }. A run that crosses the window's end or New Year pays
-- for the occurrence it began in.
function Events.stamp(dungeonKey, clock)
  local spec = Events.spec(dungeonKey)
  local o = spec and Events.liveNow(spec.key, clock) or nil
  if not o then return nil end
  return { key = spec.key, year = o.year }
end

------------------------------------------------------------------------ yearly Candles

-- The Candles a stage's first win of an event year pays.
function Events.stageCandles(stage)
  if type(stage) == "table" and stage.main then return Events.FINAL_CANDLES end
  return Events.STAGE_CANDLES
end

-- The Candles one occurrence of an event holds (every stage once).
function Events.candles(key)
  local spec = Events.spec(key)
  if not spec then return 0 end
  local n = 0
  for _, s in ipairs(ns.Stages.list(spec.dungeon)) do n = n + Events.stageCandles(s) end
  return n
end

-- The event Candles a year holds, all events together.
function Events.yearCandles()
  local n = 0
  for _, key in ipairs(ns.EventOrder or {}) do n = n + Events.candles(key) end
  return n
end

-- Repairs profile.events in place (optional: nil until the first event win). Unknown keys from a newer build are kept.
function Events.repair(t)
  if type(t) ~= "table" then return nil end
  for key, rec in pairs(t) do
    if type(key) ~= "string" or type(rec) ~= "table" then
      t[key] = nil
    else
      local y = tonumber(rec.year)
      rec.year = (y and y == y and y > 0 and y < 100000) and floor(y) or nil
      if type(rec.won) ~= "table" then rec.won = {} end
      for s, v in pairs(rec.won) do
        if type(s) ~= "string" or v ~= true then rec.won[s] = nil end
      end
      if not rec.year then t[key] = nil end
    end
  end
  return t
end

-- Has the profile won this stage in this occurrence (event key, year)?
function Events.wonThisYear(p, key, year, stageKey)
  local rec = type(p) == "table" and type(p.events) == "table" and p.events[key] or nil
  return type(rec) == "table" and rec.year == year and type(rec.won) == "table" and rec.won[stageKey] == true
end

-- The Candles a victory of an event run (run.event = { key, year }) would pay for its stage this event year, without
-- recording anything: amount, event key, year, stage key. 0 for a stage already won that year, or for a run stamped with an
-- older year than the one on record. #102: 0 for a Greater run (the Lesser tier holds the year's Candles).
function Events.yearlyCandles(p, run)
  local ev = type(run) == "table" and type(run.event) == "table" and run.event or nil
  if ev and Events.isGreater(run.dungeon) then return 0 end
  local spec = ev and Events.spec(ev.key) or nil
  local year = ev and tonumber(ev.year) or nil
  if not (spec and year) then return 0 end
  local stage = ns.Stages.ofRun(run)
  if not stage then return 0 end
  local rec = type(p) == "table" and type(p.events) == "table" and p.events[spec.key] or nil
  if type(rec) == "table" and rec.year then
    if rec.year > year then return 0 end
    if rec.year == year and type(rec.won) == "table" and rec.won[stage.key] then return 0 end
  end
  return Events.stageCandles(stage), spec.key, year, stage.key
end

-- Records a stage as won in an event year (a newer year replaces the record of an older one).
function Events.markWon(p, key, year, stageKey)
  if type(p.events) ~= "table" then p.events = {} end
  local rec = p.events[key]
  if type(rec) ~= "table" or not rec.year or rec.year < year then
    rec = { year = year, won = {} }
    p.events[key] = rec
  elseif rec.year > year then
    return
  end
  rec.won[stageKey] = true
end

-- Both at once (the yearly Candles' amount, recorded as won): for callers that pay it themselves.
function Events.recordWin(p, run)
  local amount, key, year, stageKey = Events.yearlyCandles(p, run)
  if amount > 0 then Events.markWon(p, key, year, stageKey) end
  return amount
end

------------------------------------------------------------------------ the gift

-- The gift a victory brings (on its own stream, run.giftRng, so combat, recruit and drop numbers do not move):
-- { name, gold } or { name, item }, or nil for a run that is not an event's. #102: a tier's `giftMult` multiplies the gold.
-- spec.gift:
--   { name, perFloor = gold }                       gold for each floor of the stage (the Lunar Festival's elder coins)
--   { name, rolls = { { w, gold = n } | { w, item = key } | { w, item = "essence" } } }   one weighted roll
function Events.rollGift(run)
  local spec = type(run) == "table" and Events.spec(run.dungeon) or nil
  local g = spec and spec.gift or nil
  if type(g) ~= "table" then return nil end
  local mult = Events.giftMult(run.dungeon)
  if g.perFloor then
    local floors = #ns.Stages.floors(run)
    return { name = g.name, gold = floor((tonumber(g.perFloor) or 0) * floors * mult) }
  end
  local rolls = type(g.rolls) == "table" and g.rolls or {}
  local total = 0
  for _, r in ipairs(rolls) do total = total + (tonumber(r.w) or 0) end
  if total <= 0 then return nil end
  local rng = ns.RNG.new(run.giftRng or ns.RNG.seedFrom("gift", ns.Util.fmtInt(run.seed or 1), tostring(run.id or "")))
  local pick = rng:float() * total
  local chosen = rolls[#rolls]
  for _, r in ipairs(rolls) do
    pick = pick - (tonumber(r.w) or 0)
    if pick < 0 then chosen = r; break end
  end
  local out = { name = g.name }
  if chosen.gold then
    out.gold = floor((tonumber(chosen.gold) or 0) * mult)
  elseif chosen.item == "essence" then
    local order = ns.MaterialOrder or {}
    out.item = order[rng:int(1, math.max(1, #order))]
  else
    out.item = chosen.item
  end
  run.giftRng = rng.state
  return out
end

-- #102: the gift gold multiplier of an event dungeon's tier (1 for the Lesser).
function Events.giftMult(dungeonKey)
  local d = Events.isEvent(dungeonKey) and ns.Dungeons[dungeonKey] or nil
  local m = d and tonumber(d.giftMult) or nil
  return (m and m > 0) and m or 1
end

-- #102: the level the event's limited recruit joins at when a run of this dungeon wins it: the tier's `recruitLevel`, or
-- nil (level 1, as any recruit). Only the event's own recruit.
function Events.recruitLevel(dungeonKey, creatureKey)
  local spec = Events.spec(dungeonKey)
  if not (spec and creatureKey == spec.recruit) then return nil end
  local lv = tonumber(ns.Dungeons[dungeonKey].recruitLevel)
  if not lv or lv <= 1 then return nil end
  return floor(lv)
end

------------------------------------------------------------------------ listing

-- Every event dungeon key, in ns.EventOrder (the Lesser tiers; #102: Events.tierDungeon gives the Greater).
function Events.dungeons()
  local out = {}
  for _, key in ipairs(ns.EventOrder or {}) do
    local spec = ns.EventDefs[key]
    if spec and spec.dungeon then out[#out + 1] = spec.dungeon end
  end
  return out
end
