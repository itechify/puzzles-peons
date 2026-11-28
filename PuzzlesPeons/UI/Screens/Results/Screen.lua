local ADDON, ns = ...
-- Results screen: create, show and hide (ns.Screens.results).
local RU = ns.ResultsUI
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local G = RU.G
local LINE = RU.LINE
local INNER = RU.INNER
local BANNER_H = RU.BANNER_H
local TOTALS_H = RU.TOTALS_H
local HEADER_H = RU.HEADER_H
local MEMBER_H = RU.MEMBER_H
local CAMP_H = RU.CAMP_H
local CAMP_LEVELS_H = RU.CAMP_LEVELS_H
local CONTRACT_H = RU.CONTRACT_H
local MEDALS_H = RU.MEDALS_H
local RANKED_H = RU.RANKED_H
local MEDAL_CHIP_X = RU.MEDAL_CHIP_X
local MEDAL_CHIP_W = RU.MEDAL_CHIP_W
local MISSED_H = RU.MISSED_H
local SUPPLY_PAD = RU.SUPPLY_PAD
local DENSITY = RU.DENSITY
local MAX_RECRUITS = RU.MAX_RECRUITS
local RECRUIT_W = RU.RECRUIT_W
local RECRUIT_H = RU.RECRUIT_H
local NEWS_H = RU.NEWS_H
local CANDLES_H = RU.CANDLES_H
local BUTTONS_H = RU.BUTTONS_H
local BADGE_W = RU.BADGE_W
local BADGE_H = RU.BADGE_H
local RECAP_PAD = RU.RECAP_PAD
local RECAP_W = RU.RECAP_W
local fmtInt = ns.Util.fmtInt
local fmt = RU.fmt
local BANNER = RU.BANNER
local bigText = RU.bigText
local percent = RU.percent
local causeText = RU.causeText
local tipText = RU.tipText
local statsText = RU.statsText
local createMemberRow = RU.createMemberRow
local layoutMemberRow = RU.layoutMemberRow
local setLevelUp = RU.setLevelUp
local campLevelsText = RU.campLevelsText
local createRecruit = RU.createRecruit

