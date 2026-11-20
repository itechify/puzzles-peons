local ADDON, ns = ...
-- BoardView, part 2: the board mechanics' presentation (docs/DESIGN.md, "Board mechanics").
--   Rising Water: self.flood[i] = turns. A water overlay per cell on its own layer, above the orbs and
--   below the effects and the held orb, so a dragged orb shows normally over the water and the orbs
--   under it read as submerged. The turn count sits in the cell's lower right corner.
--   Volatile Bombs: self.meta[i] = fuse. The number is a FontString on the orb sprite (UI/OrbArt.lua),
--   so it moves with the orb through the drag, falls and swaps without any bookkeeping here.
-- Water animations are cosmetic (they never hold onDone or the input); _layout repaints the water from
-- the model, so a skipped presentation always ends on the committed board.

local View = ns.BoardView._View
local max, min = math.max, math.min

local FONT = (GameFontNormal and GameFontNormal.GetFont and GameFontNormal:GetFont()) or "Fonts\\FRIZQT__.TTF"
local WATER_ALPHA = 0.9
local RISE, RECEDE = 0.35, 0.4   -- seconds at full animation

local function animK()
  local db = ns.db
  local a = db and db.settings and db.settings.anim
  local K = ns.Theme and ns.Theme.ANIM or { full = 1, reduced = 0.6, minimal = 0.15 }
  return K[a or "full"] or 1
end

------------------------------------------------------------------------ model

-- Reads board.fx / board.meta (a board table or a deserialized string) into the view's maps.
function View:_readMaps(board)
  self.flood, self.meta = {}, {}
  for i, e in pairs(type(board.fx) == "table" and board.fx or {}) do
    if type(e) == "table" and e.kind == "flooded" then self.flood[i] = e.turns end
  end
  for i, m in pairs(type(board.meta) == "table" and board.meta or {}) do
    if type(m) == "table" and board.cells[i] == "bomb" then self.meta[i] = m.fuse end
  end
end

function View:_sameMaps(board)
  local n = self.cols * self.rows
  for i = 1, n do
    local e = board.fx and board.fx[i]
    local turns = (type(e) == "table" and e.kind == "flooded") and e.turns or nil
    if self.flood[i] ~= turns then return false end
    local m = board.meta and board.meta[i]
    if self.meta[i] ~= (type(m) == "table" and m.fuse or nil) then return false end
  end
  return true
end

-- The flooded cells in board.fx shape, for Board.findCombos on the view's cells (live combo count).
function View:GetFx()
  local fx
  for i, turns in pairs(self.flood) do
    fx = fx or {}
    fx[i] = { kind = "flooded", turns = turns }
  end
  return fx
end

------------------------------------------------------------------------ water

function View:_buildWater(level)
  local w = CreateFrame("Frame", nil, self.frame)
  w:SetAllPoints(self.frame)
  w:SetFrameLevel(level)
  self.waterLayer = w
  self.water = {}
  self.waterAnim = {}
end

function View:_waterCell(i)
  local wc = self.water[i]
  if wc then return wc end
  local cs = self.cs
  local c = (i - 1) % self.cols + 1
  local r = math.floor((i - 1) / self.cols) + 1
  wc = {}
  wc.tex = self.waterLayer:CreateTexture(nil, "ARTWORK")
  wc.tex:SetTexture(ns.OrbArt.Media("water"))
  wc.tex:SetPoint("BOTTOMLEFT", self.waterLayer, "TOPLEFT", (c - 1) * cs, -r * cs)
  wc.tex:SetSize(cs, cs)
  wc.count = self.waterLayer:CreateFontString(nil, "OVERLAY")
  wc.count:SetFont(FONT, 13, "OUTLINE")
  wc.count:SetPoint("BOTTOMRIGHT", self.waterLayer, "TOPLEFT", c * cs - 5, -r * cs + 4)
  wc.count:SetTextColor(0.75, 0.92, 1)
  wc.tex:Hide()
  wc.count:Hide()
  self.water[i] = wc
  return wc
end

-- Shows cell i's water at `frac` of its height (from the bottom) and alpha a.
function View:_setWater(i, frac, a)
  local wc = self:_waterCell(i)
  if frac <= 0.001 or a <= 0.001 then
    wc.tex:Hide()
    return
  end
  wc.tex:SetHeight(max(1, self.cs * frac))
  wc.tex:SetTexCoord(0, 1, 1 - frac, 1)
  wc.tex:SetAlpha(a)
  wc.tex:Show()
end

