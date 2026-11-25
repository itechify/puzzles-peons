// Issue #86. Run after tools/emulator/build.mjs. The emulator shows portrait fallbacks.
import { launch } from './shots_harness.mjs';

const h = await launch(process.argv[2] || '_scratch/shots-86', 'downs86');
const H = 'PP_SCREEN.home';
const S = 'PP_NS.Screens.battle._state()';
const idle = () => h.advUntil(`return not ${S}.busy`, 18000, 100);
const portraits = () => h.lua(`for _, slot in ipairs(${S}.slots) do
  if slot:IsShown() then slot.model:_showPortrait() end end return 1`);
const board = (row) => `r.board = ns.Board.fromRows({"${row}", "DHLNFI", "LFHDIN", "INDHLF", "NDIFHL"})`;
const shot = async (key) => { await portraits(); await h.shot(key, 0); };
const battle = async (dungeon, floor, stage, setup = '', heroic = false) => {
  await h.lua(`local ns = PP_NS; ns.db.run = nil; ns.db.lastResult = nil; ns.UI.Show("home")
    local r = assert(ns.Game.startRun(ns.db, "${dungeon}", 86, { heroic = ${heroic}, stage = ${stage ? `"${stage}"` : 'nil'} }))
    r.floor = ${floor}; ns.Run.spawnFloor(r, ns.RNG.new(86), {}, r.firstClear)
    for _, e in ipairs(r.enemies) do e.cd = 10 end
    ${setup}; ns.UI.Show("battle"); return 1`);
  await h.adv(1600);
  await idle();
  await h.unhover();
};
const moveWithArrival = async (path, model, file) => {
  await h.drag(path);
  await h.advUntil(`for _, s in ipairs(${S}.slots) do
    if s:IsShown() and s.modelKey == "${model}" then return true end end return false`, 8400, 60);
  h.expect(await h.lua(`for _, s in ipairs(${S}.slots) do if s:IsShown() and s.modelKey == "${model}" then return true end end return false`),
    model + ' joins the visible stage');
  await h.adv(170);
  await shot(file);
  await idle();
};

