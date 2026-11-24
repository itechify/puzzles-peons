import { launch } from './shots_harness.mjs';

const h = await launch(process.argv[2] || '_scratch/shots-bounties', 'bounties');
try {
  await h.start('murloc');
  await h.setPaused(true);
  await h.evaluate("T.w().setServerTime(1795017600)");
  const click = async (text) => {
    h.expect(await h.evaluate(`T.clickText(${JSON.stringify(text)})`), `clicked ${text}`);
    await h.adv(120);
    await h.unhover();
  };

  await click('Bounties');
  h.expect(await h.lua('return PP_NS.UI.current') === 'bounties', 'Home opens the board');
  await h.shot('01-weekly-board');
  await click('Feats');
  await h.shot('02-feats-before');

  // Set up the last stage of Elwynn and settle a win through the normal commit.
  await click('Back');
  await h.openDungeon('elwynn');
  await h.lua(`local p = PP_NS.db.profile
    p.tutorial.drag = true
    assert(PP_NS.Game.startRun(PP_NS.db, "elwynn", 68))
    local events = {}
    PP_NS.Game._finishRun(PP_NS.db, "victory", events, { now = PP_NS.UI.Data.clock() })
    PP_NS.UI.Show("results")
    PP_NS.UI.Data.presentProgress(events)
    return 1`);
  const feat = 'local t = PP_NS.Toasts.State(); return t.shown and t.current.feat';
  await h.advUntil(feat);
  await h.adv(250);
  h.expect(await h.lua(feat) === true, 'Feat alert on screen');
  await h.shot('03-feat-alert', 250, 260);
  await h.adv(12000);
  await click('Continue');
  await click('Bounties');
  await click('Weekly');
  await h.shot('04-weekly-progress');
  await click('Feats');
  await h.shot('05-feats-earned');

  // Two more wins settle the captain and patrol posters.
  await click('Back');
  await h.lua(`local ns = PP_NS
    for i = 1, 2 do
      assert(ns.Game.startRun(ns.db, "elwynn", 68 + i))
      ns.Game._finishRun(ns.db, "victory", {}, { now = ns.UI.Data.clock() })
      ns.Game.ackResult(ns.db)
    end
    return 1`);
  await click('Bounties');
  await click('Weekly');
  await h.shot('06-weekly-complete');
  await click('Feats');
  await h.adv(12000);

  // A loaded save without #68's optional fields gets a single consolidated welcome alert.
  await h.lua(`local db = PP_NS.db
    db.profile.feats = nil
    db.profile.adventurerRank.xp = PP_NS.Rank.threshold(50)
    local _, events = PP_NS.Game.init(db)
    PP_NS.UI.Data.presentProgress(events)
    PP_NS.UI.Refresh()
    return 1`);
  await h.adv(1000);
  h.expect(await h.lua('local t = PP_NS.Toasts.State(); return t.shown and t.current.welcome') === true, 'one veteran alert');
  await h.shot('07-veteran-alert', 250, 260);
} catch (e) {
  console.error(e);
  h.failed++;
} finally {
  process.exitCode = (await h.close()) ? 1 : 0;
}
