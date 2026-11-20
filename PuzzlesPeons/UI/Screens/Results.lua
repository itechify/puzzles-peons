local ADDON, ns = ...
-- Results: how the finished run went and what it paid. Reads db.lastResult through ns.UI.Data.result() (the
-- only code that knows the core's reward shape). The rewards were granted when the run ended; this screen
-- only presents them, so the presentation can be skipped with a click, or cut short by closing the window,
-- at no cost.
--
-- Top to bottom: banner, recap ("why": what finished the team or how the clear went, a tip after a defeat,
-- best combo, HP, MVP), gold and XP, the team's XP bars, recruits, news (first clear, unlock, trophy).
-- The sections are stacked by a cursor in Present(), so a section that has nothing to show takes no room:
-- a four-member team, a run with no XP or a run with no recruits leave no hole.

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
local MEMBER_H = 36
local MAX_RECRUITS = 6
local RECRUIT_W, RECRUIT_CARD = 62, 46
local RECRUIT_H = RECRUIT_CARD + 4 + LINE * 2
local NEWS_H = 18
local SECTION_GAP = 6
local BUTTONS_H = 38 + G + 4        -- the buttons and the margin under them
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

-- One line of advice after a defeat, from what the result says about it. nil for other outcomes.
local function tipText(res)
  if res.outcome ~= "defeat" then return nil end
  local D = UI.Data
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

  row.level = W.Text(row, "normalSmall", nil, "gold")
  row.level:SetPoint("TOPRIGHT", -4, -4)

  row.pop = W.Text(row, "normalSmall", "LEVEL UP!", "goldBright")
  row.pop:SetPoint("RIGHT", row.level, "LEFT", -8, 0)
  row.pop:Hide()

  row.bar = W.ProgressBar(row, INNER - 44, 11, "xp")
  row.bar:SetPoint("BOTTOMLEFT", 40, 4)

  return row
end

local function createRecruit(parent)
  local r = CreateFrame("Frame", nil, parent)
  r:SetSize(RECRUIT_W, RECRUIT_H)
  r.card = W.CreatureCard(r, RECRUIT_CARD)
  r.card:SetPoint("CENTER", r, "TOP", 0, -RECRUIT_CARD / 2)
  -- Two lines: "Skill Lv 2:" over "cd 5->3", "Max skill:" over "+100 gold".
  r.tag = W.TextBlock(r, "small", RECRUIT_W + 4, LINE * 2, "good")
  r.tag:SetPoint("TOP", r, "TOP", 0, -RECRUIT_CARD - 4)
  r.tag:SetJustifyH("CENTER")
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

  f.goldTip = CreateFrame("Frame", nil, totals)
  f.goldTip:SetPoint("TOPLEFT", 40, 0)
  f.goldTip:SetPoint("BOTTOMRIGHT", totals, "BOTTOM", 0, 0)
  W.Tooltip.Attach(f.goldTip, "Gold earned", "Already in your purse. Spend it on Training and evolutions on the Team screen.")
  f.xpTip = CreateFrame("Frame", nil, totals)
  f.xpTip:SetPoint("TOPLEFT", totals, "TOP", 0, 0)
  f.xpTip:SetPoint("BOTTOMRIGHT", -40, 0)
  W.Tooltip.Attach(f.xpTip, "Experience", {
    "Every member of the team earned this much.",
    { "A lost or abandoned run keeps half of the XP and gold from the floors it cleared.", "dim" } })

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
      local seed = time and time() or nil
      local run = D.game("startRun", res.dungeon, seed)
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
      h = W.TextHeight(rc.tip, 3)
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
    local where = (res.outcome == "abandoned" and "you left on floor " or "the run ended on floor ") .. fmtInt(res.floor)
    if not paid then
      self.nothing:SetText("No XP or gold: " .. where .. ".")
    end

    -- Team XP rows: only when XP was earned.
    local memberCount = res.xp > 0 and math.min(#res.members, 5) or 0
    self.membersBox:SetShown(memberCount > 0)
    local membersH = memberCount > 0 and (HEADER_H + memberCount * MEMBER_H) or 0
    self.membersBox:SetHeight(math.max(1, membersH))
    self.memberHeader:SetText(won and "Your team" or "Your team (half XP: the run was not cleared)")

    -- Recruits.
    local shown = math.min(#res.recruits, MAX_RECRUITS)
    local note = ""
    if shown == 0 then
      if #res.lost > 0 then
        local names = {}
        for i = 1, #res.lost do names[i] = res.lost[i].name end
        note = "Lost with the run: " .. table.concat(names, ", ") .. ". Recruits only join you when you win."
      elseif won then
        note = "No one joined this time. Every miss raises that creature's chance by " .. UI.Data.pityStep() ..
          " for the next run."
      else
        note = "Recruits only join you when you clear the dungeon."
      end
    end
    self.recruitNote:SetText(note)
    self.recruitHeader:SetText(#res.recruits > MAX_RECRUITS and
      ("Recruits (" .. fmtInt(#res.recruits) .. ", first " .. fmtInt(MAX_RECRUITS) .. " shown)") or "Recruits")
    local recruitsH = HEADER_H + 2 + (shown > 0 and RECRUIT_H or W.TextHeight(self.recruitNote, 2))
    self.recruitsBox:SetHeight(recruitsH)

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
    local newsCount = math.min(#news, #self.news)
    self.newsBox:SetShown(newsCount > 0)
    self.newsBox:SetHeight(math.max(1, newsCount * NEWS_H))

    -- Stack the sections. Whatever room is left over is shared between the gaps (up to a point), so a
    -- short result is not crammed against the top.
    local sections = {
      { self.banner, BANNER_H }, { self.recap, recapH }, { self.totals, TOTALS_H },
    }
    if memberCount > 0 then sections[#sections + 1] = { self.membersBox, membersH } end
    sections[#sections + 1] = { self.recruitsBox, recruitsH }
    if newsCount > 0 then sections[#sections + 1] = { self.newsBox, newsCount * NEWS_H } end
    local needed = G
    for i = 1, #sections do needed = needed + sections[i][2] end
    needed = needed + SECTION_GAP * (#sections - 1)
    local room = UI.CONTENT_H - BUTTONS_H - G - needed
    local extra = 0
    if room > 0 then extra = math.min(14, math.floor(room / (#sections - 1))) end
    local y = -G
    for i = 1, #sections do
      local frame, height = sections[i][1], sections[i][2]
      frame:ClearAllPoints()
      frame:SetPoint("TOPLEFT", self, "TOPLEFT", G, y)
      y = y - height - SECTION_GAP - extra
    end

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
        row.pop:Hide()
        row.level:SetText("Lv " .. fmtInt(m.fromLevel))
        row.bar:Draw(m.fromFrac)
        row.bar:SetText("")
        tl:Add(t, 0.8, function(p)
          if p >= 1 then
            row.level:SetText("Lv " .. fmtInt(m.level))
            row.bar:Draw(m.atCap and 1 or m.frac)
            row.bar:SetText(m.atCap and "Max level" or "")
            row.pop:SetShown(m.level > m.fromLevel)
            row.pop:SetAlpha(1)
            if m.level > shownLevel then sound("levelup") end
            shownLevel = m.level
            return
          end
          local cur = from + (to - from) * W.EaseOut(p)
          local level = math.floor(cur)
          if level > m.level then level = m.level end
          if level > shownLevel then
            shownLevel = level
            row.pop:Show()
            sound("levelup")
          end
          row.level:SetText("Lv " .. fmtInt(level))
          row.bar:Draw(cur - level)
        end)
        t = t + 0.18
      end
    end
    if memberCount > 0 then t = t + 0.75 end

    -- Recruits, one at a time.
    for i = 1, MAX_RECRUITS do
      local r, rec = self.recruits[i], res.recruits[i]
      r:SetShown(rec ~= nil)
      if rec then
        r.card:SetCreature({ key = rec.key, level = rec.level, skill = rec.skill })
        -- The core's wording, broken after the colon so it fits under the tile.
        r.tag:SetText((rec.text:gsub(": ", ":\n", 1)))
        if not rec.duplicate then
          Theme.SetColor(r.tag, "good")
          r.card.extraTip = "Added to your collection."
        elseif rec.gold then
          Theme.SetColor(r.tag, "gold")
          r.card.extraTip = "A duplicate. Its skill is already at maximum, so it became gold."
        else
          Theme.SetColor(r.tag, "skill")
          r.card.extraTip = "A duplicate: its active skill now recharges one turn sooner."
        end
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

    -- The skip hint sits in the free strip above the buttons; a full screen has no such strip.
    self.hint:SetShown(room >= 18)
    tl:Add(t + 0.2, 0, function() self.hint:Hide() end)

    self.again:SetOn(res.dungeon ~= nil and UI.Data.dungeon(res.dungeon) ~= nil, "That dungeon is not available.")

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
