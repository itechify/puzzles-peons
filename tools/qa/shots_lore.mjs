// Creature lore pass: the Team and Book cards of every creature whose portrait or model display changed, and the Book pages
// of the creatures whose flavor or name changed. Team: the creature in slot 1 with its detail open (model placeholder names the
// display id). Book: the creature's page.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_lore.mjs [outDir=_scratch/shots-lore] [uiScale=1]
// Emulator rendering only: models are placeholders and fonts approximate the client's.
import { launch } from './shots_harness.mjs';
const scale = Number(process.argv[3] || 1);
const h = await launch(process.argv[2] || '_scratch/shots-lore', 'lore' + String(scale).replace('.', ''), { scale });
const TM = 'PP_SCREEN.team';
const nav = async (key) => { await h.click(`PuzzlesPeonsFrame.nav.buttons.${key}`); await h.adv(250); await h.unhover(); };

// Art changed: portrait icon or model display.
const ART = [
  'prowler', 'murloc_warrior', 'shadowfang_ragetooth', 'crowd_pummeler_9_60', 'harvest_golem_ascended', 'harvest_reaper',
  'murloc_tidecaller', 'wailing_banshee', 'twilight_acolyte_ascended', 'forsaken_gravedigger', 'forsaken_gravedigger_ascended',
];
// Expected display per creature (Content/AssetIds.lua, Content/EvolutionArt.lua).
const DISPLAY = {
  harvest_golem_ascended: 379, harvest_reaper: 378, murloc_tidecaller: 5293, wailing_banshee: 8782,
  twilight_acolyte_ascended: 2894, forsaken_gravedigger: 1582, forsaken_gravedigger_ascended: 7117,
};
// Text changed: flavor or name (Book page only).
const TEXT = [
  'hogger', 'wolf_master_nandos', 'packleader_nandos', 'tormented_spirit', 'lady_sarevess', 'mekgineer_thermaplugg',
  'young_forest_bear_ascended', 'black_whelp_ascended', 'kobold_vermin_ascended', 'gelihast_ascended', 'riverpaw_mystic', 'leper_gnome',
];

try {
  await h.start('peon');
  await h.setPaused(true);
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    PP_LORE_UID = {}
    for _, k in ipairs({ ${[...ART, ...TEXT].map((k) => `"${k}"`).join(', ')} }) do
      local e = ns.Profile.findByKey(p, k)
      local uid = e and e.uid or ns.Profile.addCreature(p, k, 0)
      p.collection[uid].level = ns.Progression.maxLevel(k)
      ns.Profile.markSeen(p, k)
      PP_LORE_UID[k] = uid
    end
    for _, k in ipairs({ "helperHint", "drag", "active" }) do p.tutorial[k] = true end
    ns.UI.Refresh(); return 1`);

  // ---- Team: each art creature leads the team; its slot is selected so the detail shows its model and portrait.
  await nav('team');
  for (const key of ART) {
    await h.lua(`local ns = PP_NS; local p = ns.db.profile
      local team = p.teams[p.activeTeam]
      for i = #team, 1, -1 do if team[i] == PP_LORE_UID["${key}"] then table.remove(team, i) end end
      team[1] = PP_LORE_UID["${key}"]
      ns.UI.Refresh(); return 1`);
    await h.adv(200);
    await h.click(`${TM}.slots[1]`); await h.adv(250); await h.unhover();
    const shown = await h.lua(`local f = ${TM}
      local found = 0
      local function scan(fr, depth)
        if depth > 8 or found > 0 then return end
        if fr.GetDisplayInfo and fr:IsVisible() and fr:GetDisplayInfo() ~= 0 then found = fr:GetDisplayInfo() return end
        for _, c in ipairs({ fr:GetChildren() }) do scan(c, depth + 1) end
      end
      scan(f.frame or f, 0)
      return found`);
    if (DISPLAY[key]) h.expect(shown === DISPLAY[key], `${key}: Team detail model is display ${DISPLAY[key]} (got ${shown})`);
    else console.log(`  ${key}: Team detail model display ${shown}`);
    await h.shot(`lore-team-${key}`, 200);
  }

  // ---- Book: every page.
  await nav('book');
  h.expect(await h.lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.Select and c.ShowSelected then PP_SCREEN.book = c end end return PP_SCREEN.book ~= nil`), 'the Book is up');
  for (const key of [...ART, ...TEXT]) {
    await h.lua(`local B = PP_SCREEN.book; B:Select("${key}"); B:ShowSelected(); return 1`);
    await h.adv(200); await h.unhover();
    await h.shot(`lore-book-${key}`, 200);
  }
} finally {
  process.exitCode = (await h.close()) ? 1 : 0;
}
