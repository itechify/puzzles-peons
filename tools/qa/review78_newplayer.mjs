// Whole-game review (#78), walkthrough 1: a brand-new player's first hour, through the real UI in the browser
// emulator. No state is set from Lua: Lua only reads the saved game, plans a move and pins the run seeds (so the
// walkthrough repeats). The Innkeeper's Ledger is on, the server clock is 2026-11-24 18:00 UTC (a Tuesday, no festival).
// It keeps a diary (emulated time, moves, wallet, rank, levels, what each Home and Results showed) and takes a
// screenshot at every first: starter, the Ledger, the tutorial, each Results with news, the first recruit, the first
// draw, the first rank-up, Westfall, the contract, the first daily, the Bounty Board and the Feats.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/review78_newplayer.mjs [outDir] [starter] [seed]
import { open, playRun, at, plain } from './review78_lib.mjs';

const OUT = process.argv[2] || '_scratch/review78/newplayer';
const STARTER = process.argv[3] || 'kobold';
const SEED = Number(process.argv[4] || 7801);
const MAX_RUNS = Number(process.env.R78_RUNS || 40);
// Wave 8: R78_UNTIL=deadmines keeps playing (past 70 minutes, up to R78_MAX_MIN, default 100) until that dungeon's main stage
// is cleared, so the walkthrough sees every early dungeon's first clear.
const UNTIL = process.env.R78_UNTIL || '';
const MAX_MIN = Number(process.env.R78_MAX_MIN || 100);
const HUMAN_MOVE_S = 8;      // a person's think-and-drag time per move, on top of the presentation the emulator plays
const HUMAN_SCREEN_S = 12;   // reading a Results or a Home between runs
// Review 2, the checkpoint mode: R78_SAVE=<SavedVariables .lua> boots from a save the economy model dumped
// (tools/qa/review78_economy.lua DUMP=...), R78_TIME=<epoch> pins the clock (default: the dump's .time file plus 10 minutes),
// R78_MINUTES=<n> is the session's length in estimated human minutes (default 45). R78_EVENT=1 plays a live holiday's stages,
// R78_TOURNEY=1 plays the week's Ranking Tournament once. The starter and seed arguments are ignored for the squad (the save
// has one) but the seed still pins the runs. Without R78_SAVE the script is the first hour, unchanged.
const SAVE = process.env.R78_SAVE || '';
const fsMod = await import('node:fs');
const saveTime = () => {
  if (process.env.R78_TIME) return Number(process.env.R78_TIME);
  const tf = SAVE.replace(/\.lua$/, '.time');
  return fsMod.existsSync(tf) ? Number(String(fsMod.readFileSync(tf, 'utf8')).trim().split(/\s+/)[0]) + 600 : at(2026, 11, 24);
};
const MINUTES = Number(process.env.R78_MINUTES || 45);
const h = await open(OUT, process.env.R78_TAG || 'r78-new', SAVE
  ? { time: saveTime(), sv: fsMod.readFileSync(SAVE, 'utf8') }
  : { time: at(2026, 11, 24) });
const HOME = 'PP_SCREEN.home', TEAM = 'PP_SCREEN.team', RES = 'PP_SCREEN.results', REC = 'PP_SCREEN.recruit';
let seq = 0;
const shot = async (label, whole = false) => { const n = `${SAVE ? 'cp' : 'np'}-${String(++seq).padStart(2, '0')}-${label}`; if (whole) await h.shotScreen(n, 120); else await h.shot(n, 120); return n; };
const firsts = {};
const first = (k) => { if (firsts[k]) return false; firsts[k] = (h.ms / 1000) | 0; return true; };
let human = 0; // seconds of estimated human time
const cur = () => h.lua(`PP_SCREEN = rawget(_G, "PP_SCREEN") or {}
  for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and (c.Refresh or c.Present) then PP_SCREEN[PP_NS.UI.current] = c end end
  return PP_NS.UI.current`);
