local T, ns = ...
-- #122: the addon version on the wire, and the notice that a guildmate runs a newer build. Both message formats
-- (PzlPeons helpers, PzlPeonsT tournament scores) must stay readable both ways:
--   - an old build's decoder accepts what this build sends;
--   - this build's decoder accepts what an old build sends.
-- The old decoders are frozen verbatim copies of the Core modules, never to be updated: they stand in for the builds
-- already installed. tests/fixtures/net_0_1_0: Helpers.lua and Tournament.lua at 11282c0 (0.1.0).
-- tests/fixtures/net_pre101: Tournament.lua before #101 (323ec2c^, wire version 1 only).
-- tests/fixtures/net_pre54: Helpers.lua before #54 (5c66540, no awakening part).
local Helpers, Tour = ns.Helpers, ns.Tournament

local root = (arg and arg[0] or ""):gsub("[/\\]?tests[/\\]run%.lua$", "")
if root == "" then root = "." end

-- The old modules, loaded into their own namespace that reads content (creatures, caps) from this one. Game is a
-- stub so the old Tournament.lua's Game entry point lands there.
local old = setmetatable({ Game = {} }, { __index = ns })
for _, file in ipairs({ "Helpers", "Tournament" }) do
  local chunk = assert(loadfile(root .. "/tests/fixtures/net_0_1_0/" .. file .. ".lua"))
  chunk("PuzzlesPeons", old)
end
local OldHelpers, OldTour = rawget(old, "Helpers"), rawget(old, "Tournament")

local function frozen(dir, file)
  local space = setmetatable({ Game = {} }, { __index = ns })
  assert(loadfile(root .. "/tests/fixtures/" .. dir .. "/" .. file .. ".lua"))("PuzzlesPeons", space)
  return rawget(space, file)
end
local Pre54Helpers, Pre101Tour = frozen("net_pre54", "Helpers"), frozen("net_pre101", "Tournament")
T.ok(OldHelpers ~= Helpers and OldTour ~= Tour, "the frozen modules are separate tables")

local V = "1.0.0"
local OLD_WEEK, NEW_WEEK = Tour.DRAW_FROM - 2, Tour.DRAW_FROM + 1 -- a draw 1 week and a draw 2 week

------------------------------------------------------------------------ the tag

T.test("the version tag: digits and single dots only, capped, and compared part by part", function()
  T.eq(Helpers.versionTag("1.0.0"), "1.0.0")
  T.eq(Helpers.versionTag("12"), "12")
  for _, bad in ipairs({ "@project-version@", "1.0.0-beta", "v1.0", "1..0", "1.0.", ".1", "", "1.0.0.0.0.0.0.0.0", 1, nil }) do
    T.eq(Helpers.versionTag(bad), nil, "rejects " .. tostring(bad))
  end
  T.eq(Helpers.compareVersions("1.10.0", "1.9.9"), 1)
  T.eq(Helpers.compareVersions("1.0", "1.0.0"), 0)
  T.eq(Helpers.compareVersions("1.0.0", "1.0.1"), -1)
  T.eq(Helpers.compareVersions("2", "10"), -1)
  T.eq(Helpers.compareVersions("1.0.0", "@project-version@"), nil)
end)

