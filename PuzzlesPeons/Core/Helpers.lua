local ADDON, ns = ...
-- Helpers (#39, #61): the wire format, guild roster, saved friends, cache and the player's shared creature.
-- The transport validates messages here and reads back the records. All clocks come from the caller.
--
-- Trust: every field of a received message is untrusted. A record is accepted only when its version matches,
-- its creature key is one this build knows, and its numbers parse within short digit bounds; level and skill
-- level are clamped to that creature's caps and every stat is recomputed locally from Content (Run.member).
-- The sender's name is kept only as display text (colour codes stripped, length capped). Oversized,
-- malformed, own and too-frequent messages are dropped with a reason.

local Helpers = {}
ns.Helpers = Helpers

local floor = math.floor

Helpers.PREFIX = "PzlPeons"      -- addon message prefix (at most 16 characters)
Helpers.VERSION = 1              -- wire version; a different one is dropped
Helpers.MAX_LEN = 240            -- longest message accepted or sent (the client cap is 255)
Helpers.RATE = 1                 -- seconds between messages read from one sender
Helpers.EXPIRY = 30 * 60         -- seconds a helper stays listed without a fresh record
Helpers.MAX = 40                 -- helpers kept; the oldest goes when a new sender arrives past this
Helpers.NAME_MAX = 28            -- display name length cap
Helpers.EXTRA_MAX = 40           -- the trailing field: the awakening count (#54), "a<n>"; empty = all unlocked
Helpers.FRIEND_MAX = 200
Helpers.FRIEND_NAME_MAX = 80
Helpers.CACHE_MAX = 2 * Helpers.FRIEND_MAX
Helpers.CACHE_EXPIRY = 7 * 24 * 60 * 60

local function creature(key) return ns.Creatures and ns.Creatures[key] end

-- Level and skill level clamped to a creature's caps, and the awakening count (#54) to its list (nil = all
-- unlocked, which is what an older peer's record means). nil for an unknown creature.
local function clampRecord(key, level, skill, awoken)
  local c = creature(key)
  if not c then return nil end
  local P = ns.Progression
  local maxLevel = P and P.maxLevel(key) or (c.maxLevel or 1)
  local skillCap = P and P.skillCap and P.skillCap(key) or 0
  level = tonumber(level) or 1
  skill = tonumber(skill) or 0
  if level ~= level or level < 1 then level = 1 end
  if level > maxLevel then level = maxLevel end
  if skill ~= skill or skill < 0 then skill = 0 end
  if skill > skillCap then skill = skillCap end
  local r = { key = key, level = floor(level), skill = floor(skill), awoken = awoken }
  if ns.Awoken then ns.Awoken.repair(r) else r.awoken = nil end
  return r
end
Helpers.clamp = clampRecord

------------------------------------------------------------------------ names

-- Strips colour and texture codes and every "|" from a name, trims it, and caps its length. nil when
-- nothing is left.
local function cleanName(name)
  if type(name) ~= "string" then return nil end
  name = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|", "")
  name = name:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
  if name == "" then return nil end
  if #name > Helpers.NAME_MAX then name = name:sub(1, Helpers.NAME_MAX) end
  return name
end

-- The key a sender is filed under: lower case, spaces as "-" (WoW Forever writes "First Surname" in the
-- game and "First-Surname" in addon messages). nil for an unusable name.
function Helpers.normName(name)
  local n = cleanName(name)
  if not n then return nil end
  return (n:gsub(" ", "-"):lower())
end

-- What the player sees: the cleaned name with "-" shown as a space.
function Helpers.displayName(name)
  local n = cleanName(name)
  if not n then return nil end
  return (n:gsub("%-", " "))
end

------------------------------------------------------------------------ wire format

------------------------------------------------------------------------ the addon version on the wire (#122)

-- Records (H and the tournament's S) carry the sender's addon version as an extra part "v<version>", which every
-- build's decoder ignores (an unknown extra part). Requests (R, Q) stay bare: every build's decoder drops a request
-- with anything after it as malformed. The wire versions are unchanged; the tag only lets a build tell its player
-- that a guildmate runs a newer one.
Helpers.TAG_MAX = 16

-- An addon version fit for the wire: digits and single dots ("1.0.0"), at most TAG_MAX characters. nil for
-- anything else (an unpackaged "@project-version@", "1.0.0-beta"), so a record never carries a character the
-- extra field's pattern would refuse.
function Helpers.versionTag(v)
  if type(v) ~= "string" or #v > Helpers.TAG_MAX then return nil end
  if not v:match("^%d+[%d%.]*$") or v:find("..", 1, true) or v:sub(-1) == "." then return nil end
  return v
end

-- -1, 0 or 1 as version a is older than, the same as or newer than b ("1.10" > "1.9"; missing parts count as 0).
-- nil when either is not a version tag.
function Helpers.compareVersions(a, b)
  a, b = Helpers.versionTag(a), Helpers.versionTag(b)
  if not a or not b then return nil end
  local pa, pb = {}, {}
  for n in a:gmatch("%d+") do pa[#pa + 1] = tonumber(n) end
  for n in b:gmatch("%d+") do pb[#pb + 1] = tonumber(n) end
  for i = 1, math.max(#pa, #pb) do
    local x, y = pa[i] or 0, pb[i] or 0
    if x ~= y then return x < y and -1 or 1 end
  end
  return 0
end

-- The comma-separated extra parts, with the version tag added. nil when the tag is unusable.
local function withTag(extra, addon)
  local tag = Helpers.versionTag(addon)
  if not tag then return extra end
  return extra ~= "" and (extra .. ",v" .. tag) or ("v" .. tag)
end
Helpers.withTag = withTag

-- What any message on either prefix says about its sender's build: its wire version and its version tag (a
-- "v<version>" part anywhere after the version, nil when there is none). Read from the raw text, so it works on a
-- message this build cannot otherwise read. nil when the text has no kind and version.
function Helpers.peerVersion(text)
  if type(text) ~= "string" or #text > Helpers.MAX_LEN then return nil end
  local wire, rest = text:match("^%u:(%d%d?%d?)(.*)$")
  if not wire then return nil end
  local tag
  for part in rest:gmatch("[^:,]+") do
    local v = part:match("^v([%d%.]+)$")
    if v and Helpers.versionTag(v) then tag = v end
  end
  return tonumber(wire), tag
end

-- After Helpers.decode(text) gave `reason` (nil for a message it read): true, and the sender's version tag when it
-- sends one, when the message shows its sender runs a newer build than this one. That is a wire version past
-- Helpers.VERSION, a tag past `mine`, or a creature this build lacks (unknownCreature) from a sender whose tag is not
-- older or the same. A lower wire version is an older build, whatever it says. mine: this build's tag (nil: tags are
-- not compared).
function Helpers.newerSender(text, reason, mine)
  local wire, tag = Helpers.peerVersion(text)
  if not wire or wire < Helpers.VERSION then return false end
  if wire > Helpers.VERSION then return true, tag end
  local cmp = tag and mine and Helpers.compareVersions(tag, mine) or nil
  if cmp == 1 then return true, tag end
  if reason == "unknownCreature" and not cmp then return true, tag end
  return false
end

-- "H:<version>:<creatureKey>:<level>:<skill>:<extra>". extra is the awakening count (#54): "a3" = the first
-- three are unlocked; empty = all of them (a creature fully unlocked, or a record from before #54). #122: `addon`
-- (optional) adds the sender's version tag, "v1.0.0".
function Helpers.encode(record, addon)
  if type(record) ~= "table" or not creature(record.key) then return nil end
  local r = clampRecord(record.key, record.level, record.skill, record.awoken)
  local extra = withTag(r.awoken ~= nil and string.format("a%d", r.awoken) or "", addon)
  return string.format("H:%d:%s:%d:%d:%s", Helpers.VERSION, r.key, r.level, r.skill, extra)
end

-- The awakening count in a record's extra field: "a<digits>" anywhere in its comma-separated parts. nil (all
-- unlocked) when there is none. Unknown parts (a newer build's) are ignored.
local function readExtra(extra)
  for part in (extra or ""):gmatch("[^,]+") do
    local n = part:match("^a(%d%d?)$")
    if n then return tonumber(n) end
  end
  return nil
end

-- "R:<version>": please send your helper. It never carries the version tag (#122): older builds drop a request with
-- anything after its version.
function Helpers.encodeRequest()
  return string.format("R:%d", Helpers.VERSION)
end

-- Reads one message. Returns "record", { key, level, skill, awoken }  |  "request"  |  nil, reason.
-- Reasons: notString, tooLong, malformed, version, unknownCreature.
function Helpers.decode(text)
  if type(text) ~= "string" then return nil, "notString" end
  if #text > Helpers.MAX_LEN then return nil, "tooLong" end
  local kind, ver, rest = text:match("^([HR]):(%d%d?%d?)(.*)$")
  if not kind then return nil, "malformed" end
  if tonumber(ver) ~= Helpers.VERSION then return nil, "version" end
  if kind == "R" then
    if rest ~= "" then return nil, "malformed" end
    return "request"
  end
  local key, level, skill, extra = rest:match("^:([%l%d_]+):(%d%d?%d?):(%d%d?):?([%w_,%.%-]*)$")
  if not key or #key > 40 or #extra > Helpers.EXTRA_MAX then return nil, "malformed" end
  local r = clampRecord(key, level, skill, readExtra(extra))
  if not r then return nil, "unknownCreature" end
  return "record", r
end

-- A record from any source (the roster, a saved pick) made safe for Game.startRun: a fresh table with a
-- known creature, clamped numbers and a clean display name. nil when it cannot be used.
function Helpers.sanitize(record)
  if type(record) ~= "table" then return nil end
  local r = clampRecord(record.key, record.level, record.skill, record.awoken)
  if not r then return nil end
  r.from = Helpers.displayName(record.from) or "a guildmate"
  return r
end

------------------------------------------------------------------------ account-wide friends and their cache

-- Address validation is separate from display cleaning. Preserve the full name and realm and reject
-- markup, control characters and separators that cannot occur in a character address.
function Helpers.friendAddress(name, realm, surnameSeparator)
  if type(name) ~= "string" or #name > Helpers.FRIEND_NAME_MAX then return nil end
  name = name:gsub("^ +", ""):gsub(" +$", ""):gsub(" +", " ")
  if not name:match("^[%a\128-\255][%a\128-\255 '%-]*$") or name:match("[- ']$") or name:find("--", 1, true) then
    return nil
  end
  if surnameSeparator then
    name = name:gsub("[ %-]", surnameSeparator)
  elseif realm and not name:find("-", 1, true) then
    return Helpers.friendAddress(name .. "-" .. realm)
  end
  return name, name:lower()
end

function Helpers.setFriend(db, name, realm, remove, surnameSeparator)
  local target, key = Helpers.friendAddress(name, realm, surnameSeparator)
  if not key then return false, "name" end
  local list = db.helperFriends or {}
  if remove then
    list[key] = nil
  else
    if list[key] then return false, "duplicate" end
    local n = 0
    for _ in pairs(list) do n = n + 1 end
    if n >= Helpers.FRIEND_MAX then return false, "full" end
    list[key] = target
  end
  db.helperFriends = next(list) and list or nil
  return true
end

local function cacheEntry(entry, clock)
  if type(entry) ~= "table" then return nil end
  local name, key = Helpers.friendAddress(entry.name)
  local at = entry.at
  if not key or type(at) ~= "number" or at ~= floor(at) or at <= 0 or at == math.huge then return nil end
  if clock and (at > clock or clock - at >= Helpers.CACHE_EXPIRY) then return nil end
  local kind, rec = Helpers.decode(entry.text)
  if kind ~= "record" then return nil end
  return key, { name = name, text = Helpers.encode(rec), at = at }, rec
end

function Helpers.repairFriends(db)
  local list, keys = {}, {}
  if type(db.helperFriends) == "table" then
    for key, value in pairs(db.helperFriends) do
      local name, norm = Helpers.friendAddress(value)
      if norm and key == norm then list[key], keys[#keys + 1] = name, key end
    end
  end
  table.sort(keys)
  for i = Helpers.FRIEND_MAX + 1, #keys do list[keys[i]] = nil end
  db.helperFriends = next(list) and list or nil

  local cache, entries = {}, {}
  if type(db.helperCache) == "table" then
    for key, value in pairs(db.helperCache) do
      local norm, entry = cacheEntry(value)
      if norm and key == norm then entries[#entries + 1] = entry end
    end
  end
  table.sort(entries, function(a, b)
    if a.at ~= b.at then return a.at > b.at end
    return a.name < b.name
  end)
  for i = 1, math.min(#entries, Helpers.CACHE_MAX) do
    local entry = entries[i]
    cache[entry.name:lower()] = entry
  end
  db.helperCache = next(cache) and cache or nil
end

function Helpers.pruneFriendCache(db, clock)
  if not db.helperCache then return end
  for key, entry in pairs(db.helperCache) do
    if entry.at > clock or clock - entry.at >= Helpers.CACHE_EXPIRY then db.helperCache[key] = nil end
  end
  if not next(db.helperCache) then db.helperCache = nil end
end

function Helpers.cacheFriend(db, name, text, clock)
  local key, entry = cacheEntry({ name = name, text = text, at = clock }, clock)
  if not key then return false end
  Helpers.pruneFriendCache(db, clock)
  local cache = db.helperCache or {}
  if not cache[key] then
    local count, oldest = 0, nil
    for k, value in pairs(cache) do
      count = count + 1
      if not oldest or value.at < cache[oldest].at or (value.at == cache[oldest].at and k < oldest) then oldest = k end
    end
    if count >= Helpers.CACHE_MAX then cache[oldest] = nil end
  end
  cache[key], db.helperCache = entry, cache
  return true
end

function Helpers.cachedFriend(db, key, clock)
  local entry = db.helperCache and db.helperCache[key]
  local _, valid, rec = cacheEntry(entry, clock)
  if valid then return rec, clock - valid.at end
end

function Helpers.forgetCachedFriend(db, key)
  if not db.helperCache then return end
  db.helperCache[key] = nil
  if not next(db.helperCache) then db.helperCache = nil end
end

------------------------------------------------------------------------ the roster

-- { byName = { [norm] = { norm, name, key, level, skill, awoken, at } }, seen = { [norm] = time } }
function Helpers.newRoster()
  return { byName = {}, seen = {} }
end

local function count(roster)
  local n = 0
  for _ in pairs(roster.byName) do n = n + 1 end
  return n
end

local function evictOldest(roster)
  local oldest, when = nil, math.huge
  for norm, rec in pairs(roster.byName) do
    if rec.at < when then oldest, when = norm, rec.at end
  end
  if oldest then roster.byName[oldest] = nil end
end

-- Files one received message. `now` is the receiver's clock (seconds), `me` the receiving player's name (or a
-- list of its spellings: the name and name-realm).
-- Returns "record", rec  |  "request", norm  |  nil, reason.
-- Reasons: badSender, self, rateLimited, plus Helpers.decode's.
function Helpers.receive(roster, sender, text, now, me)
  local norm = Helpers.normName(sender)
  if not norm then return nil, "badSender" end
  if type(me) == "table" then
    for _, mine in ipairs(me) do
      if norm == Helpers.normName(mine) then return nil, "self" end
    end
  elseif me ~= nil and norm == Helpers.normName(me) then return nil, "self" end
  now = tonumber(now) or 0
  local last = roster.seen[norm]
  if last and now - last < Helpers.RATE then return nil, "rateLimited" end
  roster.seen[norm] = now
  local kind, r = Helpers.decode(text)
  if not kind then return nil, r end
  if kind == "request" then return "request", norm end
  local rec = roster.byName[norm]
  if not rec then
    if count(roster) >= Helpers.MAX then evictOldest(roster) end
    rec = { norm = norm }
    roster.byName[norm] = rec
  end
  rec.name = Helpers.displayName(sender) or norm
  -- awoken is set every time, so a fresh record with an empty extra field (all unlocked) replaces an older count.
  rec.key, rec.level, rec.skill, rec.awoken, rec.at = r.key, r.level, r.skill, r.awoken, now
  return "record", rec
end

-- Drops helpers whose record is older than EXPIRY (and forgets their rate-limit stamps).
function Helpers.prune(roster, now)
  now = tonumber(now) or 0
  for norm, rec in pairs(roster.byName) do
    if now - (rec.at or 0) > Helpers.EXPIRY then roster.byName[norm] = nil end
  end
  for norm, t in pairs(roster.seen) do
    if now - t > Helpers.EXPIRY then roster.seen[norm] = nil end
  end
end

-- One helper by its sender key, after pruning. nil when gone.
function Helpers.get(roster, norm, now)
  Helpers.prune(roster, now)
  return norm and roster.byName[norm] or nil
end

-- Every current helper in name order (a stable list for the picker).
function Helpers.list(roster, now)
  Helpers.prune(roster, now)
  local out = {}
  for _, rec in pairs(roster.byName) do out[#out + 1] = rec end
  table.sort(out, function(a, b)
    if a.name ~= b.name then return a.name < b.name end
    return a.norm < b.norm
  end)
  return out
end

------------------------------------------------------------------------ the player's own helper

-- The creature this player shares: profile.sharedHelper when it is still owned, else the active team's
-- leader. { uid, key, level, skill, awoken, default = true|nil } or nil (nothing to share yet).
function Helpers.own(profile)
  if type(profile) ~= "table" or type(profile.collection) ~= "table" then return nil end
  local function entry(uid)
    local e = uid and profile.collection[uid]
    return (e and creature(e.key)) and e or nil
  end
  local e = entry(profile.sharedHelper)
  local default = nil
  if not e then
    local team = type(profile.teams) == "table" and profile.teams[profile.activeTeam or 1] or nil
    e = type(team) == "table" and entry(team[1]) or nil
    default = true
  end
  if not e then return nil end
  local r = clampRecord(e.key, e.level, e.skill, e.awoken)
  r.uid, r.default = e.uid, default
  return r
end

-- The message this player broadcasts, or nil with nothing to share. addon: this build's version (#122), optional.
function Helpers.encodeOwn(profile, addon)
  local own = Helpers.own(profile)
  return own and Helpers.encode(own, addon) or nil
end
