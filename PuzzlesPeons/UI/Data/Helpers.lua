local ADDON, ns = ...
-- ns.UI.Data: helpers (#39, #61). Reads the roster the transport keeps (ns.HelperNet), the helper the player
-- picked for the next run, and the creature the player shares. Every function tolerates a core or a client
-- without helpers: the screens then show nothing new.
local D = ns.UI.Data
local Theme = ns.Theme
local fmtInt = ns.Util.fmtInt

local function net() return ns.HelperNet end
local adventurerPick
-- #82: the helper borrowed for the last run that had one ({ norm, key, name, from, source }), for "the same helper
-- again". A borrow lasts one run: D.withRunHelper clears the pick when the run starts. Kept for the session only, like
-- the roster it points into.
local lastHelper

-- #82: before a run starts Home asks which helper goes along (PAD asks before every dungeon), once the player has
-- borrowed at least once. QA worlds switch the question off unless a scenario asks for it (lib.mjs, `helperAsk`).
D.HELPER_ASK = true

-- Helpers can be shown at all: the core has them, the client has addon messages, and the first Elwynn run is done
-- (a borrowed helper is refused on the tutorial run).
function D.helpersOn()
  local Game, db, n = ns.Game, ns.db, net()
  if not (ns.Helpers and Game and Game.sharedHelper and Game.borrowedHelper and db and db.profile and n) then return false end
  if not n.Available() then return false end
  local tut = db.profile.tutorial
  return type(tut) == "table" and tut.drag == true
end

local function row(rec, picked)
  local def = D.def(rec.key)
  local leader = def and D.leader(def.leader) or nil
  return {
    norm = rec.norm, from = rec.name, key = rec.key, name = D.name(rec.key), level = rec.level, skill = rec.skill,
    awoken = rec.awoken, source = rec.source, age = rec.age, friendList = rec.friendList,
    leaderName = leader and leader.name or nil, leaderText = leader and leader.text or nil,
    picked = picked ~= nil and rec.norm == picked,
  }
end

-- The day's wandering adventurers (#62, Core/Adventurers.lua) as picker records. The picker opens from Home, which
-- has no selected dungeon, so no dungeon key is passed: the core then pitches them at the furthest dungeon the
-- profile has open (never the ranked one), the same default the core documents.
local function adventurers()
  if not (ns.Helpers and ns.Helpers.adventurers) then return {} end
  local out = {}
  for i, record in ipairs(ns.Helpers.adventurers(D.profile(), nil) or {}) do
    local rec = ns.Helpers.sanitize(record)
    if rec then
      rec.name, rec.source = rec.from, "adventurer"
      rec.norm = "adventurer:" .. table.concat({ i, rec.key, rec.name }, ":")
      out[#out + 1] = rec
    end
  end
  return out
end

local function pickedRecord()
  if not D.helpersOn() then return nil end
  return adventurerPick or net().Picked()
end

-- The record Game.startRun / teamPreview / restrictedCheck take for the picked helper, or nil. `source` goes along
-- (Game.helperRecord keeps it) so the battle and Results can say a wandering adventurer lent it (#62).
function D.pickedHelperRecord()
  local rec = pickedRecord()
  if rec then
    return { key = rec.key, level = rec.level, skill = rec.skill, awoken = rec.awoken, from = rec.name, source = rec.source }
  end
end

function D.helperList()
  local n = net()
  if not (n and D.helpersOn()) then return {} end
  local pickedRec = pickedRecord()
  local picked = pickedRec and pickedRec.norm or nil
  local out = {}
  for _, rec in ipairs(n.List()) do
    if D.def(rec.key) then out[#out + 1] = row(rec, picked) end
  end
  for _, rec in ipairs(adventurers()) do
    if rec.norm == picked then rec = pickedRec end
    out[#out + 1] = row(rec, picked)
  end
  return out
end

function D.helperCount()
  return #D.helperList()
end

-- The helper picked for the next run as a row, or nil (the next run has no helper in slot 6).
function D.pickedHelper()
  local rec = pickedRecord()
  return rec and row(rec, rec.norm) or nil
end

-- Picks a helper for the next run. Returns true and a sentence, or false and one.
function D.pickHelper(norm)
  local n = net()
  if not (n and D.helpersOn()) then return false, "Helpers are unavailable here." end
  if D.run() then return false, D.reason("inRun") end
  if n.Pick(norm) then
    adventurerPick = nil
  else
    local found
    for _, rec in ipairs(adventurers()) do
      if rec.norm == norm then found = rec; break end
    end
    if not found then return false, "That helper is gone. Ask again or pick another." end
    n.ClearPick()
    adventurerPick = found
  end
  local r = D.pickedHelper()
  if r.source ~= "guild" then return true, "Borrowed " .. r.name .. " for your next run." end
  return true, r.name .. " from " .. r.from .. " joins your next run as the helper."
end

function D.clearHelperPick()
  local n = net()
  if n then n.ClearPick() end
  adventurerPick = nil
  return true, "No helper for your next run. Slot 6 stays empty."
end

-- #82: starts a run with the picked helper and sends the helper home: start(record or nil) returns run, more. When the
-- run starts, the pick is cleared (a borrow is for one run) and remembered as the last helper. Every run start goes
-- through here (D.startRun, D.startDaily, D.startEvent), so no path can carry a stale pick into a second run.
function D.withRunHelper(start)
  local picked = pickedRecord()
  local record = D.pickedHelperRecord()
  local run, more = start(record)
  if run and picked then
    lastHelper = { norm = picked.norm, key = picked.key, name = D.name(picked.key), from = picked.name or picked.from,
      source = picked.source }
    local p = D.profile()
    if p then
      if type(p.tutorial) ~= "table" then p.tutorial = {} end
      p.tutorial.helperBorrowed = true
    end
    D.clearHelperPick()
  end
  return run, more
end

-- #82: the last run's helper as a picker row (today's level and record), or nil when there was none or it has gone
-- from the roster (a friend logged off). A wandering adventurer is the same helper when the same creature is on offer:
-- the day's three are drawn for the furthest dungeon open, so a new frontier brings new lenders.
function D.lastHelper()
  if not (lastHelper and D.helpersOn()) then return nil end
  for _, row in ipairs(D.helperList()) do
    if row.key == lastHelper.key and (row.norm == lastHelper.norm
      or (lastHelper.source == "adventurer" and row.source == "adventurer")) then return row end
  end
  return nil
end

-- #82: borrows the last run's helper again, at today's level. Returns true and the row, or false.
function D.repickLastHelper()
  if D.pickedHelper() then return false end
  local row = D.lastHelper()
  if not row then return false end
  local ok = D.pickHelper(row.norm)
  return ok and true or false, row
end

-- Wave 8: borrows the wandering adventurer on offer (today's lenders for the furthest dungeon open) whose leader skill
-- suits the team best (Helpers.adventurerFit, the sim's own choice; the first on a tie), for the helper question when the
-- last helper is no longer on offer. The balance targets assume such a helper in slot 6 (#62), so "Start run" should take
-- one. Returns true and the row, or false.
function D.pickBestAdventurer()
  if D.pickedHelper() then return false end
  local fit = ns.Helpers and ns.Helpers.adventurerFit
  local best, bestFit
  for _, row in ipairs(D.helperList()) do
    if row.source == "adventurer" then
      local f = fit and fit(D.profile(), { key = row.key, level = row.level, skill = row.skill, awoken = row.awoken }) or 0
      if not bestFit or f > bestFit + 1e-9 then best, bestFit = row, f end
    end
  end
  if not best then return false end
  local ok = D.pickHelper(best.norm)
  return ok and true or false, best
end

-- #82: does Home ask for a helper before this start? Only with helpers on, nothing picked yet, after the player has
-- borrowed once (a player who never borrows is never asked), and never on the tutorial run.
function D.helperAskDue()
  if not D.HELPER_ASK or not D.helpersOn() or D.pickedHelper() or D.run() then return false end
  local p = D.profile()
  return type(p.tutorial) == "table" and p.tutorial.helperBorrowed == true
end

-- For tests: forget the last helper (a new session).
function D.forgetLastHelper() lastHelper = nil end

-- The creature this player shares: { uid, key, name, level, default } or nil.
function D.sharedHelper()
  local Game, db = ns.Game, ns.db
  if not (Game and Game.sharedHelper and db) then return nil end
  local ok, own = pcall(Game.sharedHelper, db)
  if not (ok and type(own) == "table") then return nil end
  return { uid = own.uid, key = own.key, name = D.name(own.key), level = own.level, awoken = own.awoken, default = own.default == true }
end

-- Shares the next member of the active team instead (slot order, round robin; the leader is the default).
-- Returns true and the new helper's name, or false and a sentence.
function D.shareNextTeamMember()
  local own = D.sharedHelper()
  local team = D.team()
  local uids = {}
  for slot = 1, D.teamSize() do
    if D.entry(team[slot]) then uids[#uids + 1] = team[slot] end
  end
  if #uids == 0 then return false, D.reason("noTeam") end
  local at = 0
  for i, uid in ipairs(uids) do if own and uid == own.uid then at = i end end
  local nextUid = uids[(at % #uids) + 1]
  local ok, reason = D.game("setSharedHelper", nextUid)
  if not ok then return false, D.reason(reason) end
  local n = net()
  if n then n.Sync() end
  return true, D.name(D.entry(nextUid).key)
end

-- Asks friends and the guild for helpers. true, or false and a sentence.
function D.requestHelpers()
  local n = net()
  if not n then return false, "Helper requests are unavailable here." end
  local ok, why = n.Request()
  if ok then return true end
  if why == "soon" then return false, "You asked a moment ago. Give it a few seconds." end
  return false, "Helper requests are unavailable here."
end

function D.puzzlesFriends()
  return net() and net().Friends() or {}
end

function D.setPuzzlesFriend(name, remove)
  local ok, why
  if net() then ok, why = net().SetFriend(name, remove) end
  if ok then return true, remove and "Friend removed." or "Friend added." end
  local notes = {
    name = "Enter a character name or Name-Realm.",
    duplicate = "That character is already on your list.",
    full = "Your friends list is full.",
    self = "Enter another character's name.",
  }
  return false, notes[why] or "The friends list is unavailable."
end

function D.helperSource(row)
  if row.source == "guild" then return "Guildmate" end
  if row.source == "adventurer" then return "Wandering adventurer" end
  local age = row.age
  local seen = "just now"
  if age >= 86400 then seen = fmtInt(age / 86400) .. "d ago"
  elseif age >= 3600 then seen = fmtInt(age / 3600) .. "h ago"
  elseif age >= 60 then seen = fmtInt(age / 60) .. "m ago" end
  local list = row.friendList == "wow" and "WoW friend" or "Puzzles friend"
  local state = row.source == "friend" and "online" or "cached"
  return list .. ", " .. state .. " (" .. seen .. ")"
end

function D.helperStatusLine()
  local n = net()
  if not n then return "" end
  local s = n.Status()
  if not s.available then return "This client has no addon messaging, so helpers cannot be shared." end
  if not s.registered then return "Helpers start a few seconds after login." end
  if s.lastResult == 10 then return "You can share with friends without a guild." end
  if s.lastResult == 11 then return "Chat is locked down here. Helpers will flow again elsewhere." end
  return "Sharing with friends and guildmates."
end

-- What the Home helper card says about the current pick or offers.
function D.helperCardNote(entry)
  if not D.helpersOn() then return nil end
  local picked = D.pickedHelper()
  local list = D.helperList()
  local count = #list
  if picked then
    return {
      caption = "Borrowed", color = "gold",
      tip = picked.name .. " (helper from " .. picked.from .. ")",
      body = {
        "Lv " .. fmtInt(picked.level) .. (picked.leaderName and (", leader skill " .. picked.leaderName) or "") .. ".",
        { "Takes slot 6 for your next run. Earns no XP and goes home after it.", "dim" },
        { "Click to pick another helper or go without one.", "goldBright" },
      },
      extra = "Helper from " .. picked.from .. ". Earns no XP and goes home after the run. Click to pick another or go without.",
    }
  end
  local n = fmtInt(count)
  local offer = count == 0 and "Add a friend to ask for their helper."
    or (n .. (count == 1 and " helper available." or " helpers available."))
  return {
    -- #82: one caption for an empty slot on every screen; the tooltip says how many are on offer.
    caption = "Helper",
    color = count > 0 and "goldBright" or "gold",
    tip = "Helper slot",
    body = {
      offer,
      { "Click to open the helper picker.", "goldBright" },
    },
    extra = offer .. " Click to open the helper picker.",
  }
end

-- The results screen's note on a borrowed helper: "Your team, helper from Gromm Stonebreaker" or nil.
function D.helperResultTitle(helper)
  if type(helper) ~= "table" or type(helper.from) ~= "string" then return nil end
  return "Your team, helper from " .. helper.from
end

-- The battle card's line for a borrowed member.
function D.borrowedLine(member)
  local b = type(member) == "table" and member.borrowed or nil
  if type(b) ~= "table" or type(b.from) ~= "string" then return nil end
  -- A wandering adventurer (#62) is a stranger, not a guildmate or a friend.
  if b.source == "adventurer" then
    return { "Lent by " .. b.from .. ", a wandering adventurer. Earns no XP and goes home after this run.", "skill" }
  end
  return { "Borrowed from " .. b.from .. ". Earns no XP and goes home after this run.", "skill" }
end

D.HELPERS_INTRO = "Borrow a creature for your next run and use its leader skill. It goes home after the run."
D.HELPERS_EMPTY = "No helpers yet. Add a friend or ask your guild again."
