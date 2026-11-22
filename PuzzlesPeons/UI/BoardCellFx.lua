local ADDON, ns = ...
-- BoardView, part 3: the second wave of board hazards' presentation (docs/DESIGN.md, "Board hazards 2"): tape, the forced start ring,
-- spinners, hidden orbs and clouds. Same conventions as UI/BoardHazards.lua: every effect is a model map on the view (self.tape, self.spin,
-- self.hid, self.cloud, self.startCell) read from the board by View:_readMaps, repainted by _layout, and animated cosmetically, so a
-- skipped presentation always ends on the committed board.
--   Frame levels (base = the board frame): water 8, clouds 9, tape 10, spinners 11, the start ring 13; effects 12 and the held orb 20 stay on top.

local View = ns.BoardView._View
local max, min = math.max, math.min

local FONT = (GameFontNormal and GameFontNormal.GetFont and GameFontNormal:GetFont()) or "Fonts\\FRIZQT__.TTF"

local function animK()
  local db = ns.db
  local a = db and db.settings and db.settings.anim
  local K = ns.Theme and ns.Theme.ANIM or { full = 1, reduced = 0.6, minimal = 0.15 }
  return K[a or "full"] or 1
end

------------------------------------------------------------------------ tape

function View:_buildTape(level)
  local f = CreateFrame("Frame", nil, self.frame)
  f:SetAllPoints(self.frame)
  f:SetFrameLevel(level)
  self.tapeLayer = f
  self.tapeCells = {}
end

function View:_tapeCell(i)
  local tc = self.tapeCells[i]
  if tc then return tc end
  local cs = self.cs
  local c = (i - 1) % self.cols + 1
  local r = math.floor((i - 1) / self.cols) + 1
  tc = {}
  tc.tex = self.tapeLayer:CreateTexture(nil, "ARTWORK")
  tc.tex:SetTexture(ns.OrbArt.Media("tape"))
  tc.tex:SetPoint("TOPLEFT", self.tapeLayer, "TOPLEFT", (c - 1) * cs, -(r - 1) * cs)
  tc.tex:SetSize(cs, cs)
  tc.count = self.tapeLayer:CreateFontString(nil, "OVERLAY")
  tc.count:SetFont(FONT, 15, "THICKOUTLINE")
  tc.count:SetPoint("TOPRIGHT", self.tapeLayer, "TOPLEFT", c * cs - 4, -(r - 1) * cs - 3)
  tc.count:SetTextColor(1, 0.95, 0.75)
  tc.tex:Hide()
  tc.count:Hide()
  self.tapeCells[i] = tc
  return tc
end

-- Draws every cell's tape from the model (cells with a running animation keep it).
function View:_paintTape()
  if not self.tapeCells then return end
  for i = 1, self.cols * self.rows do
    local anim = self.tapeAnim and self.tapeAnim[i]
    if not (anim and not anim.dead) then
      local turns = self.tape[i]
      if turns then
        local tc = self:_tapeCell(i)
        tc.tex:SetAlpha(1)
        tc.tex:Show()
        tc.count:SetText(string.format("%d", turns))
        tc.count:Show()
      elseif self.tapeCells[i] then
        self.tapeCells[i].tex:Hide()
        self.tapeCells[i].count:Hide()
      end
    end
  end
end

-- An enemy tapes `cells` for `turns` moves: the strips fade in down the line.
function View:PlayTape(cells, turns)
  local k = animK()
  self.tapeAnim = self.tapeAnim or {}
  for n, i in ipairs(cells or {}) do
    local was = self.tape[i]
    self.tape[i] = max(was or 0, turns or 1)
    local tc = self:_tapeCell(i)
    tc.count:SetText(string.format("%d", self.tape[i]))
    if not was and k > 0.2 then
      tc.tex:SetAlpha(0)
      tc.tex:Show()
      tc.count:Hide()
      self.tapeAnim[i] = self:_tween(0.25 * k, function(p) tc.tex:SetAlpha(min(1, p * 1.4)) end, function()
        self.tapeAnim[i] = nil
        self:_paintTape()
      end, (n - 1) * 0.04 * k, true)
    else
      tc.tex:SetAlpha(1)
      tc.tex:Show()
      tc.count:Show()
    end
  end
  self:_wake()
end

-- One move passed: `left` = { {cell, turns} } still taped, `gone` = cells whose tape came off.
function View:TickTape(left, gone)
  local k = animK()
  for _, d in ipairs(left or {}) do
    if d.cell then
      self.tape[d.cell] = d.turns
      local tc = self:_tapeCell(d.cell)
      tc.count:SetText(string.format("%d", d.turns or 0))
    end
  end
  for _, i in ipairs(gone or {}) do
    self.tape[i] = nil
    local tc = self.tapeCells[i]
    if tc then
      tc.count:Hide()
      if k > 0.2 then
        self.tapeAnim = self.tapeAnim or {}
        self.tapeAnim[i] = self:_tween(0.25 * k, function(p) tc.tex:SetAlpha(1 - p) end, function()
          self.tapeAnim[i] = nil
          self:_paintTape()
        end, 0, true)
      else
        tc.tex:Hide()
      end
    end
  end
  self:_wake()
