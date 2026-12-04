local ADDON, ns = ...
-- Wiring: SavedVariables, slash commands, the AddonCompartment entry and combat auto-hide.
-- Loads last, so every other module is in place; it still looks them up when it needs them.

local UI = ns.UI or {}
ns.UI = UI

local NAME = "|cffffd100Puzzles & Peons|r"

local function say(text)
  if print then print(text) end
end

local function setting(key)
  local data = UI.Data
  if data and data.setting then return data.setting(key) end
  local db = ns.db
  return db and db.settings and db.settings[key]
end

---------------------------------------------------------------------------------------------------
-- SavedVariables
---------------------------------------------------------------------------------------------------

-- After a game is in place (loaded, or started over): what the rest of the addon expects of ns.db.
local function adopt(db, events)
  PuzzlesPeonsDB = db
  ns.db = db
  ns.loadError = nil
  if type(db.settings) ~= "table" then db.settings = {} end
  if type(db.window) ~= "table" then db.window = {} end
  ns.Rank.login(db, UI.Data.now())
  UI.Data.presentProgress(events, true)
end

local function loadSaved()
  local Game = ns.Game
  if Game and Game.init then
    local raw = PuzzlesPeonsDB
    -- #121: saved data that is not a table is not a game this build can read. It is kept as it is, like any other
    -- save that fails to load, and the Home screen offers the way on.
    if raw ~= nil and type(raw) ~= "table" then
      ns.db = nil
      ns.loadError = "the saved data is a " .. type(raw) .. ", not a table"
      say(NAME .. ": the saved game could not be loaded (" .. ns.loadError .. "). Nothing was changed.")
      return
    end
    -- Migrate a copy: if any stage throws, the saved table is left exactly as it was read. A save kept from an
    -- earlier start-over (#121, db.brokenSave) goes round the core untouched and is put back by reference.
    local kept = type(raw) == "table" and raw.brokenSave or nil
    local ok, db, events = pcall(function()
      local input = raw
      if type(raw) == "table" then
        input = {}
        for k, v in pairs(raw) do
          if k ~= "brokenSave" then input[k] = v end
        end
        if ns.Util and ns.Util.deepCopy then input = ns.Util.deepCopy(input) end
      end
      return Game.init(input)
    end)
    if ok and type(db) == "table" then
      db.brokenSave = kept
      adopt(db, events)
      -- #130: a saved run the core could not read or close was dropped so the rest could load: say so in /pp report.
      for _, e in ipairs(Game.initErrors or {}) do
        if ns.ErrorLog then pcall(ns.ErrorLog, e) end
      end
    else
      -- Leave the saved data exactly as it was read, so a core error can never wipe a profile.
      ns.db = nil
      ns.loadError = tostring(db)
      say(NAME .. ": the saved game could not be loaded (" .. ns.loadError .. "). Nothing was changed.")
      return
    end
  else
    -- No game core in this build: keep a table so the window's own settings still persist.
    if type(PuzzlesPeonsDB) ~= "table" then PuzzlesPeonsDB = {} end
    ns.db = PuzzlesPeonsDB
    ns.loadError = "the game core is missing"
  end
  local db = ns.db
  if type(db.settings) ~= "table" then db.settings = {} end
  if type(db.window) ~= "table" then db.window = {} end
end

-- #121: true when a save failed to load and a new game can be started in its place.
function ns.CanStartOver()
  return ns.loadError ~= nil and ns.db == nil and ns.Game ~= nil and ns.Game.init ~= nil
end

-- #121: a new game in place of a save that would not load. The unreadable data is kept inside the new save as
-- db.brokenSave = { save = <the data exactly as read>, error, time }, so it can be recovered later. Nothing is
-- assigned until the new game exists: on any error the old data stays where it was. Returns true, or false and why.
function ns.StartOver()
  if not ns.CanStartOver() then return false, "nothing to start over from" end
  local broken = PuzzlesPeonsDB
  local ok, db, events = pcall(ns.Game.init, nil)
  if not ok or type(db) ~= "table" then return false, tostring(db) end
  db.brokenSave = { save = broken, error = ns.loadError, time = type(time) == "function" and time() or nil }
  adopt(db, events)
  if ns.Earn then pcall(ns.Earn.Init) end
  say(NAME .. ": a new game has started. The old save is kept inside it.")
  return true
end

---------------------------------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------------------------------

local function printHelp()
  say(NAME .. " commands:")
  say("  |cffffd100/pp|r or |cffffd100/peons|r: open or close the window")
  say("  |cffffd100/pp reset window|r: put the window back in the middle at its default size")
  say("  |cffffd100/pp candles|r: how many Candles you have and how full the meter is")
  say("  |cffffd100/pp guide|r: how to play")
  say("  |cffffd100/pp report|r: a report on any problem, ready to copy and send")
  say("  |cffffd100/pp check|r: test this client (art, models, APIs) and save a report; |cffffd100/pp check sound|r also tests sounds")
  say("  |cffffd100/pp help|r: this list")
  say("  Esc closes the top panel, then the window. A run in progress is always saved.")
end

local function slash(msg)
  msg = string.lower(tostring(msg or ""))
  msg = msg:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
  if msg == "" or msg == "toggle" then
    if UI.Toggle then UI.Toggle() end
  elseif msg == "reset window" or msg == "reset" or msg == "resetwindow" then
    if UI.ResetWindow then UI.ResetWindow() end
    if UI.Open then UI.Open() end
    say(NAME .. ": window position and size reset.")
  elseif msg == "show" or msg == "open" then
    if UI.Open then UI.Open() end
  elseif msg == "hide" or msg == "close" then
    if UI.Close then UI.Close() end
  elseif msg == "candles" or msg == "candle" then
    local line = UI.Data and UI.Data.currencyLine and UI.Data.currencyLine()
    say(NAME .. ": " .. (line or "the saved game is not loaded."))
  elseif msg == "report" or msg == "bug" then
    local report = ns.ReportUI
    if not (report and report.Show and report.Show()) then say(NAME .. ": the problem report could not open.") end
  elseif msg == "guide" or msg == "how to play" or msg == "howto" then
    local help = ns.Screens and ns.Screens.help
    if help and type(help.create) == "function" and UI.Show then
      UI.Show("help")
    else
      say(NAME .. ": How to play is not in this build yet. The README has the rules.")
    end
  elseif msg == "check" or msg == "check sound" or msg == "selfcheck" then
    local check = ns.SelfCheck
    if not check then
      say(NAME .. ": the self-check is not in this build.")
    elseif check.IsRunning() then
      say(NAME .. ": the self-check is already running.")
    else
      local ok, started, why = pcall(check.Run, { sound = msg == "check sound" })
      if not ok or not started then say(NAME .. ": the self-check could not start (" .. tostring(ok and why or started) .. ").") end
    end
  else
    printHelp()
  end
end

SLASH_PUZZLESPEONS1 = "/pp"
SLASH_PUZZLESPEONS2 = "/peons"
if type(SlashCmdList) == "table" then
  SlashCmdList["PUZZLESPEONS"] = slash
end

---------------------------------------------------------------------------------------------------
-- AddonCompartment (the TOC names these globals)
---------------------------------------------------------------------------------------------------

function PuzzlesPeons_OnCompartmentClick()
  if UI.Toggle then UI.Toggle() end
end

function PuzzlesPeons_OnCompartmentEnter(_, button)
  local tip = GameTooltip
  if not tip or type(button) ~= "table" then return end
  tip:SetOwner(button, "ANCHOR_LEFT")
  tip:SetText("Puzzles & Peons", 1, 0.82, 0)
  tip:AddLine("Click to open or close the window.", 1, 1, 1)
  local data = UI.Data
  local status = data and data.statusLine and data.statusLine()
  if status then tip:AddLine(status, 0.35, 0.95, 0.40) end
  tip:AddLine("/pp also works.", 0.74, 0.70, 0.62) -- #112: the dim token's colour
  tip:Show()
end

function PuzzlesPeons_OnCompartmentLeave()
  if GameTooltip then GameTooltip:Hide() end
end

---------------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------------

local events = CreateFrame("Frame")
local handlers = {}

-- Forever throws on an unknown event name, so ask first where the client lets us.
local function register(name)
  if C_EventUtils and C_EventUtils.IsEventValid and not C_EventUtils.IsEventValid(name) then return false end
  return pcall(events.RegisterEvent, events, name)
end

function handlers.ADDON_LOADED(name)
  if name ~= ADDON then return end
  events:UnregisterEvent("ADDON_LOADED")
  loadSaved()
  if UI.ApplyWindow then UI.ApplyWindow() end
  if UI.RegisterBlizzardOptions then pcall(UI.RegisterBlizzardOptions) end
  -- Candles from ordinary play (UI/Earn.lua): only with a loaded game to pay into.
  if ns.Earn and ns.db and not ns.loadError then pcall(ns.Earn.Init) end
end

function handlers.PLAYER_LOGOUT()
  if ns.db and not ns.loadError then ns.Rank.logout(ns.db, UI.Data.now()) end
end

-- The chat hint about the combat auto-hide is said once per session (login or /reload): after that the
-- player knows, and a line per pull would only be noise in the chat frame.
local combatHintSaid = false

-- Entering combat: get out of the way, quietly. The run is already saved, so nothing is lost.
-- MainFrame plays no close sound for hideReason "combat".
function handlers.PLAYER_REGEN_DISABLED()
  if ns.Toasts then ns.Toasts.SetCombat(true) end   -- a Candle toast never shows during a fight
  if not (UI.IsShown and UI.IsShown()) then return end
  if setting("combat") ~= "hide" then return end
  UI.hideReason = "combat"
  UI.Close()
  UI.hiddenByCombat = true   -- cleared by any later show, so a manual reopen is never undone
  if not combatHintSaid then
    combatHintSaid = true
    if setting("reopenAfterCombat") == true then
      say(NAME .. " hidden for combat. Your run is saved, and it reopens when the fight ends.")
    else
      say(NAME .. " hidden for combat. Your run is saved. /pp brings it back.")
    end
  end
end

function handlers.PLAYER_REGEN_ENABLED()
  local reopen = UI.hiddenByCombat and setting("reopenAfterCombat") == true
  UI.hiddenByCombat = false
  if reopen and UI.Open then UI.Open(true) end   -- true: no open sound for a show the player did not ask for
  if ns.Toasts then ns.Toasts.SetCombat(false) end -- after the window is back, so the toast docks beside it
end

events:SetScript("OnEvent", function(_, event, ...)
  local handler = handlers[event]
  if handler then handler(...) end
end)

register("ADDON_LOADED")
register("PLAYER_LOGOUT")
register("PLAYER_REGEN_DISABLED")
register("PLAYER_REGEN_ENABLED")
