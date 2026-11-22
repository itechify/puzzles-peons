local ADDON, ns = ...
-- Candles from ordinary play outside the addon: this file turns WoW events into Core/Economy sources.
-- It only detects; every rule about amounts, keys, caps and the meter is in the core (ns.UI.Data.earn).
--
--   ns.Earn.Init()    called by Main.lua once the saved game is loaded; starts at PLAYER_LOGIN
--   ns.Earn.stats     counters for this session (events seen, kills paired, grants refused, errors),
--                     reported by /pp check so the first sessions in the real client can be read back
--
-- What pays (amounts and limits are in Economy.SOURCES and docs/DESIGN.md):
--   a kill that gives experience   PARTY_KILL paired with the "X dies, you gain N experience" chat line,
--                                  in either order within PAIR_WINDOW. A kill with no such line is a grey
--                                  kill and pays nothing. (At the level cap there is no line at all.)
--   a quest turned in              QUEST_TURNED_IN, once per quest per character
--   a new level                    PLAYER_LEVEL_UP, once per level per character
--   an area discovered             UI_INFO_MESSAGE carrying the client's "Discovered" text
--   a dungeon or raid boss         ENCOUNTER_END (success) or BOSS_KILL, once per boss per character per
--                                  day; nothing for a boss seen ten or more levels below the player
--   a finished battleground        PVP_MATCH_COMPLETE inside a battleground
-- Per-character keys carry the character's GUID, so nothing is keyed before the GUID is known.
-- The client may hand addons "secret" values in restricted situations: every payload value is checked
-- with issecretvalue before it is compared, matched or used as a table key, and every handler runs
-- under pcall so a surprise can never break the game's own event dispatch.

local Earn = {}
ns.Earn = Earn

local PAIR_WINDOW = 1.5      -- seconds a kill waits for its experience line, or the line for its kill
local FAR_BELOW = 10         -- a boss this many levels under the player pays nothing
local RECENT_KILLS = 40      -- kills remembered by GUID, so one death is never counted twice

local stats = { kills = 0, xpLines = 0, paired = 0, quests = 0, levels = 0, areas = 0, bosses = 0,
  battlegrounds = 0, paid = 0, refused = 0, secret = 0, noCharacter = 0, errors = 0 }
Earn.stats = stats

local frame = CreateFrame("Frame")
local handlers = {}
local started = false

-- Forever throws on an unknown event name, so ask first where the client lets us.
local function register(name)
  if C_EventUtils and C_EventUtils.IsEventValid and not C_EventUtils.IsEventValid(name) then return false end
  return pcall(frame.RegisterEvent, frame, name)
end

local function secret(v)
  if issecretvalue and issecretvalue(v) then
    stats.secret = stats.secret + 1
    return true
  end
  return false
end

local function now()
  return GetTime and GetTime() or 0
end

-- The character's id for keys: the GUID without its "Player-" prefix. nil until the client knows it.
local function character()
  local ok, guid = pcall(UnitGUID, "player")
  if not ok or secret(guid) or type(guid) ~= "string" or guid == "" then
    stats.noCharacter = stats.noCharacter + 1
    return nil
  end
  return (guid:gsub("^Player%-", ""))
end

-- "party" | "raid" | "pvp" | "arena" | "scenario" | nil (the open world, or unknown).
local function instanceType()
  local ok, inside, kind = pcall(IsInInstance)
  if not ok or secret(inside) or secret(kind) or not inside then return nil end
  return type(kind) == "string" and kind or nil
end

local function level(unit)
  local ok, n = pcall(UnitLevel, unit)
  if ok and not secret(n) and type(n) == "number" then return n end
  return nil
end

local function earn(source, key, opts)
  local data = ns.UI and ns.UI.Data
  if not (data and data.earn) then return end
  local events, reason = data.earn(source, key, opts)
  if reason then stats.refused = stats.refused + 1 end
  for i = 1, #events do
    if events[i].type == "currency" then stats.paid = stats.paid + events[i].amount end
  end
end

-- A Lua pattern from one of the client's format strings ("%s dies, you gain %d experience."), so the
-- match follows the client's language. Handles the positional form ("%1$s") some locales use.
local function pattern(format, fallback)
  if type(format) ~= "string" or format == "" then format = fallback end
  local p = format:gsub("%%%d+%$", "%%")                   -- "%1$s" -> "%s"
  p = p:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0")            -- escape magic characters (not %)
  p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
  return "^" .. p
end

local killLine, areaLine, areaXpLine   -- built at Start, when the client's strings are there

---------------------------------------------------------------------------------------------------
-- Kills
---------------------------------------------------------------------------------------------------

local waitingKills, waitingXp = {}, {}   -- GetTime() stamps still inside PAIR_WINDOW
local recent, recentAt = {}, 0           -- a ring of the last killed GUIDs

local function take(list, t)
  while #list > 0 do
    local stamp = table.remove(list, 1)
    if t - stamp <= PAIR_WINDOW then return true end
  end
  return false
end

