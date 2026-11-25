local T, ns = ...
local G, P, C = ns.Game, ns.Profile, ns.Commendations
local TUESDAY = 5 * ns.Economy.DAY + 15 * 3600 + 3000 * ns.Economy.WEEK

local function pair(first, second)
  local db = G.init(nil)
  G.chooseStarter(db, "kobold")
  return db, P.addCreature(db.profile, first or "harvest_golem"),
    P.addCreature(db.profile, second or first or "harvest_golem")
end

local function refused(db, uids, reason)
  local p = db.profile
  local before = ns.Util.deepCopy(p)
  local ok, why = G.releaseCreatures(db, uids)
  T.eq(ok, false)
  T.eq(why, reason)
  T.eq(p, before)
end

T.test("release protects the last copy across evolution branches, including in a bulk selection", function()
  local db, a, b = pair("timber_wolf_ascended", "winter_wolf")
  refused(db, { a, b }, "releaseLast")
  T.ok(G.releaseCreatures(db, { b }))
  refused(db, { a }, "releaseLast")
  T.eq(db.profile.seen.winter_wolf, true)
end)

T.test("release protects active and inactive team members and assists in sparse slots", function()
  local db, a, b = pair()
  db.profile.teams[1][5] = a
  refused(db, { a }, "releaseTeam")
  db.profile.teams[1][5] = nil
  db.profile.teams[5][5] = a
  refused(db, { b, a }, "releaseTeam")
  db.profile.teams[5][5] = db.profile.teams[1][1]
  ns.TeamConfig.setAssist(db.profile, 5, 5, a)
  refused(db, { a }, "releaseTeam")
end)

T.test("release protects a shared helper outside any saved team", function()
  local db, a = pair()
  T.ok(G.setSharedHelper(db, a))
  refused(db, { a }, "releaseHelper")
  T.ok(G.setSharedHelper(db, nil))
  T.ok(G.releaseCreatures(db, { a }))
end)

T.test("release protects every form of the active contract creature", function()
  local db, a, b = pair("timber_wolf_ascended", "winter_wolf")
  db.profile.contract = { key = "timber_wolf", progress = 1, need = 3 }
  refused(db, { a }, "releaseContract")
  refused(db, { b }, "releaseContract")
  db.profile.contract = nil
  T.ok(G.releaseCreatures(db, { b }))
end)

T.test("release is refused during a real run", function()
  local db, a = pair()
  T.openStages(db.profile)
  T.ok(G.startRun(db, "elwynn", 74))
  local run = db.run
  refused(db, { a }, "inRun")
  T.eq(db.run, run)
end)

T.test("release validates the whole batch, pays its quoted rates, and cannot be replayed", function()
  local db, a = pair()
  local p = db.profile
  local b = P.addCreature(p, "hogger")
  P.addCreature(p, "hogger")
  p.collection[b].level = 11
  refused(db, { a, 4000 }, "unknown")
  refused(db, { a, a }, "releaseSelection")
  refused(db, { [1] = a, [3] = b }, "releaseSelection")
  refused(db, {}, "releaseSelection")
  local gold, candles, nextUid = p.gold, ns.Economy.balance(db), p.nextUid
  local _, offer = C.releaseOptions(db, { a, b })
  T.eq({ offer.count, offer.gold, offer.commendations }, { 2, 175, 15 })
  local ok, events = G.releaseCreatures(db, { a, b })
  T.ok(ok)
  T.eq(events[1], { type = "release", count = 2, gold = 175, commendations = 15, balance = 15 })
  T.eq(p.gold, gold + 175)
  T.eq(ns.Economy.balance(db), candles)
  T.eq(p.nextUid, nextUid)
  T.eq(p.collection[a], nil)
  T.eq(p.collection[b], nil)
  refused(db, { a, b }, "unknown")
end)

