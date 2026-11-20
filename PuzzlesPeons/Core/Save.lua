local ADDON, ns = ...
-- SavedVariables schema and migrations. Pure.
-- Save.migrate(db) accepts nil, garbage, partial or older dbs and returns a valid current db.
-- It never wipes existing profile data and keeps unknown fields.

local Save = {}
ns.Save = Save

Save.CURRENT = 1

Save.DEFAULT_SETTINGS = {
  sound = true,
  anim = "full",            -- "full" | "reduced" | "minimal"
  moveTime = "standard",    -- "relaxed" | "standard" | "brisk"
  combat = "hide",          -- "hide" | "stay"
  reopenAfterCombat = false,
  scale = 1.0,
  showDamageNumbers = true,
}

local ENUMS = {
  anim = { full = true, reduced = true, minimal = true },
  moveTime = { relaxed = true, standard = true, brisk = true },
  combat = { hide = true, stay = true },
}

-- Migrations: MIGRATIONS[v] upgrades a db from version v-1 to v, in place.
-- Version 0 is any db without a version (e.g. a pre-release build that stored the profile fields
-- at the top level). Add MIGRATIONS[2] etc. when the schema changes; never edit a shipped one.
Save.MIGRATIONS = {
  [1] = function(db)
    -- v0 -> v1: early builds kept profile fields (gold, collection, starter) at the top level
    -- and called the run `currentRun`. Move them into db.profile / db.run.
    if type(db.profile) ~= "table" then
      local moved = false
      local p = {}
      for _, k in ipairs({ "starter", "gold", "collection", "teams", "activeTeam", "items", "dungeons",
                           "claimed", "tutorial", "nextUid", "nextRunId" }) do
        if db[k] ~= nil then p[k] = db[k]; db[k] = nil; moved = true end
      end
      if moved then db.profile = p end
    end
    if db.run == nil and type(db.currentRun) == "table" then db.run = db.currentRun end
    db.currentRun = nil
  end,
}

local function repairSettings(s)
  if type(s) ~= "table" then s = {} end
  for k, v in pairs(Save.DEFAULT_SETTINGS) do
    if type(s[k]) ~= type(v) then s[k] = v end
  end
  for k, set in pairs(ENUMS) do
    if not set[s[k]] then s[k] = Save.DEFAULT_SETTINGS[k] end
  end
  if s.scale < 0.7 or s.scale > 1.4 then s.scale = 1.0 end
  return s
end

-- Returns a valid current-version db (the same table when it was a table).
function Save.migrate(db)
  if type(db) ~= "table" then db = {} end
  local version = tonumber(db.version) or 0
  version = math.floor(version)
  if version < 0 then version = 0 end
  -- A db from a newer build: keep its data and version, only repair what this build needs.
  for v = version + 1, Save.CURRENT do
    local m = Save.MIGRATIONS[v]
    if m then m(db) end
    db.version = v
  end
  if version >= Save.CURRENT then db.version = version end
  db.settings = repairSettings(db.settings)
  db.profile = ns.Profile.repair(db.profile)
  if db.run ~= nil and type(db.run) ~= "table" then db.run = nil end
  if db.lastResult ~= nil and type(db.lastResult) ~= "table" then db.lastResult = nil end
  if db.window ~= nil and type(db.window) ~= "table" then db.window = nil end
  return db
end

function Save.newDb()
  return Save.migrate(nil)
end
