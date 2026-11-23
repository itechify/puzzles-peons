import { launch } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-leaders', 'leaders-' + Date.now());
const keys = ['murloc_warrior','red_whelp','gnoll_shaman','defias_conjurer','footman','shadowfang_ragetooth','prowler','murloc_minor_oracle'];
try {
  await h.start('peon');
  for (const key of keys) {
    await h.lua(`local ns=PP_NS; local p=ns.db.profile; ns.db.run=nil
      p.tutorial.drag=true; p.tutorial.helperHint=true; p.tutorial.active=true
      local uid=ns.Profile.addCreature(p,"${key}",0); p.collection[#p.collection].level=12
      p.teams[p.activeTeam]={uid}; ns.UI.Show("team"); return 1`);
    await h.click('PP_SCREEN.team.slots[1]');
    await h.repaint('team'); await h.shot(key + '-team');
  }
  await h.lua(`local ns=PP_NS; local p=ns.db.profile
    p.teams[p.activeTeam]={ns.Profile.addCreature(p,"prowler",0)}
    p.collection[#p.collection].level=12; ns.UI.Show("home"); return 1`);
  await h.goHome(); await h.click('PP_SCREEN.home.list.cells[1].start');
  await h.sleep(1200); await h.setPaused(true); await h.adv(1000);
  await h.lua(`local ns=PP_NS; local r=ns.db.run; local e=r.enemies[1]; r.enemies={e}
    e.hp=50000; e.maxHp=60000; e.cd=99; e.endure=nil
    r.board=ns.Board.fromRows({"FFFINL","IIILND","NNNDIL","LDINLD","NLDINL"})
    local original=ns.Game.submitMove
    ns.Game.submitMove=function(db,path)
      local events,why=original(db,path)
      for _,ev in ipairs(events) do if ev.followUp then PP_FOLLOW_HP=ev.targets[1].hp end end
      return events,why
    end
    ns.Screens.battle._sync(false); return 1`);
  await h.drag([25,26,25]);
  await h.advUntil('return PP_FOLLOW_HP and PP_NS.Screens.battle._state().vm.enemies[1].hp == PP_FOLLOW_HP',15000,20);
  h.expect(await h.lua('return PP_FOLLOW_HP ~= nil'), 'follow-up committed');
  h.expect(await h.lua('local s=PP_NS.Screens.battle._state(); return s.plan.hitSum["1d"].amount == 50000 - PP_NS.db.run.enemies[1].hp'), 'presented hit total equals committed damage');
  await h.adv(200);
  await h.shot('follow-up-fired',0);
  await h.adv(5000);
  process.exit(await h.close() ? 1 : 0);
} catch(e) { h.kill(); throw e; }
