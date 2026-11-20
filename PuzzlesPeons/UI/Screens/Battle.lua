local ADDON, ns = ...
-- The battle screen: enemies on a stage, the team strip, team HP, and the board.
-- ns.Screens.battle = { create(parent) -> frame, show(frame), hide(frame) }
--
-- Golden rule: every action goes through ns.Game (submitMove, useActive, setTarget), which commits
-- db first and returns an event log. This screen only presents the log with a Sequencer. Skipping
-- (click during playback) or hiding finishes the presentation instantly and re-syncs from db.run.
--
-- Pixel budget of the 400 x 660 content area (top to bottom):
--   0-20    floor header (floor n/N, dungeon, turn)
--   20-236  stage: up to 3 enemy slots (name, model, countdown badge, HP bar, intent, statuses)
--   238-310 team strip: 5 cards of 76 x 72
--   312-330 team HP bar (the move timer covers it while you drag, as in P&D)
--   340-660 board: 6 x 5 cells of 64 px (384 x 320), x = 8

local Battle = {}
ns.Screens = ns.Screens or {}
ns.Screens.battle = Battle

local floor, min, max, sin, pi, abs = math.floor, math.min, math.max, math.sin, math.pi, math.abs
local FONT = "Fonts\\FRIZQT__.TTF"

local CW, CH = 400, 660
local HEADER_H = 20
local STAGE_Y, STAGE_H = 20, 216
local TEAM_Y, CARD_W, CARD_H, CARD_GAP = 238, 76, 72, 2
local HP_Y, HP_H = 312, 18
local BOARD_Y, BOARD_X = 340, 8

local ZONE_TINT = {
  elwynn = { 0.50, 0.78, 0.45 },
  westfall = { 0.92, 0.76, 0.45 },
  deadmines = { 0.55, 0.52, 0.68 },
}

local ACTION_ICON = {
  attack = "Interface\\Icons\\INV_Sword_04",
  blight = "Interface\\Icons\\Spell_Nature_NullifyDisease",
  poison = "Interface\\Icons\\Spell_Nature_CorrosiveBreath",
  bind = "Interface\\Icons\\Spell_Shadow_CurseOfMannoroth",
  shield = "Interface\\Icons\\Spell_Holy_PowerWordShield",
  absorb = "Interface\\Icons\\Spell_Holy_PowerWordShield",
  comboShield = "Interface\\Icons\\Ability_Warrior_ShieldWall",
  haste = "Interface\\Icons\\Spell_Nature_Lightning",
  heal = "Interface\\Icons\\Spell_Nature_HealingWaveGreater",
  enraged = "Interface\\Icons\\Ability_Warrior_BattleShout",
  wait = "Interface\\Icons\\INV_Misc_QuestionMark",
}

-- Creature sound prefixes in ns.AssetIds.sounds, by asset key fragment.
local SOUND_PREFIX = {
  { "murloc", "murloc" }, { "kobold", "kobold" }, { "gnoll", "gnoll" }, { "riverpaw", "gnoll" },
  { "hogger", "gnoll" }, { "wolf", "wolf" }, { "prowler", "wolf" }, { "bear", "bear" }, { "boar", "boar" },
  { "golem", "harvestGolem" }, { "ogre", "ogre" }, { "rhahk", "ogre" }, { "fire_elemental", "fireElemental" },
  { "water_elemental", "waterElemental" }, { "coastal", "waterElemental" }, { "earth_elemental", "earthElemental" },
  { "dust_devil", "airElemental" }, { "skeleton", "skeleton" }, { "whelp", "whelp" }, { "vancleef", "vanCleef" },
}

------------------------------------------------------------------------ helpers

local function fmtInt(x)
  if ns.Util and ns.Util.fmtInt then return ns.Util.fmtInt(x) end
  return string.format("%d", floor((x or 0) + 0.5))
end

local function fmtMult(x)
  if ns.Util and ns.Util.fmtMult then return ns.Util.fmtMult(x) end
  return "x" .. string.format("%.2f", x)
end

local function deepCopy(t)
  if ns.Util and ns.Util.deepCopy then return ns.Util.deepCopy(t) end
  if type(t) ~= "table" then return t end
  local o = {}
  for k, v in pairs(t) do o[k] = deepCopy(v) end
  return o
end

local function animK()
  local db = ns.db
  local a = db and db.settings and db.settings.anim
  if a == "minimal" then return 0.4, "minimal" end
  if a == "reduced" then return 0.7, "reduced" end
  return 1, "full"
end

local function showNumbers()
  local db = ns.db
  return not (db and db.settings and db.settings.showDamageNumbers == false)
end

local S -- the screen state (one battle screen)

-- No sounds while the screen is being torn down (finishing tweens on hide fires their callbacks).
local function play(key, n)
  if S and S.hiding then return end
  if ns.Sound then ns.Sound.Play(key, n) end
end

local function orbColor(t)
  if ns.OrbArt then return ns.OrbArt.Color(t) end
  return 1, 1, 1
end

local function orbGlow(t)
  if ns.OrbArt then return ns.OrbArt.Glow(t) end
  return 1, 1, 1
end

local function enemyDef(key) return ns.Enemies and ns.Enemies[key] end
local function creatureDef(key) return ns.Creatures and ns.Creatures[key] end

local function creatureIcon(key)
  local c = creatureDef(key)
  if c and c.icon then return c.icon end
  return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function soundPrefix(assetKey)
  if not assetKey then return nil end
  local k = string.lower(assetKey)
  for _, p in ipairs(SOUND_PREFIX) do
    if k:find(p[1], 1, true) then return p[2] end
  end
  return nil
end

local function creatureSound(assetKey, what)
  local p = soundPrefix(assetKey)
  if p and ns.AssetIds and ns.AssetIds.sounds and ns.AssetIds.sounds[p .. what] then
    play(p .. what)
    return true
  end
  return false
end

local function tooltipShow(owner, title, lines)
  local W = ns.Widgets
  if W and W.Tooltip and W.Tooltip.Show then
    W.Tooltip.Show(owner, title, lines, "ANCHOR_TOP")
    return
  end
  if not GameTooltip then return end
  GameTooltip:SetOwner(owner, "ANCHOR_TOP")
  GameTooltip:SetText(title or "", 1, 0.82, 0, 1, true)
  for _, l in ipairs(lines or {}) do
    local text, c = l, nil
    if type(l) == "table" then text = l[1] end
    if text and text ~= "" then GameTooltip:AddLine(text, 0.95, 0.92, 0.85, true) end
  end
  GameTooltip:Show()
end

local function tooltipHide()
  if GameTooltip then GameTooltip:Hide() end
end

local function after(t, fn)
  if C_Timer and C_Timer.After then C_Timer.After(t, fn) end
end

local function outQuad(p) return 1 - (1 - p) * (1 - p) end
local function outBack(p)
  local s = 1.70158
  p = p - 1
  return p * p * ((s + 1) * p + s) + 1
end

------------------------------------------------------------------------ tweener
-- A small tween runner on its own frame; OnUpdate only while something animates. The frame is a
-- child of the screen, so a hidden window stops it (and hide() finishes everything).

