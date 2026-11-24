local ADDON, ns = ...
-- The saved-team tabs on ns.Widgets: W.TeamTabs (see Widgets.lua for the rules widgets follow).
-- The Team screen shows all available places (a saved team is its number and its leader's icon; the first free
-- place reads "+ New", a click there saves a copy of the current team; the other free places are blank, so
-- the strip shows how many teams fit without a row of identical "+" signs); Home shows the saved teams
-- only, as numbers. The strip only draws and reports clicks: the screen
-- decides what a click does, through ns.UI.Data.
local Theme = ns.Theme
local UI = ns.UI
local W = ns.Widgets
local fmtInt = ns.Util.fmtInt

local FACE = { 0.10, 0.08, 0.06 }
local FACE_OVER = { 0.21, 0.16, 0.10 }
local FACE_LIT = { 0.50, 0.34, 0.10 }   -- the lit half of a segmented choice: the team in use

local function paint(tab)
  local team = tab.team
  local lit = team ~= nil and team.active
  local empty = (team == nil or team.empty) and not tab.isNew
  local over = tab.over and not tab.locked
  local face = lit and FACE_LIT or (over and FACE_OVER or FACE)
  tab.bg:SetColorTexture(face[1], face[2], face[3], 1)
  local edge = lit and Theme.colors.borderBright or (empty and Theme.colors.borderDim or Theme.colors.border)
  tab.edge:SetColorTexture(edge[1], edge[2], edge[3], 1)
  local text = "text"
  if lit then text = "white"
  elseif tab.locked or (empty and not over) then text = "dim"
  elseif over then text = "goldBright" end
  Theme.SetColor(tab.label, text)
  if tab.icon then
    local faded = tab.locked and not lit
    if tab.icon.SetDesaturated then tab.icon:SetDesaturated(faded) end
    tab.icon:SetAlpha(faded and 0.5 or 1)
  end
end

-- opts: tabW, compactTabW (optional width when there are more than five teams), tabH, gap,
--       icons (the leader's icon beside the number), empties (also show free places, as
--       "+"), onPick(team) (a click on a tab; team is a ns.UI.Data.teams() entry).
-- strip:Refresh() re-reads the saved teams and returns how many tabs it shows; strip.saved is the number
-- of saved teams. The strip sizes itself to its tabs.
function W.TeamTabs(parent, opts)
  opts = opts or {}
  local tabW, tabH, gap = opts.tabW or 22, opts.tabH or 18, opts.gap or 2
  local strip = CreateFrame("Frame", nil, parent)
  strip:SetSize(tabW, tabH)
  strip.tabs = {}
  strip.saved = 0

  local function createTab()
    local tab = CreateFrame("Button", nil, strip)
    tab:SetSize(tabW, tabH)
    tab.edge = tab:CreateTexture(nil, "BACKGROUND")
    tab.edge:SetAllPoints()
    tab.bg = tab:CreateTexture(nil, "BORDER")
    tab.bg:SetPoint("TOPLEFT", 1, -1)
    tab.bg:SetPoint("BOTTOMRIGHT", -1, 1)
    tab.label = W.Text(tab, "small", nil, "text")
    if opts.icons then
      tab.icon = tab:CreateTexture(nil, "ARTWORK")
      tab.icon:SetSize(tabH - 4, tabH - 4)
      tab.icon:SetPoint("RIGHT", -3, 0)
      tab.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    end
    tab:SetScript("OnEnter", function(self)
      self.over = true
      paint(self)
      if self.team then W.Tooltip.Show(self, UI.Data.teamTooltip(self.team, opts.empties)) end
    end)
    tab:SetScript("OnLeave", function(self)
      self.over = false
      paint(self)
      W.Tooltip.Hide()
    end)
    tab:SetScript("OnHide", function(self) self.over = false end)
    tab:SetScript("OnClick", function(self)
      if not self.team then return end
      W.Tooltip.Hide()
      if opts.onPick then W.Safe(opts.onPick, self.team) end
    end)
    return tab
  end

  function strip:Refresh()
    local D = UI.Data
    local teams = D.teams()
    local width = #teams > 5 and opts.compactTabW or tabW
    local locked = D.run() ~= nil
    local shown, saved, x, newShown = 0, 0, 0, false
    for i = 1, #teams do
      local team = teams[i]
      if not team.empty then saved = saved + 1 end
      if opts.empties or not team.empty then
        shown = shown + 1
        local tab = self.tabs[shown]
        if not tab then
          tab = createTab()
          self.tabs[shown] = tab
        end
        tab.team, tab.locked = team, locked
        tab.isNew = team.empty and not newShown
        if tab.isNew then newShown = true end
        local label = D.teamTabLabel(team)
        if team.empty then label = tab.isNew and "+ New" or "" end
        tab.label:SetText(label)
        local w = width
        if tab.isNew then w = math.max(width, math.ceil((tab.label.GetStringWidth and tab.label:GetStringWidth() or 30) + 10)) end
        tab:SetWidth(w)
        tab:ClearAllPoints()
        tab:SetPoint("TOPLEFT", x, 0)
        x = x + w + gap
        tab.label:ClearAllPoints()
        local icon = tab.icon and not team.empty and team.leader and D.icon(team.leader) or nil
        if tab.icon then
          tab.icon:SetShown(icon ~= nil)
          if icon then tab.icon:SetTexture(icon) end
        end
        -- The number sits in what the icon leaves of the tab.
        tab.label:SetPoint("CENTER", tab, "CENTER", icon and -math.floor((tabH - 2) / 2) or 0, 0)
        paint(tab)
        tab:Show()
      end
    end
    for i = shown + 1, #self.tabs do
      self.tabs[i].team = nil
      self.tabs[i]:Hide()
    end
    self.saved = saved
    self:SetWidth(math.max(tabW, x - gap))
    return shown
  end

  -- The tab of a team place, or nil when it is not shown.
  function strip:TabOf(index)
    for i = 1, #self.tabs do
      local tab = self.tabs[i]
      if tab:IsShown() and tab.team and tab.team.index == index then return tab end
    end
    return nil
  end

  return strip
end
