// Whole-game review (#78), walkthrough 2: a veteran's first open after the update.
// The save is made the way tools/qa/oldsaves.mjs makes its saves: the OLD build (7afff20, the build oldsaves.mjs names as
// the installed one, save v8) runs in the emulator, picks a squad and plays its first Elwynn run through its own UI.
// A long-time player's progress is then set in that build's own shapes (dungeon clears and medals as oldsaves.mjs sets a
// Westfall clear; creatures through that build's Profile.addCreature; the evolution, plus points, contract, supplies and
// second team through that build's own Game.* calls), and the build logs out AT REST: no run, no waiting result, so the
// new build opens on Home. That text is the save HEAD migrates (v8 -> v9 -> v10 -> v11).
// Then: (1) headless, HEAD loads it and every change between the old build's state and HEAD's after load and after the
// first /pp is listed; (2) in the browser, the first open is captured frame by frame on today's date (2026-11-24) and
// again inside Winter Veil (2026-12-20), with the Ledger on.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/review78_veteran.mjs [outDir]
// Review 2 adds a second mode, for any save another tool wrote (the economy model's DUMP, for one):
//   node tools/qa/review78_veteran.mjs <outDir> --save=<SavedVariables.lua> --old=<commit> [--at=<epoch>]
//     [--dates=tag:YYYY-MM-DD,...] [--cards=key,key] [--headless]
// The save is opened in the build that wrote it (--old, git-archived like 7afff20) at its own clock (--at, else the
// .time file beside it): the economy model's own bookkeeping keys (profile._r78*) are dropped, and every one-time hint,
// "new" dot and away page that build knows is marked seen, as a player who played those hours on it would have them.
// That build logs out, and its text is what HEAD opens, headless and in the browser, on each date. Without --save the
// script does what it always did.
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { QA, createWorld, loadAddonDir, memoryStore, REPO_ROOT } from './lib.mjs';
import { open, at, plain } from './review78_lib.mjs';

const ARGS = Object.fromEntries(process.argv.slice(2).filter((a) => a.startsWith('--')).map((a) => { const i = a.indexOf('='); return i < 0 ? [a.slice(2), true] : [a.slice(2, i), a.slice(i + 1)]; }));
const POS = process.argv.slice(2).filter((a) => !a.startsWith('--'));
const OUT = path.resolve(REPO_ROOT, POS[0] || '_scratch/review78/veteran');
fs.mkdirSync(OUT, { recursive: true });
const SAVE = ARGS.save ? path.resolve(REPO_ROOT, ARGS.save) : null;
const OLD = SAVE ? { commit: String(ARGS.old || ''), name: `old_${ARGS.old}` } : { commit: '7afff20', name: 'v8w' };
if (SAVE && !ARGS.old) throw new Error('--save needs --old=<commit>, the build that wrote the save');
const CARDS = ARGS.cards ? String(ARGS.cards).split(',') : ['elwynn', 'ragefire', 'stockade'];
const lines = [];
const say = (s) => { lines.push(s); console.log(s); };

// ------------------------------------------------------------------------------------------- the old build
function extract() {
  const dir = path.join(REPO_ROOT, '_scratch', 'oldsaves', OLD.name);
  if (fs.existsSync(path.join(dir, 'PuzzlesPeons', 'PuzzlesPeons.toc')) && fs.existsSync(path.join(dir, 'COMMIT'))
    && fs.readFileSync(path.join(dir, 'COMMIT'), 'utf8').trim() === OLD.commit) return dir;
  fs.rmSync(path.join(dir, 'PuzzlesPeons'), { recursive: true, force: true });
  fs.mkdirSync(dir, { recursive: true });
  const tar = spawnSync('git', ['archive', '--format=tar', OLD.commit, 'PuzzlesPeons'], { cwd: REPO_ROOT, maxBuffer: 1 << 30 });
  if (tar.status !== 0) throw new Error(`git archive ${OLD.commit}: ${tar.stderr}`);
  const x = spawnSync('tar', ['-x', '-f', '-'], { cwd: dir, input: tar.stdout, maxBuffer: 1 << 30 });
  if (x.status !== 0) throw new Error(`tar -x: ${x.stderr}`);
  fs.writeFileSync(path.join(dir, 'COMMIT'), OLD.commit + '\n');
  return dir;
}

const BUSY = `local B = PP_NS.Screens.battle; local S = B._state and B._state(); if not S then return false end
  return (S.busy or (S.view and (S.view:IsDragging() or S.view:IsAnimating()))) and true or false`;
