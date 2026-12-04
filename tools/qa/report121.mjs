// #121: the problem report, the error notice and recovery from a save that will not load, through the real UI.
// In the spirit of oldsaves.mjs: a real save is written by the addon itself (PLAYER_LOGOUT -> SavedVariables text),
// deliberately corrupted, and loaded again. The saved data must never be lost: it is compared, serialized with sorted
// keys, at every step.
//  - floor:  a mid-run save the core throws on. The core repairs or drops everything a real save can get wrong (a run
//            with run.floor = 1.5 once threw and is now only abandoned), so the error is planted: an in-memory patch
//            (UNREADABLE) makes Save.migrate throw on a marker field the save carries. The addon's files are not
//            touched. The load fails and changes nothing; /pp check and a caught error while broken add nothing
//            but the self-check report; a /reload keeps it; Cancel keeps it; "Start a new game" keeps it, exactly, under
//            db.brokenSave.save (with the error and the time); later /reloads and a new run keep it; a second broken
//            save and a second start-over keep the first one nested inside.
//  - string: saved data that is not a table at all ("not a save"). It used to be replaced by a fresh game without a
//            word; now it is a load error like any other, /pp check leaves it, and a new game keeps it.
//  - errors: Widgets.Safe's errors go to PuzzlesPeonsDB.errors (the last five, repeats counted), a strip along the top
//            of the window says so once a session (for a few seconds of the window being open, so an error while it is
//            closed is announced when it opens), and /pp report lists them. The report box is multi-line and read-only.
//  - chat:   /pp help lists report and guide; /pp check ends by pointing at /pp report; /pp guide answers.
// Usage (repo root): node tools/qa/report121.mjs [name ...]   (no names = all). Exit status 1 if any check fails.
// A precondition guards the floor case: if the patch stops applying or the save loads anyway, the test fails loudly
// instead of passing without testing anything.
import { QA } from './lib.mjs';

// The planted core error: a save that carries qaUnreadable = true makes Save.migrate throw (QA patch, in memory only).
const UNREADABLE = ['Core/Save.lua', 'function Save.migrate(db)\n',
  'function Save.migrate(db)\n  if type(db) == "table" and db.qaUnreadable == true then error("QA: a save the core cannot read (planted)") end\n'];

const only = process.argv.slice(2).filter((a) => !a.startsWith('--'));
const results = [];
function scenario(name, what, fn) {
  if (only.length && !only.includes(name)) return;
  console.log(`== ${name}: ${what}`);
  const t0 = Date.now();
  const made = [];
  try {
    fn((n, opts) => { const qa = new QA(n, opts); made.push(qa); return qa; });
  } catch (e) {
    console.log(`  EXCEPTION in ${name}: ${e.stack}`);
    results.push({ name, checks: 1, failed: 1 });
  }
  for (const qa of made) {
    qa.harvest('scenario end');
    results.push({ name: qa.name, checks: qa.checks, failed: qa.failed });
    console.log(`  [${qa.name}] ${qa.checks - qa.failed}/${qa.checks} checks`);
  }
  console.log(`  ${((Date.now() - t0) / 1000).toFixed(1)} s`);
}

// Serializes a Lua value with sorted keys (type-tagged), so two equal tables give the same text.
// skip: top-level keys to leave out (the self-check's own report, which /pp check writes beside broken data).
const SER = `local function ser(v, skip)
  local t = type(v)
  if t == "string" then return string.format("%q", v) end
  if t == "number" then return "n" .. string.format("%.17g", v) end
  if t ~= "table" then return t .. ":" .. tostring(v) end
  local keys = {}
  for k in pairs(v) do if not (skip and skip[k]) then keys[#keys + 1] = k end end
  table.sort(keys, function(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return ta < tb end
    return a < b
  end)
  local out = {}
  for _, k in ipairs(keys) do out[#out + 1] = "[" .. ser(k) .. "]=" .. ser(v[k]) end
  return "{" .. table.concat(out, ",") .. "}"
end`;
const NO_CHECK = '{ selfCheck = true }';
const ser = (qa, expr, skip = 'nil') => qa.lua1(`${SER}\nreturn ser(${expr}, ${skip})`);
const SAVE = 'PuzzlesPeons';
const NOTICE = 'Something went wrong. /pp report has the details.';
const plain = (s) => String(s || '').replace(/\|c[0-9a-fA-F]{8}|\|r/g, '');
const notice = (qa) => qa.lua1('return PP_NS.ReportUI.NoticeShown()') === true;
const reportText = (qa) => qa.lua1('local p = PP_NS.ReportUI.Panel(); return p and p.edit:GetText() or ""') || '';
const loadError = (qa) => qa.lua1('return PP_NS.loadError');
const visible = (qa, expr) => qa.lua1(`local f = ${expr}; return f ~= nil and f:IsVisible() or false`) === true;
const chatSince = (qa, n) => qa.w.chat.slice(n).map((m) => plain(m.text));

