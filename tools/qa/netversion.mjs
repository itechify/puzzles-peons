// #122: the addon version on the wire, and the notice that a guildmate runs a newer build, through the real transports.
//  - tagged: two linked clients. Helper records and tournament scores go out with "v<toc version>", requests stay bare
//    ("R:1", "Q:<v>:<week>"), and each side still files the other's helper and score.
//  - notice: messages from a newer build (a higher tag, a higher wire version, a creature this build lacks) print one chat
//    line a session; older builds, this build's own version, garbage and messages dropped at the sender gates print none.
//    A friend's whisper says "A friend"; a /reload is a new session.
// Usage (repo root): node tools/qa/netversion.mjs [name ...]      (no names = all). Exit status 1 if any check fails.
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

const NET = 'PP_NS.HelperNet';
const TNET = 'PP_NS.TournamentNet';
const plain = (s) => String(s || '').replace(/\|c[0-9a-fA-F]{8}|\|r/g, '');
const rosterKeys = (qa) => qa.lua1(`local o = {} for _, r in ipairs(${NET}.List()) do o[#o + 1] = r.name .. "=" .. r.key .. ":" .. r.level .. ":" .. r.skill end return table.concat(o, ";")`) || '';
const tboard = (qa) => qa.lua1(`local o = {} for k, e in pairs(PuzzlesPeonsDB.profile.tournament and PuzzlesPeonsDB.profile.tournament.board or {}) do o[#o + 1] = k .. "=" .. e.score end table.sort(o) return table.concat(o, ";")`) || '';
const newerLines = (qa, from = 0) => qa.w.getChat().slice(from).map((c) => plain(c.text)).filter((t) => t.includes('runs a newer Puzzles & Peons'));
function tickBoth(a, b, ms, step = 100) {
  for (let t = 0; t < ms; t += step) { a.w.advance(step); b.w.advance(step); }
}
// The emulator's toc version, as the addon tags it (read live, so it follows the toc's Version line).
const tocVersion = (qa) => qa.lua1('return C_AddOns.GetAddOnMetadata("PuzzlesPeons", "Version")');

scenario('tagged', 'records carry the version tag, requests stay bare, and both sides still file each other', (make) => {
  const peer = new QA('tagged-peer', { seed: 910, playerName: 'Gromm Stonebreaker' });
  peer.chooseStarter('kobold');
  peer.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true
    assert(PP_NS.Game.setSharedHelper(PuzzlesPeonsDB, PP_PROBE.give("black_whelp", 9, 1))); return 1`);
  peer.esc();
  const qa = make({ seed: 909, playerName: 'Alice Peon' });
  qa.chooseStarter('murloc');
  qa.lua1('PuzzlesPeonsDB.profile.tutorial.drag = true; return 1');
  const v = tocVersion(qa);
  qa.check(typeof v === 'string' && /^\d+(\.\d+)*$/.test(v), `the toc has a version to tag (${v})`);
  qa.check(qa.lua1(`return ${NET}.Version()`) === v, `the transport reads it (${qa.lua1(`return ${NET}.Version()`)})`);

  qa.w.link(peer.w);
  qa.lua1(`${NET}.Sync(true); ${NET}.Request(); return 1`);
  peer.lua1(`${NET}.Sync(true); return 1`);
  tickBoth(qa, peer, 16000);
  const sent = qa.w.addonLog.filter((e) => e.result === 0 && e.prefix === 'PzlPeons').map((e) => e.text);
  qa.check(sent.some((t) => t.startsWith('H:1:murloc_tidehunter:1:0:') && /[:,]v[\d.]+$/.test(t) && t.endsWith(`v${v}`)), `the helper record is tagged (${sent.join(' ')})`);
  qa.check(sent.includes('R:1'), `the request is bare (${sent.join(' ')})`);
  qa.check(rosterKeys(qa) === 'Gromm Stonebreaker=black_whelp:9:1', `Alice files Gromm's tagged record (${rosterKeys(qa)})`);
  qa.check(rosterKeys(peer) === 'Alice Peon=murloc_tidehunter:1:0', `Gromm files Alice's (${rosterKeys(peer)})`);
  qa.check(newerLines(qa).length === 0 && newerLines(peer).length === 0, 'the same version prints no notice');

  // Tournament scores: Gromm's best goes out tagged and Alice files it; Alice's request is bare.
  const week = qa.lua1(`return ${TNET}.Week()`);
  peer.lua1(`local db = PuzzlesPeonsDB; PP_NS.Tournament.settleTo(db.profile, ${week}); local t = db.profile.tournament
    t.best, t.grade = 1880, "A"; ${TNET}.Sync(true); return 1`);
  qa.lua1(`PP_NS.Tournament.settleTo(PuzzlesPeonsDB.profile, ${week}); ${TNET}.Request(); return 1`);
  tickBoth(qa, peer, 30000);
  const wv = qa.lua1(`return PP_NS.Tournament.wireVersion(${week})`);
  const scores = peer.w.addonLog.filter((e) => e.result === 0 && e.prefix === 'PzlPeonsT').map((e) => e.text);
  qa.check(scores.some((t) => t === `S:${wv}:${week}:1880:v${v}`), `the score is tagged (${scores.join(' ')})`);
  const asks = qa.w.addonLog.filter((e) => e.result === 0 && e.prefix === 'PzlPeonsT').map((e) => e.text);
  qa.check(asks.includes(`Q:${wv}:${week}`), `the score request is bare (${asks.join(' ')})`);
  qa.check(tboard(qa) === `gromm-stonebreaker=1880`, `Alice files Gromm's tagged score (${tboard(qa)})`);
  peer.harvest('tagged exchange');
});

