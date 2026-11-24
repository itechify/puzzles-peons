// The PAD-feel battle pacing (#58 turn count, #59 walk between floors and the boss alert): shots of a 10-combo turn mid-count,
// at the total, at the Leader and Helper stamps and as the hits count up, a 4-combo turn's total, then the walk to the next
// floor, the WARNING alert before a mid-dungeon boss, and the minimal setting's flash. Real drags and the real presenter;
// Lua sets up the run (team, board, enemy HP). The Deadmines walk shows #60's painted layers (Content/StageArt.lua).
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_pace.mjs [outDir=_scratch/shots-pace] [uiScale=1] [part=all|count|walk]
// Emulator rendering only: models are placeholders and fonts approximate the client's.
import { launch } from './shots_harness.mjs';
const scale = Number(process.argv[3] || 1);
const part = process.argv[4] || 'all';
const tag = String(scale).replace('.', '');
const h = await launch(process.argv[2] || '_scratch/shots-pace', 'pace' + tag + part, { scale });
const BS = 'PP_NS.Screens.battle._state()';
const setRows = (rows) => `local ns = PP_NS; local r = ns.db.run; r.board = ns.Board.fromRows({ "${rows.join('","')}" })
  ns.Screens.battle._sync(false); return 1`;
// Ten combos ready on the board (two per row, no two of one colour touching), so any swap resolves them all.
const TEN = ['FFFIII', 'NNNLLL', 'FFFIII', 'NNNLLL', 'DDDHHH'];
const FOUR = ['FFFIII', 'NNNLLL', 'DINLDI', 'NLDINL', 'DINLDI'];

// A team of six (#62): five own members in five colours with a static x3 leader, and a x2-at-3-combos helper in slot 6.
const TEAM = `local ns = PP_NS; local r = ns.db.run
  ns.Leaders.qa_pace_lead = { name = "Pace Lead", effects = { { kind = "stat", atk = 3 } } }
  ns.Leaders.qa_pace_help = { name = "Pace Help", effects = { { kind = "combos", n = 3, atk = 2 } } }
  local base = r.team[1]
  local attrs = { "fire", "frost", "nature", "shadow", "holy", "fire" }
  for i = 1, 6 do
    local m = ns.Util.deepCopy(base); m.attr = attrs[i]; m.sub = nil; m.atk = 120 + 10 * i; m.bound = 0; m.cd = m.cdMax or 5
    m.helper, m.borrowed = nil, nil
    m.leader = (i == 1) and "qa_pace_lead" or ((i == 6) and "qa_pace_help" or "qa_none")
    r.team[i] = m
  end
  r.team[6].helper = true; r.team[6].uid = nil; r.team[6].borrowed = { from = "Mira Coppervein", source = "adventurer" }
  ns.Leaders.qa_none = { name = "None", effects = {} }
  for _, e in ipairs(r.enemies) do e.hp, e.maxHp = 900000, 900000; e.cd = 9 end
  r.hp = r.maxHp
  ns.Screens.battle._sync(false); return 1`;

async function startRun(dungeon, starter = 'peon') {
  await h.start(starter);
  await h.lua(`local ns = PP_NS; local p = ns.db.profile; p.tutorial.drag = true; p.tutorial.helperHint = true; p.tutorial.active = true
    for _, e in pairs(p.collection) do e.level = 20 end
    for _, k in ipairs(ns.DungeonOrder) do p.dungeons[k] = p.dungeons[k] or { clears = 0 }; p.dungeons[k].unlocked = true end
    ns.UI.Refresh(); return 1`);
  await h.openDungeon(dungeon); // the card's Start plays the main stage, the dungeon as it was
  await h.goHome();
  // #69: with Ragefire Chasm before the Deadmines, the card may need a scroll to come on screen.
  await h.lua(`local l = PP_SCREEN.home.list; for i, d in ipairs(l.items) do if d.key == "${dungeon}" then l:EnsureVisible(i) end end return 1`);
  await h.repaint('home');
  const idx = await h.lua(`for i, row in ipairs(PP_SCREEN.home.list.cells) do if row:IsShown() and row.key == "${dungeon}" then return i end end return 1`);
  await h.click(`PP_SCREEN.home.list.cells[${idx}].start`);
  await h.sleep(1200); await h.setPaused(true); await h.adv(1500);
  h.expect(await h.lua(`return PP_NS.db.run ~= nil and PP_NS.db.run.dungeon == "${dungeon}"`), `a ${dungeon} run started`);
}

const idle = () => h.advUntil(`return not ${BS}.busy`, 20000, 100);

