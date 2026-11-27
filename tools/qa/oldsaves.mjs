// Save migration with REAL old saves: each historical build of the addon (extracted from git) is played in the
// emulator through its own UI, saved mid-run (PLAYER_LOGOUT -> SavedVariables text), and that exact text is then
// loaded by the HEAD addon, which must resume the same run on the battle screen and finish it.
//
// Usage (repo root): node tools/qa/oldsaves.mjs [v1 v2 ... v8w v9 ... v13u] [--case=first|veteran|heroic|pending|helper|uldaman]
//   (no names = every version)
//
// Per version, up to five cases (heroic only for builds with Heroic dungeons, save v5+; helper only for builds with a slot-5
// helper, save v2 to v8):
//  - first:   starter chosen, 3 moves into the first Elwynn run (the tutorial run).
//  - veteran: a whole Elwynn run played to its result and acknowledged (gold, XP, maybe a recruit), then a
//             contract (save v3+: the contract needs a Westfall clear, which is set from Lua the way the
//             scenarios set up unlocks; the contract itself is made by that build's Game.setContract) and a
//             supply bought and packed (save v4+: that build's Game.buySupply / Game.setLoadout), then 3 moves into
//             a second Elwynn run.
//  - heroic:  Elwynn marked cleared from Lua, then that build's own Game.startRun with heroic = true, 3 moves in.
//  - pending: the first Elwynn run played to its result and left on the results screen (lastResult not acknowledged).
//  - helper:  (#62, the v9 migration) a Timber Wolf put in slot 5 from Lua (that build's helper slot) and the helper hint
//             marked seen, then 3 moves into an Elwynn run with that helper. HEAD keeps the saved team as it is, keeps the
//             run's helper flag (its leader skill plays on until the run ends), shows the helper hint again, and previews
//             the team with no helper (slot 5 is a plain fifth member now).
// Dungeons are started with the Elwynn card's Start/Replay button and moves are real drags. Run seeds are
// pinned (the UI passes time()), so every run of this script plays the same.
//
// Save v10 (#64, stages inside dungeons), checked on HEAD right after every old save loads: every lead-up stage of a
// dungeon the old save had cleared is back-filled open ({ clears = 0, backfilled = true }: it can be started, the chain
// and the main stage stay reachable, but it shows no tick and its first clear and Candle are still to win) and the card
// plays the main stage; an open dungeon that was not cleared starts at its first stage; a run in progress has no stage,
// so it is the main stage and plays on.
//
// Save v11 (#69, Ragefire Chasm after Westfall and the Stockade after Blackfathom Deeps), checked on HEAD right after every
// old save loads: an old save past an inserted dungeon (the dungeon before it cleared, or the one after it open) finds it
// open at its first stage with no clear and no stage record; one that is not past it finds it closed.
//
// Save v12 (#76, Wailing Caverns after Shadowfang Keep), checked on HEAD right after every old save loads: a save past it
// (Shadowfang cleared, or Blackfathom open) finds it open at its first stage with no clear and no stage record; one that
// is not past it finds it closed.
//
// HEAD side (tools/qa/lib.mjs QA: LOUD patches, probe, missing-global checks), with the old text as SavedVariables:
//  - loads with no Lua error and no load error; the db is version Save.CURRENT;
//  - before any input: starter, gold, collection, contract, bag and the run (id, dungeon, floor, turn, HP, board,
//    enemies, team, supplies, earnings) equal the old build's;
//  - /pp opens on the battle screen; 3 more moves; a /reload mid-run keeps it; the run plays to its result;
//  - rewards are granted once: claimed[run id] is set, and gold does not change across a /reload on the results
//    screen or the Continue click.
// #100 (review 2, finding 6), v13u only, the case "uldaman": a save the wave 9 build (50c8f31, save v13) made at rest with
// the chain cleared through Uldaman (its first Elwynn run played through its UI, the rest set from Lua with that build's
// Stages.markCleared, as the kraul case does). HEAD opens it with nothing to migrate: gold, Candles and every creature as
// they were, Zul'Farrak open and not cleared; on the first /pp (inside Winter Veil) While you were away shows wave 10's
// endgame, tournament and holiday lines (no caps line: the save saw the wave 8 page), Home under it sits on Zul'Farrak,
// and after a /reload the page does not show again.
// The old text and a JSON report are written to _scratch/oldsaves/vN/.
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { QA, createWorld, loadAddonDir, memoryStore, REPO_ROOT, LEDGER_OFF } from './lib.mjs';

// The last commit at each save version (the shell UI for a version lands after its core bump).
const VERSIONS = [
  { v: 1, commit: 'f17503b', what: 'last v1 build (8bcee50, the v1 core commit, has no starter or home screen yet)' },
  { v: 2, commit: '48ac90b', what: 'Design revision 1 (dual leader, pity)' },
  { v: 3, commit: '81e2bee', what: 'Revision 2 (contracts, medals, camp XP)' },
  { v: 4, commit: '565e070', what: 'Revision 3 (supplies, three-move tutorial)' },
  { v: 5, commit: '8e837b7', what: 'Revision 4 (Heroic dungeons)' },
  { v: 6, commit: 'a4ee060', what: 'Revision 5 (Shadowfang Keep)' },
  { v: 7, commit: '464f51c', what: 'saved teams and the board mechanics, before Blackfathom Deeps and Gnomeregan' },
  { v: 8, commit: '436e1eb', what: 'main before the PAD-parity wave (the build players have): six dungeons, save v8 without the wave fields' },
  // #54: the build installed when awakenings began to start locked. Its creatures have no `awoken` count, so every
  // awakening stays unlocked: the snapshot's "shown" (each creature's shown stats and awakening list) must not move.
  { v: 8, name: 'v8w', commit: '7afff20', what: 'feat/pad-parity at 7afff20 (the installed build): save v8 with the wave fields, awakenings always on' },
  // #64: the last v9 build (a team of six), the base of the stages work: its saves meet the v10 migration alone.
  { v: 9, commit: 'da319c4', what: 'main with the team of six (#62) and the progression research, before stages' },
  // #69: the last v10 build (stages, Adventurer Rank, stage art), the base of Ragefire Chasm and the Stockade.
  { v: 10, commit: '7e9e774', what: 'main with stages (#64), Adventurer Rank (#65) and stage art (#60), before Ragefire Chasm and the Stockade' },
  // #76: the last v11 build (wave 6: the Ledger, holiday events, Commendations), the base of Wailing Caverns.
  // #77: the same build is the last with Gnomeregan opened by the Stockade, before Razorfen Kraul.
  { v: 11, commit: '9ac6aed', what: 'main after wave 6 (#73, #74), before Wailing Caverns and Razorfen Kraul' },
  // #100: the wave 9 build (the last before the endgame, the tournament and the six new holidays), save v13 like HEAD's.
  { v: 13, name: 'v13u', commit: '50c8f31', what: 'main after wave 9 (Razorfen Downs, Uldaman), before wave 10', cases: ['uldaman'] },
];
const nameOf = (ver) => ver.name || `v${ver.v}`;
const OUT = path.join(REPO_ROOT, '_scratch', 'oldsaves');
const argv = process.argv.slice(2);
const pick = argv.filter((a) => !a.startsWith('--'));
const flags = Object.fromEntries(argv.filter((a) => a.startsWith('--')).map((a) => a.slice(2).split('=')));
const CASES = flags.case ? [flags.case] : ['first', 'veteran', 'heroic', 'pending', 'helper'];
const SEED = 4242;

