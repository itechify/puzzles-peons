local ADDON, ns = ...
-- The finale (#120): a full-window page after the last chain clear (Blackrock Depths). It opens once per save:
--   * on the Results screen of the win that cleared the chain, Continue opens it (UI/Screens/Results/Screen.lua);
--   * a save that cleared the chain before this build sees it on its next open, ahead of the away page (UI/Away.lua).
-- Help's Credits topic opens it by hand with FinaleUI.Show(); on a save that has not cleared the chain it is the credits
-- page only (no "The Emperor has fallen"). It changes nothing in the game: its "seen" flag is the shell's own
-- (profile.tutorial.finale, UI/Data/Finale.lua). Toasts wait while it is open (UI/Toasts.lua).
local UI = ns.UI
local W = ns.Widgets
local Theme = ns.Theme

local FN = ns.FinaleUI or {}
ns.FinaleUI = FN

-- On for players; tools/qa/lib.mjs patches it off in memory for the scenarios that do not ask for it (QA's `finale`
-- option), as it does the away page.
FN.AUTO = true

local W_PAGE = 400
local ART_H = 210        -- the painted backdrop's height
local ART_FOCUS = 558 / 1024 -- the crop's centre on the tile: a gate, with a brazier burning in front of it
local FADE_BANDS = 10    -- the backdrop fades into the page through this many bands (no gradient API needed)
local PORTRAIT = 54
local PORTRAIT_GAP = 8
local TEXT_W = 336
local STAT_ROW_H = 22
local GOAL_ROW_H = 22
local CREDITS_DROP = 110 -- the credits page's title, this far under the backdrop
local LEVEL = 40         -- above the away page (31) and the nav strip (20)
local BG = { 0.045, 0.035, 0.03, 1 }

local TITLE_EARNED = "The Emperor has fallen"
local TITLE_CREDITS = "Puzzles & Peons"
local STORY = "Thaurissan is beaten and the Dark Iron throne sits empty. Your team has fought its way here from Elwynn Forest."
local THANKS = "Thanks for playing Puzzles & Peons."
local CREDITS = "Made by egberticus on Discord (itechify on GitHub)."

local function setColor(tex, c, a)
  tex:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1)
end