const PLAN = `local ns = PP_NS; local Board, RNG = ns.Board, ns.RNG; local run = PuzzlesPeonsDB.run
  if not run then return nil end
  PP_PLAN_SEED = (PP_PLAN_SEED or 7) + 101
  local rng = RNG.new(PP_PLAN_SEED); local attrs = {}
  for _, m in ipairs(run.team) do attrs[m.attr] = true; if m.sub then attrs[m.sub] = true end end
  local lowHp = run.hp < run.maxHp * 0.5; local best, bestScore = nil, -1
  for k = 1, 300 do
    local b = Board.copy(run.board); local start = rng:int(1, 30); local path = { start }; local cur = start
    for s = 1, rng:int(3, 12) do
      local c, r = Board.cr(b, cur); local nc, nr = c + rng:int(-1, 1), r + rng:int(-1, 1)
      if Board.inBounds(b, nc, nr) then local nxt = Board.idx(b, nc, nr); if nxt ~= cur and nxt ~= path[#path - 1] then path[#path + 1] = nxt; cur = nxt end end
    end
    if #path >= 2 then
      Board.applyPath(b, path); local res = Board.resolve(b, RNG.new(1), { noSkyfall = true }); local score = 0
      for _, combo in ipairs(res.combos) do score = score + 10; if attrs[combo.type] then score = score + 4 + combo.count end
        if combo.type == "heal" and lowHp then score = score + 15 end end
      if score > bestScore then best, bestScore = path, score end
    end
  end
  return table.concat(best, ",")`;

