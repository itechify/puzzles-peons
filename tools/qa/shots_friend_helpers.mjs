// Reproduce the #61 UI states in the browser emulator.
import { launch } from './shots_harness.mjs';

const h = await launch(process.argv[2] || '_scratch/shots-friend-helpers', 'friend-helpers');
const home = 'PP_SCREEN.home';
const picker = `${home}.helpers`;
const friends = `${picker}.friendsPanel`;

try {
  await h.start('murloc');
  await h.setPaused(true);
  await h.lua('PP_NS.db.profile.tutorial.drag = true; PP_NS.db.profile.tutorial.helperHint = true; PP_NS.UI.Refresh(); return true');
  await h.click(`${home}.team.cards[PP_NS.UI.Data.helperSlot()]`);
  await h.unhover();
  await h.shot('01-empty-picker');
  await h.click(`${picker}.friends`);
  await h.unhover();
  await h.shot('02-empty-friends');
  await h.click(`${friends}.input`);
  await h.evaluate(`T.w().typeText(${JSON.stringify('Alda-OtherRealm\n')}); true`);
  await h.unhover();
  await h.shot('03-friends-panel');
  await h.click(`${friends}.back`);
  await h.evaluate(`(() => {
    const w = T.w();
    w.setServerTime(1795017600);
    w.setWowFriends([{ name: 'Brynn Stone', connected: true }, { name: 'Alda-OtherRealm', connected: true }]);
    const prefix = [...w.addonPrefixes][0];
    w.receiveAddonMessage(prefix, 'H:1:water_elemental:12:0:a1', 'WHISPER', 'Alda-OtherRealm');
    w.advance(1100);
    w.advanceServerTime(7200);
    w.setWowFriends([{ name: 'Brynn Stone', connected: true }, { name: 'Alda-OtherRealm', connected: false }]);
    w.setWowFriends([{ name: 'Brynn Stone', connected: true }]);
    w.receiveAddonMessage(prefix, 'H:1:black_whelp:9:1:a1', 'WHISPER', 'Brynn Stone');
    w.receiveAddonMessage(prefix, 'H:1:kobold_geomancer:8:0:', 'GUILD', 'Gromm Stonebreaker');
    w.advance(1100);
    return true;
  })()`);
  await h.lua(`PP_NS.Helpers.adventurers = PP_NS.Helpers.adventurers or function()
    return { { key = "murloc_oracle", level = 6, skill = 0, awoken = 1, from = "Rook", source = "adventurer" } }
  end; ${home}:RefreshHelpers(); return true`);
  await h.unhover();
  h.expect(await h.lua(`return ${picker}.list.cells[2].helper.source == "cached"`), 'cached friend is the second row');
  await h.shot('04-picker');
  await h.click(`${picker}.list.cells[2].borrow`);
  await h.unhover();
  await h.shot('05-cached-helper-borrowed');
} finally {
  process.exitCode = await h.close() ? 1 : 0;
}
