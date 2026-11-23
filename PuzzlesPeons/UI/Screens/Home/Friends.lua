local ADDON, ns = ...
local HU, W, Theme = ns.HomeUI, ns.Widgets, ns.Theme
local D = ns.UI.Data

local WIDTH, HEIGHT = 368, 352
local COL_W, ROW_H = 340, 30

function HU.createFriends(parent, home)
  local cover = CreateFrame("Button", nil, parent)
  cover:SetAllPoints(parent)
  cover:SetScript("OnClick", function() home:CloseFriends() end)

  local box = W.Panel(cover, "leather")
  box:SetSize(WIDTH, HEIGHT)
  box:SetPoint("CENTER", 0, 10)
  box:EnableMouse(true)
  W.TintPanel(box, "leatherDark")

  local title = W.Text(box, "header", "Friends", "gold")
  title:SetPoint("TOPLEFT", 12, -12)
  local intro = W.TextBlock(box, "small", COL_W, HU.LINE * 3, "text")
  intro:SetPoint("TOPLEFT", 12, -36)
  intro:SetText("Your WoW friends are included automatically. Add other characters below. To trade helpers, add each other.")

  local label = W.Text(box, "small", "Character name or Name-Realm", "gold")
  label:SetPoint("TOPLEFT", 12, -79)
  local input = CreateFrame("EditBox", nil, box, "InputBoxTemplate")
  input:SetPoint("TOPLEFT", 17, -95)
  input:SetSize(253, 24)
  input:SetAutoFocus(false)
  input:SetMaxLetters(80)
  cover.input = input

  local status = W.Text(box, "small", nil, "dim")
  status:SetPoint("TOPLEFT", 12, -126)
  local function change(name, remove)
    local ok, note = D.setPuzzlesFriend(name, remove)
    status:SetText(note)
    Theme.SetColor(status, ok and "good" or "bad")
    W.Sound(ok and "click" or "error")
    if ok then cover:Refresh() end
    return ok
  end
  local function add()
    if change(input:GetText(), false) then
      input:SetText("")
      input:ClearFocus()
    end
  end
  input:SetScript("OnEnterPressed", add)
  input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  cover.add = W.Button(box, { text = "Add", width = 72, height = 24, font = "small", onClick = add })
  cover.add:SetPoint("LEFT", input, "RIGHT", 8, 0)

  local heading = W.Text(box, "normalSmall", "Puzzles friends", "gold")
  heading:SetPoint("TOPLEFT", 12, -149)
  local empty = W.Text(box, "small", "Your Puzzles friends list is empty.", "dim")
  empty:SetPoint("TOPLEFT", 12, -183)
  cover.list = W.ScrollList(box, {
    width = COL_W + 12, height = 132, colWidth = COL_W, rowHeight = ROW_H, gap = 4,
    create = function(listParent)
      local row = CreateFrame("Frame", nil, listParent)
      row:SetSize(COL_W, ROW_H)
      local bg = row:CreateTexture(nil, "BACKGROUND")
      bg:SetAllPoints()
      local c = Theme.colors.inset
      bg:SetColorTexture(c[1], c[2], c[3], c[4])
      row.name = W.Text(row, "small", nil, "text")
      row.name:SetPoint("LEFT", 6, 0)
      row.name:SetWidth(COL_W - 90)
      row.name:SetJustifyH("LEFT")
      if row.name.SetWordWrap then row.name:SetWordWrap(false) end
      row.remove = W.Button(row, {
        text = "Remove", width = 72, height = 22, font = "small",
        onClick = function() change(row.friend.name, true) end,
      })
      row.remove:SetPoint("RIGHT", -4, 0)
      return row
    end,
    update = function(row, friend)
      row.friend = friend
      HU.setHelperName(row.name, friend.name)
      row.remove:SetTip("Remove", "Remove " .. friend.name .. " from your Puzzles friends.")
    end,
  })
  cover.list:SetPoint("TOPLEFT", 8, -169)
  function cover:Refresh()
    local friends = D.puzzlesFriends()
    self.list:SetItems(friends)
    empty:SetShown(#friends == 0)
  end

  cover.back = W.Button(box, {
    text = "Back", width = 86, height = 28, onClick = function() home:CloseFriends() end,
  })
  cover.back:SetPoint("BOTTOMRIGHT", -8, 10)
  return cover
end

-- Use the client's supported menu extension and the same address resolver as its own player actions.
local function playerMenu(_, root, context)
  local secret = issecretvalue or function() return false end
  if InCombatLockdown and InCombatLockdown() then return end
  if secret(context) or type(context) ~= "table" then return end
  if secret(context.unit) or type(context.unit) ~= "string" or secret(context.name) or secret(context.surname) then return end
  local ok, name = pcall(UnitPopupSharedUtil.GetFullPlayerName, context)
  if not ok or secret(name) or type(name) ~= "string" or name == "" then return end
  if not root.CreateButton then return end
  root:CreateButton("Add as Puzzles friend", function()
    if InCombatLockdown and InCombatLockdown() then return end
    local added = D.setPuzzlesFriend(name, false)
    W.Sound(added and "click" or "error")
  end)
end

if Menu and Menu.ModifyMenu and UnitPopupSharedUtil and UnitPopupSharedUtil.GetFullPlayerName then
  for _, tag in ipairs({ "MENU_UNIT_PLAYER", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER" }) do
    pcall(Menu.ModifyMenu, tag, playerMenu)
  end
end
