local T, ns = ...
local H = ns.Helpers
local clock = 1700000000
local record = "H:1:black_whelp:9:1:a1"

T.test("friend addresses preserve realms and reject unsafe characters", function()
  local name, key = H.friendAddress("  Gromm  Stonebreaker ", "Forever")
  T.eq(name, "Gromm Stonebreaker-Forever")
  T.eq(key, "gromm stonebreaker-forever")
  T.eq(H.friendAddress("Gromm-Elsewhere", "Forever"), "Gromm-Elsewhere")
  T.eq({ H.friendAddress("Gromm Stonebreaker", nil, "-") }, { "Gromm-Stonebreaker", "gromm-stonebreaker" })
  for _, input in ipairs({ "", " ", "Gromm-", "Gromm--Realm", "Gromm#123", "|cff111111Gromm", "Gromm\n", string.rep("a", 81) }) do
    T.eq(H.friendAddress(input, "Forever"), nil, input)
  end
end)

T.test("addon friends are account-wide, bounded and case insensitive", function()
  local db = ns.Game.init()
  T.eq(db.helperFriends, nil)
  T.ok(H.setFriend(db, "Gromm", "Forever"))
  local ok, why = H.setFriend(db, "gromm-FOREVER", "Forever")
  T.eq({ ok, why }, { false, "duplicate" })
  T.ok(H.setFriend(db, "Gromm-Elsewhere", "Forever"))
  for i = 1, H.FRIEND_MAX - 2 do
    local name = string.format("Friend%c%c", 65 + math.floor(i / 26), 65 + i % 26)
    T.ok(H.setFriend(db, name, "Forever"))
  end
  ok, why = H.setFriend(db, "Overlimit", "Forever")
  T.eq({ ok, why }, { false, "full" })
  T.eq(db.profile.helperFriends, nil)
  T.ok(H.setFriend(db, "Gromm", "Forever", true))
  T.eq(db.helperFriends["gromm-forever"], nil)
  T.eq(db.helperFriends["gromm-elsewhere"], "Gromm-Elsewhere")
end)

T.test("friend cache validates records, keeps the latest and expires after seven days", function()
  local db = ns.Game.init()
  local who = "Gromm-Forever"
  local key = who:lower()
  T.eq(db.helperCache, nil)
  for _, bad in ipairs({ "R:1", "H:2:black_whelp:9:1:", "H:1:unknown:9:1:", "H:1:black_whelp:-9:1:" }) do
    T.eq(H.cacheFriend(db, who, bad, clock), false)
  end
  T.ok(H.cacheFriend(db, who, record, clock))
  local rec, age = H.cachedFriend(db, key, clock + H.CACHE_EXPIRY - 1)
  T.eq(age, H.CACHE_EXPIRY - 1)
  T.eq(rec, { key = "black_whelp", level = 9, skill = 1, awoken = 1 })
  T.eq(H.cachedFriend(db, key, clock - 1), nil, "future cache stamp")
  T.eq(H.cachedFriend(db, key, clock + H.CACHE_EXPIRY), nil)
  T.ok(H.cacheFriend(db, who, "H:1:black_whelp:10:1:", clock + 1))
  T.eq(H.cachedFriend(db, key, clock + 1), { key = "black_whelp", level = 10, skill = 1 })
  H.pruneFriendCache(db, clock + 1 + H.CACHE_EXPIRY)
  T.eq(db.helperCache, nil)
end)

T.test("save repair keeps valid friend fields without bumping the version", function()
  local db = ns.Game.init()
  local ver = db.version
  db.helperFriends = { ["gromm-forever"] = "Gromm-Forever", wrong = "Gromm", junk = {} }
  db.helperCache = {
    ["gromm-forever"] = { name = "Gromm-Forever", text = record, at = clock, extra = "discard" },
    wrong = { name = "Other", text = record, at = clock },
    bad = { name = "Bad", text = "R:1", at = clock },
    future = { name = "Future", text = record, at = math.huge },
  }
  db = ns.Game.init(db)
  T.eq(db.version, ver)
  T.eq(db.helperFriends, { ["gromm-forever"] = "Gromm-Forever" })
  T.eq(db.helperCache, { ["gromm-forever"] = { name = "Gromm-Forever", text = record, at = clock } })
  H.forgetCachedFriend(db, "gromm-forever")
  T.eq(db.helperCache, nil)
end)

T.test("a full friend cache evicts the oldest record", function()
  local db = ns.Game.init()
  T.ok(H.cacheFriend(db, "Oldest", record, clock))
  for i = 1, H.CACHE_MAX do
    local name = string.format("Friend%c%c", 65 + math.floor(i / 26), 65 + i % 26)
    T.ok(H.cacheFriend(db, name, record, clock + i))
  end
  T.eq(db.helperCache.oldest, nil)
  T.ok(H.cachedFriend(db, "friendpk", clock + H.CACHE_MAX))
end)