// ------------------------------------------------------------------------------------------- old builds
function extract(ver) {
  const { commit } = ver;
  const dir = path.join(OUT, nameOf(ver));
  const marker = path.join(dir, 'COMMIT');
  if (fs.existsSync(marker) && fs.readFileSync(marker, 'utf8').trim() === commit && fs.existsSync(path.join(dir, 'PuzzlesPeons', 'PuzzlesPeons.toc'))) return dir;
  fs.rmSync(path.join(dir, 'PuzzlesPeons'), { recursive: true, force: true });
  fs.mkdirSync(dir, { recursive: true });
  const tar = spawnSync('git', ['archive', '--format=tar', commit, 'PuzzlesPeons'], { cwd: REPO_ROOT, maxBuffer: 1 << 30 });
  if (tar.status !== 0) throw new Error(`git archive ${commit}: ${tar.stderr}`);
  const x = spawnSync('tar', ['-x', '-f', '-'], { cwd: dir, input: tar.stdout, maxBuffer: 1 << 30 }); // cwd, not -C: GNU tar reads C: as a host
  if (x.status !== 0) throw new Error(`tar -x into ${dir}: ${x.stderr}`);
  fs.writeFileSync(marker, commit + '\n');
  return dir;
}

// Snapshot of what a migration must keep, as "key\tvalue" lines. Runs in either build.
const SNAPSHOT = `
local db = PuzzlesPeonsDB
local function ser(v)
  if type(v) ~= "table" then return tostring(v) end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) local ta, tb = type(a), type(b) if ta ~= tb then return ta < tb end return a < b end)
  local out = {}
  for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. ser(v[k]) end
  return "{" .. table.concat(out, ",") .. "}"
end
local s = {}
local function put(k, v) s[#s + 1] = k .. "\\t" .. tostring(v) end
local p, run = type(db.profile) == "table" and db.profile or {}, db.run
put("version", db.version)
put("starter", p.starter)
put("gold", p.gold)
local coll = {}
for uid, c in pairs(type(p.collection) == "table" and p.collection or {}) do
  coll[#coll + 1] = tostring(uid) .. ":" .. tostring(c.key) .. ":L" .. tostring(c.level) .. ":xp" .. tostring(c.xp) .. ":s" .. tostring(c.skill)
    .. ":a" .. tostring(c.awoken)
end
table.sort(coll)
put("collection", table.concat(coll, " "))
-- #54: what each creature brings to a run (Run.shownStats: stats and the awakening list), in builds that have it.
local Run = PP_NS and PP_NS.Run
if Run and Run.shownStats then
  local shown = {}
  for uid, c in pairs(type(p.collection) == "table" and p.collection or {}) do
    if PP_NS.Creatures[c.key] then
      local st = Run.shownStats(c)
      shown[#shown + 1] = tostring(uid) .. ":" .. st.hp .. "/" .. st.atk .. "/" .. st.rcv .. ":" .. table.concat(st.awakenings or {}, "+")
    end
  end
  table.sort(shown)
  put("shown", table.concat(shown, " "))
end
put("contract", ser(p.contract))
put("bag", ser(p.bag))
put("team1", ser(type(p.teams) == "table" and p.teams[1] or nil))
put("activeTeam", p.activeTeam)
put("helperHint", tostring(type(p.tutorial) == "table" and p.tutorial.helperHint))
put("lastResult", db.lastResult and "yes" or "no")
put("run", run and "yes" or "no")
if run then
  put("run.id", run.id) put("run.dungeon", run.dungeon) put("run.floor", run.floor) put("run.turn", run.turn)
  put("run.hp", run.hp) put("run.maxHp", run.maxHp) put("run.rcv", run.rcv) put("run.rng", run.rng)
  put("run.board", ser(run.board))
  local en = {}
  for i, e in ipairs(run.enemies or {}) do en[i] = tostring(e.key) .. ":" .. tostring(e.hp) .. "/" .. tostring(e.maxHp) end
  put("run.enemies", table.concat(en, " "))
  local tm = {}
  for i, m in ipairs(run.team or {}) do tm[i] = tostring(m.uid) .. ":" .. tostring(m.key) .. ":L" .. tostring(m.level) end
  put("run.team", table.concat(tm, " "))
  -- #62: which members are flagged as the helper (and whether borrowed); the migration keeps a run's snapshot.
  local hm = {}
  for i, m in ipairs(run.team or {}) do if m.helper then hm[#hm + 1] = tostring(i) .. (m.borrowed and "b" or "") end end
  put("run.helper", table.concat(hm, " "))
  -- #54: a run in progress keeps its members' awakenings and stats exactly.
  local ta = {}
  for i, m in ipairs(run.team or {}) do ta[i] = tostring(m.hp) .. "/" .. tostring(m.atk) .. "/" .. tostring(m.rcv) .. ":" .. table.concat(m.awakenings or {}, "+") end
  put("run.teamAwaken", table.concat(ta, " "))
  put("run.supplies", ser(run.supplies))
  put("run.earned", ser(run.earned))
end
return table.concat(s, "\\n")`;
const parseSnap = (s) => Object.fromEntries(String(s || '').split('\n').filter(Boolean).map((l) => { const i = l.indexOf('\t'); return [l.slice(0, i), l.slice(i + 1)]; }));

// v9 -> v10 (#64): the stage rule, read on HEAD right after the old save loaded (before any input). Returns "ok" or
// what broke it. A run in progress must still be its dungeon's main stage (no stage key).
const STAGES_V10 = `local p, S = PuzzlesPeonsDB.profile, PP_NS.Stages
local bad = {}
for _, k in ipairs(PP_NS.DungeonOrder) do
  local prog = p.dungeons[k]
  if type(prog) == "table" and prog.unlocked == true then
    local f = S.frontier(p, k)
    if (tonumber(prog.clears) or 0) >= 1 then
      if not f.main then bad[#bad + 1] = k .. " cleared but its card starts at stage " .. f.index end
      for _, s in ipairs(S.list(k)) do
        local r = not s.main and type(prog.stages) == "table" and prog.stages[s.key] or nil
        if not s.main then
          if not (type(r) == "table" and r.clears == 0 and r.best == nil and r.backfilled == true) then bad[#bad + 1] = k .. ":" .. s.key .. " not back-filled" end
          if not S.isOpen(p, k, s.key) then bad[#bad + 1] = k .. ":" .. s.key .. " not open" end
          if S.cleared(p, k, s.key) then bad[#bad + 1] = k .. ":" .. s.key .. " shows cleared" end
        end
      end
    elseif f.index ~= 1 then
      bad[#bad + 1] = k .. " open, not cleared, but starts at stage " .. f.index
    end
  end
end
local run = PuzzlesPeonsDB.run
if run and run.stage ~= nil then bad[#bad + 1] = "the run has a stage: " .. tostring(run.stage) end
return #bad == 0 and "ok" or table.concat(bad, "; ")`;
function checkStagesV10(qa, ver, rep) {
  if (ver.v >= 10) return;
  const r = qa.lua1(STAGES_V10);
  rep.notes.push(`HEAD: v10 stages ${r}`);
  qa.check(r === 'ok', `v10 back-fills the stages of every cleared dungeon open, not cleared, and keeps the run on its main stage (${r})`);
}

