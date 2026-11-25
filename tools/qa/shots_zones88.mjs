// Zones for levels 25 to 40 (#88): the Stockade's first clear naming the two zones it opens, a veteran's Home with the
// Eastern Kingdoms and Kalimdor headers (8 and 5 zones) and their strips, each new zone's stage list, a battle on each
// zone's painted stage, the Gurubashi Arena's powder kegs and Fleet Master Firallon, the Shimmering Flats' starting line,
// and the Book's place for a zone recruit. UI scale 1.0 and 0.64. The server clock is pinned to a Monday.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_zones88.mjs [outDir=_scratch/shots-zones88]
// Emulator rendering only: fonts approximate the client's, and enemies show the portrait fallback (no 3D models).
import { launch, openDungeonLua } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-zones88';
const MON = 1795392000, H = 3600;
const HS = 'PP_SCREEN.home';
const BS = 'PP_NS.Screens.battle._state()';
// [zone, its first stage, the battle header of its last stage]
const ZONES = [
  ['hillsbrad', 'eastern_strand', 'Durnholde Keep'], ['arathi', 'witherbark_village', 'Stromgarde Keep'],
  ['stranglethorn', 'kurzens_compound', 'Gurubashi Arena'], ['stonetalon', 'windshear_crag', 'Stonetalon Peak'],
  ['ashenvale', 'thistlefur_village', 'Satyrnaar'], ['thousand_needles', 'screeching_canyon', 'The Shimmering Flats'],
];
// Clears every live enemy but one at 1 HP and plays the tutorial's 3-combo: one move ends the floor.
const KILL_FLOOR = `local ns = PP_NS
  for i, e in ipairs(ns.db.run.enemies) do if not e.dead then if i == 1 then e.hp, e.def = 1, 0; e.recruit = nil else e.dead, e.hp = true, 0 end end end
  ns.db.run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board); ns.db.run.startCell = nil
  ns.Game.submitMove(ns.db, ns.Dungeons.elwynn.tutorial.path)`;
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `zones88-${tag}`, { scale });
  const cellOf = (key) => h.lua(`for i, c in ipairs(${HS}.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
  const grabShown = (name, field) => h.lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do
    if c:IsShown() and c.${field} ~= nil then PP_SCREEN.${name} = c end end return PP_SCREEN.${name} ~= nil`);
  const headerCell = (id) => h.lua(`for i, c in ipairs(${HS}.list.cells) do if c:IsShown() and c.head and c.head:IsShown() and c.head.section.section == "${id}" then return i end end return 0`);
  const toResults = async () => {
    await h.adv(500);
    h.expect(await grabShown('results', 'timeline'), 'the Results frame');
    for (let k = 0; k < 40 && await h.lua('return PP_SCREEN.results.timeline and PP_SCREEN.results.timeline:IsPlaying() or false'); k++) await h.adv(250);
    await h.unhover();
  };
  const leave = () => h.lua('if PP_NS.db.run then PP_NS.Game.abandonRun(PP_NS.db) end; PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
  try {
    await h.evaluate(`T.w().setServerTime(${MON + 18 * H}); true`);
    await h.start('kobold');
    // A player at the Stockade (Blackfathom Deeps cleared): its first clear opens Hillsbrad and the Stonetalon Mountains.
    await h.lua(`local p = PP_NS.db.profile
      for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint", "drag", "poison", "atkDown", "bombs", "forceStart", "spinners", "haste", "clouds" }) do p.tutorial[k] = true end
      for _, k in ipairs({ "elwynn", "westfall", "ragefire", "deadmines", "shadowfang", "wailing_caverns", "blackfathom" }) do
        p.dungeons[k] = { unlocked = true, clears = 1, best = 12 }; PP_NS.Stages.markCleared(p.dungeons[k], k) end
      p.dungeons.stockade = { unlocked = true, clears = 0 }
      for _, e in pairs(p.collection) do e.level = 25 end
      ${openDungeonLua('stockade')} assert(PP_NS.Game.startRun(PP_NS.db, "stockade", 8801)); PP_NS.UI.Show("battle"); return 1`);
    await h.adv(1500);
    await h.lua(`while PP_NS.db.run do ${KILL_FLOOR} end PP_NS.UI.Show("results"); return 1`);
    await toResults();
    const news = await h.lua('local r = PP_NS.db.lastResult; return r and r.unlockedZones and table.concat(r.unlockedZones, ",") or ""');
    h.expect(news === 'hillsbrad,stonetalon', `the Stockade's first clear opens Hillsbrad and Stonetalon (${news})`);
    const line = await h.lua(`for _, l in ipairs(PP_SCREEN.results.news or {}) do if l:IsShown() and (l.text:GetText() or ""):find("zones", 1, true) then return l.text:GetText() end end return ""`);
    h.expect(/Razorfen Kraul, and 2 zones/.test(line), `Results names the Kraul and the two zones (${line})`);
    await h.shot('z88-01-results-stockade-zones', 300);
    await leave();
    // A veteran: the chain cleared through Gnomeregan, the team at 40; all six new zones open.
    await h.lua(`local p = PP_NS.db.profile
      for _, k in ipairs(PP_NS.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 1, best = 12 }; PP_NS.Stages.markCleared(p.dungeons[k], k) end
      for _, e in pairs(p.collection) do e.level = 40 end
      PP_NS.UI.Refresh(); return 1`);
    await h.goHome();
    await h.wheel(`${HS}.list`, -1, 40);
    await h.adv(300);
    for (const [id, n] of [['zone', 8], ['kalimdor', 5]]) {
      await h.wheel(`${HS}.list`, -1, 40);
      await h.adv(200);
      for (let k = 0; k < 20 && !(await headerCell(id)); k++) { await h.wheel(`${HS}.list`, 1, 1); await h.adv(120); }
      const hc = await headerCell(id);
      if (h.expect(hc > 0, `the ${id} header is on screen`)) {
        const chips = await h.lua(`local n = 0 for _, c in ipairs(${HS}.list.cells[${hc}].head.chips) do if c:IsShown() then n = n + 1 end end return n`);
        const more = await h.lua(`local m = ${HS}.list.cells[${hc}].head.more; return m:IsShown() and m:GetText() or ""`);
        h.expect(chips === n && more === '', `the ${id} strip shows all ${n} zones (${chips}, "${more}")`);
        await h.shot(`z88-02-home-${id}-header`, 250);
        await h.hover(`${HS}.list.cells[${hc}].head.chips[${n}]`);
        await h.adv(200);
        await h.shot(`z88-03-strip-tooltip-${id}`, 150, 340);
        await h.unhover();
      }
    }
    // Each new zone's card and stage list.
    for (const [zone] of ZONES) {
      await h.lua(`${HS}:ShowCard("${zone}"); return 1`);
      await h.adv(300);
      const c = await cellOf(zone);
      if (h.expect(c > 0, `the ${zone} card is on screen`)) {
        await h.click(`${HS}.list.cells[${c}].stagesChip`);
        await h.unhover();
        await h.shot(`z88-04-stages-${zone}`, 250);
        await h.click(`${HS}.stagePanel.chip`);
        await h.unhover();
      }
    }
    // A battle on each zone's painted stage (its first stage), and its last stage's header.
    for (const [zone, stage, last] of ZONES) {
      await h.lua(`local p = PP_NS.db.profile; p.dungeons.${zone} = p.dungeons.${zone} or { clears = 0 }
        PP_NS.Stages.markCleared(p.dungeons.${zone}, "${zone}")
        assert(PP_NS.Game.startRun(PP_NS.db, "${zone}", 8802, { stage = "${stage}" })); PP_NS.UI.Show("battle"); return 1`);
      await h.adv(1500);
      const tex = await h.lua(`return ${BS}.layers[1].tex:match("([%w_]+)$")`);
      h.expect(tex === `${zone}_far`, `${zone} wears its own painted stage (${tex})`);
      await h.lua(`${BS}.hint:Hide(); return 1`);
      await h.shot(`z88-05-battle-${zone}`, 300);
      await leave();
      await h.lua(`assert(PP_NS.Game.startRun(PP_NS.db, "${zone}", 8803)); PP_NS.UI.Show("battle"); return 1`);
      await h.adv(1500);
      const head = await h.lua(`return ${BS}.zoneText:GetText() or ""`);
      h.expect(head.includes(last), `the ${zone} last-stage header names ${last} (${head})`);
      if (zone === 'thousand_needles') {
        // The race: the pit crew have marked the starting line before the first move.
        const cell = await h.lua('return PP_NS.db.run.startCell or 0');
        h.expect(cell > 0, `the starting line is marked on turn one (${cell})`);
        await h.shot('z88-07-flats-starting-line', 300);
        await h.lua(`${BS}.hint:Hide(); return 1`);
        await h.shot(`z88-06-battle-${zone}-last`, 300);
        // The racers' floor: the Goblin Racer marks the line again as it enters.
        await h.lua(`while PP_NS.db.run and PP_NS.db.run.floor < 3 do ${KILL_FLOOR} end PP_NS.UI.Show("battle"); return 1`);
        await h.adv(2500);
        const racer = await h.lua('local r = PP_NS.db.run; return r and r.enemies[1] and r.enemies[1].key or ""');
        h.expect(/racer/.test(racer), `the last floor is the racers' (${racer})`);
        await h.shot('z88-08-flats-racers', 300);
      } else if (zone === 'stranglethorn') {
        await h.lua(`${BS}.hint:Hide(); return 1`);
        await h.shot(`z88-06-battle-${zone}-last`, 300);
        // The arena's third fight: Captain Keelhaul rolls his powder kegs onto the board as he enters.
        await h.lua(`while PP_NS.db.run and PP_NS.db.run.floor < 3 do ${KILL_FLOOR} end PP_NS.UI.Show("battle"); return 1`);
        await h.adv(2500);
        const bombs = await h.lua('local n = 0; for _, o in ipairs(PP_NS.db.run.board.cells or {}) do if type(o) == "table" and o.bomb then n = n + 1 end end return n');
        const boss = await h.lua('local r = PP_NS.db.run; for _, e in ipairs(r.enemies) do if e.boss then return e.key end end return ""');
        h.expect(boss === 'captain_keelhaul', `floor 3 is Captain Keelhaul's (${boss}, ${bombs} bombs)`);
        await h.shot('z88-09-arena-keelhaul-kegs', 300);
        await h.lua(`while PP_NS.db.run and PP_NS.db.run.floor < 4 do ${KILL_FLOOR} end PP_NS.UI.Show("battle"); return 1`);
        await h.adv(2500);
        await h.lua(`${BS}.hint:Hide(); return 1`);
        await h.shot('z88-10-arena-firallon', 300);
      } else {
        await h.lua(`${BS}.hint:Hide(); return 1`);
        await h.shot(`z88-06-battle-${zone}-last`, 300);
      }
      await leave();
    }
    // The Book: a zone recruit's place is named by its stage.
    await h.lua(`local ns = PP_NS; local p = ns.db.profile
      for _, k in ipairs({ "dun_garok_priest", "boulderfist_magus", "kurzen_headshrinker", "bloodsail_mage", "bloodfury_storm_witch", "xavian_hellcaller", "gravelsnout_surveyor" }) do
        local uid = ns.Profile.addCreature(p, k, 0); p.collection[uid].level = 20 end
      ns.UI.Refresh(); return 1`);
    h.expect(await h.evaluate("T.clickText('Book')"), 'Book opens');
    await h.adv(200);
    h.expect(await grabShown('book', 'detail'), 'the Book frame');
    await h.evaluate("T.clickText('By dungeon')");
    await h.adv(200);
    await h.lua('PP_SCREEN.book:Select("bloodsail_mage"); PP_SCREEN.book:ShowSelected(); return 1');
    await h.adv(200);
    await h.unhover();
    const places = await h.lua('return PP_SCREEN.book.detail.places:GetText() or ""');
    h.expect(/Stranglethorn Vale: Gurubashi Arena/.test(places), `the Bloodsail Mage's place names the arena (${places})`);
    await h.shot('z88-11-book-bloodsail-mage', 250);
    await h.lua('PP_SCREEN.book:Select("bloodfury_storm_witch"); PP_SCREEN.book:ShowSelected(); return 1');
    await h.adv(200);
    await h.shot('z88-12-book-storm-witch', 250);
  } catch (e) {
    console.log('EXCEPTION ' + e.stack);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
