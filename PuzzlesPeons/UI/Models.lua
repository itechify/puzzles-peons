local ADDON, ns = ...
-- Creature models for the battle stage, with a portrait fallback.
--
--   local m = ns.Models.Create(parent, w, h [, opts])
--   m:SetCreature(assetKey, iconFallback)   -- ns.AssetIds.creatures[assetKey].display -> PlayerModel
--   m:PlayAnim(name [, loop])               -- name from ns.AssetIds.anims ("Attack1H", "CombatWound", ...)
--   m:Flash(r, g, b)                        -- quick hit flash over the model / portrait
--   m:SetDead(bool)                         -- death pose (model) or greyed portrait
--   m:SetAlpha(a)                           -- fades model and portrait together
--   m:SetFacing(radians) / m:IsPortrait()
--   m.frame                                 -- anchor this
--
-- The portrait (circular-masked icon in a gold ring) is used when there is no display ID, when the
-- model fails to load (no OnModelLoaded within MODEL_TIMEOUT and GetModelFileID() is nil/0), or when
-- db.settings.anim == "minimal".

local Models = {}
ns.Models = Models

local MODEL_TIMEOUT = 1.5

-- Anim fallbacks if AssetIds.anims lacks a name (AnimationData ids).
local ANIM_DEFAULT = {
  Stand = 0, Death = 1, Dead = 6, CombatWound = 9, AttackUnarmed = 16, Attack1H = 17, Attack2H = 18,
  SpellCastDirected = 53, SpellCastOmni = 54, BattleRoar = 55, EmoteCheer = 68, EmoteRoar = 74, Ready1H = 26, Stun = 14,
}
-- How long one-shot anims play before returning to Stand.
local ANIM_LENGTH = {
  Attack1H = 0.9, Attack2H = 1.0, AttackUnarmed = 0.9, CombatWound = 0.5, SpellCastDirected = 1.1,
  SpellCastOmni = 1.2, BattleRoar = 1.4, EmoteRoar = 1.6, EmoteCheer = 1.6, Stun = 0.8,
}

local function animId(name)
  local ids = ns.AssetIds and ns.AssetIds.anims
  return (ids and ids[name]) or ANIM_DEFAULT[name]
end

local function minimalMode()
  local db = ns.db
  return db and db.settings and db.settings.anim == "minimal"
end

local function after(t, fn)
  if C_Timer and C_Timer.After then C_Timer.After(t, fn) end
end

-- Content asset keys with no extracted display of their own borrow the closest verified model.
local ALIAS = {
  defias_evoker = "defiasConjurer", defias_overseer = "defiasThug", defias_trapper = "defiasBandit",
  dust_devil = "airElemental", edwin_vancleef = "edwinVanCleef", forsaken_gravedigger = "undertakerMordo",
  gnome_tinker = "gnome", goblin_engineer = "sneed", kobold_candlekeeper = "goldtooth",
  kobold_laborer = "koboldMiner", murloc_tidecaller = "murlocTidecaller", peon_foreman = "orcPeon",
  rhahkzor = "rhahkZor", riverpaw_brute = "riverpawGnoll", riverpaw_mystic = "gnollMystic",
  riverpaw_runt = "riverpawGnoll", stonetusk_boar = "princess",
}
Models.ALIAS = ALIAS

-- ns.AssetIds.creatures entry for an asset key; accepts snake_case keys for camelCase entries.
function Models.Entry(assetKey)
  local list = ns.AssetIds and ns.AssetIds.creatures
  if not list or not assetKey then return nil end
  if ALIAS[assetKey] and list[ALIAS[assetKey]] then return list[ALIAS[assetKey]] end
  local e = list[assetKey]
  if e then return e end
  local camel = assetKey:gsub("_(%w)", function(ch) return ch:upper() end)
  return list[camel]
end

local Widget = {}
Widget.__index = Widget

