local ADDON, ns = ...
-- BoardView, part 2: the board mechanics' presentation (docs/DESIGN.md, "Board mechanics").
--   Rising Water: self.flood[i] = turns. A water overlay per cell on its own layer, above the orbs and
--   below the effects and the held orb, so a dragged orb shows normally over the water and the orbs
--   under it read as submerged. The turn count sits in the cell's lower right corner.
--   Locked orbs: self.lock[i] = true. A steel ring and a padlock on the orb sprite (UI/OrbArt.lua: orb:SetLocked), so the
--   lock travels with the orb through swaps and falls. The wall itself lives in BoardView (_beginDrag, the tracker).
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
  self.flood, self.meta, self.lock, self.dim, self.tape, self.spin, self.hid = {}, {}, {}, {}, {}, {}, {}
  self.cloud = {}
  for i, e in pairs(type(board.fx) == "table" and board.fx or {}) do
    if type(e) == "table" and e.kind == "flooded" then self.flood[i] = e.turns end
  end
  for i, m in pairs(type(board.meta) == "table" and board.meta or {}) do
    if type(m) == "table" and board.cells[i] == "bomb" then self.meta[i] = m.fuse end
  end
  for i, turns in pairs(type(board.tape) == "table" and board.tape or {}) do
    if type(turns) == "number" then self.tape[i] = turns end
  end
  for i, turns in pairs(type(board.cloud) == "table" and board.cloud or {}) do
    if type(turns) == "number" then self.cloud[i] = turns end
  end
  for i, turns in pairs(type(board.spin) == "table" and board.spin or {}) do
    if type(turns) == "number" then self.spin[i] = turns end
  end
  for i, m in pairs(type(board.mods) == "table" and board.mods or {}) do
    if type(m) == "table" and m.lock and board.cells[i] ~= nil then self.lock[i] = true end
    if type(m) == "table" and m.unmatchable and board.cells[i] ~= nil then self.dim[i] = m.unmatchable end
    if type(m) == "table" and m.hidden and board.cells[i] ~= nil then self.hid[i] = m.hidden end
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
    if self.tape[i] ~= (board.tape and board.tape[i] or nil) then return false end
    if self.spin[i] ~= (board.spin and board.spin[i] or nil) then return false end
    if self.cloud[i] ~= (board.cloud and board.cloud[i] or nil) then return false end
    local o = board.mods and board.mods[i]
    if (self.lock[i] or false) ~= ((type(o) == "table" and o.lock and board.cells[i] ~= nil) and true or false) then return false end
    if self.dim[i] ~= ((type(o) == "table" and board.cells[i] ~= nil) and o.unmatchable or nil) then return false end
    if self.hid[i] ~= ((type(o) == "table" and board.cells[i] ~= nil) and o.hidden or nil) then return false end
  end
  return true
end

-- The orb modifiers the view shows, in board.mods shape, for Board.findCombos on the view's cells (live combo count):
-- dimmed orbs never count there either.
function View:GetMods()
  local mods
  for i, turns in pairs(self.dim) do
    mods = mods or {}
    mods[i] = { unmatchable = turns }
  end
  -- A covered orb's colour (hidden, or under a cloud) is not the player's to know: the live count leaves it out (so it can only undercount).
  for i in pairs(self.hid) do
    mods = mods or {}
    mods[i] = mods[i] or { unmatchable = 1 }
  end
  for i in pairs(self.cloud) do
    mods = mods or {}
    mods[i] = mods[i] or { unmatchable = 1 }
  end
  return mods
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
  wc.count:SetFont(FONT, 16, "THICKOUTLINE")
  wc.count:SetPoint("BOTTOMRIGHT", self.waterLayer, "TOPLEFT", c * cs - 5, -r * cs + 4)
  wc.count:SetTextColor(1, 1, 1)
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

------------------------------------------------------------------------ locked orbs

function View:IsLocked(i)
  return (self.lock[i] and self.cells[i] ~= nil) and true or false
end