-- Waits for its other half, dropping halves too old to pair first: a kill that never gets an experience line
-- (every kill at the level cap) or a line with no kill must not pile up for the whole session.
local function wait(list, t)
  while #list > 0 and t - list[1] > PAIR_WINDOW do table.remove(list, 1) end
  list[#list + 1] = t
end

-- For QA: how many unpaired kills and experience lines are waiting.
function Earn._waiting() return #waitingKills, #waitingXp end

local function kill()
  stats.paired = stats.paired + 1
  local kind = instanceType()
  earn((kind == "party" or kind == "raid") and "instanceKill" or "kill")
end

function handlers.PARTY_KILL(_, target)
  stats.kills = stats.kills + 1
  if not secret(target) and type(target) == "string" then
    for i = 1, #recent do
      if recent[i] == target then return end
    end
    recentAt = recentAt % RECENT_KILLS + 1
    recent[recentAt] = target
  end
  local t = now()
  if take(waitingXp, t) then kill() else wait(waitingKills, t) end
end

function handlers.CHAT_MSG_COMBAT_XP_GAIN(text)
  -- A line the addon may not read still means experience was gained: it can only pair with a kill.
  if not secret(text) then
    if type(text) ~= "string" or not text:find(killLine) then return end   -- quest or exploration experience
  end
  stats.xpLines = stats.xpLines + 1
  local t = now()
  if take(waitingKills, t) then kill() else wait(waitingXp, t) end
end

---------------------------------------------------------------------------------------------------
-- Quests, levels, areas
---------------------------------------------------------------------------------------------------

function handlers.QUEST_TURNED_IN(questID)
  if secret(questID) or type(questID) ~= "number" or questID <= 0 then return end
  stats.quests = stats.quests + 1
  local who = character()
  if who then earn("quest", "q:" .. who .. ":" .. string.format("%d", questID)) end
end

function handlers.PLAYER_LEVEL_UP(newLevel)
  if secret(newLevel) or type(newLevel) ~= "number" or newLevel <= 1 then return end
  stats.levels = stats.levels + 1
  local who = character()
  if who then earn("level", "l:" .. who .. ":" .. string.format("%d", newLevel)) end
end

function handlers.UI_INFO_MESSAGE(_, message)
  if secret(message) or type(message) ~= "string" then return end
  local area = message:match(areaXpLine) or message:match(areaLine)
  if not area or area == "" then return end
  stats.areas = stats.areas + 1
  local who = character()
  if who then earn("area", "a:" .. who .. ":" .. area:sub(1, 48)) end
end

---------------------------------------------------------------------------------------------------
-- Bosses and battlegrounds
---------------------------------------------------------------------------------------------------

local farBelow = {}   -- [encounterID] = true for a boss seen FAR_BELOW levels under the player

function handlers.ENCOUNTER_START(encounterID)
  if secret(encounterID) or type(encounterID) ~= "number" then return end
  local theirs, mine = level("boss1"), level("player")
  -- A skull (-1) or an unknown level counts as worth fighting.
  farBelow[encounterID] = (theirs and mine and theirs > 0 and theirs + FAR_BELOW <= mine) or nil
end

local function boss(encounterID, name)
  if secret(encounterID) or type(encounterID) ~= "number" then return end
  local kind = instanceType()
  if kind ~= "party" and kind ~= "raid" then return end
  stats.bosses = stats.bosses + 1
  if farBelow[encounterID] then return end
  local who = character()
  if not who then return end
  local detail = nil
  if not secret(name) and type(name) == "string" then detail = name end
  -- ENCOUNTER_END and BOSS_KILL both report the same kill: the key pays it once.
  earn(kind == "raid" and "raidBoss" or "boss", "b:" .. who .. ":" .. string.format("%d", encounterID), { detail = detail })
end

function handlers.ENCOUNTER_END(encounterID, name, _, _, success)
  if secret(success) or success ~= 1 then return end
  boss(encounterID, name)
end

function handlers.BOSS_KILL(encounterID, name)
  boss(encounterID, name)
end

function handlers.PVP_MATCH_COMPLETE()
  if instanceType() ~= "pvp" then return end
  stats.battlegrounds = stats.battlegrounds + 1
  local who = character()
  -- The key lives ten minutes, so the end of one match is paid once even across a /reload.
  if who then earn("battleground", "bg:" .. who) end
end

---------------------------------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------------------------------

local reported = false

frame:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    Earn.Start()
    return
  end
  local handler = handlers[event]
  if not handler then return end
  local ok, err = pcall(handler, ...)
  if not ok then
    stats.errors = stats.errors + 1
    stats.lastError = tostring(err)
    -- Once a session is enough for the error log; the counter keeps the rest.
    if not reported then
      reported = true
      local report = geterrorhandler and geterrorhandler()
      if report then pcall(report, err) end
    end
  end
end)

-- Registers the world events. Safe to call twice.
function Earn.Start()
  if started then return end
  started = true
  killLine = pattern(COMBATLOG_XPGAIN_FIRSTPERSON, "%s dies, you gain %d experience.")
  areaLine = pattern(ERR_ZONE_EXPLORED, "Discovered: %s") .. "$"
  areaXpLine = pattern(ERR_ZONE_EXPLORED_XP, "Discovered %s: %d experience gained") .. "$"
  stats.registered = 0
  local function count(ok) if ok then stats.registered = stats.registered + 1 end end
  count(register("PARTY_KILL"))
  count(register("CHAT_MSG_COMBAT_XP_GAIN"))
  count(register("QUEST_TURNED_IN"))
  count(register("PLAYER_LEVEL_UP"))
  count(register("UI_INFO_MESSAGE"))
  count(register("ENCOUNTER_START"))
  count(register("ENCOUNTER_END"))
  count(register("BOSS_KILL"))
  count(register("PVP_MATCH_COMPLETE"))
  -- Candles earned just before the last logout or /reload are still owed their toast.
  if C_Timer and C_Timer.After and ns.Toasts then
    C_Timer.After(3, function() ns.Toasts.Poke() end)
  end
end

function Earn.Init()
  if started then return end
  if IsLoggedIn and IsLoggedIn() then
    Earn.Start()
  else
    register("PLAYER_LOGIN")
  end
end
