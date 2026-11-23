local ADDON, ns = ...
-- Recruit > Draw (#55): the show after a pull. The draw is already committed (and kept in profile.draws.reveal)
-- when it starts; nothing here changes the result. One timeline, about 3 s (about 5 s for a 3-star):
--   1. the crank clunks down and springs back, the machine whirrs and shakes, a capsule rolls into the tray;
--   2. the stage comes down over the machine and the capsule comes up large: silver for a 2-star, gold for a
--      3-star. A teased 3-star (Draws.teases) starts silver, shakes and turns gold. A silver capsule never shakes.
--   3. pop: the halves fly apart, light rays, the creature steps out (its model, or the portrait fallback) and roars;
--   4. the name, then the stars land one at a time, then NEW! (a new creature) or what a duplicate gave;
--   5. the buttons last: "Back to the machine" and "Done".
-- Every path ends in PaintFinal: watching, a click that skips (W.Timeline:Finish), the minimal animation setting
-- and a show reopened after a close or /reload all show the same last frame. Sounds and the roar only play while
-- the show runs live, never from a skip.
--
--   local s = R.CreateShow(screen, panel, machine)
--   s:Play(res, how)   how = "drag" (the crank is down already) | "click" (the machine pulls it)
--   s:Final(res)       the last frame at once (a reopened show)
--   s:Stop()           abandons it (the record stays: the next open shows the last frame)
--   s.onBack(), s.onDone()
local W = ns.Widgets
local Theme = ns.Theme
local R = ns.RecruitUI
local layer = R.layer
local rad = math.pi / 180
local sin = math.sin

-- Stage geometry in UI units, inside the machine panel (the approved drafts at 1.24 px per unit).
local FLOOR = 372              -- the stage's floor line (72% of its height)
local CAP_Y = FLOOR - 97       -- the big capsule's centre
local REV_Y = 211              -- the creature, rays and halves
local CAP_SIZE = 177
local STAR_SIZE, STAR_GAP = 30, 32
local HALF_SIZE = 128
local TOP_END = { x = -121, y = -97, rot = 32 * rad }      -- the lid flies up and left, turning anticlockwise
local BOTTOM_END = { x = 123, y = 56, rot = -26 * rad }    -- the cup down and right, clockwise
local CAP_SPARKS = { { -84, -53, 0.9 }, { 74, -81, 0.6 }, { 87, 27, 0.75 }, { -68, 61, 0.5 } }
local REV_SPARKS = { { -89, -32, 1.0 }, { 97, -73, 0.7 }, { 77, 89, 0.6 }, { -105, 65, 0.8 }, { 16, -113, 0.55 } }
local COLORS = {
  gold = { glow = { 1, 0.89, 0.59 }, rays = { 1, 0.77, 0.31 }, spark = { 1, 0.93, 0.67 } },
  silver = { glow = { 0.71, 0.84, 1 }, rays = { 0.72, 0.84, 1 }, spark = { 0.85, 0.92, 1 } },
}
R.SHOW_ROAR = { "BattleRoar", "EmoteRoar", "Attack1H" }

local function lerp(a, b, p) return a + (b - a) * p end
local function tint(t, c, a)
  t:SetVertexColor(c[1], c[2], c[3])
  if a then t:SetAlpha(a) end
end

function R.CreateShow(screen, panel, machine)
  local s = CreateFrame("Button", nil, screen)
  s:SetAllPoints(screen)
  s:SetFrameLevel(screen:GetFrameLevel() + 30)
  s:RegisterForClicks("LeftButtonUp")
  s:Hide()
  s.machine = machine

  -- The stage covers the machine panel (2 units inside its border).
  local st = CreateFrame("Frame", nil, s)
  st:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, -2)
  st:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -2, 2)
  st:SetFrameLevel(s:GetFrameLevel() + 1)
  s.stage = st
  s.backdrop = st:CreateTexture(nil, "BACKGROUND", nil, 0)
  s.backdrop:SetTexture(R.Tex("stage"))
  s.backdrop:SetAllPoints(st)
  local W0 = panel:GetWidth() - 4
  local CX = W0 / 2
  local function place(t, x, y)  -- centre at (CX + x, y) from the stage's top
    t:ClearAllPoints()
    t:SetPoint("CENTER", st, "TOPLEFT", CX + x, -y)
  end
  s.place = place

  s.rays = layer(st, "rays", 1, 1, "BACKGROUND", 2, "ADD")
  s.glow = layer(st, "glow", 1, 1, "BACKGROUND", 3, "ADD")
  s.shadow = layer(st, "glow", 1, 1, "BACKGROUND", 4)
  s.shadow:SetVertexColor(0, 0, 0)
  s.shadow:SetSize(170, 34)
  place(s.shadow, 0, FLOOR + 29)

  -- The capsule and its halves on their own level, over the creature's frame.
  local capF = CreateFrame("Frame", nil, st)
  capF:SetAllPoints(st)
  capF:SetFrameLevel(st:GetFrameLevel() + 3)
  s.capsule = layer(capF, "capsule_silver", 1, 1, "ARTWORK", 0)
  s.top = layer(capF, "capsule_gold_top", 1, 1, "ARTWORK", 1)
  s.bottom = layer(capF, "capsule_gold_bottom", 1, 1, "ARTWORK", 1)
  s.top:SetSize(HALF_SIZE, HALF_SIZE)
  s.bottom:SetSize(HALF_SIZE, HALF_SIZE)
  s.sparks = {}
  for i = 1, #REV_SPARKS do
    s.sparks[i] = layer(capF, "sparkle", 1, 1, "OVERLAY", 0, "ADD")
  end

  -- The creature: a model standing on the floor line, or its portrait centred on the rays.
  s.model = ns.Models.Create(st, 260, 300, { portraitSize = 137, portraitOffsetY = FLOOR + 6 - REV_Y - 68, camScale = 1.25 })
  s.model.frame:SetPoint("BOTTOM", st, "TOPLEFT", CX, -(FLOOR + 6))
  s.model.frame:SetFrameLevel(st:GetFrameLevel() + 2)

  -- The texts, stars, banner and buttons over everything.
  local topF = CreateFrame("Frame", nil, st)
  topF:SetAllPoints(st)
  topF:SetFrameLevel(st:GetFrameLevel() + 5)
  s.head = W.Text(topF, "normal", nil, "goldBright")
  s.head:SetPoint("CENTER", st, "TOPLEFT", CX, -74)
  s.name = W.Text(topF, "title", nil, "gold")
  s.name:SetPoint("CENTER", st, "TOPLEFT", CX, -(FLOOR + 32))
  s.name:SetWidth(W0 - 20)
  if s.name.SetWordWrap then s.name:SetWordWrap(false) end
  s.stars = {}
  for i = 1, 4 do
    local t = layer(topF, "star", 1, 1, "ARTWORK", 0)
    s.stars[i] = t
  end
  -- What a duplicate gave (up to three lines: "You own it already.", the skill line, an awakening).
  s.result = W.TextBlock(topF, "highlight", W0 - 40, Theme.LINE * 3 + 4, "text")
  s.result:SetPoint("TOP", st, "TOPLEFT", CX, -(FLOOR + 86))
  s.result:SetJustifyH("CENTER")
  s.banner = layer(topF, "new_banner", 1, 1, "OVERLAY", 1)

  s.again = W.Button(s, {
    text = "Back to the machine", style = "primary", height = 31,
    tooltip = "Back to the machine", tooltipBody = "Gizzik's machine, ready for another pull.",
    onClick = function() if s.onBack then s.onBack() end end,
  })
  s.done = W.Button(s, {
    text = "Done", style = "quiet", height = 31,
    tooltip = "Done", tooltipBody = "Back to the dungeons.",
    onClick = function() if s.onDone then s.onDone() end end,
  })
  s.again:SetFrameLevel(st:GetFrameLevel() + 8)
  s.done:SetFrameLevel(st:GetFrameLevel() + 8)

  s.timeline = W.Timeline(s)
  -- A click anywhere skips to the last frame, quietly.
  s:SetScript("OnClick", function(self)
    if not self.timeline:IsPlaying() then return end
    self.live = false
    self.timeline:Finish()
  end)

  local function sfx(key)
    if s.live then W.Sound(key) end
  end

  ------------------------------------------------------------------------------------------------ painting

  local function setStars(n, shown)
    for i = 1, 4 do
      local t = s.stars[i]
      t:SetShown(i <= shown)
      t:SetSize(STAR_SIZE, STAR_SIZE)
      t:SetAlpha(1)
      place(t, (i - (n + 1) / 2) * STAR_GAP, FLOOR + 66)
    end
  end

  local function setCapsule(kind, size, rot, alpha, dx)
    s.capsule:SetTexture(R.Tex("capsule_" .. kind))
    s.capsule:SetSize(size, size)
    s.capsule:SetRotation(rot or 0)
    s.capsule:SetAlpha(alpha or 1)
    place(s.capsule, dx or 0, CAP_Y)
    s.capsule:Show()
  end

  local function setRays(kind, size, alpha, rot, y)
    tint(s.rays, COLORS[kind].rays, alpha)
    s.rays:SetSize(size, size)
    s.rays:SetRotation(rot or 0)
    place(s.rays, 0, y)
  end

  local function setGlow(kind, size, alpha, y)
    tint(s.glow, COLORS[kind].glow, alpha)
    s.glow:SetSize(size, size)
    place(s.glow, 0, y)
  end

  local function setSparks(kind, list, y, alpha)
    for i, t in ipairs(s.sparks) do
      local sp = list[i]
      if sp then
        local size = 64 * sp[3] / 1.24
        t:SetSize(size, size)
        tint(t, COLORS[kind].spark, alpha)
        place(t, sp[1], y + sp[2])
        t:Show()
      else
        t:Hide()
      end
    end
  end

  local function setHalves(kind, p, alpha)
    s.top:SetTexture(R.Tex("capsule_" .. kind .. "_top"))
    s.bottom:SetTexture(R.Tex("capsule_" .. kind .. "_bottom"))
    place(s.top, TOP_END.x * p, lerp(CAP_Y, REV_Y, p) + TOP_END.y * p)
    place(s.bottom, BOTTOM_END.x * p, lerp(CAP_Y, REV_Y, p) + BOTTOM_END.y * p)
    s.top:SetRotation(TOP_END.rot * p)
    s.bottom:SetRotation(BOTTOM_END.rot * p)
    s.top:SetAlpha(alpha or 1)
    s.bottom:SetAlpha(alpha or 1)
    s.top:Show()
    s.bottom:Show()
  end

  local function resultText(res)
    if not res.duplicate then return "" end
    local text = "You own it already.\n" .. (res.text or "")
    if res.awakenText then text = text .. "\n" .. res.awakenText end
    return text
  end

  -- The texts and the creature for a result, all hidden: the timeline or PaintFinal shows them.
  local function prepare(res)
    s.res = res
    local kind = res.rarity >= 3 and "gold" or "silver"
    s.kind = kind
    s.head:SetText(res.pity and "A certain 3-star!" or "")
    s.name:SetText(res.name or "")
    Theme.SetColor(s.name, res.rarity >= 3 and "goldBright" or "gold")
    s.result:SetText(resultText(res))
    s.model:SetCreature(res.asset or res.key, res.icon)
    s.model:SetAlpha(0)
    -- Hidden, not only transparent, until the pop: a model frame may not honour alpha in every client.
    s.model.frame:Hide()
    s.head:SetAlpha(0)
    s.name:SetAlpha(0)
    s.result:SetAlpha(0)
    s.banner:Hide()
    s.top:Hide()
    s.bottom:Hide()
    s.capsule:Hide()
    s.rays:SetAlpha(0)
    s.glow:SetAlpha(0)
    s.shadow:SetAlpha(0)
    setSparks(kind, CAP_SPARKS, CAP_Y, 0)
    setStars(res.rarity, 0)
    s.again:Hide()
    s.done:Hide()
  end

  -- The buttons sit where the machine's Turn and Pool buttons are (the screen hands over their places).
  function s:PlaceButtons(left, right)
    self.again:ClearAllPoints()
    self.again:SetAllPoints(left)
    self.done:ClearAllPoints()
    self.done:SetAllPoints(right)
  end

  -- The last frame: the creature out, rays, halves, name, stars, NEW! or the duplicate's line, buttons.
  function s:PaintFinal()
    local res = self.res
    if not res then return end
    local kind = self.kind
    local m = self.machine
    m:SetCrank(0)
    m:SetShake(0, 0, 0)
    m:SetRunning(false)
    m:SetTray(nil)
    st:SetAlpha(1)
    st:Show()
    self.capsule:Hide()
    setRays(kind, kind == "gold" and 475 or 420, kind == "gold" and 0.85 or 0.6, -14 * rad, REV_Y)
    setGlow(kind, 454, 0.85, REV_Y)
    self.shadow:SetAlpha(0)
    setHalves(kind, 1, 1)
    setSparks(kind, REV_SPARKS, REV_Y, 1)
    self.model.frame:Show()
    self.model:SetAlpha(1)
    self.head:SetAlpha(1)
    self.name:SetAlpha(1)
    setStars(res.rarity, res.rarity)
    self.banner:SetSize(165, 83)
    self.banner:SetAlpha(1)
    place(self.banner, 84, REV_Y - 74)
    self.banner:SetShown(not res.duplicate)
    self.result:SetAlpha(1)
    self.again:SetAlpha(1)
    self.done:SetAlpha(1)
    self.again:Show()
    self.done:Show()
  end

  ------------------------------------------------------------------------------------------------ the timeline

  function s:Play(res, how)
    self.timeline:Stop()
    prepare(res)
    self:Show()
    local m = self.machine
    local tl = self.timeline
    local quiet = W.AnimSpeed() <= 0
    self.live = not quiet
    if quiet then
      -- Minimal: the result card at once, with one sound for it.
      W.Sound(res.rarity >= 3 and "prizeFanfare" or "prizePop")
      self:PaintFinal()
      return
    end
    st:SetAlpha(0)
    local gold = res.rarity >= 3
    local tease = gold and res.tease
    local startKind = (gold and not tease) and "gold" or "silver"
    local kind = self.kind

    -- 1. The crank, the machine, the tray.
    local t0 = m.crankT or 0
    local down = how == "click" and 0.25 or 0.08
    tl:Add(0, down, function(p) m:SetCrank(lerp(t0, 1, W.EaseOut(p))) end)
    tl:Add(down, 0, function() sfx("prizeLever") end)
    tl:Add(down + 0.05, 0.35, function(p) m:SetCrank(1 - W.EaseOut(p)) end)
    tl:Add(0.3, 1.0, function(p)
      if p == 0 or p < 1 then
        if not m.running then
          m:SetRunning(true)
          sfx("prizeWhirr")
        end
        local env = sin(math.pi * p)
        local t = p * 1.0
        m:SetShake(env * 1.6 * sin(t * 55), env * 0.8 * sin(t * 43), env * 0.05 * sin(t * 31))
      else
        m:SetRunning(false)
        m:SetShake(0, 0, 0)
      end
    end)
    tl:Add(1.0, 0.3, function(p)
      -- It falls from under the chute flap, faster as it goes, with a little bounce at the end.
      local q = p < 0.8 and (p / 0.8) ^ 2 or 1 - 0.06 * sin((p - 0.8) / 0.2 * math.pi)
      m:SetTray(startKind, q, math.min(1, p * 4))
    end)
    tl:Add(1.3, 0, function() sfx("prizeLand") end)

    -- 2. The stage and the big capsule.
    tl:Add(1.4, 0.2, function(p) st:SetAlpha(p) end)
    tl:Add(1.45, 0.35, function(p)
      local e = W.EaseBack(p)
      setCapsule(startKind, CAP_SIZE * lerp(0.4, 1, e), 8 * rad, math.min(1, p * 3))
      setGlow(startKind, 351, 0.7 * p, CAP_Y)
      self.shadow:SetAlpha(0.85 * p)
      setSparks(startKind, CAP_SPARKS, CAP_Y, p)
      if startKind == "gold" then setRays("gold", 413, 0.5 * p, -8 * rad, CAP_Y) end
    end)
    local function wobble(start, dur, a0, a1)
      tl:Add(start, dur, function(p)
        local amp = lerp(a0, a1, p) * (p < 1 and 1 or 0)
        local t = p * dur
        setCapsule(self.capKind or startKind, CAP_SIZE, 8 * rad + amp * sin(t * 38), 1, amp * 14 * sin(t * 23))
      end)
    end
    local pop = 2.0
    self.capKind = startKind
    if tease then
      wobble(1.95, 0.8, 0.04, 0.22)
      tl:Add(2.75, 0.25, function(p)
        -- Silver turns gold under a flash.
        self.capKind = "gold"
        setCapsule("gold", CAP_SIZE, 8 * rad, 1)
        setGlow("gold", lerp(450, 351, p), lerp(1, 0.7, p), CAP_Y)
        setSparks("gold", CAP_SPARKS, CAP_Y, 1)
        setRays("gold", 413, 0.5 * p, -8 * rad, CAP_Y)
        if p == 0 then sfx("prizeLand") end
      end)
      wobble(2.95, 0.4, 0.12, 0.2)
      pop = 3.45
    elseif gold then
      wobble(1.9, 0.6, 0.05, 0.2)
      pop = 2.6
    end

    -- 3. Pop: halves, rays, the creature.
    tl:Add(pop, 0, function()
      sfx("prizePop")
      if gold then sfx("prizeFanfare") end
    end)
    tl:Add(pop, 0.14, function(p)
      setCapsule(kind, CAP_SIZE * lerp(1, 1.15, p), 8 * rad, 1 - p)
      setGlow(kind, lerp(351, 520, p), lerp(0.8, 1, p), CAP_Y)
      if p >= 1 then self.capsule:Hide() end
    end)
    tl:Add(pop, 0.55, function(p)
      local e = W.EaseOut(p)
      setHalves(kind, e, 1)
      self.shadow:SetAlpha(0.85 * (1 - p))
      setRays(kind, lerp(250, kind == "gold" and 475 or 420, e), lerp(0.2, kind == "gold" and 0.85 or 0.6, e),
        lerp(-6, -14, e) * rad, lerp(CAP_Y, REV_Y, e))
      setGlow(kind, lerp(520, 454, e), lerp(1, 0.85, e), lerp(CAP_Y, REV_Y, e))
      setSparks(kind, REV_SPARKS, REV_Y, e)
    end)
    tl:Add(pop + 0.05, 0.4, function(p)
      self.model.frame:Show()
      self.model:SetAlpha(p)
    end)
    tl:Add(pop + 0.25, 0, function()
      if self.live then self.model:PlayFirst(R.SHOW_ROAR) end
    end)

    -- 4. The name, the stars one at a time, then NEW! or the duplicate's line.
    tl:Add(pop + 0.4, 0.25, function(p)
      self.head:SetAlpha(p)
      self.name:SetAlpha(p)
    end)
    local starAt = pop + 0.55
    for k = 1, res.rarity do
      tl:Add(starAt + (k - 1) * 0.15, 0.2, function(p)
        local t = self.stars[k]
        t:Show()
        t:SetSize(STAR_SIZE * (2 - W.EaseOut(p)), STAR_SIZE * (2 - W.EaseOut(p)))
        t:SetAlpha(math.min(1, p * 2))
        if p == 0 then sfx("click") end
      end)
    end
    local after = starAt + res.rarity * 0.15 + 0.05
    tl:Add(after, 0.25, function(p)
      if res.duplicate then
        self.result:SetAlpha(p)
      else
        self.banner:Show()
        local e = W.EaseBack(p)
        self.banner:SetSize(165 * lerp(0.4, 1, e), 83 * lerp(0.4, 1, e))
        self.banner:SetAlpha(math.min(1, p * 2))
        place(self.banner, 84, REV_Y - 74)
      end
    end)

    -- 5. The buttons last: a click meant to skip never lands on one.
    tl:Add(after + 0.25, 0.2, function(p)
      self.again:Show()
      self.done:Show()
      self.again:SetAlpha(p)
      self.done:SetAlpha(p)
    end)
    tl:Add(after + 0.45, 0, function() self:PaintFinal() end)
    tl:Play(function() self.live = false end)
  end

  function s:Final(res)
    self.timeline:Stop()
    prepare(res)
    self.live = false
    self:Show()
    self:PaintFinal()
  end

  function s:Stop()
    self.timeline:Stop()
    self.live = false
    self.res = nil
    self:Hide()
    local m = self.machine
    m:SetRunning(false)
    m:SetShake(0, 0, 0)
    m:SetTray(nil)
    m:SetCrank(0)
  end

  return s
end
