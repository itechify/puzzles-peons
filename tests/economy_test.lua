local T, ns = ...
-- Candles (Core/Economy.lua): grants and their idempotency keys, key expiry and pruning, the world meter,
-- weekly caps and the week rollover, clocks that jump, spending, the ledger, repair, and the Candles a
-- victory pays inside the run commit (Core/Game.lua). Times are real-sized epoch seconds on purpose.
local Game, Economy, Board, Util, Describe, Profile, Save = ns.Game, ns.Economy, ns.Board, ns.Util, ns.Describe, ns.Profile, ns.Save

local DAY, WEEK = Economy.DAY, Economy.WEEK
-- 2026-11-18 16:00 UTC, a Wednesday: one hour after the fallback daily reset, a day after the weekly one.
local NOW = 1795017600
local WEEK_END = NOW + 6 * DAY - 3600   -- the Tuesday 15:00 UTC that follows
local DAY_END = NOW + DAY - 3600

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  for _, k in ipairs(ns.DungeonOrder) do
    db.profile.dungeons[k] = db.profile.dungeons[k] or { clears = 0 }
    db.profile.dungeons[k].unlocked = true
  end
  return db
end

local function ofType(events, t)
  local out = {}
  for _, e in ipairs(events) do if e.type == t then out[#out + 1] = e end end
  return out
end

local function paid(events)
  local n = 0
  for _, e in ipairs(events) do if e.type == "currency" then n = n + e.amount end end
  return n
end

-- Makes the next move kill the current floor (one living enemy at 1 HP, a 3-combo board).
local function readyFloor(db)
  local run = db.run
  local first = true
  for _, e in ipairs(run.enemies) do
    if not e.dead then
      if first then
        e.hp, e.def, e.status, first = 1, 0, {}, false
        e.recruit, e.endure = nil, nil
      else
        e.dead, e.hp = true, 0
      end
    end
  end
  run.board = Board.fromRows(TUTORIAL_BOARD)
end

-- Wins a whole run. opts.heroic starts the Heroic version; opts.turn sets the turn count before the last
-- floor (999 = never Swift); opts.now is the clock passed to the commit.
local function winRun(db, dungeon, seed, opts)
  opts = opts or {}
  local run, why = Game.startRun(db, dungeon, seed or 5, opts.heroic and { heroic = true } or nil)
  assert(run, why)
  local last
  while db.run do
    if db.run.floor == db.run.floors and opts.turn then db.run.turn = opts.turn end
    readyFloor(db)
    last = Game.submitMove(db, TUTORIAL_PATH, opts.now)
  end
  return db.lastResult, last
end

------------------------------------------------------------------------ grants and keys

T.test("a profile has no economy table until the first Candle, and reads as empty", function()
  local db = newDb()
  T.eq(db.profile.economy, nil)
  T.eq(Economy.balance(db), 0)
  local s = Economy.summary(db, NOW)
  T.eq(s.balance, 0); T.eq(s.meter, 0); T.eq(s.meterSize, 100); T.eq(#s.log, 0)
  T.eq(#s.caps, #Economy.FAMILIES) -- the five world families, then #73's ledger and event
  T.eq({ Economy.unseen(db) }, { {}, 0 })
  T.eq(db.profile.economy, nil, "reading creates nothing")
  T.eq({ Economy.spend(db, 1, "x") }, { false, "funds" })
  T.eq(db.profile.economy, nil)
end)

T.test("grant pays once per key, records the ledger and returns the event", function()
  local db = newDb()
  local events, why = Economy.grant(db, "boss", "b:1-A:1144", 1, NOW, { detail = "Edwin VanCleef" })
  T.eq(why, nil)
  T.eq(#events, 1)
  T.eq(events[1].type, "currency"); T.eq(events[1].amount, 1); T.eq(events[1].source, "boss")
  T.eq(events[1].balance, 1); T.eq(events[1].family, "dungeon"); T.eq(events[1].detail, "Edwin VanCleef")
  T.eq(Economy.balance(db), 1)
  local again, reason = Economy.grant(db, "boss", "b:1-A:1144", 1, NOW + 60)
  T.eq(again, {}); T.eq(reason, "duplicate")
  T.eq(Economy.balance(db), 1)
  local s = Economy.summary(db, NOW)
  T.eq(#s.log, 1)
  T.eq(s.log[1].source, "boss"); T.eq(s.log[1].amount, 1); T.eq(s.log[1].t, NOW); T.eq(s.log[1].detail, "Edwin VanCleef")
  T.eq(s.caps[2], { family = "dungeon", used = 1, max = 20 })
  T.eq(s.earned, 1)
end)

T.test("bad calls are refused and change nothing", function()
  local db = newDb()
  T.eq({ Economy.grant(db, "boss", "k", 0, NOW) }, { {}, "badAmount" })
  T.eq({ Economy.grant(db, "boss", "k", -3, NOW) }, { {}, "badAmount" })
  T.eq({ Economy.grant(db, "boss", "", 1, NOW) }, { {}, "badKey" })
  T.eq({ Economy.grant(db, "boss", nil, 1, NOW) }, { {}, "badKey" })
  T.eq({ Economy.grant(db, "", "k", 1, NOW) }, { {}, "badSource" })
  T.eq({ Economy.grant(db, "spend", "k", 1, NOW) }, { {}, "badSource" })
  T.eq({ Economy.grant({}, "boss", "k", 1, NOW) }, { {}, "noProfile" })
  T.eq({ Economy.feed(db, "boss", "k", NOW) }, { {}, "badSource" })
  T.eq({ Economy.feed(db, "quest", nil, NOW) }, { {}, "badKey" })
  T.eq({ Economy.earn(db, "nope", "k", NOW) }, { {}, "badSource" })
  T.eq(db.profile.economy, nil)
end)

T.test("a grant survives a save round trip: the key still blocks after a reload", function()
  local db = newDb()
  Economy.grant(db, "boss", "b:1-A:7", 1, NOW)
  Economy.feed(db, "quest", "q:1-A:101", NOW)
  local loaded = Game.init(Util.deepCopy(db))
  T.eq(Economy.balance(loaded), 1)
  T.eq(loaded.profile.economy.meter, 25)
  T.eq(select(2, Economy.grant(loaded, "boss", "b:1-A:7", 1, NOW + 5)), "duplicate")
  T.eq(select(2, Economy.feed(loaded, "quest", "q:1-A:101", NOW + 5)), "duplicate")
  T.eq(Economy.balance(loaded), 1)
  T.eq(loaded.profile.economy.meter, 25)
  T.eq(loaded.version, Save.CURRENT, "no save version bump")
end)

T.test("keys expire with the period they guard and not before", function()
  local db = newDb()
  -- A boss: once a day (the daily reset, 15:00 UTC without a hint).
  T.eq(paid(Economy.earn(db, "boss", "b:c:1", NOW)), 1)
  T.eq(select(2, Economy.earn(db, "boss", "b:c:1", DAY_END - 1)), "duplicate")
  T.eq(paid(Economy.earn(db, "boss", "b:c:1", DAY_END)), 1)
  -- A battleground: ten minutes.
  local t1 = DAY_END + 100
  T.eq(paid(Economy.earn(db, "battleground", "bg:c", t1)), 1)
  T.eq(select(2, Economy.earn(db, "battleground", "bg:c", t1 + 599)), "duplicate")
  T.eq(paid(Economy.earn(db, "battleground", "bg:c", t1 + 600)), 1)
  -- A quest: a week from the turn-in.
  local t2 = t1 + 1000
  Economy.feed(db, "quest", "q:c:5", t2)
  T.eq(select(2, Economy.feed(db, "quest", "q:c:5", t2 + WEEK - 1)), "duplicate")
  T.eq(select(2, Economy.feed(db, "quest", "q:c:5", t2 + WEEK)), nil)
  -- The caller's daily reset is used when it is believable, and ignored when it is not.
  local db2 = newDb()
  Economy.earn(db2, "boss", "b:c:1", { now = NOW, dayEnds = NOW + 7200 })
  T.eq(select(2, Economy.earn(db2, "boss", "b:c:1", NOW + 7199)), "duplicate")
  T.eq(paid(Economy.earn(db2, "boss", "b:c:1", { now = NOW + 7200, dayEnds = NOW + 99 * DAY })), 1)
  T.eq(db2.profile.economy.keys["b:c:1"], DAY_END, "a reset 99 days away is not believed")
end)

T.test("pruning at the week rollover drops only expired keys", function()
  local db = newDb()
  for i = 1, 40 do Economy.feed(db, "area", "a:c:old" .. string.format("%d", i), NOW) end
  T.eq(db.profile.economy.keyCount, 40)
  local late = WEEK_END + 2 * DAY
  Economy.feed(db, "quest", "q:c:live", late - 10)              -- still inside its week at `late`
  -- (that feed already rolled the week over and pruned: the 40 old areas expired at NOW + WEEK)
  T.eq(select(2, Economy.feed(db, "quest", "q:c:live", late)), "duplicate")
  local e = db.profile.economy
  local n = 0
  for _ in pairs(e.keys) do n = n + 1 end
  T.eq(n, e.keyCount)
  T.ok(n <= 41)
  Economy.grant(db, "boss", "b:c:9", 1, late + WEEK)            -- next rollover: the areas are long gone
  n = 0
  for k in pairs(e.keys) do n = n + 1; T.ok(not k:find("old"), k .. " should have been pruned") end
  T.eq(n, e.keyCount)
end)

T.test("a full key table refuses new keys instead of dropping a live one", function()
  local db = newDb()
  local old = Economy.KEYS_MAX
  Economy.KEYS_MAX = 5
  for i = 1, 5 do T.eq(paid(Economy.earn(db, "battleground", "bg:" .. string.format("%d", i), NOW)), 1) end
  local events, why = Economy.grant(db, "gift", "g:1", 3, NOW + 1)
  T.eq(events, {}); T.eq(why, "keysFull")
  T.eq(Economy.balance(db), 5, "nothing is paid without a key")
  T.eq(select(2, Economy.feed(db, "quest", "q:x", NOW + 1)), "keysFull")
  T.eq(db.profile.economy.meter, 0)
  for i = 1, 5 do T.eq(select(2, Economy.earn(db, "battleground", "bg:" .. string.format("%d", i), NOW + 2)), "duplicate") end
  -- Ten minutes on the battleground keys have expired and make room.
  T.eq(paid(Economy.grant(db, "gift", "g:1", 3, NOW + 700)), 3)
  T.eq(db.profile.economy.keyCount, 1)
  Economy.KEYS_MAX = old
end)

------------------------------------------------------------------------ the meter

T.test("kills feed the meter and a full meter pays one Candle", function()
  local db = newDb()
  for i = 1, 49 do
    local events = Economy.feed(db, "kill", nil, NOW + i)
    T.eq(#events, 1)
    T.eq(events[1].type, "currencyMeter"); T.eq(events[1].points, 2); T.eq(events[1].meter, i * 2)
  end
  T.eq(Economy.balance(db), 0)
  local events = Economy.feed(db, "kill", nil, NOW + 50)
  T.eq(events[1].meter, 0)
  T.eq(events[2].type, "currency"); T.eq(events[2].source, "meter"); T.eq(events[2].amount, 1); T.eq(events[2].family, "world")
  T.eq(Economy.balance(db), 1)
  -- Quests, areas and levels feed the same meter, once per key; kills inside an instance count half.
  T.eq(Economy.feed(db, "quest", "q:c:1", NOW)[1].meter, 25)
  T.eq(Economy.feed(db, "area", "a:c:Goldshire", NOW)[1].meter, 35)
  T.eq(Economy.feed(db, "level", "l:c:12", NOW)[1].meter, 75)
  T.eq(Economy.feed(db, "instanceKill", nil, NOW)[1].meter, 76)
  T.eq(select(2, Economy.feed(db, "level", "l:c:12", NOW)), "duplicate")
  -- Several kills at once can pay more than one Candle.
  local many = Economy.feed(db, "kill", nil, NOW, { count = 112 })
  T.eq(many[1].points, 224); T.eq(many[1].meter, 0)
  T.eq(paid(many), 3)
  T.eq(Economy.balance(db), 4)
  T.eq(Economy.summary(db, NOW).caps[1], { family = "world", used = 4, max = 100 })
end)

T.test("the world cap stops the meter for the week, says so once, and reopens after the reset", function()
  local db = newDb()
  local first = Economy.feed(db, "kill", nil, NOW, { count = 50 * 100 })
  T.eq(paid(first), 100)
  T.eq(#ofType(first, "currencyCap"), 1)
  T.eq(ofType(first, "currencyCap")[1].family, "world")
  T.eq(db.profile.economy.meter, 0)
  local more, why = Economy.feed(db, "kill", nil, NOW + 10)
  T.eq(more, {}); T.eq(why, "capped")
  T.eq(db.profile.economy.meter, 0, "a capped meter does not fill")
  -- A keyed source is not used up while capped: the quest still counts next week.
  T.eq(select(2, Economy.feed(db, "quest", "q:c:77", NOW + 10)), "capped")
  T.eq(db.profile.economy.keys["q:c:77"], nil)
  T.eq(Economy.balance(db), 100)
  local next = Economy.feed(db, "quest", "q:c:77", WEEK_END)
  T.eq(next[1].meter, 25)
  T.eq(Economy.summary(db, WEEK_END).caps[1].used, 0)
  -- A feed that would run past the cap pays up to it and leaves the meter waiting full.
  local db2 = newDb()
  Economy.feed(db2, "kill", nil, NOW, { count = 50 * 99 })
  local over = Economy.feed(db2, "kill", nil, NOW, { count = 150 })
  T.eq(paid(over), 1)
  T.eq(db2.profile.economy.meter, 99)
  T.eq(Economy.balance(db2), 100)
end)

------------------------------------------------------------------------ weekly caps and the clock

T.test("dungeon and raid payouts stop at their weekly caps and say so once", function()
  local db = newDb()
  for i = 1, 20 do
    local events = Economy.earn(db, "boss", "b:c:" .. string.format("%d", i), NOW + i)
    T.eq(paid(events), 1)
    T.eq(#ofType(events, "currencyCap"), i == 20 and 1 or 0, "the notice comes with the grant that reaches the cap")
  end
  local events, why = Economy.earn(db, "boss", "b:c:21", NOW + 30)
  T.eq(events, {}); T.eq(why, "capped")
  T.eq(db.profile.economy.keys["b:c:21"], nil, "a capped grant does not use up its key")
  T.eq(Economy.balance(db), 20)
  -- Raid bosses pay 2: the last one before the cap is cut to what is left.
  for i = 1, 7 do T.eq(paid(Economy.earn(db, "raidBoss", "r:c:" .. string.format("%d", i), NOW + i)), 2) end
  Economy.CAPS.raid = 15
  T.eq(paid(Economy.earn(db, "raidBoss", "r:c:8", NOW + 9)), 1)
  Economy.CAPS.raid = 16
  T.eq(Economy.balance(db), 35)
  -- Other sources are not touched by another family's cap.
  T.eq(paid(Economy.earn(db, "battleground", "bg:c", NOW + 40)), 1)
  -- The ledger carries the notices as zero-amount entries.
  local caps = 0
  for _, entry in ipairs(Economy.summary(db, NOW).log) do
    if entry.source == "cap" then caps = caps + 1; T.eq(entry.amount, 0) end
  end
  T.eq(caps, 2, "one for dungeons, one for raids")
end)

T.test("the week rolls over at its stored end, on the fallback grid or the caller's reset", function()
  local db = newDb()
  for i = 1, 20 do Economy.earn(db, "boss", "b:c:" .. string.format("%d", i), NOW) end
  T.eq(db.profile.economy.week.ends, WEEK_END)
  T.eq(select(2, Economy.earn(db, "boss", "b:c:x", WEEK_END - 1)), "capped")
  T.eq(Economy.summary(db, WEEK_END - 1).caps[2].used, 20)
  T.eq(Economy.summary(db, WEEK_END).caps[2].used, 0, "the summary reads the new week before any grant")
  T.eq(paid(Economy.earn(db, "boss", "b:c:x", WEEK_END)), 1)
  T.eq(db.profile.economy.week.ends, WEEK_END + WEEK)
  T.eq(db.profile.economy.week.told, {}, "the notice may be shown again next week")

  -- With the client's reset time: that is where the week ends.
  local db2 = newDb()
  local reset = NOW + 3 * DAY + 1234
  Economy.earn(db2, "boss", "b:c:1", { now = NOW, weekEnds = reset })
  T.eq(db2.profile.economy.week.ends, reset)
  -- A later call without the hint, or with a different one, does not move the stored end mid-week.
  Economy.earn(db2, "boss", "b:c:2", NOW + 100)
  Economy.earn(db2, "boss", "b:c:3", { now = NOW + 200, weekEnds = reset + 5000 })
  T.eq(db2.profile.economy.week.ends, reset)
  T.eq(db2.profile.economy.week.used.dungeon, 3)
  Economy.earn(db2, "boss", "b:c:4", { now = reset, weekEnds = reset + WEEK })
  T.eq(db2.profile.economy.week.ends, reset + WEEK)
  T.eq(db2.profile.economy.week.used.dungeon, 1)
  -- A hint that is in the past or more than a week away is not believed.
  local db3 = newDb()
  Economy.earn(db3, "boss", "b:c:1", { now = NOW, weekEnds = NOW - 5 })
  T.eq(db3.profile.economy.week.ends, WEEK_END)
  local db4 = newDb()
  Economy.earn(db4, "boss", "b:c:1", { now = NOW, weekEnds = NOW + 3 * WEEK })
  T.eq(db4.profile.economy.week.ends, WEEK_END)
end)

T.test("alts share the weekly caps: per-character keys never multiply them", function()
  local db = newDb()
  -- Two characters kill the same ten bosses on the same day: each kill has its own key, one cap.
  for i = 1, 10 do
    T.eq(paid(Economy.earn(db, "boss", "b:Player-1-AAAA:" .. string.format("%d", i), NOW)), 1)
    T.eq(paid(Economy.earn(db, "boss", "b:Player-1-BBBB:" .. string.format("%d", i), NOW)), 1)
  end
  T.eq(select(2, Economy.earn(db, "boss", "b:Player-1-CCCC:1", NOW)), "capped")
  T.eq(Economy.balance(db), 20)
  T.eq(Economy.summary(db, NOW).caps[2].used, 20)
end)

T.test("a clock that goes backwards never reopens a key or a cap", function()
  local db = newDb()
  for i = 1, 20 do Economy.earn(db, "boss", "b:c:" .. string.format("%d", i), NOW) end
  Economy.feed(db, "quest", "q:c:1", NOW)
  -- An hour back (two time sources disagreeing): held at the last clock seen.
  T.eq(select(2, Economy.earn(db, "boss", "b:c:1", NOW - 3600)), "duplicate")
  T.eq(select(2, Economy.earn(db, "boss", "b:c:99", NOW - 3600)), "capped")
  T.eq(db.profile.economy.clock, NOW)
  T.eq(db.profile.economy.week.ends, WEEK_END)
  -- A month back (the earlier clock was wrong): believed, but what was paid this week still counts and
  -- every key still blocks.
  local past = NOW - 30 * DAY
  T.eq(select(2, Economy.earn(db, "boss", "b:c:99", past)), "capped")
  T.eq(select(2, Economy.feed(db, "quest", "q:c:1", past)), "duplicate")
  T.eq(db.profile.economy.week.used.dungeon, 20)
  T.ok(db.profile.economy.week.ends <= past + WEEK, "the stored end follows the believed clock")
  T.eq(Economy.balance(db), 20)
  -- A stored end impossibly far ahead does not freeze the caps for ever.
  local db2 = newDb()
  Economy.earn(db2, "boss", "b:c:1", NOW + 400 * DAY)
  Economy.earn(db2, "boss", "b:c:2", NOW)
  T.eq(db2.profile.economy.week.ends, WEEK_END)
  T.eq(db2.profile.economy.week.used.dungeon, 2)
end)

T.test("without a clock the one-time sources still pay and the period-bound ones are refused", function()
  local db = newDb()
  T.eq({ Economy.earn(db, "daily", "daily", nil) }, { {}, "noClock" })
  T.eq({ Economy.earn(db, "daily", "daily", 0) }, { {}, "noClock" })
  T.eq(db.profile.economy, nil, "a refusal for want of a clock creates nothing")
  T.eq(paid(Economy.earn(db, "firstClear", "clear:elwynn", nil, { detail = "elwynn" })), 3)
  T.eq(select(2, Economy.earn(db, "firstClear", "clear:elwynn", nil)), "duplicate")
  T.eq({ Economy.earn(db, "daily", "daily", nil) }, { {}, "noClock" })
  T.eq({ Economy.earn(db, "heroic", "heroic:elwynn", nil) }, { {}, "noClock" })
  T.eq(Economy.balance(db), 3)
  T.eq(Economy.summary(db, nil).log[1].t, 0)
  -- A key written without a clock still blocks once a clock arrives soon after.
  T.eq(paid(Economy.feed(db, "kill", nil, NOW)), 0)
  T.eq(Economy.feed(db, "kill", nil, NOW)[1].meter, 4)
end)

T.test("the balance stops at its ceiling", function()
  local db = newDb()
  T.eq(paid(Economy.grant(db, "gift", "g:1", Economy.MAX_BALANCE - 1, NOW)), Economy.MAX_BALANCE - 1)
  T.eq(paid(Economy.grant(db, "gift", "g:2", 5, NOW)), 1)
  T.eq({ Economy.grant(db, "gift", "g:3", 5, NOW) }, { {}, "full" })
  T.eq(Economy.balance(db), Economy.MAX_BALANCE)
  T.eq(db.profile.economy.keys["g:3"], nil)
end)

------------------------------------------------------------------------ spending, ledger, repair

T.test("spend takes Candles when there are enough and records it", function()
  local db = newDb()
  Economy.grant(db, "gift", "g:1", 7, NOW)
  T.eq({ Economy.spend(db, 8, "Recruit draw") }, { false, "funds" })
  T.eq({ Economy.spend(db, 0, "x") }, { false, "badAmount" })
  T.eq({ Economy.spend(db, 1.5, "x") }, { false, "badAmount" })
  T.eq({ Economy.spend(db, "lots", "x") }, { false, "badAmount" })
  T.eq({ Economy.spend({}, 1, "x") }, { false, "noProfile" })
  T.eq(Economy.balance(db), 7)
  T.ok(Economy.canAfford(db, 7)); T.ok(not Economy.canAfford(db, 8))
  local ok, events = Economy.spend(db, 5, "Recruit draw", NOW + 60)
  T.eq(ok, true)
  T.eq(events[1].type, "currencySpend"); T.eq(events[1].amount, 5); T.eq(events[1].balance, 2)
  T.eq(events[1].reason, "Recruit draw")
  T.eq(Economy.balance(db), 2)
  local s = Economy.summary(db, NOW + 60)
  T.eq(s.spent, 5); T.eq(s.earned, 7)
  T.eq(s.log[1].amount, -5); T.eq(s.log[1].source, "spend"); T.eq(s.log[1].detail, "Recruit draw")
  T.eq(Describe.currencySource(s.log[1]), "Recruit draw")
  -- Spending is not capped, keyed or tied to the week.
  T.eq((Economy.spend(db, 2, "Continue")), true)
  T.eq(Economy.balance(db), 0)
end)

T.test("unseen lists what the player has not been told, and markSeen clears it", function()
  local db = newDb()
  Economy.grant(db, "gift", "g:1", 2, NOW)
  Economy.earn(db, "boss", "b:c:1", NOW, { detail = "Hogger" })
  local list, serial = Economy.unseen(db)
  T.eq(#list, 2); T.eq(serial, 2)
  T.eq(list[2].source, "boss"); T.eq(list[2].amount, 1); T.eq(list[2].detail, "Hogger")
  Economy.markSeen(db, serial)
  T.eq(#Economy.unseen(db), 0)
  -- A spend is never announced, and does not hide a grant made after it.
  Economy.spend(db, 1, "Continue", NOW)
  T.eq(#Economy.unseen(db), 0)
  Economy.grant(db, "gift", "g:2", 1, NOW)
  Economy.spend(db, 1, "Continue", NOW)
  list, serial = Economy.unseen(db)
  T.eq(#list, 1); T.eq(list[1].source, "gift")
  Economy.markSeen(db, serial + 50)
  T.eq(db.profile.economy.told, db.profile.economy.serial)
  -- Unseen entries survive a reload.
  Economy.grant(db, "gift", "g:3", 4, NOW)
  local loaded = Game.init(Util.deepCopy(db))
  T.eq(#Economy.unseen(loaded), 1)
  T.eq(Economy.unseen(loaded)[1].amount, 4)
end)

T.test("the ledger keeps the last 30 entries", function()
  local db = newDb()
  for i = 1, 45 do Economy.grant(db, "gift", "g:" .. string.format("%d", i), 1, NOW + i) end
  local s = Economy.summary(db, NOW + 50)
  T.eq(#s.log, Economy.LOG_MAX)
  T.eq(s.log[1].n, 45); T.eq(s.log[30].n, 16)
  T.eq(s.balance, 45)
end)

T.test("repair cleans damaged data and keeps what it does not know", function()
  T.eq(Economy.repair(nil), nil)
  T.eq(Economy.repair("x"), nil)
  local e = Economy.repair({ balance = -5, earned = "12", meter = 250, serial = "x", told = 99, clock = "soon",
    keys = { ok = NOW, [5] = NOW, bad = "x" }, week = { ends = "x", used = { dungeon = 3.7, [1] = 2, raid = -1 }, told = { dungeon = true, raid = 1 } },
    log = { { n = 4, t = NOW, a = 2, s = "boss" }, "junk", { a = 1 }, { n = 9, a = -1.5, s = "spend", d = 12 } },
    future = { kept = true } })
  T.eq(e.balance, 0); T.eq(e.earned, 12); T.eq(e.meter, 99); T.eq(e.clock, nil)
  T.eq(e.keys, { ok = NOW }); T.eq(e.keyCount, 1)
  T.eq(e.week.ends, 0); T.eq(e.week.used, { dungeon = 3, raid = 0 }); T.eq(e.week.told, { dungeon = true })
  T.eq(#e.log, 2); T.eq(e.log[2].a, -2); T.eq(e.log[2].d, nil)
  T.eq(e.serial, 9); T.eq(e.told, 9)
  T.eq(e.future, { kept = true })
  T.eq(Economy.repair({ balance = 1e9 }).balance, Economy.MAX_BALANCE)
  -- Through the profile: a damaged table is repaired on load, a non-table is dropped, nil stays nil.
  local db = newDb()
  db.profile.economy = { balance = 12.9, keys = "x" }
  local loaded = Game.init(Util.deepCopy(db))
  T.eq(Economy.balance(loaded), 12)
  T.eq(paid(Economy.grant(loaded, "gift", "g:1", 1, NOW)), 1)
  db.profile.economy = 7
  T.eq(Game.init(Util.deepCopy(db)).profile.economy, nil)
  T.eq(Profile.repair(Profile.new()).economy, nil)
end)

------------------------------------------------------------------------ Candles from the addon's own runs

T.test("a victory pays its Candles inside the commit: first clear, medals and the first win of the day", function()
  local db = newDb()
  -- #83: one EXP short of Rank 5, so this first clear crosses a milestone (the curve no longer reaches it in one run).
  db.profile.adventurerRank.xp = ns.Rank.threshold(5) - 1
  local rw, events = winRun(db, "elwynn", 11, { now = NOW, turn = 999 })
  T.eq(rw.result, "victory")
  -- First clear 3, the Cleared medal 1 and the Restricted medal 1 (a Murloc team has no Fire), daily 2.
  local medals = #rw.medals
  -- The rank milestone's Candle (Adventurer Rank 5) is listed too, so the line names every Candle the run paid.
  T.eq(rw.adventurerRank.candles, 1)
  T.eq(rw.currency.total, 3 + medals + 2 + 1)
  T.eq(rw.currency.balance, Economy.balance(db))
  T.eq(Economy.balance(db), 3 + medals + 2 + 1)
  T.eq(#rw.currency.grants, 2 + medals + 1)
  T.eq(rw.currency.grants[1], { source = "firstClear", amount = 3, detail = "elwynn" })
  T.eq(rw.currency.grants[#rw.currency.grants - 1].source, "daily")
  T.eq(rw.currency.grants[#rw.currency.grants], { source = "rank", amount = 1, detail = "5" })
  -- The events come after the victory event, like level-ups and recruits.
  local seenVictory, n = false, 0
  for _, ev in ipairs(events) do
    if ev.type == "victory" then seenVictory = true end
    if ev.type == "currency" then n = n + 1; T.ok(seenVictory, "currency events follow the victory") end
  end
  T.eq(n, 3 + medals)
  T.eq(db.lastResult.currency.total, rw.currency.total)

  -- A second win the same day: no first clear, no new medal, no daily.
  local rw2 = winRun(db, "elwynn", 12, { now = NOW + 600, turn = 999 })
  T.eq(rw2.currency, nil)
  T.eq(Economy.balance(db), 3 + medals + 2 + 1)
  -- The next day pays the daily again; a Swift win adds its medal.
  local rw3 = winRun(db, "elwynn", 13, { now = DAY_END + 60 })
  local swift = 0
  for _, m in ipairs(rw3.medals) do if m.id == "swift" then swift = 1 end end
  T.eq(swift, 1)
  T.eq(rw3.currency.total, 2 + 1)
  -- A defeat or an abandon pays nothing.
  local before = Economy.balance(db)
  Game.startRun(db, "elwynn", 14)
  Game.abandonRun(db)
  T.eq(db.lastResult.currency, nil)
  T.eq(Economy.balance(db), before)
end)

T.test("the run commit is still guarded by the run id: no Candles twice", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 21)
  local saved = Util.deepCopy(db.run)
  while db.run do readyFloor(db); Game.submitMove(db, TUTORIAL_PATH, NOW) end
  local balance = Economy.balance(db)
  T.ok(balance > 0)
  db.run = saved   -- a stale copy of the finished run
  T.eq(Game._finishRun(db, "victory", {}, { now = NOW + DAY * 3 }), nil)
  T.eq(Economy.balance(db), balance)
  -- And a reload that still holds the finished run abandons it without paying.
  local stale = Util.deepCopy(db)
  stale.run = Util.deepCopy(saved)
  local loaded = Game.init(stale)
  T.eq(loaded.run, nil)
  T.eq(Economy.balance(loaded), balance)
end)

T.test("without a clock a victory still pays the one-time Candles and skips the daily", function()
  local db = newDb()
  local rw = winRun(db, "elwynn", 31, { turn = 999 })
  T.eq(rw.currency.total, 3 + #rw.medals + rw.adventurerRank.candles)
  for _, g in ipairs(rw.currency.grants) do T.ok(g.source ~= "daily" and g.source ~= "heroic") end
  -- The daily is still there for the first win that has a clock.
  local rw2 = winRun(db, "elwynn", 32, { now = NOW, turn = 999 })
  T.eq(rw2.currency.grants, { { source = "daily", amount = 2 } })
end)

T.test("each dungeon's Heroic pays once a week", function()
  local db = newDb()
  for _, e in pairs(db.profile.collection) do e.level = 15 end
  winRun(db, "elwynn", 41, { now = NOW, turn = 999 })
  winRun(db, "westfall", 42, { now = NOW, turn = 999 })
  local base = Economy.balance(db)
  local h = winRun(db, "elwynn", 43, { heroic = true, now = NOW + 60, turn = 999 })
  T.eq(h.heroic, true)
  -- The Heroic medal 1 and the weekly Heroic 2 (the daily went to the first win).
  T.eq(h.currency.total, 3 + h.adventurerRank.candles)
  T.eq(h.currency.grants[1], { source = "medal", amount = 1, detail = "elwynn:heroic" })
  T.eq(h.currency.grants[2], { source = "heroic", amount = 2, detail = "elwynn" })
  local repeatWin = winRun(db, "elwynn", 44, { heroic = true, now = NOW + 120, turn = 999 })
  T.eq(repeatWin.currency, nil)
  -- Another dungeon's Heroic has its own key.
  local w = winRun(db, "westfall", 45, { heroic = true, now = NOW + 180, turn = 999 })
  T.eq(w.currency.total, 3 + w.adventurerRank.candles)
  T.eq(Economy.balance(db), base + 6 + h.adventurerRank.candles + repeatWin.adventurerRank.candles + w.adventurerRank.candles)
  -- After the weekly reset it pays again (with that day's first win).
  local later = winRun(db, "elwynn", 46, { heroic = true, now = WEEK_END + 60, turn = 999 })
  T.eq(later.currency.grants, { { source = "heroic", amount = 2, detail = "elwynn" }, { source = "daily", amount = 2 } })
end)

T.test("a run won by an active pays its Candles too", function()
  local function lastFloor(db, seed)
    Game.startRun(db, "elwynn", seed)
    while db.run.floor < db.run.floors do readyFloor(db); Game.submitMove(db, TUTORIAL_PATH, NOW) end
    readyFloor(db)
  end
  -- An active that strikes: the Kobold Vermin's Candle Flare.
  local db = newDb("kobold")
  lastFloor(db, 51)
  local slot
  for i, m in ipairs(db.run.team) do
    for _, eff in ipairs(ns.Actives[m.active].effects) do if eff.kind == "strike" then slot = i end end
  end
  T.ok(slot, "the Kobold squad has a strike active")
  db.run.team[slot].cd = 0
  local ok, events = Game.useActive(db, slot, NOW)
  T.eq(ok, true)
  T.eq(db.run, nil)
  T.eq(db.lastResult.result, "victory")
  T.ok(#ofType(events, "currency") >= 3)
  local sources = {}
  for _, g in ipairs(db.lastResult.currency.grants) do sources[g.source] = true end
  T.ok(sources.firstClear and sources.daily, "first clear and daily paid on a win by active")

  -- No supply deals damage today, so none can end a run; Game.useSupply passes the clock down the same
  -- path (settleEffects) for the day one does.
  for _, k in ipairs(ns.SupplyOrder) do
    for _, eff in ipairs(ns.Supplies[k].effects) do
      T.ok(eff.kind ~= "strike" and eff.kind ~= "gravity", k .. " deals damage: add a win-by-supply case here")
    end
  end
end)

T.test("a normal run's outcome does not depend on the clock", function()
  -- The balance guard: the same run with and without a clock ends on the same result, turn for turn.
  local function play(now)
    local db = newDb()
    local rw = winRun(db, "westfall", 61, { now = now })
    return { rw.turns, rw.xp, rw.gold, rw.hp, db.profile.gold, db.profile.nextRunId }
  end
  T.eq(play(nil), play(NOW))
end)

------------------------------------------------------------------------ text

T.test("Describe renders Candles, sources, ages, toasts and the tooltip lines", function()
  T.eq(Describe.candles(1), "1 Candle"); T.eq(Describe.candles(0), "0 Candles"); T.eq(Describe.candles(12), "12 Candles")
  T.eq(Describe.candles(3, true), "+3 Candles"); T.eq(Describe.candles(1, true), "+1 Candle")
  T.eq(Describe.currencySource({ source = "meter" }), "Kills and quests")
  T.eq(Describe.currencySource({ source = "boss", detail = "Edwin VanCleef" }), "Dungeon boss: Edwin VanCleef")
  T.eq(Describe.currencySource({ source = "boss" }), "Dungeon boss")
  T.eq(Describe.currencySource({ source = "raidBoss", detail = "Onyxia" }), "Raid boss: Onyxia")
  T.eq(Describe.currencySource({ source = "battleground" }), "Battleground finished")
  T.eq(Describe.currencySource({ source = "firstClear", detail = "deadmines" }), "First clear: The Deadmines")
  T.eq(Describe.currencySource({ source = "medal", detail = "elwynn:swift" }), "Swift medal: Elwynn Forest")
  T.eq(Describe.currencySource({ source = "heroic", detail = "westfall" }), "Heroic win: Westfall")
  T.eq(Describe.currencySource({ source = "daily" }), "First win of the day")
  T.eq(Describe.currencySource({ source = "cap", detail = "dungeon" }), "Dungeon bosses: weekly limit reached")
  T.eq(Describe.currencySource({ source = "gift", detail = "Launch" }), "gift: Launch")
  T.eq(Describe.ago(NOW - 5, NOW), "just now"); T.eq(Describe.ago(NOW - 300, NOW), "5m ago")
  T.eq(Describe.ago(NOW - 7200, NOW), "2h ago"); T.eq(Describe.ago(NOW - 3 * DAY, NOW), "3d ago")
  T.eq(Describe.ago(0, NOW), ""); T.eq(Describe.ago(NOW, nil), "")

  -- One earning: its own text. Several of one kind keep the text; mixed ones are counted.
  T.eq(Describe.currencyToasts({ { amount = 1, source = "boss", detail = "Hogger" } }),
    { { title = "+1 Candle", text = "Dungeon boss: Hogger", amount = 1 } })
  T.eq(Describe.currencyToasts({ { amount = 1, source = "meter" }, { amount = 1, source = "meter" } }),
    { { title = "+2 Candles", text = "Kills and quests", amount = 2 } })
  T.eq(Describe.currencyToasts({ { amount = 1, source = "boss", detail = "Hogger" }, { amount = 1, source = "boss", detail = "Gilnid" } }),
    { { title = "+2 Candles", text = "Dungeon bosses", amount = 2 } })
  local mixed = Describe.currencyToasts({ { amount = 3, source = "firstClear", detail = "elwynn" }, { amount = 1, source = "meter" },
    { amount = 0, source = "cap", detail = "raid" } })
  T.eq(mixed[1], { title = "+4 Candles", text = "From 2 rewards", amount = 4 })
  T.eq(mixed[2], { title = "Weekly limit reached", text = "Raid bosses pay again after the weekly reset.", cap = "raid" })
  T.eq(Describe.currencyToasts({}), {})

  local db = newDb()
  local kinds = {}
  for _, l in ipairs(Describe.currencyLines(Economy.summary(db, NOW), NOW)) do kinds[#kinds + 1] = l.kind end
  T.eq(kinds, { "how", "meter", "none" })
  Economy.feed(db, "kill", nil, NOW - 400, { count = 82 })
  Economy.earn(db, "boss", "b:c:1", NOW - 90, { detail = "Hogger" })
  local lines = Describe.currencyLines(Economy.summary(db, NOW), NOW)
  T.eq(lines[2].text, "Next Candle from kills and quests: 64 / 100")
  T.eq(lines[3].text, "This week: kills and quests 1 / 100, dungeon bosses 1 / 20")
  T.eq(lines[4].text, "Recent (latest 1m ago)")
  T.eq(lines[5].text, "+1  Dungeon boss: Hogger")
  T.eq(lines[6].text, "+1  Kills and quests")
  T.eq(Describe.currencyLines(Economy.summary(db, nil), nil)[4].text, "Recent")
  -- Every string is plain ASCII (the client font may lack anything else).
  for _, l in ipairs(lines) do T.ok(not l.text:find("[\128-\255]"), l.text) end
end)
