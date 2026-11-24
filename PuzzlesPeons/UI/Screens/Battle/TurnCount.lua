local ADDON, ns = ...
-- Battle screen: the turn count's moving parts (#58). Each combo pops a ring and ticks its cards' numbers up; the total
-- banner slams in and the numbers race to the combo-boosted value; the Leader and Helper stamps land and the numbers race
-- again; each enemy's hit number counts up as the attacks land. Present.lua decides when; this file draws. Every number
-- comes from the event log (BU.Pace, Present's plan). Tweens that cover the board, stage or cards are not cosmetic, so the
-- end of the presentation (FlushState) and a skip (FinishAll) put them at rest.
local BU = ns.BattleUI
local sin = math.sin
local pi = math.pi
local max = math.max
local min = math.min
local CW = BU.CW
local CH = BU.CH
local TEAM_Y = BU.TEAM_Y
local FONT = BU.FONT
local fmtInt = BU.fmtInt
local fmtMult = BU.fmtMult
local outQuad = BU.outQuad
local Pace = BU.Pace
local S
BU.onState(function(s) S = s end)

local TC = {}
BU.TurnCount = TC

-- A card's number counts from what it shows at the start to `to` in `dur` seconds, with a pop of `pop` (0 = none) on its
-- way. With a delay the count starts then, from whatever the card shows by that time, so two races can be queued. The
-- card remembers the value it shows (c.shown).
local function startCount(c, to, dur, pop)
  local from = c.shown or 0
  c.shown = to
  c.preview:Show()
  if c.countTween then c.countTween.dead = true end
  c.countTween = S.tw:Add(max(0.01, dur), function(p)
    c.preview:SetText(fmtInt(Pace.countValue(from, to, p)))
    if pop and pop > 0 then c.preview:SetScale(1 + pop * sin(p * pi)) end
  end, function()
    c.preview:SetText(fmtInt(to))
    c.preview:SetScale(1)
  end, nil, true)
end

function TC.countCard(c, to, dur, delay, pop)
  if not c then return end
  if delay and delay > 0 then
    S.tw:Add(0.001, function() end, function() startCount(c, to, dur, pop) end, delay)
  else
    startCount(c, to, dur, pop)
  end
end

-- The card's own hop as one of its combos lands.
function TC.hop(c, height, dur)
  S.tw:Add(dur or 0.12, function(p)
    c:SetPoint("TOPLEFT", S.inner, "TOPLEFT", c.baseX, c.baseY + (height or 4) * sin(p * pi))
  end, nil, nil, true)
end

------------------------------------------------------------------------ the ring burst on each combo

local function fxTex(layer, sub)
  local t = S.fx:CreateTexture(nil, layer or "OVERLAY", nil, sub or 0)
  t:Hide()
  return t
end

local function ringTexture()
  S.ringPool = S.ringPool or {}
  local t = table.remove(S.ringPool)
  if not t then
    t = fxTex("OVERLAY", 2)
    t:SetTexture(ns.OrbArt.Media("ring"))
    t:SetBlendMode("ADD")
  end
  t:Show()
  return t
end

-- (x, y) in content pixels (y down). The ring grows from 0.3x to 2.4x and fades (the prototype's 380 ms).
function TC.ring(x, y, r, g, b, n, k)
  local t = ringTexture()
  t:ClearAllPoints()
  t:SetPoint("CENTER", S.inner, "TOPLEFT", x, -y)
  t:SetVertexColor(r, g, b)
  local base = 34 + min(10, n or 1) * 1.5
  S.tw:Add(max(0.12, 0.38 * (k or 1)), function(p)
    local sz = base * (0.3 + 2.1 * outQuad(p))
    t:SetSize(sz, sz)
    t:SetAlpha(1 - p)
  end, function()
    t:Hide()
    S.ringPool[#S.ringPool + 1] = t
  end, nil, true)
end

------------------------------------------------------------------------ the big-turn flash (7+ combos)

function TC.bigFlash(k)
  local f = S.bigFlash
  if not f then
    f = fxTex("OVERLAY", 7)
    f:SetColorTexture(1, 1, 1, 1)
    f:SetPoint("TOPLEFT", S.inner, "TOPLEFT", 0, 0)
    f:SetSize(CW, CH)
    S.bigFlash = f
  end
  f:Show()
  f:SetAlpha(0.7)
  if f.tween then f.tween.dead = true end
  f.tween = S.tw:Add(max(0.08, 0.3 * (k or 1)), function(p) f:SetAlpha(0.7 * (1 - p)) end, function() f:Hide() end)
  BU.shake(5, max(0.1, 0.24 * (k or 1)))
end

------------------------------------------------------------------------ the Leader and Helper stamps

local function stampFrame(i)
  S.stamps = S.stamps or {}
  local f = S.stamps[i]
  if f then return f end
  f = CreateFrame("Frame", nil, S.fx)
  f:SetFrameLevel(S.fx:GetFrameLevel() + 4)
  f.edge = f:CreateTexture(nil, "BACKGROUND")
  f.edge:SetColorTexture(1, 0.82, 0.44, 1)
  f.edge:SetAllPoints()
  f.bg = f:CreateTexture(nil, "BORDER")
  f.bg:SetColorTexture(0.65, 0.16, 0.11, 1)
  f.bg:SetPoint("TOPLEFT", 2, -2)
  f.bg:SetPoint("BOTTOMRIGHT", -2, 2)
  f.text = f:CreateFontString(nil, "OVERLAY")
  f.text:SetFont(FONT, 13, "OUTLINE")
  f.text:SetPoint("CENTER", 0, 0)
  f.text:SetTextColor(1, 1, 1)
  f:Hide()
  S.stamps[i] = f
  return f
end

-- Stamp i ("Leader x3") lands on the card of `slot`: it drops in from 2.4x, holds and fades over `life` seconds,
-- starting after `delay`. Its box fits the text; it stays inside the window. Not cosmetic: it is gone when the turn ends.
function TC.stamp(i, slot, label, mult, delay, life)
  local c = S.cards[slot]
  if not c then return end
  local f = stampFrame(i)
  f.text:SetText(label .. " " .. fmtMult(mult))
  local tw = (f.text.GetStringWidth and f.text:GetStringWidth()) or 60
  if not tw or tw <= 0 then tw = 60 end
  local w, h = tw + 12, 19
  f:SetSize(w, h)
  local cw = (c.GetWidth and c:GetWidth()) or 70
  local x = c.baseX + cw / 2
  x = min(CW - 2 - w / 2, max(2 + w / 2, x))
  local y = TEAM_Y - 4
  f:SetAlpha(0)
  f:Show()
  if f.tween then f.tween.dead = true end
  f.tween = S.tw:Add(life, function(p)
    local t = p * life
    local inT = 0.4 * min(life, 0.36)
    local sc, a
    if t < inT then
      local q = t / inT
      sc = 2.4 - 1.4 * outQuad(q)
      a = q
    else
      sc = 1
      a = (p < 0.85) and 1 or max(0, (1 - p) / 0.15)
    end
    f:SetScale(sc)
    f:ClearAllPoints()
    f:SetPoint("CENTER", S.inner, "TOPLEFT", x / sc, -y / sc)
    f:SetAlpha(a)
  end, function() f:Hide() end, delay)
  -- The card jolts as the stamp lands.
  S.tw:Add(0.14, function(p)
    c:SetPoint("TOPLEFT", S.inner, "TOPLEFT", c.baseX, c.baseY - 3 * sin(p * pi))
  end, nil, (delay or 0) + 0.4 * min(life, 0.36), true)
end

------------------------------------------------------------------------ an enemy's hit number counting up

-- f is the hit number's frame (Effects' floatText); fmt(v) gives the text for value v. The count stops if the frame is
-- reused or dropped meanwhile.
function TC.countHit(f, from, to, fmt, dur)
  if not f or not f.text or to == from then return end
  local id = f.useId
  if f.countTween then f.countTween.dead = true end
  f.countTween = S.tw:Add(max(0.05, dur), function(p)
    if f.useId ~= id or f.gone then return end
    f.text:SetText(fmt(Pace.countValue(from, to, p)))
  end, function()
    if f.useId == id and not f.gone then f.text:SetText(fmt(to)) end
  end, nil, true)
end

-- The enemy's column shakes as a hit lands (x only, back to rest at the end).
function TC.enemyShake(i, k)
  local slot = S.slots[i]
  if not slot or not slot.cx then return end
  if slot.hitShake then slot.hitShake.dead = true end
  slot.hitShake = S.tw:Add(max(0.06, 0.15 * (k or 1)), function(p)
    local dx = (p < 1) and (5 * (1 - p) * sin(p * 38)) or 0
    slot:SetPoint("TOP", S.stage, "TOPLEFT", slot.cx + dx, 0)
  end, nil, nil, true)
end

-- Every stamp and count back at rest (the presentation ended or was skipped).
function TC.rest()
  for _, f in ipairs(S.stamps or {}) do f:Hide() end
  if S.bigFlash then S.bigFlash:Hide() end
  for _, c in ipairs(S.cards or {}) do c.shown = nil end
end
