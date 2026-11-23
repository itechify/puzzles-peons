// Gizzik's Prize-o-Matic (#55), Recruit > Draw: the machine at rest (first visit with its hint, then plain), the
// crank mid-drag, the pool panel, the refusal without Candles, a 2-star pull frame by frame (whirr, tray, capsule,
// pop, reveal), a teased 3-star (silver shaking, turned gold, the reveal), a duplicate's reveal, and the minimal
// animation setting. Real mouse events; Lua only sets up the profile or the generator's state.
// Compare with the approved drafts in _scratch/prize-drafts/ (tools/art/prize_drafts.py).
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_prize.mjs [outDir=_scratch/shots-prize] [uiScale=1]
//   and: node tools/qa/shots_prize.mjs _scratch/shots-prize-064 0.64
import { launch } from './shots_harness.mjs';
const scale = Number(process.argv[3] || 1);
const h = await launch(process.argv[2] || '_scratch/shots-prize', 'prize' + String(scale).replace('.', ''), { scale });
const R = 'PP_SCREEN.recruit';
const clickText = (s) => h.evaluate(`T.clickText(${JSON.stringify(s)})`);
const M = `${R}.machine`;
// The crank's hub and the knob's radius in screen coordinates (y up).
const crankGeo = async () => {
  const s = await h.lua(`local m = ${M}; local sc = m:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local x, y = m.hub:GetCenter(); return string.format("%f,%f,%f", x * sc, y * sc, 88 * PP_NS.RecruitUI.MACHINE_SCALE * sc)`);
  return s.split(',').map(Number);
};
const knobAt = (g, t) => [g[0] + g[2] * Math.sin(Math.PI * t), g[1] + g[2] * Math.cos(Math.PI * t)];
const press = async (t) => {
  const g = await crankGeo();
  const [x, y] = knobAt(g, 0);
  await h.evaluate(`T.w().mouseMove(${x}, ${y}); T.w().mouseDown(${x}, ${y}); T.w().advance(30); true`);
  for (let k = 1; k <= 8; k++) {
    const [px, py] = knobAt(g, (t * k) / 8);
    await h.evaluate(`T.w().mouseMove(${px}, ${py}); T.w().advance(30); true`);
  }
  return g;
};
const release = async (g, t) => {
  const [x, y] = knobAt(g, t);
  await h.evaluate(`T.w().mouseUp(${x}, ${y}); T.w().advance(30); true`);
};
const give = (n, key) => h.lua(`PP_NS.Economy.grant(PP_NS.db, "gift", "${key}", ${n}, 1795017600); PP_NS.Economy.markSeen(PP_NS.db, 999); PP_NS.UI.RefreshCurrency(); PP_NS.UI.Refresh(); return 1`);
const grab = () => h.lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.machine and c.show then PP_SCREEN.recruit = c end end return PP_SCREEN.recruit ~= nil`);
// The generator set so the next draw gives a creature that passes `test` (Lua, given key and entry).
const seedFor = (test) => h.lua(`local D = PP_NS.Draws; local pool = D.pool(); local p = PP_NS.db.profile
  local forced = p.draws and p.draws.pity >= D.PITY - 1 and D.TOP or nil
  for n = 1, 5000 do
    local seed = (n * 2654435761) % 2147483646 + 1
    local key = D._roll(pool, PP_NS.RNG.new(seed), forced)
    local e = PP_NS.Profile.findByKey(p, key)
    if ${test} then p.draws = p.draws or { pity = 0, count = 0 }; p.draws.rng = seed; return PP_NS.Creatures[key].name end
  end return nil`);

try {
  await h.start('kobold');
  await h.setPaused(true);
  await h.evaluate('T.w().setServerTime(1795017600); true');
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    p.tutorial.drag = true; p.tutorial.helperHint = true
    for _, e in pairs(p.collection) do e.level = 12 end
    PP_SCREEN.recruit = nil
    ns.UI.Refresh(); return 1`);
  await give(40, 'a');
  await clickText('Recruit');
  await h.adv(300);
  h.expect(await grab(), 'the Recruit screen is up');

  // --- At rest: the first visit's hint, then the plain machine (the draft's 01).
  await h.adv(700);
  await h.shot('01-first-visit-hint', 250);
  await h.click(`${R}.hint.dismiss`);
  await h.adv(200);
  await h.unhover();
  await h.shot('02-at-rest', 250);
  await h.hover(`${M}.dialHit`);
  await h.shot('03-dial-tooltip', 200);
  await h.unhover();

  // --- Mid-drag (the draft's 02 crank), then let go short: it springs back.
  let g = await press(0.5);
  await h.shot('04-crank-mid-drag', 100);
  await release(g, 0.5);
  await h.adv(400);
  h.expect(await h.lua(`return ${M}.crankT == 0 and not ${R}.show:IsShown()`), 'an early release springs back and draws nothing');

  // --- The pool panel.
  await h.click(`${R}.poolButton`);
  await h.adv(200);
  await h.shot('05-pool-and-rates', 200);
  await h.click(`${R}.pool.close`);
  await h.adv(200);

  // --- A 2-star, dragged all the way down: frame by frame.
  await seedFor('PP_NS.Creatures[key].rarity == 2 and not e');
  g = await press(1);
  await release(g, 1);
  await h.adv(550);
  await h.shot('06-pull-whirr', 30);
  await h.adv(700);
  await h.shot('07-pull-tray', 30);
  await h.adv(450);
  await h.shot('08-capsule-silver', 30);
  await h.adv(450);
  await h.shot('09-pop', 30);
  await h.adv(2500);
  await h.shot('10-reveal-new-2-star', 200);
  await h.click(`${R}.show.again`);
  await h.adv(300);
  await h.shot('11-back-at-machine', 200);

  // --- A teased 3-star (the certain one at the end of the dial, on a count that teases).
  await h.lua(`local d = PP_NS.db.profile.draws; d.pity = 14; while not PP_NS.Draws.teases(d.count + 1, 3) do d.count = d.count + 1 end; PP_NS.UI.Refresh(); return 1`);
  await h.adv(100);
  await h.shot('12-dial-at-gold', 200);
  await seedFor('not e');
  await h.click(`${R}.draw`);
  await h.adv(2300);
  await h.shot('13-tease-silver-shaking', 30);
  await h.adv(700);
  await h.shot('14-tease-turned-gold', 30);
  await h.adv(3000);
  await h.shot('15-reveal-3-star', 200);
  await h.click(`${R}.show.again`);
  await h.adv(300);
  await h.shot('16-after-3-star-quip', 200);

  // --- A duplicate.
  h.expect(!!(await seedFor('e and (e.skill or 0) < PP_NS.Progression.skillCap(key)')), 'a seed for a duplicate exists');
  await h.click(`${R}.draw`);
  await h.adv(200);
  // A click anywhere skips to the last frame.
  await h.click(`${R}.show`);
  await h.adv(100);
  await h.shot('17-reveal-duplicate', 200);
  await h.click(`${R}.show.again`);
  await h.adv(300);

  // --- The minimal animation setting: the card at once.
  await h.lua('PP_NS.db.settings.anim = "minimal"; return 1');
  await h.click(`${R}.draw`);
  await h.adv(16);
  await h.shot('18-minimal-at-once', 100);
  await h.click(`${R}.show.again`);
  await h.lua('PP_NS.db.settings.anim = "full"; return 1');
  await h.adv(300);

  // --- No Candles: the crank refuses and Gizzik says so.
  await h.lua(`PP_NS.Economy.spend(PP_NS.db, PP_NS.Economy.balance(PP_NS.db), "set-up"); PP_NS.UI.RefreshCurrency(); PP_NS.UI.Refresh(); return 1`);
  g = await crankGeo();
  const [kx, ky] = knobAt(g, 0);
  await h.evaluate(`T.w().mouseMove(${kx}, ${ky}); T.w().mouseDown(${kx}, ${ky}); T.w().advance(30); T.w().mouseUp(${kx}, ${ky}); T.w().advance(30); true`);
  await h.adv(200);
  await h.shot('19-broke-quip', 200);
  await h.hover(`${R}.draw`);
  await h.shot('20-broke-button-reason', 200);
  await h.unhover();
} finally {
  process.exitCode = await h.close();
}
