// Issue #91: Zul'Farrak and Maraudon. Run after tools/emulator/build.mjs. The emulator shows portrait fallbacks.
import { launch } from './shots_harness.mjs';

const h = await launch(process.argv[2] || '_scratch/shots-91', 'zf91');
const H = 'PP_SCREEN.home';
const S = 'PP_NS.Screens.battle._state()';
const idle = () => h.advUntil(`return not ${S}.busy`, 18000, 100);
const portraits = () => h.lua(`for _, slot in ipairs(${S}.slots) do
  if slot:IsShown() then slot.model:_showPortrait() end end return 1`);
const board = (row) => `r.board = ns.Board.fromRows({"${row}", "DHLNFI", "LFHDIN", "INDHLF", "NDIFHL"})`;
const shot = async (key) => { await portraits(); await h.shot(key, 0); };
const battle = async (dungeon, floor, stage, setup = '', heroic = false) => {
  await h.lua(`local ns = PP_NS; ns.db.run = nil; ns.db.lastResult = nil; ns.UI.Show("home")
    local r = assert(ns.Game.startRun(ns.db, "${dungeon}", 91, { heroic = ${heroic}, stage = ${stage ? `"${stage}"` : 'nil'} }))
    r.floor = ${floor}; ns.Run.spawnFloor(r, ns.RNG.new(91), {}, r.firstClear)
    for _, e in ipairs(r.enemies) do e.cd = 10 end
    ${setup}; ns.UI.Show("battle"); return 1`);
  await h.adv(1600);
  await idle();
  await h.unhover();
};
// A move that matches nothing, shot partway through its presentation (`at` ms after the drop), then played out.
const moveShot = async (file, at, until) => {
  await h.lua(`local ns, r = PP_NS, PP_NS.db.run; ${board('FINLDH')}; r.status.noSkyfall = { turns = 1 }
    ns.Screens.battle._sync(false); return 1`);
  await h.drag([1, 2]);
  if (until) await h.advUntil(until, 8400, 60);
  else await h.adv(at);
  await shot(file);
  await idle();
};
const finishWithActive = async (file, wait = 6500) => {
  await h.lua(`local ns = PP_NS; local ok, events = ns.Game.useActive(ns.db, 1)
    assert(ok); ns.Screens.battle._present(events); return 1`);
  await h.adv(wait);
  if (file) await shot(file);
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
    for _, k in ipairs({ "zul_farrak", "maraudon" }) do
      p.dungeons[k].clears = 0; p.medals[k] = { cleared = true }
    end
    ns.UI.Refresh(); return 1`);
  for (const key of ['zul_farrak', 'maraudon']) {
    await h.goHome();
    const cell = await h.seekCell(key);
    if (!h.expect(cell > 0, key + ' Home card is visible')) continue;
    await h.shot(key + '-card');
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

  // Zul'Farrak: every floor of the main stage as it opens.
  const zf = [[1, 'zf-antusul'], [2, 'zf-theka'], [3, 'zf-zumrah'], [4, 'zf-velratha'], [6, 'zf-bly-turns'], [7, 'zf-ukorz']];
  for (const [floor, name] of zf) {
    await battle('zul_farrak', floor, null, 'r.enemies[1].cd = r.enemies[1].cdMax');
    await shot(name);
  }
  // The stairs: the first wave, Bly's crew striking, the second wave coming down into a fallen troll's place.
  await battle('zul_farrak', 5, null, board('FINLDH'));
  await shot('zf-stairs-wave1');
  await moveShot('zf-stairs-crew-strike', 1500);
  await h.lua(`local ns, r = PP_NS, PP_NS.db.run
    r.enemies[1].hp, r.enemies[1].dead, r.enemies[1].intent = 0, true, nil
    for _, e in ipairs(r.enemies) do e.joined = r.turn - 2 end
    ns.Screens.battle._sync(false); return 1`);
  await moveShot('zf-stairs-wave2', 0, `return ${S}.slots[3]:IsShown() and ${S}.slots[3].modelKey == "sandfury_shadowhunter"`);
  await h.lua(`local ns, r = PP_NS, PP_NS.db.run
    for _, e in ipairs(r.enemies) do e.hp, e.dead, e.intent = 0, true, nil end
    r.enemies[2].dead, r.enemies[2].hp, r.enemies[2].def, r.enemies[2].status = false, 1, 0, {}
    r.enemies[2].intent = { key = "slash", action = "attack", text = "Slash" }
    r.target = 2
    r.team[1].active, r.team[1].cd, r.team[1].atk = "coin_operated", 0, 100000
    ns.Screens.battle._sync(false); return 1`);
  await finishWithActive(null, 0);
  await h.advUntil(`for _, s in ipairs(${S}.slots) do if s:IsShown() and s.modelKey == "nekrum_gutchewer" then return true end end return false`, 8400, 60);
  await h.adv(200);
  await shot('zf-stairs-last-wave');
  await idle();
  // The last troll falls: the stairs are held and Bly turns on you as the next floor opens.
  await h.lua(`local ns, r = PP_NS, PP_NS.db.run
    for _, e in ipairs(r.enemies) do e.hp, e.dead, e.intent = 0, true, nil end
    r.enemies[1].dead, r.enemies[1].hp, r.enemies[1].def, r.enemies[1].status = false, 1, 0, {}
    r.enemies[1].intent = { key = "slash", action = "attack", text = "Slash" }
    r.target = 1; r.team[1].cd = 0
    ns.Screens.battle._sync(false); return 1`);
  await finishWithActive(null, 0);
  await h.advUntil(`for _, s in ipairs(${S}.slots) do if s:IsShown() and s.modelKey == "sergeant_bly" then return true end end return false`, 12000, 40);
  await h.adv(250);
  await shot('zf-bly-turns-banner');
  await idle();
  // The Mallet: Velratha falls and Gahz'rilla rises.
  await battle('zul_farrak', 4, null, `${board('FINLDH')}; r.enemies[1].hp, r.enemies[1].def = 1, 0
    r.team[1].active, r.team[1].cd, r.team[1].atk = "coin_operated", 0, 100000`);
  await h.lua(`local ns = PP_NS; local ok, events = ns.Game.useActive(ns.db, 1)
    assert(ok); ns.Screens.battle._present(events); return 1`);
  await h.advUntil(`return ${S}.slots[2]:IsShown() and ${S}.slots[2].modelKey == "gahz_rilla"`, 8000, 60);
  await h.adv(200);
  await shot('zf-mallet-rings');
  await idle();
  // Zum'rah raises the dead.
  await battle('zul_farrak', 3, null, `${board('FINLDH')}; r.enemies[1].hp = math.floor(r.enemies[1].maxHp * 0.69)`);
  await moveShot('zf-zumrah-zombie', 0, `return ${S}.slots[2]:IsShown() and ${S}.slots[2].modelKey == "zul_farrak_zombie"`);

  // Maraudon: every floor, the water seeping in, Celebras redeemed, and his heal on the next floor.
  const mara = [[1, 'mara-noxxion'], [2, 'mara-razorlash'], [3, 'mara-vyletongue'], [5, 'mara-landslide'],
    [6, 'mara-gizlock-rotgrip'], [7, 'mara-theradras']];
  for (const [floor, name] of mara) {
    await battle('maraudon', floor, null, 'r.enemies[1].cd = r.enemies[1].cdMax');
    await shot(name);
  }
  await battle('maraudon', 1, null, board('FINLDH'));
  await moveShot('mara-water-seeps', 0, `return not ${S}.busy`);
  await battle('maraudon', 4, null, `r.board = ns.Board.fromRows({"PINLDH", "DHLPFI", "LFHDIN", "INDHLP", "NDIFHL"})
    r.enemies[1].hp, r.enemies[1].def = 1, 0
    r.team[1].active, r.team[1].cd, r.team[1].atk = "coin_operated", 0, 100000`);
  await shot('mara-celebras-cursed');
  await h.lua(`local ns = PP_NS; local ok, events = ns.Game.useActive(ns.db, 1)
    assert(ok); ns.Screens.battle._present(events); return 1`);
  await h.advUntil(`return ${S}.slots[1].modelKey == "ally:celebras"`, 8000, 40);
  await h.adv(450);
  await shot('mara-celebras-redeemed');
  await idle();
  await h.lua(`local r = PP_NS.db.run; r.hp = math.floor(r.maxHp * 0.6); PP_NS.Screens.battle._sync(false); return 1`);
  await moveShot('mara-celebras-heals', 0, `return not ${S}.busy`);
  // Heroic Foul Waters and Scorching Sands as they open.
  await battle('maraudon', 7, null, 'r.enemies[1].cd = r.enemies[1].cdMax', true);
  await shot('mara-heroic-theradras');
  await battle('zul_farrak', 4, null, '', true);
  await shot('zf-heroic-pool');

  for (const [key, floor] of [['zul_farrak', 7], ['maraudon', 7]]) {
    await battle(key, floor, null, `${board('FINLDH')}; for _, e in ipairs(r.enemies) do e.hp, e.def = 1, 0 end
      for i = 2, #r.enemies do r.enemies[i].dead, r.enemies[i].hp = true, 0 end
      r.team[1].active, r.team[1].cd, r.team[1].atk = "coin_operated", 0, 100000`);
    await finishWithActive(null);
    h.expect(await h.lua('return PP_NS.UI.current') === 'results', key + ' results are shown');
    await h.shot(key + '-first-clear');
  }

  const roster = ['sandfury_witch_doctor', 'gahz_rilla', 'gahz_rilla_ascended', 'celebrian_dryad', 'celebras',
    'princess_theradras', 'princess_theradras_ascended'];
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
