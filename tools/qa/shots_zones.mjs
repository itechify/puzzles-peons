// Zones (#70, parts A and B): Home grouped into Dungeons and Zones (a mid-game player and a veteran, the list scrolled, each section
// folded, a header's icon strip and its tooltip), a zone's stage list, the Results line that names the zones an Elwynn
// clear opened (and the Deadmines clear that opens Duskwood and the Wetlands), the five zones open, and a battle on each zone's
// painted stage. UI scale 1.0 and 0.64. The server clock is pinned to a Monday.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_zones.mjs [outDir=_scratch/shots-zones]
import { launch, openDungeonLua } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-zones';
const MON = 1795392000, H = 3600;                       // 2026-11-23, a Monday (the reset is 15:00 UTC)
const HS = 'PP_SCREEN.home';
const BS = 'PP_NS.Screens.battle._state()';
const ZONES = [['loch_modan', 'silver_stream_mine'], ['silverpine', 'pyrewood_village'], ['redridge', 'lake_everstill'],
  ['duskwood', 'raven_hill'], ['wetlands', 'menethil_harbor']];
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `zones-${tag}`, { scale });
  const cellOf = (key) => h.lua(`for i, c in ipairs(${HS}.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
  // The shown screen's frame under a name (the harness grabs only Home and Team).
  const grabShown = (name, field) => h.lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do
    if c:IsShown() and c.${field} ~= nil then PP_SCREEN.${name} = c end end return PP_SCREEN.${name} ~= nil`);
  const headerCell = (id) => h.lua(`for i, c in ipairs(${HS}.list.cells) do if c:IsShown() and c.head and c.head:IsShown() and c.head.section.section == "${id}" then return i end end return 0`);
  try {
    await h.evaluate(`T.w().setServerTime(${MON + 18 * H}); true`);
    await h.start('kobold');
    // A new player: no zone open, the list is the chain alone.
    await h.goHome();
    h.expect(await h.lua(`return ${HS}.list.items[1].section == nil`) === true, 'a new player sees the plain list');
    // Elwynn's main stage, won through the real UI: the Results line names the two zones it opened.
    await h.lua(`local p = PP_NS.db.profile
      for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint", "drag", "poison", "atkDown" }) do p.tutorial[k] = true end
      for _, e in pairs(p.collection) do e.level = 6 end
      ${openDungeonLua('elwynn')} assert(PP_NS.Game.startRun(PP_NS.db, "elwynn", 4401)); PP_NS.UI.Show("battle"); return 1`);
    await h.adv(1500);
    await h.lua(`local ns = PP_NS; local run = ns.db.run
      while ns.db.run do
        for i, e in ipairs(ns.db.run.enemies) do if not e.dead then if i == 1 then e.hp, e.def = 1, 0 else e.dead, e.hp = true, 0 end end end
        ns.db.run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
        ns.Game.submitMove(ns.db, ns.Dungeons.elwynn.tutorial.path)
      end
      ns.UI.Show("results"); return 1`);
    await h.adv(500);
    h.expect(await grabShown('results', 'timeline'), 'the Results frame');
    for (let k = 0; k < 40 && await h.lua('return PP_SCREEN.results.timeline and PP_SCREEN.results.timeline:IsPlaying() or false'); k++) await h.adv(250);
    const news = await h.lua('local r = PP_NS.db.lastResult; return r and r.unlockedZones and table.concat(r.unlockedZones, ",") or ""');
    h.expect(news === 'durotar,loch_modan,silverpine', `the first Elwynn clear opens Durotar, Loch Modan and Silverpine (${news})`);
    await h.unhover();
    await h.shot('zones-01-results-new-zones', 300);
    await h.lua('PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
    await h.goHome();
    h.expect(await headerCell('dungeon') > 0, 'the list opens grouped, with the Dungeons header');
    await h.shot('zones-02-home-grouped-new', 250);
    // The end of that list: Loch Modan and Silverpine open, Redridge locked until Ragefire Chasm.
    await h.wheel(`${HS}.list`, -1, 16);
    await h.adv(300);
    await h.lua(`${HS}:ShowCard("redridge"); return 1`); // #88: the list now ends on Stranglethorn Vale
    await h.adv(300);
    const rrState = await h.lua(`for _, c in ipairs(${HS}.list.cells) do if c:IsShown() and c.key == "redridge" then return c.state:GetText() end end return ""`);
    h.expect(/Ragefire Chasm/.test(rrState), `the locked Redridge card names Ragefire Chasm (${rrState})`);
    await h.shot('zones-02b-home-zone-locked', 250);
    await h.wheel(`${HS}.list`, 1, 16);
    await h.adv(300);
    // Mid-game: Westfall and Ragefire cleared too, the team at 12; Redridge opens.
    await h.lua(`local p = PP_NS.db.profile
      for _, k in ipairs({ "westfall", "ragefire" }) do p.dungeons[k] = { unlocked = true, clears = 1, best = 11 }; PP_NS.Stages.markCleared(p.dungeons[k], k) end
      p.dungeons.deadmines = { unlocked = true, clears = 0 }
      p.dungeons.loch_modan = { unlocked = true, clears = 0, stages = { silver_stream_mine = { clears = 1, best = 5 } } }
      for _, e in pairs(p.collection) do e.level = 12 end
      PP_NS.UI.Refresh(); return 1`);
    await h.goHome();
    // Scroll to the end: the Zones header and the zone cards.
    await h.wheel(`${HS}.list`, -1, 16);
    await h.adv(300);
    h.expect(await headerCell('zone') > 0 || await cellOf('redridge') > 0 || await cellOf('stranglethorn') > 0, 'the zones are at the end of the list');
    await h.shot('zones-03-home-zones-end', 250);
    // The "N more" tab above the list names the hidden cards and headers.
    if (h.expect(await h.lua(`return ${HS}.list.more[1]:IsShown()`) === true, 'a "more" tab sits above the list')) {
      await h.hover(`${HS}.list.more[1]`);
      await h.adv(200);
      await h.shot('zones-03b-more-tab-tooltip', 150, 340);
      await h.unhover();
    }
    // Up from the end until the Zones header shows (one row up with three zone cards, more with five).
    for (let k = 0; k < 8 && !(await headerCell('zone')); k++) { await h.wheel(`${HS}.list`, 1, 1); await h.adv(150); }
    const zc = await headerCell('zone');
    if (h.expect(zc > 0, 'the Zones header is on screen a few rows up')) {
      await h.hover(`${HS}.list.cells[${zc}].head.chips[3]`);
      await h.adv(200);
      await h.shot('zones-04-strip-tooltip', 150, 340);
      await h.unhover();
    }
    // Fold the Dungeons section: the Zones header comes up under it.
    await h.wheel(`${HS}.list`, 1, 16);
    await h.adv(300);
    const dc = await headerCell('dungeon');
    if (h.expect(dc > 0, 'the Dungeons header is on screen at the top')) {
      await h.click(`${HS}.list.cells[${dc}].head.fold`);
      await h.unhover();
      h.expect(await h.lua('return PP_NS.db.settings.foldDungeons') === true, 'folding is remembered in the settings');
      await h.shot('zones-05-dungeons-folded', 250);
      // A strip icon brings its card back: Westfall's.
      await h.click(`${HS}.list.cells[${dc}].head.chips[2]`);
      await h.unhover();
      h.expect(await cellOf('westfall') > 0 && await h.lua('return PP_NS.db.settings.foldDungeons == nil') === true, 'a strip icon unfolds the section and shows the card');
      await h.shot('zones-06-strip-jump', 250);
    }
    // Both sections folded: the list is two headers.
    await h.lua('local D = PP_NS.UI.Data; D.setSectionFolded("dungeon", true); D.setSectionFolded("zone", true); PP_NS.UI.Refresh(); return 1');
    await h.goHome();
    await h.shot('zones-07-both-folded', 250);
    await h.lua('local D = PP_NS.UI.Data; D.setSectionFolded("dungeon", false); D.setSectionFolded("zone", false); PP_NS.UI.Refresh(); return 1');
    // Part B: the Deadmines' first clear opens Duskwood and the Wetlands, and Results says so on its unlock line.
    await h.lua(`local p = PP_NS.db.profile
      ${openDungeonLua('deadmines')} assert(PP_NS.Game.startRun(PP_NS.db, "deadmines", 4405)); PP_NS.UI.Show("battle"); return 1`);
    await h.adv(1500);
    await h.lua(`local ns = PP_NS
      while ns.db.run do
        for i, e in ipairs(ns.db.run.enemies) do if not e.dead then if i == 1 then e.hp, e.def = 1, 0; e.recruit = nil else e.dead, e.hp = true, 0 end end end
        ns.db.run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
        ns.Game.submitMove(ns.db, ns.Dungeons.elwynn.tutorial.path)
      end
      ns.UI.Show("results"); return 1`);
    await h.adv(500);
    h.expect(await grabShown('results', 'timeline'), 'the Results frame');
    for (let k = 0; k < 40 && await h.lua('return PP_SCREEN.results.timeline and PP_SCREEN.results.timeline:IsPlaying() or false'); k++) await h.adv(250);
    const dmZones = await h.lua('local r = PP_NS.db.lastResult; return r and r.unlockedZones and table.concat(r.unlockedZones, ",") or ""');
    h.expect(dmZones === 'duskwood,wetlands', `the first Deadmines clear opens Duskwood and the Wetlands (${dmZones})`);
    const dmLine = await h.lua(`for _, l in ipairs(PP_SCREEN.results.news or {}) do if l:IsShown() and (l.text:GetText() or ""):find("zones", 1, true) then return l.text:GetText() end end return ""`);
    h.expect(/Shadowfang Keep, and 2 zones/.test(dmLine), `Results names Shadowfang Keep and the two zones (${dmLine})`);
    await h.unhover();
    await h.shot('zones-07b-results-deadmines-zones', 300);
    await h.lua('PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
    // A veteran: every chain dungeon cleared, all five zones open; Loch Modan's stage list.
    await h.lua(`local p = PP_NS.db.profile
      for _, k in ipairs(PP_NS.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 1, best = 12 }; PP_NS.Stages.markCleared(p.dungeons[k], k) end
      for _, e in pairs(p.collection) do e.level = 25 end
      PP_NS.UI.Refresh(); return 1`);
    await h.goHome();
    await h.shot('zones-08-home-veteran', 250);
    // The Zones section with all five open: its header and strip, then the cards below it.
    await h.wheel(`${HS}.list`, -1, 30);
    await h.adv(300);
    for (let k = 0; k < 16 && !(await headerCell('zone')); k++) { await h.wheel(`${HS}.list`, 1, 1); await h.adv(150); } // #88: 8 zones
    const zc5 = await headerCell('zone');
    if (h.expect(zc5 > 0, 'the Zones header is on screen')) {
      const chips = await h.lua(`local n = 0 for _, c in ipairs(${HS}.list.cells[${zc5}].head.chips) do if c:IsShown() then n = n + 1 end end return n`);
      h.expect(chips === 8, `the strip has one icon for each of the eight zones (#88 adds three) (${chips})`);
      const title = await h.lua(`return ${HS}.list.cells[${zc5}].head.title:GetText() or ""`);
      h.expect(/^(Zones|Eastern Kingdoms) +8$/.test(title.replace(/\|c[0-9a-fA-F]{8}|\|r/g, '')), `the header counts eight zones (${title})`);
      await h.shot('zones-08c-zones-section-five', 250);
      await h.hover(`${HS}.list.cells[${zc5}].head.chips[5]`);
      await h.adv(200);
      await h.shot('zones-08d-strip-tooltip-wetlands', 150, 340);
      await h.unhover();
      await h.wheel(`${HS}.list`, -1, 30);
      await h.adv(300);
      await h.shot('zones-08e-zones-section-five-end', 250);
    }
    await h.lua(`${HS}:ShowCard("loch_modan"); return 1`);
    await h.adv(300);
    const lm = await cellOf('loch_modan');
    if (h.expect(lm > 0, 'the Loch Modan card is on screen')) {
      await h.shot('zones-09-zone-cards', 250);
      await h.click(`${HS}.list.cells[${lm}].stagesChip`);
      await h.unhover();
      await h.shot('zones-10-loch-modan-stages', 250);
      await h.click(`${HS}.stagePanel.chip`);
      await h.unhover();
    }
    // Both lead-up stages cleared: the last stage's row says what its first clear pays (2 Candles).
    await h.lua('local p = PP_NS.db.profile; PP_NS.Stages.markCleared(p.dungeons.loch_modan, "loch_modan"); PP_NS.UI.Refresh(); return 1');
    await h.goHome();
    await h.lua(`${HS}:ShowCard("loch_modan"); return 1`);
    await h.adv(300);
    const lm2 = await cellOf('loch_modan');
    if (h.expect(lm2 > 0, 'the Loch Modan card is on screen again')) {
      await h.shot('zones-10b-loch-modan-last-stage-card', 250);
      await h.click(`${HS}.list.cells[${lm2}].stagesChip`);
      await h.unhover();
      const row3 = await h.lua(`return ${HS}.stagePanel.rows[3].detail:GetText() or ""`);
      h.expect(/2 Candles/.test(row3), `the last stage's row pays 2 Candles (${row3})`);
      await h.shot('zones-10c-loch-modan-last-stage-row', 250);
      await h.click(`${HS}.stagePanel.chip`);
      await h.unhover();
    }
    // A zone run in progress: the Continue banner names the stage (the longest stage name).
    await h.lua('assert(PP_NS.Game.startRun(PP_NS.db, "loch_modan", 4403, { stage = "ironband_excavation" })); return 1');
    await h.goHome();
    const banner = await h.lua(`return ${HS}.continue.label:GetText() or ""`);
    h.expect(/Ironband's Excavation Site/.test(banner), `the Continue banner names the stage (${banner})`);
    await h.shot('zones-14-home-zone-run-in-progress', 250);
    await h.lua('PP_NS.Game.abandonRun(PP_NS.db); PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
    // The zone's last stage won: Results (2 Candles, no unlock) and the cleared card.
    await h.lua('assert(PP_NS.Game.startRun(PP_NS.db, "loch_modan", 4404)); PP_NS.UI.Show("battle"); return 1');
    await h.adv(1500);
    await h.lua(`local ns = PP_NS
      while ns.db.run do
        for i, e in ipairs(ns.db.run.enemies) do if not e.dead then if i == 1 then e.hp, e.def = 1, 0; e.recruit = nil else e.dead, e.hp = true, 0 end end end
        ns.db.run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
        ns.Game.submitMove(ns.db, ns.Dungeons.elwynn.tutorial.path)
      end
      ns.UI.Show("results"); return 1`);
    await h.adv(500);
    h.expect(await grabShown('results', 'timeline'), 'the Results frame');
    for (let k = 0; k < 40 && await h.lua('return PP_SCREEN.results.timeline and PP_SCREEN.results.timeline:IsPlaying() or false'); k++) await h.adv(250);
    await h.unhover();
    await h.shot('zones-15-results-zone-last-stage', 300);
    await h.lua('PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
    await h.goHome();
    await h.lua(`${HS}:ShowCard("loch_modan"); return 1`);
    await h.adv(300);
    const lmState = await h.lua(`for _, c in ipairs(${HS}.list.cells) do if c:IsShown() and c.key == "loch_modan" then return c.state:GetText() end end return ""`);
    h.expect(/^Cleared 1 time/.test(lmState), `the Loch Modan card is cleared (${lmState})`);
    await h.shot('zones-16-zone-card-cleared', 250);
    // The Book, by dungeon: the zone groups after the chain, and a zone recruit's places named by stage.
    await h.lua(`local ns = PP_NS; local p = ns.db.profile
      for _, k in ipairs({ "stonesplinter_seer", "dalaran_apprentice", "blackrock_shadowcaster", "nightbane_shadow_weaver", "bluegill_oracle" }) do local uid = ns.Profile.addCreature(p, k, 0); p.collection[uid].level = 12 end
      ns.UI.Refresh(); return 1`);
    h.expect(await h.evaluate("T.clickText('Book')"), 'Book opens');
    await h.adv(200);
    h.expect(await grabShown('book', 'detail'), 'the Book frame');
    await h.evaluate("T.clickText('By dungeon')");
    await h.adv(200);
    await h.lua('PP_SCREEN.book:Select("stonesplinter_seer"); PP_SCREEN.book:ShowSelected(); return 1');
    await h.adv(200);
    await h.unhover();
    const places = await h.lua('return PP_SCREEN.book.detail.places:GetText() or ""');
    h.expect(/Loch Modan: Ironband's Excavation Site/.test(places), `the Seer's places name its stage (${places})`);
    await h.shot('zones-13-book-zone-groups', 250);
    // The longest zone flavor in the Book's detail.
    await h.lua('PP_SCREEN.book:Select("dalaran_apprentice"); PP_SCREEN.book:ShowSelected(); return 1');
    await h.adv(200);
    await h.shot('zones-13b-book-dalaran-apprentice', 250);
    // Part B's Menethil Harbor recruit, its place named by stage.
    await h.lua('PP_SCREEN.book:Select("bluegill_oracle"); PP_SCREEN.book:ShowSelected(); return 1');
    await h.adv(200);
    const oraclePlaces = await h.lua('return PP_SCREEN.book.detail.places:GetText() or ""');
    h.expect(/The Wetlands: Menethil Harbor/.test(oraclePlaces), `the Oracle's place names its stage (${oraclePlaces})`);
    await h.shot('zones-13c-book-bluegill-oracle', 250);
    await h.goHome();
    // A battle on each zone's painted stage.
    for (const [zone, stage] of ZONES) {
      await h.lua(`local p = PP_NS.db.profile; p.dungeons.${zone} = p.dungeons.${zone} or { clears = 0 }
        PP_NS.Stages.markCleared(p.dungeons.${zone}, "${zone}")
        assert(PP_NS.Game.startRun(PP_NS.db, "${zone}", 4401, { stage = "${stage}" })); PP_NS.UI.Show("battle"); return 1`);
      await h.adv(1500);
      const tex = await h.lua(`return ${BS}.layers[1].tex:match("([%w_]+)$")`);
      h.expect(tex === `${zone}_far`, `${zone} wears its own painted stage (${tex})`);
      await h.lua(`${BS}.hint:Hide(); return 1`);
      await h.shot(`zones-11-battle-${zone}`, 300);
      await h.lua('PP_NS.Game.abandonRun(PP_NS.db); PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
    }
    // The last stage of a zone names its sub-zone in the battle header.
    await h.lua(`assert(PP_NS.Game.startRun(PP_NS.db, "redridge", 4402)); PP_NS.UI.Show("battle"); return 1`);
    await h.adv(1500);
    const zoneText = await h.lua(`return ${BS}.zoneText:GetText()`);
    h.expect(/Stonewatch Keep/.test(zoneText), `the battle header names Stonewatch Keep (${zoneText})`);
    await h.lua(`${BS}.hint:Hide(); return 1`);
    await h.shot('zones-12-battle-redridge-final', 300);
    await h.lua('PP_NS.Game.abandonRun(PP_NS.db); PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
    // The longest zone title: "The Wetlands: Grim Batol Foothills" (the stage alone when it does not fit).
    await h.lua(`assert(PP_NS.Game.startRun(PP_NS.db, "wetlands", 4406)); PP_NS.UI.Show("battle"); return 1`);
    await h.adv(1500);
    const wetText = await h.lua(`return ${BS}.zoneText:GetText()`);
    h.expect(/Grim Batol Foothills/.test(wetText), `the battle header names Grim Batol Foothills (${wetText})`);
    await h.lua(`${BS}.hint:Hide(); return 1`);
    await h.shot('zones-12b-battle-wetlands-final', 300);
    await h.lua('PP_NS.Game.abandonRun(PP_NS.db); PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
    // A long list (a fixture, not content): eleven copies of Silverpine join the five zones, so the Zones strip holds 16
    // entries and overflows into "+N", and the whole list is nine dungeons, sixteen zones and two headers.
    await h.lua(`local ns = PP_NS
      for i = 1, 11 do
        local z = ns.Util.deepCopy(ns.Dungeons.silverpine)
        z.key, z.name, z.order = "fixture_zone_" .. i, "Fixture Zone " .. i, 100 + i
        ns.Dungeons[z.key] = z
      end
      ns.UI.Refresh(); return 1`);
    await h.goHome();
    const count = await h.lua(`return #${HS}.list.items`);
    h.expect(count === 38, `the list holds 11 dungeons (#76, #77), 24 zones (#88: 13 and 11 fixtures) and 3 headers (${count})`);
    await h.shot('zones-17-home-23-entries', 250);
    await h.wheel(`${HS}.list`, -1, 30);
    await h.adv(300);
    await h.shot('zones-18-home-23-entries-end', 250);
    await h.lua('PP_NS.UI.Data.setSectionFolded("dungeon", true); PP_NS.UI.Refresh(); return 1');
    await h.goHome();
    await h.wheel(`${HS}.list`, 1, 30);
    await h.adv(300);
    const zc2 = await headerCell('zone');
    const more = zc2 > 0 ? await h.lua(`local m = ${HS}.list.cells[${zc2}].head.more; return m:IsShown() and m:GetText() or ""`) : '';
    h.expect(more === '+8', `the Zones strip overflows into "+8" (${more})`); // #88: 19 Eastern Kingdoms entries
    await h.shot('zones-19-strip-overflow', 250);
    await h.lua(`local ns = PP_NS; for i = 1, 11 do ns.Dungeons["fixture_zone_" .. i] = nil end
      ns.UI.Data.setSectionFolded("dungeon", false); ns.UI.Refresh(); return 1`);
  } catch (e) {
    console.log('EXCEPTION ' + e.stack);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
