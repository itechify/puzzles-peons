// #92: stage cards, battle scenery and clock states, challengers, finale and trophy forms.
import { launch } from './shots_harness.mjs';

const h = await launch(process.argv[2] || '_scratch/wave10-shots', 'temple92');
const H = 'PP_SCREEN.home';
const S = 'PP_NS.Screens.battle._state()';
const clock = () => h.lua(`return ${S}.zoneText:GetText()`);
const idle = () => h.advUntil(`return not ${S}.busy`, 18000, 80);
const shot = async (name) => {
  await h.unhover();
  await h.lua(`for _, slot in ipairs(${S}.slots or {}) do
    if slot:IsVisible() then slot.model:_showPortrait() end end return 1`);
  await h.shot(name, 0);
};
const battle = async (dungeon, floor, { stage, heroic = false, seed = 92, setup = '' } = {}) => {
  await h.lua(`local ns = PP_NS
    ns.db.run, ns.db.lastResult = nil, nil
    ns.UI.Show("home")
    local r = assert(ns.Game.startRun(ns.db, "${dungeon}", ${seed}, { heroic = ${heroic},
      stage = ${stage ? `"${stage}"` : 'nil'} }))
    r.floor = ${floor}
    ns.Run.spawnFloor(r, ns.RNG.new(${seed}), {}, r.firstClear)
    ${setup}
    ns.UI.Show("battle"); return 1`);
  await h.adv(1400);
  await idle();
};
const bannerShot = async (words, file) => {
  const found = `local b = ${S}.banner
    return b:IsVisible() and b:GetAlpha() > 0.6 and b.text:GetText() == "${words}"`;
  await h.advUntil(found, 15000, 55);
  if (h.expect(await h.lua(found), words + ' appears')) await shot(file);
};
const move = async (a = 'FINLDH', b = 'DHLNFI', match = false, cue) => {
  await h.lua(`local ns, r = PP_NS, PP_NS.db.run
    r.board = ns.Board.fromRows({"${a}", "${b}", "LFHDIN", "INDHLF", "NDIFHL"})
    r.status.noSkyfall = { turns = 1 }
    ns.Screens.battle._sync(false); return 1`);
  await h.drag(match ? [9, 3] : [1, 2]);
  if (cue) await cue();
  await idle();
};