end

------------------------------------------------------------------------ forced start

function View:_buildStartMark(level)
  local f = CreateFrame("Frame", nil, self.frame)
  f:SetAllPoints(self.frame)
  f:SetFrameLevel(level)
  local ring = f:CreateTexture(nil, "OVERLAY")
  ring:SetTexture(ns.OrbArt.Media("ring"))
  ring:SetBlendMode("ADD")
  ring:SetVertexColor(1, 0.85, 0.3)
  ring:SetSize(self.orbSize * 1.2, self.orbSize * 1.2)
  ring:Hide()
  if ring.CreateAnimationGroup then
    local ag = ring:CreateAnimationGroup()
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(0.35)
    a:SetToAlpha(1)
    a:SetDuration(0.45)
    ag:SetLooping("BOUNCE")
    self.startAnim = ag
  end
  self.startRing = ring
end

-- Marks `cell` (nil clears it) as the one cell the next move may start on.
function View:SetStartCell(cell, animate)
  self.startCell = cell
  local ring = self.startRing
  if not ring then return end
  if not cell then
    ring:Hide()
    if self.startAnim then self.startAnim:Stop() end
    return
  end
  local x, y = self:CellCenter(cell)
  ring:ClearAllPoints()
  ring:SetPoint("CENTER", self.frame, "TOPLEFT", x, -y)
  ring:SetAlpha(1)
  ring:Show()
  if self.startAnim and not self.startAnim:IsPlaying() then self.startAnim:Play() end
  if animate and animK() > 0.2 then
    self:_sparkle(x, y, 1, 0.85, 0.3, self.cs * 1.3, 0.3 * max(animK(), 0.6), 0)
  end
  self:_wake()
end

-- A press on an orb that is not the forced start: it shakes and a short note floats up.
function View:_startRefuse(cell)
  self:_lockedBump(cell)
  local x, y = self:CellCenter(cell)
  self:_floatText("Start from the glow", x, y - 6, 1, 0.85, 0.35, 15, 0.7, 0)
end

------------------------------------------------------------------------ spinners

function View:_buildSpin(level)
  local f = CreateFrame("Frame", nil, self.frame)
  f:SetAllPoints(self.frame)
  f:SetFrameLevel(level)
  self.spinLayer = f
  self.spinCells = {}
end

function View:_spinCell(i)
  local sc = self.spinCells[i]
  if sc then return sc end
  local cs = self.cs
  local c = (i - 1) % self.cols + 1
  local r = math.floor((i - 1) / self.cols) + 1
  sc = {}
  sc.tex = self.spinLayer:CreateTexture(nil, "ARTWORK")
  sc.tex:SetTexture(ns.OrbArt.Media("spinner"))
  sc.tex:SetPoint("TOPLEFT", self.spinLayer, "TOPLEFT", (c - 1) * cs, -(r - 1) * cs)
  sc.tex:SetSize(cs, cs)
  sc.count = self.spinLayer:CreateFontString(nil, "OVERLAY")
  sc.count:SetFont(FONT, 15, "THICKOUTLINE")
  sc.count:SetPoint("TOPRIGHT", self.spinLayer, "TOPLEFT", c * cs - 3, -(r - 1) * cs - 2)
  sc.count:SetTextColor(0.75, 0.92, 1)
  sc.tex:Hide()
  sc.count:Hide()
  self.spinCells[i] = sc
  return sc
end

-- Draws every cell's spinner ring from the model (cells with a running animation keep it).
function View:_paintSpin()
  if not self.spinCells then return end
  for i = 1, self.cols * self.rows do
    local anim = self.spinAnim and self.spinAnim[i]
    if not (anim and not anim.dead) then
      local turns = self.spin[i]
      if turns then
        local sc = self:_spinCell(i)
        sc.tex:SetAlpha(1)
        sc.tex:Show()
        sc.count:SetText(string.format("%d", turns))
        sc.count:Show()
      elseif self.spinCells[i] then
        self.spinCells[i].tex:Hide()
        self.spinCells[i].count:Hide()
      end
    end
  end
end

