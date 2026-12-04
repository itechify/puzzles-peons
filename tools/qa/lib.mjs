// Shared helpers for the emulator QA scripts (tools/qa/scenarios.mjs).
// One QA object = one emulated client with the real addon plus a probe file (_Probe.lua) that:
//  - records every event log the core commits (Game.* wrappers) and every log the battle screen PRESENTED
//    in full (Battle._present -> Battle._presentDone with no Sequencer:FinishAll in between), as coverage keys;
//  - re-raises errors from core calls the UI runs inside a bare pcall (teamPreview, likelyDrops,
//    intentDamage), so they are reported instead of silently swallowed;
//  - pins run seeds (Home passes time()) so a scenario plays the same way every time;
//  - exposes PP.center(region) so clicks are computed from the real layout and then hit-tested by the emulator.
// Revision 2 (contracts, medals, camp XP) runs against the real core. The `norev2` scenario removes those core
// functions instead (QA.removeRev2), to prove the shell hides each feature when a core lacks it.
// Input is always real mouse/keyboard events at screen coordinates; Lua is used only to read state and to set
// up profiles (levels, unlocks, gold, items, teams) or a specific intent.
import path from 'node:path';
import { createWorld, loadAddonDir, memoryStore, REPO_ROOT } from '../emulator/src/node/index.js';

// Nil reads of these globals are expected: the addon (or the self-check) guards each one with `if X then`.
export const KNOWN_MISSING_GLOBALS = {
  C_EventUtils: 'Main.lua asks C_EventUtils.IsEventValid when it exists; the emulator does not have it',
  C_Sound: 'SelfCheck reports whether C_Sound exists (the emulator has only the global PlaySound)',
  UpdateAddOnMemoryUsage: 'SelfCheck: memory API probe (emulator falls back to collectgarbage)',
  GetAddOnMemoryUsage: 'SelfCheck: memory API probe',
  C_AddOnProfiler: 'SelfCheck: CPU profiler probe',
};

// Error-recovery paths that run callbacks under a bare pcall: in QA they report what they swallow.
const LOUD_PATCHES = [
  ['UI/Screens/Battle.lua', '        pcall(w.fn, 1)\n        if w.done then pcall(w.done) end', '        PP_LOUD(w.fn, 1)\n        if w.done then PP_LOUD(w.done) end'],
  ['UI/BoardView.lua', 'if self.onDragCancelled then pcall(self.onDragCancelled) end', 'if self.onDragCancelled then PP_LOUD(self.onDragCancelled) end'],
  ['UI/BoardView.lua', '  pcall(self._killAnimations, self)\n  pcall(self._layout, self)', '  PP_LOUD(self._killAnimations, self)\n  PP_LOUD(self._layout, self)'],
  ['UI/BoardView.lua', 'for _, cb in ipairs(list) do pcall(cb) end', 'for _, cb in ipairs(list) do PP_LOUD(cb) end'],
];

// #73: the Innkeeper's Ledger's daily stamp, off for the QA worlds that do not ask for it (QA's `ledger` option).
export const LEDGER_OFF = ['UI/Ledger.lua', 'UIL.AUTO = true', 'UIL.AUTO = false'];
// #82: Home's "which helper for this run?" question before a start, off for the QA worlds that do not ask for it (QA's
// `helperAsk` option), so a scenario that borrows once still starts its next run with one click.
export const HELPER_ASK_OFF = ['UI/Data/Helpers.lua', 'D.HELPER_ASK = true', 'D.HELPER_ASK = false'];
// #81: the "While you were away" page on an established save's first open, off unless a scenario asks (`away`).
export const AWAY_OFF = ['UI/Away.lua', 'AW.AUTO = true', 'AW.AUTO = false'];
// #120: the finale after the last chain clear, off unless a scenario asks (`finale`). Without it every finished-save
// scenario would find the finale over Home on its first open.
export const FINALE_OFF = ['UI/Finale.lua', 'FN.AUTO = true', 'FN.AUTO = false'];

