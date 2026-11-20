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

-- Room a tooltip needs beside the window before it is put on the other side (tooltip units).
local TIP_ROOM = 260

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
  if right * ws / ts + TIP_ROOM <= screenW or left * ws / ts < TIP_ROOM then
    tip:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", right * ws / ts + 2, y)
  else
    tip:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", left * ws / ts - 2, y)
  end
  return true
end

-- body: nil, a string, or a list whose items are strings or { text, colorKey }.
-- anchor: a stock "ANCHOR_*" name to use exactly that; nil docks the tooltip beside the window.
function W.Tooltip.Show(owner, title, body, anchor)
  local tip = GameTooltip
  if not tip or not owner then return end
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
      local text, c = line, Theme.colors.text
      if type(line) == "table" then
        text, c = line[1], color(line[2] or "text")
      end
      if text and text ~= "" then tip:AddLine(text, c[1], c[2], c[3], true) end
    end
  end
  tip:Show()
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
-- Creature portrait and card
---------------------------------------------------------------------------------------------------

-- A framed portrait: a 3D model through ns.Models when that module is available, otherwise the creature's
-- icon. portrait:SetCreature(key or nil).
function W.Portrait(parent, width, height)
  local p = W.Panel(parent, "inset")
  p:SetSize(width, height)

  local side = min(width, height) - 8
  p.icon = p:CreateTexture(nil, "ARTWORK")
  p.icon:SetSize(side, side)
  p.icon:SetPoint("CENTER", 0, 0)
  p.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  function p:SetCreature(key)
    local data = UI.Data
    self.key = key
    if not key then
      self.icon:Hide()
      if self.model then self.model:Hide() end
      local dimC = Theme.colors.borderDim
      self:SetBackdropBorderColor(dimC[1], dimC[2], dimC[3], 1)
      return
    end
    local def = data.def(key)
    local c = Theme.AttrColor(def and def.attr)
    self:SetBackdropBorderColor(c[1], c[2], c[3], 1)
    self.icon:SetTexture(data.icon(key))
    self.icon:Show()

    -- ns.Models draws the 3D model and has its own round-portrait fallback (no display id, a model that
    -- fails to load, minimal animation), so when it accepts the creature the square icon steps aside.
    -- If the module is missing or refuses, the icon stays.
    local Models = ns.Models
    if Models and Models.Create and def then
      if not self.model and not self.modelFailed then
        local ok, model = pcall(Models.Create, self, width - 6, height - 6)
        if ok and type(model) == "table" and model.SetCreature then
          self.model = model
          local mf = model.frame or model
          if mf.ClearAllPoints and mf.SetPoint then
            mf:ClearAllPoints()
            mf:SetPoint("CENTER", self, "CENTER", 0, 0)
          end
        else
          self.modelFailed = true
        end
      end
      if self.model then
        local ok = pcall(self.model.SetCreature, self.model, def.asset or key, data.icon(key))
        if ok then
          if self.model.Show then self.model:Show() end
          self.icon:Hide()
        elseif self.model.Hide then
          self.model:Hide()
        end
      end
    elseif self.model and self.model.Hide then
      self.model:Hide()
    end
  end

  return p
end

