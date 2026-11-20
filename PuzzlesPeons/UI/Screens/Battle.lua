local ADDON, ns = ...
-- The battle screen: enemies on a stage, the team strip, team HP, and the board.
-- ns.Screens.battle = { create(parent) -> frame, show(frame), hide(frame) }
--
-- Golden rule: every action goes through ns.Game (submitMove, useActive, setTarget), which commits
-- db first and returns an event log. This screen only presents the log with a Sequencer. Skipping
-- (click during playback, or a mouse-down on the board, which then starts the drag) or hiding
-- finishes the presentation instantly and re-syncs from db.run. Numbers shown (card totals, hits)
-- come from the events; this file never recomputes damage.
--
-- Pacing: team attacks overlap (a short stagger, projectiles fly together); the combo banner, kill
-- animations, floating numbers and the boss banner are cosmetic and never hold the input lock.
-- Tweens that carry state (projectile hits, enemy hits on the team HP) finish inside their step.
--
-- Pixel budget of the 400 x 660 content area (top to bottom):
--   0-20    floor header (floor n/N, dungeon, turn; a Heroic run adds "Heroic: <modifier>", with a tooltip)
--   20-236  stage: up to 3 enemy slots (name, model, countdown badge, HP bar, intent, status chips)
--   238-310 team strip: 5 cards of 76 x 72 (portrait, level / READY footer)
--   312-330 team HP bar with status chips (debuffs left, buffs right); with supplies in the run,
--           the bar is inset and two 24 px supply buttons sit at its ends (310-334)
--   332-338 move timer, a thin bar shown while you drag (the HP bar stays visible)
--   340-660 board: 6 x 5 cells of 64 px (384 x 320), x = 8

local Battle = {}
ns.Screens = ns.Screens or {}
ns.Screens.battle = Battle

local floor, min, max, sin, pi, abs = math.floor, math.min, math.max, math.sin, math.pi, math.abs
-- The client's standard font (follows font-replacing UI skins), else Friz Quadrata. Never below 11 px.
local FONT = (GameFontNormal and GameFontNormal.GetFont and GameFontNormal:GetFont()) or "Fonts\\FRIZQT__.TTF"
local MIN_FONT = 11

local CW, CH = 400, 660
local HEADER_H = 20
local STAGE_Y, STAGE_H = 20, 216
local TEAM_Y, CARD_W, CARD_H, CARD_GAP = 238, 76, 72, 2
local HP_Y, HP_H = 312, 18
local TIMER_H = 7
local SUP = 24                                       -- supply button size (Revision 3)
local BOARD_Y, BOARD_X = 340, 8
local SKULL = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01"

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
  { "defias", "humanMale" },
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
  local K = ns.Theme and ns.Theme.ANIM or { full = 1, reduced = 0.6, minimal = 0.15 }
  if a == "minimal" then return K.minimal, "minimal" end
  if a == "reduced" then return K.reduced, "reduced" end
  return K.full, "full"
end

-- Errors inside OnUpdate are reported through the client's handler a few times per session at most.
local reported = 0
local function report(err)
  reported = reported + 1
  if reported > 3 then return end
  local h = geterrorhandler and geterrorhandler()
  if h then pcall(h, err) end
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

-- Puts the tooltip beside the battle window, level with the owner's top, so it never covers the
-- thing it describes (right side, or left when there is no room). Falls back to ANCHOR_TOP.
-- Returns true when it placed the tooltip.
local function placeBeside(tip, owner)
  local win = S and S.frame
  if not (win and owner and tip.ClearAllPoints and win.GetRight and UIParent) then return false end
  local wr, wl = win:GetRight(), win:GetLeft()
  local ot, or_, ol = owner:GetTop(), owner:GetRight(), owner:GetLeft()
  local ur = UIParent:GetRight()
  if not (wr and wl and ot and or_ and ol and ur) then return false end
  local es = win:GetEffectiveScale()
  local ts = tip:GetEffectiveScale()
  local us = UIParent:GetEffectiveScale()
  local tipW = (tip:GetWidth() or 250) * ts
  local roomRight = ur * us - (wr * es + 12 * es)
  tip:ClearAllPoints()
  if roomRight >= tipW then
    tip:SetPoint("TOPLEFT", owner, "TOPRIGHT", ((wr - or_) * es + 12 * es) / ts, 0)
  else
    tip:SetPoint("TOPRIGHT", owner, "TOPLEFT", -((ol - wl) * es + 12 * es) / ts, 0)
  end
  return true
end

local function tooltipShow(owner, title, lines)
  local W = ns.Widgets
  if W and W.Tooltip and W.Tooltip.Show then
    W.Tooltip.Show(owner, title, lines, "ANCHOR_NONE")
  elseif GameTooltip then
    GameTooltip:SetOwner(owner, "ANCHOR_NONE")
    GameTooltip:SetText(title or "", 1, 0.82, 0, 1, true)
    for _, l in ipairs(lines or {}) do
      local text = l
      if type(l) == "table" then text = l[1] end
      if text and text ~= "" then GameTooltip:AddLine(text, 0.95, 0.92, 0.85, true) end
    end
    GameTooltip:Show()
  end
  local tip = GameTooltip
  if tip and tip:IsShown() and not placeBeside(tip, owner) then
    tip:ClearAllPoints()
    tip:SetPoint("BOTTOM", owner, "TOP", 0, 4)
  end
end

local function tooltipHide()
  if GameTooltip then GameTooltip:Hide() end
end

-- The Heroic modifier of the run in progress ({ key, name, text }), or nil: a normal run, or a core
-- without Heroic dungeons (Revision 4).
local function runModifier()
  local D = ns.UI and ns.UI.Data
  if D and D.runModifier then return D.runModifier() end
  return nil
end

