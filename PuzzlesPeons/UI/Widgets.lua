local ADDON, ns = ...
-- Reusable shell widgets: animation helpers, text, panels, buttons, creature cards, progress bars, tooltips,
-- an in-window confirmation dialog, a pooled scroll list, checkboxes, segmented choices and a hint callout.
--
-- Rules every widget here follows:
--   * Other modules (ns.Game, ns.Sound, ns.Models, ns.UI.Data ...) are looked up when a function runs, never when
--     this file loads, because they load later or may be missing.
--   * Animation runs from OnUpdate scripts on the widget's own frame. Those frames are descendants of
--     PuzzlesPeonsFrame, so a hidden window does no work, and the script is removed when the animation ends.
--   * Only Frame, Button, Texture and FontString are used, with flat colours and client art that
--     ns.AssetIds.textures lists as present in this client.

-- Creature portraits and cards are in Cards.lua; the ns.UI.Data adapter is in Data.lua and Data/*.lua.
-- ns.WidgetKit holds the helpers those files share with this one.

local K = {}
ns.WidgetKit = K
local Theme = ns.Theme

local UI = ns.UI or {}
ns.UI = UI
ns.Screens = ns.Screens or {}

local W = {}
ns.Widgets = W

local floor, min, max = math.floor, math.min, math.max
local G = Theme.GRID

local function color(key)
  return Theme.colors[key] or key
end

local function setTexColor(tex, key, alpha)
  local c = color(key)
  tex:SetColorTexture(c[1], c[2], c[3], alpha or c[4] or 1)
end

---------------------------------------------------------------------------------------------------
-- Errors and sound
---------------------------------------------------------------------------------------------------

-- Runs fn(...) and reports an error through the client's error handler without stopping the caller.
function W.Safe(fn, ...)
  if not fn then return false end
  local ok, a, b, c = pcall(fn, ...)
  if not ok then
    if ns.ErrorLog then pcall(ns.ErrorLog, a) end   -- 1.0 (T4): the problem report keeps the last few errors
    local handler = geterrorhandler and geterrorhandler()
    if handler then pcall(handler, a) elseif print then print("|cffff5555Puzzles & Peons:|r " .. tostring(a)) end
    return false
  end
  return true, a, b, c
end

-- Shell sound keys -> SoundKit ids (ns.AssetIds.soundKits, checked against this client).
local SOUND_KITS = {
  click = "U_CHAT_SCROLL_BUTTON",
  tab = "IG_CHARACTER_INFO_TAB",
  open = "IG_MAINMENU_OPEN",
  close = "IG_MAINMENU_CLOSE",
  coin = "LOOT_WINDOW_COIN_SOUND",
  reward = "IG_QUEST_LIST_COMPLETE",
  levelup = "UI_EPICLOOT_TOAST",
  error = "IG_BACKPACK_COIN_CANCEL",
}

-- Plays a shell sound. ns.Sound handles the key when it can resolve it; otherwise the SoundKit id is
-- played directly. Silent when the sound setting is off.
function W.Sound(key)
  local data = UI.Data
  if data and data.setting("sound") == false then return end
  local S = ns.Sound
  if S and S.Play and S.Resolve then
    local ok, kind = pcall(S.Resolve, key)
    if ok and kind then
      pcall(S.Play, key)
      return
    end
  end
  local kits = ns.AssetIds and ns.AssetIds.soundKits
  local id = kits and kits[SOUND_KITS[key] or ""]
  if id and PlaySound then pcall(PlaySound, id, "SFX") end
end

---------------------------------------------------------------------------------------------------
-- Animation
---------------------------------------------------------------------------------------------------

-- Duration multiplier from the animation-intensity setting (Theme.ANIM, which the Settings screen
-- describes): full 1, reduced 0.5. Minimal is 0 here: the shell's reveals simply appear.
function W.AnimSpeed()
  local data = UI.Data
  local mode = data and data.setting("anim") or "full"
  if mode == "minimal" then return 0 end
  return Theme.ANIM[mode] or 1
end

function W.EaseOut(p)
  local q = 1 - p
  return 1 - q * q
end

-- Overshoots a little, then settles: used for "pop" reveals.
function W.EaseBack(p)
  local q = p - 1
  return 1 + q * q * (2.7 * q + 1.7)
end

local function animUpdate(self, elapsed)
  local list = self.ppAnims
  local i = 1
  while list and i <= #list do
    local a = list[i]
    a.t = a.t + elapsed
    if a.t >= 0 then
      local p = a.dur > 0 and (a.t / a.dur) or 1
      if p >= 1 then
        table.remove(list, i)
        if a.step then a.step(1) end
        if a.done then a.done() end
      else
        if a.step then a.step(p) end
        i = i + 1
      end
    else
      i = i + 1
    end
  end
  if not list or #list == 0 then self:SetScript("OnUpdate", nil) end
end

-- Calls step(p) with p rising 0..1 over `dur` seconds (after `delay`), then done(). step(1) always runs.
-- The frame must not have an OnUpdate script of its own.
function W.Animate(frame, dur, step, done, delay)
  local speed = W.AnimSpeed()
  dur, delay = (dur or 0) * speed, (delay or 0) * speed
  if dur <= 0 and delay <= 0 then
    if step then step(1) end
    if done then done() end
    return
  end
  local list = frame.ppAnims
  if not list then
    list = {}
    frame.ppAnims = list
  end
  list[#list + 1] = { t = -delay, dur = dur, step = step, done = done }
  frame:SetScript("OnUpdate", animUpdate)
end

-- Drops every pending animation on the frame without running its callbacks.
function W.StopAnimations(frame)
  local list = frame.ppAnims
  if list then
    for i = #list, 1, -1 do list[i] = nil end
  end
  frame:SetScript("OnUpdate", nil)
end

-- A skippable presentation. Add(start, dur, fn) schedules fn(p) for p in 0..1; every item is guaranteed
-- exactly one final fn(1), in start order, whether the timeline plays out or Finish() skips it. So the end
-- state after a skip is the same as after watching.
function W.Timeline(owner)
  local tl = { items = {}, t = 0, playing = false }
  local driver = CreateFrame("Frame", nil, owner)
  driver:Hide()

  local function stop()
    tl.playing = false
    driver:SetScript("OnUpdate", nil)
    driver:Hide()
  end

  local function tick(_, elapsed)
    tl.t = tl.t + elapsed
    local pending = false
    local items = tl.items
    for i = 1, #items do
      local it = items[i]
      if not it.finished then
        if tl.t >= it.start then
          local p = it.dur > 0 and ((tl.t - it.start) / it.dur) or 1
          if p >= 1 then
            it.finished = true
            it.fn(1)
          else
            it.fn(p)
            pending = true
          end
        else
          pending = true
        end
      end
    end
    if not pending and tl.playing then
      stop()
      local cb = tl.onDone
      tl.onDone = nil
      if cb then cb() end
    end
  end

  function tl:Add(start, dur, fn)
    self.items[#self.items + 1] = { start = start, dur = dur or 0, fn = fn, seq = #self.items + 1 }
  end

  local function sortItems()
    table.sort(tl.items, function(x, y)
      if x.start ~= y.start then return x.start < y.start end
      return x.seq < y.seq
    end)
  end

  function tl:Play(onDone)
    sortItems()
    local speed = W.AnimSpeed()
    self.t, self.onDone = 0, onDone
    if speed <= 0 then
      self:Finish()
      return
    end
    for i = 1, #self.items do
      local it = self.items[i]
      it.start, it.dur = it.start * speed, it.dur * speed
    end
    self.playing = true
    driver:Show()
    driver:SetScript("OnUpdate", tick)
  end

  -- Jumps to the end state: every item that has not finished gets its final fn(1), in start order.
  -- Works whether or not Play was called, so it also serves as "show the end state at once".
  function tl:Finish()
    stop()
    sortItems()
    for i = 1, #self.items do
      local it = self.items[i]
      if not it.finished then
        it.finished = true
        it.fn(1)
      end
    end
    local cb = self.onDone
    self.onDone = nil
    if cb then cb() end
  end

  -- Abandons the timeline: nothing more runs.
  function tl:Stop()
    stop()
    self.items, self.onDone = {}, nil
  end

  function tl:IsPlaying()
    return self.playing
  end

  return tl
end

---------------------------------------------------------------------------------------------------
-- Text, lines, panels
---------------------------------------------------------------------------------------------------

-- font: a Theme.fonts key or a font object name. colorKey: a Theme.colors key or {r,g,b}.
function W.Text(parent, font, text, colorKey, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY", Theme.fonts[font] or font or Theme.fonts.highlight)
  Theme.FloorFont(fs)   -- the stock "Small" fonts are 10 px: body text is never below Theme.MIN_TEXT
  if colorKey then Theme.SetColor(fs, colorKey) end
  if text then fs:SetText(text) end
  return fs
end

-- A left-aligned, top-aligned text block that wraps inside w x h. Without h the block is as tall as its
-- text (use W.TextHeight to lay out what follows it).
function W.TextBlock(parent, font, w, h, colorKey)
  local fs = W.Text(parent, font, nil, colorKey)
  if h then fs:SetSize(w, h) else fs:SetWidth(w) end
  fs:SetJustifyH("LEFT")
  fs:SetJustifyV("TOP")
  if fs.SetWordWrap then fs:SetWordWrap(true) end
  return fs
end

-- Height of a wrapped font string's current text, for flow layouts. `maxLines` caps the answer; an empty
-- string is 0 high.
function W.TextHeight(fs, maxLines)
  local text = fs:GetText()
  if not text or text == "" then return 0 end
  -- Measure the text, not the box: drop the height a previous layout gave the string, so a longer text
  -- is counted in full. The caller sets the new height from the answer.
  fs:SetHeight(0)
  -- Whole lines of Theme.LINE, so a block is the same height in the client and in the emulator.
  local lines = fs.GetNumLines and fs:GetNumLines() or nil
  if not lines or lines < 1 then
    local h = fs.GetStringHeight and fs:GetStringHeight() or 0
    local _, size = fs:GetFont()
    lines = math.floor(h / ((size and size > 0) and size or Theme.MIN_TEXT) + 0.5)
  end
  lines = math.floor(lines + 0.5)
  if lines < 1 then lines = 1 end
  if maxLines and lines > maxLines then lines = maxLines end
  return lines * Theme.LINE
end

function W.Line(parent, colorKey, alpha, layer)
  local t = parent:CreateTexture(nil, layer or "ARTWORK")
  setTexColor(t, colorKey or "border", alpha)
  t:SetHeight(1)
  return t
end

-- A gold section header with a fading rule under it. Returns the font string and the rule.
function W.Header(parent, text, width)
  local fs = W.Text(parent, "normal", text, "gold")
  fs:SetJustifyH("LEFT")
  local rule = W.Line(parent, "goldDim", 0.7)
  rule:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -3)
  rule:SetWidth(width or 200)
  return fs, rule
end

-- kind: "leather" (warm textured card), "dark" (plain dark panel), "inset" (recessed well).
function W.Panel(parent, kind, name)
  local f = CreateFrame("Frame", name, parent, "BackdropTemplate")
  kind = kind or "leather"
  local fill = f:CreateTexture(nil, "BACKGROUND")
  fill:SetPoint("TOPLEFT", 3, -3)
  fill:SetPoint("BOTTOMRIGHT", -3, 3)
  f.fill = fill
  if kind == "leather" then
    fill:SetTexture(Theme.Tex("parchment"))
    Theme.SetColor(fill, "leather")
    Theme.ApplyBackdrop(f, "frame", nil, Theme.colors.border)
  elseif kind == "inset" then
    setTexColor(fill, "inset")
    Theme.ApplyBackdrop(f, "thin", nil, Theme.colors.borderDim)
  else
    setTexColor(fill, "panel")
    Theme.ApplyBackdrop(f, "frame", nil, Theme.colors.border)
  end
  return f
end

-- Tints a leather panel (for example darker when a dungeon is locked).
function W.TintPanel(panel, colorKey)
  if panel and panel.fill then Theme.SetColor(panel.fill, colorKey) end
end

---------------------------------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------------------------------

W.Tooltip = {}

-- Room a tooltip needs beside the window before it is put on the other side (tooltip units). #117: a creature
-- tooltip's double lines (the leader skill and its note) make it up to about 311 wide.
local TIP_ROOM = 320

local function insideWindow(owner)
  local win = UI.frame
  local f = owner
  for _ = 1, 12 do
    if not f then return false end
    if f == win then return true end
    f = f.GetParent and f:GetParent() or nil
  end
  return false
end

-- Where the last docked tooltip was put (keepOnScreen moves it up when it is tall).
local lastDock = nil

-- Places the tooltip outside the window, level with the widget it describes, so it never covers the
-- widget, its neighbours or the text the player is reading. Right of the window when the screen has
-- room there, otherwise left. Returns false when it cannot (the caller falls back to a stock anchor).
local function dockTooltip(tip, owner)
  local win = UI.frame
  if not (win and win:IsShown() and insideWindow(owner)) then return false end
  local ts, os, ws = tip:GetEffectiveScale(), owner:GetEffectiveScale(), win:GetEffectiveScale()
  local top, left, right = owner:GetTop(), win:GetLeft(), win:GetRight()
  if not (ts and ts > 0 and os and ws and top and left and right) then return false end
  local screenW = (UIParent:GetWidth() or 0) * (UIParent:GetEffectiveScale() or 1) / ts
  local y = top * os / ts
  tip:SetOwner(owner, "ANCHOR_NONE")
  tip:ClearAllPoints()
  local point, x = "TOPRIGHT", left * ws / ts - 2
  if right * ws / ts + TIP_ROOM <= screenW or left * ws / ts < TIP_ROOM then
    point, x = "TOPLEFT", right * ws / ts + 2
  end
  tip:SetPoint(point, UIParent, "BOTTOMLEFT", x, y)
  lastDock = { point = point, x = x, y = y }
  return true
end

-- A docked tooltip that would run past the bottom of the screen moves up until it ends inside it (its top
-- stays on screen too). Runs after Show, when the tooltip knows its height.
local TIP_MARGIN = 4
local function keepOnScreen(tip)
  local dock = lastDock
  if not dock then return end
  local h, ts = tip:GetHeight(), tip:GetEffectiveScale()
  if not (h and h > 0 and ts and ts > 0) then return end
  local screenH = (UIParent:GetHeight() or 0) * (UIParent:GetEffectiveScale() or 1) / ts
  local y = dock.y
  if y - h < TIP_MARGIN then y = h + TIP_MARGIN end
  if screenH > 0 and y > screenH - TIP_MARGIN then y = screenH - TIP_MARGIN end
  if y ~= dock.y then
    tip:ClearAllPoints()
    tip:SetPoint(dock.point, UIParent, "BOTTOMLEFT", dock.x, y)
  end
end

-- body: nil, a string, or a list whose items are strings, { text, colorKey }, or { text, colorKey, right = text,
-- rightColor = colorKey }: a double line, the right text right-aligned on the same line (it does not wrap).
-- anchor: a stock "ANCHOR_*" name to use exactly that; nil docks the tooltip beside the window.
function W.Tooltip.Show(owner, title, body, anchor)
  local tip = GameTooltip
  if not tip or not owner then return end
  lastDock = nil   -- kept here, not on GameTooltip: the stock frame gets no addon fields
  if anchor or not dockTooltip(tip, owner) then
    tip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
  end
  local g = Theme.colors.gold
  tip:SetText(title or "", g[1], g[2], g[3], 1, true)
  if type(body) == "string" then
    body = { body }
  end
  if type(body) == "table" then
    for i = 1, #body do
      local line = body[i]
      local text, c, right = line, Theme.colors.text, nil
      if type(line) == "table" then
        text, c, right = line[1], color(line[2] or "text"), line.right
      end
      if right and right ~= "" then
        local rc = color(line.rightColor or "dim")
        tip:AddDoubleLine(text or "", right, c[1], c[2], c[3], rc[1], rc[2], rc[3])
      elseif text and text ~= "" then
        tip:AddLine(text, c[1], c[2], c[3], true)
      end
    end
  end
  tip:Show()
  keepOnScreen(tip)
end

function W.Tooltip.Hide()
  if GameTooltip then GameTooltip:Hide() end
end

-- Gives a plain frame a tooltip. `title` may be a function returning title, body (evaluated on hover).
function W.Tooltip.Attach(frame, title, body, anchor)
  frame.ppTipTitle, frame.ppTipBody, frame.ppTipAnchor = title, body, anchor
  if frame.ppTipHooked then return end
  frame.ppTipHooked = true
  frame:EnableMouse(true)
  frame:SetScript("OnEnter", function(self)
    local t, b = self.ppTipTitle, self.ppTipBody
    if type(t) == "function" then t, b = t(self) end
    if t then W.Tooltip.Show(self, t, b, self.ppTipAnchor) end
  end)
  frame:SetScript("OnLeave", W.Tooltip.Hide)
end

---------------------------------------------------------------------------------------------------
-- Button
---------------------------------------------------------------------------------------------------

local BUTTON_STYLES = {
  default = { bg = { 0.21, 0.14, 0.08 }, hover = { 0.32, 0.22, 0.12 }, border = "border", text = "gold" },
  primary = { bg = { 0.44, 0.09, 0.06 }, hover = { 0.60, 0.15, 0.08 }, border = "borderBright", text = "goldBright" },
  danger = { bg = { 0.17, 0.07, 0.06 }, hover = { 0.34, 0.09, 0.07 }, border = { 0.60, 0.25, 0.20, 1 }, text = { 1.00, 0.48, 0.42 } },
  quiet = { bg = { 0.10, 0.08, 0.06 }, hover = { 0.21, 0.16, 0.10 }, border = "borderDim", text = "text" },
}
local BUTTON_SELECTED = { bg = { 0.50, 0.34, 0.10 }, border = "borderBright", text = "white" }
local BUTTON_DISABLED = { bg = { 0.12, 0.11, 0.10 }, border = { 0.26, 0.24, 0.21, 1 }, text = { 0.46, 0.43, 0.39 } }

local function buttonPaint(b)
  local style = BUTTON_STYLES[b.ppStyle] or BUTTON_STYLES.default
  local look = style
  if b.ppDisabled then look = BUTTON_DISABLED elseif b.ppSelected then look = BUTTON_SELECTED end
  local bg = look.bg
  if b.ppHover and not b.ppDisabled and not b.ppSelected then bg = style.hover end
  local dim = (b.ppDown and not b.ppDisabled) and 0.78 or 1
  b.bg:SetColorTexture(bg[1] * dim, bg[2] * dim, bg[3] * dim, 1)
  local bc = color(look.border)
  b:SetBackdropBorderColor(bc[1], bc[2], bc[3], bc[4] or 1)
  Theme.SetColor(b.label, look.text)
  if b.icon then
    if b.icon.SetDesaturated then b.icon:SetDesaturated(b.ppDisabled and true or false) end
    b.icon:SetAlpha(b.ppDisabled and 0.5 or 1)
  end
  b.sheen:SetAlpha((b.ppHover and not b.ppDisabled) and 0.14 or 0.07)
  local off = (b.ppDown and not b.ppDisabled) and 1 or 0
  b.label:ClearAllPoints()
  if b.icon then
    b.label:SetPoint("CENTER", b, "CENTER", b.ppIconSize / 2 + 2 + off, -off)
  else
    b.label:SetPoint("CENTER", b, "CENTER", off, -off)
  end
end

local function buttonTooltip(b)
  local title, body = b.ppTipTitle, b.ppTipBody
  if type(title) == "function" then title, body = title(b) end
  if b.ppDisabled and b.ppReason then
    local lines = {}
    if type(body) == "string" then lines[1] = body
    elseif type(body) == "table" then for i = 1, #body do lines[i] = body[i] end end
    lines[#lines + 1] = { b.ppReason, "bad" }
    body = lines
    title = title or b.label:GetText()
  end
  if title then W.Tooltip.Show(b, title, body, b.ppTipAnchor) end
end

local ButtonMethods = {}

function ButtonMethods:SetLabel(text)
  self.label:SetText(text or "")
end

-- Enables or disables the button. A disabled button still shows its tooltip, with `reason` added in red.
function ButtonMethods:SetOn(enabled, reason)
  self.ppDisabled = not enabled
  self.ppReason = (not enabled) and reason or nil
  buttonPaint(self)
end

function ButtonMethods:IsOn()
  return not self.ppDisabled
end

function ButtonMethods:SetSelected(selected)
  self.ppSelected = selected and true or false
  buttonPaint(self)
end

function ButtonMethods:SetStyle(style)
  self.ppStyle = style
  buttonPaint(self)
end

function ButtonMethods:SetTip(title, body, anchor)
  self.ppTipTitle, self.ppTipBody, self.ppTipAnchor = title, body, anchor
end

-- opts: text, width, height, style ("default"|"primary"|"danger"|"quiet"), font, icon, onClick(button),
--       onBlocked(button, reason) (a click while disabled, so a screen can say why inline),
--       tooltip, tooltipBody, sound (a W.Sound key; false for silent).
function W.Button(parent, opts)
  opts = opts or {}
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(opts.width or 120, opts.height or 28)
  Theme.ApplyBackdrop(b, "frame")

  -- Both face textures are on BACKGROUND: the backdrop's border pieces are on BORDER and draw over them.
  b.bg = b:CreateTexture(nil, "BACKGROUND", nil, 0)
  b.bg:SetPoint("TOPLEFT", 3, -3)
  b.bg:SetPoint("BOTTOMRIGHT", -3, 3)

  -- A faint light band over the top half gives the face a bevel.
  b.sheen = b:CreateTexture(nil, "BACKGROUND", nil, 1)
  b.sheen:SetPoint("TOPLEFT", 3, -3)
  b.sheen:SetPoint("BOTTOMRIGHT", b, "RIGHT", -3, 0)
  b.sheen:SetColorTexture(1, 1, 1, 1)

  b.label = W.Text(b, opts.font or "normal", opts.text or "")
  if opts.icon then
    local size = (opts.height or 28) - 10
    b.ppIconSize = size
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(size, size)
    b.icon:SetTexture(opts.icon)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.icon:SetPoint("RIGHT", b.label, "LEFT", -4, 0)
  end

  b.ppStyle = opts.style or "default"
  b.ppTipTitle, b.ppTipBody = opts.tooltip, opts.tooltipBody
  b.ppSound = opts.sound
  b.onClick = opts.onClick
  b.onBlocked = opts.onBlocked
  for k, v in pairs(ButtonMethods) do b[k] = v end

  b:SetScript("OnEnter", function(self)
    self.ppHover = true
    buttonPaint(self)
    buttonTooltip(self)
  end)
  b:SetScript("OnLeave", function(self)
    self.ppHover, self.ppDown = false, false
    buttonPaint(self)
    W.Tooltip.Hide()
  end)
  b:SetScript("OnMouseDown", function(self)
    self.ppDown = true
    buttonPaint(self)
  end)
  b:SetScript("OnMouseUp", function(self)
    self.ppDown = false
    buttonPaint(self)
  end)
  b:SetScript("OnHide", function(self)
    self.ppHover, self.ppDown = false, false
  end)
  b:SetScript("OnClick", function(self)
    if self.ppDisabled then
      W.Sound("error")
      if self.onBlocked then W.Safe(self.onBlocked, self, self.ppReason) end
      return
    end
    if self.ppSound ~= false then W.Sound(self.ppSound or "click") end
    if self.onClick then W.Safe(self.onClick, self) end
  end)

  buttonPaint(b)
  return b
end

---------------------------------------------------------------------------------------------------
-- Checkbox and segmented choice
---------------------------------------------------------------------------------------------------

-- opts: label, width, get() -> bool, set(bool), tooltip, tooltipBody
function W.Checkbox(parent, opts)
  local c = CreateFrame("Button", nil, parent)
  c:SetSize(opts.width or 240, 24)

  local box = W.Panel(c, "inset")
  box:SetSize(20, 20)
  box:SetPoint("LEFT", 0, 0)
  c.box = box

  c.mark = box:CreateTexture(nil, "ARTWORK")
  c.mark:SetPoint("TOPLEFT", 5, -5)
  c.mark:SetPoint("BOTTOMRIGHT", -5, 5)
  setTexColor(c.mark, "gold")

  c.label = W.Text(c, "highlight", opts.label or "", "text")
  c.label:SetPoint("LEFT", box, "RIGHT", G, 0)
  c.label:SetJustifyH("LEFT")

  c.hover = c:CreateTexture(nil, "HIGHLIGHT")
  c.hover:SetAllPoints()
  c.hover:SetColorTexture(1, 1, 1, 0.05)

  function c:Refresh()
    local on = opts.get and opts.get() and true or false
    self.mark:SetShown(on)
    local off = self.ppDisabled
    Theme.SetColor(self.label, off and "dim" or "text")
    self.mark:SetAlpha(off and 0.4 or 1)
  end

  function c:SetOn(enabled, reason)
    self.ppDisabled = not enabled
    self.ppReason = (not enabled) and reason or nil
    self:Refresh()
  end

  c:SetScript("OnClick", function(self)
    if self.ppDisabled then
      W.Sound("error")
      return
    end
    W.Sound("click")
    if opts.set then W.Safe(opts.set, not (opts.get and opts.get())) end
    self:Refresh()
  end)
  c:SetScript("OnEnter", function(self)
    if not opts.tooltip then return end
    local body = opts.tooltipBody
    if self.ppDisabled and self.ppReason then body = { body or "", { self.ppReason, "bad" } } end
    W.Tooltip.Show(self, opts.tooltip, body)
  end)
  c:SetScript("OnLeave", W.Tooltip.Hide)

  c:Refresh()
  return c
end

-- A row of mutually exclusive buttons.
-- opts: options = { { key=, label=, tooltip= }, ... }, width (total), height, get() -> key, set(key)
function W.Choice(parent, opts)
  local n = #opts.options
  local gap = 4
  local total = opts.width or 300
  local bw = floor((total - gap * (n - 1)) / n)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(total, opts.height or 26)
  f.buttons = {}

  function f:Refresh()
    local cur = opts.get and opts.get()
    for i = 1, n do
      self.buttons[i]:SetSelected(opts.options[i].key == cur)
    end
  end

  for i = 1, n do
    local o = opts.options[i]
    local b = W.Button(f, {
      text = o.label, width = bw, height = opts.height or 26, style = "quiet", font = "small",
      tooltip = o.label, tooltipBody = o.tooltip, sound = "tab",
      onClick = function()
        if opts.set then opts.set(o.key) end
        f:Refresh()
      end,
    })
    b:SetPoint("LEFT", f, "LEFT", (i - 1) * (bw + gap), 0)
    f.buttons[i] = b
  end

  f:Refresh()
  return f
end

---------------------------------------------------------------------------------------------------
-- Progress bar
---------------------------------------------------------------------------------------------------

-- A recessed bar whose fill glides to new values. bar:SetValue(fraction, animate), :SetColor(key),
-- :SetText(text), :Resize(width, height).
function W.ProgressBar(parent, width, height, colorKey)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetSize(width, height)
  bar.ppWidth = width - 2
  bar.value = 0

  local bg = bar:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  setTexColor(bg, "inset", 1)

  local edge = bar:CreateTexture(nil, "BORDER")
  edge:SetPoint("TOPLEFT", 0, 0)
  edge:SetPoint("TOPRIGHT", 0, 0)
  edge:SetHeight(1)
  edge:SetColorTexture(0, 0, 0, 0.8)

  bar.fill = bar:CreateTexture(nil, "ARTWORK")
  bar.fill:SetTexture(Theme.Tex("statusBar"))
  bar.fill:SetPoint("TOPLEFT", 1, -1)
  bar.fill:SetPoint("BOTTOMLEFT", 1, 1)
  bar.fill:Hide()

  bar.text = W.Text(bar, "small", nil, "white")
  bar.text:SetPoint("CENTER", 0, 0)

  local function draw(v)
    bar.shown = v
    if v <= 0.001 then
      bar.fill:Hide()
    else
      bar.fill:Show()
      bar.fill:SetWidth(max(1, bar.ppWidth * v))
      bar.fill:SetTexCoord(0, v, 0, 1)
    end
  end

  function bar:SetColor(key)
    Theme.SetColor(self.fill, key)
  end

  function bar:SetText(text)
    self.text:SetText(text or "")
  end

  function bar:Resize(w, h)
    self:SetSize(w, h)
    self.ppWidth = w - 2
    draw(self.shown or 0)
  end

  -- Draws a fraction immediately without changing the target (used by scripted presentations).
  function bar:Draw(fraction)
    W.StopAnimations(self)
    draw(max(0, min(1, fraction or 0)))
  end

  function bar:SetValue(fraction, animate)
    fraction = max(0, min(1, fraction or 0))
    self.value = fraction
    W.StopAnimations(self)
    if animate and self:IsVisible() then
      local from = self.shown or 0
      W.Animate(self, 0.35, function(p)
        draw(from + (fraction - from) * W.EaseOut(p))
      end)
    else
      draw(fraction)
    end
  end

  bar:SetColor(colorKey or "hp")
  draw(0)
  return bar
end

---------------------------------------------------------------------------------------------------
-- Gold display
---------------------------------------------------------------------------------------------------

-- A coin icon and an amount. g:SetAmount(n).
function W.Gold(parent, font)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(90, 18)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(16, 16)
  f.icon:SetPoint("RIGHT", 0, 0)
  f.icon:SetTexture(Theme.Icon("gold"))
  f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  f.text = W.Text(f, font or "highlight", "0", "gold")
  f.text:SetPoint("RIGHT", f.icon, "LEFT", -4, 0)
  function f:SetAmount(n)
    self.text:SetText(ns.Util.fmtThousands(n or 0))
  end
  return f
end

---------------------------------------------------------------------------------------------------
-- Scroll list
---------------------------------------------------------------------------------------------------

-- A pooled list or grid scrolled a row at a time with the mouse wheel or by clicking the track.
-- opts: width, height, rowHeight, columns (1), colWidth, gap (row gap), colGap,
--       create(parent) -> cell frame, update(cell, item, index),
--       trackWidth (6), onRefresh(list) (after every repaint, the first one included)
-- list:SetItems(items) · list:Refresh() · list:ScrollTo(row) · list:EnsureVisible(index) · list:Hidden()
function W.ScrollList(parent, opts)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(opts.width, opts.height)
  local cols = opts.columns or 1
  local gap = opts.gap or 0
  local colGap = opts.colGap or 0
  local rowH = opts.rowHeight
  local visible = max(1, floor((opts.height + gap) / (rowH + gap)))
  local trackW = opts.trackWidth or 6
  local colW = opts.colWidth or floor((opts.width - trackW - 4 - colGap * (cols - 1)) / cols)

  f.items, f.offset, f.cells, f.visible = {}, 0, {}, visible
  for r = 1, visible do
    for col = 1, cols do
      local cell = opts.create(f)
      cell:SetPoint("TOPLEFT", f, "TOPLEFT", (col - 1) * (colW + colGap), -(r - 1) * (rowH + gap))
      cell:Hide()
      f.cells[#f.cells + 1] = cell
    end
  end

  local track = CreateFrame("Button", nil, f)
  track:SetPoint("TOPRIGHT", 0, 0)
  track:SetPoint("BOTTOMRIGHT", 0, 0)
  track:SetWidth(trackW + 4)
  local rail = track:CreateTexture(nil, "BACKGROUND")
  rail:SetPoint("TOPRIGHT", 0, 0)
  rail:SetPoint("BOTTOMRIGHT", 0, 0)
  rail:SetWidth(trackW)
  setTexColor(rail, "inset", 0.9)
  local thumb = track:CreateTexture(nil, "ARTWORK")
  thumb:SetWidth(trackW)
  setTexColor(thumb, "goldDim", 0.9)
  f.track, f.thumb = track, thumb

  local function rowCount()
    return math.ceil(#f.items / cols)
  end

  local function maxOffset()
    return max(0, rowCount() - visible)
  end

  function f:Refresh()
    local top = maxOffset()
    if self.offset > top then self.offset = top end
    if self.offset < 0 then self.offset = 0 end
    for i = 1, #self.cells do
      local index = self.offset * cols + i
      local cell = self.cells[i]
      local item = self.items[index]
      if item ~= nil then
        cell:Show()
        opts.update(cell, item, index)
      else
        cell:Hide()
      end
    end
    local rows = rowCount()
    if rows > visible then
      track:Show()
      local h = opts.height
      local th = max(16, h * visible / rows)
      thumb:SetHeight(th)
      thumb:ClearAllPoints()
      thumb:SetPoint("TOPRIGHT", track, "TOPRIGHT", 0, -(h - th) * (self.offset / top))
    else
      track:Hide()
    end
    if opts.onRefresh then opts.onRefresh(self) end
  end

  -- Rows hidden above and below the visible ones.
  function f:Hidden()
    return self.offset, max(0, rowCount() - visible - self.offset)
  end

  function f:SetItems(items)
    self.items = items or {}
    self:Refresh()
  end

  function f:ScrollBy(rows)
    local before = self.offset
    self.offset = max(0, min(maxOffset(), self.offset + rows))
    if self.offset ~= before then self:Refresh() end
  end

  function f:ScrollTo(row)
    self.offset = max(0, min(maxOffset(), row or 0))
    self:Refresh()
  end

  -- Scrolls just far enough to bring item `index` on screen (not at all when it already is).
  function f:EnsureVisible(index)
    local row = math.ceil(index / cols) - 1
    if row < self.offset then
      self:ScrollTo(row)
    elseif row > self.offset + visible - 1 then
      self:ScrollTo(row - visible + 1)
    end
  end

  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(self, delta)
    self:ScrollBy(delta > 0 and -1 or 1)
  end)

  -- Clicking the track pages towards the click.
  track:SetScript("OnClick", function(self)
    local _, cy = GetCursorPosition()
    local scale = self:GetEffectiveScale()
    local _, ty = thumb:GetCenter()
    if not cy or not ty or not scale or scale <= 0 then return end
    f:ScrollBy((cy / scale > ty) and -visible or visible)
  end)
  track:SetScript("OnEnter", function(self)
    W.Tooltip.Show(self, "Scroll", "Use the mouse wheel, or click above or below the bar to page.")
  end)
  track:SetScript("OnLeave", W.Tooltip.Hide)

  f:Refresh()
  return f
end

---------------------------------------------------------------------------------------------------
-- Confirmation dialog (inside the window; no StaticPopup, so no taint)
---------------------------------------------------------------------------------------------------

local confirm

local function buildConfirm(host)
  local shade = CreateFrame("Button", nil, host)
  shade:SetAllPoints(host)
  shade:SetFrameLevel(host:GetFrameLevel() + 40)
  local dim = shade:CreateTexture(nil, "BACKGROUND")
  dim:SetAllPoints()
  setTexColor(dim, "shade")

  local box = W.Panel(shade, "leather")
  box:SetSize(320, 168)
  box:SetPoint("CENTER", 0, 30)
  box:EnableMouse(true)
  W.TintPanel(box, "leatherDark")

  shade.title = W.Text(box, "header", nil, "gold")
  shade.title:SetPoint("TOP", 0, -G * 2)
  shade.text = W.TextBlock(box, "highlight", 320 - G * 4, 64, "text")
  shade.text:SetPoint("TOP", shade.title, "BOTTOM", 0, -G)
  shade.text:SetJustifyH("CENTER")

  shade.accept = W.Button(box, { width = 132, height = 30, style = "primary" })
  shade.accept:SetPoint("BOTTOMRIGHT", box, "BOTTOM", -G / 2, G * 2)
  shade.cancel = W.Button(box, { width = 132, height = 30 })
  shade.cancel:SetPoint("BOTTOMLEFT", box, "BOTTOM", G / 2, G * 2)

  shade.accept.onClick = function()
    local cb = shade.onAccept
    W.HideConfirm()
    if cb then cb() end
  end
  shade.cancel.onClick = function()
    local cb = shade.onCancel
    W.HideConfirm()
    if cb then cb() end
  end
  -- A click on the dimmed area cancels, and so does Esc (MainFrame's overlay stack, 1.0).
  shade:SetScript("OnClick", function() shade.cancel.onClick() end)
  shade:Hide()
  if UI.PushOverlay then UI.PushOverlay(function() shade.cancel.onClick() end, shade) end
  return shade
end

-- opts: title, text, acceptText, cancelText, danger (bool), onAccept(), onCancel()
function W.Confirm(opts)
  -- Covers the content area and the nav, but not the title bar: the window can still be moved or closed.
  local host = (UI.frame and UI.frame.content) or UIParent
  if not confirm then confirm = buildConfirm(host) end
  W.Tooltip.Hide()
  confirm.title:SetText(opts.title or "Are you sure?")
  confirm.text:SetText(opts.text or "")
  confirm.accept:SetLabel(opts.acceptText or "Yes")
  confirm.accept:SetStyle(opts.danger and "danger" or "primary")
  confirm.cancel:SetLabel(opts.cancelText or "Cancel")
  confirm.onAccept, confirm.onCancel = opts.onAccept, opts.onCancel
  confirm:Show()
  return confirm
end

function W.HideConfirm()
  if confirm then
    confirm.onAccept, confirm.onCancel = nil, nil
    confirm:Hide()
  end
end

function W.ConfirmShown()
  return confirm ~= nil and confirm:IsShown()
end

---------------------------------------------------------------------------------------------------
-- Inline message line (validation feedback)
---------------------------------------------------------------------------------------------------

-- msg:Say(text, colorKey) shows a line that fades after a few seconds; msg:Clear(); msg:IsSaying().
-- msg.onChange(saying) is called when a line appears and when it has gone (a screen that lends the line
-- another widget's place uses it to hide that widget meanwhile). msg.autoClear = true makes the line go
-- away by itself even with animations off (when it would otherwise stay until the screen is left).
function W.Message(parent, width)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(width, 16)
  f.text = W.Text(f, "small", nil, "bad")
  f.text:SetPoint("CENTER", 0, 0)
  f.text:SetWidth(width)

  local function changed(saying)
    if f.saying == saying then return end
    f.saying = saying
    if f.onChange then W.Safe(f.onChange, saying) end
  end

  function f:IsSaying()
    return self.saying == true
  end

  function f:Say(text, colorKey)
    W.StopAnimations(self)
    self.text:SetText(text or "")
    Theme.SetColor(self.text, colorKey or "bad")
    self:SetAlpha(1)
    changed(text ~= nil and text ~= "")
    if text and text ~= "" then
      -- Unscaled by the animation setting: this is reading time, not decoration.
      local speed = W.AnimSpeed()
      local hold = speed > 0 and (4 / speed) or 0
      if hold > 0 then
        W.Animate(self, 0.6, function(p) self:SetAlpha(1 - p) end, function()
          self.text:SetText("")
          self:SetAlpha(1)
          changed(false)
        end, hold)
      elseif self.autoClear then
        -- Animations are off, so nothing fades. A line that sits in another widget's place still has to
        -- give it back: a plain timer (W.StopAnimations, which Say and Clear call, removes it).
        local left = 4
        self:SetScript("OnUpdate", function(frame, elapsed)
          left = left - (elapsed or 0)
          if left <= 0 then frame:Clear() end
        end)
      end
    end
  end

  function f:Clear()
    W.StopAnimations(self)
    self.text:SetText("")
    self:SetAlpha(1)
    changed(false)
  end

  return f
end

---------------------------------------------------------------------------------------------------
-- Callout (a one-time hint with a button to dismiss it)
---------------------------------------------------------------------------------------------------

-- A bright-bordered strip: an icon, one or two lines of text and a small button.
-- opts: width, height (32), icon, text, button ("Got it"), onDismiss(callout), tooltip, tooltipBody
-- callout:SetText(text)
function W.Callout(parent, opts)
  opts = opts or {}
  local width, height = opts.width or 384, opts.height or 32
  local c = W.Panel(parent, "dark")
  c:SetSize(width, height)
  local edge = Theme.colors.borderBright
  c:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
  c.fill:SetColorTexture(0.20, 0.14, 0.04, 0.96)
  c:EnableMouse(true)   -- the hint never lets a click through to what it covers

  local bw = 58
  c.icon = c:CreateTexture(nil, "ARTWORK")
  c.icon:SetSize(height - 12, height - 12)
  c.icon:SetPoint("LEFT", 7, 0)
  c.icon:SetTexture(opts.icon or Theme.Icon("helper"))
  c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  c.text = W.Text(c, "small", opts.text, "goldBright")
  c.text:SetPoint("LEFT", c.icon, "RIGHT", 6, 0)
  c.text:SetWidth(width - (height - 12) - bw - 28)
  c.text:SetJustifyH("LEFT")
  if c.text.SetWordWrap then c.text:SetWordWrap(true) end

  c.dismiss = W.Button(c, {
    text = opts.button or "Got it", width = bw, height = height - 10, font = "small",
    tooltip = opts.tooltip, tooltipBody = opts.tooltipBody,
    onClick = function()
      if opts.onDismiss then opts.onDismiss(c) end
    end,
  })
  c.dismiss:SetPoint("RIGHT", -5, 0)

  function c:SetText(text)
    self.text:SetText(text or "")
  end

  return c
end

K.setTexColor = setTexColor
