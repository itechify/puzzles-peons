// The painted stage scenery of every dungeon (#60) in the real battle screen: for each dungeon, the stage at rest on
// floor 1 (enemies on the feet line), hit numbers over it through the real presenter (in the orb colour closest to the
// dungeon's palette, the hardest to read, plus a second colour), and the real walk to floor 2 mid-scroll after a kill.
// The emulator has no 3D models, so every enemy shows the addon's portrait fallback, which stands on the feet line.
// Usage (repo root): python -I tools/art/make_stage.py && node tools/emulator/build.mjs &&
//   node tools/qa/shots_stage.mjs [outDir=_scratch/shots-stage] [uiScale=1] [dungeon ...]
// Emulator rendering only: fonts approximate the client's.
import { launch } from './shots_harness.mjs';

const scale = Number(process.argv[3] || 1);
const tag = String(scale).replace('.', '');
// [dungeon, the hit colour nearest its palette, a second colour]
const ALL = [
  ['elwynn', 'nature', 'holy'], ['westfall', 'holy', 'fire'], ['deadmines', 'fire', 'holy'],
  ['shadowfang', 'shadow', 'frost'], ['blackfathom', 'frost', 'nature'], ['gnomeregan', 'nature', 'shadow'],
  ['proving_grounds', 'holy', 'fire'], ['ragefire', 'fire', 'shadow'], ['stockade', 'shadow', 'frost'],
  ['duskwood', 'shadow', 'holy'], ['wetlands', 'nature', 'fire'],
  ['wailing_caverns', 'nature', 'shadow'], // #76
  ['durotar', 'fire', 'frost'], ['barrens', 'holy', 'shadow'], ['razorfen_kraul', 'shadow', 'nature'], // #77
  ['hillsbrad', 'nature', 'frost'], ['arathi', 'holy', 'shadow'], ['stranglethorn', 'nature', 'fire'], // #88
  ['stonetalon', 'fire', 'frost'], ['ashenvale', 'shadow', 'nature'], ['thousand_needles', 'holy', 'frost'],
];
const pick = process.argv.slice(4);
const DUNGEONS = pick.length ? ALL.filter(([k]) => pick.includes(k)) : ALL;
const h = await launch(process.argv[2] || '_scratch/shots-stage', 'stage' + tag, { scale });
const BS = 'PP_NS.Screens.battle._state()';
const FOUR = ['FFFIII', 'NNNLLL', 'DINLDI', 'NLDINL', 'DINLDI'];
const setRows = (rows) => `local ns = PP_NS; local r = ns.db.run; r.board = ns.Board.fromRows({ "${rows.join('","')}" })
  ns.Screens.battle._sync(false); return 1`;
// Six members in the five colours with plenty of attack, so one 4-combo turn clears a floor of 1-HP enemies.
const TEAM = `local ns = PP_NS; local r = ns.db.run
  local base = r.team[1]
  local attrs = { "fire", "frost", "nature", "shadow", "holy", "fire" }
  for i = 1, 6 do
    local m = ns.Util.deepCopy(base); m.attr = attrs[i]; m.sub = nil; m.atk = 200; m.bound = 0; m.cd = m.cdMax or 5
    m.helper, m.borrowed, m.leader = nil, nil, nil
    r.team[i] = m
  end
  r.hp = r.maxHp
  ns.Screens.battle._sync(false); return 1`;
const portraits = () => h.lua(`for _, slot in ipairs(${BS}.slots) do if slot:IsShown() and slot.model then slot.model:_showPortrait() end end return 1`);
const idle = () => h.advUntil(`return not ${BS}.busy`, 20000, 100);