try {
  await h.start('murloc');
  await h.setPaused(true);
  await h.lua(`local ns, p = PP_NS, PP_NS.db.profile
    for _, k in ipairs(ns.DungeonOrder) do
      p.dungeons[k] = { unlocked = true, clears = 1, best = 16 }
      ns.Stages.markCleared(p.dungeons[k], k)
    end
    for _, e in pairs(p.collection) do e.level = ns.Progression.maxLevel(e.key) end
    for _, k in ipairs({ "drag", "active", "target", "helperHint", "locks", "poison", "blight" }) do p.tutorial[k] = true end
    for _, k in ipairs({ "razorfen_downs", "uldaman" }) do
      p.dungeons[k].clears = 0; p.medals[k] = { cleared = true }
    end
    ns.UI.Refresh(); return 1`);
  for (const key of ['razorfen_downs', 'uldaman']) {
    await h.goHome();
    const cell = await h.seekCell(key);
    if (!h.expect(cell > 0, key + ' Home card is visible')) continue;
    await h.click(`${H}.list.cells[${cell}].stagesChip`);
    await h.unhover();
    await h.shot(key + '-stages');
    await h.click(`${H}.stagePanel.chip`);
    await h.lua(`${H}:SetHeroic("${key}", true); return 1`);
    await h.adv(150);
    await h.repaint('home');
    await h.unhover();
    await h.shot(key + '-heroic');
    await h.lua(`${H}:SetHeroic("${key}", false); return 1`);
  }

  await battle('razorfen_downs', 3, 'the_gong', board('LLFLLI'));
  await shot('downs-gong-sentry');
  await moveWithArrival([9, 3], 'tuten_kash', 'downs-gong-rings');
  await battle('razorfen_downs', 2, null, `${board('FINLDH')}; r.enemies[1].hp = 600;
    r.team[1].active, r.team[1].cd, r.team[1].atk = "coin_operated", 0, 140`);
  await h.lua(`local ns = PP_NS; local ok, events = ns.Game.useActive(ns.db, 1)
    assert(ok); ns.Screens.battle._present(events); return 1`);
  await h.advUntil(`return ${S}.slots[2]:IsShown()`, 6000, 80);
  await h.adv(170);
  await shot('downs-gong-late');

  const bosses = [
    ['razorfen_downs', 3, 'mordresh'], ['razorfen_downs', 4, 'glutton'], ['razorfen_downs', 5, 'amnennar'],
    ['uldaman', 1, 'revelosh'], ['uldaman', 2, 'ironaya'], ['uldaman', 3, 'obsidian-sentinel'],
    ['uldaman', 4, 'ancient-stone-keeper'], ['uldaman', 5, 'galgann'], ['uldaman', 6, 'grimlok'],
  ];
  for (const [dungeon, floor, name] of bosses) {
    await battle(dungeon, floor, null, 'r.enemies[1].cd = r.enemies[1].cdMax');
    await shot(name);
  }

  await battle('uldaman', 7, null, board('FINLDH'));
  await shot('uldaman-archaedas-alone');
  for (const [hp, model, file] of [
    [0.69, 'stone_guardian', 'uldaman-first-guardian'],
    [0.34, 'stone_steward', 'uldaman-both-guardians'],
  ]) {
    await h.lua(`local ns, r = PP_NS, PP_NS.db.run
      r.enemies[1].hp = math.floor(r.enemies[1].maxHp * ${hp})
      ${board('FINLDH')}; ns.Screens.battle._sync(false); return 1`);
    await moveWithArrival([1, 2], model, file);
  }
  await battle('uldaman', 7, null, `${board('FINLDH')}; local e = r.enemies[1]
    e.hp = math.floor(e.maxHp * 0.59)`, true);
  await moveWithArrival([1, 2], 'stone_steward', 'uldaman-vault-alarm');

  for (const [key, floor] of [['razorfen_downs', 5], ['uldaman', 7]]) {
    await battle(key, floor, null, `${board('FINLDH')}; r.enemies[1].hp = 1
      r.team[1].active, r.team[1].cd, r.team[1].atk = "coin_operated", 0, 100000`);
    await h.lua(`local ns = PP_NS; local ok, events = ns.Game.useActive(ns.db, 1)
      assert(ok); ns.Screens.battle._present(events); return 1`);
    await h.adv(6500);
    h.expect(await h.lua('return PP_NS.UI.current') === 'results', key + ' results are shown');
    await h.shot(key + '-first-clear');
  }

  const roster = ['withered_quilguard', 'amnennar', 'amnennar_ascended',
    'stonevault_brawler', 'archaedas', 'archaedas_ascended'];
  await h.lua(`local ns, p = PP_NS, PP_NS.db.profile
    ns.db.lastResult = nil
    for _, k in ipairs({${roster.map((k) => `"${k}"`).join(', ')}}) do
      local owned = false
      for _, entry in pairs(p.collection) do if entry.key == k then owned = true; break end end
      if not owned then ns.Profile.addCreature(p, k, 0) end
      ns.Profile.markSeen(p, k)
    end
    ns.UI.Show("book")
    for _, c in ipairs({ ns.UI.frame.content:GetChildren() }) do
      if c:IsShown() and c.Select and c.ShowSelected then PP_SCREEN.book = c end
    end
    return PP_SCREEN.book ~= nil`);
  for (const key of roster) {
    await h.lua(`local book = PP_SCREEN.book; book:Select("${key}"); book:ShowSelected(); return 1`);
    await h.unhover();
    await h.shot('book-' + key);
  }
} catch (error) {
  console.log(error.stack);
  h.failed++;
} finally {
  process.exitCode = (await h.close()) ? 1 : 0;
}
