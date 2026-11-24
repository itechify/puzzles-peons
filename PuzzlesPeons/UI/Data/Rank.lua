local ADDON, ns = ...
local D = ns.UI.Data
local fmt = ns.Util.fmtInt
local thousands = ns.Util.fmtThousands

local function count(value)
  local n = tonumber(value)
  if n and n >= 0 and n <= 1000000000 and n == math.floor(n) then return n end
end

local function unlockText(gain)
  local parts = {}
  local candles, teams, supplies = count(gain.candles), count(gain.teams), count(gain.supplies)
  if candles and candles > 0 then parts[#parts + 1] = ns.Describe.candles(candles, true) end
  if teams and teams > 0 then parts[#parts + 1] = "+" .. fmt(teams) .. (teams == 1 and " team slot" or " team slots") end
  if supplies and supplies > 0 then
    parts[#parts + 1] = "+" .. fmt(supplies) .. (supplies == 1 and " supply slot" or " supply slots")
  end
  return table.concat(parts, ", ")
end

function D.adventurerRank()
  local p = D.profile()
  return p and ns.Rank.summary(p) or nil
end

function D.adventurerRankTip()
  local r = D.adventurerRank()
  if not r then return "Adventurer Rank" end
  local lines = {
    thousands(r.xp) .. " / " .. thousands(r.nextXp) .. " EXP to Rank " .. fmt(r.rank + 1),
    "Earn Rank EXP from dungeon runs.",
  }
  local m = r.milestone
  if m then lines[#lines + 1] = { "Rank " .. fmt(m.rank) .. " unlocks " .. unlockText(m) .. ".", "goldBright" } end
  lines[#lines + 1] = { fmt(r.restedRuns) .. " / " .. fmt(r.restCap) .. " Rested runs", "rested" }
  lines[#lines + 1] = "Each 8 hours logged out rests you for one run. A Rested run gives double Rank EXP and 50% more creature XP."
  return "Adventurer Rank " .. fmt(r.rank), lines
end

-- Read the optional result field, including on old saves that have a result waiting.
function D.adventurerRankResult(result)
  local r = result.adventurerRank
  if type(r) ~= "table" then return nil end
  local rank, from, xp = count(r.rank), count(r.from), count(r.xp)
  if not (rank and from and xp and rank >= from and from >= 1) then return nil end
  local line
  if rank > from then
    line = "Adventurer Rank " .. fmt(rank) .. "!"
    local unlocks = unlockText(r)
    if unlocks ~= "" then line = line .. " " .. unlocks end
  end
  return { line = line, xp = xp, rested = r.rested == true }
end