local function create()
  local f = CreateFrame("Button", nil, UI.frame and UI.frame.content or UIParent)
  f:SetAllPoints()
  f:SetFrameLevel(f:GetParent():GetFrameLevel() + LEVEL)
  f:EnableMouse(true)
  if f.EnableMouseWheel then
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function() end)
  end
  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints()
  setColor(f.bg, BG)
  -- Everything else sits on the body, which fades up over the opaque background (Home never shows through).
  local b = CreateFrame("Frame", nil, f)
  b:SetAllPoints()
  f.body = b

  -- The backdrop: Blackrock Depths' painted far layer and its braziers (the middle layer), cropped to the window and
  -- scaled to ART_H.
  f.art = b:CreateTexture(nil, "BORDER")
  f.art:SetPoint("TOPLEFT", 0, 0)
  f.art:SetPoint("TOPRIGHT", 0, 0)
  f.art:SetHeight(ART_H)
  f.artMid = b:CreateTexture(nil, "BORDER", nil, 1)
  f.artMid:SetAllPoints(f.art)
  f.fade = {}
  local bandH = math.floor(ART_H * 0.45 / FADE_BANDS)
  for i = 1, FADE_BANDS do
    local band = b:CreateTexture(nil, "ARTWORK")
    band:SetPoint("TOPLEFT", 0, -(ART_H - (FADE_BANDS - i + 1) * bandH))
    band:SetPoint("TOPRIGHT", 0, -(ART_H - (FADE_BANDS - i + 1) * bandH))
    band:SetHeight(bandH)
    setColor(band, BG, (i / FADE_BANDS) * 0.92)
    f.fade[i] = band
  end
  local under = b:CreateTexture(nil, "ARTWORK")
  under:SetPoint("TOPLEFT", 0, -ART_H)
  under:SetPoint("TOPRIGHT", 0, -ART_H)
  under:SetHeight(2)
  setColor(under, BG)

  -- The team, in a row over the foot of the backdrop.
  f.portraits = {}
  for i = 1, ns.UI.Data.teamSize() do
    local p = W.Portrait(b, PORTRAIT, PORTRAIT)
    p:SetFrameLevel(b:GetFrameLevel() + 2)
    f.portraits[i] = p
  end

  f.title = W.Text(b, "title", TITLE_EARNED, "goldBright")
  f.title:SetPoint("TOP", 0, -(ART_H + 20))
  f.story = W.TextBlock(b, "highlight", TEXT_W, nil, "text")
  f.story:SetJustifyH("CENTER")
  f.story:SetPoint("TOP", f.title, "BOTTOM", 0, -8)

  -- The stats block: a ledger of two columns in a recessed well.
  f.stats = W.Panel(b, "inset")
  f.stats:SetSize(TEXT_W, STAT_ROW_H * 2 + 12)
  f.stats.cells = {}
  local PADX, MID = 12, 24   -- the well's inner margin, and the gap between the columns (a rule runs down its middle)
  local cellW = (TEXT_W - 2 * PADX - MID) / 2
  f.stats.rule = W.Line(f.stats, "goldDim", 0.45)
  f.stats.rule:SetWidth(1)
  f.stats.rule:SetPoint("TOP", 0, -7)
  f.stats.rule:SetPoint("BOTTOM", 0, 7)
  for i = 1, 4 do
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    local x, y = PADX + col * (cellW + MID), -6 - row * STAT_ROW_H
    local label = W.Text(f.stats, "small", nil, "dim")
    label:SetPoint("TOPLEFT", x, y - 4)
    label:SetJustifyH("LEFT")
    local value = W.Text(f.stats, "highlight", nil, "goldBright")
    value:SetPoint("TOPRIGHT", f.stats, "TOPLEFT", x + cellW, y - 3)
    value:SetJustifyH("RIGHT")
    f.stats.cells[i] = { label = label, value = value }
  end

  f.outHeader = W.Text(b, "normal", "Still out there:", "gold")
  f.outHeader:SetJustifyH("LEFT")
  f.goals = {}
  for i = 1, ns.UI.Data.FINALE_GOALS_MAX do
    local row = CreateFrame("Frame", nil, b)
    row:SetSize(TEXT_W, GOAL_ROW_H)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("LEFT", 2, 0)
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.text = W.Text(row, "highlight", nil, "text")
    row.text:SetPoint("LEFT", 28, 0)
    row.text:SetPoint("RIGHT", 0, 0)
    row.text:SetJustifyH("LEFT")
    if row.text.SetWordWrap then row.text:SetWordWrap(false) end
    f.goals[i] = row
  end

  f.thanks = W.Text(b, "normal", THANKS, "goldBright")
  f.credits = W.Text(b, "small", CREDITS, "dim")
  f.credits:SetPoint("TOP", f.thanks, "BOTTOM", 0, -4)

  f.keep = W.Button(b, {
    text = "Keep playing", width = 186, height = 38, style = "primary", font = "header",
    tooltip = "Keep playing", tooltipBody = "Back to the dungeon list.",
    onClick = function() FN.Close() end,
  })
  f.keep:SetPoint("BOTTOM", 0, 16)
  -- The thanks close the page, just above its one button.
  f.credits:ClearAllPoints()
  f.credits:SetPoint("BOTTOM", f.keep, "TOP", 0, 22)
  f.thanks:SetPoint("BOTTOM", f.credits, "TOP", 0, 4)
  f:Hide()
  return f
end

local function frame()
  if not FN.frame then FN.frame = create() end
  return FN.frame
end

function FN.IsShown()
  return FN.frame ~= nil and FN.frame:IsShown()
end

local function fillArt(f)
  local D = UI.Data
  local art = D.finaleBackdrop()
  if art then
    -- One tile is art.width x art.height texels; scaled to ART_H tall, the window shows W_PAGE / scale texels of it.
    local scale = ART_H / art.height
    local span = math.min(1, (W_PAGE / scale) / art.width)
    local left = math.max(0, math.min(1 - span, ART_FOCUS - span / 2))
    f.art:SetTexture(art.tex)
    f.art:SetTexCoord(left, left + span, 0, 1)
    f.art:SetVertexColor(1, 0.86, 0.74, 1)   -- warmed by the fire
    f.artMid:SetShown(art.mid ~= nil)
    if art.mid then
      f.artMid:SetTexture(art.mid)
      f.artMid:SetTexCoord(left, left + span, 0, 1)
    end
  else
    f.art:SetColorTexture(0.30, 0.10, 0.05, 1)
    f.artMid:Hide()
  end
end

local function fillTeam(f)
  local team = UI.Data.finaleTeam()
  local n = #team
  local rowW = n * PORTRAIT + math.max(0, n - 1) * PORTRAIT_GAP
  for i, p in ipairs(f.portraits) do
    if i <= n then
      p:ClearAllPoints()
      p:SetPoint("TOPLEFT", f, "TOP", -rowW / 2 + (i - 1) * (PORTRAIT + PORTRAIT_GAP), -(ART_H - PORTRAIT + 4))
      p:SetCreature(team[i])
      p:Show()
    else
      p:SetCreature(nil)
      p:Hide()
    end
  end
end