// A save the addon wrote mid-run, then marked unreadable (qaUnreadable, see UNREADABLE) and written out again.
// Returns { text, serial }.
function makeFloorSave() {
  const qa = new QA('maker');
  qa.chooseStarter('kobold');
  qa.startDungeon('elwynn');
  qa.settle();
  const cells = qa.plan();
  if (cells) qa.drag(cells);
  qa.settle();
  qa.lua1('PuzzlesPeonsDB.qaUnreadable = true; return 1');
  qa.w.logout();
  const serial = ser(qa, 'PuzzlesPeonsDB');
  qa.harvest('maker');
  results.push({ name: 'maker', checks: qa.checks, failed: qa.failed });
  return { text: qa.store.get(SAVE), serial };
}

// /pp check while the save is broken: run it to the end (it is spread over timers).
function selfCheck(qa) {
  const n = qa.w.chat.length;
  qa.w.runSlash('/pp check');
  for (let i = 0; i < 400 && qa.lua1('return PP_NS.SelfCheck.IsRunning()'); i++) qa.advance(250);
  qa.check(qa.lua1('return PP_NS.SelfCheck.IsRunning()') === false, '/pp check finished');
  const lines = chatSince(qa, n);
  qa.check(/\/pp report/.test(lines[lines.length - 1] || ''), `/pp check's last chat line points at /pp report: "${lines[lines.length - 1]}"`);
  qa.w.clearErrors();   // the check's own probes (missing art, models) are not this test's errors
}

// The Home problem panel: text, both buttons. Returns true when it is up.
function problemPanel(qa, why) {
  if (!qa.shown()) qa.open();
  const up = qa.check(qa.screen() === 'home' && visible(qa, 'PP_PROBE.screens.home.problem'), `${why}: Home shows the problem panel (screen ${qa.screen()})`);
  qa.check(visible(qa, 'PP_PROBE.screens.home.problemReport'), `${why}: "Copy the error" is on the panel`);
  qa.check(visible(qa, 'PP_PROBE.screens.home.problemStart'), `${why}: "Start a new game" is on the panel`);
  qa.check(!visible(qa, 'PP_PROBE.screens.home.list'), `${why}: no dungeon list behind it`);
  return up;
}

// Opens the report from the problem panel and checks it; closes it again.
function reportFromPanel(qa, mustHave) {
  qa.mustClickText('Copy the error');
  qa.advance(100);
  qa.check(qa.lua1('return PP_NS.ReportUI.IsShown()') === true, 'Copy the error opens the problem report');
  const text = reportText(qa);
  for (const s of mustHave) qa.check(text.includes(s), `the report has "${s.slice(0, 60)}"`);
  qa.check(/^[\x09\x0a\x20-\x7e]*$/.test(text), 'the report is plain ASCII');
  qa.check(qa.lua1('local p = PP_NS.ReportUI.Panel(); return p.edit:IsMultiLine()') === true, 'the report box is a multi-line EditBox');
  // Read-only: typing into it puts the report back.
  qa.clickRegion('PP_NS.ReportUI.Panel().edit', 'the report box');
  qa.check(qa.lua1('return PP_NS.ReportUI.Panel().edit:HasFocus()') === true, 'a click puts the cursor in the report box');
  qa.w.typeText('xyz');
  qa.advance(50);
  qa.check(reportText(qa) === text, 'typing into the report box changes nothing');
  qa.mustClickText('Close');
  qa.advance(50);
  qa.check(qa.lua1('return PP_NS.ReportUI.IsShown()') === false, 'Close closes the report');
}

