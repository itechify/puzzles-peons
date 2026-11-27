// Shared driver for the whole-game review (#78): the browser harness (shots_harness.mjs) with the Innkeeper's Ledger
// left ON, the page clock paused (only h.adv passes time, and every ms is counted), a saved game seeded from text
// (the veteran), a board planner, real drags, and a run diary. Lua is used to read state and to plan a move; every
// input is a real mouse event. The veteran script also sets up an OLD build's profile through that build's own code.
import fs from 'node:fs';
import path from 'node:path';
import { launch, REPO } from './shots_harness.mjs';

export { REPO };
const H = 3600;
export const at = (y, m, d, hour = 18) => Date.UTC(y, m - 1, d) / 1000 + hour * H;
export const plain = (s) => String(s || '').replace(/\|c[0-9a-fA-F]{8}|\|r/g, '').replace(/\|T[^|]*\|t ?/g, '');

// The namespace, found the way shots_harness.mjs's start() finds it (the slash handler's upvalues).
const GRAB = `
  local function find(f) local i = 1 while true do local n, v = debug.getupvalue(f, i); if not n then break end; if n == "ns" then return v end; i = i + 1 end end
  local UI = select(2, debug.getupvalue(SlashCmdList.PUZZLESPEONS, 2))
  for k, v in pairs(UI) do if type(v) == "function" then local ns = find(v); if ns then PP_NS = ns; break end end end
  return PP_NS ~= nil`;

// A good-enough move from the addon's own board code (tools/qa/lib.mjs QA.plan, unchanged in spirit).
const PLAN = `
  local ns = PP_NS
  local Board, RNG = ns.Board, ns.RNG
  local run = PuzzlesPeonsDB.run
  if not run then return nil end
  PP_PLAN_SEED = (rawget(_G, "PP_PLAN_SEED") or 7) + 101
  local rng = RNG.new(PP_PLAN_SEED)
  local attrs = {}
  for _, m in ipairs(run.team) do attrs[m.attr] = true; if m.sub then attrs[m.sub] = true end end
  local lowHp = run.hp < run.maxHp * 0.5
  local best, bestScore = nil, -1
  for k = 1, 300 do
    local b = Board.copy(run.board)
    local start = run.startCell or rng:int(1, Board.size(run.board))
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
      end
      if score > bestScore then best, bestScore = path, score end
    end
  end
  return table.concat(best, ",")`;

const BUSY = `local B = PP_NS.Screens.battle; local S = B._state and B._state(); if not S then return false end
  return (S.busy or (S.view and (S.view:IsDragging() or S.view:IsAnimating()))) and true or false`;

// One line of the player's wallet and progress, as "k=v;k=v".
const STATE = `
  local ns = PP_NS; local db = PuzzlesPeonsDB; local p = db.profile
  local o = {}
  local function put(k, v) o[#o + 1] = k .. "=" .. tostring(v) end
  put("gold", p.gold or 0)
  put("candles", ns.Economy.balance(db))
  put("comm", p.commendations or 0)
  local rk = ns.Rank.summary(p)
  put("rank", rk.rank) put("rankXp", rk.xp .. "/" .. rk.nextXp) put("rested", rk.restedRuns)
  local n, top, sum, tn = 0, 0, 0, 0
  for _, e in pairs(p.collection) do n = n + 1; if e.level > top then top = e.level end end
  for _, uid in ipairs(ns.Profile.teamUids(p, p.activeTeam)) do local e = p.collection[uid]; if e then sum = sum + e.level; tn = tn + 1 end end
  put("owned", n) put("topLevel", top) put("teamAvg", tn > 0 and string.format("%.1f", sum / tn) or "0") put("teamSize", tn)
  local ess = 0
  for _, k in ipairs({ "fire_essence", "frost_essence", "nature_essence", "holy_essence", "shadow_essence" }) do ess = ess + (p.items[k] or 0) end
  put("essences", ess) put("idols", p.items.idol_of_awakening or 0)
  local bag = 0
  for _, c in pairs(p.bag or {}) do bag = bag + c end
  put("supplies", bag)
  put("contract", p.contract and (p.contract.key .. " " .. p.contract.progress .. "/" .. p.contract.need) or "none")
  put("ledger", p.ledger and (p.ledger.stamps or 0) or 0)
  local open, cleared = {}, {}
  for _, k in ipairs(ns.DungeonOrder) do
    local d = p.dungeons[k]
    if d and d.unlocked then open[#open + 1] = k end
    if d and (tonumber(d.clears) or 0) > 0 then cleared[#cleared + 1] = k end
  end
  put("open", table.concat(open, ",")) put("cleared", table.concat(cleared, ","))
  put("screen", tostring(ns.UI.current))
  return table.concat(o, ";")`;