export const PROBE = String.raw`local ADDON, ns = ...
PP_NS = ns
local PP = { com = {}, pres = {}, partial = 0, logs = 0, swallowed = {}, screens = {}, seed = nil, actives = 0 }
PP_PROBE = PP
-- Used by LOUD_PATCHES: a pcall that records what it caught.
function PP_LOUD(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then PP.swallowed[#PP.swallowed + 1] = "recovery pcall: " .. tostring(err) end
  return ok, err
end

local function keysOf(events)
  local out = {}
  local function add(k) out[#out + 1] = k end
  for _, e in ipairs(events or {}) do
    local t = e.type
    add(t)
    if t == "enemyAction" then
      add("enemyAction:" .. tostring(e.action))
      if e.preemptive then add("enemyAction:preemptive") end
      if type(e.hits) == "table" and #e.hits > 1 then add("enemyAction:multiHit") end
      if type(e.slots) == "table" and #e.slots > 1 then add("enemyAction:bindMany") end
    elseif t == "enemyStatus" then
      add("enemyStatus:" .. tostring(e.status))
      if e.phase then add("enemyStatus:phase") end
    elseif t == "statusTick" then
      add("statusTick:" .. tostring(e.what))
    elseif t == "active" then
      for _, f in ipairs(e.effects or {}) do add("active:" .. tostring(f.kind)) end
    elseif t == "attack" then
      for _, x in ipairs(e.targets or {}) do
        if x.absorbed then add("attack:absorbed") end
        if x.nullified then add("attack:nullified") end
        if x.killed then add("attack:killed") end
      end
      if e.mass then add("attack:mass") end
      if e.leaderFired then add("attack:leaderFired") end
    elseif t == "board" then
      for _, step in ipairs(e.steps or {}) do
        for _, c in ipairs(step.combos or {}) do
          if c.type == "blight" then add("board:blightCombo") end
          if c.type == "heal" then add("board:healCombo") end
          if c.type == "bomb" then add("board:bombCombo") end
          if (c.plus or 0) > 0 then add("board:plusCombo") end
        end
      end
    elseif t == "recruit" and e.duplicate then
      add("recruit:duplicate")
    end
  end
  return out
end
PP.keysOf = keysOf

local function count(set, keys) for _, k in ipairs(keys) do set[k] = (set[k] or 0) + 1 end end

-- Committed logs (what the core did).
local G = ns.Game
for _, name in ipairs({ "submitMove", "useActive", "startRun", "abandonRun", "chooseStarter", "train", "evolve", "limitBreak", "addPlus", "setAssist", "setTeamBadge" }) do
  local orig = G[name]
  G[name] = function(db, a, b, c)
    if name == "startRun" and PP.seed then b = PP.seed; PP.seed = PP.seed + 1 end
    if name == "submitMove" then
      local p = {}
      for i, v in ipairs(a or {}) do p[i] = v end
      PP.lastPath = table.concat(p, ",")
    end
    local r1, r2, r3 = orig(db, a, b, c)
    local events = (name == "submitMove" or name == "abandonRun" or name == "chooseStarter") and r1 or r2
    if type(events) == "table" then count(PP.com, keysOf(events)) end
    if name == "useActive" and r1 then PP.actives = PP.actives + 1 end
    return r1, r2, r3
  end
end

-- Core calls the UI wraps in a bare pcall: report the error, then let the caller's pcall see it as before.
local function loud(tbl, name, label)
  local orig = tbl[name]
  tbl[name] = function(...)
    local res = { n = 0 }
    local function pack(...) res.n = select("#", ...); for i = 1, res.n do res[i] = select(i, ...) end end
    pack(pcall(orig, ...))
    if not res[1] then
      PP.swallowed[#PP.swallowed + 1] = label .. ": " .. tostring(res[2])
      error(res[2], 0)
    end
    return unpack(res, 2, res.n)
  end
end
loud(G, "teamPreview", "Game.teamPreview")
loud(G, "likelyDrops", "Game.likelyDrops")
loud(ns.Combat, "intentDamage", "Combat.intentDamage")
-- Revision 2 read-only calls the shell also runs inside a pcall (ns.UI.Data).
for _, name in ipairs({ "contractsUnlocked", "contractOptions", "dungeonMedals", "trainCost" }) do
  if G[name] then loud(G, name, "Game." .. name) end
end
-- Saved teams: the tabs and the Restricted medal's verdict are read inside a pcall too.
for _, name in ipairs({ "teams", "restrictedCheck" }) do
  if G[name] then loud(G, name, "Game." .. name) end
end
if ns.Progression.evolveLevel then loud(ns.Progression, "evolveLevel", "Progression.evolveLevel") end
if ns.Skills.matches then loud(ns.Skills, "matches", "Skills.matches") end

-- Presentation: a log counts as presented when its sequence ran to the end without FinishAll (skip).
local B = ns.Screens.battle
local Seq = nil
local function hookSeq(seq)
  if Seq then return end
  Seq = getmetatable(seq).__index
  local finishAll = Seq.FinishAll
  Seq.FinishAll = function(self, ...)
    if PP.cur and self == PP.curSeq and self:IsRunning() then PP.cur.skipped = true end
    return finishAll(self, ...)
  end
end
local present = B._present
B._present = function(events)
  local S = B._state()
  if S and S.seq then hookSeq(S.seq) end
  PP.cur = { keys = keysOf(events), skipped = false }
  PP.curSeq = S and S.seq
  PP.logs = PP.logs + 1
  return present(events)
end
local presentDone = B._presentDone
B._presentDone = function(...)
  local cur = PP.cur
  PP.cur = nil
  if cur then
    if cur.skipped then PP.partial = PP.partial + 1 else count(PP.pres, cur.keys) end
  end
  return presentDone(...)
end

-- Screens: keep each built screen frame so the harness can find its widgets.
for name, def in pairs(ns.Screens) do
  if type(def) == "table" and def.create and not def.ppWrapped then
    def.ppWrapped = true
    local create = def.create
    def.create = function(...)
      local f = create(...)
      PP.screens[name] = f
      if name == "home" then PP.screens.dungeons = f end
      return f
    end
  end
end

-- Centre of a region in UIParent units (what w.click expects), or nil when it is not visible.
function PP.center(r)
  if type(r) ~= "table" or not r.IsVisible or not r:IsVisible() then return nil end
  local x, y = r:GetCenter()
  if not x then return nil end
  local k = r:GetEffectiveScale() / UIParent:GetEffectiveScale()
  return x * k, y * k
end

-- Profile setup helpers (state only).
function PP.give(key, level, skill)
  local p = PuzzlesPeonsDB.profile
  local uid = ns.Profile.addCreature(p, key, 0)
  local e = p.collection[uid]
  e.level = level or 1
  e.skill = skill or 0
  -- #54: a set-up creature is fully awakened, like one from a late save (the scenario "awaken54" checks the locked start).
  e.awoken = nil
  return uid
end
function PP.uidOf(key)
  local e = ns.Profile.findByKey(PuzzlesPeonsDB.profile, key)
  return e and e.uid
end
function PP.setLevels(level)
  for _, e in pairs(PuzzlesPeonsDB.profile.collection) do
    e.level = math.min(level, ns.Progression.maxLevel(e.key))
  end
end
function PP.unlockAll()
  local d = PuzzlesPeonsDB.profile.dungeons
  for _, key in ipairs(ns.DungeonOrder) do
    d[key] = d[key] or { clears = 0 }
    d[key].unlocked = true
    -- #64: and every lead-up stage cleared, so each card's Start plays the dungeon as it was (its main stage).
    if ns.Stages then ns.Stages.markCleared(d[key], key) end
  end
end
-- #64: marks a dungeon's lead-up stages cleared (every dungeon's without a key), so its card plays its main stage, the
-- dungeon as it was, and Game.startRun(db, key, seed) plays it (a fresh profile answers "stageLocked"). State set-up for
-- scenarios about a dungeon's own floors. The shots files use the same set-up as openDungeonLua in shots_harness.mjs.
function PP.openDungeon(key)
  local d = PuzzlesPeonsDB.profile.dungeons
  for _, k in ipairs(key and { key } or ns.DungeonOrder) do
    d[k] = d[k] or { clears = 0 }
    if ns.Stages then ns.Stages.markCleared(d[k], k) end
  end
end
PP.clearStages = PP.openDungeon -- the name the scenarios already use
-- Forces enemy i's next action (cd 1 = it acts on the next move). A "specific intent" setup.
function PP.forceIntent(i, actionKey, cd)
  local run = PuzzlesPeonsDB.run
  local e = run and run.enemies[i]
  if not e or e.dead then return false end
  e.override = actionKey
  e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(7))
  e.cd = cd or 1
  return true
end
`;