// v10 -> v11 (#69): the inserted dungeons. Each is open, uncleared and stage-less when the save is past it, closed otherwise.
const DUNGEONS_V11 = `local p = PuzzlesPeonsDB.profile
local bad = {}
for _, k in ipairs({ "ragefire", "stockade" }) do
  local d = PP_NS.Dungeons[k]
  local past = false
  for before, def in pairs(PP_NS.Dungeons) do
    local prog = p.dungeons[before]
    if def.unlock == k and type(prog) == "table" and (tonumber(prog.clears) or 0) >= 1 then past = true end
  end
  local after = p.dungeons[k == "stockade" and "gnomeregan" or d.unlock]
  if type(after) == "table" and after.unlocked == true then past = true end
  local prog = p.dungeons[k]
  local open = type(prog) == "table" and prog.unlocked == true
  if past and not (open and (tonumber(prog.clears) or 0) == 0 and prog.stages == nil) then bad[#bad + 1] = k .. " not opened at its first stage" end
  if not past and open then bad[#bad + 1] = k .. " opened for a save not past it" end
  if past then bad[#bad + 1] = "(" .. k .. " opened)" end
end
local real = {}
for _, b in ipairs(bad) do if b:sub(1, 1) ~= "(" then real[#real + 1] = b end end
return #real == 0 and ("ok " .. table.concat(bad, " ")) or table.concat(real, "; ")`;
function checkDungeonsV11(qa, ver, rep) {
  if (ver.v >= 11) return;
  const r = qa.lua1(DUNGEONS_V11);
  rep.notes.push(`HEAD: v11 dungeons ${r}`);
  qa.check(String(r).startsWith('ok'), `v11 opens Ragefire Chasm and the Stockade for a save past them, at their first stage, and no other (${r})`);
}

// v11 -> v12 (#76): Wailing Caverns, open, uncleared and stage-less when the save is past it, closed otherwise.
const DUNGEONS_V12 = `local p = PuzzlesPeonsDB.profile
local sf, bf, wc = p.dungeons.shadowfang, p.dungeons.blackfathom, p.dungeons.wailing_caverns
local past = (type(sf) == "table" and (tonumber(sf.clears) or 0) >= 1) or (type(bf) == "table" and bf.unlocked == true)
local open = type(wc) == "table" and wc.unlocked == true
if past and not (open and (tonumber(wc.clears) or 0) == 0 and wc.stages == nil) then return "not opened at its first stage" end
if not past and open then return "opened for a save not past it" end
return past and "ok (opened)" or "ok (closed)"`;
function checkDungeonsV12(qa, ver, rep) {
  if (ver.v >= 12) return;
  const r = qa.lua1(DUNGEONS_V12);
  rep.notes.push(`HEAD: v12 Wailing Caverns ${r}`);
  qa.check(String(r).startsWith('ok'), `v12 opens Wailing Caverns for a save past Shadowfang, at its first stage, and for no other (${r})`);
}

// Fields a migration may change on purpose, by the version that changes them (see Core/Save.lua MIGRATIONS).
function expectedChange(key, fromV, oldVal, newVal) {
  if (key === 'version') return true;
  // #54: a build without Run.shownStats has no "shown" line to compare with.
  if (key === 'shown' && oldVal === undefined) return true;
  // v3 -> v4: the bag and a run's supplies start empty.
  if (fromV < 4 && key === 'bag' && oldVal === 'nil' && newVal === '{}') return true;
  if (fromV < 4 && key === 'run.supplies' && oldVal === 'nil' && newVal === '{}') return true;
  // v8 -> v9 (#62): the helper hint shows again (slot 6 is the helper now).
  if (fromV < 9 && key === 'helperHint' && oldVal === 'true' && newVal === 'false') return true;
  // A build before the hint had no flag; Profile.repair fills it.
  if (key === 'helperHint' && (oldVal === 'nil' || oldVal === undefined) && newVal === 'false') return true;
  return false;
}

const BATTLE_BUSY = `local B = PP_NS.Screens.battle; local S = B._state and B._state(); if not S then return false end
  return (S.busy or (S.view and (S.view:IsDragging() or S.view:IsAnimating()))) and true or false`;
const PLAN = `local ns = PP_NS
  local Board, RNG = ns.Board, ns.RNG
  local run = PuzzlesPeonsDB.run
  if not run then return nil end
  PP_PLAN_SEED = (PP_PLAN_SEED or 7) + 101
  local rng = RNG.new(PP_PLAN_SEED)
  local attrs = {}
  for _, m in ipairs(run.team) do attrs[m.attr] = true; if m.sub then attrs[m.sub] = true end end
  local lowHp = run.hp < run.maxHp * 0.5
  local best, bestScore = nil, -1
  for k = 1, 300 do
    local b = Board.copy(run.board)
    local start = rng:int(1, 30)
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
    if #path >= 2 then
      Board.applyPath(b, path)
      local res = Board.resolve(b, RNG.new(1), { noSkyfall = true })
      local score = 0
      for _, combo in ipairs(res.combos) do
        score = score + 10
        if attrs[combo.type] then score = score + 4 + combo.count end
        if combo.type == "heal" and lowHp then score = score + 15 end
      end
      if score > bestScore then best, bestScore = path, score end
    end
  end
  return table.concat(best, ",")`;

