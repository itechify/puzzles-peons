// Wave 11 (#106): Recruit > "Pool and rates" as the pool grows. A new player (Elwynn's two recruits and the line on what
// is not in the pool yet), a few dungeons open with some creatures owned (owned rows at 0%), a pool with no 3-star (the
// pity line says so; a set-up no real save reaches), and every dungeon open (the line gone). Lua only sets up the profile.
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
  const ok = await h.lua(`local p = ${R}.pool; local w = p:GetWidth() - 16
    for _, fs in ipairs({ p.pity, p.poolLine, p.locked }) do if fs:IsShown() and (fs:GetStringWidth() or 0) > w + 0.5 and not fs.SetMaxLines then return false end end
    local n = ${R}.pool.note; return (n:GetStringHeight() or 0) <= (n:GetHeight() or 0) + 0.5`);
  h.expect(ok === true, `${what}: the panel's lines fit`);
  console.log(`  ${what}: ` + await h.lua(`local p = ${R}.pool; return (p.pity:GetText() or "") .. " | " .. (p.poolLine:GetText() or "") .. " | " .. (p.locked:IsShown() and p.locked:GetText() or "(no line)")`));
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
  // The Deadmines, Shadowfang Keep and Westfall open; Hogger and two 2-stars owned.
  await h.lua(`local p = PP_NS.db.profile
    for _, k in ipairs({ "westfall", "ragefire", "deadmines", "shadowfang" }) do p.dungeons[k] = p.dungeons[k] or { clears = 0 }; p.dungeons[k].unlocked = true end
    for _, k in ipairs({ "hogger", "murloc_forager", "black_whelp" }) do PP_NS.Profile.addCreature(p, k, "shot") end
    return 1`);
  await refresh();
  await fits('a few dungeons open');
  await h.shot('02-some-open-some-owned', 200);
  // No 3-star in the pool: Elwynn closed, only the Stockade open.
  await h.lua(`local p = PP_NS.db.profile
    for k, d in pairs(p.dungeons) do if type(d) == "table" then d.unlocked = false end end
    p.dungeons.stockade = p.dungeons.stockade or { clears = 0 }; p.dungeons.stockade.unlocked = true
    p.dungeons.elwynn.clears = 0; p.dungeons.westfall = nil
    return 1`);
  await refresh();
  await fits('no 3-star');
  await h.shot('03-no-3-star', 200);
  // Everything open.
  await h.lua(`local p = PP_NS.db.profile
    for _, k in ipairs(PP_NS.DungeonOrder) do p.dungeons[k] = p.dungeons[k] or { clears = 0 }; p.dungeons[k].unlocked = true end
    for _, k in ipairs(PP_NS.Zones.order()) do p.dungeons[k] = p.dungeons[k] or { clears = 0 }; p.dungeons[k].unlocked = true end
    return 1`);
  await refresh();
  await fits('all open');
  await h.shot('04-all-open', 200);
} finally {
  process.exitCode = await h.close();
}