export class QA {
  // Other options (playerName, inGuild, ...) go to createWorld: two QA worlds with different player names can be
  // linked as guildmates (qa.w.link(other.w)) for the addon-message scenarios.
  // ledger: true keeps the Innkeeper's Ledger's daily stamp on (#73). It is off by default, so the scenarios written
  // before the ledger see Home and their gold as they always have.
  // helperAsk: true keeps Home's helper question before a run on (#82); off by default like the ledger.
  // away: true keeps the "While you were away" page on (#81); finale: true keeps the finale on (#120). Both off by default.
  constructor(name, { uiScale = 0.64, savedVariables, seed = 4242, anim = null, mutate = [], ledger = false, helperAsk = false, away = false, finale = false, ...worldOpts } = {}) {
    this.name = name;
    this.checks = 0;
    this.failed = 0;
    this.failures = [];
    this.notes = [];
    const addon = loadAddonDir(path.join(REPO_ROOT, 'PuzzlesPeons'));
    addon.toc += '\n_Probe.lua\n';
    addon.files['_Probe.lua'] = PROBE;
    // In-memory patches: LOUD_PATCHES (always), opts.mutate, and QA_MUTATE="file|find|replace" (to prove a
    // scenario catches a planted error). A patch whose text is gone fails loudly, so it is never silently skipped.
    const patches = [...LOUD_PATCHES, ...(ledger ? [] : [LEDGER_OFF]), ...(helperAsk ? [] : [HELPER_ASK_OFF]), ...(away ? [] : [AWAY_OFF]), ...(finale ? [] : [FINALE_OFF]), ...mutate];
    if (process.env.QA_MUTATE) patches.push(process.env.QA_MUTATE.split('|'));
    for (const f of Object.keys(addon.files)) addon.files[f] = addon.files[f].split('\r\n').join('\n');
    for (const [file, find, repl] of patches) {
      if (!addon.files[file] || !addon.files[file].includes(find)) throw new Error(`QA patch: "${find}" not in ${file}`);
      addon.files[file] = addon.files[file].split(find).join(repl);
    }
    this.store = memoryStore();
    // The server clock is pinned (2026-11-18 16:00 UTC) so nothing depends on the day a scenario runs: the
    // first win of the day pays Candles once per world. A scenario moves it with w.advanceServerTime.
    this.w = createWorld({ addon, store: this.store, uiScale, savedVariables, serverTime: 1795017600, ...worldOpts });
    this.lua1(`PP_PROBE.seed = ${seed}; return 1`);
    this.anim = anim;
    this.harvest('load');
  }

