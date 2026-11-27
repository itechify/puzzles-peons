local ADDON, ns = ...
-- Shared look: colours, fonts, backdrops, texture paths. Owned by the shell UI; other UI files only read it.

local Theme = {}
ns.Theme = Theme

Theme.MEDIA = "Interface\\AddOns\\PuzzlesPeons\\Media\\"

-- Layout grid: every gap and padding in the shell is a multiple of this.
Theme.GRID = 8

-- Animation intensity (db.settings.anim) as a duration multiplier. These are the numbers the Settings
-- screen describes to the player ("about 50% of the normal time"), so they are written once, here.
-- The battle screen and the board keep their own copies of the same numbers (Battle.lua animK,
-- BoardView.lua intensity): change all three together, or better, have those two read this table.
-- The shell's own reveals (results, starter) treat "minimal" as instant.
Theme.ANIM = { full = 1, reduced = 0.6, minimal = 0.15 } -- read by Battle, BoardView, Settings

Theme.colors = {
  gold = { 1.00, 0.82, 0.00 },
  text = { 0.95, 0.92, 0.85 },
  dim = { 0.74, 0.70, 0.62 },            -- #112: secondary text, readable on leather at UI scale 0.64
  good = { 0.35, 0.95, 0.40 },
  bad = { 1.00, 0.30, 0.25 },
  hp = { 0.20, 0.80, 0.25 },
  hpLow = { 0.90, 0.25, 0.15 },
  panel = { 0.06, 0.05, 0.04, 0.94 },
  panelLight = { 0.14, 0.12, 0.09, 0.92 },
  border = { 0.55, 0.45, 0.28, 1 },

  -- Shell additions.
  goldBright = { 1.00, 0.92, 0.45 },
  goldDim = { 0.72, 0.58, 0.20 },
  xp = { 0.55, 0.35, 0.95 },
  rested = { 0.30, 0.63, 1.00 },
  rcv = { 1.00, 0.55, 0.75 },
  atk = { 1.00, 0.55, 0.30 },
  wood = { 0.20, 0.13, 0.08, 1 },        -- dark wood fill
  woodLight = { 0.33, 0.23, 0.14, 1 },   -- lit wood (hover)
  leather = { 0.50, 0.40, 0.28, 1 },     -- tint over the parchment texture: warm, dark enough for light text
  leatherDark = { 0.30, 0.24, 0.17, 1 },
  inset = { 0.03, 0.025, 0.02, 0.85 },   -- recessed wells (bars, slots)
  borderDim = { 0.32, 0.26, 0.17, 1 },
  borderBright = { 0.95, 0.78, 0.35, 1 },
  titleBar = { 0.24, 0.07, 0.05, 1 },    -- deep banner red
  titleBarEdge = { 0.75, 0.58, 0.22, 1 },
  shade = { 0, 0, 0, 0.72 },             -- modal dimmer
  white = { 1, 1, 1, 1 },
  victory = { 1.00, 0.85, 0.25 },
  defeat = { 0.85, 0.22, 0.18 },
  contract = { 0.82, 0.54, 0.12 },       -- contract progress bars
  skill = { 0.80, 0.65, 1.00 },          -- skill levels and XP amounts
  warn = { 1.00, 0.72, 0.25 },           -- "a little under-levelled", cautions
  heroic = { 1.00, 0.56, 0.38 },         -- Heroic dungeons (Revision 4): tags, the toggle, the modifier's name
  heroicFill = { 0.52, 0.16, 0.10, 1 },  -- the lit half of the Normal/Heroic toggle, the results badge
  leatherHeroic = { 0.52, 0.25, 0.19, 1 }, -- a dungeon card showing its Heroic face
}

-- Font objects that exist in every modern client.
Theme.fonts = {
  title = "GameFontNormalHuge",
  header = "GameFontNormalLarge",
  normal = "GameFontNormal",
  highlight = "GameFontHighlight",
  small = "GameFontHighlightSmall",
  number = "NumberFontNormal",
  disabled = "GameFontDisable",

  -- Shell additions.
  highlightLarge = "GameFontHighlightLarge",
  normalSmall = "GameFontNormalSmall",
  disabledSmall = "GameFontDisableSmall",
}

-- Body text is never smaller than this at window scale 1. The stock "Small" font objects are 10 px, so
-- Theme.FloorFont raises a font string that inherits one of them, keeping the object's own font file, flags,
-- colour and shadow (a font-replacing UI skin still applies).
Theme.MIN_TEXT = 11
-- Line height of body text: use it for the height of wrapped blocks (lines * Theme.LINE).
Theme.LINE = 13

function Theme.FloorFont(fs, minSize)
  if not (fs and fs.GetFont and fs.SetFont) then return end
  minSize = minSize or Theme.MIN_TEXT
  local path, size, flags = fs:GetFont()
  if path and size and size < minSize - 0.05 then
    pcall(fs.SetFont, fs, path, minSize, flags or "")
  end
end

Theme.backdrops = {
  window = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 },
  },
  panel = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  },
  -- The window's border without a fill: MainFrame draws its own dark-wood background.
  windowFrame = {
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 },
  },
  -- Border only: the fill is a separate texture (parchment, flat colour) drawn by Widgets.
  frame = {
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  },
  thin = {
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
  },
}

