local T, ns = ...
local B, C, S = ns.Board, ns.Combat, ns.Skills
local function summary(rows) return C.summarize(B.findCombos(B.fromRows(rows))) end
local empty = C.summarize({})
local function condition(e, yes, no)
  local m, fired = S.condValue(e, yes); T.eq(m, 2.5); T.eq(fired, true)
  m, fired = S.condValue(e, no or empty); T.eq(m, 1.5); T.eq(fired, false)
end
T.test("rows count touching full rows; connected counts one combo, not total orbs", function()
  local s = summary({"FFFFFF", "FFFFFF", "INLDIN", "LDINLD", "NLDINL"})
  condition({kind="rows",attr="fire",n=2,atk=2.5,base=1.5},s)
  condition({kind="connected",attr="fire",n=12,atk=2.5,base=1.5},s,
    C.summarize({{type="fire",count=6},{type="fire",count=6}}))
  T.eq(S.condValue({kind="rows",attr="frost",n=1,atk=2.5},s),1)
end)
T.test("cross and L leaders read real board shapes and fail for other shapes", function()
  local cross = summary({"IFILDI", "FFFNLD", "IFILDI", "LDINLD", "NLDINL"})
  local corner = summary({"FFFLDI", "FINNLD", "FILNLD", "LDINLD", "NLDINL"})
  condition({kind="shape",attr="fire",shape="cross",atk=2.5,base=1.5},cross,corner)
  condition({kind="shape",attr="fire",shape="L",atk=2.5,base=1.5},corner,cross)
end)
local function run(leader)
  return {hp=75,maxHp=100,rcv=10,turn=3,status={},team={{leader=leader,attr="fire",atk=10}},
    enemies={{hp=1000,maxHp=1000,attr="nature",def=999,status={},cd=99}}}
