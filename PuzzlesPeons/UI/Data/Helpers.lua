local ADDON, ns = ...
-- ns.UI.Data: helpers (#39, #61). Reads the roster the transport keeps (ns.HelperNet), the helper the player
-- picked for the next run, and the creature the player shares. Every function tolerates a core or a client
-- without helpers: the screens then show nothing new.
local D = ns.UI.Data
local Theme = ns.Theme
local fmtInt = ns.Util.fmtInt

local function net() return ns.HelperNet end
local adventurerPick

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
  local guildOnly = count > 0
  for _, helper in ipairs(list) do
    if helper.source ~= "guild" then guildOnly = false; break end
  end
  local offer = count == 0 and "Add a friend to ask for their helper."
    or (n .. (count == 1 and " helper available." or " helpers available."))
  return {
    caption = count == 0 and (entry and "Helper" or "+ Helper") or (guildOnly and ("Guild (" .. n .. ")") or "Helpers"),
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