try {
  if (part === 'all' || part === 'count') {
    await startRun('deadmines');
    await h.lua(TEAM);
    await h.lua(setRows(TEN));
    await h.adv(300);
    // ---- #58: a 10-combo turn.
    await h.drag([29, 30]);
    await h.advUntil(`return (${BS}.comboLive or 0) >= 5`, 4000, 20);
    await h.shot(`pace-count-mid-${tag}`, 60);
    // The 7+ combo flash: the frame it is brightest in.
    await h.advUntil(`local f = ${BS}.bigFlash; return f ~= nil and f:IsShown() and f:GetAlpha() > 0.4`, 6000, 10);
    await h.shot(`pace-count-flash-${tag}`, 30);
    await h.advUntil(`return ${BS}.banner:IsShown() and ${BS}.banner:GetAlpha() > 0.95`, 6000, 20);
    await h.adv(120);
    await h.shot(`pace-count-total-${tag}`, 60);
    h.expect(/Combos!$/.test(await h.lua(`return ${BS}.banner.text:GetText()`)), 'the total banner says "N Combos!"');
    await h.advUntil(`local s = ${BS}.stamps; return s and s[2] and s[2]:IsShown() and s[2]:GetAlpha() > 0.9`, 3000, 20);
    await h.shot(`pace-count-stamps-${tag}`, 60);
    const stamps = await h.lua(`local out = {} for _, f in ipairs(${BS}.stamps or {}) do out[#out + 1] = f.text:GetText() end return table.concat(out, "|")`);
    h.expect(stamps === 'Leader x3|Helper x2', `the stamps are Leader x3 and Helper x2 (${stamps})`);
    await h.advUntil(`for _, c in ipairs(${BS}.cards) do if c.countTween and not c.countTween.dead then return false end end return ${BS}.stamps[2]:GetAlpha() < 0.9`, 3000, 20);
    await h.shot(`pace-count-raced-${tag}`, 60);
    // The core's totals are what the cards show at the end of the race.
    const cards = await h.lua(`local S = ${BS}; local out = {} for i, c in ipairs(S.cards) do if c.preview:IsShown() then out[#out + 1] = i .. "=" .. c.preview:GetText() end end return table.concat(out, ",")`);
    const want = await h.lua(`local S = ${BS}; local out = {} for i = 1, #S.cards do local st = S.plan and S.plan.stages[i]; if st and st.total > 0 then out[#out + 1] = i .. "=" .. PP_NS.Util.fmtInt(st.total) end end return table.concat(out, ",")`);
    h.expect(cards === want && cards !== '', `the cards show the attack totals (${cards} vs ${want})`);
    await h.advUntil(`local S = ${BS}; for _, l in pairs(S.hitLanes or {}) do if #l > 0 then return true end end return false`, 4000, 20);
    await h.adv(90);
    await h.shot(`pace-count-hits-${tag}`, 60);
    await idle();
    await h.adv(800);
    await h.shot(`pace-count-after-${tag}`, 60);
    // ---- A 4-combo turn: no flash, the helper's x2 needs 3 combos, so both stamps again.
    await h.lua(TEAM);
    await h.lua(setRows(FOUR));
    await h.adv(300);
    await h.drag([25, 26]);
    await h.advUntil(`return ${BS}.banner:IsShown() and ${BS}.banner:GetAlpha() > 0.95`, 6000, 20);
    await h.adv(150);
    await h.shot(`pace-count-four-${tag}`, 60);
    await idle();
  }
  if (part === 'all' || part === 'walk') {
    // ---- #59 on #60's painted Deadmines layers: floors 1 -> 2 (the walk), 2 -> 3 (Rhahk'zor: the alert), 3 -> 4 (the walk
    // again, the scenery carrying on), 4 -> 5 (Gilnid) on the minimal setting.
    if (part === 'walk') await startRun('deadmines');
    const kill = async () => {
      await h.lua(TEAM);
      await h.lua(setRows(FOUR));
      await h.lua('for _, e in ipairs(PP_NS.db.run.enemies) do e.hp = 1; e.status = {}; e.cd = 9 end PP_NS.Screens.battle._sync(false); return 1');
      await h.adv(200);
      await h.drag([25, 26]);
    };
    const labelUp = `local f = ${BS}.walkLabel; return f ~= nil and f:IsShown() and f:GetAlpha() > 0.95`;
    const alertUp = `local a = ${BS}.alert; return a ~= nil and a.mid:IsShown() and a.mid:GetAlpha() > 0.9`;
    h.expect(await h.lua(`return ${BS}.layersPainted == true and #${BS}.layers == 3`), 'the Deadmines stage shows its three painted layers');
    await h.shot(`pace-walk-pips-${tag}`, 60);
    await kill();
    await h.advUntil(labelUp, 8000, 20);
    await h.shot(`pace-walk-mid-${tag}`, 60);
    await idle(); await h.adv(600);
    await h.shot(`pace-walk-next-${tag}`, 60);
    await kill();
    await h.advUntil(`local a = ${BS}.alert; return a ~= nil and a.top:IsShown() and a.top:GetAlpha() > 0.95`, 9000, 20);
    await h.adv(200);
    await h.shot(`pace-alert-stripes-${tag}`, 60);
    await h.adv(700);
    await h.shot(`pace-alert-pulse-${tag}`, 60);
    await h.advUntil(`local a = ${BS}.alert; return a ~= nil and not a.mid:IsShown()`, 6000, 20);
    await h.adv(260);
    await h.shot(`pace-alert-boss-${tag}`, 60);
    await idle(); await h.adv(600);
    await kill();
    await h.advUntil(labelUp, 8000, 20);
    await h.adv(150);
    await h.shot(`pace-walk-layered-${tag}`, 60);
    await idle(); await h.adv(600);
    await h.lua('PP_NS.db.settings.anim = "minimal"; PP_NS.Screens.battle._sync(false); return 1');
    await kill();
    await h.advUntil(alertUp, 6000, 10);
    await h.shot(`pace-alert-minimal-${tag}`, 30);
    await idle();
  }
} finally {
  process.exitCode = (await h.close()) ? 1 : 0;
}
