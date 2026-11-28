local ADDON, ns = ...
-- 1.0 (#119): How to play. A column of topics on the left, the open topic on the right (scrolls with the mouse wheel),
-- and two buttons under them: "Play the tutorial floor again" and "Show tips again".
--
-- Opened with UI.Show("help", topicKey?) from the title bar's "?", Settings and /pp guide; it keeps the nav strip.
-- Before a squad is chosen the Starter screen opens it as "starterHelp", the same screen under a name MainFrame does not
-- give the nav strip (so no nav button and no Candle click lead to a screen that needs a squad), with a Back button.
-- Text and numbers come from UI/Data/Help.lua (ns.HelpTopics filled from the core); the chart is drawn from ns.Orbs.

local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI

ns.Screens = ns.Screens or {}

local G = Theme.GRID
local LINE = Theme.LINE
local INNER = 400 - G * 2
local TOP = -32                          -- under the header
local LIST_W, ROW_H, ROW_GAP = 128, 26, 4
local PANEL_X = G + LIST_W + G
local PANEL_W = 400 - G - PANEL_X        -- 248
local BUTTONS_Y = UI.NAV_H + G           -- the button row's bottom, above the nav strip
local BUTTON_H = 28
local PANEL_BOTTOM = BUTTONS_Y + BUTTON_H + 22   -- room for the message line between panel and buttons
local PANEL_H = 660 + TOP - PANEL_BOTTOM
local PAD = 12
local TRACK_W = 6
local TEXT_W = PANEL_W - PAD * 2 - TRACK_W - 6   -- 218
local CLIP_H = PANEL_H - PAD * 2
local WHEEL = LINE * 3

---------------------------------------------------------------------------------------------------
-- The attribute chart: the cycle as a triangle, the pair beside it, arrows pointing at what each beats
---------------------------------------------------------------------------------------------------

local CHART_H = 140
local ORB = 30
-- Lua 5.1 has math.atan2; 5.3 (the emulator) folds it into math.atan(y, x).
local atan2 = math.atan2 or math.atan

local function createChart(parent)
  local c = CreateFrame("Frame", nil, parent)
  c:SetSize(TEXT_W, CHART_H)
  c.orbs, c.labels, c.dots, c.arrows = {}, {}, {}, {}
  c.used = { dots = 0, arrows = 0 }

  local function dot()
    c.used.dots = c.used.dots + 1
    local d = c.dots[c.used.dots]
    if not d then
      d = c:CreateTexture(nil, "ARTWORK")
      d:SetSize(3, 3)
      d:SetColorTexture(0.72, 0.58, 0.20, 0.9)
      c.dots[c.used.dots] = d
    end
    d:Show()
    return d
  end
  local function arrow()
    c.used.arrows = c.used.arrows + 1
    local a = c.arrows[c.used.arrows]
    if not a then
      a = c:CreateTexture(nil, "OVERLAY")
      a:SetTexture(ns.OrbArt.Media("chevron"))
      a:SetSize(18, 18)
      a:SetVertexColor(1, 0.85, 0.35, 1)
      c.arrows[c.used.arrows] = a
    end
    a:Show()
    return a
  end

  -- A dotted line from orb centre a to orb centre b (chart coordinates, y down), stopping short of both orbs, with an
  -- arrow at its middle pointing from a to b. `shift` moves the line sideways (the two arrows between a pair).
  local function link(ax, ay, bx, by, shift)
    local dx, dy = bx - ax, by - ay
    local len = math.sqrt(dx * dx + dy * dy)
    if len <= 0 then return end
    local ux, uy = dx / len, dy / len
    local sx, sy = -uy * (shift or 0), ux * (shift or 0)
    local from, to = ORB / 2 + 4, len - ORB / 2 - 4
    local d = from
    while d <= to do
      local t = dot()
      t:ClearAllPoints()
      t:SetPoint("CENTER", c, "TOPLEFT", ax + ux * d + sx, -(ay + uy * d + sy))
      d = d + 6
    end
    local a = arrow()
    a:ClearAllPoints()
    a:SetPoint("CENTER", c, "TOPLEFT", ax + ux * len / 2 + sx, -(ay + uy * len / 2 + sy))
    -- Screen y is up and the chart's y is down: negate dy, as the board's guide path does (BoardView).
    if a.SetRotation then a:SetRotation(atan2(-dy, dx)) end
  end

  local function orb(i, t, x, y, labelAbove)
    local o = c.orbs[i]
    if not o then
      o = c:CreateTexture(nil, "ARTWORK", nil, 2)
      o:SetSize(ORB, ORB)
      c.orbs[i] = o
      c.labels[i] = W.Text(c, "small", nil, "text")
    end
    ns.OrbArt.Apply(o, t)
    o:ClearAllPoints()
    o:SetPoint("CENTER", c, "TOPLEFT", x, -y)
    o:Show()
    local info = ns.Orbs.info[t]
    local l = c.labels[i]
    l:SetText(info and info.name or t)
    if info and info.color then l:SetTextColor(info.color[1], info.color[2], info.color[3]) end
    l:ClearAllPoints()
    if labelAbove then l:SetPoint("BOTTOM", o, "TOP", 0, 2) else l:SetPoint("TOP", o, "BOTTOM", 0, -2) end
    l:Show()
  end

  function c:Draw(chart)
    for _, d in ipairs(self.dots) do d:Hide() end
    for _, a in ipairs(self.arrows) do a:Hide() end
    for i, o in ipairs(self.orbs) do o:Hide(); self.labels[i]:Hide() end
    self.used.dots, self.used.arrows = 0, 0
    local n = 0
    -- The cycle: a triangle (a cycle of another length is laid out on a circle).
    local cyc = chart.cycle or {}
    local cx, cy, r = 70, 76, 46
    local pos = {}
    for i, t in ipairs(cyc) do
      local ang = -math.pi / 2 + (i - 1) * 2 * math.pi / #cyc
      pos[i] = { cx + r * math.cos(ang) * 1.15, cy + r * math.sin(ang) }
      n = n + 1
      orb(n, t, pos[i][1], pos[i][2], pos[i][2] < cy)
    end
    for i = 1, #cyc do
      local j = i % #cyc + 1
      link(pos[i][1], pos[i][2], pos[j][1], pos[j][2], 0)
    end
    -- The pairs that beat each other: one above the other at the right, an arrow each way.
    local px = 184
    for k, pr in ipairs(chart.pairs or {}) do
      local x = px + (k - 1) * 46
      local y1, y2 = pos[1] and pos[1][2] or 30, pos[2] and pos[2][2] or 99
      n = n + 1; orb(n, pr[1], x, y1, true)
      n = n + 1; orb(n, pr[2], x, y2, false)
      link(x, y1, x, y2, -7)
      link(x, y2, x, y1, -7)
    end
  end

  return c
end

---------------------------------------------------------------------------------------------------
-- Screen
---------------------------------------------------------------------------------------------------

local function create(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints(parent)
  f:Hide()
  f.topicKey = "moving"

  f.header = W.Header(f, "How to play", INNER)
  f.header:SetPoint("TOPLEFT", G, -G + 2)

  -- Topic buttons, filled on show (the list comes from the content).
  f.topicButtons = {}

  -- The reading panel and its scrolling text.
  f.panel = W.Panel(f, "leather")
  f.panel:SetPoint("TOPLEFT", PANEL_X, TOP)
  f.panel:SetSize(PANEL_W, PANEL_H)

  f.clip = CreateFrame("Frame", nil, f.panel)
  f.clip:SetPoint("TOPLEFT", PAD, -PAD)
  f.clip:SetSize(TEXT_W, CLIP_H)
  if f.clip.SetClipsChildren then f.clip:SetClipsChildren(true) end
  f.body = CreateFrame("Frame", nil, f.clip)
  f.body:SetSize(TEXT_W, CLIP_H)
  f.body:SetPoint("TOPLEFT", 0, 0)
  f.offset, f.bodyH = 0, 0

  f.track = CreateFrame("Button", nil, f.panel)
  f.track:SetPoint("TOPRIGHT", -PAD + 4, -PAD)
  f.track:SetSize(TRACK_W + 4, CLIP_H)
  f.rail = f.track:CreateTexture(nil, "BACKGROUND")
  f.rail:SetPoint("TOPRIGHT", 0, 0)
  f.rail:SetPoint("BOTTOMRIGHT", 0, 0)
  f.rail:SetWidth(TRACK_W)
  f.rail:SetColorTexture(0.03, 0.025, 0.02, 0.85)
  f.thumb = f.track:CreateTexture(nil, "ARTWORK")
  f.thumb:SetWidth(TRACK_W)
  f.thumb:SetColorTexture(0.72, 0.58, 0.20, 0.9)
  f.track:SetScript("OnEnter", function(self)
    W.Tooltip.Show(self, "Scroll", "Use the mouse wheel over the text, or click above or below the bar.")
  end)
  f.track:SetScript("OnLeave", W.Tooltip.Hide)
  f.track:SetScript("OnClick", function(self)
    local _, cy = GetCursorPosition()
    local scale = self:GetEffectiveScale()
    local _, ty = f.thumb:GetCenter()
    if not cy or not ty or not scale or scale <= 0 then return end
    f:ScrollBy((cy / scale > ty) and -CLIP_H + LINE or CLIP_H - LINE)
  end)
  f.clip:EnableMouseWheel(true)
  f.clip:SetScript("OnMouseWheel", function(_, delta) f:ScrollBy(delta > 0 and -WHEEL or WHEEL) end)

  -- Pools for the body's pieces.
  f.title = W.Text(f.body, "header", nil, "gold")
  f.title:SetJustifyH("LEFT")
  f.heads, f.texts = {}, {}
  f.chart = createChart(f.body)
  f.finale = W.Button(f.body, {
    text = "See the ending again", width = 170, height = 26,
    tooltip = "See the ending again", tooltipBody = "Shows the page you saw when the Emperor fell.",
    onClick = function() if ns.FinaleUI and ns.FinaleUI.Show then ns.FinaleUI.Show() end end,
  })

  -- The buttons under the panel, and a line for what they did.
  f.message = W.Message(f, INNER)
  f.message:SetPoint("BOTTOM", f, "BOTTOM", 0, BUTTONS_Y + BUTTON_H + 3)

  f.replay = W.Button(f, {
    text = "Play the tutorial floor again", width = 204, height = BUTTON_H,
    tooltip = "Play the tutorial floor again",
    onClick = function() f:Replay() end,
    onBlocked = function(_, reason) if reason then f.message:Say(reason) end end,
  })
  f.replay:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", G, BUTTONS_Y)

  f.tips = W.Button(f, {
    text = "Show tips again", width = INNER - 204 - G, height = BUTTON_H,
    tooltip = "Show tips again",
    tooltipBody = "Each one-time hint shows again the next time it comes up. Nothing else changes.",
    onClick = function() f:ResetTips() end,
  })
  f.tips:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -G, BUTTONS_Y)

  -- Before a squad is chosen: the only way out is back to the squads.
  f.back = W.Button(f, {
    text = "Back to the squads", width = 180, height = BUTTON_H, style = "primary",
    onClick = function() UI.Show("starter") end,
  })
  f.back:SetPoint("BOTTOM", f, "BOTTOM", 0, BUTTONS_Y)

  ------------------------------------------------------------------------ scrolling

  function f:ScrollTo(y)
    local top = math.max(0, self.bodyH - CLIP_H)
    if y > top then y = top end
    if y < 0 then y = 0 end
    self.offset = y
    self.body:ClearAllPoints()
    self.body:SetPoint("TOPLEFT", self.clip, "TOPLEFT", 0, y)
    if top > 0 then
      self.track:Show()
      local th = math.max(16, CLIP_H * CLIP_H / self.bodyH)
      self.thumb:SetHeight(th)
      self.thumb:ClearAllPoints()
      self.thumb:SetPoint("TOPRIGHT", self.track, "TOPRIGHT", 0, -(CLIP_H - th) * (y / top))
    else
      self.track:Hide()
    end
  end

  function f:ScrollBy(dy) self:ScrollTo(self.offset + dy) end

  ------------------------------------------------------------------------ the open topic

  local function head(i)
    local fs = f.heads[i]
    if not fs then
      fs = W.Text(f.body, "normal", nil, "gold")
      fs:SetJustifyH("LEFT")
      fs:SetWidth(TEXT_W)
      f.heads[i] = fs
    end
    fs:Show()
    return fs
  end
  local function text(i)
    local fs = f.texts[i]
    if not fs then
      fs = W.TextBlock(f.body, "small", TEXT_W, nil, "text")
      f.texts[i] = fs
    end
    fs:Show()
    return fs
  end

  function f:ShowTopic(key)
    local topics = self.topics or {}
    local topic = topics[1]
    for _, t in ipairs(topics) do if t.key == key then topic = t end end
    if not topic then return end
    self.topicKey = topic.key
    for _, b in ipairs(self.topicButtons) do b:SetSelected(b.key == topic.key) end

    for _, fs in ipairs(self.heads) do fs:Hide() end
    for _, fs in ipairs(self.texts) do fs:Hide() end
    self.chart:Hide()
    self.finale:Hide()

    local y, nh, nt = 0, 0, 0
    self.title:SetText(topic.title)
    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", self.body, "TOPLEFT", 0, 0)
    y = y + 22
    for _, b in ipairs(topic.blocks) do
      if b.kind == "chart" then
        y = y + 2
        self.chart:ClearAllPoints()
        self.chart:SetPoint("TOPLEFT", self.body, "TOPLEFT", 0, -y)
        self.chart:Draw(UI.Data.helpChart())
        self.chart:Show()
        y = y + CHART_H + G
      elseif b.kind == "action" then
        self.finale:ClearAllPoints()
        self.finale:SetPoint("TOPLEFT", self.body, "TOPLEFT", 0, -y - 2)
        self.finale:Show()
        y = y + 26 + G
      else
        local label = b.command or b.head
        if label then
          nh = nh + 1
          local h = head(nh)
          h:SetText(label)
          Theme.SetColor(h, b.locked and "dim" or "gold")
          h:ClearAllPoints()
          h:SetPoint("TOPLEFT", self.body, "TOPLEFT", 0, -y)
          y = y + LINE + 3
        end
        nt = nt + 1
        local t = text(nt)
        t:SetText(b.text or "")
        Theme.SetColor(t, b.locked and "dim" or "text")
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", self.body, "TOPLEFT", 0, -y)
        local th = W.TextHeight(t)
        t:SetHeight(th)
        y = y + th + G
      end
    end
    self.bodyH = y - G
    self.body:SetHeight(math.max(CLIP_H, self.bodyH))
    self:ScrollTo(0)
  end

  ------------------------------------------------------------------------ the buttons

  function f:Replay()
    local D = UI.Data
    local run, why = D.helpReplay()
    if run then
      UI.Show("battle")
    else
      W.Sound("error")
      self.message:Say(why or D.reason("unknown"))
      self:RefreshButtons()
    end
  end

  function f:ResetTips()
    local n = UI.Data.helpResetTips()
    if n > 0 then
      self.message:Say("Tips will show again as you come across them.", "good")
    else
      self.message:Say("No tips to bring back yet. They show as you play.", "good")
    end
  end

  function f:RefreshButtons()
    local D = UI.Data
    local chosen = D.profile() and D.profile().starter ~= nil
    self.replay:SetShown(chosen)
    self.tips:SetShown(chosen)
    self.back:SetShown(not chosen)
    if chosen then
      local ok, why = D.helpReplayState()
      self.replay:SetOn(ok, why)
      self.replay:SetTip("Play the tutorial floor again",
        "Starts the first stage of " .. D.helpTutorialPlace() .. " with the tutorial's guide path and hints. It plays and pays like any run.")
    end
  end

  return f
end

local function buildTopics(f)
  local topics = UI.Data.helpTopics()
  f.topics = topics
  for i, t in ipairs(topics) do
    local b = f.topicButtons[i]
    if not b then
      b = W.Button(f, { width = LIST_W, height = ROW_H, font = "small", style = "quiet",
        onClick = function(self) f:ShowTopic(self.key) end })
      b:SetPoint("TOPLEFT", G, TOP - (i - 1) * (ROW_H + ROW_GAP))
      f.topicButtons[i] = b
    end
    b.key = t.key
    b:SetLabel(t.title)
    b:Show()
  end
  for i = #topics + 1, #f.topicButtons do f.topicButtons[i]:Hide() end
end

local function show(f, topicKey)
  -- Before a squad is chosen Help has no nav strip: the "?", Settings and /pp guide open "help", so switch names.
  local p = UI.Data.profile()
  if UI.current == "help" and p and not p.starter and ns.Screens.starterHelp then
    UI.Show("starterHelp", topicKey)
    return
  end
  f.message:Clear()
  buildTopics(f)
  f:RefreshButtons()
  f:ShowTopic(topicKey or f.topicKey)
end

local function hide(f)
  f.message:Clear()
end

ns.Screens.help = { create = create, show = show, hide = hide }
-- The same screen (one frame: MainFrame keys built screens by definition) for the Starter's link: not in NAV_SCREENS.
ns.Screens.starterHelp = ns.Screens.help