// opts: scale, time (server epoch seconds, pinned before anything loads the save), sv (SavedVariables text to boot from).
export async function open(outDir, tag, opts = {}) {
  const h = await launch(outDir, tag, { scale: opts.scale || 1, ledger: true });
  h.ms = 0; // emulated time passed, in ms (the page clock is paused: only adv moves it)
  await h.setPaused(true);
  const adv0 = h.adv;
  h.adv = async (ms) => { h.ms += ms; await h.evaluate(`T.w().advance(${ms}); true`); };
  h.advSlow = async (ms) => { h.ms += ms; await adv0(ms); };
  if (opts.time) await h.evaluate(`T.w().setServerTime(${opts.time}); true`);
  if (opts.sv !== undefined) {
    // The save a client would find at login: write it where the page keeps SavedVariables, then log in fresh.
    await h.evaluate(`localStorage.clear(); localStorage.setItem('ppemu:sv:PuzzlesPeons:PuzzlesPeons', ${JSON.stringify(opts.sv)}); T.w().boot(false); true`);
  } else {
    await h.evaluate(`localStorage.clear(); T.w().boot(false); true`);
  }
  if (opts.time) await h.evaluate(`T.w().setServerTime(${opts.time}); true`);
  await h.adv(100);
  h.grab = async () => h.expect(await h.lua(GRAB), 'namespace grabbed');
  // A button by its label, never a tooltip's own title (the cursor often rests on the button just clicked); with
  // several, the one on the highest frame level first (a dialog's button over a same-named one under it).
  h.clickText = async (s, nth = 0) => {
    await h.unhover();
    return h.evaluate(`(() => { const w = T.w();
      const inTip = (r) => { for (let f = r.parent; f; f = f.parent) if (f.objectType === 'GameTooltip') return true; return false; };
      const hits = w.findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText() === ${JSON.stringify(s)} && !inTip(r) && r.parent);
      if (${nth} === 0) hits.sort((a, b) => (b.parent.GetFrameLevel ? b.parent.GetFrameLevel() : 0) - (a.parent.GetFrameLevel ? a.parent.GetFrameLevel() : 0));
      if (!hits[${nth}]) return false;
      w.click(...w.centerOf(hits[${nth}].parent)); w.advance(16); return true; })()`);
  };
  h.hasText = (s) => h.evaluate(`T.w().findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText() === ${JSON.stringify(s)}).length`);
  // Every visible string inside the addon window (or the whole screen), for copy checks and element counts.
  h.texts = (whole = false) => h.evaluate(`(() => { const w = T.w();
    const inWin = (r) => { for (let f = r.parent; f; f = f.parent) if (f.name === 'PuzzlesPeonsFrame') return true; return false; };
    return w.findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText().trim() !== '' && (${whole} || inWin(r))).map((r) => r.plainText()); })()`);
  h.state = async () => Object.fromEntries(String(await h.lua(STATE)).split(';').map((kv) => { const i = kv.indexOf('='); return [kv.slice(0, i), kv.slice(i + 1)]; }));
  h.screen = () => h.lua('return PP_NS.UI.current');
  h.nav = async (key) => { await h.click(`PuzzlesPeonsFrame.nav.buttons.${key}`); await h.adv(300); await h.unhover(); };
  // Review 2: onTick (optional) runs after every 200 ms step while the presentation plays, to catch a boss WARNING or a
  // mechanic's banner that is gone by the time the board settles.
  h.settle = async (max = 20000, onTick = null) => {
    let t = 0;
    for (; t < max; t += 200) { await h.adv(200); if (onTick) await onTick(t); if (t >= 400 && (await h.lua(BUSY)) === false) break; }
    return t;
  };
  h.plan = async () => { const s = await h.lua(PLAN); return s ? s.split(',').map(Number) : null; };
  h.runExists = () => h.lua('return PuzzlesPeonsDB.run ~= nil');
  h.tip = () => h.evaluate(`(() => { const t = T.w().getFrame('GameTooltip'); if (!t || !t.isVisible() || !t.lines) return '';
    return t.lines.map((l) => String(l.left || '').replace(/\\|c[0-9a-fA-F]{8}|\\|r/g, '')).join(' | '); })()`);
  // The toasts on screen now: each one's text and its rect, so stacking can be counted.
  h.toasts = () => h.lua(`local T = PP_NS.Toasts; if not T then return "" end
    local o = {}
    for _, f in ipairs(T.frames or T.active or {}) do if f.IsShown and f:IsShown() then o[#o + 1] = "toast" end end
    return table.concat(o, ",")`);
  h.diary = [];
  h.log = (s) => { const line = `[${(h.ms / 1000).toFixed(0).padStart(5)}s] ${s}`; h.diary.push(line); console.log(line); };
  h.saveText = () => h.evaluate(`T.w().saveVariables()`);
  h.writeDiary = (name) => fs.writeFileSync(path.join(h.OUT, name), h.diary.join('\n') + '\n');
  return h;
}

