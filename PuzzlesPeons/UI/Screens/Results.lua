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
-- once the stack is too tall for the window, so Present() falls back to shorter team rows (the same
-- one-line layout, closer together), then to tighter gaps (DENSITY).

-- The screen is split into UI/Screens/Results/*.lua (Recap, Rows, Screen), loaded in that order after
-- this file, which holds the layout constants they share through ns.ResultsUI.
local RU = {}
ns.ResultsUI = RU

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
local MEMBER_H, MEMBER_COMPACT_H = 28, 24   -- one line each: roomy and tight
local CAMP_H, CAMP_LEVELS_H = 18, 14
local CONTRACT_H = 24
local MEDALS_H = 22
local RANKED_H = 44                  -- the score-ranked dungeon line: the rank, the score and its four parts (Revision 9)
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
local CANDLES_H = 18                -- the Candles this run paid, with where they came from (#52)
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


RU.G = G
RU.LINE = LINE
RU.INNER = INNER
RU.BANNER_H = BANNER_H
RU.TOTALS_H = TOTALS_H
RU.HEADER_H = HEADER_H
RU.MEMBER_H = MEMBER_H
RU.MEMBER_COMPACT_H = MEMBER_COMPACT_H
RU.CAMP_LEVELS_H = CAMP_LEVELS_H
RU.CAMP_H = CAMP_H
RU.CONTRACT_H = CONTRACT_H
RU.MEDALS_H = MEDALS_H
RU.RANKED_H = RANKED_H
RU.MEDAL_CHIP_X = MEDAL_CHIP_X
RU.MEDAL_CHIP_W = MEDAL_CHIP_W
RU.MISSED_H = MISSED_H
RU.SUPPLY_PAD = SUPPLY_PAD
RU.DENSITY = DENSITY
RU.MAX_RECRUITS = MAX_RECRUITS
RU.RECRUIT_W = RECRUIT_W
RU.RECRUIT_CARD = RECRUIT_CARD
RU.RECRUIT_H = RECRUIT_H
RU.NEWS_H = NEWS_H
RU.CANDLES_H = CANDLES_H
RU.BUTTONS_H = BUTTONS_H
RU.BADGE_W = BADGE_W
RU.BADGE_H = BADGE_H
RU.RECAP_PAD = RECAP_PAD
RU.RECAP_W = RECAP_W
RU.fmt = fmt
RU.BANNER = BANNER
RU.bigText = bigText