function Models.Create(parent, w, h, opts)
  opts = opts or {}
  local self = setmetatable({}, Widget)
  self.w, self.h = w, h
  self.zoom = opts.zoom or 0
  self.camScale = opts.camScale or 1.15
  self.facing = opts.facing or 0
  self.offset = opts.offset or { 0, 0, 0 }
  self.token = 0

  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(w, h)
  self.frame = f

  -- Model
  local ok, model = pcall(CreateFrame, "PlayerModel", nil, f)
  if ok and model then
    model:SetAllPoints(f)
    model:Hide()
    self.model = model
    if model.SetKeepModelOnHide then model:SetKeepModelOnHide(true) end
    if model.HasScript and model:HasScript("OnModelLoaded") then
      model:SetScript("OnModelLoaded", function() self:_onLoaded() end)
    end
    model:SetScript("OnShow", function() self:_applyCamera() end)
  end

  -- Portrait fallback: circular icon + ring, sized to the smaller side.
  local p = CreateFrame("Frame", nil, f)
  local ps = math.min(w, h, opts.portraitSize or 84)
  p:SetSize(ps, ps)
  p:SetPoint("BOTTOM", f, "BOTTOM", 0, opts.portraitOffsetY or 10)
  local bg = p:CreateTexture(nil, "BACKGROUND")
  bg:SetTexture(ns.OrbArt and ns.OrbArt.Media("glow") or nil)
  bg:SetPoint("CENTER")
  bg:SetSize(ps * 1.5, ps * 1.5)
  bg:SetVertexColor(0, 0, 0, 0.6)
  local icon = p:CreateTexture(nil, "ARTWORK")
  icon:SetPoint("CENTER")
  icon:SetSize(ps * 0.84, ps * 0.84)
  if icon.SetMask then
    -- Blizzard's own circular portrait mask (used the same way in Blizzard_EncounterJournal). The client
    -- refuses SetTexCoord on a masked texture ("Cannot set tex coords when texture has mask"), and the
    -- circle already hides the icon's square border, so masked icons are never cropped.
    icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")
  else
    icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
  end
  local ring = p:CreateTexture(nil, "OVERLAY")
  ring:SetTexture(ns.OrbArt and ns.OrbArt.Media("portrait_ring") or nil)
  ring:SetPoint("CENTER")
  ring:SetSize(ps, ps)
  p.icon, p.ring, p.bg = icon, ring, bg
  p:Hide()
  self.portrait = p

  -- Flash overlay above both (ADD glow).
  local fl = CreateFrame("Frame", nil, f)
  fl:SetAllPoints(f)
  fl:SetFrameLevel(f:GetFrameLevel() + 10)
  local flt = fl:CreateTexture(nil, "OVERLAY")
  flt:SetTexture(ns.OrbArt and ns.OrbArt.Media("glow") or nil)
  flt:SetBlendMode("ADD")
  flt:SetPoint("CENTER", f, "CENTER", 0, -h * 0.08)
  flt:SetSize(math.min(w, h) * 1.1, math.min(w, h) * 1.1)
  flt:SetAlpha(0)
  self.flashTex = flt
  self.flashFrame = fl
  return self
end

function Widget:IsPortrait() return self.usingPortrait end