// Plays the run on screen to its end with planned real drags. onMove(n) may take shots; onTick(ms) runs while the
// presentation between moves plays (review 2). Uses every ready active
// (a click on the card) once the run's tutorial has let go. Returns { moves, result, ms }.
export async function playRun(h, { maxMoves = 120, onMove = null, actives = true, onDowned = 'giveUp', onTick = null } = {}) {
  const t0 = h.ms;
  let moves = 0;
  while ((await h.runExists()) && moves < maxMoves) {
    await h.settle(20000, onTick);
    if (!(await h.runExists())) break;
    if (await h.lua('local r = PuzzlesPeonsDB.run; return r ~= nil and r.downed == true')) {
      const btn = onDowned === 'continue' ? 'accept' : 'decline';
      await h.click(`PP_NS.Screens.battle._state().continue.panel.${btn}`);
      await h.settle();
      await h.adv(600);
      continue;
    }
    if (onMove) await onMove(moves);
    if (actives && moves >= 2) {
      const ready = await h.lua(`local run = PuzzlesPeonsDB.run; if not run then return "" end
        local S = PP_NS.Screens.battle._state(); local out = {}
        for i, m in ipairs(run.team) do
          if m.active and PP_NS.Actives[m.active] and (m.cd or 0) <= 0 and (m.bound or 0) <= 0 and S.cards[i]:IsVisible() and PP_NS.Skills.canUse(run, i) then out[#out + 1] = i end
        end
        return table.concat(out, ",")`);
      for (const slot of String(ready || '').split(',').filter(Boolean)) {
        if (!(await h.runExists())) break;
        await h.click(`PP_NS.Screens.battle._state().cards[${slot}]`);
        await h.settle();
      }
      if (!(await h.runExists())) break;
    }
    const cells = await h.plan();
    if (!cells) break;
    await h.drag(cells);
    h.ms += 30 + 40 * (cells.length - 1) + 30;
    moves++;
  }
  await h.settle();
  await h.adv(2500);
  const result = await h.lua('local r = PuzzlesPeonsDB.lastResult; return r and r.result or "none"');
  return { moves, result, ms: h.ms - t0 };
}