-- Score-ranked dungeons (Revision 9, #38): the rank's colour, its title and its four score parts.
local RANK_COLOR = { S = "goldBright", A = "gold", B = "good", C = "text" }
local function rankTitle(rk)
  if rk.tournament then return UI.Data.tournamentResultTitle(rk, Theme.Paint) end -- #93
  -- #103: "Grade", as the tournament says (it was "Rank").
  local text = "Grade " .. rk.rank .. ", " .. fmt(rk.score) .. " points"
  if rk.best then text = text .. Theme.Paint("good", "  New best") end
  return text
end
local function partsText(parts)
  -- The core's own line (#52): it says "HP left 0 (continued)" for a run that used a continue.
  if ns.Describe and ns.Describe.rankedParts then return ns.Describe.rankedParts(parts) end
  return "Speed " .. fmt(parts.speed) .. "    Combos " .. fmt(parts.combos) .. "    Damage " .. fmt(parts.damage) ..
    "    HP left " .. fmt(parts.hp)
end

---------------------------------------------------------------------------------------------------
-- Screen
---------------------------------------------------------------------------------------------------

local function create(parent)
  -- A Button, so a click anywhere that is not a control skips the presentation.
  local f = CreateFrame("Button", nil, parent)
  f:SetAllPoints(parent)
  f:Hide()

  -- Banner.
  local banner = W.Panel(f, "leather")
  banner:SetSize(INNER, BANNER_H)
  W.TintPanel(banner, "leatherDark")
  f.banner = banner

  f.burst = banner:CreateTexture(nil, "BACKGROUND", nil, 1)
  f.burst:SetTexture(Theme.Tex("star"))
  f.burst:SetBlendMode("ADD")
  f.burst:SetSize(280, 58)
  f.burst:SetPoint("CENTER", 0, 4)

  -- The title sits in a holder so it can scale in around its own centre.
  f.titleHolder = CreateFrame("Frame", nil, banner)
  f.titleHolder:SetSize(INNER - G * 2, 34)
  f.titleHolder:SetPoint("TOP", 0, -G + 1)
  f.title = bigText(f.titleHolder, 28)
  f.title:SetPoint("CENTER", 0, 0)

  f.dungeon = W.Text(banner, "normal", nil, "text")
  f.dungeon:SetPoint("BOTTOM", 0, G + 1)

  -- Heroic runs (Revision 4): a badge right of the dungeon's name; the two are centred together.
  local badge = CreateFrame("Frame", nil, banner)
  badge:SetSize(BADGE_W, BADGE_H)
  badge:SetPoint("LEFT", f.dungeon, "RIGHT", 8, 0)
  badge.edge = badge:CreateTexture(nil, "BORDER")
  badge.edge:SetAllPoints()
  Theme.SetColor(badge.edge, "heroic")
  badge.edge:SetColorTexture(Theme.colors.heroic[1], Theme.colors.heroic[2], Theme.colors.heroic[3], 1)
  badge.fill = badge:CreateTexture(nil, "ARTWORK")
  badge.fill:SetPoint("TOPLEFT", 1, -1)
  badge.fill:SetPoint("BOTTOMRIGHT", -1, 1)
  badge.fill:SetColorTexture(Theme.colors.heroicFill[1], Theme.colors.heroicFill[2], Theme.colors.heroicFill[3], 1)
  badge.icon = badge:CreateTexture(nil, "OVERLAY")
  badge.icon:SetSize(12, 12)
  badge.icon:SetPoint("LEFT", 4, 0)
  badge.icon:SetTexture(Theme.Icon("heroic"))
  badge.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  badge.text = W.Text(badge, "small", "Heroic", "white")
  badge.text:SetPoint("LEFT", 20, 0)
  W.Tooltip.Attach(badge, function()
    local h = f.result and f.result.heroic
    if not h then return nil end
    local body = {}
    if h.modifier.text ~= "" then body[#body + 1] = { h.modifier.text, "goldBright" } end
    if h.summary ~= "" then body[#body + 1] = h.summary end
    return "Heroic: " .. h.modifier.name, body
  end)
  badge:Hide()
  f.badge = badge

  -- Recap: why the run ended the way it did.
  local recap = W.Panel(f, "inset")
  recap:SetWidth(INNER)
  f.recap = recap
  recap.cause = W.TextBlock(recap, "highlight", RECAP_W, nil, "text")
  recap.tip = W.TextBlock(recap, "small", RECAP_W, nil, "goldBright")
  recap.stats = W.Text(recap, "small", nil, "text")
  recap.stats:SetJustifyH("LEFT")
  recap.stats:SetWidth(RECAP_W)
  if recap.stats.SetWordWrap then recap.stats:SetWordWrap(false) end
  recap.mvpIcon = recap:CreateTexture(nil, "ARTWORK")
  recap.mvpIcon:SetSize(20, 20)
  recap.mvpIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  recap.mvp = W.Text(recap, "small", nil, "text")
  recap.mvp:SetJustifyH("LEFT")
  recap.mvp:SetPoint("LEFT", recap.mvpIcon, "RIGHT", 6, 0)

  -- Totals: gold and XP.
  local totals = CreateFrame("Frame", nil, f)
  totals:SetSize(INNER, TOTALS_H)
  f.totals = totals

  f.goldIcon = totals:CreateTexture(nil, "ARTWORK")
  f.goldIcon:SetSize(20, 20)
  f.goldIcon:SetPoint("LEFT", 56, 0)
  f.goldIcon:SetTexture(Theme.Icon("gold"))
  f.goldIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  f.goldText = W.Text(totals, "header", nil, "gold")
  f.goldText:SetPoint("LEFT", f.goldIcon, "RIGHT", 6, 0)

  f.xpIcon = totals:CreateTexture(nil, "ARTWORK")
  f.xpIcon:SetSize(20, 20)
  f.xpIcon:SetPoint("LEFT", totals, "CENTER", 24, 0)
  f.xpIcon:SetTexture(Theme.Icon("xp"))
  f.xpIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  f.xpText = W.Text(totals, "header", nil, "skill")
  f.xpText:SetPoint("LEFT", f.xpIcon, "RIGHT", 6, 0)
  f.xpFont = { f.xpText:GetFont() }

  -- Candles (#52): one line under gold and XP, "+6 Candles: first clear 3, Cleared medal 1, first win today 2".
  -- It is the rarest thing a run pays, and the toast beside the window is gone in a few seconds.
  local candles = CreateFrame("Frame", nil, f)
  candles:SetSize(INNER, CANDLES_H)
  f.candlesBox = candles
  candles.icon = candles:CreateTexture(nil, "ARTWORK")
  candles.icon:SetSize(16, 16)
  candles.icon:SetPoint("LEFT", 58, 0)
  candles.icon:SetTexture(UI.Data.currency().icon)
  candles.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  candles.text = W.Text(candles, "small", nil, "text")
  candles.text:SetPoint("LEFT", candles.icon, "RIGHT", 6, 0)
  candles.text:SetJustifyH("LEFT")
  W.Tooltip.Attach(candles, function(self)
    local c = self.data
    if not c then return nil end
    local body = {}
    for _, g in ipairs(c.grants) do body[#body + 1] = { "+" .. fmtInt(g.amount) .. "  " .. g.text, "text" } end
    body[#body + 1] = { "Already in your balance. Spend them on the Recruit screen: draws, materials and supplies.", "dim" }
    return ns.Describe.candles(c.total, true), body
  end)
  candles:Hide()
  -- When the window is too full for that line it folds into the totals row: "+6" and the Candle, between gold
  -- and XP, with the same tooltip. The line never costs the medal lines their detail.
  local mini = CreateFrame("Frame", nil, totals)
  mini:SetSize(64, TOTALS_H)
  mini:SetPoint("RIGHT", totals, "CENTER", 14, 0)
  mini:SetFrameLevel(totals:GetFrameLevel() + 4)   -- above the gold total's own tooltip area
  f.candlesMini = mini
  mini.icon = mini:CreateTexture(nil, "ARTWORK")
  mini.icon:SetSize(16, 16)
  mini.icon:SetPoint("RIGHT", 0, 0)
  mini.icon:SetTexture(UI.Data.currency().icon)
  mini.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  mini.text = W.Text(mini, "normal", nil, "goldBright")
  mini.text:SetPoint("RIGHT", mini.icon, "LEFT", -3, 0)
  W.Tooltip.Attach(mini, function() return candles.ppTipTitle(candles) end)
  mini:Hide()

  -- Instead of the two numbers when the run paid nothing.
  f.nothing = W.Text(totals, "highlight", nil, "dim")
  f.nothing:SetPoint("CENTER", 0, 0)

  -- Heroic runs: the multiplier the two numbers already include, at the left end of the row.
  f.multText = W.Text(totals, "normal", nil, "heroic")
  f.multText:SetPoint("RIGHT", totals, "LEFT", 48, 0)
  f.multText:Hide()
  f.multIcon = totals:CreateTexture(nil, "ARTWORK")
  f.multIcon:SetSize(14, 14)
  f.multIcon:SetPoint("RIGHT", f.multText, "LEFT", -3, 0)
  f.multIcon:SetTexture(Theme.Icon("heroic"))
  f.multIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  f.multIcon:Hide()
  f.multTip = CreateFrame("Frame", nil, totals)
  f.multTip:SetPoint("TOPLEFT", 0, 0)
  f.multTip:SetPoint("BOTTOMRIGHT", totals, "BOTTOMLEFT", 48, 0)
  W.Tooltip.Attach(f.multTip, function()
    local h = f.result and f.result.heroic
    if not h then return nil end
    return "Heroic rewards", "A Heroic run pays " .. UI.Data.mult(h.rewardMult) ..
      " XP and gold. The numbers beside this already include it."
  end)
  f.multTip:Hide()

  local function heroicLine(body)
    local h = f.result and f.result.heroic
    if h and h.rewardMult ~= 1 then
      body[#body + 1] = { "Heroic: " .. UI.Data.mult(h.rewardMult) .. " XP and gold, already counted here.", "heroic" }
    end
    return body
  end
  f.goldTip = CreateFrame("Frame", nil, totals)
  f.goldTip:SetPoint("TOPLEFT", 48, 0)
  f.goldTip:SetPoint("BOTTOMRIGHT", totals, "BOTTOM", 0, 0)
  W.Tooltip.Attach(f.goldTip, function()
    return "Gold earned", heroicLine({ "Already in your purse. Spend it on Training and evolutions on the Team screen." })
  end)
  f.xpTip = CreateFrame("Frame", nil, totals)
  f.xpTip:SetPoint("TOPLEFT", totals, "TOP", 0, 0)
  f.xpTip:SetPoint("BOTTOMRIGHT", -40, 0)
  W.Tooltip.Attach(f.xpTip, function()
    local body = heroicLine({
      "Every member of the team earned this much.",
      { "A lost or abandoned run keeps half of the XP and gold from the floors it cleared.", "dim" } })
    local rank = f.result and f.result.adventurerRank
    if rank then
      body[#body + 1] = { "+" .. fmt(rank.xp) .. " Adventurer Rank EXP", "goldBright" }
      if rank.rested then body[#body + 1] = "Rested: double Rank EXP and 50% more creature XP." end
    end
    -- #67: the Darkmoon Faire's multiplier, after Rested's bonus.
    local mult = f.result and f.result.dailyXpMult
    if mult and mult > 1 then
      body[#body + 1] = { "Darkmoon Faire: " .. (mult >= 3 and "triple" or "double") .. " creature XP" ..
        (mult >= 3 and ", for the Faire's own week." or "."), "goldBright" }
    end
    return "Experience", body
  end)

  -- Score-ranked dungeon (Revision 9, #38): the rank in a badge, its score and the four parts. Its tooltip
  -- has the rules and the rank thresholds. Hidden unless the result is a scored win.
  local ranked = CreateFrame("Frame", nil, f)
  ranked:SetSize(INNER, RANKED_H)
  f.rankedBox = ranked
  ranked.badge = W.Panel(ranked, "leather")
  ranked.badge:SetSize(36, 36)
  ranked.badge:SetPoint("LEFT", 4, 0)
  W.TintPanel(ranked.badge, "leatherDark")
  -- The letter is a child of the badge: a child frame is drawn over its parent's font strings.
  ranked.letter = bigText(ranked.badge, 22)
  ranked.letter:SetPoint("CENTER", ranked.badge, "CENTER", 0, 0)
  ranked.title = W.Text(ranked, "highlight", nil, "text")
  ranked.title:SetPoint("TOPLEFT", 50, -4)
  ranked.title:SetJustifyH("LEFT")
  ranked.title:SetWidth(INNER - 54)
  if ranked.title.SetWordWrap then ranked.title:SetWordWrap(false) end
  ranked.parts = W.Text(ranked, "small", nil, "dim")
  ranked.parts:SetPoint("TOPLEFT", 50, -22)
  ranked.parts:SetJustifyH("LEFT")
  ranked.parts:SetWidth(INNER - 54)
  if ranked.parts.SetWordWrap then ranked.parts:SetWordWrap(false) end
  W.Tooltip.Attach(ranked, function(self)
    local rk = self.data
    if not rk then return nil end
    local R = ns.Ranked or {}
    local lines = {
      "Speed: " .. fmt(R.SPEED_PER_TURN) .. " points for each turn under " .. fmt(R.SPEED_TURNS) .. ".",
      "Combos: " .. fmt(R.COMBO_PER_COMBO) .. " points per combo in your best move, up to " .. fmt(R.COMBO_CAP) .. ".",
      "Damage: 1 point per " .. fmt(R.DAMAGE_PER_POINT) .. " damage dealt, up to " .. fmt(R.DAMAGE_CAP) .. " points.",
      "HP left: up to " .. fmt(R.HP_POINTS) .. " points at full HP.",
      { "Grades: " .. (self.thresholdText or "") .. ".", "dim" }, -- #103
      { "Each grade pays its gold once, the first run that earns it.", "gold" },
    }
    -- #93: a tournament score: grades, and prizes paid once a week.
    if rk.tournament then
      lines[5] = { "Grades: " .. (self.thresholdText or "") .. ".", "dim" }
      lines[6] = { "Each grade pays its prize once a week. Your best score of the week goes on your board.", "gold" }
      return "Tournament score", lines
    end
    return "Score grade", lines
  end)
  ranked:Hide()

  -- Team XP.
  local members = CreateFrame("Frame", nil, f)
  members:SetWidth(INNER)
  f.membersBox = members
  f.memberHeader = W.Header(members, "Your team", INNER)
  f.memberHeader:SetPoint("TOPLEFT", 0, 0)
  f.members = {}
  for i = 1, 5 do
    local row = createMemberRow(members)
    row:SetPoint("TOPLEFT", 0, -HEADER_H - (i - 1) * MEMBER_H)
    f.members[i] = row
  end

  -- Camp XP: one line under the team (and a second when someone at camp gained a level).
  local camp = CreateFrame("Frame", nil, members)
  camp:SetSize(INNER, CAMP_H)
  f.camp = camp
  camp.icon = camp:CreateTexture(nil, "ARTWORK")
  camp.icon:SetSize(16, 16)
  camp.icon:SetPoint("TOPLEFT", 9, -1)
  camp.icon:SetTexture(Theme.Icon("camp"))
  camp.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  camp.text = W.Text(camp, "small", nil, "text")
  camp.text:SetPoint("TOPLEFT", 40, -3)
  camp.text:SetJustifyH("LEFT")
  camp.levels = W.Text(camp, "small", nil, "goldBright")
  camp.levels:SetPoint("TOPLEFT", 40, -3 - CAMP_LEVELS_H)
  camp.levels:SetJustifyH("LEFT")
  camp.levels:SetWidth(INNER - 44)
  if camp.levels.SetWordWrap then camp.levels:SetWordWrap(false) end
  W.Tooltip.Attach(camp, function(self)
    local c = self.data
    if not c then return nil end
    local P = ns.Progression
    local share = P and P.CAMP_SHARE and (fmtInt(math.floor(P.CAMP_SHARE * 100 + 0.5)) .. "%") or "a share"
    local lines = { "Every creature you own that was not on the team earns " .. share ..
      " of the run's XP, so your bench keeps up while you play." }
    for _, lu in ipairs(c.levelUps) do
      lines[#lines + 1] = { lu.name .. ": level " .. fmtInt(lu.from) .. " -> " .. fmtInt(lu.level), "goldBright" }
    end
    return "Camp XP", lines
  end)

  -- Contract progress: the target, its name and a bar that fills from where it was to where it is.
  local contract = CreateFrame("Frame", nil, f)
  contract:SetSize(INNER, CONTRACT_H)
  f.contract = contract
  contract.icon = contract:CreateTexture(nil, "ARTWORK")
  contract.icon:SetSize(20, 20)
  contract.icon:SetPoint("LEFT", 7, 0)
  contract.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  contract.text = W.Text(contract, "highlight", nil, "text")
  contract.text:SetPoint("LEFT", 40, 0)
  contract.text:SetJustifyH("LEFT")
  contract.text:SetWidth(INNER - 40 - 150 - 10)
  if contract.text.SetWordWrap then contract.text:SetWordWrap(false) end
  contract.bar = W.ProgressBar(contract, 150, 14, "contract")
  contract.bar:SetPoint("RIGHT", -4, 0)
  -- #103: on a completed contract, "Same again" takes the bar's place: the same creature as the next target in one click.
  contract.again = W.Button(contract, {
    text = "Same again", width = 100, height = 22, font = "small", tooltip = "Same again",
    onClick = function() f:SameContract() end,
  })
  contract.again:SetPoint("RIGHT", -4, 0)
  contract.again:Hide()
  W.Tooltip.Attach(contract, function(self)
    local c = self.data
    if not c then return nil end
    -- A Heroic victory is worth more than 1 (victoryGain); a contract that filled up may have taken less.
    local win = c.victoryGain or 1
    local lines = { "This run added " .. fmtInt(c.gained) .. " progress." }
    if c.gained >= win then
      lines[1] = "This run added " .. fmtInt(c.gained) .. " progress: " .. fmtInt(win) ..
        (win > 1 and " for the Heroic victory" or " for the victory") ..
        (c.gained > win and (" and " .. fmtInt(c.gained - win) .. " for new medals") or "") .. "."
    end
    if c.completed then
      -- #103: Same again sets the next one from here.
      lines[#lines + 1] = { c.name .. " is with you now. Same again makes it your next contract too, or pick another " ..
        "on the Dungeons screen.", "good" }
    else
      local left = c.need - c.progress
      lines[#lines + 1] = { fmtInt(left) .. (left == 1 and " more victory" or " more victories") .. " and " ..
        c.name .. " joins you.", "dim" }
    end
    return "Recruitment contract", lines
  end)

  -- Medals earned by this run: up to three chips on one line (a Heroic win can add Swift, Restricted and
  -- Heroic at once; Cleared is what opened Heroic, so four never come together).
  local medals = CreateFrame("Frame", nil, f)
  medals:SetSize(INNER, MEDALS_H)
  f.medalsBox = medals
  medals.label = W.Text(medals, "normalSmall", "Medals", "gold")
  medals.label:SetPoint("LEFT", 8, 0)
  f.medals = {}
  for i = 1, 3 do
    local chip = CreateFrame("Frame", nil, medals)
    chip:SetSize(MEDAL_CHIP_W - 3, MEDALS_H)
    chip:SetPoint("TOPLEFT", MEDAL_CHIP_X + (i - 1) * MEDAL_CHIP_W, 0)
    chip.icon = chip:CreateTexture(nil, "ARTWORK")
    chip.icon:SetSize(18, 18)
    chip.icon:SetPoint("LEFT", 0, 0)
    chip.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    chip.text = W.Text(chip, "small", nil, "text")
    chip.text:SetPoint("LEFT", 22, 0)
    chip.text:SetJustifyH("LEFT")
    W.Tooltip.Attach(chip, function(self)
      if not self.medal then return nil end
      local title, body = UI.Data.medalTooltip(self.medal)
      body[#body + 1] = { "Earned in this run.", "good" }
      return title, body
    end)
    f.medals[i] = chip
  end
  -- Medals still to earn, under the chips: a grey icon and "Swift: 10 turns or fewer (you took 13)".
  f.missed = {}
  for i = 1, 3 do
    local line = CreateFrame("Frame", nil, medals)
    line:SetSize(INNER - MEDAL_CHIP_X, MISSED_H)
    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetSize(14, 14)
    line.icon:SetPoint("TOPLEFT", 2, -1)
    line.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    if line.icon.SetDesaturated then line.icon:SetDesaturated(true) end
    line.icon:SetAlpha(0.7)
    -- One line as a rule; a long rule with its note wraps to a second.
    line.text = W.TextBlock(line, "small", INNER - MEDAL_CHIP_X - 26, nil, "dim")
    line.text:SetPoint("TOPLEFT", 22, -1)
    W.Tooltip.Attach(line, function(self)
      local list = self.list
      if not list or #list == 0 then return nil end
      if #list == 1 then
        local title, body = UI.Data.medalTooltip(list[1])
        if self.won then
          body[#body + 1] = { "This run: " .. list[1].text .. ".", "goldBright" }
        else
          body[#body + 1] = { "Only a win earns a medal. Next time: " .. list[1].text .. ".", "goldBright" }
        end
        return title, body
      end
      -- The folded line: every medal still to earn.
      local body = {}
      for _, m in ipairs(list) do body[#body + 1] = m.text .. "." end
      body[#body + 1] = { "Each pays gold once and adds 1 contract progress.", "gold" }
      return "Medals still to earn", body
    end)
    f.missed[i] = line
  end

  -- Recruits.
  local recruits = CreateFrame("Frame", nil, f)
  recruits:SetWidth(INNER)
  f.recruitsBox = recruits
  f.recruitHeader = W.Header(recruits, "Recruits", INNER)
  f.recruitHeader:SetPoint("TOPLEFT", 0, 0)
  f.recruits = {}
  for i = 1, MAX_RECRUITS do
    local r = createRecruit(recruits)
    r:SetPoint("TOPLEFT", 4 + (i - 1) * (RECRUIT_W + 1), -HEADER_H - 2)
    f.recruits[i] = r
  end
  f.recruitNote = W.TextBlock(recruits, "small", INNER - G * 2, LINE * 2, "dim")
  f.recruitNote:SetPoint("TOPLEFT", G, -HEADER_H - 2)

  -- Supplies (Revision 3): what was used and what came back to the bag.
  local supplies = CreateFrame("Frame", nil, f)
  supplies:SetWidth(INNER)
  f.suppliesBox = supplies
  supplies.text = W.TextBlock(supplies, "small", INNER - G * 2, nil, "text")
  supplies.text:SetPoint("TOPLEFT", G, -2)
  W.Tooltip.Attach(supplies, function(self)
    local s = self.data
    if not s then return nil end
    local lines = {}
    for _, item in ipairs(s.used) do lines[#lines + 1] = { item.name .. ": used up in this run.", "text" } end
    for _, item in ipairs(s.returned) do lines[#lines + 1] = { item.name .. ": not used, so it is back in your bag.", "good" } end
    lines[#lines + 1] = { "Pack supplies for the next run with the Supplies button on the Dungeons screen.", "dim" }
    return "Supplies", lines
  end)

  -- Trophies, unlocks and other news.
  local newsBox = CreateFrame("Frame", nil, f)
  newsBox:SetWidth(INNER)
  f.newsBox = newsBox
  f.news = {}
  for i = 1, 4 do
    local line = CreateFrame("Frame", nil, newsBox)
    line:SetSize(INNER, NEWS_H)
    line:SetPoint("TOPLEFT", 0, -(i - 1) * NEWS_H)
    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetSize(16, 16)
    line.icon:SetPoint("LEFT", 8, 0)
    line.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    line.text = W.Text(line, "highlight", nil, "text")
    line.text:SetPoint("LEFT", 30, 0)
    line.text:SetJustifyH("LEFT")
    f.news[i] = line
  end

  f.hint = W.Text(f, "small", "Click anywhere to skip", "dim")
  f.hint:SetPoint("BOTTOM", 0, BUTTONS_H + 2)

  f.continue = W.Button(f, {
    text = "Continue", width = 186, height = 38, style = "primary", font = "header",
    tooltip = "Continue", tooltipBody = "Back to the dungeon list.",
    onClick = function() f:Leave(false) end,
  })
  f.continue:SetPoint("BOTTOMLEFT", G, G + 4)

  f.again = W.Button(f, {
    text = "Run again", width = 186, height = 38,
    tooltip = "Run again", tooltipBody = "Start the same dungeon again with the same team.",
    onClick = function() f:Leave(true) end,
  })
  f.again:SetPoint("BOTTOMRIGHT", -G, G + 4)

  f.timeline = W.Timeline(f)
  f.presented = {}   -- [run id] = true once its presentation has been watched or skipped
  -- Skipping is silent: the sounds belong to the reveal as it plays, not to a jump to its end.
  f:SetScript("OnClick", function(self)
    self.muted = true
    self.timeline:Finish()
    self.muted = false
  end)

  local function sound(key)
    if not f.muted then W.Sound(key) end
  end

  -- Acknowledge the result (it is cleared for good) and move on.
  function f:Leave(again)
    local D = UI.Data
    local res = self.result
    self.timeline:Stop()
    D.game("ackResult")
    self.result = nil
    -- #120: the win that cleared the chain: Continue opens the finale over Home (UI/Finale.lua). Home's first show asks
    -- for it too (through the away page's check); asking here as well keeps Continue's promise if that path is skipped.
    if not again and ns.FinaleUI and ns.FinaleUI.Due() then
      UI.Show("home")
      W.Safe(ns.FinaleUI.Check)
      return
    end
    if again and res and res.dungeon then
      -- The same dungeon (#64: the same stage) at the same difficulty, and (#82) the same helper when it is still there.
      if D.repickLastHelper then D.repickLastHelper() end
      local run = D.startRun(res.dungeon, res.heroic ~= nil, res.stage)
      if run then
        UI.Show("battle")
        return
      end
    end
    UI.Show("home")
  end

  -- Fills the recap panel and returns its height.
  -- #103: "Same again" on a completed contract, while no new contract is set. Its tooltip says what the next one gives
  -- (the creature is owned now: a skill level, or gold at the top one).
  function f:ShowSameAgain(c)
    local D = UI.Data
    local btn = self.contract.again
    local option
    for _, o in ipairs(D.contractsUnlocked() == true and not D.contract() and D.contractOptions() or {}) do
      if o.key == c.key then option = o end
    end
    btn:SetShown(option ~= nil)
    self.contract.bar:SetShown(option == nil)
    if not option then return end
    local text, color = D.contractOutcome(option)
    btn.ppTipBody = { "Make " .. c.name .. " your next contract: " .. fmtInt(option.need) .. " victories.", { text, color } }
  end

  function f:SameContract()
    local D = UI.Data
    local c = self.contract.data
    if not c then return end
    local ok, reason = D.setContract(c.key)
    W.Tooltip.Hide()
    self.contract.again:Hide()
    self.contract.bar:Show()
    if ok then
      W.Sound("reward")
      local cur = D.contract()
      self.contract.text:SetText(Theme.Paint("goldBright", "Contract set: ") .. (c.short or c.name))
      self.contract.bar:Draw(0)
      self.contract.bar:SetText(cur and cur.text or "")
    else
      W.Sound("error")
      self.contract.text:SetText(Theme.Paint("bad", reason or D.reason(nil)))
    end
  end

  function f:FillRecap(res)
    local rc = self.recap
    local y = -RECAP_PAD

    rc.cause:SetText(causeText(res))
    Theme.SetColor(rc.cause, res.outcome == "defeat" and { 1.00, 0.62, 0.55 } or "text")
    rc.cause:ClearAllPoints()
    rc.cause:SetPoint("TOPLEFT", RECAP_PAD + 2, y)
    local h = W.TextHeight(rc.cause, 2) + 1
    rc.cause:SetHeight(h)
    y = y - h - 3

    local tip = tipText(res)
    rc.tip:SetShown(tip ~= nil)
    if tip then
      rc.tip:SetText("Tip: " .. tip)
      rc.tip:ClearAllPoints()
      rc.tip:SetPoint("TOPLEFT", RECAP_PAD + 2, y)
      h = W.TextHeight(rc.tip, 5)
      rc.tip:SetHeight(h)
      y = y - h - 4
    end

    local stats = statsText(res)
    rc.stats:SetShown(stats ~= "")
    if stats ~= "" then
      rc.stats:SetText(stats)
      rc.stats:ClearAllPoints()
      rc.stats:SetPoint("TOPLEFT", RECAP_PAD + 2, y)
      y = y - LINE - 3
    end

    local mvp = res.recap.mvp
    rc.mvpIcon:SetShown(mvp ~= nil)
    rc.mvp:SetShown(mvp ~= nil)
    if mvp then
      rc.mvpIcon:SetTexture(UI.Data.icon(mvp.key))
      rc.mvpIcon:ClearAllPoints()
      rc.mvpIcon:SetPoint("TOPLEFT", RECAP_PAD + 2, y)
      local text = Theme.Paint("gold", "MVP ") .. mvp.name .. Theme.Paint("dim", "  dealt ") .. fmt(mvp.damage) .. " damage"
      -- The share in as many words as fit inside the recap (5% spare): "(57% of the team's)", "(57%)", none.
      local tries = { text }
      if mvp.share then
        tries = { text .. Theme.Paint("dim", " (" .. percent(mvp.share) .. " of the team's)"),
          text .. Theme.Paint("dim", " (" .. percent(mvp.share) .. ")"), text }
      end
      local room = (INNER - 2 * RECAP_PAD - 28) * 0.92   -- 8% spare: this line showed "(34% of the team'..." at 5%
      for _, t in ipairs(tries) do
        rc.mvp:SetText(t)
        if (rc.mvp:GetStringWidth() or 0) <= room then break end
      end
      y = y - 20 - 3
    end

    local height = -y + RECAP_PAD - 3
    rc:SetHeight(height)
    return height
  end

  -- Fills every widget with the result, stacks the sections and schedules the reveal on the timeline. Each
  -- step's final call (p = 1) leaves its widgets in the end state, so skipping and watching end up identical.
  function f:Present(res, instant)
    local tl = self.timeline
    tl:Stop()
    self.result = res
    local won = res.outcome == "victory"
    -- #120: after the win that cleared the chain, Continue leads to the finale.
    local finale = ns.FinaleUI and ns.FinaleUI.Due() or false
    self.continue:SetTip("Continue", finale and "See how the story ends, then back to the dungeon list." or "Back to the dungeon list.")

    local look = BANNER[res.outcome] or BANNER.defeat
    self.title:SetText(look.text)
    Theme.SetColor(self.title, look.color)
    Theme.SetColor(self.burst, look.color)
    self.burst:SetShown(won)
    self.dungeon:SetText(res.title or res.dungeonName)   -- #64: a lead-up stage's result names the stage
    -- Heroic: the badge sits right of the name, and the pair is centred.
    local heroic = res.heroic
    self.badge:SetShown(heroic ~= nil)
    self.dungeon:ClearAllPoints()
    self.dungeon:SetPoint("BOTTOM", heroic and -math.floor((BADGE_W + 8) / 2) or 0, G + 1)

    local recapH = self:FillRecap(res)

    -- Totals.
    local paid = res.gold > 0 or res.xp > 0
    self.goldIcon:SetShown(paid)
    self.goldText:SetShown(paid)
    self.xpIcon:SetShown(paid and res.xp > 0)
    self.xpText:SetShown(paid)
    -- "+980 XP each" sits right of the centre; "No XP: the run ended on floor 1" is a sentence, so it takes the
    -- smaller font and ends at the row's right edge instead of running past it.
    self.xpText:ClearAllPoints()
    local xf = self.xpFont
    if res.xp > 0 then
      if xf[1] then self.xpText:SetFont(xf[1], xf[2], xf[3]) end
      self.xpText:SetPoint("LEFT", self.xpIcon, "RIGHT", 6, 0)
    else
      if xf[1] then self.xpText:SetFont(xf[1], 12, xf[3]) end
      self.xpText:SetPoint("RIGHT", self.totals, "RIGHT", -10, 0)
    end
    self.goldTip:SetShown(paid)
    self.xpTip:SetShown(paid)
    self.nothing:SetShown(not paid)
    local boosted = paid and heroic ~= nil and heroic.rewardMult ~= 1
    self.multText:SetShown(boosted)
    self.multIcon:SetShown(boosted)
    self.multTip:SetShown(boosted)
    if boosted then self.multText:SetText(UI.Data.mult(heroic.rewardMult)) end
    local where = (res.outcome == "abandoned" and "you left on floor " or "the run ended on floor ") .. fmtInt(res.floor)
    if not paid then
      self.nothing:SetText("No XP or gold: " .. where .. ".")
    end

    -- Candles: the total and its sources, in the most words that fit the line (5% spare).
    local candles = res.candles
    self.candlesBox:SetShown(candles ~= nil)
    self.candlesBox.data = candles
    self.candlesMini:Hide()
    if candles then
      local head = Theme.Paint("goldBright", ns.Describe.candles(candles.total, true))
      local room = (INNER - 58 - 16 - 6 - G) * 0.95
      for level = 1, 3 do
        self.candlesBox.text:SetText(head .. Theme.Paint("dim", ":  " .. UI.Data.candleSources(candles, level)))
        if (self.candlesBox.text:GetStringWidth() or 0) <= room then break end
      end
    end

    -- Score-ranked dungeon (Revision 9): the box is filled now; the reveal (below) counts the score up and lands the rank.
    local rk = res.ranked
    local rankedBox = self.rankedBox
    rankedBox:SetShown(rk ~= nil)
    if rk then
      rankedBox.data = rk
      rankedBox.thresholdText = rk.tournament and UI.Data.tournamentThresholds() or UI.Data.rankThresholds(res.dungeon) -- #93
      rankedBox.letter:SetText(rk.rank)
      Theme.SetColor(rankedBox.letter, RANK_COLOR[rk.rank] or "text")
      rankedBox.title:SetText(rankTitle(rk))
      -- The four parts on one line; the gaps close up when "(continued)" makes it too long for the box.
      local partsLine = partsText(rk.parts)
      rankedBox.parts:SetText(partsLine)
      if (rankedBox.parts:GetStringWidth() or 0) > (INNER - 54) * 0.95 then
        rankedBox.parts:SetText((partsLine:gsub("    ", "  ")))
      end
    end

    -- Team XP rows: only when XP was earned.
    local memberCount = res.xp > 0 and math.min(#res.members, 5) or 0
    self.membersBox:SetShown(memberCount > 0)
    local teamTitle = won and "Your team" or "Your team (half XP: the run was not cleared)"
    if res.helper then   -- a helper was borrowed (#39, #62): slot 6, it earned no XP
      local UD = UI.Data
      teamTitle = won and (UD.helperResultTitle and UD.helperResultTitle(res.helper) or teamTitle)
        or ("Half XP, helper from " .. res.helper.from)
    end
    self.memberHeader:SetText(teamTitle)

    -- Camp XP, under the team rows (it is a share of the team's XP, so it never shows without them).
    local camp = memberCount > 0 and res.camp or nil
    local campLeveled = false
    self.camp.data = camp
    self.camp:SetShown(camp ~= nil)
    if camp then
      self.camp.text:SetText(Theme.Paint("gold", "Camp: ") .. "+" .. fmt(camp.xp) .. " XP to " .. fmtInt(camp.count) ..
        (camp.count == 1 and " creature" or " creatures"))
      local leveled = #camp.levelUps > 0
      campLeveled = leveled
      if leveled then
        -- Fewer names until the line fits its box with 5% to spare (the rest become "and N more").
        local fs = self.camp.levels
        for _, n in ipairs({ 46, 40, 34, 28, 0 }) do
          fs:SetText(Theme.Paint("dim", "Level up: ") .. campLevelsText(camp.levelUps, n))
          if (fs:GetStringWidth() or 0) <= (fs:GetWidth() or 0) * 0.95 then break end
        end
      end
    end

    -- Contract progress and new medals.
    local contract = res.contract
    self.contract.data = contract
    self.contract:SetShown(contract ~= nil)
    self.contract.again:Hide()   -- #103: shown when the reveal fills a completed contract
    self.contract.bar:Show()
    if contract then self.contract.icon:SetTexture(UI.Data.icon(contract.key)) end
    -- More medals than chips: the last ones stay (the Heroic medal is listed last).
    local earned = res.medals
    if #earned > #self.medals then
      local last = {}
      for i = #earned - #self.medals + 1, #earned do last[#last + 1] = earned[i] end
      earned = last
    end
    local medalCount = math.min(#earned, #self.medals)
    local missed = res.medalsMissed or {}
    local missedCount = math.min(#missed, #self.missed)
    self.medalsBox:SetShown(medalCount > 0 or missedCount > 0)
    -- Each line's height with its own text (one or two lines of it).
    local missedHs, missedFullH = {}, 0
    for i = 1, missedCount do
      local line = self.missed[i]
      line.text:SetText(missed[i].text)
      local textH = W.TextHeight(line.text, 2)
      line.text:SetHeight(textH)
      missedHs[i] = math.max(MISSED_H, textH + 3)
      missedFullH = missedFullH + missedHs[i]
    end
    -- The tightest layouts fold two or three of them into one line.
    local function missedHeight(density)
      if missedCount > 1 and density.brief then return MISSED_H end
      return missedFullH
    end
    local medalLabel = self.medalsBox.label
    medalLabel:ClearAllPoints()
    medalLabel:SetPoint("LEFT", self.medalsBox, "TOPLEFT", 8, -(medalCount > 0 and MEDALS_H or MISSED_H) / 2)

    -- Recruits.
    local shown = math.min(#res.recruits, MAX_RECRUITS)
    local note = ""
    if shown == 0 then
      if #res.lost > 0 then
        local names = {}
        for i = 1, #res.lost do names[i] = res.lost[i].name end
        -- The names on their own line, then the sentence about them.
        note = Theme.Paint("text", table.concat(names, ", ")) .. "\nThese recruits got away. Win to keep the ones you find."
      elseif won then
        note = "No one joined this time. Every miss raises that creature's chance by " .. UI.Data.pityStep() ..
          " for the next run."
      else
        note = "No recruits this time. The ones you find join you when you win."
      end
    end
    self.recruitNote:SetText(note)
    self.recruitHeader:SetText(#res.recruits > MAX_RECRUITS and
      ("Recruits (" .. fmtInt(#res.recruits) .. ", first " .. fmtInt(MAX_RECRUITS) .. " shown)") or "Recruits")
    local noteH = shown > 0 and 0 or W.TextHeight(self.recruitNote, 3)
    if shown == 0 then self.recruitNote:SetHeight(noteH) end
    local recruitsH = HEADER_H + 2 + (shown > 0 and RECRUIT_H or noteH)
    self.recruitsBox:SetHeight(recruitsH)

    -- Supplies: what was used, what came back.
    local sup = res.supplies or { used = {}, returned = {} }
    local supplyH = 0
    local hasSupplies = #sup.used + #sup.returned > 0
    self.suppliesBox.data = hasSupplies and sup or nil
    self.suppliesBox:SetShown(hasSupplies)
    if hasSupplies then
      local function names(list)
        local parts = {}
        for i, item in ipairs(list) do parts[i] = "|T" .. item.icon .. ":12:12|t " .. item.name end
        return table.concat(parts, ", ")
      end
      local text = Theme.Paint("gold", "Supplies: ")
      local short = text
      if #sup.used > 0 then
        text = text .. names(sup.used) .. Theme.Paint("dim", " used.")
        short = short .. names(sup.used) .. Theme.Paint("dim", " used.")
      end
      if #sup.returned > 0 then
        text = text .. (#sup.used > 0 and " " or "") .. names(sup.returned) ..
          Theme.Paint("good", #sup.returned == 1 and " is back in your bag." or " are back in your bag.")
        short = short .. (#sup.used > 0 and " " or "") .. names(sup.returned) .. Theme.Paint("good", " back.")
      end
      self.suppliesBox.full, self.suppliesBox.short = text, short
      self.suppliesBox.text:SetText(text)
      supplyH = W.TextHeight(self.suppliesBox.text, 2) + SUPPLY_PAD
    end

    -- News lines.
    local news = {}
    local rankLine = res.adventurerRank and res.adventurerRank.line
    if rankLine then
      local tip = res.firstClear and { "First clear bonus collected!", "The first clear bonus is included in the XP and gold above." } or nil
      news[1] = { icon = Theme.Icon("chest"), text = rankLine, color = "goldBright", tip = tip }
    end
    if res.corrupt then
      news[#news + 1] = { icon = Theme.Icon("unknown"), text = "The saved run could not be resumed and was closed safely.", color = "bad" }
    end
    if res.firstClear and not rankLine then
      news[#news + 1] = { icon = Theme.Icon("chest"), text = "First clear bonus collected!", color = "good" }
    end
    -- #70: the zones the same clear opened ride on that line ("..., and 2 zones"); its tooltip names them.
    local zonesTip = res.unlockedZonesText and { #res.unlockedZones > 1 and "New zones" or "New zone",
      { res.unlockedZonesText, { "Find them by continent on the Dungeons screen.", "dim" } } } or nil
    if res.unlockedName then
      local n = res.unlockedZones and #res.unlockedZones or 0
      news[#news + 1] = { icon = UI.Data.dungeonIcon(UI.Data.dungeon(res.unlocked)), color = "good", tip = zonesTip,
        text = "New dungeon unlocked: " .. res.unlockedName .. (n > 0 and (", and " .. fmtInt(n) .. (n > 1 and " zones" or " zone")) or "") }
    end
    if res.unlockedAlsoName then
      news[#news + 1] = { icon = UI.Data.dungeonIcon(UI.Data.dungeon(res.unlockedAlso)), text = "New dungeon unlocked: " .. res.unlockedAlsoName, color = "good" }
    end
    -- #70: the zones a clear opened when it opened no dungeon to name them beside.
    if res.unlockedZonesText and not res.unlockedName then
      news[#news + 1] = { icon = UI.Data.dungeonIcon(UI.Data.dungeon(res.unlockedZones[1])),
        text = (#res.unlockedZones > 1 and "New zones: " or "New zone: ") .. res.unlockedZonesText, color = "good", zones = true,
        tip = zonesTip }
    end
    -- #64: a lead-up stage's first clear opens the next stage.
    if res.unlockedStageName then
      news[#news + 1] = { icon = UI.Data.dungeonIcon(UI.Data.dungeon(res.dungeon)), text = "Next stage open: " .. res.unlockedStageName, color = "good" }
    end
    -- #73: a holiday event's gift on every win.
    if res.eventGift then
      news[#news + 1] = { icon = res.eventGift.icon, text = res.eventGift.text, color = "goldBright" }
    end
    if rk and rk.firstRank and rk.gold > 0 then
      news[#news + 1] = { icon = Theme.Icon("gold"), text = "Grade " .. rk.rank .. " reward: +" .. fmt(rk.gold) .. " gold", color = "gold" } -- #103
    elseif rk and not rk.firstRank then
      news[#news + 1] = { icon = Theme.Icon("gold"), text = "Grade " .. rk.rank .. " reward: already collected", color = "dim" }
    end
    -- #93: a tournament win's board place and grade prizes, or why a tournament run was not scored.
    if rk and rk.tournament then
      for _, line in ipairs(UI.Data.tournamentNews(rk)) do
        news[#news + 1] = { icon = UI.Data.tournamentIcon(), text = line.text, color = line.color }
      end
    elseif res.tournamentUnscored then
      news[#news + 1] = { icon = UI.Data.tournamentIcon(), text = res.tournamentUnscored, color = "dim" }
    end
    -- Latent tokens (#34): one line for all of them, the first line to go when the window is full (they are granted
    -- either way, and the Team screen's latent panel lists them).
    local tokens = {}
    -- Idols of Awakening (#54): one line with the count ("Idol of Awakening x2"), folded like a material.
    local idols, idolItem = 0, nil
    -- The same material twice is one line ("Material: Rime Pearl x2").
    local itemList, itemAt = {}, {}
    for _, item in ipairs(res.items) do
      if item.latent then
        tokens[#tokens + 1] = item
      elseif item.idol then
        idols, idolItem = idols + 1, item
      else
        local at = (item.material or item.tome) and itemAt[item.key] or nil
        if at then
          itemList[at].count = itemList[at].count + 1
        else
          itemList[#itemList + 1] = { item = item, count = 1 }
          if item.material or item.tome then itemAt[item.key] = #itemList end
        end
      end
    end
    for _, entry in ipairs(itemList) do
      local item = entry.item
      -- What it is for, in the most words that fit ("Trophy: Arugal's Gnarled Staff. Evolves Wolf Master Nandos",
      -- then "Arugal's Gnarled Staff: evolves Wolf Master Nandos", then the plain trophy line).
      -- A material (Cinder Shard and the like) is named as one: only a first clear's item is a trophy (#52).
      if item.material then
        news[#news + 1] = { icon = item.icon, color = "gold", item = "material", count = entry.count,
          text = "Material: " .. item.name .. (entry.count > 1 and (" x" .. fmtInt(entry.count)) or "") }
      elseif item.tome then
        -- #87: a Tome of Knowledge ("Tome: Greater Tome of Knowledge x2"), folded with the materials when the box is full.
        local what = "Tome: " .. item.name .. (entry.count > 1 and (" x" .. fmtInt(entry.count)) or "")
        news[#news + 1] = { icon = item.icon, color = "gold", item = "tome", count = entry.count, text = what,
          long = item.use and { what .. ". " .. item.use } or nil }
      else
        news[#news + 1] = { icon = item.icon, text = "Trophy: " .. item.name, color = "gold",
          long = item.use and { "Trophy: " .. item.name .. ". " .. item.use,
            item.name .. ": " .. item.use:sub(1, 1):lower() .. item.use:sub(2) } or nil }
      end
    end
    if idols > 0 then
      news[#news + 1] = { icon = idolItem.icon, color = "gold", item = "idol", count = idols,
        text = idolItem.name .. (idols > 1 and (" x" .. fmtInt(idols)) or ""),
        long = { idolItem.name .. (idols > 1 and (" x" .. fmtInt(idols) .. ". Use them") or ". Use it") .. " in Team > Upgrades." } }
    end
    -- A duplicate that unlocked an awakening (#54): "Awakened: Murloc Forager 2/3", one line each.
    for _, rec in ipairs(res.recruits) do
      if rec.awokenTo then
        local total = rec.awakenText and rec.awakenText:match("/(%d+)%)$")
        news[#news + 1] = { icon = UI.Data.itemIcon("idol_of_awakening"), color = "good", item = "awaken", count = 1,
          text = "Awakened: " .. rec.name .. (total and (" " .. fmtInt(rec.awokenTo) .. "/" .. total) or ""),
          long = rec.awakenText and { "Awakened: " .. rec.name .. ". " .. rec.awakenText .. "." } or nil }
      end
    end
    if #tokens > 0 then
      local names = {}
      for i, item in ipairs(tokens) do names[i] = item.name end
      news[#news + 1] = { icon = tokens[1].icon, text = (#tokens == 1 and "Latent token: " or "Latent tokens: ") .. table.concat(names, ", "),
        color = "gold", item = "token", count = #tokens,
        long = #tokens == 1 and tokens[1].use and { "Latent token: " .. tokens[1].name .. ". " .. tokens[1].use } or nil }
    end
    -- The Cleared medal opens the dungeon's Heroic version (Revision 4); the line comes last (the dungeon's card
    -- says the same).
    if not heroic then
      local opened = false
      for _, m in ipairs(res.medals) do
        if m.id == "cleared" then opened = true end
      end
      local h = opened and UI.Data.heroic(res.dungeon) or nil
      if h and h.unlocked then
        news[#news + 1] = { icon = Theme.Icon("heroic"), text = "Heroic unlocked: " .. h.modifier.name, color = "heroic", heroic = true }
      end
    end
    -- Never silently (#53): when the lines outnumber the box (four lines), the material and token lines fold into
    -- one ("Also: 2 materials and 1 latent token") with a tooltip that lists them; whatever is still over becomes
    -- "and N more" with its own tooltip. The same fold tightens the box when the whole layout needs the room.
    local newsAll = news
    local function foldNews(list, max)
      if #list <= max then return list end
      local kept, items, icon, nm, nt, ni, na, no = {}, {}, nil, 0, 0, 0, 0, 0
      for _, n in ipairs(list) do
        if n.item then
          items[#items + 1] = n.text
          icon = icon or n.icon
          if n.item == "material" then nm = nm + (n.count or 1)
          elseif n.item == "idol" then ni = ni + (n.count or 1)
          elseif n.item == "awaken" then na = na + (n.count or 1)
          elseif n.item == "tome" then no = no + (n.count or 1)
          else nt = nt + (n.count or 1) end
        else
          kept[#kept + 1] = n
        end
      end
      if #items >= 2 then
        local words = {}
        if nm > 0 then words[#words + 1] = fmtInt(nm) .. (nm == 1 and " material" or " materials") end
        if nt > 0 then words[#words + 1] = fmtInt(nt) .. (nt == 1 and " latent token" or " latent tokens") end
        if ni > 0 then words[#words + 1] = fmtInt(ni) .. (ni == 1 and " idol" or " idols") end
        if na > 0 then words[#words + 1] = fmtInt(na) .. (na == 1 and " unlock" or " unlocks") end
        if no > 0 then words[#words + 1] = fmtInt(no) .. (no == 1 and " tome" or " tomes") end
        local joined = #words <= 2 and table.concat(words, " and ") or
          (table.concat(words, ", ", 1, #words - 1) .. " and " .. words[#words])
        kept[#kept + 1] = { icon = icon, color = "gold", text = "Also: " .. joined,
          tip = { "Also this run", items } }
        list = kept
      end
      if #list > max then
        if max == 1 and rankLine then
          local rest = {}
          if res.firstClear then rest[1] = "First clear bonus collected!" end
          for i = 2, #list do rest[#rest + 1] = list[i].text end
          return {{ icon = list[1].icon, color = list[1].color, text = rankLine, tip = { "Also this run", rest } }}
        end
        local keep, rest = {}, {}
        for i = 1, max - 1 do keep[i] = list[i] end
        for i = math.max(1, max), #list do rest[#rest + 1] = list[i].text end
        keep[#keep + 1] = { icon = Theme.Icon("chest"), color = "dim", text = "and " .. fmtInt(#rest) .. " more",
          tip = { "Also this run", rest } }
        list = keep
      end
      return list
    end
    -- #70: more lines than the box holds: the "New zones" line goes before anything folds (Home's Zones section says it).
    if #newsAll > #self.news then
      for i = #newsAll, 1, -1 do if newsAll[i].zones then table.remove(newsAll, i) end end
    end
    news = foldNews(newsAll, #self.news)
    local newsCount = math.min(#news, #self.news)
    self.newsBox:SetShown(newsCount > 0)
    self.newsBox:SetHeight(math.max(1, newsCount * NEWS_H))

    -- Stack the sections, in the roomiest layout that fits above the buttons. Whatever room is left over
    -- is shared between the gaps (up to a point), so a short result is not crammed against the top.
    local limit = UI.CONTENT_H - BUTTONS_H - G
    local candlesFolded = false
    local function stack(density)
      local campH = camp and (CAMP_H + ((campLeveled and not density.terse) and CAMP_LEVELS_H or 0)) or 0
      local membersH = memberCount > 0 and (HEADER_H + memberCount * density.memberH + campH) or 0
      local sections = {
        { self.banner, BANNER_H }, { self.recap, recapH }, { self.totals, TOTALS_H },
      }
      if candles and not candlesFolded then sections[#sections + 1] = { self.candlesBox, CANDLES_H } end
      if rk then sections[#sections + 1] = { self.rankedBox, RANKED_H } end
      if memberCount > 0 then sections[#sections + 1] = { self.membersBox, membersH } end
      if contract then sections[#sections + 1] = { self.contract, CONTRACT_H } end
      sections[#sections + 1] = { self.recruitsBox, recruitsH }
      local medalsH = (medalCount > 0 and MEDALS_H or 0) + missedHeight(density)
      if medalsH > 0 then sections[#sections + 1] = { self.medalsBox, medalsH } end
      if newsCount > 0 then sections[#sections + 1] = { self.newsBox, newsCount * NEWS_H } end
      if hasSupplies then sections[#sections + 1] = { self.suppliesBox, density.terse and (LINE + SUPPLY_PAD) or supplyH } end
      local needed = G
      for i = 1, #sections do needed = needed + sections[i][2] end
      return sections, needed + density.gap * (#sections - 1), membersH
    end
    local density, sections, needed, membersH
    local function choose()
      for i = 1, #DENSITY do
        density = DENSITY[i]
        sections, needed, membersH = stack(density)
        if needed <= limit then break end
      end
    end
    choose()
    -- The Candles line gives way first: when its 18 px would push the layout into the brief form (or past the
    -- buttons), it folds into the totals row.
    if candles and (density.brief or needed > limit) then
      candlesFolded = true
      self.candlesBox:Hide()
      self.candlesMini.text:SetText("+" .. fmtInt(candles.total))
      self.candlesMini:Show()
      choose()
    end
    -- #70: the "New zones" line goes first when the box is full: Home's Zones section says the same, so it never costs
    -- the medal lines their detail or the Heroic line its place.
    for i = #newsAll, 1, -1 do
      if newsAll[i].zones and (density.brief or needed > limit) then
        table.remove(newsAll, i)
        news = foldNews(newsAll, #self.news)
        newsCount = math.min(#news, #self.news)
        self.newsBox:SetShown(newsCount > 0)
        self.newsBox:SetHeight(math.max(1, newsCount * NEWS_H))
        choose()
      end
    end
    -- The "Heroic unlocked" line never costs the medal lines their detail: without room for both, it goes (the
    -- dungeon's card says the same; it is the one news line that is not a reward).
    if newsAll[#newsAll] and newsAll[#newsAll].heroic and (density.brief or needed > limit) then
      table.remove(newsAll, #newsAll)
      news = foldNews(newsAll, #self.news)
      newsCount = math.min(#news, #self.news)
      self.newsBox:SetShown(newsCount > 0)
      self.newsBox:SetHeight(math.max(1, newsCount * NEWS_H))
      choose()
    end
    -- Then the news fold tighter, a line at a time (#53): nothing is dropped, the last lines go into "and N more".
    for max = #self.news - 1, 1, -1 do
      if needed <= limit then break end
      news = foldNews(newsAll, max)
      newsCount = math.min(#news, #self.news)
      self.newsBox:SetShown(newsCount > 0)
      self.newsBox:SetHeight(math.max(1, newsCount * NEWS_H))
      choose()
    end
    self.membersBox:SetHeight(math.max(1, membersH))
    for i = 1, 5 do
      local row = self.members[i]
      layoutMemberRow(row, density.compact)
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", 0, -HEADER_H - (i - 1) * density.memberH)
    end
    self.camp:ClearAllPoints()
    self.camp:SetPoint("TOPLEFT", 0, -HEADER_H - memberCount * density.memberH)
    if camp then
      local levels = campLeveled and not density.terse
      self.camp.levels:SetShown(levels)
      self.camp:SetHeight(CAMP_H + (levels and CAMP_LEVELS_H or 0))
    end
    if hasSupplies then
      local box = self.suppliesBox
      box.text:SetText(density.terse and box.short or box.full)
      local textH = density.terse and LINE or (supplyH - SUPPLY_PAD)
      box.text:SetHeight(textH)
      box:SetHeight(textH + SUPPLY_PAD)
    end
    -- Medals still to earn: a line each, or (the tightest layout) one line that names them all.
    local folded = missedCount > 1 and density.brief and true or false
    local missedLines = folded and 1 or missedCount
    self.medalsBox:SetHeight(math.max(1, (medalCount > 0 and MEDALS_H or 0) + missedHeight(density)))
    local missedY = -(medalCount > 0 and MEDALS_H or 0)
    for i = 1, #self.missed do
      local line = self.missed[i]
      local on = i <= missedLines
      line:SetShown(on)
      if on then
        local height = missedHs[i]
        if folded then
          local names = {}
          for k = 1, missedCount do names[k] = missed[k].name end
          line.list = missed
          line.text:SetText("Still to earn: " .. table.concat(names, ", ") .. " (hover for details)")
          line.text:SetHeight(LINE)
          height = MISSED_H
        else
          line.list = { missed[i] }
        end
        line.won = won
        line.icon:SetTexture(missed[i].icon)
        line:SetHeight(height)
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", self.medalsBox, "TOPLEFT", MEDAL_CHIP_X, missedY)
        missedY = missedY - height
      end
    end
    local room = limit - needed
    local extra = 0
    if room > 0 then extra = math.min(14, math.floor(room / (#sections - 1))) end
    local y = -G
    for i = 1, #sections do
      local frame, height = sections[i][1], sections[i][2]
      frame:ClearAllPoints()
      frame:SetPoint("TOPLEFT", self, "TOPLEFT", G, y)
      y = y - height - density.gap - extra
    end
    -- For the QA harness: which layout was used, and how far it is from the buttons (negative = overlap).
    self.layout = { compact = density.compact, gap = density.gap, room = room, brief = density.brief and true or false,
      terse = density.terse and true or false, candlesFolded = candlesFolded }

    ------------------------------------------------------------------ the reveal
    local t = 0
    tl:Add(t, 0.35, function(p)
      self.titleHolder:SetAlpha(p)
      self.titleHolder:SetScale(0.7 + 0.3 * W.EaseBack(p))
      self.burst:SetAlpha(0.55 * p)
    end)
    t = t + 0.3

    -- The recap fades in right behind the banner: it is the answer to "what happened?".
    self.recap:SetAlpha(0)
    tl:Add(t, 0.3, function(p) self.recap:SetAlpha(p) end)
    t = t + 0.35

    -- Totals count up.
    local coinPlayed = false
    tl:Add(t, 0.6, function(p)
      if not coinPlayed then
        coinPlayed = true
        if res.gold > 0 then sound("coin") end
      end
      local e = W.EaseOut(p)
      self.goldText:SetText("+" .. fmt(math.floor(res.gold * e + 0.5)))
      if res.xp > 0 then
        self.xpText:SetText("+" .. fmt(math.floor(res.xp * e + 0.5)) .. " XP each")
      else
        self.xpText:SetText("No XP: " .. where)
      end
      self.totals:SetAlpha(0.3 + 0.7 * p)
    end)
    t = t + 0.5

    -- The Candles line comes in right behind the totals.
    if candles then
      local shown = candlesFolded and self.candlesMini or self.candlesBox
      shown:SetAlpha(0)
      tl:Add(t, 0.3, function(p) shown:SetAlpha(p) end)
      t = t + 0.2
    end

    -- Score-ranked dungeon: the score counts up, then the rank lands with its parts.
    if rk then
      local box = self.rankedBox
      box:SetAlpha(0)
      box.badge:SetAlpha(0)
      box.letter:SetAlpha(0)
      box.parts:SetAlpha(0)
      box.title:SetText("Scoring this run")
      tl:Add(t, 0.25, function(p) box:SetAlpha(p) end)
      t = t + 0.25
      tl:Add(t, 0.7, function(p)
        if p >= 1 then
          box.title:SetText(rankTitle(rk))
          return
        end
        box.title:SetText("Score " .. fmt(math.floor(rk.score * W.EaseOut(p) + 0.5)) .. " points")
      end)
      t = t + 0.7
      local landed = false
      tl:Add(t, 0.35, function(p)
        if not landed then
          landed = true
          sound("levelup")
        end
        box.badge:SetAlpha(p)
        box.letter:SetAlpha(p)
        box.parts:SetAlpha(p)
      end)
      t = t + 0.35
    end

    -- XP bars: each sweeps from where it was to where it is, wrapping once per level gained.
    for i = 1, 5 do
      local row, m = self.members[i], i <= memberCount and res.members[i] or nil
      row:SetShown(m ~= nil)
      if m then
        row.card:SetCreature({ key = m.key, level = m.level, plus = m.plus, limitBreak = m.limitBreak, latents = m.latents,
          awoken = m.awoken })
        row.name:SetText(m.name)
        local from = m.fromLevel + (m.fromFrac < 1 and m.fromFrac or 0.999)
        local to = m.atCap and m.level or (m.level + m.frac)
        if to < from then to = from end
        local shownLevel = m.fromLevel
        -- The bar's numbers: what the run added while it fills, then where the member stands in its level.
        local gainText = m.gained > 0 and ("+" .. fmt(m.gained) .. " XP") or ""
        local standText = m.atCap and "Max level" or
          ((m.need and m.need > 0) and (fmt(m.xp or 0) .. " / " .. fmt(m.need) .. " XP") or "")
        setLevelUp(row, false, gainText)
        row.level:SetText("Lv " .. fmtInt(m.fromLevel))
        row.bar:Draw(m.fromFrac)
        tl:Add(t, 0.8, function(p)
          if p >= 1 then
            row.level:SetText("Lv " .. fmtInt(m.level))
            row.bar:Draw(m.atCap and 1 or m.frac)
            setLevelUp(row, m.level > m.fromLevel, standText)
            if m.level > shownLevel then sound("levelup") end
            shownLevel = m.level
            return
          end
          local cur = from + (to - from) * W.EaseOut(p)
          local level = math.floor(cur)
          if level > m.level then level = m.level end
          if level > shownLevel then
            shownLevel = level
            setLevelUp(row, true, gainText)
            sound("levelup")
          end
          row.level:SetText("Lv " .. fmtInt(level))
          row.bar:Draw(cur - level)
        end)
        t = t + 0.18
      end
    end
    if memberCount > 0 then t = t + 0.75 end

    if camp then
      self.camp:SetAlpha(0)
      tl:Add(t, 0.25, function(p) self.camp:SetAlpha(p) end)
      t = t + 0.25
    end

    -- Contract: the bar fills from where it stood before the run to where it stands now. A finished
    -- contract says so, and its creature is the first tile of the recruits that follow.
    if contract then
      local c = contract
      local box, bar = self.contract, self.contract.bar
      -- A long name gives its short form ("Miner" for Kobold Miner) rather than run past the box (5% spare).
      local function label(done)
        local lead = done and Theme.Paint("goldBright", "Contract complete! ") or Theme.Paint("gold", "Contract: ")
        for _, name in ipairs({ c.name, c.short or c.name }) do
          box.text:SetText(lead .. name)
          local width = box.text.GetUnboundedStringWidth and box.text:GetUnboundedStringWidth() or box.text:GetStringWidth()
          if (width or 0) <= (box.text:GetWidth() or 0) * 0.95 then break end
        end
        return box.text:GetText()
      end
      box.text:SetText(label(false))
      bar:Draw(c.from / c.need)
      bar:SetText(UI.Data.victories(c.from, c.need))
      box:SetAlpha(0)
      tl:Add(t, 0.25, function(p) box:SetAlpha(p) end)
      t = t + 0.25
      tl:Add(t, 0.6, function(p)
        if p >= 1 then
          bar:Draw(c.progress / c.need)
          bar:SetText(UI.Data.victories(c.progress, c.need))
          box.text:SetText(label(c.completed))
          if c.completed then
            sound("levelup")
            self:ShowSameAgain(c) -- #103
          end
          return
        end
        local cur = c.from + (c.progress - c.from) * W.EaseOut(p)
        bar:Draw(cur / c.need)
        bar:SetText(UI.Data.victories(math.floor(cur + 0.001), c.need))
      end)
      t = t + 0.7
    end

    -- Recruits, one at a time, each with a column of its own (RU.placeRecruit).
    for i = 1, MAX_RECRUITS do
      local r, rec = self.recruits[i], res.recruits[i]
      r:SetShown(rec ~= nil)
      if rec then
        RU.placeRecruit(r, i, shown, -HEADER_H - 2)
        r.card:SetCreature({ key = rec.key, level = rec.level, skill = rec.skill, awoken = rec.awoken })
        -- Name first (rarity colour: 3-star and boss creatures stand out), then one short tag right under it.
        local def = UI.Data.def(rec.key)
        local rarity = def and def.rarity or 1
        r.name:SetText((def and def.short) or rec.name)
        r.name:SetHeight(W.TextHeight(r.name, 2))
        Theme.SetColor(r.name, Theme.rarity[rarity] or "text")
        local detail = "Added to your collection."
        if rec.gold then
          r.tag:SetText("+" .. fmt(rec.gold) .. " gold")
        elseif rec.duplicate then
          r.tag:SetText("Skill Lv " .. fmtInt(rec.skill))
        elseif rec.contract then
          r.tag:SetText("Contract")
        else
          r.tag:SetText("New recruit")
        end
        -- The contract's creature is outlined: it did not drop, it was earned.
        r.card:SetSelected(rec.contract == true)
        if rec.contract then
          Theme.SetColor(r.tag, "goldBright")
          detail = "Your contract is complete: it joined your collection."
          if rec.duplicate and rec.gold then
            detail = "Your contract is complete. Its skill was already at maximum, so it paid gold."
          elseif rec.duplicate then
            detail = "Your contract is complete: its active skill now recharges one turn sooner."
          end
        elseif not rec.duplicate then
          Theme.SetColor(r.tag, "good")
        elseif rec.gold then
          Theme.SetColor(r.tag, "gold")
          detail = "A duplicate. Its skill is already at maximum, so it became gold."
        else
          Theme.SetColor(r.tag, "skill")
          detail = "A duplicate: its active skill now recharges one turn sooner."
        end
        -- #54: a duplicate also unlocks an awakening; the tooltip says which.
        if rec.awakenText then detail = detail .. " " .. rec.awakenText .. "." end
        r.card.extraTip = detail
        r:SetAlpha(0)
        local played = false
        tl:Add(t, 0.3, function(p)
          if not played then
            played = true
            sound("reward")
          end
          r:SetAlpha(p)
          r.card:SetScale(0.6 + 0.4 * W.EaseBack(p))
        end)
        t = t + 0.35
      end
    end

    -- New medals: a chip each.
    if medalCount > 0 or missedCount > 0 then
      local label = self.medalsBox.label
      label:SetAlpha(0)
      tl:Add(t, 0.2, function(p) label:SetAlpha(p) end)
    end
    -- The chips flow: each is as wide as its text, so a long name keeps its gold ("Restricted +250", #52). The
    -- gold in as many marks as fit the row (5% spare): with the coin, the number alone, then names only; a
    -- chip's tooltip always has it.
    local function chipText(m, level)
      if m.gold <= 0 or level >= 3 then return m.name end
      if level == 2 then return m.name .. Theme.Paint("gold", " +" .. fmt(m.gold)) end
      return m.name .. Theme.Paint("gold", "  +" .. fmt(m.gold)) .. " |T" .. Theme.Icon("gold") .. ":11:11|t"
    end
    local CHIP_GAP = 12
    local widths = {}
    for level = 1, 3 do
      local total = 0
      for i = 1, medalCount do
        self.medals[i].text:SetText(chipText(earned[i], level))
        widths[i] = 22 + math.ceil((self.medals[i].text:GetStringWidth() or 0) / 0.95)
        total = total + widths[i] + (i > 1 and CHIP_GAP or 0)
      end
      if total <= INNER - MEDAL_CHIP_X - G then break end
    end
    local chipX = MEDAL_CHIP_X
    for i = 1, #self.medals do
      local chip, m = self.medals[i], i <= medalCount and earned[i] or nil
      chip.medal = m
      chip:SetShown(m ~= nil)
      if m then
        chip:SetWidth(widths[i])
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", chipX, 0)
        chipX = chipX + widths[i] + CHIP_GAP
        chip.icon:SetTexture(m.icon)
        chip:SetAlpha(0)
        local played = false
        tl:Add(t, 0.25, function(p)
          if not played then
            played = true
            sound("coin")
          end
          chip:SetAlpha(p)
        end)
        t = t + 0.25
      end
    end

    for i = 1, #self.missed do
      local line = self.missed[i]
      if line:IsShown() then
        line:SetAlpha(0)
        tl:Add(t, 0.25, function(p) line:SetAlpha(p) end)
        t = t + 0.15
      end
    end

    for i = 1, #self.news do
      local line, n = self.news[i], news[i]
      line:SetShown(n ~= nil)
      W.Tooltip.Attach(line, n and n.tip and n.tip[1] or nil, n and n.tip and n.tip[2] or nil)
      if n then
        line.icon:SetTexture(n.icon)
        line.text:SetText(n.text)
        for _, t in ipairs(n.long or {}) do
          line.text:SetText(t)
          if (line.text.GetStringWidth and line.text:GetStringWidth() or 0) <= (INNER - 38) * 0.95 then break end
          line.text:SetText(n.text)
        end
        Theme.SetColor(line.text, n.color)
        line:SetAlpha(0)
        tl:Add(t, 0.25, function(p) line:SetAlpha(p) end)
        t = t + 0.2
      end
    end

    if hasSupplies then
      local box = self.suppliesBox
      box:SetAlpha(0)
      tl:Add(t, 0.25, function(p) box:SetAlpha(p) end)
      t = t + 0.2
    end

    -- The skip hint sits in the free strip above the buttons; a full screen has no such strip.
    self.hint:SetShown(room >= 18)
    tl:Add(t + 0.2, 0, function() self.hint:Hide() end)

    self.again:SetOn(res.dungeon ~= nil and UI.Data.dungeon(res.dungeon) ~= nil, "That dungeon is not available.")
    self.again:SetTip("Run again", heroic and "Start the same dungeon on Heroic again with the same team." or
      "Start the same dungeon again with the same team.")

    if instant then
      self.muted = true
      tl:Finish()
      self.muted = false
    elseif W.AnimSpeed() <= 0 then
      -- Animations off: the end state at once, with the banner sound only (not every chime on one frame).
      W.Sound(look.sound)
      self.muted = true
      tl:Finish()
      self.muted = false
      if res.id then self.presented[res.id] = true end
    else
      W.Sound(look.sound)
      tl:Play(function()
        if res.id then self.presented[res.id] = true end
      end)
    end
  end

  return f
end

local function show(f)
  local D = UI.Data
  local res = D.result()
  if not res then
    UI.Show("home")
    return
  end
  local db = ns.db
  res.id = db and db.lastResult and db.lastResult.runId or res.dungeon
  -- A result that was already watched (the window was closed and reopened) appears in its end state.
  f:Present(res, f.presented[res.id] == true)
end

local function hide(f)
  -- Closing the window mid-reveal counts as having seen it.
  if f.result and f.result.id then f.presented[f.result.id] = true end
  f.muted = true
  f.timeline:Finish()
  f.muted = false
end

-- #82: is the reveal still playing? Feat alerts wait for it (UI/Toasts.lua).
local shown
local function trackedShow(f) shown = f; return show(f) end
local function isRevealing()
  return shown ~= nil and shown:IsShown() and shown.timeline:IsPlaying() and true or false
end

ns.Screens.results = { create = create, show = trackedShow, hide = hide, IsRevealing = isRevealing }