local function fillStats(f)
  local stats = UI.Data.finaleStats()
  for i, cell in ipairs(f.stats.cells) do
    local s = stats[i]
    cell.label:SetText(s and s.label or "")
    cell.value:SetText(s and s.value or "")
  end
  f.stats:SetShown(#stats > 0)
  return #stats > 0
end

-- Lays the page out for this save. earned: the chain is done (else the credits page).
local function fill(f, earned)
  local D = UI.Data
  fillArt(f)
  fillTeam(f)
  f.title:SetText(earned and TITLE_EARNED or TITLE_CREDITS)
  -- The credits page has no story or list: its title and stats sit lower, in the middle of the space under the team.
  f.title:ClearAllPoints()
  f.title:SetPoint("TOP", 0, -(ART_H + (earned and 20 or CREDITS_DROP)))
  f.story:SetText(earned and STORY or "")
  f.story:SetHeight(math.max(1, W.TextHeight(f.story, 3)))
  f.story:SetShown(earned)
  local anchor, gap = earned and f.story or f.title, 14
  f.stats:ClearAllPoints()
  if fillStats(f) then
    f.stats:SetPoint("TOP", anchor, "BOTTOM", 0, -gap)
    anchor, gap = f.stats, 16
  end
  local goals = earned and D.finaleGoals() or {}
  f.outHeader:ClearAllPoints()
  f.outHeader:SetShown(#goals > 0)
  if #goals > 0 then
    -- The story and the stats block are both TEXT_W wide and centred: the list lines up with their left edge.
    f.outHeader:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 2, -gap)
    anchor, gap = f.outHeader, 4
  end
  for i, row in ipairs(f.goals) do
    local g = goals[i]
    row:SetShown(g ~= nil)
    if g then
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", anchor == f.outHeader and -2 or 0, -gap)
      row.icon:SetTexture(g.icon or Theme.Icon("camp"))
      row.text:SetText(g.text)
      anchor, gap = row, 0
    end
  end
end

-- The one authored moment: the page comes up out of the dark, then the title settles into place.
local function reveal(f)
  local b = f.body
  W.StopAnimations(b)
  b:SetAlpha(0)
  f.title:SetAlpha(0)
  W.Animate(b, 0.6, function(p) b:SetAlpha(W.EaseOut(p)) end)
  W.Animate(b, 0.7, function(p) f.title:SetAlpha(W.EaseOut(p)) end, nil, 0.35)
end

-- Opens the page. Public: Help's Credits topic calls it. Marks the finale as seen when the save has earned it.
function FN.Show()
  local D = UI.Data
  local f = frame()
  local earned = D.finaleEarned()
  local ok = W.Safe(fill, f, earned)
  if not ok then
    -- A page that failed to lay out still has its button: never leave a full-window cover with no way out.
    f.keep:Show()
  end
  if earned then D.finaleSeen() end
  W.Tooltip.Hide()
  if ns.AwayUI and ns.AwayUI.IsShown() then ns.AwayUI.frame:Hide() end
  if ns.LedgerUI and ns.LedgerUI.IsShown and ns.LedgerUI.IsShown() then ns.LedgerUI.Close() end
  if UI.PushOverlay then UI.PushOverlay(FN.Close, f) end -- #123: the entry follows the page's visibility
  f:Show()
  reveal(f)
  if earned then W.Sound("victory") end
  return true
end

-- Closes the page. On Home the pages that waited for it get their turn: the away page, else the Innkeeper's Ledger.
function FN.Close()
  local f = FN.frame
  if not (f and f:IsShown()) then return end
  W.StopAnimations(f.body)
  f.body:SetAlpha(1)
  f.title:SetAlpha(1)
  W.Tooltip.Hide()
  f:Hide()
  if UI.PopOverlay then UI.PopOverlay(FN.Close) end
  if UI.current ~= "home" then
    UI.Show("home")
    return
  end
  W.Safe(function()
    local away = ns.AwayUI and ns.AwayUI.Check() or false
    if not away and ns.LedgerUI and ns.LedgerUI.Check() and UI.Refresh then UI.Refresh() end
  end)
end

-- Is the finale about to open on its own (the chain is done, the save has not seen it, and AUTO is on)?
function FN.Due()
  return FN.AUTO and UI.Data.finaleDue() or false
end

-- Opens the finale once, when it is due. Returns true when it opened. Home's first show calls it through the away page's
-- check (UI/Away.lua), and the Results screen's Continue after the win that cleared the chain.
function FN.Check()
  -- Still up from before the window closed (Esc, combat): it keeps its place, and the pages behind it keep waiting.
  if FN.IsShown() then return true end
  if not FN.Due() then return false end
  if W.ConfirmShown and W.ConfirmShown() then return false end
  return FN.Show()
end
