// #111: notices that wait their turn, and the battle's supply counts, through the real UI.
//  - held: Candle toasts earned while the away page or the Innkeeper's Ledger is open are held, a toast already up
//    steps aside when the page opens, and every held toast plays after the pages close (none is dropped).
//  - results: the Results screen's Candle line is not repeated by a toast, once per result; Candles from WoW paid in the
//    same moment, or later while the screen is up, still toast.
//  - supplies: each battle supply shows how many of its kind the run has left; a used one shows none.
// Usage (repo root): node tools/qa/notices111.mjs [name ...]      (no names = all). Exit status 1 if any check fails.
import { QA } from './lib.mjs';

const only = process.argv.slice(2).filter((a) => !a.startsWith('--'));
const results = [];
function scenario(name, what, fn) {
  if (only.length && !only.includes(name)) return;
  console.log(`== ${name}: ${what}`);
  const t0 = Date.now();
  let qa = null;
  try {
    fn((opts) => (qa = new QA(name, opts)));
  } catch (e) {
    console.log(`  EXCEPTION in ${name}: ${e.stack}`);
    if (qa) { qa.checks++; qa.failed++; } else results.push({ name, checks: 1, failed: 1 });
  }
  if (qa) {
    qa.harvest('scenario end');
    results.push({ name, checks: qa.checks, failed: qa.failed });
    console.log(`  ${qa.checks - qa.failed}/${qa.checks} checks, ${((Date.now() - t0) / 1000).toFixed(1)} s`);
  }
}

const LEDGER_T0 = Date.UTC(2026, 10, 10) / 1000 + 18 * 3600;   // as scenarios.mjs: a day outside every holiday
const plain = (s) => String(s || '').replace(/\|c[0-9a-fA-F]{8}|\|r/g, '').replace(/\|T[^|]*\|t ?/g, '');
// The toast on screen ({ shown, title, text, kind, queued }); kind is "candle", "cap", "feat" or "news".
const toast = (qa) => {
  const s = qa.lua1(`local s = PP_NS.Toasts.State(); local c = s.current
    local vis = s.frame ~= nil and s.frame:IsVisible() and c ~= nil
    local kind = c and (c.feat and "feat" or c.news and "news" or c.cap and "cap" or "candle") or ""
    return (vis and "1" or "0") .. "|" .. (c and c.title or "") .. "|" .. (c and c.text or "") .. "|" .. kind .. "|" .. s.queued`);
  const [shown, title, text, kind, queued] = s.split('|');
  return { shown: shown === '1', title, text, kind, queued: Number(queued) };
};
const unseen = (qa) => qa.lua1('return #PP_NS.Economy.unseen(PuzzlesPeonsDB)');
const balance = (qa) => qa.lua1('local e = PuzzlesPeonsDB.profile.economy; return e and e.balance or 0');
// Advances in steps and lists every distinct toast that showed ("title / text").
function watch(qa, ms, step = 100) {
  const seen = [];
  for (let t = 0; t < ms; t += step) {
    const s = toast(qa);
    if (s.shown) {
      const label = `${s.title} / ${s.text}`;
      if (seen[seen.length - 1] !== label) seen.push(label);
    }
    qa.advance(step);
  }
  return seen;
}
// Plays every waiting toast to its end; returns what showed.
function drain(qa, maxMs = 40000) {
  const seen = [];
  for (let t = 0; t < maxMs; t += 200) {
    const s = toast(qa);
    if (s.shown) { const l = `${s.title} / ${s.text}`; if (seen[seen.length - 1] !== l) seen.push(l); }
    if (!s.shown && s.queued === 0 && unseen(qa) === 0) return seen;
    qa.advance(200);
  }
  return seen;
}
const boss = (qa, id, name) => { qa.w.setInstance('party'); qa.w.killBoss(id, name, { level: 21 }); qa.w.setInstance(null); };