// One emulated client running an old build. Input is real mouse events; Lua is used to read state, pin the run
// seed and (veteran case) make that build's own core calls for a contract and supplies.
class OldClient {
  constructor(dir, label) {
    this.label = label;
    this.problems = [];
    const addon = loadAddonDir(path.join(dir, 'PuzzlesPeons'));
    // Old builds cropped the masked portrait icon with SetTexCoord, which the client refuses ("Cannot set tex coords
    // when texture has mask"; fixed in 464f51c, and the emulator raises it since). The crop is cosmetic and has nothing
    // to do with the save, so the old build gets the same guard in memory before it plays.
    for (const [name, src] of Object.entries(addon.files)) {
      if (/Models\.lua$/.test(name) && src.includes('SetMask(')) {
        addon.files[name] = src.replace(/^(\s*)icon:SetTexCoord\(([^)]*)\)\s*$/m, '$1if not icon.SetMask then icon:SetTexCoord($2) end');
      }
    }
    // #76: a build with the Innkeeper's Ledger (#73; the v11 build on) stamps it on the first Home of the day. The old
    // side turns that off the way HEAD's QA worlds do (lib.mjs LEDGER_OFF), so Home's Start button takes the click.
    for (const [name, src] of Object.entries(addon.files)) {
      if (name.replace(/\\/g, '/').endsWith(LEDGER_OFF[0]) && src.includes(LEDGER_OFF[1])) addon.files[name] = src.replace(LEDGER_OFF[1], LEDGER_OFF[2]);
    }
    addon.toc += '\n_OldProbe.lua\n';
    addon.files['_OldProbe.lua'] = `local ADDON, ns = ...
PP_NS = ns
local G = ns.Game
local orig = G.startRun
PP_SEED = ${SEED}
G.startRun = function(db, key, seed, ...)
  local s = PP_SEED
  PP_SEED = PP_SEED + 1
  return orig(db, key, s, ...)
end`;
    this.store = memoryStore();
    this.w = createWorld({ addon, store: this.store });
    this.harvest('load');
  }
  lua1(code) { const out = this.w.lua(code); return out ? out[0] : undefined; }
  fail(what) { this.problems.push(what); console.log(`  FAIL [${this.label}] ${what}`); }
  check(cond, what) { if (!cond) this.fail(what); return !!cond; }
  harvest(where) {
    const errs = this.w.getErrors();
    for (const e of errs.slice(0, 3)) this.fail(`old build Lua error during ${where}: ${e.message}`);
    this.w.clearErrors();
  }
  screen() { return this.lua1('return PP_NS.UI.current'); }
  exact(s) { return this.w.findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText() === s); }
  clickText(s, nth = 0) {
    const hits = this.exact(s);
    if (!hits[nth]) return false;
    this.w.click(...this.w.centerOf(hits[nth].parent));
    this.w.advance(16);
    return true;
  }
  mustClick(s, nth = 0) { return this.check(this.clickText(s, nth), `button "${s}" on screen (${this.screen()})`); }
  unhover() { this.w.mouseMove(2, 2); this.w.advance(32); }
  settle(ms = 15000) {
    for (let t = 0; t < ms; t += 100) {
      this.w.advance(100);
      if (t >= 300 && this.lua1(BATTLE_BUSY) === false) return t;
    }
    return ms;
  }
  boardRect() {
    const f = this.w.findFrames((x) => x.isVisible && x.isVisible() && x.mouseEnabled && ((Math.abs(x.GetWidth() - 384) < 0.5 && Math.abs(x.GetHeight() - 320) < 0.5) || (Math.abs(x.GetWidth() - 371) < 0.5 && Math.abs(x.GetHeight() - 318) < 0.5)))[0];
    return f ? this.w.uiRect(f) : null;
  }
  drag(cells) {
    const rect = this.boardRect();
    if (!this.check(!!rect, 'a board on screen')) return false;
    const at = (i) => { const cols = rect.width / rect.height > 1.18 ? 6 : 7, c = (i - 1) % cols, r = Math.floor((i - 1) / cols), cs = rect.width / cols; return [rect.left + (c + 0.5) * cs, rect.top - (r + 0.5) * cs]; };
    let [x, y] = at(cells[0]);
    this.w.mouseMove(x, y); this.w.mouseDown(x, y); this.w.advance(16);
    for (let k = 1; k < cells.length; k++) {
      const [tx, ty] = at(cells[k]);
      for (let s = 1; s <= 4; s++) { this.w.mouseMove(x + (tx - x) * s / 4, y + (ty - y) * s / 4); this.w.advance(16); }
      x = tx; y = ty;
    }
    this.w.mouseUp(x, y); this.w.advance(16);
    return true;
  }
  move() {
    this.settle();
    const plan = this.lua1(PLAN);
    if (!plan) return false;
    this.drag(plan.split(',').map(Number));
    this.settle();
    return true;
  }

  open() { this.w.runSlash('/pp'); this.w.advance(400); }
  chooseStarter() {
    this.open();
    this.check(this.screen() === 'starter', `starter screen first (got ${this.screen()})`);
    this.mustClick('Choose', 1); // the Kobold squad
    this.w.advance(100);
    this.mustClick('Recruit them');
    this.w.advance(3000);
    this.check(this.lua1('return PuzzlesPeonsDB.profile.starter') === 'kobold', 'starter committed');
    this.mustClick('To the dungeons!');
    this.w.advance(300);
    this.harvest('starter');
  }
  // The Elwynn card is the first card: its button is the topmost Start/Replay label.
  startElwynn() {
    if (this.screen() !== 'home') this.clickText('Dungeons');
    this.w.advance(200);
    const btns = [...this.exact('Start'), ...this.exact('Replay')]
      .map((r) => ({ r, top: this.w.uiRect(r).top })).sort((a, b) => b.top - a.top);
    if (!this.check(btns.length > 0, `a Start button on ${this.screen()}`)) return false;
    this.w.click(...this.w.centerOf(btns[0].r.parent));
    this.w.advance(1500);
    this.harvest('start Elwynn');
    return this.check(this.screen() === 'battle' && this.lua1('return PuzzlesPeonsDB.run and PuzzlesPeonsDB.run.dungeon') === 'elwynn',
      `Elwynn run started from its Start button (screen ${this.screen()})`);
  }
  playToEnd(max = 150) {
    let n = 0;
    while (this.lua1('return PuzzlesPeonsDB.run ~= nil') && n < max) { if (!this.move()) break; n++; }
    this.settle(); this.w.advance(2500);
    this.harvest('first run');
    return { moves: n, result: this.lua1('local r = PuzzlesPeonsDB.lastResult; return r and r.result or "none"') };
  }
  leaveResults() {
    this.check(this.screen() === 'results', `results screen (got ${this.screen()})`);
    this.unhover();
    for (let k = 0; k < 20 && !this.exact('Continue').length; k++) { this.w.click(...this.w.centerOf('PuzzlesPeonsFrame')); this.w.advance(400); }
    this.mustClick('Continue');
    this.w.advance(800);
    this.check(this.lua1('return PuzzlesPeonsDB.lastResult == nil') === true, 'result acknowledged');
    this.harvest('results');
  }
}

