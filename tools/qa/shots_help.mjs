// 1.0 (#119): How to play, at UI scale 1.0 and 0.64. The Starter's link (Help without the nav strip, Back to the squads),
// then every topic for a new, a mid-game and a late save (locked blocks say what opens them), the scroll, "Show tips again"
// (what it clears and what it keeps) and "Play the tutorial floor again" (straight into the tutorial run).
// Checks on every topic of every save: no unfilled {placeholder}, ASCII only, and nothing cut off (the emulator's own
// text-fit audit: tools/qa/textfit.mjs only walks scenarios.mjs, which never opens Help).
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_help.mjs [outDir=_scratch/shots/help]
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots/help';
const S = 'PP_HELP';
const GRAB = `
  local function find(f) local i = 1 while true do local n, v = debug.getupvalue(f, i); if not n then break end; if n == "ns" then return v end; i = i + 1 end end
  local UI = select(2, debug.getupvalue(SlashCmdList.PUZZLESPEONS, 2))
  for k, v in pairs(UI) do if type(v) == "function" then local ns = find(v); if ns then PP_NS = ns; break end end end
  return PP_NS ~= nil`;
const FIND_HELP = `for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.ShowTopic then ${S} = c end end return ${S} ~= nil`;

// Every topic's text for this save: no unfilled placeholder, ASCII only, no dash or ellipsis characters.
const TEXT_CHECK = `
  local bad = {}
  for _, t in ipairs(PP_NS.UI.Data.helpTopics()) do
    for _, b in ipairs(t.blocks) do
      for _, s in ipairs({ t.title or "", b.head or "", b.text or "", b.command or "" }) do
        if s:find("{", 1, true) then bad[#bad + 1] = t.key .. ": placeholder in " .. s end
        if s:find("[\\128-\\255]") then bad[#bad + 1] = t.key .. ": non-ASCII in " .. s end
        if s:find("%.%.%.") or s:find(" %- ") or s:find("%-%-") then bad[#bad + 1] = t.key .. ": dash or ellipsis in " .. s end
      end
    end
  end
  return table.concat(bad, " | ")`;

// Every button's label fits inside it with 5% to spare (a label has no box of its own, so the fit audit cannot see it).
const LABELS = `
  local bad = {}
  local list = {}
  for _, b in ipairs(${S}.topicButtons) do list[#list + 1] = b end
  for _, b in ipairs({ ${S}.replay, ${S}.tips, ${S}.back, ${S}.finale }) do list[#list + 1] = b end
  for _, b in ipairs(list) do
    if b:IsVisible() then
      local w, room = b.label:GetStringWidth(), b:GetWidth() - 8
      if w * 1.05 > room then bad[#bad + 1] = b.label:GetText() .. " " .. math.floor(w) .. "/" .. math.floor(room) end
    end
  end
  return table.concat(bad, " | ")`;

