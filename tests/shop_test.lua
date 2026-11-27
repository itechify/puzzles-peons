local T, ns = ...
-- The Candle shop (Core/Shop.lua, Content/Shop.lua): the shelves and their prices, buying materials and
-- supply bundles, refusals that change nothing, and the hook later systems register their rows into.
local Game, Shop, Economy, Profile, Util = ns.Game, ns.Shop, ns.Economy, ns.Profile, ns.Util

local NOW = 1795017600

local function newDb(candles)
  local db = Game.init(nil)
  Game.chooseStarter(db, "kobold")
  db.profile.tutorial.drag = true
  if (candles or 0) > 0 then Economy.grant(db, "gift", "test", candles, NOW) end
  return db
end

local function rowOf(list, key)
  for _, r in ipairs(list) do if r.key == key then return r end end
end

local function last(events)
  return events[#events]
end

------------------------------------------------------------------------ the shelves

T.test("every shipped row has a registered kind, a whole positive price and a way without Candles", function()
  T.ok(#ns.ShopRows >= 10, "the shop has rows")
  local seen, sections = {}, {}
  for _, s in ipairs(ns.ShopSections) do sections[s.key] = true end
  for _, row in ipairs(ns.ShopRows) do
    T.ok(type(row.key) == "string" and not seen[row.key], tostring(row.key) .. " is a unique key")
    seen[row.key] = true
    T.ok(Shop.kind(row.kind), row.key .. " has a registered kind")
    T.ok(type(row.price) == "number" and row.price >= 1 and row.price == math.floor(row.price), row.key .. " price")
    T.ok(type(row.how) == "string" and #row.how > 20, row.key .. " says how to get it without Candles")
    T.ok(not row.how:find("[\128-\255]"), row.key .. " how is ASCII")
    T.ok(sections[row.section], row.key .. " is in a known section")
    T.ok(Shop.valid(row), row.key .. " is valid")
  end
  -- The five evolution materials at 2 Candles each, and every supply as a bundle of three for 1.
  for _, item in ipairs(ns.MaterialOrder) do
    local row = seen["material_" .. item] and rowOf(ns.ShopRows, "material_" .. item)
    T.ok(row, item .. " is for sale")
    T.eq({ row.kind, row.item, row.count, row.price }, { "material", item, 1, 2 })
    T.eq(ns.Items[item].kind, "material")
  end
  for _, key in ipairs(ns.SupplyOrder) do
    local row = rowOf(ns.ShopRows, "supply_" .. key)
    T.ok(row, key .. " is for sale")
    T.eq({ row.kind, row.item, row.count, row.price }, { "supply", key, 3, 1 })
  end
  -- Latent tokens (#34): the one-slot ones at 2 Candles each; killers only drop.
  local latents = 0
  for _, key in ipairs(ns.LatentOrder) do
    local row = rowOf(ns.ShopRows, "token_" .. key)
    if ns.Latents[key].slots == 1 then
      latents = latents + 1
      T.eq({ row.kind, row.item, row.count, row.price, row.section }, { "latent", key, 1, 2, "upgrades" })
    else
      T.eq(row, nil, key .. " is not sold")
    end
  end
  -- The Idol of Awakening (#54): 2 Candles, first under Upgrades.
  local idol = rowOf(ns.ShopRows, "idol_of_awakening")
  T.eq({ idol.kind, idol.item, idol.count, idol.price, idol.section }, { "awakening", "idol_of_awakening", 1, 2, "upgrades" })
  T.ok(idol.how:find("first clears included", 1, true), idol.how)
  T.eq(#ns.ShopRows, #ns.MaterialOrder + #ns.SupplyOrder + latents + 1)
end)

T.test("the list shows what each row sells, what the player holds and whether it can be bought", function()
  local db = newDb(1)
  db.profile.items.fire_essence = 2
  db.profile.bag.frost_oil = 4
  local list = Shop.list(db)
  T.eq(#list, #ns.ShopRows)
  local fire = rowOf(list, "material_fire_essence")
  T.eq(fire.name, ns.Items.fire_essence.name); T.eq(fire.icon, ns.Items.fire_essence.icon)
  T.eq({ fire.kind, fire.section, fire.count, fire.price, fire.have }, { "material", "materials", 1, 2, 2 })
  T.eq(fire.affordable, false, "1 Candle does not buy a 2 Candle row")
  T.eq(fire.blocked, nil)
  T.eq(fire.how, rowOf(ns.ShopRows, "material_fire_essence").how)
  T.eq(fire.detail, "Evolves, upgrades Fire.")
  T.eq(rowOf(list, "material_shadow_essence").detail, "Evolves, upgrades Shadow.")
  local oil = rowOf(list, "supply_frost_oil")
  T.eq(oil.name, "Frost Oil"); T.eq(oil.icon, ns.Supplies.frost_oil.icon)
  T.eq({ oil.count, oil.price, oil.have, oil.affordable }, { 3, 1, 4, true })
  -- The discount is against the gold price: the row says what the bundle costs for gold.
  T.eq(oil.detail, "Supplies sells 3 for " .. Util.fmtThousands(ns.Supplies.frost_oil.cost * 3) .. " gold.")
  T.eq(rowOf(list, "supply_minor_healing_potion").have, 0)
  -- Listing creates nothing.
  local db2 = newDb(0)
  Shop.list(db2)
  T.eq(db2.profile.economy, nil)
  T.eq(Shop.list({}), {})
end)

------------------------------------------------------------------------ buying

T.test("a material costs 2 Candles and lands in the items, ready for an evolution", function()
  local db = newDb(5)
  local ok, events = Shop.buy(db, "material_frost_essence", NOW)
  T.eq(ok, true)
  T.eq(events[1].type, "currencySpend"); T.eq(events[1].amount, 2); T.eq(events[1].reason, ns.Items.frost_essence.name)
  T.eq(last(events), { type = "shopBuy", key = "material_frost_essence", kind = "material", item = "frost_essence",
    count = 1, price = 2, balance = 3, have = 1 })
  T.eq(db.profile.items.frost_essence, 1)
  T.eq(Economy.balance(db), 3)
  T.eq(Economy.summary(db, NOW).log[1].detail, ns.Items.frost_essence.name)
  -- It is the same item a dungeon drops: the evolution that needs it sees it.
  local uid
  for id, e in pairs(db.profile.collection) do
    if ns.Creatures[e.key].evolveItem == "frost_essence" then uid = id end
  end
  T.ok(uid, "the Kobold squad has a creature that evolves with a Frost material")
  local e = db.profile.collection[uid]
  e.level = ns.Progression.evolveLevel(e.key)
  db.profile.gold = 5000
  T.eq(ns.Progression.canEvolve(db.profile, e), true)
  T.eq((Game.evolve(db, uid)), true)
  T.eq(db.profile.items.frost_essence, 0)
end)

T.test("a supply bundle is three for 1 Candle, into the bag", function()
  local db = newDb(2)
  db.profile.bag.swiftness_potion = 1
  local gold = db.profile.gold
  local ok, events = Shop.buy(db, "supply_swiftness_potion", NOW)
  T.eq(ok, true)
  T.eq(events[1].reason, "Swiftness Potion x3")
  T.eq(last(events).count, 3); T.eq(last(events).have, 4); T.eq(last(events).balance, 1)
  T.eq(db.profile.bag.swiftness_potion, 4)
  T.eq(db.profile.gold, gold, "no gold is touched")
  -- The bag is the one the gold shop fills: the supply can be brought on a run.
  T.eq((Game.setLoadout(db, { "swiftness_potion", "swiftness_potion" })), true)
  T.eq((Shop.buy(db, "supply_swiftness_potion", NOW)), true)
  T.eq(db.profile.bag.swiftness_potion, 7)
  T.eq(Economy.balance(db), 0)
end)

T.test("refusals change nothing: no Candles, no room, unknown rows", function()
  local function refused(db, key, reason)
    local before = Util.deepCopy(db)
    T.eq({ Shop.buy(db, key, NOW) }, { false, reason })
    T.eq(db, before)
  end
  local db = newDb(1)
  refused(db, "material_fire_essence", "funds")
  refused(db, "no_such_row", "unknownRow")
  T.eq({ Shop.buy({}, "material_fire_essence", NOW) }, { false, "noProfile" })
  local poor = newDb(0)
  refused(poor, "supply_frost_oil", "funds")
  T.eq(poor.profile.economy, nil)
  -- A bundle that only partly fits is refused, not cut short, and costs nothing.
  local full = newDb(10)
  full.profile.bag.frost_oil = Profile.BAG_MAX - 2
  refused(full, "supply_frost_oil", "full")
  T.eq(rowOf(Shop.list(full), "supply_frost_oil").blocked, "full")
  full.profile.bag.frost_oil = Profile.BAG_MAX - 3
  T.eq((Shop.buy(full, "supply_frost_oil", NOW)), true)
  T.eq(full.profile.bag.frost_oil, Profile.BAG_MAX)
  -- The same for a material at its ceiling: the grant would clamp, so the purchase is refused first.
  full.profile.items.holy_essence = Shop.MATERIAL_MAX
  refused(full, "material_holy_essence", "full")
  full.profile.items.holy_essence = Shop.MATERIAL_MAX - 1
  T.eq((Shop.buy(full, "material_holy_essence", NOW)), true)
  T.eq(full.profile.items.holy_essence, Shop.MATERIAL_MAX)
  -- A row whose item this build does not know cannot be bought and is listed as blocked.
  Shop.addRow({ key = "material_future", kind = "material", item = "future_essence", count = 1, price = 1,
    section = "materials", how = "Also dropped by something not built yet." })
  refused(full, "material_future", "unknown")
  T.eq(rowOf(Shop.list(full), "material_future").blocked, "unknown")
  table.remove(ns.ShopRows)
end)

T.test("a purchase survives a save round trip and is never announced as an earning", function()
  local db = newDb(4)
  Economy.markSeen(db, 99)
  Shop.buy(db, "material_shadow_essence", NOW)
  Shop.buy(db, "supply_frost_oil", NOW)
  T.eq(#Economy.unseen(db), 0, "spending never toasts")
  local loaded = Game.init(Util.deepCopy(db))
  T.eq(loaded.profile.items.shadow_essence, 1)
  T.eq(loaded.profile.bag.frost_oil, 3)
  T.eq(Economy.balance(loaded), 1)
  T.eq(loaded.version, ns.Save.CURRENT)
end)

------------------------------------------------------------------------ the hook

T.test("a later system registers its own kind and row without touching the shop", function()
  -- Something like a latent token: its own state, its own room check.
  local granted = 0
  T.eq(Shop.register("token", {
    describe = function(row) return { name = "Latent Token", icon = "Interface\\Icons\\INV_Misc_Coin_01", detail = "For " .. row.what .. "." } end,
    have = function(db) return db.profile.tokens or 0 end,
    check = function(db) if (db.profile.tokens or 0) >= 2 then return false, "tokensFull" end return true end,
    grant = function(db, row) db.profile.tokens = (db.profile.tokens or 0) + row.count; granted = granted + 1 end,
  }), true)
  local row = Shop.addRow({ key = "latent_token", kind = "token", count = 1, price = 4, section = "upgrades", what = "testing",
    how = "Also earned by something the test invents." })
  T.ok(Shop.valid(row))
  local db = newDb(9)
  local listed = rowOf(Shop.list(db), "latent_token")
  T.eq({ listed.name, listed.detail, listed.price, listed.have, listed.affordable, listed.section },
    { "Latent Token", "For testing.", 4, 0, true, "upgrades" })
  local ok, events = Shop.buy(db, "latent_token", NOW)
  T.eq(ok, true)
  T.eq(last(events).kind, "token"); T.eq(last(events).have, 1); T.eq(last(events).balance, 5)
  T.eq(db.profile.tokens, 1); T.eq(granted, 1)
  T.eq((Shop.buy(db, "latent_token", NOW)), true)
  -- Its own refusal reason comes back as it is, and nothing is spent or granted.
  local before = Util.deepCopy(db)
  T.eq({ Shop.buy(db, "latent_token", NOW) }, { false, "tokensFull" })
  T.eq(db, before); T.eq(granted, 2)
  T.eq(rowOf(Shop.list(db), "latent_token").blocked, "tokensFull")
  -- addRow replaces a row with the same key (a retuned price), and a row that is not valid is not for sale.
  Shop.addRow({ key = "latent_token", kind = "token", count = 1, price = 1, section = "upgrades", what = "testing",
    how = "Also earned by something the test invents." })
  T.eq(rowOf(Shop.list(db), "latent_token").price, 1)
  local n = #ns.ShopRows
  Shop.addRow({ key = "no_how", kind = "token", count = 1, price = 1, section = "upgrades" })
  Shop.addRow({ key = "no_kind", kind = "nothing", count = 1, price = 1, section = "upgrades", how = "Also somewhere else entirely." })
  Shop.addRow({ key = "half_price", kind = "token", count = 1, price = 0.5, section = "upgrades", how = "Also somewhere else entirely." })
  T.eq(#ns.ShopRows, n + 3)
  T.eq(rowOf(Shop.list(db), "no_how"), nil); T.eq(rowOf(Shop.list(db), "no_kind"), nil); T.eq(rowOf(Shop.list(db), "half_price"), nil)
  T.eq({ Shop.buy(db, "no_how", NOW) }, { false, "unknownKind" })
  T.eq({ Shop.buy(db, "no_kind", NOW) }, { false, "unknownKind" })
  T.eq({ Shop.buy(db, "half_price", NOW) }, { false, "unknownKind" })
  T.eq(Shop.register(nil, {}), false); T.eq(Shop.register("x", nil), false)
end)
