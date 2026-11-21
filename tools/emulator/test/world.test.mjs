import { test } from 'node:test';
import assert from 'node:assert/strict';
import { inlineWorld, noErrors } from './helpers.mjs';

// An addon that records every event with its payload, as "EVENT:arg1,arg2,...".
const RECORDER = `
  LOG = {}
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "PARTY_KILL", "CHAT_MSG_COMBAT_XP_GAIN", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP", "UI_INFO_MESSAGE",
                        "ENCOUNTER_START", "ENCOUNTER_END", "BOSS_KILL", "PVP_MATCH_COMPLETE", "PLAYER_ENTERING_WORLD" }) do
    f:RegisterEvent(ev)
  end
  f:SetScript("OnEvent", function(_, ev, ...)
    local n = select("#", ...)
    local parts = {}
    for i = 1, math.min(n, 5) do parts[i] = tostring((select(i, ...))) end
    LOG[#LOG + 1] = ev .. ":" .. table.concat(parts, ",") .. "#" .. n
    if ev == "ENCOUNTER_START" then BOSS_LEVEL = UnitLevel("boss1") end
  end)
`;
const log = (w) => { const out = w.lua('local t = table.concat(LOG, "|"); LOG = {}; return t')[0]; return out ? out.split('|') : []; };

test('the world helpers fire the client events with their documented payloads', (t) => {
  const w = inlineWorld(RECORDER, { serverTime: 1795017600 });
  log(w); // the login's PLAYER_ENTERING_WORLD
  const guid = w.killUnit({ name: 'Kobold Vermin', xp: 45 });
  assert.deepEqual(log(w), [`PARTY_KILL:Player-0000-00000001,${guid}#2`,
    'CHAT_MSG_COMBAT_XP_GAIN:Kobold Vermin dies, you gain 45 experience.,,,,#17']);
  w.killUnit({ xp: 0 });
  assert.equal(log(w).length, 1, 'a grey kill has no experience line');
  w.killUnit({ name: 'Wolf', xp: 30, xpFirst: true, bonus: true });
  const l = log(w);
  assert.match(l[0], /^CHAT_MSG_COMBAT_XP_GAIN:Wolf dies, you gain 30 experience\. \(\+15 exp Rested bonus\)/);
  assert.match(l[1], /^PARTY_KILL:/);
  w.turnInQuest(101, 500, 120);
  assert.deepEqual(log(w), ['QUEST_TURNED_IN:101,500,120#3', 'CHAT_MSG_COMBAT_XP_GAIN:You gain 500 experience.,,,,#17']);
  w.levelUp();
  assert.deepEqual(log(w), ['PLAYER_LEVEL_UP:61,0,0,0,0#10']);
  assert.equal(w.lua('return UnitLevel("player")')[0], 61);
  w.discoverArea('Goldshire', 40); w.discoverArea('Northshire');
  assert.deepEqual(log(w).map((s) => s.split(':').slice(1).join(':')),
    ['373,Discovered Goldshire: 40 experience gained#2', '372,Discovered: Northshire#2']);
  w.setInstance('party');
  assert.deepEqual(w.lua('return IsInInstance()'), [true, 'party']);
  log(w);
  w.killBoss(1144, 'Edwin VanCleef', { level: 22 });
  assert.deepEqual(log(w), ['ENCOUNTER_START:1144,Edwin VanCleef,1,5#4', 'ENCOUNTER_END:1144,Edwin VanCleef,1,5,1#5', 'BOSS_KILL:1144,Edwin VanCleef#2']);
  assert.equal(w.lua('return BOSS_LEVEL, UnitLevel("boss1")')[0], 22, 'boss1 has its level during the fight');
  assert.equal(w.lua('return UnitLevel("boss1")')[0], 0, 'and is gone afterwards');
  w.killBoss(1145, 'Cookie', { success: false });
  assert.deepEqual(log(w), ['ENCOUNTER_START:1145,Cookie,1,5#4', 'ENCOUNTER_END:1145,Cookie,1,5,0#5']);
  w.finishMatch(1);
  assert.deepEqual(log(w), ['PVP_MATCH_COMPLETE:1,600#2']);
  w.setInstance(null);
  assert.deepEqual(w.lua('return IsInInstance()'), [false, 'none']);
  noErrors(t, w);
});

test('the server clock can be pinned and moved, and the resets follow it', (t) => {
  const w = inlineWorld('', { serverTime: 1795017600 }); // Wednesday 2026-11-18 16:00 UTC
  assert.equal(w.lua('return GetServerTime()')[0], 1795017600);
  assert.equal(w.lua('return C_DateAndTime.GetSecondsUntilDailyReset()')[0], 23 * 3600);
  assert.equal(w.lua('return C_DateAndTime.GetSecondsUntilWeeklyReset()')[0], 6 * 86400 - 3600);
  w.advanceServerTime(23 * 3600);
  assert.equal(w.lua('return C_DateAndTime.GetSecondsUntilDailyReset()')[0], 86400, 'at the reset a full day is left');
  w.reload();
  assert.equal(w.lua('return GetServerTime()')[0], 1795017600 + 23 * 3600, 'the clock survives /reload');
  w.setPlayer({ guid: 'Player-0000-00000002', level: 12 });
  assert.deepEqual(w.lua('return UnitGUID("player"), UnitLevel("player")'), ['Player-0000-00000002', 12]);
  // Client strings addons build their patterns from.
  assert.equal(w.lua('return COMBATLOG_XPGAIN_FIRSTPERSON')[0], '%s dies, you gain %d experience.');
  assert.equal(w.lua('return ERR_ZONE_EXPLORED_XP')[0], 'Discovered %s: %d experience gained');
  const real = inlineWorld('');
  assert.ok(Math.abs(real.lua('return GetServerTime()')[0] - Date.now() / 1000) < 5, 'unpinned, it is the real clock');
  noErrors(t, w);
});
