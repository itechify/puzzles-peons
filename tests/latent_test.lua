local T, ns = ...
-- Latent awakenings (#34): slots by rarity, tokens, add and remove, the run snapshot, drops, the shop kind, repair.
local Latent, Game, Run, Awaken, Shop, Util = ns.Latent, ns.Game, ns.Run, ns.Awaken, ns.Shop, ns.Util

local function newDb(seed)
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  return db
end

local function firstUid(db)
  return ns.Profile.uids(db.profile)[1]
end

T.test("content: every latent is a known kind with a token item; one-slot tokens are sold, killers are not", function()
  local known = { stat = true, resist = true, killer = true }
  local listed = {}
  for _, k in ipairs(ns.LatentOrder) do
    local l = ns.Latents[k]
    T.ok(l, k .. " is defined"); listed[k] = true
    T.ok(known[l.kind], k .. " kind"); T.eq(l.key, k)
    T.ok(k:find("^latent_") and not ns.Awakenings[k], k .. " never clashes with an awakening")
    T.eq(ns.Items[k].kind, "latent")
    local name, text = ns.Describe.awakening(k)
    T.eq(name, l.name)
    T.ok(text ~= "" and not text:find("[\128-\255]"), k .. " text")
    T.ok(l.slots == 1 or l.slots == 2)
  end
  for k in pairs(ns.Latents) do T.ok(listed[k], k .. " is in LatentOrder") end
end)

T.test("slots: 2 to 6 by rarity (2, 3, 4, 6)", function()
  local seen = {}
  for key, c in pairs(ns.Creatures) do
    local n = Latent.slots({ key = key })
    T.eq(n, ({ 2, 3, 4, 6 })[c.rarity], key)
    seen[n] = true
  end
  T.ok(seen[2] and seen[6], "the range really runs from 2 to 6")
  T.eq(Latent.slots({ key = "no_such_creature" }), 2)
end)

T.test("add and remove: a token goes in and comes back; refusals change nothing", function()
  local db = newDb(1)
  local uid = firstUid(db)
  local e = db.profile.collection[uid]
  local cap = Latent.slots(e)
  T.eq({ Latent.add(db, uid, "latent_hp") }, { false, "noToken" })
  db.profile.items.latent_hp = 2
  db.profile.items.latent_killer_beast = 5
  local ok, events = Latent.add(db, uid, "latent_hp")
  T.eq(ok, true)
  T.eq(events[1], { type = "latent", op = "add", uid = uid, key = "latent_hp", used = 1, slots = cap, tokens = 1 })
  T.eq(e.latents, { "latent_hp" })
  -- Fill to the cap with killers (2 slots each), then the next one has no room.
  while Latent.used(e) + 2 <= cap do T.eq((Latent.add(db, uid, "latent_killer_beast")), true) end
  local before = Util.deepCopy(db)
  local want = Latent.used(e) + 1 <= cap and "noToken" or "noRoom"
  if want == "noToken" then db.profile.items.latent_hp = nil; before = Util.deepCopy(db) end
  T.eq({ Latent.add(db, uid, "latent_killer_beast") }, { false, "noRoom" })
  T.eq(db, before)
  T.eq({ Latent.add(db, uid, "nope") }, { false, "unknownLatent" })
  -- Remove the first: its token comes back.
  local hp = Latent.tokens(db.profile, "latent_hp")
  ok, events = Latent.remove(db, uid, 1)
  T.eq(ok, true); T.eq(events[1].key, "latent_hp"); T.eq(Latent.tokens(db.profile, "latent_hp"), hp + 1)
  T.eq({ Latent.remove(db, uid, 99) }, { false, "noLatent" })
  -- Not during a run.
  Game.startRun(db, "elwynn", 3)
  T.eq({ Latent.add(db, uid, "latent_hp") }, { false, "inRun" })
  T.eq({ Latent.remove(db, uid, 1) }, { false, "inRun" })
end)

T.test("the run snapshot carries latents; stat latents raise stats, resists and killers count, Awoken Bind spares them", function()
  local db = newDb(2)
  local uid = firstUid(db)
  local e = db.profile.collection[uid]
  local plain = Run.member(e)
  e.latents = { "latent_atk", "latent_hp" }
  local m = Run.member(e)
  T.eq(m.latents, { "latent_atk", "latent_hp" })
  T.ok(m.atk >= plain.atk and m.hp > plain.hp, "stats rise")
  local hm, am = Awaken.statMults({ awakenings = plain.awakenings, latents = m.latents })
  local h0, a0 = Awaken.statMults({ awakenings = plain.awakenings })
  T.near(hm / h0, 1.03, 1e-9); T.near(am / a0, 1.02, 1e-9)
  local run = { team = { m }, status = { awokenBind = { turns = 2 } } }
  T.eq(Awaken.totals(run), { latent_atk = 1, latent_hp = 1 }, "latents stay on under an Awoken Bind")
  -- A creature without latents is exactly what it was.
  e.latents = nil
  T.eq(Run.member(e), plain)
end)

T.test("drops: own stream, only on a return trip, 10% per cleared floor, kept on a win", function()
  local run = { seed = 77, materialEligible = true }
  local got, n = {}, 0
  for i = 1, 400 do
    local k = Game.rollLatent(run)
    if k then n = n + 1; got[k] = true; T.ok(ns.Latents[k], k) end
  end
  T.ok(n > 15 and n < 70, "about 10% (" .. n .. " of 400)")
  local again = { seed = 77, materialEligible = true }
  T.eq(Game.rollLatent(again), Game.rollLatent({ seed = 77, materialEligible = true }) and Game.rollLatent({ seed = 77, materialEligible = true }) or nil)
  T.eq(Game.rollLatent({ seed = 77 }), nil, "a first clear rolls nothing")
  -- The latent stream never touches the run's generator or the material stream.
  local a = { seed = 5, materialEligible = true, rng = 123 }
  local m0 = Game.rollMaterial(Util.deepCopy(a))
  Game.rollLatent(a)
  T.eq(a.rng, 123)
  T.eq(Game.rollMaterial(a), m0)
end)

T.test("a won run grants the dropped token", function()
  local db = newDb(3)
  db.profile.dungeons.elwynn.clears = 1
  Game.startRun(db, "elwynn", 11)
  db.run.earned.items = { "latent_rcv" }
  local events = {}
  Game._finishRun(db, "victory", events, {})
  T.eq(db.profile.items.latent_rcv, 1)
end)

T.test("the shop's latent kind: lists, sells and refuses a full stack", function()
  local db = newDb(4)
  ns.Economy.grant(db, "gift", "test", 5, 1000)
  local row
  for _, r in ipairs(Shop.list(db)) do if r.key == "token_latent_hp" then row = r end end
  T.ok(row and row.kind == "latent" and row.name == "Latent HP" and row.section == "upgrades" and row.have == 0)
  local ok = Shop.buy(db, "token_latent_hp", 2)
  T.eq(ok, true); T.eq(db.profile.items.latent_hp, 1)
  db.profile.items.latent_hp = Latent.TOKEN_MAX
  T.eq({ Shop.buy(db, "token_latent_hp", 3) }, { false, "full" })
end)

T.test("repair: strings only, nil when empty, never past the slots; an old save has none", function()
  local e = { key = "murloc_tidehunter", latents = { "latent_hp", 3, "latent_killer_beast", "latent_killer_beast",
    "latent_killer_beast", "x_newer" } }
  ns.Progression.repairUpgrades(e)
  local cap = Latent.slots(e)
  T.ok(Latent.used(e) <= cap)
  T.eq(e.latents[1], "latent_hp")
  local empty = { key = "murloc_tidehunter", latents = { 1, 2 } }
  ns.Progression.repairUpgrades(empty)
  T.eq(empty.latents, nil)
  local old = { key = "murloc_tidehunter" }
  ns.Progression.repairUpgrades(old)
  T.eq(old.latents, nil)
end)

T.test("shown stats are the run snapshot's stats: level, plus and limit break, then awakenings and latents (#53)", function()
  local db = newDb()
  local uid = firstUid(db)
  local e = db.profile.collection[uid]
  e.level = 12
  e.plus = { hp = 10, atk = 0, rcv = 0 }
  db.profile.items.latent_hp = 1
  T.ok(Latent.add(db, uid, "latent_hp"))
  local shown = Run.shownStats(e)
  local m = Run.member(e)
  T.eq({ shown.hp, shown.atk, shown.rcv }, { m.hp, m.atk, m.rcv })
  local base = ns.Progression.entryStats(e)
  T.eq({ shown.base.hp, shown.base.atk, shown.base.rcv }, { base.hp, base.atk, base.rcv })
  T.ok(shown.hp > shown.base.hp, "the latent HP shows")
  T.eq(shown.latents, { "latent_hp" })
  -- A level preview keeps the same layers.
  local next_ = Run.shownStats(e, 13)
  local e13 = Util.deepCopy(e); e13.level = 13
  T.eq(next_.hp, Run.member(e13).hp)
  -- An unknown creature gets zeros, never an error.
  T.eq(Run.shownStats({ key = "no_such_creature", level = 1 }).hp, 0)
end)

T.test("a token at the cap is lost and not listed on Results (#53)", function()
  local db = newDb(7)
  db.profile.dungeons.elwynn.clears = 1
  db.profile.items.latent_hp = Latent.TOKEN_MAX
  Game.startRun(db, "elwynn", 12)
  db.run.earned.items = { "latent_hp", "latent_atk" }
  local events = {}
  local r = Game._finishRun(db, "victory", events, {})
  T.eq(db.profile.items.latent_hp, Latent.TOKEN_MAX)
  T.eq(db.profile.items.latent_atk, 1)
  local listed = {}
  for _, it in ipairs(r.items) do listed[it] = (listed[it] or 0) + 1 end
  T.eq(listed.latent_hp, nil)
  T.eq(listed.latent_atk, 1)
end)
