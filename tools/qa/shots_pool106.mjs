// Wave 11 (#106): Recruit > "Pool and rates" with draws that prefer creatures the player does not own. A new player (the
// whole pool at its plain rates), then some creatures owned (owned rows read 0% and the rest share their rarity), then a
// rarity all owned (back to plain rates). Lua only sets up the profile.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_pool106.mjs [outDir=_scratch/shots/pool106] [uiScale=1]
import { launch } from './shots_harness.mjs';
const scale = Number(process.argv[3] || 1);
const h = await launch(process.argv[2] || '_scratch/shots/pool106', 'pool106' + String(scale).replace('.', ''), { scale });
const R = 'PP_SCREEN.recruit';
const clickText = (s) => h.evaluate(`T.clickText(${JSON.stringify(s)})`);
const grab = () => h.lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.machine and c.show then PP_SCREEN.recruit = c end end return PP_SCREEN.recruit ~= nil`);
const openPool = async () => {
  if (!(await h.lua(`return ${R}.pool:IsShown()`))) { await h.click(`${R}.poolButton`); await h.adv(200); }
};
const fits = async (what) => {
  const ok = await h.lua(`local n = ${R}.pool.note; return (n:GetStringHeight() or 0) <= (n:GetHeight() or 0) + 0.5`);
  h.expect(ok === true, `${what}: the note fits its two lines`);
  console.log(`  ${what}: ` + await h.lua(`local p = ${R}.pool; local out = { p.poolLine:GetText() or "" }
    for i, it in ipairs(p.list.items) do if i <= 6 then out[#out + 1] = it.name .. " " .. it.rate end end return table.concat(out, " | ")`));
};
const refresh = async () => { await h.lua('PP_NS.UI.Refresh(); return 1'); await h.adv(100); await openPool(); };
try {
  await h.start('kobold');
  await h.setPaused(true);
  await h.lua(`local p = PP_NS.db.profile; p.tutorial.drag = true; p.tutorial.helperHint = true; p.tutorial.hint_crank = true
    PP_SCREEN.recruit = nil; PP_NS.UI.Refresh(); return 1`);
  await clickText('Recruit');
  await h.adv(300);
  h.expect(await grab(), 'the Recruit screen is up');
  await openPool();
  await fits('new player');
  await h.shot('01-new-player', 200);
  // Four 3-stars and two 2-stars owned: they read 0%, the rest of each rarity share it.
  await h.lua(`local p = PP_NS.db.profile
    for _, k in ipairs({ "amnennar", "archaedas", "celebras", "edwin_vancleef", "black_whelp", "defias_bandit" }) do PP_NS.Profile.addCreature(p, k, "shot") end
    return 1`);
  await refresh();
  await fits('some owned');
  await h.shot('02-some-owned', 200);
  // Every 3-star owned: the 3-stars share 10% evenly again.
  await h.lua(`local p = PP_NS.db.profile
    for _, k in ipairs(PP_NS.Draws.pool(p).byRarity[3]) do if not PP_NS.Profile.lineEntry(p, k) then PP_NS.Profile.addCreature(p, k, "shot") end end
    return 1`);
  await refresh();
  await fits('3-stars all owned');
  await h.shot('03-three-stars-all-owned', 200);
} finally {
  process.exitCode = await h.close();
}