scenario('floor', 'a mid-run save the core throws on (a planted error): kept through a failed load, /reload, Cancel and a new game', (mk) => {
  const saved = makeFloorSave();
  const qa = mk('floor', { savedVariables: saved.text, mutate: [UNREADABLE] });
  const err = loadError(qa);
  // Precondition: this corruption must still fail the load, or the test proves nothing.
  if (!qa.check(typeof err === 'string' && err.length > 0, `precondition: the corrupted save fails to load (load error: ${err})`)) return;
  qa.check(qa.lua1('return PP_NS.db == nil'), 'no game is loaded');
  qa.check(ser(qa, 'PuzzlesPeonsDB') === saved.serial, 'the failed load left the saved data exactly as written');

  // While broken: a caught error and the self-check add nothing to the data but the self-check's own report.
  qa.lua1('PP_NS.Widgets.Safe(function() error("planted error while broken") end); return 1');
  qa.w.clearErrors();
  qa.check(qa.lua1('return PuzzlesPeonsDB.errors == nil'), 'an error while broken is not written into the broken save');
  selfCheck(qa);
  qa.check(ser(qa, 'PuzzlesPeonsDB', NO_CHECK) === saved.serial, '/pp check and a caught error while broken changed nothing else');
  const withCheck = ser(qa, 'PuzzlesPeonsDB');

  problemPanel(qa, 'broken');
  qa.check(notice(qa) && qa.w.findText(NOTICE).length > 0, `the window says "${NOTICE}"`);
  reportFromPanel(qa, ['Load error: ' + err.slice(0, 40), 'planted error while broken', 'Self-check:', 'Client:', 'Memory:']);
  qa.check(!notice(qa), 'opening the report clears the notice');

  // A /reload with no choice made: the stored text loads as the same data, still broken.
  qa.reload();
  qa.check(loadError(qa) === err, 'after a /reload the save still fails the same way');
  qa.check(ser(qa, 'PuzzlesPeonsDB') === withCheck, 'a /reload keeps the broken data exactly');
  qa.check(qa.lua1('return #PP_NS.ReportUI.Errors()') === 0, 'errors while broken are kept for the session only');

  // Start a new game: Cancel keeps everything.
  problemPanel(qa, 'after /reload');
  qa.mustClickText('Start a new game');
  qa.advance(50);
  qa.check(qa.lua1('return PP_NS.Widgets.ConfirmShown()') === true, 'Start a new game asks first');
  qa.check(qa.w.findText('Your old save is kept inside the new one').length > 0, 'the confirm says the old save is kept');
  qa.clickTopText('Cancel');
  qa.advance(50);
  qa.check(loadError(qa) === err && ser(qa, 'PuzzlesPeonsDB') === withCheck, 'Cancel changes nothing');

  // Accept: a new game, the old data kept by value under brokenSave.save.
  qa.mustClickText('Start a new game');
  qa.advance(50);
  qa.clickTopText('Start over');
  qa.advance(500);
  qa.check(loadError(qa) == null && qa.lua1('return PP_NS.db == PuzzlesPeonsDB'), 'a new game is loaded');
  qa.check(qa.screen() === 'starter', `the new game opens on the starter screen (got ${qa.screen()})`);
  qa.check(ser(qa, 'PuzzlesPeonsDB.brokenSave.save') === withCheck, 'the new save keeps the old data exactly, under brokenSave.save');
  qa.check(qa.lua1('return PuzzlesPeonsDB.brokenSave.error') === err, 'brokenSave.error is the load error');
  qa.check(typeof qa.lua1('return PuzzlesPeonsDB.brokenSave.time') === 'number', 'brokenSave.time is set');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.starter == nil and PuzzlesPeonsDB.run == nil'), 'the new game starts from nothing');
  qa.harvest('start over');

  // The same session plays on (ADDON_LOADED ran with no game): a starter, a run, a move. (chooseStarter opens the
  // window with /pp, which would close it, so it is closed first.)
  qa.lua1('PP_NS.UI.Close(); return 1');
  qa.chooseStarter('peon');
  qa.startDungeon('elwynn');
  qa.settle();
  const move = qa.plan();
  if (move) qa.drag(move);
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run ~= nil and PuzzlesPeonsDB.run.turn >= 1'), 'a run plays in the session that started over');
  qa.harvest('play after start over');

  // It survives /reloads and play, by value.
  qa.reload();
  qa.check(loadError(qa) == null, 'the new save loads after a /reload');
  qa.check(ser(qa, 'PuzzlesPeonsDB.brokenSave.save') === withCheck, 'a new run and a /reload keep the old data');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run ~= nil'), 'the new run is still there after the /reload');
  qa.open();
  qa.check(qa.w.findText('Kept broken save').length === 0, 'nothing about the old save on the game screens');
  const report = qa.lua1('return PP_NS.ReportUI.Text()');
  qa.check(report.includes('Kept broken save:'), 'the report mentions the kept save');

  // Broken again, and a second start-over: the first old save is nested inside the second.
  qa.lua1('PuzzlesPeonsDB.qaUnreadable = true; return 1');
  qa.reload();
  const err2 = loadError(qa);
  qa.check(typeof err2 === 'string', 'the second corrupted save fails to load too');
  const second = ser(qa, 'PuzzlesPeonsDB');
  qa.check(ser(qa, 'PuzzlesPeonsDB.brokenSave.save') === withCheck, 'a failed load leaves the kept save inside it as it was');
  problemPanel(qa, 'second');
  qa.mustClickText('Start a new game');
  qa.advance(50);
  qa.clickTopText('Start over');
  qa.advance(500);
  qa.check(ser(qa, 'PuzzlesPeonsDB.brokenSave.save') === second, 'the second start-over keeps the second save exactly');
  qa.check(ser(qa, 'PuzzlesPeonsDB.brokenSave.save.brokenSave.save') === withCheck, 'and the first one inside it');
  qa.reload();
  qa.check(loadError(qa) == null && ser(qa, 'PuzzlesPeonsDB.brokenSave.save.brokenSave.save') === withCheck, 'both survive a /reload');
});

