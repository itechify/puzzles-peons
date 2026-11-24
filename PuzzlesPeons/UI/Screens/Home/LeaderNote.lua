local ADDON, ns = ...
-- Home screen: the "Best with an evolved leader" note on dungeon cards (Revision 6). It sits on the info
-- line of the Shadowfang card and of every Heroic face while the team's leader is not an evolved form; when
-- some creature can evolve right now it is a link to Team with that creature selected.
local HU = ns.HomeUI
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local TEXT_X = HU.TEXT_X
local TEXT_W = HU.TEXT_W

function HU.createLeaderNote(row)
  local evo = CreateFrame("Button", nil, row)
  evo:SetHeight(13)   -- the info line only: the card's centre (its tooltip) stays outside it
  evo.label = W.Text(evo, "small", nil, "warn")
  evo.label:SetPoint("LEFT", 0, 0)
  evo.label:SetJustifyH("LEFT")
  if evo.label.SetWordWrap then evo.label:SetWordWrap(false) end
  evo.hover = evo:CreateTexture(nil, "BACKGROUND")
  evo.hover:SetPoint("TOPLEFT", -2, 1)
  evo.hover:SetPoint("BOTTOMRIGHT", 2, -1)
  evo.hover:SetColorTexture(1, 0.85, 0.35, 0.18)
  evo.hover:Hide()
  evo:SetScript("OnEnter", function(self)
    if self.uid then self.hover:Show() end
    if self.note then W.Tooltip.Show(self, "Best with an evolved leader", UI.Data.leaderNoteLines(self.note)) end
  end)
  evo:SetScript("OnLeave", function(self)
    self.hover:Hide()
    W.Tooltip.Hide()
  end)
  evo:SetScript("OnHide", function(self) self.hover:Hide() end)
  evo:SetScript("OnClick", function(self)
    if not self.uid then return end
    W.Sound("click")
    W.Tooltip.Hide()
    UI.Show("team", self.uid)
  end)
  evo:Hide()
  return evo
end

HU.LEADER_NOTE = "Best with an evolved leader"
local NOTE = HU.LEADER_NOTE
local NOTE_READY = { NOTE .. ". Evolve in Team >", NOTE .. ". Team >", "Evolve your leader in Team >", "Evolve in Team >" }
-- Not ready yet: the short form leaves room for a Heroic face's level warning.
local NOTE_WAIT = { NOTE, "Evolve your leader" }

-- The info line with the evolved-leader note: the first wording and prefix that fit TEXT_W.
function HU.placeLeaderNote(row, note, prefixes)
  local evo = row.evo
  -- #64: the stage chip may take the start of the info line (row.infoX px).
  local x0 = tonumber(row.infoX) or 0
  local texts = note.readyUid and NOTE_READY or NOTE_WAIT
  evo.note, evo.uid = note, note.readyUid
  -- Only the link takes the mouse: as plain text the card's own tooltip (which has the note) stays reachable.
  evo:EnableMouse(note.readyUid ~= nil)
  Theme.SetColor(evo.label, note.readyUid and "goldBright" or "warn")
  -- The fullest wording first (it gives up the prefix before it gives up words), then the shorter ones.
  for _, t in ipairs(texts) do
    for _, prefix in ipairs(prefixes) do
      row.info:SetText(prefix)
      local pw = prefix ~= "" and ((row.info.GetStringWidth and row.info:GetStringWidth() or 0) + 12) or 0
      evo.label:SetText(t)
      -- 6% spare on the label's own width (the client's glyphs may run a little wider than measured).
      local tw = math.ceil((evo.label.GetStringWidth and evo.label:GetStringWidth() or 0) * 1.06)
      if pw + tw <= TEXT_W - x0 then
        evo:ClearAllPoints()
        evo:SetPoint("TOPLEFT", row, "TOPLEFT", TEXT_X + x0 + pw, -26)
        evo:SetWidth(tw)
        evo:Show()
        return
      end
    end
  end
  evo:Hide()   -- nothing fits (a very wide font): the tooltip still has it
end

