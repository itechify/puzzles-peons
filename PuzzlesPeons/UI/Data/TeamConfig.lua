local ADDON, ns = ...
local D,C,P = ns.UI.Data,ns.TeamConfig,ns.Progression
local fmt=ns.Util.fmtInt
local reasons={
  assistOnTeam="An assist must be outside this team.",
  assistBusy="Remove its assist assignment before using it elsewhere on this team.",
  emptyAssistSlot="Put a creature in this slot first.",
  unknownBadge="That badge is not available.",
  badgeLocked="Clear its dungeon to unlock this badge.",
}
function D.teamConfigReason(code) return reasons[code] or D.reason(code) end
function D.assistSlotOf(uid)
  return C.assistSlot(D.profile(),select(2,D.team()),uid)
end
function D.assistLine(member)
  local a=member and member.assist
  if not a then return nil end
  return "Using "..(ns.Actives[member.active] and ns.Actives[member.active].name or "a skill").." from "..D.name(a.key).."."
end
function D.teamActive(entry)
  local slot=D.teamSlotOf(entry.uid); if not slot then return nil end
  local uid=C.assistUid(D.profile(),select(2,D.team()),slot)
  local source=D.entry(uid); if not source then return nil end
  local def=D.def(source.key); if not def then return nil end
  local active=D.active(def.active,source.skill)
  if not active then return nil end
  active.cd=active.cd+C.ASSIST_PENALTY
  local skill=D.skill(source)
  if skill and skill.level>0 then
    skill.text="Skill Lv "..fmt(skill.level)..": cd "..fmt(P.cdMax(def.active,0)+C.ASSIST_PENALTY).."->"..fmt(active.cd)
  end
  return {active=active,skill=skill,line="Using "..active.name.." from "..D.name(source.key)..".",source=source.key}
end
function D.teamBadge(team)
  local key=C.badge(D.profile(),team); local b=key and ns.TeamBadges[key]
  return b and {key=key,name=b.name,text=b.text,letter=b.name:sub(1,1)} or nil
end
-- "3V": the team's number and the first letter of its badge's name (#53: the one name a badge has).
function D.teamTabLabel(team)
  local b=D.teamBadge(team.index)
  return fmt(team.index)..(b and b.letter or "")
end
function D.teamTactics()
  local p=D.profile(); local team,index=D.team(); local out={team=index,badge=D.teamBadge(index),sockets={}}
  for slot=1,D.teamSize() do
    local uid=C.assistUid(p,index,slot); local e=D.entry(uid)
    local host=D.entry(team[slot]); local def=e and D.def(e.key)
    local active=def and D.active(def.active,e.skill)
    local borrowed=slot==D.helperSlot() and D.pickedHelperRecord and D.pickedHelperRecord()
    local reason=D.run() and D.reason("inRun") or (not host and reasons.emptyAssistSlot or
      (borrowed and "Guild helpers use no assist. Choose your own helper first." or nil))
    out.sockets[slot]={uid=uid,key=e and e.key,icon=e and D.icon(e.key),can=not reason,reason=reason,
      title=e and ("Assist: "..D.name(e.key)) or ("Assist for slot "..fmt(slot)),
      tip=active and (active.name..". Cooldown "..fmt(active.cd+C.ASSIST_PENALTY).." (+2). Click to change or remove.") or
        "Choose an owned creature outside this team. Its active replaces the host's active at +2 cooldown."}
  end
  return out
end
function D.assistOptions(slot)
  local p=D.profile(); local _,team=D.team(); local out={}
  local current=C.assistUid(p,team,slot)
  local function row(e,selected)
    local def=D.def(e.key); local active=def and D.active(def.active,e.skill)
    if not active then return nil end
    local can,why=C.canAssist(p,team,slot,e.uid)
    if D.run() then can,why=false,"inRun" end
    return {uid=e.uid,key=e.key,name=D.name(e.key),icon=D.icon(e.key),can=can and not selected,selected=selected or nil,
      reason=not can and D.teamConfigReason(why) or (selected and "Already this slot's assist." or nil),
      summary=active.name.."\nCooldown "..fmt(active.cd+C.ASSIST_PENALTY).." (+2)",tip=active.text}
  end
  -- The current assist first, whatever the filter hides; then the collection as its grid is sorted and filtered,
  -- without the creatures on this team (they cannot assist it).
  local cur=current and D.entry(current)
  if cur then out[#out+1]=row(cur,true) end
  for _,e in ipairs(D.collection(D.setting("collectionSort"),D.setting("collectionFilter"))) do
    if e.uid~=current and not D.teamSlotOf(e.uid) then out[#out+1]=row(e,false) end
  end
  return out
end
function D.badgeOptions()
  local out={}; local current=D.teamBadge()
  for _,key in ipairs(ns.TeamBadgeOrder) do
    local b=ns.TeamBadges[key]; local ready=C.badgeUnlocked(D.profile(),key)
    local reason=not ready and ("Clear "..D.dungeonName(b.dungeon).." to unlock.") or nil
    if D.run() then reason=D.reason("inRun") end
    out[#out+1]={badge=key,name=b.name,summary=b.text,tip="Unlocked by clearing "..D.dungeonName(b.dungeon)..".",
      can=not reason,reason=reason,selected=current and current.key==key}
  end
  return out
end
