local ADDON, ns = ...
local G,C=ns.Game,ns.TeamConfig
function G.setAssist(db, team, slot, uid)
  if db.run then return false,"inRun" end
  local ok,why=C.canAssist(db.profile,team,slot,uid); if not ok then return false,why end
  C.setAssist(db.profile,team,slot,uid)
  local e=uid and db.profile.collection[uid]
  return true,{{type="assistSet",team=team,slot=slot,uid=uid,key=e and e.key}}
end
function G.setTeamBadge(db, team, key)
  if db.run then return false,"inRun" end
  if not ns.Profile.validTeam(team, db.profile) then return false,"badTeam" end
  if ns.Profile.teamEmpty(db.profile,team) then return false,"emptyTeam" end
  if key~=nil and (type(key)~="string" or not ns.TeamBadges[key]) then return false,"unknownBadge" end
  if not C.badgeUnlocked(db.profile,key) then return false,"badgeLocked" end
  C.setBadge(db.profile,team,key)
  return true,{{type="badgeSet",team=team,badge=key}}
end