scenario('notice', 'a newer build prints one chat line a session; older builds and gated messages print none', (make) => {
  const qa = make({ seed: 911, playerName: 'Alice Peon' });
  qa.chooseStarter('murloc');
  qa.lua1('PuzzlesPeonsDB.profile.tutorial.drag = true; return 1');
  const v = tocVersion(qa);
  const P = qa.lua1('return PP_NS.Helpers.PREFIX');
  const TP = qa.lua1(`return ${TNET}.PREFIX`);
  const week = qa.lua1(`return ${TNET}.Week()`);
  const wv = qa.lua1(`return PP_NS.Tournament.wireVersion(${week})`);
  const raw = (text, sender, channel = 'GUILD', prefix = P) => { qa.w.receiveAddonMessage(prefix, text, channel, sender); qa.w.advance(1100); };
  const start = qa.w.getChat().length;

  // Nothing newer: old untagged records, this build's own tag, an older tag, an older wire, garbage, a known creature.
  raw('H:1:black_whelp:5:0:', 'Old Timer');
  raw(`H:1:black_whelp:5:0:v${v}`, 'Same Build');
  raw('H:1:black_whelp:5:0:v0.0.1', 'Older Build');
  raw(`H:1:dragon_of_doom:1:0:v${v}`, 'Same Build Bad Key');
  raw('H:0:black_whelp:5:0:v99.0', 'Wire Zero');
  raw('garbage', 'Troll Face');
  raw(`S:1:${week}:100:`, 'Pre Blocks', 'GUILD', TP);
  raw(`S:${wv}:${week}:100:v${v}`, 'Same Score', 'GUILD', TP);
  // Gated before the text is read: our own name, a stranger's whisper, a flood.
  raw('H:1:black_whelp:5:0:v99.0', 'Alice Peon');
  raw('H:1:black_whelp:5:0:v99.0', 'Stranger', 'WHISPER');
  qa.w.receiveAddonMessage(P, 'H:1:black_whelp:5:0:', 'GUILD', 'Speedy');
  qa.w.receiveAddonMessage(P, 'H:1:black_whelp:5:0:v99.0', 'GUILD', 'Speedy');
  qa.w.advance(1100);
  qa.check(newerLines(qa, start).length === 0, `no notice from older or gated messages (${newerLines(qa, start).join(' | ')})`);
  qa.check(qa.lua1(`return ${NET}.Status().newer`) == null, 'the status has no newer build yet');

  // A newer build's record: one line, with its version; the record is still filed.
  raw('H:1:black_whelp:7:1:v1.4.2', 'Future Peon');
  let lines = newerLines(qa, start);
  qa.check(lines.length === 1 && lines[0] === 'A guildmate runs a newer Puzzles & Peons (1.4.2). Update to see their helpers and scores.',
    `one notice with the version (${lines.join(' | ')})`);
  qa.check(rosterKeys(qa).includes('Future Peon=black_whelp:7:1'), `the newer record is still filed (${rosterKeys(qa)})`);
  qa.check(qa.lua1(`return ${NET}.Status().newer`) === '1.4.2', 'the status remembers it');
  // More newer messages in the same session: no more lines.
  raw('H:2:black_whelp:7:1:v2.0', 'Future Two');
  raw('H:1:dragon_of_doom:1:0:', 'Future Three');
  raw(`S:9:${week}:100:v9.0`, 'Future Four', 'GUILD', TP);
  qa.check(newerLines(qa, start).length === 1, `still one notice this session (${newerLines(qa, start).length})`);
  qa.harvest('newer messages');

  // A /reload is a new session: the first newer message prints again. A creature this build lacks, with no tag, from a
  // friend's whisper: "A friend", no version.
  qa.lua1('PP_NS.HelperNet.SetFriend("Alda-OtherRealm"); return 1');
  qa.reload();
  qa.lua1('PuzzlesPeonsDB.profile.tutorial.drag = true; return 1');
  const after = qa.w.getChat().length;
  raw('H:1:dragon_of_doom:1:0:', 'Alda-OtherRealm', 'WHISPER');
  lines = newerLines(qa, after);
  qa.check(lines.length === 1 && lines[0] === 'A friend runs a newer Puzzles & Peons. Update to see their helpers and scores.',
    `after a reload, a friend's unknown creature prints again (${lines.join(' | ')})`);
  // A tournament score from a newer wire is enough on its own (in a fresh session).
  qa.reload();
  const after2 = qa.w.getChat().length;
  raw(`S:9:${week}:100:v3.0`, 'Score Future', 'GUILD', TP);
  lines = newerLines(qa, after2);
  qa.check(lines.length === 1 && lines[0].includes('(3.0)'), `a newer tournament message prints too (${lines.join(' | ')})`);
});

const failed = results.reduce((n, r) => n + r.failed, 0);
const checks = results.reduce((n, r) => n + r.checks, 0);
console.log(`\n${results.length} scenario(s), ${checks - failed}/${checks} checks passed`);
process.exit(failed ? 1 : 0);
