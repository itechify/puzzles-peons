local ADDON, ns = ...
-- Battle screen: the team strip and the team HP bar.
local BU = ns.BattleUI
local Battle = ns.Screens.battle
local floor = math.floor
local max = math.max
local CW = BU.CW
local CARD_W = BU.CARD_W
local TEAM_Y = BU.TEAM_Y
local CARD_GAP = BU.CARD_GAP
local HELPER_GAP = BU.HELPER_GAP
local CARD_H = BU.CARD_H
local HP_Y = BU.HP_Y
local HP_H = BU.HP_H
local ACTION_ICON = BU.ACTION_ICON
local fmtInt = BU.fmtInt
local S
BU.onState(function(s) S = s end)
local orbColor = BU.orbColor
local creatureIcon = BU.creatureIcon
local tooltipShow = BU.tooltipShow
local tooltipHide = BU.tooltipHide
local text = BU.text
local solid = BU.solid
local newHpBar = BU.newHpBar
local newChips = BU.newChips

-- Chip icons of the team's cuts (#52): each has its own, so an unlabelled chip still says which it is. All four are
-- icons the addon already uses (the attack intent, Wither's own action, Scramble's own action, the Swift medal's watch).
ACTION_ICON.atkDown = "Interface\\Icons\\INV_Sword_04"
ACTION_ICON.rcvDown = "Interface\\Icons\\Spell_Shadow_ShadowMend"
ACTION_ICON.leaderSwap = "Interface\\Icons\\Spell_Nature_Sleep"
ACTION_ICON.skillDelay = "Interface\\Icons\\INV_Misc_PocketWatch_01"

local ATTR_NAME = { fire = "Fire", frost = "Frost", nature = "Nature", holy = "Holy", shadow = "Shadow" }
local function attrName(attr) return ATTR_NAME[attr] or tostring(attr or "") end

-- A member whose cooldown was pushed past its maximum (Skill Drain): how many turns over, else nil.
local function delayedBy(m)
  if not (m and m.active) then return nil end
  local over = (tonumber(m.cd) or 0) - (tonumber(m.cdMax) or 0)
  return (tonumber(m.cdMax) or 0) > 0 and over > 0 and over or nil
end

-- The attribute the team attacks as while a change runs (Shadow Shift, Kindle the Ranks): attr, turns left, how
-- many members, and whose change it is ("active": the team's own skill, "enemy", nil: an older run that does not
-- say). nil when nobody is changed.
local function teamAttrChange(vm)
  local attr, turns, n, source = nil, 0, 0, nil
  for _, m in ipairs(vm.team or {}) do
    local ch = m.attributeChange
    if type(ch) == "table" then
      n = n + 1
      attr = attr or m.attr
      source = source or ch.source
      if (tonumber(ch.turns) or 0) > turns then turns = ch.turns end
    end
  end
  if n == 0 then return nil end
  return attr, turns, n, source
end

-- A team of six (#62): Profile.ROW_SIZE places, the five own ones 2 px apart and the helper's after a wider gap.
-- Cards are indexed like run.team (card k shows member k, which is what every event's slot means); a card's place in
-- the row is its index, except that the helper always stands in the last place, also on a team with empty own slots.
local PLACES = (ns.Profile and ns.Profile.ROW_SIZE) or 6
BU.TEAM_PLACES = PLACES

-- The x of a place (1 to PLACES) in the strip.
local function placeX(place)
  local total = PLACES * CARD_W + (PLACES - 2) * CARD_GAP + HELPER_GAP
  local x0 = floor((CW - total) / 2)
  local x = x0 + (place - 1) * (CARD_W + CARD_GAP)
  if place == PLACES then x = x + HELPER_GAP - CARD_GAP end
  return x
end
BU.placeX = placeX

-- The place member k of the view's team stands in: the helper's is the last one, everyone else's its own index.
local function placeOf(vm, k)
  local m = vm and vm.team and vm.team[k]
  if m and m.helper then return PLACES end
  return math.min(k, PLACES)
end
BU.placeOf = placeOf

local function buildTeam(s)
  s.cards = {}
  for slotIdx = 1, PLACES do
    local c = CreateFrame("Button", nil, s.inner)
    c:SetSize(CARD_W, CARD_H)
    c:SetPoint("TOPLEFT", s.inner, "TOPLEFT", placeX(slotIdx), -TEAM_Y)
    c:RegisterForClicks("LeftButtonUp")
    c.slot = slotIdx
    c.baseX, c.baseY = placeX(slotIdx), -TEAM_Y
    local bg = solid(c, "BACKGROUND", 0.08, 0.07, 0.06, 0.9)
    bg:SetAllPoints()
    c.bg = bg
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
    -- Corners of the portrait: sub-attribute top-left, skill countdown top-right. The bottom edge holds one
    -- ribbon (READY or Bound), the middle the damage preview. Lead/Help and the level share the footer.
    local sub = c:CreateTexture(nil, "OVERLAY", nil, 1)
    sub:SetSize(14, 14)
    sub:SetPoint("TOPLEFT", border, "TOPLEFT", -2, 2)
    c.sub = sub
    local plusBg = solid(c, "OVERLAY", 0, 0, 0, 0.85)
    plusBg:SetSize(30, 12)
    plusBg:SetPoint("TOPLEFT", border, "TOPLEFT", 1, -14)
    c.plusBg = plusBg
    c.plusPoints = text(c, 11, "OUTLINE", "OVERLAY")
    c.plusPoints:SetPoint("CENTER", plusBg, "CENTER", 0, 0)
    c.plusPoints:SetTextColor(1, 0.88, 0.3)
    local lv = text(c, 11, "OUTLINE")
    lv:SetTextColor(0.85, 0.82, 0.75)
    c.level = lv
    local lead = text(c, 11, "OUTLINE")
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
    pill:SetSize(46, 13)
    pill:SetPoint("BOTTOM", border, "BOTTOM", 0, 2)
    pill:SetFrameLevel(c:GetFrameLevel() + 2)
    local pedge = solid(pill, "BACKGROUND", 0.45, 1, 0.35, 0.9)
    pedge:SetAllPoints()
    local pbg = solid(pill, "BORDER", 0.04, 0.3, 0.07, 0.95)
    pbg:SetPoint("TOPLEFT", 1, -1)
    pbg:SetPoint("BOTTOMRIGHT", -1, 1)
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
    -- Bound overlay: the portrait dims, and one ribbon on its bottom edge (where READY goes) says "Bound 2".
    local bound = solid(c, "OVERLAY", 0, 0, 0, 0.6, 3)
    bound:SetPoint("TOPLEFT", border, "TOPLEFT", 2, -2)
    bound:SetPoint("BOTTOMRIGHT", border, "BOTTOMRIGHT", -2, 2)
    c.boundShade = bound
    local boundBar = CreateFrame("Frame", nil, c)
    boundBar:SetSize(52, 14)
    boundBar:SetPoint("BOTTOM", border, "BOTTOM", 0, 2)
    boundBar:SetFrameLevel(c:GetFrameLevel() + 2)
    local bedge = solid(boundBar, "BACKGROUND", 0.9, 0.3, 0.25, 0.95)
    bedge:SetAllPoints()
    local bbg = solid(boundBar, "BORDER", 0.22, 0.03, 0.02, 0.95)
    bbg:SetPoint("TOPLEFT", 1, -1)
    bbg:SetPoint("BOTTOMRIGHT", -1, 1)
    boundBar:Hide()
    c.boundBar = boundBar
    local boundText = text(boundBar, 11, "OUTLINE")
    boundText:SetPoint("CENTER", boundBar, "CENTER", 0, 0)
    boundText:SetTextColor(1, 0.72, 0.66)
    c.boundText = boundText
    -- Damage preview (the member's real total for this turn, revealed as combos pop). 14 px since the cards are 62 wide
    -- (#62): a six-digit total still fits its own card.
    local prev = text(c, 14, "THICKOUTLINE")
    prev:SetPoint("CENTER", border, "CENTER", 0, 2)
    c.preview = prev

    c:SetScript("OnClick", function() Battle._onCardClick(slotIdx) end)
    c:SetScript("OnEnter", function(self) Battle._cardTooltip(self, slotIdx) end)
    c:SetScript("OnLeave", tooltipHide)
    c:Hide()
    s.cards[slotIdx] = c
  end
end

-- A dim frame in every place no member stands in, so a four-card team keeps its row even (the helper's place stays
-- dim when the run has no helper). It is a child of the team HP bar, so it shows and hides with the run's widgets, and
-- it takes no mouse.
local function buildEmptySlots(s)
  s.emptySlots = {}
  for place = 1, PLACES do
    local e = CreateFrame("Frame", nil, s.hp)
    e:SetSize(58, 58)
    e:SetPoint("TOPLEFT", s.inner, "TOPLEFT", placeX(place) + (CARD_W - 58) / 2, -TEAM_Y - 2)
    local edge = solid(e, "BACKGROUND", 0.32, 0.27, 0.2, 0.5)
    edge:SetAllPoints()
    local bg = solid(e, "BORDER", 0.05, 0.045, 0.04, 0.75)
    bg:SetPoint("TOPLEFT", 1, -1)
    bg:SetPoint("BOTTOMRIGHT", -1, 1)
    e:Hide()
    s.emptySlots[place] = e
  end
end

-- Shows the empty frame of every place no member of the view's team stands in.
local function refreshEmptySlots()
  if not S.emptySlots then return end
  local taken = {}
  for k in ipairs(S.vm and S.vm.team or {}) do taken[placeOf(S.vm, k)] = true end
  for place = 1, PLACES do S.emptySlots[place]:SetShown(not taken[place]) end
end

-- The footer: "Lead Lv12" (tag and level centred together), or the level alone.
local function layoutFooter(c)
  local lead, lv = c.lead, c.level
  lead:ClearAllPoints()
  lv:ClearAllPoints()
  if (lead:GetText() or "") == "" then
    lead:Hide()
    lv:SetPoint("BOTTOM", c, "BOTTOM", 0, 0)
    return
  end
  lead:Show()
  local wl = lead:GetStringWidth() or 0
  local wv = lv:GetStringWidth() or 0
  local x = max(1, floor((CARD_W - (wl + 4 + wv)) / 2 + 0.5))
  lead:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", x, 0)
  lv:SetPoint("LEFT", lead, "RIGHT", 4, 0)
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
  if s.cards then buildEmptySlots(s) end   -- the empty-slot frames hang off the bar (built after the cards)
end

local function refreshCard(slotIdx)
  local c = S.cards[slotIdx]
  if not c then return end
  local m = S.vm and S.vm.team[slotIdx]
  refreshEmptySlots()
  if not m then c:Hide() return end
  -- The card stands in its member's place (the helper's is the last one); every effect reads baseX.
  local x = placeX(placeOf(S.vm, slotIdx))
  if c.baseX ~= x then
    c.baseX = x
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", S.inner, "TOPLEFT", c.baseX, c.baseY)
  end
  -- A borrowed helper's card is set apart: a warmer backing behind the portrait.
  if m.helper then c.bg:SetColorTexture(0.16, 0.12, 0.05, 0.95) else c.bg:SetColorTexture(0.08, 0.07, 0.06, 0.9) end
  c:Show()
  c.icon:SetTexture(creatureIcon(m.key))
  local plus = ns.UI.Data.plusLabel(m)
  c.plusPoints:SetText(plus)
  c.plusPoints:SetShown(plus ~= "")
  c.plusBg:SetShown(plus ~= "")
  local r, g, b = orbColor(m.attr)
  c.border:SetColorTexture(r, g, b, 1)
  if m.sub then
    ns.OrbArt.Apply(c.sub, m.sub)
    c.sub:Show()
  else
    c.sub:Hide()
  end
  c.level:SetText("Lv" .. fmtInt(m.level or 1))
  local swap = S.vm.status.leaderSwap
  if slotIdx == 1 and swap then c.level:SetText("") end
  c.lead:SetText(slotIdx == 1 and (swap and ("Lead " .. fmtInt(swap.turns)) or "Lead") or (m.helper and "Help" or ""))
  layoutFooter(c)
  local bound = (m.bound or 0) > 0
  c.boundShade:SetShown(bound)
  c.boundBar:SetShown(bound)
  c.boundText:SetShown(bound)
  c.boundText:SetText(bound and ("Bound " .. fmtInt(m.bound)) or "")
  local hasActive = m.active and ns.Actives and ns.Actives[m.active]
  local ready = hasActive and (m.cd or 0) <= 0 and not bound
  c.cd:SetText(hasActive and (ready and "" or fmtInt(m.cd or 0)) or "")
  -- A delayed skill (pushed past its cooldown by an enemy) counts down in red.
  if delayedBy(m) then c.cd:SetTextColor(1, 0.42, 0.36) else c.cd:SetTextColor(1, 1, 1) end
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

-- A bind just landed on card slotIdx: the card flashes red and its Bound ribbon pops.
local function boundCue(slotIdx)
  local c = S.cards[slotIdx]
  if not (c and c.boundBar) then return end
  local k = BU.animK()
  c.glow:SetVertexColor(1, 0.25, 0.2)
  if c.glowTween then c.glowTween.dead = true end
  c.glowTween = S.tw:Add(0.1 + 0.5 * k, function(p) c.glow:SetAlpha(0.9 * (1 - p)) end, nil, nil, true)
  S.tw:Add(0.05 + 0.25 * k, function(p)
    c.boundBar:SetScale(p >= 1 and 1 or (1 + 0.3 * math.sin(p * math.pi)))
  end, nil, nil, true)
end

-- Delay draws attention to the raised cooldown badge.
local function delayCue(slotIdx)
  local c = S.cards[slotIdx]
  if not c then return end
  local k = BU.animK()
  c.glow:SetVertexColor(1, 0.25, 0.2)
  if c.glowTween then c.glowTween.dead = true end
  c.glowTween = S.tw:Add(0.1 + 0.5 * k, function(p) c.glow:SetAlpha(0.9 * (1 - p)) end, nil, nil, true)
  S.tw:Add(0.05 + 0.25 * k, function(p)
    c.cd:SetScale(p >= 1 and 1 or (1 + 0.35 * math.sin(p * math.pi)))
  end, nil, nil, true)
end
BU.delayCue = delayCue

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
  for _, key in ipairs({ "atkDown", "rcvDown" }) do
    local effect = st[key]
    if effect then
      local label = (key == "atkDown" and "ATK -" or "RCV -") .. fmtInt(effect.reduce * 100) .. "% " .. fmtInt(effect.turns)
      bad[#bad + 1] = { ACTION_ICON[key], label, fmtInt(effect.turns), debuff = true }
    end
  end
  -- Skill Drain: some skill is pushed past its cooldown. The chip counts the turns still over, the most of any card.
  local delayed = 0
  for _, m in ipairs(vm.team or {}) do
    local over = delayedBy(m)
    if over and over > delayed then delayed = over end
  end
  if delayed > 0 then
    bad[#bad + 1] = { ACTION_ICON.skillDelay, "Delayed +" .. fmtInt(delayed), "+" .. fmtInt(delayed), debuff = true }
  end
  -- Scramble: another member leads for a few turns.
  if st.leaderSwap then
    local turns = fmtInt(st.leaderSwap.turns or 0)
    bad[#bad + 1] = { ACTION_ICON.leaderSwap, "Swapped " .. turns, turns, debuff = true }
  end
  -- An attribute change: the orb the team attacks as. An enemy's (Shadow Shift) is a debuff, the team's own
  -- (Kindle the Ranks) a buff; a run saved before the core marked the source gets a neutral chip.
  local attr, attrTurns, _, attrSource = teamAttrChange(vm)
  if attr then
    local chip = { ns.OrbArt.Media(attr), "As " .. attrName(attr) .. " " .. fmtInt(attrTurns), fmtInt(attrTurns), full = true }
    if attrSource == "active" then
      good[#good + 1] = chip
    elseif attrSource == "enemy" then
      chip.debuff = true
      bad[#bad + 1] = chip
    else
      chip.neutral, chip.color = true, { 1, 0.9, 0.6 }
      bad[#bad + 1] = chip
    end
  end
  -- Awoken Bind (#17): an awakening icon, greyed, with the turns left.
  if st.awokenBind then
    local a = ns.Awakenings and ns.Awakenings.enhanced_combos
    bad[#bad + 1] = { a and a.icon or ACTION_ICON.veil, "Awakenings off " .. fmtInt(st.awokenBind.turns),
      fmtInt(st.awokenBind.turns), debuff = true, grey = true }
  end
  local veil = BU.veilEntry(st)   -- Revision 5: Veil of Shadow
  if veil then bad[#bad + 1] = veil end
  if st.shield then
    good[#good + 1] = { icons.powerWordShield or ACTION_ICON.shield, "Shield " .. fmtInt(st.shield.turns), fmtInt(st.shield.turns) }
  end
  if st.moveBonus then
    good[#good + 1] = { icons.totem or ACTION_ICON.wait, "Focus " .. fmtInt(st.moveBonus.turns), fmtInt(st.moveBonus.turns) }
  end
  for _, b in ipairs(st.buffs or {}) do
    good[#good + 1] = { icons.battleShout or ACTION_ICON.enraged, "ATK up " .. fmtInt(b.turns), fmtInt(b.turns) }
  end
  if BU.activeFxChips then BU.activeFxChips(st, good) end -- banked combos and No Skyfall (Battle/ActiveFx.lua)
  if BU.songChips then BU.songChips(st, good) end -- #76: Naralex's song (Battle/Naralex.lua)
  if BU.allyChips then BU.allyChips(vm, good) end -- #91: Bly's crew and Celebras (Battle/Endgame.lua)
  return bad, good
end

-- The chips sit at the bar's ends, outside its track: the track is pulled in past the wider chip group, the
-- same on both sides, so the bar and "738 / 1642" stay centred. Each chip group is capped at (bar - 96) / 2
-- wide (here and in Supplies.lua), so the fill and the numbers always keep about 90 px.
local CHIP_GAP = 3
local function refreshTeamHp(animate)
  local vm = S.vm
  if not vm then return end
  local bad, good = teamStatusEntries(vm)
  S.debuffChips:Set(bad)
  S.buffChips:Set(good)
  local used = max(S.debuffChips.used or 0, S.buffChips.used or 0)
  S.hp:SetInset(used > 0 and (used + 2 + CHIP_GAP) or 0)
  S.hp:Set(vm.hp or 0, vm.maxHp or 1, animate)
  if BU.refreshSinger then BU.refreshSinger() end -- #76: the Disciple of Naralex while the song lasts
end

-- "1 turn", "3 turns"; with a word between: "2 more turns".
local function turns(n, word)
  n = tonumber(n) or 0
  return fmtInt(n) .. (word and (" " .. word) or "") .. (n == 1 and " turn" or " turns")
end

-- The battle card's tooltip (#117): the shared creature layout (UI.Data.memberTooltip) with the skill's state under
-- its effect and what this run did to the member after the leader skill.
function Battle._cardTooltip(owner, slotIdx)
  local s = S
  if s.view:IsDragging() then return end
  local m = s.vm and s.vm.team[slotIdx]
  if not m then return end
  local UD = ns.UI and ns.UI.Data
  if not (UD and UD.memberTooltip) then return end
  -- Under the active's effect: the assist it comes from (as in D.creatureTooltip), then the skill's state: bound,
  -- delayed by an enemy, cooling down or ready.
  local status = {}
  local assist = UD.assistLine and UD.assistLine(m)
  if assist and m.active then status[#status + 1] = assist end
  local bound = (m.bound or 0) > 0
  if bound and m.active then
    status[#status + 1] = { "Bound for " .. turns(m.bound, "more") .. ": no attacks, no skill.", "bad" }
  end
  local over = delayedBy(m)
  if over then
    status[#status + 1] = { "Delayed: an enemy pushed this skill " .. turns(over) .. " past its cooldown.", "bad" }
  end
  if not bound and m.active then
    if (m.cd or 0) > 0 then
      status[#status + 1] = { "Ready in " .. turns(m.cd), "dim" }
    else
      status[#status + 1] = { "Ready: click to use. It doesn't use your move.", "good" }
    end
  end
  -- Whose it is, then what this run did to it: two groups.
  local whose, effects = {}, {}
  local function add(group, item) if item then group[#group + 1] = item end end
  add(whose, UD.borrowedLine and UD.borrowedLine(m))
  local ch = m.attributeChange
  if type(ch) == "table" and ch.original ~= m.attr then
    add(effects, { "Attacks as " .. attrName(m.attr) .. " for " .. turns(ch.turns, "more") .. ". Its own colour is " ..
      attrName(ch.original) .. ".", "gold" })
  end
  local swap = s.vm.status and s.vm.status.leaderSwap
  if swap and slotIdx == 1 then
    add(effects, { "Leading for " .. turns(swap.turns, "more") .. ": an enemy swapped your leader.", "bad" })
  elseif swap and slotIdx == swap.slot then
    add(effects, { "Your leader, swapped out for " .. turns(swap.turns, "more") .. ". Its leader skill is off until then.", "bad" })
  end
  if bound and not m.active then
    add(effects, { "Bound for " .. turns(m.bound, "more") .. ": no attacks.", "bad" })
  end
  local context = { whose, effects }
  local leaderNote = (slotIdx == 1 or m.helper) and "In effect" or nil
  local title, body = UD.memberTooltip(m, { status = status, context = context, leaderNote = leaderNote })
  tooltipShow(owner, title, body)
end

-- The words for an enemy action on the team, for the HP row: "Skills delayed 2 turns", "Leader swapped. Max HP 2,612",
-- "Team attacks as Shadow". ev = the enemyAction event, vm = the view model after it, maxBefore = max HP before it.
function BU.teamActionText(ev, vm, maxBefore)
  if ev.action == "skillDelay" then
    local n = 0
    for _, m in ipairs(vm.team or {}) do
      local over = delayedBy(m)
      if over and over > n then n = over end
    end
    return n > 0 and ("Skills delayed " .. fmtInt(n) .. (n == 1 and " turn" or " turns")) or "Skills delayed"
  elseif ev.action == "leaderSwap" then
    if not ev.swapSlot then return nil end
    local s = "Leader swapped"
    if maxBefore and vm.maxHp and vm.maxHp ~= maxBefore then s = s .. ". Max HP " .. ns.Util.fmtThousands(vm.maxHp) end
    return s
  elseif ev.action == "attributeChange" then
    local attr = teamAttrChange(vm)
    return attr and ("Team attacks as " .. attrName(attr)) or nil
  end
  return nil
end

BU.buildTeam = buildTeam
BU.buildHp = buildHp
BU.refreshCard = refreshCard
BU.boundCue = boundCue
BU.refreshTeamHp = refreshTeamHp
