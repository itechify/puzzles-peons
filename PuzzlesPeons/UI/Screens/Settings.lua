local ADDON, ns = ...
-- Settings: sound, animation intensity, move time, combat behaviour, window reset and abandoning a run.
-- Also registers a small page in the game's own Settings panel (AddOns tab) that explains /pp.
--
-- Settings are presentation preferences stored in db.settings; the shell writes them directly through
-- ns.UI.Data.setSetting. Abandoning a run goes through ns.Game.

local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local Util = ns.Util

ns.Screens = ns.Screens or {}

local G = Theme.GRID
local INNER = 400 - G * 2
local PAD = G + 4
local ROW_W = INNER - PAD * 2

local function get(key)
  return function() return UI.Data.setting(key) end
end

local function set(key, after)
  return function(value)
    UI.Data.setSetting(key, value)
    if after then after(value) end
  end
end

-- A titled leather section; returns the panel. Rows are placed by the caller.
local function section(parent, title, height)
  local p = W.Panel(parent, "leather")
  p:SetSize(INNER, height)
  p.title = W.Text(p, "normal", title, "gold")
  p.title:SetPoint("TOPLEFT", PAD, -G - 2)
  return p
end

local function caption(parent, text, y)
  local fs = W.Text(parent, "small", text, "text")
  fs:SetPoint("TOPLEFT", PAD, y)
  fs:SetJustifyH("LEFT")
  return fs
end

-- "50%": the duration multiplier of an animation intensity, from the one table that defines it.
local function percentOf(mode)
  return Util.fmtInt((Theme.ANIM[mode] or 1) * 100) .. "%"
end

local function addonVersion()
  local getter = C_AddOns and C_AddOns.GetAddOnMetadata
  if getter then
    local ok, v = pcall(getter, ADDON, "Version")
    if ok and v then return v end
  end
  return nil
end

---------------------------------------------------------------------------------------------------
-- Screen
---------------------------------------------------------------------------------------------------