-- Draws every cell's water from the model (cells with a running animation keep it).
function View:_paintWater()
  if not self.water then return end
  for i = 1, self.cols * self.rows do
    local anim = self.waterAnim[i]
    if not (anim and not anim.dead) then
      local turns = self.flood[i]
      if turns then
        self:_setWater(i, 1, WATER_ALPHA)
        local wc = self:_waterCell(i)
        wc.count:SetText(string.format("%d", turns))
        wc.count:Show()
      elseif self.water[i] then
        self.water[i].tex:Hide()
        self.water[i].count:Hide()
      end
    end
  end
end

-- Water rises on `cells` (an enemy's flood): the model takes `turns`, the overlay fills from the bottom.
function View:PlayFlood(cells, turns)
  local k = animK()
  for n, i in ipairs(cells or {}) do
    local was = self.flood[i]
    self.flood[i] = max(was or 0, turns or 1)
    local wc = self:_waterCell(i)
    wc.count:SetText(string.format("%d", self.flood[i]))
    wc.count:Show()
    if not was then
      self:_setWater(i, 0, 0)
      local delay = (n - 1) * 0.02 * k
      self.waterAnim[i] = self:_tween(RISE * k, function(p)
        local e = 1 - (1 - p) * (1 - p)
        self:_setWater(i, e, WATER_ALPHA * min(1, p * 2))
      end, function()
        self.waterAnim[i] = nil
        self:_paintWater()
      end, delay, true)
    end
  end
  self:_wake()
end

-- Water drains away from `cells` (the flood receded, or a skill drained it).
function View:_recede(cells)
  local k = animK()
  for _, i in ipairs(cells or {}) do
    if self.flood[i] then
      self.flood[i] = nil
      local wc = self:_waterCell(i)
      wc.count:Hide()
      self.waterAnim[i] = self:_tween(RECEDE * k, function(p)
        self:_setWater(i, 1 - p * p, WATER_ALPHA * (1 - p * 0.6))
      end, function()
        self.waterAnim[i] = nil
        self:_paintWater()
      end, 0, true)
      if k > 0.2 then
        local x, y = self:CellCenter(i)
        self:_sparkle(x, y + self.cs * 0.3, 0.5, 0.8, 1, self.cs * 0.7, 0.3 * max(k, 0.6), 0.05)
      end
    end
  end
end

-- One turn passed for the water: counts go down (flooded = { {cell, turns} }), `receded` cells dry.
function View:PlayFloodTick(flooded, receded)
  for _, f in ipairs(flooded or {}) do
    if f.cell then
      self.flood[f.cell] = f.turns
      local wc = self:_waterCell(f.cell)
      wc.count:SetText(string.format("%d", f.turns or 0))
      wc.count:Show()
    end
  end
  self:_recede(receded)
  self:_wake()
end

function View:PlayDrain(cells)
  self:_recede(cells)
  self:_wake()
end

------------------------------------------------------------------------ bombs

-- New fuse counts after a turn (list = { {cell, fuse} }): each bomb flashes as its number changes.
function View:SetFuses(list)
  local k = animK()
  for _, f in ipairs(list or {}) do
    local i = f.cell
    if i and self.cells[i] == "bomb" then
      self.meta[i] = f.fuse
      local orb = self.orbs[i]
      if orb then
        orb:SetFuse(f.fuse)
        if k > 0.2 then
          local urgent = (f.fuse or 0) <= 1
          orb.flash:SetVertexColor(1, urgent and 0.35 or 0.7, urgent and 0.2 or 0.3)
          self:_tween(0.3 * k, function(p) orb.flash:SetAlpha(0.7 * (1 - p)) end,
            function() orb.flash:SetAlpha(0); orb.flash:SetVertexColor(1, 1, 1) end, 0, true)
        end
      end
    end
  end
  self:_wake()
end

-- Bombs going off: a hot flash on each cell, then each one turns to Blight. Returns seconds.
function View:PlayExplode(cells, onDone)
  local t = self:PlayChanged(cells, "blight", onDone)
  local k = animK()
  for _, i in ipairs(cells or {}) do
    self.meta[i] = nil
    local x, y = self:CellCenter(i)
    self:_sparkle(x, y, 1, 0.55, 0.15, self.cs * 2.0, 0.45 * max(k, 0.6), 0)
    if k > 0.2 then
      self:_sparkle(x, y, 1, 0.95, 0.7, self.cs * 1.1, 0.3 * max(k, 0.6), 0.04)
    end
  end
  return t
end
