local ADDON, ns = ...
-- Results screen: the team member rows and the recruit tiles.
local RU = ns.ResultsUI
local W = ns.Widgets
local UI = ns.UI
local LINE = RU.LINE
local INNER = RU.INNER
local MEMBER_COMPACT_H = RU.MEMBER_COMPACT_H
local MEMBER_H = RU.MEMBER_H
local RECRUIT_CARD = RU.RECRUIT_CARD
local RECRUIT_W = RU.RECRUIT_W
local RECRUIT_H = RU.RECRUIT_H
local fmtInt = ns.Util.fmtInt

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

-- "Timber Wolf Lv 3, Boar Lv 2 and 3 more": as many names as fit on one line. maxChars (default 46) is the
-- first guess; the caller measures and asks again with fewer when the line is still too wide.
local function campLevelsText(levelUps, maxChars)
  local D = UI.Data
  local text, shown = "", 0
  for i = 1, #levelUps do
    local lu = levelUps[i]
    local part = D.shortName(lu.key) .. " Lv " .. fmtInt(lu.level)
    if shown > 0 and #text + #part > (maxChars or 46) then break end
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
  -- A little wider than the slot (the slots are 1 px apart and names are centred): "Thermaplugg" fits.
  r.name = W.TextBlock(r, "small", RECRUIT_W + 8, LINE * 2, "text")
  r.name:SetPoint("TOP", r, "TOP", 0, -RECRUIT_CARD - 3)
  r.name:SetJustifyH("CENTER")
  r.tag = W.Text(r, "small", nil, "good")
  r.tag:SetPoint("TOP", r, "TOP", 0, -RECRUIT_CARD - 4 - LINE * 2)
  r.tag:SetWidth(RECRUIT_W + 4)
  r.tag:SetJustifyH("CENTER")
  if r.tag.SetWordWrap then r.tag:SetWordWrap(false) end
  return r
end


RU.createMemberRow = createMemberRow
RU.layoutMemberRow = layoutMemberRow
RU.setLevelUp = setLevelUp
RU.campLevelsText = campLevelsText
RU.createRecruit = createRecruit