local function cardTooltip(card)
  local info = card.info
  if not info then
    if card.emptyTip then W.Tooltip.Show(card, card.emptyTip, card.emptyTipBody) end
    return
  end
  local title, body = UI.Data.creatureTooltip(info)
  if card.extraTip then
    body[#body + 1] = " "
    body[#body + 1] = { card.extraTip, "good" }
  end
  W.Tooltip.Show(card, title, body)
end

-- A square creature tile. The border is the attribute colour (top/left = main, bottom/right = sub), with the
-- level, rarity stars, skill pips and an optional family label below.
--   card:SetCreature(info | nil)   info = { key=, level=, skill=, uid= } (a collection entry works as is)
--   card:SetSelected(bool) · card:SetBadge(text | nil) · card:SetCaption(text, colorKey) · card:SetDim(bool)
-- opts: label (reserve a caption line under the tile), compact (no level strip or skill pips: for small
--       tiles next to text that already says the level), onClick(card)
function W.CreatureCard(parent, size, opts)
  opts = opts or {}
  local compact = opts.compact and true or false
  local labelH = opts.label and 14 or 0
  local c = CreateFrame("Button", nil, parent)
  c:SetSize(size, size + labelH)
  c.size = size

  local art = CreateFrame("Frame", nil, c)
  art:SetSize(size, size)
  art:SetPoint("TOP", 0, 0)
  c.art = art

  c.glow = art:CreateTexture(nil, "BACKGROUND")
  c.glow:SetTexture(Theme.Tex("actionGlow"))
  c.glow:SetBlendMode("ADD")
  c.glow:SetSize(size * 1.75, size * 1.75)
  c.glow:SetPoint("CENTER", 0, 0)
  Theme.SetColor(c.glow, "goldBright")
  c.glow:Hide()

  c.bg = art:CreateTexture(nil, "BACKGROUND")
  c.bg:SetAllPoints()
  setTexColor(c.bg, "inset", 1)

  c.icon = art:CreateTexture(nil, "BORDER")
  c.icon:SetPoint("TOPLEFT", 3, -3)
  c.icon:SetPoint("BOTTOMRIGHT", -3, 3)
  c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  -- Attribute border: four 2px edges.
  local function edge(p1, p2, w, h)
    local t = art:CreateTexture(nil, "ARTWORK")
    t:SetPoint(p1, art, p1, 0, 0)
    t:SetPoint(p2, art, p2, 0, 0)
    if w then t:SetWidth(w) end
    if h then t:SetHeight(h) end
    return t
  end
  c.edgeTop = edge("TOPLEFT", "TOPRIGHT", nil, 2)
  c.edgeLeft = edge("TOPLEFT", "BOTTOMLEFT", 2, nil)
  c.edgeBottom = edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
  c.edgeRight = edge("TOPRIGHT", "BOTTOMRIGHT", 2, nil)

  -- Selection: a bright outline just outside the attribute border (the glow alone is too soft to rely on).
  c.outline = {}
  local function outlineEdge(p1, x1, y1, p2, x2, y2, w, h)
    local t = art:CreateTexture(nil, "OVERLAY")
    t:SetPoint(p1, art, p1, x1, y1)
    t:SetPoint(p2, art, p2, x2, y2)
    if w then t:SetWidth(w) end
    if h then t:SetHeight(h) end
    t:SetColorTexture(1, 0.92, 0.45, 1)
    t:Hide()
    c.outline[#c.outline + 1] = t
  end
  outlineEdge("TOPLEFT", -3, 3, "TOPRIGHT", 3, 3, nil, 2)
  outlineEdge("BOTTOMLEFT", -3, -3, "BOTTOMRIGHT", 3, -3, nil, 2)
  outlineEdge("TOPLEFT", -3, 3, "BOTTOMLEFT", -3, -3, 2, nil)
  outlineEdge("TOPRIGHT", 3, 3, "BOTTOMRIGHT", 3, -3, 2, nil)

  c.strip = art:CreateTexture(nil, "ARTWORK")
  c.strip:SetPoint("BOTTOMLEFT", 2, 2)
  c.strip:SetPoint("BOTTOMRIGHT", -2, 2)
  c.strip:SetHeight(13)
  c.strip:SetColorTexture(0, 0, 0, 0.68)

  c.level = W.Text(art, "small", nil, "white")
  c.level:SetPoint("BOTTOMLEFT", 4, 3)

  c.pips = {}
  for i = 1, 2 do
    local pip = art:CreateTexture(nil, "OVERLAY")
    pip:SetSize(5, 5)
    pip:SetPoint("BOTTOMRIGHT", -4 - (2 - i) * 7, 6)
    c.pips[i] = pip
  end

  c.stars = {}
  for i = 1, 3 do
    local star = art:CreateTexture(nil, "OVERLAY")
    star:SetTexture(Theme.Tex("star"))
    star:SetBlendMode("ADD")
    star:SetSize(13, 13)
    star:SetPoint("TOPLEFT", 1 + (i - 1) * 9, -1)
    Theme.SetColor(star, "goldBright")
    c.stars[i] = star
  end

  c.badgeBg = art:CreateTexture(nil, "ARTWORK")
  c.badgeBg:SetSize(15, 14)
  c.badgeBg:SetPoint("TOPRIGHT", -2, -2)
  c.badgeBg:SetColorTexture(0, 0, 0, 0.8)
  c.badge = W.Text(art, "small", nil, "gold")
  c.badge:SetPoint("CENTER", c.badgeBg, "CENTER", 0, 0)

  c.plus = W.Text(art, "header", "+", "dim")
  c.plus:SetPoint("CENTER", 0, 0)

  c.hover = art:CreateTexture(nil, "OVERLAY")
  c.hover:SetAllPoints()
  c.hover:SetColorTexture(1, 1, 1, 0.14)
  c.hover:Hide()

  if opts.label then
    c.caption = W.Text(c, "small", nil, "dim")
    c.caption:SetPoint("BOTTOM", c, "BOTTOM", 0, 0)
    c.caption:SetWidth(size + 6)
    if c.caption.SetWordWrap then c.caption:SetWordWrap(false) end
  end

  c.onClick = opts.onClick

  local function paintEdges(mainColor, subColor)
    c.edgeTop:SetColorTexture(mainColor[1], mainColor[2], mainColor[3], 1)
    c.edgeLeft:SetColorTexture(mainColor[1], mainColor[2], mainColor[3], 1)
    c.edgeBottom:SetColorTexture(subColor[1], subColor[2], subColor[3], 1)
    c.edgeRight:SetColorTexture(subColor[1], subColor[2], subColor[3], 1)
  end

  function c:SetCreature(info)
    local data = UI.Data
    self.info = info
    local def = info and data.def(info.key)
    if not info then
      self.icon:Hide()
      self.strip:Hide()
      self.level:SetText("")
      for i = 1, 3 do self.stars[i]:Hide() end
      for i = 1, 2 do self.pips[i]:Hide() end
      self.plus:Show()
      paintEdges(Theme.colors.borderDim, Theme.colors.borderDim)
      if self.caption and not self.captionFixed then self.caption:SetText("") end
      return
    end
    self.plus:Hide()
    self.icon:SetTexture(data.icon(info.key))
    self.icon:Show()
    self.strip:SetShown(not compact)
    self.level:SetText((info.level and not compact) and ("Lv " .. ns.Util.fmtInt(info.level)) or "")
    local mainColor = Theme.AttrColor(def and def.attr)
    local subColor = (def and def.sub) and Theme.AttrColor(def.sub) or mainColor
    paintEdges(mainColor, subColor)
    local rarity = def and def.rarity or 1
    for i = 1, 3 do self.stars[i]:SetShown(i <= rarity) end
    local skill, skillMax = info.skill or 0, data.skillCap(info.key)
    for i = 1, 2 do
      local pip = self.pips[i]
      pip:SetShown(i <= skillMax and not compact)
      if i <= skill then setTexColor(pip, "goldBright") else pip:SetColorTexture(0.25, 0.22, 0.18, 1) end
    end
    if self.caption and not self.captionFixed then
      self.caption:SetText(data.familyName(def and def.family))
      Theme.SetColor(self.caption, "dim")
    end
  end

  function c:SetSelected(selected)
    selected = selected and true or false
    self.glow:SetShown(selected)
    for i = 1, #self.outline do self.outline[i]:SetShown(selected) end
  end

  function c:SetBadge(text)
    self.badge:SetText(text or "")
    self.badgeBg:SetShown(text ~= nil and text ~= "")
  end

  -- A fixed caption (for example "Leader") instead of the family name; nil goes back to the family name.
  function c:SetCaption(text, colorKey)
    if not self.caption then return end
    self.captionFixed = text ~= nil
    if text then
      self.caption:SetText(text)
      Theme.SetColor(self.caption, colorKey or "dim")
    else
      local def = self.info and UI.Data.def(self.info.key)
      self.caption:SetText(def and UI.Data.familyName(def.family) or "")
      Theme.SetColor(self.caption, "dim")
    end
  end

  function c:SetDim(dim)
    self.art:SetAlpha(dim and 0.45 or 1)
  end

  c:SetScript("OnEnter", function(self)
    self.hover:Show()
    cardTooltip(self)
  end)
  c:SetScript("OnLeave", function(self)
    self.hover:Hide()
    W.Tooltip.Hide()
  end)
  c:SetScript("OnHide", function(self) self.hover:Hide() end)
  c:SetScript("OnClick", function(self)
    if self.onClick then
      W.Sound("click")
      W.Safe(self.onClick, self)
    end
  end)

  c:SetBadge(nil)
  c:SetCreature(nil)
  return c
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
--       create(parent) -> cell frame, update(cell, item, index)
-- list:SetItems(items) · list:Refresh() · list:ScrollTo(row)
function W.ScrollList(parent, opts)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(opts.width, opts.height)
  local cols = opts.columns or 1
  local gap = opts.gap or 0
  local colGap = opts.colGap or 0
  local rowH = opts.rowHeight
  local visible = max(1, floor((opts.height + gap) / (rowH + gap)))
  local trackW = 6
  local colW = opts.colWidth or floor((opts.width - trackW - 4 - colGap * (cols - 1)) / cols)

  f.items, f.offset, f.cells = {}, 0, {}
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
  -- A click on the dimmed area cancels.
  shade:SetScript("OnClick", function() shade.cancel.onClick() end)
  shade:Hide()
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

---------------------------------------------------------------------------------------------------
-- ns.UI.Data: the one place the shell reads the core's data shapes
---------------------------------------------------------------------------------------------------
-- Screens ask this adapter instead of reaching into db, ns.Creatures, ns.Progression and so on, so a change
-- to a core shape (db.lastResult above all) is a change here and nowhere else. Everything is looked up when
-- called, and every function tolerates a missing core by returning something displayable.

local D = {}
UI.Data = D

local fmtInt = ns.Util.fmtInt

local SETTING_DEFAULTS = {
  sound = true, anim = "full", moveTime = "standard", combat = "hide",
  reopenAfterCombat = false, showDamageNumbers = true,
}

function D.setting(key)
  local db = ns.db
  local s = db and db.settings
  local v = nil
  if type(s) == "table" then v = s[key] end
  if v == nil then
    local defaults = ns.Save and ns.Save.DEFAULT_SETTINGS
    if defaults then v = defaults[key] end
    if v == nil then v = SETTING_DEFAULTS[key] end
  end
  return v
end

-- Settings are presentation preferences: the shell writes them straight into db.settings (there is no
-- Game setter). Everything else in db changes only through ns.Game.
function D.setSetting(key, value)
  local db = ns.db
  if not db then return end
  if type(db.settings) ~= "table" then db.settings = {} end
  db.settings[key] = value
end

function D.profile()
  local db = ns.db
  return db and db.profile or nil
end

function D.gold()
  local p = D.profile()
  return p and p.gold or 0
end

-- Calls ns.Game[name](db, ...). Returns nil, "noCore" when the core is not there.
function D.game(name, ...)
  local Game, db = ns.Game, ns.db
  if not (Game and Game[name] and db) then return nil, "noCore" end
  return Game[name](db, ...)
end

-- Reason codes returned by ns.Game, as sentences.
local REASONS = {
  noCore = "The game core is not loaded.",
  alreadyChosen = "You have already picked a starter squad.",
  unknownStarter = "That squad does not exist.",
  runInProgress = "A run is already in progress.",
  unknownDungeon = "That dungeon does not exist.",
  locked = "That dungeon is still locked.",
  heroicLocked = "Heroic is still locked. Earn this dungeon's Cleared medal first.",
  noTeam = "Your team is empty. Add a creature first.",
  noRun = "There is no run in progress.",
  unknown = "That creature is not in your collection.",
  maxLevel = "Already at maximum level.",
  gold = "Not enough gold.",
  noEvolution = "This creature does not evolve.",
  notMaxLevel = "Its level is too low to evolve.",
  missingItem = "You need the boss trophy first.",
  badSlot = "That is not a team slot.",
  badTeam = "That is not a team.",
  leaderRequired = "A team needs a leader. Put another creature in the leader slot first.",
  inRun = "You can't change the team during a run.",
}

function D.reason(code)
  if REASONS[code] then return REASONS[code] end
  if type(code) == "string" and code ~= "" then return code end
  return "That did not work."
end

------------------------------------------------------------------------ creatures

function D.def(key)
  local c = ns.Creatures
  return key and c and c[key] or nil
end

function D.name(key)
  local def = D.def(key)
  return def and def.name or tostring(key or "?")
end

-- The creature's own icon, else the icon of its asset entry, else a question mark.
function D.icon(key)
  local def = D.def(key)
  if def then
    if def.icon then return def.icon end
    local assets = ns.AssetIds and ns.AssetIds.creatures
    if assets and def.asset then
      local a = assets[def.asset]
      if not a then
        -- Asset keys are camelCase; content keys are snake_case.
        local camel = def.asset:gsub("_(%a)", function(ch) return ch:upper() end)
        a = assets[camel]
      end
      if a and a.icon then return a.icon end
    end
  end
  return Theme.Icon("unknown")
end

function D.familyName(family)
  if not family then return "" end
  local Describe = ns.Describe
  if Describe and Describe.family then return Describe.family(family) end
  return family:sub(1, 1):upper() .. family:sub(2)
end

function D.attrName(attr)
  local info = ns.Orbs and ns.Orbs.info and ns.Orbs.info[attr]
  return info and info.name or tostring(attr or "")
end

-- "Frost" or "Frost / Nature", in the orb colours.
function D.attrText(def)
  if not def then return "" end
  local function paint(attr)
    if ns.Orbs and ns.Orbs.colorCode then return ns.Orbs.colorCode(attr, D.attrName(attr)) end
    return D.attrName(attr)
  end
  local text = paint(def.attr)
  if def.sub then text = text .. " / " .. paint(def.sub) end
  return text
end

function D.maxLevel(key)
  local P = ns.Progression
  if P and P.maxLevel then return P.maxLevel(key) end
  local def = D.def(key)
  return def and def.maxLevel or 1
end

-- The highest skill level this creature can reach (0 when its cooldown cannot drop any further).
function D.skillCap(key)
  local P = ns.Progression
  if P and P.skillCap then return P.skillCap(key) end
  return 0
end

-- Skill level of a collection entry: { level, cap, maxed, text }. text is the core's wording
-- ("Skill Lv 2: cd 5->3"), or "Skill Lv 0" before the first duplicate; nil when the creature has no cap.
function D.skill(entry)
  if not entry then return nil end
  local cap = D.skillCap(entry.key)
  local level = entry.skill or 0
  if cap <= 0 and level <= 0 then return nil end
  local Describe = ns.Describe
  local text = Describe and Describe.skillLevel and Describe.skillLevel(entry.key, level) or nil
  if not text then text = "Skill Lv " .. fmtInt(level) end
  return { level = level, cap = cap, maxed = level >= cap, text = text }
end

-- { hp, atk, rcv } at a level.
function D.stats(key, level)
  local P = ns.Progression
  if P and P.stats then return P.stats(key, level or 1) end
  local def = D.def(key)
  local function first(range)
    if type(range) == "table" then return range[1] or 0 end
    return tonumber(range) or 0
  end
  if not def then return { hp = 0, atk = 0, rcv = 0 } end
  return { hp = first(def.hp), atk = first(def.atk), rcv = first(def.rcv) }
end

function D.xpToNext(level)
  local P = ns.Progression
  if P and P.xpToNext then return P.xpToNext(level) end
  return nil
end

-- Current XP and the XP the next level needs; need is nil at the level cap.
function D.xp(entry)
  if not entry then return 0, nil end
  if (entry.level or 1) >= D.maxLevel(entry.key) then return 0, nil end
  return entry.xp or 0, D.xpToNext(entry.level or 1)
end

-- { name, text, cd, icon } for an active skill at a skill level.
function D.active(key, skill)
  local a = ns.Actives and ns.Actives[key]
  if not a then return nil end
  local Describe, P = ns.Describe, ns.Progression
  return {
    name = a.name or key,
    text = Describe and Describe.activeEffects and Describe.activeEffects(key) or "",
    cd = P and P.cdMax and P.cdMax(key, skill or 0) or a.cd,
    icon = a.icon,
  }
end

-- { name, text } for a leader skill.
function D.leader(key)
  local l = ns.Leaders and ns.Leaders[key]
  if not l then return nil end
  local Describe = ns.Describe
  return {
    name = l.name or key,
    text = Describe and Describe.leaderEffects and Describe.leaderEffects(key) or "",
  }
end

function D.entry(uid)
  local p = D.profile()
  return uid and p and p.collection and p.collection[uid] or nil
end

-- The collection as a list: highest rarity first, then by name, then oldest first.
function D.collection()
  local p = D.profile()
  local out = {}
  if p and type(p.collection) == "table" then
    for _, entry in pairs(p.collection) do out[#out + 1] = entry end
  end
  table.sort(out, function(a, b)
    local defA, defB = D.def(a.key), D.def(b.key)
    local ra, rb = defA and defA.rarity or 0, defB and defB.rarity or 0
    if ra ~= rb then return ra > rb end
    local na, nb = D.name(a.key), D.name(b.key)
    if na ~= nb then return na < nb end
    return (a.uid or 0) < (b.uid or 0)
  end)
  return out
end

function D.teamSize()
  return ns.Profile and ns.Profile.TEAM_SIZE or 5
end

-- The active team: a table of uids by slot (with holes) and its index.
function D.team()
  local p = D.profile()
  if not p or type(p.teams) ~= "table" then return {}, 1 end
  local idx = p.activeTeam or 1
  return p.teams[idx] or {}, idx
end

function D.teamSlotOf(uid)
  local team = D.team()
  for slot = 1, D.teamSize() do
    if team[slot] == uid then return slot end
  end
  return nil
end

-- Average level of the active team's members (rounded to the nearest level), and how many there are.
function D.teamLevel()
  local team = D.team()
  local sum, n = 0, 0
  for slot = 1, D.teamSize() do
    local entry = D.entry(team[slot])
    if entry then sum, n = sum + (entry.level or 1), n + 1 end
  end
  if n == 0 then return 0, 0 end
  return floor(sum / n + 0.5), n
end

-- The first member of the active team whose active skill is a damage shield, as
-- { skill = "Thick Hide", creature = "Young Forest Bear", text = "cuts the damage you take by 40% for 3 turns" },
-- or nil when no one has one.
function D.teamShield()
  local team = D.team()
  for slot = 1, D.teamSize() do
    local entry = D.entry(team[slot])
    local def = entry and D.def(entry.key)
    local active = def and def.active and ns.Actives and ns.Actives[def.active]
    for _, e in ipairs(active and type(active.effects) == "table" and active.effects or {}) do
      if type(e) == "table" and e.kind == "shield" and (tonumber(e.reduce) or 0) > 0 then
        local pct = floor((tonumber(e.reduce) or 0) * 100 + 0.5)
        local turns = tonumber(e.turns) or 1
        local text = pct >= 50 and "halves the damage you take" or ("cuts the damage you take by " .. fmtInt(pct) .. "%")
        text = text .. " for " .. fmtInt(turns) .. (turns == 1 and " turn" or " turns")
        return { skill = active.name or def.active, creature = D.name(entry.key), text = text }
      end
    end
  end
  return nil
end

D.HELPER_TIP = "Slot 5's leader skill also applies"

function D.helperSlot()
  return ns.Profile and ns.Profile.HELPER_SLOT or 5
end

-- { hp, rcv, moveTime, leader, leaderName, leaderText, helper, helperName, helperText, helperSlot,
--   helperUid } for the active team, or nil. leaderText / helperText are the core's full sentences
-- ("Mrglglgl!: Murloc HP x1.3. ..."); helper* are nil while slot 5 is empty.
function D.teamPreview()
  local Game, db = ns.Game, ns.db
  if not (Game and Game.teamPreview and db and db.profile) then return nil end
  local ok, preview = pcall(Game.teamPreview, db)
  if ok and type(preview) == "table" then return preview end
  return nil
end

-- Tooltip for a creature: title, body lines. info = { key=, level=, skill= }.
function D.creatureTooltip(info)
  local def = D.def(info.key)
  local body = {}
  if not def then return D.name(info.key), body end
  local level = info.level or 1
  local s = D.stats(info.key, level)
  local stars = string.rep("*", def.rarity or 1)
  body[#body + 1] = D.attrText(def) .. "  " .. D.familyName(def.family) .. "  " .. Theme.Paint("gold", stars)
  body[#body + 1] = { "Level " .. fmtInt(level) .. " / " .. fmtInt(D.maxLevel(info.key)), "dim" }
  body[#body + 1] = "HP " .. fmtInt(s.hp) .. "   ATK " .. fmtInt(s.atk) .. "   RCV " .. fmtInt(s.rcv)
  local active = D.active(def.active, info.skill)
  if active then
    body[#body + 1] = " "
    body[#body + 1] = { "Active: " .. active.name .. " (cooldown " .. fmtInt(active.cd or 0) .. ")", "gold" }
    body[#body + 1] = active.text
    local skill = D.skill(info)
    if skill then
      body[#body + 1] = { skill.text .. (skill.maxed and " (max)" or (" (max Lv " .. fmtInt(skill.cap) .. ")")), "skill" }
    end
  end
  local leader = D.leader(def.leader)
  if leader then
    body[#body + 1] = " "
    body[#body + 1] = { "Leader skill: " .. leader.name, "gold" }
    body[#body + 1] = leader.text
    body[#body + 1] = { "Applies in the Leader slot and in the Helper slot (slot 5).", "dim" }
  end
  local evoText, evoGold = D.evolveNeeds(info.key)
  if evoText then
    body[#body + 1] = " "
    body[#body + 1] = { "Evolves into " .. D.name(def.evolvesTo) .. ". " .. evoText ..
      (evoGold and (" + " .. evoGold) or "") .. ".", "goldBright" }
  end
  if def.flavor then
    body[#body + 1] = " "
    body[#body + 1] = { "\"" .. def.flavor .. "\"", "dim" }
  end
  local c = Theme.rarity[def.rarity or 1] or Theme.colors.text
  return Theme.Paint(c, def.name or info.key), body
end

------------------------------------------------------------------------ training and evolution

-- The core's one-line evolution requirement ("Needs: level 12 + Hogger's Trophy Paw") and its gold cost
-- ("500 gold" or nil). nil when the creature does not evolve.
function D.evolveNeeds(key)
  local Describe = ns.Describe
  if Describe and Describe.evolveNeeds then return Describe.evolveNeeds(key) end
  return nil
end

-- The level a creature must reach to evolve: the core's rule, else the level its requirement line names,
-- else its level cap (the rule before Revision 2).
function D.evolveLevel(key)
  local P = ns.Progression
  if P and P.evolveLevel then
    local ok, level = pcall(P.evolveLevel, key)
    if ok and type(level) == "number" then return level end
  end
  local needs = D.evolveNeeds(key)
  local named = type(needs) == "string" and tonumber(needs:match("level (%d+)")) or nil
  return named or D.maxLevel(key)
end

function D.itemName(key)
  local it = ns.Items and ns.Items[key]
  return it and it.name or tostring(key or "?")
end

function D.itemIcon(key)
  local it = ns.Items and ns.Items[key]
  return it and it.icon or Theme.Icon("chest")
end

-- { cost, can, reason, catchUp, full } for one Training level, or nil when the creature is unknown.
-- The price is the core's own (Game.trainCost: the one Game.train charges). catchUp = the cheaper price for
-- a creature well below the collection's highest level; full = the normal price it replaces.
function D.train(uid)
  local entry, P = D.entry(uid), ns.Progression
  if not entry or not (P and P.trainCost) then return nil end
  local level = entry.level or 1
  local cost, catchUp
  local Game, db = ns.Game, ns.db
  if Game and Game.trainCost and db then
    local ok, c, cheap = pcall(Game.trainCost, db, uid)
    if ok and type(c) == "number" then cost, catchUp = c, cheap and true or false end
  end
  local full = P.trainCost(level)
  if cost == nil then cost = full end   -- a core without catch-up prices, or a creature at its cap
  local info = { cost = cost, can = true, level = level, catchUp = catchUp and cost < full or false, full = full }
  if level >= D.maxLevel(entry.key) then
    info.can, info.reason, info.cost = false, D.reason("maxLevel"), nil
  else
    -- What the level buys: the next level and the stats it adds.
    local now, nxt = D.stats(entry.key, level), D.stats(entry.key, level + 1)
    info.toLevel = level + 1
    info.gain = { hp = nxt.hp - now.hp, atk = nxt.atk - now.atk, rcv = nxt.rcv - now.rcv }
    if D.gold() < info.cost then
      info.can, info.reason = false, D.reason("gold")
    end
  end
  return info
end

-- Evolution requirements, or nil when the creature has no evolution:
-- { to, toName, needLevel, level, item, itemName, itemHave, gold, can, reason, lines = { {text, met} } }
function D.evolve(uid)
  local entry = D.entry(uid)
  local def = entry and D.def(entry.key)
  if not def or not def.evolvesTo then return nil end
  local p = D.profile()
  local info = {
    to = def.evolvesTo, toName = D.name(def.evolvesTo),
    needLevel = D.evolveLevel(entry.key), level = entry.level or 1,
    item = def.evolveItem, gold = def.evolveGold or 0, lines = {},
  }
  info.needs, info.needsGold = D.evolveNeeds(entry.key)
  local levelMet = info.level >= info.needLevel
  info.lines[#info.lines + 1] = { "Level " .. fmtInt(info.needLevel) .. " (now " .. fmtInt(info.level) .. ")", levelMet }
  if info.item then
    info.itemName = D.itemName(info.item)
    info.itemHave = p and p.items and p.items[info.item] or 0
    info.lines[#info.lines + 1] = { info.itemName, info.itemHave >= 1 }
  end
  if info.gold > 0 then
    info.lines[#info.lines + 1] = { ns.Util.fmtThousands(info.gold) .. " gold", D.gold() >= info.gold }
  end
  local P = ns.Progression
  if P and P.canEvolve and p then
    local ok, reason = P.canEvolve(p, entry)
    info.can = ok and true or false
    if not ok then
      -- The core's code for a low level is still "notMaxLevel", whatever the level it asks for.
      info.reason = (not levelMet) and ("It must reach level " .. fmtInt(info.needLevel) .. " first.") or D.reason(reason)
    end
  else
    info.can, info.reason = false, D.reason("noCore")
  end
  return info
end

------------------------------------------------------------------------ dungeons and runs

-- Dungeon defs in play order.
function D.dungeons()
  local all, out = ns.Dungeons, {}
  if type(all) ~= "table" then return out end
  if type(ns.DungeonOrder) == "table" then
    for _, key in ipairs(ns.DungeonOrder) do
      if all[key] then out[#out + 1] = all[key] end
    end
    if #out > 0 then return out end
  end
  for key, def in pairs(all) do
    if type(def) == "table" then out[#out + 1] = def end
  end
  table.sort(out, function(a, b)
    if (a.order or 0) ~= (b.order or 0) then return (a.order or 0) < (b.order or 0) end
    return tostring(a.name) < tostring(b.name)
  end)
  return out
end

-- The key of a dungeon def (content sets def.key; this also covers a def without one).
function D.dungeonKey(def)
  if def.key then return def.key end
  for key, other in pairs(ns.Dungeons or {}) do
    if other == def then return key end
  end
  return nil
end

function D.dungeon(key)
  return key and ns.Dungeons and ns.Dungeons[key] or nil
end

function D.dungeonName(key)
  local def = D.dungeon(key)
  return def and def.name or tostring(key or "?")
end

-- What matters in a dungeon, in one sentence: the rule that beats the team, not the level number. A
-- dungeon's own `advice` field wins when the content has one.
local DUNGEON_ADVICE = {
  elwynn = "Match 3 or more orbs, chain combos, and keep Heal orbs coming.",
  westfall = "The Watchman's Smoke Bomb needs 3 combos per move. The Foe Reaper absorbs Fire, so match other colours.",
  deadmines = "Bosses need 3-4 combos per move (Rhahk'Zor 3, VanCleef 4). Chain several small matches.",
}

function D.dungeonAdvice(key)
  local def = D.dungeon(key)
  if def and type(def.advice) == "string" and def.advice ~= "" then return def.advice end
  return DUNGEON_ADVICE[key]
end

local DUNGEON_ICON = { elwynn = "gnoll", westfall = "golem", deadmines = "defias" }

function D.dungeonIcon(def)
  if def and def.art and def.art.icon then return def.art.icon end
  return Theme.Icon(def and DUNGEON_ICON[D.dungeonKey(def) or ""] or "chest")
end

-- { unlocked, clears, best (fewest turns of a clear, or nil), unlockedBy (name of the dungeon to clear) }
function D.dungeonState(key)
  local p = D.profile()
  local prog = p and p.dungeons and p.dungeons[key] or nil
  local state = {
    unlocked = prog ~= nil and prog.unlocked == true,
    clears = prog and prog.clears or 0,
    best = prog and prog.best or nil,
  }
  if not state.unlocked and type(ns.Dungeons) == "table" then
    for otherKey, other in pairs(ns.Dungeons) do
      if type(other) == "table" and other.unlock == key then state.unlockedBy = other.name or otherKey end
    end
  end
  return state
end

-- The recruits a dungeon can give, best chance first (pity and the boss's first-clear guarantee included):
-- { { key, name, chance, base, pity, boss, firstClear, owned, skill, maxed, ... } }, and the core's one-line
-- summary ("Likely drops: Hogger 100%, Timber Wolf 20%").
-- heroic (optional): a D.heroic entry. The list is then the Heroic run's: the boss recruits at the Heroic
-- bossDrop chance (plus pity) and never as a first clear, as Run.makeEnemy sets it for a Heroic run.
function D.drops(key, heroic)
  local Game, db, Describe = ns.Game, ns.db, ns.Describe
  if not (Game and Game.likelyDrops and db and db.profile) then return {}, "" end
  local ok, list = pcall(Game.likelyDrops, db, key)
  if not ok or type(list) ~= "table" then return {}, "" end
  if heroic and heroic.bossDrop then
    local step = ns.Combat and tonumber(ns.Combat.PITY_STEP) or 0.05
    local copy = {}
    for i, drop in ipairs(list) do
      local d = drop
      if type(drop) == "table" and drop.boss then
        d = {}
        for k, v in pairs(drop) do d[k] = v end
        d.base = heroic.bossDrop
        d.chance = min(1, heroic.bossDrop + step * (tonumber(drop.pity) or 0))
        d.firstClear = false
      end
      copy[i] = d
    end
    list = copy
    table.sort(list, function(a, b)
      if (a.chance or 0) ~= (b.chance or 0) then return (a.chance or 0) > (b.chance or 0) end
      return tostring(a.name) < tostring(b.name)
    end)
  end
  local line = Describe and Describe.dropsLine and Describe.dropsLine(list) or ""
  return list, line
end

-- "25%" for a 0..1 chance.
function D.percent(x)
  return fmtInt(floor((x or 0) * 100 + 0.5)) .. "%"
end

-- "5%": what one missed recruit roll adds to that creature's drop chance (the core's pity step).
function D.pityStep()
  local Combat = ns.Combat
  return D.percent(Combat and Combat.PITY_STEP or 0.05)
end

-- { key, dungeonName, floor, floors, heroic, title } for the run in progress, or nil. title = the name
-- with its difficulty: "The Deadmines" or "The Deadmines, Heroic".
function D.run()
  local db = ns.db
  local run = db and db.run
  if type(run) ~= "table" then return nil end
  local name = D.dungeonName(run.dungeon)
  local heroic = run.heroic == true
  return { key = run.dungeon, dungeonName = name, floor = run.floor or 1, floors = run.floors or 1,
    heroic = heroic, title = heroic and (name .. ", Heroic") or name }
end

-- One line about what is waiting, for the AddonCompartment tooltip. nil when there is nothing to say.
function D.statusLine()
  local db = ns.db
  if not db then return nil end
  if db.lastResult then return "Rewards are waiting for you." end
  local run = D.run()
  if run then
    return "Run in progress: " .. run.title .. ", floor " .. fmtInt(run.floor) .. " of " .. fmtInt(run.floors) .. "."
  end
  local p = db.profile
  if p and not p.starter then return "Pick your starter squad to begin." end
  return nil
end

------------------------------------------------------------------------ contracts and medals (Revision 2)
-- Every function here tolerates a core without Revision 2: the screens then hide the feature.

local CONTRACT_REASONS = {
  locked = "Contracts are still locked.",
  unknown = "That creature does not exist.",
  notContractable = "That creature can't be a contract target.",
}

-- "2 / 3 victories"
function D.victories(progress, need)
  return fmtInt(progress or 0) .. " / " .. fmtInt(need or 0) .. ((need or 0) == 1 and " victory" or " victories")
end

-- Victories a contract needs: for a normal creature, and for a 3-star one.
function D.contractNeeds()
  local P = ns.Progression
  return P and P.CONTRACT_NEED or 3, P and P.CONTRACT_NEED_BOSS or 5
end

-- true / false, or nil when this core has no contracts at all.
function D.contractsUnlocked()
  local Game, db = ns.Game, ns.db
  if not (Game and Game.contractsUnlocked and Game.contractOptions and Game.setContract and db and db.profile) then
    return nil
  end
  local ok, unlocked = pcall(Game.contractsUnlocked, db)
  if not ok then return nil end
  return unlocked and true or false
end

-- The dungeon whose first clear unlocks contracts (the core's rule: Westfall).
function D.contractUnlockName()
  return D.dungeonName("westfall")
end

-- The contract in progress: { key, name, progress, need, left, frac, text = "2 / 3 victories" }, or nil.
-- A target this build does not know counts as no contract.
function D.contract()
  local p = D.profile()
  local c = p and p.contract
  if type(c) ~= "table" or type(c.key) ~= "string" or not D.def(c.key) then return nil end
  local need = floor(tonumber(c.need) or 0)
  if need < 1 then
    local P = ns.Progression
    need = P and P.contractNeed and P.contractNeed(c.key) or 3
  end
  local progress = max(0, min(need, floor(tonumber(c.progress) or 0)))
  return { key = c.key, name = D.name(c.key), progress = progress, need = need, left = need - progress,
    frac = progress / need, text = D.victories(progress, need) }
end

-- The creatures a contract can target, in the core's order (rarity, then name):
-- { { key, name, need, owned, skill, skillCap, rarity, maxed, level, current, drops } }.
-- drops (Revision 3) = where the creature also drops, best chance first: { { dungeon, name, chance } }.
-- An empty list means "only from a contract"; nil means this core does not say.
function D.contractOptions()
  local Game, db = ns.Game, ns.db
  if not (Game and Game.contractOptions and db and db.profile) then return {} end
  local ok, list = pcall(Game.contractOptions, db)
  if not ok or type(list) ~= "table" then return {} end
  local cur = D.contract()
  local Profile = ns.Profile
  local out = {}
  for _, o in ipairs(list) do
    if type(o) == "table" and D.def(o.key) then
      local skill, cap = tonumber(o.skill) or 0, tonumber(o.skillCap) or 0
      -- The owned creature of this line (an evolved form counts), for its level in the tooltip.
      local entry = o.owned and Profile and Profile.lineEntry and Profile.lineEntry(db.profile, o.key) or nil
      out[#out + 1] = {
        key = o.key, name = o.name or D.name(o.key), need = tonumber(o.need) or 3,
        owned = o.owned and true or false, skill = skill, skillCap = cap,
        maxed = (o.owned and skill >= cap) and true or false,
        rarity = tonumber(o.rarity) or 1, level = entry and entry.level or nil,
        current = cur ~= nil and cur.key == o.key,
        drops = D.dropPlaces(o.drops),
      }
    end
  end
  return out
end

-- The core's { { dungeon = key, chance = p } } as { { dungeon, name, chance } }, best chance first. nil when
-- the core gave no list; entries for dungeons this build does not know are dropped.
function D.dropPlaces(list)
  if type(list) ~= "table" then return nil end
  local out = {}
  for _, d in ipairs(list) do
    if type(d) == "table" and type(d.dungeon) == "string" and D.dungeon(d.dungeon) then
      out[#out + 1] = { dungeon = d.dungeon, name = D.dungeonName(d.dungeon), chance = tonumber(d.chance) or 0 }
    end
  end
  table.sort(out, function(a, b)
    if a.chance ~= b.chance then return a.chance > b.chance end
    return a.name < b.name
  end)
  return out
end

-- One line for a picker card: "Also drops in Westfall (15%)", "... and 1 more", or "Only from a contract";
-- and a colour key. nil when the core does not say where a creature drops.
function D.dropPlacesLine(places)
  if type(places) ~= "table" then return nil end
  if #places == 0 then return "Only from a contract", "good" end
  local text = "Also drops in " .. places[1].name .. " (" .. D.percent(places[1].chance) .. ")"
  if #places > 1 then text = text .. " and " .. fmtInt(#places - 1) .. " more" end
  return text, "dim"
end

-- What finishing a contract on this option gives: text, colour key.
function D.contractOutcome(o)
  if not o.owned then return "New: it joins your collection.", "good" end
  if o.maxed then
    local P = ns.Progression
    local gold = P and P.duplicateGold and P.duplicateGold(o.key) or nil
    return "Owned at its highest skill level: it pays " .. (gold and (fmtInt(gold) .. " gold") or "gold") .. " instead.", "gold"
  end
  return "Owned: its skill level rises to " .. fmtInt(o.skill + 1) .. " (the active recharges one turn sooner).", "skill"
end

-- Sets the contract target. Returns true, or false and a sentence.
function D.setContract(key)
  local ok, reason = D.game("setContract", key)
  if ok then return true end
  return false, CONTRACT_REASONS[reason] or D.reason(reason)
end

function D.medalIcon(id)
  return Theme.Icon(Theme.MEDAL_ICON[id] or "chest")
end

-- A dungeon's medals in display order: { { id, name, desc, gold, earned, icon } }. {} when this core has none.
function D.medals(key)
  local Game, db = ns.Game, ns.db
  if not (Game and Game.dungeonMedals and db and db.profile and key) then return {} end
  local ok, list = pcall(Game.dungeonMedals, db, key)
  if not ok or type(list) ~= "table" then return {} end
  local out = {}
  for _, m in ipairs(list) do
    if type(m) == "table" and m.id then
      out[#out + 1] = { id = m.id, name = m.name or tostring(m.id), desc = m.desc or "",
        gold = tonumber(m.gold) or 0, earned = m.earned and true or false, icon = D.medalIcon(m.id),
        -- Revision 4: the Heroic medal while Heroic is still closed.
        locked = m.id == "heroic" and m.unlocked == false }
    end
  end
  return out
end

-- Tooltip for a medal: title, body. `m` is a D.medals entry (earned may be nil: no earned line then).
function D.medalTooltip(m)
  local body = {}
  if m.desc and m.desc ~= "" then body[#body + 1] = m.desc .. "." end
  local pay = (m.gold and m.gold > 0) and ("+" .. ns.Util.fmtThousands(m.gold) .. " gold, ") or ""
  body[#body + 1] = { pay .. "+1 contract progress", "gold" }
  if m.earned == true then
    body[#body + 1] = { "Earned.", "good" }
  elseif m.earned == false then
    body[#body + 1] = { "Not earned yet. A medal pays once.", "dim" }
    if m.locked then body[#body + 1] = { D.HEROIC_LOCKED, "dim" } end
  end
  return m.name .. " medal", body
end

------------------------------------------------------------------------ Heroic dungeons (Revision 4)
D.HEROIC_LOCKED = "Heroic unlocks with the Cleared medal."
-- A core without Game.heroicUnlocked, or a dungeon without a `heroic` table, answers nil here, and the
-- screens then show no Heroic at all (no toggle, no tag, no badge).

-- "x1.5" for a multiplier (an ASCII x: the client font may lack the multiplication sign).
function D.mult(x)
  local Util = ns.Util
  if Util and Util.fmtMult then return Util.fmtMult(x) end
  return "x" .. string.format("%.1f", x)
end

-- A modifier table from the core as { key, name, text }, or nil. `source` is what Describe.modifier takes
-- (a run, a result or a dungeon def); its line is "Name: text", and the text alone is what the shell shows
-- next to the name.
local function modifierInfo(m, source)
  if type(m) ~= "table" or type(m.name) ~= "string" or m.name == "" then return nil end
  local text = type(m.text) == "string" and m.text or ""
  local Describe = ns.Describe
  if Describe and Describe.modifier and source ~= nil then
    local ok, line = pcall(Describe.modifier, source)
    if ok and type(line) == "string" and line ~= "" then
      if line:sub(1, #m.name + 2) == m.name .. ": " then line = line:sub(#m.name + 3) end
      if line ~= "" then text = line end
    end
  end
  return { key = type(m.key) == "string" and m.key or "", name = m.name, text = text }
end

-- The Heroic version of a dungeon: { unlocked, modifier = { key, name, text }, recommended (or nil: the
-- content names no level), hpMult, atkMult, rewardMult, contractGain, bossDrop, medalGold, clears, best,
-- summary ("Enemies have 60% more HP ...", "" when the core has no such line) }, or nil.
function D.heroic(key)
  local Game, db = ns.Game, ns.db
  local def = D.dungeon(key)
  local h = def and def.heroic
  if not (Game and Game.heroicUnlocked and db and db.profile and type(h) == "table") then return nil end
  local modifier = modifierInfo(h.modifier, def)
  if not modifier then return nil end
  local ok, unlocked = pcall(Game.heroicUnlocked, db, key)
  local prog = db.profile.dungeons and db.profile.dungeons[key] or nil
  local summary = ""
  local Describe = ns.Describe
  if Describe and Describe.heroic then
    local okLine, line = pcall(Describe.heroic, def)
    if okLine and type(line) == "string" then summary = line end
  end
  local recommended = tonumber(h.recommended)
  return {
    unlocked = ok and unlocked == true, modifier = modifier,
    recommended = recommended and floor(recommended) or nil,
    hpMult = tonumber(h.hpMult) or 1, atkMult = tonumber(h.atkMult) or 1,
    rewardMult = tonumber(h.rewardMult) or 1, contractGain = max(1, floor(tonumber(h.contractGain) or 1)),
    bossDrop = tonumber(h.bossDrop), medalGold = type(h.medal) == "table" and tonumber(h.medal.gold) or 0,
    clears = type(prog) == "table" and max(0, floor(tonumber(prog.heroicClears) or 0)) or 0,
    best = type(prog) == "table" and tonumber(prog.heroicBest) or nil,
    summary = summary,
  }
end

-- The modifier of the run in progress, when it is a Heroic run: { key, name, text }, or nil.
function D.runModifier()
  local db = ns.db
  local run = db and db.run
  if type(run) ~= "table" or run.heroic ~= true then return nil end
  local m = run.modifier
  if type(m) ~= "table" or not m.name then
    local def = D.dungeon(run.dungeon)
    m = def and type(def.heroic) == "table" and def.heroic.modifier or nil
  end
  return modifierInfo(m, run)
end

-- Starts a run (Heroic when asked for and this core has one for the dungeon). Returns what Game.startRun
-- returns: run, events or nil, reason.
function D.startRun(key, heroic)
  local seed = time and time() or nil
  if heroic and D.heroic(key) then return D.game("startRun", key, seed, { heroic = true }) end
  return D.game("startRun", key, seed)
end

-- The one-time hint for a Heroic modifier (profile.tutorial["heroic_" .. modifier key], the shell's own
-- flag like the other hints): the text to show once, or nil when it has been shown or there is no modifier.
-- Asking marks it as shown.
function D.heroicHint()
  local p = D.profile()
  local m = D.runModifier()
  if not (p and m) or m.key == "" or type(p.tutorial) ~= "table" then return nil end
  local flag = "heroic_" .. m.key
  if p.tutorial[flag] then return nil end
  p.tutorial[flag] = true
  local text = "Heroic: " .. m.name .. "."
  if m.text ~= "" then text = text .. " " .. m.text end
  return text
end

------------------------------------------------------------------------ leader skills and the helper

-- "Tidehunter" for "Murloc Tidehunter" (the family is already on the card); other names as they are.
function D.shortName(key)
  local def = D.def(key)
  local name = D.name(key)
  local family = def and D.familyName(def.family) or ""
  if family ~= "" and #name > #family + 1 and name:sub(1, #family + 1) == family .. " " then
    return name:sub(#family + 2)
  end
  return name
end

-- Which team members a leader skill's multipliers apply to: "the whole team", "no one on this team" or
-- "Tidehunter, Forager x2", and a colour key. members = Game.teamPreview().members. nil when it cannot be
-- worked out (no ns.Skills) or when the skill has no per-creature part (move time, damage reduction).
function D.affects(leaderKey, members)
  local def = leaderKey and ns.Leaders and ns.Leaders[leaderKey]
  local Skills = ns.Skills
  if not (def and type(def.effects) == "table" and Skills and Skills.matches and type(members) == "table") then
    return nil
  end
  local conditional = Skills.CONDITIONAL or {}
  local targeted = false
  local total, hit, names, counts = 0, 0, {}, {}
  for _, m in ipairs(members) do
    if type(m) == "table" then
      total = total + 1
      local on = false
      for _, e in ipairs(def.effects) do
        local filter = nil
        if e.kind == "stat" then
          filter = e
        elseif conditional[e.kind] then
          -- As Skills.condAtkMult does: a conditional effect's own `attr` is the combo colour, not a filter.
          filter = { family = e.family, families = e.families, attr = e.forAttr }
        end
        if filter then
          targeted = true
          local ok, match = pcall(Skills.matches, filter, m)
          if ok and match then on = true end
        end
      end
      if on then
        hit = hit + 1
        local short = D.shortName(m.key)
        if not counts[short] then names[#names + 1] = short end
        counts[short] = (counts[short] or 0) + 1
      end
    end
  end
  if not targeted or total == 0 then return nil end
  if hit == 0 then return "no one on this team", "warn", hit, total end
  if hit == total then return "the whole team", "good", hit, total end
  for i = 1, #names do
    if counts[names[i]] > 1 then names[i] = names[i] .. " x" .. fmtInt(counts[names[i]]) end
  end
  return table.concat(names, ", "), "text", hit, total
end

-- "Gnolls, Beasts": the kinds of creature a leader skill is written for, or nil when it has no such filter.
-- The core's wording (Describe.leaderAffinity) when it has one; otherwise read from the skill's own family
-- and attribute filters.
function D.leaderAffinity(leaderKey)
  local def = leaderKey and ns.Leaders and ns.Leaders[leaderKey]
  if not def then return nil end
  local Describe = ns.Describe
  if Describe and Describe.leaderAffinity then
    local ok, res = pcall(Describe.leaderAffinity, leaderKey)
    if ok and type(res) == "string" then
      if res ~= "" then return res end
      return nil
    elseif ok and type(res) == "table" then
      -- The core lists plural families ("Gnolls") and bare attribute names ("Fire").
      local attrs = {}
      for _, info in pairs(ns.Orbs and ns.Orbs.info or {}) do
        if type(info) == "table" and info.name then attrs[info.name] = true end
      end
      local listed = {}
      for _, v in ipairs(res) do
        if type(v) == "string" and v ~= "" then listed[#listed + 1] = attrs[v] and (v .. " creatures") or v end
      end
      if #listed > 0 then return table.concat(listed, ", ") end
      return nil
    elseif ok then
      return nil
    end
  end
  if type(def.effects) ~= "table" then return nil end
  local conditional = ns.Skills and ns.Skills.CONDITIONAL or {}
  local parts, seen = {}, {}
  local function add(text)
    if text and text ~= "" and not seen[text] then
      seen[text] = true
      parts[#parts + 1] = text
    end
  end
  local function family(f)
    if type(f) ~= "string" then return end
    local name = D.familyName(f)
    -- "Defias", "Undead" and "Dragonkin" are their own plurals.
    if name:sub(-1) == "s" or name == "Undead" or name == "Dragonkin" then add(name) else add(name .. "s") end
  end
  for _, e in ipairs(def.effects) do
    if type(e) == "table" and (e.kind == "stat" or conditional[e.kind]) then
      family(e.family)
      if type(e.families) == "table" then
        for _, f in ipairs(e.families) do family(f) end
      end
      -- A conditional effect's own `attr` is the combo colour; its creature filter is `forAttr`.
      local attr = e.forAttr
      if e.kind == "stat" then attr = e.attr end
      if type(attr) == "string" then add(D.attrName(attr) .. " creatures") end
    end
  end
  if #parts > 0 then return table.concat(parts, ", ") end
  return nil
end

-- " Affects: Tidehunter, Forager." painted for a skill line, or "" when D.affects has nothing to say.
-- A skill that reaches no one, or one member of several (a helper that only boosts itself), also says what
-- it is for: " Works best with: Gnolls, Beasts." The second result is then that sentence alone, for a line
-- with no room for both (see D.skillLines); nil otherwise.
function D.affectsSuffix(leaderKey, members)
  local text, colorKey, hit, total = D.affects(leaderKey, members)
  if not text then return "", nil end
  local out = " " .. Theme.Paint("dim", "Affects: ") .. Theme.Paint(colorKey, text) .. Theme.Paint("dim", ".")
  if hit <= 1 and total >= 2 then
    local best = D.leaderAffinity(leaderKey)
    if best then
      local works = " " .. Theme.Paint("dim", "Works best with: ") .. Theme.Paint("goldBright", best) ..
        Theme.Paint("dim", ".")
      return out .. works, works
    end
  end
  return out, nil
end

-- Sets the team's two skill lines (font strings) from a Game.teamPreview and sizes them to share `lines`
-- lines: the leader's takes up to `leaderMax`, the helper's what is left. A helper line too long for its
-- share keeps "Works best with" and drops "Affects". preview = nil clears both.
function D.skillLines(leaderFs, helperFs, preview, lines, leaderMax)
  local LINE = Theme.LINE
  if not preview then
    leaderFs:SetText("")
    helperFs:SetText("")
    return
  end
  if preview.leaderText and preview.leaderText ~= "" then
    local suffix = D.affectsSuffix(preview.leader, preview.members)
    leaderFs:SetText(Theme.Paint("gold", "Leader · ") .. preview.leaderText .. suffix)
  else
    leaderFs:SetText(Theme.Paint("dim", "No leader skill. Put a creature in the leader slot."))
  end
  local helperShort = nil
  if preview.helperText and preview.helperText ~= "" then
    local head = Theme.Paint("gold", "Helper · ") .. preview.helperText
    local suffix, works = D.affectsSuffix(preview.helper, preview.members)
    helperFs:SetText(head .. suffix)
    if works then helperShort = head .. works end
  else
    helperFs:SetText(Theme.Paint("dim", "No helper skill yet. Slot 5 is the helper: its leader skill also applies."))
  end
  local leaderH = W.TextHeight(leaderFs, leaderMax or 3)
  leaderFs:SetHeight(max(LINE, leaderH))
  local room = max(1, lines - floor(leaderH / LINE + 0.5))
  if helperShort and W.TextHeight(helperFs) > room * LINE then helperFs:SetText(helperShort) end
  helperFs:SetHeight(W.TextHeight(helperFs, room))
end

D.HELPER_HINT = "Slot 5 is your Helper: its leader skill also applies."
D.HELPER_HINT_AT = 5

-- The one-time helper hint is due: the collection has reached five creatures and the hint has not been
-- dismissed. The flag (profile.tutorial.helperHint) is the shell's own, like a setting.
function D.helperHintDue()
  local p = D.profile()
  if not p or type(p.tutorial) ~= "table" or p.tutorial.helperHint then return false end
  if type(p.collection) ~= "table" then return false end
  local n = 0
  for _ in pairs(p.collection) do
    n = n + 1
    if n >= D.HELPER_HINT_AT then return true end
  end
  return false
end

function D.helperHintDone()
  local p = D.profile()
  if not p then return end
  if type(p.tutorial) ~= "table" then p.tutorial = {} end
  p.tutorial.helperHint = true
end

------------------------------------------------------------------------ supplies and goals (Revision 3)
-- As with Revision 2: a core without these functions gives nil / empty answers and the screens hide the feature.

local SUPPLY_REASONS = {
  unknown = "That supply does not exist.",
  badCount = "That is not an amount you can buy.",
  gold = "Not enough gold.",
  full = "Your bag can't hold any more of that supply.",
  badLoadout = "That is not a list of supplies.",
  tooMany = "You can bring only so many supplies on a run.",
  notOwned = "You have none of that supply left in your bag. Buy one first.",
}

-- How to use a supply, for every tooltip that names one.
D.SUPPLY_HOW = "Costs no turn. Use it from the battle screen, once."
D.SUPPLY_BACK = "A supply you don't use comes back to your bag after the run."

-- true when this core sells supplies at all.
function D.suppliesOn()
  local Game, db = ns.Game, ns.db
  if not (Game and Game.buySupply and Game.setLoadout and db and db.profile) then return false end
  return type(ns.Supplies) == "table" and next(ns.Supplies) ~= nil
end

-- How many supplies a run can bring.
function D.loadoutMax()
  local P = ns.Profile
  local n = P and tonumber(P.LOADOUT_MAX) or 2
  if n < 1 then n = 1 end
  return math.floor(n)
end

-- "Heal 30% of max HP." for a supply key ("" when unknown).
function D.supplyText(key)
  local def = type(ns.Supplies) == "table" and ns.Supplies[key] or nil
  if type(def) ~= "table" then return "" end
  if type(def.desc) == "string" and def.desc ~= "" then return def.desc end
  local Describe = ns.Describe
  if Describe and Describe.supply then
    local ok, text = pcall(Describe.supply, key)
    if ok and type(text) == "string" then
      -- The core's line starts with the name ("Frost Oil: Delay all enemies by 1 turn.").
      local name = tostring(def.name or "")
      if name ~= "" and text:sub(1, #name + 2) == name .. ": " then text = text:sub(#name + 3) end
      return text
    end
  end
  return ""
end

-- { key, name, icon, cost, text } for a supply key, or nil when this build does not know it.
function D.supply(key)
  local def = type(key) == "string" and type(ns.Supplies) == "table" and ns.Supplies[key] or nil
  if type(def) ~= "table" then return nil end
  return { key = key, name = def.name or key, icon = def.icon or Theme.Icon("supplies"),
    cost = max(0, floor(tonumber(def.cost) or 0)), text = D.supplyText(key) }
end

-- How many of a supply the bag holds.
function D.bagCount(key)
  local p = D.profile()
  local bag = p and p.bag
  local n = type(bag) == "table" and tonumber(bag[key]) or 0
  if not n or n < 0 then return 0 end
  return floor(n)
end

-- The supplies picked for the next run: a dense list of known keys, at most D.loadoutMax() long.
-- The loadout is a preference: a key can be listed while the bag holds none of it (see D.loadoutSlots).
function D.loadout()
  local p = D.profile()
  local list = p and p.loadout
  local out = {}
  if type(list) ~= "table" then return out end
  local cap = D.loadoutMax()
  for i = 1, cap + 4 do
    local key = list[i]
    if type(key) == "string" and D.supply(key) and #out < cap then out[#out + 1] = key end
  end
  return out
end

-- The loadout slot by slot: { { key, name, icon, text, stocked } | false }, D.loadoutMax() entries.
-- stocked = the bag holds one for this slot (two slots with the same key need two in the bag): the run
-- brings only what is stocked.
function D.loadoutSlots()
  local list = D.loadout()
  local used, out = {}, {}
  for i = 1, D.loadoutMax() do
    local key = list[i]
    local s = key and D.supply(key) or nil
    if s then
      used[key] = (used[key] or 0) + 1
      s.stocked = D.bagCount(key) >= used[key]
      out[i] = s
    else
      out[i] = false
    end
  end
  return out
end

-- The shop's rows in the content's order: { { key, name, icon, cost, text, count, packed, free, afford } }.
-- count = in the bag, packed = times it is in the loadout, free = in the bag and not yet packed.
function D.supplies()
  local out = {}
  if type(ns.Supplies) ~= "table" then return out end
  local order = {}
  if type(ns.SupplyOrder) == "table" then
    for _, key in ipairs(ns.SupplyOrder) do
      if type(key) == "string" and ns.Supplies[key] then order[#order + 1] = key end
    end
  end
  if #order == 0 then
    for key, def in pairs(ns.Supplies) do
      if type(key) == "string" and type(def) == "table" then order[#order + 1] = key end
    end
    table.sort(order, function(a, b)
      local ca, cb = tonumber(ns.Supplies[a].cost) or 0, tonumber(ns.Supplies[b].cost) or 0
      if ca ~= cb then return ca < cb end
      return a < b
    end)
  end
  local packed = {}
  for _, key in ipairs(D.loadout()) do packed[key] = (packed[key] or 0) + 1 end
  local gold = D.gold()
  for _, key in ipairs(order) do
    local s = D.supply(key)
    if s then
      s.count = D.bagCount(key)
      s.packed = packed[key] or 0
      s.free = max(0, s.count - s.packed)
      s.afford = gold >= s.cost
      out[#out + 1] = s
    end
  end
  return out
end

-- Buys one of a supply. Returns true, or false and a sentence.
function D.buySupply(key)
  local ok, reason = D.game("buySupply", key, 1)
  if ok then return true end
  return false, SUPPLY_REASONS[reason] or D.reason(reason)
end

-- Sets the loadout to `list` (keys; holes are closed up). Returns true, or false and a sentence.
function D.setLoadout(list)
  local dense = {}
  for i = 1, D.loadoutMax() + 4 do
    if type(list[i]) == "string" then dense[#dense + 1] = list[i] end
  end
  local ok, reason = D.game("setLoadout", dense)
  if ok then return true end
  return false, SUPPLY_REASONS[reason] or D.reason(reason)
end

-- Tooltip for a supply: title, body. `s` is a D.supply / D.supplies / D.loadoutSlots entry.
function D.supplyTooltip(s, extra)
  local body = {}
  if s.text and s.text ~= "" then body[#body + 1] = s.text end
  body[#body + 1] = { D.SUPPLY_HOW, "goldBright" }
  body[#body + 1] = { D.SUPPLY_BACK, "dim" }
  if s.cost and s.cost > 0 then
    body[#body + 1] = { "Costs " .. ns.Util.fmtThousands(s.cost) .. " gold. In your bag: " .. fmtInt(D.bagCount(s.key)) .. ".", "gold" }
  end
  if extra then
    body[#body + 1] = " "
    body[#body + 1] = extra
  end
  return s.name, body
end

-- "Bringing: Frost Oil, Swiftness Potion." for the Start button's tooltip (only what the bag really holds),
-- and a colour key. nil when this core has no supplies.
function D.loadoutLine()
  if not D.suppliesOn() then return nil end
  local names, missing = {}, 0
  for _, s in ipairs(D.loadoutSlots()) do
    if s and s.stocked then names[#names + 1] = s.name elseif s then missing = missing + 1 end
  end
  if #names == 0 then
    if missing > 0 then return "Bringing no supplies: the ones you picked have run out.", "warn" end
    return "Bringing no supplies. The Supplies button sells potions for the fight.", "dim"
  end
  return "Bringing: " .. table.concat(names, ", ") .. ".", "good"
end

-- The one thing to do next, from the core: { kind, text, target, key, medal, unlocks, contract, gold }, or
-- nil (no such core, nothing to say, or a kind this build does not know). kind "none" still carries a
-- line (the collection count) once every other goal is met.
local GOAL_KINDS = { evolve = true, gold = true, dungeon = true, medal = true, contract = true, none = true }
function D.nextGoal()
  local Game, db = ns.Game, ns.db
  if not (Game and Game.nextGoal and db and db.profile) then return nil end
  local ok, g = pcall(Game.nextGoal, db)
  if not ok or type(g) ~= "table" or not GOAL_KINDS[g.kind] then return nil end
  if type(g.text) ~= "string" or g.text == "" then return nil end
  return { kind = g.kind, text = g.text, target = g.target, key = g.key, medal = g.medal, unlocks = g.unlocks,
    contract = g.contract, gold = tonumber(g.gold) }
end

-- The first creature that can evolve right now (team first, then the collection in its display order):
-- uid, name. nil when there is none.
function D.evolveReady()
  local p = D.profile()
  if not p or type(p.collection) ~= "table" or not (ns.Progression and ns.Progression.canEvolve) then return nil end
  local seen = {}
  local function ready(entry)
    if not entry or seen[entry.uid] then return false end
    seen[entry.uid] = true
    local def = D.def(entry.key)
    if not (def and def.evolvesTo) then return false end
    local ok, can = pcall(ns.Progression.canEvolve, p, entry)
    return ok and can and true or false
  end
  local team = D.team()
  for slot = 1, D.teamSize() do
    local entry = D.entry(team[slot])
    if ready(entry) then return entry.uid, D.name(entry.key) end
  end
  for _, entry in ipairs(D.collection()) do
    if ready(entry) then return entry.uid, D.name(entry.key) end
  end
  return nil
end

-- A medal's goal without its small print: "Win in 10 turns or fewer", "No Fire creatures".
-- brief = also cut at the first colon ("No healers").
function D.medalGoal(desc, brief)
  local text = tostring(desc or ""):gsub("%s*%b()", "")
  if brief then text = text:gsub("%s*:.*$", "") end
  return text
end

-- One line for a medal this run did not earn: "Swift: 10 turns or fewer (you took 13)",
-- "Restricted: No Fire creatures (you brought Geomancer)". `m` is a D.result().medalsMissed entry.
-- won = false (the run was lost): the goal as something still to do, "Swift: win in 10 turns or fewer",
-- "Restricted: No Fire creatures (your team qualifies)"; a lost run's turn count is not a time to beat.
function D.medalMissedText(m, won)
  local text = m.name .. ": "
  if m.id == "swift" and type(m.need) == "number" then
    if won == false then return text .. "win in " .. fmtInt(m.need) .. " turns or fewer" end
    text = text .. fmtInt(m.need) .. " turns or fewer"
    if type(m.got) == "number" then text = text .. " (you took " .. fmtInt(m.got) .. ")" end
    return text
  end
  if m.id == "heroic" then
    local goal = D.medalGoal(m.desc)
    if goal == "" then goal = "Win the Heroic version" end
    return text .. goal:sub(1, 1):lower() .. goal:sub(2)
  end
  -- With a note after it the rule is given in brief ("No healers"); its tooltip has it in full.
  local noted = type(m.got) == "table" and (#m.got > 0 or (won == false and m.id == "restricted"))
  text = text .. D.medalGoal(m.desc, noted)
  if won == false and m.id == "restricted" and type(m.got) == "table" and #m.got == 0 then
    return text .. " (your team qualifies)"
  end
  if type(m.got) == "table" and #m.got > 0 then
    local names, counts = {}, {}
    for _, name in ipairs(m.got) do
      if type(name) == "string" then
        if not counts[name] then names[#names + 1] = name end
        counts[name] = (counts[name] or 0) + 1
      end
    end
    local shown = {}
    for i = 1, min(2, #names) do shown[i] = names[i] end
    local list = table.concat(shown, ", ")
    if #names > 2 then list = list .. " and " .. fmtInt(#names - 2) .. " more" end
    if list ~= "" then text = text .. " (you brought " .. list .. ")" end
  end
  return text
end

------------------------------------------------------------------------ starters

-- { { key, name, blurb, leader, members = { creature keys } }, ... } in display order.
function D.starters()
  local S, out = ns.Starters, {}
  if type(S) ~= "table" then return out end
  local order = S.order
  if type(order) ~= "table" then
    order = {}
    for key, v in pairs(S) do
      if type(v) == "table" and v.members then order[#order + 1] = key end
    end
    table.sort(order)
  end
  for _, key in ipairs(order) do
    local s = S[key]
    if type(s) == "table" and type(s.members) == "table" then
      out[#out + 1] = {
        key = key, name = s.name or key, blurb = s.blurb or "",
        leader = s.leader or s.members[1], members = s.members,
      }
    end
  end
  return out
end

------------------------------------------------------------------------ results

-- db.lastResult, normalized for the results screen. This is the only code that knows the core's
-- reward shape (Core/Game.lua finishRun):
--   { result, runId, dungeon, floor, floors, turns, hp, maxHp, xp, gold, firstClear,
--     levelUps = { {uid, key, from, level} }, recruits = { {uid, key, duplicate, skill, gold, cdFrom, cdTo} },
--     items = { itemKey }, unlocked = dungeonKey | nil, lostDrops = { creatureKey } | nil, corrupt,
--     recap = { bestCombo, totalDamage, bestHit, lowestHp, mvp = { slot, key, uid, damage },
--               lastHit = { enemy = name, text, amount, floor, boss } },
--     contract = { key, progress, need, gained, completed, recruit = <recruit entry> } | nil,
--     camp = { xp, count, levelUps = { {uid, key, from, level} } }, medals = { {id, name, gold, dungeon} } }
-- Returns nil when there is no result. The XP "before" state is rebuilt from the "after" state, because
-- the core stores only the amount and the level-ups. Every recap field is optional: a result saved by an
-- older build has no recap, and an abandoned or unresumable run may have an empty one.
function D.result()
  local db = ns.db
  local r = db and db.lastResult
  if type(r) ~= "table" then return nil end
  local outcome = r.result
  if outcome ~= "victory" and outcome ~= "defeat" and outcome ~= "abandoned" then outcome = "defeat" end
  local floors = tonumber(r.floors) or 0
  local floor = tonumber(r.floor) or 0
  local out = {
    outcome = outcome,
    dungeon = r.dungeon,
    dungeonName = D.dungeonName(r.dungeon),
    floors = floors,
    floor = max(1, min(floors > 0 and floors or 1, floor)),
    floorsCleared = outcome == "victory" and floors or max(0, min(floors, floor - 1)),
    turns = tonumber(r.turns) or 0,
    hp = tonumber(r.hp), maxHp = tonumber(r.maxHp),
    gold = tonumber(r.gold) or 0,
    xp = tonumber(r.xp) or 0,
    firstClear = r.firstClear and true or false,
    corrupt = r.corrupt and true or false,
    members = {}, recruits = {}, items = {}, lost = {},
    unlocked = r.unlocked, unlockedName = r.unlocked and D.dungeonName(r.unlocked) or nil,
  }
  -- Revision 4: a Heroic run. heroic = { modifier = { key, name, text }, rewardMult, contractGain }; nil for
  -- a normal run, and for a Heroic result this build's content no longer has a Heroic version for.
  if r.heroic == true then
    local h = D.heroic(r.dungeon)
    if h then
      out.heroic = { modifier = h.modifier, rewardMult = h.rewardMult, contractGain = h.contractGain, summary = h.summary }
    end
  end

  -- Recap: why the run went the way it did.
  local rc = type(r.recap) == "table" and r.recap or {}
  local recap = {
    bestCombo = tonumber(rc.bestCombo), totalDamage = tonumber(rc.totalDamage),
    bestHit = tonumber(rc.bestHit), lowestHp = tonumber(rc.lowestHp),
  }
  local mvp = type(rc.mvp) == "table" and rc.mvp or nil
  if mvp and (tonumber(mvp.damage) or 0) > 0 then
    -- By uid first: the slot is a run slot, which says nothing once the run is gone.
    local entry = D.entry(mvp.uid)
    local key = entry and entry.key or mvp.key
    if key and D.def(key) then
      local damage = tonumber(mvp.damage)
      recap.mvp = { key = key, name = D.name(key), damage = damage, level = entry and entry.level or nil,
        share = (recap.totalDamage and recap.totalDamage > 0) and min(1, damage / recap.totalDamage) or nil }
    end
  end
  -- The last enemy hit that landed. It is what finished the team only when the outcome is a defeat.
  local hit = type(rc.lastHit) == "table" and rc.lastHit or nil
  if hit and (hit.text or hit.enemy) then
    recap.lastHit = {
      enemy = hit.enemy and tostring(hit.enemy) or nil, text = hit.text and tostring(hit.text) or nil,
      amount = tonumber(hit.amount) or 0, floor = tonumber(hit.floor), boss = hit.boss and true or false,
      -- Optional (not in the core's recap yet): the action key and its hit count.
      key = type(hit.key) == "string" and hit.key or nil, hits = tonumber(hit.hits),
      -- Optional: the team's HP just before the hit (the core does not record it yet).
      hpBefore = tonumber(hit.hpBefore),
    }
  end
  -- Revision 3: why the team fell ("comboShield" | "absorb" | "bigHit" | "poison" | "attrition"; defeats
  -- only) and the core's detail for it: { enemy, key, turns, combos, attr, text, amount, pct, ticks }.
  if outcome == "defeat" and type(rc.cause) == "string" then
    recap.cause = rc.cause
    local ci = type(rc.causeInfo) == "table" and rc.causeInfo or {}
    recap.causeInfo = {
      enemy = type(ci.enemy) == "string" and ci.enemy or nil, key = type(ci.key) == "string" and ci.key or nil,
      turns = tonumber(ci.turns), combos = tonumber(ci.combos),
      attr = type(ci.attr) == "string" and ci.attr or nil, text = type(ci.text) == "string" and ci.text or nil,
      amount = tonumber(ci.amount), pct = tonumber(ci.pct), ticks = tonumber(ci.ticks),
    }
  end
  out.recap = recap

  -- Revision 3: the supplies the run brought: { used = { {key, name, icon} }, returned = { ... } }.
  out.supplies = { used = {}, returned = {} }
  local sup = type(r.supplies) == "table" and r.supplies or {}
  for _, which in ipairs({ "used", "returned" }) do
    for _, key in ipairs(type(sup[which]) == "table" and sup[which] or {}) do
      local s = D.supply(key)
      if s then out.supplies[which][#out.supplies[which] + 1] = s end
    end
  end

  local leveled = {}
  for _, lu in ipairs(type(r.levelUps) == "table" and r.levelUps or {}) do
    if type(lu) == "table" and lu.uid then leveled[lu.uid] = lu end
  end

  -- XP went to the run's team, which is still the active team (it cannot be edited during a run or
  -- while a result is waiting).
  local team = D.team()
  for slot = 1, D.teamSize() do
    local entry = D.entry(team[slot])
    if entry then
      local level = entry.level or 1
      local cap = D.maxLevel(entry.key)
      local lu = leveled[entry.uid]
      local fromLevel = lu and tonumber(lu.from) or level
      if fromLevel > level then fromLevel = level end
      -- XP held before the run = XP held now + XP of the levels gained - XP earned.
      local spent = 0
      for l = fromLevel, level - 1 do spent = spent + (D.xpToNext(l) or 0) end
      local needBefore = D.xpToNext(fromLevel)
      local xpBefore = (entry.xp or 0) + spent - out.xp
      if xpBefore < 0 then xpBefore = 0 end
      if needBefore and xpBefore > needBefore then xpBefore = needBefore end
      local needAfter = level < cap and D.xpToNext(level) or nil
      out.members[#out.members + 1] = {
        uid = entry.uid, key = entry.key, name = D.name(entry.key),
        fromLevel = fromLevel, level = level, atCap = level >= cap,
        fromFrac = (fromLevel < cap and needBefore and needBefore > 0) and (xpBefore / needBefore) or 1,
        frac = (needAfter and needAfter > 0) and ((entry.xp or 0) / needAfter) or 1,
        gained = (fromLevel < cap) and out.xp or 0,
      }
    end
  end

  local function recruitItem(rec)
    local entry = D.entry(rec.uid)
    local Describe = ns.Describe
    local item = {
      key = rec.key, uid = rec.uid, name = D.name(rec.key),
      duplicate = rec.duplicate and true or false,
      skill = rec.skill or 0, gold = rec.gold, cdFrom = rec.cdFrom, cdTo = rec.cdTo,
      level = entry and entry.level or 1,
    }
    -- The core's wording: "New recruit", "Skill Lv 2: cd 5->3", "Max skill: +100 gold".
    item.text = Describe and Describe.recruit and Describe.recruit(item) or
      (item.duplicate and "Duplicate" or "New recruit")
    return item
  end

  -- Revision 2, all optional (a result saved by an older build has none of it).
  -- Medals earned by this run: { id, name, gold, icon, desc }.
  out.medals = {}
  for _, m in ipairs(type(r.medals) == "table" and r.medals or {}) do
    if type(m) == "table" and m.id then
      local Describe = ns.Describe
      out.medals[#out.medals + 1] = {
        id = m.id, name = m.name or tostring(m.id), gold = tonumber(m.gold) or 0, icon = D.medalIcon(m.id),
        desc = Describe and Describe.medalDesc and Describe.medalDesc(m.dungeon or r.dungeon, m.id) or "",
      }
    end
  end

  -- Revision 3: the dungeon's medals still to earn, with what each needs and what this run did:
  -- { id, name, desc, need, got, icon, text }. After a win, the ones the run missed. After a defeat,
  -- every one but Cleared (which only says "win"), worded as goals for the next try. An abandoned run
  -- lists none.
  out.medalsMissed = {}
  if outcome == "victory" or outcome == "defeat" then
    local won = outcome == "victory"
    for _, m in ipairs(type(r.medalsMissed) == "table" and r.medalsMissed or {}) do
      local listed = type(m) == "table" and type(m.id) == "string"
      if listed and won then listed = not m.met end
      if listed and not won then listed = m.id ~= "cleared" end
      -- The Heroic medal is a goal of Heroic runs only.
      if listed and m.id == "heroic" then listed = out.heroic ~= nil end
      if listed then
        local Describe = ns.Describe
        local item = {
          id = m.id, name = type(m.name) == "string" and m.name or m.id,
          desc = type(m.desc) == "string" and m.desc or
            (Describe and Describe.medalDesc and Describe.medalDesc(r.dungeon, m.id) or ""),
          need = m.need, got = m.got, icon = D.medalIcon(m.id), earned = false,
        }
        local def = D.dungeon(r.dungeon)
        local spec = def and type(def.medals) == "table" and def.medals[m.id] or nil
        if m.id == "heroic" then spec = def and type(def.heroic) == "table" and def.heroic.medal or nil end
        item.gold = type(spec) == "table" and tonumber(spec.gold) or 0
        item.text = D.medalMissedText(item, won)
        out.medalsMissed[#out.medalsMissed + 1] = item
      end
    end
  end

  -- Camp XP for the creatures that stayed behind: { xp, count, levelUps = { {key, name, from, level} } }.
  local camp = type(r.camp) == "table" and r.camp or nil
  if camp and (tonumber(camp.xp) or 0) > 0 and (tonumber(camp.count) or 0) > 0 then
    out.camp = { xp = tonumber(camp.xp), count = tonumber(camp.count), levelUps = {} }
    for _, lu in ipairs(type(camp.levelUps) == "table" and camp.levelUps or {}) do
      if type(lu) == "table" and lu.key and D.def(lu.key) then
        out.camp.levelUps[#out.camp.levelUps + 1] = { key = lu.key, name = D.name(lu.key),
          from = tonumber(lu.from) or 1, level = tonumber(lu.level) or 1 }
      end
    end
  end

  -- The contract this run advanced: { key, name, need, from, progress, gained, completed, recruit }.
  -- The core reports where the progress stands and how much this run added (the victory and one per new
  -- medal); a result without `gained` gets the same sum worked out here.
  local contract = type(r.contract) == "table" and r.contract or nil
  local contractRecruit = nil
  if contract and contract.key and D.def(contract.key) then
    -- math.floor by name: `floor` is this function's local for the run's floor number.
    local need = max(1, math.floor(tonumber(contract.need) or 1))
    local progress = max(0, min(need, math.floor(tonumber(contract.progress) or 0)))
    local completed = contract.completed and true or false
    if completed then progress = need end
    -- What the victory itself is worth: 1, or the Heroic contractGain.
    local victoryGain = out.heroic and out.heroic.contractGain or 1
    local gained = tonumber(contract.gained) or (victoryGain + #out.medals)
    local from = max(0, min(progress, progress - gained))
    out.contract = { key = contract.key, name = D.name(contract.key), need = need, from = from,
      progress = progress, gained = progress - from, completed = completed, victoryGain = victoryGain }
    if completed and type(contract.recruit) == "table" then
      contractRecruit = contract.recruit
      local item = recruitItem({ key = contractRecruit.key or contract.key, uid = contractRecruit.uid,
        duplicate = contractRecruit.duplicate, skill = contractRecruit.skill, gold = contractRecruit.gold,
        cdFrom = contractRecruit.cdFrom, cdTo = contractRecruit.cdTo })
      item.contract = true
      out.contract.recruit = item
      -- First in the row, so the six-tile limit can never cut it.
      out.recruits[#out.recruits + 1] = item
    end
  end

  for _, rec in ipairs(type(r.recruits) == "table" and r.recruits or {}) do
    -- The core keeps the contract's recruit out of `recruits`; should a core ever list it there too
    -- (the same table, or an entry it marks), it is still shown once.
    if type(rec) == "table" and rec.key and rec ~= contractRecruit and not (contractRecruit and rec.contract) then
      out.recruits[#out.recruits + 1] = recruitItem(rec)
    end
  end
  for _, key in ipairs(type(r.items) == "table" and r.items or {}) do
    out.items[#out.items + 1] = { key = key, name = D.itemName(key), icon = D.itemIcon(key) }
  end
  for _, key in ipairs(type(r.lostDrops) == "table" and r.lostDrops or {}) do
    out.lost[#out.lost + 1] = { key = key, name = D.name(key) }
  end
  return out
end