-- After a swap: every orb on a spinner advances one type (the core's Board.spin). The sprite flips with a short flash.
function View:_spinOrbs()
  local list = {}
  for i in pairs(self.spin) do list[#list + 1] = i end
  table.sort(list)
  local k = animK()
  for _, i in ipairs(list) do
    local nxt = ns.Board.spinNext(self.cells[i])
    local orb = self.orbs[i]
    if nxt and orb then
      self.cells[i] = nxt
      orb:SetType(nxt)
      -- A covered orb spins behind its cover: the ghost, glow and flash stay neutral.
      local covered = self.hid[i] ~= nil
      if i == self.heldCell and self.ghost then ns.OrbArt.Apply(self.ghost, covered and "hidden" or nxt) end
      if orb == self.held then
        orb.glow:SetVertexColor(ns.OrbArt.Glow(covered and "hidden" or nxt))
      elseif k > 0.2 and not covered and not self.cloud[i] then
        local r, g, b = ns.OrbArt.Glow(nxt)
        self:_tween(0.18 * k, function(p)
          orb.flash:SetVertexColor(r, g, b)
          orb.flash:SetAlpha(0.7 * (1 - p))
        end, function()
          orb.flash:SetAlpha(0)
          orb.flash:SetVertexColor(1, 1, 1)
        end, 0, true)
      end
    end
  end
end

-- An enemy puts spinners on `cells` for `turns` moves: the rings fade in.
function View:PlaySpin(cells, turns)
  local k = animK()
  self.spinAnim = self.spinAnim or {}
  for n, i in ipairs(cells or {}) do
    local was = self.spin[i]
    self.spin[i] = max(was or 0, turns or 1)
    local sc = self:_spinCell(i)
    sc.count:SetText(string.format("%d", self.spin[i]))
    if not was and k > 0.2 then
      sc.tex:SetAlpha(0)
      sc.tex:Show()
      sc.count:Hide()
      self.spinAnim[i] = self:_tween(0.25 * k, function(p) sc.tex:SetAlpha(min(1, p * 1.4)) end, function()
        self.spinAnim[i] = nil
        self:_paintSpin()
      end, (n - 1) * 0.04 * k, true)
    else
      sc.tex:SetAlpha(1)
      sc.tex:Show()
      sc.count:Show()
    end
  end
  self:_wake()
end

-- One move passed: `left` = { {cell, turns} } still spinning, `gone` = cells that stopped.
function View:TickSpin(left, gone)
  local k = animK()
  for _, d in ipairs(left or {}) do
    if d.cell then
      self.spin[d.cell] = d.turns
      local sc = self:_spinCell(d.cell)
      sc.count:SetText(string.format("%d", d.turns or 0))
    end
  end
  for _, i in ipairs(gone or {}) do
    self.spin[i] = nil
    local sc = self.spinCells[i]
    if sc then
      sc.count:Hide()
      if k > 0.2 then
        self.spinAnim = self.spinAnim or {}
        self.spinAnim[i] = self:_tween(0.25 * k, function(p) sc.tex:SetAlpha(1 - p) end, function()
          self.spinAnim[i] = nil
          self:_paintSpin()
        end, 0, true)
      else
        sc.tex:Hide()
      end
    end
  end
  self:_wake()
end

------------------------------------------------------------------------ hidden orbs

-- An enemy covers `cells` for `turns` moves: each sprite swaps to the cover with a violet flash (the flash never shows the colour).
function View:PlayHide(cells, turns)
  local k = animK()
  for n, i in ipairs(cells or {}) do
    self.hid[i] = turns or 1
    local orb = self.orbs[i]
    if orb then
      if k > 0.2 then
        local x, y = self:CellCenter(i)
        local delay = (n - 1) * 0.04 * k
        self:_tween(0.3 * k, function(p)
          if p > 0.4 and not orb.hiddenOn then orb:SetHidden(true) end
          orb.flash:SetVertexColor(0.7, 0.62, 0.95)
          orb.flash:SetAlpha(0.8 * (1 - p))
        end, function()
          orb:SetHidden(true)
          orb.flash:SetAlpha(0)
          orb.flash:SetVertexColor(1, 1, 1)
        end, delay, true)
        self:_sparkle(x, y, 0.7, 0.62, 0.95, self.cs * 0.9, 0.25 * max(k, 0.6), delay)
      else
        orb:SetHidden(true)
      end
    end
  end
  self:_wake()
end

-- One move passed: `left` = { {cell, turns} } still covered, `revealed` = cells whose cover came off (they show their colour now).
function View:TickHide(left, revealed)
  local k = animK()
  for _, d in ipairs(left or {}) do
    if d.cell and self.cells[d.cell] ~= nil then self.hid[d.cell] = d.turns end
  end
  for _, i in ipairs(revealed or {}) do
    self.hid[i] = nil
    local orb = self.orbs[i]
    if orb then
      orb:SetHidden(false)
      if k > 0.2 then
        local x, y = self:CellCenter(i)
        local r, g, b = ns.OrbArt.Glow(self.cells[i])
        self:_sparkle(x, y, r, g, b, self.cs * 0.9, 0.25 * max(k, 0.6), 0)
      end
    end
  end
  self:_wake()
end

------------------------------------------------------------------------ clouds

function View:_buildCloud(level)
  local f = CreateFrame("Frame", nil, self.frame)
  f:SetAllPoints(self.frame)
  f:SetFrameLevel(level)
  self.cloudLayer = f
  self.cloudCells = {}
  self.cloudAnim = {}
  self.cloudCount = f:CreateFontString(nil, "OVERLAY")
  self.cloudCount:SetFont(FONT, 16, "THICKOUTLINE")
  self.cloudCount:SetTextColor(0.25, 0.28, 0.4)
  self.cloudCount:Hide()
end

function View:_cloudCell(i)
  local cc = self.cloudCells[i]
  if cc then return cc end
  local cs = self.cs
  local c = (i - 1) % self.cols + 1
  local r = math.floor((i - 1) / self.cols) + 1
  cc = self.cloudLayer:CreateTexture(nil, "ARTWORK")
  cc:SetTexture(ns.OrbArt.Media("cloud"))
  -- The tile wraps at its edges, so mirroring it by cell breaks up the repeat without making seams.
  local x0, x1 = (c % 2 == 0) and 1 or 0, (c % 2 == 0) and 0 or 1
  local y0, y1 = (r % 2 == 0) and 1 or 0, (r % 2 == 0) and 0 or 1
  cc:SetTexCoord(x0, x1, y0, y1)
  cc:SetPoint("TOPLEFT", self.cloudLayer, "TOPLEFT", (c - 1) * cs, -(r - 1) * cs)
  cc:SetSize(cs, cs)
  cc:Hide()
  self.cloudCells[i] = cc
  return cc
end

-- The one number on a cloud: its moves left, in the corner of the first (lowest) covered cell.
function View:_paintCloudCount()
  local first
  for i in pairs(self.cloud) do if not first or i < first then first = i end end
  if not first then
    self.cloudCount:Hide()
    return
  end
  local cs = self.cs
  local c = (first - 1) % self.cols + 1
  local r = math.floor((first - 1) / self.cols) + 1
  self.cloudCount:ClearAllPoints()
  self.cloudCount:SetPoint("TOPLEFT", self.cloudLayer, "TOPLEFT", (c - 1) * cs + 5, -(r - 1) * cs - 4)
  self.cloudCount:SetText(string.format("%d", self.cloud[first]))
  self.cloudCount:Show()
end

-- Draws every cell's cloud from the model (cells with a running animation keep it).
function View:_paintCloud()
  if not self.cloudCells then return end
  for i = 1, self.cols * self.rows do
    local anim = self.cloudAnim[i]
    if not (anim and not anim.dead) then
      if self.cloud[i] then
        local cc = self:_cloudCell(i)
        cc:SetAlpha(1)
        cc:Show()
      elseif self.cloudCells[i] then
        self.cloudCells[i]:Hide()
      end
    end
  end
  self:_paintCloudCount()
end

-- An enemy covers `cells` with cloud for `turns` moves: the tiles drift in.
function View:PlayCloud(cells, turns)
  local k = animK()
  for n, i in ipairs(cells or {}) do
    local was = self.cloud[i]
    self.cloud[i] = max(was or 0, turns or 1)
    local cc = self:_cloudCell(i)
    if not was and k > 0.2 then
      cc:SetAlpha(0)
      cc:Show()
      self.cloudAnim[i] = self:_tween(0.35 * k, function(p) cc:SetAlpha(min(1, p * 1.3)) end, function()
        self.cloudAnim[i] = nil
        self:_paintCloud()
      end, (n - 1) * 0.03 * k, true)
    else
      cc:SetAlpha(1)
      cc:Show()
    end
  end
  self:_paintCloudCount()
  self:_wake()
end

-- One move passed: `left` = { {cell, turns} } still clouded, `gone` = cells that cleared.
function View:TickCloud(left, gone)
  local k = animK()
  for _, d in ipairs(left or {}) do
    if d.cell then self.cloud[d.cell] = d.turns end
  end
  for _, i in ipairs(gone or {}) do
    self.cloud[i] = nil
    local cc = self.cloudCells[i]
    if cc then
      if k > 0.2 then
        self.cloudAnim[i] = self:_tween(0.35 * k, function(p) cc:SetAlpha(1 - p) end, function()
          self.cloudAnim[i] = nil
          self:_paintCloud()
        end, 0, true)
      else
        cc:Hide()
      end
    end
  end
  self:_paintCloudCount()
  self:_wake()
end
