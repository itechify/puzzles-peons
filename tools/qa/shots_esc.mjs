// 1.0 Esc ticket (#123): the screens it touches, at UI scale 1 and 0.64. The Settings screen (with How to play and Report a
// problem greyed out while their screens are not built, then live with stand-ins), the title bar on Home and in battle (the "?"
// button), and a Confirm over the Release panel before and after one Esc.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_esc.mjs [outDir=_scratch/shots/esc]
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots/esc';
const T = 'PP_SCREEN.team';
const STUBS = `
  if not (PP_NS.Screens.help and PP_NS.Screens.help.create) then
    PP_NS.Screens.help = { create = function(parent)
      local f = CreateFrame("Frame", nil, parent); f:SetAllPoints(parent)
      local t = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge"); t:SetPoint("CENTER"); t:SetText("(How to play stand-in)")
      return f end }
  end
  PP_NS.ReportUI = PP_NS.ReportUI or {}
  if not PP_NS.ReportUI.Show then PP_NS.ReportUI.Show = function() PP_REPORTED = (rawget(_G, "PP_REPORTED") or 0) + 1 end end
  return 1`;
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `esc-${tag}-${process.pid}`, { scale });
  try {
    await h.start('peon');
    await h.setPaused(true);
    await h.lua(`local t = PP_NS.db.profile.tutorial; t.drag = true
      for _, k in ipairs({ "assists", "badges", "upgrades", "latents", "awaken" }) do t["open_" .. k] = true; t["hint_" .. k] = true end
      for _, k in ipairs({ "ledger", "feats", "bounties", "quartermaster", "daily" }) do t["open_" .. k] = true; t["hint_" .. k] = true; t["seen_" .. k] = true end
      t.helperHint = true; PP_NS.UI.Show("home"); return 1`);
    await h.adv(300);
    await h.shot('01-home-titlebar', 300);
    await h.lua('PP_NS.UI.Show("settings"); return 1');
    await h.adv(300);
    await h.shot('02-settings', 300);
    await h.lua(`${STUBS}`);
    await h.lua('PP_NS.UI.Show("settings"); return 1');
    await h.adv(300);
    await h.shot('03-settings-with-help-and-report', 300);
    await h.lua('PP_NS.UI.Show("home"); return 1');
    await h.adv(300);
    await h.shot('04-home-titlebar-with-help', 300);
    // Battle: the Menu button and the "?" share the right end of the title bar.
    await h.lua(`${'do local k = "elwynn"; local d = PP_NS.db.profile.dungeons; d[k] = d[k] or { clears = 0 }; PP_NS.Stages.markCleared(d[k], k) end'}
      assert(PP_NS.Game.startRun(PP_NS.db, "elwynn", 4410)); PP_NS.UI.Show("battle"); return 1`);
    await h.adv(1500);
    await h.shot('05-battle-titlebar', 300);
    // Team: Upgrades, then the Release panel and its Confirm (two layers over the screen).
    await h.lua(`PP_NS.UI.Data.game("abandonRun"); PP_NS.db.lastResult = nil; return 1`);
    await h.lua(`local p = PP_NS.db.profile; local uid = PP_NS.Profile.addCreature(p, "footman"); PP_NS.Profile.addCreature(p, "footman")
      PP_NS.UI.Show("team", uid); return 1`);
    await h.adv(400);
    if (await h.lua(`return ${T}.releasePanel ~= nil`)) {
      await h.lua(`${T}.releasePanel:Open(${T}.selected); return 1`);
      await h.adv(200);
      await h.shot('06-release-panel', 300);
      // A Confirm over Release (two layers), then one Esc: the Confirm is gone, Release and the window stay.
      const row = await h.lua(`for i, c in ipairs(${T}.releasePanel.list.cells or {}) do if c:IsShown() and c.item and not c.item.head and not c.item.reason and c.action:IsShown() then return i end end return 0`);
      if (h.expect(row > 0, 'a spare copy to release')) {
        await h.click(`${T}.releasePanel.list.cells[${row}].action`);
        await h.unhover();
        await h.shot('07-confirm-over-release', 300);
        await h.evaluate("T.w().keyDown('Escape'); T.w().keyUp('Escape'); T.w().advance(50); true");
        h.expect((await h.lua('return PP_NS.UI.OverlayDepth()')) === 1, 'one Esc leaves Release up');
        await h.shot('08-after-one-esc', 300);
      }
    }
  } catch (e) {
    console.log('ERROR ' + (e && e.stack || e));
    failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