// ---------------------------------------------------------------------------------------------------------------
scenario('held', 'toasts wait for the away page and then the Ledger, a toast already up steps aside, and all of them play after', (make) => {
  const qa = make({ seed: 11101, serverTime: LEDGER_T0, ledger: true, away: true });
  qa.chooseStarter('kobold');
  qa.esc();
  // A veteran's save as an update finds it (as scenarios.mjs's awayScenario): the away page is due, then the Ledger.
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    for _, k in ipairs({ "elwynn", "westfall", "deadmines", "shadowfang" }) do p.dungeons[k] = { unlocked = true, clears = 6 } end
    p.dungeons.ragefire = { unlocked = true, clears = 0 }
    p.feats = { first_win = true }
    p.nextRunId = 40
    p.tutorial.drag = true; p.tutorial.helperHint = true
    for k in pairs(p.tutorial) do if k:find("^away_") then p.tutorial[k] = nil end end
    PP_PROBE.setLevels(20)
    return 1`);
  qa.w.setPlayer({ level: 20 });
  drain(qa);

  // A boss with the window closed: the toast is up at the top of the screen when the window opens.
  boss(qa, 1144, 'Edwin VanCleef');
  qa.advance(700);
  let s = toast(qa);
  qa.check(s.shown && s.text === 'Dungeon boss: Edwin VanCleef', `the first toast is up with the window closed (${JSON.stringify(s)})`);
  qa.open();
  qa.advance(200);
  qa.check(qa.lua1('return PP_NS.AwayUI.IsShown()') === true, 'the away page opens');
  s = toast(qa);
  qa.check(!s.shown && s.queued === 1, `the toast that was up steps aside and waits (${JSON.stringify(s)})`);
  qa.check(qa.lua1('return PP_NS.Toasts.Blocked()') === 'page', `the page holds the toasts (${qa.lua1('return tostring(PP_NS.Toasts.Blocked())')})`);

  // A second boss while the page is open: paid now, no toast while the page is up.
  const before = balance(qa);
  boss(qa, 1145, 'Cookie');
  qa.check(balance(qa) === before + 1, `the Candle is paid at once (${before} -> ${balance(qa)})`);
  let leaked = watch(qa, 4000);
  qa.check(leaked.length === 0, `no toast while the away page is open (${JSON.stringify(leaked)})`);

  // Continue: the Ledger stamps and opens straight away. Still nothing.
  qa.clickRegion('PP_NS.AwayUI.frame.panel.ok', 'Continue');
  qa.check(qa.lua1('return PP_NS.LedgerUI.IsShown()') === true, 'the Ledger opens after the away page');
  qa.check(qa.lua1('return PP_NS.Toasts.Blocked()') === 'page', 'the Ledger holds the toasts too');
  leaked = watch(qa, 3000);
  qa.check(leaked.length === 0, `no toast while the Ledger is open (${JSON.stringify(leaked)})`);
  boss(qa, 1146, 'Mr. Smite');
  leaked = watch(qa, 1500);
  qa.check(leaked.length === 0, `a Candle earned with the Ledger open waits too (${JSON.stringify(leaked)})`);

  // Close the Ledger: every held toast plays, oldest first, beside the window.
  if (qa.lua1('return PP_NS.LedgerUI.IsShown()')) qa.clickRegion('PP_NS.LedgerUI.frame.panel', 'the ledger');
  if (qa.lua1('return PP_NS.LedgerUI.IsShown()')) qa.clickRegion('PP_NS.LedgerUI.frame.panel.ok', 'Continue');
  qa.check(qa.lua1('return PP_NS.LedgerUI.IsShown()') === false && qa.screen() === 'home', 'the Ledger closes onto Home');
  const played = drain(qa);
  qa.check(played[0] === '+1 Candle / Dungeon boss: Edwin VanCleef', `the toast that stepped aside plays first (${JSON.stringify(played)})`);
  qa.check(played.slice(1).join(' ; ') === '+2 Candles / Dungeon bosses', `then the two earned behind the pages, as one (${JSON.stringify(played)})`);
  qa.check(unseen(qa) === 0 && toast(qa).queued === 0, 'nothing is left waiting');

  // Settings' "What's new" opens the page by hand; it holds a toast the same way.
  qa.mustClickText('Settings'); qa.advance(200);
  qa.clickRegion('PP_PROBE.screens.settings.away', "What's new");
  qa.advance(200);
  qa.check(qa.lua1('return PP_NS.AwayUI.IsShown()') === true, "What's new opens the page");
  boss(qa, 1147, 'Captain Greenskin');
  leaked = watch(qa, 2500);
  qa.check(leaked.length === 0, `no toast over the page from Settings (${JSON.stringify(leaked)})`);
  qa.clickRegion('PP_NS.AwayUI.frame.panel.ok', 'Continue');
  const after = watch(qa, 2500);
  qa.check(after[0] === '+1 Candle / Dungeon boss: Captain Greenskin', `it plays once the page closes (${JSON.stringify(after)})`);
  drain(qa);

  // With the window closed the pages hold nothing (their frames keep their own shown flag inside a hidden window).
  qa.mustClickText('Settings'); qa.advance(200);
  qa.clickRegion('PP_PROBE.screens.settings.away', "What's new");
  qa.advance(200);
  qa.esc(); qa.esc();
  qa.check(qa.shown() === false, 'the window is closed');
  boss(qa, 1148, 'Gilnid');
  const closed = watch(qa, 1500);
  qa.check(closed[0] === '+1 Candle / Dungeon boss: Gilnid', `with the window closed the toast shows at once (${JSON.stringify(closed)})`);
  drain(qa);
});

// ---------------------------------------------------------------------------------------------------------------
// A won run, finished from a one-move set-up (the last floor, one enemy at 1 HP, the tutorial board and path), through
// a real drag. `during` runs while the winning move resolves, after the commit and before the Results screen.
function winRun(qa, during) {
  qa.lua1(`local ns = PP_NS
    local e = ns.db.profile.economy; if e and e.keys then e.keys.daily = nil end   -- the day's first win pays again
    ns.Game.startRun(ns.db, "elwynn", 77)
    local run = ns.db.run
    run.floor = run.floors
    ns.Run.spawnFloor(run, ns.RNG.new(5), {}, false)
    local first = true
    for _, en in ipairs(run.enemies) do
      if first then en.hp, en.def, en.status, en.recruit, first = 1, 0, {}, nil, false else en.dead, en.hp = true, 0 end
    end
    run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
    ns.UI.Show("battle"); return 1`);
  qa.advance(1500);
  const path = qa.lua1('return table.concat(PP_NS.Dungeons.elwynn.tutorial.path, ",")').split(',').map(Number);
  qa.drag(path);
  if (during) during();
  for (let t = 0; t < 30000 && qa.screen() !== 'results'; t += 100) qa.advance(100);
  const won = qa.screen() === 'results' && qa.lua1('return PuzzlesPeonsDB.lastResult.result') === 'victory';
  qa.check(won, `the run is won (${qa.screen()})`);
  const line = plain(qa.lua1('local b = PP_PROBE.screens.results.candlesBox; return b:IsShown() and b.text:GetText() or ""'));
  return { won, line, total: qa.lua1('local c = PuzzlesPeonsDB.lastResult.currency; return c and c.total or 0') };
}

scenario('results', "the Results screen's Candle line is not repeated by a toast (once per result); Candles from WoW in the same moment or later still toast", (make) => {
  const qa = make({ seed: 11102 });
  qa.chooseStarter('kobold');
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    p.dungeons.elwynn = { unlocked = true, clears = 3 }; PP_NS.Stages.markCleared(p.dungeons.elwynn, "elwynn")
    p.tutorial.drag = true; p.tutorial.helperHint = true
    PP_PROBE.setLevels(20); return 1`);
  qa.w.setPlayer({ level: 20 });
  qa.clickText('Dungeons'); qa.advance(200);
  drain(qa);

  // The run alone: its Candles are on the Results screen and nowhere else.
  let r = winRun(qa);
  qa.check(r.total > 0 && /^\+\d+ Candles?:/.test(r.line), `the Results screen lists the run's Candles (${r.total}: ${r.line})`);
  let seen = watch(qa, 5000).filter((l) => /Candle/.test(l.split(' / ')[0]));
  qa.check(seen.length === 0, `no Candle toast repeats the line (${JSON.stringify(seen)})`);
  qa.check(unseen(qa) === 0, 'the run\'s Candles count as told');
  // A WoW boss while the same Results screen is up: its toast plays (the run's share came off once).
  boss(qa, 1150, 'Rhahk\'Zor');
  seen = watch(qa, 2500);
  qa.check(seen[0] === '+1 Candle / Dungeon boss: Rhahk\'Zor', `a later Candle from WoW still toasts (${JSON.stringify(seen)})`);
  drain(qa);
  qa.leaveResults('Continue');

  // A WoW boss paid while the winning move resolves: one batch with the run's Candles. Only the WoW share toasts.
  r = winRun(qa, () => {
    qa.check(qa.battleBusy() === true, 'the winning move is resolving');
    boss(qa, 1151, 'Sneed');
  });
  qa.check(r.total > 0 && /^\+\d+ Candles?:/.test(r.line), `the Results screen lists the run's Candles (${r.total}: ${r.line})`);
  seen = watch(qa, 5000).filter((l) => /Candle/.test(l.split(' / ')[0]));
  qa.check(seen.length === 1 && seen[0] === '+1 Candle / From playing WoW', `one toast, for the WoW Candle only (${JSON.stringify(seen)})`);
  drain(qa);
  qa.leaveResults('Continue');

  // Toasts off: nothing shows and the run's Candles are not held for later either.
  qa.lua1('PuzzlesPeonsDB.settings.toasts = false; return 1');
  r = winRun(qa);
  seen = watch(qa, 3000);
  qa.check(seen.filter((l) => /Candle/.test(l)).length === 0, `with toasts off nothing shows (${JSON.stringify(seen)})`);
  qa.check(unseen(qa) === 0, 'and nothing is held for later');

  // A /reload on that Results screen, toasts back on: the run's Candles were told already, so a WoW raid boss paying at
  // least the run's share still toasts in full (nothing is taken off it for a result that was already told).
  qa.lua1('PuzzlesPeonsDB.settings.toasts = true; return 1');
  qa.reload();
  qa.open();
  qa.advance(600);
  qa.check(qa.screen() === 'results', `the window reopens on Results (${qa.screen()})`);
  qa.check(r.total > 0 && r.total <= 2, `the run's own share is no more than the raid boss pays (${r.total})`);
  qa.w.setPlayer({ level: 20 });
  qa.w.setInstance('raid'); qa.w.killBoss(3001, 'Onyxia', { level: -1, size: 40 }); qa.w.setInstance(null);
  seen = watch(qa, 2500);
  qa.check(seen[0] === '+2 Candles / Raid boss: Onyxia', `the WoW Candles toast in full (${JSON.stringify(seen)})`);
  drain(qa);
  qa.leaveResults('Continue');
});

