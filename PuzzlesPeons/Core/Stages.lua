local ADDON, ns = ...
-- Stages inside dungeons (#64, PAD's Stage Dungeons). Pure.
--
-- A dungeon is a list of stages played one after another. Content/Dungeons.lua gives a dungeon a `stages` list: the
-- lead-up stages, each a short run with its own floors, rewards and recommended level, and last an entry
-- `{ main = true }`, which stands for the dungeon itself (its floors, rewards, recommended level, medals, Heroic and
-- trophy, exactly as they were before stages). A dungeon without `stages` is its main stage alone.
--
-- Keys: a lead-up stage has its own key (never a dungeon key); the main stage's key is the dungeon key. A run carries
-- `run.stage` = the lead-up stage key, or nil on the main stage, so a run saved before stages is a main-stage run.
--
-- Progress: the main stage keeps the dungeon's own `clears` and `best`. A lead-up stage keeps
-- `profile.dungeons[key].stages[stageKey] = { clears, best }`. A cleared main stage counts every lead-up stage as
-- cleared (Save v10 writes that for old saves, and Stages.cleared reads it the same way), so nothing earlier can ever
-- be locked or pay a first clear again behind a cleared dungeon.
--
-- Unlocking: the first stage opens with the dungeon; stage N+1 opens when stage N is cleared. The next dungeon still
-- opens when the main stage is won (Game.finishRun), as before.

local Stages = {}
ns.Stages = Stages

-- A lead-up stage's first clear pays this many Candles, through Economy's "firstClear" source (the main stage's first
-- clear keeps that source's own amount).
Stages.FIRST_CLEAR_CANDLES = 1

local function count(t) return type(t) == "table" and #t or 0 end

-- One stage in play order. `src` is the content entry (a lead-up stage, or the `main` entry) or false (the main stage
-- of a dungeon whose list has no main entry).
local function build(d, dungeonKey, src, index, total)
  local s = { dungeon = dungeonKey, index = index, count = total }
  if not src or src.main then
    s.key, s.main = dungeonKey, true
    s.name = (src and src.name) or d.name
    s.floors, s.rewards, s.recommended = d.floors, d.rewards, d.recommended
    s.blurb, s.art = d.blurb, d.art
  else
    s.key, s.main = src.key, false
    s.name = src.name
    s.floors, s.rewards, s.recommended = src.floors, src.rewards or {}, src.recommended or d.recommended
    s.blurb, s.art = src.blurb, src.art or d.art
  end
  return s
end

-- Every stage of a dungeon in play order: { { key, index, count, name, main, floors, rewards, recommended, blurb, art,
-- dungeon }, ... }. A dungeon without `stages` (or with a list that has no main entry) still ends on its main stage.
-- {} for an unknown dungeon. Built on each call (small tables), so content changed in place (the sim's knobs) shows.
function Stages.list(dungeonKey)
  local d = ns.Dungeons and ns.Dungeons[dungeonKey]
  if type(d) ~= "table" then return {} end
  local srcs = {}
  for _, src in ipairs(type(d.stages) == "table" and d.stages or {}) do
    if type(src) == "table" and not src.main and type(src.key) == "string" then srcs[#srcs + 1] = src end
  end
  local mainSrc
  for _, src in ipairs(type(d.stages) == "table" and d.stages or {}) do
    if type(src) == "table" and src.main then mainSrc = src end
  end
  local total = #srcs + 1
  local out = {}
  for i, src in ipairs(srcs) do out[i] = build(d, dungeonKey, src, i, total) end
  out[total] = build(d, dungeonKey, mainSrc or false, total, total)
  return out
end

-- One stage. stageKey nil (or the dungeon key) is the main stage; an index (1..count) also works. nil when unknown.
function Stages.get(dungeonKey, stageKey)
  local list = Stages.list(dungeonKey)
  if #list == 0 then return nil end
  if stageKey == nil or stageKey == dungeonKey then return list[#list] end
  if type(stageKey) == "number" then return list[stageKey] end
  for _, s in ipairs(list) do
    if s.key == stageKey and not s.main then return s end
  end
  return nil
end

function Stages.main(dungeonKey)
  local list = Stages.list(dungeonKey)
  return list[#list]
end

-- The stage a run plays (run.stage nil = the main stage), or nil when the run names a stage this build lacks.
function Stages.ofRun(run)
  if type(run) ~= "table" then return nil end
  return Stages.get(run.dungeon, run.stage)
end

-- The floors a run plays (the stage's), {} when the stage is unknown.
function Stages.floors(run)
  local s = Stages.ofRun(run)
  return s and s.floors or {}
end

-- The rewards table a run's floors and victory pay from (the stage's), {} when unknown.
function Stages.rewards(run)
  local s = Stages.ofRun(run)
  return s and s.rewards or {}
end

-- The run.stage value for a stage: nil for the main stage, else its key.
function Stages.runKey(stage)
  if type(stage) ~= "table" or stage.main then return nil end
  return stage.key
end

------------------------------------------------------------------------ progress

local function prog(profile, dungeonKey)
  local dungeons = type(profile) == "table" and type(profile.dungeons) == "table" and profile.dungeons or nil
  local p = dungeons and dungeons[dungeonKey]
  return type(p) == "table" and p or nil
end

-- The saved record of a lead-up stage ({ clears, best }) or nil.
local function record(p, stageKey)
  local list = p and type(p.stages) == "table" and p.stages or nil
  local r = list and list[stageKey]
  return type(r) == "table" and r or nil
end

-- Has the profile cleared this stage? A cleared main stage counts every stage of its dungeon as cleared.
function Stages.cleared(profile, dungeonKey, stageKey)
  local p = prog(profile, dungeonKey)
  if not p then return false end
  if (tonumber(p.clears) or 0) >= 1 then return true end
  local s = Stages.get(dungeonKey, stageKey)
  if not s or s.main then return false end
  local r = record(p, s.key)
  return r ~= nil and (tonumber(r.clears) or 0) >= 1
end

-- { clears, best } of a stage for the screens: the main stage's are the dungeon's own; a lead-up stage the dungeon
-- has cleared (Save v10) shows at least one clear.
function Stages.stats(profile, dungeonKey, stageKey)
  local p = prog(profile, dungeonKey)
  local s = Stages.get(dungeonKey, stageKey)
  if not (p and s) then return { clears = 0, best = nil } end
  if s.main then return { clears = math.max(0, math.floor(tonumber(p.clears) or 0)), best = tonumber(p.best) } end
  local r = record(p, s.key)
  local clears = r and math.max(0, math.floor(tonumber(r.clears) or 0)) or 0
  if clears == 0 and Stages.cleared(profile, dungeonKey, s.key) then clears = 1 end
  return { clears = clears, best = r and tonumber(r.best) or nil }
end

-- Can a run of this stage start? true, or false and a reason: "locked" (the dungeon is closed), "unknownStage",
-- "stageLocked" (the stage before it is not cleared yet).
function Stages.isOpen(profile, dungeonKey, stageKey)
  if not (ns.Profile and type(profile) == "table" and ns.Profile.isUnlocked(profile, dungeonKey)) then
    return false, "locked"
  end
  local s = Stages.get(dungeonKey, stageKey)
  if not s then return false, "unknownStage" end
  if s.index == 1 then return true end
  local before = Stages.list(dungeonKey)[s.index - 1]
  if Stages.cleared(profile, dungeonKey, before.key) then return true end
  return false, "stageLocked"
end

-- The stage a dungeon card's Start plays: the first stage not cleared yet, or the main stage once every stage is.
function Stages.frontier(profile, dungeonKey)
  local list = Stages.list(dungeonKey)
  for _, s in ipairs(list) do
    if not Stages.cleared(profile, dungeonKey, s.key) then return s end
  end
  return list[#list]
end

-- Stages cleared and stages in all: 1, 4 for "Stage 2/4".
function Stages.progress(profile, dungeonKey)
  local list = Stages.list(dungeonKey)
  local n = 0
  for _, s in ipairs(list) do
    if Stages.cleared(profile, dungeonKey, s.key) then n = n + 1 end
  end
  return n, #list
end

-- Marks every lead-up stage of a dungeon cleared in its progress table (Save v10, for a dungeon already cleared before
-- stages existed). A stage record that already has clears is kept. Nothing is granted.
function Stages.markCleared(p, dungeonKey)
  if type(p) ~= "table" then return end
  for _, s in ipairs(Stages.list(dungeonKey)) do
    if not s.main then
      if type(p.stages) ~= "table" then p.stages = {} end
      local r = p.stages[s.key]
      if type(r) ~= "table" then r = {}; p.stages[s.key] = r end
      r.clears = math.max(1, math.floor(tonumber(r.clears) or 0))
    end
  end
end

-- Records a lead-up stage victory in the dungeon's progress table: one more clear, and the best turn count unless the
-- run was continued (like the dungeon's own best, which stands next to the Swift medal). Returns the record.
function Stages.recordWin(p, stageKey, turns, continued)
  if type(p.stages) ~= "table" then p.stages = {} end
  local r = p.stages[stageKey]
  if type(r) ~= "table" then r = { clears = 0 }; p.stages[stageKey] = r end
  r.clears = math.max(0, math.floor(tonumber(r.clears) or 0)) + 1
  local best = tonumber(r.best)
  if not continued and (not best or (turns or 0) < best) then r.best = turns end
  return r
end

-- Cleans a dungeon progress table's `stages` (string keys, { clears = int >= 0, best = int | nil }). Keys this build
-- does not know (a newer build's stage) are kept. An empty or malformed table goes away.
function Stages.repair(p)
  if type(p) ~= "table" or p.stages == nil then return end
  if type(p.stages) ~= "table" then p.stages = nil; return end
  for k, r in pairs(p.stages) do
    if type(k) ~= "string" or type(r) ~= "table" then
      p.stages[k] = nil
    else
      r.clears = math.max(0, math.floor(tonumber(r.clears) or 0))
      local best = tonumber(r.best)
      r.best = (best and best == best and best >= 0) and math.floor(best) or nil
    end
  end
  if next(p.stages) == nil then p.stages = nil end
end

------------------------------------------------------------------------ totals (DESIGN's Candle count)

-- The lead-up stages in the content, each paying Stages.FIRST_CLEAR_CANDLES once: the count DESIGN.md quotes.
function Stages.leadUpCount()
  local n = 0
  for _, key in ipairs(ns.DungeonOrder or {}) do n = n + count(Stages.list(key)) - 1 end
  return n
end
