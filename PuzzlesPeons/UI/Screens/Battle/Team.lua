local ADDON, ns = ...
-- Battle screen: the team strip and the team HP bar.
local BU = ns.BattleUI
local Battle = ns.Screens.battle
local floor = math.floor
local CW = BU.CW
local CARD_W = BU.CARD_W
local TEAM_Y = BU.TEAM_Y
local CARD_GAP = BU.CARD_GAP
local CARD_H = BU.CARD_H
local HP_Y = BU.HP_Y
local HP_H = BU.HP_H
local ACTION_ICON = BU.ACTION_ICON
local fmtInt = BU.fmtInt
local S
BU.onState(function(s) S = s end)
local orbColor = BU.orbColor
local creatureDef = BU.creatureDef
local creatureIcon = BU.creatureIcon
local tooltipShow = BU.tooltipShow
local tooltipHide = BU.tooltipHide
local text = BU.text
local solid = BU.solid
local newHpBar = BU.newHpBar
local newChips = BU.newChips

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


BU.buildTeam = buildTeam
BU.buildHp = buildHp
BU.refreshCard = refreshCard
BU.refreshTeamHp = refreshTeamHp
