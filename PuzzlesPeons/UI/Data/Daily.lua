local ADDON, ns = ...
-- ns.UI.Data: the daily dungeons (#67, Core/Daily.lua) for the Home banner and its panel. The clock is UI.Data.clock
-- (the server's time and its daily reset), the same one the Candles take.
local UI = ns.UI
local D = UI.Data
local floor = math.floor
local fmtInt = ns.Util.fmtInt

local SHORT_DAY = { "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun" }
local TIER_NAME = { lesser = "Lesser", greater = "Greater" }

local REASONS = {
  noClock = "The game clock is not ready yet. Try again in a moment.",
  notToday = "That daily has left. A new one arrived at the reset.",
  tierLocked = "That tier is still locked.",
}

function D.dailyReason(code)
  return REASONS[code] or D.reason(code)
end

-- "7h 12m", "42m", or "under a minute": the time to the daily reset.
function D.dailyLeft(seconds)
  local s = floor(tonumber(seconds) or 0)
  if s < 60 then return "under a minute" end
  local h, m = floor(s / 3600), floor((s % 3600) / 60)
  if h > 0 then return fmtInt(h) .. "h " .. fmtInt(m) .. "m" end
  return fmtInt(m) .. "m"
end

local function cleared(p, key)
  local prog = p and type(p.dungeons) == "table" and p.dungeons[key] or nil
  return type(prog) == "table" and (tonumber(prog.clears) or 0) >= 1
end

-- The gold one run of a tier pays on a repeat win: each floor's gold and the boss's.
local function runGold(def)
  local rw = type(def.rewards) == "table" and def.rewards or {}
  return (tonumber(rw.floorGold) or 0) * #def.floors + (tonumber(rw.bossGold) or 0)
end

-- One tier for the panel.
local function tierInfo(p, spec, tier)
  local key = spec.tiers[tier]
  local def = ns.Dungeons[key]
  local Daily = ns.Daily
  local open, _, gate = Daily.tierOpen(p, key)
  local prog = p and type(p.dungeons) == "table" and p.dungeons[key] or nil
  local clears = type(prog) == "table" and floor(tonumber(prog.clears) or 0) or 0
  local last = def.floors[#def.floors]
  return {
    key = key, tier = tier, name = TIER_NAME[tier] or tier, fullName = def.name, recommended = def.recommended or 1,
    floors = #def.floors, rewards = def.rewards, blurb = def.blurb, open = open and true or false,
    gate = gate, gateName = gate and D.dungeonName(gate) or nil, clears = clears,
    best = type(prog) == "table" and tonumber(prog.best) or nil, cleared = clears > 0,
    boss = last and last.boss and ns.Enemies[last.boss] and ns.Enemies[last.boss].name or nil,
    gold = runGold(def),
    -- The daily's one first-clear Candle is still to win (either tier pays it).
    firstCandle = not Daily.cleared(p, spec.key),
  }
end

-- The daily live now, or nil (no core, no clock, no starter yet):
-- { key, title, kind ("invasion" | "gold" | "xp"), element, icon, blurb, weekday, dayName, left (seconds to the reset),
--   day, faire (the Faire's own week), xpMult, essence = { key, name, icon, chance = { lesser, greater } } | nil,
--   tiers = { lesser info, greater info }, open (some tier is open), shown (the banner shows: a tier is open, #81) }
function D.daily(clock)
  local Daily, p = ns.Daily, D.profile()
  if not (Daily and ns.DailyDungeons and p and p.starter) then return nil end
  clock = clock or D.clock()
  local spec, date = Daily.today(clock)
  if not (spec and date) then return nil end
  local out = {
    key = spec.key, title = spec.title, short = spec.short or spec.title, kind = spec.kind, element = spec.element,
    icon = spec.icon, blurb = spec.blurb, weekday = date.weekday, dayName = Daily.WEEKDAYS[date.weekday] or "",
    left = date.left, day = date.day, ends = date.ends,
  }
  if spec.faireXpMult then
    out.faire = Daily.faireWeek(date)
    out.xpMult = out.faire and spec.faireXpMult or spec.xpMult
    -- #87: the Greater tier's first win of the day pays a tome (Core/Tomes.lua); today's is taken once the day is on record.
    if ns.Tomes and spec.key == "darkmoon_faire" then
      local key = (out.faire and ns.Tomes.FAIRE_WEEK_PRIZE or ns.Tomes.FAIRE_PRIZE).greater
      out.tome = { key = key, name = D.itemName(key), taken = p.faireTomeDay == date.day, locked = not ns.Tomes.isOpen(p) }
    end
  end
  if spec.essence then
    out.essence = { key = spec.essence, name = D.itemName(spec.essence), icon = D.itemIcon(spec.essence),
      chance = spec.essenceChance or {} }
  end
  out.tiers = { tierInfo(p, spec, "lesser"), tierInfo(p, spec, "greater") }
  out.open = out.tiers[1].open or out.tiers[2].open
  -- #81: the banner waits for a tier to open (Westfall); before, it sat locked for ten minutes after Elwynn.
  out.shown = out.open
  return out
end

-- The week, Monday first: { { weekday, short ("Mon"), name ("Monday"), title, icon, element, today } }.
function D.dailyWeek(today)
  local Daily = ns.Daily
  local out = {}
  if not Daily then return out end
  for _, row in ipairs(Daily.schedule()) do
    local s = row.spec
    out[#out + 1] = { weekday = row.weekday, short = SHORT_DAY[row.weekday], name = row.name,
      title = s and s.title or "", icon = s and s.icon or nil, element = s and s.element or nil, kind = s and s.kind or nil,
      today = today == row.weekday }
  end
  return out
end

-- What the day is for, in a few words: "Cinder Shards", "gold", "double XP" (the banner's second half).
function D.dailyPrize(info)
  if not info then return "" end
  if info.essence then
    local name = info.essence.name
    return name:find("Dust$") and name or (name .. "s")
  end
  if info.kind == "gold" then return "lots of gold" end
  if info.kind == "xp" then return (info.xpMult == 3 and "triple" or "double") .. " creature XP" end
  return ""
end

-- Starts a run of a daily tier with the current team (and the picked helper, as any run). Returns run, events or
-- nil and a sentence.
function D.startDaily(tierKey)
  local seed = time and time() or nil
  local opts = { now = D.clock() }
  -- #82: the borrowed helper goes home after this run (D.withRunHelper).
  local run, events = D.withRunHelper(function(helper)
    opts.helper = helper
    return D.game("startRun", tierKey, seed, opts)
  end)
  if not run then return nil, D.dailyReason(events) end
  return run, events
end