for (const [name, lua, value] of [['string', '"not a save"', 'not a save'], ['number', '5', 5]]) {
  scenario(name, `saved data that is a ${name}, not a table, is kept and offered a new game`, (mk) => {
    const qa = mk(name, { savedVariables: `PuzzlesPeonsDB = ${lua}
` });
    const err = loadError(qa);
    qa.check(typeof err === 'string' && /not a table/.test(err), `a ${name} save is a load error (got ${err})`);
    qa.check(qa.lua1('return PuzzlesPeonsDB') === value, `the ${name} is left as it was`);
    selfCheck(qa);
    qa.check(qa.lua1('return PuzzlesPeonsDB') === value, '/pp check does not replace it');
    qa.lua1('PP_NS.Widgets.Safe(function() error("planted error while broken") end); return 1');
    qa.w.clearErrors();
    qa.check(qa.lua1('return PuzzlesPeonsDB') === value, 'a caught error does not touch it');
    qa.reload();
    qa.check(qa.lua1('return PuzzlesPeonsDB') === value, 'a /reload keeps it');
    problemPanel(qa, name);
    reportFromPanel(qa, ['not a table']);
    qa.mustClickText('Start a new game');
    qa.advance(50);
    qa.clickTopText('Start over');
    qa.advance(500);
    qa.check(qa.screen() === 'starter', `a new game (screen ${qa.screen()})`);
    qa.check(qa.lua1('return PuzzlesPeonsDB.brokenSave.save') === value, `the new save keeps the ${name}`);
    qa.reload();
    qa.check(qa.lua1('return PuzzlesPeonsDB.brokenSave.save') === value, 'and keeps it after a /reload');
  });
}

// #130: a saved run whose repair throws costs only that run. The core error is planted (RUN_THROWS: Run.validate throws on
// a marker the run carries); the save loads, the run is closed as corrupt, and the error reaches the log and the report.
const RUN_THROWS = ['Core/Run.lua', 'function Run.validate(run)\n',
  'function Run.validate(run)\n  if type(run) == "table" and run.qaThrow == true then error("QA: a run repair that throws (planted)") end\n'];