T.test("records carry the tag in the extra field; requests never do; no tag means the old bytes exactly", function()
  local rec = { key = "black_whelp", level = 7, skill = 1 }
  T.eq(Helpers.encode(rec), "H:1:black_whelp:7:1:")
  T.eq(Helpers.encode(rec, V), "H:1:black_whelp:7:1:v1.0.0")
  T.eq(Helpers.encode({ key = "black_whelp", level = 7, skill = 1, awoken = 1 }, V), "H:1:black_whelp:7:1:a1,v1.0.0")
  T.eq(Helpers.encode(rec, "@project-version@"), "H:1:black_whelp:7:1:", "an unpackaged build sends no tag")
  T.eq(Helpers.encodeRequest(), "R:1")
  T.eq(Tour.encodeScore(OLD_WEEK, 1888, 3), string.format("S:1:%d:1888:c3", OLD_WEEK))
  T.eq(Tour.encodeScore(OLD_WEEK, 1888, 3, V), string.format("S:1:%d:1888:c3,v1.0.0", OLD_WEEK))
  T.eq(Tour.encodeScore(NEW_WEEK, 1888, nil, V), string.format("S:2:%d:1888:v1.0.0", NEW_WEEK))
  T.eq(Tour.encodeRequest(NEW_WEEK), string.format("Q:2:%d", NEW_WEEK))
  -- The longest extras stay inside both formats' EXTRA_MAX with the longest tag.
  local long = string.rep("9", Helpers.TAG_MAX)
  local h = Helpers.encode({ key = "black_whelp", level = 7, skill = 1, awoken = 99 }, long)
  T.ok(#h:match("^H:%d+:[%l%d_]+:%d+:%d+:(.*)$") <= Helpers.EXTRA_MAX, h)
  local s = Tour.encodeScore(OLD_WEEK, 10, Tour.CHAMP_MAX, long)
  T.ok(#s:match("^S:%d+:%d+:%d+:(.*)$") <= Tour.EXTRA_MAX, s)
end)

------------------------------------------------------------------------ old decoder, new message

T.test("an old helper decoder reads a new tagged record as it reads an untagged one", function()
  for _, rec in ipairs({
    { key = "black_whelp", level = 7, skill = 1 },
    { key = "water_elemental", level = 12, skill = 0, awoken = 1 },
  }) do
    local plain, tagged = Helpers.encode(rec), Helpers.encode(rec, V)
    local k1, r1 = OldHelpers.decode(plain)
    local k2, r2 = OldHelpers.decode(tagged)
    T.eq(k2, "record", tagged)
    T.eq(r2, r1, "same record as without the tag: " .. tagged)
    -- And the old roster files it.
    local roster = OldHelpers.newRoster()
    T.eq((OldHelpers.receive(roster, "Gromm Stonebreaker", tagged, 100, "Alice Peon")), "record")
  end
  -- The tag never shadows the awakening count, whatever its digits ("v12" is not "a12").
  local _, r = OldHelpers.decode(Helpers.encode({ key = "water_elemental", level = 12, skill = 0, awoken = 1 }, "12"))
  T.eq(r.awoken, 1)
  -- The old friend cache keeps a tagged record.
  local db = { }
  T.eq(OldHelpers.cacheFriend(db, "Brynn Stone-Realm", Helpers.encode({ key = "black_whelp", level = 9, skill = 0 }, V), 1000), true)
  T.ok(db.helperCache ~= nil)
end)

T.test("an old tournament decoder reads a new tagged score as it reads an untagged one", function()
  for _, w in ipairs({ OLD_WEEK, NEW_WEEK }) do
    for _, champ in ipairs({ 0, 3 }) do
      local kind, msg = OldTour.decode(Tour.encodeScore(w, 1888, champ, V))
      T.eq({ kind, msg }, { OldTour.decode(Tour.encodeScore(w, 1888, champ)) })
      T.eq(kind, "score")
      T.eq(msg.champ, champ > 0 and champ or nil)
    end
  end
end)

T.test("older builds (before #54, before #101) read a tagged record and a tagged draw 1 score too", function()
  local rec = { key = "black_whelp", level = 7, skill = 1 }
  local kind, r = Pre54Helpers.decode(Helpers.encode(rec, V))
  T.eq(kind, "record")
  T.eq({ r.key, r.level, r.skill }, { "black_whelp", 7, 1 })
  T.eq(Pre54Helpers.decode(Helpers.encode({ key = "water_elemental", level = 12, skill = 0, awoken = 1 }, V)), "record")
  T.eq(Pre54Helpers.decode(Helpers.encodeRequest()), "request")
  T.eq(Pre101Tour.VERSION, 1)
  T.eq({ Pre101Tour.decode(Tour.encodeScore(OLD_WEEK, 1888, 3, V)) }, { "score", { week = OLD_WEEK, score = 1888, champ = 3 } })
  T.eq(Pre101Tour.decode(Tour.encodeRequest(OLD_WEEK)), "request")
  -- A draw 2 week stays apart, as before the tag.
  T.eq({ Pre101Tour.decode(Tour.encodeScore(NEW_WEEK, 1888, nil, V)) }, { nil, "version" })
  -- And this build reads theirs.
  T.eq({ Tour.decode(Pre101Tour.encodeScore(OLD_WEEK, 1888, 3)) }, { "score", { week = OLD_WEEK, score = 1888, champ = 3 } })
  T.eq(Helpers.decode(Pre54Helpers.encode(rec)), "record")
end)

T.test("old decoders read this build's requests (bare, unchanged), and would drop a tagged one", function()
  T.eq(OldHelpers.decode(Helpers.encodeRequest()), "request")
  T.eq(OldTour.decode(Tour.encodeRequest(NEW_WEEK)), "request")
  -- Why the tag is on records only: the frozen decoders refuse anything after a request's version or week.
  T.eq({ OldHelpers.decode("R:1:v1.0.0") }, { nil, "malformed" })
  T.eq({ OldTour.decode(string.format("Q:2:%d:v1.0.0", NEW_WEEK)) }, { nil, "malformed" })
end)

T.test("the wire versions are unchanged: an old build and this one still keep separate boards from DRAW_FROM", function()
  T.eq(Helpers.VERSION, OldHelpers.VERSION)
  T.eq(Tour.VERSION, OldTour.VERSION)
  local oldText = OldTour.encodeScore(NEW_WEEK, 1800) -- what a build without the blocks sends
  T.eq(Tour.wireVersion(NEW_WEEK), 2)
  T.eq(OldTour.wireVersion(NEW_WEEK), Tour.wireVersion(NEW_WEEK), "0.1.0 already has the blocks")
  T.eq({ Tour.decode("S:1:" .. NEW_WEEK .. ":1800:") }, { nil, "version" }, "a pre-blocks score about a draw 2 week")
  T.eq(OldTour.decode(Tour.encodeScore(NEW_WEEK, 1800, nil, V)), "score")
  T.eq(Tour.decode(oldText), "score")
end)

------------------------------------------------------------------------ new decoder, old message

T.test("this build reads every message an old build sends", function()
  local recs = {
    { key = "black_whelp", level = 7, skill = 1 },
    { key = "water_elemental", level = 12, skill = 0, awoken = 1 },
  }
  for _, rec in ipairs(recs) do
    local text = OldHelpers.encode(rec)
    T.eq({ Helpers.decode(text) }, { OldHelpers.decode(text) }, text)
    T.eq(Helpers.newerSender(text, nil, V), false, "an old record is not a newer build")
  end
  T.eq(Helpers.decode(OldHelpers.encodeRequest()), "request")
  for _, w in ipairs({ OLD_WEEK, NEW_WEEK }) do
    local text = OldTour.encodeScore(w, 1888, 3)
    T.eq({ Tour.decode(text) }, { OldTour.decode(text) }, text)
    T.eq(Tour.decode(OldTour.encodeRequest(w)), "request")
    T.eq(Tour.newerSender(text, V), false)
  end
end)

------------------------------------------------------------------------ the notice's rule

T.test("newer sender: a higher wire version or tag, or an unknown creature from a build not older", function()
  -- A record this build reads, from a newer build.
  T.eq({ Helpers.newerSender("H:1:black_whelp:7:1:v1.1.0", nil, V) }, { true, "1.1.0" })
  T.eq({ Helpers.newerSender("H:1:black_whelp:7:1:a2,v1.0.0", nil, V) }, { false })
  T.eq({ Helpers.newerSender("H:1:black_whelp:7:1:v0.9", nil, V) }, { false })
  -- A wire version past ours: newer, with the tag when the text has one, even in a format this build cannot read.
  T.eq({ Helpers.newerSender("H:2:black_whelp:7:1:v1.4.0", "version", V) }, { true, "1.4.0" })
  T.eq({ Helpers.newerSender("H:2:something:else", "version", V) }, { true })
  T.eq({ Helpers.newerSender("R:2", "version", V) }, { true })
  T.eq({ Helpers.newerSender("H:0:black_whelp:7:1:v9.0", "version", V) }, { false }, "a lower wire version is older")
  -- A creature this build lacks.
  T.eq({ Helpers.newerSender("H:1:dragon_of_doom:1:0:", "unknownCreature", V) }, { true })
  T.eq({ Helpers.newerSender("H:1:dragon_of_doom:1:0:v1.2", "unknownCreature", V) }, { true, "1.2" })
  T.eq({ Helpers.newerSender("H:1:dragon_of_doom:1:0:v1.0.0", "unknownCreature", V) }, { false }, "same build: a bad record")
  T.eq({ Helpers.newerSender("H:1:dragon_of_doom:1:0:", "unknownCreature", nil) }, { true })
  -- Without our own version, tags are not compared.
  T.eq({ Helpers.newerSender("H:1:black_whelp:7:1:v9.9", nil, nil) }, { false })
  -- A tag that is not a version is ignored; garbage says nothing.
  T.eq({ Helpers.newerSender("H:1:black_whelp:7:1:v1.0-|cff", "malformed", V) }, { false })
  T.eq({ Helpers.newerSender("garbage", "malformed", V) }, { false })
  T.eq({ Helpers.newerSender(nil, "notString", V) }, { false })

  T.eq({ Tour.newerSender(string.format("S:3:%d:100:", NEW_WEEK), V) }, { true })
  T.eq({ Tour.newerSender(string.format("S:2:%d:100:v1.1", NEW_WEEK), V) }, { true, "1.1" })
  T.eq({ Tour.newerSender(string.format("S:1:%d:100:v1.1", OLD_WEEK), V) }, { true, "1.1" }, "draw 1 weeks keep wire 1")
  T.eq({ Tour.newerSender(string.format("S:1:%d:100:", NEW_WEEK), V) }, { false }, "a pre-blocks build is older")
  T.eq({ Tour.newerSender(string.format("Q:2:%d", NEW_WEEK), V) }, { false })
  T.eq({ Tour.newerSender(string.format("Q:3:%d", NEW_WEEK), V) }, { true })
end)

T.test("decode's results are unchanged by the tag (the notice reads the text separately)", function()
  T.eq({ Helpers.decode("H:1:black_whelp:7:1:v1.0.0") }, { Helpers.decode("H:1:black_whelp:7:1:") })
  T.eq({ Helpers.decode("H:2:black_whelp:7:1:v1.0.0") }, { nil, "version" })
  T.eq({ Tour.decode(string.format("S:2:%d:100:v1.0.0", NEW_WEEK)) }, { Tour.decode(string.format("S:2:%d:100:", NEW_WEEK)) })
  -- The friend cache stores the record untagged (re-encoded), as before.
  local db = {}
  T.eq(Helpers.cacheFriend(db, "Brynn Stone-Realm", "H:1:black_whelp:9:0:v1.0.0", 1000), true)
  T.eq(db.helperCache["brynn stone-realm"].text, "H:1:black_whelp:9:0:")
end)
