local ADDON, ns = ...
-- Results: how the finished run went and what it paid. Reads db.lastResult through ns.UI.Data.result() (the
-- only code that knows the core's reward shape). The rewards were granted when the run ended; this screen
-- only presents them, so the presentation can be skipped with a click, or cut short by closing the window,
-- at no cost.
--
-- Top to bottom: banner, recap ("why": what finished the team or how the clear went, a tip after a defeat,
-- best combo, HP, MVP), gold and XP, the team's XP bars with the camp line under them, the contract's
-- progress, recruits (a finished contract's creature first), new medals, news (first clear, unlock, trophy).
-- The sections are stacked by a cursor in Present(), so a section that has nothing to show takes no room:
-- a four-member team, a run with no XP or a run with no recruits leave no hole. When everything shows at
-- once the stack is too tall for the window, so Present() falls back to one-line team rows, then to
-- tighter gaps (DENSITY).

local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local Util = ns.Util

ns.Screens = ns.Screens or {}

local G = Theme.GRID
local LINE = Theme.LINE
local INNER = 400 - G * 2
local BANNER_H = 66
local TOTALS_H = 26
local HEADER_H = 20
local MEMBER_H, MEMBER_COMPACT_H = 36, 24
local CAMP_H, CAMP_LEVELS_H = 18, 14
local CONTRACT_H = 24
local MEDALS_H = 22
local MEDAL_CHIP_X, MEDAL_CHIP_W = 56, 109
local MISSED_H = 16                  -- one medal still to earn: what it needs and what this run did
local SUPPLY_PAD = 4                 -- the supplies line: its text plus this
-- Layouts from roomy to tight; the first that fits the window is used. `brief` folds the medals still to
-- earn into one line (their details stay in its tooltip). `terse` also keeps the supplies line to one
-- short line and leaves the camp's level-ups to the camp line's tooltip.
local DENSITY = {
  { memberH = MEMBER_H, compact = false, gap = 6 },
  { memberH = MEMBER_COMPACT_H, compact = true, gap = 6 },
  { memberH = MEMBER_COMPACT_H, compact = true, gap = 3 },
  { memberH = MEMBER_COMPACT_H, compact = true, gap = 3, brief = true },
  { memberH = MEMBER_COMPACT_H, compact = true, gap = 3, brief = true, terse = true },
}
local MAX_RECRUITS = 6
local RECRUIT_W, RECRUIT_CARD = 62, 46
local RECRUIT_H = RECRUIT_CARD + 4 + LINE * 3   -- icon, a name of up to two lines, one tag line
local NEWS_H = 18
local BUTTONS_H = 38 + G + 4        -- the buttons and the margin under them
local BADGE_W, BADGE_H = 64, 18     -- the Heroic badge beside the dungeon's name (Revision 4)
local RECAP_PAD = 8
local RECAP_W = INNER - RECAP_PAD * 2 - 4

local fmtInt = Util.fmtInt
local function fmt(n) return Util.fmtThousands(n or 0) end

local BANNER = {
  victory = { text = "VICTORY", color = "victory", sound = "victory" },
  defeat = { text = "DEFEAT", color = "defeat", sound = "defeat" },
  abandoned = { text = "RUN ABANDONED", color = "dim", sound = "defeat" },
}

-- A font string at a custom size where the client allows it, else the largest stock font.
local function bigText(parent, size)
  local fs = W.Text(parent, "title", nil, "gold")
  if fs.GetFont and fs.SetFont then
    local path, _, flags = fs:GetFont()
    if path then pcall(fs.SetFont, fs, path, size, flags or "") end
  end
  return fs
end

---------------------------------------------------------------------------------------------------
-- Recap text
---------------------------------------------------------------------------------------------------

local function percent(x)
  return fmtInt(math.floor(x * 100 + 0.5)) .. "%"
end

-- "Hogger's Savage Maul", "Hogger's attack", "An enemy attack".
local function hitName(hit)
  if hit.enemy and hit.text then return hit.enemy .. "'s " .. hit.text end
  if hit.enemy then return hit.enemy .. "'s attack" end
  return hit.text or "An enemy attack"
end

-- One sentence on what happened.
local function causeText(res)
  local floors = fmtInt(res.floors)
  if res.outcome == "victory" then
    local text = "All " .. floors .. " floors cleared"
    if res.turns > 0 then text = text .. " in " .. fmtInt(res.turns) .. (res.turns == 1 and " turn" or " turns") end
    return text .. "."
  end
  local where = "floor " .. fmtInt(res.floor) .. " of " .. floors
  if res.outcome == "abandoned" then
    if res.corrupt then return "The run was closed on " .. where .. "." end
    return "You left the run on " .. where .. "."
  end
  local hit = res.recap.lastHit
  if not hit then return "Your team fell on " .. where .. "." end
  local text = hitName(hit) .. " finished your team on " .. where
  if hit.amount > 0 then
    text = text .. " (" .. fmt(hit.amount) .. " damage"
    if hit.hits and hit.hits > 1 then text = text .. " in " .. fmtInt(hit.hits) .. " hits" end
    text = text .. ")"
  end
  return text .. "."
end

-- A single enemy action that takes this share of the team's maximum HP is "a big hit": the lesson is to
-- respect that countdown. Below it the team was worn down, and the lesson is healing.
local BIG_HIT = 0.25

-- The name of the supply whose effect is of this kind ("delay" -> "Frost Oil"), or nil when this core
-- sells none: a tip only names a supply the player can really buy.
local function supplyFor(kind)
  local D = UI.Data
  if not D.suppliesOn() then return nil end
  for _, s in ipairs(D.supplies()) do
    local def = ns.Supplies[s.key]
    for _, e in ipairs(type(def.effects) == "table" and def.effects or {}) do
      if type(e) == "table" and e.kind == kind then return s.name end
    end
  end
  return nil
end

-- The name of a heal supply the run packed and never used (rewards.supplies.returned) when the hit that
-- finished the team was small enough for it to have kept the team standing, else nil. The core does not
-- record the team's HP before the hit (an optional `hpBefore` on the last hit is used when it does): without
-- it, the heal has to cover the whole hit.
local function savingPotion(res)
  local hit = res.recap.lastHit
  local maxHp = res.maxHp or 0
  if not (hit and hit.amount > 0 and maxHp > 0 and res.supplies and ns.Supplies) then return nil end
  for _, s in ipairs(res.supplies.returned) do
    local def = ns.Supplies[s.key]
    for _, e in ipairs(def and type(def.effects) == "table" and def.effects or {}) do
      if type(e) == "table" and e.kind == "healPct" then
        local heal = (tonumber(e.pct) or 0) * maxHp
        if (hit.hpBefore or 0) + heal > hit.amount then return s.name end
      end
    end
  end
  return nil
end

-- "Your team is level 5 and Westfall recommends 7: ..." when the team is clearly under level, else nil.
local function levelNote(res)
  local D = UI.Data
  local def = D.dungeon(res.dungeon)
  local recommended = def and def.recommended or 1
  local teamLevel, members = D.teamLevel()
  if members > 0 and teamLevel < recommended - 1 then
    return "Your team is level " .. fmtInt(teamLevel) .. " and " .. res.dungeonName .. " recommends " ..
      fmtInt(recommended) .. ": train, or replay an earlier dungeon."
  end
  return nil
end

-- The tip for the core's cause of the defeat (recap.cause): what happened, what to do about it, and one
-- more thing that helps (levels when the team is under level, otherwise a supply). nil for a cause this
-- build does not know.
local function causeTip(res)
  local rc = res.recap
  local info = rc.causeInfo or {}
  local enemy = info.enemy
  local cause = rc.cause
  if cause == "comboShield" then
    local who = enemy and (enemy .. "'s shield") or "A combo shield"
    local need = info.combos and fmtInt(info.combos) or nil
    local text = who .. " stops every move with fewer than " .. (need and (need .. " combos") or "the combos it asks for")
    if info.turns and info.turns > 0 then
      text = text .. ": " .. fmtInt(info.turns) .. " of your moves did nothing"
    end
    text = text .. ". Go for " .. (need or "more") .. " small matches in one move; the banner on its portrait counts them."
    local potion = supplyFor("moveTime")
    if potion then text = text .. " A " .. potion .. " gives you more time to do it." end
    return text
  elseif cause == "absorb" then
    local attr = info.attr and UI.Data.attrName(info.attr) or nil
    local text
    if attr then
      text = (enemy or "An enemy") .. " absorbs " .. attr .. " damage: your " .. attr .. " hits healed it"
      if info.amount and info.amount > 0 then text = text .. " for " .. fmt(info.amount) end
      text = text .. ". While \"Absorbs " .. attr .. "\" shows on its portrait, match your other colours" ..
        " and keep the " .. attr .. " orbs for later."
    else
      text = (enemy or "An enemy") .. " absorbed your damage and healed from it. While \"Absorbs\" shows on its " ..
        "portrait, match the colours it does not name."
    end
    return text
  elseif cause == "bigHit" then
    local what = "One enemy attack"
    if enemy and info.text then what = enemy .. "'s " .. info.text elseif enemy then what = enemy .. "'s attack" end
    local text = what .. " took " .. (info.pct and percent(info.pct) or "most") .. " of your HP in one go. " ..
      "Its countdown says when it lands: be near full HP by then"
    -- Name the shield the team really owns ("Thick Hide"), else the general advice.
    local shield = UI.Data.teamShield()
    if shield then
      text = text .. ", or press " .. shield.skill .. " first: it " .. shield.text .. "."
    else
      text = text .. ", or use a shield skill."
    end
    local extra = levelNote(res)
    local oil = supplyFor("delay")
    if extra then text = text .. " " .. extra
    elseif oil then text = text .. " " .. oil .. " pushes every enemy back a turn." end
    return text
  elseif cause == "poison" then
    local text = "Poison did it"
    if info.amount and info.amount > 0 then
      text = "Poison took " .. fmt(info.amount) .. " HP"
      if info.ticks and info.ticks > 1 then text = text .. " over " .. fmtInt(info.ticks) .. " turns" end
    end
    text = text .. ". It bites every turn until it wears off, so match Heal orbs early."
    local draught = supplyFor("cleanse")
    local extra = levelNote(res)
    if draught then text = text .. " A " .. draught .. " cures it on the spot."
    elseif extra then text = text .. " " .. extra end
    return text
  elseif cause == "attrition" then
    local text = "Your HP ran down over the whole fight. Match Heal orbs before you drop " ..
      "below half, and take out the enemy with the lowest countdown first."
    local extra = levelNote(res)
    local potion = supplyFor("healPct")
    if extra then text = text .. " " .. extra
    elseif potion and not savingPotion(res) then text = text .. " A " .. potion .. " covers one bad turn." end
    return text
  end
  return nil
end

-- One line of advice after a defeat, from what the result says about it. nil for other outcomes.
local tipBody
local function tipText(res)
  if res.outcome ~= "defeat" then return nil end
  local tip = tipBody(res)
  -- A packed heal that was never used and would have covered the last hit: say so (poison is no single hit).
  local saver = res.recap.cause ~= "poison" and savingPotion(res) or nil
  if saver then tip = tip .. " Your unused " .. saver .. " would have kept you standing." end
  return tip
end

function tipBody(res)
  local D = UI.Data
  -- The core's own verdict on why the team fell comes first (Revision 3).
  if res.recap.cause then
    local tip = causeTip(res)
    if tip then return tip end
  end
  local hit = res.recap.lastHit
  local maxHp = res.maxHp or 0
  local share = (hit and maxHp > 0) and (hit.amount / maxHp) or 0

  -- The core may name the action (optional field): a telegraphed heavy attack is the clearest lesson.
  local action = hit and hit.key and ns.EnemyActions and ns.EnemyActions[hit.key] or nil
  if action and action.action == "attack" and (action.mult or 1) >= 2 then
    return hitName(hit) .. " hits for " .. Util.fmtMult(action.mult) ..
      " its normal damage. Heal up or use a shield skill before its countdown reaches 0."
  end

  local def = D.dungeon(res.dungeon)
  local recommended = def and def.recommended or 1
  local teamLevel, members = D.teamLevel()
  if members > 0 and teamLevel < recommended - 1 then
    return "Your team averages level " .. fmtInt(teamLevel) .. " and " .. res.dungeonName .. " recommends level " ..
      fmtInt(recommended) .. ". Train on the Team screen, or replay an earlier dungeon for XP."
  end
  if hit and share >= BIG_HIT then
    if hit.boss then
      return hitName(hit) .. " took " .. percent(share) .. " of your HP in one go. Watch the countdown beside " ..
        "the boss: heal up or use a shield skill before it reaches 0."
    end
    return hitName(hit) .. " took " .. percent(share) .. " of your HP in one go. Bring that enemy down first, " ..
      "or delay it with a skill, before its countdown reaches 0."
  end
  if hit then
    return "You were worn down a little at a time. Match Heal orbs before your HP gets low, and match " ..
      "5 or more of a colour to hit every enemy at once."
  end
  return "Watch the countdown beside each enemy, and match Heal orbs when your HP drops below half."
end

-- "Best combo 6    HP left 420 / 650" (victory) or "Best combo 4    Damage dealt 12,345    Lowest HP 35".
local function statsText(res)
  local rc = res.recap
  local parts = {}
  local function add(label, value)
    parts[#parts + 1] = Theme.Paint("dim", label .. " ") .. value
  end
  if rc.bestCombo and rc.bestCombo > 0 then add("Best combo", fmtInt(rc.bestCombo)) end
  if res.outcome == "victory" then
    if res.hp and res.maxHp and res.maxHp > 0 then
      local frac = res.hp / res.maxHp
      local color = frac >= 0.5 and "good" or (frac >= 0.25 and "warn" or "bad")
      add("HP left", Theme.Paint(color, fmt(res.hp) .. " / " .. fmt(res.maxHp)))
    end
    if rc.lowestHp and res.hp and rc.lowestHp < res.hp then add("Lowest", fmt(math.max(0, rc.lowestHp))) end
  else
    if res.turns > 0 then add("Turns", fmtInt(res.turns)) end
    if rc.totalDamage and rc.totalDamage > 0 then add("Damage dealt", fmt(rc.totalDamage)) end
    if res.outcome == "abandoned" and res.hp and res.maxHp and res.maxHp > 0 then
      add("HP", fmt(res.hp) .. " / " .. fmt(res.maxHp))
    end
  end
  return table.concat(parts, "     ")
end

---------------------------------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------------------------------

local function createMemberRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(INNER, MEMBER_H)

  row.card = W.CreatureCard(row, 30, { compact = true })
  row.card:SetPoint("LEFT", 2, 0)

  row.name = W.Text(row, "highlight", nil, "text")
  row.name:SetPoint("TOPLEFT", 40, -3)
  row.name:SetJustifyH("LEFT")
  if row.name.SetWordWrap then row.name:SetWordWrap(false) end

  row.level = W.Text(row, "normalSmall", nil, "gold")
  row.level:SetPoint("TOPRIGHT", -4, -4)

  row.pop = W.Text(row, "normalSmall", "LEVEL UP!", "goldBright")
  row.pop:SetPoint("RIGHT", row.level, "LEFT", -8, 0)
  row.pop:Hide()

  row.bar = W.ProgressBar(row, INNER - 44, 11, "xp")
  row.bar:SetPoint("BOTTOMLEFT", 40, 4)

  return row
end

-- Two lines (name over a full-width bar) or, compact, one line: small tile, name, bar, level.
local function layoutMemberRow(row, compact)
  row.compact = compact
  row:SetHeight(compact and MEMBER_COMPACT_H or MEMBER_H)
  row.card:SetScale(compact and 0.66 or 1)
  row.name:ClearAllPoints()
  row.level:ClearAllPoints()
  row.bar:ClearAllPoints()
  if compact then
    row.name:SetPoint("LEFT", 30, 0)
    row.name:SetWidth(138)
    row.level:SetPoint("RIGHT", -4, 0)
    row.bar:Resize(INNER - 172 - 48, 12)
    row.bar:SetPoint("LEFT", 172, 0)
  else
    row.name:SetPoint("TOPLEFT", 40, -3)
    row.name:SetWidth(INNER - 44 - 120)
    row.level:SetPoint("TOPRIGHT", -4, -4)
    row.bar:Resize(INNER - 44, 11)
    row.bar:SetPoint("BOTTOMLEFT", 40, 4)
  end
end

-- "LEVEL UP!" beside the level, or (one-line rows have no room there) as the bar's own text.
local function setLevelUp(row, on, restText)
  if row.compact then
    row.pop:Hide()
    row.bar:SetText(on and "Level up!" or (restText or ""))
  else
    row.pop:SetShown(on)
    row.pop:SetAlpha(1)
    row.bar:SetText(restText or "")
  end
end

-- "Timber Wolf Lv 3, Boar Lv 2 and 3 more": as many names as fit on one line.
local function campLevelsText(levelUps)
  local D = UI.Data
  local text, shown = "", 0
  for i = 1, #levelUps do
    local lu = levelUps[i]
    local part = D.shortName(lu.key) .. " Lv " .. fmtInt(lu.level)
    if shown > 0 and #text + #part > 46 then break end
    text = text .. (shown > 0 and ", " or "") .. part
    shown = shown + 1
  end
  local more = #levelUps - shown
  if more > 0 then text = text .. " and " .. fmtInt(more) .. " more" end
  return text
end

local function createRecruit(parent)
  local r = CreateFrame("Frame", nil, parent)
  r:SetSize(RECRUIT_W, RECRUIT_H)
  r.card = W.CreatureCard(r, RECRUIT_CARD)
  r.card:SetPoint("CENTER", r, "TOP", 0, -RECRUIT_CARD / 2)
  -- The creature's name under the icon (two lines at most), coloured by rarity, then one short tag line:
  -- "New recruit", "Skill Lv 2", "+100 gold", "Contract". The tooltip has the core's full wording.
  r.name = W.TextBlock(r, "small", RECRUIT_W + 2, LINE * 2, "text")
  r.name:SetPoint("TOP", r, "TOP", 0, -RECRUIT_CARD - 3)
  r.name:SetJustifyH("CENTER")
  r.tag = W.Text(r, "small", nil, "good")
  r.tag:SetPoint("TOP", r, "TOP", 0, -RECRUIT_CARD - 4 - LINE * 2)
  r.tag:SetWidth(RECRUIT_W + 4)
  r.tag:SetJustifyH("CENTER")
  if r.tag.SetWordWrap then r.tag:SetWordWrap(false) end
  return r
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
    return "Experience", heroicLine({
      "Every member of the team earned this much.",
      { "A lost or abandoned run keeps half of the XP and gold from the floors it cleared.", "dim" } })
  end)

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
      lines[#lines + 1] = { c.name .. " is with you now. Pick your next contract on the Dungeons screen.", "good" }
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
    if again and res and res.dungeon then
      -- The same dungeon at the same difficulty.
      local run = D.startRun(res.dungeon, res.heroic ~= nil)
      if run then
        UI.Show("battle")
        return
      end
    end
    UI.Show("home")
  end

  -- Fills the recap panel and returns its height.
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
      if mvp.share then text = text .. Theme.Paint("dim", " (" .. percent(mvp.share) .. " of the team's)") end
      rc.mvp:SetText(text)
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

    local look = BANNER[res.outcome] or BANNER.defeat
    self.title:SetText(look.text)
    Theme.SetColor(self.title, look.color)
    Theme.SetColor(self.burst, look.color)
    self.burst:SetShown(won)
    self.dungeon:SetText(res.dungeonName)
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

    -- Team XP rows: only when XP was earned.
    local memberCount = res.xp > 0 and math.min(#res.members, 5) or 0
    self.membersBox:SetShown(memberCount > 0)
    self.memberHeader:SetText(won and "Your team" or "Your team (half XP: the run was not cleared)")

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
        self.camp.levels:SetText(Theme.Paint("dim", "Level up: ") .. campLevelsText(camp.levelUps))
      end
    end

    -- Contract progress and new medals.
    local contract = res.contract
    self.contract.data = contract
    self.contract:SetShown(contract ~= nil)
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
    if res.corrupt then
      news[#news + 1] = { icon = Theme.Icon("unknown"), text = "The saved run could not be resumed and was closed safely.", color = "bad" }
    end
    if res.firstClear then
      news[#news + 1] = { icon = Theme.Icon("chest"), text = "First clear bonus collected!", color = "good" }
    end
    if res.unlockedName then
      news[#news + 1] = { icon = UI.Data.dungeonIcon(UI.Data.dungeon(res.unlocked)), text = "New dungeon unlocked: " .. res.unlockedName, color = "good" }
    end
    for _, item in ipairs(res.items) do
      news[#news + 1] = { icon = item.icon, text = "Trophy: " .. item.name, color = "gold" }
    end
    -- The Cleared medal opens the dungeon's Heroic version (Revision 4). The line is the last one and is
    -- the first thing to go when the window is full (the dungeon's card says the same).
    local heroicNews = nil
    if not heroic then
      local opened = false
      for _, m in ipairs(res.medals) do
        if m.id == "cleared" then opened = true end
      end
      local h = opened and UI.Data.heroic(res.dungeon) or nil
      if h and h.unlocked and #news < #self.news then
        news[#news + 1] = { icon = Theme.Icon("heroic"), text = "Heroic unlocked: " .. h.modifier.name, color = "heroic" }
        heroicNews = #news
      end
    end
    local newsCount = math.min(#news, #self.news)
    self.newsBox:SetShown(newsCount > 0)
    self.newsBox:SetHeight(math.max(1, newsCount * NEWS_H))

    -- Stack the sections, in the roomiest layout that fits above the buttons. Whatever room is left over
    -- is shared between the gaps (up to a point), so a short result is not crammed against the top.
    local limit = UI.CONTENT_H - BUTTONS_H - G
    local function stack(density)
      local campH = camp and (CAMP_H + ((campLeveled and not density.terse) and CAMP_LEVELS_H or 0)) or 0
      local membersH = memberCount > 0 and (HEADER_H + memberCount * density.memberH + campH) or 0
      local sections = {
        { self.banner, BANNER_H }, { self.recap, recapH }, { self.totals, TOTALS_H },
      }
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
    -- The "Heroic unlocked" line never costs the medal lines their detail: without room for both, it goes.
    if heroicNews and (density.brief or needed > limit) then
      table.remove(news, heroicNews)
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
          line.text:SetText("Still to earn: " .. table.concat(names, ", ") .. " (point here)")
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
      terse = density.terse and true or false }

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

    -- XP bars: each sweeps from where it was to where it is, wrapping once per level gained.
    for i = 1, 5 do
      local row, m = self.members[i], i <= memberCount and res.members[i] or nil
      row:SetShown(m ~= nil)
      if m then
        row.card:SetCreature({ key = m.key, level = m.level })
        row.name:SetText(m.name)
        local from = m.fromLevel + (m.fromFrac < 1 and m.fromFrac or 0.999)
        local to = m.atCap and m.level or (m.level + m.frac)
        if to < from then to = from end
        local shownLevel = m.fromLevel
        setLevelUp(row, false)
        row.level:SetText("Lv " .. fmtInt(m.fromLevel))
        row.bar:Draw(m.fromFrac)
        tl:Add(t, 0.8, function(p)
          if p >= 1 then
            row.level:SetText("Lv " .. fmtInt(m.level))
            row.bar:Draw(m.atCap and 1 or m.frac)
            setLevelUp(row, m.level > m.fromLevel, m.atCap and "Max level" or "")
            if m.level > shownLevel then sound("levelup") end
            shownLevel = m.level
            return
          end
          local cur = from + (to - from) * W.EaseOut(p)
          local level = math.floor(cur)
          if level > m.level then level = m.level end
          if level > shownLevel then
            shownLevel = level
            setLevelUp(row, true)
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
      local function label(done)
        if done then return Theme.Paint("goldBright", "Contract complete! ") .. c.name end
        return Theme.Paint("gold", "Contract: ") .. c.name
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
          if c.completed then sound("levelup") end
          return
        end
        local cur = c.from + (c.progress - c.from) * W.EaseOut(p)
        bar:Draw(cur / c.need)
        bar:SetText(UI.Data.victories(math.floor(cur + 0.001), c.need))
      end)
      t = t + 0.7
    end

    -- Recruits, one at a time.
    for i = 1, MAX_RECRUITS do
      local r, rec = self.recruits[i], res.recruits[i]
      r:SetShown(rec ~= nil)
      if rec then
        r.card:SetCreature({ key = rec.key, level = rec.level, skill = rec.skill })
        -- Name first (rarity colour: 3-star and boss creatures stand out), then one short tag.
        local def = UI.Data.def(rec.key)
        local rarity = def and def.rarity or 1
        r.name:SetText(rec.name)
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
    for i = 1, #self.medals do
      local chip, m = self.medals[i], i <= medalCount and earned[i] or nil
      chip.medal = m
      chip:SetShown(m ~= nil)
      if m then
        chip.icon:SetTexture(m.icon)
        chip.text:SetText(m.name .. (m.gold > 0 and (Theme.Paint("gold", "  +" .. fmt(m.gold)) ..
          " |T" .. Theme.Icon("gold") .. ":11:11|t") or ""))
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
      if n then
        line.icon:SetTexture(n.icon)
        line.text:SetText(n.text)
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

ns.Screens.results = { create = create, show = show, hide = hide }