// ---------------------------------------------------------------------------------------------------------------
scenario('supplies', "each battle supply shows how many of its kind the run has left, and a used one shows none", (make) => {
  const qa = make({ seed: 11103 });
  qa.chooseStarter('kobold');
  qa.lua1(`local ns = PP_NS; local p = PuzzlesPeonsDB.profile
    p.dungeons.elwynn = { unlocked = true, clears = 3 }; ns.Stages.markCleared(p.dungeons.elwynn, "elwynn")
    p.tutorial.drag = true; p.tutorial.helperHint = true
    PP_PROBE.setLevels(20)
    ns.Game.startRun(ns.db, "elwynn", 77)
    ns.db.run.supplies = { { key = "minor_healing_potion", used = false }, { key = "frost_oil", used = false },
      { key = "minor_healing_potion", used = false } }
    ns.UI.Show("battle"); return 1`);
  qa.advance(1500);
  const B = 'PP_NS.Screens.battle._state().supplyBtns';
  const counts = () => qa.lua1(`local o = {} for i, b in ipairs(${B}) do o[i] = b:IsShown() and (b.count:GetText() or "") or "-" end return table.concat(o, ",")`);
  qa.check(counts() === '2,1,2', `two potions read 2 each and the oil 1 (${counts()})`);
  qa.check(qa.lua1(`local b = ${B}[1]; local l, r, t, bt = b:GetLeft(), b:GetRight(), b:GetTop(), b:GetBottom()
    local c = b.count; return c:GetLeft() >= l - 0.5 and c:GetRight() <= r + 0.5 and c:GetBottom() >= bt - 0.5 and c:GetTop() <= t + 0.5`) === true,
    'the number sits inside its icon');
  qa.clickRegion(`${B}[1]`, 'the first potion');
  for (let t = 0; t < 8000 && qa.battleBusy(); t += 100) qa.advance(100);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.supplies[1].used') === true, 'the first potion is used');
  qa.check(counts() === ',1,1', `the used potion shows no number and its twin reads 1 (${counts()})`);
});

let failed = 0;
console.log('\n== toasts111');
for (const r of results) {
  failed += r.failed;
  console.log(`  ${r.failed ? 'FAIL' : 'ok  '} ${r.name.padEnd(10)} ${r.checks - r.failed}/${r.checks}`);
}
const ok = results.length > 0 && failed === 0;
console.log(ok ? '\nALL PASSED' : '\nFAILED');
process.exit(ok ? 0 : 1);
