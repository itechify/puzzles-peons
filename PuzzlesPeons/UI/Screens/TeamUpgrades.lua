local ADDON, ns = ...
-- A separate spending panel keeps the Team detail's skill/awakening space intact.
local W, D, Theme = ns.Widgets, ns.UI.Data, ns.Theme
local fmt = ns.Util.fmtThousands
ns.UpgradesUI = {}
function ns.UpgradesUI.create(parent)
  local f = CreateFrame("Button", nil, parent)
  f:SetAllPoints(parent)
  f:SetFrameLevel(parent:GetFrameLevel()+20)
  local shade = f:CreateTexture(nil,"BACKGROUND")
  shade:SetAllPoints(); Theme.SetColor(shade,"shade")
  local box = W.Panel(f,"leather")
  box:SetSize(372,444); box:SetPoint("CENTER",0,18); box:EnableMouse(true)
  local function text(font,y,height,color)
    local t = W.TextBlock(box,font,340,height,color or "text")
    t:SetPoint("TOPLEFT",16,y); return t
  end
  f.title = text("header",-16,22,"gold")
  f.summary = text("small",-42,28)
  f.material = text("small",-74,28,"gold")
  f.limitTitle = text("highlight",-112,18)
  f.limitHelp = text("small",-134,40,"dim")
  f.limitCost = text("small",-179,28)
  local function blocked(_,why) if why then f.message:Say(why) end end
  f.limit = W.Button(box,{text="Unlock +5",width=100,height=26,font="small",style="primary",
    onBlocked=blocked,onClick=function()
      local v = D.upgrades(f.uid); if not v then return end
      W.Confirm({title="Unlock five more levels?",text=v.itemName .. " x" .. fmt(v.limit.cost.count) ..
        " and " .. fmt(v.limit.cost.gold) .. " gold. Train or earn XP to reach level " .. fmt(v.limit.to) .. ".",
        acceptText="Unlock",onAccept=function() f:Buy("limitBreak") end})
    end})
  f.limit:SetPoint("TOPRIGHT",-16,-176)
  f.plusTitle = text("highlight",-220,18,"gold")
  f.plusTitle:SetText("Plus points: any material")
  f.rows = {}
  for i=1,3 do
    local r = {}; local y=-246-(i-1)*40
    r.label = text("small",y,16)
    r.cost = text("small",y-16,16,"dim")
    r.button=W.Button(box,{text="Add point",width=88,height=28,font="small",onBlocked=blocked,
      onClick=function() local v=D.upgrades(f.uid); if v then f:Buy("addPlus",v.rows[i].stat) end end})
    r.button:SetPoint("TOPRIGHT",-16,y+1)
    f.rows[i]=r
  end
  f.message=W.Message(box,340); f.message:SetPoint("TOPLEFT",16,-369)
  f.done=W.Button(box,{text="Done",width=100,height=26,font="small",onClick=function() f:Hide() end})
  f.done:SetPoint("BOTTOM",0,12)
  function f:Buy(name,stat)
    local ok,why=D.game(name,self.uid,stat)
    if ok then self.message:Say(name=="limitBreak" and "Cap raised. Train or earn XP for the new levels." or "Point added.","good")
    else self.message:Say(D.upgradeReason(why)) end
    parent:Refresh(); self:Refresh()
  end
  function f:Refresh()
    local v=D.upgrades(self.uid); if not v then self:Hide(); return end
    self.title:SetText(v.name .. (v.plus~="" and (" "..v.plus) or ""))
    self.summary:SetText("Level "..fmt(v.level).." / "..fmt(v.cap).."   HP "..fmt(v.stats.hp).."  ATK "..fmt(v.stats.atk).."  RCV "..fmt(v.stats.rcv))
    -- All five materials (#52), the one this creature uses in front and lit: there was no other place to see them.
    self.material:SetText(v.itemName..": "..fmt(v.have).."   Gold: "..fmt(v.gold).."\n"..D.materialsIcons(v.item))
    self.limitTitle:SetText("Limit break: cap "..fmt(v.baseCap).." + "..fmt(v.cap-v.baseCap))
    self.limitHelp:SetText("Unlock up to 10 extra levels in steps of five. Extra levels give 25% of normal stat growth. Train buys a level; run XP also counts. Materials drop on return trips after a dungeon's first clear.")
    self.limitCost:SetText(v.limit.maxed and "All extra levels unlocked." or (v.itemName.." x"..fmt(v.limit.cost.count).." + "..fmt(v.limit.cost.gold).." gold\nNew cap: "..fmt(v.limit.to)))
    self.limit:SetOn(v.limit.can,v.limit.reason)
    self.limit:SetLabel(v.limit.maxed and "Unlocked" or "Unlock +5")
    self.limit:SetTip("Limit break",v.limit.reason or "Raises the cap. Your current level stays the same.")
    for i,r in ipairs(self.rows) do
      local p=v.rows[i]
      r.label:SetText(p.label.." "..fmt(p.points).." / "..fmt(p.max).."   Bonus +"..fmt(p.bonus))
      r.cost:SetText("+"..fmt(p.gain).." "..p.label..": 1 "..(p.costItem or "material").." + "..fmt(p.cost.gold).." gold")
      r.button:SetOn(p.can,p.reason); r.button:SetTip("Add "..p.label.." point",p.reason or "Permanent bonus. A point takes one material of any colour, the one you hold most of first. Points carry through evolution.")
    end
  end
  function f:Open(uid) self.uid=uid; self.message:Clear(); self:Refresh(); if D.entry(uid) then self:Show() end end
  f:SetScript("OnClick",function() f:Hide() end)
  f:Hide(); return f
end
