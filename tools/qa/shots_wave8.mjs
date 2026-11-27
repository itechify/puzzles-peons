// Wave 8 integration, at UI scale 1.0 and 0.64: Team's bulk Train ("Train x5" and "Train to max" on the Train line's
// row, their tooltips, the worst case of two-line active and leader texts, and the row once gold runs short), the Home
// Next line at the cap (a limit break while the team is behind; a limit break to spend on once the chain is done), and
// the While you were away page with its caps line for a save migrated to v13.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_wave8.mjs [outDir=_scratch/shots-wave8]
// Emulator rendering only: models are placeholders and fonts approximate the client's.
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-wave8';
const plain = (s) => String(s || '').replace(/\|c[0-9a-fA-F]{8}|\|r/g, '').replace(/\|T[^|]*\|t ?/g, '');
const T = 'PP_SCREEN.team';
const H = 'PP_SCREEN.home';
const LONG = 'Deals 4x ATK Nature damage to every enemy, heals 2x RCV, removes poison and blight from the team, and lowers one enemy defence.';
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `wave8-${tag}`, { scale });
  const select = async (uid) => {
    const i = await h.lua(`for i, c in ipairs(${T}.grid.cells) do if c:IsVisible() and c.info and c.info.uid == ${uid} then return i end end return 0`);
    h.expect(i > 0, `creature ${uid} has a card`);
    await h.click(`${T}.grid.cells[${i}]`);
    await h.unhover();
  };
  // The bulk row's parts sit inside the detail panel and do not overlap the line's text or each other.
  const rowFits = async (label) => {
    const ok = await h.lua(`local d = ${T}.detail
      local five, max, line = d.trainFive, d.trainMax, d.trainLine
      if not (five:IsShown() and max:IsShown()) then return "hidden" end
      if five:GetRight() > max:GetLeft() then return "five over max" end
      if line:GetLeft() + line:GetStringWidth() > five:GetLeft() + 0.5 then return "text under the buttons" end
      if max:GetRight() > d:GetRight() - 4 then return "max past the panel" end
      if five:GetBottom() < d.evolveLine:GetTop() - 4 then return "into the evolve line" end
      if d.evolveLine:GetBottom() < d.train:GetTop() then return "evolve line into the action row" end
      return "ok"`);
    h.expect(ok === 'ok', `${label}: the bulk row fits (${ok})`);
  };
  try {
    await h.start('murloc');
    // ---- Team: a level 12 Forager under a level 30 leader, gold for a few levels.
    await h.lua(`local p = PP_NS.db.profile
      p.collection[1].level, p.collection[1].xp = 30, 0
      p.collection[2].level, p.collection[2].xp = 12, 0
      p.gold = 30000
      PP_NS.UI.Show("team"); return 1`);
    await select(2);
    await rowFits('level 12');
    console.log('  line: ' + plain(await h.lua(`return ${T}.detail.trainLine:GetText()`)));
    await h.shot('team-01-bulk-train', 250);
    await h.hover(`${T}.detail.trainFive`);
    await h.shotScreen('team-02-train-x5-tip', 250);
    await h.hover(`${T}.detail.trainMax`);
    await h.shotScreen('team-03-train-to-max-tip', 250);
    await h.unhover();
    // Train x5 through the real button: five levels in one commit.
    const gold0 = await h.lua('return PP_NS.db.profile.gold');
    const quote = await h.lua('local q = PP_NS.Game.trainQuote(PP_NS.db, 2, 5); return q.levels .. ":" .. q.cost');
    await h.click(`${T}.detail.trainFive`);
    await h.unhover();
    const [lv, cost] = quote.split(':').map(Number);
    h.expect(await h.lua('return PP_NS.db.profile.collection[2].level') === 12 + lv, `Train x5 bought ${lv} levels`);
    h.expect(await h.lua('return PP_NS.db.profile.gold') === gold0 - cost, `for the quoted ${cost} gold`);
    await h.shot('team-04-after-train-x5', 250);
    // Gold for only part of the way to the cap: Train to max says how far it goes.
    await h.lua('PP_NS.db.profile.gold = 20000; PP_NS.UI.Refresh(); return 1');
    await select(2);
    await h.hover(`${T}.detail.trainMax`);
    await h.shotScreen('team-05-train-to-max-short-of-gold', 250);
    await h.unhover();
    // No gold: both off, with the reason.
    await h.lua('PP_NS.db.profile.gold = 0; PP_NS.UI.Refresh(); return 1');
    await select(2);
    h.expect(await h.lua(`return ${T}.detail.trainFive:IsShown() and 1 or 0`) === 0, 'Train x5 is hidden with no gold (#110)');
    await h.shot('team-06-no-gold', 250);
    // The worst case: two-line active and leader texts push the Train line down to the action row.
    await h.lua(`local D = PP_NS.UI.Data
      PP_SAVED = { D.active, D.leader }
      local long = ${JSON.stringify(LONG)}
      D.active = function(...) local a = PP_SAVED[1](...); if a then local c = {}; for k, v in pairs(a) do c[k] = v end; c.text = long; return c end end
      D.leader = function(...) local a = PP_SAVED[2](...); if a then local c = {}; for k, v in pairs(a) do c[k] = v end; c.text = long; return c end end
      PP_NS.db.profile.gold = 30000; PP_NS.UI.Refresh(); return 1`);
    await select(2);
    await rowFits('two-line skills');
    await h.shot('team-07-bulk-two-line-skills', 250);
    await h.lua('local D = PP_NS.UI.Data; D.active, D.leader = PP_SAVED[1], PP_SAVED[2]; PP_NS.UI.Refresh(); return 1');
    // At the cap: no bulk buttons, the cap line.
    await select(1);
    h.expect(await h.lua(`return ${T}.detail.trainFive:IsShown() and 1 or 0`) === 0, 'no bulk buttons at the cap');
    await h.shot('team-08-at-cap', 250);

    // ---- Home: the chain done and the team at the cap of 30, Rime Pearls and gold for the leader's limit break.
    await h.lua(`local p = PP_NS.db.profile
      p.tutorial.drag = true; p.tutorial.helperHint = true; p.tutorial.helperBorrowed = true
      for _, k in ipairs(PP_NS.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons[k], k) end
      for _, e in pairs(p.collection) do e.level, e.xp = PP_NS.Progression.levelCap(e), 0 end
      p.items.frost_essence = 6; p.gold = 40000; p.feats = { first_win = true }
      p.teams[p.activeTeam] = { 1 } -- the leader alone: the Oracle's ready evolution would answer first
      -- #99: after the chain a new form the bench can pay for leads the line ("forms" before "spend"). This save owns
      -- every next form already (level 1 copies, too low to evolve on), so the limit break is what is left to spend on.
      local owned = {}
      for _, e in pairs(p.collection) do owned[e.key] = true end
      local want = {}
      for _, e in pairs(p.collection) do
        for _, into in ipairs(PP_NS.Progression.evolutionChoices(e.key)) do if not owned[into] then owned[into] = true; want[#want + 1] = into end end
      end
      for _, key in ipairs(want) do PP_NS.Profile.addCreature(p, key, 0) end
      for k in pairs(p.tutorial) do if k:find("^away_") then p.tutorial[k] = true end end
      PP_NS.UI.Show("home"); return 1`);
    await h.goHome();
    await h.adv(5000);
    await h.unhover();
    const spend = plain(await h.lua(`return ${H}.next.text:GetText()`));
    console.log('  next (spend): ' + spend);
    h.expect(/^Next: Limit break /.test(spend), `the capped team's limit break (${spend})`);
    await h.shot('home-01-next-limit-break', 250);
    await h.hover(`${H}.next`);
    await h.shotScreen('home-02-next-limit-break-tip', 250);
    await h.unhover();
    // Behind the frontier with five 1-stars at their cap of 15: the limit break comes before the stage.
    await h.lua(`local p = PP_NS.db.profile
      local stop = false
      for _, k in ipairs(PP_NS.DungeonOrder) do
        if k == "wailing_caverns" then stop = true end
        if stop then p.dungeons[k] = { unlocked = k == "wailing_caverns", clears = 0 } end
      end
      local team = p.teams[p.activeTeam]
      for slot = 1, 5 do local uid = PP_NS.Profile.addCreature(p, "skeleton", 0); p.collection[uid].level = 15; team[slot] = uid end
      p.items.shadow_essence = 6
      PP_NS.UI.Refresh(); return 1`);
    await h.goHome();
    await h.adv(300);
    await h.unhover();
    const prep = plain(await h.lua(`return ${H}.next.text:GetText()`));
    console.log('  next (prepare): ' + prep);
    h.expect(/^Next: Limit break Mine Skeleton/.test(prep), `behind and capped: the limit break (${prep})`);
    await h.shot('home-03-next-behind-at-cap', 250);
    await h.click(`${H}.next`);
    await h.adv(300);
    await h.unhover();
    h.expect(await h.lua('return PP_NS.UI.current') === 'team', 'its click opens Team');

    // ---- While you were away, for a save migrated to v13.
    await h.lua(`local p = PP_NS.db.profile
      p.tutorial.news_caps = true
      p.ledger = nil; p.commendations = nil; p.tutorial.seen_bounties = nil; p.tutorial.seen_quartermaster = nil
      p.dungeons.wailing_caverns = { unlocked = true, clears = 0 }; p.dungeons.blackfathom = { unlocked = true, clears = 0 }
      for k in pairs(p.tutorial) do if k:find("^away_") then p.tutorial[k] = nil end end
      return 1`);
    await h.lua('PP_NS.UI.Show("team") PP_NS.UI.Show("home") return 1');
    await h.adv(400);
    h.expect(await h.lua('return PP_NS.AwayUI.IsShown()') === true, 'the migrated save sees While you were away');
    const first = await h.lua('return PP_NS.AwayUI.frame.panel.rows[1].text:GetText()');
    h.expect(first.startsWith('Level caps rose:'), `the caps line comes first (${first})`);
    console.log('  away rows: ' + await h.lua('local n = 0; for _, r in ipairs(PP_NS.AwayUI.frame.panel.rows) do if r:IsShown() then n = n + 1 end end return n'));
    const inside = await h.lua(`local p = PP_NS.AwayUI.frame.panel; local c = PP_NS.UI.frame.content
      return (p:GetTop() <= c:GetTop() and p:GetBottom() >= c:GetBottom()) and 1 or 0`);
    h.expect(inside === 1, 'the page fits inside the window');
    await h.shot('away-01-caps-line', 250);
    await h.click('PP_NS.AwayUI.frame.panel.rows[1].go');
    await h.adv(300);
    await h.unhover();
    h.expect(await h.lua('return PP_NS.UI.current') === 'team', 'Open goes to Team');
  } catch (e) {
    console.log('EXCEPTION ' + e.stack);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
