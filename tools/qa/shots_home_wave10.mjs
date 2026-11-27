// Wave 10 integration: Home with every banner live at once. #67's daily, #73/#94's events with a second festival on (the
// "+1" over the icon and the panel's switch) and #93's tournament card share the banner row. UI scale 1.0 and 0.64. Each
// shot also checks the rectangles: the three banners sit inside Home and apart from each other, and every visible text
// on them fits its own box and its banner.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_home_wave10.mjs [outDir=_scratch/shots-home-wave10]
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-home-wave10';
const H = 3600;
const at = (y, m, d, hour = 18) => Date.UTC(y, m - 1, d) / 1000 + hour * H;
const HS = 'PP_SCREEN.home';
// Past Shadowfang Keep (the tournament opens there) and Westfall (the daily's first tier), every tip seen.
const READY = `local p = PP_NS.db.profile; p.tutorial.drag = true
  for _, k in ipairs({ "elwynn", "westfall", "ragefire", "deadmines", "shadowfang" }) do p.dungeons[k] = { unlocked = true, clears = 1, best = 9 }; PP_NS.Stages.markCleared(p.dungeons[k], k) end
  for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint", "drag", "poison", "atkDown" }) do p.tutorial[k] = true end
  for _, e in pairs(p.collection) do e.level = 24 end
  PP_NS.UI.Refresh(); return 1`;
// Rectangles of the three banners, in screen units: overlaps, banners outside Home, and texts wider than their box or
// running past their banner. Returns "" when all is well, else one line per problem.
const LAYOUT = `local s = ${HS}
  local out = {}
  local function rect(f) return f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop() end
  local names = { "dailyBanner", "eventBanner", "tournamentBanner" }
  local L, R, B, T = rect(s)
  for i, a in ipairs(names) do
    local fa = s[a]
    if not (fa and fa:IsShown()) then out[#out + 1] = a .. " hidden" else
      local l, r, b, t = rect(fa)
      if l < L - 0.5 or r > R + 0.5 or b < B - 0.5 or t > T + 0.5 then out[#out + 1] = a .. " outside Home" end
      for j = i + 1, #names do
        local fb = s[names[j]]
        if fb and fb:IsShown() then
          local l2, r2, b2, t2 = rect(fb)
          if l < r2 - 0.5 and l2 < r - 0.5 and b < t2 - 0.5 and b2 < t - 0.5 then out[#out + 1] = a .. " overlaps " .. names[j] end
        end
      end
      for _, region in ipairs({ fa:GetRegions() }) do
        if region:GetObjectType() == "FontString" and region:IsShown() and (region:GetText() or "") ~= "" then
          local w, sw = region:GetWidth() or 0, region:GetStringWidth() or 0
          local tl, tr = region:GetLeft(), region:GetRight()
          local text = region:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
          if w > 0 and sw > w + 0.5 then out[#out + 1] = a .. ": '" .. text .. "' is cut (" .. string.format("%.1f > %.1f", sw, w) .. ")" end
          if text:sub(-3) == "..." then out[#out + 1] = a .. ": '" .. text .. "' is shortened" end
          if tl and (tl < l - 6 or tr > r + 6) then out[#out + 1] = a .. ": '" .. text .. "' runs past its banner" end
        end
      end
    end
  end
  return table.concat(out, "\\n")`;

let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `home-wave10-${tag}`, { scale });
  try {
    // 2027-02-10, a Wednesday: the Lunar Festival and Love is in the Air overlap, a weekday Elemental Invasion is the
    // daily, and the week's tournament is on.
    await h.evaluate(`T.w().setServerTime(${at(2027, 2, 10)}); true`);
    await h.start('murloc');
    await h.lua(READY);
    await h.goHome();
    h.expect(await h.lua(`return ${HS}.dailyBanner:IsShown() and ${HS}.eventBanner:IsShown() and ${HS}.tournamentBanner:IsShown()`) === true,
      `${tag}: the daily, the event and the tournament banners all show`);
    h.expect(await h.lua(`return ${HS}.eventBanner.more:IsShown() and ${HS}.eventBanner.more:GetText()`) === '+1', `${tag}: the event banner shows +1`);
    const problems = await h.lua(LAYOUT);
    h.expect(problems === '', `${tag}: nothing overlaps or is cut off${problems ? '\n' + problems : ''}`);
    // #109: Home is one stack (banners, list, Next line, contract strip, team): with every banner up it still ends
    // above the nav strip, and nothing in it overlaps.
    const stack = await h.lua(`local s = ${HS}; local out = {}
      local parts = { "list", "next", "helperHint", "contract", "team" }
      local navTop = PuzzlesPeonsFrame.nav:GetTop()
      if s.team:GetBottom() < navTop - 0.5 then out[#out + 1] = "the team panel runs into the nav strip" end
      for i = 1, #parts - 1 do
        local a, b = s[parts[i]], s[parts[i + 1]]
        if a:IsShown() and b:IsShown() and a:GetBottom() < b:GetTop() - 0.5 then out[#out + 1] = parts[i] .. " overlaps " .. parts[i + 1] end
      end
      return table.concat(out, "; ")`);
    h.expect(stack === '', `${tag}: the stack fits above the nav strip${stack ? ' (' + stack + ')' : ''}`);
    await h.shot('home-01-three-banners', 250);
    for (const b of ['dailyBanner', 'eventBanner', 'tournamentBanner']) {
      await h.hover(`${HS}.${b}`);
      await h.adv(200);
      await h.shot(`home-02-tooltip-${b}`, 150, 260);
      await h.unhover();
    }
    // The switch: the panel shows the other festival, and Home keeps every banner whole after it.
    await h.click(`${HS}.eventBanner`);
    await h.adv(200);
    h.expect(await h.lua(`return ${HS}.eventPanel.other:IsShown()`) === true, `${tag}: the panel offers the other festival`);
    await h.shot('home-03-event-panel', 250);
    await h.click(`${HS}.eventPanel.other`);
    await h.adv(200);
    await h.shot('home-04-event-panel-switched', 250);
    await h.click(`${HS}.eventPanel.close`);
    await h.adv(150);
    const after = await h.lua(LAYOUT);
    h.expect(after === '', `${tag}: after the switch nothing overlaps or is cut off${after ? '\n' + after : ''}`);
    await h.shot('home-05-three-banners-switched', 250);
    // A best grade on the tournament's narrow tile.
    await h.lua(`local db = PP_NS.db; PP_NS.Game.settleTournament(db, PP_NS.UI.Data.clock())
      local t = db.profile.tournament; t.best, t.grade = 2100, "S"; PP_NS.UI.Refresh() return 1`);
    await h.adv(150);
    const graded = await h.lua(LAYOUT);
    h.expect(graded === '', `${tag}: with a grade on the tile nothing overlaps or is cut off${graded ? '\n' + graded : ''}`);
    await h.shot('home-06-three-banners-graded', 250);
  } catch (e) {
    console.log('ERROR', e.stack || e);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
