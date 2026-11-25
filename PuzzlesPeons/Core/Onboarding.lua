local ADDON, ns = ...
-- Onboarding (#81): when each system first shows, and what a returning player has not met yet. Pure: it reads a profile
-- (and the UI's clock where a daily or an event needs one) and writes nothing.
--
-- Systems. Each opens when it first pays off, the way #53 opens badges and assists (DESIGN.md "When the systems open"):
--   ledger         the first run is over (a new player sees Home once before the Ledger covers it)
--   feats          the first Feat is earned
--   bounties       Westfall is cleared
--   quartermaster  the first spare creature is released, or Ragefire Chasm is cleared (the review proposed Westfall;
--                  Westfall's clear already opens Ragefire, contracts, the daily, the Bounty Board and two zones)
--   daily          its first tier is open (Westfall, ns.DailyGates)
-- Onboarding.ready(name, db) says whether a system has become useful, Onboarding.used(name, db) whether the save already
-- uses it (a save that uses it opens it with its hint seen). The UI (UI/Data/Features.lua) keeps the sticky "open" and
-- "hint seen" flags in profile.tutorial, as #53 does.
--
-- The away page. Onboarding.away(db, now) lists what an established save has open and has not touched yet: new
-- dungeons, new zones, stages still to win for their Candle, the daily, the Bounty Board, Feats, the Ledger, a holiday
-- event and the Quartermaster. The UI shows it once per Onboarding.AWAY id on the first open after an update.

local Onboarding = {}
ns.Onboarding = Onboarding

local fmtInt = ns.Util.fmtInt

-- The away page's id: a new id shows the page once more to every established save. Bump it when an update adds
-- something an existing player should be told about.
Onboarding.AWAY = "wave8"
-- Wave 8: the away page's "Level caps rose" line belongs to this id; once AWAY moves on, a page reopened or a later
-- update's page no longer leads with it.
Onboarding.CAPS_AWAY = "wave8"

local function prog(p, key)
  local d = type(p.dungeons) == "table" and p.dungeons[key] or nil
  return type(d) == "table" and d or nil
end
local function clears(p, key)
  local d = prog(p, key)
  return d and (tonumber(d.clears) or 0) or 0
end
local function anyFeat(p)
  return type(p.feats) == "table" and next(p.feats) ~= nil
end
-- The dungeon that opens the dailies' first tier (Westfall).
local function dailyGate()
  return ns.Daily and ns.Daily.gate and ns.Daily.gate("lesser") or "westfall"
end

-- Has a run been played to its end? A run started bumps nextRunId; with no run in progress it is over (won, lost or
-- abandoned).
function Onboarding.firstRunOver(db)
  local p = db.profile
  return (tonumber(p.nextRunId) or 1) > 1 and db.run == nil
end

local SYSTEMS = {
  ledger = {
    ready = function(db) return Onboarding.firstRunOver(db) end,
    used = function(db) local l = db.profile.ledger; return type(l) == "table" and (tonumber(l.stamps) or 0) > 0 end,
    gate = "Opens after your first run.",
  },
  -- Feats and the Quartermaster: "used" is never true. Earning a Feat or a Commendation is what opens them, so a save
  -- that has one still gets the dot on its button (the away page spends it for a returning player).
  feats = {
    ready = function(db) return anyFeat(db.profile) end,
    used = function() return false end,
    gate = "Opens with your first Feat.",
  },
  bounties = {
    ready = function(db) return clears(db.profile, "westfall") > 0 end,
    used = function(db) return type(db.profile.bounties) == "table" end,
    gate = "Opens when you clear Westfall.",
  },
  quartermaster = {
    ready = function(db) return clears(db.profile, "ragefire") > 0 or (tonumber(db.profile.commendations) or 0) > 0 end,
    used = function() return false end,
    gate = "Opens when you release a spare creature or clear Ragefire Chasm.",
  },
  daily = {
    ready = function(db) return clears(db.profile, dailyGate()) > 0 end,
    used = function(db)
      for _, key in ipairs(ns.DailyOrder or {}) do
        if ns.Daily.cleared(db.profile, key) then return true end
      end
      return false
    end,
    gate = "Opens when you clear Westfall.",
  },
}
Onboarding.SYSTEMS = SYSTEMS
Onboarding.ORDER = { "ledger", "feats", "bounties", "quartermaster", "daily" }

function Onboarding.ready(name, db)
  local s = SYSTEMS[name]
  return s ~= nil and s.ready(db) == true
end

function Onboarding.used(name, db)
  local s = SYSTEMS[name]
  return s ~= nil and s.used(db) == true
end

-- The gate in words, for a locked button's tooltip: "Opens when you clear Westfall."
function Onboarding.gate(name)
  local s = SYSTEMS[name]
  return s and s.gate or nil
end

---------------------------------------------------------------------------------------------------------------- away

-- Has the save played anything? A profile with no clear and no stage won is new: the page has nothing to tell it.
function Onboarding.established(p)
  for key, d in pairs(type(p.dungeons) == "table" and p.dungeons or {}) do
    if type(d) == "table" and (tonumber(d.clears) or 0) > 0 then return true end
  end
  return false
end

-- A dungeon or zone the player can enter and has not played: no clear and no stage won.
local function untouched(p, key)
  if clears(p, key) > 0 then return false end
  local won = ns.Stages and ns.Stages.progress(p, key) or 0
  return won == 0
end

-- "Ragefire Chasm and The Stockade"; past three names, "Durotar, Loch Modan and 4 more" (a line has two lines of room).
local function names(keys)
  local list = {}
  for i, key in ipairs(keys) do list[i] = ns.Dungeons[key].name end
  if #list <= 1 then return list[1] or "" end
  if #list > 3 then return list[1] .. ", " .. list[2] .. " and " .. fmtInt(#list - 2) .. " more" end
  return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

-- The lines of the away page for this save, in this order (each only when it applies):
--   caps                    wave 8: the level caps rose (#83), for a save migrated to v13 (tutorial.news_caps)
--   dungeons  { keys }      chain dungeons open and never played
--   zones     { keys }      zones open and never played
--   stages    { count, target }  lead-up stages open and not won yet, each worth a Candle
--   daily     { key }       the dailies, when their first tier is open and none has been won
--   bounties                the Bounty Board, when it is open and the save has never had one
--   feats     { earned }    Feats, with how many the save has already earned
--   ledger                  the Innkeeper's Ledger, when the save has never stamped it
--   event     { key }       a holiday event live now
--   quartermaster           the Quartermaster, when the save has never had a Commendation
-- Each line: { id, text, action (the UI's button: "show", "daily", "event", "bounties", "feats", "quartermaster" or nil),
-- target }.
function Onboarding.away(db, now)
  local p = db.profile
  local out = {}
  local function add(id, text, action, target) out[#out + 1] = { id = id, text = text, action = action, target = target } end
  if not p.starter then return out end
  local Profile = ns.Profile

  -- Wave 8: the caps by rarity from the content (2-star and up; 1-star kept its cap), first so it is never cut.
  if type(p.tutorial) == "table" and p.tutorial.news_caps == true and ns.RarityCap and Onboarding.AWAY == Onboarding.CAPS_AWAY then
    local parts = {}
    for stars = 2, 3 do
      if ns.RarityCap[stars] then parts[#parts + 1] = fmtInt(stars) .. "-star to " .. fmtInt(ns.RarityCap[stars]) end
    end
    local text = "Level caps rose: " .. table.concat(parts, ", ")
    if ns.RarityCap[4] then text = text .. ", and a new 4-star tier reaches " .. fmtInt(ns.RarityCap[4]) end
    add("caps", text .. ".", "team")
  end

  local fresh = {}
  for _, key in ipairs(ns.DungeonOrder or {}) do
    local d = ns.Dungeons[key]
    if d and not d.ranked and Profile.isUnlocked(p, key) and untouched(p, key) then fresh[#fresh + 1] = key end
  end
  if #fresh > 0 then
    add("dungeons", (#fresh == 1 and "A dungeon to explore: " or "New dungeons: ") .. names(fresh) .. ".", "show", fresh[1])
  end

  local zones = {}
  if ns.Zones then
    for _, key in ipairs(ns.Zones.order()) do
      if ns.Zones.isOpen(p, key) and untouched(p, key) then zones[#zones + 1] = key end
    end
  end
  if #zones > 0 then
    add("zones", fmtInt(#zones) .. (#zones == 1 and " zone open: " or " zones open: ") .. names(zones) .. ".", "show", zones[1])
  end

  local stages, first = 0, nil
  if ns.Stages then
    for _, key in ipairs(ns.DungeonOrder or {}) do
      if Profile.isUnlocked(p, key) then
        for _, s in ipairs(ns.Stages.list(key)) do
          if not s.main and not ns.Stages.cleared(p, key, s.key) then
            stages = stages + 1
            first = first or key
          end
        end
      end
    end
  end
  if stages > 0 then
    local each = ns.Stages.FIRST_CLEAR_CANDLES == 1 and "a Candle each" or (fmtInt(ns.Stages.FIRST_CLEAR_CANDLES) .. " Candles each")
    add("stages", fmtInt(stages) .. (stages == 1 and " stage to win, a Candle for its first clear." or (" stages to win, " .. each .. ".")), "show", first)
  end

  if ns.Daily and Onboarding.ready("daily", db) and not Onboarding.used("daily", db) then
    local spec = now and ns.Daily.today(now) or nil
    add("daily", "A daily dungeon, a new one each day" .. (spec and (". Today: " .. spec.title) or "") .. ".", spec and "daily" or nil)
  end
  -- The board and the Quartermaster: news until their screen has been seen (profile.tutorial.seen_<name>, the UI's flag;
  -- the board is posted the moment it opens, so "has a board" does not tell).
  local seen = type(p.tutorial) == "table" and p.tutorial or {}
  if ns.Bounties and Onboarding.ready("bounties", db) and seen.seen_bounties ~= true then
    add("bounties", "The Bounty Board: three wanted posters a week, each with a reward.", "bounties")
  end
  if ns.Feats then
    local n = 0
    for _, v in pairs(type(p.feats) == "table" and p.feats or {}) do if v == true then n = n + 1 end end
    add("feats", n > 0 and ("Feats: you have earned " .. fmtInt(n) .. " already. See what is left.") or "Feats: goals for the long run, each with a reward.", "feats")
  end
  if ns.Ledger and not Onboarding.used("ledger", db) then
    add("ledger", "The Innkeeper's Ledger: a gift for each day you stop by.", nil)
  end
  if ns.Events and now then
    local ev = ns.Events.current(now)
    local spec = ev and ns.Events.spec(ev.key or ev.spec and ev.spec.key)
    if spec then add("event", (spec.title or spec.name or "A holiday") .. " is on, with its own stages.", "event", spec.key) end
  end
  if ns.Commendations and seen.seen_quartermaster ~= true and (tonumber(p.commendations) or 0) == 0 then
    add("quartermaster", "Release spares for Commendations, then shop at the Quartermaster.", "quartermaster")
  end
  return out
end
