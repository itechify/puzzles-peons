local ADDON, ns = ...
-- Assist sockets and badge choice live here, separate from the creature detail panel.
local W,D,Theme=ns.Widgets,ns.UI.Data,ns.Theme
local fmt=ns.Util.fmtInt
ns.TeamTactics={}
local function picker(host)
  local f=CreateFrame("Button",nil,host); f:SetAllPoints(host); f:SetFrameLevel(host:GetFrameLevel()+20)
  local shade=f:CreateTexture(nil,"BACKGROUND"); shade:SetAllPoints()
  local dim=Theme.colors.shade; shade:SetColorTexture(dim[1],dim[2],dim[3],dim[4] or 0.7)
  local box=W.Panel(f,"leather"); box:SetSize(372,444); box:SetPoint("CENTER",0,18); box:EnableMouse(true)
  f.title=W.TextBlock(box,"header",340,22,"gold"); f.title:SetPoint("TOPLEFT",16,-16)
  f.help=W.TextBlock(box,"small",340,40,"text"); f.help:SetPoint("TOPLEFT",16,-44)
  f.list=W.ScrollList(box,{width=340,height=248,rowHeight=56,gap=6,
    create=function(parent)
      local r=CreateFrame("Frame",nil,parent); r:SetSize(330,56)
      r.icon=r:CreateTexture(nil,"ARTWORK"); r.icon:SetSize(30,30); r.icon:SetPoint("TOPLEFT",0,-4)
      r.name=W.TextBlock(r,"highlight",212,16,"gold"); r.name:SetPoint("TOPLEFT",38,-1)
      r.summary=W.TextBlock(r,"small",212,32,"text"); r.summary:SetPoint("TOPLEFT",38,-18)
      r.button=W.Button(r,{text="Choose",width=64,height=26,font="small",
        onClick=function() f:Choose(r.option) end,
        onBlocked=function(_,why) if why then f.message:Say(why) end end})
      r.button:SetPoint("TOPRIGHT",-2,-13)
      return r
    end,
    update=function(r,o)
      r.option=o; r.name:SetText(o.name); r.summary:SetText(o.summary)
      r.icon:SetShown(o.icon~=nil); if o.icon then r.icon:SetTexture(o.icon) end
      r.name:ClearAllPoints(); r.summary:ClearAllPoints()
      r.name:SetPoint("TOPLEFT",o.icon and 38 or 0,-1); r.summary:SetPoint("TOPLEFT",o.icon and 38 or 0,-18)
      r.button:SetLabel(o.selected and "In use" or "Choose")
      r.button:SetOn(o.can,o.reason); r.button:SetSelected(o.selected)
      r.button:SetTip(o.name,o.tip or "")
    end})
  f.list:SetPoint("TOPLEFT",16,-94)
  f.message=W.Message(box,340); f.message:SetPoint("TOPLEFT",16,-358)
  f.remove=W.Button(box,{text="Remove assist",width=132,height=28,font="small",onClick=function() f:Choose({}) end,
    onBlocked=function(_,why) if why then f.message:Say(why) end end})
  f.remove:SetPoint("BOTTOMLEFT",16,16)
  f.done=W.Button(box,{text="Done",width=100,height=28,font="small",onClick=function() f:Hide() end})
  f.done:SetPoint("BOTTOMRIGHT",-16,16)
  function f:Choose(option)
    local ok,why
    if self.slot then ok,why=D.game("setAssist",self.team,self.slot,option.uid)
    else ok,why=D.game("setTeamBadge",self.team,option.badge) end
    if ok then self:Hide(); host:Refresh()
    else self.message:Say(D.teamConfigReason(why)); self:Refresh() end
  end
  function f:Refresh()
    local v=D.teamTactics()
    if self.team~=v.team then self:Hide(); return end
    local rows
    if self.slot then
      local s=v.sockets[self.slot]
      self.title:SetText("Choose an assist: slot "..fmt(self.slot))
      self.help:SetText("Use its active at +2 cooldown. The host keeps its stats and leader skill. An assist cannot also be on this team.")
      rows=D.assistOptions(self.slot)
      self.remove:SetLabel("Remove assist"); self.remove:SetOn(s.uid~=nil and not D.run(),D.run() and D.reason("inRun") or "No assist assigned.")
    else
      self.title:SetText("Choose a team badge")
      self.help:SetText("One badge per saved team. Dungeon clears unlock them.\n"..(v.badge and ("In use: "..v.badge.name) or "No badge selected."))
      rows=D.badgeOptions()
      self.remove:SetLabel("No badge"); self.remove:SetOn(not D.run(),D.reason("inRun"))
    end
    self.list:SetItems(rows)
  end
  function f:Open(slot)
    self.team=D.teamTactics().team; self.slot=slot; self.message:Clear(); self.list:ScrollTo(0)
    self:Refresh(); self:Show()
  end
  f:SetScript("OnClick",function() f:Hide() end); f:Hide(); return f
end
function ns.TeamTactics.attach(host)
  local t={sockets={}}
  local function blocked(_,why) if why then host.message:Say(why) end end
  local function open(slot)
    host.armed=nil; host:Refresh()
    if not t.picker then t.picker=picker(host) end
    t.picker:Open(slot)
  end
  for slot=1,5 do
    local b=W.Button(host,{text="Assist +",width=58,height=18,font="small",onBlocked=blocked,onClick=function() open(slot) end})
    b:SetPoint("TOP",host.slots[slot],"BOTTOM",0,-2)
    b.assistIcon=b:CreateTexture(nil,"ARTWORK"); b.assistIcon:SetSize(12,12); b.assistIcon:SetPoint("LEFT",4,0)
    t.sockets[slot]=b
  end
  t.badge=W.Button(host,{text="Badge: None",width=110,height=20,font="small",onClick=function() open(nil) end})
  t.badge:SetPoint("TOPRIGHT",-Theme.GRID,-23)
  function t:Refresh()
    local v=D.teamTactics()
    self.badge:SetLabel("Badge: "..(v.badge and v.badge.short or "None"))
    self.badge:SetTip(v.badge and v.badge.name or "Team badge",v.badge and v.badge.text or "Dungeon clears unlock team-wide bonuses.")
    for slot,b in ipairs(self.sockets) do
      local s=v.sockets[slot]; b:SetLabel(s.uid and "Assist" or "Assist +")
      b.label:ClearAllPoints(); b.label:SetPoint("CENTER",s.uid and 7 or 0,0)
      b.assistIcon:SetShown(s.icon~=nil); if s.icon then b.assistIcon:SetTexture(s.icon) end
      b:SetSelected(s.uid~=nil); b:SetOn(s.can,s.reason); b:SetTip(s.title,s.tip)
    end
    local used=D.assistSlotOf(host.selected)
    if used then
      host.detail.addRemove:SetLabel("Assisting"); host.detail.addRemove:SetOn(false,D.teamConfigReason("assistBusy"))
      host.detail.setLeader:SetOn(false,D.teamConfigReason("assistBusy"))
      if not D.teamActive(D.entry(host.selected)) then host.detail.flavor:SetText("Assisting slot "..fmt(used).." on this team.") end
    end
  end
  function t:Hide() if self.picker then self.picker:Hide() end end
  return t
end
