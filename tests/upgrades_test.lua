local T, ns = ...
local G,P = ns.Game,ns.Progression
local function fixture(key)
  local db=G.init(nil); G.chooseStarter(db,"murloc"); T.openStages(db.profile)
  local uid=ns.Profile.addCreature(db.profile,key or "timber_wolf",0)
  local e=db.profile.collection[uid]; e.level=P.maxLevel(e.key)
  T.awakenAll(db.profile) -- every awakening on (#54), as these tests were written
  db.profile.gold=100000
  for _,item in ipairs(ns.MaterialOrder) do G.grantMaterial(db,item,1000) end
  return db,uid,e
end
T.test("old stats and optional save fields stay unchanged without upgrades",function()
  for key,c in pairs(ns.Creatures) do
    local e={key=key,level=c.maxLevel}
    T.eq(P.entryStats(e),P.stats(key,e.level)); T.eq(P.levelCap(e),c.maxLevel)
    P.repairUpgrades(e); T.eq(e,{key=key,level=c.maxLevel})
  end
end)
T.test("two paid limit breaks unlock five levels each and stop at ten",function()
  local db,uid,e=fixture(); local base=P.maxLevel(e.key)
  local ok,ev=G.limitBreak(db,uid); T.ok(ok)
  -- #80: half the XP of a level at the 1-star cap of 15 (12,620 since wave 8), rounded to 100; the second costs twice that.
  T.eq(ev[1],{type="limitBreak",uid=uid,key=e.key,from=base,cap=base+5,cost=6300,item="nature_essence",count=5})
  T.eq(e.level,base); T.eq(P.levelCap(e),base+5)
  T.eq(select(2,G.limitBreak(db,uid)),"limitLevel")
  P.addXp(e,1000000); T.eq(e.level,base+5); T.eq(e.xp,0)
  T.ok(G.limitBreak(db,uid)); T.eq(P.levelCap(e),base+10)
  T.eq(db.profile.gold,100000-6300-12600); T.eq(db.profile.items.nature_essence,985)
  local before=ns.Util.deepCopy(db)
  T.eq(select(2,G.limitBreak(db,uid)),"limitMax"); T.eq(db,before)
  P.addXp(e,1000000); T.eq(e.level,base+10); T.eq(e.xp,0)
end)
T.test("limit-broken training charges its own price and retains partial XP",function()
  local db,uid,e=fixture(); local base=e.level
  T.ok(G.limitBreak(db,uid)); e.xp=17
  T.eq(G.trainCost(db,uid),math.floor(P.xpToNext(base)*P.TRAIN_GOLD_ABOVE_CAP/5+0.5)*5) -- #83: a gold per XP
  local gold=db.profile.gold
  local ok,ev=G.train(db,uid); T.ok(ok); T.eq(ev[1].level,base+1)
  T.eq(e.xp,17); T.eq(db.profile.gold,gold-math.floor(P.xpToNext(base)*P.TRAIN_GOLD_ABOVE_CAP/5+0.5)*5)
  e.level=base+5; T.eq(select(2,G.train(db,uid)),"maxLevel")
end)
T.test("post-cap growth is one quarter of the original slope for evolved forms too",function()
  for _,key in ipairs({"timber_wolf","hogger_ascended","winter_wolf"}) do
    local c=ns.Creatures[key]; local e={key=key,level=c.maxLevel+10,limitBreak=10}
    for _,stat in ipairs({"hp","atk","rcv"}) do
      local r=c[stat]; local s=P.statLevel(key)
      local top=r[1]+(r[2]-r[1])*((c.maxLevel-1)/(s-1))   -- #83: the cap's value on the stat range's slope
      local expected=math.floor(top+(r[2]-r[1])/(s-1)*0.25*10+0.5)
      T.eq(P.entryStats(e)[stat],expected)
    end
    T.eq(P.stats(key,c.maxLevel+10),P.stats(key,c.maxLevel))
    e.level=c.maxLevel+100; T.eq(P.entryStats(e),P.stats(key,c.maxLevel+10,e))
  end
end)
T.test("each plus stat has its own cost, bonus and cap with a total of 90",function()
  local db,uid,e=fixture(); local base=P.entryStats(e)
  for _,stat in ipairs({"hp","atk","rcv"}) do
    local gold=db.profile.gold
    local ok,ev=G.addPlus(db,uid,stat); T.ok(ok)
    T.eq(ev[1].type,"plus"); T.eq(ev[1].gain,P.PLUS_VALUE[stat]); T.eq(ev[1].points,1)
    T.eq(db.profile.gold,gold-50); T.eq(P.plusCost(e,stat).gold,60)
    T.eq(P.entryStats(e)[stat],base[stat]+P.PLUS_VALUE[stat])
  end
  e.plus={hp=29,atk=30,rcv=30}
  T.ok(G.addPlus(db,uid,"hp")); T.eq(P.plusCount(e),90)
  local before=ns.Util.deepCopy(db)
  for _,stat in ipairs({"hp","atk","rcv"}) do T.eq(select(2,G.addPlus(db,uid,stat)),"plusMax") end
  T.eq(select(2,G.addPlus(db,uid,"armor")),"badStat"); T.eq(db,before)
end)
T.test("upgrade failures never spend resources or change the entry",function()
  for _,name in ipairs({"limitBreak","addPlus"}) do
    local db,uid=fixture(); db.profile.items={}
    local before=ns.Util.deepCopy(db)
    T.eq(select(2,G[name](db,uid,"hp")),name=="addPlus" and "missingAnyMaterial" or "missingMaterial"); T.eq(db,before)
    db.profile.items.nature_essence=100; db.profile.gold=0; before=ns.Util.deepCopy(db)
    T.eq(select(2,G[name](db,uid,"hp")),"gold"); T.eq(db,before)
    T.eq(select(2,G[name](db,-1,"hp")),"unknown"); T.eq(db,before)
    db.run={}; before=ns.Util.deepCopy(db)
    T.eq(select(2,G[name](db,uid,"hp")),"inRun"); T.eq(db,before)
  end
end)
T.test("plus and limit capacity carry through a chosen evolution",function()
  local db,uid,e=fixture(); G.limitBreak(db,uid); G.addPlus(db,uid,"atk")
  local level=e.level
  T.ok(G.evolve(db,uid,"winter_wolf")); T.eq(e.level,level)
  T.eq(P.levelCap(e),ns.Creatures.winter_wolf.maxLevel+5); T.eq(e.plus,{atk=1})
  T.eq(P.upgradeMaterial(e.key),"nature_essence")
end)
T.test("upgrades repair malformed fields without a migration or changing unknown creatures",function()
  local db,uid,e=fixture(); e.limitBreak="8.8"; e.plus={hp="104.8",atk=-2,rcv=0/0,future=7}
  local version=db.version
  local repaired=G.init(ns.Util.deepCopy(db)); e=repaired.profile.collection[uid]
  T.eq(e.limitBreak,5); T.eq(e.plus,{hp=30,future=7}); T.eq(repaired.version,version)
  for _,bad in ipairs({-5,0/0,1/0,{},"no"}) do
    e.limitBreak=bad; e.plus=bad; P.repairUpgrades(e)
    T.eq(e.limitBreak,nil)
    if type(bad)~="table" then T.eq(e.plus,nil) end
  end
  e.limitBreak=100; e.plus={hp=2.9,atk="3",rcv=1/0}; P.repairUpgrades(e)
  T.eq(e.limitBreak,10); T.eq(e.plus,{hp=2,atk=3})
  local unknown={key="future_creature",level=7,limitBreak="future",plus={future=99}}
  db.profile.collection[999]=unknown; ns.Profile.repair(db.profile)
  T.eq(unknown.limitBreak,"future"); T.eq(unknown.plus,{future=99})
end)
T.test("run snapshots include upgraded stats once, keep copies, and repair optional markers",function()
  local db,uid,e=fixture(); G.limitBreak(db,uid); e.level=e.level+3; e.plus={hp=12,atk=2,rcv=1}
  db.profile.teams[db.profile.activeTeam]={uid}; db.profile.tutorial.drag=true
  T.ok(G.startRun(db,"elwynn",3233)); local m=db.run.team[1]
  -- Upgraded stats, then the creature's stat awakenings (#5) on top, exactly once.
  local s=ns.Awaken.applyStats(ns.Creatures[e.key],P.entryStats(e)); T.eq({m.hp,m.atk,m.rcv},{s.hp,s.atk,s.rcv})
  T.eq(m.plus,e.plus); T.eq(m.limitBreak,5); e.plus.hp=99; T.eq(m.plus.hp,12)
  m.plus.atk=1000; m.limitBreak=1/0; local hp=m.hp
  T.ok(ns.Run.validate(db.run)); T.eq(m.plus.atk,30); T.eq(m.limitBreak,nil); T.eq(m.hp,hp)
  local resumed=G.init(ns.Util.deepCopy(db)); T.ok(resumed.run); T.eq(resumed.run.team[1].hp,hp)
end)
T.test("existing isolated floor drops grant materials usable by both upgrades",function()
  local db,uid,e=fixture(); db.profile.items={}; local r={seed=3233,rng=999,materialEligible=true}
  for _=1,1000 do local item=G.rollMaterial(r); if item then T.ok(G.grantMaterial(db,item,1)) end end
  T.eq(r.rng,999); T.ok((db.profile.items.nature_essence or 0)>=6)
  T.ok(G.limitBreak(db,uid)); T.ok(G.addPlus(db,uid,"hp"))
end)
T.test("shop rows reuse canonical essence keys and the material grant kind",function()
  local rows=G.progressionShopRows(); T.eq(#rows,5)
  for i,row in ipairs(rows) do
    T.eq(row.key,"material_"..ns.MaterialOrder[i]); T.eq(row.kind,"material")
    T.eq(row.item,ns.MaterialOrder[i]); T.eq(row.count,1); T.eq(row.price,2)
    local db=G.init(nil); T.ok(G.grantMaterial(db,row.item,row.count)); T.eq(db.profile.items[row.item],1)
  end
end)
