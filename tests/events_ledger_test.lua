local T, ns = ...
-- #73: the Innkeeper's Ledger (a daily login bonus, Core/Ledger.lua) and the seasonal holiday events (Hallow's End, the
-- Feast of Winter Veil and the Lunar Festival, Core/Events.lua and Content/Events.lua). The windows and the day, opening,
-- the stage chain, the yearly Candles, the limited recruits, the gift, and the ledger across days, a missed day and a page.
local Game, Board, Events, Ledger, Economy, Stages = ns.Game, ns.Board, ns.Events, ns.Ledger, ns.Economy, ns.Stages

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path
local H, DAY = 3600, 86400

-- A clock at 18:00 UTC on a civil date (the fallback daily reset is 15:00 UTC, so that is that date's period).
local function at(y, m, d, hour)
  return { now = Events._dayOf(y, m, d) * DAY + (hour or 18) * H }
end

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc")
  T.awakenAll(db.profile)
  db.profile.tutorial.drag = true
  for _, e in pairs(db.profile.collection) do e.level = 25 end
  return db
end

local function clearWestfall(db)
  local p = db.profile
  p.dungeons.westfall = { unlocked = true, clears = 1 }
end

-- The next move kills the floor (one enemy at 1 HP, the rest dead, a 3-combo board). keep: the enemy left keeps its drop.
local function winFloor(db, clock, keep)
  local alive = {}
  for _, e in ipairs(db.run.enemies) do if not e.dead then alive[#alive + 1] = e end end
  -- The boss (when there is one) is the enemy left standing, so its drop rolls as it falls.
  table.sort(alive, function(a, b) return (a.boss and 1 or 0) > (b.boss and 1 or 0) end)
  for i, e in ipairs(alive) do
    if i == 1 then
      e.hp, e.def, e.status = 1, 0, {}
      if not keep then e.recruit = nil end
    else e.dead, e.hp = true, 0 end
  end
  db.run.board = Board.fromRows(TUTORIAL_BOARD)
  return Game.submitMove(db, TUTORIAL_PATH, clock)
end

local function winRun(db, key, stage, clock, seed, finishClock, keep)
  local run, why = Game.startRun(db, key, seed or 5, { now = clock, stage = stage })
  assert(run, why)
  while db.run do winFloor(db, finishClock or clock, keep) end
  return db.lastResult
end

local function candles(result, source)
  local n = 0
  for _, g in ipairs(result.currency and result.currency.grants or {}) do
    if g.source == source then n = n + g.amount end
  end
  return n
end

local function ymd(day) return { Events.civil(day) } end

------------------------------------------------------------------------ the calendar

T.test("windows: Hallow's End Oct 18 to Nov 1, Winter Veil Dec 16 to Jan 2 (into the next year), the Lunar Festival by the lunar new year", function()
  local he, wv, lf = ns.EventDefs.hallows_end, ns.EventDefs.winter_veil, ns.EventDefs.lunar_festival
  local a, b = Events.window(he, 2026)
  T.eq({ ymd(a), ymd(b) }, { { 2026, 10, 18 }, { 2026, 11, 1 } })
  a, b = Events.window(wv, 2026)
  T.eq({ ymd(a), ymd(b) }, { { 2026, 12, 16 }, { 2027, 1, 2 } })
  -- WoW's Lunar Festival opens the day before the lunar new year and runs two weeks: 2026 Feb 16 to Mar 2 (new year
  -- Feb 17), 2025 Jan 28 to Feb 11 (Jan 29).
  a, b = Events.window(lf, 2026)
  T.eq({ ymd(a), ymd(b) }, { { 2026, 2, 16 }, { 2026, 3, 2 } })
  a, b = Events.window(lf, 2025)
  T.eq({ ymd(a), ymd(b) }, { { 2025, 1, 28 }, { 2025, 2, 11 } })
  T.eq(Events.window(lf, 2051), nil, "a year outside the table has no Lunar Festival")
  -- The day numbers round-trip through Daily's civil date.
  for _, d in ipairs({ { 1970, 1, 1 }, { 2000, 2, 29 }, { 2026, 12, 31 }, { 2040, 2, 12 } }) do
    T.eq(ymd(Events._dayOf(d[1], d[2], d[3])), d)
  end
end)

T.test("each event is live only inside its window, both ends included, and changes at the daily reset", function()
  local function liveKey(clock)
    local o = Events.current(clock)
    return o and o.key or nil
  end
  T.eq(liveKey(at(2026, 10, 17)), nil, "the day before Hallow's End")
  T.eq(liveKey(at(2026, 10, 18)), "hallows_end")
  T.eq(liveKey(at(2026, 11, 1)), "hallows_end", "its last day")
  T.eq(liveKey(at(2026, 11, 2)), nil, "the day after")
  -- Before the reset on Oct 18 the period is still Oct 17's.
  T.eq(liveKey(at(2026, 10, 18, 14)), nil, "before the reset that opens it")
  T.eq(liveKey(at(2026, 11, 2, 14)), "hallows_end", "until the reset after its last day")
  T.eq(liveKey(at(2026, 11, 20)), nil, "a day between the festivals (#94: Pilgrim's Bounty opens Nov 22)")
  T.eq(liveKey(at(2026, 12, 16)), "winter_veil")
  local o = Events.current(at(2027, 1, 1))
  T.eq({ o.key, o.year, o.daysLeft }, { "winter_veil", 2026, 1 }, "New Year's Day is the 2026 Winter Veil, a day left")
  T.eq(liveKey(at(2027, 1, 3)), nil)
  T.eq(liveKey(at(2027, 2, 5)), "lunar_festival", "2027: the lunar new year is Feb 6")
  T.eq(liveKey(at(2027, 2, 19)), "lunar_festival")
  T.eq(liveKey(at(2027, 2, 20)), "love_is_in_the_air", "#94: Love is in the Air (Feb 8 to 22 2027) outlasts the Lunar Festival")
  T.eq(liveKey(at(2027, 2, 23)), nil)
  T.eq(Events.current(nil), nil, "no clock, no event")
  -- The time left counts to the reset after the last day.
  o = Events.current(at(2026, 10, 31, 18))
  T.eq(o.left, DAY + 21 * H)
  -- The next one.
  local u = Events.upcoming(at(2026, 11, 24))
  T.eq({ u.key, u.daysUntil }, { "winter_veil", 22 })
end)

------------------------------------------------------------------------ opening and runs

T.test("an event dungeon starts only inside its window and after Westfall; its stages open in order", function()
  local db = newDb()
  local key = "event_hallows_end"
  local inside, outside = at(2026, 10, 25), at(2026, 11, 24)
  T.eq({ Game.startRun(db, key, 5, { now = nil }) }, { nil, "noClock" })
  T.eq({ Game.startRun(db, key, 5, { now = inside }) }, { nil, "eventLocked" })
  clearWestfall(db)
  T.eq({ Game.startRun(db, key, 5, { now = outside }) }, { nil, "eventOver" })
  T.eq({ Game.startRun(db, key, 5, { now = inside, stage = "brill_graveyard" }) }, { nil, "stageLocked" })
  T.eq({ Game.startRun(db, key, 5, { now = inside }) }, { nil, "stageLocked" }, "the last stage waits for the others")
  local run = Game.startRun(db, key, 5, { now = inside, stage = "agamand_mills" })
  T.ok(run, "the first stage starts")
  T.eq(run.event, { key = "hallows_end", year = 2026 })
  T.ok(not ns.Profile.isUnlocked(newDb().profile, key), "closed for a profile without Westfall")
  -- Not a chain step, not a zone, not on the dungeon list.
  for _, k in ipairs(ns.DungeonOrder) do T.ok(k ~= key) end
  for _, k in ipairs(ns.Zones.order()) do T.ok(k ~= key) end
end)

T.test("yearly Candles: each stage's first win of an event year pays 1 (the last stage 2); next year pays again", function()
  local db = newDb()
  clearWestfall(db)
  local key, y26, y27 = "event_winter_veil", at(2026, 12, 20), at(2027, 12, 20)
  local r1 = winRun(db, key, "snowy_road", y26)
  T.eq({ r1.result, candles(r1, "event"), candles(r1, "firstClear") }, { "victory", 1, 0 },
    "an event stage pays the yearly event Candle, never the one-time first clear")
  T.eq(r1.unlockedStage, "alterac_foothills")
  local r2 = winRun(db, key, "snowy_road", y26)
  T.eq(candles(r2, "event"), 0, "a replay the same year pays none")
  T.eq(candles(winRun(db, key, "alterac_foothills", y26), "event"), 1)
  local last = winRun(db, key, nil, y26)
  T.eq(candles(last, "event"), Events.FINAL_CANDLES, "the last stage pays 2")
  T.eq(Events.candles("winter_veil"), 4)
  T.eq(Events.candles("hallows_end") + Events.candles("winter_veil") + Events.candles("lunar_festival"), 12, "three events, 4 a year each (#94 adds six more: tests/events2_test.lua)")
  -- The next Winter Veil: every stage pays again, and the stages stay open.
  local again = winRun(db, key, "snowy_road", y27)
  T.eq(candles(again, "event"), 1, "next year's first win pays again")
  T.eq(db.profile.events.winter_veil.year, 2027)
  T.ok(Stages.isOpen(db.profile, key, key), "stage progress is kept from year to year")
  -- The Candles sit in their own weekly family, whose guard cap holds one event's four with room to spare.
  T.ok(Economy.CAPS.event > Events.candles("winter_veil"))
  T.eq(Economy.SOURCES.event.family, "event")
end)

T.test("a run begun inside the window pays for that year after it closes, and across New Year", function()
  local db = newDb()
  clearWestfall(db)
  local r = winRun(db, "event_winter_veil", "snowy_road", at(2027, 1, 2, 23), 5, at(2027, 1, 3, 18))
  T.eq(r.result, "victory", "a run started on the last day ends after the window")
  T.eq(candles(r, "event"), 1)
  T.eq(db.profile.events.winter_veil.year, 2026, "it pays the 2026 Winter Veil")
  T.eq(candles(winRun(db, "event_winter_veil", "snowy_road", at(2027, 12, 16)), "event"), 1)
  -- A late run of an older year finishes after a newer year's win: it pays nothing.
  T.eq(Events.recordWin(db.profile, { event = { key = "winter_veil", year = 2026 }, dungeon = "event_winter_veil" }), 0)
end)

T.test("the one-time Candle total does not count the events (they repeat yearly)", function()
  T.eq(Stages.leadUpCount(), 51, "the chain's lead-up stages only") -- #76: Wailing Caverns adds 3, #77: Razorfen Kraul 3,
  -- #85: the Scarlet Monastery 7 (two each in the Graveyard, the Library and the Cathedral, one in the Armory), #86: 6,
  -- #91: 6 (Zul'Farrak's and Maraudon's three each), #92: 7 (the Temple 3, Blackrock Depths 4)
  T.eq(ns.Zones.oneTimeCandles(), 56) -- #77: Durotar and the Barrens add 10; #88: the six zones for 25 to 40 add 25
  for _, dk in ipairs(Events.dungeons()) do
    T.ok(not ns.Zones.isZone(dk))
    T.eq(ns.Dungeons[dk].medals, nil)
    T.eq(ns.Dungeons[dk].heroic, nil)
    T.eq(ns.Dungeons[dk].unlock, nil)
    T.eq(ns.Dungeons[dk].rewards.trophy, nil)
  end
end)

------------------------------------------------------------------------ the limited recruits

T.test("each event's boss brings its limited recruit on the first win; it is not in the draw pool or the contracts", function()
  local want = { hallows_end = { "wickerman_guardian", "shrieking_banshee" },
    winter_veil = { "abominable_greench", "metzen_the_reindeer" }, lunar_festival = { "omen", "elder_stormbrow" } }
  local pool = {}
  for _, e in ipairs(ns.Draws.pool().list) do pool[e.key] = true end
  local db = newDb()
  for key, w in pairs(want) do
    local spec = ns.EventDefs[key]
    T.eq(spec.recruit, w[2])
    local last = ns.Stages.main(spec.dungeon).floors
    T.eq(last[#last].boss, w[1], key .. "'s boss")
    T.eq(ns.Enemies[w[1]].recruit, w[2])
    local c = ns.Creatures[w[2]]
    T.eq(c.limited, key)
    T.eq(c.rarity, 3)
    T.ok(not pool[w[2]], w[2] .. " is not in the draw pool")
    T.ok(not ns.Progression.contractable(w[2]), w[2] .. " is not a contract target")
    T.ok(not ns.Book.listed(db.profile, w[2]), "the Book lists it once seen")
  end
  -- The Greench's first win frees Metzen.
  clearWestfall(db)
  local p = db.profile
  local prog = { unlocked = true, clears = 0 }
  p.dungeons.event_winter_veil = prog
  Stages.markCleared(prog, "event_winter_veil")
  local r = winRun(db, "event_winter_veil", nil, at(2026, 12, 20), 5, nil, true)
  local got = false
  for _, rec in ipairs(r.recruits) do if rec.key == "metzen_the_reindeer" then got = true end end
  T.ok(got, "Metzen joins on the Greench's first defeat")
  T.ok(ns.Book.listed(p, "metzen_the_reindeer"), "and the Book lists him")
end)

T.test("every win brings the event's gift: a Treat Bag, a present, or elder coins by the floor", function()
  local db = newDb()
  clearWestfall(db)
  local before = db.profile.gold
  local r = winRun(db, "event_lunar_festival", "nighthaven", at(2027, 2, 10))
  T.eq(r.eventGift, { name = "Elder coins", gold = 40 * 3 })
  T.ok(db.profile.gold - before >= 120, "the coins are paid in gold")
  local kinds = {}
  for seed = 1, 40 do
    local g = Events.rollGift({ dungeon = "event_winter_veil", seed = seed })
    kinds[g.gold and "gold" or g.item] = true
    T.eq(g.name, "Gaily Wrapped Present")
  end
  T.ok(kinds.gold and kinds.idol_of_awakening, "presents hold gold or an Idol")
  local essence = false
  for _, k in ipairs(ns.MaterialOrder) do if kinds[k] then essence = true end end
  T.ok(essence, "or an essence")
  -- Deterministic per run seed.
  T.eq(Events.rollGift({ dungeon = "event_hallows_end", seed = 9 }), Events.rollGift({ dungeon = "event_hallows_end", seed = 9 }))
  T.eq(Events.rollGift({ dungeon = "elwynn", seed = 9 }), nil, "not an event run")
end)

T.test("profile.events and profile.ledger repair: garbage dropped, nil kept nil", function()
  local p = ns.Profile.repair({ events = { hallows_end = { year = "x" }, winter_veil = { year = 2026, won = { a = true, b = 3 } },
    [5] = {} }, ledger = { stamps = -3, day = "soon" } })
  T.eq(p.events, { winter_veil = { year = 2026, won = { a = true } } })
  T.eq(p.ledger, { stamps = 0 })
  local q = ns.Profile.repair({})
  T.eq(q.events, nil)
  T.eq(q.ledger, nil)
end)

------------------------------------------------------------------------ the Innkeeper's Ledger

T.test("the ledger: day 1 the first time each day, nothing more that day, day 2 the next", function()
  local db = newDb()
  local p = db.profile
  local gold = p.gold
  local d1 = at(2026, 11, 24)
  local ev = Game.stampLedger(db, d1)
  T.eq({ ev.day, ev.page, ev.line.kind, ev.paid.gold }, { 1, 1, "gold", 250 })
  T.eq(p.gold, gold + 250)
  T.eq({ Game.stampLedger(db, d1) }, { nil, "stamped" })
  T.eq({ Game.stampLedger(db, { now = d1.now + 20 * H }) }, { nil, "stamped" }, "before the next reset it is still today")
  local ev2 = Game.stampLedger(db, at(2026, 11, 25))
  T.eq({ ev2.day, ev2.line.item }, { 2, "minor_healing_potion" })
  T.eq(p.bag.minor_healing_potion, 2)
  local v = Ledger.view(p, at(2026, 11, 25))
  T.eq({ v.done, v.next, v.today, v.lines[2].stamped, v.lines[3].stamped }, { 2, 3, true, true, false })
end)

T.test("a missed day pauses the ledger; day 7 pays a Candle; the page turns and the essence moves on", function()
  local db = newDb()
  local p = db.profile
  Game.stampLedger(db, at(2026, 11, 2))
  Game.stampLedger(db, at(2026, 11, 3))
  -- Four days away: the ledger waits on day 3.
  local ev = Game.stampLedger(db, at(2026, 11, 8))
  T.eq({ ev.day, ev.line.kind, ev.line.item }, { 3, "essence", ns.MaterialOrder[1] })
  T.eq(p.items[ns.MaterialOrder[1]], 1)
  T.eq(Game.stampLedger(db, at(2026, 11, 9)).paid.gold, 500)
  local idol = Game.stampLedger(db, at(2026, 11, 10))
  T.eq(idol.paid.items, { "idol_of_awakening" })
  Game.stampLedger(db, at(2026, 11, 11))
  local balance = Economy.balance(db)
  local _, events = Game.stampLedger(db, at(2026, 11, 13))
  T.eq(events[1].day, 7)
  T.eq(events[1].paid.candles, 1)
  T.eq(Economy.balance(db), balance + 1)
  local cur = nil
  for _, e in ipairs(events) do if e.type == "currency" then cur = e end end
  T.eq({ cur.source, cur.family }, { "ledger", "ledger" })
  -- The finished page still shows today; the next stamp starts page 2, whose essence is the next colour.
  local v = Ledger.view(p, at(2026, 11, 13))
  T.eq({ v.page, v.done }, { 1, 7 })
  local nxt = Game.stampLedger(db, at(2026, 11, 14))
  T.eq({ nxt.day, nxt.page }, { 1, 2 })
  T.eq(Ledger.line(3, 2).item, ns.MaterialOrder[2])
  T.eq(Ledger.view(p, at(2026, 11, 15)).lines[3].item, ns.MaterialOrder[2])
  T.ok(Economy.CAPS.ledger >= 1, "the family's cap is a guard: a page takes seven days")
end)

T.test("the ledger without a clock or a starter, with a clock a little back, and with a saved day far ahead", function()
  local db = Game.init(nil)
  T.eq({ Game.stampLedger(db, at(2026, 11, 24)) }, { nil, "noStarter" })
  db = newDb()
  T.eq({ Game.stampLedger(db, nil) }, { nil, "noClock" })
  T.eq(db.profile.ledger, nil, "a refusal writes nothing")
  Game.stampLedger(db, at(2026, 11, 24))
  T.eq({ Game.stampLedger(db, at(2026, 11, 23)) }, { nil, "stamped" }, "a clock one day back: still stamped")
  -- A save stamped far in the future (a clock that was wrong once) never locks the ledger.
  db.profile.ledger.day = Events._dayOf(2030, 1, 1)
  db.profile.ledger.at = Events._dayOf(2030, 1, 1) * DAY + 18 * H
  local ev = Game.stampLedger(db, at(2026, 11, 25))
  T.ok(ev, "the clock is believed")
  T.eq(db.profile.ledger.day, Events._dayOf(2026, 11, 25))
  -- An Idol line with no room pays gold instead.
  local db2 = newDb()
  db2.profile.ledger = { stamps = 4 }
  db2.profile.items.idol_of_awakening = 99999
  local full = Game.stampLedger(db2, at(2026, 11, 26))
  T.eq({ full.day, full.paid.gold, #full.paid.items }, { 5, Ledger.IDOL_FALLBACK_GOLD, 0 })
end)

T.test("the ledger's day key: a reset hint that comes and goes never stamps twice inside 24 hours", function()
  local db = newDb()
  local D = Events._dayOf(2026, 11, 24)
  local reset = 4 * H -- this realm's real daily reset: 04:00 UTC
  local function hinted(t) return { now = t, dayEnds = (math.floor((t - reset) / DAY) + 1) * DAY + reset } end
  local function refused(clock, msg) T.eq({ Game.stampLedger(db, clock) }, { nil, "stamped" }, msg) end
  -- 10:00 with no hint: the fallback grid (15:00 UTC) puts this in yesterday's period.
  local t0 = D * DAY + 10 * H
  T.ok(Game.stampLedger(db, { now = t0 }), "the first open of the day stamps")
  local s = db.profile.ledger
  T.eq({ s.stamps, s.at, s.offset }, { 1, t0, 15 * H })
  -- 12:00, the hint arrives: its period (from 04:00 today) has a new day number, but it is the same day.
  refused(hinted(t0 + 2 * H), "hint present two hours later")
  T.eq(Ledger.view(db.profile, hinted(t0 + 2 * H)).today, true)
  -- 16:00 with the hint, then without it again (the saved 15:00 grid has turned): both inside 24 hours.
  refused(hinted(t0 + 6 * H), "hint present, past the fallback reset")
  refused({ now = t0 + 6 * H }, "hint missing, present, missing again")
  -- The next morning after the real reset, 19 hours on: still inside 24 hours; one second short of 24 on each basis.
  refused(hinted(t0 + 19 * H), "the next real day, 19 hours later")
  refused(hinted(t0 + DAY - 1), "one second short of 24 hours, with the hint")
  refused({ now = t0 + DAY - 1 }, "one second short of 24 hours, without it")
  T.eq(s.stamps, 1)
  -- 24 hours on, in a new period on the hint's basis: day 2, and the stamp saves the hint's reset.
  local t1 = t0 + DAY
  local ev = Game.stampLedger(db, hinted(t1))
  T.eq({ ev.day, s.stamps, s.at, s.offset }, { 2, 2, t1, reset })
  -- The hint gone again: the saved reset is the grid, so 24 hours later is a new day and day 3 is due.
  refused({ now = t1 + 6 * H }, "same day, hint gone")
  refused({ now = t1 + DAY - 1 }, "one second short, on the saved grid")
  T.eq(Game.stampLedger(db, { now = t1 + DAY }).day, 3)
  -- A save from before the fix (no `at` or `offset`) keeps the day-number rule, then picks up both on its next stamp.
  local old = newDb()
  old.profile.ledger = ns.Ledger.repair({ stamps = 3, day = D })
  T.eq({ Game.stampLedger(old, at(2026, 11, 24)) }, { nil, "stamped" })
  T.ok(Game.stampLedger(old, at(2026, 11, 25)))
  T.ok(old.profile.ledger.at and old.profile.ledger.offset == 15 * H)
  T.eq(ns.Ledger.repair({ stamps = 1, day = D, at = "x", offset = 3 }), { stamps = 1, day = D })
end)

T.test("a win whose Candle is refused (no clock at the finish) leaves the stage unwon this year, so the next win pays", function()
  local db = newDb()
  clearWestfall(db)
  local p = db.profile
  local run = assert(Game.startRun(db, "event_hallows_end", 5, { now = at(2026, 10, 25), stage = "agamand_mills" }))
  T.eq(run.event, { key = "hallows_end", year = 2026 })
  -- A /reload mid-run: the save keeps the run's event and year.
  db = ns.Save.migrate(db)
  T.eq(db.run.event, { key = "hallows_end", year = 2026 })
  while db.run do winFloor(db, nil) end
  local r = db.lastResult
  T.eq({ r.result, candles(r, "event") }, { "victory", 0 })
  T.ok(not Events.wonThisYear(p, "hallows_end", 2026, "agamand_mills"), "not marked won: its Candle was not paid")
  local again = winRun(db, "event_hallows_end", "agamand_mills", at(2026, 10, 26))
  T.eq(candles(again, "event"), 1, "the next win with a clock pays it")
  T.ok(Events.wonThisYear(p, "hallows_end", 2026, "agamand_mills"))
  T.eq(candles(winRun(db, "event_hallows_end", "agamand_mills", at(2026, 10, 27)), "event"), 0, "and only once")
end)
