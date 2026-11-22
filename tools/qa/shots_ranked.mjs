// The score-ranked dungeon (Revision 9, #38): The Proving Grounds' card (locked, open, with a best rank, its
// tooltip) and the results screen with a new top rank (the rank line, the score parts, the badge) and a rank already
// claimed (no reward line). The results are fixtures (a result the core would write), set up with Lua the way
// shots_rev2 does it; the rank is shown with the reveal finished.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_ranked.mjs [outDir=_scratch/shots-ranked]
// Emulator rendering only: models are placeholders and fonts approximate the client's.
import { launch } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-ranked', 'ranked');
const H = 'PP_SCREEN.home';
const RES = 'PP_SCREEN.results';
const cell = async () => h.lua(`for i, c in ipairs(${H}.list.cells) do if c:IsShown() and c.key == "proving_grounds" then return i end end return 0`);
// Scrolls the Proving Grounds card into view first (it sits after Gnomeregan in the list).
const ensureCell = async () => {
  for (let k = 0; k < 12 && !(await cell()); k++) await h.wheel(`${H}.list`, -1, 1);
  await h.unhover();
  return cell();
};

function resultLua(ranked) {
  return `local ns = PP_NS; local p = ns.db.profile
    local team = p.teams[p.activeTeam]
    PP_FIXTURE_N = (PP_FIXTURE_N or 900) + 1
    local r = { result = "victory", runId = "r" .. PP_FIXTURE_N, dungeon = "proving_grounds", floor = 5, floors = 5, turns = 10,
      hp = 290, maxHp = 400, xp = 240, gold = 220, firstClear = false, levelUps = {}, recruits = {}, items = {},
      recap = { bestCombo = 6, totalDamage = 21000, bestHit = 3100, lowestHp = 180,
        mvp = { slot = 1, key = p.collection[team[1]].key, uid = team[1], damage = 9100 } },
      camp = { xp = 72, count = 3, levelUps = {} }, medals = {}, medalsMissed = {}, supplies = { used = {}, returned = {} },
      ranked = ${ranked} }
    ns.db.lastResult = r
    ns.UI.Show("results"); return 1`;
}

async function presentResult(name, ranked) {
  await h.lua(resultLua(ranked));
  await new Promise((r) => setTimeout(r, 300));
  await h.lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.Present then PP_SCREEN.results = c end end
    PP_SCREEN.results.timeline:Finish(); return 1`);
  await h.unhover();
  const room = await h.lua(`return ${RES}.layout.room`);
  console.log(`  ${name}: room above the buttons ${room} px`);
  h.expect(room >= 0, `${name}: every section fits above the buttons (room ${room})`);
  await h.shot(name, 250);
}

try {
  await h.start('murloc');
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    for _, e in pairs(p.collection) do e.level = 20 end
    p.dungeons.shadowfang = { unlocked = true, clears = 0 }
    p.dungeons.proving_grounds = nil
    ns.UI.Refresh(); return 1`);
  await h.goHome();
  h.expect((await ensureCell()) > 0, 'Home lists the Proving Grounds card');
  await h.shot('ranked-01-card-locked', 250);
  await h.hover(`${H}.list.cells[${await cell()}]`);
  await h.shot('ranked-02-card-locked-tooltip', 200, 340);
  await h.unhover();

  // Shadowfang cleared, and the repair that runs on every load opens it.
  await h.lua(`local p = PP_NS.db.profile; p.dungeons.shadowfang.clears = 1; PP_NS.Profile.repair(p); p.gold = 480; return 1`);
  await h.goHome();
  h.expect((await ensureCell()) > 0, 'the open card is on screen');
  await h.shot('ranked-03-card-open', 250);
  await h.hover(`${H}.list.cells[${await cell()}]`);
  await h.shot('ranked-04-card-open-tooltip', 200, 340);
  await h.unhover();

  // A scored win earlier: the card shows the best rank and score.
  await h.lua(`local p = PP_NS.db.profile
    p.dungeons.proving_grounds = { unlocked = true, clears = 2, best = 9 }
    p.medals.proving_grounds = { cleared = true }
    p.ranked = { proving_grounds = { best = 1842, bestRank = "S", claimed = { S = true, B = true } } }
    return 1`);
  await h.goHome();
  h.expect((await ensureCell()) > 0, 'the ranked card is on screen');
  await h.shot('ranked-05-card-best-rank', 250);

  // Results: a new top rank (the reveal is finished), then a rank already claimed.
  await presentResult('ranked-06-results-rank-s', `{ rank = "S", score = 1842,
      parts = { speed = 520, combos = 640, damage = 400, hp = 282 }, best = true, bestScore = 1842, bestRank = "S",
      gold = 600, firstRank = true, premium = 0 }`);
  await h.hover(`${RES}.rankedBox`);
  await h.shot('ranked-07-results-rank-tooltip', 200, 340);
  await h.unhover();
  await presentResult('ranked-08-results-rank-b-claimed', `{ rank = "B", score = 1120,
      parts = { speed = 400, combos = 400, damage = 200, hp = 120 }, best = false, bestScore = 1842, bestRank = "S",
      gold = 0, firstRank = false, premium = 0 }`);
  await h.lua(`PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1`);
} finally {
  process.exitCode = await h.close();
}
