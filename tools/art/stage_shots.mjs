// Draft composites for the stage scenery (#60): the layers of ns.StageArt[dungeon] drawn into the real battle
// stage in the browser emulator, behind the real enemy slots (names, badges, HP bars, intents), at rest, mid-scroll
// and under hit numbers presented through the real screen (Battle._present).
// The emulator cannot render 3D creature models, so every enemy shows the addon's own portrait fallback (the
// client's look when a model is missing); it sits on the feet line like a model's feet.
// Nothing here changes the addon: the layer textures are created on the stage frame by this script only.
// Usage (repo root): python -I tools/art/make_stage.py && node tools/emulator/build.mjs &&
//   node tools/art/stage_shots.mjs [dungeon=deadmines] [outDir=_scratch/stage-drafts]
import { launch } from '../qa/shots_harness.mjs';

const DUNGEON = process.argv[2] || 'deadmines';
const h = await launch(process.argv[3] || '_scratch/stage-drafts', 'stage-' + DUNGEON);
const BS = 'PP_NS.Screens.battle._state()';
try {
  await h.start('peon');
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    for _, k in ipairs(ns.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 2, best = 15 } end
    for _, e in pairs(p.collection) do e.level = 22 end
    for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint", "drag" }) do p.tutorial[k] = true end
    ns.Game.startRun(ns.db, "${DUNGEON}", 42); ns.UI.Show("battle")
    -- Floor n with fresh enemies from the core's own spawn (seeded), full HP.
    function PP_FLOOR(n, seed)
      local run = ns.db.run
      run.floor = n; run.status = { buffs = {} }; run.hp = run.maxHp
      ns.Run.spawnFloor(run, ns.RNG.new(seed or (900 + n)), {}, false)
      for _, e in ipairs(run.enemies) do e.hp = e.maxHp end
      ns.Screens.battle._sync(true)
    end
    -- The scenery: one texture per tile copy, laid out for camera position cam (stage px).
    function PP_STAGE(cam)
      local S = ns.Screens.battle._state()
      local art = ns.StageArt and ns.StageArt["${DUNGEON}"]
      if not art then return 0 end
      S.stageBg:Hide()
      S._draftLayers = S._draftLayers or {}
      for i, L in ipairs(art.layers) do
        local copies = S._draftLayers[i]
        if not copies then
          copies = {}
          for k = 1, math.floor(400 / L.width) + 2 do
            local t = S.stage:CreateTexture(nil, "BACKGROUND", nil, -8 + i)
            t:SetTexture(L.tex)
            t:SetSize(L.width, L.height)
            copies[k] = t
          end
          S._draftLayers[i] = copies
        end
        local off = (cam * L.speed) % L.width
        for k, t in ipairs(copies) do
          t:ClearAllPoints()
          t:SetPoint("TOPLEFT", S.stage, "TOPLEFT", -off + (k - 1) * L.width, -L.y)
        end
      end
      return 1
    end
    -- The portrait fallback in every live slot (the emulator has no 3D models).
    function PP_PORTRAITS()
      local S = ns.Screens.battle._state()
      for _, slot in ipairs(S.slots) do if slot:IsShown() and slot.model then slot.model:_showPortrait() end end
      return 1
    end
    return 1`);
  await h.setPaused(true);
  await h.adv(800);
  await h.unhover();
  const scene = async (floor, seed, cam) => {
    await h.lua(`PP_FLOOR(${floor}, ${seed}); return 1`);
    await h.adv(700);
    await h.lua(`PP_STAGE(${cam}); PP_PORTRAITS(); return 1`);
    await h.adv(100);
  };
  const live = async () => h.lua(`local n = 0 for _, e in ipairs(PP_NS.db.run.enemies) do n = n + 1 end return n`);

  // At rest: floor 2 (two enemies), floor 4 (its own spawn) and the boss floor.
  await scene(2, 902, 0);
  h.expect(await live() >= 2, 'two enemies on floor 2');
  await h.shot('01-at-rest', 200);
  await scene(4, 914, 0);
  await h.shot('02-at-rest-floor4', 200);
  await scene(3, 903, 0);
  await h.shot('03-at-rest-boss', 200);

  // Mid-scroll: the camera part way between floors (the prototype walks about 520 px per floor). Each layer sits
  // at cam * speed; the far wall has moved a quarter as far as the floor.
  await scene(2, 902, 0);
  for (const [i, cam] of [[1, 130], [2, 260], [3, 2600]]) {
    await h.lua(`PP_STAGE(${cam}); return 1`);
    await h.adv(50);
    await h.shot(`04-mid-scroll-${i}-cam${cam}`, 150);
  }
  // The empty stage while walking (the enemies have left): the scenery alone.
  await h.lua(`local S = ${BS}; for _, slot in ipairs(S.slots) do slot:Hide() end; PP_STAGE(2600); return 1`);
  await h.adv(50);
  await h.shot('05-walking-empty-cam2600', 150);
  // The same without Stage.lua's 15% black shade over the stage (#59 decides whether to keep it over painted art).
  await h.lua(`local S = ${BS}; local r = { S.stage:GetRegions() }
    for _, t in ipairs(r) do if t ~= S.stageBg and t.GetDrawLayer and select(2, t:GetDrawLayer()) == 1 then t:Hide() end end
    return 1`);
  await h.adv(50);
  await h.shot('05b-walking-empty-no-shade', 150);
  await h.lua(`local S = ${BS}; for _, t in ipairs({ S.stage:GetRegions() }) do if t ~= S.stageBg then t:Show() end end; S.stageBg:Hide(); return 1`);

  // Hit numbers over the enemies, through the real presenter. cam 0 is the worst case: a far lantern stands behind
  // enemy 1 and the crate lantern behind enemy 2. A holy hit from slot 5 and a WEAK! hit from slot 4 land on the top
  // rows, where the lanterns hang, in the lanterns' own gold; no later hit merges into them.
  for (const [name, cam] of [['06-damage-numbers-cam0', 0], ['07-damage-numbers-cam2600', 2600]]) {
    await scene(2, 902, cam);
    await h.lua(`local ns = PP_NS; local run = ns.db.run; local e1, e2 = run.enemies[1], run.enemies[2]
      ns.Screens.battle._present({
        { type = "comboTotal", combos = 4, mult = 1.75 },
        { type = "attack", slot = 5, attr = "holy", raw = 300, targets = { { enemy = 1, amount = 412, hp = e1.hp - 412 } } },
        { type = "attack", slot = 4, attr = "fire", raw = 300, targets = { { enemy = 2, amount = 268, hp = e2.hp - 268, mult = "strong" } } },
      }); PP_STAGE(${cam}); PP_PORTRAITS(); return 1`);
    // a: both numbers up at full strength; b: a moment later, risen.
    for (const [tag, ms] of [['a', 560], ['b', 220]]) {
      await h.adv(ms);
      await h.lua('PP_PORTRAITS(); return 1');
      await h.shot(name + '-' + tag, 0);
    }
    await h.advUntil(`return not ${BS}.busy`, 6000, 100);
  }
} finally {
  const failed = await h.close();
  process.exitCode = failed ? 1 : 0;
}
