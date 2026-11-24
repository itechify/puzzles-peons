local ADDON, ns = ...
-- Battle screen: the effects layer (floating numbers, bursts, projectiles, banners, shake) and layout helpers.
local BU = ns.BattleUI
local Battle = ns.Screens.battle
local min = math.min
local max = math.max
local abs = math.abs
local sin = math.sin
local pi = math.pi
local FONT = BU.FONT
local MIN_FONT = BU.MIN_FONT
local CW = BU.CW
local STAGE_Y = BU.STAGE_Y
local STAGE_H = BU.STAGE_H
local CARD_W = BU.CARD_W
local TEAM_Y = BU.TEAM_Y
local HP_Y = BU.HP_Y
local HP_H = BU.HP_H
local BOARD_Y = BU.BOARD_Y
local S
BU.onState(function(s) S = s end)
local outQuad = BU.outQuad
local outBack = BU.outBack
local text = BU.text
local solid = BU.solid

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
  bbg:SetSize(CW * 1.2, 104)
  local bt = text(b, 26, "THICKOUTLINE")
  bt:SetPoint("CENTER", 0, 4)
  -- The subline ("x1.25 combo") on its own dark strip, so it reads over bright orbs.
  local bs = text(b, 14, "THICKOUTLINE")
  bs:SetPoint("TOP", bt, "BOTTOM", 0, -3)
  bs:SetTextColor(1, 0.93, 0.72)
  local sback = solid(b, "BORDER", 0, 0, 0, 0.6)
  sback:SetPoint("TOPLEFT", bs, "TOPLEFT", -8, 2)
  sback:SetPoint("BOTTOMRIGHT", bs, "BOTTOMRIGHT", 8, -2)
  b.text, b.sub, b.subBack = bt, bs, sback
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

-- Floating number/text at (x, y) in content pixels (y down). style: { size, r, g, b, rise, hold, tag, tagColor,
-- tagSide, delay, box, lanes }. Returns the text's frame.
-- box = { left, right, top, bottom }: the text stays inside it for its whole life. It pops gently (no 1.2
-- overshoot), shrinks when its widest moment would not fit between left and right, slides sideways to stay
-- inside, and starts low enough that its rise never takes it above top (Revision 6: enemy names stay readable).
-- lanes (with a box): a list shared by the texts in one area. Each text reserves the rows it moves through and
-- takes the first free place from the top down (fromBottom: from the bottom up), so two texts never overlap.
-- When no row is free, the texts in the way finish at once (an older label gives its row to the newer one).
-- avoid (with lanes): another such list whose rows this text also keeps out of (hit numbers and callouts each
-- have their own lanes and avoid the other's). prefTop: where the search starts (default: the box's edge).
-- yields: when the only free place overlaps an `avoid` text, that text fades out at once (a callout makes a
-- hit number give way; hit numbers never push a callout: with no room beside the callouts, a hit stays hidden).
-- merge (with lanes): a key. While a text with the same key is still showing in these lanes, that text takes
-- the new string and pops again in its row instead of a second text appearing (running totals). Give every
-- text of one key the same size and tag side, so it fits the row it reserved.
-- A text without a box aimed at the team HP row (hpCenter's y, give or take) goes to the HP lane (hpText).
local BOX_PEAK = 1.02   -- the boxed pop: 0.8 -> 1.02 -> 1
local BOX_FLOOR = 0.7   -- never shrink a boxed text below this
local HP_ROW_LO, HP_ROW_HI = HP_Y - 16, HP_Y + HP_H + 4

local function measure(fs)
  local w = fs.GetStringWidth and fs:GetStringWidth() or 0
  local h = fs.GetStringHeight and fs:GetStringHeight() or 0
  return w or 0, h or 0
end

local function setContent(f, str, style, size)
  f.text:SetFont(FONT, size, "THICKOUTLINE")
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
  -- style.back: a dark plate behind the text (the team row's texts sit over the busy card strip: for the second
  -- they show, they cover the footers under them instead of mixing with them).
  if style.back then
    local tw, th = f.text:GetStringWidth() or 0, f.text:GetStringHeight() or 0
    local gw = (style.tag and style.tagSide == "left") and ((f.tag:GetStringWidth() or 0) + 3) or 0
    f.back:ClearAllPoints()
    f.back:SetPoint("CENTER", f.text, "CENTER", -gw / 2, 0)
    f.back:SetSize(tw + gw + 12, max(th, size) + 4)
    f.back:Show()
  else
    f.back:Hide()
  end
end

-- Extents around the text's centre (the frame's anchor), at scale 1.
local function extents(f, style, size)
  local tw, th = measure(f.text)
  if th <= 0 then th = size end
  local left, right, up, down = tw / 2, tw / 2, th / 2, th / 2
  if style.tag then
    local gw, gh = measure(f.tag)
    if style.tagSide == "left" then left = left + 3 + gw else up = up + gh - 2 end
  end
  return left, right, up, down
