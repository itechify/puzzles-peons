// #121 screenshots: the problem report, the error notice and the broken-save Home, in the browser emulator.
// Usage (repo root): node tools/qa/shots_report.mjs [outDir] [--scale=1|0.64]   (default _scratch/shots/report, scale 1)
// Shots (prefixed with the scale):
//   notice       Home after a caught error: the status line names /pp report
//   report       /pp report: the panel over Home, scrolled to the top
//   report-end   the same, wheeled to the end (five errors make it taller than its box)
//   broken       Home for a save that will not load (saved data that is not a table): the problem panel
//   broken-report  "Copy the error" over it
//   broken-confirm "Start a new game"'s question
//   after        the starter screen once the new game has begun
// On a build before #121 the broken save loads as a fresh game (those builds replace saved data that is not a table),
// so the broken shots fail there; the notice and report shots are skipped.
// The page wraps EditBox text as the client does (the emulator does not), for the report's long lines.
import { launch } from './shots_harness.mjs';

const argv = process.argv.slice(2);
const flag = (n, d) => { const f = argv.find((a) => a.startsWith(`--${n}=`)); return f ? f.split('=')[1] : d; };
const scale = Number(flag('scale', '1'));
const outDir = argv.find((a) => !a.startsWith('--')) || '_scratch/shots/report';
const tag = scale === 1 ? '1.0' : String(scale);
const h = await launch(outDir, 'report-' + Date.now(), { scale });
const GRAB = `
  local function find(f) local i = 1 while true do local n, v = debug.getupvalue(f, i); if not n then break end; if n == "ns" then return v end; i = i + 1 end end
  local UI = select(2, debug.getupvalue(SlashCmdList.PUZZLESPEONS, 2))
  for k, v in pairs(UI) do if type(v) == "function" then local ns = find(v); if ns then PP_NS = ns; break end end end
  return PP_NS ~= nil`;
const shot = (name) => h.shot(`${tag}-${name}`, 300);
try {
  // The client wraps a multi-line EditBox at its width; the emulator draws every EditBox unwrapped (white-space: pre).
  // On this page only, wrap them as the client does, at the line height the emulator gives FontStrings (the font size).
  await h.evaluate(`(() => { const s = document.createElement('style'); s.textContent = '.emu-editbox { white-space: pre-wrap !important; line-height: 1 !important; }'; document.head.appendChild(s); return true; })()`);
  await h.start('peon');
  const has121 = await h.lua('return PP_NS.ReportUI ~= nil and PP_NS.ReportUI.Show ~= nil');
  if (has121) {
    await h.lua('PP_NS.Widgets.Safe(function() error("Interface/AddOns/PuzzlesPeons/UI/Example.lua:42: attempt to index a nil value") end); return 1');
    await h.evaluate('T.w().clearErrors(); true');
    await h.repaint('home');
    await shot('notice');
    // Four more, long, so the report is taller than its box.
    await h.lua(`for i = 1, 4 do PP_NS.Widgets.Safe(function() error("Interface/AddOns/PuzzlesPeons/UI/Screens/Battle/Stage.lua:" .. (600 + i) .. ": attempt to compare number with nil while the board was settling after a long combo chain, ") end) end return 1`);
    await h.evaluate('T.w().clearErrors(); true');
    // A finished self-check adds its summary, as a player's report would have it.
    await h.evaluate("T.w().runSlash('/pp check'); true");
    await h.advUntil('return not PP_NS.SelfCheck.IsRunning()', 120000, 500);
    await h.evaluate('T.w().clearErrors(); true');   // the check's own probes of missing art are not errors here
    await h.evaluate("T.w().runSlash('/pp report'); T.w().advance(100); true");
    await shot('report');
    await h.wheel('PP_NS.ReportUI.Panel().edit', -1, 20);
    const sc = await h.lua('local p = PP_NS.ReportUI.Panel(); return string.format("%d/%d", p.scroll:GetVerticalScroll(), p:MaxScroll())');
    console.log('report scroll ' + sc + ' ' + await h.lua('local p = PP_NS.ReportUI.Panel(); return string.format("edit %s scroll %s text %d measure %s x %s", tostring(p.edit:GetHeight()), tostring(p.scroll:GetHeight()), #p.edit:GetText(), tostring(p.measure:GetStringHeight()), tostring(p.measure:GetWidth()))'));
    const [at, end] = sc.split('/').map(Number);
    h.expect(end > 0 && at === end, 'the wheel scrolls the report to its end (' + sc + ')');
    await shot('report-end');
    await h.lua('PP_NS.ReportUI.Hide(); return 1');
  }
  // Saved data that is not a table, written out by /reload and read back. (A mid-run save with run.floor = 1.5 used to
  // fail here; the core now abandons only that run, and repairs whatever else a real save can get wrong.)
  await h.lua(`PuzzlesPeonsDB = "not a save"
    return 1`);
  await h.evaluate('T.w().reload(); true');
  await h.sleep(500);
  h.expect(await h.lua(GRAB), 'namespace grabbed after /reload');
  h.expect(typeof (await h.lua('return PP_NS.loadError')) === 'string', 'the corrupted save fails to load');
  await h.evaluate("T.w().runSlash('/pp'); T.w().advance(400); true");
  await shot('broken');
  if (has121) {
    await h.click('PP_NS.HomeUI.frame.problemReport');
    await shot('broken-report');
    await h.lua('PP_NS.ReportUI.Hide(); return 1');
    await h.click('PP_NS.HomeUI.frame.problemStart');
    await shot('broken-confirm');
    await h.evaluate("T.clickText('Start over'); T.w().advance(800); true");
    h.expect(await h.lua('return PP_NS.loadError == nil and PuzzlesPeonsDB.brokenSave ~= nil'), 'a new game with the old save kept');
    await shot('after');
  }
  process.exit(await h.close() ? 1 : 0);
} catch (e) { h.kill(); throw e; }