local function heroicPaint(str)
  local Theme = ns.Theme
  if Theme and Theme.Paint and Theme.colors and Theme.colors.heroic then return Theme.Paint("heroic", str) end
  return "|cffff8f61" .. str .. "|r"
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
  local function step(elapsed)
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
  end
  -- A throwing tween is reported once; every tween is then finished (protected) and the frame stops.
  local function abort()
    local list = tw.list
    tw.list = {}
    for _, w in ipairs(list) do
      if not w.dead then
        w.dead = true
        pcall(w.fn, 1)
        if w.done then pcall(w.done) end
      end
    end
    f:Hide()
  end
  f:SetScript("OnUpdate", function(_, elapsed)
    if elapsed > 0.1 then elapsed = 0.1 end
    local ok, err = pcall(step, elapsed)
    if not ok then
      report(err)
      abort()
    end
  end)
  -- cosmetic = true: may outlive the presentation (numbers, banners, fades); FlushState leaves it.
  function tw:Add(dur, fn, done, delay, cosmetic)
    local w = { t = -(delay or 0), dur = max(dur, 0.001), fn = fn, done = done, cosmetic = cosmetic }
    self.list[#self.list + 1] = w
    f:Show()
    return w
  end
  -- Finishes tweens now (all of them, or only the state-carrying ones with stateOnly).
  function tw:FinishAll(stateOnly)
    local guard = 0
    while guard < 50 do
      guard = guard + 1
      local list, keep, any = self.list, {}, false
      self.list = keep
      for _, w in ipairs(list) do
        if not w.dead then
          if stateOnly and w.cosmetic then
            keep[#keep + 1] = w
          else
            any = true
            w.dead = true
            w.fn(1)
            if w.done then w.done() end
          end
        end
      end
      -- Callbacks may have added tweens: keep them, and loop if they need finishing too.
      if not any then break end
    end
    if #self.list == 0 then f:Hide() end
  end
  function tw:FlushState() self:FinishAll(true) end
  return tw
end

------------------------------------------------------------------------ small widgets

local function text(parent, size, flags, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  fs:SetFont(FONT, max(MIN_FONT, size or 12), flags or "OUTLINE")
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
    return max(0.001, (b.w - 2) * max(0, min(1, v / max(1, b.maxValue))))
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

  -- Resizes the bar (the fill is measured from b.w).
  function b:SetBarWidth(nw)
    if self.w == nw then return end
    self.w = nw
    self:SetWidth(nw)
    paint()
  end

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

------------------------------------------------------------------------ status chips
-- A row of small chips: icon + label ("Poison 2") with a red (debuff) or green (buff) border.
-- Chips flow left to right (or right to left with align = "RIGHT") and wrap onto up to maxRows
-- rows. When they still do not fit, labels shrink to the turn count; anything left over is shown
-- as a "+N" chip, so nothing is ever dropped silently.
-- entry = { icon, label, short, debuff = bool, full = bool (icon texture needs no crop) }

local CHIP_H = 15

local function newChips(parent, width, maxRows, align)
  local o = { frame = CreateFrame("Frame", nil, parent), chips = {}, width = width, maxRows = maxRows or 1,
    align = align or "LEFT" }
  o.frame:SetSize(width, CHIP_H * o.maxRows + 2 * (o.maxRows - 1))
  local function chip(k)
    local c = o.chips[k]
    if c then return c end
    c = CreateFrame("Frame", nil, o.frame)
    c:SetHeight(CHIP_H)
    c.edge = solid(c, "BACKGROUND", 1, 1, 1, 1)
    c.edge:SetAllPoints()
    c.bg = solid(c, "BORDER", 0.04, 0.03, 0.02, 0.92)
    c.bg:SetPoint("TOPLEFT", 1, -1)
    c.bg:SetPoint("BOTTOMRIGHT", -1, 1)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(CHIP_H - 2, CHIP_H - 2)
    c.icon:SetPoint("LEFT", 1, 0)
    c.text = text(c, MIN_FONT, "OUTLINE")
    c.text:SetPoint("LEFT", c.icon, "RIGHT", 2, 0)
    c.text:SetWordWrap(false)
    o.chips[k] = c
    return c
  end
  local function textWidth(fs)
    local w = fs.GetStringWidth and fs:GetStringWidth() or 0
    if not w or w <= 0 then w = 7 * #(fs:GetText() or "") end
    return w
  end
  -- Lays out n chips with the given labels; returns false when they do not fit.
  local function layout(entries, n, compactFrom, more)
    local x, row = 0, 1
    local pos = {}
    for k = 1, n + (more and 1 or 0) do
      local c = chip(k)
      local e = entries[k]
      if k > n then
        c.icon:Hide()
        c.text:ClearAllPoints()
        c.text:SetPoint("LEFT", 3, 0)
        c.text:SetText("+" .. string.format("%d", more))
        c.text:SetTextColor(1, 0.9, 0.6)
        c.edge:SetColorTexture(0.6, 0.55, 0.45, 1)
      else
        c.icon:Show()
        c.text:ClearAllPoints()
        c.text:SetPoint("LEFT", c.icon, "RIGHT", 2, 0)
        c.icon:SetTexture(e[1])
        if e.full then c.icon:SetTexCoord(0, 1, 0, 1) else c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        c.text:SetText(k >= compactFrom and e[3] or e[2])
        local tc = e.color or (e.debuff and { 1, 0.55, 0.5 } or { 0.65, 1, 0.6 })
        c.text:SetTextColor(tc[1], tc[2], tc[3])
        if e.debuff then c.edge:SetColorTexture(0.85, 0.15, 0.1, 1) else c.edge:SetColorTexture(0.25, 0.8, 0.25, 1) end
      end
      local w = floor((k > n and 0 or CHIP_H) + 4 + textWidth(c.text) + 0.5)
      c:SetWidth(w)
      if x > 0 and x + w > o.width then
        row, x = row + 1, 0
      end
      if row > o.maxRows or w > o.width then return false end
      pos[k] = { x, row }
      x = x + w + 3
    end
    for k, p in ipairs(pos) do
      local c = o.chips[k]
      c:ClearAllPoints()
      local y = -(p[2] - 1) * (CHIP_H + 2)
      if o.align == "RIGHT" then
        c:SetPoint("TOPRIGHT", o.frame, "TOPRIGHT", -p[1], y)
      else
        c:SetPoint("TOPLEFT", o.frame, "TOPLEFT", p[1], y)
      end
      c:Show()
    end
    for k = #pos + 1, #o.chips do o.chips[k]:Hide() end
    o.rows = 0
    for _, p in ipairs(pos) do if p[2] > o.rows then o.rows = p[2] end end
    return true
  end
  function o:SetWidth(w)
    self.width = w
    self.frame:SetWidth(w)
  end
  function o:Set(entries)
    entries = entries or {}
    local n = #entries
    if n == 0 then
      for _, c in ipairs(self.chips) do c:Hide() end
      self.rows = 0
      return
    end
    -- Full labels; else shorten from the last chip back; else drop chips into a "+N".
    for from = n + 1, 1, -1 do
      if layout(entries, n, from) then return end
    end
    for keep = n - 1, 0, -1 do
      if layout(entries, keep, 1, n - keep) then return end
    end
  end
  return o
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
  s.turnText = text(h, 11, "OUTLINE")
  s.turnText:SetPoint("RIGHT", -8, 0)
  s.turnText:SetTextColor(0.7, 0.66, 0.58)
  -- Heroic runs: the centre text names the modifier, and pointing at it explains it. The frame covers the
  -- text only, and sits under the click-to-skip catcher, so it never takes a skip click.
  local tip = CreateFrame("Frame", nil, h)
  tip:SetPoint("TOPLEFT", s.zoneText, "TOPLEFT", -4, 3)
  tip:SetPoint("BOTTOMRIGHT", s.zoneText, "BOTTOMRIGHT", 4, -3)
  tip:EnableMouse(true)
  tip:SetScript("OnEnter", function(self) Battle._modifierTooltip(self) end)
  tip:SetScript("OnLeave", tooltipHide)
  tip:Hide()
  s.modTip = tip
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

  local name = text(slot, 12, "OUTLINE")
  name:SetPoint("TOP", slot, "TOP", 8, -3)
  name:SetWidth(120)
  name:SetHeight(15)
  name:SetWordWrap(false)
  slot.name = name
  local attr = slot:CreateTexture(nil, "OVERLAY")
  attr:SetSize(15, 15)
  attr:SetPoint("RIGHT", name, "LEFT", 0, 0)
  slot.attr = attr
  -- BOSS tag: a small pill inside the stage, top-left of the model (never under the header).
  local bossTag = CreateFrame("Frame", nil, slot)
  bossTag:SetSize(38, 15)
  bossTag:SetPoint("TOPLEFT", slot, "TOPLEFT", 3, -20)
  bossTag:SetFrameLevel(slot:GetFrameLevel() + 13)
  local bossBg = solid(bossTag, "BACKGROUND", 0.45, 0.05, 0.03, 0.92)
  bossBg:SetAllPoints()
  local boss = text(bossTag, 11, "OUTLINE")
  boss:SetPoint("CENTER", 0, 0)
  boss:SetText("BOSS")
  boss:SetTextColor(1, 0.85, 0.6)
  bossTag.label, bossTag.bg = boss, bossBg
  bossTag:Hide()
  slot.bossTag = bossTag

  slot.model = ns.Models.Create(slot, 130, 114, { portraitSize = 80, camScale = 1.2 })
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
  ring:SetPoint("CENTER", slot, "TOP", 0, -122)
  ring:Hide()
  slot.targetRing = ring

  -- Countdown badge.
  local badge = CreateFrame("Frame", nil, slot)
  badge:SetSize(36, 36)
  badge:SetPoint("TOPRIGHT", slot, "TOPRIGHT", -2, -20)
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

  -- Strong / weak arrow (shown while dragging), under the BOSS tag.
  local arrow = CreateFrame("Frame", nil, slot)
  arrow:SetSize(44, 20)
  arrow:SetPoint("TOPLEFT", slot, "TOPLEFT", 3, -38)
  arrow:SetFrameLevel(slot:GetFrameLevel() + 12)
  local at = arrow:CreateTexture(nil, "OVERLAY")
  at:SetTexture(ns.OrbArt.Media("chevron"))
  at:SetSize(16, 16)
  at:SetPoint("LEFT")
  local atxt = text(arrow, 12, "OUTLINE")
  atxt:SetPoint("LEFT", at, "RIGHT", 1, 0)
  arrow.tex, arrow.text = at, atxt
  arrow:Hide()
  slot.arrow = arrow

  slot.hp = newHpBar(slot, 120, 14, s.tw, 11)
  slot.hp:SetPoint("TOP", slot, "TOP", 0, -134)

  -- Rule plates over the foot of the model, just above the HP bar: the combo shield ("Needs 4 combos" /
  -- "you have N", live during the drag and the resolve) and the absorb ("Absorbs Fire" in its colour).
  slot.shieldPlate = Battle._newPlate(slot, 2)
  slot.absorbPlate = Battle._newPlate(slot, 1)

  -- Intent: icon + text (two lines). Lethal intents turn red with a skull.
  local ii = slot:CreateTexture(nil, "OVERLAY")
  ii:SetSize(15, 15)
  ii:SetPoint("TOPLEFT", slot.hp, "BOTTOMLEFT", 0, -3)
  ii:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  slot.intentIcon = ii
  local it = text(slot, 11, "OUTLINE")
  it:SetPoint("TOPLEFT", ii, "TOPRIGHT", 3, 1)
  it:SetWidth(104)
  it:SetJustifyH("LEFT")
  it:SetJustifyV("TOP")
  it:SetHeight(27)
  it:SetTextColor(1, 0.9, 0.7)
  slot.intentText = it

  -- Status chips (shield / absorb / combo shield / enraged): two rows, then compact, then "+N".
  slot.chips = newChips(slot, 124, 2, "LEFT")
  slot.chips.frame:SetPoint("TOPLEFT", slot.hp, "BOTTOMLEFT", 0, -32)

  slot:SetScript("OnClick", function() Battle._onEnemyClick(i) end)
  slot:SetScript("OnEnter", function(self) Battle._enemyTooltip(self, i) end)
  slot:SetScript("OnLeave", tooltipHide)
  slot:Hide()
  return slot
end

-- A plate: coloured edge, dark fill, an icon and one or two centred lines. lines = 1 | 2.
function Battle._newPlate(slot, lines)
  local p = CreateFrame("Frame", nil, slot)
  p:SetFrameLevel(slot:GetFrameLevel() + 11)
  p:SetHeight(lines == 2 and 31 or 19)
  p.edge = solid(p, "BACKGROUND", 1, 1, 1, 1)
  p.edge:SetAllPoints()
  p.bg = solid(p, "BORDER", 0.05, 0.03, 0.02, 0.92)
  p.bg:SetPoint("TOPLEFT", 1, -1)
  p.bg:SetPoint("BOTTOMRIGHT", -1, 1)
  p.flash = solid(p, "ARTWORK", 1, 1, 1, 1, 1)
  p.flash:SetPoint("TOPLEFT", 1, -1)
  p.flash:SetPoint("BOTTOMRIGHT", -1, 1)
  p.flash:SetAlpha(0)
  local isz = lines == 2 and 20 or 15
  p.icon = p:CreateTexture(nil, "ARTWORK", nil, 2)
  p.icon:SetSize(isz, isz)
  p.icon:SetPoint("LEFT", 3, 0)
  p.line1 = text(p, lines == 2 and 12 or 11, "OUTLINE")
  p.line1:SetWordWrap(false)
  p.line1:SetJustifyH("CENTER")
  if lines == 2 then
    p.line1:SetPoint("LEFT", p.icon, "RIGHT", 1, 6)
    p.line1:SetPoint("RIGHT", p, "RIGHT", -3, 6)
    p.line2 = text(p, 11, "OUTLINE")
    p.line2:SetWordWrap(false)
    p.line2:SetJustifyH("CENTER")
    p.line2:SetPoint("LEFT", p.icon, "RIGHT", 1, -7)
    p.line2:SetPoint("RIGHT", p, "RIGHT", -3, -7)
  else
    p.line1:SetPoint("LEFT", p.icon, "RIGHT", 1, 0)
    p.line1:SetPoint("RIGHT", p, "RIGHT", -3, 0)
  end
  p:Hide()
  return p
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
    -- Portrait: 58 px with an attribute-coloured border; a 12 px footer below it (level, READY).
    local border = solid(c, "BORDER", 1, 1, 1, 1)
    border:SetSize(58, 58)
    border:SetPoint("TOP", 0, -2)
    c.border = border
    local icon = c:CreateTexture(nil, "ARTWORK")
    icon:SetSize(54, 54)
    icon:SetPoint("CENTER", border, "CENTER")
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    c.icon = icon
    local sub = c:CreateTexture(nil, "OVERLAY", nil, 1)
    sub:SetSize(14, 14)
    sub:SetPoint("BOTTOMRIGHT", border, "BOTTOMRIGHT", 2, -2)
    c.sub = sub
    local lv = text(c, 11, "OUTLINE")
    lv:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 3, 0)
    lv:SetTextColor(0.85, 0.82, 0.75)
    c.level = lv
    local lead = text(c, 11, "OUTLINE")
    lead:SetPoint("TOPLEFT", border, "TOPLEFT", 2, -2)
    lead:SetTextColor(1, 0.82, 0.2)
    c.lead = lead
    -- Active: cooldown number in a badge (top-right), or a READY pill in the footer.
    local cdbg = c:CreateTexture(nil, "OVERLAY", nil, 0)
    cdbg:SetTexture(ns.OrbArt.Media("badge"))
    cdbg:SetSize(22, 22)
    cdbg:SetPoint("TOPRIGHT", border, "TOPRIGHT", 3, 3)
    c.cdbg = cdbg
    local cd = text(c, 11, "OUTLINE", "OVERLAY")
    cd:SetPoint("CENTER", cdbg, "CENTER", 0, 0)
    c.cd = cd
    local pill = CreateFrame("Frame", nil, c)
    pill:SetSize(40, 12)
    pill:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -2, 0)
    local pbg = solid(pill, "BACKGROUND", 0.05, 0.35, 0.08, 0.95)
    pbg:SetAllPoints()
    local ready = text(pill, 11, "OUTLINE")
    ready:SetPoint("CENTER", 0, 0)
    ready:SetText("READY")
    ready:SetTextColor(0.6, 1, 0.55)
    pill:Hide()
    c.ready = pill
    local readyGlow = c:CreateTexture(nil, "OVERLAY", nil, 2)
    readyGlow:SetTexture(ns.OrbArt.Media("ring"))
    readyGlow:SetBlendMode("ADD")
    readyGlow:SetSize(82, 82)
    readyGlow:SetPoint("CENTER", border, "CENTER")
    readyGlow:SetVertexColor(0.45, 1, 0.35)
    readyGlow:Hide()
    c.readyGlow = readyGlow
    if readyGlow.CreateAnimationGroup then
      local ag = readyGlow:CreateAnimationGroup()
      local a = ag:CreateAnimation("Alpha")
      a:SetFromAlpha(0.5)
      a:SetToAlpha(1)
      a:SetDuration(0.6)
      ag:SetLooping("BOUNCE")
      c.readyAnim = ag
    end
    -- Bound overlay.
    local bound = solid(c, "OVERLAY", 0, 0, 0, 0.65, 3)
    bound:SetAllPoints(border)
    c.boundShade = bound
    local boundText = text(c, 12, "THICKOUTLINE")
    boundText:SetPoint("CENTER", border, "CENTER", 0, 0)
    boundText:SetTextColor(1, 0.6, 0.55)
    c.boundText = boundText
    -- Damage preview (the member's real total for this turn, revealed as combos pop).
    local prev = text(c, 16, "THICKOUTLINE")
    prev:SetPoint("CENTER", border, "CENTER", 0, 2)
    c.preview = prev

    c:SetScript("OnClick", function() Battle._onCardClick(slotIdx) end)
    c:SetScript("OnEnter", function(self) Battle._cardTooltip(self, slotIdx) end)
    c:SetScript("OnLeave", tooltipHide)
    c:Hide()
    s.cards[slotIdx] = c
  end
end

local function buildHp(s)
  local bar = newHpBar(s.inner, CW - 12, HP_H, s.tw, 12)
  bar:SetPoint("TOPLEFT", s.inner, "TOPLEFT", 6, -HP_Y)
  s.hp = bar
  -- Status chips on the HP bar: debuffs from the left edge, buffs from the right (label centred).
  local side = floor((CW - 12 - 96) / 2)
  s.debuffChips = newChips(bar, side, 1, "LEFT")
  s.debuffChips.frame:SetPoint("LEFT", bar, "LEFT", 2, 0)
  s.debuffChips.frame:SetFrameLevel(bar:GetFrameLevel() + 3)
  s.buffChips = newChips(bar, side, 1, "RIGHT")
  s.buffChips.frame:SetPoint("RIGHT", bar, "RIGHT", -2, 0)
  s.buffChips.frame:SetFrameLevel(bar:GetFrameLevel() + 3)
  local status = CreateFrame("Frame", nil, s.inner)
  status:SetAllPoints(bar)
  status:EnableMouse(true)
  status:SetScript("OnEnter", function(self)
    local run = ns.db and ns.db.run
    local lines = (ns.Describe and run) and ns.Describe.teamStatus(run) or {}
    for k, l in ipairs(lines) do
      if type(l) == "string" then lines[k] = l:gsub("^Hasted:", "Rushed:") end
    end
    if #lines == 0 then lines = { "No effects." } end
    tooltipShow(self, "Team HP " .. fmtInt(S.vm and S.vm.hp or 0) .. " / " .. fmtInt(S.vm and S.vm.maxHp or 0), lines)
  end)
  status:SetScript("OnLeave", tooltipHide)
end

-- Up to two supply buttons at the ends of the team HP bar (refreshSupplies shows them and insets the bar).
local function buildSupplies(s)
  s.supplyBtns = {}
  for idx = 1, 2 do
    local b = CreateFrame("Button", nil, s.inner)
    b:SetSize(SUP, SUP)
    if idx == 1 then
      b:SetPoint("TOPLEFT", s.inner, "TOPLEFT", 6, -(HP_Y - 2))
    else
      b:SetPoint("TOPRIGHT", s.inner, "TOPLEFT", CW - 6, -(HP_Y - 2))
    end
    b:RegisterForClicks("LeftButtonUp")
    b.edge = solid(b, "BACKGROUND", 0.85, 0.66, 0.28, 1)
    b.edge:SetAllPoints()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.shade = solid(b, "OVERLAY", 0, 0, 0, 0.5)
    b.shade:SetPoint("TOPLEFT", 1, -1)
    b.shade:SetPoint("BOTTOMRIGHT", -1, 1)
    b.shade:Hide()
    b.index = idx
    b:SetScript("OnClick", function() Battle._onSupplyClick(idx) end)
    b:SetScript("OnEnter", function(self) Battle._supplyTooltip(self, idx) end)
    b:SetScript("OnLeave", tooltipHide)
    b:Hide()
    s.supplyBtns[idx] = b
  end
end

local function buildBoard(s)
  local view = ns.BoardView.new(s.inner, { cols = 6, rows = 5, cell = 64 })
  view.frame:SetPoint("TOPLEFT", s.inner, "TOPLEFT", BOARD_X, -BOARD_Y)
  s.view = view
  -- The move timer is a thin bar between the team HP bar and the board: HP stays readable while
  -- you decide between healing and attacking.
  local timer = view:GetTimerFrame()
  timer:ClearAllPoints()
  timer:SetPoint("TOPLEFT", s.hp, "BOTTOMLEFT", 0, -2)
  timer:SetPoint("TOPRIGHT", s.hp, "BOTTOMRIGHT", 0, -2)
  timer:SetHeight(TIMER_H)
  timer:SetFrameLevel(s.hp:GetFrameLevel() + 10)
  view:SetTimerWidth(CW - 12)
  view:SetTimerCompact(true)
  -- A mouse-down on the board during a presentation skips it, so the same press starts the drag.
  -- The re-sync after that skip shows no one-time hint: the same press picks up an orb, which would
  -- hide it in the same frame and spend its flag unseen. It shows at the next idle instead.
  view.onBoardMouseDown = function()
    if S.busy then
      S.pressSkip = true
      local ok, err = pcall(Battle._skip)
      S.pressSkip = false
      if not ok then error(err, 0) end
    end
  end

  view.onPickup = function(cell, t) Battle._onPickup(t) end
  view.onSwap = function() Battle._onSwap() end
  view.onMoveFinished = function(path) Battle._onMoveFinished(path) end
  view.onDragCancelled = function() Battle._onDragEnd(true) end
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
  -- Low in the stage (over the intent row, which doesn't matter while a turn plays out), so the
  -- hit numbers over the enemies stay clear.
  b:SetPoint("CENTER", s.inner, "TOPLEFT", CW / 2, -(STAGE_Y + 172))
  local bbg = b:CreateTexture(nil, "BACKGROUND")
  bbg:SetTexture(ns.OrbArt.Media("glow"))
  bbg:SetVertexColor(0, 0, 0, 0.92)
  bbg:SetPoint("CENTER", 0, -4)
  bbg:SetSize(CW * 1.2, 96)
  local bt = text(b, 26, "THICKOUTLINE")
  bt:SetPoint("CENTER", 0, 4)
  local bs = text(b, 13, "OUTLINE")
  bs:SetPoint("TOP", bt, "BOTTOM", 0, -2)
  bs:SetTextColor(1, 0.95, 0.8)
  b.text, b.sub = bt, bs
  b:Hide()
  s.banner = b
  -- Tutorial / one-time hint panel. It never sits over the orbs while you plan a move: showHint puts it in
  -- the stage (free space under the intents, else over the models), hidden as soon as an orb is picked
  -- up. Not mouse-enabled, so the board under it still takes the press.
  local hint = CreateFrame("Frame", nil, fx)
  hint:SetSize(CW - 24, 36)
  hint:SetPoint("BOTTOM", s.inner, "TOPLEFT", CW / 2, -(STAGE_Y + STAGE_H - 3))
  local hbg = solid(hint, "BACKGROUND", 0.05, 0.04, 0.02, 0.88)
  hbg:SetAllPoints()
  local hedge = solid(hint, "BORDER", 0.8, 0.62, 0.25, 1)
  hedge:SetPoint("TOPLEFT", -1, 1)
  hedge:SetPoint("BOTTOMRIGHT", 1, -1)
  hbg:SetDrawLayer("BORDER", 1)
  -- A fixed width and only a top anchor: the wrapped height is measured, never clipped by the panel.
  local ht = text(hint, 12, "OUTLINE")
  ht:SetPoint("TOP", 0, -6)
  ht:SetWidth(CW - 24 - 16)
  ht:SetJustifyH("CENTER")
  ht:SetJustifyV("TOP")
  ht:SetTextColor(1, 0.95, 0.75)
  hint.text = ht
  hint:Hide()
  s.hint = hint
  -- Click-to-skip catcher over everything above the board, shown only while a presentation plays.
  -- The board itself handles its own mouse-down (skip + start the drag in one press).
  local skip = CreateFrame("Button", nil, s.inner)
  skip:SetPoint("TOPLEFT", s.inner, "TOPLEFT", 0, 0)
  skip:SetPoint("BOTTOMRIGHT", s.inner, "TOPRIGHT", 0, -(BOARD_Y - 1))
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
  buildSupplies(s)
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
  f.text:SetFont(FONT, max(MIN_FONT, style.size or 20), "THICKOUTLINE")
  f.text:SetText(str)
  f.text:SetTextColor(style.r or 1, style.g or 1, style.b or 1)
  if style.tag then
    -- tagSide = "left": "WEAK! 540" on one line (hit numbers stack by line); default: tag above.
    f.tag:ClearAllPoints()
    if style.tagSide == "left" then
      f.tag:SetPoint("RIGHT", f.text, "LEFT", -3, 0)
    else
      f.tag:SetPoint("BOTTOM", f.text, "TOP", 0, -2)
    end
    f.tag:SetFont(FONT, max(MIN_FONT, style.tagSize or 12), "THICKOUTLINE")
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
  end, style.delay, true)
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
  end, function() fxTextureRelease(t) end, delay, true)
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

-- where = "board": over the board's top rows (the board is idle while a turn's attacks play), so the
-- stage's intents, plates and chips stay readable. Default: low in the stage.
local function banner(str, sub, r, g, b, dur, where)
  local bn = S.banner
  bn:ClearAllPoints()
  if where == "board" then
    bn:SetPoint("CENTER", S.inner, "TOPLEFT", CW / 2, -(BOARD_Y + 72))
  else
    bn:SetPoint("CENTER", S.inner, "TOPLEFT", CW / 2, -(STAGE_Y + 172))
  end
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
  end, function() bn:Hide() end, nil, true)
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
  end, nil, nil, true)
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
  return slot.cx, STAGE_Y + 18 + 57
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
  S.turnText:SetText(vm and ("Turn " .. fmtInt((vm.turn or 0) + 1)) or "")
  local name = d and d.name or ""
  local mod = vm and vm.heroic
  if mod then
    -- "The Deadmines  Heroic: Fog of the Foundry". When the three texts would touch, the dungeon's name
    -- goes first (the stage shows where you are), then the modifier's (the tooltip still has it).
    local side = max(S.floorText.GetStringWidth and S.floorText:GetStringWidth() or 70,
      S.turnText.GetStringWidth and S.turnText:GetStringWidth() or 60)
    local room = CW - 2 * (side + 8 + 10)
    local function fits(str)
      S.zoneText:SetText(str)
      return (S.zoneText.GetStringWidth and S.zoneText:GetStringWidth() or 0) <= room
    end
    local tag = heroicPaint("Heroic: " .. mod.name)
    if not fits(name .. "  " .. tag) and not fits(tag) then S.zoneText:SetText(heroicPaint("Heroic")) end
  else
    S.zoneText:SetText(name)
  end
  S.modTip:SetShown(mod ~= nil)
  local tint = ZONE_TINT[d and d.art and d.art.background or ""] or ZONE_TINT[vm and vm.dungeon or ""] or { 0.7, 0.7, 0.7 }
  S.stageBg:SetVertexColor(tint[1], tint[2], tint[3])
