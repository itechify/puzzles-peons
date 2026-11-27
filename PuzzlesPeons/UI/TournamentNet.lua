local ADDON, ns = ...
-- Ranking Tournament transport (#93). The player's best score of the week goes to the guild (GUILD) and to friends
-- (WHISPER, WoW and Puzzles friends, online ones only), and their scores come back the same way and are filed on the
-- saved board through the pure Core/Tournament (Tournament.hear). The wire format is Tournament.encodeScore /
-- encodeRequest: "S:<v>:<week>:<score>:<extra>" and "Q:<v>:<week>", where v is the week's draw (#101: 1 before
-- Tournament.DRAW_FROM, 2 from it). Tournament.decode drops a message whose version is not its week's, so a client with
-- the older draw and this one never file each other's scores for a week they build differently.
--
-- It reuses the helper transport's rules (UI/HelperNet.lua, Net.Shared): one send gap for both transports, nothing sent
-- in combat or while chat messaging is locked down, throttled sends retried a few times, and whispers to and from
-- friends only. Its own prefix keeps a score from taking a helper record's place in the per-sender rate limit. What it
-- reads is checked like a helper record: the sender's name is display text only, one message a second per sender,
-- the week must be the receiver's own, and the score a whole number in range. Own messages are dropped.
-- #122: scores go out tagged with this build's version ("v" part; requests stay bare), and a message from a newer build
-- (Tournament.newerSender) feeds the helper transport's once-a-session notice.
--
--   TNet.Available()   the client has the API and the helper transport
--   TNet.Sync(force)   send the player's best score when it changed since the last send (force: even unchanged)
--   TNet.Request()     ask the guild and online friends for their scores (once per REQUEST_GAP)
--   TNet.Status()      { available, registered, sent, received, dropped, lastResult, lastWhisperResult, pending }
--   TNet.OnChange(fn)  fn() after the board changed (coalesced)

local TNet = {}
ns.TournamentNet = TNet

local Tour = ns.Tournament
local Helpers = ns.Helpers

TNet.PREFIX = "PzlPeonsT"     -- at most 16 characters; HelperNet's is "PzlPeons"
TNet.LOGIN_DELAY = 9          -- seconds after login: after the helper transport's first send
TNet.REPLY_DELAY = 3          -- seconds before answering a request (plus a little jitter by name)
TNet.RETRY = 1
TNet.MAX_TRIES = 5
TNet.REQUEST_GAP = 60         -- seconds between two requests of ours
TNet.FRIEND_GAP = 60          -- seconds between two whispers to the same friend
TNet.NOTIFY_DELAY = 0.3

local RATE = Helpers and Helpers.RATE or 1

local S = {
  registered = false, pendingScore = nil, pendingRequest = false, tries = 0, scheduled = false, lastText = nil,
  lastRequest = -math.huge, sent = 0, received = 0, dropped = {}, seen = {}, whispered = {}, whispers = {},
  whisperKeys = {}, listeners = {}, notifyDue = false,
}
TNet._state = function() return S end

local function now() return GetTime and GetTime() or 0 end
local function secret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function shared() return ns.HelperNet and ns.HelperNet.Shared end

function TNet.Available()
  local c = C_ChatInfo
  return Tour ~= nil and Helpers ~= nil and shared() ~= nil and type(c) == "table"
    and type(c.SendAddonMessage) == "function" and type(c.RegisterAddonMessagePrefix) == "function"
end

-- The current week, or nil without a clock.
local function week()
  local D = ns.UI and ns.UI.Data
  local clock = D and D.clock and D.clock()
  local w = clock and Tour.week(ns.db, clock)
  return w and w.id or nil
end
TNet.Week = week

local function ownText()
  local db, w = ns.db, week()
  if not (db and db.profile and w) then return nil end
  local N = shared()
  return Tour.encodeOwn(db.profile, w, N and N.version and N.version() or nil)
end

local function drop(reason)
  S.dropped[reason] = (S.dropped[reason] or 0) + 1
end

local function notify()
  if S.notifyDue then return end
  S.notifyDue = true
  local function fire()
    S.notifyDue = false
    for _, fn in ipairs(S.listeners) do pcall(fn) end
  end
  if C_Timer and C_Timer.After then C_Timer.After(TNet.NOTIFY_DELAY, fire) else fire() end
end

