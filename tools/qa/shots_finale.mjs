// #120: the finale after Blackrock Depths and the release notes on the What's new page.
//  Checks (QA worlds, no browser):
//   - unfinished: a save that has not cleared the chain sees no finale; Show() by hand (Help's Credits) is the credits page
//     only and marks nothing.
//   - open: a finished save sees the finale once on its next open, before the away page and the Ledger; the page fits at
//     both scales; a toast waits while it is open and plays after; Keep playing hands over to the away page (with the
//     release notes) or the Ledger; after a /reload it does not show again.
//   - continue: the win that clears the chain (the flag cleared before Continue) opens the finale on Continue.
//  Shots (browser harness, AUTO left on as players have it): the finale, the away page after it, and the credits page,
//  at UI scale 1.0 and 0.64, into _scratch/shots/finale/.
// Usage (repo root): node tools/qa/shots_finale.mjs [--checks-only | --shots-only] [--saves=<dir>]
//   --saves: the folder with kobold_s1_end.lua and kobold_s1_shadowfang.lua and their .time files (a review 2 dump).
// Exit status 1 if any check fails.
import fs from 'node:fs';
import path from 'node:path';
import { QA } from './lib.mjs';
import { open, REPO, plain } from './review78_lib.mjs';

const flag = (n) => process.argv.find((a) => a === `--${n}` || a.startsWith(`--${n}=`));
const flagVal = (n, d) => { const f = flag(n); return f && f.includes('=') ? f.split('=').slice(1).join('=') : d; };
const SAVES = path.resolve(flagVal('saves', path.join(REPO, '..', 't3-91bb02bf-638115ffd38b9c8a', '_scratch', 'r2', 'dump')));
const OUT = path.join(REPO, '_scratch', 'shots', 'finale');

const save = (name) => {
  const sv = fs.readFileSync(path.join(SAVES, `${name}.lua`), 'utf8');
  const time = Number(fs.readFileSync(path.join(SAVES, `${name}.time`), 'utf8').trim().split(/\s+/)[0]);
  return { sv, time };
};