end

-- Status chip entries for an enemy (its own buffs: green border).
local function statusEntries(e)
  local out = {}
  local st = e.status or {}
  if st.shield then
    out[#out + 1] = { ACTION_ICON.shield, "Guard " .. fmtInt(st.shield.turns), fmtInt(st.shield.turns),
      color = { 0.7, 0.85, 1 } }
  end
  -- Absorb and the combo shield are rules the player must act on: they get plates on the model
  -- (paintPlates), not chips.
  if st.enraged then
    out[#out + 1] = { ACTION_ICON.enraged, "Enraged", "!", color = { 1, 0.45, 0.35 } }
  end
  return out
end

-- The combo shield plate: "Needs 4 combos" / "you have N". N is S.comboLive: the combos on the board
-- while you drag (first step, no cascades), then the running count as combos pop, then the turn's
-- total; nil when idle (shown as 0). Green once N reaches the need.
local function paintShieldPlate(slot, e)
  local p = slot.shieldPlate
  local cs = (not e.dead) and e.status and e.status.comboShield
  if not cs then p:Hide() return false end
  local need = cs.combos or 0
  local have = S.comboLive
  p.icon:SetTexture(ACTION_ICON.comboShield)
  p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  p.line1:SetText("Needs " .. fmtInt(need) .. " combos")
  p.line2:SetText("you have " .. fmtInt(have or 0))
  if have and have >= need then
    p.edge:SetColorTexture(0.3, 0.9, 0.3, 1)
    p.line1:SetTextColor(0.65, 1, 0.6)
    p.line2:SetTextColor(0.5, 1, 0.45)
  elseif have and have > 0 then
    p.edge:SetColorTexture(1, 0.55, 0.15, 1)
    p.line1:SetTextColor(1, 0.85, 0.4)
    p.line2:SetTextColor(1, 0.92, 0.75)
  else
    p.edge:SetColorTexture(0.85, 0.4, 0.12, 1)
    p.line1:SetTextColor(1, 0.82, 0.3)
    p.line2:SetTextColor(0.78, 0.74, 0.68)
  end
  p.met = have and have >= need or false
  p:Show()
  return true
end

-- The absorb plate: "Absorbs Fire" with the attribute's icon, edge and text colour.
local function paintAbsorbPlate(slot, e, above)
  local p = slot.absorbPlate
  local ab = (not e.dead) and e.status and e.status.absorb
  if not ab then p:Hide() return end
  ns.OrbArt.Apply(p.icon, ab.attr)
  local r, g, b = orbColor(ab.attr)
  local info = ns.Orbs and ns.Orbs.info and ns.Orbs.info[ab.attr]
  p.line1:SetText("Absorbs " .. (info and info.name or tostring(ab.attr)))
  p.line1:SetTextColor(0.55 + 0.45 * r, 0.55 + 0.45 * g, 0.55 + 0.45 * b)
  p.edge:SetColorTexture(r, g, b, 1)
  p:ClearAllPoints()
  p:SetPoint("BOTTOM", above, "TOP", 0, 2)
  p:Show()
end

local function paintPlates(i)
  local slot = S.slots[i]
  local e = S.vm and S.vm.enemies[i]
  if not slot then return end
  if not e then
    slot.shieldPlate:Hide()
    slot.absorbPlate:Hide()
    return
  end
  local shielded = paintShieldPlate(slot, e)
  paintAbsorbPlate(slot, e, shielded and slot.shieldPlate or slot.hp)
end

-- Repaints the combo shield plates only (called on every swap while dragging and on every combo pop).
local function paintComboCount()
  local vm = S.vm
  if not vm then return end
  for i = 1, #vm.enemies do
    local e = vm.enemies[i]
    if e and not e.dead and e.status and e.status.comboShield then paintShieldPlate(S.slots[i], e) end
  end
end

local function anyComboShield()
  local vm = S.vm
  if not vm then return false end
  for _, e in ipairs(vm.enemies) do
    if not e.dead and e.status and e.status.comboShield then return true end
  end
  return false
end

-- Combos on the board the view shows now (first step only, as the core would find them).
local function liveCombos()
  local Board = ns.Board
  local view = S.view
  if not (Board and Board.findCombos and view) then return 0 end
  local ok, list = pcall(Board.findCombos, { cols = view.cols or 6, rows = view.rows or 5, cells = view:GetCells() })
  return ok and type(list) == "table" and #list or 0
end

-- Damage the intent would deal to the team (all hits). Uses the core's mitigated figure when it
-- provides one (intent.expected, or ns.Combat.intentDamage), else the intent's own numbers.
local function intentDamage(it, run)
  if not it or it.action ~= "attack" then return 0 end
  if type(it.expected) == "number" then return it.expected end
  local Combat = ns.Combat
  if Combat and Combat.intentDamage and run then
    local ok, v = pcall(Combat.intentDamage, run, it)
    if ok and type(v) == "number" then return v end
  end
  return (it.amount or 0) * (it.hits or 1)
end

-- Intent icon and text; red with a skull when it would defeat the team at its current HP.
local function refreshIntent(i)
  local slot = S.slots[i]
  local e = S.vm and S.vm.enemies[i]
  if not slot or not e then return end
  local it = e.intent
  if it and not e.dead then
    local txt = ns.Describe and ns.Describe.intent(it, ns.db and ns.db.run) or (it.text or "")
    local lethal = it.action == "attack" and intentDamage(it, ns.db and ns.db.run) >= (S.vm.hp or 0)
    if lethal then
      slot.intentIcon:SetTexture(SKULL)
      slot.intentText:SetTextColor(1, 0.3, 0.25)
    else
      slot.intentIcon:SetTexture(it.icon or ACTION_ICON[it.action] or ACTION_ICON.wait)
      slot.intentText:SetTextColor(1, 0.9, 0.7)
    end
    slot.lethal = lethal
    slot.intentIcon:Show()
    slot.intentText:SetText(txt)
    slot.intentText:Show()
  else
    slot.lethal = false
    slot.intentIcon:Hide()
    slot.intentText:Hide()
  end
end

local function refreshEnemy(i)
  local slot = S.slots[i]
  local e = S.vm and S.vm.enemies[i]
  if not slot then return end
  if not e then slot:Hide() return end
  slot:Show()
  slot.name:SetText(e.name or (enemyDef(e.key) and enemyDef(e.key).name) or e.key)
  if e.boss then slot.name:SetTextColor(1, 0.55, 0.3) else slot.name:SetTextColor(1, 1, 1) end
  -- BOSS, or ELITE for a floor's named elite (Revision 3: e.elite).
  local tag = (e.boss and "BOSS") or (e.elite and "ELITE") or nil
  if tag then
    slot.bossTag.label:SetText(tag)
    slot.bossTag:SetWidth(tag == "ELITE" and 44 or 38)
    if e.boss then slot.bossTag.bg:SetColorTexture(0.45, 0.05, 0.03, 0.92)
    else slot.bossTag.bg:SetColorTexture(0.4, 0.25, 0.04, 0.92) end
  end
  slot.bossTag:SetShown(tag ~= nil and not e.dead)
  ns.OrbArt.Apply(slot.attr, e.attr)
  slot.hp:Set(e.hp, e.maxHp, false)
  slot.hp.label:SetShown(not e.dead)
  slot.badge.text:SetText(fmtInt(e.cd or 0))
  if (e.cd or 0) <= 1 then slot.badge.text:SetTextColor(1, 0.3, 0.2) else slot.badge.text:SetTextColor(1, 0.92, 0.7) end
  slot.badge:SetShown(not e.dead)
  refreshIntent(i)
  slot.chips:Set(e.dead and {} or statusEntries(e))
  paintPlates(i)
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

-- Lethal warnings depend on the team's HP too (intent only: HP bar animations keep playing).
local function refreshIntents()
  local vm = S.vm
  if not vm then return end
  for i = 1, #vm.enemies do refreshIntent(i) end
end

local function layoutEnemies(animateIn)
  local vm = S.vm
  local n = vm and #vm.enemies or 0
  local xs, w = slotLayout(n)
  for i = 1, 3 do
    local slot = S.slots[i]
    if slot.fadeTween then slot.fadeTween.dead = true; slot.fadeTween = nil end
    if slot.inTween then slot.inTween.dead = true; slot.inTween = nil end
    if i <= n then
      slot:SetWidth(w)
      slot.cx = xs[i]
      slot:ClearAllPoints()
      slot:SetPoint("TOP", S.stage, "TOPLEFT", xs[i], 0)
      slot.model.frame:SetWidth(w)
      slot.intentText:SetWidth(w - 22)
      slot.chips:SetWidth(floor((w + 120) / 2) - 3) -- from the HP bar's left edge to the slot's right
      slot.shieldPlate:SetWidth(min(w - 6, 132))
      slot.shieldPlate:ClearAllPoints()
      slot.shieldPlate:SetPoint("BOTTOM", slot.hp, "TOP", 0, 2)
      slot.absorbPlate:SetWidth(min(w - 6, 132))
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
        slot.inTween = S.tw:Add(0.3 * k, function(p)
          slot:SetAlpha(target * p)
          slot:SetPoint("TOP", S.stage, "TOPLEFT", xs[i] + (1 - outQuad(p)) * 60, 0)
        end, nil, (i - 1) * 0.06 * k, true)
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
  c.lead:SetText(slotIdx == 1 and "Lead" or (m.helper and "Help" or ""))
  local bound = (m.bound or 0) > 0
  c.boundShade:SetShown(bound)
  c.boundText:SetShown(bound)
  c.boundText:SetText(bound and ("Bound\n" .. fmtInt(m.bound)) or "")
  local hasActive = m.active and ns.Actives and ns.Actives[m.active]
  local ready = hasActive and (m.cd or 0) <= 0 and not bound
  c.cd:SetText(hasActive and (ready and "" or fmtInt(m.cd or 0)) or "")
  c.cdbg:SetShown(hasActive and not ready)
  c.cd:SetShown(hasActive and not ready)
  c.ready:SetShown(ready and true or false)
  c.readyGlow:SetShown(ready and true or false)
  if c.readyAnim then
    if ready then c.readyAnim:Play() else c.readyAnim:Stop() end
  end
  c.isReady = ready and true or false
  c.icon:SetDesaturated(bound)
end

-- Team status chips: debuffs (red border) on the left of the HP bar, buffs (green) on the right.
local function teamStatusEntries(vm)
  local bad, good = {}, {}
  local st = vm.status or {}
  local icons = ns.AssetIds and ns.AssetIds.icons or {}
  if st.poison then
    bad[#bad + 1] = { icons.poison or ACTION_ICON.poison, "Poison " .. fmtInt(st.poison.turns), fmtInt(st.poison.turns), debuff = true }
  end
  if st.haste then
    bad[#bad + 1] = { icons.lightningBolt or ACTION_ICON.haste, "Rushed " .. fmtInt(st.haste.turns), fmtInt(st.haste.turns), debuff = true }
  end
  if st.shield then
    good[#good + 1] = { icons.powerWordShield or ACTION_ICON.shield, "Shield " .. fmtInt(st.shield.turns), fmtInt(st.shield.turns) }
  end
  if st.moveBonus then
    good[#good + 1] = { icons.totem or ACTION_ICON.wait, "Focus " .. fmtInt(st.moveBonus.turns), fmtInt(st.moveBonus.turns) }
  end
  for _, b in ipairs(st.buffs or {}) do
    good[#good + 1] = { icons.battleShout or ACTION_ICON.enraged, "ATK up " .. fmtInt(b.turns), fmtInt(b.turns) }
  end
  return bad, good
end

local function refreshTeamHp(animate)
  local vm = S.vm
  if not vm then return end
  S.hp:Set(vm.hp or 0, vm.maxHp or 1, animate)
  local bad, good = teamStatusEntries(vm)
  S.debuffChips:Set(bad)
  S.buffChips:Set(good)
end

-- The supply buttons from vm.supplies (nil when the core has no supplies): the HP bar is inset while
-- the run carries any, so the buttons never crowd the team strip or the bar's label.
local function refreshSupplies()
  local s = S
  local list = s.vm and s.vm.supplies
  local n = list and min(2, #list) or 0
  local barW = CW - 12
  if n > 0 then barW = CW - 12 - 2 * (SUP + 4) end
  s.hp:SetBarWidth(barW)
  s.hp:ClearAllPoints()
  s.hp:SetPoint("TOPLEFT", s.inner, "TOPLEFT", floor((CW - barW) / 2), -HP_Y)
  local side = floor((barW - 96) / 2)
  s.debuffChips:SetWidth(side)
  s.buffChips:SetWidth(side)
  s.view:SetTimerWidth(barW)
  for idx = 1, 2 do
    local b = s.supplyBtns[idx]
    local entry = list and list[idx]
    if entry then
      local def = ns.Supplies and ns.Supplies[entry.key]
      local usable = def and not entry.used
      b.icon:SetTexture(def and def.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
      b.icon:SetDesaturated(not usable)
      b.shade:SetShown(not usable)
      if usable then b.edge:SetColorTexture(0.85, 0.66, 0.28, 1) else b.edge:SetColorTexture(0.35, 0.33, 0.3, 1) end
      b.usable = usable and true or false
      b:Show()
    else
      b.usable = false
      b:Hide()
    end
  end
end

local function refreshAll(animateEnemies)
  refreshHeader()
  layoutEnemies(animateEnemies)
  for k = 1, 5 do refreshCard(k) end
  refreshSupplies()
  refreshTeamHp(false)
end

-- Builds the view-model from db.run (plain copies; presentation advances it from events).
local function vmFromRun(run)
  return {
    dungeon = run.dungeon, floor = run.floor, floors = run.floors, turn = run.turn,
    hp = run.hp, maxHp = run.maxHp, rcv = run.rcv,
    team = deepCopy(run.team or {}), enemies = deepCopy(run.enemies or {}),
    status = deepCopy(run.status or {}), target = run.target,
    -- Revision 4: the modifier of a Heroic run ({ key, name, text }), nil for a normal run.
    heroic = run.heroic == true and runModifier() or nil,
    -- Supplies only when this core can use them (Revision 3), else no buttons at all.
    supplies = (ns.Supplies and ns.Game and ns.Game.useSupply and type(run.supplies) == "table")
      and deepCopy(run.supplies) or nil,
  }
end

------------------------------------------------------------------------ tutorial and hints

-- The floor-1 tutorial (guide path + scripted hints). Returns true when a tutorial hint is showing.
-- While a hint about the countdown shows, the enemies' countdown badges glow (static: no idle OnUpdate).
function Battle._hintFocus(str)
  local on = type(str) == "string" and str:lower():find("countdown", 1, true) ~= nil
  for i = 1, 3 do
    local slot = S.slots[i]
    local e = S.vm and S.vm.enemies[i]
    if slot then slot.badge.glow:SetAlpha((on and e and not e.dead) and 0.75 or 0) end
  end
end

-- Where the hint panel goes, as an inner y (top edge) for a panel h tall. Never over the board while
-- input is allowed, and never over enemy names, HP bars, intents, status chips or plates, or the
-- countdown badges. First choice: the free strip at the foot of the stage, under the lowest intent or
-- chip row. Else the band over the models, above the highest plate and below the badges. The plate and
-- chip heights mirror buildEnemySlot (HP bar at slot y 134, intent text at 150, chips at 180).
local function hintTop(h)
  local used, plateTop = 0, 132
  for i = 1, 3 do
    local slot = S.slots[i]
    if slot and slot:IsShown() then
      if slot.intentText:IsShown() then
        local th = slot.intentText.GetStringHeight and slot.intentText:GetStringHeight() or 0
        if not th or th <= 0 then th = 27 end
        used = max(used, 150 + min(27, th))
      end
      local rows = slot.chips and slot.chips.rows or 0
      if rows > 0 then used = max(used, 180 + rows * CHIP_H + (rows - 1) * 2) end
      local top = 132
      if slot.shieldPlate:IsShown() then top = top - 33 end
      if slot.absorbPlate:IsShown() then top = top - 21 end
      plateTop = min(plateTop, top)
    end
  end
  local footBottom = STAGE_Y + STAGE_H - 3
  if footBottom - (STAGE_Y + used + 3) >= h then return footBottom - h end
  local bandTop = STAGE_Y + 58
  if (STAGE_Y + plateTop - 2) - bandTop >= h then return bandTop end
  -- Tight stage (plates and chips together): over the top of the models, still clear of every label.
  return STAGE_Y + 38
end

-- Shows the hint panel in the stage (see hintTop), sized to its text. The tutorial's guide path is on the
-- board, so the panel and the path never overlap.
local function showHint(str)
  local s = S
  local hint = s.hint
  hint.text:SetText(str)
  local h = hint.text.GetStringHeight and hint.text:GetStringHeight() or 0
  if not h or h <= 0 then h = 28 end
  local ph = max(30, min(64, floor(h + 12)))
  hint:SetHeight(ph)
  hint:ClearAllPoints()
  hint:SetPoint("TOP", s.inner, "TOPLEFT", CW / 2, -hintTop(ph))
  hint:Show()
  Battle._hintFocus(str)
end

-- The first-run tutorial (guide path on move 1, then one hint before each scripted move:
-- run.tutorial.step indexes Dungeons[d].tutorial.hints). The core ends it after the last hint, and
-- it shows on whatever floor the run is on, so hints 2 and 3 are never skipped by a quick floor clear.
local function refreshTutorial()
  local s = S
  local run = ns.db and ns.db.run
  local tut = run and run.tutorial
  local d = run and ns.Dungeons and ns.Dungeons[run.dungeon]
  local def = d and d.tutorial
  s.hintKey = nil
  if type(tut) ~= "table" or type(def) ~= "table" then
    s.view:HideGuide()
    s.hint:Hide()
    Battle._hintFocus(nil)
    return false
  end
  local step = tut.step or 1
  local hintText = def.hints and def.hints[step]
  local path = (step == 1 and run.floor == 1) and (tut.path or def.path) or nil
  if path then s.view:ShowGuide(path) else s.view:HideGuide() end
  if hintText then
    showHint(hintText)
    return true
  end
  s.hint:Hide()
  Battle._hintFocus(nil)
  return false
end

-- One-time contextual hints, the first time each element shows up in a battle. Flags live in
-- db.profile.tutorial (cosmetic: the UI writes them directly). Order = priority.
local HINTS = {
  { key = "active", text = "A creature's skill is READY (glowing card). Click the card to use it; it doesn't use up your move.",
    when = function(vm)
      for _, m in ipairs(vm.team) do
        if m.active and ns.Actives and ns.Actives[m.active] and (m.cd or 0) <= 0 and (m.bound or 0) <= 0 then return true end
      end
    end },
  { key = "bind", text = "A Bound creature can't attack or use its skill until the count on its card runs out.",
    when = function(vm)
      for _, m in ipairs(vm.team) do if (m.bound or 0) > 0 then return true end end
    end },
  { key = "comboShield", text = "A combo shield blocks every hit unless you make at least that many combos this turn.",
    when = function(vm)
      for _, e in ipairs(vm.enemies) do if not e.dead and e.status and e.status.comboShield then return true end end
    end },
  { key = "absorb", text = "This enemy absorbs one colour: hits of that colour heal it. Attack with the others.",
    when = function(vm)
      for _, e in ipairs(vm.enemies) do if not e.dead and e.status and e.status.absorb then return true end end
    end },
  { key = "blight", text = "Blight orbs (grey skulls) do nothing when matched. Clear them out of the way, or let a skill turn them into something useful.",
    when = function(_, board)
      for _, t in pairs(board and board.cells or {}) do if t == "blight" then return true end end
    end },
  { key = "target", text = "Several enemies: click one to focus every attack on it. Click it again to clear the focus.",
    when = function(vm)
      local n = 0
      for _, e in ipairs(vm.enemies) do if not e.dead then n = n + 1 end end
      return n >= 2
    end },
}

local function showContextHint()
  local s = S
  local db = ns.db
  local p = db and db.profile
  local run = db and db.run
  if not (p and run and s.vm) or type(p.tutorial) ~= "table" then return end
  -- A Heroic modifier met for the first time comes before everything else (Revision 4). The flag is
  -- profile.tutorial["heroic_" .. modifier key]; UI.Data.heroicHint sets it and gives the text once.
  local D = ns.UI and ns.UI.Data
  local heroicHint = run.heroic == true and D and D.heroicHint and D.heroicHint() or nil
  if heroicHint then
    showHint(heroicHint)
    s.hintKey = "heroic"
    return
  end
  for _, h in ipairs(HINTS) do
    if not p.tutorial[h.key] and h.when(s.vm, run.board) then
      p.tutorial[h.key] = true
      showHint(h.text)
      s.hintKey = h.key
      return
    end
  end
end

local function hideHint()
  S.hint:Hide()
  S.hintKey = nil
  Battle._hintFocus(nil)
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
  if not run then
    s.vm = nil
    s.emptyText:Show()
    s.header:Hide()
    for i = 1, 3 do s.slots[i]:Hide() end
    for k = 1, 5 do s.cards[k]:Hide() end
    s.hp:Hide()
    for idx = 1, 2 do s.supplyBtns[idx]:Hide() end
    s.view.frame:Hide()
    s.hint:Hide()
    return
  end
  s.emptyText:Hide()
  s.header:Show()
  s.hp:Show()
  s.view.frame:Show()
  s.vm = vmFromRun(run)
  s.comboLive = nil
  refreshAll(animateEnemies)
  if not s.view:IsDragging() then s.view:SetBoard(run.board) end
  local mt = ns.Game and ns.Game.moveTime and ns.Game.moveTime(db) or 5
  s.view:SetMoveTime(mt)
  if not refreshTutorial() and not s.pressSkip then showContextHint() end
  setBusy(false)
end

------------------------------------------------------------------------ presentation

local Present = {}

local ATTACK_STAGGER = 0.06                         -- between team attacks (projectiles overlap)
local function flightTime(k) return 0.2 * k end     -- projectile flight
local function afterAttacks(k) return 0.2 * k + 0.08 * k end  -- last flight + a beat to read the numbers

-- The per-turn plan, built from the event log before it plays. Every number comes from the core:
--   inc[combo][slot] = the slot's share of its attack total revealed when that combo pops
--                      (attack raw split over its colour's combos by the core's orb factor)
--   total[slot]      = the slot's attack total this turn (sum of its attack events' raw)
--   comboMult        = the turn's combo multiplier (card numbers show total / comboMult until the
--                      combo banner, then jump to the total)
--   healInc[combo]   = the heal event's amount split the same way over heal combos
--   defeat[target]   = the enemyDefeated event caused by that hit (it plays when the hit lands)
--   leaderCond       = on a turn where a board-conditional leader/helper skill fired, the largest
--                      leader multiplier of the attacks it boosted (attack.breakdown.leader, which
--                      includes the always-on part, so it matches the skill's own text), else 1
local function buildPlan(events)
  local plan = { inc = {}, total = {}, comboMult = 1, healInc = {}, defeat = {}, attached = {}, leaderCond = 1 }
  local combos = {}
  local Combat = ns.Combat
  local function factor(c)
    local n = c.count or (c.cells and #c.cells) or 3
    if Combat and Combat.orbFactor then return Combat.orbFactor(n) end
    return 1
  end
  local function spread(attr, amount, into, key)
    local wsum = 0
    for _, c in ipairs(combos) do if c.type == attr then wsum = wsum + factor(c) end end
    if wsum <= 0 or not amount or amount <= 0 then return end
    for _, c in ipairs(combos) do
      if c.type == attr then
        if key then
          local row = into[c] or {}
          into[c] = row
          row[key] = (row[key] or 0) + amount * factor(c) / wsum
        else
          into[c] = (into[c] or 0) + amount * factor(c) / wsum
        end
      end
    end
  end
  local lastHit = {}
  local function noteTargets(targets)
    for _, t in ipairs(targets or {}) do
      if t.killed and t.enemy then lastHit[t.enemy] = t end
    end
  end
  for _, ev in ipairs(events) do
    local ty = ev.type
    if ty == "board" then
      for _, step in ipairs(ev.steps or {}) do
        for _, c in ipairs(step.combos or {}) do combos[#combos + 1] = c end
      end
    elseif ty == "comboTotal" then
      plan.comboMult = ev.mult or 1
    elseif ty == "attack" and ev.slot then
      plan.total[ev.slot] = (plan.total[ev.slot] or 0) + (ev.raw or 0)
      spread(ev.attr, ev.raw, plan.inc, ev.slot)
      noteTargets(ev.targets)
      local bd = ev.breakdown
      local lm = type(bd) == "table" and (bd.leader or bd.cond)
      if ev.leaderFired and type(lm) == "number" and lm > plan.leaderCond then
        plan.leaderCond = lm
      end
    elseif ty == "heal" then
      spread("heal", ev.amount, plan.healInc)
    elseif ty == "active" then
      for _, eff in ipairs(ev.effects or {}) do noteTargets(eff.targets) end
    elseif ty == "enemyDefeated" then
      local t = lastHit[ev.enemy]
      if t then
        plan.defeat[t] = ev
        plan.attached[ev] = true
        lastHit[ev.enemy] = nil
      end
    end
  end
  if plan.comboMult <= 0 then plan.comboMult = 1 end
  return plan
end

-- Card preview for one combo popping: each member's number grows by its share of the real total.
local function onCombo(combo, n)
  local vm, plan = S.vm, S.plan
  if not vm or not plan then return end
  if type(n) == "number" and S.comboLive then
    S.comboLive = max(S.comboLive, n)
    paintComboCount()
  end
  local k = animK()
  local row = plan.inc[combo]
  if row then
    local r, g, b = orbGlow(combo.type)
    for slotIdx, v in pairs(row) do
      S.previews[slotIdx] = (S.previews[slotIdx] or 0) + v
      local c = S.cards[slotIdx]
      if c then
        c.preview:SetText(fmtInt(S.previews[slotIdx] / plan.comboMult))
        c.preview:SetTextColor(r, g, b)
        c.preview:Show()
        c.glow:SetVertexColor(r, g, b)
        if c.glowTween then c.glowTween.dead = true end
        c.glowTween = S.tw:Add(0.5 * k, function(p) c.glow:SetAlpha(1 - p * 0.55) end, nil, nil, true)
        S.tw:Add(0.12, function(p)
          c:SetPoint("TOPLEFT", S.inner, "TOPLEFT", c.baseX, c.baseY + 4 * sin(p * pi))
        end, nil, nil, true)
      end
    end
  end
  local h = plan.healInc[combo]
  if h then
    S.healPreview = (S.healPreview or 0) + h
    local x, y = hpCenter()
    floatText("+" .. fmtInt(S.healPreview / plan.comboMult), x + 120, y - 6,
      { size = 13, r = 1, g = 0.6, b = 0.8, rise = 8, hold = 0.25 })
  end
end

local function clearPreviews()
  S.previews = {}
  S.healPreview = 0
  for _, c in ipairs(S.cards) do
    c.preview:Hide()
    c.preview:SetScale(1)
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

-- "x1.75 combo · Leader x2": the combo multiplier, plus the board-conditional leader/helper
-- multiplier when one fired this turn. Read from the comboTotal event when it carries a breakdown
-- (ev.breakdown = { leader = x | {mult, fired}, helper = ... } or ev.leaderFired / ev.leaderMult),
-- else from the attack events (plan.leaderCond).
local function multPart(label, v)
  if type(v) == "table" then
    if v.fired == false then return nil end
    v = v.mult or v.atk or v.value
  end
  if v == true then return label .. " active" end
  if type(v) == "number" and v ~= 1 then return label .. " " .. fmtMult(v) end
  return nil
end

local function comboSubline(ev, plan)
  local parts = { fmtMult(ev.mult or 1) .. " combo" }
  local bd = ev.breakdown
  if type(bd) == "table" then
    parts[#parts + 1] = multPart("Leader", bd.leader)
    parts[#parts + 1] = multPart("Helper", bd.helper)
  elseif ev.leaderFired or ev.helperFired then
    if ev.leaderFired then parts[#parts + 1] = multPart("Leader", ev.leaderMult or true) end
    if ev.helperFired then parts[#parts + 1] = multPart("Helper", ev.helperMult or true) end
  elseif plan and (plan.leaderCond or 1) > 1 then
    parts[#parts + 1] = multPart("Leader", plan.leaderCond)
  end
  return table.concat(parts, "  ·  ")
end

function Present.comboTotal(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    -- The turn's real total (cascades included) lands on the combo shield plates even when skipped.
    S.comboLive = ev.combos or 0
    paintComboCount()
    if instant or (ev.combos or 0) <= 0 then return end
    banner(fmtInt(ev.combos) .. (ev.combos == 1 and " Combo" or " Combos"), comboSubline(ev, S.plan), 1, 0.85, 0.3, 0.3 + 0.6 * k, "board")
    for slotIdx, total in pairs(S.plan and S.plan.total or {}) do
      local c = S.cards[slotIdx]
      if c and total > 0 then
        c.preview:SetText(fmtInt(total))
        c.preview:Show()
        S.tw:Add(0.18, function(p) c.preview:SetScale(1 + 0.35 * sin(p * pi)) end, nil, nil, true)
      end
    end
  end, (ev.combos or 0) > 0 and 0.1 * k or 0)
end

-- Text and style for a hit number. Overkill ("540 (+120)") needs the core's per-target overkill
-- (t.overkill, or t.raw = the hit before the HP clamp); without it only the applied damage shows.
local function hitText(t, attr)
  local r, g, b = orbGlow(attr)
  if t.absorbed then
    -- Tag above the number (not beside it): it stays inside the enemy's own column.
    return "+" .. fmtInt(t.amount), { size = 20, r = 0.4, g = 1, b = 0.4, tag = "ABSORBED", tagSize = 14,
      tagColor = { 0.55, 1, 0.45 }, tagSide = "top" }
  end
  local str = fmtInt(t.amount)
  local over = t.overkill
  if over == nil and type(t.raw) == "number" and t.killed then over = t.raw - (t.amount or 0) end
  if type(over) == "number" and over >= 1 then str = str .. " (+" .. fmtInt(over) .. ")" end
  if t.mult == "strong" then
    return str, { size = 24, r = 1, g = 0.85, b = 0.25, tag = "WEAK!", tagColor = { 1, 0.5, 0.2 } }
  elseif t.mult == "weak" then
    return str, { size = 16, r = 0.75, g = 0.75, b = 0.8, tag = "RESIST", tagColor = { 0.6, 0.6, 0.7 } }
  end
  return str, { size = 20, r = r, g = g, b = b }
end

-- An enemy's death: model, sounds, fade and the recruit note. Cosmetic past the vm update.
function Battle._showDefeat(ev)
  local k = animK()
  local slot = S.slots[ev.enemy]
  local e = S.vm and S.vm.enemies[ev.enemy]
  if not slot or not e then return end
  e.dead, e.hp, e.intent = true, 0, nil
  local d = enemyDef(e.key)
  creatureSound(d and d.asset, "Death")
  slot.model:SetDead(true, true)
  slot.deadShown = true
  slot.badge:Hide()
  slot.bossTag:Hide()
  slot.hp.label:Hide()   -- "0 / N" says nothing once it is dead, and the recruit note goes there
  slot.intentIcon:Hide()
  slot.intentText:Hide()
  slot.chips:Set({})
  slot.shieldPlate:Hide()
  slot.absorbPlate:Hide()
  slot.targetMark:Hide()
  slot.targetRing:Hide()
  if slot.fadeTween then slot.fadeTween.dead = true end
  slot.fadeTween = S.tw:Add(0.5 * k, function(p) slot:SetAlpha(1 - 0.65 * p) end, nil, 0.2 * k, true)
  if ev.drop then
    local c = creatureDef(ev.drop)
    local x, y = enemyCenter(ev.enemy)
    -- Low on the dead enemy (over its emptied HP bar and intent), clear of every name on the stage.
    floatText("Recruit!", x, STAGE_Y + 160, { size = 15, r = 0.5, g = 1, b = 0.5, hold = 1.0, rise = 8,
      tag = c and c.name or ev.drop, tagColor = { 1, 1, 1 } })
    play("coin")
  end
end

-- A hit stopped by a rule: the plate flashes; BLOCKED shows once per enemy per turn, above the plate.
-- An absorbed hit already shows "+N ABSORBED" with damage numbers on; with them off, ABSORBED shows once.
function Battle._ruleCue(t, slot)
  local plate = t.nullified and slot.shieldPlate or slot.absorbPlate
  if plate:IsShown() then
    if plate.flashTween then plate.flashTween.dead = true end
    local fr, fg, fb = 1, 0.3, 0.2
    if t.absorbed then fr, fg, fb = 0.4, 1, 0.4 end
    plate.flash:SetColorTexture(fr, fg, fb, 1)
    plate.flashTween = S.tw:Add(0.45, function(p) plate.flash:SetAlpha(0.55 * (1 - p)) end, nil, nil, true)
  end
  S.ruleShown = S.ruleShown or {}
  local key = (t.nullified and "b" or "a") .. tostring(t.enemy)
  if S.ruleShown[key] then return end
  if t.absorbed and showNumbers() then return end
  S.ruleShown[key] = true
  local x = enemyCenter(t.enemy)
  local y = STAGE_Y + 84
  -- Sized to stay inside a 130 px enemy column; the plate just below says what was missing.
  if t.nullified then
    floatText("BLOCKED", x, y, { size = 19, r = 1, g = 0.42, b = 0.3, rise = 10, hold = 0.8 })
  else
    floatText("ABSORBED", x, y, { size = 18, r = 0.45, g = 1, b = 0.4, rise = 10, hold = 0.8 })
  end
end

-- Lands one hit on enemy t.enemy: HP bar, flash, wound anim, number (offset by attacker slot so
-- several hits on one enemy stay readable), and the kill when this hit was the killing one.
local function landHit(t, attr, slotIdx)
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
  if t.nullified or t.absorbed then Battle._ruleCue(t, slot) end
  if t.nullified then
    -- One big BLOCKED per enemy per turn (a rule cue: shown even with damage numbers off).
  elseif showNumbers() then
    local str, style = hitText(t, attr)
    -- One line per attacker slot (22 px steps), tag beside the number: hits on a shared target
    -- never overlap.
    local si = slotIdx or 3
    style.tagSide = style.tagSide or "left"
    style.rise = 14
    floatText(str, x + ((si % 2 == 0) and 10 or -10), y + 44 - si * 22, style)
  end
  play("hit" .. (attr and (attr:sub(1, 1):upper() .. attr:sub(2)) or ""))
  local dEv = S.plan and S.plan.defeat[t]
  if dEv then Battle._showDefeat(dEv) end
end

function Present.attack(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    local c = S.cards[ev.slot]
    if c then
      S.tw:Add(0.16 * k, function(p)
        c:SetPoint("TOPLEFT", S.inner, "TOPLEFT", c.baseX, c.baseY + 10 * sin(p * pi))
      end, nil, nil, true)
      c.preview:Hide()
      c.glow:SetAlpha(0)
    end
    -- One creature voice per turn: overlapping attacks would otherwise stack five sounds.
    if not S.attackVoiced then
      local m = S.vm and S.vm.team[ev.slot]
      if m and creatureSound(creatureDef(m.key) and creatureDef(m.key).asset, "Attack") then S.attackVoiced = true end
    end
    local x0, y0 = cardCenter(ev.slot)
    local r, g, b = orbGlow(ev.attr)
    for _, t in ipairs(ev.targets or {}) do
      local x1, y1 = enemyCenter(t.enemy)
      projectile(x0, y0 - 20, x1, y1, r, g, b, flightTime(k), 0, function() landHit(t, ev.attr, ev.slot) end)
    end
  end, ATTACK_STAGGER * k)
end

-- Kills from attacks play when the killing projectile lands (see landHit); others play here.
function Present.enemyDefeated(ev, seq)
  if S.plan and S.plan.attached[ev] then return end
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    Battle._showDefeat(ev)
  end, 0.2 * k)
end

function Present.heal(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    S.vm.hp = ev.hp or S.vm.hp
    refreshTeamHp(true)
    refreshIntents()
    S.healPreview = 0
    local x, y = hpCenter()
    if (ev.amount or 0) > 0 then
      floatText("+" .. fmtInt(ev.amount), x, y - 4, { size = 20, r = 0.45, g = 1, b = 0.5, rise = 30 })
      burst(x, y, 0.4, 1, 0.5, 120, 0.4)
    end
    if ev.cured then floatText("Cured", x + 90, y - 4, { size = 13, r = 0.7, g = 1, b = 0.7 }) end
    play("heal")
  end, 0.15 * k)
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
  end, (ev.what == "poison" and ev.amount) and 0.3 * k or 0)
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
    end, nil, nil, true)
  end, 0.04 * k)
end

-- The team takes a hit: the leader's own wound sound when it has one.
local function teamHitSound()
  local lead = S.vm and S.vm.team[1]
  local d = lead and creatureDef(lead.key)
  if not creatureSound(d and d.asset, "Wound") then play("teamHit") end
end

function Present.enemyAction(ev, seq)
  local k = animK()
  local hits = ev.hits or {}
  local nHits = max(1, #hits)
  local first, gap = 0.1 * k, 0.15 * k
  local dur = 0.35 * k + (nHits - 1) * gap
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
      if not creatureSound(d and d.asset, "Attack") then play("enemyAttack") end
      -- Lunge toward the team.
      S.tw:Add(0.22 * k, function(p)
        slot:SetPoint("TOP", S.stage, "TOPLEFT", slot.cx or ex, -14 * sin(p * pi))
      end, nil, nil, true)
      -- Each hit lowers the team HP inside this step (state); the last re-asserts the committed HP.
      for h, dmg in ipairs(hits) do
        local last = (h == #hits)
        S.tw:Add(0.01, function() end, function()
          shake(5, 0.25)
          local x, y = hpCenter()
          floatText("-" .. fmtInt(dmg), x - 40 + h * 18, y - 6, { size = 20, r = 1, g = 0.3, b = 0.25 })
          burst(x, y - 30, 1, 0.25, 0.15, 160, 0.3)
          teamHitSound()
          vm.hp = max(0, S.hp.value - dmg)
          if last then vm.hp = ev.hp or vm.hp end
          refreshTeamHp(true)
          refreshIntents()
        end, first + (h - 1) * gap)
      end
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
  end, 0.3 * k)
end

-- The effect records of an active or a supply (Skills effect vocabulary): board conversions, heal, damage,
-- delays and the status notes. (x0, y0) = where projectiles start; ownAttr = the user's attribute;
-- slotIdx = the user's team slot (nil for a supply).
function Battle._presentEffects(effects, seq, x0, y0, ownAttr, slotIdx)
  local k = animK()
  for _, eff in ipairs(effects or {}) do
    local kind = eff.kind
    if (kind == "convert" or kind == "spawn" or kind == "cleanse") and eff.changed then
      seq:AddAsync(function(done, instant)
        if instant then done() return end
        S.view:PlayChanged(eff.changed, eff.to, done)
      end, function() S.view:FinishAnimations() end)
      if eff.cured then
        seq:Add(function(instant)
          if instant then return end
          local x, y = hpCenter()
          floatText("Cured", x, y - 10, { size = 15, r = 0.7, g = 1, b = 0.7 })
        end, 0)
      end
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
        refreshIntents()
        local x, y = hpCenter()
        floatText("+" .. fmtInt(eff.amount or 0), x, y - 4, { size = 20, r = 0.45, g = 1, b = 0.5 })
      end, 0.3 * k)
    elseif kind == "gravity" or kind == "strike" then
      seq:Add(function(instant)
        if instant then return end
        local attr = eff.attr or ownAttr
        local r, g, b = orbGlow(attr)
        for _, t in ipairs(eff.targets or {}) do
          local x1, y1 = enemyCenter(t.enemy)
          projectile(x0, y0, x1, y1, r, g, b, flightTime(k), 0, function() landHit(t, attr, slotIdx) end)
        end
      end, afterAttacks(k))
    elseif kind == "delay" then
      seq:Add(function(instant)
        if instant then return end
        for _, en in ipairs(eff.enemies or {}) do
          local e = S.vm.enemies[en.enemy]
          if e then
            e.cd = en.cd
            refreshEnemy(en.enemy)
            -- Just under the countdown badge it changed (clear of the name row above).
            local slot = S.slots[en.enemy]
            local bx = (slot and slot.cx and slot:GetWidth()) and (slot.cx + slot:GetWidth() / 2 - 22) or (enemyCenter(en.enemy) + 40)
            floatText("+" .. fmtInt(eff.turns or 1), bx, STAGE_Y + 70, { size = 16, r = 0.6, g = 0.85, b = 1,
              tag = "DELAY", tagSide = "left", rise = 8 })
          end
        end
      end, 0.3 * k)
    else
      -- shield / buff / moveTime / cure: status chips come from the final sync.
      seq:Add(function(instant)
        if instant then return end
        local x, y = hpCenter()
        local label = (kind == "shield" and "Shielded") or (kind == "buff" and "Empowered")
          or (kind == "moveTime" and "+Time") or (kind == "cure" and "Cured")
          or (kind == "cleanse" and (eff.cured and "Cured" or "Purified")) or kind
        floatText(label, x, y - 10, { size = 15, r = 0.7, g = 0.9, b = 1 })
      end, 0.25 * k)
    end
  end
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
    S.tw:Add(0.6 * k, function(p) c.glow:SetAlpha(1 - p) end, nil, nil, true)
    banner(def and def.name or ev.skill, m and creatureDef(m.key) and creatureDef(m.key).name or "", r, g, b, 0.4 + 0.5 * k)
    play("active")
  end, 0.3 * k)
  local x0, y0 = cardCenter(ev.slot)
  Battle._presentEffects(ev.effects, seq, x0, y0 - 20, m and m.attr, ev.slot)
end

-- A supply used from its button (Revision 3): the button greys, a banner names it, then its effects play
-- like an active's.
function Present.supply(ev, seq)
  local k = animK()
  local def = ns.Supplies and ns.Supplies[ev.key]
  local x0, y0 = hpCenter()
  if ev.index == 1 or ev.index == 2 then
    x0 = (ev.index == 1) and (6 + SUP / 2) or (CW - 6 - SUP / 2)
    y0 = HP_Y - 2 + SUP / 2
  end
  seq:Add(function(instant)
    local list = S.vm and S.vm.supplies
    if list and list[ev.index] then list[ev.index].used = true end
    refreshSupplies()
    if instant then return end
    banner(def and def.name or tostring(ev.key), "Supply", 0.7, 0.9, 1, 0.4 + 0.5 * k)
    burst(x0, y0, 0.7, 0.9, 1, 70, 0.35)
    play("active")
  end, 0.3 * k)
  Battle._presentEffects(ev.effects, seq, x0, y0, nil, nil)
end

-- Floor transitions are short: a note on the stage, then the next enemies slide in. Only a boss
-- floor gets a banner, and it does not hold the input.
function Present.floorClear(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    floatText("Floor " .. fmtInt(ev.floor) .. " cleared", CW / 2, STAGE_Y + 96,
      { size = 18, r = 1, g = 0.85, b = 0.3, rise = 14, hold = 0.35 })
    play("floorClear")
  end, 0.25 * k)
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
      banner("BOSS", boss.name or "", 1, 0.3, 0.2, 0.5 + 0.7 * k)
      local d = enemyDef(boss.key)
      creatureSound(d and d.asset, "Aggro")
    end
  end, 0.35 * k)
end

function Present.victory(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    banner("Victory!", "", 1, 0.85, 0.3, 0.3 + 1.1 * k)
    play("victory")
  end, 0.2 + 0.8 * k)
end

function Present.defeat(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    banner("Defeat", "Your team has fallen", 0.9, 0.3, 0.25, 0.3 + 1.1 * k)
    play("defeat")
  end, 0.2 + 0.8 * k)
end

-- Plays an event log. onDone runs after the sequence (or after it is skipped).
function Battle._present(events)
  local s = S
  events = events or {}
  s.seq:Clear()
  setBusy(true)
  clearPreviews()
  hideHint()
  s.plan = buildPlan(events)
  s.attackVoiced = false
  s.ruleShown = {}
  -- A move counts its combos up from 0 on the shield plates as they pop (an active leaves them idle).
  local hasBoard = false
  for _, ev in ipairs(events) do if ev.type == "board" then hasBoard = true end end
  s.comboLive = hasBoard and 0 or nil
  paintComboCount()
  local k = animK()
  -- Consecutive attacks overlap; one wait after the group lets the last projectiles land.
  local inAttacks = false
  for _, ev in ipairs(events) do
    local grouped = ev.type == "attack" or (ev.type == "enemyDefeated" and s.plan.attached[ev])
    if inAttacks and not grouped then
      s.seq:Wait(afterAttacks(k))
      inAttacks = false
    end
    local fn = Present[ev.type]
    if fn then fn(ev, s.seq) end
    if ev.type == "attack" then inAttacks = true end
  end
  if inAttacks then s.seq:Wait(afterAttacks(k)) end
  s.seq:Run(function() Battle._presentDone() end)
end

function Battle._presentDone()
  local s = S
  -- Hits and HP changes finish now; numbers, banners and fades may play out on their own.
  s.tw:FlushState()
  s.view:FinishAnimations()
  clearPreviews()
  s.plan = nil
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
    S.inner:SetPoint("TOPLEFT", S.frame, "TOPLEFT", 0, 0)
  end
end

------------------------------------------------------------------------ input

function Battle._onPickup(t)
  local s = S
  tooltipHide()
  -- Hints never sit over the board while you drag: a context hint is spent, a tutorial hint comes back
  -- if the drag ends without a move.
  if s.hintKey then hideHint() else s.hint:Hide() end
  Battle._hintFocus(nil)
  if anyComboShield() then
    s.comboLive = liveCombos()
    paintComboCount()
  end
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

-- The held orb entered a new cell: recount the combos for the shield plates (cheap; only when shielded).
function Battle._onSwap()
  if not anyComboShield() then return end
  S.comboLive = liveCombos()
  paintComboCount()
end

-- showHints: only for a drag that ended without a move (the board is idle again). After a move,
-- hints wait for the idle sync, so a flag is never spent on a hint nobody saw.
function Battle._onDragEnd(showHints)
  for i = 1, 3 do S.slots[i].arrow:Hide() end
  for _, c in ipairs(S.cards) do c.glow:SetAlpha(0) end
  if showHints then
    -- Cancelled (no swap): back to idle.
    S.comboLive = nil
    paintComboCount()
    if not refreshTutorial() and not S.busy then showContextHint() end
  end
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
  -- Clicking the current target clears it. (Not `cond and nil or i`: that is always i in Lua.)
  local new = i
  if s.vm.target == i then new = nil end
  if ns.Game and ns.db then ns.Game.setTarget(ns.db, new) end
  local run = ns.db and ns.db.run
  s.vm.target = run and run.target or new
  play("click")
  if s.hintKey == "target" then hideHint() end
  for k = 1, #s.vm.enemies do refreshEnemy(k) end
end

-- One click uses a ready active (no confirm): the card glows and says READY, and the tooltip
-- explains it. A card that isn't ready just clicks.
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
  tooltipHide()
  if s.hintKey == "active" then hideHint() end
  local ok, events = ns.Game.useActive(ns.db, slotIdx)
  if not ok then
    Battle._sync(false)
    return
  end
  Battle._present(events)
end

-- One click uses a supply (no confirm, like an active) while the board is idle.
function Battle._onSupplyClick(idx)
  local s = S
  if s.busy or s.view:IsDragging() or not s.vm then return end
  local entry = s.vm.supplies and s.vm.supplies[idx]
  if not entry or entry.used or not (ns.Game and ns.Game.useSupply and ns.Supplies and ns.Supplies[entry.key]) then
    play("click")
    return
  end
  tooltipHide()
  local ok, events = ns.Game.useSupply(ns.db, idx)
  if not ok or type(events) ~= "table" then
    play("click")
    Battle._sync(false)
    return
  end
  Battle._present(events)
end

------------------------------------------------------------------------ tooltips

-- "Heal 30% of max HP." from Describe.supply ("Name: effect.") when the core has it, else the data's desc.
local function supplyText(key, def)
  local D = ns.Describe
  if D and D.supply then
    local ok, v = pcall(D.supply, key)
    if ok and type(v) == "string" and v ~= "" then
      local name = def and def.name
      if name and v:sub(1, #name + 2) == name .. ": " then v = v:sub(#name + 3) end
      return v
    end
  end
  return def and def.desc
end

function Battle._supplyTooltip(owner, idx)
  local s = S
  if s.view:IsDragging() then return end
  local entry = s.vm and s.vm.supplies and s.vm.supplies[idx]
  if not entry then return end
  local def = ns.Supplies and ns.Supplies[entry.key]
  local lines = {}
  local desc = supplyText(entry.key, def)
  if desc then lines[#lines + 1] = { desc, "gold" } end
  if not def then
    lines[#lines + 1] = { "This supply is from a newer version and can't be used here.", "bad" }
  elseif entry.used then
    lines[#lines + 1] = { "Used this run.", "dim" }
  else
    lines[#lines + 1] = { "Click to use it now. It doesn't use up your move.", "good" }
    lines[#lines + 1] = { "Unused supplies go back to your bag after the run.", "dim" }
  end
  tooltipShow(owner, def and def.name or tostring(entry.key), lines)
end

-- The Heroic tag in the header: what the modifier does, and what Heroic changes besides.
function Battle._modifierTooltip(owner)
  local mod = S.vm and S.vm.heroic
  if not mod then return end
  local lines = {}
  if mod.text ~= "" then lines[#lines + 1] = { mod.text, "goldBright" } end
  local D = ns.UI and ns.UI.Data
  local h = D and D.heroic and D.heroic(S.vm.dungeon) or nil
  if h then
    if h.summary ~= "" then lines[#lines + 1] = h.summary end
    if h.contractGain > 1 then
      lines[#lines + 1] = { "A win adds " .. fmtInt(h.contractGain) .. " contract progress.", "gold" }
    end
  end
  tooltipShow(owner, "Heroic: " .. mod.name, lines)
end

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
      lines[#lines + 1] = { "Active skill " .. D.active(m.active, { skill = m.skill, member = m }), "gold" }
    end
    if slotIdx == 1 and m.leader then lines[#lines + 1] = { "Leader · " .. D.leader(m.leader), "good" } end
    if m.helper and m.leader then lines[#lines + 1] = { "Helper · " .. D.leader(m.leader), "good" } end
  end
  if (m.bound or 0) > 0 then
    lines[#lines + 1] = { "Bound for " .. fmtInt(m.bound) .. " more turn(s): no attacks, no skill.", "bad" }
  elseif m.active and (m.cd or 0) > 0 then
    lines[#lines + 1] = { "Skill ready in " .. fmtInt(m.cd) .. " turn(s).", "dim" }
  elseif m.active then
    lines[#lines + 1] = { "READY: click the card to use it now. It doesn't use up your move.", "good" }
  end
  tooltipShow(owner, c and c.name or m.key, lines)
end

-- "Weak to Frost, resists Fire" from the attribute chart (ns.Orbs.mult).
local function matchupLine(defAttr)
  local Orbs = ns.Orbs
  if not (Orbs and Orbs.mult and defAttr) then return nil end
  local weak, strong = {}, {}
  for _, a in ipairs(Orbs.attackers or Orbs.list or {}) do
    local m = Orbs.mult(a, defAttr)
    local name = Orbs.info and Orbs.info[a] and Orbs.info[a].name or a
    if m > 1 then weak[#weak + 1] = name elseif m < 1 then strong[#strong + 1] = name end
  end
  local parts = {}
  if #weak > 0 then parts[#parts + 1] = "Weak to " .. table.concat(weak, ", ") end
  if #strong > 0 then parts[#parts + 1] = "resists " .. table.concat(strong, ", ") end
  if #parts == 0 then return nil end
  local line = table.concat(parts, "; ")
  return line:sub(1, 1):upper() .. line:sub(2)
end

function Battle._enemyTooltip(owner, i)
  local s = S
  if s.view:IsDragging() then return end
  local e = s.vm and s.vm.enemies[i]
  if not e then return end
  local lines = {}
  local info = ns.Orbs and ns.Orbs.info[e.attr]
  lines[#lines + 1] = (info and info.name or e.attr or "") .. "  HP " .. fmtInt(e.hp) .. " / " .. fmtInt(e.maxHp)
  local mu = matchupLine(e.attr)
  if mu then lines[#lines + 1] = { mu, "gold" } end
  local D = ns.Describe
  if D and e.intent and not e.dead then
    lines[#lines + 1] = { "In " .. fmtInt(e.cd or 0) .. " turn(s): " .. D.intent(e.intent, ns.db and ns.db.run), "gold" }
    if s.slots[i] and s.slots[i].lethal then
      lines[#lines + 1] = { "This attack can defeat your team. Heal, shield or kill it first.", "bad" }
    end
  end
  if D then
    for _, l in ipairs(D.enemyStatus(e)) do lines[#lines + 1] = l end
    local drop = D.dropChance(e, ns.db and ns.db.run)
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