  // ------------------------------------------------------------------ basics
  lua(code) { return this.w.lua(code) || []; }
  lua1(code) { return this.lua(code)[0]; }
  check(cond, what) {
    this.checks++;
    if (!cond) { this.failed++; this.failures.push(what); console.log(`  FAIL [${this.name}] ${what}`); }
    return !!cond;
  }
  note(s) { this.notes.push(s); console.log(`  - ${s}`); }

  // Lua errors, swallowed core errors and unexpected missing globals since the last harvest.
  harvest(where) {
    const errs = this.w.getErrors();
    for (const e of errs.slice(0, 3)) {
      console.log(`  Lua error during ${where}: ${e.message}\n${String(e.stack || '').split('\n').slice(0, 6).join('\n')}`);
    }
    this.check(errs.length === 0, `no Lua errors during ${where} (got ${errs.length})`);
    if (errs.length) this.w.clearErrors();
    const swallowed = this.lua1('local s = PP_PROBE and PP_PROBE.swallowed or {}; local t = table.concat(s, " | "); if PP_PROBE then PP_PROBE.swallowed = {} end; return t') || '';
    this.check(swallowed === '', `no errors inside pcall'd core calls during ${where}: ${swallowed}`);
    const missing = this.w.getMissingGlobals().filter((g) => !(g.name in KNOWN_MISSING_GLOBALS)).map((g) => g.name);
    this.check(missing.length === 0, `no unexpected missing globals during ${where}: ${missing.join(', ')}`);
    // #115: the battle's input watchdog steps in only when the board is stuck, and the screen heals a stale hiding flag
    // (w.healed) only when one was left. A record in a scenario that did not set one up is a false alarm or a real
    // stuck board, and both fail. (watchdog115 and hiding115 set them up and clear each one.)
    const watch = this.lua1(`local w = type(PuzzlesPeonsDB) == "table" and PuzzlesPeonsDB.inputWatch
      if type(w) ~= "table" then return "" end
      local l = type(w.last) == "table" and w.last or w.healed
      if type(l) ~= "table" then return "" end
      PuzzlesPeonsDB.inputWatch = nil
      return tostring(w.count or w.healCount) .. "x " .. tostring(l.what) .. " | " .. tostring(l.state) .. " | " .. tostring(l.action) .. " | " .. tostring(l.events) .. " | " .. tostring(l.focus) .. " | " .. tostring(l.trail)`) || '';
    this.check(watch === '', `the input watchdog never stepped in during ${where}: ${watch}`);
  }

  // Makes the core look like one from before Revision 2 to the shell: the Game and Describe functions the
  // shell calls for contracts, medals and training prices are gone, and results carry no contract / camp /
  // medals fields. Progression keeps its Revision 2 rules (the core's own code calls them). In memory only;
  // the addon's files are not touched.
  removeRev2() {
    this.lua1(`local ns = PP_NS; local G = ns.Game
      for _, name in ipairs({ "contractsUnlocked", "contractOptions", "setContract", "dungeonMedals", "trainCost" }) do G[name] = nil end
      ns.Describe.medalDesc, ns.Describe.contractLine = nil, nil
      for _, name in ipairs({ "submitMove", "abandonRun" }) do
        local orig = G[name]
        G[name] = function(db, ...)
          local a, b, c = orig(db, ...)
          local r = db.lastResult
          if r then r.contract, r.camp, r.medals = nil, nil, nil end
          return a, b, c
        end
      end
      return 1`);
  }

  screen() { return this.lua1('return PP_NS.UI.current'); }
  shown() { return this.lua1('return PuzzlesPeonsFrame:IsShown()'); }
  runExists() { return this.lua1('return PuzzlesPeonsDB.run ~= nil'); }
  battleBusy() {
    return this.lua1(`local B = PP_NS.Screens.battle; local S = B._state and B._state(); if not S then return false end
      return (S.busy or (S.view and (S.view:IsDragging() or S.view:IsAnimating()))) and true or false`);
  }

  // Advance until the battle is idle (or ms pass). Returns the ms waited.
  settle(ms = 15000) {
    for (let t = 0; t < ms; t += 100) {
      this.w.advance(100);
      if (t >= 300 && this.battleBusy() === false) return t;
    }
    return ms;
  }
  advance(ms) { this.w.advance(ms); }