const nav = async (key) => { await h.nav(key); await cur(); human += 3; };
const homeCell = async (key) => {
  const find = () => h.lua(`for i, c in ipairs(${HOME}.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
  for (let k = 0; k < (SAVE ? 60 : 16) && !(await find()); k++) {
    const dir = await h.lua(`local l = ${HOME}.list
      for i, d in ipairs(l.items) do if PP_NS.UI.Data.dungeonKey(d) == "${key}" then return (i - 1 < l.offset) and 1 or -1 end end return 0`);
    if (!dir) break;
    await h.wheel(`${HOME}.list`, dir, 1);
  }
  await h.unhover();
  return find();
};
const nextLine = async () => plain(await h.lua(`local n = ${HOME}.next; return n and n:IsShown() and n.text:GetText() or ""`));
// #81: the line's goal kind, so the bot follows what the line asks (train, evolve), not its wording.
const nextKind = async () => String(await h.lua(`local f = ${HOME}; return (f.goal and f.next:IsShown()) and f.goal.kind or ""`));
// #81: what Home (and the nav strip) offers right now, by name; the diary logs each one the first time it shows.
const offered = new Set();
const systemsShown = async () => String(await h.lua(`local f = ${HOME}; local o = {}
  local function add(name, on) if on then o[#o + 1] = name end end
  local D = PP_NS.UI.Data
  add("Ledger page", PP_NS.LedgerUI.IsShown())
  add("While you were away", PP_NS.AwayUI ~= nil and PP_NS.AwayUI.IsShown())
  add("rank bar", PuzzlesPeonsFrame.adventurerRank:IsShown())
  add("Candle balance", PuzzlesPeonsFrame.candles:IsShown())
  add("Supplies", f.supplyButton:IsShown())
  add("third supply slot", f.wells[3]:IsShown())
  add("contract panel", f.contract:IsShown())
  add("daily banner", f.dailyBanner ~= nil and f.dailyBanner:IsShown())
  add("event banner", f.eventBanner ~= nil and f.eventBanner:IsShown())
  add("medals legend", f.legend:IsShown())
  add("helper hint", f.helperHint:IsShown())
  add("section headers", (function() for _, c in ipairs(f.list.cells) do if c:IsShown() and not c.key then return true end end return false end)())
  add("team tabs", f.team.tabs:IsShown())
  local nav = PuzzlesPeonsFrame.nav.buttons
  add("Bounties button open", nav.bounties:IsOn())
  if D.systemOpen then
    add("Feats", D.systemOpen("feats")) add("Bounty Board", D.systemOpen("bounties")) add("Quartermaster", D.systemOpen("quartermaster"))
    add("Ledger", D.systemOpen("ledger"))
  else
    add("Feats", true) add("Bounty Board", true) add("Quartermaster", true) add("Ledger", true)
  end
  add("helpers", D.helpersOn())
  return table.concat(o, "|")`));
const logNew = async (where) => {
  const now = (await systemsShown()).split('|').filter(Boolean);
  const fresh = now.filter((x) => !offered.has(x));
  for (const x of fresh) offered.add(x);
  if (fresh.length) h.log(`  NEW at ~${(human / 60).toFixed(1)} min (${where}): ${fresh.join(', ')}`);
};
// What Home is showing: the count of things asking for attention, and which.
const homeInventory = async () => String(await h.lua(`local f = ${HOME}; local o = {}
  local function on(name, r) if r and r.IsShown and r:IsShown() then o[#o + 1] = name end end
  on("rank bar", PuzzlesPeonsFrame.adventurerRank) on("candle balance", PuzzlesPeonsFrame.candles)
  on("gold", f.gold) on("supplies button", f.supplyButton)
  for i, w in ipairs(f.wells) do on("supply slot " .. i, w) end
  on("continue banner", f.continue) on("daily banner", f.dailyBanner) on("event banner", f.eventBanner)
  local cards, headers = 0, 0
  for _, c in ipairs(f.list.cells) do if c:IsShown() then if c.key then cards = cards + 1 else headers = headers + 1 end end end
  o[#o + 1] = cards .. " dungeon cards" if headers > 0 then o[#o + 1] = headers .. " section headers" end
  on("more tab", f.list.more) on("contract panel", f.contract) on("next line", f.next) on("message", f.message)
  on("medal legend", f.legend) on("pick-a-dungeon hint", f.hint) on("helper hint", f.helperHint) on("team panel", f.team)
  on("team tabs", f.team.tabs)
  return table.concat(o, ", ")`));
const resultLine = () => h.lua(`local r = PuzzlesPeonsDB.lastResult; if not r then return "none" end
  local o = { r.result, (r.dungeon or "?") .. (r.stage and (":" .. r.stage) or ""), "turns " .. tostring(r.turns), "xp " .. tostring(r.xp), "gold " .. tostring(r.gold) }
  if r.result ~= "victory" then o[#o + 1] = "died on floor " .. tostring(r.floor) .. " of " .. tostring(r.floors) .. ", cause " .. tostring(r.recap and r.recap.cause) end
  o[#o + 1] = r.helper and ("helper " .. tostring(r.helper.key) .. " L" .. tostring(r.helper.level)) or "no helper"
  if r.firstClear then o[#o + 1] = "FIRST CLEAR" end
  if r.unlocked then o[#o + 1] = "unlocked " .. tostring(r.unlocked) end
  if r.unlockedStage then o[#o + 1] = "next stage " .. tostring(r.unlockedStage) end
  local rec = {}
  for _, x in ipairs(r.recruits or {}) do rec[#rec + 1] = tostring(x.key) .. (x.duplicate and "(dup)" or "") end
  if #rec > 0 then o[#o + 1] = "recruits " .. table.concat(rec, "+") end
  if r.adventurerRank and r.adventurerRank.rank ~= r.adventurerRank.from then o[#o + 1] = "RANK " .. r.adventurerRank.from .. ">" .. r.adventurerRank.rank end
  if r.currency and (r.currency.total or 0) > 0 then o[#o + 1] = "candles +" .. r.currency.total end
  local md = {}
  for _, m in ipairs(r.medals or {}) do md[#md + 1] = tostring(m.key or m.name or m) end
  if #md > 0 then o[#o + 1] = "medals " .. table.concat(md, "+") end
  local it = {}
  for _, x in ipairs(r.items or {}) do it[#it + 1] = tostring(x.key or x) end
  if #it > 0 then o[#o + 1] = "items " .. table.concat(it, "+") end
  local lv = 0
  for _ in pairs(r.levelUps or {}) do lv = lv + 1 end
  if lv > 0 then o[#o + 1] = "levelups " .. lv end
  if r.recap and r.recap.bestCombo then o[#o + 1] = "best combo " .. tostring(r.recap.bestCombo) end
  return table.concat(o, " | ")`);
const resultsShown = async () => plain(await h.lua(`local f = ${RES}; if not f then return "" end
  local o = {}
  for _, r in ipairs({ f:GetRegions() }) do if r.GetText and r:IsShown() and r:GetText() and r:GetText() ~= "" then o[#o + 1] = r:GetText() end end
  return #o`));
const walletLine = (s) => `gold ${s.gold}, candles ${s.candles}, rank ${s.rank} (${s.rankXp}), team avg L${s.teamAvg} x${s.teamSize}, owned ${s.owned}, essences ${s.essences}, idols ${s.idols}, supplies ${s.supplies}, comm ${s.comm}`;

async function leaveResults(label, important) {
  await cur();
  // Let the reveal play out, as a first-time player would watch it.
  let t = 0;
  for (; t < 30000 && (await h.lua(`return ${RES}.timeline:IsPlaying()`)); t += 250) await h.adv(250);
  await h.adv(400);
  human += HUMAN_SCREEN_S;
  if (important) {
    await shot(`results-${label}`, true);
    // The toasts earned by the run play one at a time beside the window: look again a few seconds on.
    const st = await h.lua('local s = PP_NS.Toasts.State and PP_NS.Toasts.State(); if type(s) ~= "table" then return tostring(s) end local o = {} for k, v in pairs(s) do o[#o + 1] = k .. "=" .. tostring(v) end return table.concat(o, ",")');
    h.log(`  toasts state after the reveal: ${st}`);
  }
  await h.unhover();
  await h.clickText('Continue');
  await h.adv(900);
  await cur();
}

// Team, as the game's prompts send a player there: a new creature goes into the first empty slot; "X can evolve" is
// evolved; Idols are fed to the team through Upgrades; "gold to spend" trains the lowest member that can still train.
const counts = { trainClicks: 0, awakenClicks: 0, evolves: 0, draws: 0, helperPicks: 0, contracts: 0 };
let artifactPhase = false; // review 2: the first open of a dumped save (its hints and notices are a method artifact)
let goalNow = null;        // review 2: the Next line's goal the bot is following ({ kind, target, ... })
async function teamVisit(reason) {
  await nav('team');
  const before = await h.state();
  if (first('team-screen')) await shot('team-first-visit');
  // One-time hints on Team (badges, Upgrades, assists, latents): read them, shoot them, dismiss them.
  for (let k = 0; k < (SAVE ? 10 : 4) && (await h.hasText('Got it')); k++) {
    const hint = (await h.texts()).filter((t) => /^New: |Slot 6 holds/.test(t)).join(' / ');
    h.log(`  Team hint: ${hint}${artifactPhase ? '  [METHOD ARTIFACT: first open of a dumped save]' : ''}`);
    h.log(`  NEW at ~${(human / 60).toFixed(1)} min (Team): hint "${hint.slice(0, 60)}"`);
    await shot(`team-hint-${k + 1}-${(h.ms / 1000) | 0}`);
    await h.clickText('Got it'); await h.adv(200);
    human += 5;
  }
  for (let k = 0; k < 3; k++) {
    const pick = await h.lua(`local p = PuzzlesPeonsDB.profile; local t = p.teams[p.activeTeam]; local on = {}
      local empty
      for s = 1, 5 do if t[s] then on[t[s]] = true elseif not empty then empty = s end end
      if not empty then return "" end
      local best, lv
      for uid, e in pairs(p.collection) do if not on[uid] and (not lv or e.level > lv) then best, lv = uid, e.level end end
      if not best then return "" end
      for i, c in ipairs(${TEAM}.grid.cells) do if c:IsVisible() and c.info and c.info.uid == best then return empty .. "," .. i end end
      return ""`);
    if (!pick) break;
    const [slot, cell] = String(pick).split(',');
    await h.click(`${TEAM}.slots[${slot}]`);
    await h.click(`${TEAM}.grid.cells[${cell}]`);
    await h.adv(200);
    h.log(`  Team: put a new creature in slot ${slot}`);
    if (first('team-add')) await shot('team-added-recruit');
    human += 10;
  }
  const select = async (slot) => {
    const armed = await h.lua(`return ${TEAM}.armed or 0`);
    if (armed) { await h.click(`${TEAM}.slots[${armed}]`); await h.adv(60); }
    await h.click(`${TEAM}.slots[${slot}]`); await h.click(`${TEAM}.slots[${slot}]`);
    await h.adv(100);
  };
  // Evolve whoever is ready (the nav badge and the "Next:" line both say so).
  for (let slot = 1; slot <= 5; slot++) {
    const ready = await h.lua(`local p = PuzzlesPeonsDB.profile; local uid = p.teams[p.activeTeam][${slot}]; local e = uid and p.collection[uid]
      return e ~= nil and PP_NS.Progression.canEvolve(p, e) == true`);
    if (!ready) continue;
    await select(slot);
    if (!(await h.lua(`return ${TEAM}.detail.evolve:IsVisible() and ${TEAM}.detail.evolve:IsOn()`))) continue;
    await h.hover(`${TEAM}.detail.evolve`); h.log(`  Evolve tooltip: ${await h.tip()}`); await h.unhover();
    await h.click(`${TEAM}.detail.evolve`); await h.adv(200);
    // Wave 8: a creature with two forms opens "Choose a form" first; a player picks one (the first, here).
    if (await h.lua(`return ${TEAM}.branchPicker ~= nil and ${TEAM}.branchPicker:IsShown()`)) {
      if (first('branch-picker')) await shot('team-branch-picker');
      h.log(`  Evolve: choose a form, ${plain(await h.lua(`return ${TEAM}.branchPicker.rows[1].name:GetText()`))}`);
      await h.click(`${TEAM}.branchPicker.rows[1].button`); await h.adv(200);
      human += 10;
    }
    if (first('evolve')) await shot('team-evolve-confirm');
    await h.clickText('Evolve'); await h.adv(600);
    counts.evolves++;
    h.log(`  EVOLVED slot ${slot}: now ${await h.lua(`local p = PuzzlesPeonsDB.profile; return p.collection[p.teams[p.activeTeam][${slot}]].key`)}`);
    if (first('evolved')) await shot('team-evolved');
    human += 20;
  }
  // Idols: Upgrades > Awaken, one click an awakening, a creature at a time.
  if (Number(before.idols) > 0) {
    for (let slot = 1; slot <= 5; slot++) {
      const can = await h.lua(`local p = PuzzlesPeonsDB.profile; local uid = p.teams[p.activeTeam][${slot}]; return uid ~= nil and PP_NS.Game.canAwaken(PuzzlesPeonsDB, uid) == true`);
      if (!can) continue;
      await select(slot);
      if (!(await h.lua(`return ${TEAM}.upgrades:IsVisible() and ${TEAM}.upgrades:IsOn()`))) { h.log('  Upgrades button not available'); break; }
      await h.click(`${TEAM}.upgrades`); await h.adv(250); await h.unhover();
      if (first('upgrades')) { await shot('team-upgrades-panel'); h.log(`  UPGRADES panel: ${(await h.texts()).filter((t) => t.length > 3).slice(-30).join(' / ')}`); }
      for (let k = 0; k < 9; k++) {
        if (!(await h.lua(`return ${TEAM}.upgradePanel.awaken:IsVisible() and ${TEAM}.upgradePanel.awaken:IsOn()`))) break;
        await h.click(`${TEAM}.upgradePanel.awaken`); await h.adv(150);
        counts.awakenClicks++; human += 2;
      }
      await h.click(`${TEAM}.upgradePanel.done`); await h.adv(150);
      human += 6;
    }
    h.log(`  Idols: ${before.idols} -> ${(await h.state()).idols} held after awakening the team (${counts.awakenClicks} Awaken clicks so far)`);
  }
  if (reason === 'train') {
    for (let k = 0; k < 40; k++) {
      let slot = await h.lua(`local p = PuzzlesPeonsDB.profile; local t = p.teams[p.activeTeam]; local best, lv
        for s = 1, 5 do local e = t[s] and p.collection[t[s]]
          if e and e.level < PP_NS.Progression.levelCap(e) and (not lv or e.level < lv) then best, lv = s, e.level end end
        return best or 0`);
      // Review 2: the checkpoint bot trains the member the line names (the first hour keeps the lowest member).
      if (SAVE && goalNow && goalNow.kind === 'train' && goalNow.target) {
        const ts = Number(await h.lua(`local p = PuzzlesPeonsDB.profile; local t = p.teams[p.activeTeam]
          for s = 1, 5 do if t[s] ~= nil and tostring(t[s]) == ${JSON.stringify(String(goalNow.target))} then return s end end return 0`));
        if (ts) slot = ts;
      }
      if (!slot) break;
      await select(slot);
      const g0 = Number((await h.state()).gold);
      if (g0 < 150) break;
      const on = await h.lua(`return ${TEAM}.detail.train:IsVisible() and ${TEAM}.detail.train:IsOn()`);
      if (!on) break;
      await h.click(`${TEAM}.detail.train`);
      await h.adv(120);
      const g1 = Number((await h.state()).gold);
      if (g1 === g0) break;
      counts.trainClicks++; human += 2;
      if (first('train')) await shot('team-train');
    }
  }
  // Review 2 (checkpoint mode): the late sinks the line names, as a player would pay them on Team > Upgrades.
  const slotOf = async (uid) => Number(await h.lua(`local p = PuzzlesPeonsDB.profile; local t = p.teams[p.activeTeam]
    for s = 1, 5 do if t[s] ~= nil and tostring(t[s]) == ${JSON.stringify(String(uid))} then return s end end return 0`));
  const openUpgrades = async (slot, tag) => {
    await select(slot);
    if (!(await h.lua(`return ${TEAM}.upgrades:IsVisible() and ${TEAM}.upgrades:IsOn()`))) { h.log(`  ${tag}: Upgrades button not available`); return false; }
    await h.click(`${TEAM}.upgrades`); await h.adv(250); await h.unhover();
    human += 4;
    return true;
  };
  if ((reason === 'limitBreak' || reason === 'plus') && goalNow && goalNow.target) {
    const slot = await slotOf(goalNow.target);
    if (slot && (await openUpgrades(slot, reason))) {
      if (first(`upgrades-${reason}`)) { await shot(`team-upgrades-${reason}`); h.log(`  UPGRADES (${reason}): ${(await h.texts()).filter((t) => t.length > 3).slice(-30).join(' / ')}`); }
      if (reason === 'limitBreak') {
        if (await h.lua(`return ${TEAM}.upgradePanel.limit:IsVisible() and ${TEAM}.upgradePanel.limit:IsOn()`)) {
          await h.click(`${TEAM}.upgradePanel.limit`); await h.adv(250);
          if (first('limit-confirm')) await shot('team-limit-break-confirm');
          await h.clickText('Unlock'); await h.adv(400);
          counts.limitBreaks = (counts.limitBreaks || 0) + 1; human += 10;
          h.log(`  LIMIT BREAK slot ${slot}: ${plain(await h.lua(`return ${TEAM}.upgradePanel.message.text and ${TEAM}.upgradePanel.message.text:GetText() or ""`))}`);
          if (first('limit-done')) await shot('team-limit-break-done');
        } else h.log(`  LIMIT BREAK: the Unlock button is off (${await h.lua(`local v = PP_NS.UI.Data.upgrades(${TEAM}.upgradePanel.uid); return v and v.limit and tostring(v.limit.reason) or "?"`)})`);
      } else {
        for (let k = 0; k < 10; k++) {
          const row = await h.lua(`for i, r in ipairs(${TEAM}.upgradePanel.rows) do if r.button:IsVisible() and r.button:IsOn() then return i end end return 0`);
          if (!row) break;
          await h.click(`${TEAM}.upgradePanel.rows[${row}].button`); await h.adv(120);
          counts.plusClicks = (counts.plusClicks || 0) + 1; human += 2;
        }
        h.log(`  PLUS points: ${counts.plusClicks || 0} Add point clicks so far`);
      }
      await h.click(`${TEAM}.upgradePanel.done`); await h.adv(150);
    }
  }
  // Review 2, once a session: what an evolution still needs (each member with a next form: detail and Evolve tooltip),
  // and the Upgrades and Tomes panels with the Scribe, whether or not a tome is held.
  if (SAVE && reason === 'look' && first('look-evolutions')) {
    for (let slot = 1; slot <= 5; slot++) {
      const nextForm = await h.lua(`local p = PuzzlesPeonsDB.profile; local uid = p.teams[p.activeTeam][${slot}]; local e = uid and p.collection[uid]
        local c = e and PP_NS.Creatures[e.key]; return c and (c.evolvesTo or (c.evolutions and "branch")) or ""`);
      if (!nextForm) continue;
      await select(slot);
      await h.unhover();
      await shot(`team-detail-evolves-${slot}`);
      if (await h.lua(`return ${TEAM}.detail.evolve:IsVisible()`)) { await h.hover(`${TEAM}.detail.evolve`); h.log(`  EVOLVE (slot ${slot} -> ${nextForm}): ${await h.tip()}`); await shot(`team-evolve-tip-${slot}`, true); await h.unhover(); }
      human += 6;
    }
    if (await openUpgrades(1, 'look')) {
      await shot('team-upgrades-leader');
      h.log(`  UPGRADES (leader): ${(await h.texts()).filter((t) => t.length > 3).slice(-30).join(' / ')}`);
      if (await h.lua(`return ${TEAM}.upgradePanel.tomes:IsVisible()`)) {
        await h.hover(`${TEAM}.upgradePanel.tomes`); h.log(`  Tomes button: ${await h.tip()} (on: ${await h.lua(`return ${TEAM}.upgradePanel.tomes:IsOn()`)})`); await h.unhover();
        if (await h.lua(`return ${TEAM}.upgradePanel.tomes:IsOn()`)) {
          await h.click(`${TEAM}.upgradePanel.tomes`); await h.adv(250); await h.unhover();
          await shot('team-tomes-scribe');
          h.log(`  TOMES and SCRIBE: ${(await h.texts()).filter((t) => t.length > 3).slice(-24).join(' / ')}`);
          await h.click(`${TEAM}.tomesPanel.done`); await h.adv(200);
        }
      } else h.log('  Tomes button: not shown');
      if (await h.lua(`return ${TEAM}.upgradePanel:IsShown()`)) { await h.click(`${TEAM}.upgradePanel.done`); await h.adv(150); }
    }
  }
  // Tomes: fed to the lowest team member with room, Feed max on each row, then Scribe max (#87's panel).
  if (reason === 'tomes' || (SAVE && reason !== 'look' && Number(await h.lua('local n = 0 for k, v in pairs(PuzzlesPeonsDB.profile.items) do local it = PP_NS.Items[k]; if it and it.kind == "tome" then n = n + v end end return n')) > 0)) {
    const slot = Number(await h.lua(`local p = PuzzlesPeonsDB.profile; local t = p.teams[p.activeTeam]; local best, lv
      for s = 1, 5 do local e = t[s] and p.collection[t[s]]
        if e and e.level < PP_NS.Progression.levelCap(e) and (not lv or e.level < lv) then best, lv = s, e.level end end
      return best or 0`));
    if (slot && (await openUpgrades(slot, 'tomes')) && (await h.lua(`return ${TEAM}.upgradePanel.tomes:IsVisible() and ${TEAM}.upgradePanel.tomes:IsOn()`))) {
      await h.click(`${TEAM}.upgradePanel.tomes`); await h.adv(250); await h.unhover();
      if (first('tomes-panel')) { await shot('team-tomes-panel'); h.log(`  TOMES panel: ${(await h.texts()).filter((t) => t.length > 3).slice(-24).join(' / ')}`); }
      for (let i = 1; i <= 3; i++) {
        if (await h.lua(`local r = ${TEAM}.tomesPanel.rows[${i}]; return r ~= nil and r:IsVisible() and r.feedAll:IsOn()`)) {
          await h.click(`${TEAM}.tomesPanel.rows[${i}].feedAll`); await h.adv(200); counts.tomeFeeds = (counts.tomeFeeds || 0) + 1; human += 3;
        }
      }
      if (await h.lua(`return ${TEAM}.tomesPanel.scribeAll:IsVisible() and ${TEAM}.tomesPanel.scribeAll:IsOn()`)) {
        await h.click(`${TEAM}.tomesPanel.scribeAll`); await h.adv(200); counts.scribes = (counts.scribes || 0) + 1; human += 3;
        if (first('scribe')) await shot('team-tomes-scribed');
        h.log(`  SCRIBE: ${plain(await h.lua(`return ${TEAM}.tomesPanel.message.text and ${TEAM}.tomesPanel.message.text:GetText() or ""`))}`);
      }
      h.log(`  TOMES fed to slot ${slot}: ${(await h.texts()).filter((t) => /Tome|XP|level/i.test(t)).slice(0, 8).join(' / ')}`);
      await h.click(`${TEAM}.tomesPanel.done`); await h.adv(200);
      if (await h.lua(`return ${TEAM}.upgradePanel:IsShown()`)) { await h.click(`${TEAM}.upgradePanel.done`); await h.adv(150); }
    }
  }
  const after = await h.state();
  h.log(`  Team visit (${reason}): gold ${before.gold} -> ${after.gold}, team avg L${before.teamAvg} -> L${after.teamAvg}, size ${after.teamSize}, idols ${before.idols} -> ${after.idols}`);
  await nav('home');
}

// #82: the helper question before a run: the last helper is already picked, so Start run takes it.
async function answerHelperAsk() {
  if (await h.lua(`local p = ${HOME}.helpers; return p ~= nil and p:IsShown() and p.runStart ~= nil`)) {
    const note = plain(await h.lua(`return ${HOME}.helpers.status:GetText()`));
    if (first('helper-ask')) { await shot('helper-ask'); h.log(`  HELPER ASK: ${note}`); }
    // Wave 8: the last helper gone, the question picks the best-fitting adventurer.
    if (/^Your last helper is not on offer/.test(note)) {
      if (first('helper-ask-new-lender')) { await shot('helper-ask-new-lender'); }
      h.log(`  HELPER ASK: ${note}`);
    }
    await h.click(`${HOME}.helpers.done`);
    human += 2;
  }
}

async function drawOnce() {
  const firstTime = first('draw');
  await nav('recruit');
  await h.clickText('Draw'); await h.adv(250);
  if (firstTime) {
    await shot('recruit-first-visit');
    h.log(`  Recruit: first visit, button reads "${plain(await h.lua(`return ${REC}.draw.label:GetText()`))}"`);
    await h.clickText('Pool and rates'); await h.adv(300);
    await shot('recruit-pool-and-rates');
    for (const b of ['Close', 'Pool and rates']) { if (!(await h.lua(`return ${REC}.pool:IsShown()`))) break; await h.clickText(b); await h.adv(250); }
  }
  const c0 = (await h.state()).candles;
  await h.click(`${REC}.draw`);
  await h.adv(1500);
  if (firstTime) await shot('recruit-show-machine');
  await h.adv(firstTime ? 6000 : 5000);
  const res = await h.lua('local d = PuzzlesPeonsDB.profile.draws; local r = d and d.reveal; return r and (tostring(r.key) .. " rarity " .. tostring(r.rarity) .. (r.duplicate and " duplicate" or " new")) or "none"');
  if (firstTime || /rarity 3|duplicate/.test(String(res))) await shot(`recruit-show-result-${counts.draws + 1}`);
  const c1 = (await h.state()).candles;
  counts.draws++;
  h.log(`  DRAW ${counts.draws}: ${c0} -> ${c1} Candles, got ${res}`);
  human += firstTime ? 25 : 10;
  await h.clickText('Done'); await h.adv(600);
  await cur();
  if ((await h.screen()) !== 'home') await nav('home');
}

// ------------------------------------------------------------------------------------------------ review 2: checkpoints
// A late-game session from a dumped save. The first open is a method artifact (the economy model never opens the UI, so
// the While you were away page, the Ledger, every one-time hint and every system-open notice fire now): each is shot,
// logged as METHOD ARTIFACT and dismissed. Then the bot plays as in the first hour: it follows the Next line, trains,
// evolves, awakens, pays limit breaks and plus points the line names, feeds Tomes, draws at 5 Candles, picks contracts,
// does the daily once, and plays the chain's next stage (or, with the chain done, what the line points at).
const EVENT = process.env.R78_EVENT === '1';
// R78_TOUR="zul_farrak,maraudon,..." plays each named dungeon's card once before anything else (a look at the bosses).
const TOUR = (process.env.R78_TOUR || '').split(',').filter(Boolean);
const TOURNEY = process.env.R78_TOURNEY === '1';
const KEYWORDS = /approaches|WARNING|Wave \d|last wave|stairs|Mallet|Gahz|water|Poison|redeem|statue|Hakkar|blood|RING OF LAW|Law|decree|Emperor|Thaurissan|summon|rises|shield|Ward|enrage|Bly/i;
let curDungeon = '';
const presentSeen = new Set(), presentShots = {};
const presentTick = async (t) => {
  if (t % 400) return;
  const texts = await h.evaluate(`(() => { const w = T.w(); const inTip = (r) => { for (let f = r.parent; f; f = f.parent) if (f.objectType === 'GameTooltip') return true; return false; };
    return w.findRegions((r) => r.objectType === 'FontString' && r.isVisible() && !inTip(r) && /[A-Za-z]{3}/.test(r.plainText()) && r.plainText().length >= 6).map((r) => r.plainText()); })()`);
  const fresh = [];
  for (const x of texts) { const k = `${curDungeon}|${x}`; if (!presentSeen.has(k)) { presentSeen.add(k); fresh.push(x); } }
  if (!fresh.length) return;
  const hot = fresh.filter((x) => KEYWORDS.test(x));
  if (hot.length) {
    h.log(`  PRESENTED (${curDungeon}): ${hot.join(' / ')}`);
    presentShots[curDungeon] = (presentShots[curDungeon] || 0) + 1;
    if (presentShots[curDungeon] <= 10) await shot(`present-${curDungeon}-${presentShots[curDungeon]}`);
  }
};
const goalOf = async () => {
  const g = await h.lua(`local g = ${HOME}.goal; if not (g and ${HOME}.next:IsShown()) then return "" end
    return tostring(g.kind) .. "|" .. tostring(g.target or "") .. "|" .. tostring(g.stage or "") .. "|" .. tostring(g.source or "")`);
  const [kind, target, stage, source] = String(g || '').split('|');
  return kind ? { kind, target, stage, source } : null;
};
const dismissFirstOpen = async (where) => {
  for (let k = 0; k < 8; k++) {
    if (await h.lua('return PP_NS.AwayUI ~= nil and PP_NS.AwayUI.IsShown()')) {
      await shot(`artifact-away-page-${k}`, true);
      h.log(`  METHOD ARTIFACT (${where}): While you were away: ${plain(await h.lua(`local o = {}
        local function add(f) for _, r in ipairs({ f:GetRegions() }) do if r.GetText and r:IsShown() and r:GetText() and r:GetText() ~= "" then o[#o + 1] = r:GetText() end end end
        local p = PP_NS.AwayUI.frame.panel; add(p)
        for _, row in ipairs(p.rows) do if row:IsShown() then add(row) end end
        return table.concat(o, " / ")`))}`);
      await h.click('PP_NS.AwayUI.frame.panel.ok'); await h.adv(400); human += 20;
      continue;
    }
    if (await h.lua('return PP_NS.LedgerUI.IsShown()')) {
      for (let t = 0; t < 6000 && (await h.lua('return PP_NS.LedgerUI.frame.timeline:IsPlaying()')); t += 250) await h.adv(250);
      await shot(`ledger-${k}-${(h.ms / 1000) | 0}`, true);
      h.log(`  Ledger page (${where}): ${(await h.texts(true)).filter((t) => /Day|gold|Ledger|stamp/i.test(t)).slice(0, 10).join(' / ')}`);
      await h.clickText('Continue'); await h.adv(400); human += 6;
      continue;
    }
    break;
  }
  // Notices beside the window ("New: the Bounty Board", Feat alerts, Candle toasts) queue one at a time: log them all.
  let lastTitle = '';
  for (let t = 0; t < 40000; t += 400) {
    const tt = await h.lua('local s = PP_NS.Toasts.State and PP_NS.Toasts.State(); return type(s) == "table" and s.current and (s.current.title or "toast") or ""');
    if (tt && tt !== lastTitle) {
      h.log(`  notice: ${plain(tt)}${artifactPhase ? '  [METHOD ARTIFACT]' : ''}`);
      if (first(`notice-${plain(tt).slice(0, 30)}`)) await shot(`notice-${(h.ms / 1000) | 0}`, true);
    }
    lastTitle = tt || '';
    if (!tt && t > 1200) break;
    await h.adv(400);
  }
};
const countHere = () => h.evaluate(`(() => { const w = T.w();
  const inWindow = (r) => { for (let f = r; f; f = f.parent) if (f.name === 'PuzzlesPeonsFrame') return true; return false; };
  const texts = w.findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText().trim() !== '' && inWindow(r)).length;
  const hot = w.findFrames((f) => f.isVisible && f.isVisible() && f.mouseEnabled && inWindow(f) && f.name !== 'PuzzlesPeonsFrame').length;
  return texts + ' strings, ' + hot + ' hover or click targets'; })()`);
const tour = async (tag) => {
  // Each screen a late player opens between runs, once per session: shot and text.
  for (const key of ['team', 'recruit', 'book', 'bounties']) {
    if (!(await h.lua(`return PuzzlesPeonsFrame.nav.buttons.${key}:IsOn()`))) { h.log(`${tag} ${key}: LOCKED`); continue; }
    if (key === 'team') { await teamVisit('look'); await nav('team'); } else await nav(key);
    await h.unhover();
    await shot(`${tag}-${key}`);
    h.log(`${tag} ${key} (${await countHere()}): ${(await h.texts()).slice(0, 70).join(' / ')}`);
    if (key === 'recruit') {
      for (const tab of ['Shop', 'Quartermaster', 'Draw']) {
        if (!(await h.clickText(tab))) continue;
        await h.adv(250); await h.unhover(); await shot(`${tag}-recruit-${tab.toLowerCase()}`);
        h.log(`${tag} recruit ${tab}: ${(await h.texts()).slice(0, 70).join(' / ')}`);
      }
    }
    if (key === 'bounties') {
      for (const tab of ['Weekly', 'Feats']) {
        if (!(await h.clickText(tab))) continue;
        await h.adv(250); await h.unhover(); await shot(`${tag}-bounties-${tab.toLowerCase()}`);
        h.log(`${tag} bounties ${tab}: ${(await h.texts()).slice(0, 80).join(' / ')}`);
      }
    }
  }
  await nav('home');
};
const showCard = async (key) => {
  const cell = await homeCell(key);
  if (!cell) return 0;
  if (!first(`card-${key}`)) return cell;
  await h.hover(`${HOME}.list.cells[${cell}]`); h.log(`  card tooltip ${key}: ${await h.tip()}`); await h.unhover();
  await shot(`card-${key}`);
  if (await h.lua(`local c = ${HOME}.list.cells[${cell}].stagesChip; return c ~= nil and c:IsVisible()`)) {
    await h.click(`${HOME}.list.cells[${cell}].stagesChip`); await h.adv(300); await h.unhover();
    await shot(`stages-${key}`);
    h.log(`  STAGE LIST ${key}: ${(await h.texts()).filter((t) => t.length > 3).slice(0, 60).join(' / ')}`);
    // The open list covers the card; its own chip closes it.
    if (await h.lua(`return ${HOME}.stagesOpen ~= nil`)) { await h.click(`${HOME}.stagePanel.chip`); await h.adv(300); await h.unhover(); }
  }
  human += 15;
  return homeCell(key);
};
const startCard = async (key) => {
  if (await h.lua(`return ${HOME}.stagesOpen ~= nil`)) { await h.click(`${HOME}.stagePanel.chip`); await h.adv(300); await h.unhover(); }
  const cell = await showCard(key);
  if (!cell) { h.log(`  no card for ${key}`); return false; }
  await h.click(`${HOME}.list.cells[${cell}].start`); await h.adv(400);
  await answerHelperAsk(); await h.adv(1100);
  return true;
};
const startPanelRow = async (banner, panel, pick, tag) => {
  await h.click(`${HOME}.${banner}`); await h.adv(300); await h.unhover();
  if (first(`${tag}-panel`)) { await shot(`${tag}-panel`); h.log(`  ${tag.toUpperCase()} PANEL: ${(await h.texts()).join(' / ')}`); }
  const row = Number(await h.lua(pick));
  if (!row) { h.log(`  ${tag}: nothing to start`); await h.click(`${HOME}.${panel}.close`); await h.adv(200); return false; }
  await h.click(`${HOME}.${panel}.rows[${row}].start`); await h.adv(400);
  await answerHelperAsk(); await h.adv(1100);
  return true;
};

async function checkpointSession() {
  artifactPhase = true;
  await h.evaluate(`T.w().runSlash('/pp'); true`);
  await h.adv(700);
  await h.grab();
  await h.lua(`local G = PP_NS.Game; local orig = G.startRun; PP_SEED = ${SEED}
    G.startRun = function(db, key, seed, ...) local s = PP_SEED; PP_SEED = PP_SEED + 1; return orig(db, key, s, ...) end return 1`);
  h.log(`CHECKPOINT ${SAVE} at ${new Date(saveTime() * 1000).toISOString()} for ${MINUTES} min (event ${EVENT}, tournament ${TOURNEY})`);
  await cur();
  await shot('first-open', true);
  await logNew('first open');
  await dismissFirstOpen('first open');
  await cur();
  await h.unhover();
  await shot('first-home');
  h.log(`first Home (${await countHere()}): ${await homeInventory()}`);
  h.log(`first Home "Next": ${await nextLine()} [${JSON.stringify(await goalOf())}]`);
  h.log(`first Home strings: ${(await h.texts()).join(' / ')}`);
  h.log(`wallet: ${walletLine(await h.state())}`);
  for (const [name, expr] of [['rank', 'PuzzlesPeonsFrame.adventurerRank'], ['candles', 'PuzzlesPeonsFrame.candles'], ['next', `${HOME}.next`],
    ['daily', `${HOME}.dailyBanner`], ['event', `${HOME}.eventBanner`], ['tournament', `${HOME}.tournamentBanner`]]) {
    try {
      if (!(await h.lua(`local r = ${expr}; return r ~= nil and r:IsVisible()`))) { h.log(`  tooltip ${name}: not shown`); continue; }
      await h.hover(expr); h.log(`  tooltip ${name}: ${await h.tip()}`); await shot(`first-home-tip-${name}`, true);
    } catch (e) { h.log(`  tooltip ${name}: ${String(e.message).slice(0, 80)}`); }
    await h.unhover();
  }
  await tour('start');
  await dismissFirstOpen('after the tour');
  artifactPhase = false;
  human += 90;
  h.log(`--- the session starts here (human ~${(human / 60).toFixed(1)} min after the first-open artifacts) ---`);

  let runs = 0, streak = 0, worstStreak = 0, dailyDone = false, tourneyDone = false, postChain = 0;
  const medalTries = {};
  const lost = {};
  const obeyed = {};
  const timeline = [];
  while (runs < MAX_RUNS) {
    const s = await h.state();
    h.log(`HOME before run ${runs + 1} (human ~${(human / 60).toFixed(1)} min): ${walletLine(s)}; contract ${s.contract}; cleared ${s.cleared.split(',').slice(-3).join(',')}`);
    const nl = await nextLine();
    goalNow = await goalOf();
    h.log(`  Next line: ${nl} [${goalNow ? `${goalNow.kind} ${goalNow.target} ${goalNow.stage}` : 'none'}]`);
    await logNew(`before run ${runs + 1}`);
    if (human > MINUTES * 60) break;
    if (await h.lua('return PP_NS.LedgerUI.IsShown() or (PP_NS.AwayUI ~= nil and PP_NS.AwayUI.IsShown())')) { await dismissFirstOpen(`before run ${runs + 1}`); continue; }
    if (Number(s.candles) >= 5) { await drawOnce(); continue; }
    if (await h.hasText('Choose a contract')) {
      counts.contracts++;
      await h.clickText('Choose a contract'); await h.adv(300);
      if (first('contract')) await shot('contract-picker');
      const cell = await h.lua(`for i, c in ipairs(${HOME}.picker.list.cells) do if c:IsVisible() and c.option and not c.option.owned then return i end end return 1`);
      await h.click(`${HOME}.picker.list.cells[${cell}]`); await h.adv(300); await h.unhover();
      h.log(`  CONTRACT chosen: ${(await h.state()).contract}`);
      human += 10;
      continue;
    }
    const kind = goalNow ? goalNow.kind : '';
    const once = `${runs}:${nl}`;
    const follow = { evolve: 'evolve', train: 'train', awaken: 'idols', limitBreak: 'limitBreak', plus: 'plus' }[kind] || (/can evolve/.test(nl) ? 'evolve' : '');
    if (follow && obeyed[follow] !== once) { obeyed[follow] = once; await teamVisit(follow); continue; }
    if (follow) h.log(`  LINE NOT FOLLOWED (${kind} after its Team visit): ${nl}`);
    // Upkeep a late player does every few runs whatever the line says: evolve a ready team member, awaken, feed tomes.
    if (runs > 0 && runs % 3 === 0 && obeyed.upkeep !== runs) { obeyed.upkeep = runs; await teamVisit('upkeep'); continue; }
    // Slot 6: borrow the first helper once through the card, as in the first hour; after that Start asks (#82).
    if (!firsts['helper-pick'] && (await h.lua('local D = PP_NS.UI.Data; return D.helpersOn() and not (D.pickedHelper and D.pickedHelper())'))) {
      await h.click(`${HOME}.team.cards[6]`); await h.adv(300); await h.unhover();
      if (first('helpers')) { await shot('helpers-panel'); h.log(`  HELPERS panel: ${(await h.texts()).filter((t) => t.length > 2).slice(-40).join(' / ')}`); }
      const row = await h.lua(`for i, r in ipairs(${HOME}.helpers.list.cells or {}) do if r:IsShown() and r.helper then return i end end return 0`);
      if (row) { await h.click(`${HOME}.helpers.list.cells[${row}].borrow`); await h.adv(200); counts.helperPicks++; }
      await h.click(`${HOME}.helpers.done`); await h.adv(250);
      first('helper-pick'); human += 20;
      h.log(`  helper for the next run: ${await h.lua('local D = PP_NS.UI.Data; local x = D.pickedHelper and D.pickedHelper(); return x and (x.key .. " L" .. x.level) or "none"')}`);
    }
    let started = null;
    if (EVENT && (await h.lua(`return ${HOME}.eventBanner ~= nil and ${HOME}.eventBanner:IsShown()`))) {
      if (first('event-banner')) { await h.hover(`${HOME}.eventBanner`); h.log(`  event banner tooltip: ${await h.tip()}`); await shot('event-banner-tip', true); await h.unhover(); }
      // The first stage still to win this year (its button reads Start); after all three, the event is done.
      const pick = `local p = ${HOME}.eventPanel; if not p then return 0 end for i, r in ipairs(p.rows) do if r:IsShown() and r.start:IsOn() and r.start.label and r.start.label:GetText() == "Start" then return i end end return 0`;
      if (!firsts['event-done']) {
        curDungeon = 'event';
        if (await startPanelRow('eventBanner', 'eventPanel', pick, 'event')) started = 'event'; else first('event-done');
      }
    }
    if (!started && TOURNEY && !tourneyDone && (await h.lua(`return ${HOME}.tournamentBanner ~= nil and ${HOME}.tournamentBanner:IsShown()`))) {
      tourneyDone = true;
      await h.hover(`${HOME}.tournamentBanner`); h.log(`  tournament card tooltip: ${await h.tip()}`); await shot('tournament-card-tip', true); await h.unhover();
      await h.click(`${HOME}.tournamentBanner`); await h.adv(500); await h.unhover();
      await shot('tournament-panel');
      h.log(`  TOURNAMENT PANEL: ${(await h.texts()).join(' / ')}`);
      if (await h.lua(`return ${HOME}.tournamentPanel.start:IsOn()`)) {
        curDungeon = 'tournament';
        await h.click(`${HOME}.tournamentPanel.start`); await h.adv(400); await answerHelperAsk(); await h.adv(1100);
        started = 'tournament';
      } else { h.log('  TOURNAMENT: Start is off'); await h.click(`${HOME}.tournamentPanel.close`); await h.adv(200); }
    }
    if (!started && !dailyDone && (kind === 'daily' || (await h.lua(`return ${HOME}.dailyBanner ~= nil and ${HOME}.dailyBanner:IsShown()`)))) {
      dailyDone = true;
      // The highest tier that can start (a late team plays the Greater one).
      const pick = `local p = ${HOME}.dailyPanel; local best = 0 for i, r in ipairs(p.rows or {}) do if r:IsShown() and r.start:IsOn() then best = i end end return best`;
      curDungeon = 'daily';
      if (await startPanelRow('dailyBanner', 'dailyPanel', pick, 'daily')) started = 'daily';
    }
    if (!started && kind === 'replay') {
      if (first('replay-goal')) { await shot('home-replay-goal'); await h.hover(`${HOME}.next`); h.log(`  replay goal tooltip: ${await h.tip()}`); await h.unhover(); }
      curDungeon = goalNow.target;
      await h.click(`${HOME}.next`); await h.adv(400); await answerHelperAsk(); await h.adv(1100);
      started = `replay ${goalNow.target}`;
    }
    let heroic = false;
    if (!started && TOUR.length) {
      const key = TOUR.shift();
      curDungeon = key;
      h.log(`  TOUR: ${key}`);
      if (await startCard(key)) started = key;
    }
    if (!started) {
      let key = (kind === 'dungeon' || kind === 'medal') ? goalNow.target : '';
      if (kind === 'rank') key = 'proving_grounds';
      // A medal the line names is tried twice; a team that cannot earn it (No Fire for a Fire squad) then moves on.
      if (kind === 'medal') {
        medalTries[nl] = (medalTries[nl] || 0) + 1;
        if (medalTries[nl] > 2) { if (medalTries[nl] === 3) h.log(`  MEDAL GIVEN UP after two tries: ${nl}`); key = ''; }
      }
      if (!key) {
        // The chain is done and the line has nothing the bot can do: what a finished player tries, in turn: the
        // Proving Grounds once, the last dungeon's Heroic twice, then its normal face.
        const step = postChain++;
        const pg = await h.lua('return PP_NS.Profile.isUnlocked(PuzzlesPeonsDB.profile, "proving_grounds") == true');
        if (step === 0 && pg) { key = 'proving_grounds'; h.log('  POST-CHAIN: the Proving Grounds'); }
        else if (step <= 2) heroic = true;
      }
      if (!key) {
        // No stage on the line (the chain is done): farm the last chain dungeon, as the economy model does.
        key = await h.lua(`local p = PuzzlesPeonsDB.profile; local last
          for _, k in ipairs(PP_NS.DungeonOrder) do local d = p.dungeons[k]; if d and d.unlocked and not (PP_NS.Dungeons[k] and PP_NS.Dungeons[k].ranked) then last = k end end
          return last`);
        if (first(`farm-${key}`)) h.log(`  FARM: the line says "${nl}" (${kind}); the bot replays ${key}`);
      }
      // Three defeats in a row at one card: drop back one dungeon for a run (logged; a person might do the same).
      if ((lost[key] || 0) >= 3) {
        const prev = await h.lua(`local prev for _, k in ipairs(PP_NS.DungeonOrder) do if k == "${key}" then return prev end prev = k end return nil`);
        h.log(`  BOT FALLBACK: ${lost[key]} defeats in a row at ${key}, playing ${prev} once`);
        lost[key] = 2;
        key = prev;
      }
      curDungeon = key;
      if (heroic) {
        const cell = await showCard(key);
        const on = cell && (await h.lua(`local m = ${HOME}.list.cells[${cell}].mode; return m ~= nil and m:IsVisible() and m.halves ~= nil and m.halves[2] ~= nil`));
        if (on) {
          await h.click(`${HOME}.list.cells[${cell}].mode.halves[2]`); await h.adv(300); await h.unhover();
          if (first(`heroic-face-${key}`)) { await shot(`heroic-face-${key}`); await h.hover(`${HOME}.list.cells[${cell}].start`); h.log(`  HEROIC ${key} start tooltip: ${await h.tip()}`); await h.unhover(); }
          h.log(`  POST-CHAIN: ${key} Heroic`);
          curDungeon = `${key}_heroic`;
        } else { h.log(`  POST-CHAIN: no Heroic switch on ${key}`); heroic = false; }
      }
      if (!(await startCard(key))) break;
      if (heroic) {
        const cell = await homeCell(key);
        if (cell && (await h.screen()) !== 'battle') { await h.click(`${HOME}.list.cells[${cell}].mode.halves[1]`); await h.adv(200); }
      }
      started = heroic ? `${key}:heroic` : key;
    }
    if ((await h.screen()) !== 'battle') {
      h.log(`  START REFUSED (${started}): message "${plain(await h.lua(`return ${HOME}.message.text:GetText()`))}"`);
      await shot(`start-refused-${runs}`); human += 10;
      if (obeyed.refused === runs) break;
      obeyed.refused = runs; continue;
    }
    runs++;
    const title = await h.lua('local r = PuzzlesPeonsDB.run; return r.dungeon .. (r.stage and (":" .. r.stage) or "") .. " floors " .. r.floors');
    const runKey = title.split(' ')[0];
    curDungeon = runKey.split(':')[0];
    let bossShot = false;
    const res = await playRun(h, {
      maxMoves: 160,
      onTick: presentTick,
      onMove: async (n) => {
        if (n === 0 && first(`battle-${runKey}`)) { await shot(`battle-${runKey.replace(':', '-')}`); h.log(`  battle ${runKey} first move: ${(await h.texts()).filter((t) => t.length > 12).slice(0, 12).join(' / ')}`); }
        if (!bossShot && (await h.lua('local r = PuzzlesPeonsDB.run; return r ~= nil and r.floor == r.floors'))) {
          bossShot = true;
          if (first(`boss-${runKey}`)) { await shot(`boss-${runKey.replace(':', '-')}`); h.log(`  boss floor ${runKey}: ${(await h.texts()).filter((t) => t.length > 10).slice(0, 14).join(' / ')}`); }
        }
      },
    });
    human += res.moves * HUMAN_MOVE_S + res.ms / 1000;
    const rl = await resultLine();
    h.log(`RUN ${runs} ${title}: ${res.moves} moves, ${(res.ms / 1000).toFixed(0)} s presented -> ${rl}`);
    if (/^defeat/.test(rl)) { streak++; worstStreak = Math.max(worstStreak, streak); lost[started] = (lost[started] || 0) + 1; timeline.push(`~${(human / 60).toFixed(1)} min: defeat in ${runKey} (${streak} in a row)`); }
    else { streak = 0; lost[started] = 0; }
    if (/FIRST CLEAR/.test(rl)) timeline.push(`~${(human / 60).toFixed(1)} min: ${runKey} FIRST CLEAR (run ${runs})`);
    const important = runs <= 2 || first(`results-${runKey}`) || /FIRST CLEAR|recruits|unlocked|defeat|medals|next stage/.test(rl) || /tournament|event/.test(String(started));
    const label = `${String(runs).padStart(2, '0')}-${runKey.replace(':', '-')}`;
    await leaveResults(label, important);
    if ((await h.screen()) !== 'home') await nav('home');
    await h.unhover();
    if (important) await shot(`home-after-${label}`);
    await dismissFirstOpen(`after run ${runs}`);
    if (heroic) {
      const k = String(started).split(':')[0];
      const cell = await homeCell(k);
      if (cell && (await h.lua(`local m = ${HOME}.list.cells[${cell}].mode; return m ~= nil and m:IsVisible()`))) { await h.click(`${HOME}.list.cells[${cell}].mode.halves[1]`); await h.adv(200); await h.unhover(); }
    }
  }
  const s = await h.state();
  h.log(`END after ${runs} runs, human ~${(human / 60).toFixed(1)} min, presented ${(h.ms / 1000 / 60).toFixed(1)} min: ${walletLine(s)}; contract ${s.contract}; cleared ${s.cleared}`);
  h.log(`firsts (emulated seconds): ${JSON.stringify(firsts)}`);
  h.log(`clicks: ${JSON.stringify(counts)}`);
  h.log(`TIMELINE: longest run of defeats ${worstStreak}`);
  for (const t of timeline) h.log(`  ${t}`);
  h.log(`end Home (${await countHere()}): ${await homeInventory()}; Next: ${await nextLine()}`);
  await shot('home-end');
  await tour('end');
  fsMod.writeFileSync(`${h.OUT}/checkpoint.end.SavedVariables.lua`, String(await h.saveText()));
}

try {
  if (SAVE) await checkpointSession(); else {
  await h.evaluate(`T.w().runSlash('/pp'); true`);
  await h.adv(700);
  await h.grab();
  await h.lua(`local G = PP_NS.Game; local orig = G.startRun; PP_SEED = ${SEED}
    G.startRun = function(db, key, seed, ...) local s = PP_SEED; PP_SEED = PP_SEED + 1; return orig(db, key, s, ...) end return 1`);
  await shot('starter');
  h.log(`starter screen: ${(await h.texts()).length} strings on screen`);
  await h.hover('PuzzlesPeonsFrame.candles');
  await shot('starter-candle-tooltip', true);
  await h.unhover();
  await h.clickText('Choose', { murloc: 0, kobold: 1, peon: 2 }[STARTER]);
  await h.adv(200);
  await shot('starter-confirm');
  await h.clickText('Recruit them');
  await h.adv(3000);
  await shot('starter-recruited');
  await h.clickText('To the dungeons!');
  await h.adv(700);
  await cur();
  human += 60;
  // The very first Home: before #81 the Innkeeper's Ledger stamped over it.
  const firstLedger = await h.lua('return PP_NS.LedgerUI.IsShown()');
  h.log(`first Home: ledger page shown = ${firstLedger}`);
  await logNew('first Home');
  if (firstLedger) {
    await shot('first-home-ledger', true);
    for (let t = 0; t < 6000 && (await h.lua('return PP_NS.LedgerUI.frame.timeline:IsPlaying()')); t += 250) await h.adv(250);
    await shot('first-home-ledger-stamped');
    await h.clickText('Continue'); await h.adv(400);
  }
  await h.unhover();
  await shot('first-home');
  h.log(`first Home shows: ${await homeInventory()}`);
  h.log(`first Home "Next": ${await nextLine()}`);
  h.log(`first Home strings: ${(await h.texts()).join(' / ')}`);
  h.log(`wallet: ${walletLine(await h.state())}`);
  // The tooltips a curious new player hovers first.
  for (const [name, expr, pad] of [['rank', 'PuzzlesPeonsFrame.adventurerRank', 0], ['candles', 'PuzzlesPeonsFrame.candles', 0], ['card', `${HOME}.list.cells[1]`, 0], ['stage-chip', `${HOME}.list.cells[1].stagesChip`, 0], ['helper-slot', `${HOME}.team.cards[6]`, 0]]) {
    try {
      await h.hover(expr);
      h.log(`  tooltip ${name}: ${await h.tip()}`);
      await shot(`first-home-tip-${name}`, true);
    } catch (e) { h.log(`  tooltip ${name}: no such region (${String(e.message).slice(0, 80)})`); }
    await h.unhover();
  }
  // Every nav button once, before any run: what does a new player find behind each?
  for (const key of ['team', 'recruit', 'book', 'bounties', 'settings']) {
    const locked = !(await h.lua(`return PuzzlesPeonsFrame.nav.buttons.${key}:IsOn()`));
    if (locked) {
      await h.hover(`PuzzlesPeonsFrame.nav.buttons.${key}`);
      h.log(`day-0 ${key}: LOCKED (${await h.tip()})`);
      await shot(`day0-${key}-locked`, true);
      await h.unhover();
      continue;
    }
    await nav(key);
    await shot(`day0-${key}`);
    h.log(`day-0 ${key}: ${(await h.texts()).slice(0, 60).join(' / ')}`);
    if (key === 'bounties') { await h.clickText('Feats'); await h.adv(250); await shot('day0-bounties-feats'); h.log(`day-0 feats: ${(await h.texts()).slice(0, 80).join(' / ')}`); }
    if (key === 'recruit') { h.log(`day-0 recruit: Quartermaster tab ${(await h.lua(`return ${REC}.tabs.buttons[3]:IsOn()`)) ? 'open' : 'LOCKED'}`); for (const tab of ['Shop', 'Quartermaster', 'Draw']) { await h.clickText(tab); await h.adv(250); await shot(`day0-recruit-${tab.toLowerCase()}`); h.log(`day-0 recruit ${tab}: ${(await h.texts()).slice(0, 60).join(' / ')}`); } }
  }
  await nav('home');
  human += 60;

  let lastDefeatAt = null, defeatsThere = 0, runs = 0;
  // Wave 8: the timeline the report needs: defeats in a row (the longest streak), each chain dungeon's main stage as the
  // team arrived (team level against the recommended one) and its first clear, and every run the Next line's replay goal started.
  let streak = 0, worstStreak = 0;
  const timeline = [];
  const replays = { n: 0, stages: {} };
  const done = () => firsts.draw && firsts.westfallMain && firsts.daily && firsts.bounty && firsts.contract &&
    (!UNTIL || firsts[`main-${UNTIL}`]);
  const obeyed = {};
  while (runs < MAX_RUNS) {
    const s = await h.state();
    const mins = (human / 60).toFixed(1);
    h.log(`HOME before run ${runs + 1} (human ~${mins} min): ${walletLine(s)}; contract ${s.contract}; open ${s.open}; cleared ${s.cleared}`);
    h.log(`  Next line: ${await nextLine()}`);
    h.log(`  Home shows: ${await homeInventory()}`);
    await logNew(`before run ${runs + 1}`);
    if (human > 70 * 60 && done()) break;
    if (human > MAX_MIN * 60) break;

    // The Innkeeper's Ledger page (#81: it stamps after the first run) covers Home until it is closed: read it, close it.
    if (await h.lua('return PP_NS.LedgerUI.IsShown()')) {
      for (let t = 0; t < 6000 && (await h.lua('return PP_NS.LedgerUI.frame.timeline:IsPlaying()')); t += 250) await h.adv(250);
      if (first('ledger-page')) await shot('home-ledger-page', true);
      await h.clickText('Continue'); await h.adv(400);
      human += 6;
      continue;
    }
    // Things a player does between runs, each the first time it becomes possible.
    if (Number(s.candles) >= 5) { await drawOnce(); continue; }
    const spare = await h.lua(`local p = PuzzlesPeonsDB.profile; local t = p.teams[p.activeTeam]; local n, on = 0, {}
      for sl = 1, 5 do if t[sl] then n = n + 1; on[t[sl]] = true end end
      local extra = 0 for uid in pairs(p.collection) do if not on[uid] then extra = extra + 1 end end
      return (n < 5 and extra > 0) and 1 or 0`);
    if (spare) { await teamVisit('add'); continue; }
    if (await h.hasText('Choose a contract')) {
      const firstContract = first('contract');
      counts.contracts++;
      if (firstContract) await shot('home-contract-unlocked');
      await h.clickText('Choose a contract'); await h.adv(300);
      if (firstContract) await shot('contract-picker');
      const cell = await h.lua(`for i, c in ipairs(${HOME}.picker.list.cells) do if c:IsVisible() and c.option and not c.option.owned then return i end end return 1`);
      await h.click(`${HOME}.picker.list.cells[${cell}]`); await h.adv(300);
      h.log(`  CONTRACT chosen: ${(await h.state()).contract}`);
      await h.unhover();
      if (firstContract) await shot('home-contract-set');
      human += firstContract ? 30 : 10;
      continue;
    }
    // The Bounties button: open (#81: with the first Feat; the weekly board with Westfall) and carrying its dot.
    const bountiesDot = await h.lua('return PuzzlesPeonsFrame.nav.buttons.bounties:IsOn() and (PuzzlesPeonsFrame.nav.dots == nil or PuzzlesPeonsFrame.nav.dots.bounties:IsShown())');
    if (!firsts.bounty && s.cleared.includes((await h.lua('return PP_NS.Onboarding and 1 or 0')) ? 'westfall' : 'elwynn') && bountiesDot) {
      first('bounty');
      await nav('bounties');
      await h.clickText('Weekly'); await h.adv(250);
      await shot('bounties-first-board');
      h.log(`  BOUNTIES: ${(await h.texts()).join(' / ')}`);
      await h.clickText('Feats'); await h.adv(250);
      await shot('bounties-feats');
      h.log(`  FEATS: ${(await h.texts()).join(' / ')}`);
      await nav('home');
      human += 40;
      continue;
    }
    // The daily: its banner shows after the first Elwynn clear; its Lesser tier opens with Westfall.
    const dailyOn = await h.lua(`return ${HOME}.dailyBanner ~= nil and ${HOME}.dailyBanner:IsShown()`);
    if (dailyOn && first('dailyBanner')) {
      await shot('home-daily-banner');
      await h.hover(`${HOME}.dailyBanner`); h.log(`  daily banner tooltip: ${await h.tip()}`); await shot('home-daily-banner-tip', true); await h.unhover();
      await h.click(`${HOME}.dailyBanner`); await h.adv(300); await h.unhover();
      await shot('daily-panel-before-westfall');
      h.log(`  DAILY PANEL: ${(await h.texts()).join(' / ')}`);
      await h.click(`${HOME}.dailyPanel.close`); await h.adv(200);
    }
    // What the game itself asks for: the "Next:" line's evolution and gold nudges, and the helper slot.
    const nl = await nextLine();
    const kind = await nextKind();
    // Each goal is followed once per line text between runs (wave 8: an evolution that a Train visit made ready is followed too).
    const once = `${runs}:${nl}`;
    if ((kind === 'evolve' || /can evolve/.test(nl)) && obeyed.evolve !== once) { obeyed.evolve = once; await teamVisit('evolve'); continue; }
    if ((kind === 'train' || /gold to spend/.test(nl)) && obeyed.gold !== once) { obeyed.gold = once; await teamVisit('train'); continue; }
    // Wave 8: an Idol goal is followed too (the line says awaken; before, the bot waited for three Idols).
    if (kind === 'awaken' && obeyed.awaken !== once) { obeyed.awaken = once; await teamVisit('idols'); continue; }
    // A fix the line still asks for after its Team visit: logged, since the bot then plays the stage anyway.
    if (['evolve', 'train', 'awaken', 'limitBreak', 'plus'].includes(kind)) h.log(`  LINE NOT FOLLOWED (${kind} after its Team visit): ${nl}`);
    if (Number(s.idols) >= 3 && obeyed.idols !== runs && (await h.lua(`local p = PuzzlesPeonsDB.profile; for sl = 1, 5 do local uid = p.teams[p.activeTeam][sl]; if uid and PP_NS.Game.canAwaken(PuzzlesPeonsDB, uid) then return true end end return false`))) {
      obeyed.idols = runs; await teamVisit('idols'); continue;
    }
    const helperState = await h.lua(`local D = PP_NS.UI.Data; return (D.helpersOn and D.helpersOn() and "on" or "off") .. ":" .. ((D.pickedHelper and D.pickedHelper()) and "picked" or "none")`);
    // #82: a borrow lasts one run and Start asks for the next helper; the card is used once, to borrow the first one.
    const asks = await h.lua('return PP_NS.UI.Data.helperAskDue ~= nil');
    if (helperState === 'on:none' && runs >= 1 && !(asks && firsts['helper-pick'])) {
      await h.click(`${HOME}.team.cards[6]`); await h.adv(300); await h.unhover();
      if (first('helpers')) { await shot('helpers-panel'); h.log(`  HELPERS panel: ${(await h.texts()).filter((t) => t.length > 2).slice(-40).join(' / ')}`); }
      const row = await h.lua(`for i, r in ipairs(${HOME}.helpers.list.cells or {}) do if r:IsShown() and r.helper then return i end end return 0`);
      if (row) { await h.click(`${HOME}.helpers.list.cells[${row}].borrow`); await h.adv(200); counts.helperPicks++; }
      await h.click(`${HOME}.helpers.done`); await h.adv(250);
      human += first('helper-pick') ? 20 : 6;
      h.log(`  helper for the next run: ${await h.lua('local D = PP_NS.UI.Data; local x = D.pickedHelper and D.pickedHelper(); return x and (x.key .. " L" .. x.level) or "none"')}`);
    }
    let started = null;
    // Wave 8: the "behind" goal. The line names a cleared stage to replay for XP, and a click on the line starts it.
    if (kind === 'replay') {
      const goal = String(await h.lua(`local g = ${HOME}.goal; return g and (tostring(g.target) .. ":" .. tostring(g.stage)) or ""`));
      if (first('replay-goal')) {
        await shot('home-replay-goal');
        await h.hover(`${HOME}.next`); h.log(`  replay goal tooltip: ${await h.tip()}`); await shot('home-replay-goal-tip', true); await h.unhover();
      }
      h.log(`  REPLAY goal: ${nl} (${goal})`);
      await h.click(`${HOME}.next`);
      await h.adv(400);
      await answerHelperAsk();
      await h.adv(1100);
      started = 'replay';
      replays.n++;
      replays.stages[goal] = (replays.stages[goal] || 0) + 1;
    }
    if (!started && dailyOn && !firsts.daily && s.cleared.includes('westfall')) {
      await h.click(`${HOME}.dailyBanner`); await h.adv(300); await h.unhover();
      await shot('daily-panel-open');
      h.log(`  DAILY PANEL (open): ${(await h.texts()).join(' / ')}`);
      const row = await h.lua(`for i, r in ipairs(${HOME}.dailyPanel.rows or {}) do if r:IsShown() and r.start:IsOn() then return i end end return 0`);
      if (row) { first('daily'); await h.click(`${HOME}.dailyPanel.rows[${row}].start`); await h.adv(400); await answerHelperAsk(); await h.adv(1100); started = 'daily'; }
      else { h.log('  daily: no tier can be started'); first('daily'); await h.click(`${HOME}.dailyPanel.close`); await h.adv(200); }
    }
    if (!started) {
      // The chain's frontier, as the "Next:" line points; after two defeats there, train with the gold first.
      const frontier = await h.lua(`local p = PuzzlesPeonsDB.profile; local last
        for _, k in ipairs(PP_NS.DungeonOrder) do local d = p.dungeons[k]; if d and d.unlocked and not (PP_NS.Dungeons[k] and PP_NS.Dungeons[k].ranked) then last = k end end
        return last`);
      if (lastDefeatAt === frontier && defeatsThere >= 1) { await teamVisit('train'); defeatsThere = 0; }
      const mainNext = await h.lua(`local p = PuzzlesPeonsDB.profile; local s = PP_NS.Stages.frontier(p, "${frontier}"); return s ~= nil and s.main == true and (((p.dungeons["${frontier}"] or {}).clears or 0) == 0)`);
      if (mainNext) {
        const lv = await h.lua(`local p = PuzzlesPeonsDB.profile; local t = p.teams[p.activeTeam]; local sum, n = 0, 0
          for sl = 1, 5 do local e = t[sl] and p.collection[t[sl]]; if e then sum = sum + e.level; n = n + 1 end end
          return string.format("%.1f", n > 0 and sum / n or 0)`);
        const rec = await h.lua(`return PP_NS.Dungeons["${frontier}"].recommended`);
        timeline.push(`~${(human / 60).toFixed(1)} min: ${frontier} main stage, team L${lv} (recommended ${rec})`);
      }
      const cell = await homeCell(frontier);
      if (!cell) { h.log(`no card for ${frontier}`); break; }
      if (first(`card-${frontier}`)) { await h.hover(`${HOME}.list.cells[${cell}]`); h.log(`  card tooltip ${frontier}: ${await h.tip()}`); await h.unhover(); }
      await h.click(`${HOME}.list.cells[${cell}].start`);
      await h.adv(400);
      await answerHelperAsk();
      await h.adv(1100);
      started = frontier;
    }
    if ((await h.screen()) !== 'battle') { h.log(`  START REFUSED (${started}): message "${plain(await h.lua(`return ${HOME}.message.text:GetText()`))}"`); await shot('start-refused'); break; }
    runs++;
    const title = await h.lua('local r = PuzzlesPeonsDB.run; return r.dungeon .. (r.stage and (":" .. r.stage) or "") .. " floors " .. r.floors');
    const isFirstRun = runs === 1;
    let walkShot = false;
    const res = await playRun(h, {
      onMove: async (n) => {
        if (isFirstRun && n <= 3) { await shot(`tutorial-move-${n + 1}`); h.log(`  tutorial before move ${n + 1}: ${(await h.texts()).filter((t) => t.length > 24).join(' / ')}`); }
        if (runs === 2 && n === 0) await shot('battle-second-run');
        if (!walkShot && started === 'westfall' && n === 0) { walkShot = true; await shot('battle-westfall'); }
      },
    });
    human += res.moves * HUMAN_MOVE_S + res.ms / 1000;
    const rl = await resultLine();
    h.log(`RUN ${runs} ${title}: ${res.moves} moves, ${(res.ms / 1000).toFixed(0)} s presented -> ${rl}`);
    if (/defeat/.test(rl)) { if (lastDefeatAt === started) defeatsThere++; else { lastDefeatAt = started; defeatsThere = 1; } } else if (lastDefeatAt === started) { lastDefeatAt = null; defeatsThere = 0; }
    if (/^defeat/.test(rl)) { streak++; worstStreak = Math.max(worstStreak, streak); } else streak = 0;
    const mainClear = /^victory \| ([a-z_]+) \| .*FIRST CLEAR/.exec(rl);
    if (mainClear && first(`main-${mainClear[1]}`)) timeline.push(`~${(human / 60).toFixed(1)} min: ${mainClear[1]} CLEARED (run ${runs})`);
    if (/^defeat/.test(rl)) timeline.push(`~${(human / 60).toFixed(1)} min: defeat in ${title.split(' ')[0]} (${streak} in a row)`);
    if (/unlocked westfall/.test(rl)) first('westfallOpen');
    if (/^victory \| westfall \|/.test(rl)) first('westfallMain');
    const important = runs <= 4 || /FIRST CLEAR|RANK|recruits|unlocked|defeat|medals/.test(rl);
    const label = `${String(runs).padStart(2, '0')}-${title.split(' ')[0].replace(':', '-')}`;
    await leaveResults(label, important);
    if ((await h.screen()) !== 'home') await nav('home');
    await h.unhover();
    if (important) await shot(`home-after-${label}`);
    // The Candle toasts and the Feat alerts wait for the window: let them play, and count them.
    let toasts = 0, lastTitle = '';
    for (let t = 0; t < 16000; t += 400) {
      const tt = await h.lua('local s = PP_NS.Toasts.State and PP_NS.Toasts.State(); return type(s) == "table" and s.current and (s.current.title or "toast") or ""');
      if (tt && tt !== lastTitle) { toasts++; h.log(`  toast: ${plain(tt)}`); if (toasts <= 3 && important) await shot(`toast-${label}-${toasts}`, true); }
      lastTitle = tt || '';
      if (!tt && t > 1200) break;
      await h.adv(400);
    }
  }
  const s = await h.state();
  h.log(`END after ${runs} runs, human ~${(human / 60).toFixed(1)} min, presented ${(h.ms / 1000 / 60).toFixed(1)} min: ${walletLine(s)}; contract ${s.contract}; cleared ${s.cleared}`);
  h.log(`firsts (emulated seconds): ${JSON.stringify(firsts)}`);
  h.log(`clicks: ${JSON.stringify(counts)}`);
  h.log(`TIMELINE (wave 8): longest run of defeats ${worstStreak}; replay goals followed ${replays.n} ${JSON.stringify(replays.stages)}`);
  for (const t of timeline) h.log(`  ${t}`);
  await shot('home-end');
  // The next day's first open: the ledger's second line, the first-win Candles back, Rested.
  await nav('team'); await shot('team-end');
  await h.evaluate(`T.w().advanceServerTime(${24 * 3600 + 600}); true`);
  await nav('home');
  await h.adv(300);
  await shot('next-day-home-ledger', true);
  h.log(`next day: ledger shown ${await h.lua('return PP_NS.LedgerUI.IsShown()')}; ${walletLine(await h.state())}`);
  // The save, for the economy model's sanity check and for anyone who wants to look at this profile.
  const fs = await import('node:fs'); const path = await import('node:path');
  fs.writeFileSync(path.join(h.OUT, 'newplayer.SavedVariables.lua'), String(await h.saveText()));
  } // end of the first hour (no R78_SAVE)
} catch (e) {
  console.log('EXCEPTION ' + e.stack);
  h.failed++;
  try { await h.shotScreen('np-exception', 100); } catch { /* ignore */ }
}
h.writeDiary('diary.txt');
process.exit(await h.close() ? 1 : 0);