-- The held orb never rides over a locked orb. The line from the centre of the tracker's cell to the cursor is cut where it
-- first enters a locked cell (a slab test against the cell's rectangle), so the orb stops at the lock's edge like it stops
-- at the board edge; a line that does not cross a lock leaves the point as it is.
function View:IsWall(i)
  return self:IsLocked(i) or self.tape[i] ~= nil
end

function View:_wallClamp(x, y)
  if (next(self.lock) == nil and next(self.tape) == nil) or not self.tracker then return x, y end
  local cs = self.cs
  local cx, cy = self:CellCenter(self.tracker.cell)
  local dx, dy = x - cx, y - cy
  if dx == 0 and dy == 0 then return x, y end
  local best = 1
  local walls = {}
  for i in pairs(self.lock) do walls[#walls + 1] = i end
  for i in pairs(self.tape) do walls[#walls + 1] = i end
  for _, i in ipairs(walls) do
    if self:IsWall(i) then
      local l = ((i - 1) % self.cols) * cs
      local t = math.floor((i - 1) / self.cols) * cs
      local t0, t1 = 0, 1
      local hit = true
      for axis = 1, 2 do
        local p, d, lo = cx, dx, l
        if axis == 2 then p, d, lo = cy, dy, t end
        if d == 0 then
          if p < lo or p > lo + cs then hit = false end
        else
          local ta, tb = (lo - p) / d, (lo + cs - p) / d
          if ta > tb then ta, tb = tb, ta end
          if ta > t0 then t0 = ta end
          if tb < t1 then t1 = tb end
        end
      end
      if hit and t0 <= t1 and t0 < best then best = t0 end
    end
  end
  if best < 1 then return cx + dx * best, cy + dy * best end
  return x, y
end

-- Replaces the lock map (a set of cells) and repaints the padlocks, no animation. After a reroll, which drops every lock.
function View:SetLocks(set)
  self.lock = {}
  for i, v in pairs(set or {}) do if v then self.lock[i] = true end end
  for i = 1, self.cols * self.rows do
    local orb = self.orbs[i]
    if orb then orb:SetLocked(self.lock[i]) end
  end
end

-- Locks close on `cells` (an enemy's lock): the model takes them now, each padlock snaps on with a steel flash.
function View:PlayLock(cells)
  local k = animK()
  for n, i in ipairs(cells or {}) do
    self.lock[i] = true
    local orb = self.orbs[i]
    if orb then
      orb:SetLocked(true)
      if k > 0.2 then
        local x, y = self:CellCenter(i)
        local size = self.orbSize
        local delay = (n - 1) * 0.04 * k
        -- The padlock drops in big and settles while a steel flash fades.
        self:_tween(0.28 * k, function(p)
          local s = 1 + 1.2 * (1 - p) * (1 - p)
          orb.lockIcon:SetSize(size * 0.5 * s, size * 0.5 * s)
          orb.flash:SetVertexColor(0.8, 0.85, 1)
          orb.flash:SetAlpha(0.8 * (1 - p))
        end, function()
          orb.lockIcon:SetSize(size * 0.5, size * 0.5)
          orb.flash:SetAlpha(0)
          orb.flash:SetVertexColor(1, 1, 1)
        end, delay, true)
        self:_sparkle(x, y, 0.8, 0.85, 1, self.cs * 0.9, 0.25 * max(k, 0.6), delay)
      end
    end
  end
  self:_wake()
end

-- Locks come off `cells` (an unlock effect): each padlock goes with a warm sparkle.
function View:PlayUnlock(cells)
  local k = animK()
  for n, i in ipairs(cells or {}) do
    self.lock[i] = nil
    local orb = self.orbs[i]
    if orb then
      orb:SetLocked(false)
      if k > 0.2 then
        local x, y = self:CellCenter(i)
        self:_sparkle(x, y, 1, 0.9, 0.55, self.cs * 1.0, 0.3 * max(k, 0.6), (n - 1) * 0.03 * k)
      end
    end
  end
  self:_wake()
end

-- A matched locked orb loses its padlock as it pops (the orb sprite is on its way out).
function View:_breakLock(orb, i)
  orb:SetLocked(false)
  if animK() > 0.2 then
    local x, y = self:CellCenter(i)
    self:_sparkle(x, y, 1, 0.85, 0.45, self.cs * 1.2, 0.3, 0.02)
  end
end

-- Pressing a locked orb: a quick sideways shake, so it is clear the orb is held fast.
function View:_lockedBump(cell)
  local orb = self.orbs[cell]
  if not orb then return end
  if ns.Sound and ns.Sound.Play then ns.Sound.Play("click") end
  local k = animK()
  if k <= 0.2 then return end
  local x0, y0 = self:CellCenter(cell)
  if orb.tween then orb.tween.dead = true end
  local w
  w = self:_tween(0.22 * k, function(p)
    local dx = math.sin(p * math.pi * 4) * 5 * (1 - p)
    orb:ClearAllPoints()
    orb:SetPoint("CENTER", self.clip, "TOPLEFT", x0 + dx, -y0)
    orb.x, orb.y = x0 + dx, y0
  end, function()
    orb:ClearAllPoints()
    orb:SetPoint("CENTER", self.clip, "TOPLEFT", x0, -y0)
    orb.x, orb.y = x0, y0
    if orb.tween == w then orb.tween = nil end
  end, 0, true)
  orb.tween = w
  self:_wake()
end

------------------------------------------------------------------------ dimmed orbs

-- Replaces every per-orb modifier the view draws (locks and dimmings), no animation. After a reroll, which drops them all.
function View:ClearOrbMods()
  self.dim = {}
  self.hid = {}
  self:SetLocks({})
  for i = 1, self.cols * self.rows do
    local orb = self.orbs[i]
    if orb then orb:SetDim(nil); orb:SetHidden(false) end
  end
end

-- An enemy dims `cells` for `turns` moves: each orb darkens with a cold flash.
function View:PlayDim(cells, turns)
  local k = animK()
  for n, i in ipairs(cells or {}) do
    self.dim[i] = turns or 1
    local orb = self.orbs[i]
    if orb then
      orb:SetDim(turns or 1)
      if k > 0.2 then
        local x, y = self:CellCenter(i)
        local delay = (n - 1) * 0.04 * k
        self:_tween(0.3 * k, function(p)
          orb.flash:SetVertexColor(0.55, 0.7, 1)
          orb.flash:SetAlpha(0.8 * (1 - p))
        end, function()
          orb.flash:SetAlpha(0)
          orb.flash:SetVertexColor(1, 1, 1)
        end, delay, true)
        self:_sparkle(x, y, 0.6, 0.78, 1, self.cs * 0.9, 0.25 * max(k, 0.6), delay)
      end
    end
  end
  self:_wake()
end

-- One move passed: `left` = { {cell, turns} } still dimmed (their numbers drop), `gone` = cells that are back to normal.
function View:TickDims(left, gone)
  local k = animK()
  for _, d in ipairs(left or {}) do
    if d.cell and self.cells[d.cell] ~= nil then
      self.dim[d.cell] = d.turns
      local orb = self.orbs[d.cell]
      if orb then orb:SetDim(d.turns) end
    end
  end
  for _, i in ipairs(gone or {}) do
    self.dim[i] = nil
    local orb = self.orbs[i]
    if orb then
      orb:SetDim(nil)
      if k > 0.2 then
        local x, y = self:CellCenter(i)
        self:_sparkle(x, y, 1, 0.95, 0.75, self.cs * 0.9, 0.25 * max(k, 0.6), 0)
      end
    end
  end
  self:_wake()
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
      if i == self.heldCell and self.ghost then ns.OrbArt.Apply(self.ghost, nxt) end
      if orb == self.held then
        orb.glow:SetVertexColor(ns.OrbArt.Glow(nxt))
      elseif k > 0.2 then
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