let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `help-${tag}`, { scale });
  const fit = async (where) => {
    const cut = await h.evaluate(`T.w().textFit({ tightPct: 0 }).filter((f) => f.kind === 'width' || f.kind === 'height' || f.kind === 'word')
      .map((f) => f.kind + ' "' + f.text.slice(0, 60) + '" need ' + Math.round(f.need) + ' of ' + Math.round(f.have))`);
    h.expect(cut.length === 0, `${where}: nothing cut off (${cut.join('; ')})`);
  };
  const topics = async () => (await h.lua(`local k = {} for _, t in ipairs(PP_NS.UI.Data.helpTopics()) do k[#k + 1] = t.key end return table.concat(k, ",")`)).split(',');
  // Opens each topic with a real click on its button, shoots it, checks the fit; the long ones are also shot scrolled.
  const tour = async (save) => {
    const bad = await h.lua(TEXT_CHECK);
    h.expect(bad === '', `${save}: the topics' text is filled and plain (${bad})`);
    const labels = await h.lua(LABELS);
    h.expect(labels === '', `${save}: every button label fits with 5% to spare (${labels})`);
    const keys = await topics();
    h.expect(keys.length === 9, `${save}: nine topics (${keys.join(',')})`);
    for (let i = 0; i < keys.length; i++) {
      await h.click(`${S}.topicButtons[${i + 1}]`);
      await h.unhover();
      h.expect(await h.lua(`return ${S}.topicKey`) === keys[i], `${save}: the ${keys[i]} button opens its topic`);
      await h.shot(`${save}-${String(i + 1).padStart(2, '0')}-${keys[i]}`, 120);
      await fit(`${save} ${keys[i]}`);
      const overflow = await h.lua(`return math.floor(${S}.bodyH - ${S}.clip:GetHeight())`);
      if (overflow > 0) {
        h.expect(await h.lua(`return ${S}.track:IsShown()`) === true, `${save} ${keys[i]}: the scroll bar shows`);
        await h.wheel(`${S}.clip`, -1, 30);
        await h.unhover();
        const off = await h.lua(`return math.floor(${S}.offset)`);
        h.expect(Math.abs(off - overflow) <= 1, `${save} ${keys[i]}: the wheel reaches the end (${off} of ${overflow})`);
        await h.shot(`${save}-${String(i + 1).padStart(2, '0')}-${keys[i]}-end`, 120);
      }
    }
  };
  try {
    // ---- Before a squad: the Starter's link.
    await h.evaluate(`localStorage.clear(); T.w().runSlash('/pp')`);
    await h.sleep(1500);
    h.expect(await h.lua(GRAB), 'namespace grabbed');
    await h.unhover();
    await h.shot('starter-01-link', 200);
    h.expect(await h.evaluate(`T.clickText('How to play')`), 'the Starter has a How to play link');
    await h.adv(300);
    await h.unhover();
    h.expect(await h.lua(FIND_HELP), 'Help is showing');
    h.expect(await h.lua('return PP_NS.UI.current') === 'starterHelp', 'opened as starterHelp');
    h.expect(await h.lua('return PP_NS.UI.frame.nav:IsShown()') === false, 'no nav strip before a squad');
    h.expect(await h.lua('return PP_NS.UI.CanRecruit() == false'), 'the Candle click cannot open Recruit');
    h.expect(await h.lua(`return ${S}.back:IsShown() and not ${S}.replay:IsShown() and not ${S}.tips:IsShown()`), 'only Back to the squads');
    await h.shot('starter-02-help', 200);
    const startLabels = await h.lua(LABELS);
    h.expect(startLabels === '', `starter help: every button label fits (${startLabels})`);
    // The "?", Settings and /pp guide open "help": before a squad it switches to the nav-less name.
    await h.lua('PP_NS.UI.Show("help", "candles") return 1');
    await h.adv(200);
    h.expect(await h.lua('return PP_NS.UI.current') === 'starterHelp', `UI.Show("help") before a squad becomes starterHelp`);
    h.expect(await h.lua(`return ${S}.topicKey`) === 'candles', 'and keeps the asked topic');
    h.expect(await h.lua('return PP_NS.UI.frame.nav:IsShown()') === false, 'still no nav strip');
    await fit('starter help');
    await h.click(`${S}.topicButtons[3]`);
    await h.unhover();
    await h.shot('starter-03-attributes', 200);
    await h.click(`${S}.back`);
    await h.adv(300);
    h.expect(await h.lua('return PP_NS.UI.current') === 'starter', 'Back returns to the squads');

    // ---- A new save, just after the squad (h.start toggles the window with /pp: close it first).
    await h.lua('PP_NS.UI.Close() return 1');
    await h.start('kobold');
    h.expect(await h.lua('return PP_NS.db.profile.starter') === 'kobold', 'the squad is chosen');
    await h.lua('PP_NS.UI.Show("help") return 1');
    await h.adv(300);
    h.expect(await h.lua(FIND_HELP), 'Help is showing');
    h.expect(await h.lua('return PP_NS.UI.frame.nav:IsShown()') === true, 'Help keeps the nav strip');
    const locked = await h.lua(`local n = 0 for _, t in ipairs(PP_NS.UI.Data.helpTopics()) do for _, b in ipairs(t.blocks) do if b.locked then n = n + 1 end end end return n`);
    h.expect(locked >= 15, `a new save sees the later systems locked (${locked} blocks)`);
    const helperGate = await h.lua(`for _, t in ipairs(PP_NS.UI.Data.helpTopics()) do for _, b in ipairs(t.blocks) do if b.head == "Helper" then return b.text end end end`);
    h.expect(helperGate === 'Opens after your first run.', `the helper block names its gate (${helperGate})`);
    await tour('new');

    // ---- Mid-game: Westfall cleared, a helper borrowed, a material held.
    await h.lua(`local p = PP_NS.db.profile; p.tutorial.drag = true; p.tutorial.helperHint = true; p.tutorial.helperBorrowed = true
      p.dungeons.elwynn = { unlocked = true, clears = 2 }; PP_NS.Stages.markCleared(p.dungeons.elwynn, "elwynn")
      p.dungeons.westfall = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons.westfall, "westfall")
      p.dungeons.ragefire = { unlocked = true, clears = 0 }
      p.medals.elwynn = { cleared = true }; p.medals.westfall = { cleared = true }
      p.feats = { first_win = true }; p.nextRunId = 9; p.items = p.items or {}; p.items.material_fire = 1
      return 1`);
    await h.lua(`PP_NS.UI.Show("home") PP_NS.UI.Show("help", "dungeons") return 1`);
    await h.adv(300);
    await h.lua(FIND_HELP);
    await tour('mid');

    // ---- Late: every dungeon cleared, every system in use.
    await h.lua(`local p = PP_NS.db.profile
      for _, k in ipairs(PP_NS.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 3 }; PP_NS.Stages.markCleared(p.dungeons[k], k); p.medals[k] = { cleared = true } end
      for _, k in ipairs({ "assists", "badges", "upgrades", "awaken", "latents", "tomes" }) do p.tutorial["open_" .. k] = true end
      for _, k in ipairs(PP_NS.Onboarding.ORDER) do p.tutorial["open_" .. k] = true end
      p.commendations = 10; p.adventurerRank.xp = PP_NS.Rank.threshold(60)
      p.tutorial.finale = true -- #120: this save has seen the finale, so it does not open over Help
      return 1`);
    await h.lua(`PP_NS.UI.Show("home") PP_NS.UI.Show("help") return 1`);
    await h.adv(300);
    await h.lua(FIND_HELP);
    const lockedLate = await h.lua(`local n = {} for _, t in ipairs(PP_NS.UI.Data.helpTopics()) do for _, b in ipairs(t.blocks) do if b.locked then n[#n + 1] = b.head end end end return table.concat(n, ",")`);
    h.expect(lockedLate === '', `a late save has nothing locked (${lockedLate})`);
    await tour('late');

    // ---- Show tips again: clears the hints, keeps the rest.
    await h.lua(`local t = PP_NS.db.profile.tutorial
      t.helperHint, t.active, t.target, t.hint_crank, t.hint_badges, t.shadowfang, t.heroic_blightSkyfall = true, true, true, true, true, true, true
      t.drag, t.helperBorrowed, t.news_caps, t.finale = true, true, true, true
      t.away_v1_0, t.caps_v1_0, t.open_badges, t.seen_bounties, t.hint_bounties, t.hint_ledger = true, true, true, true, true, true
      return 1`);
    await h.click(`${S}.tips`);
    await h.adv(100);
    await h.unhover();
    const cleared = await h.lua(`local t = PP_NS.db.profile.tutorial; local bad = {}
      for _, k in ipairs({ "helperHint", "active", "target", "hint_crank", "hint_badges", "shadowfang", "heroic_blightSkyfall", "hint_bounties", "hint_ledger" }) do if t[k] then bad[#bad + 1] = k end end
      return table.concat(bad, ",")`);
    h.expect(cleared === '', `Show tips again clears every hint (left: ${cleared})`);
    const kept = await h.lua(`local t = PP_NS.db.profile.tutorial; local bad = {}
      for _, k in ipairs({ "drag", "helperBorrowed", "news_caps", "finale", "away_v1_0", "caps_v1_0", "open_badges", "seen_bounties" }) do if t[k] ~= true then bad[#bad + 1] = k end end
      return table.concat(bad, ",")`);
    h.expect(kept === '', `Show tips again keeps the rest (lost: ${kept})`);
    h.expect(await h.lua('return PP_NS.db.profile.tutorial.active == false and PP_NS.db.profile.tutorial.helperHint == false'), 'default flags go back to false');
    await h.shot('late-10-tips-again', 150);

    // ---- Play the tutorial floor again: straight into the tutorial run; Help then says why it is off.
    await h.click(`${S}.replay`);
    await h.adv(600);
    h.expect(await h.lua('return PP_NS.UI.current') === 'battle', 'the replay opens the battle');
    h.expect(await h.lua('local r = PP_NS.db.run; return r ~= nil and r.tutorial ~= nil and r.dungeon == "elwynn" and r.borrowed == nil'), 'the run is the tutorial run, with no helper');
    await h.unhover();
    await h.shot('late-11-replay-battle', 400);
    await h.lua('PP_NS.UI.Show("help") return 1');
    await h.adv(300);
    await h.lua(FIND_HELP);
    h.expect(await h.lua(`return not ${S}.replay:IsOn()`), 'the replay is off during a run');
    await h.click(`${S}.replay`);
    await h.adv(100);
    await h.unhover();
    await h.shot('late-12-replay-during-run', 150);
  } catch (e) {
    console.log('EXCEPTION ' + e.stack);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