try {
  await h.start('peon');
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    for _, k in ipairs(ns.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 2, best = 15 } end
    -- #70: the zones (open once the chain is cleared) with their earlier stages cleared, so a run plays the last stage.
    for _, k in ipairs(ns.Zones and ns.Zones.order() or {}) do p.dungeons[k] = { clears = 2 }; ns.Stages.markCleared(p.dungeons[k], k) end
    for _, e in pairs(p.collection) do e.level = 22 end
    for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint", "drag" }) do p.tutorial[k] = true end
    return 1`);
  await h.setPaused(true);
  for (const [key, attr1, attr2] of DUNGEONS) {
    await h.lua(`local ns = PP_NS; ns.db.run = nil; ns.UI.Show("home"); ns.Game.startRun(ns.db, "${key}", 4200); ns.UI.Show("battle"); return 1`);
    await h.adv(1500);
    await idle();
    await h.unhover();
    h.expect(await h.lua(`return PP_NS.db.run.dungeon == "${key}" and PP_NS.db.run.floor == 1`), `${key}: a run on floor 1`);
    const layers = await h.lua(`local S = ${BS}; return (S.layersPainted and 1 or 0) .. ":" .. #S.layers .. ":" .. (S.stageShade:IsShown() and 1 or 0)`);
    h.expect(layers === '1:3:0', `${key}: three painted layers, no shade (${layers})`);
    const tex = await h.lua(`local S = ${BS}; return S.layers[1].tex .. "|" .. S.layers[3].tex`);
    h.expect(tex.includes(`${key}_far|`) && tex.endsWith(`${key}_floor`), `${key}: its own textures (${tex})`);
    // At rest: the enemies on the feet line (the first floor's dungeon hint box hidden, so the scenery shows).
    await h.lua(`${BS}.hint:Hide(); return 1`);
    await portraits();
    await h.adv(100);
    await h.shot(`stage-${key}-rest-${tag}`, 150);
    // Hit numbers: the dungeon's hardest colour on enemy 1, a second colour on the last enemy.
    await h.lua(`local ns = PP_NS; local run = ns.db.run; local n = #run.enemies; local e1, e2 = run.enemies[1], run.enemies[n]
      ns.Screens.battle._present({
        { type = "comboTotal", combos = 4, mult = 1.75 },
        { type = "attack", slot = 1, attr = "${attr1}", raw = 300, targets = { { enemy = 1, amount = 4127, hp = e1.hp } } },
        { type = "attack", slot = 2, attr = "${attr2}", raw = 300, targets = { { enemy = n, amount = 268, hp = e2.hp, mult = "strong" } } },
      }); return 1`);
    // A floor of one enemy takes both hits in one lane, which merges them into one number.
    const lit = `local n = 0 for _, l in pairs(${BS}.hitLanes or {}) do n = n + #l end return n >= math.min(2, #PP_NS.db.run.enemies)`;
    h.expect(await h.advUntil(lit, 5000, 20) < 5000, `${key}: the hit numbers are up`);
    await h.adv(120);
    await portraits();
    await h.shot(`stage-${key}-hits-${tag}`, 0);
    await idle();
    // The walk to floor 2: kill the floor through a real drag, then catch the layers mid-scroll.
    await h.lua(TEAM);
    await h.lua(setRows(FOUR));
    // #88: the Shimmering Flats' pit crew mark a forced start on spawn; the fixed drag below ignores it.
    await h.lua(`for _, e in ipairs(PP_NS.db.run.enemies) do e.hp = 1; e.status = {}; e.cd = 9 end PP_NS.db.run.startCell = nil; PP_NS.Screens.battle._sync(false); return 1`);
    await h.adv(200);
    await h.drag([25, 26]);
    const t = await h.advUntil(`local f = ${BS}.walkLabel; return f ~= nil and f:IsShown() and f:GetAlpha() > 0.95`, 9000, 20);
    h.expect(t < 9000, `${key}: the walk to floor 2 started`);
    await h.shot(`stage-${key}-walk-${tag}`, 60);
    await idle();
    await h.adv(600);
    h.expect(await h.lua('return PP_NS.db.run.floor') === 2, `${key}: on floor 2 after the walk`);
    await portraits();
    await h.adv(100);
    await h.shot(`stage-${key}-floor2-${tag}`, 150);
  }
} finally {
  process.exitCode = (await h.close()) ? 1 : 0;
}
