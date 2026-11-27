local T,ns=...
local G,C=ns.Game,ns.TeamConfig
local function fixture()
  local db=G.init(nil); G.chooseStarter(db,"murloc"); T.openStages(db.profile)
  local p=db.profile; p.tutorial.drag=true
  local a=ns.Profile.addCreature(p,"kobold_miner",0)
  local b=ns.Profile.addCreature(p,"riverpaw_mystic",0)
  p.collection[a].skill=1
  T.awakenAll(p) -- every awakening on (#54), as these tests were written
  return db,a,b
end
local function unlock(p)
  for _,key in ipairs({"elwynn","westfall","deadmines","shadowfang"}) do
    p.dungeons[key]={unlocked=true,clears=1}
  end
end
T.test("unconfigured teams retain old shapes and exact base members",function()
  local db=fixture(); local p=db.profile
  local before=ns.Util.deepCopy(p); C.repair(p); T.eq(p,before); T.eq(p.teamConfig,nil)
  -- Members as Run.members makes them, with the team's Skill Boost awakenings (#5) applied once.
  local plain=ns.Run.members(p,ns.Profile.teamUids(p)); ns.Run.applySkillBoost(plain)
  T.eq(ns.Run.teamMembers(p),plain)
  local r=ns.Run.new(p,"elwynn",9,{id="r99"}); T.eq(r.badge,nil)
  T.eq({r.maxHp,r.rcv},{ns.Run.teamTotals(plain)})
end)
T.test("assists replace only the active and its skill level, with plus two cooldown",function()
  local db,a=fixture(); local p=db.profile
  local host=p.collection[p.teams[1][1]]; host.plus={hp=12,atk=3}; host.level=10
  local before=ns.Run.member(host); local donor=p.collection[a]
  local ok,events=G.setAssist(db,1,1,a); T.ok(ok); T.eq(events[1].type,"assistSet")
  local m=ns.Run.teamMembers(p)[1]
  T.eq({m.uid,m.key,m.level,m.hp,m.atk,m.rcv,m.attr,m.family,m.leader},
    {before.uid,before.key,before.level,before.hp,before.atk,before.rcv,before.attr,before.family,before.leader})
  T.eq(m.active,ns.Creatures[donor.key].active); T.eq(m.skill,1)
  -- The inherited skill starts like any other: its start charge, then the team's Skill Boost awakenings once.
  local boost=ns.Awaken.skillBoost(ns.Awaken.teamCounts(ns.Run.teamMembers(p)))
  T.eq(m.cdMax,ns.Progression.cdMax(m.active,1)+2); T.eq(m.cd,math.max(1,ns.Run.startCd(m.cdMax)-boost))
  T.eq(m.assist,{uid=a,key=donor.key,skill=1})
  T.eq(host, p.collection[host.uid]); T.eq(host.skill,0)
  donor.key="kobold_miner_ascended"; donor.skill=2
  local newer=ns.Run.teamMembers(p)[1]; T.eq(newer.active,ns.Creatures[donor.key].active)
  T.eq(newer.cdMax,ns.Progression.cdMax(newer.active,2)+2)
  T.eq(m.assist.key,"kobold_miner")
end)
T.test("assist validation rejects bodies, repeats, empty slots and changes during a run atomically",function()
  local db,a,b=fixture(); local p=db.profile
  T.ok(G.setAssist(db,1,1,a))
  for _,case in ipairs({{1,2,a,"assistBusy"},{1,1,p.teams[1][2],"assistOnTeam"},
    {1,5,b,"emptyAssistSlot"},{6,1,a,"badTeam"},{1,6,a,"badSlot"},{1,1,999,"unknown"}}) do
    local before=ns.Util.deepCopy(p)
    T.eq(select(2,G.setAssist(db,case[1],case[2],case[3])),case[4]); T.eq(p,before)
  end
  local before=ns.Util.deepCopy(p)
  T.eq(select(2,G.setTeamSlot(db,1,2,a)),"assistBusy"); T.eq(p,before)
  T.ok(G.setAssist(db,1,2,b)); T.ok(G.setAssist(db,1,1,nil)); T.eq(C.assistUid(p,1,1),nil)
  T.ok(G.setTeamSlot(db,1,1,a))
  T.ok(G.startRun(db,"elwynn",9)); before=ns.Util.deepCopy(db)
  T.eq(select(2,G.setAssist(db,1,2,nil)),"inRun"); T.eq(select(2,G.setTeamBadge(db,1,nil)),"inRun"); T.eq(db,before)
end)
T.test("assists belong to slots and are released when a slot is cleared",function()
  local db,a=fixture(); local p=db.profile; local team=p.teams[1]
  T.ok(G.setAssist(db,1,2,a)); local first,second=team[1],team[2]
  T.ok(G.setTeamSlot(db,1,1,second)); T.eq(team[2],first); T.eq(C.assistUid(p,1,2),a)
  T.ok(G.setTeamSlot(db,1,2,nil)); T.eq(C.assistUid(p,1,2),nil); T.eq(p.teamConfig,nil)
end)
T.test("saved teams copy choices independently, reuse creatures across teams, and clear choices",function()
  local db,a=fixture(); local p=db.profile; unlock(p)
  G.setAssist(db,1,1,a); G.setTeamBadge(db,1,"stalwart_guard")
  T.ok(G.copyTeam(db,1,2)); T.eq(C.get(p,2),C.get(p,1)); T.ok(C.get(p,1)~=C.get(p,2))
  T.ok(G.setAssist(db,2,1,nil)); T.eq(C.assistUid(p,1,1),a)
  T.ok(G.setTeamSlot(db,2,2,a)); T.eq(p.teams[2][2],a)
  T.ok(G.clearTeam(db,2)); T.eq(p.teamConfig[2],nil); T.eq(C.badge(p,1),"stalwart_guard")
end)
T.test("holes retain the assist's original slot and a guild helper receives none",function()
  local db,a,b=fixture(); local p=db.profile
  T.ok(G.setTeamSlot(db,1,5,p.teams[1][4])); G.setTeamSlot(db,1,2,nil); G.setTeamSlot(db,1,3,nil)
  G.setAssist(db,1,5,a); G.setAssist(db,1,1,b)
  local own=ns.Run.teamMembers(p); T.eq(#own,2); T.eq(own[2].assist.uid,a); T.eq(own[2].helper,nil)
  -- #62: the borrowed helper joins as slot 6, after the team's own slot 5 (which keeps its assist).
  local borrowed=ns.Run.teamMembers(p,nil,{key="water_elemental",level=12,skill=1,from="Guildie"})
  T.eq(#borrowed,3); T.eq(borrowed[1].assist.uid,b); T.eq(borrowed[2].assist.uid,a); T.eq(borrowed[3].assist,nil); T.eq(borrowed[3].uid,nil)
  T.ok(borrowed[3].helper)
  T.eq(C.assistUid(p,1,5),a)
end)
T.test("assists do not add bodies, families or attributes; no-healers judges the equipped skill",function()
  local db,a,b=fixture(); local p=db.profile
  p.teams[1]={p.teams[1][1]}; G.setAssist(db,1,1,a)
  local members=ns.Run.teamMembers(p)
  T.ok(ns.Progression.RESTRICTIONS.noFire(members)); T.ok(ns.Progression.RESTRICTIONS.smallTeam(members))
  T.ok(ns.Progression.RESTRICTIONS.oneFamily(members)); T.ok(ns.Progression.RESTRICTIONS.noHealers(members))
  G.setAssist(db,1,1,b); members=ns.Run.teamMembers(p)
  T.eq(ns.Progression.RESTRICTIONS.noHealers(members),false)
  T.eq(G.restrictedCheck(db,"deadmines").met,false)
end)
T.test("run uses inherited skill through the normal log and recharges to inherited max",function()
  local db,a=fixture(); G.setAssist(db,1,1,a); T.ok(G.startRun(db,"elwynn",17))
  local r=db.run; r.team[1].cd=0
  local ok,events=G.useActive(db,1); T.ok(ok); T.eq(events[1].type,"active")
  T.eq(events[1].skill,r.team[1].active); T.eq(r.team[1].cd,r.team[1].cdMax)
  T.ok(ns.Describe.active(r.team[1].active,{skill=r.team[1].skill,member=r.team[1]}):find("Cooldown "..r.team[1].cdMax,1,true))
  local resumed=G.init(ns.Util.deepCopy(db)); T.ok(resumed.run)
  T.eq(resumed.run.team[1].assist.uid,a); T.eq(resumed.run.team[1].cd,r.team[1].cd)
end)
T.test("each badge unlocks from its own normal clear, never merely an unlock or a heroic clear",function()
  local db=fixture(); local p=db.profile
  for _,key in ipairs(ns.TeamBadgeOrder) do
    local b=ns.TeamBadges[key]; local before=ns.Util.deepCopy(p)
    T.eq(select(2,G.setTeamBadge(db,1,key)),"badgeLocked"); T.eq(p,before)
    p.dungeons[b.dungeon]={unlocked=true,clears=0,heroicClears=1}
    T.eq(select(2,G.setTeamBadge(db,1,key)),"badgeLocked")
    p.dungeons[b.dungeon].clears=1
    local ok,ev=G.setTeamBadge(db,1,key); T.ok(ok); T.eq(ev[1],{type="badgeSet",team=1,badge=key})
    T.eq(C.badge(p),key)
  end
  T.eq(select(2,G.setTeamBadge(db,1,"other")),"unknownBadge")
  T.eq(select(2,G.setTeamBadge(db,2,"quick_start")),"emptyTeam")
  T.ok(G.setTeamBadge(db,1,nil)); T.eq(p.teamConfig,nil)
end)
T.test("HP and RCV badges apply once after leader totals and survive recalculation",function()
  local db=fixture(); local p=db.profile; unlock(p)
  local base=G.teamPreview(db)
  for _,test in ipairs({{"stalwart_guard","hp",1.1},{"field_medic","rcv",1.05}}) do
    G.setTeamBadge(db,1,test[1]); local preview=G.teamPreview(db)
    T.eq(preview[test[2]],math.floor(base[test[2]]*test[3]+0.5))
    T.ok(G.startRun(db,"elwynn",32)); local r=db.run
    T.eq(r.maxHp,preview.hp); T.eq(r.rcv,preview.rcv)
    T.eq({ns.Run.teamTotals(r.team,r.badge)},{r.maxHp,r.rcv})
    local hp,rcv=r.maxHp,r.rcv
    ns.Combat.swapLeader(r,2); T.eq({r.maxHp,r.rcv},{ns.Run.teamTotals(r.team,r.badge)})
    local resumed=G.init(ns.Util.deepCopy(db)); T.eq(resumed.run.badge,test[1]); T.eq(resumed.run.maxHp,r.maxHp)
    G.abandonRun(db)
  end
end)
T.test("move badge adds one second, whatever an old save's pace was, with normal status effects",function()
  local db=fixture(); local p=db.profile; unlock(p); G.setTeamBadge(db,1,"steady_hands")
  for _,old in ipairs({"standard","relaxed","brisk"}) do
    db.settings.moveTime=old; local prev=G.teamPreview(db); T.ok(G.startRun(db,"elwynn",8))
    local r=db.run; local with=G.moveTime(db); T.near(with,prev.moveTime)
    r.badge=nil; T.near(with,G.moveTime(db)+1); r.badge="steady_hands"
    r.status.moveBonus={seconds=2,turns=2}; r.status.haste={seconds=1,turns=2}; T.near(G.moveTime(db),with+1)
    G.abandonRun(db)
  end
end)
T.test("Skill Boost badge starts one turn sooner including inherited and borrowed skills",function()
  local db,a=fixture(); local p=db.profile; unlock(p); G.setAssist(db,1,1,a)
  local base=ns.Run.teamMembers(p); G.setTeamBadge(db,1,"quick_start")
  local boosted=ns.Run.teamMembers(p)
  for i,m in ipairs(base) do T.eq(boosted[i].cd,math.max(1,m.cd-1)); T.eq(boosted[i].cdMax,m.cdMax) end
  local borrowed=ns.Run.teamMembers(p,nil,{key="water_elemental",level=12,skill=1,from="Guildie"})
  local m=borrowed[#borrowed]; T.eq(m.cd,math.max(1,ns.Run.startCd(m.cdMax)-1))
  -- Simulate two awakening start charges applied by Run.members before assist replacement.
  local raw=ns.Run.members(p,ns.Profile.teamUids(p)); local original=raw[1].cd
  for _,member in ipairs(raw) do member.cd=math.max(1,member.cd-2) end
  local inherited=C.applyMembers(p,1,raw)[1]
  T.eq(inherited.cd,math.max(1,ns.Run.startCd(inherited.cdMax)-math.min(2,original-1)-1))
end)
T.test("inherited starting charge uses the full awakening boost even when the host was clamped",function()
  local db,a=fixture(); local p=db.profile
  p.collection[a].key="ghamoo_ra"; p.collection[a].skill=0; G.setAssist(db,1,1,a)
  local raw=ns.Run.members(p,ns.Profile.teamUids(p)); raw[1].cd=1
  local saved=ns.Awaken
  ns.Awaken={teamCounts=function(team) return team end,skillBoost=function() return 4 end}
  local inherited=C.applyMembers(p,1,raw)[1]
  T.ok(ns.Run.startCd(inherited.cdMax)-4>1)
  T.eq(inherited.cd,math.max(1,ns.Run.startCd(inherited.cdMax)-4))
  ns.Awaken=saved
end)
T.test("repair keeps future badge and owned assist keys inactive without losing their assignment",function()
  local db,a=fixture(); local p=db.profile
  p.collection[a].key="future_creature"
  p.teamConfig={[1]={badge="future_badge",assists={[1]=a}}}
  ns.Profile.repair(p)
  T.eq(p.teamConfig[1],{badge="future_badge",assists={[1]=a}})
  T.eq(C.badge(p),nil); T.eq(ns.Run.teamMembers(p)[1].assist,nil)
end)
T.test("repair accepts old saves and cleans corrupt choices in deterministic slot order",function()
  local db,a,b=fixture(); local p=db.profile; unlock(p)
  p.teamConfig={[1]={badge="stalwart_guard",assists={[1]=a,[2]=a,[3]=p.teams[1][1],[4]=999,[8]=b},future=8},
    [2]={badge="quick_start"},[7]={assists={a}},bad="no"}
  ns.Profile.repair(p)
  T.eq(p.teamConfig,{[1]={badge="stalwart_guard",assists={[1]=a},future=8}})
  local resumed=G.init(ns.Util.deepCopy(db)); T.eq(resumed.version,ns.Save.CURRENT); T.eq(resumed.profile.teamConfig,p.teamConfig)
  p.teamConfig="no"; ns.Profile.repair(p); T.eq(p.teamConfig,nil)
  p.teamConfig={[1]={badge={},assists="bad"}}; ns.Profile.repair(p); T.eq(p.teamConfig,nil)
end)
T.test("run repair drops malformed optional metadata without rebuilding committed stats",function()
  local db,a=fixture(); unlock(db.profile); G.setAssist(db,1,1,a); G.setTeamBadge(db,1,"stalwart_guard")
  G.startRun(db,"elwynn",19); local r=db.run; local hp=r.maxHp
  r.badge={}; r.team[1].assist.skill=0/0
  T.ok(ns.Run.validate(r)); T.eq(r.badge,nil); T.eq(r.team[1].assist,nil); T.eq(r.maxHp,hp)
  T.ok(ns.Run.validate(r)); T.eq(r.maxHp,hp)
end)
T.test("continuing retains every badge and assist without granting starting charge again",function()
  for _,key in ipairs(ns.TeamBadgeOrder) do
    local db,a=fixture(); unlock(db.profile); G.setAssist(db,1,1,a); G.setTeamBadge(db,1,key)
    ns.Economy.grant(db,"gift","test",20,1795017600)
    G.startRun(db,"elwynn",937); local r=db.run
    for _,m in ipairs(r.team) do m.cd=m.cdMax end
    local hp,rcv=r.maxHp,r.rcv; r.hp=0; r.downed=true
    T.ok(G.continueRun(db,1795017600)); T.eq(r.badge,key)
    T.eq({r.hp,r.maxHp,r.rcv},{hp,hp,rcv}); T.eq(r.team[1].assist.uid,a)
    for _,m in ipairs(r.team) do T.eq(m.cd,m.cdMax) end
  end
end)
T.test("a new floor keeps the used inherited cooldown instead of repeating Skill Boost",function()
  local db,a=fixture(); unlock(db.profile)
  db.profile.collection[a].key="hogger"; db.profile.collection[a].skill=0
  G.setAssist(db,1,1,a); G.setTeamBadge(db,1,"quick_start"); G.startRun(db,"elwynn",937)
  local r=db.run; r.team[1].cd=0
  for i,e in ipairs(r.enemies) do e.hp=i==1 and 1 or 0; if i>1 then e.dead=true end end
  T.ok(G.useActive(db,1)); T.eq(r.floor,2); T.eq(r.team[1].cd,r.team[1].cdMax)
  T.eq(r.team[1].assist.uid,a)
end)
