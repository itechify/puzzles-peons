local ADDON, ns = ...
-- Home screen: a dungeon's stages (#64). Each dungeon card has a "Stage 2/4" chip on its info line; clicking it
-- expands the card into its stage list, which covers the dungeon list until the chip is clicked again. A row per stage:
-- its number (a tick once cleared), name, floors, recommended level, best turns or what its first clear pays, and Start
-- or Replay. Locked stages say which stage opens them. The data is UI.Data.stages (Core/Stages.lua underneath).
local HU = ns.HomeUI
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local G = HU.G
local INNER = HU.INNER
local LIST_H = HU.LIST_H
local fmtInt = ns.Util.fmtInt
local fmt = HU.fmt

local CHIP_H = 15
local HEAD_H = 44                    -- the expanded card's own top: icon, name and the chip
local ROW_GAP = 3
local ROW_MAX_H = 46
local BADGE = 22
local BTN_W, BTN_H = 74, 24
local MAX_ROWS = 5
local ROW_W = INNER - G * 2
local TEXT_L = 8 + BADGE + 8          -- a row's text column
local TEXT_R = ROW_W - TEXT_L - BTN_W - 16

------------------------------------------------------------------------ the chip

local function paintChip(c)
  local bg = c.over and { 0.36, 0.26, 0.09 } or (c.open and { 0.30, 0.21, 0.07 } or { 0.13, 0.10, 0.06 })
  c.bg:SetColorTexture(bg[1], bg[2], bg[3], 0.96)
  local e = (c.over or c.open) and Theme.colors.borderBright or Theme.colors.goldDim
  c.edge:SetColorTexture(e[1], e[2], e[3], 1)
  Theme.SetColor(c.label, c.dim and "dim" or ((c.over or c.open) and "white" or "goldBright"))
  c.arrow:SetVertexColor(1, 0.85, 0.3, c.dim and 0.5 or 1)
end

-- The "Stage 2/4" chip. onClick toggles the stage list; tipFn() returns the tooltip's title and body.
local function createChip(parent, onClick, tipFn)
  local c = CreateFrame("Button", nil, parent)
  c:SetSize(64, CHIP_H)
  c.edge = c:CreateTexture(nil, "BACKGROUND")
  c.edge:SetAllPoints()
  c.bg = c:CreateTexture(nil, "BORDER")
  c.bg:SetPoint("TOPLEFT", 1, -1)
  c.bg:SetPoint("BOTTOMRIGHT", -1, 1)
  c.label = W.Text(c, "small", nil, "goldBright")
  c.label:SetPoint("LEFT", 5, 0)
  c.arrow = c:CreateTexture(nil, "ARTWORK")
  c.arrow:SetTexture(ns.OrbArt.Media("chevron"))
  c.arrow:SetSize(9, 9)
  c.arrow:SetPoint("LEFT", c.label, "RIGHT", 3, 0)
  c:SetScript("OnEnter", function(self)
    self.over = true
    paintChip(self)
    if tipFn then W.Tooltip.Show(self, tipFn(self)) end
  end)
  c:SetScript("OnLeave", function(self)
    self.over = false
    paintChip(self)
    W.Tooltip.Hide()
  end)
  c:SetScript("OnHide", function(self) self.over = false end)
  c:SetScript("OnClick", function(self)
    W.Sound("tab")
    W.Tooltip.Hide()
    if onClick then W.Safe(onClick, self) end
  end)
  c:Hide()
  return c
end

-- Sets the chip's text ("Stage 2/4") and arrow (down to expand, up to collapse) and sizes it. Returns its width.
local function setChip(c, index, count, open, dim)
  c.open, c.dim = open and true or false, dim and true or false
  c.label:SetText("Stage " .. fmtInt(index) .. "/" .. fmtInt(count))
  if c.arrow.SetRotation then c.arrow:SetRotation(open and math.pi / 2 or -math.pi / 2) end
  local w = math.ceil(5 + (c.label.GetStringWidth and c.label:GetStringWidth() or 40) + 3 + 9 + 4)
  c:SetWidth(w)
  paintChip(c)
  c:Show()
  return w
end

