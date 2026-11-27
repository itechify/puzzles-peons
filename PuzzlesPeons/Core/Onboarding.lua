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
-- #100 (wave 10): the endgame dungeons (open and still to come), the Ranking Tournament and the year of holidays lead it.

local Onboarding = {}
ns.Onboarding = Onboarding

local fmtInt = ns.Util.fmtInt

-- The away page's id: a new id shows the page once more to every established save. Bump it when an update adds
-- something an existing player should be told about.
Onboarding.AWAY = "v1_0" -- 1.0 (#119): the release notes and How to play (wave10 was #100's endgame, tournament, holidays)
-- Wave 8: the away page's "Level caps rose" line belongs to this id. #100: a save that never saw this id's page (it
-- skipped wave 8) still hears it on a later id's page, once: the page that tells it marks tutorial.caps_<AWAY>, so
-- Settings' What's new keeps the line, and away_<CAPS_AWAY>, so the update after that does not lead with it.
Onboarding.CAPS_AWAY = "wave8"
-- #100: the endgame's chain dungeons, after Uldaman (Content/ZulFarrakMaraudon.lua, Content/TempleDepths.lua).
Onboarding.ENDGAME = { "zul_farrak", "maraudon", "sunken_temple", "blackrock_depths" }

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

-- Does the caps line belong on this page? (See CAPS_AWAY.)
function Onboarding.capsDue(p)
  local t = type(p) == "table" and type(p.tutorial) == "table" and p.tutorial or nil
  if not (t and t.news_caps == true) then return false end
  return Onboarding.AWAY == Onboarding.CAPS_AWAY or t["away_" .. Onboarding.CAPS_AWAY] ~= true
    or t["caps_" .. Onboarding.AWAY] == true
end

local function endgameSet()
  local set = {}
  for _, key in ipairs(Onboarding.ENDGAME) do set[key] = true end
  return set
end

-- #100: the endgame line from the open (unlocked, no clear) and coming (locked) endgame dungeons; nil when every one is
-- cleared. Returns the text and the card its Show button points at.
local function endgameLine(p)
  local Profile = ns.Profile
  local open, coming = {}, {}
  for _, key in ipairs(Onboarding.ENDGAME) do
    if ns.Dungeons[key] then
      if not Profile.isUnlocked(p, key) then
        coming[#coming + 1] = key
      elseif clears(p, key) == 0 then
        open[#open + 1] = key
      end
    end
  end
  if #open == 0 and #coming == 0 then return nil end
  local function be(list) return #list == 1 and " is" or " are" end
  local text
  if #open > 0 and #coming > 0 then
    -- The next one by name, the rest as a count: two lines hold no more.
    local later = ns.Dungeons[coming[1]].name .. (#coming > 1 and (" and " .. fmtInt(#coming - 1) .. " more") or "")
    text = "Endgame: " .. names(open) .. be(open) .. " open. " .. later .. (#coming > 1 and " follow." or " follows.")
  elseif #open > 0 then
    text = "Endgame: " .. names(open) .. be(open) .. " open."
  else
    -- The dungeon that opens the first of them (Uldaman).
    local gate
    for _, key in ipairs(ns.DungeonOrder or {}) do
      local d = ns.Dungeons[key]
      if d and d.unlock == coming[1] then gate = d.name end
    end
    text = fmtInt(#coming) .. " endgame dungeons" .. (gate and (" past " .. gate) or "") .. ": " .. names(coming) .. "."
  end
  return text, open[1] or coming[1]
end

-- #100: has the save ever scored in the tournament (a best this week, last week's result or a win)?
local function tournamentPlayed(p)
  local t = type(p.tournament) == "table" and p.tournament or nil
  return t ~= nil and (t.best ~= nil or t.last ~= nil or (tonumber(t.wins) or 0) > 0)
end

-- #100: the holidays line: how many a year, and the one live now (else the next, by date). Text, action, event key.
local function holidaysLine(now)
  local n = #(ns.EventOrder or {})
  if n == 0 then return nil end
  local head = fmtInt(n) .. " holidays a year, each with stages."
  local live = now and ns.Events.current(now) or nil
  local spec = live and ns.Events.spec(live.key or (live.spec and live.spec.key)) or nil
  -- The full title: the banner's short names ("Pilgrim's") read wrong in a sentence.
  if spec then return head .. " On now: " .. spec.title .. ".", "event", spec.key end
  local nxt = now and ns.Events.upcoming(now) or nil
  if nxt and nxt.spec then
    local days = tonumber(nxt.daysUntil) or 0
    return head .. " Next: " .. nxt.spec.title .. ", in " .. fmtInt(days) .. (days == 1 and " day." or " days.")
  end
  return fmtInt(n) .. " holidays a year, each with its own stages."
end

-- The lines of the away page for this save, in this order (each only when it applies):
--   caps                    wave 8: the level caps rose (#83), for a save migrated to v13 (tutorial.news_caps) that
--                           has not been told yet (Onboarding.capsDue)
--   endgame                 #100: the endgame dungeons open and not cleared, and those still locked
--   tournament              #100: the Ranking Tournament, until the save has a score (its gate while it is locked)
--   holidays  { key }       #100: the holidays a year, and the one live now (else the next)
--   dungeons  { keys }      chain dungeons open and never played (the endgame's have their own line)
--   zones     { keys }      zones open and never played
--   stages    { count, target }  lead-up stages open and not won yet, each worth a Candle
--   daily     { key }       the dailies, when their first tier is open and none has been won
--   bounties                the Bounty Board, when it is open and the save has never had one
--   feats     { earned }    Feats, with how many the save has already earned
--   ledger                  the Innkeeper's Ledger, when the save has never stamped it
--   quartermaster           the Quartermaster, when the save has never had a Commendation
-- Each line: { id, text, action (the UI's button: "show", "daily", "event", "tournament", "bounties", "feats",
-- "quartermaster", "team" or nil), target }.
function Onboarding.away(db, now)
  local p = db.profile
  local out = {}
  local function add(id, text, action, target) out[#out + 1] = { id = id, text = text, action = action, target = target } end
  if not p.starter then return out end
  local Profile = ns.Profile

  -- Wave 8: the caps by rarity from the content (2-star and up; 1-star kept its cap), first so it is never cut.
  if ns.RarityCap and Onboarding.capsDue(p) then
    local parts = {}
    for stars = 2, 3 do
      if ns.RarityCap[stars] then parts[#parts + 1] = fmtInt(stars) .. "-star to " .. fmtInt(ns.RarityCap[stars]) end
    end
    local text = "Level caps rose: " .. table.concat(parts, ", ")
    if ns.RarityCap[4] then text = text .. ", and a new 4-star tier reaches " .. fmtInt(ns.RarityCap[4]) end
    add("caps", text .. ".", "team")
  end

  -- #100: what wave 10 added, after the caps and before the rest.
  local endgame, endTarget = endgameLine(p)
  if endgame then add("endgame", endgame, "show", endTarget) end
  if ns.Tournament and not tournamentPlayed(p) then
    if ns.Tournament.isOpen(p) then
      add("tournament", "Ranking Tournament: a scored dungeon each week, prizes by grade.", "tournament")
    else
      local gate = ns.Tournament.gate()
      local name = gate and ns.Dungeons[gate] and ns.Dungeons[gate].name
      add("tournament", "Ranking Tournament: a scored dungeon each week" .. (name and (", after " .. name) or "") .. ".")
    end
  end
  if ns.Events then
    local text, action, key = holidaysLine(now)
    if text then add("holidays", text, action, key) end
  end

  local fresh, late = {}, endgameSet()
  for _, key in ipairs(ns.DungeonOrder or {}) do
    local d = ns.Dungeons[key]
    if d and not d.ranked and not late[key] and Profile.isUnlocked(p, key) and untouched(p, key) then fresh[#fresh + 1] = key end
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
    -- UI pass: say where the stages are (the first open dungeon that has one).
    local where = first and ns.Dungeons[first] and ns.Dungeons[first].name
    local at = where and (stages == 1 and (" in " .. where) or (", starting in " .. where)) or ""
    add("stages", fmtInt(stages) .. (stages == 1 and (" stage to win" .. at .. ", a Candle for its first clear.")
      or (" stages to win" .. at .. ", " .. each .. ".")), "show", first)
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
  if ns.Commendations and seen.seen_quartermaster ~= true and (tonumber(p.commendations) or 0) == 0 then
    add("quartermaster", "Release spares for Commendations, then shop at the Quartermaster.", "quartermaster")
  end
  return out
end

---------------------------------------------------------------------------------------------------- replay

-- 1.0 (#119): "Play the tutorial floor again" on the How to play screen. The core starts a tutorial run only while
-- profile.tutorial.drag is false (Game.startRun), and any move of any run sets it again, so "your next Elwynn run" would
-- be lost to a run elsewhere. This does both in one commit: it clears drag and the two tutorial-floor hints (active,
-- target) and starts the tutorial dungeon's first stage at once, with no helper (the tutorial run refuses one).
-- Refuses during a run ("runInProgress") and before a squad is chosen ("noStarter"). When the start fails the flags go
-- back as they were, so a refusal changes nothing. Returns what Game.startRun returns: run, events or nil, reason.
local function tutorialDungeon()
  for _, key in ipairs(ns.DungeonOrder or {}) do
    local d = ns.Dungeons[key]
    if type(d) == "table" and type(d.tutorial) == "table" then return key end
  end
  return nil
end
Onboarding.tutorialDungeon = tutorialDungeon

function ns.Game.replayTutorial(db, seed)
  local p = db and db.profile
  if type(p) ~= "table" then return nil, "noCore" end
  if db.run then return nil, "runInProgress" end
  if not p.starter then return nil, "noStarter" end
  local key = tutorialDungeon()
  if not key then return nil, "noTutorial" end
  if type(p.tutorial) ~= "table" then p.tutorial = {} end
  local t = p.tutorial
  local before = { drag = t.drag, active = t.active, target = t.target }
  t.drag, t.active, t.target = false, false, false
  local first = ns.Stages and ns.Stages.list(key)[1]
  local opts = first and { stage = ns.Stages.runKey(first) } or nil
  local run, extra = ns.Game.startRun(db, key, seed, opts)
  if not run then
    -- A refused start leaves the save as it was.
    t.drag, t.active, t.target = before.drag, before.active, before.target
    return nil, extra
  end
  return run, extra
end
