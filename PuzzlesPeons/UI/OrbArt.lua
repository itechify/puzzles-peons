local ADDON, ns = ...
-- Orb textures. Custom art lives in Media\Orbs\<type>.tga (made by tools/art/make_orbs.py);
-- the spell icon in ns.Orbs.info[t].icon is the fallback (db.settings.orbStyle == "icons", or a
-- type without custom art).
--
--   OrbArt.Apply(texture, t)          -- set a texture region to orb type t
--   OrbArt.Media(name)                -- full path of a shared effect texture (glow, ring, flash, ...)
--   OrbArt.Color(t) / OrbArt.Glow(t)  -- r, g, b of the orb colour / glow colour
--   OrbArt.CreateOrb(parent, size)    -- a pooled-friendly orb widget (Frame) with art, glow, shadow, flash
--   orb:SetFuse(n)                    -- Volatile Bombs: the fuse count drawn on the orb (nil hides it);
--                                        at 1 a red ring pulses (an AnimationGroup: no OnUpdate)
--   orb:SetLocked(bool)               -- Locked orbs: a steel ring and a padlock on the orb's lower right
--   orb:SetHidden(bool)               -- Hidden orbs: the cover art replaces the orb's own (its colour, glow and fuse never show)
--   orb:SetDim(turns|nil)             -- Dimmed (unmatchable) orbs: a darkened orb with the turns left drawn at its foot
--   orb:SetPlus(bool)                 -- Enhanced orbs: a gold sparkle on the orb's upper left

local OrbArt = {}
ns.OrbArt = OrbArt

local function mediaRoot()
  local base = (ns.Theme and ns.Theme.MEDIA) or "Interface\\AddOns\\PuzzlesPeons\\Media\\"
  return base .. "Orbs\\"
end

-- Types that have custom art.
OrbArt.CUSTOM = { fire = true, frost = true, nature = true, holy = true, shadow = true, heal = true, blight = true,
  bomb = true, poison = true, hidden = true }

-- The client's standard font (follows font-replacing UI skins), else Friz Quadrata.
local FONT = (GameFontNormal and GameFontNormal.GetFont and GameFontNormal:GetFont()) or "Fonts\\FRIZQT__.TTF"

function OrbArt.Media(name)
  return mediaRoot() .. name
end

local function info(t)
  return ns.Orbs and ns.Orbs.info and ns.Orbs.info[t]
end

function OrbArt.Color(t)
  local i = info(t)
  local c = i and i.color or { 1, 1, 1 }
  return c[1], c[2], c[3]
end

function OrbArt.Glow(t)
  local i = info(t)
  local c = i and (i.glow or i.color) or { 1, 1, 1 }
  return c[1], c[2], c[3]
end

local function useIcons()
  local db = ns.db
  return db and db.settings and db.settings.orbStyle == "icons"
end