function TNet.OnChange(fn)
  S.listeners[#S.listeners + 1] = fn
end

------------------------------------------------------------------------ sending

local flush

local function schedule(delay)
  if S.scheduled or not (C_Timer and C_Timer.After) then return end
  S.scheduled = true
  C_Timer.After(math.max(0, delay or 0), function()
    S.scheduled = false
    local ok, err = pcall(flush)
    if not ok then S.lastError = tostring(err) end
  end)
end

-- Queues a whisper to one friend: "score" (ours) or "request".
local function queueWhisper(key, kind)
  local id = kind .. ":" .. key
  if S.whisperKeys[id] then return end
  S.whisperKeys[id] = true
  S.whispers[#S.whispers + 1] = { key = key, kind = kind, id = id, tries = 0 }
  schedule(0)
end

local function whisperFriends(kind, gap)
  local N = shared()
  if not N then return end
  for _, key in ipairs(N.friendKeys()) do
    local target, connected = N.friendTarget(key)
    if target and connected ~= false and now() - (S.whispered[kind .. key] or -math.huge) >= gap then
      queueWhisper(key, kind)
    end
  end
end

local function flushWhisper(N)
  local job = S.whispers[1]
  if not job then return end
  local target, connected = N.friendTarget(job.key)
  local text
  if target and connected ~= false then
    if job.kind == "score" then text = ownText() else text = Tour.encodeRequest(week()) end
  end
  if text then
    local ok, why, res = N.send(TNet.PREFIX, text, target)
    if ok ~= nil then S.lastWhisperResult = res end
    if ok then S.sent = S.sent + 1 end
    if ok ~= nil then
      S.whispered[job.kind .. job.key] = now()
    elseif why == "combat" then
      return
    elseif job.tries < TNet.MAX_TRIES then
      job.tries = job.tries + 1
      schedule(TNet.RETRY)
      return
    end
  end
  S.whisperKeys[job.id] = nil
  table.remove(S.whispers, 1)
  if #S.whispers > 0 then schedule(N.gapLeft()) end
end

function flush()
  local N = shared()
  if not (TNet.Available() and S.registered and N) then return end
  local wait = N.gapLeft()
  if wait > 0 then schedule(wait) return end
  local text = S.pendingScore or (S.pendingRequest and Tour.encodeRequest(week())) or nil
  if not text then
    S.pendingRequest = false
    flushWhisper(N)
    return
  end
  local ok, why, res = N.send(TNet.PREFIX, text)
  if ok ~= nil then S.lastResult = res end
  if ok == nil then
    if why == "combat" then return end -- PLAYER_REGEN_ENABLED flushes
    S.tries = S.tries + 1
    if S.tries <= TNet.MAX_TRIES then schedule(TNet.RETRY) return end
  end
  if ok then S.sent = S.sent + 1 end
  -- Sent, refused (not in a guild) or out of tries: this one is done.
  if S.pendingScore then S.pendingScore = nil; S.lastText = text else S.pendingRequest = false end
  S.tries = 0
  if S.pendingScore or S.pendingRequest or #S.whispers > 0 then schedule(N.gapLeft()) end
end

-- Sends the player's best score of the week to the guild and to online friends, when it changed (force: even unchanged).
function TNet.Sync(force, delay)
  if not (TNet.Available() and S.registered) then return false end
  local text = ownText()
  if not text then return false end
  if not force and text == S.lastText then return false end
  S.lastText = text
  S.pendingScore = text
  whisperFriends("score", force and TNet.FRIEND_GAP or 0)
  schedule(delay or 0)
  return true
end

-- Asks the guild and online friends for their scores, at most once per REQUEST_GAP.
function TNet.Request()
  if not (TNet.Available() and S.registered) then return false, "unavailable" end
  if not week() then return false, "noClock" end
  if now() - S.lastRequest < TNet.REQUEST_GAP then return false, "soon" end
  S.lastRequest = now()
  S.pendingRequest = true
  whisperFriends("request", TNet.FRIEND_GAP)
  schedule(0)
  return true
end

------------------------------------------------------------------------ receiving

local function serverNow()
  local t = GetServerTime and GetServerTime()
  if not secret(t) and type(t) == "number" and t > 0 then return math.floor(t) end
end

local function isMe(norm, me)
  if type(me) == "table" then
    for _, mine in ipairs(me) do if norm == Helpers.normName(mine) then return true end end
    return false
  end
  return me ~= nil and norm == Helpers.normName(me)
end

local function onMessage(prefix, text, channel, sender)
  if secret(prefix) or secret(text) or secret(channel) or secret(sender) then return end
  if prefix ~= TNet.PREFIX or (channel ~= "GUILD" and channel ~= "WHISPER") then return end
  S.received = S.received + 1
  local N = shared()
  local db = ns.db
  if not (N and db and db.profile) then return drop("notReady") end
  local norm = Helpers.normName(sender)
  if not norm then return drop("badSender") end
  local me = N.me()
  if isMe(norm, me) then return drop("self") end
  local friendKey
  if channel == "WHISPER" then
    local _, key = N.address(sender)
    if not (key and N.friendTarget(key)) then return drop("notFriend") end
    friendKey = key
  end
  local last = S.seen[norm]
  if last and now() - last < RATE then return drop("rateLimited") end
  S.seen[norm] = now()
  if N.noticeNewer then
    local newer, tag = Tour.newerSender(text, N.version())
    N.noticeNewer(newer, tag, channel == "WHISPER")
  end
  local kind, msg = Tour.decode(text)
  if not kind then return drop(msg) end
  local w = week()
  if not w then return drop("noClock") end
  if msg.week ~= w then return drop("notThisWeek") end
  -- A new week closes the old board first (its first-place bonus is judged on the old scores).
  if ns.Game and ns.Game.settleTournament then ns.Game.settleTournament(db, ns.UI.Data.clock()) end
  if kind == "request" then
    if not ownText() then return end
    if friendKey then
      if now() - (S.whispered["score" .. friendKey] or -math.huge) >= TNet.FRIEND_GAP then queueWhisper(friendKey, "score") end
    else
      -- Answer a little later, spread by name so a guild does not answer in one burst.
      local _, mine = N.me()
      mine = mine or ""
      local jitter = #mine > 0 and (string.byte(mine, #mine) % 3) or 0
      S.pendingScore = ownText()
      schedule(TNet.REPLY_DELAY + jitter)
    end
    return
  end
  local ok, why = Tour.hear(db.profile, w, norm, sender, msg.score, msg.champ, friendKey and "friend" or "guild",
    serverNow())
  if not ok and why ~= "notBetter" then return drop(why) end
  notify()
end

------------------------------------------------------------------------ status

function TNet.Status()
  return {
    available = TNet.Available(), registered = S.registered, registerResult = S.registerResult, sent = S.sent,
    received = S.received, dropped = S.dropped, lastResult = S.lastResult, lastWhisperResult = S.lastWhisperResult,
    lastError = S.lastError, pending = (S.pendingScore and 1 or 0) + (S.pendingRequest and 1 or 0) + #S.whispers,
    week = week(),
  }
end

------------------------------------------------------------------------ events

local frame = CreateFrame("Frame")
local handlers = {}

local function register(name)
  if C_EventUtils and C_EventUtils.IsEventValid and not C_EventUtils.IsEventValid(name) then return false end
  return pcall(frame.RegisterEvent, frame, name)
end

function handlers.PLAYER_LOGIN()
  if not TNet.Available() then return end
  local ok, res = pcall(C_ChatInfo.RegisterAddonMessagePrefix, TNet.PREFIX)
  -- 0 = registered, 1 = this session already had it (a /reload): both mean messages flow.
  S.registered = ok and (res == nil or res == true or res == 0 or res == 1)
  S.registerResult = ok and res or tostring(res)
  if not S.registered then return end
  register("CHAT_MSG_ADDON")
  if C_Timer and C_Timer.After then
    C_Timer.After(TNet.LOGIN_DELAY, function()
      pcall(TNet.Sync, true)
      pcall(TNet.Request)
    end)
  end
end

function handlers.CHAT_MSG_ADDON(prefix, text, channel, sender)
  local ok, err = pcall(onMessage, prefix, text, channel, sender)
  if not ok then S.lastError = tostring(err) end
end

function handlers.PLAYER_REGEN_ENABLED()
  if S.pendingScore or S.pendingRequest or #S.whispers > 0 then schedule(1) end
end

frame:SetScript("OnEvent", function(_, event, ...)
  local handler = handlers[event]
  if handler then handler(...) end
end)

register("PLAYER_LOGIN")
register("PLAYER_REGEN_ENABLED")
