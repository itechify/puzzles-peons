local ADDON, ns = ...
-- ns.UI.Data: saved teams (the team tabs) and whether a team qualifies for a Restricted medal.
-- Every function here tolerates a core without saved teams: the screens then show no tabs.
local D = ns.UI.Data
local fmtInt = ns.Util.fmtInt

-- "Team 2". Teams have numbers, not names.
function D.teamName(index)
  return "Team " .. fmtInt(index or 1)
end

-- The five team places: { { index, name, active, empty, count, leader = creature key or nil,
-- members = { { slot, uid, key } } } }. {} when this core has no saved teams.
function D.teams()
  local Game, db = ns.Game, ns.db
  if not (Game and Game.teams and Game.setActiveTeam and db and db.profile) then return {} end
  local ok, list = pcall(Game.teams, db)
  if not ok or type(list) ~= "table" then return {} end
  local out = {}
  for i, t in ipairs(list) do
    if type(t) == "table" then
      local index = tonumber(t.index) or i
      local members = type(t.members) == "table" and t.members or {}
      out[#out + 1] = { index = index, name = D.teamName(index), active = t.active and true or false,
        empty = t.empty and true or false, count = #members, leader = t.leader, members = members }
    end
  end
  return out
end

-- How many teams are saved (places that are not empty).
function D.teamCount()
  local n = 0
  for _, t in ipairs(D.teams()) do
    if not t.empty then n = n + 1 end
  end
  return n
end

-- What to call the active team: "Team 2" once there are several, "Your team" while there is one.
function D.activeTeamName()
  local teams = D.teams()
  local saved, active = 0, nil
  for _, t in ipairs(teams) do
    if not t.empty then saved = saved + 1 end
    if t.active then active = t end
  end
  if saved > 1 and active then return active.name end
  return "Your team"
end

local TEAM_REASONS = {
  emptyTeam = "That team is empty.",
  lastTeam = "This is your only team, so it stays.",
}

local function teamReason(code)
  return TEAM_REASONS[code] or D.reason(code)
end

-- Switches to a saved team. Returns true, or false and a sentence.
function D.switchTeam(index)
  local ok, reason = D.game("setActiveTeam", index)
  if ok then return true end
  return false, teamReason(reason)
end

-- A new team in a free place: a copy of the active team, which then becomes the active one.
-- Returns true and the name of the team it copied, or false and a sentence.
function D.newTeam(index)
  local _, from = D.team()
  local ok, reason = D.game("copyTeam", from, index)
  if ok then ok, reason = D.game("setActiveTeam", index) end
  if ok then return true, D.teamName(from) end
  return false, teamReason(reason)
end

-- Clears a saved team. Returns true, or false and a sentence.
function D.clearTeam(index)
  local ok, reason = D.game("clearTeam", index)
  if ok then return true end
  return false, teamReason(reason)
end

-- "Team 2, Team 3 and Team 4".
local function listNames(names)
  if #names <= 1 then return names[1] or "" end
  return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

-- Tooltip for a team tab: title, body. `team` is a D.teams() entry. canCreate: a click on a free place
-- makes a team there (the Team screen).
function D.teamTooltip(team, canCreate)
  local inRun = D.run() ~= nil
  local body = {}
  if team.empty then
    if canCreate then
      local current = D.teamName(select(2, D.team()))
      body[#body + 1] = "Click to save a copy of " .. current .. " here and switch to the copy. " ..
        current .. " stays as it is."
      body[#body + 1] = { "Keep a team for each medal rule or Heroic dungeon you replay.", "dim" }
    else
      body[#body + 1] = "No team saved here."
    end
    if inRun then body[#body + 1] = { D.reason("inRun"), "bad" } end
    return team.name .. " (empty)", body
  end
  local badge = D.teamBadge(team.index)
  if badge then body[#body + 1] = { badge.name .. ": " .. badge.text, "gold" } end
  local helperSlot = D.helperSlot()
  local rest, helper = {}, nil
  for _, m in ipairs(team.members) do
    if m.slot == 1 then
      body[#body + 1] = { "Leader: " .. D.name(m.key), "gold" }
    elseif m.slot == helperSlot then
      helper = D.name(m.key)
    else
      rest[#rest + 1] = D.name(m.key)
    end
  end
  if #rest > 0 then body[#body + 1] = "With " .. listNames(rest) .. "." end
  if helper then body[#body + 1] = "Helper: " .. helper end
  local Game, db = ns.Game, ns.db
  if Game and Game.teamPreview and db then
    local ok, preview = pcall(Game.teamPreview, db, team.index)
    if ok and type(preview) == "table" then
      body[#body + 1] = { "HP " .. ns.Util.fmtThousands(preview.hp or 0) .. "    RCV " ..
        ns.Util.fmtThousands(preview.rcv or 0), "dim" }
    end
  end
  if team.active then
    body[#body + 1] = { "This is the team you take into dungeons.", "good" }
  elseif inRun then
    body[#body + 1] = { D.reason("inRun"), "bad" }
  else
    body[#body + 1] = { "Click to switch to this team.", "goldBright" }
  end
  return team.name, body
end

------------------------------------------------------------------------ Restricted medals

-- Would a saved team (default: the active one) earn this dungeon's Restricted medal? The core's verdict:
-- { need, met, offenders = { creature names } }, or nil when the dungeon has no such medal or the core
-- cannot say.
function D.restricted(key, teamIdx)
  local Game, db = ns.Game, ns.db
  if not (Game and Game.restrictedCheck and db and db.profile and key) then return nil end
  -- The active team is judged with the guild helper picked for the next run (#39), as the run would be.
  local helper = (teamIdx == nil and D.pickedHelperRecord) and D.pickedHelperRecord() or nil
  local ok, check = pcall(Game.restrictedCheck, db, key, teamIdx, helper and { helper = helper } or nil)
  if ok and type(check) == "table" then return check end
  return nil
end

-- Lines for a Restricted medal's tooltip: whether the active team qualifies and, when it does not, which
-- saved teams would. nil when the core cannot say.
function D.restrictedLines(key)
  local check = D.restricted(key)
  if not check then return nil end
  local who = D.activeTeamName()
  if check.met then return { { who .. " qualifies.", "good" } } end
  local lines = {}
  local offenders = type(check.offenders) == "table" and check.offenders or {}
  if #offenders > 0 then
    lines[1] = { who .. " does not qualify: " .. listNames(offenders) .. ".", "bad" }
  else
    lines[1] = { who .. " does not qualify.", "bad" }
  end
  local others = {}
  for _, t in ipairs(D.teams()) do
    if not t.empty and not t.active then
      local other = D.restricted(key, t.index)
      if other and other.met then others[#others + 1] = t.name end
    end
  end
  if #others == 1 then
    lines[2] = { others[1] .. " qualifies. Switch to it in the team panel.", "good" }
  elseif #others > 1 then
    lines[2] = { listNames(others) .. " qualify. Switch to one in the team panel.", "good" }
  end
  return lines
end
