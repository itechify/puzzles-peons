local ADDON, ns = ...
-- Helper transport (#39, #61). It broadcasts the player's shared helper on GUILD (at login, when it changes, and when a
-- guildmate asks), files every received message through the pure Core/Helpers roster, and keeps the helper
-- the player picked for the next run. Game state is never touched here: Home reads Net.Picked() and passes
-- it to Game.startRun.
--
-- Sending rules: never in combat (tracked from the REGEN events, and InCombatLockdown is asked too), never
-- while chat messaging is locked down, at most one send every SEND_GAP seconds whatever asks, one pending
-- record and one pending request at a time (the latest wins), throttled sends (results 3 and 8) retried up
-- to MAX_TRIES times, hard refusals (not in a guild, lockdown) dropped and remembered for the status line.
-- WHISPER uses the same wire format and send gap. Both incoming and queued outgoing whispers require a
-- current WoW or Puzzles friend. Guild traffic keeps its own queue, roster and send diagnostics.
--
--   Net.Available()           the client has the API
--   Net.Me()                  this player's name as the guild sees it (display form)
--   Net.List() / Net.Count()  online friends, cached friends, then guildmates
--   Net.Pick(norm) / Net.Picked() / Net.ClearPick()   the helper for the next run (nil = the player's own)
--   Net.Sync(force, delay)    broadcast the player's own helper when it changed (force: even unchanged)
--   Net.Request()             ask friends and the guild for helpers (once per REQUEST_GAP)
--   Net.Status()              { available, registered, inGuild, lastResult, sent, received, dropped }
--   Net.OnChange(fn)          fn() after the roster changed (coalesced to one call per frame batch)
--
-- #122: records go out tagged with this build's version (Helpers.encode's "v" part; requests stay bare). A message that
-- shows a newer build (Helpers.newerSender) prints one chat line a session, shared with the tournament's transport.

local Net = {}
ns.HelperNet = Net

local Helpers = ns.Helpers
local PREFIX = Helpers and Helpers.PREFIX or "PzlPeons"

Net.SEND_GAP = 5          -- seconds between any two sends
Net.LOGIN_DELAY = 6       -- seconds after login before the first broadcast
Net.REPLY_DELAY = 2       -- seconds before answering a request (plus a little jitter by name)
Net.RETRY = 1             -- seconds before retrying a throttled send
Net.MAX_TRIES = 5
Net.REQUEST_GAP = 30      -- seconds between two requests of ours
Net.NOTIFY_DELAY = 0.3    -- roster changes are reported to the UI in batches
Net.KEEPALIVE = 10 * 60   -- seconds between re-sends of an unchanged share (well under Helpers.EXPIRY)
Net.FRIEND_GAP = 30      -- seconds between requests to, or replies to, the same friend

local RESULT_NAMES = { [0] = "Success", "InvalidPrefix", "InvalidMessage", "AddonMessageThrottle", "InvalidChatType",
  "NotInGroup", "TargetRequired", "InvalidChannel", "ChannelThrottle", "GeneralError", "NotInGuild",
  "AddOnMessageLockdown", "TargetOffline" }

local roster = Helpers and Helpers.newRoster() or { byName = {}, seen = {} }
local S = {
  registered = false, me = nil, inCombat = false,
  pendingRecord = nil, pendingRequest = false, tries = 0, scheduled = false,
  lastSent = -math.huge, lastText = nil, lastRequest = -math.huge, lastResult = nil, lastError = nil,
  sent = 0, received = 0, dropped = {}, picked = nil, listeners = {}, notifyDue = false,
  wowFriends = {}, heard = {}, asked = {}, replied = {}, friendSeen = {}, whispers = {}, whisperKeys = {},
}
Net._state = function() return S end
Net._roster = function() return roster end

local function now() return GetTime and GetTime() or 0 end
local function secret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local notify

------------------------------------------------------------------------ #122: this build's version and the newer-build notice

local versionRead, versionTag = false, nil

-- This build's version as a wire tag ("1.0.0"), or nil when the toc's is unreadable or not digits and dots.
local function myVersion()
  if not versionRead then
    versionRead = true
    local getter = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if getter then
      local ok, v = pcall(getter, ADDON, "Version")
      -- A packager may write "v1.0.0"; the tag is the bare number.
      if ok and not secret(v) and type(v) == "string" then versionTag = Helpers.versionTag((v:gsub("^v", ""))) end
    end
  end
  return versionTag
end
Net.Version = myVersion

-- Once a session: a chat line that someone runs a newer build. tag: their version when they sent one (checked by
-- Helpers.versionTag: digits and dots only); whisper: the message came from a friend, not the guild.
local function noticeNewer(newer, tag, whisper)
  if not newer or S.newerNoticed then return end
  S.newerNoticed = true
  S.newerVersion = Helpers.versionTag(tag)
  local who = whisper and "A friend" or "A guildmate"
  local name = "|cffffd100Puzzles & Peons|r"
  local text = S.newerVersion and string.format("%s runs a newer %s (%s). Update to see their helpers and scores.", who, name,
    S.newerVersion) or string.format("%s runs a newer %s. Update to see their helpers and scores.", who, name)
  if print then print(text) end
end
Net._noticeNewer = noticeNewer

-- Drop reasons decided before the text is read (who sent it, how often): these say nothing about the sender's build.
local SENDER_GATES = { badSender = true, self = true, rateLimited = true, notFriend = true }

local function serverNow()
  local t = GetServerTime and GetServerTime()
  if not secret(t) and type(t) == "number" and t > 0 then return math.floor(t) end
end

function Net.Available()
  local c = C_ChatInfo
  return Helpers ~= nil and type(c) == "table" and type(c.SendAddonMessage) == "function"
    and type(c.RegisterAddonMessagePrefix) == "function"
end

function Net.ResultName(code)
  return RESULT_NAMES[code] or tostring(code)
end

local function address(name)
  return Helpers.friendAddress(name, S.realm, S.surnameSeparator)
end

-- Keep the player's accepted self spellings out of both rosters.
local function readMe()
  local name, realm
  if UnitFullName then
    local ok, n, r = pcall(UnitFullName, "player")
    if ok and type(n) == "string" and not secret(n) then name = n end
    if ok and type(r) == "string" and not secret(r) and r ~= "" then realm = r end
  end
  if not name and UnitName then
    local ok, n = pcall(UnitName, "player")
    if ok and type(n) == "string" and not secret(n) then name = n end
  end
  if not realm and GetNormalizedRealmName then
    local ok, r = pcall(GetNormalizedRealmName)
    if ok and not secret(r) and type(r) == "string" and r ~= "" then realm = r end
  end
  if RegionalUniqueNamesEnabled then
    local ok, regional = pcall(RegionalUniqueNamesEnabled)
    if ok and not secret(regional) and regional == true then
      local separators = Constants and Constants.CharacterNameSeparatorConsts
      local sep = separators and separators.CHARACTERNAME_SURNAME_SEPARATOR
      S.surnameSeparator = not secret(sep) and sep == " " and " " or "-"
    end
  end
  S.realm = not S.surnameSeparator and realm and realm:gsub("[%s%-]", "") or nil
  local _, meKey = address(name)
  S.meKey = meKey
  S.meNames = name and { name, realm and (name .. "-" .. realm:gsub("[%s%-]", "")) or nil } or nil
  return name
end

local function friendTarget(key)
  if not key or key == S.meKey then return nil end
  local wow = S.wowFriends[key]
  local db = ns.db
  local custom = db and db.helperFriends and db.helperFriends[key]
  if wow then return wow.target, wow.connected end
  return custom
end

function Net.ReadWowFriends()
  local c = C_FriendList
  if not (c and c.GetNumFriends and c.GetFriendInfoByIndex) then return nil end
  local ok, count = pcall(c.GetNumFriends)
  if not ok or secret(count) or type(count) ~= "number" or not (count >= 0) then return nil end
  local list = {}
  for i = 1, math.min(count, Helpers.FRIEND_MAX) do
    local read, info = pcall(c.GetFriendInfoByIndex, i)
    if read and not secret(info) and type(info) == "table" then
      local name, connected = info.name, info.connected
      if not secret(name) and not secret(connected) then
        local target, key = address(name)
        if key then
          list[key] = { target = S.surnameSeparator and target or Helpers.friendAddress(name), connected = connected == true }
        end
      end
    end
  end
  return list, count
end

function Net.Me()
  if not S.me then S.me = readMe() end
  return S.me and Helpers.displayName(S.me) or nil
end

------------------------------------------------------------------------ sending

local flush

local function schedule(delay)
  if S.scheduled then return end
  if not (C_Timer and C_Timer.After) then return end
  S.scheduled = true
  C_Timer.After(delay or 0, function()
    S.scheduled = false
    local ok, err = pcall(flush)
    if not ok then S.lastError = tostring(err) end
  end)
end

-- One send. Returns true (sent), nil (deferred: combat, lockdown, throttle) or false (refused).
local function trySend(text, target)
  if S.inCombat or (InCombatLockdown and InCombatLockdown()) then return nil, "combat" end
  local c = C_ChatInfo
  if c.InChatMessagingLockdown then
    local ok, locked = pcall(c.InChatMessagingLockdown)
    if ok and locked then return nil, "lockdown" end
  end
  local ok, res = pcall(c.SendAddonMessage, PREFIX, text, target and "WHISPER" or "GUILD", target)
  if not ok then
    S.lastError = tostring(res)
    return false, "error"
  end
  if target then S.lastWhisperResult = res else S.lastResult = res end
  if res == 3 or res == 8 then return nil, "throttled" end
  if res == nil or res == true or res == 0 then
    S.lastSent = now()
    S.sent = S.sent + 1
    return true
  end
  return false, Net.ResultName(res)
end

local function queueWhisper(key, reply)
  local id = (reply and "H:" or "R:") .. key
  if S.whisperKeys[id] then return end
  local job = { key = key, reply = reply, id = id, tries = 0 }
  S.whisperKeys[id] = true
  S.whispers[#S.whispers + 1] = job
  schedule(0)
end

local function flushWhisper()
  local job = S.whispers[1]
  if not job then return end
  local wait = Net.SEND_GAP - (now() - S.lastSent)
  if wait > 0 then schedule(wait) return end
  local target, connected = friendTarget(job.key)
  local db = ns.db
  local text
  if target and (job.reply or connected ~= false) then
    if job.reply then text = db and Helpers.encodeOwn(db.profile, myVersion()) else text = Helpers.encodeRequest() end
  end
  if text then
    local ok, why = trySend(text, target)
    -- An offline target or hard refusal still consumes this send window.
    if ok ~= nil then
      S.lastSent = now()
      if not job.reply then S.asked[job.key] = now() end
      if why == "TargetOffline" then S.heard[job.key] = nil; notify() end
    elseif why == "combat" then
      return
    elseif job.tries < Net.MAX_TRIES then
      job.tries = job.tries + 1
      schedule(Net.RETRY)
      return
    end
  end
  S.whisperKeys[job.id] = nil
  table.remove(S.whispers, 1)
  if #S.whispers > 0 then schedule(0) end
end

local function askFriends(gap)
  if not ns.db then return end
  local keys, seen = {}, {}
  for key in pairs(S.wowFriends) do keys[#keys + 1], seen[key] = key, true end
  for key in pairs(ns.db.helperFriends or {}) do
    if not seen[key] then keys[#keys + 1] = key end
  end
  table.sort(keys)
  for _, key in ipairs(keys) do
    local target, connected = friendTarget(key)
    if target and connected ~= false and now() - (S.asked[key] or -math.huge) >= gap then
      queueWhisper(key, false)
    end
  end
end

function flush()
  if not Net.Available() or not S.registered then return end
  local text = S.pendingRecord or (S.pendingRequest and Helpers.encodeRequest()) or nil
  if not text then flushWhisper(); return end
  local wait = Net.SEND_GAP - (now() - S.lastSent)
  if wait > 0 then schedule(wait) return end
  local ok, why = trySend(text)
  if ok then
    if S.pendingRecord then S.pendingRecord = nil; S.lastText = text else S.pendingRequest = false end
    S.tries = 0
    if S.pendingRecord or S.pendingRequest or #S.whispers > 0 then schedule(Net.SEND_GAP) end
    return
  end
  if ok == nil then
    if why == "combat" then return end    -- PLAYER_REGEN_ENABLED flushes
    S.tries = S.tries + 1
    if S.tries > Net.MAX_TRIES then
      S.pendingRecord, S.pendingRequest, S.tries = nil, false, 0
      if #S.whispers > 0 then schedule(0) end
      return
    end
    schedule(Net.RETRY)
    return
  end
  -- A hard refusal (not in a guild, lockdown): nothing more to send until the share changes or the keepalive
  -- tries again (the refused text counts as sent, so a refresh does not re-queue it every time).
  if S.pendingRecord then S.lastText = S.pendingRecord end
  S.pendingRecord, S.pendingRequest, S.tries = nil, false, 0
  if #S.whispers > 0 then schedule(0) end
end

-- Broadcasts the player's shared helper. Without `force` only when it differs from the last one sent.
function Net.Sync(force, delay)
  if not Net.Available() then return false end
  local db = ns.db
  local text = db and db.profile and Helpers.encodeOwn(db.profile, myVersion()) or nil
  if not text then return false end
  if not force and text == S.lastText and not S.pendingRecord then return false end
  S.pendingRecord = text
  schedule(delay or 0)
  return true
end

-- Ask friends and the guild, at most once per REQUEST_GAP.
function Net.Request()
  if not Net.Available() then return false, "unavailable" end
  if now() - S.lastRequest < Net.REQUEST_GAP then return false, "soon" end
  S.lastRequest = now()
  S.pendingRequest = true
  askFriends(Net.FRIEND_GAP)
  schedule(0)
  return true
end

------------------------------------------------------------------------ receiving

notify = function()
  if S.notifyDue then return end
  S.notifyDue = true
  local function fire()
    S.notifyDue = false
    for _, fn in ipairs(S.listeners) do pcall(fn) end
  end
  if C_Timer and C_Timer.After then C_Timer.After(Net.NOTIFY_DELAY, fire) else fire() end
end

function Net.OnChange(fn)
  S.listeners[#S.listeners + 1] = fn
end

local function onFriendMessage(text, sender)
  local target, key = address(sender)
  if not friendTarget(key) then return nil, "notFriend" end
  local last = S.friendSeen[key]
  if last and now() - last < Helpers.RATE then return nil, "rateLimited" end
  S.friendSeen[key] = now()
  local kind, what = Helpers.decode(text)
  if kind == "request" then
    if now() - (S.replied[key] or -math.huge) >= Net.FRIEND_GAP then
      S.replied[key] = now()
      queueWhisper(key, true)
    end
  elseif kind == "record" then
    local clock = serverNow()
    if clock and ns.db and Helpers.cacheFriend(ns.db, target, text, clock) then S.heard[key] = now() end
    notify()
  end
  return kind, what
end

local function onAddonMessage(prefix, text, channel, sender)
  if secret(prefix) or secret(text) or secret(channel) or secret(sender) then return end
  if prefix ~= PREFIX or (channel ~= "GUILD" and channel ~= "WHISPER") then return end
  S.received = S.received + 1
  local kind, what
  if channel == "WHISPER" then
    kind, what = onFriendMessage(text, sender)
  else
    kind, what = Helpers.receive(roster, sender, text, now(), S.meNames or S.me)
  end
  if kind or not SENDER_GATES[what] then
    local newer, tag = Helpers.newerSender(text, not kind and what or nil, myVersion())
    noticeNewer(newer, tag, channel == "WHISPER")
  end
  if not kind then
    S.dropped[what] = (S.dropped[what] or 0) + 1
    return
  end
  if channel == "WHISPER" then return end
  if kind == "request" then
    -- Answer a little later, spread by name so a guild does not answer in one burst (the SEND_GAP also holds).
    local me = S.me or ""
    local jitter = (#me > 0 and (string.byte(me, #me) % 3) or 0)
    Net.Sync(true, Net.REPLY_DELAY + jitter)
    return
  end
  local senderAddress, key = address(sender)
  local target, connected = friendTarget(key)
  local clock = target and serverNow()
  what.friendKey = key
  if clock and ns.db and connected ~= false and Helpers.cacheFriend(ns.db, senderAddress, text, clock) then
    S.heard[key] = now()
  end
  notify()
end

------------------------------------------------------------------------ the pick for the next run

function Net.Pick(norm)
  for _, rec in ipairs(Net.List()) do
    if rec.norm == norm then S.picked = norm; return true end
  end
  return false
end

function Net.ClearPick()
  S.picked = nil
end

-- The picked helper's record, or nil when none is picked or it has gone from the roster (the pick is dropped then).
function Net.Picked()
  if not S.picked then return nil end
  for _, rec in ipairs(Net.List()) do
    if rec.norm == S.picked then return rec end
  end
  S.picked = nil
end

function Net.List()
  local list, listed = {}, {}
  local db, clock = ns.db, serverNow()
  if db and clock then
    Helpers.pruneFriendCache(db, clock)
    for key, entry in pairs(db.helperCache or {}) do
      local target, connected = friendTarget(key)
      if target then
        local rec, age = Helpers.cachedFriend(db, key, clock)
        local recent = now() - (S.heard[key] or -math.huge) <= Helpers.EXPIRY
        rec.norm, rec.name, rec.age = "friend:" .. key, target, age
        rec.source = connected ~= false and recent and "friend" or "cached"
        rec.friendList = S.wowFriends[key] and "wow" or "puzzles"
        list[#list + 1], listed[key] = rec, true
      end
    end
    table.sort(list, function(a, b)
      if a.source ~= b.source then return a.source == "friend" end
      return a.norm < b.norm
    end)
  end
  for _, rec in ipairs(Helpers.list(roster, now())) do
    if not listed[rec.friendKey] then
      rec.source = "guild"
      list[#list + 1] = rec
    end
  end
  return list
end

function Net.Friends()
  local out = {}
  for key, name in pairs(ns.db and ns.db.helperFriends or {}) do
    out[#out + 1] = { key = key, name = name }
  end
  table.sort(out, function(a, b) return a.key < b.key end)
  return out
end

local function forgetPresence(key)
  S.heard[key], S.asked[key], S.replied[key], S.friendSeen[key] = nil, nil, nil, nil
end

function Net.SetFriend(name, remove)
  local db = ns.db
  if not db then return false, "unavailable" end
  if not S.me then S.me = readMe() end
  local _, key = address(name)
  if key and key == S.meKey then return false, "self" end
  local ok, why = Helpers.setFriend(db, name, S.realm, remove, S.surnameSeparator)
  if not ok then return false, why end
  if remove and not S.wowFriends[key] then
    Helpers.forgetCachedFriend(db, key)
    forgetPresence(key)
  elseif not remove then
    askFriends(Net.KEEPALIVE)
  end
  notify()
  return true
end

function Net.Count()
  return #Net.List()
end

function Net.Status()
  return {
    available = Net.Available(), registered = S.registered, me = Net.Me(),
    inGuild = S.lastResult ~= 10, lastResult = S.lastResult, resultName = S.lastResult and Net.ResultName(S.lastResult) or nil,
    lastError = S.lastError, sent = S.sent, received = S.received, dropped = S.dropped,
    lastWhisperResult = S.lastWhisperResult, version = myVersion(),
    newer = S.newerNoticed and (S.newerVersion or true) or nil,
    pending = (S.pendingRecord and 1 or 0) + (S.pendingRequest and 1 or 0),
  }
end

-- The keepalive: an unchanged share goes out again every KEEPALIVE seconds, so guildmates' lists (which forget a
-- helper after Helpers.EXPIRY) keep it while the player is online. Re-armed each time, so QA can shorten it.
local function keepalive()
  pcall(Net.Sync, true)
  askFriends(Net.KEEPALIVE)
  notify()
  if C_Timer and C_Timer.After then C_Timer.After(Net.KEEPALIVE, keepalive) end
end
Net._keepalive = keepalive

------------------------------------------------------------------------ #93: shared with the tournament's transport

-- UI/TournamentNet.lua sends Ranking Tournament scores on a prefix of its own (so a score never takes a helper record's
-- rate slot), under these rules: the one send gap both share, no send in combat or while chat messaging is locked down,
-- and the friend gate for whispers. It keeps its own queue and diagnostics.
Net.Shared = {}

-- Seconds until the shared send gap allows the next send (0 or less: now).
function Net.Shared.gapLeft()
  return Net.SEND_GAP - (now() - S.lastSent)
end

-- One send on another prefix. Returns true (sent; the gap starts again), nil and a reason (deferred: "combat",
-- "lockdown", "throttled") or false and a reason (refused), and the raw result.
function Net.Shared.send(prefix, text, target)
  if S.inCombat or (InCombatLockdown and InCombatLockdown()) then return nil, "combat" end
  local c = C_ChatInfo
  if c.InChatMessagingLockdown then
    local ok, locked = pcall(c.InChatMessagingLockdown)
    if ok and locked then return nil, "lockdown" end
  end
  local ok, res = pcall(c.SendAddonMessage, prefix, text, target and "WHISPER" or "GUILD", target)
  if not ok then return false, "error", tostring(res) end
  if res == 3 or res == 8 then return nil, "throttled", res end
  S.lastSent = now() -- a send or a hard refusal both use the window
  if res == nil or res == true or res == 0 then return true, nil, res end
  return false, Net.ResultName(res), res
end

-- A sender's address and key ("name-realm", lower case), as the friend lists file it.
function Net.Shared.address(name)
  if not S.me then S.me = readMe() end
  return address(name)
end

-- A friend's whisper target and whether they are online (nil = a Puzzles friend, presence unknown); nil for no friend.
function Net.Shared.friendTarget(key)
  return friendTarget(key)
end

-- Every friend key (WoW friends, then Puzzles friends), sorted.
function Net.Shared.friendKeys()
  local keys, seen = {}, {}
  for key in pairs(S.wowFriends) do keys[#keys + 1], seen[key] = key, true end
  for key in pairs(ns.db and ns.db.helperFriends or {}) do
    if not seen[key] then keys[#keys + 1] = key end
  end
  table.sort(keys)
  return keys
end

-- The player's own spellings (name, name-realm) for the self check, and the display name.
function Net.Shared.me()
  if not S.me then S.me = readMe() end
  return S.meNames or S.me, S.me
end

-- In combat, as the REGEN events have it.
function Net.Shared.inCombat()
  return S.inCombat
end

-- #122: this build's version tag (nil when unreadable), and the once-a-session newer-build notice.
Net.Shared.version = myVersion
function Net.Shared.noticeNewer(newer, tag, whisper)
  noticeNewer(newer, tag, whisper)
end

------------------------------------------------------------------------ events

local frame = CreateFrame("Frame")
local handlers = {}

local function register(name)
  if C_EventUtils and C_EventUtils.IsEventValid and not C_EventUtils.IsEventValid(name) then return false end
  return pcall(frame.RegisterEvent, frame, name)
end

function handlers.PLAYER_LOGIN()
  if not Net.Available() then return end
  S.me = readMe()
  local clock = serverNow()
  if ns.db and clock then Helpers.pruneFriendCache(ns.db, clock) end
  local ok, res = pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
  -- 0 = registered, 1 = this session already had it (a /reload on some clients): both mean messages flow.
  S.registered = ok and (res == nil or res == true or res == 0 or res == 1)
  S.registerResult = ok and res or tostring(res)
  if not S.registered then return end
  register("CHAT_MSG_ADDON")
  register("FRIENDLIST_UPDATE")
  handlers.FRIENDLIST_UPDATE()
  if C_FriendList and C_FriendList.ShowFriends then pcall(C_FriendList.ShowFriends) end
  if C_Timer and C_Timer.After then
    C_Timer.After(Net.LOGIN_DELAY, function()
      pcall(Net.Sync, true)
      -- A request follows the record (one send per SEND_GAP), so late joiners fill their list too.
      S.pendingRequest = true
      S.lastRequest = now()
      askFriends(Net.FRIEND_GAP)
      schedule(0)
    end)
    C_Timer.After(Net.LOGIN_DELAY + Net.KEEPALIVE, keepalive)
  end
end

function handlers.FRIENDLIST_UPDATE()
  local list = Net.ReadWowFriends()
  local old = S.wowFriends
  S.wowFriends = list or {}
  for key, friend in pairs(old) do
    if not friendTarget(key) then
      forgetPresence(key)
    elseif list and list[key] and list[key].connected ~= friend.connected then
      S.heard[key], S.asked[key] = nil, nil
    end
  end
  askFriends(Net.KEEPALIVE)
  notify()
end

function handlers.CHAT_MSG_ADDON(prefix, text, channel, sender)
  local ok, err = pcall(onAddonMessage, prefix, text, channel, sender)
  if not ok then S.lastError = tostring(err) end
end

function handlers.PLAYER_REGEN_DISABLED()
  S.inCombat = true
end

function handlers.PLAYER_REGEN_ENABLED()
  S.inCombat = false
  if S.pendingRecord or S.pendingRequest or #S.whispers > 0 then schedule(1) end
end

frame:SetScript("OnEvent", function(_, event, ...)
  local handler = handlers[event]
  if handler then handler(...) end
end)

register("PLAYER_LOGIN")
register("PLAYER_REGEN_DISABLED")
register("PLAYER_REGEN_ENABLED")