end

-- Fits a boxed text: its scale k and its x inside the box.
local function fitBox(box, x, left, right)
  local k = 1
  local room = box.right - box.left
  if (left + right) * BOX_PEAK > room then k = max(BOX_FLOOR, room / ((left + right) * BOX_PEAK)) end
  local m = BOX_PEAK * k
  local lo, hi = box.left + left * m, box.right - right * m
  if lo <= hi then x = min(hi, max(lo, x)) else x = (box.left + box.right) / 2 + (left - right) * m / 2 end
  return k, x
end

-- Plays a text's life: pop, hold, fade, rising by `rise`. again = a merged text popping a second time (it
-- stays opaque). The done callback frees the frame and its lane.
local function animate(f, x, y, rise, hold, k, boxed, lane, lanes, delay, again)
  local s = S
  if f.tween then f.tween.dead = true end
  if not again then f:SetAlpha(0) end
  f:Show()
  local life = 0.18 + hold + 0.3
  local w
  w = s.tw:Add(life, function(p)
    local t = p * life
    local sc, a
    if t < 0.18 then
      local q = t / 0.18
      sc = boxed and (0.8 + 0.2 * outBack(q)) or (0.6 + 0.6 * outBack(q))
      a = again and 1 or q
    else
      sc = boxed and 1 or (1.2 - min(0.2, (t - 0.18) * 1.2))
      a = (t < 0.18 + hold) and 1 or max(0, 1 - (t - 0.18 - hold) / 0.3)
    end
    f:SetAlpha(f.gone and 0 or a)
    placeScaled(f, x, y - rise * outQuad(p), sc * k)
  end, function()
    if f.tween == w then f.tween = nil end
    f:Hide()
    f:ClearAllPoints()
    if s.floatsUp then s.floatsUp[f] = nil end
    s.fxText[#s.fxText + 1] = f
    if lane and lanes then
      for i = #lanes, 1, -1 do
        if lanes[i] == lane then table.remove(lanes, i) end
      end
      -- A hint that waited for this label may show now (Hints.lua).
      if #lanes == 0 and BU.onFloatDone then BU.onFloatDone() end
    end
  end, delay, true)
  f.tween = w
end

local hpText   -- below: the team HP row's lane

local function floatText(str, x, y, style)
  local s = S
  style = style or {}
  if not style.box and y >= HP_ROW_LO and y <= HP_ROW_HI then return hpText(str, style, x) end
  local size = max(MIN_FONT, style.size or 20)
  local rise = style.rise or 26
  local hold = style.hold or 0.5
  local box = style.box
  -- A running total: the text already showing under this key takes the new string.
  if style.merge and style.lanes and box then
    for _, r in ipairs(style.lanes) do
      local g = r.f
      if r.key == style.merge and g.useId == r.id and g:IsShown() and not g.gone then
        setContent(g, str, style, size)
        local left, right, up = extents(g, style, size)
        local k, nx = fitBox(box, g.askX or x, left, right)   -- it stays where it first showed
        animate(g, nx, r.top + rise + up * BOX_PEAK * k, rise, hold, k, true, r, style.lanes, nil, true)
        return g
      end
    end
  end
  local f = table.remove(s.fxText)
  if not f then
    f = CreateFrame("Frame", nil, s.fx)
    f:SetSize(10, 10)
    f.text = f:CreateFontString(nil, "OVERLAY")
    f.text:SetPoint("CENTER")
    f.tag = f:CreateFontString(nil, "OVERLAY")
    f.tag:SetPoint("BOTTOM", f.text, "TOP", 0, -2)
    f.back = solid(f, "BACKGROUND", 0.03, 0.02, 0.02, 0.78)
    f.back:Hide()
  end
  f:SetFrameLevel(s.fx:GetFrameLevel() + 2)
  f.useId = (f.useId or 0) + 1
  f.gone = nil
  setContent(f, str, style, size)
  local k, lane = 1, nil
  local hidden = false
  if box then
    local left, right, up, down = extents(f, style, size)
    k, x = fitBox(box, x, left, right)
    local m = BOX_PEAK * k
    local height = (up + down) * m + rise
    local up_ = style.fromBottom
    local edge = up_ and ((box.bottom or (box.top + height)) - height) or box.top
    local top = style.prefTop or edge
    if style.lanes then
      -- A lane whose text was dropped without finishing (its frame reused or hidden) is free again.
      local function prune(list)
        for j = #list, 1, -1 do
          local r = list[j]
          if r.f.useId ~= r.id or not r.f:IsShown() or r.f.gone then table.remove(list, j) end
        end
      end
      prune(style.lanes)
      if style.avoid then prune(style.avoid) end
      local function hits(t, r) return t < r.bottom and t + height > r.top end
      -- The first top position from `from` (down, or up with fromBottom) whose rows [top, top + height] none of
      -- `lists` is using.
      local function search(from, lists)
        local t = from
        local moved = true
        while moved do
          moved = false
          for _, list in ipairs(lists) do
            for _, r in ipairs(list) do
              if hits(t, r) then
                t = up_ and (r.top - 1 - height) or (r.bottom + 1)
                moved = true
              end
            end
          end
        end
        if t < box.top then return nil end
        if box.bottom and t + height > box.bottom then return nil end
        return t
      end
      -- Every text of `list` in the rows at t finishes now.
      local function clear(list, t)
        for _, r in ipairs(list) do
          if hits(t, r) then r.f.gone = true end
        end
      end
      local both = { style.lanes, style.avoid }
      local found = search(top, both) or search(edge, both)
      if not found then
        if style.yields and style.avoid then
          -- A callout outranks hit numbers: it keeps clear of the other callouts, and the hit numbers in the rows
          -- it takes fade out now.
          found = search(top, { style.lanes }) or search(edge, { style.lanes })
          if not found then
            -- Not even room among the callouts: the newest one takes the top row and the older ones there fade.
            found = edge
            clear(style.lanes, found)
          end
          clear(style.avoid, found)
        elseif style.avoid then
          -- A hit number keeps clear of the callouts; the older hit numbers in its way give it their row.
          found = search(top, { style.avoid }) or search(edge, { style.avoid })
          if found then clear(style.lanes, found) else hidden = true end
        else
          found = top
          clear(style.lanes, found)
        end
      end
      top = found or top
      if not hidden then
        lane = { top = top, bottom = top + height, f = f, id = f.useId, key = style.merge }
        style.lanes[#style.lanes + 1] = lane
      end
    end
    -- The rise ends with the text's top on `top`, never above it.
    y = max(y, top + rise + up * m)
  end
  f.gone = hidden or nil
  f.askX = x
  f.keepWalk = style.keepWalk
  s.floatsUp = s.floatsUp or {}
  s.floatsUp[f] = true
  animate(f, x, y, rise, hold, k, box ~= nil, lane, style.lanes, style.delay)
  return f
end

-- Every floating text still showing fades out now (the walk to the next floor leaves the old floor's numbers and
-- callouts behind, #59), except those shown with style.keepWalk.
local function clearFloats()
  for f in pairs(S.floatsUp or {}) do
    if not f.keepWalk then f.gone = true; f:SetAlpha(0) end
  end
end
BU.clearFloats = clearFloats

-- The team HP row's lane: numbers and words about the team (hits taken, heals, poison, "Veiled", "Cured") sit
-- just above the HP bar, over the card footers, stacking upward from the bar. The bar's own "738 / 1642" and
-- the board stay clear. A tag goes on the number's line. x defaults to the centre.
local HP_LANE_TOP = TEAM_Y + 2
function hpText(str, style, x)
  style = style or {}
  S.hpLanes = S.hpLanes or {}
  style.box = { left = 6, right = CW - 6, top = HP_LANE_TOP, bottom = HP_Y - 1 }
  style.lanes = S.hpLanes
  style.avoid = nil
  style.fromBottom = true
  style.back = true
  style.rise = min(style.rise or 8, 8)
  if style.tag and not style.tagSide then style.tagSide = "left" end
  return floatText(str, x or CW / 2, 0, style)
end

-- The callout area of enemy i: inside its column, under the name row and under the countdown badge and BOSS
-- tag beside it (Stage: name 3..18 px under the slot's top, badge 20..56), above the rule plates and HP bar.
local CALLOUT_TOP = 58
local CALLOUT_BOTTOM = 108
local function enemyBox(i)
  local slot = S.slots[i]
  local cx = slot and slot.cx or CW / 2
  local w = (slot and slot.GetWidth and slot:GetWidth()) or 130
  return { left = cx - w / 2 + 3, right = cx + w / 2 - 3, top = STAGE_Y + CALLOUT_TOP, bottom = STAGE_Y + CALLOUT_BOTTOM }
end

-- A label about enemy i (its action, "Ambush!", "ENRAGED!", a heal, a delay): in the enemy's callout area,
-- stacked under any label already showing there. x defaults to the enemy's centre.
local function enemyCallout(i, str, style, x)
  style = style or {}
  S.calloutLanes = S.calloutLanes or {}
  S.calloutLanes[i] = S.calloutLanes[i] or {}
  S.hitLanes = S.hitLanes or {}
  S.hitLanes[i] = S.hitLanes[i] or {}
  style.box = enemyBox(i)
  style.lanes = S.calloutLanes[i]
  style.avoid = S.hitLanes[i]
  style.yields = true
  if style.rise == nil then style.rise = 8 end
  local cx = (S.slots[i] and S.slots[i].cx) or CW / 2
  floatText(str, x or cx, style.box.top, style)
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

-- where = "board": over the middle of the board (the board is idle while a turn's attacks play), so the
-- stage's intents, plates and chips and the team HP row stay readable. A board banner is part of the turn: it
-- is gone once the presentation ends (its tween is not cosmetic, so FlushState finishes it) and the board is
-- free again. Default: low in the stage, and it may outlive the turn.
-- slam: the text drops in from 1.8x (the turn's combo total, #58) instead of the small pop.
local BOARD_BANNER_Y = BOARD_Y + 150
local function banner(str, sub, r, g, b, dur, where, slam)
  local bn = S.banner
  bn:ClearAllPoints()
  if where == "board" then
    bn:SetPoint("CENTER", S.inner, "TOPLEFT", CW / 2, -BOARD_BANNER_Y)
  else
    bn:SetPoint("CENTER", S.inner, "TOPLEFT", CW / 2, -(STAGE_Y + 172))
  end
  bn.text:SetText(str)
  bn.text:SetTextColor(r or 1, g or 0.85, b or 0.3)
  bn.sub:SetText(sub or "")
  bn.subBack:SetShown((sub or "") ~= "")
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
    local sc
    if slam then sc = t < 0.15 and (1.8 - 0.8 * outQuad(t / 0.15)) or 1
    else sc = t < 0.15 and (0.7 + 0.3 * outBack(t / 0.15)) or 1 end
    bn.text:SetScale(sc)
  end, function() bn:Hide() end, nil, where ~= "board")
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
  local w = (c.GetWidth and c:GetWidth()) or CARD_W   -- the card's own width (a team of six has narrower cards)
  if not w or w <= 0 then w = CARD_W end
  return c.baseX + w / 2, TEAM_Y + 34
end

local function hpCenter()
  return CW / 2, HP_Y + HP_H / 2
end


BU.buildFx = buildFx
BU.floatText = floatText
BU.hpText = hpText
BU.enemyCallout = enemyCallout

-- A hit number over enemy i (Present's landHit). Its own lane, separate from the callouts: it starts on its
-- attacker's row (the rightmost card's row just under the name row, slot 1 just over the HP bar) and moves down past any
-- callout or other hit number showing there, so "WEAK! 32" never covers "Bomb Toss". prefRow is that row's top.
-- Hits merge (style.merge): while the enemy's number is up, the next hit turns it into the running total, so
-- five attackers make one number that counts up, never five stacked ones.
local HIT_TOP, HIT_BOTTOM = 20, 140   -- slot 1's row holds a 24 pt "WEAK!" number with its rise
local function enemyHitText(i, str, style, prefRow)
  style = style or {}
  S.calloutLanes = S.calloutLanes or {}
  S.calloutLanes[i] = S.calloutLanes[i] or {}
  S.hitLanes = S.hitLanes or {}
  S.hitLanes[i] = S.hitLanes[i] or {}
  local b = enemyBox(i)
  style.box = { left = b.left, right = b.right, top = STAGE_Y + HIT_TOP, bottom = STAGE_Y + HIT_BOTTOM }
  style.lanes = S.hitLanes[i]
  style.avoid = S.calloutLanes[i]
  style.prefTop = prefRow
  local cx = (S.slots[i] and S.slots[i].cx) or CW / 2
  return floatText(str, style.x or cx, 0, style)
end
BU.enemyHitText = enemyHitText
BU.enemyBox = enemyBox
BU.burst = burst
BU.projectile = projectile
BU.banner = banner
BU.shake = shake
BU.slotLayout = slotLayout
BU.enemyCenter = enemyCenter
BU.cardCenter = cardCenter
BU.hpCenter = hpCenter