-- Texture paths. `ns.AssetIds.textures` (checked against the client's files by the extraction tool) wins;
-- the fallbacks here are the long-standing client paths for the same art.
local TEXTURE_FALLBACK = {
  dialogBorder = "Interface\\DialogFrame\\UI-DialogBox-Border",
  dialogBackground = "Interface\\DialogFrame\\UI-DialogBox-Background",
  tooltipBorder = "Interface\\Tooltips\\UI-Tooltip-Border",
  parchment = "Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal",
  portraitMask = "Interface\\CharacterFrame\\TempPortraitAlphaMask",
  statusBar = "Interface\\TargetingFrame\\UI-StatusBar",
  actionGlow = "Interface\\Buttons\\UI-ActionButton-Border",
  star = "Interface\\Cooldown\\star4",
  castingSpark = "Interface\\CastingBar\\UI-CastingBar-Spark",
  buttonHighlight = "Interface\\Buttons\\UI-Common-MouseHilight",
}

local ICON_FALLBACK = {
  unknown = "Interface\\Icons\\INV_Misc_QuestionMark",
  addon = "Interface\\Icons\\INV_Misc_Head_Murloc_01",
  gold = "Interface\\Icons\\INV_Misc_Coin_01",
  -- Revision 2 (contracts, medals, camp, helper hint). Each path is in this client's listfile
  -- (tools/check_paths.py); they are written out in full so that tool and the art exporter see them.
  contract = "Interface\\Icons\\INV_Scroll_03",
  medalCleared = "Interface\\Icons\\Achievement_Dungeon_ClassicDungeonMaster",
  medalSwift = "Interface\\Icons\\INV_Misc_PocketWatch_01",
  medalRestricted = "Interface\\Icons\\Spell_Frost_ChainsOfIce",
  camp = "Interface\\Icons\\Spell_Fire_Fire",
  helper = "Interface\\Icons\\INV_Misc_GroupNeedMore",
  -- Revision 3 (the Supplies button and an empty supply slot).
  supplies = "Interface\\Icons\\INV_Misc_Bag_08",
  -- Revision 4 (Heroic dungeons): the fourth medal, and the skull that tags a Heroic run.
  medalHeroic = "Interface\\Icons\\Achievement_Dungeon_GloryoftheHero",
  heroic = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
  -- UI pass: the away page's Feats line had the tournament's helmet.
  feats = "Interface\\Icons\\Achievement_General",
}
Theme.ICON_FALLBACK = ICON_FALLBACK -- read by /pp check
Theme.TEXTURE_FALLBACK = TEXTURE_FALLBACK

-- Medal id ("cleared" | "swift" | "restricted" | "heroic") -> Theme.Icon key.
Theme.MEDAL_ICON = { cleared = "medalCleared", swift = "medalSwift", restricted = "medalRestricted", heroic = "medalHeroic" }

function Theme.Tex(key)
  local verified = ns.AssetIds and ns.AssetIds.textures
  return (verified and verified[key]) or TEXTURE_FALLBACK[key]
end

function Theme.Icon(key)
  local verified = ns.AssetIds and ns.AssetIds.icons
  return (verified and verified[key]) or ICON_FALLBACK[key] or ICON_FALLBACK.unknown
end

-- Rarity (1..4 stars) name colours.
Theme.rarity = {
  [1] = { 0.90, 0.90, 0.90 },
  [2] = { 0.35, 0.80, 1.00 },
  [3] = { 0.80, 0.50, 1.00 },
  [4] = { 1.00, 0.75, 0.25 },
}

-- Colour of an orb attribute ("fire", ...), or neutral grey when unknown.
function Theme.AttrColor(attr)
  local info = ns.Orbs and ns.Orbs.info and ns.Orbs.info[attr]
  if info and info.color then return info.color end
  return Theme.colors.dim
end

-- "|cffRRGGBBtext|r" from a colour key or an {r,g,b} table.
function Theme.Paint(key, text)
  local c = Theme.colors[key] or key
  return string.format("|cff%02x%02x%02x%s|r",
    math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5), tostring(text))
end

-- Applies a named backdrop to a frame created with "BackdropTemplate".
function Theme.ApplyBackdrop(frame, style, bg, border)
  local def = Theme.backdrops[style or "panel"] or Theme.backdrops.panel
  if not frame.SetBackdrop then return end
  frame:SetBackdrop(def)
  if def.bgFile then
    local c = bg or (style == "window" and { 1, 1, 1, 1 } or Theme.colors.panel)
    frame:SetBackdropColor(c[1], c[2], c[3], c[4] or 1)
  end
  local b = border or (style == "window" and { 1, 1, 1, 1 } or Theme.colors.border)
  frame:SetBackdropBorderColor(b[1], b[2], b[3], b[4] or 1)
end

function Theme.SetColor(region, key)
  local c = Theme.colors[key] or key
  if region.SetTextColor then region:SetTextColor(c[1], c[2], c[3], c[4] or 1)
  elseif region.SetVertexColor then region:SetVertexColor(c[1], c[2], c[3], c[4] or 1) end
end
