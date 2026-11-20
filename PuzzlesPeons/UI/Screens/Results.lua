local ADDON, ns = ...
-- Results: what the finished run paid. Reads db.lastResult through ns.UI.Data.result() (the only code that
-- knows the core's reward shape). The rewards were granted when the run ended; this screen only presents
-- them, so the presentation can be skipped with a click, or cut short by closing the window, at no cost.

local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local Util = ns.Util

ns.Screens = ns.Screens or {}

local G = Theme.GRID
local INNER = 400 - G * 2
local MEMBER_H = 44
local MAX_RECRUITS = 6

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
-- Rows
---------------------------------------------------------------------------------------------------

local function createMemberRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(INNER, MEMBER_H)

  row.card = W.CreatureCard(row, 38, { compact = true })
  row.card:SetPoint("LEFT", 2, 0)

  row.name = W.Text(row, "highlight", nil, "text")
  row.name:SetPoint("TOPLEFT", 50, -5)
  row.name:SetJustifyH("LEFT")

  row.level = W.Text(row, "normalSmall", nil, "gold")
  row.level:SetPoint("TOPRIGHT", -4, -6)

  row.pop = W.Text(row, "normalSmall", "LEVEL UP!", "goldBright")
  row.pop:SetPoint("RIGHT", row.level, "LEFT", -8, 0)
  row.pop:Hide()

  row.bar = W.ProgressBar(row, INNER - 54, 12, "xp")
  row.bar:SetPoint("BOTTOMLEFT", 50, 6)

  return row
end

local function createRecruit(parent)
  local r = CreateFrame("Frame", nil, parent)
  r:SetSize(56, 78)
  r.card = W.CreatureCard(r, 52)
  r.card:SetPoint("CENTER", r, "TOP", 0, -28)
  r.tag = W.Text(r, "normalSmall", nil, "good")
  r.tag:SetPoint("BOTTOM", 0, 2)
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
  banner:SetSize(INNER, 92)
  banner:SetPoint("TOP", 0, -G)
  W.TintPanel(banner, "leatherDark")
  f.banner = banner

  f.burst = banner:CreateTexture(nil, "BACKGROUND", nil, 1)
  f.burst:SetTexture(Theme.Tex("star"))
  f.burst:SetBlendMode("ADD")
  f.burst:SetSize(280, 76)
  f.burst:SetPoint("CENTER", 0, 4)

  -- The title sits in a holder so it can scale in around its own centre.
  f.titleHolder = CreateFrame("Frame", nil, banner)
  f.titleHolder:SetSize(INNER - G * 2, 40)
  f.titleHolder:SetPoint("TOP", 0, -G - 2)
  f.title = bigText(f.titleHolder, 30)
  f.title:SetPoint("CENTER", 0, 0)

  f.dungeon = W.Text(banner, "normal", nil, "text")
  f.dungeon:SetPoint("TOP", 0, -52)
  f.floors = W.Text(banner, "small", nil, "dim")
  f.floors:SetPoint("TOP", 0, -70)

  -- Totals: gold and XP.
  local totals = CreateFrame("Frame", nil, f)
  totals:SetSize(INNER, 30)
  totals:SetPoint("TOP", 0, -108)
  f.totals = totals

  f.goldIcon = totals:CreateTexture(nil, "ARTWORK")
  f.goldIcon:SetSize(22, 22)
  f.goldIcon:SetPoint("LEFT", 56, 0)
  f.goldIcon:SetTexture(Theme.Icon("gold"))
  f.goldIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  f.goldText = W.Text(totals, "header", nil, "gold")
  f.goldText:SetPoint("LEFT", f.goldIcon, "RIGHT", 6, 0)

  f.xpIcon = totals:CreateTexture(nil, "ARTWORK")
  f.xpIcon:SetSize(22, 22)
  f.xpIcon:SetPoint("LEFT", totals, "CENTER", 24, 0)
  f.xpIcon:SetTexture(Theme.Icon("xp"))
  f.xpIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  f.xpText = W.Text(totals, "header", nil, "text")
  f.xpText:SetPoint("LEFT", f.xpIcon, "RIGHT", 6, 0)
  Theme.SetColor(f.xpText, { 0.80, 0.65, 1.00 })

  local goldTip = CreateFrame("Frame", nil, totals)
  goldTip:SetPoint("TOPLEFT", 40, 0)
  goldTip:SetPoint("BOTTOMRIGHT", totals, "BOTTOM", 0, 0)
  W.Tooltip.Attach(goldTip, "Gold earned", "Already in your purse. Spend it on Training and evolutions on the Team screen.")
  local xpTip = CreateFrame("Frame", nil, totals)
  xpTip:SetPoint("TOPLEFT", totals, "TOP", 0, 0)
  xpTip:SetPoint("BOTTOMRIGHT", -40, 0)
  W.Tooltip.Attach(xpTip, "Experience", "Every member of the team earned this much.")

  -- Team XP.
  f.memberHeader = W.Header(f, "Your team", INNER)
  f.memberHeader:SetPoint("TOPLEFT", G, -146)
  f.members = {}
  for i = 1, 5 do
    local row = createMemberRow(f)
    row:SetPoint("TOPLEFT", G, -166 - (i - 1) * MEMBER_H)
    f.members[i] = row
  end

  -- Recruits.
  f.recruitHeader = W.Header(f, "Recruits", INNER)
  f.recruitHeader:SetPoint("TOPLEFT", G, -392)
  f.recruits = {}
  for i = 1, MAX_RECRUITS do
    local r = createRecruit(f)
    r:SetPoint("TOPLEFT", G + 6 + (i - 1) * 62, -412)
    f.recruits[i] = r
  end
  f.recruitNote = W.TextBlock(f, "small", INNER - G * 2, 40, "dim")
  f.recruitNote:SetPoint("TOPLEFT", G * 2, -418)

  -- Trophies, unlocks and other news.
  f.news = {}
  for i = 1, 3 do
    local line = CreateFrame("Frame", nil, f)
    line:SetSize(INNER, 20)
    line:SetPoint("TOPLEFT", G, -498 - (i - 1) * 22)
    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetSize(18, 18)
    line.icon:SetPoint("LEFT", 8, 0)
    line.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    line.text = W.Text(line, "highlight", nil, "text")
    line.text:SetPoint("LEFT", 32, 0)
    line.text:SetJustifyH("LEFT")
    f.news[i] = line
  end

  f.hint = W.Text(f, "small", "Click anywhere to skip", "dim")
  f.hint:SetPoint("BOTTOM", 0, 58)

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

  -- Fills every widget with the result and schedules the reveal on the timeline. Each step's final call
  -- (p = 1) leaves its widgets in the end state, so skipping and watching end up identical.
  function f:Present(res, instant)
    local tl = self.timeline
    tl:Stop()
    self.result = res

    local look = BANNER[res.outcome] or BANNER.defeat
    self.title:SetText(look.text)
    Theme.SetColor(self.title, look.color)
    Theme.SetColor(self.burst, look.color)
    self.burst:SetShown(res.outcome == "victory")
    self.dungeon:SetText(res.dungeonName)
    local floorText = "Floors cleared: " .. fmtInt(res.floorsCleared) .. " of " .. fmtInt(res.floors)
    if res.turns > 0 then floorText = floorText .. "     Turns: " .. fmtInt(res.turns) end
    self.floors:SetText(floorText)

    local t = 0
    tl:Add(t, 0.35, function(p)
      self.titleHolder:SetAlpha(p)
      self.titleHolder:SetScale(0.7 + 0.3 * W.EaseBack(p))
      self.burst:SetAlpha(0.55 * p)
    end)
    t = t + 0.45

    -- Totals count up.
    local coinPlayed = false
    tl:Add(t, 0.6, function(p)
      if not coinPlayed then
        coinPlayed = true
        if res.gold > 0 then sound("coin") end
      end
      local e = W.EaseOut(p)
      self.goldText:SetText("+" .. fmt(math.floor(res.gold * e + 0.5)))
      self.xpText:SetText("+" .. fmt(math.floor(res.xp * e + 0.5)) .. " XP each")
      self.totals:SetAlpha(0.3 + 0.7 * p)
    end)
    t = t + 0.5

    -- XP bars: each sweeps from where it was to where it is, wrapping once per level gained.
    for i = 1, 5 do
      local row, m = self.members[i], res.members[i]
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
    t = t + 0.75

    -- Recruits, one at a time.
    local shown = math.min(#res.recruits, MAX_RECRUITS)
    for i = 1, MAX_RECRUITS do
      local r, rec = self.recruits[i], res.recruits[i]
      r:SetShown(rec ~= nil)
      if rec then
        r.card:SetCreature({ key = rec.key, level = rec.level, skill = rec.skill })
        if not rec.duplicate then
          r.tag:SetText("New!")
          Theme.SetColor(r.tag, "good")
        elseif rec.gold then
          r.tag:SetText("+" .. fmt(rec.gold) .. "g")
          Theme.SetColor(r.tag, "gold")
          r.card.extraTip = "Its skill is already at maximum, so the duplicate became gold."
        else
          r.tag:SetText("Skill up!")
          Theme.SetColor(r.tag, { 0.80, 0.65, 1.00 })
          r.card.extraTip = "A duplicate: its active skill now recharges one turn sooner."
        end
        if not rec.duplicate then r.card.extraTip = "Added to your collection." end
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
    local note = ""
    if shown == 0 then
      if #res.lost > 0 then
        local names = {}
        for i = 1, #res.lost do names[i] = res.lost[i].name end
        note = "Lost with the run: " .. table.concat(names, ", ") .. ". Recruits only join you when you win."
      elseif res.outcome == "victory" then
        note = "No one joined this time. Every enemy has its own chance to be recruited."
      else
        note = "Recruits only join you when you clear the dungeon."
      end
    elseif #res.recruits > MAX_RECRUITS then
      note = ""
    end
    self.recruitNote:SetText(note)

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

    self.hint:Show()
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
