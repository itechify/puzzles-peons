import { test } from 'node:test';
import assert from 'node:assert/strict';
import { inlineWorld, noErrors } from './helpers.mjs';
import { ADDON_BURST } from '../src/core/world.js';

// A tiny addon that registers a prefix at login and logs every CHAT_MSG_ADDON it gets.
const LISTENER = `
  GOT = {}
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_LOGIN")
  f:RegisterEvent("CHAT_MSG_ADDON")
  f:SetScript("OnEvent", function(_, event, prefix, text, channel, sender, target)
    if event == "PLAYER_LOGIN" then
      REG = C_ChatInfo.RegisterAddonMessagePrefix("Test")
    else
      GOT[#GOT + 1] = prefix .. "|" .. text .. "|" .. channel .. "|" .. sender .. "|" .. tostring(target)
    end
  end)
`;
const got = (w) => w.lua('return table.concat(GOT, ";")')[0] || '';

test('addon messages: prefix registration results, send result codes, size and chat type checks', (t) => {
  const w = inlineWorld(LISTENER, { playerName: 'Alice Stone' });
  noErrors(t, w);
  assert.equal(w.lua('return REG')[0], 0, 'first registration succeeds');
  assert.equal(w.lua('return C_ChatInfo.RegisterAddonMessagePrefix("Test")')[0], 1, 'a second registration is DuplicatePrefix');
  assert.equal(w.lua('return C_ChatInfo.RegisterAddonMessagePrefix("")')[0], 2, 'an empty prefix is invalid');
  assert.equal(w.lua('return C_ChatInfo.RegisterAddonMessagePrefix(string.rep("p", 17))')[0], 2, 'a 17-character prefix is invalid');
  assert.equal(w.lua('return C_ChatInfo.IsAddonMessagePrefixRegistered("Test")')[0], true);
  assert.equal(w.lua('return C_ChatInfo.IsAddonMessagePrefixRegistered("Other")')[0], false);
  assert.equal(w.lua('return C_ChatInfo.SendAddonMessage("Other", "hi", "GUILD")')[0], 1, 'an unregistered prefix is InvalidPrefix');
  assert.equal(w.lua('return C_ChatInfo.SendAddonMessage("Test", string.rep("x", 256), "GUILD")')[0], 2, '256 bytes is InvalidMessage');
  assert.equal(w.lua('return C_ChatInfo.SendAddonMessage("Test", "", "GUILD")')[0], 2, 'an empty message is InvalidMessage');
  assert.equal(w.lua('return C_ChatInfo.SendAddonMessage("Test", "hi", "BOGUS")')[0], 4, 'an unknown chat type is InvalidChatType');
  assert.equal(w.lua('return C_ChatInfo.SendAddonMessage("Test", "hi")')[0], 5, 'the default chat type is PARTY, and the player is not grouped');
  assert.equal(w.lua('return C_ChatInfo.SendAddonMessage("Test", "hi", "WHISPER")')[0], 6, 'a whisper needs a target');
  assert.equal(w.lua('return C_ChatInfo.SendAddonMessage("Test", "hi", "WHISPER", "Nobody")')[0], 12, 'a whisper to nobody is TargetOffline');
  assert.equal(w.lua('return C_ChatInfo.SendAddonMessage("Test", string.rep("x", 255), "GUILD")')[0], 0, '255 bytes on GUILD succeeds');
  assert.equal(w.lua('return C_ChatInfo.InChatMessagingLockdown()')[0], false);
  assert.deepEqual(w.lua('return UnitFullName("player")'), ['Alice Stone', 'Emulator']);
  assert.equal(w.lua('return UnitName("player")')[0], 'Alice Stone');
  // Not in a guild: GUILD sends fail with NotInGuild and nothing is delivered.
  const solo = inlineWorld(LISTENER, { inGuild: false });
  assert.equal(solo.lua('return C_ChatInfo.SendAddonMessage("Test", "hi", "GUILD")')[0], 10);
  solo.advance(100);
  assert.equal(got(solo), '');
  noErrors(t, w);
});