// ------------------------------------------------------------------------------------------- one case
function runCase(ver, dir, kind) {
  const label = `${nameOf(ver)}/${kind}`;
  const rep = { version: ver.v, name: nameOf(ver), commit: ver.commit, case: kind, old: {}, head: {}, problems: [], notes: [] };
  console.log(`== ${label} (${ver.commit}: ${ver.what})`);

  // ---- old build: play to a mid-run state and log out
  const old = new OldClient(dir, label);
  old.chooseStarter();
  if (kind === 'veteran') {
    old.startElwynn();
    const r = old.playToEnd();
    rep.notes.push(`old build: first Elwynn run ${r.result} in ${r.moves} moves`);
    old.leaveResults();
    if (old.lua1('return PP_NS.Game.setContract ~= nil')) {
      // A contract needs a Westfall clear. Set that up like the scenarios set unlocks; the contract is the build's own.
      const c = old.lua1(`local db = PuzzlesPeonsDB; local d = db.profile.dungeons
        d.westfall = type(d.westfall) == "table" and d.westfall or {}
        d.westfall.clears = math.max(1, tonumber(d.westfall.clears) or 0); d.westfall.unlocked = true
        local opts = PP_NS.Game.contractOptions(db)
        local ok, why = PP_NS.Game.setContract(db, opts[1].key)
        return ok and opts[1].key or ("refused " .. tostring(why))`);
      rep.notes.push(`old build: contract ${c}`);
      old.check(!String(c).startsWith('refused'), `contract set (${c})`);
    }
    if (old.lua1('return PP_NS.Game.buySupply ~= nil')) {
      const s = old.lua1(`local db = PuzzlesPeonsDB; local best
        for key, s in pairs(PP_NS.Supplies) do if not best or s.cost < PP_NS.Supplies[best].cost or (s.cost == PP_NS.Supplies[best].cost and key < best) then best = key end end
        -- A first run lost by the plan bot leaves too little gold (the v9 build's Kobold squad of four): top it up to the price.
        if db.profile.gold < PP_NS.Supplies[best].cost then db.profile.gold = PP_NS.Supplies[best].cost end
        local ok, why = PP_NS.Game.buySupply(db, best, 1)
        if not ok then return "refused " .. tostring(why) .. " (" .. best .. ", gold " .. tostring(db.profile.gold) .. ")" end
        local ok2, why2 = PP_NS.Game.setLoadout(db, { best })
        return ok2 and best or ("loadout refused " .. tostring(why2))`);
      rep.notes.push(`old build: supply ${s}`);
      old.check(!String(s).includes('refused'), `supply bought and packed (${s})`);
    }
    // Re-enter Home so the cards show the state set up from Lua.
    old.clickText('Team'); old.w.advance(200); old.clickText('Dungeons'); old.w.advance(200);
  }
  if (kind === 'heroic') {
    const h = old.lua1(`local db = PuzzlesPeonsDB; local d = db.profile.dungeons
      d.elwynn = type(d.elwynn) == "table" and d.elwynn or {}
      d.elwynn.clears = math.max(1, tonumber(d.elwynn.clears) or 0); d.elwynn.unlocked = true
      -- Heroic opens with the Cleared medal (Game.heroicUnlocked in those builds).
      db.profile.medals = db.profile.medals or {}; db.profile.medals.elwynn = db.profile.medals.elwynn or {}
      db.profile.medals.elwynn.cleared = true
      -- A team that can live through Heroic Elwynn's first floors (a level 1 squad is down before HEAD gets a move).
      for _, e in pairs(db.profile.collection) do e.level = 12 end
      if db.profile.tutorial then db.profile.tutorial.drag = true end
      local run, why = PP_NS.Game.startRun(db, "elwynn", 1, { heroic = true })
      if not run then return "refused " .. tostring(why) end
      PP_NS.UI.Show("battle")
      return db.run and db.run.heroic and "heroic" or "not heroic"`);
    rep.notes.push(`old build: Heroic Elwynn ${h}`);
    if (!old.check(h === 'heroic', `a Heroic run started (${h})`)) { rep.problems.push(...old.problems.map((p) => `old build: ${p}`)); return rep; }
    old.w.advance(1500);
    for (let k = 0; k < 3; k++) old.move();
  } else if (kind === 'kraul') {
    // Wave 7: a save past both inserted dungeons (Shadowfang cleared for Wailing Caverns, the Stockade for the Kraul).
    old.lua1(`local ns = PP_NS; local db = PuzzlesPeonsDB; local p = db.profile
      p.dungeons.shadowfang = { unlocked = true, clears = 1 }
      ns.Stages.markCleared(p.dungeons.shadowfang, "shadowfang")
      p.dungeons.blackfathom = { unlocked = true, clears = 1 }
      ns.Stages.markCleared(p.dungeons.blackfathom, "blackfathom")
      p.dungeons.stockade = { unlocked = true, clears = 1 }
      p.dungeons.gnomeregan = { unlocked = true, clears = 0 }
      ns.Stages.markCleared(p.dungeons.gnomeregan, "gnomeregan")
      p.teams[p.activeTeam][1] = ns.Profile.addCreature(p, "murloc_tidecaller", 0)
      for _, e in pairs(p.collection) do e.level = ns.Progression.maxLevel(e.key) end
      p.tutorial.drag, p.tutorial.helperHint = true, true
      assert(ns.Game.startRun(db, "gnomeregan", 77))
      ns.UI.Show("battle"); return 1`);
    old.w.advance(1500);
    for (let k = 0; k < 3; k++) old.move();
  } else if (kind === 'helper') {
    const h = old.lua1(`local db = PuzzlesPeonsDB; local p = db.profile
      local uid = PP_NS.Profile.addCreature(p, "timber_wolf", 0)
      local t = p.teams[p.activeTeam or 1]
      t[5] = uid
      if type(p.tutorial) == "table" then p.tutorial.helperHint = true end
      return uid`);
    rep.notes.push(`old build: a Timber Wolf (uid ${h}) in slot 5, the helper hint seen`);
    old.clickText('Team'); old.w.advance(200); old.clickText('Dungeons'); old.w.advance(200);
    old.startElwynn();
    for (let k = 0; k < 3; k++) old.move();
    old.check(/^\d+$/.test(old.lua1('local m = PuzzlesPeonsDB.run.team[#PuzzlesPeonsDB.run.team]; return m.helper and tostring(#PuzzlesPeonsDB.run.team) or "none"') || ''),
      'the old run flags its slot-5 helper');
  } else if (kind === 'pending') {
    old.startElwynn();
    const r = old.playToEnd();
    rep.notes.push(`old build: first Elwynn run ${r.result} in ${r.moves} moves, left on the results screen`);
    old.check(old.lua1('return PuzzlesPeonsDB.lastResult ~= nil') === true, 'a result is waiting');
    old.w.logout();
    old.harvest('logout');
    rep.problems.push(...old.problems.map((p) => `old build: ${p}`));
    return pendingHead(ver, dir, old, rep, label);
  } else {
    old.startElwynn();
    for (let k = 0; k < 3; k++) old.move();
  }
  old.check(old.lua1('return PuzzlesPeonsDB.run ~= nil') === true && old.screen() === 'battle', `still mid-run after 3 moves (screen ${old.screen()})`);
  old.w.logout();
  old.harvest('logout');
  const text = old.store.get('PuzzlesPeons');
  const before = parseSnap(old.lua1(SNAPSHOT));
  rep.old = before;
  old.check(before.version === String(ver.v), `the old save is version ${ver.v} (got ${before.version})`);
  old.check(before.run === 'yes' && Number(before['run.turn']) >= 1, `the old save has a run in progress (turn ${before['run.turn']})`);
  fs.writeFileSync(path.join(dir, `${kind}.SavedVariables.lua`), text);
  rep.problems.push(...old.problems.map((p) => `old build: ${p}`));

  // ---- HEAD: load that exact text
  const qa = new QA(label, { savedVariables: text, seed: SEED });
  qa.check(qa.lua1('return PP_NS.loadError') === undefined, `HEAD loaded the save (loadError ${qa.lua1('return tostring(PP_NS.loadError)')})`);
  const after = parseSnap(qa.lua1(SNAPSHOT));
  const current = String(qa.lua1('return PP_NS.Save.CURRENT'));
  qa.check(after.version === current, `migrated to version ${current} (got ${after.version})`);
  checkStagesV10(qa, ver, rep);
  checkDungeonsV11(qa, ver, rep);
  checkDungeonsV12(qa, ver, rep); // #76
  if (kind === 'kraul') {
    qa.check(qa.lua1(`local ns = PP_NS; local p = PuzzlesPeonsDB.profile; local k = p.dungeons.razorfen_kraul
      return p.dungeons.gnomeregan.unlocked and PuzzlesPeonsDB.run.dungeon == "gnomeregan"
        and k and k.unlocked and k.clears == 0 and k.stages == nil and p.items.razorflank_idol == nil
        and ns.Stages.frontier(p, "razorfen_kraul").key == "thorn_gate"`) === true,
      'the v11 Gnomeregan run resumes and the new Kraul opens with its first-clear rewards still available');
    // Wave 7: the same save is past Wailing Caverns too (v12): open at its first stage, nothing granted.
    qa.check(qa.lua1(`local ns = PP_NS; local p = PuzzlesPeonsDB.profile; local w = p.dungeons.wailing_caverns
      return w and w.unlocked and w.clears == 0 and w.stages == nil and p.dungeons.blackfathom.unlocked
        and p.dungeons.stockade.unlocked and ns.Stages.frontier(p, "wailing_caverns").key == ns.Stages.list("wailing_caverns")[1].key
        and (p.medals.wailing_caverns == nil or next(p.medals.wailing_caverns) == nil)`) === true,
      'the same save finds Wailing Caverns open at its first stage with every first clear still to win');
  }
  const keys = [...new Set([...Object.keys(before), ...Object.keys(after)])];
  const changed = [];
  for (const k of keys) {
    if (before[k] === after[k]) continue;
    if (expectedChange(k, ver.v, before[k], after[k])) { changed.push(k); continue; }
    if (k === 'collection' && after[k] === v13Collection(qa, before[k])) { changed.push(k); continue; } // #83
    qa.check(false, `${k} kept by the migration: ${before[k]}  ->  ${after[k]}`);
  }
  rep.head.expectedChanges = changed;
  if (kind === 'heroic') qa.check(qa.lua1('return PuzzlesPeonsDB.run and PuzzlesPeonsDB.run.heroic') === true, 'the Heroic run is still Heroic after the migration');
  if (kind === 'helper') {
    qa.check(after['run.helper'] !== '' && after['run.helper'] === before['run.helper'], `the run keeps its slot-5 helper flag (${before['run.helper']} -> ${after['run.helper']})`);
    qa.check(qa.lua1('return #PP_NS.Skills.leaderDefs(PuzzlesPeonsDB.run)') === 2, 'its leader skill still applies in that run');
    qa.check(after.team1 === before.team1, 'the saved team keeps its five slots');
    qa.check(after.helperHint === 'false', `the helper hint shows again (${before.helperHint} -> ${after.helperHint})`);
    qa.check(qa.lua1('local pv = PP_NS.Game.teamPreview(PuzzlesPeonsDB); return pv.helper == nil and pv.members[#pv.members].helper == nil') === true,
      'the saved team previews with no helper: slot 5 is a plain member now');
  }
  qa.open();
  qa.check(qa.screen() === 'battle', `/pp resumes on the battle screen (got ${qa.screen()})`);
  qa.harvest('open');
  const opened = parseSnap(qa.lua1(SNAPSHOT));
  qa.check(opened['run.board'] === before['run.board'] && opened['run.hp'] === before['run.hp'] && opened['run.turn'] === before['run.turn'],
    'opening the window changed nothing in the run');

  // A few more moves.
  const turn0 = Number(after['run.turn']);
  for (let k = 0; k < 3 && qa.runExists(); k++) { qa.settle(); const cells = qa.plan(); if (cells) qa.drag(cells); qa.settle(); }
  const mid = parseSnap(qa.lua1(SNAPSHOT));
  qa.check(mid.run !== 'yes' || Number(mid['run.turn']) > turn0 || mid['run.floor'] !== after['run.floor'], `moves after the migration advance the run (turn ${turn0} -> ${mid['run.turn']})`);
  qa.harvest('moves after migration');
  // /reload mid-run on HEAD: the migrated save round-trips.
  if (qa.runExists()) {
    qa.reload();
    qa.open();
    const re = parseSnap(qa.lua1(SNAPSHOT));
    qa.check(qa.screen() === 'battle' && re['run.board'] === mid['run.board'] && re['run.turn'] === mid['run.turn'] && re.gold === mid.gold,
      `a /reload after the migration keeps the run (screen ${qa.screen()})`);
  }
  // Finish the run.
  const runId = qa.lua1('return PuzzlesPeonsDB.run and PuzzlesPeonsDB.run.id');
  const gold0 = Number(qa.lua1('return PuzzlesPeonsDB.profile.gold'));
  const r = qa.playRun({ hover: false, targets: false });
  rep.head.finish = `${r.result} in ${r.moves} more moves`;
  qa.check(r.result === 'victory' || r.result === 'defeat', `the run reaches a result (${r.result})`);
  qa.check(qa.lua1(`return PuzzlesPeonsDB.profile.claimed["${runId}"] == true`) === true, `rewards for ${runId} are claimed`);
  // The old build's contract and packed supply are honoured by the HEAD commit.
  const oldContract = /key=([a-z_]+)/.exec(before.contract || '');
  if (oldContract && r.result === 'victory') {
    const c = qa.lua1('local c = PuzzlesPeonsDB.lastResult and PuzzlesPeonsDB.lastResult.contract; return c and (c.key .. " " .. c.progress .. "/" .. c.need) or "none"');
    rep.notes.push(`HEAD: contract after the victory ${c}`);
    qa.check(c.startsWith(oldContract[1] + ' ') && Number(c.split(' ')[1].split('/')[0]) >= 1, `the old contract (${oldContract[1]}) gains progress (${c})`);
  }
  const packed = (/key=([a-z_]+)/.exec(before['run.supplies'] || '') || [])[1];
  if (packed) {
    const s = qa.lua1(`local s = PuzzlesPeonsDB.lastResult and PuzzlesPeonsDB.lastResult.supplies or {}
      return #(s.used or {}) .. " used, " .. #(s.returned or {}) .. " returned, bag " .. tostring(PuzzlesPeonsDB.profile.bag["${packed}"])`);
    rep.notes.push(`HEAD: packed ${packed}: ${s}`);
    qa.check(/^(1 used, 0|0 used, 1) returned/.test(s), `the packed ${packed} is used or returned to the bag once (${s})`);
  }
  const gold1 = Number(qa.lua1('return PuzzlesPeonsDB.profile.gold'));
  const resGold = Number(qa.lua1('return PuzzlesPeonsDB.lastResult and PuzzlesPeonsDB.lastResult.gold or 0'));
  qa.check(gold1 >= gold0 + resGold, `gold granted (${gold0} + ${resGold} reward -> ${gold1})`);
  qa.check(qa.screen() === 'results', `results screen (got ${qa.screen()})`);
  qa.reload();
  qa.open();
  qa.check(Number(qa.lua1('return PuzzlesPeonsDB.profile.gold')) === gold1, 'a /reload on the results screen grants nothing more');
  qa.check(qa.screen() === 'results', `the results screen is back after /reload (got ${qa.screen()})`);
  qa.leaveResults('Continue');
  qa.check(Number(qa.lua1('return PuzzlesPeonsDB.profile.gold')) === gold1, 'Continue grants nothing more');
  qa.harvest('end');
  rep.head.gold = `${gold0} -> ${gold1}`;
  rep.head.checks = qa.checks;
  rep.problems.push(...qa.failures.map((f) => `HEAD: ${f}`));
  console.log(`  old: v${before.version} turn ${before['run.turn']} floor ${before['run.floor']} hp ${before['run.hp']}/${before['run.maxHp']} gold ${before.gold} collection ${before.collection.split(' ').length}` +
    `${before.contract !== 'nil' ? ` contract ${before.contract}` : ''}${before.bag && before.bag !== 'nil' && before.bag !== '{}' ? ` bag ${before.bag}` : ''}`);
  console.log(`  HEAD: v${after.version}, ${changed.length ? `changed as expected: ${changed.join(', ')}; ` : ''}run ${rep.head.finish}, gold ${rep.head.gold}; ${qa.checks - qa.failed}/${qa.checks} checks`);
  for (const n of rep.notes) console.log(`  - ${n}`);
  return rep;
}

