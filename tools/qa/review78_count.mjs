// Whole-game review (#78): how much each screen asks of the eye. For a fresh profile, the new player's save after
// an hour (review78_newplayer.mjs writes it) and the veteran's migrated save (review78_veteran.mjs), on today's date and
// inside Winter Veil: the visible text strings, the visible mouse-enabled frames (things that answer a hover or a
// click) and the visible textures inside the addon window, on Home and on Team. Headless; the Ledger page is closed
// first so the count is Home's own.
// Usage (repo root): node tools/qa/review78_count.mjs
import fs from 'node:fs';
import path from 'node:path';
import { QA, REPO_ROOT } from './lib.mjs';

const at = (y, m, d, hour = 18) => Date.UTC(y, m - 1, d) / 1000 + hour * 3600;
const read = (p) => { const f = path.join(REPO_ROOT, p); return fs.existsSync(f) ? fs.readFileSync(f, 'utf8') : null; };
let cases = [
  ['new player, first Home', null, at(2026, 11, 24)],
  ['new player after an hour', read('_scratch/review78/newplayer/newplayer.SavedVariables.lua'), at(2026, 11, 24)],
  ['veteran, today', read('_scratch/review78/veteran/veteran.v8.SavedVariables.lua'), at(2026, 11, 24)],
  ['veteran, Winter Veil', read('_scratch/review78/veteran/veteran.v8.SavedVariables.lua'), at(2026, 12, 20)],
];
// Review 2: R78_COUNT="label=path@epoch;label=path@epoch" counts these profiles instead (a path relative to the repo or
// absolute; "new" for a fresh Kobold profile). The While you were away page, a first-open artifact of a dumped save, is
// closed before counting, like the Ledger.
const custom = process.env.R78_COUNT;
if (custom) {
  cases = custom.split(';').filter(Boolean).map((c) => {
    const [label, rest] = c.split('=');
    const [file, when] = rest.split('@');
    const sv = file === 'new' ? null : (fs.existsSync(file) ? fs.readFileSync(file, 'utf8') : read(file));
    return [label, file === 'new' ? null : (sv || false), Number(when)];
  });
}
const inWindow = (r) => { for (let f = r; f; f = f.parent) if (f.name === 'PuzzlesPeonsFrame') return true; return false; };
const count = (qa) => {
  const w = qa.w;
  const texts = w.findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText().trim() !== '' && inWindow(r)).length;
  const hot = w.findFrames((f) => f.isVisible && f.isVisible() && f.mouseEnabled && inWindow(f) && f.name !== 'PuzzlesPeonsFrame').length;
  const buttons = w.findFrames((f) => f.isVisible && f.isVisible() && f.mouseEnabled && inWindow(f) && f.objectType === 'Button').length;
  return `${String(texts).padStart(3)} strings, ${String(hot).padStart(3)} hover or click targets (${buttons} buttons)`;
};
for (const [label, sv, when] of cases) {
  if (sv === false || (sv === null && label !== 'new player, first Home' && !custom)) { console.log(`${label}: save not found, run the walkthrough first`); continue; }
  const qa = new QA(label, { savedVariables: sv || undefined, ledger: true, serverTime: when, uiScale: 1 });
  if (sv) qa.open(); else qa.chooseStarter('kobold');
  qa.advance(800);
  const ledger = qa.lua1('return PP_NS.LedgerUI.IsShown()');
  if (ledger) { qa.lua1('PP_NS.LedgerUI.Close() return 1'); qa.advance(300); }
  if (custom && qa.lua1('return PP_NS.AwayUI ~= nil and PP_NS.AwayUI.IsShown()')) {
    qa.lua1('PP_NS.AwayUI.Close() return 1'); qa.advance(300);
    if (qa.lua1('return PP_NS.LedgerUI.IsShown()')) { qa.lua1('PP_NS.LedgerUI.Close() return 1'); qa.advance(300); }
  }
  qa.unhover();
  qa.advance(9000); // let the toasts finish
  const home = count(qa);
  qa.clickText('Team'); qa.advance(400); qa.unhover();
  const team = count(qa);
  qa.clickText('Recruit'); qa.advance(400); qa.unhover();
  const recruit = count(qa);
  console.log(`${label.padEnd(26)} Home: ${home}\n${''.padEnd(26)} Team: ${team}\n${''.padEnd(26)} Recruit: ${recruit}   (ledger page opened first: ${ledger})`);
}