function Widget:_showPortrait()
  self.usingPortrait = true
  if self.model then self.model:Hide() end
  self.portrait.icon:SetTexture(self.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  self.portrait:Show()
  self:_applyDead()
end

function Widget:_applyCamera()
  local m = self.model
  if not m or self.usingPortrait then return end
  if m.SetPortraitZoom then m:SetPortraitZoom(self.zoom) end
  if m.SetCamDistanceScale then m:SetCamDistanceScale(self.camScale * (self.scaleAdj or 1)) end
  if m.SetPosition then m:SetPosition(self.offset[1], self.offset[2], self.offset[3]) end
  if m.SetFacing then m:SetFacing(self.facing) end
end

function Widget:_onLoaded()
  self.loaded = true
  self:_applyCamera()
  if self.dead then self:_applyDead() else self:_setAnim("Stand") end
end

-- assetKey: key into ns.AssetIds.creatures. icon: fallback texture (else the asset's icon).
function Widget:SetCreature(assetKey, icon)
  self.token = self.token + 1
  self.loadToken = (self.loadToken or 0) + 1
  local token = self.loadToken
  self.assetKey = assetKey
  self.dead = false
  local entry = Models.Entry(assetKey)
  self.icon = icon or (entry and entry.icon)
  self.loaded = false
  self.portrait:Hide()
  local display = entry and entry.display
  if not self.model or not display or minimalMode() then
    self:_showPortrait()
    return
  end
  self.usingPortrait = false
  -- Bigger creatures in the data get pulled back a little so they fit the stage.
  local sc = entry.scale or 1
  self.scaleAdj = sc > 1.2 and (1 + (sc - 1.2) * 0.35) or 1
  local m = self.model
  m:Show()
  if m.ClearModel then m:ClearModel() end
  local ok = pcall(m.SetDisplayInfo, m, display)
  if not ok then
    self:_showPortrait()
    return
  end
  self:_applyCamera()
  self:_setAnim("Stand")
  -- If the model never reports in, fall back to the portrait.
  after(MODEL_TIMEOUT, function()
    if self.loadToken ~= token or self.usingPortrait then return end
    local id = m.GetModelFileID and m:GetModelFileID()
    if not self.loaded and (id == nil or id == 0) then self:_showPortrait() end
  end)
end

function Widget:_setAnim(name)
  local m = self.model
  if not m or self.usingPortrait or not m.SetAnimation then return end
  local id = animId(name)
  if not id then return end
  if m.HasAnimation and not m:HasAnimation(id) then
    -- Fall back to a generic attack / stand when the model lacks this one.
    if name ~= "Stand" and name ~= "Attack1H" and m:HasAnimation(animId("Attack1H") or 17) then
      id = animId("Attack1H")
    elseif name ~= "Stand" then
      return
    end
  end
  pcall(m.SetAnimation, m, id)
end

-- Plays a one-shot animation and returns to Stand (unless loop or the creature is dead).
function Widget:PlayAnim(name, loop)
  if self.usingPortrait then
    self:_portraitBump(name)
    return
  end
  self.token = self.token + 1
  local token = self.token
  self:_setAnim(name)
  if not loop and name ~= "Stand" and name ~= "Death" and name ~= "Dead" then
    after(ANIM_LENGTH[name] or 1.0, function()
      if self.token == token and not self.dead then self:_setAnim("Stand") end
    end)
  end
end

-- Plays the first of `names` the model has (#55: a roar, else an attack). A portrait gets the first name's bump.
function Widget:PlayFirst(names)
  local m = self.model
  if not self.usingPortrait and m and m.HasAnimation then
    for _, name in ipairs(names) do
      local id = animId(name)
      if id and m:HasAnimation(id) then return self:PlayAnim(name) end
    end
  end
  return self:PlayAnim(names[1])
end

-- Portraits have no animations: nudge them instead (attack = lunge, wound = shake).
function Widget:_portraitBump(name)
  local p = self.portrait
  local attack = name and name:find("Attack") or name == "SpellCastDirected" or name == "BattleRoar"
  local dy = attack and 8 or 0
  local dx = (name == "CombatWound") and 4 or 0
  if dx == 0 and dy == 0 then return end
  p:SetPoint("BOTTOM", self.frame, "BOTTOM", dx, 10 + dy)
  self.token = self.token + 1
  local token = self.token
  after(0.12, function()
    if self.token ~= token then return end
    p:SetPoint("BOTTOM", self.frame, "BOTTOM", -dx, 10)
    after(0.08, function()
      if self.token == token then p:SetPoint("BOTTOM", self.frame, "BOTTOM", 0, 10) end
    end)
  end)
end

function Widget:Flash(r, g, b, dur)
  local t = self.flashTex
  t:SetVertexColor(r or 1, g or 1, b or 1)
  t:SetAlpha(0.9)
  self.flashToken = (self.flashToken or 0) + 1
  local token = self.flashToken
  dur = dur or 0.25
  -- Two-step fade (no OnUpdate needed).
  after(dur * 0.4, function() if self.flashToken == token then t:SetAlpha(0.45) end end)
  after(dur, function() if self.flashToken == token then t:SetAlpha(0) end end)
  if self.usingPortrait then self:_portraitBump("CombatWound") end
end

function Widget:_applyDead()
  if self.usingPortrait then
    self.portrait.icon:SetDesaturated(self.dead and true or false)
    self.portrait.ring:SetDesaturated(self.dead and true or false)
    self.portrait:SetAlpha(self.dead and 0.45 or 1)
  elseif self.model and self.dead then
    self:_setAnim("Dead")
  end
end

function Widget:SetDead(dead, animate)
  self.dead = dead and true or false
  self.token = self.token + 1
  if self.usingPortrait then
    self:_applyDead()
    return
  end
  if self.dead then
    if animate then
      self:_setAnim("Death")
      local token = self.token
      after(1.2, function() if self.token == token and self.dead then self:_setAnim("Dead") end end)
    else
      self:_setAnim("Dead")
    end
  else
    self:_setAnim("Stand")
  end
end

function Widget:SetAlpha(a)
  if self.model and self.model.SetModelAlpha then self.model:SetModelAlpha(a) end
  self.portrait:SetAlpha(self.dead and 0.45 * a or a)
  self.flashFrame:SetAlpha(a)
end

function Widget:SetFacing(rad)
  self.facing = rad
  if self.model and self.model.SetFacing and not self.usingPortrait then self.model:SetFacing(rad) end
end

function Widget:Hide() self.frame:Hide() end
function Widget:Show() self.frame:Show() end