// #83 (save v13): a creature keeps its level and its share of the way to the next one; only its XP number moves onto the
// new curve. The collection snapshot a pre-v13 save should migrate to, computed by HEAD's core (Progression.xpToNext).
function v13Collection(qa, snap) {
  return String(snap || '').replace(/:L(\d+):xp(\d+)/g, (m, L, xp) => {
    if (!(Number(xp) > 0)) return m;
    const conv = qa.lua1(`local L, xp = ${L}, ${xp}; local old = 30 * L
      return math.floor(math.min(xp, old - 1) / old * PP_NS.Progression.xpToNext(L))`);
    return `:L${L}:xp${conv}`;
  });
}

// The pending case on HEAD: the waiting result shows, a /reload and Continue grant nothing more.
function pendingHead(ver, dir, old, rep, label) {
  const text = old.store.get('PuzzlesPeons');
  fs.writeFileSync(path.join(dir, 'pending.SavedVariables.lua'), text);
  const before = parseSnap(old.lua1(SNAPSHOT));
  rep.old = before;
  const qa = new QA(label, { savedVariables: text, seed: SEED });
  qa.check(qa.lua1('return PP_NS.loadError') === undefined, `HEAD loaded the save (loadError ${qa.lua1('return tostring(PP_NS.loadError)')})`);
  qa.check(String(qa.lua1('return PuzzlesPeonsDB.version')) === String(qa.lua1('return PP_NS.Save.CURRENT')), 'migrated to the current version');
  checkStagesV10(qa, ver, rep);
  checkDungeonsV11(qa, ver, rep);
  checkDungeonsV12(qa, ver, rep); // #76
  const gold0 = Number(qa.lua1('return PuzzlesPeonsDB.profile.gold'));
  qa.check(gold0 === Number(before.gold), `gold kept (${before.gold} -> ${gold0})`);
  // #54: every creature keeps its awakenings and shown stats (the result may have recruited one: compare those kept).
  if (before.shown !== undefined) {
    const now = parseSnap(qa.lua1(SNAPSHOT));
    // #83: the XP numbers move onto v13's curve at the same share of each level (v13Collection); levels and stats stay.
    qa.check(now.shown === before.shown && (now.collection === before.collection || now.collection === v13Collection(qa, before.collection)),
      `every creature keeps its awakenings and shown stats (${now.shown})`);
  }
  qa.open();
  qa.check(qa.screen() === 'results', `/pp opens on the waiting result (got ${qa.screen()})`);
  qa.harvest('open');
  qa.reload();
  qa.open();
  qa.check(qa.screen() === 'results' && Number(qa.lua1('return PuzzlesPeonsDB.profile.gold')) === gold0, 'a /reload on the results screen grants nothing more');
  qa.leaveResults('Continue');
  qa.check(Number(qa.lua1('return PuzzlesPeonsDB.profile.gold')) === gold0, 'Continue grants nothing more');
  qa.check(qa.lua1('return PuzzlesPeonsDB.lastResult == nil') === true, 'the result is acknowledged');
  qa.harvest('end');
  rep.head.finish = 'result shown and acknowledged';
  rep.head.checks = qa.checks;
  rep.problems.push(...qa.failures.map((f) => `HEAD: ${f}`));
  console.log(`  HEAD: v${qa.lua1('return PuzzlesPeonsDB.version')}, result shown and acknowledged, gold ${gold0}; ${qa.checks - qa.failed}/${qa.checks} checks`);
  for (const n of rep.notes) console.log(`  - ${n}`);
  return rep;
}