end
T.test("HP thresholds are strict, use start-of-attack HP, expose fired breakdown and filters",function()
  for _, k in ipairs({"hpAbove","hpBelow"}) do
    local e={kind=k,pct=0.5,atk=2.5,base=1.5}
    condition(e,{hpFraction=k=="hpAbove" and 0.51 or 0.49},{hpFraction=0.5})
    ns.Leaders.test_hp={effects={e}}
    local r=run("test_hp"); r.hp=k=="hpAbove" and 75 or 25
    local s=C.summarize({{type="fire",count=3}})
    local p=C.planAttacks(r,s);T.eq(p[1].breakdown.leader,2.5);T.eq(p[1].breakdown.fired,true)
    T.eq(s.hpFraction,nil,"pure plan leaves summary untouched")
    e.forAttr="frost";T.eq(C.planAttacks(r,s)[1].breakdown.leader,1)
  end
end)
T.test("HP reduction uses incoming attack HP and multiplicatively stacks with helper",function()
  local defs={effects={{kind="hpAbove",pct=.5,reduce=.3,base=.1},{kind="damageReduction",pct=.2}}}
  T.near(S.damageReduction(defs,{hpFraction=.6}),.44)
  T.near(S.damageReduction(defs,{hpFraction=.5}),.28)
  defs.effects[1].kind="hpBelow"; T.near(S.damageReduction(defs,{hpFraction=.4}),.44)
end)
T.test("follow-ups follow normal hits and respect void, damage absorb, resolve, attribute absorb and phase",function()
  ns.Leaders.test_follow={effects={{kind="followUp",n=2,amount=150}}}
  local s=C.summarize({{type="fire",count=3},{type="heal",count=3}})
  for _, status in ipairs({{}, {damageVoid={threshold=150}}, {damageAbsorb={threshold=150}}, {resolve={threshold=.5}}}) do
    local r=run("test_follow"); local e=r.enemies[1];e.status=status;e.hp=100;e.maxHp=200
    local ev={};C.applyAttacks(r,s,ns.RNG.new(1),ev)
    T.eq(ev[1].targets[1].amount,1)
    T.eq(ev[2].followUp,true);T.eq(ev[2].leaderFired,true)
    T.eq(ev[2].targets[1].voided,status.damageVoid and true or nil)
    T.eq(ev[2].targets[1].damageAbsorbed,status.damageAbsorb and true or nil)
  end
  ns.Leaders.test_follow.effects[1].amount=300
  local r=run("test_follow");r.enemies[1].hp=200;r.enemies[1].maxHp=200;r.enemies[1].status.resolve={threshold=.5}
  local ev={};C.applyAttacks(r,s,ns.RNG.new(1),ev);T.eq(ev[2].targets[1].resolved,true);T.eq(r.enemies[1].hp,1)
  r=run("test_follow");r.enemies[1].status.phased={turns=1};ev={};C.applyAttacks(r,s,ns.RNG.new(1),ev);T.eq(#ev,0)
  T.eq(#C.planAttacks(run("test_follow"),C.summarize({{type="heal",count=3}})),0)
  ns.Leaders.test_follow.effects[1].attr="fire"
  r=run("test_follow");r.enemies[1].status.absorb={attr="fire"};ev={};C.applyAttacks(r,s,ns.RNG.new(1),ev)
  T.eq(ev[2].targets[1].absorbed,true)
end)
T.test("auto heal requires a match, caps HP, stacks helper, ignores Veil and RCV down",function()
  ns.Leaders.test_auto={effects={{kind="autoHeal",amount=20}}}
  local r=run("test_auto");r.team[2]={leader="test_auto",helper=true};r.status={veil={mult=.5},rcvDown={reduce=.5}}
  local ev={}; C.applyHeal(r,empty,ev);T.eq(#ev,0)
  local s=C.summarize({{type="fire",count=3}});T.eq(C.planHeal(r,s),40)
  C.applyHeal(r,s,ev);T.eq(r.hp,100);T.eq(ev[1].amount,25)
end)
T.test("new leaders have generated descriptions and contract sources",function()
  for _, key in ipairs({"murloc_warrior","red_whelp","gnoll_shaman","defias_conjurer","footman","shadowfang_ragetooth","prowler","murloc_minor_oracle"}) do
    T.ok(ns.Progression.contractable(key));T.ok(#ns.Describe.leader(ns.Creatures[key].leader)>20)
  end
end)
T.test("normal attack triggers resolve, then fixed follow-up finishes it",function()
  ns.Leaders.test_finish={effects={{kind="followUp",n=1,amount=150}}}
  local r=run("test_finish");r.team[1].atk=1000;r.enemies[1].hp=100;r.enemies[1].maxHp=100;r.enemies[1].def=0
  r.enemies[1].status.resolve={threshold=.5}
  local ev={};C.applyAttacks(r,C.summarize({{type="fire",count=3}}),ns.RNG.new(1),ev)
  T.eq(ev[1].targets[1].resolved,true);T.eq(ev[1].targets[1].hp,1)
  T.eq(ev[2].followUp,true);T.eq(ev[2].targets[1].amount,1);T.eq(ev[3].type,"enemyDefeated")
end)
T.test("helper adds its own fixed hit even without a normal attack",function()
  ns.Leaders.test_helper={effects={{kind="followUp",n=1,amount=25}}}
  local r=run("test_helper");r.team[2]={leader="test_helper",helper=true,attr="frost",atk=1}
  local ev={};C.applyAttacks(r,C.summarize({{type="heal",count=3}}),ns.RNG.new(1),ev)
  T.eq(#ev,2);T.eq(ev[1].slot,1);T.eq(ev[2].slot,2);T.eq(ev[2].targets[1].amount,25)
end)
T.test("auto-heal plus Heal combos preserves normal poison-cure rule",function()
  ns.Leaders.test_cure={effects={{kind="autoHeal",amount=20}}}
  local r=run("test_cure");r.hp=1;r.status.poison={dmg=1,turns=2}
  local ev={};C.applyHeal(r,C.summarize({{type="fire",count=3}}),ev)
  T.ok(r.status.poison);T.eq(r.hp,21)
  C.applyHeal(r,C.summarize({{type="heal",count=4}}),ev)
  T.eq(r.status.poison,nil);T.eq(ev[2].cured,true);T.eq(ev[2].amount,32)
end)
