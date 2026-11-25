local ADDON, ns = ...
-- Home: the hub. Top to bottom: the header row (Supplies button, the two supply slots, gold), a "Continue
-- run" banner while a run is in progress, the dungeon list (three cards at a time, scrolled with the mouse
-- wheel or the "N more" tabs beside the "Dungeons" title; each card has its state or the next medal's goal, likely drops,
-- the medals and a Start button each; a card whose Heroic version is open also has a Normal/Heroic switch,
-- and its Heroic face shows the modifier instead of the drops), the recruitment contract panel (locked / choose / target with
-- progress), the "Next:" goal line, the one-time helper hint, and a summary of the current team with its
-- leader and helper skills. The contract picker and the Supplies shop are modal panels over the content area.
-- The dungeons screen is this screen (see UI/Screens/Dungeons.lua).

-- The screen is split into UI/Screens/Home/*.lua (Dungeons, List, Contracts, Supplies, Next, Screen), loaded in
-- that order after this file, which holds the layout constants they share through ns.HomeUI.
local HU = {}
ns.HomeUI = HU

local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local Util = ns.Util

ns.Screens = ns.Screens or {}

local G = Theme.GRID
local LINE = Theme.LINE
local WIDTH = 400
local INNER = WIDTH - G * 2          -- 384
local ROW_H, ROW_GAP = 80, 4
local LIST_H = ROW_H * 3 + ROW_GAP * 2   -- 248
local BANNER_H = 32
local TEAM_H = 172
-- Six team cards (#62): the five own ones TEAM_CARD_GAP apart, the borrowed helper after TEAM_HELPER_GAP.
local TEAM_CARD, TEAM_CARD_GAP, TEAM_HELPER_GAP = 48, 4, 12
local TEXT_X = 68                    -- dungeon row: text column, right of the icon well
local TEXT_W = INNER - TEXT_X - 12   -- 304
local START_W = 88
local SIDE_W = TEXT_W - START_W - 6  -- 210: the two lines that share their height with the Start button
local MAX_DROPS = 4
local MEDAL, MEDAL_GAP = 20, 3
local MEDAL_SMALL, MEDAL_SMALL_GAP = 16, 2   -- when the name, the switch and four medals crowd the row
local MAX_MEDALS = 4                 -- Cleared, Swift, Restricted and (Revision 4) Heroic
local MODE_W, MODE_H = 86, 18        -- the Normal/Heroic switch in a card's name row
local CONTRACT_H, CONTRACT_LOCKED_H = 58, 28
local CALLOUT_H = 32
local SECTION_GAP, TIGHT_GAP = 6, 4
local NEXT_H, NEXT_TIGHT_H = 22, 18  -- the "Next:" line: one line of text (two add a line's height)
local MESSAGE_H = 16
local WELL = 20                      -- a supply slot in the header row
local SUPPLY_BUTTON_W = 78             -- the Supplies button left of the slots

-- Contract picker (a modal over the content area).
local PICK_W, PICK_H = 368, 592
local PICK_ROW_H, PICK_ROW_GAP, PICK_ROWS = 56, 4, 8
local PICK_LIST_H = PICK_ROW_H * PICK_ROWS + PICK_ROW_GAP * (PICK_ROWS - 1)   -- 476
local PICK_COL_W = PICK_W - 16 - 12                                           -- 340: beside the scroll track
local PICK_LEVEL = 25                -- above the nav strip (+20), below the confirm dialog (+40)

-- Supplies shop (a modal like the picker).
local SUP_W = 368
local SUP_ROW_H, SUP_ROW_GAP, SUP_ROWS = 54, 4, 5
local SUP_LIST_H = SUP_ROW_H * SUP_ROWS + SUP_ROW_GAP * (SUP_ROWS - 1)        -- 286
local SUP_COL_W = SUP_W - 16 - 12                                             -- 340
local SUP_SLOT_H = 40
local SUP_LIST_Y = -134
local SUP_H = -SUP_LIST_Y + SUP_LIST_H + 8 + 28 + 10                          -- 466
local SUP_BUTTON_W = 82

local fmtInt = Util.fmtInt
local function fmt(n) return Util.fmtThousands(n or 0) end


HU.G = G
HU.LINE = LINE
HU.INNER = INNER
HU.ROW_H = ROW_H
HU.ROW_GAP = ROW_GAP
HU.LIST_H = LIST_H
HU.BANNER_H = BANNER_H
HU.TEAM_H = TEAM_H
HU.TEAM_CARD = TEAM_CARD
HU.TEAM_CARD_GAP = TEAM_CARD_GAP
HU.TEAM_HELPER_GAP = TEAM_HELPER_GAP
HU.TEXT_X = TEXT_X
HU.TEXT_W = TEXT_W
HU.START_W = START_W
HU.SIDE_W = SIDE_W
HU.MAX_DROPS = MAX_DROPS
HU.MEDAL = MEDAL
HU.MEDAL_GAP = MEDAL_GAP
HU.MEDAL_SMALL = MEDAL_SMALL
HU.MEDAL_SMALL_GAP = MEDAL_SMALL_GAP
HU.MAX_MEDALS = MAX_MEDALS
HU.MODE_H = MODE_H
HU.MODE_W = MODE_W
HU.CONTRACT_H = CONTRACT_H
HU.CONTRACT_LOCKED_H = CONTRACT_LOCKED_H
HU.CALLOUT_H = CALLOUT_H
HU.TIGHT_GAP = TIGHT_GAP
HU.SECTION_GAP = SECTION_GAP
HU.NEXT_TIGHT_H = NEXT_TIGHT_H
HU.NEXT_H = NEXT_H
HU.MESSAGE_H = MESSAGE_H
HU.WELL = WELL
HU.SUPPLY_BUTTON_W = SUPPLY_BUTTON_W
-- #82: the Supplies button's left edge in the screen's own x, for `capacity` supply slots (Rank 20 adds the third).
-- Screen.lua places the slots and the button from the same numbers; the "N more" tabs (List.lua) stop short of it.
function HU.suppliesLeft(capacity)
  local slots = math.max(1, capacity or 2)
  return WIDTH - G - 74 - (slots - 1) * (WELL + 3) - WELL - 4 - SUPPLY_BUTTON_W
end
HU.PICK_H = PICK_H
HU.PICK_W = PICK_W
HU.PICK_ROW_GAP = PICK_ROW_GAP
HU.PICK_ROW_H = PICK_ROW_H
HU.PICK_LIST_H = PICK_LIST_H
HU.PICK_COL_W = PICK_COL_W
HU.PICK_LEVEL = PICK_LEVEL
HU.SUP_W = SUP_W
HU.SUP_ROW_H = SUP_ROW_H
HU.SUP_ROW_GAP = SUP_ROW_GAP
HU.SUP_LIST_H = SUP_LIST_H
HU.SUP_COL_W = SUP_COL_W
HU.SUP_SLOT_H = SUP_SLOT_H
HU.SUP_LIST_Y = SUP_LIST_Y
HU.SUP_H = SUP_H
HU.SUP_BUTTON_W = SUP_BUTTON_W
HU.fmt = fmt