// ------------------------------------------------------------------------------------------- #100: v13 at Uldaman
const VEIL_T = Date.UTC(2026, 11, 22) / 1000 + 18 * 3600; // 2026-12-22 18:00 UTC: Winter Veil, a No Fire week or not
function runUldaman(ver, dir) {
  const label = `${nameOf(ver)}/uldaman`;
  const rep = { version: ver.v, name: nameOf(ver), commit: ver.commit, case: 'uldaman', old: {}, head: {}, problems: [], notes: [] };
  console.log(`== ${label} (${ver.commit}: ${ver.what})`);
  const old = new OldClient(dir, label);
  old.chooseStarter();
  old.startElwynn();
  const r = old.playToEnd();
  rep.notes.push(`old build: first Elwynn run ${r.result} in ${r.moves} moves`);
  old.leaveResults();
  const set = old.lua1(`local ns = PP_NS; local p = PuzzlesPeonsDB.profile; local n = 0
    for _, k in ipairs(ns.DungeonOrder) do
      local d = ns.Dungeons[k]
      if d and not d.ranked then
        p.dungeons[k] = { unlocked = true, clears = 2 }
        ns.Stages.markCleared(p.dungeons[k], k)
        n = n + 1
      end
    end
    p.nextRunId = math.max(p.nextRunId or 1, 300)
    return n .. " " .. tostring(ns.Dungeons.zul_farrak ~= nil) .. " " .. tostring(p.tutorial and p.tutorial.away_wave8)`);
  rep.notes.push(`old build: chain cleared (dungeons, zul_farrak exists, away_wave8): ${set}`);
  old.check(/^\d+ false true$/.test(String(set)), `the wave 9 build has no Zul'Farrak and marked its wave 8 page seen (${set})`);
  old.clickText('Team'); old.w.advance(200); old.clickText('Dungeons'); old.w.advance(200);
  old.check(old.lua1('return PuzzlesPeonsDB.run == nil and PuzzlesPeonsDB.lastResult == nil') === true, 'at rest: no run, no waiting result');
  old.w.logout();
  old.harvest('logout');
  const text = old.store.get('PuzzlesPeons');
  fs.writeFileSync(path.join(dir, 'uldaman.SavedVariables.lua'), text);
  const KEEP = `local p = PuzzlesPeonsDB.profile; local e = type(p.economy) == "table" and p.economy or {}
    local n = 0 for _ in pairs(p.collection) do n = n + 1 end
    return PuzzlesPeonsDB.version .. "|" .. p.gold .. "|" .. tostring(e.balance or 0) .. "|" .. n`;
  const before = String(old.lua1(KEEP));
  const coll = parseSnap(old.lua1(SNAPSHOT)).collection;
  rep.old = { keep: before };
  old.check(before.startsWith('13|'), `the old save is version 13 (${before})`);
  rep.problems.push(...old.problems.map((p) => `old build: ${p}`));

  const qa = new QA(label, { savedVariables: text, seed: SEED, away: true, serverTime: VEIL_T });
  qa.check(qa.lua1('return PP_NS.loadError') === undefined, `HEAD loaded the save (loadError ${qa.lua1('return tostring(PP_NS.loadError)')})`);
  const after = String(qa.lua1(KEEP));
  qa.check(after === before, `version, gold, Candles and creature count kept (${before} -> ${after})`);
  qa.check(parseSnap(qa.lua1(SNAPSHOT)).collection === coll, 'every creature as it was (level, XP, skill, awakenings)');
  qa.check(qa.lua1(`local p = PuzzlesPeonsDB.profile; local z = p.dungeons.zul_farrak
    return PP_NS.Profile.isUnlocked(p, "zul_farrak") and (z == nil or (tonumber(z.clears) or 0) == 0)`) === true, "Zul'Farrak is open and not cleared");
  qa.open();
  qa.advance(400);
  const A = 'PP_NS.AwayUI.frame.panel';
  const ids = qa.lua1(`if not PP_NS.AwayUI.IsShown() then return "" end
    local o = {} for _, r in ipairs(${A}.rows) do if r:IsShown() then o[#o + 1] = r.line.id end end return table.concat(o, ",")`);
  rep.head.away = ids;
  qa.check(/^endgame,tournament,holidays(,|$)/.test(ids) && !/caps/.test(ids), `the first open shows wave 10's lines first, no caps line (${ids})`);
  const end = String(qa.lua1(`for _, r in ipairs(${A}.rows) do if r:IsShown() and r.line.id == "endgame" then return r.text:GetText() end end return ""`));
  qa.check(end === "Endgame: Zul'Farrak is open. Maraudon and 2 more follow.", `the endgame line (${end})`);
  qa.check(qa.lua1('return PP_PROBE.screens.home.frontier') === 'zul_farrak', `Home opens on Zul'Farrak (${qa.lua1('return PP_PROBE.screens.home.frontier')})`);
  qa.clickRegion(`${A}.ok`, 'Continue');
  qa.harvest('open');
  qa.reload();
  qa.open();
  qa.advance(400);
  qa.check(qa.lua1('return PP_NS.AwayUI.IsShown()') === false, 'after a /reload the page does not show again');
  qa.harvest('end');
  rep.head.finish = `away page ${ids}`;
  rep.head.checks = qa.checks;
  rep.problems.push(...qa.failures.map((f) => `HEAD: ${f}`));
  console.log(`  HEAD: ${after}, ${ids}; ${qa.checks - qa.failed}/${qa.checks} checks`);
  for (const n of rep.notes) console.log(`  - ${n}`);
  return rep;
}