local function newTweener(owner)
  local tw = { list = {} }
  local f = CreateFrame("Frame", nil, owner)
  f:Hide()
  tw.frame = f
  f:SetScript("OnUpdate", function(_, elapsed)
    if elapsed > 0.1 then elapsed = 0.1 end
    local list = tw.list
    local k = 1
    while k <= #list do
      local w = list[k]
      if w.dead then
        table.remove(list, k)
      else
        w.t = w.t + elapsed
        if w.t >= 0 then
          local p = min(1, w.t / w.dur)
          w.fn(p)
          if p >= 1 then
            table.remove(list, k)
            w.dead = true
            if w.done then w.done() end
          else
            k = k + 1
          end
        else
          k = k + 1
        end
      end
    end
    if #tw.list == 0 then f:Hide() end
  end)
  function tw:Add(dur, fn, done, delay)
    local w = { t = -(delay or 0), dur = max(dur, 0.001), fn = fn, done = done }
    self.list[#self.list + 1] = w
    f:Show()
    return w
  end
  function tw:FinishAll()
    local guard = 0
    while #self.list > 0 and guard < 50 do
      guard = guard + 1
      local list = self.list
      self.list = {}
      for _, w in ipairs(list) do
        if not w.dead then
          w.dead = true
          w.fn(1)
          if w.done then w.done() end
        end
      end
    end
    f:Hide()
  end
  return tw
end

------------------------------------------------------------------------ small widgets

local function text(parent, size, flags, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  fs:SetFont(FONT, size or 12, flags or "OUTLINE")
  fs:SetTextColor(1, 1, 1)
  return fs
end

local function solid(parent, layer, r, g, b, a, sub)
  local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
  t:SetColorTexture(r, g, b, a or 1)
  return t
end

-- HP bar with a trailing "lag" chunk that drains after damage.
local function newHpBar(parent, w, h, tw, fontSize)
  local b = CreateFrame("Frame", nil, parent)
  b:SetSize(w, h)
  b.w = w
  local bg = solid(b, "BACKGROUND", 0, 0, 0, 0.8)
  bg:SetAllPoints()
  local edge = solid(b, "BORDER", 0.45, 0.36, 0.2, 1)
  edge:SetPoint("TOPLEFT", -1, 1)
  edge:SetPoint("BOTTOMRIGHT", 1, -1)
  bg:SetDrawLayer("BORDER", 1)
  local lag = b:CreateTexture(nil, "ARTWORK", nil, 0)
  lag:SetTexture(ns.OrbArt.Media("bar"))
  lag:SetVertexColor(1, 0.85, 0.5)
  lag:SetPoint("TOPLEFT", 1, -1)
  lag:SetPoint("BOTTOMLEFT", 1, 1)
  local fill = b:CreateTexture(nil, "ARTWORK", nil, 1)
  fill:SetTexture(ns.OrbArt.Media("bar"))
  fill:SetPoint("TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMLEFT", 1, 1)
  local label = text(b, fontSize or 10, "OUTLINE")
  label:SetPoint("CENTER", 0, 0)
  b.fill, b.lag, b.label = fill, lag, label
  b.value, b.maxValue, b.shown, b.lagValue = 1, 1, 1, 1

  local function widthFor(v)
    return max(0.001, (w - 2) * max(0, min(1, v / max(1, b.maxValue))))
  end
  local function paint()
    local frac = max(0, min(1, b.shown / max(1, b.maxValue)))
    fill:SetWidth(widthFor(b.shown))
    fill:SetTexCoord(0, max(0.01, frac), 0, 1)
    fill:SetShown(b.shown > 0)
    lag:SetWidth(widthFor(b.lagValue))
    lag:SetShown(b.lagValue > b.shown + 0.5)
    local r, g, bl
    if b.colorFn then r, g, bl = b.colorFn(frac) else
      if frac > 0.5 then r, g, bl = 0.2 + (1 - frac) * 1.2, 0.8, 0.25 else r, g, bl = 0.9, 0.25 + frac * 1.1, 0.15 end
    end
    fill:SetVertexColor(r, g, bl)
    label:SetText(fmtInt(b.shown) .. " / " .. fmtInt(b.maxValue))
  end
  b.Paint = paint

  function b:Set(v, maxV, animate)
    if maxV then self.maxValue = maxV end
    v = max(0, v or 0)
    local from = self.shown
    self.value = v
    if self.tween then self.tween.dead = true; self.tween = nil end
    if self.lagTween then self.lagTween.dead = true; self.lagTween = nil end
    if not animate or not tw then
      self.shown, self.lagValue = v, v
      paint()
      return
    end
    if v < from then
      -- Damage: the bar drops fast, the lag chunk drains after a beat.
      self.lagValue = max(self.lagValue, from)
      self.tween = tw:Add(0.12, function(p)
        self.shown = from + (v - from) * outQuad(p)
        paint()
      end)
      local lagFrom = self.lagValue
      self.lagTween = tw:Add(0.35, function(p)
        self.lagValue = lagFrom + (v - lagFrom) * outQuad(p)
        paint()
      end, nil, 0.35)
    else
      self.lagValue = v
      self.tween = tw:Add(0.35, function(p)
        self.shown = from + (v - from) * outQuad(p)
        paint()
      end)
    end
  end
  paint()
  return b
end

------------------------------------------------------------------------ construction

local function buildHeader(s)
  local h = CreateFrame("Frame", nil, s.inner)
  h:SetSize(CW, HEADER_H)
  h:SetPoint("TOPLEFT", s.inner, "TOPLEFT", 0, 0)
  local bg = solid(h, "BACKGROUND", 0, 0, 0, 0.55)
  bg:SetAllPoints()
  s.floorText = text(h, 12, "OUTLINE")
  s.floorText:SetPoint("LEFT", 8, 0)
  s.floorText:SetTextColor(1, 0.82, 0.2)
  s.zoneText = text(h, 11, "OUTLINE")
  s.zoneText:SetPoint("CENTER", 0, 0)
  s.zoneText:SetTextColor(0.9, 0.86, 0.75)
  s.turnText = text(h, 10, "OUTLINE")
  s.turnText:SetPoint("RIGHT", -8, 0)
  s.turnText:SetTextColor(0.7, 0.66, 0.58)
  s.header = h
end

local function buildStage(s)
  local st = CreateFrame("Frame", nil, s.inner)
  st:SetSize(CW, STAGE_H + 2)
  st:SetPoint("TOPLEFT", s.inner, "TOPLEFT", 0, -STAGE_Y)
  if st.SetClipsChildren then st:SetClipsChildren(true) end
  local bg = st:CreateTexture(nil, "BACKGROUND")
  bg:SetTexture(ns.OrbArt.Media("stage"))
  bg:SetAllPoints()
  s.stageBg = bg
  local shade = st:CreateTexture(nil, "BACKGROUND", nil, 1)
  shade:SetAllPoints()
  shade:SetColorTexture(0, 0, 0, 0.15)
  s.stage = st
  -- Click on empty stage clears the target.
  st:EnableMouse(false)
  s.slots = {}
  for i = 1, 3 do s.slots[i] = Battle._buildEnemySlot(s, st, i) end
end

function Battle._buildEnemySlot(s, parent, i)
  local slot = CreateFrame("Button", nil, parent)
  slot:SetSize(130, STAGE_H)
  slot:RegisterForClicks("LeftButtonUp")
  slot.index = i

  local name = text(slot, 11, "OUTLINE")
  name:SetPoint("TOP", slot, "TOP", 8, -4)
  name:SetWidth(120)
  name:SetHeight(14)
  name:SetWordWrap(false)
  slot.name = name
  local attr = slot:CreateTexture(nil, "OVERLAY")
  attr:SetSize(15, 15)
  attr:SetPoint("RIGHT", name, "LEFT", 0, 0)
  slot.attr = attr
  local boss = text(slot, 9, "OUTLINE")
  boss:SetPoint("BOTTOM", name, "TOP", 0, 0)
  boss:SetText("BOSS")
  boss:SetTextColor(1, 0.3, 0.2)
  slot.bossTag = boss

  slot.model = ns.Models.Create(slot, 130, 124, { portraitSize = 84, camScale = 1.2 })
  slot.model.frame:SetPoint("TOP", slot, "TOP", 0, -18)

  -- Target marker: a gold chevron pointing down over the name.
  local tgt = slot:CreateTexture(nil, "OVERLAY")
  tgt:SetTexture(ns.OrbArt.Media("chevron"))
  tgt:SetSize(16, 16)
  if tgt.SetRotation then tgt:SetRotation(-pi / 2) end
  tgt:SetVertexColor(1, 0.85, 0.2)
  tgt:SetPoint("TOP", slot, "TOP", 0, 10)
  tgt:Hide()
  slot.targetMark = tgt
  local ring = slot:CreateTexture(nil, "BACKGROUND", nil, 2)
  ring:SetTexture(ns.OrbArt.Media("glow"))
  ring:SetBlendMode("ADD")
  ring:SetVertexColor(1, 0.8, 0.3, 0.35)
  ring:SetSize(150, 60)
  ring:SetPoint("CENTER", slot, "TOP", 0, -132)
  ring:Hide()
  slot.targetRing = ring

  -- Countdown badge.
  local badge = CreateFrame("Frame", nil, slot)
  badge:SetSize(36, 36)
  badge:SetPoint("TOPRIGHT", slot, "TOPRIGHT", -2, -22)
  badge:SetFrameLevel(slot:GetFrameLevel() + 12)
  local bt = badge:CreateTexture(nil, "ARTWORK")
  bt:SetTexture(ns.OrbArt.Media("badge"))
  bt:SetAllPoints()
  local bglow = badge:CreateTexture(nil, "BACKGROUND")
  bglow:SetTexture(ns.OrbArt.Media("glow"))
  bglow:SetBlendMode("ADD")
  bglow:SetSize(60, 60)
  bglow:SetPoint("CENTER")
  bglow:SetVertexColor(1, 0.2, 0.1)
  bglow:SetAlpha(0)
  badge.glow = bglow
  local cd = text(badge, 18, "THICKOUTLINE")
  cd:SetPoint("CENTER", 0, 1)
  badge.text = cd
  slot.badge = badge

  -- Strong / weak arrow (shown while dragging).
  local arrow = CreateFrame("Frame", nil, slot)
  arrow:SetSize(40, 20)
  arrow:SetPoint("TOPLEFT", slot, "TOPLEFT", 4, -24)
  arrow:SetFrameLevel(slot:GetFrameLevel() + 12)
  local at = arrow:CreateTexture(nil, "OVERLAY")
  at:SetTexture(ns.OrbArt.Media("chevron"))
  at:SetSize(16, 16)
  at:SetPoint("LEFT")
  local atxt = text(arrow, 11, "OUTLINE")
  atxt:SetPoint("LEFT", at, "RIGHT", 1, 0)
  arrow.tex, arrow.text = at, atxt
  arrow:Hide()
  slot.arrow = arrow

  slot.hp = newHpBar(slot, 120, 12, s.tw, 9)
  slot.hp:SetPoint("TOP", slot, "TOP", 0, -144)

  -- Intent: icon + short text.
  local ii = slot:CreateTexture(nil, "OVERLAY")
  ii:SetSize(14, 14)
  ii:SetPoint("TOPLEFT", slot.hp, "BOTTOMLEFT", 0, -4)
  ii:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  slot.intentIcon = ii
  local it = text(slot, 9, "OUTLINE")
  it:SetPoint("TOPLEFT", ii, "TOPRIGHT", 3, 1)
  it:SetWidth(104)
  it:SetJustifyH("LEFT")
  it:SetJustifyV("TOP")
  it:SetHeight(24)
  it:SetTextColor(1, 0.9, 0.7)
  slot.intentText = it

  -- Status line (shield / absorb / combo shield / enraged), icons with clear text.
  slot.statusIcons = {}
  for k = 1, 2 do
    local si = slot:CreateTexture(nil, "OVERLAY")
    si:SetSize(13, 13)
    si:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local stx = text(slot, 9, "OUTLINE")
    stx:SetJustifyH("LEFT")
    stx:SetWidth(100)
    stx:SetHeight(12)
    stx:SetWordWrap(false)
    si:SetPoint("TOPLEFT", slot.hp, "BOTTOMLEFT", 0, -30 - (k - 1) * 14)
    stx:SetPoint("LEFT", si, "RIGHT", 3, 0)
    slot.statusIcons[k] = { icon = si, text = stx }
  end

  slot:SetScript("OnClick", function() Battle._onEnemyClick(i) end)
  slot:SetScript("OnEnter", function(self) Battle._enemyTooltip(self, i) end)
  slot:SetScript("OnLeave", tooltipHide)
  slot:Hide()
  return slot
end

local function buildTeam(s)
  s.cards = {}
  local total = 5 * CARD_W + 4 * CARD_GAP
  local x0 = floor((CW - total) / 2)
  for slotIdx = 1, 5 do
    local c = CreateFrame("Button", nil, s.inner)
    c:SetSize(CARD_W, CARD_H)
    c:SetPoint("TOPLEFT", s.inner, "TOPLEFT", x0 + (slotIdx - 1) * (CARD_W + CARD_GAP), -TEAM_Y)
    c:RegisterForClicks("LeftButtonUp")
    c.slot = slotIdx
    c.baseX, c.baseY = x0 + (slotIdx - 1) * (CARD_W + CARD_GAP), -TEAM_Y
    local bg = solid(c, "BACKGROUND", 0.08, 0.07, 0.06, 0.9)
    bg:SetAllPoints()
    local glow = c:CreateTexture(nil, "BACKGROUND", nil, 2)
    glow:SetTexture(ns.OrbArt.Media("glow"))
    glow:SetBlendMode("ADD")
    glow:SetSize(CARD_W * 1.6, CARD_H * 1.6)
    glow:SetPoint("CENTER")
    glow:SetAlpha(0)
    c.glow = glow
    local border = solid(c, "BORDER", 1, 1, 1, 1)
    border:SetSize(62, 62)
    border:SetPoint("TOP", 0, -3)
    c.border = border
    local icon = c:CreateTexture(nil, "ARTWORK")
    icon:SetSize(58, 58)
    icon:SetPoint("CENTER", border, "CENTER")
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    c.icon = icon
    local sub = c:CreateTexture(nil, "OVERLAY", nil, 1)
    sub:SetSize(14, 14)
    sub:SetPoint("BOTTOMRIGHT", border, "BOTTOMRIGHT", 3, -3)
    c.sub = sub
    local lv = text(c, 9, "OUTLINE")
    lv:SetPoint("BOTTOMLEFT", border, "BOTTOMLEFT", 3, 2)
    c.level = lv
    local lead = text(c, 9, "OUTLINE")
    lead:SetPoint("TOPLEFT", border, "TOPLEFT", 3, -2)
    lead:SetTextColor(1, 0.82, 0.2)
    c.lead = lead
    -- Active: cooldown number or READY.
    local cdbg = c:CreateTexture(nil, "OVERLAY", nil, 0)
    cdbg:SetTexture(ns.OrbArt.Media("badge"))
    cdbg:SetSize(22, 22)
    cdbg:SetPoint("TOPRIGHT", border, "TOPRIGHT", 4, 4)
    c.cdbg = cdbg
    local cd = text(c, 11, "OUTLINE", "OVERLAY")
    cd:SetPoint("CENTER", cdbg, "CENTER", 0, 0)
    c.cd = cd
    local ready = text(c, 10, "OUTLINE")
    ready:SetPoint("BOTTOM", c, "BOTTOM", 0, 0)
    ready:SetTextColor(0.4, 1, 0.4)
    c.ready = ready
    local readyGlow = c:CreateTexture(nil, "OVERLAY", nil, 2)
    readyGlow:SetTexture(ns.OrbArt.Media("ring"))
    readyGlow:SetBlendMode("ADD")
    readyGlow:SetSize(84, 84)
    readyGlow:SetPoint("CENTER", border, "CENTER")
    readyGlow:SetVertexColor(0.5, 1, 0.4)
    readyGlow:Hide()
    c.readyGlow = readyGlow
    if readyGlow.CreateAnimationGroup then
      local ag = readyGlow:CreateAnimationGroup()
      local a = ag:CreateAnimation("Alpha")
      a:SetFromAlpha(0.35)
      a:SetToAlpha(1)
      a:SetDuration(0.7)
      ag:SetLooping("BOUNCE")
      c.readyAnim = ag
    end
    -- Bound overlay.
    local bound = solid(c, "OVERLAY", 0, 0, 0, 0.65, 3)
    bound:SetAllPoints(border)
    c.boundShade = bound
    local boundText = text(c, 10, "OUTLINE")
    boundText:SetPoint("CENTER", border, "CENTER", 0, 0)
    boundText:SetTextColor(1, 0.4, 0.4)
    c.boundText = boundText
    -- Damage preview.
    local prev = text(c, 15, "THICKOUTLINE")
    prev:SetPoint("CENTER", border, "CENTER", 0, 4)
    c.preview = prev
    -- Armed (first click on a ready active).
    local armed = c:CreateTexture(nil, "OVERLAY", nil, 4)
    armed:SetTexture(ns.OrbArt.Media("ring"))
    armed:SetBlendMode("ADD")
    armed:SetVertexColor(1, 0.85, 0.2)
    armed:SetSize(80, 80)
    armed:SetPoint("CENTER", border, "CENTER")
    armed:Hide()
    c.armed = armed

    c:SetScript("OnClick", function() Battle._onCardClick(slotIdx) end)
    c:SetScript("OnEnter", function(self) Battle._cardTooltip(self, slotIdx) end)
    c:SetScript("OnLeave", tooltipHide)
    c:Hide()
    s.cards[slotIdx] = c
  end
end

local function buildHp(s)
  local bar = newHpBar(s.inner, CW - 12, HP_H, s.tw, 11)
  bar:SetPoint("TOPLEFT", s.inner, "TOPLEFT", 6, -HP_Y)
  s.hp = bar
  s.teamStatus = {}
  for k = 1, 4 do
    local ic = bar:CreateTexture(nil, "OVERLAY", nil, 2)
    ic:SetSize(14, 14)
    ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ic:SetPoint("RIGHT", bar, "RIGHT", -3 - (k - 1) * 32, 0)
    local t = text(bar, 9, "OUTLINE")
    t:SetPoint("LEFT", ic, "RIGHT", 1, 0)
    ic:Hide()
    t:Hide()
    s.teamStatus[k] = { icon = ic, text = t }
  end
  local status = CreateFrame("Frame", nil, s.inner)
  status:SetAllPoints(bar)
  status:EnableMouse(true)
  status:SetScript("OnEnter", function(self)
    local run = ns.db and ns.db.run
    local lines = (ns.Describe and run) and ns.Describe.teamStatus(run) or {}
    if #lines == 0 then lines = { "No effects." } end
    tooltipShow(self, "Team HP " .. fmtInt(S.vm and S.vm.hp or 0) .. " / " .. fmtInt(S.vm and S.vm.maxHp or 0), lines)
  end)
  status:SetScript("OnLeave", tooltipHide)
end

local function buildBoard(s)
  local view = ns.BoardView.new(s.inner, { cols = 6, rows = 5, cell = 64 })
  view.frame:SetPoint("TOPLEFT", s.inner, "TOPLEFT", BOARD_X, -BOARD_Y)
  s.view = view
  -- The move timer replaces the team HP bar while dragging.
  local timer = view:GetTimerFrame()
  timer:ClearAllPoints()
  timer:SetPoint("TOPLEFT", s.hp, "TOPLEFT", 0, 0)
  timer:SetPoint("BOTTOMRIGHT", s.hp, "BOTTOMRIGHT", 0, 0)
  timer:SetFrameLevel(s.hp:GetFrameLevel() + 10)
  view:SetTimerWidth(CW - 12)

  view.onPickup = function(cell, t) Battle._onPickup(t) end
  view.onMoveFinished = function(path) Battle._onMoveFinished(path) end
  view.onDragCancelled = function() Battle._onDragEnd() end
  view.onHideDuringDrag = function() Battle._handleDragInterrupt() end
end

local function buildFx(s)
  local fx = CreateFrame("Frame", nil, s.inner)
  fx:SetAllPoints(s.inner)
  fx:SetFrameLevel(s.inner:GetFrameLevel() + 60)
  s.fx = fx
  s.fxTex, s.fxText = {}, {}
  -- Banner (combo total, floor clear, boss, victory).
  local b = CreateFrame("Frame", nil, fx)
  b:SetSize(CW, 46)
  b:SetPoint("CENTER", s.inner, "TOPLEFT", CW / 2, -(STAGE_Y + 100))
  local bbg = b:CreateTexture(nil, "BACKGROUND")
  bbg:SetTexture(ns.OrbArt.Media("glow"))
  bbg:SetVertexColor(0, 0, 0, 0.85)
  bbg:SetPoint("CENTER")
  bbg:SetSize(CW * 1.1, 80)
  local bt = text(b, 26, "THICKOUTLINE")
  bt:SetPoint("CENTER", 0, 4)
  local bs = text(b, 12, "OUTLINE")
  bs:SetPoint("TOP", bt, "BOTTOM", 0, -2)
  b.text, b.sub = bt, bs
  b:Hide()
  s.banner = b
  -- Tutorial hint panel at the bottom of the stage.
  local hint = CreateFrame("Frame", nil, fx)
  hint:SetSize(CW - 20, 34)
  hint:SetPoint("BOTTOM", s.inner, "TOPLEFT", CW / 2, -(TEAM_Y - 2))
  local hbg = solid(hint, "BACKGROUND", 0.05, 0.04, 0.02, 0.88)
  hbg:SetAllPoints()
  local hedge = solid(hint, "BORDER", 0.8, 0.62, 0.25, 1)
  hedge:SetPoint("TOPLEFT", -1, 1)
  hedge:SetPoint("BOTTOMRIGHT", 1, -1)
  hbg:SetDrawLayer("BORDER", 1)
  local ht = text(hint, 11, "OUTLINE")
  ht:SetPoint("TOPLEFT", 8, -4)
  ht:SetPoint("BOTTOMRIGHT", -8, 4)
  ht:SetJustifyH("CENTER")
  ht:SetJustifyV("MIDDLE")
  ht:SetTextColor(1, 0.95, 0.75)
  hint.text = ht
  hint:Hide()
  s.hint = hint
  -- Click-to-skip catcher, shown only while a presentation plays.
  local skip = CreateFrame("Button", nil, s.inner)
  skip:SetAllPoints(s.inner)
  skip:SetFrameLevel(s.inner:GetFrameLevel() + 70)
  skip:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  skip:SetScript("OnClick", function() Battle._skip() end)
  skip:Hide()
  s.skip = skip
  -- "No run" message.
  local empty = text(s.inner, 14, "OUTLINE")
  empty:SetPoint("CENTER", s.inner, "CENTER", 0, 0)
  empty:SetText("No dungeon run in progress.")
  empty:Hide()
  s.emptyText = empty
end

function Battle.create(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints(parent)
  local s = { frame = f }
  S = s
  -- Everything lives in `inner` so screen shake can move it without touching the shell's anchors.
  local inner = CreateFrame("Frame", nil, f)
  inner:SetSize(CW, CH)
  inner:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
  s.inner = inner
  s.tw = newTweener(f)
  s.seq = ns.Sequencer.new(f)
  buildHeader(s)
  buildStage(s)
  buildTeam(s)
  buildHp(s)
  buildBoard(s)
  buildFx(s)
  -- Esc / combat hide the window without a screen switch: the shell calls hide(), but make sure.
  f:SetScript("OnHide", function() Battle._onFrameHide() end)
  return f
end

------------------------------------------------------------------------ effects

local function fxTexture()
  local s = S
  local t = table.remove(s.fxTex)
  if not t then t = s.fx:CreateTexture(nil, "OVERLAY") end
  t:SetBlendMode("ADD")
  t:SetAlpha(1)
  t:Show()
  return t
end

local function fxTextureRelease(t)
  t:Hide()
  t:ClearAllPoints()
  S.fxTex[#S.fxTex + 1] = t
end

local function placeScaled(f, x, y, sc)
  f:SetScale(sc)
  f:SetPoint("CENTER", S.inner, "TOPLEFT", x / sc, -y / sc)
end

-- Floating number/text at (x, y) in content pixels (y down). style: { size, r, g, b, rise, hold, tag, tagColor }
local function floatText(str, x, y, style)
  local s = S
  style = style or {}
  local f = table.remove(s.fxText)
  if not f then
    f = CreateFrame("Frame", nil, s.fx)
    f:SetSize(10, 10)
    f.text = f:CreateFontString(nil, "OVERLAY")
    f.text:SetPoint("CENTER")
    f.tag = f:CreateFontString(nil, "OVERLAY")
    f.tag:SetPoint("BOTTOM", f.text, "TOP", 0, -2)
  end
  f:SetFrameLevel(s.fx:GetFrameLevel() + 2)
  f.text:SetFont(FONT, style.size or 20, "THICKOUTLINE")
  f.text:SetText(str)
  f.text:SetTextColor(style.r or 1, style.g or 1, style.b or 1)
  if style.tag then
    f.tag:SetFont(FONT, 11, "THICKOUTLINE")
    f.tag:SetText(style.tag)
    local tc = style.tagColor or { 1, 0.8, 0.2 }
    f.tag:SetTextColor(tc[1], tc[2], tc[3])
    f.tag:Show()
  else
    f.tag:Hide()
  end
  f:SetAlpha(0)
  f:Show()
  local rise = style.rise or 26
  local hold = style.hold or 0.5
  local life = 0.18 + hold + 0.3
  s.tw:Add(life, function(p)
    local t = p * life
    local sc, a
    if t < 0.18 then
      local q = t / 0.18
      sc = 0.6 + 0.6 * outBack(q)
      a = q
    else
      sc = 1.2 - min(0.2, (t - 0.18) * 1.2)
      a = (t < 0.18 + hold) and 1 or max(0, 1 - (t - 0.18 - hold) / 0.3)
    end
    f:SetAlpha(a)
    placeScaled(f, x, y - rise * outQuad(p), sc)
  end, function()
    f:Hide()
    f:ClearAllPoints()
    s.fxText[#s.fxText + 1] = f
  end, style.delay)
end

local function burst(x, y, r, g, b, size, dur, delay)
  local t = fxTexture()
  t:SetTexture(ns.OrbArt.Media("flash"))
  t:SetVertexColor(r, g, b)
  t:SetPoint("CENTER", S.inner, "TOPLEFT", x, -y)
  t:SetAlpha(0)
  S.tw:Add(dur, function(p)
    local sz = size * (0.4 + 0.9 * outQuad(p))
    t:SetSize(sz, sz)
    t:SetAlpha(p < 0.2 and p / 0.2 or (1 - p) / 0.8)
  end, function() fxTextureRelease(t) end, delay)
end

-- A glowing orb flying from (x0, y0) to (x1, y1) with a slight arc. onHit fires on arrival.
local function projectile(x0, y0, x1, y1, r, g, b, dur, delay, onHit)
  local core = fxTexture()
  core:SetTexture(ns.OrbArt.Media("spark"))
  core:SetVertexColor(1, 1, 1)
  local halo = fxTexture()
  halo:SetTexture(ns.OrbArt.Media("glow"))
  halo:SetVertexColor(r, g, b)
  core:SetSize(18, 18)
  halo:SetSize(46, 46)
  core:SetAlpha(0)
  halo:SetAlpha(0)
  local arc = min(40, abs(x1 - x0) * 0.25 + 14)
  S.tw:Add(dur, function(p)
    local e = p * p * (3 - 2 * p)
    local x = x0 + (x1 - x0) * e
    local y = y0 + (y1 - y0) * e - arc * sin(p * pi)
    core:SetPoint("CENTER", S.inner, "TOPLEFT", x, -y)
    halo:SetPoint("CENTER", S.inner, "TOPLEFT", x, -y)
    core:SetAlpha(1)
    halo:SetAlpha(0.9)
  end, function()
    fxTextureRelease(core)
    fxTextureRelease(halo)
    if onHit then onHit() end
  end, delay)
end

local function banner(str, sub, r, g, b, dur)
  local bn = S.banner
  bn.text:SetText(str)
  bn.text:SetTextColor(r or 1, g or 0.85, b or 0.3)
  bn.sub:SetText(sub or "")
  bn:Show()
  bn:SetAlpha(0)
  if bn.tween then bn.tween.dead = true end
  dur = dur or 0.9
  bn.tween = S.tw:Add(dur, function(p)
    local t = p * dur
    local a
    if t < 0.15 then a = t / 0.15
    elseif t > dur - 0.25 then a = max(0, (dur - t) / 0.25)
    else a = 1 end
    bn:SetAlpha(a)
    local sc = t < 0.15 and (0.7 + 0.3 * outBack(t / 0.15)) or 1
    bn.text:SetScale(sc)
  end, function() bn:Hide() end)
end

-- Small offsets on the inner frame. Hidden frames don't update, and hide() finishes tweens.
local function shake(strength, dur)
  local inner = S.inner
  if S.shakeTween then S.shakeTween.dead = true end
  S.shakeTween = S.tw:Add(dur or 0.25, function(p)
    local amp = (strength or 4) * (1 - p)
    local x = sin(p * 47) * amp
    local y = sin(p * 61 + 1) * amp * 0.6
    if p >= 1 then x, y = 0, 0 end
    inner:SetPoint("TOPLEFT", S.frame, "TOPLEFT", x, y)
  end)
end

------------------------------------------------------------------------ layout helpers

local function slotLayout(n)
  -- Returns the x centre of each enemy slot and the slot width.
  n = max(1, min(3, n))
  local w = (n == 1) and 170 or ((n == 2) and 160 or 130)
  local gap = (CW - n * w) / (n + 1)
  local xs = {}
  for i = 1, n do xs[i] = gap * i + w * (i - 0.5) end
  return xs, w
end

-- Centre of enemy i's model in content pixels (y down).
local function enemyCenter(i)
  local slot = S.slots[i]
  if not slot or not slot.cx then return CW / 2, STAGE_Y + 80 end
  return slot.cx, STAGE_Y + 18 + 62
end

local function cardCenter(slotIdx)
  local c = S.cards[slotIdx]
  return c.baseX + CARD_W / 2, TEAM_Y + 34
end

local function hpCenter()
  return CW / 2, HP_Y + HP_H / 2
end

------------------------------------------------------------------------ refresh from the view-model

local function refreshHeader()
  local vm = S.vm
  local d = ns.Dungeons and vm and ns.Dungeons[vm.dungeon]
  S.floorText:SetText(vm and ("Floor " .. fmtInt(vm.floor or 1) .. "/" .. fmtInt(vm.floors or 1)) or "")
  S.zoneText:SetText(d and d.name or "")
  S.turnText:SetText(vm and ("Turn " .. fmtInt((vm.turn or 0) + 1)) or "")
  local tint = ZONE_TINT[d and d.art and d.art.background or ""] or ZONE_TINT[vm and vm.dungeon or ""] or { 0.7, 0.7, 0.7 }
  S.stageBg:SetVertexColor(tint[1], tint[2], tint[3])
end

local function statusEntries(e)
  local out = {}
  local st = e.status or {}
  if st.shield then
    out[#out + 1] = { ACTION_ICON.shield, "-" .. fmtInt(st.shield.reduce * 100) .. "% dmg  " .. fmtInt(st.shield.turns) .. "t", 0.7, 0.85, 1 }
  end
  if st.absorb then
    local info = ns.Orbs and ns.Orbs.info[st.absorb.attr]
    out[#out + 1] = { ns.OrbArt.Media(st.absorb.attr), "Absorbs " .. (info and info.name or st.absorb.attr) .. "  " .. fmtInt(st.absorb.turns) .. "t", 0.5, 1, 0.5 }
  end
  if st.comboShield then
    out[#out + 1] = { ACTION_ICON.comboShield, "Needs " .. fmtInt(st.comboShield.combos) .. "+ combos  " .. fmtInt(st.comboShield.turns) .. "t", 1, 0.8, 0.4 }
  end
  if st.enraged then
    out[#out + 1] = { ACTION_ICON.enraged, "Enraged", 1, 0.35, 0.25 }
  end
  return out
end

local function refreshEnemy(i)
  local slot = S.slots[i]
  local e = S.vm and S.vm.enemies[i]
  if not slot then return end
  if not e then slot:Hide() return end
  slot:Show()
  slot.name:SetText(e.name or (enemyDef(e.key) and enemyDef(e.key).name) or e.key)
  if e.boss then slot.name:SetTextColor(1, 0.55, 0.3) else slot.name:SetTextColor(1, 1, 1) end
  slot.bossTag:SetShown(e.boss and true or false)
  ns.OrbArt.Apply(slot.attr, e.attr)
  slot.hp:Set(e.hp, e.maxHp, false)
  slot.badge.text:SetText(fmtInt(e.cd or 0))
  if (e.cd or 0) <= 1 then slot.badge.text:SetTextColor(1, 0.3, 0.2) else slot.badge.text:SetTextColor(1, 0.92, 0.7) end
  slot.badge:SetShown(not e.dead)
  local it = e.intent
  if it and not e.dead then
    slot.intentIcon:SetTexture(it.icon or ACTION_ICON[it.action] or ACTION_ICON.wait)
    slot.intentIcon:Show()
    local txt = ns.Describe and ns.Describe.intent(it, ns.db and ns.db.run) or (it.text or "")
    slot.intentText:SetText(txt)
    slot.intentText:Show()
  else
    slot.intentIcon:Hide()
    slot.intentText:Hide()
  end
  local entries = e.dead and {} or statusEntries(e)
  for k, si in ipairs(slot.statusIcons) do
    local en = entries[k]
    if en then
      si.icon:SetTexture(en[1])
      if en[1]:find("Media") then si.icon:SetTexCoord(0, 1, 0, 1) else si.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
      si.text:SetText(en[2])
      si.text:SetTextColor(en[3], en[4], en[5])
      si.icon:Show()
      si.text:Show()
    else
      si.icon:Hide()
      si.text:Hide()
    end
  end
  local target = S.vm.target
  local isTarget = (target == i) and not e.dead
  slot.targetMark:SetShown(isTarget)
  slot.targetRing:SetShown(isTarget)
  if slot.deadShown ~= (e.dead and true or false) then
    slot.deadShown = e.dead and true or false
    slot.model:SetDead(slot.deadShown, false)
  end
  slot:SetAlpha(e.dead and 0.35 or 1)
end

local function layoutEnemies(animateIn)
  local vm = S.vm
  local n = vm and #vm.enemies or 0
  local xs, w = slotLayout(n)
  for i = 1, 3 do
    local slot = S.slots[i]
    if i <= n then
      slot:SetWidth(w)
      slot.cx = xs[i]
      slot:ClearAllPoints()
      slot:SetPoint("TOP", S.stage, "TOPLEFT", xs[i], 0)
      slot.model.frame:SetWidth(w)
      local e = vm.enemies[i]
      local d = enemyDef(e.key)
      if slot.modelKey ~= e.key or animateIn then
        slot.modelKey = e.key
        slot.deadShown = false
        slot.model:SetCreature(d and d.asset or e.key, d and d.icon)
      end
      refreshEnemy(i)
      if animateIn then
        slot:SetAlpha(0)
        local k = animK()
        local target = e.dead and 0.35 or 1
        S.tw:Add(0.35 * k, function(p)
          slot:SetAlpha(target * p)
          slot:SetPoint("TOP", S.stage, "TOPLEFT", xs[i] + (1 - outQuad(p)) * 60, 0)
        end, nil, (i - 1) * 0.08 * k)
      end
    else
      slot:Hide()
      slot.cx = nil
    end
  end
end

local function refreshCard(slotIdx)
  local c = S.cards[slotIdx]
  local m = S.vm and S.vm.team[slotIdx]
  if not m then c:Hide() return end
  c:Show()
  c.icon:SetTexture(creatureIcon(m.key))
  local r, g, b = orbColor(m.attr)
  c.border:SetColorTexture(r, g, b, 1)
  if m.sub then
    ns.OrbArt.Apply(c.sub, m.sub)
    c.sub:Show()
  else
    c.sub:Hide()
  end
  c.level:SetText("Lv" .. fmtInt(m.level or 1))
  c.lead:SetText(slotIdx == 1 and "Lead" or "")
  local bound = (m.bound or 0) > 0
  c.boundShade:SetShown(bound)
  c.boundText:SetShown(bound)
  c.boundText:SetText(bound and ("Bound\n" .. fmtInt(m.bound)) or "")
  local hasActive = m.active and ns.Actives and ns.Actives[m.active]
  local ready = hasActive and (m.cd or 0) <= 0 and not bound
  c.cd:SetText(hasActive and (ready and "" or fmtInt(m.cd or 0)) or "")
  c.cdbg:SetShown(hasActive and not ready)
  c.cd:SetShown(hasActive and not ready)
  c.ready:SetText(ready and "READY" or "")
  c.readyGlow:SetShown(ready and true or false)
  if c.readyAnim then
    if ready then c.readyAnim:Play() else c.readyAnim:Stop() end
  end
  if not ready and S.armedSlot == slotIdx then S.armedSlot = nil end
  c.armed:SetShown(S.armedSlot == slotIdx)
  c.icon:SetDesaturated(bound)
end

local function teamStatusEntries(vm)
  local out = {}
  local st = vm.status or {}
  local icons = ns.AssetIds and ns.AssetIds.icons or {}
  if st.poison then out[#out + 1] = { icons.poison or ACTION_ICON.poison, fmtInt(st.poison.turns) .. "t", 0.7, 1, 0.4 } end
  if st.shield then out[#out + 1] = { icons.powerWordShield or ACTION_ICON.shield, fmtInt(st.shield.turns) .. "t", 0.7, 0.85, 1 } end
  if st.haste then out[#out + 1] = { icons.lightningBolt or ACTION_ICON.haste, fmtInt(st.haste.turns) .. "t", 1, 0.5, 0.4 } end
  if st.moveBonus then out[#out + 1] = { icons.totem or ACTION_ICON.wait, fmtInt(st.moveBonus.turns) .. "t", 0.5, 1, 0.6 } end
  if st.buffs and #st.buffs > 0 then out[#out + 1] = { icons.battleShout or ACTION_ICON.enraged, fmtInt(st.buffs[1].turns) .. "t", 1, 0.85, 0.3 } end
  return out
end

local function refreshTeamHp(animate)
  local vm = S.vm
  if not vm then return end
  S.hp:Set(vm.hp or 0, vm.maxHp or 1, animate)
  local entries = teamStatusEntries(vm)
  for k, ts in ipairs(S.teamStatus) do
    local en = entries[k]
    if en then
      ts.icon:SetTexture(en[1])
      ts.text:SetText(en[2])
      ts.text:SetTextColor(en[3], en[4], en[5])
      ts.icon:Show()
      ts.text:Show()
    else
      ts.icon:Hide()
      ts.text:Hide()
    end
  end
end

local function refreshAll(animateEnemies)
  refreshHeader()
  layoutEnemies(animateEnemies)
  for k = 1, 5 do refreshCard(k) end
  refreshTeamHp(false)
end

-- Builds the view-model from db.run (plain copies; presentation advances it from events).
local function vmFromRun(run)
  return {
    dungeon = run.dungeon, floor = run.floor, floors = run.floors, turn = run.turn,
    hp = run.hp, maxHp = run.maxHp, rcv = run.rcv,
    team = deepCopy(run.team or {}), enemies = deepCopy(run.enemies or {}),
    status = deepCopy(run.status or {}), target = run.target,
  }
end

------------------------------------------------------------------------ tutorial

local function refreshTutorial()
  local s = S
  local run = ns.db and ns.db.run
  local tut = run and run.tutorial
  local d = run and ns.Dungeons and ns.Dungeons[run.dungeon]
  local def = d and d.tutorial
  if not tut or not def or run.floor ~= 1 then
    s.view:HideGuide()
    s.hint:Hide()
    return
  end
  local step = tut.step or 1
  local hintText = def.hints and def.hints[step]
  if step == 1 and def.path then
    s.view:ShowGuide(def.path)
  else
    s.view:HideGuide()
  end
  if hintText then
    s.hint.text:SetText(hintText)
    s.hint:Show()
  else
    s.hint:Hide()
  end
end

------------------------------------------------------------------------ sync and input state

local function setBusy(busy)
  S.busy = busy
  S.view:SetInputEnabled(not busy and ns.db and ns.db.run ~= nil)
  S.skip:SetShown(busy)
end

-- Rebuilds every widget from db.run (after /reload, after a skipped presentation, on show).
function Battle._sync(animateEnemies)
  local s = S
  local db = ns.db
  local run = db and db.run
  s.armedSlot = nil
  if not run then
    s.vm = nil
    s.emptyText:Show()
    s.header:Hide()
    for i = 1, 3 do s.slots[i]:Hide() end
    for k = 1, 5 do s.cards[k]:Hide() end
    s.hp:Hide()
    s.view.frame:Hide()
    s.hint:Hide()
    return
  end
  s.emptyText:Hide()
  s.header:Show()
  s.hp:Show()
  s.view.frame:Show()
  s.vm = vmFromRun(run)
  refreshAll(animateEnemies)
  if not s.view:IsDragging() then s.view:SetBoard(run.board) end
  local mt = ns.Game and ns.Game.moveTime and ns.Game.moveTime(db) or 5
  s.view:SetMoveTime(mt)
  refreshTutorial()
  setBusy(false)
end

------------------------------------------------------------------------ presentation

local Present = {}

-- Base damage preview for one combo (DESIGN.md: ATK x (1 + 0.25 x (orbs - 3)), sub x 1/3).
local function onCombo(combo, n)
  local vm = S.vm
  if not vm then return end
  local extra = 1 + 0.25 * ((combo.count or #combo.cells) - 3)
  local t = combo.type
  S.previews = S.previews or {}
  for slotIdx, m in ipairs(vm.team) do
    if (m.bound or 0) <= 0 and (m.attr == t or m.sub == t) then
      local base = (m.atk or 0) * extra
      if m.attr ~= t then base = base / 3 elseif m.sub == t then base = base * 1.1 end
      S.previews[slotIdx] = (S.previews[slotIdx] or 0) + base
      local c = S.cards[slotIdx]
      local r, g, b = orbGlow(t)
      c.preview:SetText(fmtInt(S.previews[slotIdx]))
      c.preview:SetTextColor(r, g, b)
      c.preview:Show()
      c.glow:SetVertexColor(r, g, b)
      local k = animK()
      if c.glowTween then c.glowTween.dead = true end
      c.glowTween = S.tw:Add(0.5 * k, function(p) c.glow:SetAlpha(1 - p * 0.55) end)
      S.tw:Add(0.12, function(p)
        c:SetPoint("TOPLEFT", S.inner, "TOPLEFT", c.baseX, c.baseY + 4 * sin(p * pi))
      end)
    end
  end
  if t == "heal" then
    S.healPreview = (S.healPreview or 0) + (vm.rcv or 0) * extra
    local x, y = hpCenter()
    floatText("+" .. fmtInt(S.healPreview), x + 120, y - 6, { size = 13, r = 1, g = 0.6, b = 0.8, rise = 8, hold = 0.25 })
  end
end

local function clearPreviews()
  S.previews = {}
  S.healPreview = 0
  for _, c in ipairs(S.cards) do
    c.preview:Hide()
    c.glow:SetAlpha(0)
  end
end

function Present.board(ev, seq)
  seq:AddAsync(function(done, instant)
    if instant then done() return end
    S.view:HideGuide()
    clearPreviews()
    S.view:PlaySteps(ev.steps, { before = ev.before }, onCombo, done)
  end, function() S.view:FinishAnimations() end)
end

function Present.comboTotal(ev, seq)
  if (ev.combos or 0) <= 0 then return end
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    local mult = ev.mult or 1
    banner(fmtInt(ev.combos) .. (ev.combos == 1 and " Combo" or " Combos"), fmtMult(mult) .. " damage", 1, 0.85, 0.3, 0.75 * k)
    for slotIdx, v in pairs(S.previews or {}) do
      local c = S.cards[slotIdx]
      c.preview:SetText(fmtInt(v * mult))
      S.tw:Add(0.18, function(p) c.preview:SetScale(1 + 0.35 * sin(p * pi)) end)
    end
  end, 0.55 * k)
end

local function hitText(t, attr)
  if t.nullified then return "BLOCKED", { size = 16, r = 0.7, g = 0.7, b = 0.7 } end
  local r, g, b = orbGlow(attr)
  if t.absorbed then
    return "+" .. fmtInt(t.amount), { size = 18, r = 0.4, g = 1, b = 0.4, tag = "ABSORBED", tagColor = { 0.4, 1, 0.4 } }
  end
  if t.mult == "strong" then
    return fmtInt(t.amount), { size = 26, r = 1, g = 0.85, b = 0.25, tag = "WEAK!", tagColor = { 1, 0.5, 0.2 } }
  elseif t.mult == "weak" then
    return fmtInt(t.amount), { size = 16, r = 0.75, g = 0.75, b = 0.8, tag = "RESIST", tagColor = { 0.6, 0.6, 0.7 } }
  end
  return fmtInt(t.amount), { size = 20, r = r, g = g, b = b }
end

-- Lands one hit on enemy t.enemy: HP bar, flash, wound anim, number.
local function landHit(t, attr)
  local slot = S.slots[t.enemy]
  local e = S.vm and S.vm.enemies[t.enemy]
  if not slot or not e then return end
  e.hp = t.hp or e.hp
  slot.hp:Set(e.hp, e.maxHp, true)
  local r, g, b = orbGlow(attr)
  slot.model:Flash(r, g, b)
  if not t.nullified and not t.absorbed then slot.model:PlayAnim("CombatWound") end
  local x, y = enemyCenter(t.enemy)
  burst(x, y, r, g, b, 90, 0.3)
  if showNumbers() then
    local str, style = hitText(t, attr)
    floatText(str, x + ((t.enemy * 13) % 20) - 10, y - 10, style)
  end
  play("hit" .. (attr and (attr:sub(1, 1):upper() .. attr:sub(2)) or ""))
end

function Present.attack(ev, seq)
  local k = animK()
  local flight = 0.22 * k
  seq:Add(function(instant)
    if instant then return end
    local c = S.cards[ev.slot]
    if c then
      S.tw:Add(0.16 * k, function(p)
        c:SetPoint("TOPLEFT", S.inner, "TOPLEFT", c.baseX, c.baseY + 10 * sin(p * pi))
      end)
      c.preview:Hide()
      c.glow:SetAlpha(0)
    end
    local m = S.vm and S.vm.team[ev.slot]
    if m then creatureSound(creatureDef(m.key) and creatureDef(m.key).asset, "Attack") end
    local x0, y0 = cardCenter(ev.slot)
    local r, g, b = orbGlow(ev.attr)
    for _, t in ipairs(ev.targets or {}) do
      local x1, y1 = enemyCenter(t.enemy)
      projectile(x0, y0 - 20, x1, y1, r, g, b, flight, 0, function() landHit(t, ev.attr) end)
    end
  end, flight + 0.1 * k)
end

function Present.enemyDefeated(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    local slot = S.slots[ev.enemy]
    local e = S.vm and S.vm.enemies[ev.enemy]
    if not slot or not e then return end
    e.dead, e.hp, e.intent = true, 0, nil
    local d = enemyDef(e.key)
    creatureSound(d and d.asset, "Death")
    slot.model:SetDead(true, true)
    slot.deadShown = true
    slot.badge:Hide()
    slot.intentIcon:Hide()
    slot.intentText:Hide()
    slot.targetMark:Hide()
    slot.targetRing:Hide()
    S.tw:Add(0.6 * k, function(p) slot:SetAlpha(1 - 0.65 * p) end, nil, 0.25 * k)
    if ev.drop then
      local c = creatureDef(ev.drop)
      local x, y = enemyCenter(ev.enemy)
      floatText("Recruit!", x, y - 30, { size = 15, r = 0.5, g = 1, b = 0.5, hold = 1.0,
        tag = c and c.name or ev.drop, tagColor = { 1, 1, 1 } })
      play("coin")
    end
  end, 0.45 * k)
end

function Present.heal(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    S.vm.hp = ev.hp or S.vm.hp
    refreshTeamHp(true)
    S.healPreview = 0
    local x, y = hpCenter()
    if (ev.amount or 0) > 0 then
      floatText("+" .. fmtInt(ev.amount), x, y - 4, { size = 20, r = 0.45, g = 1, b = 0.5, rise = 30 })
      burst(x, y, 0.4, 1, 0.5, 120, 0.4)
    end
    if ev.cured then floatText("Cured", x + 90, y - 4, { size = 13, r = 0.7, g = 1, b = 0.7 }) end
    play("heal")
  end, 0.45 * k)
end

function Present.statusTick(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    local vm = S.vm
    if ev.what == "poison" and ev.amount then
      vm.hp = ev.hp or vm.hp
      refreshTeamHp(true)
      local x, y = hpCenter()
      floatText("-" .. fmtInt(ev.amount), x, y - 4, { size = 16, r = 0.7, g = 0.4, b = 1, tag = "POISON", tagColor = { 0.6, 1, 0.4 } })
    end
    if ev.expired then
      local st = vm.status
      if ev.what == "poison" then st.poison = nil
      elseif ev.what == "haste" then st.haste = nil
      elseif ev.what == "moveBonus" then st.moveBonus = nil
      elseif ev.what == "shield" then st.shield = nil
      elseif ev.what == "buff" then st.buffs = {}
      elseif ev.what == "bind" and ev.slot and vm.team[ev.slot] then
        vm.team[ev.slot].bound = 0
        refreshCard(ev.slot)
      elseif ev.enemy and vm.enemies[ev.enemy] then
        local e = vm.enemies[ev.enemy]
        e.status = e.status or {}
        if ev.what == "enemyShield" then e.status.shield = nil
        elseif ev.what == "absorb" then e.status.absorb = nil
        elseif ev.what == "comboShield" then e.status.comboShield = nil end
        refreshEnemy(ev.enemy)
      end
      refreshTeamHp(false)
    end
  end, (ev.what == "poison" and ev.amount) and 0.4 * k or 0)
end

function Present.cooldowns(ev, seq)
  seq:Add(function(instant)
    if instant then return end
    for slotIdx, cd in pairs(ev.cds or {}) do
      local m = S.vm.team[slotIdx]
      if m then
        m.cd = cd
        refreshCard(slotIdx)
      end
    end
  end, 0)
end

function Present.countdown(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    local e = S.vm.enemies[ev.enemy]
    local slot = S.slots[ev.enemy]
    if not e or not slot then return end
    e.cd = ev.cd
    slot.badge.text:SetText(fmtInt(ev.cd))
    if ev.cd <= 1 then slot.badge.text:SetTextColor(1, 0.3, 0.2) end
    local g = slot.badge.glow
    S.tw:Add(0.3 * k, function(p)
      slot.badge.text:SetScale(1 + 0.45 * sin(p * pi))
      g:SetAlpha((ev.cd <= 0 and 0.9 or 0.45) * sin(p * pi))
    end)
  end, 0.12 * k)
end

function Present.enemyAction(ev, seq)
  local k = animK()
  local hits = ev.hits or {}
  local dur = 0.55 * k + (#hits > 1 and (#hits - 1) * 0.18 * k or 0)
  seq:Add(function(instant)
    if instant then return end
    local vm = S.vm
    local e = vm.enemies[ev.enemy]
    local slot = S.slots[ev.enemy]
    if not e or not slot then return end
    local d = enemyDef(e.key)
    local ex, ey = enemyCenter(ev.enemy)
    if ev.preemptive then floatText("Ambush!", ex, ey - 50, { size = 14, r = 1, g = 0.5, b = 0.3 }) end
    if ev.action == "attack" then
      slot.model:PlayAnim("Attack1H")
      creatureSound(d and d.asset, "Attack")
      play("enemyAttack")
      -- Lunge toward the team.
      S.tw:Add(0.22 * k, function(p)
        slot:SetPoint("TOP", S.stage, "TOPLEFT", slot.cx or ex, -14 * sin(p * pi))
      end)
      local total = 0
      for h, dmg in ipairs(hits) do
        local delay = 0.16 * k + (h - 1) * 0.18 * k
        total = total + dmg
        S.tw:Add(0.01, function() end, function()
          shake(5, 0.25)
          local x, y = hpCenter()
          floatText("-" .. fmtInt(dmg), x - 40 + h * 18, y - 6, { size = 20, r = 1, g = 0.3, b = 0.25 })
          burst(x, y - 30, 1, 0.25, 0.15, 160, 0.3)
          local cur = S.hp.value - dmg
          vm.hp = max(0, cur)
          S.hp:Set(vm.hp, vm.maxHp, true)
        end, delay)
      end
      -- Re-assert the final committed value at the end.
      S.tw:Add(0.01, function() end, function()
        vm.hp = ev.hp or vm.hp
        refreshTeamHp(true)
      end, 0.2 * k + #hits * 0.18 * k)
    else
      slot.model:PlayAnim("SpellCastOmni")
      local label = ev.text or ev.action
      floatText(label, ex, ey - 46, { size = 13, r = 1, g = 0.85, b = 0.5, hold = 0.6 })
      if ev.action == "heal" and ev.enemyHp then
        e.hp = ev.enemyHp
        slot.hp:Set(e.hp, e.maxHp, true)
        floatText("+" .. fmtInt(ev.amount or 0), ex, ey - 10, { size = 18, r = 0.4, g = 1, b = 0.4 })
      end
      local st = ev.status
      if st then
        e.status = e.status or {}
        if st.shield then e.status.shield = st.shield end
        if st.absorb then e.status.absorb = st.absorb end
        if st.comboShield then e.status.comboShield = st.comboShield end
        if st.poison then vm.status.poison = st.poison end
        if st.haste then vm.status.haste = st.haste end
        if st.bind and vm.team[st.bind.slot] then
          vm.team[st.bind.slot].bound = st.bind.turns
          refreshCard(st.bind.slot)
          local cx, cy = cardCenter(st.bind.slot)
          floatText("Bound!", cx, cy - 10, { size = 13, r = 1, g = 0.4, b = 0.4 })
        end
        refreshEnemy(ev.enemy)
        refreshTeamHp(false)
      end
      if ev.changed and #ev.changed > 0 then
        S.view:PlayChanged(ev.changed, ev.to or "blight")
      end
    end
  end, dur, function() S.view:FinishAnimations() end)
end

function Present.intent(ev, seq)
  seq:Add(function(instant)
    if instant then return end
    local e = S.vm.enemies[ev.enemy]
    if not e then return end
    e.intent = ev.intent
    if ev.cd then e.cd = ev.cd end
    refreshEnemy(ev.enemy)
  end, 0)
end

function Present.enemyStatus(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    local e = S.vm.enemies[ev.enemy]
    if not e then return end
    local x, y = enemyCenter(ev.enemy)
    if ev.status == "enraged" then
      e.status = e.status or {}
      e.status.enraged = true
      S.slots[ev.enemy].model:PlayAnim("BattleRoar")
      floatText("ENRAGED!", x, y - 40, { size = 18, r = 1, g = 0.3, b = 0.2, hold = 0.7 })
      refreshEnemy(ev.enemy)
    else
      floatText("!", x, y - 50, { size = 22, r = 1, g = 0.8, b = 0.2 })
    end
  end, 0.45 * k)
end

function Present.active(ev, seq)
  local k = animK()
  local m = S.vm and S.vm.team[ev.slot]
  local def = ns.Actives and ns.Actives[ev.skill]
  seq:Add(function(instant)
    if instant then return end
    if m then m.cd = ev.cd or m.cdMax end
    refreshCard(ev.slot)
    local c = S.cards[ev.slot]
    local r, g, b = orbGlow(m and m.attr)
    c.glow:SetVertexColor(r, g, b)
    S.tw:Add(0.6 * k, function(p) c.glow:SetAlpha(1 - p) end)
    banner(def and def.name or ev.skill, m and creatureDef(m.key) and creatureDef(m.key).name or "", r, g, b, 0.8 * k)
    play("active")
  end, 0.45 * k)
  for _, eff in ipairs(ev.effects or {}) do
    local kind = eff.kind
    if (kind == "convert" or kind == "spawn" or kind == "cleanse") and eff.changed then
      seq:AddAsync(function(done, instant)
        if instant then done() return end
        S.view:PlayChanged(eff.changed, eff.to, done)
      end, function() S.view:FinishAnimations() end)
    elseif kind == "reroll" and eff.board then
      seq:AddAsync(function(done, instant)
        if instant then done() return end
        local b = ns.Board.deserialize(eff.board)
        local cur = S.view:GetCells()
        local changed = {}
        for i = 1, #b.cells do
          if cur[i] ~= b.cells[i] then changed[#changed + 1] = i end
        end
        S.view:PlayChanged(changed, b.cells, done)
      end, function() S.view:FinishAnimations() end)
    elseif kind == "heal" then
      seq:Add(function(instant)
        if instant then return end
        S.vm.hp = eff.hp or S.vm.hp
        refreshTeamHp(true)
        local x, y = hpCenter()
        floatText("+" .. fmtInt(eff.amount or 0), x, y - 4, { size = 20, r = 0.45, g = 1, b = 0.5 })
      end, 0.4 * k)
    elseif kind == "gravity" or kind == "strike" then
      seq:Add(function(instant)
        if instant then return end
        local x0, y0 = cardCenter(ev.slot)
        local attr = eff.attr or (m and m.attr)
        local r, g, b = orbGlow(attr)
        for _, t in ipairs(eff.targets or {}) do
          local x1, y1 = enemyCenter(t.enemy)
          projectile(x0, y0 - 20, x1, y1, r, g, b, 0.25 * k, 0, function() landHit(t, attr) end)
        end
      end, 0.45 * k)
    elseif kind == "delay" then
      seq:Add(function(instant)
        if instant then return end
        for _, en in ipairs(eff.enemies or {}) do
          local e = S.vm.enemies[en.enemy]
          if e then
            e.cd = en.cd
            refreshEnemy(en.enemy)
            local x, y = enemyCenter(en.enemy)
            floatText("+" .. fmtInt(eff.turns or 1), x + 40, y - 50, { size = 16, r = 0.6, g = 0.85, b = 1, tag = "DELAY" })
          end
        end
      end, 0.4 * k)
    else
      -- shield / buff / moveTime / cure: status icons come from the final sync.
      seq:Add(function(instant)
        if instant then return end
        local x, y = hpCenter()
        local label = (kind == "shield" and "Shielded") or (kind == "buff" and "Empowered")
          or (kind == "moveTime" and "+Time") or (kind == "cure" and "Cured") or kind
        floatText(label, x, y - 10, { size = 15, r = 0.7, g = 0.9, b = 1 })
      end, 0.3 * k)
    end
  end
end

function Present.floorClear(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    banner("Floor Cleared!", "Floor " .. fmtInt(ev.floor) .. " of " .. fmtInt(ev.floors or S.vm.floors), 1, 0.85, 0.3, 1.0 * k)
    play("floorClear")
  end, 1.0 * k)
end

function Present.floorStart(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    local vm = S.vm
    vm.floor = ev.floor
    vm.floors = ev.floors or vm.floors
    vm.enemies = deepCopy(ev.enemies or {})
    vm.target = nil
    refreshHeader()
    layoutEnemies(true)
    local boss
    for _, e in ipairs(vm.enemies) do if e.boss then boss = e end end
    if boss then
      banner("BOSS", boss.name or "", 1, 0.3, 0.2, 1.2 * k)
      local d = enemyDef(boss.key)
      creatureSound(d and d.asset, "Aggro")
    end
  end, 0.7 * k)
end

function Present.victory(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    banner("Victory!", "", 1, 0.85, 0.3, 1.4 * k)
    play("victory")
  end, 1.3 * k)
end

function Present.defeat(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    banner("Defeat", "Your team has fallen", 0.9, 0.3, 0.25, 1.4 * k)
    play("defeat")
  end, 1.3 * k)
end

-- Plays an event log. onDone runs after the sequence (or after it is skipped).
function Battle._present(events)
  local s = S
  s.seq:Clear()
  setBusy(true)
  clearPreviews()
  for _, ev in ipairs(events or {}) do
    local fn = Present[ev.type]
    if fn then fn(ev, s.seq) end
  end
  s.seq:Run(function() Battle._presentDone() end)
end

function Battle._presentDone()
  local s = S
  s.tw:FinishAll()
  s.view:FinishAnimations()
  clearPreviews()
  s.inner:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, 0)
  local db = ns.db
  if not s.hiding and s.frame:IsVisible() and db and not db.run and db.lastResult and ns.UI and ns.UI.Show then
    ns.UI.Show("results")
    return
  end
  if not s.hiding then Battle._sync(false) end
end

function Battle._skip()
  if S.busy then
    S.tw:FinishAll()
    S.seq:FinishAll()
  end
end

------------------------------------------------------------------------ input

function Battle._onPickup(t)
  local s = S
  s.armedSlot = nil
  for k = 1, 5 do refreshCard(k) end
  tooltipHide()
  -- Strong / weak arrows against each enemy for the held orb's attribute.
  local vm = s.vm
  if vm and ns.Orbs then
    for i, e in ipairs(vm.enemies) do
      local slot = s.slots[i]
      local mult = (not e.dead) and ns.Orbs.mult(t, e.attr) or 1
      if mult ~= 1 then
        local up = mult > 1
        slot.arrow.tex:SetVertexColor(up and 0.3 or 1, up and 1 or 0.35, up and 0.3 or 0.3)
        if slot.arrow.tex.SetRotation then slot.arrow.tex:SetRotation(up and pi / 2 or -pi / 2) end
        slot.arrow.text:SetText(up and "x2" or "x0.5")
        slot.arrow.text:SetTextColor(up and 0.4 or 1, up and 1 or 0.4, 0.4)
        slot.arrow:Show()
      else
        slot.arrow:Hide()
      end
    end
    -- Cards that the held colour would fire light up softly.
    for k, m in ipairs(vm.team) do
      local c = s.cards[k]
      if m.attr == t or m.sub == t then
        local r, g, b = orbGlow(t)
        c.glow:SetVertexColor(r, g, b)
        c.glow:SetAlpha(0.45)
      else
        c.glow:SetAlpha(0)
      end
    end
  end
end

function Battle._onDragEnd()
  for i = 1, 3 do S.slots[i].arrow:Hide() end
  for _, c in ipairs(S.cards) do c.glow:SetAlpha(0) end
  refreshTutorial()
end

function Battle._onMoveFinished(path)
  local s = S
  Battle._onDragEnd()
  local db = ns.db
  if not db or not db.run or not ns.Game then return end
  setBusy(true)
  local events, reason = ns.Game.submitMove(db, path)
  if reason or not events or #events == 0 then
    -- Rejected (no turn passed): show the committed board again.
    Battle._sync(false)
    return
  end
  Battle._present(events)
end

-- Hide while dragging. Deliberate close with >= 1 swap commits the move (presentation skipped);
-- no swap, or an involuntary (combat) hide, cancels and restores the board.
function Battle._handleDragInterrupt()
  local s = S
  if not s or not s.view:IsDragging() then return end
  local involuntary = ns.UI and ns.UI.hideReason == "combat"
  local path = s.view:CancelDrag(involuntary)
  Battle._onDragEnd()
  if path and not involuntary and ns.db and ns.db.run and ns.Game then
    ns.Game.submitMove(ns.db, path)
  end
end

function Battle._onEnemyClick(i)
  local s = S
  if s.busy or s.view:IsDragging() or not s.vm then return end
  local e = s.vm.enemies[i]
  if not e or e.dead then return end
  local new = (s.vm.target == i) and nil or i
  if ns.Game and ns.db then ns.Game.setTarget(ns.db, new) end
  local run = ns.db and ns.db.run
  s.vm.target = run and run.target or new
  play("click")
  for k = 1, #s.vm.enemies do refreshEnemy(k) end
end

function Battle._onCardClick(slotIdx)
  local s = S
  if s.busy or s.view:IsDragging() or not s.vm then return end
  local m = s.vm.team[slotIdx]
  if not m or not m.active or not (ns.Actives and ns.Actives[m.active]) then return end
  local ready = (m.cd or 0) <= 0 and (m.bound or 0) <= 0
  if not ready then
    play("click")
    return
  end
  if s.armedSlot ~= slotIdx then
    -- First click arms the active; a second click within a few seconds uses it.
    s.armedSlot = slotIdx
    for k = 1, 5 do refreshCard(k) end
    play("click")
    Battle._cardTooltip(s.cards[slotIdx], slotIdx)
    local token = (s.armToken or 0) + 1
    s.armToken = token
    after(4, function()
      if S.armToken == token and S.armedSlot == slotIdx then
        S.armedSlot = nil
        for k = 1, 5 do refreshCard(k) end
      end
    end)
    return
  end
  s.armedSlot = nil
  tooltipHide()
  local ok, events = ns.Game.useActive(ns.db, slotIdx)
  if not ok then
    Battle._sync(false)
    return
  end
  Battle._present(events)
end

------------------------------------------------------------------------ tooltips

function Battle._cardTooltip(owner, slotIdx)
  local s = S
  if s.view:IsDragging() then return end
  local m = s.vm and s.vm.team[slotIdx]
  if not m then return end
  local c = creatureDef(m.key)
  local lines = {}
  local D = ns.Describe
  if D then
    lines[#lines + 1] = D.creatureLine(m.key)
    lines[#lines + 1] = "Lv " .. fmtInt(m.level or 1) .. "  HP " .. fmtInt(m.hp or 0) .. "  ATK " .. fmtInt(m.atk or 0) .. "  RCV " .. fmtInt(m.rcv or 0)
    if m.active then
      lines[#lines + 1] = { "Active - " .. D.active(m.active, { skill = m.skill, member = m }), "gold" }
    end
    if slotIdx == 1 and m.leader then lines[#lines + 1] = { "Leader - " .. D.leader(m.leader), "good" } end
  end
  if (m.bound or 0) > 0 then
    lines[#lines + 1] = { "Bound for " .. fmtInt(m.bound) .. " more turn(s).", "bad" }
  elseif m.active and (m.cd or 0) > 0 then
    lines[#lines + 1] = { "Ready in " .. fmtInt(m.cd) .. " turn(s).", "dim" }
  elseif m.active then
    if s.armedSlot == slotIdx then
      lines[#lines + 1] = { "Click again to use it.", "good" }
    else
      lines[#lines + 1] = { "Ready! Click to use (click twice to confirm).", "good" }
    end
  end
  tooltipShow(owner, c and c.name or m.key, lines)
end

function Battle._enemyTooltip(owner, i)
  local s = S
  if s.view:IsDragging() then return end
  local e = s.vm and s.vm.enemies[i]
  if not e then return end
  local lines = {}
  local info = ns.Orbs and ns.Orbs.info[e.attr]
  lines[#lines + 1] = (info and info.name or e.attr or "") .. "  HP " .. fmtInt(e.hp) .. " / " .. fmtInt(e.maxHp)
  local D = ns.Describe
  if D and e.intent and not e.dead then
    lines[#lines + 1] = { "In " .. fmtInt(e.cd or 0) .. " turn(s): " .. D.intent(e.intent, ns.db and ns.db.run), "gold" }
  end
  if D then
    for _, l in ipairs(D.enemyStatus(e)) do lines[#lines + 1] = l end
    local drop = D.dropChance(e)
    if drop then lines[#lines + 1] = { drop, "good" } end
  end
  lines[#lines + 1] = { (s.vm.target == i) and "Targeted. Click to clear." or "Click to target.", "dim" }
  tooltipShow(owner, e.name or e.key, lines)
end

------------------------------------------------------------------------ screen contract

function Battle.show(frame)
  local s = S
  if not s then return end
  s.hiding = false
  s.seq:Clear()
  s.tw:FinishAll()
  s.inner:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, 0)
  Battle._sync(true)
  if not (ns.db and ns.db.run) then
    -- Nothing to fight: let the shell route (results or home) once this show completes.
    after(0, function()
      if S.frame:IsVisible() and not (ns.db and ns.db.run) and ns.UI and ns.UI.Route and ns.UI.Show then
        local to = ns.UI.Route()
        if to ~= "battle" then ns.UI.Show(to) end
      end
    end)
  end
end

-- Idempotent: runs from the shell's hide() and from the frame's own OnHide.
function Battle._interrupt()
  local s = S
  if not s then return end
  s.hiding = true
  if s.view:IsDragging() then Battle._handleDragInterrupt() end
  if s.seq:IsRunning() then s.seq:FinishAll() end
  s.tw:FinishAll()
  s.view:FinishAnimations()
  s.inner:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, 0)
  s.armedSlot = nil
  setBusy(false)
  tooltipHide()
end

-- Read-only access for development fixtures (tools/art/dev); not used by the addon.
function Battle._state() return S end

function Battle.hide(frame)
  Battle._interrupt()
end

function Battle._onFrameHide()
  Battle._interrupt()
end
