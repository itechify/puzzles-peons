// #52 core: committed material reveal, clearing flood, preserved own colour and continued ranked score.
// Usage: node tools/emulator/build.mjs && node tools/qa/shots_integration_core.mjs [outDir]
// Rendering in the emulator only. Presentation-pass hooks are deliberately not patched by this script.
import { launch } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-integration-core', 'integration-core');
const S = 'PP_NS.Screens.battle._state()';
try {
  await h.start('murloc');
  await h.setPaused(true);
  await h.evaluate('T.w().setServerTime(1795017600); true');
  await h.lua(`local ns=PP_NS; local p=ns.db.profile
    p.tutorial.drag=true; p.tutorial.helperHint=true
    for _,d in ipairs(ns.DungeonOrder) do p.dungeons[d]={unlocked=true,clears=1} end
    for _,row in ipairs(ns.Draws.pool().list) do
      local e=ns.Profile.findByKey(p,row.key)
      local uid=e and e.uid or ns.Profile.addCreature(p,row.key,0)
      p.collection[uid].skill=ns.Progression.skillCap(row.key)
    end
    ns.Economy.grant(ns.db,"gift","core52shots",20,1795017600)
    p.draws={rng=52,pity=0,count=0}; ns.UI.Show("recruit"); return true`);
  h.expect(await h.lua(`for _,c in ipairs({PP_NS.UI.frame.content:GetChildren()}) do
    if c:IsShown() and c.show and c.machine then PP_SCREEN.recruit=c end end
    return PP_SCREEN.recruit~=nil`), 'Recruit screen available');
  await h.click('PP_SCREEN.recruit.draw'); await h.adv(5500);
  await h.shot('01-full-skill-material');
  await h.click('PP_SCREEN.recruit.reveal.done');

  await h.openDungeon('elwynn');
  await h.lua(`local ns=PP_NS; local p=ns.db.profile
    PP_HOST=ns.Profile.addCreature(p,"rime_elemental",0); p.collection[PP_HOST].level=20
    local other=ns.Profile.addCreature(p,"earth_elemental",0); p.collection[other].level=20
    p.teams[p.activeTeam]={PP_HOST,other}; assert(ns.Game.startRun(ns.db,"elwynn",52))
    ns.UI.Show("battle"); return true`);
  await h.adv(1600);
  await h.lua(`local ns=PP_NS; local r=ns.db.run
    r.board=ns.Board.fromRows({"INLDIN","LDINLD","NLDINL","DINLDI","NNHNFL"})
    ns.Board.flood(r.board,{1},1)
    for i,e in ipairs(r.enemies) do e.hp=i==1 and 1 or 0; if i>1 then e.dead=true end end
    ns.Screens.battle._sync(false); return true`);
  await h.shot('02-clearing-water-before');
  await h.drag([28,27]); await h.adv(16000);
  h.expect(await h.lua('return PP_NS.db.run.floor==2 and PP_NS.db.run.board.fx==nil'), 'clearing move expired water');
  await h.shot('03-clearing-water-after');

  await h.lua(`local ns=PP_NS; local r=ns.db.run
    ns.Skills.applyEffects(r,{{kind="attributeChange",attr="fire",turns=2}},ns.RNG.new(52),r.team[1])
    r.hp=0; r.downed=true; ns.UI.Show("battle"); return true`);
  await h.adv(1200);
  await h.click(`${S}.continue.panel.accept`); await h.adv(4000);
  h.expect(await h.lua('return PP_NS.db.run.team[1].attributeChange.source=="active"'), 'continue kept own colour');
  await h.hover(`${S}.cards[1]`);
  await h.shot('04-continued-own-colour',250,260); await h.unhover();

  await h.openDungeon('proving_grounds');
  await h.lua(`local ns=PP_NS; ns.Game.abandonRun(ns.db)
    assert(ns.Game.startRun(ns.db,"proving_grounds",52))
    local r=ns.db.run; r.turn=12; r.hp=r.maxHp; r.continues=1
    r.stats={bestCombo=8,totalDamage=30000}
    ns.Game._finishRun(ns.db,"victory",{}); ns.UI.Show("results"); return true`);
  await h.adv(12000);
  h.expect(await h.lua('return PP_NS.db.lastResult.ranked.parts.hp==0'), 'continued ranked HP scores zero');
  await h.shot('05-continued-ranked-zero-hp');
} finally { if (await h.close()) process.exitCode=1; }
