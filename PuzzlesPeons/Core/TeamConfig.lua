local ADDON, ns = ...
-- Per-saved-team choices. No changes to collection creatures, no RNG.
local C = {}; ns.TeamConfig = C
C.ASSIST_PENALTY = 2
function C.get(p, team)
  local all = type(p.teamConfig)=="table" and p.teamConfig or {}
  local cfg = all[team or p.activeTeam]
  return type(cfg)=="table" and cfg or {}
end
function C.badgeUnlocked(p, key)
  if key==nil then return true end
  local b = ns.TeamBadges and ns.TeamBadges[key]
  local d = b and p.dungeons and p.dungeons[b.dungeon]
  return type(d)=="table" and (tonumber(d.clears) or 0)>0
end
function C.badge(p, team)
  local key = C.get(p,team).badge
  return C.badgeUnlocked(p,key) and key or nil
end
function C.assistUid(p, team, slot)
  local list = C.get(p,team).assists
  return type(list)=="table" and list[slot] or nil
end
function C.assistSlot(p, team, uid)
  if uid==nil then return nil end
  for slot=1,ns.Profile.TEAM_SIZE do if C.assistUid(p,team,slot)==uid then return slot end end
end
function C.canAssist(p, teamIdx, slot, uid)
  if not ns.Profile.validTeam(teamIdx, p) then return false,"badTeam" end
  if type(slot)~="number" or slot~=math.floor(slot) or slot<1 or slot>ns.Profile.TEAM_SIZE then return false,"badSlot" end
  if uid==nil then return true end
  local team=p.teams[teamIdx] or {}
  local host=team[slot] and p.collection[team[slot]]
  if not host or not ns.Creatures[host.key] then return false,"emptyAssistSlot" end
  local e=p.collection[uid]; local c=e and ns.Creatures[e.key]
  if not c or not ns.Actives[c.active] then return false,"unknown" end
  for i=1,ns.Profile.TEAM_SIZE do if team[i]==uid then return false,"assistOnTeam" end end
  local used=C.assistSlot(p,teamIdx,uid)
  if used and used~=slot then return false,"assistBusy" end
  return true
end
local function trim(p, team)
  local cfg=C.get(p,team)
  if type(cfg.assists)=="table" and next(cfg.assists)==nil then cfg.assists=nil end
  if next(cfg)==nil and type(p.teamConfig)=="table" then p.teamConfig[team]=nil end
  if type(p.teamConfig)=="table" and next(p.teamConfig)==nil then p.teamConfig=nil end
end
function C.setAssist(p, team, slot, uid)
  if uid~=nil then
    p.teamConfig=p.teamConfig or {}; p.teamConfig[team]=p.teamConfig[team] or {}
    local cfg=p.teamConfig[team]; cfg.assists=cfg.assists or {}; cfg.assists[slot]=uid
  else
    local cfg=C.get(p,team); if type(cfg.assists)=="table" then cfg.assists[slot]=nil end
    trim(p,team)
  end
end
function C.setBadge(p, team, key)
  if key then p.teamConfig=p.teamConfig or {}; p.teamConfig[team]=p.teamConfig[team] or {}; p.teamConfig[team].badge=key
  else local cfg=C.get(p,team); cfg.badge=nil; trim(p,team) end
end
function C.copy(p, from, to)
  local cfg=C.get(p,from)
  if next(cfg) then p.teamConfig=p.teamConfig or {}; p.teamConfig[to]=ns.Util.deepCopy(cfg)
  elseif type(p.teamConfig)=="table" then p.teamConfig[to]=nil; trim(p,to) end
end
function C.clear(p, team)
  if type(p.teamConfig)=="table" then p.teamConfig[team]=nil; trim(p,team) end
end
function C.repair(p)
  if p.teamConfig==nil then return end
  if type(p.teamConfig)~="table" then p.teamConfig=nil; return end
  for team,cfg in pairs(p.teamConfig) do
    if not ns.Profile.validTeam(team, p) or type(cfg)~="table" or ns.Profile.teamEmpty(p,team) then p.teamConfig[team]=nil
    else
      if cfg.badge~=nil and (type(cfg.badge)~="string" or
        (ns.TeamBadges[cfg.badge] and not C.badgeUnlocked(p,cfg.badge))) then cfg.badge=nil end
      if cfg.assists~=nil then
        if type(cfg.assists)~="table" then cfg.assists=nil
        else
          -- Clear before validating in slot order: the first valid assignment wins a duplicate.
          local old=cfg.assists; cfg.assists={}
          local bodies,used={},{}
          local slots=p.teams[team] or {}
          for slot=1,ns.Profile.TEAM_SIZE do if slots[slot] then bodies[slots[slot]]=true end end
          for slot=1,ns.Profile.TEAM_SIZE do
            local uid=old[slot]
            if type(uid)=="number" and uid>0 and uid<math.huge and uid==math.floor(uid)
              and p.collection[uid] and p.collection[slots[slot]] and not bodies[uid] and not used[uid] then
              cfg.assists[slot]=uid; used[uid]=true
            end
          end
        end
      end
      trim(p,team)
    end
  end
end
-- Called after Run.members so future awakening start charges remain in effect on an inherited skill.
function C.applyMembers(p, teamIdx, members)
  local team=p.teams[teamIdx or p.activeTeam] or {}
  local badge=ns.TeamBadges[C.badge(p,teamIdx)]
  local A=ns.Awaken
  local awakeningBoost=A and A.teamCounts and A.skillBoost and A.skillBoost(A.teamCounts(members)) or nil
  for _,m in ipairs(members) do
    if not m.borrowed then
      for slot=1,ns.Profile.TEAM_SIZE do
        if team[slot]==m.uid then
          local uid=C.assistUid(p,teamIdx,slot)
          if uid and C.canAssist(p,teamIdx or p.activeTeam,slot,uid) then
            local e=p.collection[uid]; local c=ns.Creatures[e.key]
            local charge=awakeningBoost or math.max(0,ns.Run.startCd(m.cdMax)-(m.cd or 0))
            m.assist={uid=uid,key=e.key,skill=e.skill or 0}
            m.active=c.active; m.skill=e.skill or 0
            m.cdMax=ns.Progression.cdMax(m.active,m.skill)+C.ASSIST_PENALTY
            m.cd=math.max(1,ns.Run.startCd(m.cdMax)-charge)
          end
          break
        end
      end
    end
    if badge and badge.skillBoost then m.cd=math.max(1,m.cd-badge.skillBoost) end
  end
  return members
end
function C.totals(hp, rcv, key)
  local b=ns.TeamBadges and ns.TeamBadges[key]
  if not b then return hp,rcv end
  return math.floor(hp*(b.hp or 1)+0.5),math.floor(rcv*(b.rcv or 1)+0.5)
end
function C.repairRun(run)
  if run.badge~=nil and (type(run.badge)~="string" or not ns.TeamBadges[run.badge]) then run.badge=nil end
  for _,m in ipairs(run.team) do
    local a=m.assist
    if a~=nil then
      if m.borrowed or type(a)~="table" or type(a.uid)~="number" or a.uid~=math.floor(a.uid)
        or a.uid<1 or a.uid==math.huge or not ns.Creatures[a.key] or type(a.skill)~="number"
        or a.skill~=a.skill or a.skill==math.huge or a.skill==-math.huge then m.assist=nil
      else
        a.skill=math.max(0,math.min(ns.Progression.skillCap(a.key),math.floor(a.skill)))
      end
    end
  end
end