scenario('runDropped', 'a saved run whose repair throws: the save loads without it, and the error is in /pp report', (mk) => {
  const maker = mk('runDropped-maker');
  maker.chooseStarter('kobold');
  maker.startDungeon('elwynn');
  maker.settle();
  maker.lua1('PuzzlesPeonsDB.run.qaThrow = true; return 1');
  maker.w.logout();
  const qa = mk('runDropped', { savedVariables: maker.store.get(SAVE), mutate: [RUN_THROWS] });
  qa.check(loadError(qa) == null && qa.lua1('return PP_NS.db ~= nil and PP_NS.db.profile.starter') === 'kobold', 'the save loads, profile and all');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run == nil and PuzzlesPeonsDB.lastResult ~= nil and PuzzlesPeonsDB.lastResult.corrupt == true'), 'the run is closed as corrupt');
  const logged = qa.lua1('local e = PuzzlesPeonsDB.errors; return e and e[1] and e[1].msg or ""') || '';
  qa.check(/could not be read/.test(logged) && /planted/.test(logged), `the error is in the error log (${logged})`);
  qa.open();
  qa.check(notice(qa), 'the notice strip says something went wrong');
  qa.check(/could not be read/.test(qa.lua1('return PP_NS.ReportUI.Text()') || ''), '/pp report lists it');
  qa.w.clearErrors();
});

