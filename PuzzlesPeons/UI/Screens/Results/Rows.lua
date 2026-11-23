local ADDON, ns = ...
-- Results screen: the team member rows and the recruit tiles.
local RU = ns.ResultsUI
local W = ns.Widgets
local Theme = ns.Theme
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

-- One team member: tile, name, XP bar (with its numbers on it) and level, on one line. The roomy and the
-- tight layouts differ only in row height and tile size, so the rows read the same on every result.
local NAME_X, BAR_X, LEVEL_W = 30, 184, 48   -- the name column holds "Mekgineer Thermaplugg" (139 px) with 5% to spare

local function createMemberRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(INNER, MEMBER_H)

  row.card = W.CreatureCard(row, 30, { compact = true })
  row.card:SetPoint("LEFT", 2, 0)

  row.name = W.Text(row, "highlight", nil, "text")
  row.name:SetPoint("LEFT", NAME_X, 0)
  row.name:SetWidth(BAR_X - NAME_X - 6)
  row.name:SetJustifyH("LEFT")
  if row.name.SetWordWrap then row.name:SetWordWrap(false) end

  row.level = W.Text(row, "normalSmall", nil, "gold")
  row.level:SetPoint("RIGHT", -4, 0)

  row.bar = W.ProgressBar(row, INNER - BAR_X - LEVEL_W, 13, "xp")
  row.bar:SetPoint("LEFT", BAR_X, 0)

  return row
end

-- compact: the tight row height (and a smaller tile); the layout is the same.
local function layoutMemberRow(row, compact)
  row.compact = compact
  row:SetHeight(compact and MEMBER_COMPACT_H or MEMBER_H)
  row.card:SetScale(compact and 0.66 or 0.8)
end

-- The bar's text: "Level up!" in front of the XP numbers when the member gained a level.
local function setLevelUp(row, on, restText)
  restText = restText or ""
  if on then
    row.bar:SetText("Level up!" .. (restText ~= "" and ("  " .. restText) or ""))
  else
    row.bar:SetText(restText)
  end
  Theme.SetColor(row.level, on and "goldBright" or "gold")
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
  -- The screen sets the widths from the row's pitch (RU.placeRecruit); the tag hangs right under the name,
  -- whether that takes one line or two.
  r.name = W.TextBlock(r, "small", RECRUIT_W + 8, LINE * 2, "text")
  r.name:SetPoint("TOP", r, "TOP", 0, -RECRUIT_CARD - 3)
  r.name:SetJustifyH("CENTER")
  r.tag = W.Text(r, "small", nil, "good")
  r.tag:SetPoint("TOP", r.name, "BOTTOM", 0, -1)
  r.tag:SetWidth(RECRUIT_W + 4)
  r.tag:SetJustifyH("CENTER")
  if r.tag.SetWordWrap then r.tag:SetWordWrap(false) end
  return r
end

-- Puts recruit tile i of `shown` in the row: the tiles share the row's width up to a roomy pitch and sit
-- centred, so each caption has its own column. On a full row a name may use a few pixels of its
-- neighbours' gap (names are centred; "Thermaplugg" still fits); the tags never do.
local function placeRecruit(r, i, shown, y)
  local pitch = math.min(96, math.floor(INNER / math.max(1, shown)))
  local x0 = math.floor((INNER - pitch * shown) / 2)
  r:ClearAllPoints()
  r:SetPoint("TOPLEFT", x0 + (i - 1) * pitch, y)
  r:SetWidth(pitch)
  r.name:SetWidth(pitch < 72 and (pitch + 6) or (pitch - 4))
  r.tag:SetWidth(pitch - 2)
end


RU.createMemberRow = createMemberRow
RU.layoutMemberRow = layoutMemberRow
RU.setLevelUp = setLevelUp
RU.campLevelsText = campLevelsText
RU.createRecruit = createRecruit
RU.placeRecruit = placeRecruit
