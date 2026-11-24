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
-- Pacing: team attacks overlap (a short stagger, projectiles fly together); kill animations, floating
-- numbers and the boss banner are cosmetic and never hold the input lock. The combo total holds the
-- sequence while the cards count, the stamps land and the numbers race (#58, Battle/TurnCount.lua),
-- scaled by the animation setting and skippable like every step.
-- Tweens that carry state (projectile hits, enemy hits on the team HP) finish inside their step.
--
-- Pixel budget of the 400 x 660 content area (top to bottom):
--   0-20    floor header (floor n/N, dungeon, turn; a Heroic run adds "Heroic: <modifier>", with a tooltip)
--   20-236  stage: up to 3 enemy slots (name, model, countdown badge, HP bar, intent, status chips)
--   238-310 team strip: 5 cards of 76 x 72 (portrait with one ribbon on its bottom edge, READY or
--           Bound; a "Lead Lv12" footer); an empty slot shows a dim frame. Texts about the team (hits
--           taken, heals, "Veiled") float in a lane over the strip, just above the HP bar.
--   312-330 team HP bar with status chips at its ends (debuffs left, buffs right), outside the bar's
--           track, which is pulled in past them; with supplies in the run, the bar is inset and two
--           24 px supply buttons sit at its ends (310-334)
--   332-338 move timer, a thin bar shown while you drag (the HP bar stays visible)
--   340-660 board: 6 x 5 cells of 64 px (384 x 320), x = 8; a 7 x 6 board (a leader grants it) is 53 px cells, 371 x 318 at x = 14, y = 342

local Battle = {}
ns.Screens = ns.Screens or {}
ns.Screens.battle = Battle

-- The screen is split by area into UI/Screens/Battle/*.lua (Effects, Shadow, Stage, Team, Supplies, Hints, Sync,
-- Present, PresentFlow, Board, Screen), loaded in that order after this file. This file holds the shared
-- constants, helpers and small widgets; the parts share them, and the screen state S, through ns.BattleUI.
local BU = {}
ns.BattleUI = BU
-- S is created by Battle.create (Battle/Screen.lua); every part keeps its own alias of it, set here.
local stateBinders = {}
function BU.onState(fn) stateBinders[#stateBinders + 1] = fn end
function BU.setState(s) for i = 1, #stateBinders do stateBinders[i](s) end end

local floor, min, max, sin, pi, abs = math.floor, math.min, math.max, math.sin, math.pi, math.abs
-- The client's standard font (follows font-replacing UI skins), else Friz Quadrata. Never below 11 px.
local FONT = (GameFontNormal and GameFontNormal.GetFont and GameFontNormal:GetFont()) or "Fonts\\FRIZQT__.TTF"
local MIN_FONT = 11

local CW, CH = 400, 660
local HEADER_H = 20
local STAGE_Y, STAGE_H = 20, 216
-- Six cards in the team strip (#62): five own creatures 2 px apart, then a wider gap and the borrowed helper.
local TEAM_Y, CARD_W, CARD_H, CARD_GAP, HELPER_GAP = 238, 62, 72, 2, 12
local HP_Y, HP_H = 312, 18
local TIMER_H = 7
local SUP = 24                                       -- supply button size (Revision 3)
local BOARD_Y, BOARD_X = 340, 8
local SKULL = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01"

local ZONE_TINT = {
  elwynn = { 0.50, 0.78, 0.45 },
  westfall = { 0.92, 0.76, 0.45 },
  deadmines = { 0.55, 0.52, 0.68 },
  shadowfang = { 0.36, 0.48, 0.62 },
  blackfathom = { 0.28, 0.56, 0.60 },
  gnomeregan = { 0.56, 0.62, 0.38 },
  ragefire = { 0.70, 0.36, 0.24 },   -- #69
  stockade = { 0.52, 0.50, 0.46 },
  wailing_caverns = { 0.38, 0.62, 0.44 },   -- #76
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
  { "golem", "harvestGolem" }, { "harvest", "harvestGolem" }, { "ogre", "ogre" }, { "rhahk", "ogre" }, { "fire_elemental", "fireElemental" },
  { "water_elemental", "waterElemental" }, { "coastal", "waterElemental" }, { "earth_elemental", "earthElemental" },
  { "dust_devil", "airElemental" }, { "skeleton", "skeleton" }, { "whelp", "whelp" }, { "vancleef", "vanCleef" },
  { "defias", "humanMale" }, { "worg", "wolf" }, { "voidwalker", "voidwalker" },
  -- Blackfathom Deeps and Gnomeregan (docs/research/assets.md: family sounds, not per-NPC voices).
  { "gelihast", "murloc" }, { "sea_witch", "nagaFemale" }, { "tide_priestess", "nagaFemale" }, { "sarevess", "nagaFemale" },
  { "myrmidon", "naga" }, { "ghamoo", "turtle" }, { "akumai_fisher", "turtle" }, { "akumai", "hydra" },
  { "irradiated", "trogg" }, { "burrower", "trogg" }, { "grubbis", "trogg" }, { "leper", "gnome" },
  { "thermaplugg", "mechanical" }, { "mechano", "mechanical" }, { "electrocutioner", "mechanical" },
  { "pummeler", "mechanical" }, { "viscous", "ooze" },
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
BU.onState(function(s) S = s end)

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
  b.inset = 0   -- SetInset: the track (frame, fill, label) keeps this far from both ends (room for chips)
  local bg = solid(b, "BACKGROUND", 0, 0, 0, 0.8)
  local edge = solid(b, "BORDER", 0.45, 0.36, 0.2, 1)
  bg:SetDrawLayer("BORDER", 1)
  local lag = b:CreateTexture(nil, "ARTWORK", nil, 0)
  lag:SetTexture(ns.OrbArt.Media("bar"))
  lag:SetVertexColor(1, 0.85, 0.5)
  local fill = b:CreateTexture(nil, "ARTWORK", nil, 1)
  fill:SetTexture(ns.OrbArt.Media("bar"))
  local label = text(b, fontSize or 10, "OUTLINE")
  b.fill, b.lag, b.label = fill, lag, label
  b.value, b.maxValue, b.shown, b.lagValue = 1, 1, 1, 1
  local function anchorTrack()
    local i = b.inset
    bg:ClearAllPoints()
    bg:SetPoint("TOPLEFT", i, 0)
    bg:SetPoint("BOTTOMRIGHT", -i, 0)
    edge:ClearAllPoints()
    edge:SetPoint("TOPLEFT", i - 1, 1)
    edge:SetPoint("BOTTOMRIGHT", 1 - i, -1)
    for _, t in ipairs({ lag, fill }) do
      t:ClearAllPoints()
      t:SetPoint("TOPLEFT", i + 1, -1)
      t:SetPoint("BOTTOMLEFT", i + 1, 1)
    end
    label:ClearAllPoints()
    label:SetPoint("CENTER", 0, 0)
  end
  anchorTrack()

  local function widthFor(v)
    return max(0.001, (b.w - 2 - 2 * b.inset) * max(0, min(1, v / max(1, b.maxValue))))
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

  -- Pulls the track in from both ends by `px` (status chips sit in the freed ends, never on the fill),
  -- so the bar and its centred label stay centred on the frame.
  function b:SetInset(px)
    px = max(0, floor(px or 0))
    if self.inset == px then return end
    self.inset = px
    anchorTrack()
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
-- entry = { icon, label, short, debuff = bool, neutral = bool (gold edge), full = bool (icon texture needs no crop),
--   grey = bool (desaturated icon) }
-- o.used: the width the shown chips take (0 when none), measured from the aligned edge.

local CHIP_H = 15

local function newChips(parent, width, maxRows, align)
  local o = { frame = CreateFrame("Frame", nil, parent), chips = {}, width = width, maxRows = maxRows or 1,
    align = align or "LEFT", used = 0 }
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
        c.icon:SetDesaturated(e.grey and true or false)   -- Awoken Bind (#17): the awakening icon, greyed
        if e.full then c.icon:SetTexCoord(0, 1, 0, 1) else c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        c.text:SetText(k >= compactFrom and e[3] or e[2])
        local tc = e.color or (e.debuff and { 1, 0.55, 0.5 } or { 0.65, 1, 0.6 })
        c.text:SetTextColor(tc[1], tc[2], tc[3])
        if e.neutral then c.edge:SetColorTexture(0.85, 0.68, 0.28, 1)
        elseif e.debuff then c.edge:SetColorTexture(0.85, 0.15, 0.1, 1) else c.edge:SetColorTexture(0.25, 0.8, 0.25, 1) end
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
    o.used = 0
    for k, p in ipairs(pos) do
      if p[2] > o.rows then o.rows = p[2] end
      o.used = max(o.used, p[1] + (o.chips[k]:GetWidth() or 0))
    end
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
      self.used = 0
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


BU.FONT = FONT
BU.MIN_FONT = MIN_FONT
BU.CW = CW
BU.CH = CH
BU.HEADER_H = HEADER_H
BU.STAGE_H = STAGE_H
BU.STAGE_Y = STAGE_Y
BU.CARD_W = CARD_W
BU.TEAM_Y = TEAM_Y
BU.CARD_H = CARD_H
BU.CARD_GAP = CARD_GAP
BU.HELPER_GAP = HELPER_GAP
BU.HP_Y = HP_Y
BU.HP_H = HP_H
BU.TIMER_H = TIMER_H
BU.SUP = SUP
BU.BOARD_Y = BOARD_Y
BU.BOARD_X = BOARD_X
BU.SKULL = SKULL
BU.ZONE_TINT = ZONE_TINT
BU.ACTION_ICON = ACTION_ICON
BU.fmtInt = fmtInt
BU.fmtMult = fmtMult
BU.deepCopy = deepCopy
BU.animK = animK
BU.showNumbers = showNumbers
BU.play = play
BU.orbColor = orbColor
BU.orbGlow = orbGlow
BU.enemyDef = enemyDef
BU.creatureDef = creatureDef
BU.creatureIcon = creatureIcon
BU.creatureSound = creatureSound
BU.tooltipShow = tooltipShow
BU.tooltipHide = tooltipHide
BU.runModifier = runModifier
BU.heroicPaint = heroicPaint
BU.after = after
BU.outQuad = outQuad
BU.outBack = outBack
BU.newTweener = newTweener
BU.text = text
BU.solid = solid
BU.newHpBar = newHpBar
BU.CHIP_H = CHIP_H
BU.newChips = newChips