-- Sets `tex` to show orb type `t`. Returns true when custom art was used.
function OrbArt.Apply(tex, t)
  if not t then
    tex:SetTexture(nil)
    return false
  end
  if OrbArt.CUSTOM[t] and not useIcons() then
    tex:SetTexture(mediaRoot() .. t)
    tex:SetTexCoord(0, 1, 0, 1)
    tex:SetVertexColor(1, 1, 1)
    return true
  end
  local i = info(t)
  tex:SetTexture(i and i.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  tex:SetVertexColor(1, 1, 1)
  return false
end

-- Orb widget: a Frame so it can be moved, raised and faded as one piece.
--   orb.art, orb.glow (ADD, hidden by default), orb.shadow (hidden), orb.flash (ADD, alpha 0)
--   orb:SetType(t), orb:SetOrbSize(px), orb.type
local OrbMixin = {}

function OrbMixin:SetType(t)
  self.type = t
  if t ~= "bomb" then self:SetFuse(nil) end
  -- A covered orb draws the cover and the cover's glow: nothing on screen depends on its real type.
  local shown = self.hiddenOn and "hidden" or t
  local custom = OrbArt.Apply(self.art, shown)
  if custom then
    self.iconRing:Hide()
  else
    self.iconRing:Show()
  end
  if self.hiddenOn then self.fuse:Hide(); self.urgent:Hide() end
  local r, g, b = OrbArt.Glow(shown)
  self.glow:SetVertexColor(r, g, b)
  self.flash:SetVertexColor(1, 1, 1)
  if self.dimN then self:_paintDim() end
end

-- Sets the drawn size (the frame itself is resized; never use SetScale on positioned orbs).
function OrbMixin:SetOrbSize(px)
  self.size = px
  self:SetSize(px, px)
  self.art:SetSize(px * 0.94, px * 0.94)
  self.iconRing:SetSize(px * 0.98, px * 0.98)
  self.glow:SetSize(px * 1.7, px * 1.7)
  self.shadow:SetSize(px * 1.05, px * 1.05)
  self.flash:SetSize(px * 1.5, px * 1.5)
  self.urgent:SetSize(px * 1.12, px * 1.12)
  self.lockRing:SetSize(px * 1.02, px * 1.02)
  self.lockIcon:SetSize(px * 0.5, px * 0.5)
  self.lockIcon:ClearAllPoints()
  self.lockIcon:SetPoint("CENTER", self, "CENTER", px * 0.25, -px * 0.25)
  self.plusIcon:SetSize(px * 0.46, px * 0.46)
  self.plusIcon:ClearAllPoints()
  self.plusIcon:SetPoint("CENTER", self, "CENTER", -px * 0.26, px * 0.26)
end

-- Enhanced orbs (Core/Board.lua, the "plus" modifier): a gold four-point sparkle (Media\Orbs\plus) on the orb's
-- upper left, clear of the padlock (lower right) and the fuse number (centre). It travels with the sprite.
function OrbMixin:SetPlus(on)
  on = on and true or false
  if self.plus == on then return end
  self.plus = on
  -- A covered orb (Hidden orbs) shows no sparkle: that would say more about it than the cover allows.
  self.plusIcon:SetShown(on and not self.hiddenOn)
end

-- Locked orbs (Core/Board.lua, the "lock" modifier): a steel ring round the orb and a padlock (Media\Orbs\lock,
-- drawn by tools/art/make_orbs.py) on its lower right, so the orb's own symbol stays readable. Cosmetic: it
-- travels with the sprite, which is how a lock follows its orb through swaps and falls.
function OrbMixin:SetLocked(on)
  on = on and true or false
  if self.locked == on then return end
  self.locked = on
  self.lockRing:SetShown(on)
  self.lockIcon:SetShown(on)
end

-- Hidden orbs (Core/Board.lua, the "hidden" modifier): the sprite draws the cover instead of its type. Turning it off puts the real
-- type back (the fuse of a bomb too).
function OrbMixin:SetHidden(on)
  on = on and true or false
  if (self.hiddenOn or false) == on then return end
  self.hiddenOn = on
  self.plusIcon:SetShown((self.plus and not on) and true or false)
  if self.type then
    self:SetType(self.type)
    if not on and self.type == "bomb" and self.fuseN then
      local n = self.fuseN
      self.fuseN = nil
      self:SetFuse(n)
    end
  end
end

-- Dimmed orbs (Core/Board.lua, the "unmatchable" modifier): the art darkens and fades, and the turns left sit at the
-- orb's foot. Cosmetic and per sprite, so it travels with the orb like a fuse or a padlock.
function OrbMixin:_paintDim()
  local on = self.dimN ~= nil
  if on then
    self.art:SetVertexColor(0.42, 0.44, 0.55)
    self.art:SetAlpha(0.62)
  else
    self.art:SetVertexColor(1, 1, 1)
    self.art:SetAlpha(1)
  end
  if self.dimText then
    if on then
      self.dimText:SetText(string.format("%d", math.floor(self.dimN)))
      self.dimText:Show()
    else
      self.dimText:Hide()
    end
  end
end

function OrbMixin:SetDim(n)
  n = tonumber(n)
  if n and n <= 0 then n = nil end
  if self.dimN == n then return end
  self.dimN = n
  -- OrbArt.Apply resets the vertex colour, so a dimmed orb repaints after every SetType (see there).
  self:_paintDim()
end

-- The fuse count on a bomb (nil or 0 hides it). Fuse 1 is the last move: red number, pulsing ring.
function OrbMixin:SetFuse(n)
  n = tonumber(n)
  if self.hiddenOn then
    -- A covered bomb shows no number and no pulse; the count is kept so uncovering draws it.
    self.fuseN = (n and n > 0) and n or nil
    self.fuse:Hide()
    self.urgent:Hide()
    if self.urgentAnim then self.urgentAnim:Stop() end
    return
  end
  if not n or n <= 0 then
    if self.fuseN ~= nil then
      self.fuseN = nil
      self.fuse:Hide()
      self.urgent:Hide()
      if self.urgentAnim then self.urgentAnim:Stop() end
    end
    return
  end
  if self.fuseN == n then
    -- Same number (e.g. a re-layout after the window was hidden): make sure the last-move pulse runs.
    if n <= 1 and self.urgentAnim and not self.urgentAnim:IsPlaying() then self.urgentAnim:Play() end
    return
  end
  self.fuseN = n
  self.fuse:SetText(string.format("%d", math.floor(n)))
  self.fuse:Show()
  if n <= 1 then
    self.fuse:SetTextColor(1, 0.35, 0.25)
    self.urgent:Show()
    if self.urgentAnim then self.urgentAnim:Play() end
  else
    self.fuse:SetTextColor(1, 0.92, 0.7)
    self.urgent:Hide()
    if self.urgentAnim then self.urgentAnim:Stop() end
  end
end

function OrbArt.CreateOrb(parent, size)
  local f = CreateFrame("Frame", nil, parent)
  for k, v in pairs(OrbMixin) do f[k] = v end
  f:EnableMouse(false)

  f.shadow = f:CreateTexture(nil, "BACKGROUND", nil, 0)
  f.shadow:SetTexture(OrbArt.Media("dropshadow"))
  f.shadow:SetPoint("CENTER", f, "CENTER", 3, -5)
  f.shadow:Hide()

  f.glow = f:CreateTexture(nil, "BACKGROUND", nil, 1)
  f.glow:SetTexture(OrbArt.Media("glow"))
  f.glow:SetBlendMode("ADD")
  f.glow:SetPoint("CENTER")
  f.glow:Hide()

  f.art = f:CreateTexture(nil, "ARTWORK")
  f.art:SetPoint("CENTER")

  -- Ring drawn over icon fallbacks so they still read as round orbs.
  f.iconRing = f:CreateTexture(nil, "ARTWORK", nil, 2)
  f.iconRing:SetTexture(OrbArt.Media("ring"))
  f.iconRing:SetPoint("CENTER")
  f.iconRing:SetVertexColor(0.9, 0.8, 0.5, 0.9)
  f.iconRing:Hide()

  f.flash = f:CreateTexture(nil, "OVERLAY")
  f.flash:SetTexture(OrbArt.Media("flash"))
  f.flash:SetBlendMode("ADD")
  f.flash:SetPoint("CENTER")
  f.flash:SetAlpha(0)

  -- Locked orbs: a steel ring and a padlock (hidden until SetLocked).
  f.lockRing = f:CreateTexture(nil, "OVERLAY", nil, 2)
  f.lockRing:SetTexture(OrbArt.Media("ring"))
  f.lockRing:SetVertexColor(0.78, 0.82, 0.9, 0.95)
  f.lockRing:SetPoint("CENTER")
  f.lockRing:Hide()
  f.lockIcon = f:CreateTexture(nil, "OVERLAY", nil, 3)
  f.lockIcon:SetTexture(OrbArt.Media("lock"))
  f.lockIcon:Hide()
  -- Enhanced orbs: a sparkle (hidden until SetPlus).
  f.plusIcon = f:CreateTexture(nil, "OVERLAY", nil, 3)
  f.plusIcon:SetTexture(OrbArt.Media("plus"))
  f.plusIcon:Hide()

  -- Dimmed orbs: the turns left, at the orb's foot (hidden until SetDim).
  f.dimText = f:CreateFontString(nil, "OVERLAY", nil, 2)
  f.dimText:SetFont(FONT, 15, "THICKOUTLINE")
  f.dimText:SetPoint("BOTTOM", f, "BOTTOM", 0, 3)
  f.dimText:SetTextColor(0.75, 0.88, 1)
  f.dimText:Hide()

  -- Bomb fuse: a number on the orb's centre plate, and a red ring that pulses at fuse 1.
  f.urgent = f:CreateTexture(nil, "OVERLAY", nil, 1)
  f.urgent:SetTexture(OrbArt.Media("ring"))
  f.urgent:SetBlendMode("ADD")
  f.urgent:SetVertexColor(1, 0.25, 0.15)
  f.urgent:SetPoint("CENTER")
  f.urgent:Hide()
  if f.urgent.CreateAnimationGroup then
    local ag = f.urgent:CreateAnimationGroup()
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(0.25)
    a:SetToAlpha(1)
    a:SetDuration(0.35)
    ag:SetLooping("BOUNCE")
    f.urgentAnim = ag
  end
  f.fuse = f:CreateFontString(nil, "OVERLAY", nil, 2)
  f.fuse:SetFont(FONT, 22, "THICKOUTLINE")
  f.fuse:SetPoint("CENTER", f, "CENTER", 0, -1)
  f.fuse:Hide()

  f:SetOrbSize(size or 60)
  return f
end
