local ADDON, ns = ...
-- "While you were away" (#81): one page, on the first open after an update, that lists what an established save has
-- open and has not touched yet (Core/Onboarding.lua Onboarding.away): new dungeons and zones, stages still to win, the
-- daily, the Bounty Board, Feats, the Ledger, a holiday event and the Quartermaster. Each line has a button that takes
-- the player there. It shows once per Onboarding.AWAY id, before the Innkeeper's Ledger, and Settings keeps it
-- reachable. It changes nothing in the game: the "seen" flag is the shell's own (profile.tutorial), and opening it marks
-- the one-time hints of the systems it names as seen, so they do not queue up after it.
local UI = ns.UI
local W = ns.Widgets
local Theme = ns.Theme

local AW = {}
ns.AwayUI = AW

-- On for players; tools/qa/lib.mjs patches it off in memory for the scenarios that do not ask for it (QA's `away`
-- option), as it does the Ledger.
AW.AUTO = true

local PANEL_W = 360
local ROW_H, ROW_GAP = 40, 4
local MAX_ROWS = 10 -- wave 8: the caps line makes ten kinds
local BUTTON_W = 58
local LEVEL = 31   -- the Ledger's level and one more: it shows first

-- What each line's button says and does. A line without an action has no button.
local ACTIONS = {
  show = { label = "Show", tip = "Close this page and show it on the dungeon list." },
  daily = { label = "Open", tip = "Close this page and open today's daily." },
  event = { label = "Open", tip = "Close this page and open the event." },
  bounties = { label = "Open", tip = "Close this page and open the Bounty Board." },
  feats = { label = "Open", tip = "Close this page and open your Feats." },
  quartermaster = { label = "Open", tip = "Close this page and open the Quartermaster." },
  team = { label = "Open", tip = "Close this page and open your team." }, -- wave 8: the caps line
}
local ICONS = {
  dungeons = "camp", zones = "camp", stages = "medalCleared", daily = "chest", bounties = "contract", feats = "medalHeroic",
  ledger = "innkeeper", event = "heroic", quartermaster = "gold", caps = "xp",
}

local function key() return "away_" .. ((ns.Onboarding and ns.Onboarding.AWAY) or "") end

local function createRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(PANEL_W - 28, ROW_H)
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetAllPoints()
  local c = Theme.colors.inset
  row.bg:SetColorTexture(c[1], c[2], c[3], c[4])
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(24, 24)
  row.icon:SetPoint("LEFT", 8, 0)
  row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  row.text = W.TextBlock(row, "small", PANEL_W - 28 - 40 - BUTTON_W - 16, nil, "text")
  row.text:SetPoint("LEFT", 40, 0)
  row.go = W.Button(row, { text = "Show", width = BUTTON_W, height = 22, font = "small",
    onClick = function() AW.Follow(row.line) end })
  row.go:SetPoint("RIGHT", -6, 0)
  return row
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
  f.dim = f:CreateTexture(nil, "BACKGROUND")
  f.dim:SetAllPoints()
  f.dim:SetColorTexture(0, 0, 0, 0.62)

  local p = W.Panel(f, "leather")
  p:SetSize(PANEL_W, 200)
  p:SetPoint("CENTER", 0, 18)
  p:EnableMouse(true)
  f.panel = p
  p.title = W.Text(p, "header", "While you were away", "goldBright")
  p.title:SetPoint("TOPLEFT", 14, -12)
  p.sub = W.Text(p, "small", "What has opened since you last played.", "text")
  p.sub:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -3)
  p.rule = W.Line(p, "gold", 0.6)
  p.rule:SetPoint("TOPLEFT", 14, -50)
  p.rule:SetPoint("TOPRIGHT", -14, -50)
  p.rows = {}
  for i = 1, MAX_ROWS do
    local row = createRow(p)
    row:SetPoint("TOPLEFT", 14, -58 - (i - 1) * (ROW_H + ROW_GAP))
    p.rows[i] = row
  end
  p.ok = W.Button(p, {
    text = "Continue", width = 120, height = 24, style = "primary",
    tooltip = "Continue", tooltipBody = "Closes this page. Settings opens it again.",
    onClick = function() AW.Close() end,
  })
  p.ok:SetPoint("BOTTOM", 0, 12)
  f:SetScript("OnClick", function() AW.Close() end)
  f:Hide()
  return f
