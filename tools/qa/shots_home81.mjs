// Home for three players after #81 and #82, at UI scale 1.0 and 0.64: a new player's first Home (with the locked Bounties
// button and Quartermaster tab and their gates), a mid-game player after Westfall (the daily banner, the contract, the
// Next line asking to train, and the helper question before a run), and a veteran at Rank 34 (three supply slots with
// the "N more" tabs clear of Supplies, the While you were away page, then Home).
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_home81.mjs [outDir=_scratch/shots-home81]
// #109: the team panel follows the Next line, and the contract is the one-line strip on top of it.
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-home81';
const plain = (s) => String(s || '').replace(/\|c[0-9a-fA-F]{8}|\|r/g, '').replace(/\|T[^|]*\|t ?/g, '');
const H = 'PP_SCREEN.home';
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `home81-${tag}`, { scale });
  try {
    // ---- A new player: the first Home.
    await h.start('kobold');
    await h.goHome();
    await h.unhover();
    const next = plain(await h.lua(`return ${H}.next.text:GetText()`));
    h.expect(next === 'Next: Northshire Valley, stage 1 of 4 in Elwynn Forest.', `the first Next line (${next})`);
    // #109: the team panel follows the Next line (no hole between them); the spare height is under the team.
    const gapNew = await h.lua(`local f = ${H}; return math.floor(f.next:GetBottom() - f.team:GetTop() + 0.5)`);
    h.expect(gapNew >= 0 && gapNew <= 8, `the first Home's team panel sits right under the Next line (${gapNew} px)`);
    await h.shot('new-01-first-home', 250);
    await h.hover('PuzzlesPeonsFrame.nav.buttons.bounties');
    await h.shotScreen('new-02-bounties-locked-tip', 250);
    await h.unhover();
    await h.lua('PP_NS.UI.Show("recruit") return 1');
    await h.adv(300);
    await h.hover('PP_NS.Screens.recruit and PuzzlesPeonsFrame or PuzzlesPeonsFrame');
    await h.lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.tabs then PP_REC = c end end return 1`);
    await h.hover('PP_REC.tabs.buttons[3]');
    await h.shotScreen('new-03-quartermaster-locked-tip', 250);
    await h.unhover();
    // The first Feat opens Bounties on Feats, the weekly board still locked.
    await h.lua('PP_NS.db.profile.feats = { first_win = true } PP_NS.UI.Show("bounties") return 1');
    await h.adv(300);
    await h.lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.boardTab then PP_BOUNTY = c end end return 1`);
    await h.hover('PP_BOUNTY.boardTab');
    await h.shotScreen('new-04-feats-weekly-locked', 250);
    await h.unhover();

    // ---- Mid-game: Westfall cleared, Ragefire next, a team under its level with gold to train; a helper borrowed before.
    await h.lua(`local p = PP_NS.db.profile; p.tutorial.drag = true; p.tutorial.helperHint = true; p.tutorial.helperBorrowed = true
      p.dungeons.elwynn = { unlocked = true, clears = 2 }; PP_NS.Stages.markCleared(p.dungeons.elwynn, "elwynn")
      p.dungeons.westfall = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons.westfall, "westfall")
      p.dungeons.ragefire = { unlocked = true, clears = 0 }
      p.medals.elwynn = { cleared = true }; p.medals.westfall = { cleared = true }
      p.feats = { first_win = true }; p.nextRunId = 9
      for _, e in pairs(p.collection) do e.level = 6 end
      p.gold = 900
      p.adventurerRank.xp = PP_NS.Rank.threshold(14)
      p.contract = { key = "timber_wolf", progress = 1, need = 3 }
      PP_NS.UI.Refresh(); return 1`);
    await h.goHome();
    await h.adv(1200);
    await h.shotScreen('mid-00-board-notice', 100);
    await h.adv(4000);   // the board's notice plays and goes
    await h.unhover();
    const mid = plain(await h.lua(`return ${H}.next.text:GetText()`));
    h.expect(/^Next: Train /.test(mid), `mid-game: the team is under Ragefire's level, so Train (${mid})`);
    // #109: the contract is the team panel's header strip: on the panel, with its bar and Change, and no chip grid.
    const strip = await h.lua(`local f = ${H}; local c = f.contract
      return c:IsShown() and c.bar:IsShown() and c.change:IsShown() and math.abs(c:GetBottom() - f.team:GetTop()) < 1
        and math.floor(c:GetHeight() + 0.5) <= 32 and f.team.awaken == nil`);
    h.expect(strip === true, 'the contract strip sits on the team panel, 32 px, with its bar and Change');
    await h.shot('mid-01-home', 250);
    const cell = await h.lua(`for i, c in ipairs(${H}.list.cells) do if c:IsShown() and c.key == "ragefire" then return i end end return 0`);
    await h.click(`${H}.list.cells[${cell}].start`);
    await h.adv(400);
    await h.unhover();
    h.expect(await h.lua(`return ${H}.helpers ~= nil and ${H}.helpers:IsShown() and ${H}.helpers.runStart ~= nil`) === true, 'Start asks for the helper');
    await h.shot('mid-02-helper-question', 250);
    await h.lua(`${H}:CloseHelpers() return 1`);

    // ---- A veteran: everything to Shadowfang played before the update, Rank 34, the page not seen yet.
    await h.lua(`local p = PP_NS.db.profile
      for _, k in ipairs({ "elwynn", "westfall", "deadmines", "shadowfang", "blackfathom" }) do p.dungeons[k] = { unlocked = true, clears = 6 } end
      p.dungeons.ragefire = { unlocked = true, clears = 0 }; p.dungeons.stockade = { unlocked = true, clears = 0 }
      p.dungeons.gnomeregan = { unlocked = true, clears = 0 }
      for _, e in pairs(p.collection) do e.level = 20 end
      local third = 20
      for _, m in ipairs(PP_NS.Rank.MILESTONES) do if (m.supplies or 0) > 0 then third = m.rank; break end end
      p.gold = 23840; p.adventurerRank.xp = PP_NS.Rank.threshold(math.max(34, third))
      p.dungeons.wailing_caverns = { unlocked = true, clears = 0 }
      for k in pairs(p.tutorial) do if k:find("^away_") then p.tutorial[k] = nil end end
      return 1`);
    await h.lua('PP_NS.UI.Show("team") PP_NS.UI.Show("home") return 1');
    await h.adv(400);
    h.expect(await h.lua('return PP_NS.AwayUI.IsShown()') === true, 'the veteran sees While you were away');
    await h.shot('vet-01-while-you-were-away', 250);
    await h.lua('PP_NS.AwayUI.Close() return 1');
    await h.adv(300);
    for (let k = 0; k < 3; k++) await h.lua(`${H}.list:ScrollBy(1) return 1`);
    await h.adv(200);
    await h.unhover();
    const clear = await h.lua(`local f = ${H}; local edge = f.supplyButton:GetLeft()
      for _, b in ipairs(f.list.more) do if b:IsShown() and b:GetRight() > edge then return false end end return f.wells[3]:IsShown()`);
    h.expect(clear === true, 'three supply slots and the N more tabs clear of Supplies');
    await h.shot('vet-02-home', 250);
    await h.lua('PP_NS.UI.Show("settings") return 1');
    await h.adv(300);
    await h.unhover();
    await h.shot('vet-03-settings-whats-new', 250);
  } catch (e) {
    console.log('EXCEPTION ' + e.stack);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