// What a migration and a first open may change, as "key<TAB>value" lines. Runs in either build.
const SNAP = `
local db = PuzzlesPeonsDB; local p = db.profile; local ns = PP_NS
local s = {}
local function put(k, v) s[#s + 1] = k .. "\\t" .. tostring(v) end
put("version", db.version) put("gold", p.gold)
put("candles", ns.Economy and ns.Economy.balance(db) or "n/a")
put("commendations", p.commendations)
local n, top = 0, 0
for _, c in pairs(p.collection) do n = n + 1; if c.level > top then top = c.level end end
put("creatures", n) put("topLevel", top)
local items = {}
for k, v in pairs(p.items or {}) do items[#items + 1] = k .. "=" .. tostring(v) end
table.sort(items) put("items", table.concat(items, " "))
local bag = {}
for k, v in pairs(p.bag or {}) do bag[#bag + 1] = k .. "=" .. tostring(v) end
table.sort(bag) put("bag", table.concat(bag, " "))
local open, cleared, stages = {}, {}, {}
for k, d in pairs(p.dungeons or {}) do
  if type(d) == "table" then
    if d.unlocked then open[#open + 1] = k end
    if (tonumber(d.clears) or 0) > 0 then cleared[#cleared + 1] = k .. "x" .. d.clears end
    local back, real = 0, 0
    for _, r in pairs(type(d.stages) == "table" and d.stages or {}) do if r.backfilled then back = back + 1 elseif (r.clears or 0) > 0 then real = real + 1 end end
    if back + real > 0 then stages[#stages + 1] = k .. ":" .. back .. " open," .. real .. " won" end
  end
end
table.sort(open) table.sort(cleared) table.sort(stages)
put("dungeons open", table.concat(open, " ")) put("dungeons cleared", table.concat(cleared, " ")) put("lead-up stages", table.concat(stages, " "))
local r = p.adventurerRank
put("rank", (ns.Rank and r) and (ns.Rank.summary(p).rank .. " (xp " .. tostring(r.xp) .. ", rested runs " .. ns.Rank.summary(p).restedRuns .. ")") or "none")
put("contract", p.contract and (p.contract.key .. " " .. p.contract.progress .. "/" .. p.contract.need) or "none")
put("ledger", p.ledger and ("stamps " .. tostring(p.ledger.stamps)) or "none")
put("bounties", p.bounties and "posted" or "none")
local feats = 0
for _ in pairs(type(p.feats) == "table" and (p.feats.done or p.feats) or {}) do feats = feats + 1 end
put("feats saved", feats)
local log = {}
local e = p.economy
for _, x in ipairs(e and e.log or {}) do log[#log + 1] = tostring(x.a) .. " " .. tostring(x.s) .. (x.d and ("/" .. tostring(x.d)) or "") end
put("candle log", table.concat(log, "; "))
local z = {}
if ns.Zones then for _, k in ipairs(ns.Zones.order()) do if ns.Zones.isOpen(p, k) then z[#z + 1] = k end end end
put("zones open", table.concat(z, " "))
local teams = 0
for i = 1, #(p.teams or {}) do if next(p.teams[i]) then teams = teams + 1 end end
put("saved teams", teams)
put("screen", tostring(ns.UI and ns.UI.current))
${SAVE ? `
-- Review 2 (--save mode): what wave 10 added, in either build (nil-safe where the old build lacks it).
local unl = {}
for _, k in ipairs(ns.DungeonOrder or {}) do if ns.Profile.isUnlocked(p, k) then unl[#unl + 1] = k end end
put("dungeons unlocked (isUnlocked)", table.concat(unl, " "))
put("idols", p.items and p.items.idol_of_awakening or 0)
local tomes = {}
for k, v in pairs(p.items or {}) do if k:find("tome") then tomes[#tomes + 1] = k .. "=" .. tostring(v) end end
table.sort(tomes) put("tomes", table.concat(tomes, " "))
put("draws", p.draws and ("count " .. tostring(p.draws.count) .. ", pity " .. tostring(p.draws.pity)) or "none")
put("tournament", type(p.tournament) == "table" and ("week " .. tostring(p.tournament.week) .. ", best " .. tostring(p.tournament.best)) or "none")
put("tournament open", ns.Tournament and tostring(ns.Tournament.isOpen(p)) or "n/a")
local h = {}
for k, d in pairs(p.dungeons or {}) do if type(d) == "table" and (tonumber(d.heroicClears) or 0) > 0 then h[#h + 1] = k .. "x" .. d.heroicClears end end
table.sort(h) put("heroic clears", table.concat(h, " "))
local md = 0
for _, m in pairs(p.medals or {}) do if type(m) == "table" then for _, v in pairs(m) do if v == true then md = md + 1 end end end end
put("medals", md)
local fl = {}
for k, v in pairs(type(p.tutorial) == "table" and p.tutorial or {}) do if type(k) == "string" and (k:find("^away_") or k:find("^news_")) then fl[#fl + 1] = k .. "=" .. tostring(v) end end
table.sort(fl) put("away flags", table.concat(fl, " "))
put("feats done", (function() local n = 0 for _, v in pairs(type(p.feats) == "table" and p.feats or {}) do if v == true then n = n + 1 end end return n end)())
put("rank awaySince, rest", p.adventurerRank and (tostring(p.adventurerRank.awaySince) .. ", " .. tostring(p.adventurerRank.rest)) or "none")` : ''}
return table.concat(s, "\\n")`;
const parse = (s) => Object.fromEntries(String(s || '').split('\n').filter(Boolean).map((l) => { const i = l.indexOf('\t'); return [l.slice(0, i), l.slice(i + 1)]; }));
const diff = (a, b, label) => {
  say(`-- ${label}`);
  for (const k of [...new Set([...Object.keys(a), ...Object.keys(b)])]) if (a[k] !== b[k]) say(`   ${k}: ${a[k]}  ->  ${b[k]}`);
};

function buildOldSave() {
  const dir = extract();
  const addon = loadAddonDir(path.join(dir, 'PuzzlesPeons'));
  for (const [name, src] of Object.entries(addon.files)) {
    if (/Models\.lua$/.test(name) && src.includes('SetMask(')) addon.files[name] = src.replace(/^(\s*)icon:SetTexCoord\(([^)]*)\)\s*$/m, '$1if not icon.SetMask then icon:SetTexCoord($2) end');
  }
  addon.toc += '\n_OldProbe.lua\n';
  addon.files['_OldProbe.lua'] = `local ADDON, ns = ...\nPP_NS = ns\nlocal G = ns.Game\nlocal orig = G.startRun\nPP_SEED = 4242\nG.startRun = function(db, key, seed, ...) local s = PP_SEED; PP_SEED = PP_SEED + 1; return orig(db, key, s, ...) end`;
  const store = memoryStore();
  // The old build was last played two weeks before today.
  const w = createWorld({ addon, store, serverTime: at(2026, 11, 10) });
  const lua1 = (c) => { const o = w.lua(c); return o ? o[0] : undefined; };
  const exact = (s) => w.findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText() === s);
  const click = (s, nth = 0) => { const hits = exact(s); if (!hits[nth]) throw new Error(`old build: no "${s}"`); w.click(...w.centerOf(hits[nth].parent)); w.advance(16); };
  const settle = () => { for (let t = 0; t < 15000; t += 100) { w.advance(100); if (t >= 300 && lua1(BUSY) === false) return; } };
  w.runSlash('/pp'); w.advance(400);
  click('Choose', 1); w.advance(100); click('Recruit them'); w.advance(3000); click('To the dungeons!'); w.advance(300);
  // Its first Elwynn run, through its own UI.
  const btns = [...exact('Start'), ...exact('Replay')].map((r) => ({ r, top: w.uiRect(r).top })).sort((a, b) => b.top - a.top);
  w.click(...w.centerOf(btns[0].r.parent)); w.advance(1500);
  let moves = 0;
  while (lua1('return PuzzlesPeonsDB.run ~= nil') && moves < 150) {
    settle();
    const plan = lua1(PLAN); if (!plan) break;
    const rect = w.uiRect(w.findFrames((x) => x.isVisible && x.isVisible() && x.mouseEnabled && Math.abs(x.GetWidth() - 384) < 0.5 && Math.abs(x.GetHeight() - 320) < 0.5)[0]);
    const cellAt = (i) => { const c = (i - 1) % 6, r = Math.floor((i - 1) / 6), cs = rect.width / 6; return [rect.left + (c + 0.5) * cs, rect.top - (r + 0.5) * cs]; };
    const cells = plan.split(',').map(Number);
    let [x, y] = cellAt(cells[0]);
    w.mouseMove(x, y); w.mouseDown(x, y); w.advance(16);
    for (let k = 1; k < cells.length; k++) { const [tx, ty] = cellAt(cells[k]); for (let s = 1; s <= 4; s++) { w.mouseMove(x + (tx - x) * s / 4, y + (ty - y) * s / 4); w.advance(16); } x = tx; y = ty; }
    w.mouseUp(x, y); w.advance(16); settle(); moves++;
  }
  settle(); w.advance(2500);
  const first = lua1('local r = PuzzlesPeonsDB.lastResult; return r and r.result or "none"');
  w.mouseMove(2, 2); w.advance(32);
  for (let k = 0; k < 20 && !exact('Continue').length; k++) { w.click(...w.centerOf('PuzzlesPeonsFrame')); w.advance(400); }
  click('Continue'); w.advance(800);
  say(`old build ${OLD.commit}: first Elwynn run ${first} in ${moves} moves (through its UI)`);

  // A long-time player's progress, in the old build's own shapes and through its own calls.
  const setup = lua1(`local ns = PP_NS; local db = PuzzlesPeonsDB; local p = db.profile; local G = ns.Game
    local notes = {}
    for k in pairs(p.tutorial) do p.tutorial[k] = true end
    local best = { elwynn = 7, westfall = 9, deadmines = 13, shadowfang = 15, blackfathom = 17, gnomeregan = 14 }
    for k, b in pairs(best) do
      p.dungeons[k] = { unlocked = true, clears = 6, best = b }
      p.medals[k] = { cleared = true }
    end
    p.medals.elwynn.swift, p.medals.elwynn.restricted, p.medals.westfall.swift, p.medals.deadmines.restricted = true, true, true, true
    for _, k in ipairs({ "elwynn", "westfall", "deadmines" }) do
      p.dungeons[k].heroicClears, p.dungeons[k].heroicBest = 2, 14
      p.medals[k].heroic = true
    end
    p.dungeons.proving_grounds = { unlocked = true, clears = 3, best = 12 }
    p.medals.proving_grounds = { cleared = true }
    p.ranked = { proving_grounds = { best = 1693, bestRank = "A", claimed = { A = true, B = true } } }
    -- The collection: every base creature a dungeon of that build drops, near its cap; the starters at their caps.
    local keys = {}
    for key, c in pairs(ns.Creatures) do
      if not c.retired and not c.evolvedFrom and not c.contractOnly and not ns.Profile.findByKey(p, key) then keys[#keys + 1] = key end
    end
    table.sort(keys)
    for i, key in ipairs(keys) do
      local uid = ns.Profile.addCreature(p, key, 0)
      local cap = ns.Progression.maxLevel(key)
      p.collection[uid].level = math.max(1, cap - (i % 7))
      ns.Profile.markSeen(p, key)
    end
    for _, uid in ipairs(ns.Profile.teamUids(p)) do local e = p.collection[uid]; e.level = ns.Progression.maxLevel(e.key) end
    p.gold = 26400
    -- The leader's evolution with the trophy the real Elwynn clear paid.
    local lead = p.teams[p.activeTeam][1]
    local okE, whyE = G.evolve(db, lead)
    notes[#notes + 1] = "evolve leader: " .. tostring(okE) .. (okE == true and (" -> " .. p.collection[lead].key) or (" " .. tostring(whyE)))
    p.collection[lead].level = ns.Progression.maxLevel(p.collection[lead].key)
    -- Materials, then plus points and a limit break on the leader through the build's own calls.
    for _, k in ipairs({ "fire_essence", "frost_essence", "nature_essence", "holy_essence", "shadow_essence" }) do p.items[k] = 14 end
    local plus = 0
    for i = 1, 8 do if G.addPlus and G.addPlus(db, lead, "atk") then plus = plus + 1 end end
    local okL = G.limitBreak and G.limitBreak(db, lead)
    notes[#notes + 1] = "plus points " .. plus .. ", limit break " .. tostring(okL)
    p.items.arugal_staff, p.items.fathom_core = 1, 1
    -- Supplies, a contract in progress, a second saved team.
    local s1 = G.buySupply(db, "minor_healing_potion", 6); local s2 = G.buySupply(db, "elixir_of_the_mongoose", 3)
    G.setLoadout(db, { "minor_healing_potion", "elixir_of_the_mongoose" })
    local okC = G.setContract(db, "twilight_flamecaller") or G.setContract(db, "timber_wolf")
    if p.contract then p.contract.progress = math.min(3, p.contract.need - 1) end
    notes[#notes + 1] = "supplies " .. tostring(s1) .. "/" .. tostring(s2) .. ", contract " .. tostring(p.contract and p.contract.key)
    local okT = G.copyTeam(db, 1, 2)
    notes[#notes + 1] = "second team " .. tostring(okT)
    -- Candles earned in the old build (a gift grant, as the shots scripts make one).
    if ns.Economy then ns.Economy.grant(db, "gift", "veteran", 17, ${at(2026, 11, 10)}) ; if ns.Economy.markSeen then ns.Economy.markSeen(db, 999) end end
    return table.concat(notes, "; ")`);
  say(`old build set-up: ${setup}`);
  click('Team'); w.advance(200); click('Dungeons'); w.advance(200);
  const errs = w.getErrors();
  if (errs.length) say(`old build Lua errors: ${errs.map((e) => e.message).join(' | ')}`);
  const before = parse(lua1(SNAP));
  w.logout();
  const text = store.get('PuzzlesPeons');
  fs.writeFileSync(path.join(OUT, 'veteran.v8.SavedVariables.lua'), text);
  say(`old save: version ${before.version}, ${before.creatures} creatures, gold ${before.gold}, Candles ${before.candles}, run ${lua1('return PuzzlesPeonsDB.run ~= nil')}, waiting result ${lua1('return PuzzlesPeonsDB.lastResult ~= nil')}`);
  return { text, before };
}

// Review 2: a save another tool wrote, opened and closed by the build that wrote it (see the usage note at the top).
function loadOldSave() {
  const dir = extract();
  const addon = loadAddonDir(path.join(dir, 'PuzzlesPeons'));
  for (const [name, src] of Object.entries(addon.files)) {
    if (/Models\.lua$/.test(name) && src.includes('SetMask(')) addon.files[name] = src.replace(/^(\s*)icon:SetTexCoord\(([^)]*)\)\s*$/m, '$1if not icon.SetMask then icon:SetTexCoord($2) end');
  }
  addon.toc += '\n_OldProbe.lua\n';
  addon.files['_OldProbe.lua'] = 'local ADDON, ns = ...\nPP_NS = ns\n';
  let text = fs.readFileSync(SAVE, 'utf8');
  const timeFile = SAVE.replace(/\.lua$/, '.time');
  const when = Number(ARGS.at || (fs.existsSync(timeFile) ? fs.readFileSync(timeFile, 'utf8').split(/\s+/)[0] : 0));
  if (!when) throw new Error('--save needs --at=<epoch> or a .time file beside it');
  const store = memoryStore();
  const w = createWorld({ addon, store, savedVariables: text, serverTime: when });
  const lua1 = (c) => { const o = w.lua(c); return o ? o[0] : undefined; };
  say(`old build ${OLD.commit}: loads ${path.basename(SAVE)} at ${new Date(when * 1000).toISOString()}, load error ${lua1('return tostring(PP_NS.loadError)')}`);
  const setup = lua1(`local ns = PP_NS; local db = PuzzlesPeonsDB; local p = db.profile; local D = ns.UI and ns.UI.Data
    local dropped = 0
    for k in pairs(p) do if type(k) == "string" and k:find("^_r78") then p[k] = nil; dropped = dropped + 1 end end
    p.tutorial = type(p.tutorial) == "table" and p.tutorial or {}
    local t, marked = p.tutorial, {}
    if D and D.featureStates then for name in pairs(D.featureStates()) do if D.featureOpen(name) then D.featureHintDone(name); marked[#marked + 1] = "hint " .. name end end end
    if D and D.systemStates then for name in pairs(D.systemStates()) do if D.systemOpen(name) then D.systemVisited(name); if D.featureIntroduced then D.featureIntroduced(name) end; marked[#marked + 1] = "seen " .. name end end end
    if ns.Economy and ns.Economy.markSeen then ns.Economy.markSeen(db, 1e9); marked[#marked + 1] = "Candle log told" end
    t.helperHint, t.hint_crank, t.drag, t.active, t.target = true, true, true, true, true
    if ns.Onboarding and ns.Onboarding.AWAY then t["away_" .. ns.Onboarding.AWAY] = true; marked[#marked + 1] = "away_" .. ns.Onboarding.AWAY end
    table.sort(marked)
    return "dropped " .. dropped .. " model keys; marked " .. table.concat(marked, ", ")`);
  say(`old build set-up: ${setup}`);
  const errs = w.getErrors();
  if (errs.length) say(`old build Lua errors: ${errs.map((e) => e.message).join(' | ')}`);
  const before = parse(lua1(SNAP));
  w.logout();
  text = store.get('PuzzlesPeons');
  fs.writeFileSync(path.join(OUT, `${path.basename(SAVE, '.lua')}.${OLD.commit}.SavedVariables.lua`), text);
  say(`old save: version ${before.version}, ${before.creatures} creatures, gold ${before.gold}, Candles ${before.candles}, run ${lua1('return PuzzlesPeonsDB.run ~= nil')}, waiting result ${lua1('return PuzzlesPeonsDB.lastResult ~= nil')}`);
  return { text, before, when };
}

// ------------------------------------------------------------------------------------------- HEAD, headless: what changes
function headDiff(text, before, when, label) {
  const qa = new QA(`veteran-${label}`, { savedVariables: text, ledger: true, serverTime: when, uiScale: 1 });
  say(`== HEAD loads the old save (${label}): load error ${qa.lua1('return tostring(PP_NS.loadError)')}`);
  const loaded = parse(qa.lua1(SNAP));
  diff(before, loaded, 'old build -> HEAD at login, before the window opens');
  qa.open();
  qa.advance(600);
  const opened = parse(qa.lua1(SNAP));
  diff(loaded, opened, 'HEAD at login -> after the first /pp (Home shows, the Ledger stamps)');
  say(`   screen ${qa.screen()}; ledger page up ${qa.lua1('return PP_NS.LedgerUI.IsShown()')}`);
  // The toasts and alerts, one at a time, as they play.
  const seen = [];
  let last = '';
  for (let t = 0; t < 60000; t += 200) {
    const cur = qa.lua1(`local s = PP_NS.Toasts.State(); local c = type(s) == "table" and s.current
      if not c then return "" end
      return tostring(c.title) .. " | " .. tostring(c.text or c.reward or "") .. " | queued " .. tostring(s.queued)`);
    if (cur && cur !== last) seen.push(`${(t / 1000).toFixed(1)}s ${plain(cur)}`);
    last = cur || '';
    if (!cur && t > 3000) break;
    qa.advance(200);
  }
  say(`   toasts and alerts after the first open (${seen.length}): ${seen.join('  //  ') || 'none'}`);
  qa.harvest('veteran first open');
  say(`   QA checks ${qa.checks - qa.failed}/${qa.checks}${qa.failures.length ? ' FAILED: ' + qa.failures.join(' | ') : ''}`);
  return qa;
}

// ------------------------------------------------------------------------------------------- HEAD, browser: what it looks like
async function shots(text, when, tag) {
  const h = await open(path.join(OUT, tag), `r78-vet-${tag}`, { time: when, sv: text });
  let seq = 0;
  const shot = async (label, whole = false) => { const n = `vet-${tag}-${String(++seq).padStart(2, '0')}-${label}`; if (whole) await h.shotScreen(n, 120); else await h.shot(n, 120); return n; };
  const HOME = 'PP_SCREEN.home';
  const cur = () => h.lua(`PP_SCREEN = rawget(_G, "PP_SCREEN") or {}
    for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and (c.Refresh or c.Present) then PP_SCREEN[PP_NS.UI.current] = c end end
    return PP_NS.UI.current`);
  try {
    await h.grab();
    await h.adv(1500);
    // Before the window is opened: does anything show on the game screen at login?
    await h.shotScreen(`vet-${tag}-00-login-before-open`, 150);
    say(`[${tag}] at login, window closed: toast ${await h.lua('local s = PP_NS.Toasts.State(); return type(s) == "table" and s.current and tostring(s.current.title) or "none"')}`);
    await h.evaluate(`T.w().runSlash('/pp'); true`);
    // The first open, frame by frame.
    for (const [ms, label] of [[150, '0.15s'], [850, '1s'], [2000, '3s'], [3000, '6s'], [4000, '10s'], [5000, '15s']]) {
      await h.adv(ms);
      const st = await h.lua(`local s = PP_NS.Toasts.State(); local c = type(s) == "table" and s.current
        return "away page " .. tostring(PP_NS.AwayUI ~= nil and PP_NS.AwayUI.IsShown()) .. ", ledger " .. tostring(PP_NS.LedgerUI.IsShown()) .. ", toast " .. (c and (tostring(c.title) .. " / " .. tostring(c.text or c.reward or "")) or "none") .. ", queued " .. tostring(type(s) == "table" and s.queued or 0)`);
      say(`[${tag}] first open +${label}: ${plain(st)}`);
      await shot(`first-open-${label}`, true);
    }
    await cur();
    // #81: the While you were away page comes first, then the Ledger.
    if (await h.lua('return PP_NS.AwayUI ~= nil and PP_NS.AwayUI.IsShown()')) {
      say(`[${tag}] While you were away: ${plain(await h.lua('local o = {} for _, r in ipairs(PP_NS.AwayUI.frame.panel.rows) do if r:IsShown() then o[#o + 1] = r.text:GetText() end end return table.concat(o, " / ")'))}`);
      await shot('away-page', true);
      await h.click('PP_NS.AwayUI.frame.panel.ok'); await h.adv(800);
      say(`[${tag}] after the page: ledger page up ${await h.lua('return PP_NS.LedgerUI.IsShown()')}`);
    }
    if (await h.lua('return PP_NS.LedgerUI.IsShown()')) { await h.clickText('Continue'); await h.adv(400); }
    await h.unhover();
    await h.adv(8000);
    await shot('home', true);
    say(`[${tag}] Home strings (${(await h.texts()).length}): ${(await h.texts()).join(' / ')}`);
    const inv = await h.lua(`local f = ${HOME}; local o = {}
      local function on(name, r) if r and r.IsShown and r:IsShown() then o[#o + 1] = name end end
      on("rank bar", PuzzlesPeonsFrame.adventurerRank) on("candle balance", PuzzlesPeonsFrame.candles)
      on("gold", f.gold) on("supplies button", f.supplyButton)
      for i, w in ipairs(f.wells) do on("supply slot " .. i, w) end
      on("continue banner", f.continue) on("daily banner", f.dailyBanner) on("event banner", f.eventBanner)${SAVE ? ' on("tournament banner", f.tournamentBanner)' : ''}
      local cards, headers = 0, 0
      for _, c in ipairs(f.list.cells) do if c:IsShown() then if c.key then cards = cards + 1 else headers = headers + 1 end end end
      o[#o + 1] = cards .. " dungeon cards" if headers > 0 then o[#o + 1] = headers .. " section headers" end
      on("contract panel", f.contract) on("next line", f.next) on("medal legend", f.legend) on("pick-a-dungeon hint", f.hint)
      on("helper hint", f.helperHint) on("team panel", f.team) on("team tabs", f.team.tabs)
      return table.concat(o, ", ") .. " | list items " .. #f.list.items .. ", offset " .. f.list.offset`);
    say(`[${tag}] Home shows: ${inv}`);
    say(`[${tag}] Next line: ${plain(await h.lua(`local n = ${HOME}.next; return n and n:IsShown() and n.text:GetText() or ""`))}`);
    for (const [name, expr] of [['rank', 'PuzzlesPeonsFrame.adventurerRank'], ['candles', 'PuzzlesPeonsFrame.candles'], ['daily', `${HOME}.dailyBanner`], ['event', `${HOME}.eventBanner`], ...(SAVE ? [['tournament', `${HOME}.tournamentBanner`]] : [])]) {
      if (!(await h.lua(`local r = ${expr}; return r ~= nil and r:IsShown()`))) continue;
      await h.hover(expr); say(`[${tag}] tooltip ${name}: ${await h.tip()}`); await shot(`home-tip-${name}`, true); await h.unhover();
    }
    // The whole list, a wheel notch at a time: where are the new dungeons and the zones?
    await h.wheel(`${HOME}.list`, 1, 30); await h.unhover();
    const items = await h.lua(`local o = {} for i, d in ipairs(${HOME}.list.items) do o[#o + 1] = tostring(PP_NS.UI.Data.dungeonKey(d) or ("[" .. tostring(d.section or d.kind or "header") .. "]")) end return table.concat(o, ", ")`);
    say(`[${tag}] Home list, top to bottom: ${items}`);
    const total = await h.lua(`return #${HOME}.list.items`);
    for (let off = 0; off < total; off += 3) {
      await shot(`home-list-${String(off).padStart(2, '0')}`);
      await h.wheel(`${HOME}.list`, -1, 3); await h.unhover();
    }
    await h.wheel(`${HOME}.list`, 1, 30); await h.unhover();
    // A cleared dungeon's stage list (back-filled) and an inserted dungeon's card.
    for (const key of CARDS) {
      for (let k = 0; k < 16; k++) {
        const found = await h.lua(`for i, c in ipairs(${HOME}.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
        if (found) {
          await h.hover(`${HOME}.list.cells[${found}]`); say(`[${tag}] card tooltip ${key}: ${String(await h.tip()).slice(0, 500)}`); await h.unhover();
          await h.click(`${HOME}.list.cells[${found}].stagesChip`); await h.adv(250); await h.unhover();
          await shot(`stages-${key}`);
          say(`[${tag}] stage list ${key}: ${await h.lua(`local o = {} for i, r in ipairs(${HOME}.stagePanel.rows) do if r:IsShown() then o[#o + 1] = r.stage.name .. " [" .. r.start.label:GetText() .. (r.tick:IsShown() and ", tick" or "") .. "] " .. tostring(r.detail:GetText()) end end return table.concat(o, " ; ")`)}`);
          await h.click(`${HOME}.list.cells[1].stagesChip`); await h.adv(200);
          break;
        }
        await h.wheel(`${HOME}.list`, -1, 1);
      }
      await h.wheel(`${HOME}.list`, 1, 30); await h.unhover();
    }
    // The other screens a returning player checks.
    for (const key of ['bounties', 'recruit', 'team', 'book']) {
      await h.nav(key); await cur();
      await shot(`nav-${key}`);
      say(`[${tag}] ${key}: ${(await h.texts()).slice(9, 70).join(' / ')}`);
      if (key === 'bounties') { await h.clickText('Feats'); await h.adv(250); await shot('nav-bounties-feats'); say(`[${tag}] feats: ${(await h.texts()).slice(9, 90).join(' / ')}`); }
      if (key === 'recruit') { for (const tab of ['Shop', 'Quartermaster', 'Draw']) { await h.clickText(tab); await h.adv(250); if (tab !== 'Draw') await shot(`nav-recruit-${tab.toLowerCase()}`); } }
      if (key === 'team') {
        for (let k = 0; k < 5 && (await h.hasText('Got it')); k++) {
          say(`[${tag}] Team hint: ${(await h.texts()).filter((t) => /^New: |Slot 6 holds/.test(t)).join(' / ')}`);
          await shot(`team-hint-${k + 1}`);
          await h.clickText('Got it'); await h.adv(200);
        }
        await h.clickText('Release'); await h.adv(300); await shot('team-release');
        say(`[${tag}] release: ${(await h.texts()).slice(9, 50).join(' / ')}`);
        await h.clickText('Done'); await h.adv(200); // review 2: close the Release list, so the Book shot below is the Book
      }
    }
    await h.nav('home');
    // The first run back: Results for a veteran (Rested, a back-filled stage's first win).
    const errs = await h.evaluate('T.errors()');
    say(`[${tag}] Lua errors: ${errs.length ? errs.join(' | ') : 'none'}`);
  } catch (e) {
    console.log('EXCEPTION ' + e.stack);
    say(`[${tag}] EXCEPTION ${e.message}`);
    try { await h.shotScreen(`vet-${tag}-exception`, 100); } catch { /* ignore */ }
    h.failed++;
  }
  return h.close();
}

const { text, before } = SAVE ? loadOldSave() : buildOldSave();
// --dates=tag:YYYY-MM-DD[:hour],... (review 2); the default is the first review's two.
const DATES = ARGS.dates
  ? String(ARGS.dates).split(',').map((d) => { const [tag, ymd, hour] = d.split(':'); const [y, m, dd] = ymd.split('-').map(Number); return { tag, when: at(y, m, dd, hour ? Number(hour) : 18), label: `${tag} ${ymd}` }; })
  : [{ tag: 'today', when: at(2026, 11, 24), label: 'today 2026-11-24' }, { tag: 'veil', when: at(2026, 12, 20), label: 'Winter Veil 2026-12-20' }];
for (const d of DATES) headDiff(text, before, d.when, d.label);
let failed = 0;
if (!ARGS.headless) for (const d of DATES) failed += await shots(text, d.when, d.tag);
fs.writeFileSync(path.join(OUT, 'veteran.log.txt'), lines.join('\n') + '\n');
process.exit(failed ? 1 : 0);
