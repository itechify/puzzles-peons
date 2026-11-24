local ADDON, ns = ...
-- Battle screen: the walk between floors and the boss WARNING (#59). The stage frame (Battle/Stage.lua) holds parallax
-- layers: a dungeon's painted layers from ns.StageArt[dungeonKey].layers ({ tex, width, height, y, speed }, Content/
-- StageArt.lua, #60), or the tinted stage texture (S.stageBg and its mirrored copies) when it has none. After a floor
-- clear the layers scroll (far slow, floor fast), the team cards bob in step and "Floor N / M" slides through; before a
-- boss floor the stage dims, hazard stripes scroll in top and bottom, WARNING pulses three times with an alarm and
-- "<Boss> approaches" shows. Presentation only: every tween here carries no game state, ends at rest at p = 1 (a skip,
-- a close or a /reload), and the floor shown after it comes from the floorStart event or db.run.
local BU = ns.BattleUI
local sin = math.sin
local pi = math.pi
local max = math.max
local min = math.min
local floor = math.floor
local ceil = math.ceil
local CW = BU.CW
local STAGE_Y = BU.STAGE_Y
local STAGE_H = BU.STAGE_H
local FONT = BU.FONT
local fmtInt = BU.fmtInt
local animK = BU.animK
local outQuad = BU.outQuad
local play = BU.play
local Pace = BU.Pace
local S
BU.onState(function(s) S = s end)

local W = {}
BU.Walk = W

------------------------------------------------------------------------ the parallax layers

local MAX_LAYERS = 8   -- BACKGROUND sublevels -8 .. -1; the stage's shade (fallback only) sits on top at 1

-- A layer's texture path: a full path as given, or a file name in Media\Stage\.
local function texPath(tex)
  if type(tex) ~= "string" then return nil end
  if tex:find("\\", 1, true) or tex:find("/", 1, true) then return tex end
  local base = (ns.Theme and ns.Theme.MEDIA) or "Interface\\AddOns\\PuzzlesPeons\\Media\\"
  return base .. "Stage\\" .. tex
end

-- The layers of a dungeon (read at use time, so art loaded later counts): ns.StageArt's, else the fallback, the tinted
-- stage texture with mirrored copies so its edges meet. Returns the list and whether it is painted art.
function W.layersFor(key)
  local art = ns.StageArt and key and ns.StageArt[key]
  local list = {}
  if type(art) == "table" and type(art.layers) == "table" then
    for _, l in ipairs(art.layers) do
      local w = type(l) == "table" and tonumber(l.width)
      local path = type(l) == "table" and texPath(l.tex)
      if w and w > 0 and path and #list < MAX_LAYERS then
        list[#list + 1] = { tex = path, width = w, height = tonumber(l.height) or (STAGE_H + 2), y = tonumber(l.y) or 0,
          speed = tonumber(l.speed) or 1 }
      end
    end
  end
  if #list > 0 then return list, true end
  return { { tex = ns.OrbArt.Media("stage"), width = CW, height = STAGE_H + 2, y = 0, speed = 0.6, mirror = true,
    fallback = true } }, false
end

-- Copy c of layer li (created on demand). Copy 1 of the fallback is S.stageBg itself (it keeps the zone tint).
local function copyTex(li, c, fallback)
  S.layerTex = S.layerTex or {}
  S.layerTex[li] = S.layerTex[li] or {}
  local t = S.layerTex[li][c]
  if fallback and li == 1 and c == 1 then return S.stageBg end
  if not t then
    t = S.stage:CreateTexture(nil, "BACKGROUND", nil, -9 + li)
    S.layerTex[li][c] = t
  end
  return t
end

local function copiesFor(l)
  return ceil((CW + l.width * (l.mirror and 2 or 1)) / l.width) + 1
end

-- Shows the layers of the run's dungeon (when they change) with the zone tint on the fallback.
function W.apply(key, tint)
  local list, painted = W.layersFor(key)
  S.layers, S.layersPainted = list, painted
  if S.stageShade then S.stageShade:SetShown(not painted) end
  for _, row in pairs(S.layerTex or {}) do for _, t in pairs(row) do t:Hide() end end
  S.stageBg:Hide()
  for li, l in ipairs(list) do
    for c = 1, copiesFor(l) do
      local t = copyTex(li, c, l.fallback)
      t:SetTexture(l.tex)
      t:SetSize(l.width, l.height)
      if l.mirror and c % 2 == 0 then t:SetTexCoord(1, 0, 0, 1) else t:SetTexCoord(0, 1, 0, 1) end
      if l.fallback and tint then t:SetVertexColor(tint[1], tint[2], tint[3]) else t:SetVertexColor(1, 1, 1) end
      t:Show()
    end
  end
  W.place(0)
end

-- The zone tint on the fallback layer (painted layers keep their own colours).
function W.tint(tint)
  for li, l in ipairs(S.layers or {}) do
    if l.fallback then
      for c = 1, copiesFor(l) do copyTex(li, c, true):SetVertexColor(tint[1], tint[2], tint[3]) end
    end
  end
end

-- Puts the scenery at rest after `walks` walks (the floor number less one).
function W.at(walks)
  S.walks = math.max(0, tonumber(walks) or 0)
  W.place(0)
end

-- Places every layer p of the way through the current walk (S.walks walks done before it).
function W.place(p)
  local walked = S.walks or 0
  for li, l in ipairs(S.layers or {}) do
    local period = l.width * (l.mirror and 2 or 1)
    local x0 = Pace.layerOffset(l.speed, p, period, walked)
    for c = 1, copiesFor(l) do
      local t = copyTex(li, c, l.fallback)
      t:ClearAllPoints()
      t:SetPoint("TOPLEFT", S.stage, "TOPLEFT", x0 + (c - 1) * l.width, -l.y)
    end
  end
end

------------------------------------------------------------------------ widgets (made on first use)

local function label(parent, size, flags)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFont(FONT, size, flags or "THICKOUTLINE")
  fs:SetTextColor(1, 1, 1)
  return fs
end

local function floorLabel()
  local f = S.walkLabel
  if f then return f end
  f = CreateFrame("Frame", nil, S.fx)
  f:SetSize(CW, 30)
  f:SetFrameLevel(S.fx:GetFrameLevel() + 3)
  f.text = label(f, 22)
  f.text:SetPoint("CENTER", 0, 0)
  f.text:SetTextColor(1, 0.9, 0.63)
  f:Hide()
  S.walkLabel = f
  return f
end

local BAND_H = 26
local STRIPE_W = 64
local BAND_TEXT = "WARNING      BOSS BATTLE      WARNING      BOSS BATTLE      WARNING      BOSS BATTLE      WARNING"

local function band(y)
  local b = CreateFrame("Frame", nil, S.fx)
  b:SetSize(CW, BAND_H)
  b:SetPoint("TOPLEFT", S.inner, "TOPLEFT", 0, -y)
  b:SetFrameLevel(S.fx:GetFrameLevel() + 2)
  if b.SetClipsChildren then b:SetClipsChildren(true) end
  b.stripes = {}
  for c = 1, floor(CW / STRIPE_W) + 2 do
    local t = b:CreateTexture(nil, "BACKGROUND")
    t:SetTexture(ns.OrbArt.Media("hazard"))
    t:SetSize(STRIPE_W, BAND_H)
    b.stripes[c] = t
  end
  local edge = b:CreateTexture(nil, "BORDER")
  edge:SetColorTexture(0, 0, 0, 0.35)
  edge:SetAllPoints()
  -- The words ride on their own child frame so the band's clipping applies to them too.
  b.ride = CreateFrame("Frame", nil, b)
  b.ride:SetSize(10, BAND_H)
  b.text = label(b.ride, 14, "OUTLINE")
  b.text:SetPoint("LEFT", b.ride, "LEFT", 0, 0)
  b.text:SetText(BAND_TEXT)
  b:Hide()
  return b
end

local function alertWidgets()
  local a = S.alert
  if a then return a end
  a = {}
  local fx = S.fx
  a.dim = fx:CreateTexture(nil, "BACKGROUND")
  a.dim:SetColorTexture(0, 0, 0, 1)
  a.dim:SetPoint("TOPLEFT", S.inner, "TOPLEFT", 0, -STAGE_Y)
  a.dim:SetSize(CW, STAGE_H)
  a.dim:Hide()
  a.red = fx:CreateTexture(nil, "BACKGROUND", nil, 1)
  a.red:SetColorTexture(0.85, 0.02, 0, 1)
  a.red:SetBlendMode("ADD")
  a.red:SetPoint("TOPLEFT", S.inner, "TOPLEFT", 0, -STAGE_Y)
  a.red:SetSize(CW, STAGE_H)
  a.red:Hide()
  a.top = band(STAGE_Y)
  a.bottom = band(STAGE_Y + STAGE_H - BAND_H)
  local mid = CreateFrame("Frame", nil, fx)
  mid:SetSize(CW, 70)
  mid:SetFrameLevel(fx:GetFrameLevel() + 3)
  mid.word = label(mid, 40)
  mid.word:SetPoint("TOP", 0, 0)
  mid.word:SetTextColor(1, 0.23, 0.16)
  mid.word:SetText("WARNING")
  mid.sub = label(mid, 14, "OUTLINE")
  mid.sub:SetPoint("TOP", mid.word, "BOTTOM", 0, -2)
  mid.sub:SetTextColor(1, 0.9, 0.63)
  mid:Hide()
  a.mid = mid
  S.alert = a
  return a
end

-- Every walk and alert widget at rest (hidden, cards and slots back in place). Safe before first use.
function W.rest()
  if S.walkLabel then S.walkLabel:Hide() end
  local a = S.alert
  if a then
    a.dim:Hide(); a.red:Hide(); a.top:Hide(); a.bottom:Hide(); a.mid:Hide()
  end
  for _, c in ipairs(S.cards or {}) do c:SetPoint("TOPLEFT", S.inner, "TOPLEFT", c.baseX, c.baseY) end
end

------------------------------------------------------------------------ the walk

local WALK_DIST = Pace.WALK_DISTANCE

-- The walk to floor ev.floor: one step of `seconds`. The header already shows the floor ahead (the pip of the floor just
-- cleared turns gold). Old enemies ride off with the floor layer; the next ones step in after it (floorStart's step).
function W.addWalk(seq, ev)
  local k, mode = animK()
  local dur = Pace.walkTimes(k, mode, false).walk
  local function done()
    -- At floor ev.floor the scenery is ev.floor - 1 walks in, the same place Battle._sync puts it (Walk.at).
    W.at(tonumber(ev.floor) and (ev.floor - 1) or ((S.walks or 0) + 1))
  end
  seq:Add(function(instant)
    if instant then done() return end
    BU.clearFloats()   -- the old floor's numbers and callouts stay behind
    local vm = S.vm
    if vm then
      vm.floor = ev.floor
      vm.floors = ev.floors or vm.floors
      BU.refreshHeader()
    end
    local lab = floorLabel()
    lab.text:SetText("Floor " .. fmtInt(ev.floor) .. " / " .. fmtInt(ev.floors or (vm and vm.floors) or ev.floor))
    lab:SetAlpha(0)
    lab:Show()
    local slots = {}
    for i = 1, #(S.slots or {}) do
      local slot = S.slots[i]
      if slot:IsShown() and slot.cx then slots[#slots + 1] = { slot = slot, x = slot.cx, a = slot:GetAlpha() } end
    end
    local cards = S.cards or {}
    S.tw:Add(dur, function(p)
      W.place(p)
      local e = Pace.easeInOut(p)
      for _, o in ipairs(slots) do
        o.slot:SetPoint("TOP", S.stage, "TOPLEFT", o.x - WALK_DIST * e, 0)
        o.slot:SetAlpha(o.a * max(0, 1 - p * 2.5))
      end
      -- Five steps over the walk; each card a little behind the one before it.
      for i, c in ipairs(cards) do
        local q = p * 5 - (i - 1) * 0.15
        local y = (q > 0 and q < 5 and p < 1) and 4 * math.abs(sin(q * pi)) or 0
        c:SetPoint("TOPLEFT", S.inner, "TOPLEFT", c.baseX, c.baseY + y)
      end
      -- "Floor 3 / 6" slides in from the right, holds, and slides out to the left.
      local x, a
      if p < 0.3 then x, a = 120 * (1 - outQuad(p / 0.3)), p / 0.3
      elseif p < 0.7 then x, a = 0, 1
      else x, a = -120 * (p - 0.7) / 0.3, 1 - (p - 0.7) / 0.3 end
      lab:ClearAllPoints()
      lab:SetPoint("CENTER", S.inner, "TOPLEFT", CW / 2 + x, -(STAGE_Y + 128))
      lab:SetAlpha(p < 1 and a or 0)
    end, function()
      lab:Hide()
      for _, o in ipairs(slots) do o.slot:Hide() end
      done()
    end)
  end, dur)
end

------------------------------------------------------------------------ the boss alert

local PULSES = 3

-- The WARNING before a boss floor: one step. bossName may be nil ("A boss approaches").
function W.addAlert(seq, bossName)
  local k, mode = animK()
  local times = Pace.walkTimes(k, mode, true)
  local dur = times.alert
  seq:Add(function(instant)
    if instant then return end
    BU.clearFloats()
    local a = alertWidgets()
    a.mid.sub:SetText((bossName and bossName ~= "" and bossName or "A boss") .. " approaches")
    a.mid:ClearAllPoints()
    a.mid:SetPoint("TOP", S.inner, "TOPLEFT", CW / 2, -(STAGE_Y + 58))
    a.dim:Show(); a.red:Show(); a.mid:Show()
    a.dim:SetAlpha(0); a.red:SetAlpha(0); a.mid:SetAlpha(0)
    if not times.minimal then
      a.top:Show(); a.bottom:Show()
      a.top:SetAlpha(0); a.bottom:SetAlpha(0)
    end
    local textW = (a.top.text.GetStringWidth and a.top.text:GetStringWidth()) or 600
    if not textW or textW <= 0 then textW = 600 end
    local played = 0
    S.tw:Add(dur, function(p)
      if p < 1 and played < (times.minimal and 1 or PULSES) and p >= played / PULSES then
        played = played + 1
        play("bossWarn")
      end
      if times.minimal then
        -- A brief red flash with the word.
        local f = (p < 0.2) and p / 0.2 or (1 - p) / 0.8
        a.red:SetAlpha(0.35 * f)
        a.dim:SetAlpha(0.3 * f)
        a.mid:SetAlpha(f)
        a.mid.word:SetScale(1)
        return
      end
      local t = p * dur
      local fadeIn, fadeOut = min(1, t / (0.3 * k)), min(1, (dur - t) / (0.25 * k))
      local edge = max(0, min(fadeIn, fadeOut))
      a.dim:SetAlpha(0.55 * edge)
      a.top:SetAlpha(edge); a.bottom:SetAlpha(edge)
      -- The stripes run left on top and right below; the words with them.
      local shift = 260 * p
      for c, s in ipairs(a.top.stripes) do
        s:ClearAllPoints(); s:SetPoint("TOPLEFT", a.top, "TOPLEFT", -(shift % STRIPE_W) + (c - 1) * STRIPE_W, 0)
      end
      for c, s in ipairs(a.bottom.stripes) do
        s:ClearAllPoints(); s:SetPoint("TOPLEFT", a.bottom, "TOPLEFT", (shift % STRIPE_W) - STRIPE_W + (c - 1) * STRIPE_W, 0)
      end
      a.top.ride:ClearAllPoints(); a.top.ride:SetPoint("LEFT", a.top, "LEFT", 8 - shift, 0)
      a.bottom.ride:ClearAllPoints(); a.bottom.ride:SetPoint("LEFT", a.bottom, "LEFT", CW - textW + shift - 8, 0)
      -- Three red pulses, and the word pulsing with them after dropping in from 1.6x.
      local pulse = sin(p * PULSES * pi)
      a.red:SetAlpha(0.22 * pulse * pulse * edge)
      local wa
      if p < 0.15 then wa = p / 0.15
      elseif p > 0.9 then wa = (1 - p) / 0.1
      else wa = 0.35 + 0.65 * math.abs(math.cos((p - 0.15) * PULSES * pi / 0.75)) end
      a.mid:SetAlpha(max(0, min(1, wa)))
      a.mid.word:SetScale(p < 0.15 and (1.6 - 0.6 * outQuad(p / 0.15)) or 1)
    end, function()
      a.dim:Hide(); a.red:Hide(); a.top:Hide(); a.bottom:Hide(); a.mid:Hide()
      a.mid.word:SetScale(1)
    end)
  end, dur)
end