local function chipTip(key)
  local D = UI.Data
  local stages = D.stages(key) or {}
  local name = D.dungeonName(key)
  local done = 0
  for _, s in ipairs(stages) do if s.cleared then done = done + 1 end end
  local body = {
    name .. " is " .. fmtInt(#stages) .. " stages, played in order. Clearing one opens the next.",
    { D.isZone(key) and ("The last stage, " .. (D.zoneFinalName(key) or name) .. ", finishes the zone.")
      or "The last stage is the whole dungeon, with its medals and Heroic.", "dim" },
    { fmtInt(done) .. " of " .. fmtInt(#stages) .. " cleared.", done == #stages and "good" or "gold" },
  }
  return "Stages", body
end

-- The card's chip (UI/Screens/Home/Dungeons.lua createRow): opens or closes that card's stage list.
function HU.createStageChip(row, screen)
  return createChip(row, function() if row.key then screen:ToggleStages(row.key) end end,
    function()
      local title, body = chipTip(row.key)
      body[#body + 1] = { "Click to see the stages.", "dim" }
      return title, body
    end)
end

-- Fills a card's chip: shown when the card shows its normal face and the dungeon has more than one stage. Returns the
-- width the info line gives up to it (0 when hidden).
function HU.updateStageChip(row, stages, cur, locked)
  local chip = row.stagesChip
  if not (chip and stages and cur and #stages > 1) then
    if chip then chip:Hide() end
    return 0
  end
  local open = row.screen ~= nil and row.screen.stagesOpen == row.key
  return setChip(chip, cur.index, cur.count, open, locked) + 8
end

------------------------------------------------------------------------ the stage list

-- One line about a stage for its row: floors and level, then its state.
local function detailTries(s, dungeonLocked, unlockedBy, key)
  local D = UI.Data
  local base = fmtInt(s.floors) .. " floors    Lv " .. fmtInt(s.recommended)
  local state
  if s.cleared then
    state = Theme.Paint("good", s.best and ("Best: " .. fmtInt(s.best) .. " turns") or "Cleared")
  elseif dungeonLocked then
    state = Theme.Paint("dim", "Clear " .. (unlockedBy or "the previous dungeon") .. " first")
  elseif not s.open then
    state = Theme.Paint("dim", "Clear " .. (s.before or "the stage before") .. " first")
  elseif s.main and not D.isZone(key) then
    state = Theme.Paint("goldBright", "First clear: trophy and bonus")
  else
    local candles = D.stageFirstCandles(key, s) -- #70: a zone's last stage pays the zone's Candle too
    state = Theme.Paint("goldBright", candles and ("First clear: " .. candles) or "First clear bonus")
  end
  if not s.open and not s.cleared then return { state, base } end
  return { base .. "    " .. state, fmtInt(s.floors) .. " floors    " .. state, state }
end

-- A stage row's tooltip: what the stage is, what it pays and who can join, and its progress.
local function rowTip(row)
  local D = UI.Data
  local s, key = row.stage, row.key
  if not s then return nil end
  local lines = {}
  if s.blurb and s.blurb ~= "" then lines[#lines + 1] = { s.blurb, "dim" } end
  local zone = D.isZone(key)
  lines[#lines + 1] = "Stage " .. fmtInt(s.index) .. " of " .. fmtInt(s.count) ..
    ((s.main and zone) and ", the last of the zone." or
     (s.main and ", the whole dungeon. Its medals, trophy and Heroic are won here." or "."))
  if s.main and not zone then
    local todo = {}
    for _, m in ipairs(D.medals(key)) do if not m.earned then todo[#todo + 1] = m.name end end
    if #todo > 0 then lines[#lines + 1] = { "Medals to earn: " .. table.concat(todo, ", ") .. ".", "gold" } end
  end
  local rw = s.rewards
  local ending = s.endsOn == "boss" and ", ending in a boss." or (s.endsOn == "elite" and ", ending in an elite." or ".")
  local length = fmtInt(s.floors) .. " floors" .. ending
  if rw.floorXp or rw.floorGold then length = length .. " Each floor: " .. fmt(rw.floorXp) .. " XP, " .. fmt(rw.floorGold) .. " gold." end
  if rw.bossXp or rw.bossGold then
    length = length .. (s.endsOn == "boss" and " Boss: " or " Victory bonus: ") .. fmt(rw.bossXp) .. " XP, " .. fmt(rw.bossGold) .. " gold."
  end
  lines[#lines + 1] = length
  local teamLevel, members = D.teamLevel()
  if members > 0 then
    local ok = teamLevel >= s.recommended
    lines[#lines + 1] = { "Recommended level " .. fmtInt(s.recommended) .. ". Your team averages level " .. fmtInt(teamLevel) .. ".",
      ok and "dim" or (teamLevel >= s.recommended - 2 and "warn" or "bad") }
  end
  if not s.cleared and (rw.firstClearXp or rw.firstClearGold) then
    local candles = D.stageFirstCandles(key, s)
    lines[#lines + 1] = { "First clear bonus: " .. fmt(rw.firstClearXp) .. " XP, " .. fmt(rw.firstClearGold) .. " gold" ..
      (candles and (" and " .. candles) or "") .. ".", "good" }
  end
  local drops = D.drops(key, nil, s.runKey)
  if #drops > 0 then
    local parts = {}
    for i = 1, math.min(4, #drops) do parts[#parts + 1] = drops[i].name .. " " .. D.percent(drops[i].chance) end
    lines[#lines + 1] = { "Can join you: " .. table.concat(parts, ", ") .. (#drops > 4 and ", and more." or "."), "text" }
  end
  if s.clears > 0 then
    local text = "Cleared " .. fmtInt(s.clears) .. (s.clears == 1 and " time." or " times.")
    if s.best then text = text .. " Best: " .. fmtInt(s.best) .. " turns." end
    lines[#lines + 1] = { text, "good" }
  elseif not s.open then
    lines[#lines + 1] = { row.lockText or "Locked.", "bad" }
  end
  return s.name, lines
end

local function createRow(panel, screen)
  local row = W.Panel(panel, "inset")
  row:SetSize(ROW_W, ROW_MAX_H)

  row.badge = W.Panel(row, "leather")
  row.badge:SetSize(BADGE, BADGE)
  row.num = W.Text(row.badge, "small", nil, "gold")
  row.num:SetPoint("CENTER", 0, 0)
  row.tick = row.badge:CreateTexture(nil, "OVERLAY")
  row.tick:SetTexture(ns.OrbArt.Media("tick"))
  row.tick:SetSize(16, 16)
  row.tick:SetPoint("CENTER", 0, 0)

  row.name = W.Text(row, "highlight", nil, "gold")
  row.name:SetJustifyH("LEFT")
  if row.name.SetWordWrap then row.name:SetWordWrap(false) end
  -- The main stage's row carries the dungeon's medals (they are won there), small, after its name.
  row.medals = {}
  for i = 1, 4 do
    local m = row:CreateTexture(nil, "ARTWORK")
    m:SetSize(13, 13)
    m:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    m:Hide()
    row.medals[i] = m
  end
  row.detail = W.Text(row, "small", nil, "text")
  row.detail:SetJustifyH("LEFT")
  row.detail:SetWidth(TEXT_R)
  if row.detail.SetWordWrap then row.detail:SetWordWrap(false) end

  row.start = W.Button(row, {
    text = "Start", width = BTN_W, height = BTN_H, font = "small", -- the style: updateRow (#108)
    onClick = function()
      if row.key and row.stage then screen:StartRun(row.key, false, row.stage.runKey or row.key) end
    end,
    onBlocked = function(_, reason)
      if reason then screen.message:Say(reason) end
    end,
  })
  row.start:SetPoint("RIGHT", -8, 0)

  W.Tooltip.Attach(row, function(self) return rowTip(self) end)
  return row
end

-- primary (#108): this row's button is the list's one main button (see primaryStage).
local function updateRow(row, s, key, state, run, h, primary)
  local D = UI.Data
  row.key, row.stage = key, s
  row:SetHeight(h)
  local dungeonLocked = not state.unlocked
  local locked = not s.open
  row.badge:ClearAllPoints()
  row.badge:SetPoint("LEFT", 8, 0)
  row.num:SetText(fmtInt(s.index))
  row.num:SetShown(not s.cleared)
  row.tick:SetShown(s.cleared)
  row.tick:SetVertexColor(0.45, 0.95, 0.4, 1)
  Theme.SetColor(row.num, locked and "dim" or "gold")

  row.name:ClearAllPoints()
  row.name:SetPoint("TOPLEFT", TEXT_L, -math.floor(h / 2) + 15)
  row.name:SetText(s.name)
  local medals = s.main and D.medals(key) or {}
  local nameW = math.min(TEXT_R - (#medals > 0 and (#medals * 15 + 4) or 0),
    math.ceil((row.name.GetStringWidth and row.name:GetStringWidth() or 0) * 1.06) + 2)   -- 6% for the client's glyphs
  row.name:SetWidth(nameW)
  Theme.SetColor(row.name, locked and "dim" or (s.current and "goldBright" or "gold"))
  for i = 1, #row.medals do
    local m, medal = row.medals[i], medals[i]
    m:SetShown(medal ~= nil)
    if medal then
      m:SetTexture(medal.icon)
      if m.SetDesaturated then m:SetDesaturated(not medal.earned) end
      m:SetAlpha(medal.earned and 1 or 0.4)
      m:ClearAllPoints()
      m:SetPoint("LEFT", row.name, "RIGHT", 4 + (i - 1) * 15, 0)
    end
  end
  row.detail:ClearAllPoints()
  row.detail:SetPoint("TOPLEFT", TEXT_L, -math.floor(h / 2) - 2)
  local tries = detailTries(s, dungeonLocked, state.unlockedBy, key)
  for i = 1, #tries do
    row.detail:SetText(tries[i])
    if (row.detail.GetStringWidth and row.detail:GetStringWidth() or 0) <= TEXT_R then break end
  end
  Theme.SetColor(row.detail, locked and "dim" or "text")
  row.lockText = dungeonLocked and ("Clear " .. (state.unlockedBy or "the previous dungeon") .. " first.")
    or (locked and ("Clear " .. (s.before or "the stage before") .. " first.") or nil)

  -- The stage the card's Start plays stands out; a locked one sits back.
  local bc = (s.current and s.open) and Theme.colors.borderBright or Theme.colors.borderDim
  row:SetBackdropBorderColor(bc[1], bc[2], bc[3], 1)
  local wc = s.cleared and Theme.colors.border or Theme.colors.borderDim
  row.badge:SetBackdropBorderColor(wc[1], wc[2], wc[3], 1)
  W.TintPanel(row.badge, locked and "leatherDark" or "leather")

  local stageTitle = D.dungeonName(key) .. ((s.main and not D.isZone(key)) and "" or (": " .. s.name))
  row.start:SetTip("Start " .. stageTitle, {
    "Begins a run of this stage with your current team. You can leave at any time and come back to the same turn." })
  if locked then
    row.start:SetLabel("Locked")
    row.start:SetOn(false, row.lockText)
  elseif run then
    local own = run.key == key and not run.heroic and (run.stage or key) == s.key
    row.start:SetLabel(own and "In progress" or "In a run")
    row.start:SetOn(false, own and ("Your run is waiting on floor " .. fmtInt(run.floor) ..
      ". Continue run, above the list, takes you back.") or
      ("Finish or abandon your current run first (" .. run.title .. ")."))
  else
    row.start:SetLabel(s.cleared and "Replay" or "Start")
    row.start:SetOn(true)
  end
  row.start:SetStyle(primary and "primary" or "default")
end

-- #108 (audit F1): the stage key whose row has the list's one primary button, or nil. The stage the "Next:" line points
-- at, when it points into this dungeon (a goal with no stage means the main stage, whose key is the dungeon's); else the
-- stage the card plays, while it is open and not cleared. A Replay is never the main button by default.
local function primaryStage(screen, key, stages)
  local goal = HU.goalTarget and HU.goalTarget(screen) or nil
  local want = (goal and goal.target == key and goal.kind ~= "heroic") and (goal.stage or key) or nil
  for _, s in ipairs(stages) do
    if want and s.key == want and s.open then return want end
  end
  for _, s in ipairs(stages) do
    if s.current and s.open and not s.cleared then return s.key end
  end
  return nil
end

local function createPanel(screen)
  local p = W.Panel(screen, "leather")
  p:SetSize(INNER, LIST_H)
  p:SetFrameLevel(screen.list:GetFrameLevel() + 10)
  p:EnableMouse(true)
  -- The wheel would scroll the dungeon list under the panel: the panel takes it.
  if p.EnableMouseWheel then
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function() end)
  end

  local well = W.Panel(p, "inset")
  well:SetSize(34, 34)
  well:SetPoint("TOPLEFT", G, -G + 2)
  p.icon = well:CreateTexture(nil, "ARTWORK")
  p.icon:SetPoint("TOPLEFT", 3, -3)
  p.icon:SetPoint("BOTTOMRIGHT", -3, 3)
  p.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  p.name = W.Text(p, "header", nil, "gold")
  p.name:SetPoint("TOPLEFT", G + 34 + 8, -5)
  p.name:SetJustifyH("LEFT")
  if p.name.SetWordWrap then p.name:SetWordWrap(false) end
  p.name:SetWidth(INNER - G * 2 - 42)

  p.chip = createChip(p, function() screen:CloseStages() end, function()
    local title, body = chipTip(p.key)
    body[#body + 1] = { "Click to close the list.", "dim" }
    return title, body
  end)
  p.chip:SetPoint("TOPLEFT", G + 34 + 8, -25)
  p.progress = W.Text(p, "small", nil, "dim")
  p.progress:SetPoint("LEFT", p.chip, "RIGHT", 8, 0)

  p.rows = {}
  for i = 1, MAX_ROWS do
    p.rows[i] = createRow(p, screen)
    p.rows[i]:Hide()
  end
  p:Hide()
  UI.PushOverlay(function() screen:CloseStages() end, p) -- Esc closes it first (MainFrame's overlay stack)
  return p
end

local function refreshPanel(screen)
  local p = screen.stagePanel
  local key = screen.stagesOpen
  local D = UI.Data
  local stages = key and D.stages(key) or nil
  if not (p and stages and #stages > 1) then
    if p then p:Hide() end
    screen.stagesOpen = nil
    return
  end
  local def = D.dungeon(key)
  local state = D.dungeonState(key)
  local run = D.run()
  p.key = key
  p:ClearAllPoints()
  p:SetPoint("TOPLEFT", screen.list, "TOPLEFT", 0, 0)
  p.icon:SetTexture(D.dungeonIcon(def))
  if p.icon.SetDesaturated then p.icon:SetDesaturated(not state.unlocked) end
  p.name:SetText(def and def.name or key)
  Theme.SetColor(p.name, state.unlocked and "gold" or "dim")
  local cur = D.currentStage(stages) or stages[1]
  setChip(p.chip, cur.index, cur.count, true, not state.unlocked)
  local done = 0
  for _, s in ipairs(stages) do if s.cleared then done = done + 1 end end
  p.progress:SetText(state.unlocked and (fmtInt(done) .. " of " .. fmtInt(#stages) .. " cleared") or
    ("Locked: clear " .. (state.unlockedBy or "the previous dungeon") .. " first"))
  Theme.SetColor(p.progress, done == #stages and "good" or "dim")

  local primary = primaryStage(screen, key, stages)
  local n = math.min(#stages, MAX_ROWS)
  local room = LIST_H - HEAD_H - 6
  local h = math.min(ROW_MAX_H, math.floor((room - ROW_GAP * (n - 1)) / n))
  for i = 1, MAX_ROWS do
    local row = p.rows[i]
    if i <= n then
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", p, "TOPLEFT", G, -HEAD_H - (i - 1) * (h + ROW_GAP))
      updateRow(row, stages[i], key, state, run, h, primary ~= nil and stages[i].key == primary)
      row:Show()
    else
      row:Hide()
    end
  end
  p:Show()
end

-- The screen's stage-list methods: ToggleStages(key), OpenStages(key), CloseStages(), RefreshStages().
function HU.addStageMethods(f)
  function f:OpenStages(key)
    if not self.stagePanel then self.stagePanel = createPanel(self) end
    self.stagesOpen = key
    refreshPanel(self)
    self.list:Refresh()
  end
  function f:CloseStages()
    if not self.stagesOpen then return end
    self.stagesOpen = nil
    if self.stagePanel then self.stagePanel:Hide() end
    self.list:Refresh()
  end
  function f:ToggleStages(key)
    if self.stagesOpen == key then self:CloseStages() else self:OpenStages(key) end
  end
  function f:RefreshStages()
    if self.stagesOpen then refreshPanel(self) elseif self.stagePanel then self.stagePanel:Hide() end
  end
end