  // ------------------------------------------------------------------ clicking
  centerOf(expr) {
    const out = this.lua(`return PP_PROBE.center(${expr})`);
    if (out[0] === undefined || out[0] === null) return null;
    return [out[0], out[1]];
  }
  clickRegion(expr, what) {
    const c = this.centerOf(expr);
    if (!c) { this.check(false, `click ${what || expr}: not visible`); return false; }
    this.w.click(c[0], c[1]);
    this.w.advance(16);
    return true;
  }
  hoverRegion(expr) {
    const c = this.centerOf(expr);
    if (!c) return false;
    this.w.mouseMove(c[0], c[1]);
    this.w.advance(50);
    return true;
  }
  // Moves the mouse over the whole window in a grid, a frame per point: every OnEnter/tooltip builder on
  // the current screen runs. No clicks.
  hoverSweep(step = 22) {
    const f = this.w.getFrame('PuzzlesPeonsFrame');
    const r = f && f.isVisible() && this.w.uiRect(f);
    if (!r) return 0;
    let n = 0;
    for (let y = r.top - 4; y > r.bottom; y -= step) {
      for (let x = r.left + 4; x < r.right; x += step) { this.w.mouseMove(x, y); this.w.advance(16); n++; }
    }
    this.unhover();
    return n;
  }
  unhover() { this.w.mouseMove(2, 2); this.w.advance(32); }
  // The tooltip now showing, as one string of its lines (colour codes stripped); '' when hidden.
  tip() {
    const t = this.w.getFrame('GameTooltip');
    if (!t || !t.isVisible() || !t.lines) return '';
    return t.lines.map((l) => String(l.left || '').replace(/\|c[0-9a-fA-F]{8}|\|r/g, '')).join(' | ');
  }
  // Hovers a region and returns its tooltip text.
  tipOf(expr) { return this.hoverRegion(expr) ? this.tip() : ''; }
  // Mouse wheel over a region: delta < 0 scrolls down, `n` notches.
  wheel(expr, delta, n = 1) {
    if (!this.hoverRegion(expr)) return false;
    for (let k = 0; k < n; k++) { this.w.mouseWheel(delta); this.w.advance(16); }
    return true;
  }
  // Visible font strings whose text contains `s`.
  containing(s) { return this.w.findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText().includes(s)); }
  exact(s) { return this.w.findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText() === s); }
  clickText(s, nth = 0) {
    // Never a tooltip's own text: a tooltip titled like the button (the cursor may be resting on that button
    // after the last click) is not the thing to click.
    const inTooltip = (r) => { for (let f = r.parent; f; f = f.parent) if (f.objectType === 'GameTooltip') return true; return false; };
    const hits = this.exact(s).filter((r) => !inTooltip(r));
    if (!hits[nth]) return false;
    this.w.click(...this.w.centerOf(hits[nth].parent));
    this.w.advance(16);
    return true;
  }
  // The topmost button with this label (a confirm dialog's button over a same-named one below it).
  clickTopText(s) {
    const hits = this.exact(s).filter((r) => r.parent && r.parent.GetFrameLevel);
    hits.sort((a, b) => b.parent.GetFrameLevel() - a.parent.GetFrameLevel());
    if (!this.check(hits.length > 0, `button "${s}" is on screen (${this.screen()})`)) return false;
    this.w.click(...this.w.centerOf(hits[0].parent));
    this.w.advance(16);
    return true;
  }
  mustClickText(s, nth = 0) { return this.check(this.clickText(s, nth), `button "${s}" is on screen (${this.screen()})`); }
  esc() { this.w.keyDown('Escape'); this.w.keyUp('Escape'); this.w.advance(16); }
  open() { this.w.runSlash('/pp'); this.w.advance(400); }

  // ------------------------------------------------------------------ board input
  boardRect() {
    const frame = this.w.findFrames((f) => f.isVisible && f.isVisible() && f.mouseEnabled
      && ((Math.abs(f.GetWidth() - 384) < 0.5 && Math.abs(f.GetHeight() - 320) < 0.5) || (Math.abs(f.GetWidth() - 371) < 0.5 && Math.abs(f.GetHeight() - 318) < 0.5)))[0];
    return frame ? this.w.uiRect(frame) : null;
  }
  cellCenter(rect, i) {
    const cols = rect.width / rect.height > 1.18 ? 6 : 7;   // 384x320 (6x5) or 371x318 (7x6)
    const c = (i - 1) % cols, r = Math.floor((i - 1) / cols);
    const cs = rect.width / cols;
    return [rect.left + (c + 0.5) * cs, rect.top - (r + 0.5) * cs];
  }
  // Drags through cells with real mouse events. opts.stopAfter leaves the button held after that leg.
  drag(cells, opts = {}) {
    const rect = this.boardRect();
    if (!rect) { this.check(false, 'drag: no board on screen'); return false; }
    let [x, y] = this.cellCenter(rect, cells[0]);
    this.w.mouseMove(x, y); this.w.mouseDown(x, y); this.w.advance(16);
    for (let k = 1; k < cells.length; k++) {
      const [tx, ty] = this.cellCenter(rect, cells[k]);
      const steps = opts.fast ? 1 : 4;
      for (let s = 1; s <= steps; s++) {
        this.w.mouseMove(x + (tx - x) * s / steps, y + (ty - y) * s / steps);
        this.w.advance(16);
      }
      x = tx; y = ty;
      if (opts.stopAfter && k >= opts.stopAfter) return true;
    }
    this.w.mouseUp(x, y);
    this.w.advance(16);
    return true;
  }
  // A good-enough move from the addon's own board code (combos, team attributes, heal when low).
  plan(opts = {}) {
    const s = this.lua1(`
      local ns = PP_NS
      local Board, RNG = ns.Board, ns.RNG
      local run = PuzzlesPeonsDB.run
      if not run then return nil end
      PP_PROBE.planSeed = (PP_PROBE.planSeed or 7) + 101
      local rng = RNG.new(PP_PROBE.planSeed)
      local attrs = {}
      for _, m in ipairs(run.team) do attrs[m.attr] = true; if m.sub then attrs[m.sub] = true end end
      local lowHp = run.hp < run.maxHp * 0.5
      local best, bestScore = nil, -1
      for k = 1, 300 do
        local b = Board.copy(run.board)
        local start = run.startCell or rng:int(1, Board.size(run.board))   -- a forced start (#25)
        local path = { start }
        local cur = start
        for s = 1, rng:int(3, 12) do
          local c, r = Board.cr(b, cur)
          local nc, nr = c + rng:int(-1, 1), r + rng:int(-1, 1)
          if Board.inBounds(b, nc, nr) then
            local nxt = Board.idx(b, nc, nr)
            if nxt ~= cur and nxt ~= path[#path - 1] then path[#path + 1] = nxt; cur = nxt end
          end
        end
        -- Locked orbs (#18) are walls: a path that touches one is not a legal move.
        local walled = false
        for _, cell in ipairs(path) do if Board.isWall(run.board, cell) then walled = true end end
        if #path >= 2 and not walled then
          Board.applyPath(b, path)
          local res = Board.resolve(b, RNG.new(1), { noSkyfall = true })
          local score = 0
          for _, combo in ipairs(res.combos) do
            score = score + 10
            if attrs[combo.type] then score = score + 4 + combo.count end
            if combo.type == "heal" and lowHp then score = score + 15 end
            if combo.type == "blight" and ${opts.preferBlight ? 'true' : 'false'} then score = score + 25 end
          end
          if ${opts.weak ? 'true' : 'false'} then score = 1000 - score - #path end
          -- healOnly: heal the team without hurting anyone (Heal combos up, the team's attack colours down).
          if ${opts.healOnly ? 'true' : 'false'} then
            score = 1000 - #path
            for _, combo in ipairs(res.combos) do
              if combo.type == "heal" then score = score + 20 elseif attrs[combo.type] then score = score - 60 end
            end
          end
          if score > bestScore then best, bestScore = path, score end
        end
      end
      return table.concat(best, ",")`);
    return s ? s.split(',').map(Number) : null;
  }

  // ------------------------------------------------------------------ flows
  chooseStarter(key = 'kobold') {
    this.open();
    this.check(this.screen() === 'starter', `starter screen first (got ${this.screen()})`);
    const idx = { murloc: 0, kobold: 1, peon: 2 }[key];
    this.mustClickText('Choose', idx);
    this.w.advance(100);
    this.mustClickText('Recruit them');
    this.w.advance(3000);
    this.check(this.lua1('return PuzzlesPeonsDB.profile.starter') === key, 'starter committed');
    if (this.anim) this.lua1(`PuzzlesPeonsDB.settings.anim = "${this.anim}"; return 1`);
    this.mustClickText('To the dungeons!');
    this.w.advance(300);
    this.harvest('starter');
  }

  // Goes to the dungeon list (from any screen) and clicks that dungeon row's Start/Replay button.
  startDungeon(key) {
    if (!this.shown()) this.open();
    if (this.screen() === 'battle') this.mustClickText('Menu');
    // The nav button re-enters the screen, so state set up from Lua is shown.
    this.clickText('Dungeons');
    this.w.advance(200);
    this.check(this.screen() === 'home', `home screen before starting ${key} (got ${this.screen()})`);
    // Hover every visible dungeon card: runs the reward tooltip builders.
    const rows = this.lua1(`local f = PP_PROBE.screens.home; local n = 0
      for i, row in ipairs(f and f.list.cells or {}) do if row:IsVisible() then n = i end end return n`) || 0;
    for (let i = 1; i <= rows; i++) { this.hoverRegion(`PP_PROBE.screens.home.list.cells[${i}]`); this.w.advance(100); }
    this.unhover();
    const idx = this.homeCell(key);
    if (!this.check(!!idx, `dungeon row ${key} is listed`)) return false;
    this.clickRegion(`PP_PROBE.screens.home.list.cells[${idx}].start`, `${key} Start`);
    this.w.advance(1500);
    const ok = this.check(this.screen() === 'battle' && this.runExists() && this.lua1('return PuzzlesPeonsDB.run.dungeon') === key,
      `run in ${key} started from its Start button (screen ${this.screen()})`);
    this.harvest(`start ${key}`);
    return ok;
  }

  // The Home dungeon list shows three cards at a time: wheels it (real mouse wheel events) until this
  // dungeon's card is on screen. Returns the card's cell index, or null when the dungeon is not listed.
  homeCell(key) {
    const H = 'PP_PROBE.screens.home';
    const find = () => this.lua1(`for i, row in ipairs(${H}.list.cells) do if row:IsVisible() and row.key == "${key}" then return i end end return nil`);
    let idx = find();
    if (idx) return idx;
    // #86: a grouped list can put the first zone more than twelve rows away (#85 had raised the fixed 12 to 30).
    const rows = this.lua1(`return #${H}.list.items`);
    for (let k = 0; !idx && k < rows; k++) {
      const dir = this.lua1(`local l = ${H}.list
        for i, d in ipairs(l.items) do if PP_NS.UI.Data.dungeonKey(d) == "${key}" then return (i - 1 < l.offset) and 1 or -1 end end return 0`);
      if (!dir || !this.wheel(`${H}.list`, dir)) break;
      idx = find();
    }
    this.unhover();
    return idx || null;
  }

  // Ready cards the core will accept. A skill that only hits is refused while every living enemy is out of
  // reach (Revision 5, reason "noTarget"): those are listed apart, by refusedActives().
  readyActives(refused = false) {
    const s = this.lua1(`local run = PuzzlesPeonsDB.run; if not run then return "" end
      local S = PP_NS.Screens.battle._state(); local out = {}
      for i, m in ipairs(run.team) do
        if m.active and PP_NS.Actives[m.active] and (m.cd or 0) <= 0 and (m.bound or 0) <= 0 and S.cards[i]:IsVisible() then
          local ok = PP_NS.Skills.canUse(run, i)
          if (ok and true or false) == ${refused ? 'false' : 'true'} then out[#out + 1] = i end
        end
      end
      return table.concat(out, ",")`);
    return s ? s.split(',').filter(Boolean).map(Number) : [];
  }
  refusedActives() { return this.readyActives(true); }

  // Clicks every ready card (one click = use). Checks each click reached the core.
  useReadyActives(stats) {
    for (const slot of this.readyActives()) {
      if (!this.runExists()) return;
      const before = this.lua1('return PP_PROBE.actives');
      const key = this.lua1(`return PuzzlesPeonsDB.run.team[${slot}].active`);
      this.clickRegion(`PP_NS.Screens.battle._state().cards[${slot}]`, `card ${slot}`);
      const after = this.lua1('return PP_PROBE.actives');
      this.check(after === before + 1, `clicking ready card ${slot} (${key}) used the active`);
      if (stats) stats.actives.add(key);
      this.settle();
    }
  }

  // Clicks an enemy other than the current target and checks the target follows; sometimes clears it again.
  switchTarget(n) {
    // Enemies that can be targeted: alive and not out of reach (Revision 5, Shadow Port).
    const s = this.lua1(`local run = PuzzlesPeonsDB.run; local out = {}
      for i, e in ipairs(run.enemies) do if PP_NS.Combat.targetable(e) then out[#out + 1] = i end end
      return table.concat(out, ",") .. "|" .. tostring(run.target)`);
    const [alive, target] = s.split('|');
    const list = alive.split(',').filter(Boolean).map(Number);
    if (list.length < 2) return false;
    const pick = list.find((i) => String(i) !== target) || list[0];
    this.clickRegion(`PP_NS.Screens.battle._state().slots[${pick}]`, `enemy ${pick}`);
    this.check(this.lua1('return PuzzlesPeonsDB.run.target') === pick, `clicking enemy ${pick} targets it`);
    if (n % 2 === 1) {
      this.clickRegion(`PP_NS.Screens.battle._state().slots[${pick}]`, `enemy ${pick} again`);
      this.check(this.lua1('return PuzzlesPeonsDB.run.target') == null, `clicking the target again clears it`);
    }
    return true;
  }

  hoverBattle() {
    const n = this.lua1('return #PuzzlesPeonsDB.run.team');
    for (let i = 1; i <= n; i++) this.hoverRegion(`PP_NS.Screens.battle._state().cards[${i}]`);
    for (let i = 1; i <= 3; i++) this.hoverRegion(`PP_NS.Screens.battle._state().slots[${i}]`);
    this.unhover();
  }

  // The continue offer: true while the run in progress is downed and waits for the player's answer.
  downed() { return this.lua1('local r = PuzzlesPeonsDB.run; return r ~= nil and r.downed == true') === true; }
  // Answers the offer through its buttons: 'giveUp' or 'continue'. Returns false when no offer is up.
  answerContinue(how = 'giveUp') {
    if (!this.downed()) return false;
    this.settle();
    const btn = how === 'continue' ? 'accept' : 'decline';
    this.clickRegion(`PP_NS.Screens.battle._state().continue.panel.${btn}`, how === 'continue' ? 'Continue' : 'Give up');
    this.settle();
    this.w.advance(600);
    return true;
  }

  // Plays the current run to its end through the battle screen. Returns { moves, result }.
  // stall = moves per floor played deliberately weak (no combos where possible) while HP is above half, so every
  // enemy gets to act through its pattern before the team kills it.
  // onDowned: what to answer when the team falls and the continue offer comes up (the pinned clock gives most
  // worlds the Candles for it): 'giveUp' (the default: the run ends as it did before continues existed) or 'continue'.
  playRun({ actives = true, targets = true, hover = true, maxMoves = 150, onTurn = null, stats = null, preferBlight = false, stall = 0, onDowned = 'giveUp' } = {}) {
    let moves = 0, floorKey = null, onFloor = 0;
    while (this.runExists() && moves < maxMoves) {
      this.settle();
      if (!this.runExists()) break;
      if (this.downed()) { this.answerContinue(onDowned); continue; }
      // onTurn may play the turn itself: it returns 'moved' when it made a move.
      if (onTurn && onTurn(moves) === 'moved') { moves++; continue; }
      if (!this.runExists()) break;
      const fk = this.lua1('local r = PuzzlesPeonsDB.run; return r.floor .. ":" .. (r.hp * 2 > r.maxHp and "ok" or "low")');
      const [floorNow, hpState] = fk.split(':');
      if (floorNow !== floorKey) { floorKey = floorNow; onFloor = 0; }
      onFloor++;
      const weak = onFloor <= stall && hpState === 'ok';
      // While stalling, actives wait (a ready active is clicked as soon as the stall ends or HP runs low).
      if (actives && !weak) this.useReadyActives(stats);
      if (!this.runExists()) break;
      if (targets && moves % 3 === 1) this.switchTarget(moves);
      if (hover && moves % 5 === 0) this.hoverBattle();
      const cells = this.plan({ preferBlight, weak });
      if (!cells) break;
      this.drag(cells, { fast: moves % 3 === 2 });
      moves++;
      if (moves % 10 === 0) this.harvest(`move ${moves}`);
    }
    this.settle();
    this.w.advance(2500);
    const result = this.lua1('local r = PuzzlesPeonsDB.lastResult; return r and r.result or "none"');
    this.harvest('end of run');
    return { moves, result };
  }

  // On the results screen: skip the reveal with clicks, then press `button`.
  // watch: let the reveal play to its end (no skip clicks), hover the whole screen, check it goes idle.
  leaveResults(button = 'Continue', { watch = false } = {}) {
    this.check(this.screen() === 'results', `results screen (got ${this.screen()})`);
    this.unhover(); // a tooltip titled like the button must not be the click target
    if (watch) {
      let t = 0;
      for (; t < 30000 && this.lua1('return PP_PROBE.screens.results.timeline:IsPlaying()'); t += 100) this.w.advance(100);
      this.check(t < 30000, `the results reveal finishes on its own (${t} ms)`);
      this.hoverSweep();
      this.checkIdle('results screen after the reveal');
    }
    for (let k = 0; k < 20 && !this.exact(button).length; k++) {
      this.w.click(...this.w.centerOf('PuzzlesPeonsFrame')); this.w.advance(400);
    }
    this.mustClickText(button);
    this.w.advance(800);
    this.check(this.lua1('return PuzzlesPeonsDB.lastResult == nil') === true, `result acknowledged by ${button}`);
    this.harvest(`results ${button}`);
  }

  // Frames whose OnUpdate would run on the next frame (visible, script set).
  liveUpdateFrames() {
    return [...this.w.updateFrames].filter((f) => f.isVisible()).map((f) => f.debugName ? f.debugName() : String(f.name));
  }
  checkIdle(where, waitMs = 6000) {
    this.w.advance(waitMs);
    const live = this.liveUpdateFrames();
    this.check(live.length === 0, `no OnUpdate running at ${where} (${live.join(', ')})`);
  }

  coverage() {
    const read = (field) => {
      const s = this.lua1(`local t = {} for k, v in pairs(PP_PROBE.${field}) do t[#t + 1] = k .. "=" .. v end return table.concat(t, ";")`) || '';
      const out = {};
      for (const kv of s.split(';').filter(Boolean)) { const [k, v] = kv.split('='); out[k] = Number(v); }
      return out;
    };
    return { com: read('com'), pres: read('pres'), partial: this.lua1('return PP_PROBE.partial'), logs: this.lua1('return PP_PROBE.logs') };
  }

  // /reload, then reopen. The probe's counters restart, so they are folded into `carry` first.
  reload(cov) {
    if (cov) cov.add(this.coverage(), this.name);
    this.harvest('before /reload');
    this.w.reload();
    this.lua1(`PP_PROBE.seed = ${7000 + this.checks}; return 1`);
    this.harvest('after /reload');
  }
}

// Coverage accumulated across worlds and reloads.
export class Coverage {
  constructor() { this.com = {}; this.pres = {}; this.partial = 0; this.logs = 0; this.forced = new Set(); this.by = {}; }
  add(c, scenario) {
    for (const [k, v] of Object.entries(c.com)) this.com[k] = (this.com[k] || 0) + v;
    for (const [k, v] of Object.entries(c.pres)) {
      this.pres[k] = (this.pres[k] || 0) + v;
      if (scenario) (this.by[k] = this.by[k] || new Set()).add(scenario);
    }
    this.partial += c.partial || 0;
    this.logs += c.logs || 0;
  }
}

export { createWorld, loadAddonDir, memoryStore, REPO_ROOT };
