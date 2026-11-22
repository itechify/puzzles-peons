local ADDON, ns = ...
-- Guild helpers (#39): the addon-message transport (ns.HelperNet). This is the only file that talks to
-- C_ChatInfo. It broadcasts the player's shared helper on GUILD (at login, when it changes, and when a
-- guildmate asks), files every received message through the pure Core/Helpers roster, and keeps the helper
-- the player picked for the next run. Game state is never touched here: Home reads Net.Picked() and passes
-- it to Game.startRun.
--
-- Sending rules: never in combat (tracked from the REGEN events, and InCombatLockdown is asked too), never
-- while chat messaging is locked down, at most one send every SEND_GAP seconds whatever asks, one pending
-- record and one pending request at a time (the latest wins), throttled sends (results 3 and 8) retried up
-- to MAX_TRIES times, hard refusals (not in a guild, lockdown) dropped and remembered for the status line.
-- Receiving: every field is checked with issecretvalue first, GUILD only, our own echo ignored, the rest is
-- Helpers.receive's business (rate limit per sender, size, format, known creature).
--
--   Net.Available()           the client has the API
--   Net.Me()                  this player's name as the guild sees it (display form)
--   Net.List() / Net.Count()  the helpers received, in name order
--   Net.Pick(norm) / Net.Picked() / Net.ClearPick()   the helper for the next run (nil = the player's own)
--   Net.Sync(force, delay)    broadcast the player's own helper when it changed (force: even unchanged)
--   Net.Request()             ask the guild for helpers (once per REQUEST_GAP); true, or false, "soon"
--   Net.Status()              { available, registered, inGuild, lastResult, sent, received, dropped }
--   Net.OnChange(fn)          fn() after the roster changed (coalesced to one call per frame batch)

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

local RESULT_NAMES = { [0] = "Success", "InvalidPrefix", "InvalidMessage", "AddonMessageThrottle", "InvalidChatType",
  "NotInGroup", "TargetRequired", "InvalidChannel", "ChannelThrottle", "GeneralError", "NotInGuild",
  "AddOnMessageLockdown", "TargetOffline" }

local roster = Helpers and Helpers.newRoster() or { byName = {}, seen = {} }
local S = {
  registered = false, me = nil, inCombat = false,
  pendingRecord = nil, pendingRequest = false, tries = 0, scheduled = false,
  lastSent = -math.huge, lastText = nil, lastRequest = -math.huge, lastResult = nil, lastError = nil,
  sent = 0, received = 0, dropped = {}, picked = nil, listeners = {}, notifyDue = false,
}
Net._state = function() return S end
Net._roster = function() return roster end

local function now() return GetTime and GetTime() or 0 end
local function secret(v) return issecretvalue ~= nil and issecretvalue(v) or false end

function Net.Available()
  local c = C_ChatInfo
  return Helpers ~= nil and type(c) == "table" and type(c.SendAddonMessage) == "function"
    and type(c.RegisterAddonMessagePrefix) == "function"
end

function Net.ResultName(code)
  return RESULT_NAMES[code] or tostring(code)
end

-- The player's name: UnitFullName when the client has it (WoW Forever gives "First Surname"), else UnitName.
-- Also fills S.meNames with every spelling the guild channel might echo back (the name, and name-realm).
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
    if ok and type(r) == "string" and not secret(r) and r ~= "" then realm = r end
  end
  S.meNames = name and { name, realm and (name .. "-" .. realm:gsub("[%s%-]", "")) or nil } or nil
  return name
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
local function trySend(text)
  if S.inCombat or (InCombatLockdown and InCombatLockdown()) then return nil, "combat" end
  local c = C_ChatInfo
  if c.InChatMessagingLockdown then
    local ok, locked = pcall(c.InChatMessagingLockdown)
    if ok and locked then return nil, "lockdown" end
  end
  local ok, res = pcall(c.SendAddonMessage, PREFIX, text, "GUILD")
  if not ok then
    S.lastError = tostring(res)
    return false, "error"
  end
  S.lastResult = res
  if res == 3 or res == 8 then return nil, "throttled" end
  if res == nil or res == true or res == 0 then
    S.lastSent = now()
    S.sent = S.sent + 1
    return true
  end
  return false, Net.ResultName(res)
end

function flush()
  if not Net.Available() or not S.registered then return end
  local text = S.pendingRecord or (S.pendingRequest and Helpers.encodeRequest()) or nil
  if not text then return end
  local wait = Net.SEND_GAP - (now() - S.lastSent)
  if wait > 0 then schedule(wait) return end
  local ok, why = trySend(text)
  if ok then
    if S.pendingRecord then S.pendingRecord = nil; S.lastText = text else S.pendingRequest = false end
    S.tries = 0
    if S.pendingRecord or S.pendingRequest then schedule(Net.SEND_GAP) end
    return
  end
  if ok == nil then
    if why == "combat" then return end    -- PLAYER_REGEN_ENABLED flushes
    S.tries = S.tries + 1
    if S.tries > Net.MAX_TRIES then
      S.pendingRecord, S.pendingRequest, S.tries = nil, false, 0
      return
    end
    schedule(Net.RETRY)
    return
  end
  -- A hard refusal (not in a guild, lockdown): nothing more to send until the share changes or the keepalive
  -- tries again (the refused text counts as sent, so a refresh does not re-queue it every time).
  if S.pendingRecord then S.lastText = S.pendingRecord end
  S.pendingRecord, S.pendingRequest, S.tries = nil, false, 0
end

-- Broadcasts the player's shared helper. Without `force` only when it differs from the last one sent.
function Net.Sync(force, delay)
  if not Net.Available() then return false end
  local db = ns.db
  local text = db and db.profile and Helpers.encodeOwn(db.profile) or nil
  if not text then return false end
  if not force and text == S.lastText and not S.pendingRecord then return false end
  S.pendingRecord = text
  schedule(delay or 0)
  return true
end

-- Asks the guild for helpers. At most one request per REQUEST_GAP.
function Net.Request()
  if not Net.Available() then return false, "unavailable" end
  if now() - S.lastRequest < Net.REQUEST_GAP then return false, "soon" end
  S.lastRequest = now()
  S.pendingRequest = true
  schedule(0)
  return true
end

------------------------------------------------------------------------ receiving

local function notify()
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

local function onAddonMessage(prefix, text, channel, sender)
  if secret(prefix) or secret(text) or secret(channel) or secret(sender) then return end
  if prefix ~= PREFIX or channel ~= "GUILD" then return end
  S.received = S.received + 1
  local kind, what = Helpers.receive(roster, sender, text, now(), S.meNames or S.me)
  if not kind then
    S.dropped[what] = (S.dropped[what] or 0) + 1
    return
  end
  if kind == "request" then
    -- Answer a little later, spread by name so a guild does not answer in one burst (the SEND_GAP also holds).
    local me = S.me or ""
    local jitter = (#me > 0 and (string.byte(me, #me) % 3) or 0)
    Net.Sync(true, Net.REPLY_DELAY + jitter)
    return
  end
  notify()
end

------------------------------------------------------------------------ the pick for the next run

function Net.Pick(norm)
  local rec = Helpers.get(roster, norm, now())
  if not rec then return false end
  S.picked = norm
  return true
end

function Net.ClearPick()
  S.picked = nil
end

-- The picked helper's record, or nil when none is picked or it has gone from the roster (the pick is dropped then).
function Net.Picked()
  if not S.picked then return nil end
  local rec = Helpers.get(roster, S.picked, now())
  if not rec then S.picked = nil end
  return rec
end

function Net.List()
  return Helpers.list(roster, now())
end

function Net.Count()
  return #Net.List()
end

function Net.Status()
  return {
    available = Net.Available(), registered = S.registered, me = Net.Me(),
    inGuild = S.lastResult ~= 10, lastResult = S.lastResult, resultName = S.lastResult and Net.ResultName(S.lastResult) or nil,
    lastError = S.lastError, sent = S.sent, received = S.received, dropped = S.dropped,
    pending = (S.pendingRecord and 1 or 0) + (S.pendingRequest and 1 or 0),
  }
end

-- The keepalive: an unchanged share goes out again every KEEPALIVE seconds, so guildmates' lists (which forget a
-- helper after Helpers.EXPIRY) keep it while the player is online. Re-armed each time, so QA can shorten it.
local function keepalive()
  pcall(Net.Sync, true)
  if C_Timer and C_Timer.After then C_Timer.After(Net.KEEPALIVE, keepalive) end
end
Net._keepalive = keepalive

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
  local ok, res = pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
  -- 0 = registered, 1 = this session already had it (a /reload on some clients): both mean messages flow.
  S.registered = ok and (res == nil or res == true or res == 0 or res == 1)
  S.registerResult = ok and res or tostring(res)
  if not S.registered then return end
  register("CHAT_MSG_ADDON")
  if C_Timer and C_Timer.After then
    C_Timer.After(Net.LOGIN_DELAY, function()
      pcall(Net.Sync, true)
      -- A request follows the record (one send per SEND_GAP), so late joiners fill their list too.
      S.pendingRequest = true
      S.lastRequest = now()
      schedule(0)
    end)
    C_Timer.After(Net.LOGIN_DELAY + Net.KEEPALIVE, keepalive)
  end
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
  if S.pendingRecord or S.pendingRequest then schedule(1) end
end

frame:SetScript("OnEvent", function(_, event, ...)
  local handler = handlers[event]
  if handler then handler(...) end
end)

register("PLAYER_LOGIN")
register("PLAYER_REGEN_DISABLED")
register("PLAYER_REGEN_ENABLED")