const results = [];
const ONLY = process.argv.slice(2).filter((a) => !a.startsWith('--'));
function scenario(name, what, fn) {
  if (ONLY.length && !ONLY.includes(name)) return;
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

const F = 'PP_NS.FinaleUI.frame';
const finaleShown = (qa) => qa.lua1('return PP_NS.FinaleUI.IsShown()') === true;
const awayShown = (qa) => qa.lua1('return PP_NS.AwayUI.IsShown()') === true;
const ledgerShown = (qa) => qa.lua1('return PP_NS.LedgerUI.IsShown()') === true;
const toastUp = (qa) => qa.lua1('local s = PP_NS.Toasts.State(); return s.frame ~= nil and s.frame:IsVisible() and s.current ~= nil') === true;
const boss = (qa, id, name) => { qa.w.setInstance('party'); qa.w.killBoss(id, name, { level: 60 }); qa.w.setInstance(null); };

// Every visible string of the finale the client would cut off (the textfit measure, kept to the finale's own frame).
function finaleCut(qa) {
  const root = qa.lua1(`return ${F}:GetDebugName()`);
  const inside = (r) => { for (let f = r.parent; f; f = f.parent) if (f.debugName && f.debugName() === root) return true; return false; };
  return qa.w.textFit({ tightPct: 0 }).filter((f) => ['width', 'height', 'word'].includes(f.kind) && inside(f.region)).map((f) => `${f.kind}: ${f.text}`);
}
// The page's parts stay inside the window, and the last line clears the Keep playing button.
function finaleFits(qa) {
  return qa.lua1(`local f = ${F}; local c = PP_NS.UI.frame.content
    if not (f:GetTop() <= c:GetTop() + 0.5 and f:GetBottom() >= c:GetBottom() - 0.5) then return "page outside the window" end
    if f.credits:GetBottom() < f.keep:GetTop() + 4 then return "credits overlap the button" end
    -- The flowing part (title, story, stats, list) ends above the thanks.
    local low = f.stats:IsShown() and f.stats:GetBottom() or f.title:GetBottom()
    for _, row in ipairs(f.goals) do if row:IsShown() then low = math.min(low, row:GetBottom()) end end
    if low < f.thanks:GetTop() + 8 then return "the list runs into the thanks (" .. low .. " vs " .. f.thanks:GetTop() .. ")" end
    for i, row in ipairs(f.goals) do
      if row:IsShown() and row.text:GetStringWidth() > row.text:GetWidth() + 0.5 then return "goal " .. i .. " too wide" end
    end
    return "ok"`);
}
const texts = (qa) => qa.lua1(`local f = ${F}; local o = { f.title:GetText(), f.story:IsShown() and f.story:GetText() or "" }
  for _, c in ipairs(f.stats.cells) do o[#o + 1] = (c.label:GetText() or "") .. "=" .. (c.value:GetText() or "") end
  o[#o + 1] = f.outHeader:IsShown() and f.outHeader:GetText() or ""
  for _, r in ipairs(f.goals) do if r:IsShown() then o[#o + 1] = r.text:GetText() end end
  o[#o + 1] = f.thanks:GetText(); o[#o + 1] = f.credits:GetText()
  return table.concat(o, "\\n")`).split('\n');

function checks() {
  scenario('unfinished', 'no finale before the chain is done; the credits page by hand marks nothing', (make) => {
    const s = save('kobold_s1_shadowfang');
    const qa = make({ savedVariables: s.sv, serverTime: s.time, uiScale: 1, finale: true, away: true, anim: 'minimal' });
    qa.open();
    qa.advance(600);
    qa.check(!finaleShown(qa), 'an unfinished save sees no finale');
    if (awayShown(qa)) qa.clickRegion('PP_NS.AwayUI.frame.panel.ok', 'Continue');
    if (ledgerShown(qa)) qa.clickRegion('PP_NS.LedgerUI.frame.panel.ok', 'Continue');
    qa.lua1('PP_NS.FinaleUI.Show() return 1');
    qa.advance(1500);
    const t = texts(qa);
    qa.check(finaleShown(qa) && t[0] === 'Puzzles & Peons' && t[1] === '', `the credits page has no ending (${t[0]})`);
    qa.check(t.includes('Thanks for playing Puzzles & Peons.') && t.includes('Made by egberticus on Discord (itechify on GitHub).'), 'it thanks and credits');
    qa.check(!t.includes('Still out there:'), 'no "Still out there" before the chain is done');
    qa.check(qa.lua1('local t = PuzzlesPeonsDB.profile.tutorial; return t and t.finale') === undefined, 'the finale flag stays unset');
    const cut = finaleCut(qa);
    qa.check(cut.length === 0, `nothing cut off (${cut.join(' | ')})`);
    qa.mustClickText('Keep playing');
    qa.advance(300);
    qa.check(!finaleShown(qa) && qa.screen() === 'home', 'Keep playing goes to Home');
  });

  for (const scale of [1, 0.64]) {
    scenario(`open${scale === 1 ? '' : 'Small'}`, `a finished save sees the finale once on open, before the pages, at UI scale ${scale}`, (make) => {
      const s = save('kobold_s1_end');
      const qa = make({ savedVariables: s.sv, serverTime: s.time, uiScale: scale, finale: true, away: true, ledger: true });
      qa.w.setPlayer({ level: 60 });
      // The away page is due too (this build's id unseen), so the hand-over can be checked.
      qa.lua1(`local t = PuzzlesPeonsDB.profile.tutorial; for k in pairs(t) do if k:find("^away_") then t[k] = nil end end return 1`);
      qa.open();
      qa.advance(400);
      qa.check(finaleShown(qa), 'the finale opens on the first open');
      qa.check(!awayShown(qa) && !ledgerShown(qa), 'the away page and the Ledger wait behind it');
      qa.check(qa.lua1('return PuzzlesPeonsDB.profile.tutorial.finale') === true, 'it is marked seen');
      qa.advance(1500);
      const t = texts(qa);
      qa.check(t[0] === 'The Emperor has fallen', `the title (${t[0]})`);
      qa.check(t.includes('Dungeons cleared=20 / 20'), `20 of 20 dungeons (${t.slice(2, 6).join(', ')})`);
      const goals = qa.lua1(`local n = 0 for _, r in ipairs(${F}.goals) do if r:IsShown() then n = n + 1 end end return n`);
      qa.check(t.includes('Still out there:') && goals >= 1 && goals <= 4, `"Still out there:" with 1 to 4 lines (${goals})`);
      qa.check(t.includes('Thanks for playing Puzzles & Peons.') && t.includes('Made by egberticus on Discord (itechify on GitHub).'), 'thanks and credits');
      qa.check(qa.lua1(`local n = 0 for _, p in ipairs(${F}.portraits) do if p:IsShown() then n = n + 1 end end return n`) === 5, 'the team of five in a row');
      qa.note(t.join(' / '));
      const fits = finaleFits(qa);
      qa.check(fits === 'ok', `the page fits (${fits})`);
      const cut = finaleCut(qa);
      qa.check(cut.length === 0, `nothing cut off (${cut.join(' | ')})`);
      qa.check(/^[\x20-\x7e\n]*$/.test(t.join('\n')), 'ASCII only');
      // A Candle earned in WoW while it is open waits.
      boss(qa, 1144, 'Edwin VanCleef');
      let leaked = false;
      for (let ms = 0; ms < 2500; ms += 100) { if (toastUp(qa)) leaked = true; qa.advance(100); }
      qa.check(!leaked, 'no toast over the finale');
      qa.hoverSweep();
      qa.unhover();
      qa.checkIdle('the finale open');
      // The window closed with the finale up (Esc, combat) and opened again: the finale keeps its place and the pages
      // behind it keep waiting (the away page is not marked seen under it, the Ledger does not stamp under it).
      // #123: Esc closes the finale first (it is the top panel, like Keep playing), so the window is closed directly here.
      qa.lua1('PuzzlesPeonsFrame:Hide() return 1');
      qa.advance(100);
      qa.check(qa.shown() === false, 'the window closes with the finale up');
      qa.open();
      qa.advance(400);
      qa.check(finaleShown(qa) && !awayShown(qa) && !ledgerShown(qa), 'reopened, the finale is still up and the pages still wait');
      qa.check(qa.lua1('local t = PuzzlesPeonsDB.profile.tutorial; for k, v in pairs(t) do if k:find("^away_") and v then return true end end return false') === false,
        'the away page is not marked seen under it');
      // #123: at the small scale Esc closes it instead, as the top panel; the window stays and the pages follow the same way.
      if (scale === 1) qa.mustClickText('Keep playing');
      else qa.esc();
      qa.advance(400);
      qa.check(!finaleShown(qa) && qa.screen() === 'home' && qa.shown() === true,
        `${scale === 1 ? 'Keep playing' : 'Esc'} closes it on Home and the window stays`);
      qa.check(awayShown(qa), 'the away page follows it');
      const notes = qa.lua1(`local p = PP_NS.AwayUI.frame.panel; if not p.notesTitle:IsShown() then return "" end
        local o = { p.notesTitle:GetText() } for _, n in ipairs(p.notes) do if n.text:IsShown() then o[#o + 1] = n.text:GetText() end end
        return table.concat(o, " / ")`);
      qa.check(/^New in 1\.0\.0: \/ /.test(notes), `the release notes lead it (${notes})`);
      qa.check(qa.lua1(`local p = PP_NS.AwayUI.frame.panel; local c = PP_NS.UI.frame.content
        return p:GetTop() <= c:GetTop() + 0.5 and p:GetBottom() >= c:GetBottom() - 0.5`) === true, 'the away page fits the window');
      qa.check(!toastUp(qa), 'the toast still waits for the away page');
      qa.clickRegion('PP_NS.AwayUI.frame.panel.ok', 'Continue');
      qa.advance(300);
      if (ledgerShown(qa)) {
        qa.clickRegion('PP_NS.LedgerUI.frame.panel', 'the ledger');
        if (ledgerShown(qa)) qa.clickRegion('PP_NS.LedgerUI.frame.panel.ok', 'Continue');
      }
      let played = false;
      for (let ms = 0; ms < 8000 && !played; ms += 100) { if (toastUp(qa)) played = true; qa.advance(100); }
      qa.check(played, 'the toast plays once the pages close');
      qa.reload();
      qa.open();
      qa.advance(400);
      qa.check(!finaleShown(qa), 'after a /reload it does not show again');
    });
  }

  scenario('lines', 'every "Still out there" line at once fits its row (a Heroic left, no Proving Grounds grade yet)', (make) => {
    const s = save('kobold_s1_end');
    const qa = make({ savedVariables: s.sv, serverTime: s.time, uiScale: 0.64, finale: true, anim: 'minimal' });
    qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.finale = true
      p.medals.blackrock_depths.heroic = nil; p.medals.gnomeregan.heroic = nil
      if type(p.ranked) == "table" then p.ranked.proving_grounds = nil end
      return 1`);
    qa.open();
    qa.advance(300);
    qa.check(!finaleShown(qa), 'seen already: no finale on open');
    qa.lua1('PP_NS.FinaleUI.Show() return 1');
    qa.advance(1500);
    const t = texts(qa);
    qa.note(t.join(' / '));
    qa.check(t.includes('2 Heroic dungeons still to win.'), 'the Heroic line counts what is left');
    qa.check(t.includes('The Proving Grounds: win it for a grade.'), 'the Proving Grounds line before a grade');
    const goals = qa.lua1(`local n = 0 for _, r in ipairs(${F}.goals) do if r:IsShown() then n = n + 1 end end return n`);
    qa.check(goals === 4, `four lines (${goals})`);
    const fits = finaleFits(qa);
    qa.check(fits === 'ok', `the page fits (${fits})`);
    const cut = finaleCut(qa);
    qa.check(cut.length === 0, `nothing cut off (${cut.join(' | ')})`);
  });

  scenario('continue', 'the win that clears the chain: Continue opens the finale', (make) => {
    const s = save('kobold_s1_end');
    const qa = make({ savedVariables: s.sv, serverTime: s.time, uiScale: 0.64, finale: true, anim: 'minimal' });
    qa.lua1('PuzzlesPeonsDB.profile.tutorial.finale = true return 1');
    qa.open();
    qa.advance(400);
    qa.check(!finaleShown(qa), 'a save that has seen it does not see it again');
    if (!qa.startDungeon('elwynn')) return;
    const r = qa.playRun();
    qa.check(r.result === 'victory', `the run is won (${r.result})`);
    // As if this win had cleared the chain: the flag is unset, so the finale is due when Continue is pressed.
    qa.lua1('PuzzlesPeonsDB.profile.tutorial.finale = nil return 1');
    // The Results screen read the flag when it presented the win: show it again, as a reopened window would.
    qa.lua1('PP_NS.UI.Show("results") return 1');
    qa.advance(300);
    const tip = String(qa.lua1('return PP_PROBE.screens.results.continue.ppTipBody or ""'));
    qa.check(/story ends/.test(tip), `Continue's tooltip says where it leads (${tip})`);
    qa.leaveResults('Continue');
    qa.check(finaleShown(qa) && qa.screen() === 'home', `Continue opens the finale over Home (screen ${qa.screen()})`);
    qa.mustClickText('Keep playing');
    qa.advance(300);
    qa.check(!finaleShown(qa), 'Keep playing closes it');
  });
}

async function shots() {
  fs.mkdirSync(OUT, { recursive: true });
  let failed = 0;
  for (const scale of [1, 0.64]) {
    const tag = `finale-${scale}`;
    const dir = path.join(OUT, String(scale));
    fs.mkdirSync(dir, { recursive: true });
    const s = save('kobold_s1_end');
    const h = await open(dir, tag, { scale, sv: s.sv, time: s.time });
    await h.evaluate(`T.w().runSlash('/pp'); true`);
    await h.adv(400);
    await h.grab();
    // The away page is due as well, as on the first open after an update.
    await h.adv(2000);
    h.expect(await h.lua('return PP_NS.FinaleUI.IsShown()'), 'finale shown on open');
    await h.shot('01-finale');
    await h.clickText('Keep playing');
    await h.adv(600);
    if (await h.lua('return PP_NS.AwayUI.IsShown()')) await h.shot('02-away-after-finale');
    else {
      await h.lua('PP_NS.LedgerUI.Close(); PP_NS.AwayUI.Show() return 1');
      await h.adv(400);
      await h.shot('02-whats-new');
    }
    failed += await h.close();

    const u = save('kobold_s1_shadowfang');
    const h2 = await open(dir, `${tag}-credits`, { scale, sv: u.sv, time: u.time });
    await h2.evaluate(`T.w().runSlash('/pp'); true`);
    await h2.adv(600);
    await h2.grab();
    await h2.lua('if PP_NS.AwayUI.IsShown() then PP_NS.AwayUI.Close() end if PP_NS.LedgerUI.IsShown() then PP_NS.LedgerUI.Close() end PP_NS.FinaleUI.Show() return 1');
    await h2.adv(2000);
    await h2.shot('03-credits');
    // What's new with nothing else new: the release notes alone.
    await h2.clickText('Keep playing');
    await h2.adv(400);
    await h2.lua('PP_NS.AwayUI.Show() return 1');
    await h2.adv(400);
    await h2.shot('04-whats-new-unfinished');
    failed += await h2.close();
  }
  return failed;
}

let failed = 0;
if (!flag('shots-only')) {
  checks();
  for (const r of results) failed += r.failed;
  console.log(`\n${results.map((r) => `${r.name} ${r.checks - r.failed}/${r.checks}`).join(', ')}`);
}
if (!flag('checks-only')) failed += await shots();
console.log(failed ? `FAILED (${failed})` : 'all passed');
process.exit(failed ? 1 : 0);
