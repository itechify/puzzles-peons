// The Candle shop (#45): the Recruit screen's two tabs, the Shop tab without Candles (buttons off, the reason in a
// tooltip), a row's tooltip with the way to the same thing without Candles, the shelves with Candles, after buying
// a material and a supply bundle, a full bag, and a row kind registered later listed under its own section.
// Real clicks; Lua only sets up the profile or registers the extra row.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_shop.mjs [outDir=_scratch/shots-shop]
import { launch } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-shop', 'shop');
const R = 'PP_SCREEN.recruit';
const clickText = (s) => h.evaluate(`T.clickText(${JSON.stringify(s)})`);
const cell = (key) => h.lua(`for i, c in ipairs(${R}.shop.cells) do if c:IsVisible() and c.item and c.item.key == "${key}" then return i end end return 0`);
try {
  await h.start('kobold');
  await h.setPaused(true);
  await h.evaluate('T.w().setServerTime(1795017600); true');
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    p.tutorial.drag = true; p.tutorial.helperHint = true
    for _, e in pairs(p.collection) do e.level = 12 end
    p.gold = 1250
    ns.UI.Refresh(); return 1`);
  await h.goHome();
  await clickText('Recruit');
  await h.adv(300);
  h.expect(await h.lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.reveal and c.draw then PP_SCREEN.recruit = c end end return PP_SCREEN.recruit ~= nil`), 'the Recruit screen is up');
  await h.shot('01-recruit-draw-tab-with-tabs', 250);

  // --- The Shop tab without Candles.
  await clickText('Shop');
  await h.adv(300);
  await h.shot('02-shop-no-candles', 250);
  await h.hover(`${R}.shop.cells[${await cell('material_fire_essence')}].body.buy`);
  await h.shot('03-shop-button-reason', 200, 300);
  await h.hover(`${R}.shop.cells[${await cell('supply_frost_oil')}].body`);
  await h.shot('04-shop-row-tooltip-supply', 200, 300);
  await h.hover(`${R}.shop.cells[${await cell('material_frost_essence')}].body`);
  await h.shot('05-shop-row-tooltip-material', 200, 300);
  await h.unhover();

  // --- With Candles: the shelves, then after a material and a supply bundle.
  await h.lua(`PP_NS.Economy.grant(PP_NS.db, "gift", "a", 12, 1795017600); PP_NS.Economy.markSeen(PP_NS.db, 999)
    PP_NS.UI.RefreshCurrency(); PP_NS.UI.Refresh(); return 1`);
  await h.shot('06-shop-ready', 250);
  await h.click(`${R}.shop.cells[${await cell('material_frost_essence')}].body.buy`);
  await h.click(`${R}.shop.cells[${await cell('supply_minor_healing_potion')}].body.buy`);
  await h.click(`${R}.shop.cells[${await cell('supply_minor_healing_potion')}].body.buy`);
  await h.adv(200);
  await h.shot('07-shop-after-buying', 250);
  await h.hover('PuzzlesPeonsFrame.candles');
  await h.shot('08-balance-tooltip-purchases', 200, 300);
  await h.unhover();

  // --- A full bag: that row's button is off.
  await h.lua(`PP_NS.db.profile.bag.frost_oil = 98; PP_NS.UI.Refresh(); return 1`);
  await h.hover(`${R}.shop.cells[${await cell('supply_frost_oil')}].body.buy`);
  await h.shot('09-shop-bag-full', 200, 300);
  await h.unhover();

  // --- A later system's row, registered at run time: its own section, the same row and button.
  await h.lua(`local ns = PP_NS
    ns.Shop.register("shotToken", {
      describe = function() return { name = "Latent Token (example)", icon = ns.Theme.Icon("chest"), detail = "An example row." } end,
      have = function(db) return db.profile.shotTokens or 0 end,
      check = function() return true end,
      grant = function(db, row) db.profile.shotTokens = (db.profile.shotTokens or 0) + row.count end,
    })
    ns.Shop.addRow({ key = "shot_token", kind = "shotToken", count = 1, price = 4, section = "upgrades", how = "Also earned in play (an example row)." })
    ns.UI.Refresh(); return 1`);
  await h.wheel(`${R}.shop`, -1, 5);
  await h.unhover();
  await h.shot('10-shop-registered-row', 250);
} finally {
  process.exitCode = (await h.close()) ? 1 : 0;
}
