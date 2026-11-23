local ADDON, ns = ...
-- Recruit > Draw (#55): Gizzik's Prize-o-Matic, the goblin prize machine. The art is layered textures from
-- tools/art/make_prize.py (Media\Prize); its header has every size, pivot and anchor used here, in "body texels".
-- One body texel is S UI units. This file builds and moves the machine; it changes no game state. The screen
-- (Recruit.lua) decides what a pull does through m.canPull and m.onPull.
--
--   local m = R.CreateMachine(parent)      -- anchor m (its size is the machine's at-rest box)
--   m:SetCrank(t)      0 at rest (lever up) .. 1 pulled (a half turn clockwise, lever down)
--   m:SetDial(tick)    the luck dial's needle: 0 .. 14 (the last tick: the next capsule is gold)
--   m:SetQuip(text)    the line on the strip under the sign
--   m:SetRunning(on)   fast chaser lights and the sign's glow while the machine runs
--   m:SetShake(dx, dy, rot)  the whole machine nudged (units) and the capsule pile turned (radians): the pile only
--                      ever turns about the dome's centre, so its edge never shows past the glass
--   m:SetTray(kind, p, alpha)  the small capsule ("silver" | "gold") from the chute (p = 0) to the tray (p = 1)
--   m:SetHintGlow(on)  the crank's knob glows (the first-visit hint)
--   m.canPull()        -> ok, why     m.onPull(how)  how = "drag" | "click"     m.onRefuse(why)
local W = ns.Widgets
local Theme = ns.Theme

local R = ns.RecruitUI or {}
ns.RecruitUI = R

local pi, sin, cos, atan2 = math.pi, math.sin, math.cos, math.atan2 or math.atan
local S = 0.72                     -- UI units per body texel (the approved drafts: 0.9 px at 1.24 px per unit)
R.MACHINE_SCALE = S

-- Anchors and pivots in body texels (tools/art/make_prize.py).
local HUB_X, HUB_Y, ARM = 390, 452, 88
local DIAL_X, DIAL_Y = 308, 448
local DOME_X, DOME_Y = 232, 254
local TICKER_X, TICKER_Y, TICKER_W = 232, 114.5, 264
local EXIT_Y, TRAY_X, TRAY_Y = 532, 232, 566
local TRAY_LIP_X, TRAY_LIP_Y = 168, 540
local DIAL_SWEEP = 240 * pi / 180  -- tick 0 to tick 14, clockwise
R.DIAL_TICKS = 15

-- Every layer the screen draws (the self-check probes each one; tools/check_paths.py checks the files).
R.LAYERS = { "body", "body_low", "dome_pile", "lights_a", "lights_b", "sign_glow", "crank_arm", "crank_knob",
  "crank_hub", "dial_face", "dial_needle", "tray_lip", "capsule_silver", "capsule_gold", "capsule_silver_top",
  "capsule_silver_bottom", "capsule_gold_top", "capsule_gold_bottom", "capsule_silver_sm", "capsule_gold_sm", "rays",
  "glow", "sparkle", "new_banner", "stage", "star" }

function R.Tex(name)
  local base = (Theme and Theme.MEDIA) or "Interface\\AddOns\\PuzzlesPeons\\Media\\"
  return base .. "Prize\\" .. name
end

-- A layer texture: size in texels (scaled by S unless raw), drawn in a layer and sublevel of its own (the order
-- inside one sublevel is not defined in the client).
local function layer(parent, name, w, h, drawLayer, sub, blend)
  local t = parent:CreateTexture(nil, drawLayer or "ARTWORK", nil, sub or 0)
  t:SetTexture(R.Tex(name))
  t:SetSize(w * S, h * S)
  if blend then t:SetBlendMode(blend) end
  return t
end
R.layer = layer

-- Positions: a texel point of the machine, relative to the rig's top left.
local function at(t, rig, point, x, y)
  t:ClearAllPoints()
  t:SetPoint(point, rig, "TOPLEFT", x * S, -y * S)
end
local function center(t, rig, x, y) at(t, rig, "CENTER", x, y) end

-- The machine's at-rest box (sign to plinth, body x 40..407) and the crank's full sweep (to x 494).
R.MACHINE_W, R.MACHINE_H = 512 * S, 662 * S
R.KNOB_REACH = 494 * S

function R.CreateMachine(parent)
  local m = CreateFrame("Frame", nil, parent)
  m:SetSize(R.MACHINE_W, R.MACHINE_H)
  local base = m:GetFrameLevel()

  -- Everything that shakes sits on the rig.
  local rig = CreateFrame("Frame", nil, m)
  rig:SetSize(R.MACHINE_W, R.MACHINE_H)
  rig:SetPoint("TOPLEFT")
  m.rig = rig

  -- The pile behind the glass (the dome's inside is see-through in the body layer).
  local pileF = CreateFrame("Frame", nil, rig)
  pileF:SetAllPoints(rig)
  pileF:SetFrameLevel(base + 1)
  m.pile = layer(pileF, "dome_pile", 256, 256, "ARTWORK", 0)
  center(m.pile, rig, DOME_X, DOME_Y)

  -- Body, quip strip, lights.
  local bodyF = CreateFrame("Frame", nil, rig)
  bodyF:SetAllPoints(rig)
  bodyF:SetFrameLevel(base + 2)
  m.body = layer(bodyF, "body", 512, 512, "ARTWORK", 0)
  at(m.body, rig, "TOPLEFT", 0, 0)
  m.bodyLow = layer(bodyF, "body_low", 512, 256, "ARTWORK", 1)
  at(m.bodyLow, rig, "TOPLEFT", 0, 512)
  m.lightsA = layer(bodyF, "lights_a", 512, 128, "OVERLAY", 1, "ADD")
  at(m.lightsA, rig, "TOPLEFT", 0, 0)
  m.lightsB = layer(bodyF, "lights_b", 512, 128, "OVERLAY", 1, "ADD")
  at(m.lightsB, rig, "TOPLEFT", 0, 0)
  m.signGlow = layer(bodyF, "sign_glow", 512, 128, "OVERLAY", 2, "ADD")
  at(m.signGlow, rig, "TOPLEFT", 0, 0)
  m.signGlow:SetAlpha(0)
  m.quip = bodyF:CreateFontString(nil, "OVERLAY", Theme.fonts.small)
  if Theme.FloorFont then Theme.FloorFont(m.quip) end
  m.quip:SetTextColor(1, 0.84, 0.47)
  m.quip:SetWidth(TICKER_W * S - 8)
  m.quip:SetJustifyH("CENTER")
  if m.quip.SetWordWrap then m.quip:SetWordWrap(false) end
  center(m.quip, rig, TICKER_X, TICKER_Y)

  -- The luck dial.
  local dialF = CreateFrame("Frame", nil, rig)
  dialF:SetAllPoints(rig)
  dialF:SetFrameLevel(base + 3)
  m.dialFace = layer(dialF, "dial_face", 128, 128, "ARTWORK", 0)
  center(m.dialFace, rig, DIAL_X, DIAL_Y)
  m.needleShadow = layer(dialF, "dial_needle", 128, 128, "ARTWORK", 1)
  center(m.needleShadow, rig, DIAL_X + 1, DIAL_Y + 2)
  m.needleShadow:SetVertexColor(0, 0, 0)
  m.needleShadow:SetAlpha(0.4)
  m.needle = layer(dialF, "dial_needle", 128, 128, "ARTWORK", 2)
  center(m.needle, rig, DIAL_X, DIAL_Y)

  -- The tray: a small capsule under the tray's front lip.
  local trayF = CreateFrame("Frame", nil, rig)
  trayF:SetAllPoints(rig)
  trayF:SetFrameLevel(base + 3)
  m.trayCap = layer(trayF, "capsule_silver_sm", 64, 64, "ARTWORK", 0)
  m.trayCap:Hide()
  m.trayLip = layer(trayF, "tray_lip", 128, 64, "ARTWORK", 2)
  at(m.trayLip, rig, "TOPLEFT", TRAY_LIP_X, TRAY_LIP_Y)

  -- The crank: shadow, arm, the hint's glow, knob, hub.
  local crankF = CreateFrame("Frame", nil, rig)
  crankF:SetAllPoints(rig)
  crankF:SetFrameLevel(base + 4)
  m.armShadow = layer(crankF, "crank_arm", 256, 256, "ARTWORK", 0)
  center(m.armShadow, rig, HUB_X + 4, HUB_Y + 5)
  m.armShadow:SetVertexColor(0, 0, 0)
  m.armShadow:SetAlpha(0.35)
  m.arm = layer(crankF, "crank_arm", 256, 256, "ARTWORK", 1)
  center(m.arm, rig, HUB_X, HUB_Y)
  m.knobGlow = layer(crankF, "glow", 96, 96, "ARTWORK", 2, "ADD")
  m.knobGlow:SetVertexColor(1, 0.85, 0.4)
  m.knobGlow:Hide()
  m.knob = layer(crankF, "crank_knob", 64, 64, "ARTWORK", 3)
  m.hub = layer(crankF, "crank_hub", 64, 64, "OVERLAY", 0)
  center(m.hub, rig, HUB_X, HUB_Y)

  ---------------------------------------------------------------------------------------------- state setters

  function m:SetCrank(t)
    t = math.max(0, math.min(1, t or 0))
    self.crankT = t
    local a = pi * t
    self.arm:SetRotation(-a)
    self.armShadow:SetRotation(-a)
    local kx, ky = HUB_X + ARM * sin(a), HUB_Y - ARM * cos(a)
    center(self.knob, rig, kx, ky)
    center(self.knobGlow, rig, kx, ky)
  end

  function m:SetDial(tick)
    tick = math.max(0, math.min(R.DIAL_TICKS - 1, tick or 0))
    self.tick = tick
    local r = -tick * DIAL_SWEEP / (R.DIAL_TICKS - 1)
    self.needle:SetRotation(r)
    self.needleShadow:SetRotation(r)
  end

  function m:SetQuip(text)
    self.quip:SetText(text or "")
  end

  function m:SetShake(dx, dy, rot)
    rig:ClearAllPoints()
    rig:SetPoint("TOPLEFT", dx or 0, dy or 0)
    self.pile:SetRotation(rot or 0)
  end

  function m:SetTray(kind, p, alpha)
    if not kind then
      self.trayCap:Hide()
      return
    end
    self.trayCap:SetTexture(R.Tex("capsule_" .. kind .. "_sm"))
    center(self.trayCap, rig, TRAY_X, EXIT_Y + (TRAY_Y - EXIT_Y) * (p or 1))
    self.trayCap:SetAlpha(alpha or 1)
    self.trayCap:Show()
  end

  -- Lights: at rest bank A is lit and still (nothing runs while the machine waits); running, the two banks chase
  -- fast and the sign glows. The minimal animation setting keeps them still.
  m.lightT, m.running, m.hintOn = 0, false, false
  local function paintLights(self)
    local still = W.AnimSpeed() <= 0
    local phase = (self.running and not still) and (math.floor(self.lightT / 0.09) % 2) or 0
    self.lightsA:SetShown(self.running or phase == 0)
    self.lightsB:SetShown(phase == 1 or (self.running and still))
    self.signGlow:SetAlpha(self.running and (0.65 + (still and 0 or 0.35 * sin(self.lightT * 14))) or 0)
    self.knobGlow:SetShown(self.hintOn)
    self.knobGlow:SetAlpha(0.85)
  end
  m.paintLights = paintLights

  function m:SetRunning(on)
    self.running = on and true or false
    paintLights(self)
    if self.running then self:Wake() end
  end

  function m:SetHintGlow(on)
    self.hintOn = on and true or false
    paintLights(self)
  end

  ---------------------------------------------------------------------------------------------- the crank

  -- The hit area covers the knob's whole half-turn, and never the dial.
  local hit = CreateFrame("Button", nil, m)
  hit:SetFrameLevel(base + 6)
  hit:SetPoint("TOPLEFT", m, "TOPLEFT", 352 * S, -340 * S)
  hit:SetSize(150 * S, 224 * S)
  hit:RegisterForClicks("LeftButtonUp")
  m.crankHit = hit
  W.Tooltip.Attach(hit, function()
    if m.locked or not m.canPull then return nil end
    local ok, why = m.canPull()
    if ok then return "The crank", "Pull it down to draw. A click pulls it for you." end
    return "The crank", { { why or "It will not turn right now.", "dim" } }
  end)

  -- Cursor in machine texels.
  local function cursor()
    local left, top = m:GetLeft(), m:GetTop()
    if not left or not top then return nil end
    local cx, cy = GetCursorPosition()
    local s = m:GetEffectiveScale()
    return (cx / s - left) / S, (top - cy / s) / S
  end
  -- The crank's angle for a cursor point: clockwise from straight up, 0..pi on the hub's right. On the left side
  -- it stays at whichever end is nearer.
  local function angleAt(x, y)
    local dx, up = x - HUB_X, HUB_Y - y
    local a = atan2(dx, up)
    if a < 0 then a = (up >= 0) and 0 or pi end
    return a
  end

  local drag
  local function finishDrag(released)
    local d = drag
    drag = nil
    if not d then return end
    if released and d.moved < 3 and (m.crankT or 0) < 0.15 then
      if m.onPull then m.onPull("click") end
      return
    end
    if released and (m.crankT or 0) >= 0.85 then
      if m.onPull then m.onPull("drag") end
      return
    end
    -- Short of the bottom: it springs back.
    local from = m.crankT or 0
    if from > 0 then
      W.Animate(m.springDriver, 0.28, function(p) m:SetCrank(from * (1 - W.EaseOut(p))) end)
    end
  end
  m.springDriver = CreateFrame("Frame", nil, m)

  hit:SetScript("OnMouseDown", function(_, button)
    if button ~= "LeftButton" or m.locked then return end
    local ok, why = true, nil
    if m.canPull then ok, why = m.canPull() end
    if not ok then
      if m.onRefuse then m.onRefuse(why) end
      return
    end
    local x, y = cursor()
    if not x then return end
    W.StopAnimations(m.springDriver)
    drag = { a0 = angleAt(x, y), t0 = m.crankT or 0, x = x, y = y, moved = 0 }
    m:Wake()
  end)
  hit:SetScript("OnMouseUp", function(_, button)
    if button == "LeftButton" and drag then finishDrag(true) end
  end)

  local function sampleDrag()
    if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
      finishDrag(true)
      return
    end
    local x, y = cursor()
    if not x then return end
    drag.moved = math.max(drag.moved, math.abs(x - drag.x) * S + math.abs(y - drag.y) * S)
    if drag.moved < 3 then return end
    m:SetCrank(drag.t0 + (angleAt(x, y) - drag.a0) / pi)
  end

  -- One driver for the running lights and a drag in progress; it stops itself when neither is on.
  local function onUpdate(self, elapsed)
    self.lightT = self.lightT + elapsed
    if self.running then paintLights(self) end
    if drag then sampleDrag() end
    if not (drag or self.running) then self:SetScript("OnUpdate", nil) end
  end
  function m:Wake()
    self:SetScript("OnUpdate", onUpdate)
  end
  -- A close or combat hide mid-drag: the crank springs back, nothing is pulled.
  m:SetScript("OnHide", function(self)
    drag = nil
    W.StopAnimations(self.springDriver)
    if not self.locked then self:SetCrank(0) end
  end)

  function m:CancelDrag()
    drag = nil
  end
  function m:Dragging()
    return drag ~= nil
  end

  -- The dial explains the guarantee in words.
  local dialHit = CreateFrame("Frame", nil, m)
  dialHit:SetFrameLevel(base + 6)
  dialHit:SetSize(84 * S, 84 * S)
  dialHit:SetPoint("CENTER", m, "TOPLEFT", DIAL_X * S, -DIAL_Y * S)
  dialHit:EnableMouse(true)
  m.dialHit = dialHit
  W.Tooltip.Attach(dialHit, function()
    if m.dialTip then return m.dialTip() end
    return nil
  end)

  m:SetCrank(0)
  m:SetDial(0)
  m:SetShake(0, 0, 0)
  paintLights(m)
  return m
end
