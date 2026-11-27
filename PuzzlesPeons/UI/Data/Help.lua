local ADDON, ns = ...
-- 1.0 (#119): the How to play screen's data. The topic text lives in Content/Help.lua (ns.HelpTopics) with {placeholders}
-- for every number; this file fills them from the core, decides which blocks a save has opened (read only: it never
-- opens a system or marks a hint, unlike D.featureOpen and D.systemOpen), and makes the two button calls.
--
--   D.helpTopics()        { { key, title, blocks = { { kind, head, text, locked, command, action } } } }
--   D.helpChart()         the attribute chart: { nodes = { "fire", ... }, edges = { { from, to } }, strong, weak }
--   D.helpReplayState()   can "Play the tutorial floor again" start now? true or false, reason
--   D.helpReplay()        starts the tutorial run (Game.replayTutorial): run, events or nil, reason
--   D.helpResetTips()     "Show tips again" (D.resetTips in UI/Data/Features.lua): how many hints come back
--   D.helpFinale()        the ending can be shown again: ns.FinaleUI.Show exists and the save has seen it
local D = ns.UI.Data
local Util = ns.Util
local fmtInt = Util.fmtInt

-- A number for a sentence: 6 -> "6", 4.5 -> "4.5".
local function num(x)
  x = tonumber(x) or 0
  if x == math.floor(x) then return fmtInt(x) end
  return (string.format("%.2f", x):gsub("0+$", ""))
end

local function pct(share) return fmtInt((tonumber(share) or 0) * 100) end

-- 1 -> "1st", 15 -> "15th", 22 -> "22nd".
local function ordinal(n)
  n = math.floor(tonumber(n) or 0)
  local tens, last = n % 100, n % 10
  local suffix = "th"
  if tens < 11 or tens > 13 then
    if last == 1 then suffix = "st" elseif last == 2 then suffix = "nd" elseif last == 3 then suffix = "rd" end
  end
  return fmtInt(n) .. suffix
end

local function candles(n) return fmtInt(n) .. (n == 1 and " Candle" or " Candles") end

local function orbName(t)
  local info = ns.Orbs and ns.Orbs.info and ns.Orbs.info[t]
  return info and info.name or t
end

local function dungeonName(key)
  local d = key and ns.Dungeons and ns.Dungeons[key]
  return d and d.name or nil
end

------------------------------------------------------------------------ the attribute chart

-- The chart from ns.Orbs.STRONG: the attackers that beat each other in turn (Fire > Frost > Nature > Fire) form the
-- cycle, and a pair that beats each other (Holy and Shadow) is drawn as a pair. Nothing about the cycle is typed here.
function D.helpChart()
  local O = ns.Orbs
  local strongOf = O and O.STRONG or {}
  local cycle, pairs_, seen = {}, {}, {}
  for _, a in ipairs(O and O.attackers or {}) do
    local b = strongOf[a]
    if b and not seen[a] then
      if strongOf[b] == a then
        pairs_[#pairs_ + 1] = { a, b }
        seen[a], seen[b] = true, true
      end
    end
  end
  for _, a in ipairs(O and O.attackers or {}) do
    if not seen[a] and strongOf[a] and #cycle == 0 then
      -- Walk the cycle from the first attacker that is in one.
      local at, guard = a, 0
      repeat
        cycle[#cycle + 1] = at
        seen[at] = true
        at = strongOf[at]
        guard = guard + 1
      until at == a or at == nil or guard > 8
    end
  end
  local strong, weak = 2, 0.5
  if O and O.mult and cycle[1] and cycle[2] then
    strong = O.mult(cycle[1], cycle[2])
    weak = O.mult(cycle[2], cycle[1])
  end
  return { cycle = cycle, pairs = pairs_, strong = strong, weak = weak }
end

-- "Fire beats Frost, Frost beats Nature, and Nature beats Fire." and "Holy and Shadow beat each other."
local function chartSentences(chart)
  local c, parts = chart.cycle, {}
  for i, a in ipairs(c) do
    local b = c[i % #c + 1]
    parts[#parts + 1] = orbName(a) .. " beats " .. orbName(b)
  end
  local cycle = ""
  if #parts == 1 then cycle = parts[1] .. "."
  elseif #parts > 1 then cycle = table.concat(parts, ", ", 1, #parts - 1) .. ", and " .. parts[#parts] .. "." end
  local mutual = {}
  for _, pr in ipairs(chart.pairs) do mutual[#mutual + 1] = orbName(pr[1]) .. " and " .. orbName(pr[2]) .. " beat each other." end
  return cycle, table.concat(mutual, " ")
end

------------------------------------------------------------------------ the numbers

local function vars()
  local C, P, E, Pr = ns.Combat, ns.Progression, ns.Economy, ns.Profile
  local chart = D.helpChart()
  local cycle, mutual = chartSentences(chart)
  local v = { cycle = cycle, mutual = mutual, strong = Util.fmtMult(chart.strong), weak = Util.fmtMult(chart.weak) }
  -- "Fire, Frost and Nature": the circle the weak multiplier belongs to (a pair that beats each other has none).
  local names = {}
  for i, t in ipairs(chart.cycle) do names[i] = orbName(t) end
  if #names > 1 then v.cycleNames = table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names] else v.cycleNames = names[1] end
  -- The base move time for this save (Combat.moveTime with no run: no leader, badge or buff).
  if C and C.moveTime then v.moveTime = num(C.moveTime(nil)) end -- #118: 6 s for everyone
  if C and C.comboMult then v.comboPct = fmtInt((C.comboMult(2) - 1) * 100) end
  -- The mass attack's 5 orbs is a literal in Combat (a combo of 5+ of the attribute); the core has no constant for it.
  v.massMin = "5"
  if Pr then
    v.teamSize, v.helperSlot, v.maxTeams = num(Pr.TEAM_SIZE), num(Pr.HELPER_SLOT), num(Pr.MAX_TEAMS)
    -- This save's count (Adventurer Rank milestones add slots), and whether a milestone still adds one.
    local p = D.profile()
    if p and Pr.teamCount then
      v.maxTeams = num(Pr.teamCount(p))
      local most = Pr.MAX_TEAMS
      for _, m in ipairs(ns.Rank and ns.Rank.MILESTONES or {}) do most = most + (m.teams or 0) end
      v.teamsMore = Pr.teamCount(p) < most and " Adventurer Rank adds more." or ""
    end
  end
  if ns.TeamConfig and ns.TeamConfig.ASSIST_PENALTY then v.assistCd = num(ns.TeamConfig.ASSIST_PENALTY) end
  if P then
    v.campPct, v.defeatPct = pct(P.CAMP_SHARE), pct(P.DEFEAT_SHARE)
    v.skillMax, v.limitMax = num(P.SKILL_MAX), num(P.LIMIT_MAX)
  end
  if E and E.SOURCES then
    if E.SOURCES.heroic then v.heroicCandles = num(E.SOURCES.heroic.amount) end
    if E.SOURCES.daily then v.dailyWin = candles(E.SOURCES.daily.amount) end
  end
  if E and E.PRICE then v.drawPrice, v.continuePrice = num(E.PRICE.draw), num(E.PRICE.continue) end
  if ns.Game and ns.Game.MAX_CONTINUES then v.maxContinues = num(ns.Game.MAX_CONTINUES) end
  if ns.Draws then
    if ns.Draws.price then v.drawPrice = num(ns.Draws.price()) end
    if ns.Draws.RATES and ns.Draws.TOP then v.rate3 = pct(ns.Draws.RATES[ns.Draws.TOP]) end
    if ns.Draws.PITY then v.pityNth = ordinal(ns.Draws.PITY) end
  end
  if ns.Bounties and ns.Bounties.COUNT then v.bountyCount = num(ns.Bounties.COUNT) end
  return v
end

local function fill(text, v)
  return (text:gsub("{(%w+)}", function(name) return v[name] or ("{" .. name .. "}") end))
end

------------------------------------------------------------------------ the gates

local function tflags(p) return type(p.tutorial) == "table" and p.tutorial or {} end
local function cleared(p, key)
  local d = type(p.dungeons) == "table" and p.dungeons[key] or nil
  return type(d) == "table" and (tonumber(d.clears) or 0) > 0
end
local function clearGate(key)
  local name = dungeonName(key)
  return name and ("Opens when you clear " .. name .. ".") or "Opens later in the game."
end

-- An Onboarding system (bounties, feats, daily, ledger, quartermaster): its sticky flag, or what would open it now.
local function system(name)
  return function(db)
    local O = ns.Onboarding
    if not (O and O.SYSTEMS[name]) then return true end
    if tflags(db.profile)["open_" .. name] == true then return true end
    return O.ready(name, db) or O.used(name, db)
  end, function()
    return ns.Onboarding and ns.Onboarding.gate(name) or nil
  end
end

local function feature(name)
  return function() return D.featurePeek(name) end, function() return D.featureGate(name) end
end

-- The score-ranked dungeon (the Proving Grounds) and the dungeon whose clear opens it.
local function rankedDungeon()
  for _, key in ipairs(ns.DungeonOrder or {}) do
    local d = ns.Dungeons[key]
    if type(d) == "table" and d.ranked then return key, d end
  end
  return nil
end

-- The zone that opens first in the chain, and the dungeon that opens it.
local function firstZoneOpener()
  local Z = ns.Zones
  if not (Z and Z.order and Z.opener) then return nil end
  local best, bestAt
  local index = {}
  for i, key in ipairs(ns.DungeonOrder or {}) do index[key] = i end
  for _, zone in ipairs(Z.order()) do
    local by = Z.opener(zone)
    if by and index[by] and (not bestAt or index[by] < bestAt) then best, bestAt = by, index[by] end
  end
  return best
end

local GATES = {}
GATES.helper = {
  -- Open once the first run has been played (the tutorial run takes no helper), or a helper has been borrowed. Not keyed
  -- on tutorial.drag: "Play the tutorial floor again" clears that for a veteran.
  function(db)
    local p = db.profile
    if tflags(p).helperBorrowed == true then return true end
    if (tonumber(p.nextRunId) or 1) > 2 then return true end
    return ns.Onboarding ~= nil and ns.Onboarding.firstRunOver(db)
  end,
  function() return "Opens after your first run." end,
}
for _, name in ipairs({ "badges", "assists", "upgrades", "awaken", "latents", "tomes" }) do
  GATES[name] = { feature(name) }
end
for _, name in ipairs({ "bounties", "feats", "daily", "ledger", "quartermaster" }) do
  GATES[name] = { system(name) }
end
GATES.heroic = {
  function(db)
    local G = ns.Game
    if not (G and G.heroicUnlocked) then return false end
    for _, key in ipairs(ns.DungeonOrder or {}) do
      if G.heroicUnlocked(db, key) then return true end
    end
    return false
  end,
  function() return "Opens with your first Cleared medal." end,
}
GATES.zones = {
  function(db)
    local Z = ns.Zones
    if not (Z and Z.order and Z.isOpen) then return false end
    for _, key in ipairs(Z.order()) do if Z.isOpen(db.profile, key) then return true end end
    return false
  end,
  function() return clearGate(firstZoneOpener()) end,
}
GATES.holidays = {
  function(db)
    local gate = ns.Events and ns.Events.gate and ns.Events.gate("lesser")
    return gate ~= nil and cleared(db.profile, gate)
  end,
  function() return clearGate(ns.Events and ns.Events.gate and ns.Events.gate("lesser")) end,
}
GATES.proving = {
  function(db)
    local key = rankedDungeon()
    return key ~= nil and ns.Profile and ns.Profile.isUnlocked(db.profile, key) == true
  end,
  function()
    local _, d = rankedDungeon()
    return clearGate(d and d.openedBy)
  end,
}
GATES.tournament = {
  function(db) return ns.Tournament ~= nil and ns.Tournament.isOpen(db.profile) == true end,
  function() return clearGate(ns.Tournament and ns.Tournament.gate()) end,
}

-- Is the block's system open for this save? true, or false and the gate in words.
local function gateOpen(name, db)
  local g = GATES[name]
  if not g then return true end
  local ok, open = pcall(g[1], db)
  if ok and open then return true end
  local ok2, text = pcall(g[2])
  return false, (ok2 and text) or "Opens later in the game."
end

-- Things another ticket adds (the report command, the key binding): shown only when the build has them.
local ONLY = {
  report = function() return ns.ReportUI ~= nil and type(ns.ReportUI.Show) == "function" end,
  binding = function() return rawget(_G, "BINDING_NAME_PUZZLESPEONS_TOGGLE") ~= nil end,
}

------------------------------------------------------------------------ topics

function D.helpTopics()
  local db = ns.db
  local out = {}
  if not (db and db.profile) then return out end
  local v = vars()
  for _, topic in ipairs(ns.HelpTopics or {}) do
    local t = { key = topic.key, title = topic.title, blocks = {} }
    for _, b in ipairs(topic.blocks or {}) do
      local show = true
      if b.only then show = ONLY[b.only] ~= nil and ONLY[b.only]() end
      if b.action == "finale" then show = D.helpFinale() end
      if show then
        local row = { head = b.head, command = b.command, action = b.action }
        if b.chart then
          row.kind, row.chart = "chart", b.chart
        elseif b.action then
          row.kind = "action"
        elseif b.command then
          row.kind, row.text = "command", fill(b.text or "", v)
        else
          row.kind = "text"
          local open, gate = true, nil
          if b.gate then open, gate = gateOpen(b.gate, db) end
          row.locked = not open
          row.text = open and fill(b.text or "", v) or gate
        end
        t.blocks[#t.blocks + 1] = row
      end
    end
    out[#out + 1] = t
  end
  return out
end

------------------------------------------------------------------------ the buttons

local REASONS = {
  noStarter = "Choose your squad first.",
  noTutorial = "This build has no tutorial floor.",
}

function D.helpReason(reason)
  return REASONS[reason] or D.reason(reason)
end

function D.helpReplayState()
  local db = ns.db
  if not (db and db.profile and ns.Game and ns.Game.replayTutorial) then return false, D.helpReason("noCore") end
  if not db.profile.starter then return false, D.helpReason("noStarter") end
  if db.run then return false, D.helpReason("runInProgress") end
  if not (ns.Onboarding and ns.Onboarding.tutorialDungeon and ns.Onboarding.tutorialDungeon()) then
    return false, D.helpReason("noTutorial")
  end
  return true
end

-- The tutorial dungeon's name, for the button's tooltip.
function D.helpTutorialPlace()
  local key = ns.Onboarding and ns.Onboarding.tutorialDungeon and ns.Onboarding.tutorialDungeon()
  return dungeonName(key) or "the first dungeon"
end

function D.helpReplay()
  local ok, why = D.helpReplayState()
  if not ok then return nil, why end
  local seed = time and time() or nil
  local run, extra = D.game("replayTutorial", seed)
  if not run then return nil, D.helpReason(extra) end
  return run, extra
end

function D.helpResetTips()
  return D.resetTips()
end

function D.helpFinale()
  local F, p = ns.FinaleUI, D.profile()
  return F ~= nil and type(F.Show) == "function" and p ~= nil and tflags(p).finale == true
end
