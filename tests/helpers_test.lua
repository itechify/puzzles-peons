local T, ns = ...
-- Guild helpers (#39): the wire format, the roster's trust rules, the player's own shared helper, and a run
-- played with a borrowed helper in slot 5 (no XP, never in the collection, counts for medals).
local Game, Helpers, Profile, Run, Progression = ns.Game, ns.Helpers, ns.Profile, ns.Run, ns.Progression

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  return db
end

local function give(db, key, level, skill)
  local uid = Profile.addCreature(db.profile, key, 0)
  db.profile.collection[uid].level = level or 1
  db.profile.collection[uid].skill = skill or 0
  return uid
end

local function has(list, v)
  for _, x in ipairs(list) do if x == v then return true end end
  return false
end

local WHELP = { key = "black_whelp", level = 7, skill = 1, from = "Gromm Stonebreaker" }

------------------------------------------------------------------------ wire format

T.test("encode writes a short versioned record and decode reads it back, clamped to the creature's caps", function()
  local text = Helpers.encode({ key = "black_whelp", level = 7, skill = 1 })
  T.eq(text, "H:1:black_whelp:7:1:")
  T.ok(#text <= Helpers.MAX_LEN)
  local kind, r = Helpers.decode(text)
  T.eq(kind, "record")
  T.eq(r, { key = "black_whelp", level = 7, skill = 1 })
  -- A level and skill level past the caps come back clamped, never rejected.
  local cap = Progression.maxLevel("black_whelp")
  kind, r = Helpers.decode("H:1:black_whelp:999:99:")
  T.eq(kind, "record")
  T.eq(r.level, cap)
  T.eq(r.skill, Progression.skillCap("black_whelp"))
  -- Level 0 is level 1.
  kind, r = Helpers.decode("H:1:black_whelp:0:0:")
  T.eq(r.level, 1)
  -- The trailing field (reserved for awakenings) is read past and ignored.
  kind, r = Helpers.decode("H:1:black_whelp:3:0:a1,b2")
  T.eq(kind, "record")
  T.eq(r.level, 3)
  T.eq(Helpers.decode("R:1"), "request")
  T.eq(Helpers.encodeRequest(), "R:1")
end)

T.test("decode drops what it cannot trust, with a reason", function()
  local function refused(text, reason)
    local kind, why = Helpers.decode(text)
    T.eq(kind, nil, text)
    T.eq(why, reason, tostring(text))
  end
  refused(nil, "notString")
  refused(42, "notString")
  refused(string.rep("H:1:black_whelp:1:0:", 20), "tooLong")
  refused("hello", "malformed")
  refused("H:1:black_whelp", "malformed")
  refused("H:1:black_whelp:1:0:" .. string.rep("x", Helpers.EXTRA_MAX + 1), "malformed")
  refused("H:1:black_whelp:12345:0:", "malformed")            -- digits are bounded: no huge numbers
  refused("H:1:Black_Whelp:1:0:", "malformed")                -- keys are lower case snake_case
  refused("H:1:black_whelp:1:0:|cffff0000x|r", "malformed")   -- no colour codes ride along
  refused("H:2:black_whelp:1:0:", "version")
  refused("R:2", "version")
  refused("R:1:extra", "malformed")
  refused("H:1:not_a_creature:1:0:", "unknownCreature")
end)

T.test("names: colour codes and bars are stripped, Forever's First Surname and First-Surname are one sender", function()
  T.eq(Helpers.normName("Gromm Stonebreaker"), "gromm-stonebreaker")
  T.eq(Helpers.normName("Gromm-Stonebreaker"), "gromm-stonebreaker")
  T.eq(Helpers.normName("  Gromm   Stonebreaker "), "gromm-stonebreaker")
  T.eq(Helpers.normName("|cffff0000Gromm|r"), "gromm")
  T.eq(Helpers.normName("|T123:16|t Gromm"), "gromm")
  T.eq(Helpers.normName(""), nil)
  T.eq(Helpers.normName("|||"), nil)
  T.eq(Helpers.normName(7), nil)
  T.eq(Helpers.displayName("Gromm-Stonebreaker"), "Gromm Stonebreaker")
  T.eq(#Helpers.displayName(string.rep("a", 100)), Helpers.NAME_MAX)
end)

------------------------------------------------------------------------ the roster

T.test("receive files a record per sender, ignores our own, rate-limits a sender and reports requests", function()
  local r = Helpers.newRoster()
  local kind, rec = Helpers.receive(r, "Gromm Stonebreaker", "H:1:black_whelp:7:1:", 100, "Peon")
  T.eq(kind, "record")
  T.eq(rec.name, "Gromm Stonebreaker")
  T.eq(rec.norm, "gromm-stonebreaker")
  T.eq({ rec.key, rec.level, rec.skill, rec.at }, { "black_whelp", 7, 1, 100 })
  -- Our own broadcast comes back from the guild channel: dropped, whatever the name's spelling.
  T.eq({ Helpers.receive(r, "Peon-Emulator", "H:1:black_whelp:1:0:", 101, "Peon Emulator") }, { nil, "self" })
  -- The transport passes every spelling it knows (the name and name-realm): each is self.
  T.eq({ Helpers.receive(r, "Peon-Emulator", "H:1:black_whelp:1:0:", 101, { "Peon", "Peon-Emulator" }) }, { nil, "self" })
  T.eq({ Helpers.receive(r, "peon", "H:1:black_whelp:1:0:", 101, { "Peon", "Peon-Emulator" }) }, { nil, "self" })
  -- The same sender within RATE seconds is dropped, even with a good record.
  T.eq({ Helpers.receive(r, "Gromm-Stonebreaker", "H:1:hogger:5:0:", 100.5, "Peon") }, { nil, "rateLimited" })
  T.eq(r.byName["gromm-stonebreaker"].key, "black_whelp")
  -- A second later the record is replaced in place (one entry per sender).
  kind, rec = Helpers.receive(r, "Gromm-Stonebreaker", "H:1:hogger:5:0:", 101.5, "Peon")
  T.eq(kind, "record")
  T.eq(rec.key, "hogger")
  T.eq(#Helpers.list(r, 102), 1)
  -- Requests are reported, not stored.
  T.eq({ Helpers.receive(r, "Zug Zug", "R:1", 200, "Peon") }, { "request", "zug-zug" })
  T.eq(#Helpers.list(r, 201), 1)
  -- Garbage, oversized and unknown creatures leave the roster as it was.
  T.eq({ Helpers.receive(r, "Zug Zug", "garbage", 202, "Peon") }, { nil, "malformed" })
  T.eq({ Helpers.receive(r, "Zug Zug", string.rep("H", 300), 204, "Peon") }, { nil, "tooLong" })
  T.eq({ Helpers.receive(r, "Zug Zug", "H:1:dragon_of_doom:1:0:", 206, "Peon") }, { nil, "unknownCreature" })
  T.eq({ Helpers.receive(r, "", "H:1:hogger:1:0:", 208, "Peon") }, { nil, "badSender" })
  T.eq({ Helpers.receive(r, 12, "H:1:hogger:1:0:", 208, "Peon") }, { nil, "badSender" })
  T.eq(#Helpers.list(r, 210), 1)
end)

T.test("the roster forgets stale helpers and keeps at most MAX senders", function()
  local r = Helpers.newRoster()
  Helpers.receive(r, "Old Timer", "H:1:black_whelp:1:0:", 0, "Peon")
  Helpers.receive(r, "Newcomer", "H:1:black_whelp:1:0:", Helpers.EXPIRY - 10, "Peon")
  local list = Helpers.list(r, Helpers.EXPIRY + 1)
  T.eq(#list, 1)
  T.eq(list[1].name, "Newcomer")
  T.eq(Helpers.get(r, "old-timer", Helpers.EXPIRY + 1), nil)
  T.ok(Helpers.get(r, "newcomer", Helpers.EXPIRY + 1) ~= nil)
  for i = 1, Helpers.MAX + 5 do
    Helpers.receive(r, "Sender" .. i, "H:1:black_whelp:1:0:", 1000 + i, "Peon")
  end
  T.eq(#Helpers.list(r, 1100), Helpers.MAX)
  T.eq(r.byName["sender1"], nil, "the oldest went first")
  T.eq(r.byName["sender6"], nil, "six arrivals past the cap evict six")
  T.ok(r.byName["sender7"] ~= nil)
  T.ok(r.byName["newcomer"] ~= nil, "a fresher record stays")
  T.ok(r.byName["sender" .. (Helpers.MAX + 5)] ~= nil)
  -- The list is in name order, so the picker is stable.
  local names = Helpers.list(r, 1100)
  for i = 2, #names do T.ok(names[i - 1].name <= names[i].name) end
end)

T.test("sanitize makes a fresh, clamped record with a clean display name", function()
  local s = Helpers.sanitize({ key = "black_whelp", level = 500, skill = -3, from = "|cff00ff00Gromm-Stonebreaker|r" })
  T.eq(s, { key = "black_whelp", level = Progression.maxLevel("black_whelp"), skill = 0, from = "Gromm Stonebreaker" })
  T.eq(Helpers.sanitize({ key = "nope" }), nil)
  T.eq(Helpers.sanitize("H:1:black_whelp:1:0:"), nil)
  T.eq(Helpers.sanitize({ key = "black_whelp", level = 2 }).from, "a guildmate")
end)

------------------------------------------------------------------------ the player's own helper

T.test("the shared helper is the leader by default, a chosen creature when set, and repair drops a lost one", function()
  local db = newDb("kobold")
  local own = Helpers.own(db.profile)
  T.eq(own.key, "kobold_geomancer")
  T.eq(own.uid, db.profile.teams[1][1])
  T.eq(own.default, true)
  -- A new leader has its awakenings locked (#54): the record says so in its extra field.
  T.eq(Helpers.encodeOwn(db.profile), "H:1:kobold_geomancer:1:0:a0")
  local whelp = give(db, "black_whelp", 9, 1)
  T.ok(Game.setSharedHelper(db, whelp))
  T.eq(Game.sharedHelper(db).key, "black_whelp")
  T.eq(Game.sharedHelper(db).default, nil)
  T.eq(Helpers.encodeOwn(db.profile), "H:1:black_whelp:9:1:a0")
  -- Fully unlocked (nil, or every awakening): an empty extra field for nil, the count otherwise.
  db.profile.collection[whelp].awoken = nil
  T.eq(Helpers.encodeOwn(db.profile), "H:1:black_whelp:9:1:")
  db.profile.collection[whelp].awoken = 0
  T.eq({ Game.setSharedHelper(db, 999) }, { false, "unknown" })
  T.ok(Game.setSharedHelper(db, nil))
  T.eq(Game.sharedHelper(db).default, true)
  db.profile.sharedHelper = whelp
  db.profile.collection[whelp] = nil
  Profile.repair(db.profile)
  T.eq(db.profile.sharedHelper, nil)
  T.eq(Helpers.own(Game.init(nil).profile), nil, "a fresh save has nothing to share yet")
end)

------------------------------------------------------------------------ a borrowed helper on a run

T.test("a run with a borrowed helper (#62): slot 5 plays, the helper is slot 6, its stats come from Content, it earns no XP", function()
  local db = newDb("murloc")
  local p = db.profile
  local fifth = give(db, "black_whelp", 3)
  p.teams[1][5] = fifth
  local run, events = Game.startRun(db, "elwynn", 11, { helper = WHELP })
  T.ok(run, events)
  T.eq(#run.team, 6)
  T.eq(run.team[5].uid, fifth, "the team's own slot 5 is on the run")
  T.eq(run.team[5].helper, nil)
  local helper = run.team[6]
  T.eq(helper.helper, true)
  T.eq(helper.uid, nil)
  T.eq(helper.key, "black_whelp")
  T.eq(helper.level, 7)
  T.eq(helper.skill, 1)
  T.eq(helper.borrowed, { from = "Gromm Stonebreaker" })
  local s = Progression.stats("black_whelp", 7)
  T.eq({ helper.hp, helper.atk, helper.rcv }, { s.hp, s.atk, s.rcv }, "stats recomputed locally")
  T.eq(helper.cdMax, Progression.cdMax(ns.Creatures.black_whelp.active, 1))
  T.eq(events[1].type, "runStart")
  T.eq(events[1].helper, { from = "Gromm Stonebreaker", key = "black_whelp", level = 7 })
  T.eq(Game.borrowedHelper(run), { from = "Gromm Stonebreaker", key = "black_whelp", level = 7, skill = 1 })
  -- Its leader skill applies like any helper's.
  local defs = ns.Skills.leaderDefs(run)
  T.eq(#defs, 2)
  T.eq(defs[2], ns.Leaders[ns.Creatures.black_whelp.leader])
  -- Finishing: the borrowed one gets nothing and nothing joins the collection; slot 5 earned run XP with the team.
  local count = 0
  for _ in pairs(p.collection) do count = count + 1 end
  local xpBefore = p.collection[fifth].xp + p.collection[fifth].level * 1000
  db.run.earned.xp = 100   -- as if floors had been cleared: an abandon pays half
  Game.abandonRun(db)
  local r = db.lastResult
  T.eq(r.helper, { from = "Gromm Stonebreaker", key = "black_whelp", level = 7, skill = 1 })
  local n = 0
  for _ in pairs(p.collection) do n = n + 1 end
  T.eq(n, count, "no new collection entry")
  T.ok(p.collection[fifth].xp + p.collection[fifth].level * 1000 > xpBefore, "slot 5 got the team's XP")
  for _, lu in ipairs(r.levelUps) do T.ok(lu.uid ~= nil) end
end)

T.test("a run without a helper has no new fields and the same team as before", function()
  local db = newDb("murloc")
  local run = Game.startRun(db, "elwynn", 11)
  for _, m in ipairs(run.team) do T.eq(m.borrowed, nil) end
  T.eq(Game.borrowedHelper(run), nil)
  Game.abandonRun(db)
  T.eq(db.lastResult.helper, nil)
  T.eq(Game.teamPreview(db).borrowed, nil)
end)

T.test("startRun refuses a bad helper, a helper on the tutorial run, and a helper with nobody to help", function()
  local db = newDb("murloc")
  local p = db.profile
  T.eq({ Game.startRun(db, "elwynn", 11, { helper = { key = "nope", level = 1 } }) }, { nil, "badHelper" })
  T.eq({ Game.startRun(db, "elwynn", 11, { helper = "H:1:black_whelp:1:0:" }) }, { nil, "badHelper" })
  T.eq(p.nextRunId, 1, "a refusal spends no run id")
  T.eq(db.run, nil)
  p.tutorial.drag = false
  T.eq({ Game.startRun(db, "elwynn", 11, { helper = WHELP }) }, { nil, "helperTutorial" })
  p.tutorial.drag = true
  -- Nobody of the player's own: the borrowed helper would have no one to help.
  local only = p.teams[1][1]
  p.teams[1] = {}
  T.eq({ Game.startRun(db, "elwynn", 11, { helper = WHELP }) }, { nil, "noTeam" })
  T.eq(p.nextRunId, 1)
  -- Only slot 5 filled (#62): slot 5 is an own slot, so its creature plays (and leads), with the helper beside it.
  p.teams[1] = { nil, nil, nil, nil, only }
  T.eq(#ns.Run.teamMembers(p, nil, Helpers.sanitize(WHELP)), 2)
  -- The helper rides in opts, so a Heroic helper run works the same way.
  p.teams[1] = { only }
  p.dungeons.elwynn.unlocked = true
  local run = Game.startRun(db, "elwynn", 11, { helper = WHELP })
  T.ok(run)
  T.eq(#run.team, 2)
  T.eq(run.team[2].borrowed.from, "Gromm Stonebreaker")
end)

T.test("preview and the Restricted medal judge the borrowed helper as part of the team", function()
  local db = newDb("murloc")
  local p = db.profile
  local fire = { key = "kobold_geomancer", level = 5, skill = 0, from = "Zug" }   -- a Fire helper
  local plain = Game.teamPreview(db)
  T.eq(plain.helper, nil)
  local pv = Game.teamPreview(db, nil, { helper = fire })
  T.eq(pv.helper, ns.Creatures.kobold_geomancer.leader)
  T.eq(pv.borrowed, { from = "Zug", key = "kobold_geomancer", level = 5 })
  T.eq(pv.helperUid, nil)
  T.eq(pv.members[#pv.members].helper, true)
  T.ok(pv.hp ~= plain.hp or pv.rcv ~= plain.rcv or #pv.members == #plain.members + 1)
  -- Elwynn's Restricted medal: no Fire creatures, helper included.
  local own = Game.restrictedCheck(db, "elwynn")
  T.eq(own.met, true)
  local withFire = Game.restrictedCheck(db, "elwynn", nil, { helper = fire })
  T.eq(withFire.met, false)
  T.eq(withFire.offenders, { "Kobold Geomancer" })
  -- And the run itself judges the same way.
  local run = Game.startRun(db, "elwynn", 11, { helper = fire })
  T.ok(run)
  T.eq(has(Progression.medalsMet("elwynn", run), "restricted"), false)
  Game.abandonRun(db)
  -- A malformed opts.helper is simply ignored in previews.
  T.eq(Game.teamPreview(db, nil, { helper = "x" }).borrowed, nil)
  T.eq(Game.restrictedCheck(db, "elwynn", nil, { helper = 5 }).met, true)
end)

T.test("Run.validate keeps a borrowed member (uid cleared) and drops a malformed marker", function()
  local db = newDb("murloc")
  local run = Game.startRun(db, "elwynn", 11, { helper = WHELP })
  T.ok(run)
  run.team[5].uid = 3   -- tampered: a borrowed member must never pay a collection entry
  T.ok(Run.validate(run))
  T.eq(run.team[5].uid, nil)
  T.eq(run.team[5].borrowed, { from = "Gromm Stonebreaker" })
  run.team[5].borrowed = "yes"
  T.ok(Run.validate(run))
  T.eq(run.team[5].borrowed, nil)
  run.team[5].borrowed = { from = 7 }
  T.ok(Run.validate(run))
  T.eq(run.team[5].borrowed, nil)
  -- A saved run with a borrowed helper resumes through Game.init and finishes with the marker intact.
  local run2 = Game.startRun(newDb("murloc"), "elwynn", 11, { helper = WHELP })
  T.ok(run2)
  local saved = ns.Util.deepCopy(db)
  saved.run = ns.Util.deepCopy(run2)
  saved.profile.claimed = {}
  local loaded = Game.init(saved)
  T.ok(loaded.run ~= nil)
  T.eq(loaded.run.team[5].borrowed.from, "Gromm Stonebreaker")
end)