local function create(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints(parent)
  f:Hide()
  f.controls = {}

  f.header = W.Header(f, "Settings", INNER)
  f.header:SetPoint("TOPLEFT", G, -G + 2)

  local y = -30

  -- Play.
  local play = section(f, "Play", 220)
  play:SetPoint("TOPLEFT", G, y)
  y = y - 220 - G

  caption(play, "Move time (starts on your first swap)", -30)
  f.moveTime = W.Choice(play, {
    width = ROW_W, height = 26,
    options = {
      { key = "relaxed", label = "Relaxed 8 s", tooltip = "Eight seconds to drag. Good for learning long paths." },
      { key = "standard", label = "Standard 6 s", tooltip = "Six seconds: the classic pace." },
      { key = "brisk", label = "Brisk 4.5 s", tooltip = "Four and a half seconds, for players who want the pressure." },
    },
    get = get("moveTime"), set = set("moveTime"),
  })
  f.moveTime:SetPoint("TOPLEFT", PAD, -46)

  f.animCaption = caption(play, "Animations", -82)
  f.anim = W.Choice(play, {
    width = ROW_W, height = 26,
    options = {
      { key = "full", label = "Full", tooltip = "Every combo, hit and reward plays at its normal length." },
      { key = "reduced", label = "Reduced", tooltip = "The same animations, shorter: each takes about " ..
        percentOf("reduced") .. " of its normal time." },
      { key = "minimal", label = "Minimal", tooltip = "Near-instant: a move resolves in a fraction of a second, with " ..
        "flat portraits instead of 3D models and no sparkle effects." },
    },
    get = get("anim"), set = set("anim", function() f:Refresh() end),
  })
  f.anim:SetPoint("TOPLEFT", PAD, -98)

  f.sound = W.Checkbox(play, {
    label = "Sound effects", width = 170,
    tooltip = "Sound effects", tooltipBody = "Clicks, combo chimes and battle sounds. They follow the game's sound-effects volume.",
    get = get("sound"), set = set("sound"),
  })
  f.sound:SetPoint("TOPLEFT", PAD, -134)

  f.numbers = W.Checkbox(play, {
    label = "Damage numbers", width = 170,
    tooltip = "Damage numbers", tooltipBody = "Show floating numbers for hits and heals during battle.",
    get = get("showDamageNumbers"), set = set("showDamageNumbers"),
  })
  f.numbers:SetPoint("TOPLEFT", PAD + 184, -134)

  f.toasts = W.Checkbox(play, {
    label = "Candle toasts", width = 170,
    tooltip = "Candle toasts", tooltipBody = "Show a small notice when you earn Candles. It waits while you are in combat or in the middle of a move.",
    get = get("toasts"), set = set("toasts"),
  })
  f.toasts:SetPoint("TOPLEFT", PAD, -160)

  local playNote = W.Text(play, "small", "Changes apply from your next move.", "dim")
  playNote:SetPoint("TOPLEFT", PAD, -192)

  -- Combat.
  local combat = section(f, "When you enter combat", 112)
  combat:SetPoint("TOPLEFT", G, y)
  y = y - 112 - G

  f.reopen = W.Checkbox(combat, {
    label = "Reopen the window when combat ends", width = ROW_W,
    tooltip = "Reopen after combat", tooltipBody = "If the window was hidden because combat started, bring it back when the fight is over.",
    get = get("reopenAfterCombat"), set = set("reopenAfterCombat"),
  })

  f.combat = W.Choice(combat, {
    width = ROW_W, height = 26,
    options = {
      { key = "hide", label = "Hide the window", tooltip = "The window closes so you can fight. Your run is saved to the exact turn." },
      { key = "stay", label = "Stay open", tooltip = "The window stays where it is. Keep an eye on your health!" },
    },
    get = get("combat"),
    set = set("combat", function() f:Refresh() end),
  })
  f.combat:SetPoint("TOPLEFT", PAD, -32)
  f.reopen:SetPoint("TOPLEFT", PAD, -70)

  -- Window.
  local window = section(f, "Window", 84)
  window:SetPoint("TOPLEFT", G, y)
  y = y - 84 - G

  f.scaleText = W.TextBlock(window, "small", 210, 40, "text")
  f.scaleText:SetPoint("TOPLEFT", PAD, -32)
  f.resetWindow = W.Button(window, {
    text = "Reset window", width = 140, height = 28,
    tooltip = "Reset window", tooltipBody = "Puts the window back in the middle of the screen at its default size. /pp reset window does the same.",
    onClick = function()
      UI.ResetWindow()
      f:Refresh()
    end,
  })
  f.resetWindow:SetPoint("TOPRIGHT", -PAD, -34)

  -- Your game: the current run, and starting the whole game over (one section, two rows).
  local run = section(f, "Your game", 158)
  run:SetPoint("TOPLEFT", G, y)
  y = y - 158 - G

  f.runText = W.TextBlock(run, "small", 210, 30, "text")
  f.runText:SetPoint("TOPLEFT", PAD, -32)
  f.abandon = W.Button(run, {
    text = "Abandon run", width = 140, height = 28, style = "danger",
    tooltip = "Abandon run", tooltipBody = "Ends the run as a defeat. You keep half of the XP and gold from the floors you cleared; recruits are lost.",
    onClick = function() f:AskAbandon() end,
  })
  f.abandon:SetPoint("TOPRIGHT", -PAD, -30)

  -- Start over: the whole game from the starter choice, behind two confirmations.
  f.restartText = W.TextBlock(run, "small", 210, 30, "text")
  f.restartText:SetPoint("TOPLEFT", PAD, -72)
  f.restartText:SetText("Start the whole game over. Your settings stay.")
  f.restart = W.Button(run, {
    text = "Start over", width = 140, height = 28, style = "danger",
    tooltip = "Start over", tooltipBody = "Deletes your creatures, teams, gold, Candles, materials, dungeon progress, "
      .. "medals and any run in progress. Your settings and window stay. This cannot be undone.",
    onClick = function() f:AskRestart() end,
  })
  f.restart:SetPoint("TOPRIGHT", -PAD, -70)

  -- #81: the "While you were away" page, shown once after an update, stays reachable here.
  f.awayText = W.TextBlock(run, "small", 210, 30, "text")
  f.awayText:SetPoint("TOPLEFT", PAD, -112)
  f.awayText:SetText("What is open for you that you have not tried yet.")
  f.away = W.Button(run, {
    text = "What's new", width = 140, height = 28,
    tooltip = "What's new", tooltipBody = "Opens the While you were away page: new dungeons, stages to win and the systems you have not tried.",
    onClick = function()
      UI.Show("home")
      if ns.AwayUI and not ns.AwayUI.Show() then
        local h = ns.HomeUI and ns.HomeUI.frame
        if h then h.message:Say("Nothing new: you have tried everything that is open.", "good") end
      end
    end,
  })
  f.away:SetPoint("TOPRIGHT", -PAD, -110)

  f.footer = W.TextBlock(f, "small", INNER, 26, "dim")
  f.footer:SetPoint("TOPLEFT", G, y - 2)
  f.footer:SetJustifyH("CENTER")

  function f:AskAbandon()
    local D = UI.Data
    local info = D.run()
    if not info then
      self:Refresh()
      return
    end
    W.Confirm({
      title = "Abandon this run?",
      text = info.title .. ", floor " .. Util.fmtInt(info.floor) .. " of " .. Util.fmtInt(info.floors) ..
        ". You keep half the XP and gold earned so far. Recruits are lost.",
      acceptText = "Abandon", cancelText = "Keep playing", danger = true,
      onAccept = function()
        local _, reason = D.game("abandonRun")
        if ns.db and ns.db.lastResult then
          UI.Show("results")
        else
          if reason then W.Sound("error") end
          self:Refresh()
        end
      end,
    })
  end

  -- Two steps: what goes, then a last chance. Candles already earned from quests, levels and bosses are not
  -- paid again after starting over (Game.resetAccount keeps that record), so the first dialog says so.
  function f:AskRestart()
    W.Confirm({
      title = "Start over from scratch?",
      text = "Your creatures, teams, gold, Candles, materials, dungeon progress, medals and any run in progress "
        .. "will be deleted. Settings stay. Candles already earned for quests, levels and bosses are not paid again.",
      acceptText = "Continue", cancelText = "Keep my game", danger = true,
      onAccept = function()
        W.Confirm({
          title = "Delete everything?",
          text = "This cannot be undone.",
          acceptText = "Delete and start over", cancelText = "Keep my game", danger = true,
          onAccept = function()
            local _, reason = UI.Data.game("resetAccount")
            if reason then
              W.Sound("error")
              self:Refresh()
              return
            end
            if UI.OnAccountReset then UI.OnAccountReset() end
            UI.Show("starter")
          end,
        })
      end,
    })
  end

  function f:Refresh()
    local D = UI.Data
    self.moveTime:Refresh()
    self.anim:Refresh()
    self.sound:Refresh()
    self.numbers:Refresh()
    self.toasts:Refresh()
    self.combat:Refresh()
    self.reopen:SetOn(D.setting("combat") == "hide", "Only applies when the window hides for combat.")

    -- The caption says what the chosen intensity does, so the choice needs no hover to understand.
    local anim = D.setting("anim")
    local what = "normal length"
    if anim == "reduced" then what = "about " .. percentOf("reduced") .. " of normal length"
    elseif anim == "minimal" then what = "near-instant" end
    self.animCaption:SetText("Animations: " .. what)

    local scale = UI.GetScale and UI.GetScale() or 1
    local lo = UI.MinScale and UI.MinScale() or 0.7
    local hi = UI.MAX_SCALE or 1.4
    self.scaleText:SetText("Size: " .. Util.fmtInt(scale * 100) .. "%\nDrag the corner grip to resize (" ..
      Util.fmtInt(lo * 100) .. "% to " .. Util.fmtInt(hi * 100) .. "%).")

    local info = D.run()
    if info then
      self.runText:SetText(info.title .. "\nFloor " .. Util.fmtInt(info.floor) .. " of " .. Util.fmtInt(info.floors))
      self.abandon:SetOn(true)
    else
      self.runText:SetText("No run in progress.")
      self.abandon:SetOn(false, D.reason("noRun"))
    end

    local version = addonVersion()
    self.footer:SetText("Puzzles & Peons" .. (version and (" " .. version) or "") ..
      "\n/pp or /peons opens and closes this window.")
  end

  return f
end

local function show(f)
  -- The grip can change the scale while this screen is up.
  UI.onScaleChanged = function() f:Refresh() end
  f:Refresh()
end

local function hide(f)
  UI.onScaleChanged = nil
end

ns.Screens.settings = { create = create, show = show, hide = hide }

---------------------------------------------------------------------------------------------------
-- A page in the game's Settings panel (Options > AddOns)
---------------------------------------------------------------------------------------------------

local registered = false

-- Called once from Main.lua after the addon has loaded. Every client call is checked first: a missing
-- Settings API just means no page.
function UI.RegisterBlizzardOptions()
  if registered then return end
  if type(Settings) ~= "table" or not Settings.RegisterCanvasLayoutCategory or not Settings.RegisterAddOnCategory then
    return
  end
  registered = true

  local panel = CreateFrame("Frame")
  panel:Hide()

  local title = W.Text(panel, "header", "Puzzles & Peons", "gold")
  title:SetPoint("TOPLEFT", 16, -16)

  local body = W.TextBlock(panel, "highlight", 520, 120, "text")
  body:SetPoint("TOPLEFT", 16, -48)
  body:SetText("An orb-matching dungeon crawl with Warcraft creatures.\n\n" ..
    "Type /pp (or /peons) to open or close the game window, or click its entry in the addon list on the " ..
    "minimap. Esc closes it. The game's own options (sound, animation, move time, combat behaviour) are on " ..
    "the Settings tab inside the window.\n\nYour run is saved after every move, so you can close the window, " ..
    "reload or log out at any time.")

  local open = W.Button(panel, {
    text = "Open Puzzles & Peons", width = 220, height = 32, style = "primary",
    tooltip = "Open Puzzles & Peons", tooltipBody = "Shows the game window in front of this panel.",
    onClick = function()
      UI.Open()
      if UI.frame and UI.frame.Raise then UI.frame:Raise() end
    end,
  })
  open:SetPoint("TOPLEFT", 16, -184)

  local ok, category = pcall(Settings.RegisterCanvasLayoutCategory, panel, "Puzzles & Peons")
  if ok and category then
    pcall(Settings.RegisterAddOnCategory, category)
    UI.settingsCategory = category
  end
end
