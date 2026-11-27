local ADDON, ns = ...
-- ns.UI.Data: the holiday events (#73, Core/Events.lua) for the Home banner and its panel. The clock is UI.Data.clock
-- (the server's time and its daily reset), the same one the dailies and the Candles take.
local UI = ns.UI
local D = UI.Data
local fmtInt = ns.Util.fmtInt

local MONTH = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

local REASONS = {
  noClock = "The game clock is not ready yet. Try again in a moment.",
  eventOver = "That festival has ended. It comes back next year.",
  eventLocked = "Clear Westfall to join the festivals.",
  stageLocked = "Win the stage before it first.",
}

function D.eventReason(code)
  -- #102: the Greater tier's gate, by name.
  if code == "eventTierLocked" then
    return "Clear " .. D.dungeonName(ns.Events.gate("greater")) .. " to open the Greater tier."
  end
  return REASONS[code] or D.reason(code)
end

-- "Nov 1": a day number's month and day.
function D.eventDate(day)
  local _, m, d = ns.Events.civil(day)
  return (MONTH[m] or "") .. " " .. fmtInt(d)
end

-- "6 days left", "1 day left", or the hours on the last day ("7h 12m left").
function D.eventLeft(info)
  if not info then return "" end
  if (info.daysLeft or 0) >= 1 then
    return fmtInt(info.daysLeft + 1) .. " days left"
  end
  return (D.dailyLeft and D.dailyLeft(info.left) or "") .. " left"
end

local function cleared(p, key)
  local prog = p and type(p.dungeons) == "table" and p.dungeons[key] or nil
  return type(prog) == "table" and (tonumber(prog.clears) or 0) >= 1
end

-- One stage row for the panel. #102: dk is the tier's dungeon; a Greater stage pays no Candles (candles 0).
local function stageInfo(p, spec, year, s, dk)
  local E, S = ns.Events, ns.Stages
  dk = dk or spec.dungeon
  local greater = E.isGreater and E.isGreater(dk)
  local st = S.stats(p, dk, s.key)
  local open = S.isOpen(p, dk, s.key) and true or false
  local last = s.floors[#s.floors]
  local boss = last and last.boss and ns.Enemies[last.boss] or nil
  return {
    key = s.key, stage = (not s.main) and s.key or nil, index = s.index, main = s.main, name = s.name, blurb = s.blurb,
    recommended = s.recommended or 1, floors = #s.floors, rewards = s.rewards, open = open,
    clears = st and st.clears or 0, best = st and st.best or nil, cleared = S.cleared(p, dk, s.key),
    boss = boss and boss.name or nil, candles = greater and 0 or E.stageCandles(s),
    wonThisYear = (not greater) and E.wonThisYear(p, spec.key, year, s.key) or false, greater = greater or nil,
  }
end

-- The event live now, or nil (no core, no clock, no starter, no event today). #94: two events can be live at once (the Lunar
-- Festival with Love is in the Air, Noblegarden with Children's Week), so `key` picks one of them (the first live one when
-- it is nil or no longer live) and `others` lists the rest, for the banner's badge and the panel's switch.
-- { key, title, short, icon, emblem, colors, blurb, prize, year, daysLeft, left, first, last, dateRange, dungeon,
--   recruit = { key, name, icon, owned }, gift = { name, icon }, stages = { stage info, ... }, candlesLeft, open,
--   gateName, shown (the banner shows: Elwynn is cleared), others = { { key, title, short }, ... } }
-- #102: `tier` ("lesser" | "greater", nil = "lesser") picks the tier the panel shows: `stages`, `dungeon` and `tier` are
-- that tier's; `candlesLeft` and `open` stay the Lesser tier's (the banner's). `greater` = { dungeon, open, gateName,
-- from, to (its levels), giftMult, recruitLevel }, nil when the event has no Greater tier; `tierGateName` names the
-- shown tier's gate.
function D.eventInfo(clock, key, tier)
  local E, p = ns.Events, D.profile()
  if not (E and ns.EventDefs and p and p.starter) then return nil end
  clock = clock or D.clock()
  local list = E.live(clock)
  local o = list[1]
  for _, cand in ipairs(list) do
    if key and cand.key == key then o = cand end
  end
  if not o then return nil end
  local spec = o.spec
  local out = {
    key = spec.key, title = spec.title, short = spec.short or spec.title, icon = spec.icon, emblem = spec.emblem or spec.icon,
    colors = spec.colors, blurb = spec.blurb, prize = spec.prize, year = o.year, daysLeft = o.daysLeft, left = o.left,
    first = o.first, last = o.last, dungeon = spec.dungeon,
    dateRange = D.eventDate(o.first) .. " to " .. D.eventDate(o.last),
    others = {},
  }
  for _, other in ipairs(list) do
    if other.key ~= spec.key then
      out.others[#out.others + 1] = { key = other.key, title = other.spec.title, short = other.spec.short or other.spec.title }
    end
  end
  local c = ns.Creatures[spec.recruit]
  if c then
    out.recruit = { key = spec.recruit, name = c.name, icon = c.icon, attr = c.attr,
      owned = ns.Profile.lineEntry and ns.Profile.lineEntry(p, spec.recruit) ~= nil or false }
  end
  if spec.gift then out.gift = { name = spec.gift.name, icon = spec.gift.icon } end
  local left = 0
  for _, s in ipairs(ns.Stages.list(spec.dungeon)) do
    local info = stageInfo(p, spec, o.year, s)
    if not info.wonThisYear then left = left + info.candles end
  end
  out.candlesLeft = left
  out.open = E.isOpen(p, spec.dungeon)
  out.gateName = D.dungeonName(E.GATE)
  -- #102: the Greater tier, and the tier the panel shows.
  local gk = E.tierDungeon and E.tierDungeon(spec.key, "greater") or nil
  if gk then
    local list = ns.Stages.list(gk)
    out.greater = { dungeon = gk, open = E.isOpen(p, gk), gateName = D.dungeonName(E.gate("greater")),
      from = list[1] and list[1].recommended or 1, to = list[#list] and list[#list].recommended or 1,
      giftMult = E.giftMult(gk), recruitLevel = ns.Dungeons[gk].recruitLevel }
  end
  out.tier = (tier == "greater" and gk) and "greater" or "lesser"
  out.dungeon = out.tier == "greater" and gk or spec.dungeon
  out.tierGateName = out.tier == "greater" and out.greater.gateName or out.gateName
  out.stages = {}
  for _, s in ipairs(ns.Stages.list(out.dungeon)) do
    out.stages[#out.stages + 1] = stageInfo(p, spec, o.year, s, out.dungeon)
  end
  out.shown = cleared(p, "elwynn")
  return out
end

-- The next festival after today: { title, icon, first (day number), daysUntil, date ("Dec 16") }, or nil.
function D.upcomingEvent(clock)
  local E = ns.Events
  if not (E and ns.EventDefs) then return nil end
  local u = E.upcoming(clock or D.clock())
  if not u then return nil end
  return { key = u.key, title = u.spec.title, icon = u.spec.icon, first = u.first, daysUntil = u.daysUntil,
    date = D.eventDate(u.first) }
end

-- The stage the banner's Start plays: the first stage not won this year that is open, else the frontier.
function D.eventNextStage(info)
  if not info then return nil end
  for _, s in ipairs(info.stages) do
    if s.open and not s.wonThisYear then return s end
  end
  for i = #info.stages, 1, -1 do
    if info.stages[i].open then return info.stages[i] end
  end
  return info.stages[1]
end

-- What the gift holds, in a line for the panel. #102: on the Greater tier, its gold times the tier's multiplier.
function D.eventGiftLine(info)
  local spec = info and ns.EventDefs and ns.EventDefs[info.key]
  local g = spec and spec.gift
  if not g then return "" end
  if info.tier == "greater" and info.greater then
    local mult = info.greater.giftMult or 1
    local thousands = ns.Util.fmtThousands
    if g.perFloor then return g.name .. ": " .. thousands(g.perFloor * mult) .. " gold for every floor you clear." end
    local gold
    for _, r in ipairs(g.rolls or {}) do if r.gold then gold = r.gold end end
    if gold then return "Every win: " .. thousands(gold * mult) .. " gold, a material or an Idol." end
  end
  if g.line then return g.line end
  if g.perFloor then return g.name .. ": " .. fmtInt(g.perFloor) .. " gold for every floor you clear" end
  return g.name .. " on every win: gold, a material or an Idol of Awakening"
end

-- Starts a run of an event stage (stageKey nil = the last stage) with the current team and the picked helper. Returns
-- run, events or nil and a sentence.
function D.startEvent(dungeonKey, stageKey)
  local seed = time and time() or nil
  local opts = { now = D.clock(), stage = stageKey }
  -- #82: the borrowed helper goes home after this run (D.withRunHelper).
  local run, events = D.withRunHelper(function(helper)
    opts.helper = helper
    return D.game("startRun", dungeonKey, seed, opts)
  end)
  if not run then return nil, D.eventReason(events) end
  return run, events
end

-- Is this dungeon key an event's? (Battle and Results name a stage the same way as any staged dungeon.)
function D.isEvent(key)
  return ns.Events ~= nil and ns.Events.isEvent(key)
end


-- An event's last stage is named like a zone's ("Hallow's End: The Wickerman"): the battle header, Results and the
-- Continue banner ask D.zoneFinalName (UI/Data/Zones.lua), so events answer there too.
local zoneFinalName = D.zoneFinalName
function D.zoneFinalName(key)
  if D.isEvent(key) then
    local s = ns.Stages.main(key)
    return (s and s.name ~= ns.Dungeons[key].name) and s.name or nil
  end
  return zoneFinalName and zoneFinalName(key) or nil
end

-- A win's gift for Results' news line: { icon, text = "Gaily Wrapped Present: 200 gold" }, from rewards.eventGift.
function D.eventGiftNews(gift, dungeonKey)
  if type(gift) ~= "table" then return nil end
  local spec = ns.Events and ns.Events.spec(dungeonKey)
  local g = spec and spec.gift or {}
  local what
  if gift.item then
    local name = D.itemName(gift.item)
    what = (name:find("^[AEIOUaeiou]") and "an " or "a ") .. name
  else
    what = fmtInt(gift.gold or 0) .. " gold"
  end
  return { icon = g.icon or D.itemIcon(gift.item or "gold"), text = (gift.name or g.name or "Gift") .. ": " .. what }
end
