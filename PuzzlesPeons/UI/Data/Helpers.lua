local ADDON, ns = ...
-- ns.UI.Data: guild helpers (#39). Reads the roster the transport keeps (ns.HelperNet), the helper the player
-- picked for the next run, and the creature the player shares. Every function tolerates a core or a client
-- without helpers: the screens then show nothing new.
local D = ns.UI.Data
local Theme = ns.Theme
local fmtInt = ns.Util.fmtInt

local function net() return ns.HelperNet end

-- Helpers can be shown at all: the core has them, the client has addon messages, and the first Elwynn run is done
-- (a borrowed helper is refused on the tutorial run).
function D.helpersOn()
  local Game, db, n = ns.Game, ns.db, net()
  if not (ns.Helpers and Game and Game.sharedHelper and Game.borrowedHelper and db and db.profile and n) then return false end
  if not n.Available() then return false end
  local tut = db.profile.tutorial
  return type(tut) == "table" and tut.drag == true
end

-- The record Game.startRun / teamPreview / restrictedCheck take for the picked helper, or nil.
function D.pickedHelperRecord()
  local n = net()
  if not (n and D.helpersOn()) then return nil end
  local rec = n.Picked()
  if not rec then return nil end
  return { key = rec.key, level = rec.level, skill = rec.skill, awoken = rec.awoken, from = rec.name }
end

local function row(rec, picked)
  local def = D.def(rec.key)
  local leader = def and D.leader(def.leader) or nil
  return {
    norm = rec.norm, from = rec.name, key = rec.key, name = D.name(rec.key), level = rec.level, skill = rec.skill,
    awoken = rec.awoken,
    leaderName = leader and leader.name or nil, leaderText = leader and leader.text or nil,
    picked = picked ~= nil and rec.norm == picked,
  }
end

-- The helpers received, in name order: { norm, from, key, name, level, skill, awoken, leaderName, leaderText, picked }.
function D.helperList()
  local n = net()
  if not (n and D.helpersOn()) then return {} end
  local pickedRec = n.Picked()
  local picked = pickedRec and pickedRec.norm or nil
  local out = {}
  for _, rec in ipairs(n.List()) do
    if D.def(rec.key) then out[#out + 1] = row(rec, picked) end
  end
  return out
end

function D.helperCount()
  return #D.helperList()
end

-- The helper picked for the next run as a row, or nil (the next run has no helper in slot 6).
function D.pickedHelper()
  local n = net()
  if not (n and D.helpersOn()) then return nil end
  local rec = n.Picked()
  return rec and row(rec, rec.norm) or nil
end

-- Picks a helper for the next run. Returns true and a sentence, or false and one.
function D.pickHelper(norm)
  local n = net()
  if not (n and D.helpersOn()) then return false, "Guild helpers are not available here." end
  if D.run() then return false, D.reason("inRun") end
  if not n.Pick(norm) then return false, "That helper is gone from the list. Ask again or pick another one." end
  local r = D.pickedHelper()
  return true, r.name .. " from " .. r.from .. " joins your next run as the helper."
end

function D.clearHelperPick()
  local n = net()
  if n then n.ClearPick() end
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

-- Asks the guild for helpers. true, or false and a sentence.
function D.requestHelpers()
  local n = net()
  if not n then return false, "Guild helpers are not available here." end
  local ok, why = n.Request()
  if ok then return true end
  if why == "soon" then return false, "You asked a moment ago. Give the guild a few seconds." end
  return false, "Guild helpers are not available here."
end

-- One sentence about the link to the guild, for the panel's foot.
function D.helperStatusLine()
  local n = net()
  if not n then return "" end
  local s = n.Status()
  if not s.available then return "This client has no addon messaging, so helpers cannot be shared." end
  if not s.registered then return "Helpers start a few seconds after login." end
  if s.lastResult == 10 then return "You are not in a guild. Helpers travel on guild chat." end
  if s.lastResult == 11 then return "Chat is locked down here. Helpers will flow again elsewhere." end
  local me = s.me and (" as " .. s.me) or ""
  return "Sharing with the guild" .. me .. "."
end

-- What the slot-5 card on Home says about helpers: caption text and colour, and the tooltip title and body.
-- nil when there is nothing to add (no helpers received, none picked): the card then reads as before.
function D.helperCardNote(entry)
  if not D.helpersOn() then return nil end
  local picked = D.pickedHelper()
  local count = D.helperCount()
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
  if count == 0 then return nil end
  local n = fmtInt(count)
  local offer = n .. (count == 1 and " guildmate shares a helper." or " guildmates share helpers.")
  return {
    caption = "Guild (" .. n .. ")", color = "goldBright",
    tip = "Helper slot",
    body = {
      offer,
      { "Click to borrow one for your next run. It fills slot 6.", "goldBright" },
    },
    extra = offer .. " Click to borrow one for your next run.",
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

D.HELPERS_INTRO = "Guildmates with the addon each share one creature. Borrow one as your helper for the next run: " ..
  "it fills slot 6 and its leader skill applies. It earns no XP and never joins your collection."
D.HELPERS_EMPTY = "No helpers received yet. Guildmates need the addon running; the list fills as they log in."