T.test("duplicate recruits retain a fresh copy and upgrade the oldest form", function()
  local db, oldest, spare = pair("timber_wolf_ascended", "timber_wolf")
  local p = db.profile
  local uid = p.nextUid
  local r = P.recruit(p, "timber_wolf", "r1")
  T.eq({ r.uid, r.duplicate, r.skill, r.awokenTo }, { oldest, true, 1, 1 })
  T.eq(p.collection[spare].skill, 0)
  T.eq(p.collection[uid], { uid = uid, key = "timber_wolf", level = 1, xp = 0, skill = 0, acquired = "r1", awoken = 0 })
  T.ok(G.releaseCreatures(db, { uid, spare }))
end)

T.test("Quartermaster checks funds and holdings and buys each stock kind with Commendations", function()
  local db = pair()
  local p = db.profile
  local candles = ns.Economy.balance(db)
  local function buy(key) return G.buyQuartermaster(db, key, TUESDAY) end
  T.eq(select(2, buy("fire_essence")), "noCommendations")
  p.commendations = 44 -- a material 4, an Idol 25 (#80; 6 before), a Harvest Golem 15
  p.items.fire_essence = ns.Shop.MATERIAL_MAX
  p.items[ns.Awoken.ITEM] = ns.Awoken.HOLD_MAX
  T.eq(select(2, buy("fire_essence")), "full")
  T.eq(select(2, buy(ns.Awoken.ITEM)), "full")
  T.eq(C.balance(db), 44)
  p.items.fire_essence, p.items[ns.Awoken.ITEM] = 0, 0
  T.ok(buy("fire_essence"))
  T.ok(buy(ns.Awoken.ITEM))
  for _ = 1, C.SOFT_LIMIT do P.addCreature(p, "harvest_golem") end
  local uid = p.nextUid
  T.ok(buy("harvest_golem"))
  T.eq({ p.items.fire_essence, ns.Awoken.held(p), p.collection[uid].key, C.balance(db) }, { 1, 1, "harvest_golem", 0 })
  T.eq(p.collection[uid].awoken, 0)
  T.eq(ns.Economy.balance(db), candles)
end)

T.test("Quartermaster rotates at Tuesday 15 UTC and refuses stale offers", function()
  local db = pair()
  db.profile.commendations = 90
  local function boss(now)
    local rows, week = C.shop(db, now)
    return rows[#rows].key, week
  end
  T.eq(boss(TUESDAY - 1), "gelihast")
  local key, week = boss(TUESDAY)
  T.eq(key, "hogger")
  T.eq(boss(TUESDAY + ns.Economy.WEEK), "edwin_vancleef")
  T.eq(boss(nil), "tome_grand") -- #87: the last permanent row is the veteran stock's top tier
  T.eq(select(2, G.buyQuartermaster(db, key, TUESDAY + ns.Economy.WEEK, week)), "quartermasterRotated")
  T.eq(select(2, G.buyQuartermaster(db, key, TUESDAY + 3 * ns.Economy.WEEK, week)), "quartermasterRotated")
  T.eq(C.balance(db), 90)
  local ok, events = G.buyQuartermaster(db, key, TUESDAY, week)
  T.ok(ok)
  T.eq(db.profile.collection[events[1].uid].key, key)
  T.eq(C.balance(db), 0)
end)

T.test("the Quartermaster sells base recruits and reserves its rotation for three-star bosses", function()
  local bosses = {}
  for _, row in ipairs(ns.Draws.pool().list) do
    if row.rarity == 3 then bosses[row.key] = true end
  end
  for _, row in ipairs(ns.Quartermaster.permanent) do
    if row.kind == "creature" then T.eq(ns.Creatures[row.item].evolvedFrom, nil) end
  end
  for _, row in ipairs(ns.Quartermaster.rotation) do
    T.ok(bosses[row.item], row.item .. " is a recruitable three-star boss")
    T.eq(ns.Creatures[row.item].evolvedFrom, nil)
  end
end)

T.test("older saves load with zero Commendations and saved balances are repaired", function()
  local db = pair()
  T.eq(G.init(db).profile.commendations, nil)
  db.profile.commendations = "23.8"
  T.eq(C.balance(G.init(db)), 23)
  db.profile.commendations = math.huge
  T.eq(G.init(db).profile.commendations, nil)
end)
