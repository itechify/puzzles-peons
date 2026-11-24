local T, ns = ...
local G, P, B, C = ns.Game, ns.Progression, ns.Board, ns.Combat
local function fixture(key, dungeon, level)
  local db=G.init(nil); G.chooseStarter(db,"murloc")
  local p=db.profile; p.tutorial.drag=true
  for _,d in ipairs(ns.DungeonOrder) do p.dungeons[d]={unlocked=true,clears=0} end
  T.openStages(p)
  local uid=ns.Profile.addCreature(p,key or "earth_elemental",0)
  p.collection[uid].level=level or 20; p.teams[1]={uid}
  T.ok(G.startRun(db,dungeon or "elwynn",52))
  return db,uid,db.run
end
local function has(events,kind,field,value)
  for _,e in ipairs(events or {}) do if e.type==kind and (not field or e[field]==value) then return e end end
end

T.test("#52.1 restricted medal and offender list use original attributes in both directions",function()
  for _,case in ipairs({{"elwynn","fire_elemental","fire","noFire"},
    {"shadowfang","shadowfang_moonwalker","shadow","noShadow"},
    {"blackfathom","water_elemental","frost","noFrost"}}) do
    for _,eligible in ipairs({false,true}) do
      local db,_,r=fixture(eligible and "earth_elemental" or case[2],case[1])
      C.attributeChange(r,{1},eligible and case[3] or "holy",2)
      T.eq(P.RESTRICTIONS[case[4]](r.team),eligible)
      T.eq(#P.restrictionOffenders(case[4],r.team),eligible and 0 or 1)
      G._finishRun(db,"victory",{})
      T.eq(db.profile.medals[case[1]].restricted==true,eligible)
    end
  end
end)

T.test("#52.13 a full-skill draw pays the drawn colour's material, never duplicate gold",function()
  local db=G.init(nil); G.chooseStarter(db,"murloc"); T.openStages(db.profile)
  local p=db.profile
  for _,entry in ipairs(ns.Draws.pool().list) do
    local uid=ns.Profile.addCreature(p,entry.key,0)
    p.collection[uid].skill=P.skillCap(entry.key)
  end
  p.gold=100; ns.Economy.grant(db,"gift","test",20,1795017600)
  local ok,events=ns.Draws.draw(db,1795017600,52); T.ok(ok)
  local recruit=has(events,"recruit"); local item=P.upgradeMaterial(recruit.key)
  T.eq(p.gold,100); T.eq(p.items[item],1); T.eq(recruit.gold,nil)
  T.eq(recruit.material,item); T.eq(recruit.materialCount,1)
  T.eq(ns.Describe.recruit(recruit),"Max skill: +1 "..ns.Items[item].name)
  -- A normal floor/contract duplicate still follows its existing gold rule.
  local r=ns.Profile.recruit(p,recruit.key,"test")
  T.ok(r.gold>0); T.eq(p.items[item],1)
end)

T.test("#52.20 continue info warns only when the real team averages at least three levels below the run",function()
  local db,_,r=fixture("earth_elemental","shadowfang",15)
  T.eq(G.continueInfo(db).underleveled,true)
  r.team[1].level=16; T.eq(G.continueInfo(db).underleveled,false)
  r.heroic=true; r.team[1].level=17; T.eq(G.continueInfo(db).underleveled,true)
  r.team[1].level=18; T.eq(G.continueInfo(db).underleveled,false)
  -- A borrowed helper is a real member; assists are not. Compare the mean without rounding it down.
  r.heroic=nil; r.team={{level=15},{level=16,helper=true,borrowed={from="Guildie"},assist={level=1}}}
  T.eq(G.continueInfo(db).underleveled,false)
  r.team[2].level=15; T.eq(G.continueInfo(db).underleveled,true)
end)

T.test("#52.17 conversions to hazards drop plus and preserve locks, including old saved flags",function()
  for _,to in ipairs({"blight","poison","bomb"}) do
    local b=B.fromRows({"FFINLH"}); B.enhance(b,{1}); B.lock(b,{1})
    B.setType(b,1,to)
    T.eq(B.mod(b,1,"plus"),nil); T.ok(B.isLocked(b,1)); T.eq(B.isEnhanced(b,1),false)
  end
  local db,_,r=fixture(); B.setType(r.board,1,"poison")
  r.board.mods={[1]={plus=1,lock=1}}
  T.ok(ns.Run.validate(r)); T.eq(B.mod(r.board,1,"plus"),nil); T.ok(B.isLocked(r.board,1))
  local b=B.deserialize("PFINLH;o=1:plus=1:lock=1")
  T.eq(B.mod(b,1,"plus"),nil); T.ok(B.isLocked(b,1))
end)

T.test("#52.15 continue preserves a player attribute change but clears enemy and legacy changes",function()
  for _,source in ipairs({"active","enemy","legacy"}) do
    local db,_,r=fixture("earth_elemental"); ns.Economy.grant(db,"gift","test",20,1795017600)
    C.attributeChange(r,{1},"fire",2,source~="legacy" and source or nil)
    if source=="legacy" then r.team[1].attributeChange.source=nil end
    r.hp=0; r.downed=true
    T.ok(G.continueRun(db,1795017600))
    if source=="active" then
      T.eq(r.team[1].attr,"fire"); T.eq(r.team[1].attributeChange.source,"active")
      local restored=G.init(ns.Util.deepCopy(db)); T.eq(restored.run.team[1].attributeChange.source,"active")
      C.tickStatuses(restored.run,{})
      T.eq(restored.run.team[1].attr,"fire")
      C.tickStatuses(restored.run,{})
      T.eq(restored.run.team[1].attr,"nature"); T.eq(restored.run.team[1].attributeChange,nil)
    else T.eq(r.team[1].attr,"nature"); T.eq(r.team[1].attributeChange,nil) end
  end
end)

T.test("#52.7 plus points cap at 30 and spend the most-held material of any colour",function()
  local db,uid=fixture("fire_elemental"); G.abandonRun(db)
  local p=db.profile; local e=p.collection[uid]; p.gold=100000
  p.items={fire_essence=0,nature_essence=5,frost_essence=3}
  local ok,events=G.addPlus(db,uid,"hp"); T.ok(ok)
  T.eq(events[1].item,"nature_essence"); T.eq(p.items.nature_essence,4)
  e.plus={hp=30,atk=30,rcv=30}; local before=ns.Util.deepCopy(db)
  T.eq(select(2,G.addPlus(db,uid,"hp")),"plusMax"); T.eq(db,before); T.eq(P.plusCount(e),90)
  e.plus={hp=99,atk=99,rcv=99}; ns.Profile.repair(p); T.eq(e.plus,{hp=30,atk=30,rcv=30})
  -- Ties use the canonical material order, and refusal never consumes a different item.
  e.plus=nil; p.items={fire_essence=2,frost_essence=2}; p.gold=50
  T.ok(G.addPlus(db,uid,"atk")); T.eq(p.items.fire_essence,1); T.eq(p.items.frost_essence,2)
  before=ns.Util.deepCopy(db); T.eq(select(2,G.addPlus(db,uid,"rcv")),"gold"); T.eq(db,before)
end)

T.test("#52.5 floor-clearing moves tick floods once while keeping bomb fuses frozen",function()
  local db,_,r=fixture("earth_elemental"); r.floor=1
  r.board=B.fromRows({"INLDIN","LDINLD","NLDINL","DINLDI","NNHNFL"})
  B.flood(r.board,{1},2)
  B.placeBombs(r.board,ns.RNG.new(52),1,2,50,"volatile_bombs","test")
  -- Keep the bomb away from the forced Nature match on the last row.
  local bomb; for i in pairs(r.board.meta) do bomb=i end
  if bomb>=25 then B.swap(r.board,bomb,2); bomb=2 end
  for i,e in ipairs(r.enemies) do e.hp=i==1 and 1 or 0; if i>1 then e.dead=true end end
  local events=G.submitMove(db,{28,27})
  T.eq(r.floor,2); T.eq(r.board.fx[1].turns,1)
  local count=0; for _,m in pairs(r.board.meta) do count=count+1; T.eq(m.fuse,2) end; T.eq(count,1)
  local tick=has(events,"statusTick","what","flood"); T.ok(tick); T.eq(tick.flooded[1].turns,1)
  T.eq(has(events,"statusTick","what","fuse"),nil)
end)

T.test("#52.4 fully covered rows and columns refuse an active without spending it",function()
  for _,case in ipairs({{"ember_miner","row",-1},{"rime_elemental","col",1}}) do
    local db,_,r=fixture(case[1]); r.team[1].cd=0
    local cells=B.lineCells(r.board,case[2],case[3]); B.flood(r.board,cells,2)
    local before=ns.Util.deepCopy(db)
    local ok,why=G.useActive(db,1)
    T.eq(ok,false); T.eq(why,"lineCovered"); T.eq(db,before)
    r.board.fx[cells[1]]=nil
    T.ok(G.useActive(db,1)); T.eq(r.team[1].cd,r.team[1].cdMax)
  end
end)

T.test("#52.2 continued ranked victories get no HP points or HP-assisted rank reward",function()
  local db,_,r=fixture("earth_elemental","proving_grounds")
  r.turn=12; r.hp=r.maxHp; r.continues=1; r.stats={bestCombo=8,totalDamage=30000}
  G._finishRun(db,"victory",{})
  local score=db.lastResult.ranked
  -- 480 speed + 640 combos + 300 damage. HP is 0 after continuing: 1420, not 1820.
  T.eq(score.parts.hp,0); T.eq(score.parts.continued,true); T.eq(score.score,1420)
  -- Ranks come from content (the thresholds are measured by the sim): continuing must cost the rank 1820 would earn.
  local PG=ns.Dungeons.proving_grounds
  local without=ns.Ranked.rankFor(PG,1820).id
  T.eq(score.rank,ns.Ranked.rankFor(PG,1420).id)
  T.ok(ns.Ranked.rankIndex(PG,score.rank)>ns.Ranked.rankIndex(PG,without),"continuing costs a rank")
  T.eq(db.profile.ranked.proving_grounds.claimed[without],nil)
  T.ok(ns.Describe.rankedParts(score.parts):find("HP left 0 (continued)",1,true))
  local plain=ns.Ranked.parts({turns=12,bestCombo=8,totalDamage=30000,hp=100,maxHp=100})
  T.eq(plain.hp,400); T.eq(plain.continued,nil)
end)
