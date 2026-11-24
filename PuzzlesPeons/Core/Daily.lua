local ADDON, ns = ...
-- Daily dungeons (#67): the weekday Elemental Invasions and the weekend Treasure Goblin's Vault and Darkmoon Faire.
-- Pure: no WoW API and no clock of its own. The UI passes the clock (UI.Data.clock: { now, weekEnds, dayEnds }, the
-- server's time and resets), exactly what Core/Economy takes.
--
-- The day. A daily dungeon is live for one daily reset period, from one reset to the next, so it appears and leaves at
-- the reset that the Home countdown counts to. The period's date is the UTC date of the reset that opened it: resets
-- fall in the server's morning in every region, so that is the server's date too. Epoch day 0 was a Thursday.
--
-- Content (Content/Dungeons.lua, the "Daily dungeons" block):
--   ns.DailyOrder          the daily keys, Monday first (one per weekday, Monday = 1 .. Sunday = 7)
--   ns.DailyDungeons[key]  { key, weekday, title, kind ("invasion" | "gold" | "xp"), element, essence,
--                            essenceChance = { lesser, greater }, xpMult, faireXpMult, scenery, blurb, icon,
--                            tiers = { lesser = dungeonKey, greater = dungeonKey } }
--   ns.Dungeons[tierKey]   an ordinary dungeon entry (floors, rewards, recommended, art) with `daily = key` and
--                          `tier = "lesser" | "greater"`. It is not in ns.DungeonOrder, so it is never a chain step, never
--                          on the dungeon list, has no medals, Heroic, trophy or unlock. Each tier is its own one-stage
--                          dungeon (Core/Stages.lua: its main stage), so its clears, best turns, first clear XP and gold,
--                          its title in the battle and on Results all work as for any dungeon.
--
-- The rules:
--   * Lesser opens when Westfall is cleared, Greater when Shadowfang Keep is (ns.DailyGates). No stamina: a daily can be
--     run any number of times while it is live. A run begun before the reset plays on and pays after it.
--   * Every daily victory is a normal victory: contract progress, Adventurer Rank and the first win of the day.
--   * First clear: each daily (both tiers together) pays Daily.FIRST_CLEAR_CANDLES once, ever, on its first win of either
--     tier (Game.finishRun). Each tier still pays its own first-clear XP and gold.
--   * An invasion's floors drop the day's essence (Daily.rollEssence, on its own RNG stream), on every run, in place of
--     the random material of a repeat clear. Idols of Awakening roll as on every run (Core/Awoken.lua).
--   * The Darkmoon Faire multiplies the creature XP a run pays (xpMult; faireXpMult in the Faire's week, the first seven
--     days of the month, as WoW's Faire opens on the month's first Sunday). Rank EXP stays the run's base XP.

local Daily = {}
ns.Daily = Daily

local floor = math.floor

Daily.FIRST_CLEAR_CANDLES = 1
Daily.TIERS = { "lesser", "greater" }
Daily.DAY = 86400
-- The fallback daily reset when the client gives none: 15:00 UTC, the same as Core/Economy's.
Daily.DAY_OFFSET = 15 * 3600
Daily.WEEKDAYS = { "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday" }

local function float(v)
  local n = tonumber(v)
  if not n or n ~= n or n <= 0 then return nil end
  return n + 0.0
end

local function clockOf(clock)
  if type(clock) == "table" then return float(clock.now), float(clock.dayEnds) end
  return float(clock), nil
end

-- The civil date of a day number (days since 1970-01-01): year, month (1-12), day of the month (1-31).
-- (H. Hinnant's days_from_civil inverse; floats only, so Fengari's 32-bit integers never overflow.)
local function civil(days)
  local z = days + 719468
  local era = floor(z / 146097)
  local doe = z - era * 146097
  local yoe = floor((doe - floor(doe / 1460) + floor(doe / 36524) - floor(doe / 146096)) / 365)
  local doy = doe - (365 * yoe + floor(yoe / 4) - floor(yoe / 100))
  local mp = floor((5 * doy + 2) / 153)
  local d = doy - floor((153 * mp + 2) / 5) + 1
  local m = mp < 10 and mp + 3 or mp - 9
  local y = yoe + era * 400 + (m <= 2 and 1 or 0)
  return y, m, d
end
Daily._civil = civil

-- The daily period a clock is in: { starts, ends (the next reset, epoch seconds), day (the day number of the date),
-- weekday (1 = Monday .. 7 = Sunday), monthDay, month, year, left (seconds to the reset) }, or nil without a clock.
function Daily.date(clock)
  local t, hint = clockOf(clock)
  if not t then return nil end
  local ends
  if ns.Economy and ns.Economy._periodEnd then
    ends = ns.Economy._periodEnd(t, hint, Daily.DAY, Daily.DAY_OFFSET)
  else
    ends = (floor((t - Daily.DAY_OFFSET) / Daily.DAY) + 0.0) * Daily.DAY + Daily.DAY_OFFSET + Daily.DAY
  end
  local starts = ends - Daily.DAY
  local day = floor(starts / Daily.DAY)
  local year, month, monthDay = civil(day)
  return { starts = starts, ends = ends, day = day, weekday = ((day + 3) % 7) + 1, monthDay = monthDay, month = month,
    year = year, left = math.max(0, ends - t) }
end

-- The spec of a daily: by its key, or by one of its tier dungeons' keys. nil otherwise.
function Daily.spec(key)
  local all = ns.DailyDungeons
  if type(key) ~= "string" or type(all) ~= "table" then return nil end
  if all[key] then return all[key] end
  local d = ns.Dungeons and ns.Dungeons[key]
  if type(d) == "table" and type(d.daily) == "string" then return all[d.daily] end
  return nil
end

-- Is this dungeon key a daily tier?
function Daily.isDaily(dungeonKey)
  local d = type(dungeonKey) == "string" and ns.Dungeons and ns.Dungeons[dungeonKey]
  return type(d) == "table" and type(d.daily) == "string" and ns.DailyDungeons ~= nil and ns.DailyDungeons[d.daily] ~= nil
end

-- The tier of a daily dungeon key: "lesser" | "greater" | nil.
function Daily.tierOf(dungeonKey)
  if not Daily.isDaily(dungeonKey) then return nil end
  return ns.Dungeons[dungeonKey].tier
end

-- The daily of a weekday (1 = Monday .. 7 = Sunday): its spec, or nil.
function Daily.forWeekday(weekday)
  for _, key in ipairs(ns.DailyOrder or {}) do
    local s = ns.DailyDungeons[key]
    if s and s.weekday == weekday then return s end
  end
  return nil
end

-- The daily live at this clock: spec, date. nil without a clock.
function Daily.today(clock)
  local date = Daily.date(clock)
  if not date then return nil end
  return Daily.forWeekday(date.weekday), date
end

-- The Darkmoon Faire's own week: the first seven days of the month (the Faire opens on the month's first Sunday).
function Daily.faireWeek(date)
  return type(date) == "table" and (tonumber(date.monthDay) or 99) <= 7
end

local function cleared(profile, dungeonKey)
  local dungeons = type(profile) == "table" and type(profile.dungeons) == "table" and profile.dungeons or nil
  local p = dungeons and dungeons[dungeonKey]
  return type(p) == "table" and (tonumber(p.clears) or 0) >= 1
end

-- The dungeon whose clear opens a tier (ns.DailyGates), or nil when the tier is always open.
function Daily.gate(tier)
  return type(ns.DailyGates) == "table" and ns.DailyGates[tier] or nil
end

-- Is this tier open for the profile? true, or false, "tierLocked", the key of the dungeon to clear first.
function Daily.tierOpen(profile, dungeonKey)
  local tier = Daily.tierOf(dungeonKey)
  if not tier then return false, "unknownDungeon" end
  local gate = Daily.gate(tier)
  if gate and not cleared(profile, gate) then return false, "tierLocked", gate end
  return true
end

-- Can a run of this daily tier start now? true, or false and a reason: "noClock" (the UI gave no clock),
-- "notToday" (another daily is live), "tierLocked".
function Daily.canStart(profile, dungeonKey, clock)
  if not Daily.isDaily(dungeonKey) then return false, "unknownDungeon" end
  local spec, date = Daily.today(clock)
  if not date then return false, "noClock" end
  if not spec or spec.key ~= ns.Dungeons[dungeonKey].daily then return false, "notToday" end
  local ok, why = Daily.tierOpen(profile, dungeonKey)
  if not ok then return false, why end
  return true
end

-- What a run of this tier carries from its start (run.daily), so a run that crosses the reset or the end of the
-- Faire's week keeps what it began with: { key, tier, day, xpMult, faire }.
function Daily.stamp(dungeonKey, clock)
  local spec = Daily.spec(dungeonKey)
  if not spec then return nil end
  local date = Daily.date(clock)
  local faire = spec.faireXpMult ~= nil and Daily.faireWeek(date) or false
  local mult = tonumber(faire and spec.faireXpMult or spec.xpMult) or 1
  return { key = spec.key, tier = Daily.tierOf(dungeonKey), day = date and date.day or nil,
    xpMult = mult ~= 1 and mult or nil, faire = faire or nil }
end

-- The creature XP a run pays, with the run's daily multiplier (the Darkmoon Faire). Applied after Rank.commit, so
-- Rank EXP is the base XP and Rested's bonus is multiplied with the rest.
function Daily.creatureXp(run, xp)
  local d = type(run) == "table" and type(run.daily) == "table" and run.daily or nil
  local mult = d and tonumber(d.xpMult) or nil
  if not mult or mult == 1 or type(xp) ~= "number" then return xp end
  return floor(xp * mult)
end

-- Called once for each cleared floor of a daily run. An invasion's floor drops the day's essence at its tier's chance
-- (on every run, first clears included), on its own stream (run.essenceRng), so combat, recruit, latent and idol numbers
-- do not move. Returns the essence key or nil. Not an invasion: nil, and the caller rolls the usual material.
function Daily.rollEssence(run)
  local spec = type(run) == "table" and Daily.spec(run.dungeon) or nil
  if not (spec and spec.essence and type(spec.essenceChance) == "table") then return nil end
  local chance = tonumber(spec.essenceChance[Daily.tierOf(run.dungeon) or ""]) or 0
  local rng = ns.RNG.new(run.essenceRng or ns.RNG.seedFrom("essence", ns.Util.fmtInt(run.seed or 1)))
  local key = rng:float() < chance and spec.essence or nil
  run.essenceRng = rng.state
  return key
end

-- Does this daily run roll the day's essence instead of the usual material?
function Daily.dropsEssence(run)
  local spec = type(run) == "table" and Daily.spec(run.dungeon) or nil
  return spec ~= nil and spec.essence ~= nil
end

-- Does this victory pay the daily's first-clear Candle? Only the daily's first win of either tier: this run is the
-- tier's first clear and no other tier of the same daily has a clear. Call it after the win was recorded.
function Daily.paysFirstClear(profile, dungeonKey, firstClear)
  if not firstClear then return false end
  local spec = Daily.spec(dungeonKey)
  if not spec then return false end
  for _, tier in ipairs(Daily.TIERS) do
    local other = spec.tiers and spec.tiers[tier]
    if other and other ~= dungeonKey and cleared(profile, other) then return false end
  end
  return true
end

-- Has the profile won this daily (either tier)?
function Daily.cleared(profile, key)
  local spec = Daily.spec(key)
  if not spec then return false end
  for _, tier in ipairs(Daily.TIERS) do
    if spec.tiers and spec.tiers[tier] and cleared(profile, spec.tiers[tier]) then return true end
  end
  return false
end

-- The one-time Candles the dailies hold (DESIGN's Candle count): one per daily.
function Daily.oneTimeCandles()
  return #(ns.DailyOrder or {}) * Daily.FIRST_CLEAR_CANDLES
end

-- The week, Monday first: { { weekday, name, spec }, ... }.
function Daily.schedule()
  local out = {}
  for wd = 1, 7 do out[wd] = { weekday = wd, name = Daily.WEEKDAYS[wd], spec = Daily.forWeekday(wd) } end
  return out
end