end

local function frame()
  if not AW.frame then AW.frame = create() end
  return AW.frame
end

function AW.IsShown()
  return AW.frame ~= nil and AW.frame:IsShown()
end

-- The lines for this save now (Onboarding.away), or {}.
function AW.Lines()
  local O, db = ns.Onboarding, ns.db
  if not (O and db and db.profile) then return {} end
  local ok, lines = pcall(O.away, db, UI.Data.clock and UI.Data.clock() or nil)
  return ok and type(lines) == "table" and lines or {}
end

-- Opens the page. Returns false when there is nothing to say.
function AW.Show()
  local lines = AW.Lines()
  if #lines == 0 then return false end
  local f = frame()
  local p = f.panel
  local n = math.min(#lines, MAX_ROWS)
  for i, row in ipairs(p.rows) do
    local line = lines[i]
    row:SetShown(i <= n)
    if i <= n then
      row.line = line
      row.icon:SetTexture(Theme.Icon(ICONS[line.id] or "camp"))
      row.text:SetText(line.text)
      row.text:SetHeight(W.TextHeight(row.text, 2))
      local a = line.action and ACTIONS[line.action]
      row.go:SetShown(a ~= nil)
      if a then
        row.go:SetLabel(a.label)
        row.go:SetTip(a.label, a.tip)
      end
    end
  end
  p:SetHeight(58 + n * (ROW_H + ROW_GAP) + 4 + 24 + 14)
  -- The systems this page names are introduced here: their one-time hints are spent.
  if UI.Data.featureIntroduced then
    for _, line in ipairs(lines) do UI.Data.featureIntroduced(line.id) end
  end
  W.Tooltip.Hide()
  f:Show()
  return true
end

function AW.Close()
  local f = AW.frame
  if not (f and f:IsShown()) then return end
  W.Tooltip.Hide()
  f:Hide()
  -- The Ledger waited for this page.
  if UI.current == "home" and ns.LedgerUI then
    W.Safe(function()
      if ns.LedgerUI.Check() and UI.Refresh then UI.Refresh() end
    end)
  end
end

-- A line's button: close the page and go there.
function AW.Follow(line)
  if not line then return end
  local f = AW.frame
  if f then f:Hide() end
  W.Tooltip.Hide()
  local a = line.action
  if a == "bounties" or a == "feats" then
    UI.Show("bounties", a == "feats" and "feats" or "weekly")
  elseif a == "quartermaster" then
    UI.Show("recruit", "quartermaster")
  elseif a == "team" then
    UI.Show("team")
  else
    UI.Show("home")
    local h = ns.HomeUI and ns.HomeUI.frame
    if h and a == "show" and line.target then
      h:Highlight(line.target)
    elseif h and a == "daily" and h.OpenDaily then
      h:OpenDaily()
    elseif h and a == "event" and h.OpenEvent then
      h:OpenEvent()
    end
  end
end

-- Will Home's next show open the page? (The systems' one-time notices wait for it: the page names them.)
function AW.Due()
  local O, p = ns.Onboarding, UI.Data.profile()
  if not (AW.AUTO and O and p and p.starter) then return false end
  return not (type(p.tutorial) == "table" and p.tutorial[key()] == true) and O.established(p)
end

-- Home's first show: opens the page once per Onboarding.AWAY for an established save. A new save (nothing cleared yet)
-- is marked seen without a page: there is nothing it has missed. Returns true when the page opened.
function AW.Check()
  if not AW.AUTO then return false end
  local O, p = ns.Onboarding, UI.Data.profile()
  if not (O and p and p.starter) then return false end
  if type(p.tutorial) ~= "table" then p.tutorial = {} end
  if p.tutorial[key()] == true then return false end
  if not O.established(p) then
    p.tutorial[key()] = true
    return false
  end
  if W.ConfirmShown and W.ConfirmShown() then return false end
  p.tutorial[key()] = true
  return AW.Show()
end