try {
  await h.start('murloc');
  await h.setPaused(true);
  await h.lua(`local ns, p = PP_NS, PP_NS.db.profile
    for _, k in ipairs(ns.DungeonOrder) do
      p.dungeons[k] = { unlocked = true, clears = 1, best = 16 }
      ns.Stages.markCleared(p.dungeons[k], k)
      p.medals[k] = { cleared = true }
    end
    p.teams[1][5] = ns.Profile.addCreature(p, "water_elemental", 0)
    for _, e in pairs(p.collection) do
      local c = ns.Creatures[e.key]
      e.key = c.evolvesTo or e.key
      e.limitBreak = ns.Progression.maxLevel(e.key) < 48 and 10 or nil
      e.level = math.min(48, ns.Progression.levelCap(e))
    end
    for _, k in ipairs({ "drag", "active", "target", "helperHint", "temple_statues", "temple_blood", "depths_moira" }) do
      p.tutorial[k] = true
    end
    ns.UI.Refresh(); return 1`);
  for (const key of ['sunken_temple', 'blackrock_depths']) {
    await h.goHome();
    await h.lua(`local list = ${H}.list
      for i, def in ipairs(list.items) do
        if PP_NS.UI.Data.dungeonKey(def) == "${key}" then list:EnsureVisible(i); break end
      end
      return 1`);
    const cell = await h.seekCell(key);
    if (!h.expect(cell > 0, key + ' Home card is visible')) continue;
    await h.click(`${H}.list.cells[${cell}].stagesChip`);
    await h.unhover();
    await h.shot(key + '-stages');
    await h.click(`${H}.stagePanel.chip`);
    await h.lua(`${H}:SetHeroic("${key}", true); return 1`);
    await h.repaint('home');
    await h.unhover();
    await h.shot(key + '-heroic');
    await h.lua(`${H}:SetHeroic("${key}", false); return 1`);
  }

  await battle('sunken_temple', 1, { stage: 'statue_circle' });
  await shot('temple-entrance');
  await battle('sunken_temple', 1);
  await shot('statues-nature');
  await move('NNFLDI', 'DHNLFI', true);
  h.expect((await clock()).includes('Frost'), 'Frost statue is next');
  await shot('statues-frost');
  await move('IIFLDH', 'DHINFL', true);
  h.expect((await clock()).includes('Holy'), 'Holy statue is next');
  await shot('statues-holy');
  await move('LLFLLI', 'DHLNFI', true, () => bannerShot('The circle opens!', 'statues-circle-opens'));
  await shot('statues-atalalarion');

  for (const [floor, label] of [[2, 'prophet-and-ogom'], [3, 'weaver-and-dreamscythe'],
    [4, 'hazzas-and-morphaz'], [5, 'eranikus']]) {
    await battle('sunken_temple', floor);
    await shot(label);
  }
  await battle('sunken_temple', 6, { heroic: true });
  await move();
  await shot('hakkar-blood-rising');
  await move('HHFLDI', 'DLHNFI', true);
  await shot('hakkar-blood-drained');

  await battle('blackrock_depths', 1);
  await shot('detention-gerstahn');
  await h.lua('for _, e in ipairs(PP_NS.db.run.enemies) do e.hp = 1 end return 1');
  await move('IIFIIL', 'DHINFL', true, () => bannerShot('RING OF LAW', 'ring-gate-opens'));
  for (const [index, key] of ['gorosh', 'grizzle', 'eviscerator', 'okthor'].entries()) {
    await battle('blackrock_depths', 2, { seed: 1000 + index * 32000 });
    h.expect(await h.lua(`return ${S}.slots[1].modelKey`) === key, key + ' drawn at the Ring');
    await shot('ring-' + key);
  }
  await battle('blackrock_depths', 3);
  await shot('grim-guzzler');
  await battle('blackrock_depths', 4);
  await shot('lyceum-incendius');
  await battle('blackrock_depths', 5, { heroic: true,
    setup: 'local e = r.enemies[1]; e.hp = math.floor(e.maxHp * 0.64)' });
  await shot('moira-waiting');
  await move(); await move(); await move();
  await shot('moira-joins');

  await h.lua('PP_NS.db.profile.dungeons.blackrock_depths.clears = 0; return 1');
  await battle('blackrock_depths', 5, { setup: 'r.enemies[1].hp = 1' });
  await move('IIILFD', 'DHNLFI', false, () => bannerShot('Moira stands down', 'moira-stands-down'));
  await h.advUntil('return PP_NS.UI.current == "results"', 8000, 80);
  await h.adv(6500);
  h.expect(await h.lua('return PP_NS.UI.current') === 'results', 'finale results are shown');
  await h.shot('finale-results');

  const forms = ['shade_eranikus', 'lord_incendius', 'emperor_thaurissan'].map((key) => key + '_ascended');
  await h.lua(`local ns, p = PP_NS, PP_NS.db.profile
    ns.db.lastResult = nil
    for _, k in ipairs({${forms.map((key) => `"${key}"`).join(', ')}}) do ns.Profile.addCreature(p, k, 0) end
    ns.UI.Show("book")
    for _, c in ipairs({ ns.UI.frame.content:GetChildren() }) do
      if c:IsShown() and c.Select and c.ShowSelected then PP_SCREEN.book = c end
    end
    return 1`);
  for (const key of forms) {
    await h.lua(`local book = PP_SCREEN.book
      book:Select("${key}"); book:ShowSelected()
      if book.detail and book.detail.portrait.model then book.detail.portrait.model:_showPortrait() end
      return 1`);
    await h.unhover();
    await h.shot('book-' + key);
  }
} catch (error) {
  console.log(error.stack);
  h.failed++;
} finally {
  process.exitCode = (await h.close()) ? 1 : 0;
}
