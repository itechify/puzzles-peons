local ADDON, ns = ...
local UI, W, Theme = ns.UI, ns.Widgets, ns.Theme
local G = Theme.GRID
local WIDTH = UI.CONTENT_W - G * 2
local FEAT_W = WIDTH - 12

local function label(parent, text, font, color, width, x, y)
  local fs = W.TextBlock(parent, font, width, nil, color)
  fs:SetText(text)
  fs:SetPoint("TOPLEFT", x, y)
  return fs
end

local function poster(parent, slot)
  local f = W.Panel(parent, "leather")
  f:SetSize(WIDTH - 24, 143)
  f:SetPoint("TOP", 0, -10 - (slot - 1) * 153)
  f.fill:SetVertexColor(0.69, 0.52, 0.33)
  local pin = f:CreateTexture(nil, "OVERLAY")
  pin:SetSize(7, 7)
  pin:SetPoint("TOP", 0, -6)
  pin:SetColorTexture(0.27, 0.16, 0.08, 1)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(42, 42)
  f.icon:SetPoint("TOPLEFT", 16, -47)
  f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local wanted = label(f, "WANTED", "title", "goldBright", WIDTH - 56, 16, -17)
  wanted:SetJustifyH("CENTER")
  f.title = label(f, "", "normal", "goldBright", WIDTH - 125, 71, -49)
  f.text = label(f, "", "small", "text", WIDTH - 125, 71, -70)
  local border = W.Line(f, "goldDim", 0.65)
  border:SetPoint("BOTTOMLEFT", 16, 42)
  border:SetPoint("BOTTOMRIGHT", -16, 42)
  f.pay = label(f, "1 Candle   100 Gold   2 materials", "small", "text", 210, 16, -112) -- #80: materials, not an Idol
  f.status = label(f, "", "small", "goldBright", 100, WIDTH - 140, -112)
  f.status:SetJustifyH("RIGHT")
  return f
end

local function featCell(parent)
  local f = W.Panel(parent, "dark")
  f:SetSize(FEAT_W, 52)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(27, 27)
  f.icon:SetPoint("LEFT", 10, 0)
  f.icon:SetTexture(Theme.Icon("medalCleared"))
  f.title = label(f, "", "normal", "goldBright", 230, 47, -8)
  f.text = label(f, "", "small", "text", 230, 47, -29)
  f.status = label(f, "", "small", "dim", 76, FEAT_W - 86, -8)
  f.reward = label(f, "", "small", "goldBright", 76, FEAT_W - 86, -29)
  f.status:SetJustifyH("RIGHT")
  f.reward:SetJustifyH("RIGHT")
  return f
end

local function updateFeat(f, row)
  f.title:SetText(row.title)
  f.text:SetText(row.text)
  f.status:SetText(row.done and "Earned" or row.progress)
  Theme.SetColor(f.status, row.done and "good" or "dim")
  f.reward:SetText(row.reward)
  f.icon:SetDesaturated(not row.done)
end

local function refresh(f)
  -- #81: each tab opens with its system (the board with Westfall, Feats with the first Feat); a closed one is locked
  -- with its gate in the tooltip, and the screen shows the other.
  local D = UI.Data
  local boardOpen = D.systemOpen == nil or D.systemOpen("bounties")
  local featsOpen = D.systemOpen == nil or D.systemOpen("feats")
  f.boardTab:SetOn(boardOpen, D.systemGate and D.systemGate("bounties"))
  f.featTab:SetOn(featsOpen, D.systemGate and D.systemGate("feats"))
  if not boardOpen and featsOpen then f.feats = true end
  if not featsOpen and boardOpen then f.feats = false end
  if D.systemVisited then
    D.systemVisited(f.feats and "feats" or "bounties")
    if UI.RefreshNav then UI.RefreshNav() end
  end
  f.boardTab:SetSelected(not f.feats)
  f.featTab:SetSelected(f.feats)
  f.board:SetShown(not f.feats)
  f.list:SetShown(f.feats)
  if f.feats then
    local rows, count = UI.Data.feats()
    f.summary:SetText(count)
    f.list:SetItems(rows)
  else
    local rows, reset = UI.Data.bounties()
    f.summary:SetText(reset)
    for i, card in ipairs(f.posters) do
      local row = rows[i]
      card:SetShown(row ~= nil)
      if row then
        card.icon:SetTexture(row.icon)
        card.title:SetText(row.title)
        card.text:SetText(row.text)
        -- #87: from Adventurer Rank 50 a poster also pays a Minor Tome (the last of the three adds a Greater one).
        card.pay:SetText(row.tomes and "1 Candle  100 Gold  2 materials  Tome" or "1 Candle   100 Gold   2 materials")
        card.status:SetText(row.done and "Complete" or row.progress)
        Theme.SetColor(card.status, row.done and "good" or "goldBright")
      end
    end
  end
end

local function create(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints(parent)
  local header = W.Header(f, "Bounty Board", WIDTH)
  header:SetPoint("TOPLEFT", G, -G)
  f.boardTab = W.Button(f, { text = "Weekly", width = 82, height = 24,
    onClick = function() f.feats = false; refresh(f) end })
  f.boardTab:SetPoint("TOPLEFT", G, -34)
  f.featTab = W.Button(f, { text = "Feats", width = 70, height = 24,
    onClick = function() f.feats = true; refresh(f) end })
  f.featTab:SetPoint("LEFT", f.boardTab, "RIGHT", 5, 0)
  f.back = W.Button(f, { text = "Back", width = 62, height = 24, onClick = function() UI.Show("home") end })
  f.back:SetPoint("TOPRIGHT", -G, -34)
  f.summary = label(f, "", "small", "dim", WIDTH, G, -68)
  f.board = W.Panel(f, "dark")
  f.board:SetSize(WIDTH, 473)
  f.board:SetPoint("TOP", 0, -94)
  local wood = Theme.colors.wood
  f.board.fill:SetColorTexture(wood[1], wood[2], wood[3], 1)
  f.posters = {}
  for i = 1, 3 do f.posters[i] = poster(f.board, i) end
  f.list = W.ScrollList(f, { width = WIDTH, height = 514, rowHeight = 52, gap = 5,
    create = featCell, update = updateFeat })
  f.list:SetPoint("TOPLEFT", G, -94)
  -- Keep the countdown and open board current across a server reset.
  local elapsed = 0
  f:SetScript("OnUpdate", function(_, dt)
    if f.feats then return end
    elapsed = elapsed + dt
    if elapsed < 15 then return end
    elapsed = 0
    refresh(f)
  end)
  return f
end

-- which (optional, #81): "weekly" or "feats", the tab to open on (the away page's buttons).
local function show(f, which)
  if which == "feats" then f.feats = true elseif which == "weekly" then f.feats = false end
  refresh(f)
end

ns.Screens.bounties = { create = create, show = show }
