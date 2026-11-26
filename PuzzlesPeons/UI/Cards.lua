local ADDON, ns = ...
-- Creature widgets on ns.Widgets: W.Portrait and W.CreatureCard (see Widgets.lua for the rules they follow).
local K = ns.WidgetKit
local Theme = ns.Theme
local UI = ns.UI
local W = ns.Widgets
local min = math.min
local setTexColor = K.setTexColor
local PIP = 4   -- a skill pip's side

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
  c.level:SetPoint("BOTTOMLEFT", 3, 3)

  -- Skill pips: a small two-step meter at the strip's right end (the first level is the lower pip), so the
  -- level text keeps the rest of the strip.
  c.pips = {}
  for i = 1, 2 do
    local pip = art:CreateTexture(nil, "OVERLAY")
    pip:SetSize(PIP, PIP)
    pip:SetPoint("BOTTOMRIGHT", -3, 4 + (i - 1) * (PIP + 1))
    c.pips[i] = pip
  end

  c.stars = {}
  for i = 1, 4 do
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

  c.plusBg = art:CreateTexture(nil, "ARTWORK")
  c.plusBg:SetSize(math.min(30, size), 12)
  c.plusBg:SetPoint("TOPRIGHT", compact and 0 or -2, -15)
  c.plusBg:SetColorTexture(0, 0, 0, 0.85)
  c.plusPoints = W.Text(art, "small", nil, "goldBright")
  c.plusPoints:SetPoint("CENTER", c.plusBg, "CENTER", 0, 0)

  c.plus = W.Text(art, "header", "+", "dim")
  c.plus:SetPoint("CENTER", 0, 0)

  c.hover = art:CreateTexture(nil, "OVERLAY")
  c.hover:SetAllPoints()
  c.hover:SetColorTexture(1, 1, 1, 0.14)
  c.hover:Hide()

  if opts.label then
    c.caption = W.Text(c, "small", nil, "dim")
    c.caption:SetPoint("BOTTOM", c, "BOTTOM", 0, 0)
    -- Wave 10: + 8, so "Humanoid" (54.5 px in the client's font at 11) is whole under a 48 px card; a shorter name is no
    -- wider for it (the caption is centred and does not wrap).
    c.caption:SetWidth(size + 8)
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
    self.plusPoints:SetText(data.plusLabel(info))
    self.plusBg:SetShown(data.plusLabel(info) ~= "")
    local def = info and data.def(info.key)
    if not info then
      self.icon:Hide()
      self.strip:Hide()
      self.level:SetText("")
      for i = 1, 4 do self.stars[i]:Hide() end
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
    local mainColor = Theme.AttrColor(def and def.attr)
    local subColor = (def and def.sub) and Theme.AttrColor(def.sub) or mainColor
    paintEdges(mainColor, subColor)
    local rarity = def and def.rarity or 1
    for i = 1, 4 do self.stars[i]:SetShown(i <= rarity) end
    local skill, skillMax = info.skill or 0, data.skillCap(info.key)
    for i = 1, 2 do
      local pip = self.pips[i]
      pip:SetShown(i <= skillMax and not compact)
      if i <= skill then setTexColor(pip, "goldBright") else pip:SetColorTexture(0.32, 0.28, 0.22, 1) end
    end
    -- The level in what the pips leave of the strip: "Lv 23", or the bare number on a card too small for
    -- "Lv 88" (decided once per card and pip count, so a grid of one size reads the same way throughout).
    self.level:SetText("")
    if info.level and not compact then
      local pips = skillMax > 0
      self.levelShort = self.levelShort or {}
      if self.levelShort[pips] == nil then
        self.level:SetText("Lv 88")
        local room = self.size - 3 - (pips and (3 + PIP + 2) or 3)
        self.levelShort[pips] = (self.level.GetStringWidth and self.level:GetStringWidth() or 0) > room
      end
      local n = ns.Util.fmtInt(info.level)
      self.level:SetText(self.levelShort[pips] and n or ("Lv " .. n))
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