test('addon messages: a GUILD send echoes to the sender and reaches linked peers on their next frame; whispers do not echo', (t) => {
  const a = inlineWorld(LISTENER, { playerName: 'Alice' });
  const b = inlineWorld(LISTENER, { playerName: 'Bob Builder' });
  const c = inlineWorld(LISTENER, { playerName: 'Carol' });
  a.link(b); a.link(c);
  assert.equal(a.lua('return C_ChatInfo.SendAddonMessage("Test", "hello", "GUILD")')[0], 0);
  assert.equal(got(a), '', 'nothing is delivered inside the send call');
  a.advance(20); b.advance(20); c.advance(20);
  assert.equal(got(a), 'Test|hello|GUILD|Alice|', 'the sender hears its own guild message');
  assert.equal(got(b), 'Test|hello|GUILD|Alice|');
  assert.equal(got(c), 'Test|hello|GUILD|Alice|', 'every linked peer gets it');
  // b and c are not linked to each other.
  assert.equal(b.lua('return C_ChatInfo.SendAddonMessage("Test", "from b", "GUILD")')[0], 0);
  a.advance(20); b.advance(20); c.advance(20);
  assert.equal(got(c), 'Test|hello|GUILD|Alice|', 'c is not in b\'s guild');
  assert.equal(got(a), 'Test|hello|GUILD|Alice|;Test|from b|GUILD|Bob Builder|');
  // A whisper uses the full character address and is not echoed.
  assert.equal(a.lua('return C_ChatInfo.SendAddonMessage("Test", "psst", "WHISPER", "Bob Builder-Emulator")')[0], 0);
  a.advance(20); b.advance(20); c.advance(20);
  assert.equal(got(b), 'Test|hello|GUILD|Alice|;Test|from b|GUILD|Bob Builder|;Test|psst|WHISPER|Alice|Bob Builder');
  assert.equal(got(a).includes('psst'), false);
  assert.equal(got(c).includes('psst'), false);
  // A message on a prefix this session never registered does not fire the event.
  b.receiveAddonMessage('Other', 'ignored', 'GUILD', 'Dave');
  b.receiveAddonMessage('Test', 'injected', 'GUILD', 'Dave');
  b.advance(20);
  assert.equal(got(b).endsWith(';Test|injected|GUILD|Dave|'), true);
  assert.equal(got(b).includes('ignored'), false);
  // Injection bypasses the size cap (QA needs oversized messages).
  b.receiveAddonMessage('Test', 'x'.repeat(400), 'GUILD', 'Dave');
  b.advance(20);
  assert.equal(got(b).includes('x'.repeat(400)), true);
  noErrors(t, a); noErrors(t, b); noErrors(t, c);
});

test('addon messages: the throttle bucket refuses a burst past its size and refills with time; /reload drops the registration', (t) => {
  const w = inlineWorld(LISTENER, { playerName: 'Alice' });
  const results = w.lua(`local out = {} for i = 1, ${ADDON_BURST + 2} do out[i] = C_ChatInfo.SendAddonMessage("Test", "m" .. i, "GUILD") end return table.concat(out, ",")`)[0];
  assert.equal(results, Array(ADDON_BURST).fill('0').concat(['3', '3']).join(','), 'the burst succeeds, then AddonMessageThrottle');
  w.advance(1100);
  assert.equal(w.lua('return C_ChatInfo.SendAddonMessage("Test", "later", "GUILD")')[0], 0, 'a second later one token is back');
  assert.equal(w.lua('return C_ChatInfo.SendAddonMessage("Test", "later2", "GUILD")')[0], 3);
  assert.equal(w.addonLog.filter((e) => e.result === 0).length, ADDON_BURST + 1);
  w.reload();
  assert.equal(w.lua('return REG')[0], 0, 'after /reload the prefix registers fresh (no DuplicatePrefix)');
  noErrors(t, w);
});