scenario('errors', 'caught errors: kept (last five), one notice a session, listed in /pp report', (mk) => {
  const qa = mk('errors');
  qa.chooseStarter('kobold');
  qa.check(!notice(qa), 'no notice before any error');
  const plant = (msg) => { qa.lua1(`PP_NS.Widgets.Safe(function() error("${msg}") end); return 1`); qa.w.clearErrors(); };
  plant('planted one');
  qa.check(notice(qa) && qa.w.findText(NOTICE).length > 0, 'the first error puts the notice at the top of the window');
  qa.check(qa.lua1('local f = PP_NS.UI.frame; return f.status:GetText() or ""') === '', 'the title bar status is left alone');
  qa.check(qa.lua1('return #PuzzlesPeonsDB.errors') === 1, 'the error is saved');
  plant('planted one');
  qa.check(qa.lua1('return #PuzzlesPeonsDB.errors') === 1 && qa.lua1('return PuzzlesPeonsDB.errors[1].count') === 2, 'a repeat counts up');
  for (let i = 2; i <= 8; i++) plant(`planted ${i}`);
  qa.check(qa.lua1('return #PuzzlesPeonsDB.errors') === 5, 'only the last five are kept');
  qa.check(/planted 8/.test(qa.lua1('return PuzzlesPeonsDB.errors[5].msg')) && /planted 4/.test(qa.lua1('return PuzzlesPeonsDB.errors[1].msg')), 'oldest first, newest last');
  // /pp report, from chat, with the window closed.
  qa.lua1('PP_NS.UI.Close(); return 1');
  qa.w.runSlash('/pp report');
  qa.advance(200);
  qa.check(qa.shown() && qa.lua1('return PP_NS.ReportUI.IsShown()') === true, '/pp report opens the window with the report on top');
  qa.check(qa.w.findText('Copy this and send it with a short note').length > 0, 'the report says what to do with it');
  const text = reportText(qa);
  qa.check(text.includes('planted 8') && text.includes('planted 4') && !text.includes('planted 3'), 'the report lists the five kept errors');
  qa.check(!notice(qa), 'the report clears the notice');
  plant('planted 9');
  qa.check(!notice(qa), 'the notice shows once a session');
  // A report taller than its box: five long errors and a finished self-check. The box scrolls and clamps at both ends.
  qa.lua1('PP_NS.ReportUI.Hide(); return 1');
  const long = 'Interface/AddOns/PuzzlesPeons/UI/Screens/Battle/Stage.lua:677: attempt to index a nil value' + ' and more text'.repeat(12);
  for (let i = 1; i <= 5; i++) plant(`long ${i} ${long}`);
  selfCheck(qa);
  qa.w.runSlash('/pp report');
  qa.advance(100);
  const max = qa.lua1('return PP_NS.ReportUI.Panel():MaxScroll()');
  qa.check(max > 0, `the long report scrolls (range ${max})`);
  const scrollY = () => qa.lua1('return PP_NS.ReportUI.Panel().scroll:GetVerticalScroll()');
  qa.check(scrollY() === 0, 'it opens at the top');
  qa.wheel('PP_NS.ReportUI.Panel().edit', -1, 2);
  const mid = scrollY();
  qa.check(mid > 0 && mid < max, `the wheel scrolls it (${mid} of ${max})`);
  qa.wheel('PP_NS.ReportUI.Panel().edit', -1, 200);
  qa.check(Math.abs(scrollY() - max) < 0.01, `it stops at the end (${scrollY()} of ${max})`);
  qa.check(qa.lua1('return PP_NS.ReportUI.Panel().thumb:IsShown()') === true, 'the scroll thumb shows');
  qa.wheel('PP_NS.ReportUI.Panel().edit', 1, 200);
  qa.check(scrollY() === 0, 'and at the top');
  qa.check(/\n  build: \d+ ok/.test(reportText(qa)),'the self-check summary lists each category');
  qa.check(/Self-check: .*finished/.test(reportText(qa)), 'the report has the finished self-check');
  // Over everything: in a battle (its effects sit high) the report is still on top.
  qa.lua1('PP_NS.ReportUI.Hide(); return 1');
  qa.startDungeon('elwynn');
  qa.w.runSlash('/pp report');
  qa.advance(100);
  const above = qa.lua1(`local cover = PP_NS.ReportUI.Panel(); local top = 0
    local queue, head, n = { PP_NS.UI.frame.content }, 1, 0
    while head <= #queue and n < 20000 do
      local f = queue[head]
      head, n = head + 1, n + 1
      if f ~= cover then
        -- pcall: one frame in the battle's tree throws on method calls in the emulator; it is skipped.
        pcall(function()
          if f ~= PP_NS.UI.frame.content and f:IsVisible() and f:GetFrameLevel() > top then top = f:GetFrameLevel() end
          local kids = { f:GetChildren() }
          for i = 1, #kids do queue[#queue + 1] = kids[i] end
        end)
      end
    end
    return tostring(cover:GetFrameLevel()) .. " " .. tostring(top)`);
  const [lvl, top] = String(above).split(' ').map(Number);
  qa.check(lvl > top, `in a battle the report sits above everything else in the window (${lvl} over ${top})`);
  // Above the pages that are not up here: the away page (+31) and the battle's effects while they play (+60, +70).
  const rel = qa.lua1('return PP_NS.ReportUI.Panel():GetFrameLevel() - PP_NS.UI.frame.content:GetFrameLevel()');
  qa.check(rel > 31 && rel > 70 + 1, `the report is above the away page and the battle's effects (content +${rel})`);
  // Closing the window closes the report for good.
  qa.lua1('PP_NS.UI.Close(); return 1');
  qa.open();
  qa.check(qa.lua1('return PP_NS.ReportUI.IsShown()') === false, 'the report does not come back with the window');
  qa.reload();
  qa.check(qa.lua1('return #PuzzlesPeonsDB.errors') === 5, 'the errors survive a /reload');
  // A new session: an error while the window is closed is announced when it opens, then goes by itself.
  qa.lua1('PP_NS.UI.Close(); return 1');
  plant('planted 10');
  qa.check(!notice(qa), 'no notice while the window is closed');
  qa.advance(20000);
  qa.open();
  qa.check(notice(qa), 'a new session gets the notice, when the window opens');
  qa.advance(4000);
  qa.check(notice(qa), 'it stays a few seconds');
  qa.advance(6000);
  qa.check(!notice(qa), 'then goes by itself');
  qa.checkIdle('after the notice');
});

scenario('chat', '/pp help, /pp guide and /pp report from chat', (mk) => {
  const qa = mk('chat');
  let n = qa.w.chat.length;
  qa.w.runSlash('/pp help');
  const help = chatSince(qa, n).join('\n');
  qa.check(/\/pp report/.test(help) && /\/pp guide/.test(help), '/pp help lists report and guide');
  n = qa.w.chat.length;
  qa.w.runSlash('/pp guide');
  qa.advance(100);
  const helpReady = qa.lua1('return PP_NS.Screens.help ~= nil and type(PP_NS.Screens.help.create) == "function"');
  if (helpReady) qa.check((qa.screen() === 'help' || qa.screen() === 'starterHelp'), `/pp guide opens How to play (starterHelp before a squad is chosen, #119) (got ${qa.screen()})`);
  else qa.check(chatSince(qa, n).some((l) => /How to play/.test(l)), '/pp guide says How to play is not in this build yet');
});

const failed = results.reduce((a, r) => a + r.failed, 0);
const checks = results.reduce((a, r) => a + r.checks, 0);
console.log(`\n#121 report: ${checks - failed}/${checks} checks passed${failed ? `, ${failed} FAILED` : ''}`);
process.exit(failed ? 1 : 0);