// ------------------------------------------------------------------------------------------- main
const todo = VERSIONS.filter((x) => !pick.length || pick.includes(nameOf(x)));
if (!todo.length) { console.log(`no such version: ${pick.join(' ')} (have ${VERSIONS.map(nameOf).join(' ')})`); process.exit(1); }
const reports = [];
for (const ver of todo) {
  const dir = extract(ver);
  // #77 is the first content insertion without a save version bump. Exercise the exact pre-insertion run.
  // Wave 7: v11 runs every case (#76's v12 checks) and the kraul case too.
  const cases = ver.cases ? ver.cases.filter((c) => !flags.case || c === flags.case)
    : ver.v === 11 && !flags.case ? [...CASES, 'kraul'] : CASES;
  for (const kind of cases) {
    if (kind === 'uldaman' && !ver.cases) continue; // #100: only the versions that list it (v13u)
    if (kind === 'uldaman') { // #100
      try { reports.push(runUldaman(ver, dir)); } catch (e) {
        console.log(`  FAIL [${nameOf(ver)}/${kind}] ${e.stack}`);
        reports.push({ version: ver.v, name: nameOf(ver), commit: ver.commit, case: kind, problems: [`exception: ${e.message}`] });
      }
      continue;
    }
    if (kind === 'kraul' && ver.v !== 11) continue;
    if (kind === 'heroic' && ver.v < 5) continue;   // Heroic dungeons arrived with save v5 (Revision 4)
    if (kind === 'helper' && ver.v < 2) continue;   // the slot-5 helper arrived with save v2 (Revision 1)
    if (kind === 'helper' && ver.v >= 9) continue;  // and left with save v9 (#62): slot 5 is a plain member since
    try {
      reports.push(runCase(ver, dir, kind));
    } catch (e) {
      console.log(`  FAIL [${nameOf(ver)}/${kind}] ${e.stack}`);
      reports.push({ version: ver.v, name: nameOf(ver), commit: ver.commit, case: kind, problems: [`exception: ${e.message}`] });
    }
  }
  fs.writeFileSync(path.join(dir, 'report.json'), JSON.stringify(reports.filter((r) => r.commit === ver.commit), null, 2));
}
const bad = reports.filter((r) => r.problems.length);
console.log('\n== old saves');
for (const r of reports) console.log(`  ${r.problems.length ? 'FAIL' : 'ok  '} ${(r.name || `v${r.version}`)}/${r.case.padEnd(8)} ${r.problems.length ? r.problems.length + ' problem(s)' : (r.head && r.head.finish) || ''}`);
console.log(bad.length ? '\nFAILED' : '\nALL PASSED');
process.exit(bad.length ? 1 : 0);
