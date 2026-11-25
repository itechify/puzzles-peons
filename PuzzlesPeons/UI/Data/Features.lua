local ADDON, ns = ...
-- ns.UI.Data, progressive disclosure (#53): assists, team badges, Upgrades, the Awaken row (#54) and latent slots show on the Team
-- screen (and the shop's token rows) when they first become useful, each with a one-time hint. The flags live in
-- profile.tutorial like the helper hint: UI-owned, boolean, kept by Profile.repair, no save version. Opening is
-- sticky (once shown, a system stays), and a save that already uses a system opens it with its hint marked seen,
-- so a veteran is not greeted by four hints at once.
local D = ns.UI.Data
local Theme = ns.Theme

local function anyEntry(p, f)
  for _, e in pairs(type(p.collection) == "table" and p.collection or {}) do
    if type(e) == "table" and f(e) then return true end
  end
  return false
end
local function cleared(p, key)
  local d = type(p.dungeons) == "table" and p.dungeons[key] or nil
  return type(d) == "table" and (tonumber(d.clears) or 0) > 0
end
local function anyItem(p, kind)
  for key, n in pairs(type(p.items) == "table" and p.items or {}) do
    local it = ns.Items and ns.Items[key]
    if it and it.kind == kind and (tonumber(n) or 0) > 0 then return true end
  end
  return false
end
local function anyConfig(p, field)
  for _, cfg in pairs(type(p.teamConfig) == "table" and p.teamConfig or {}) do
    if type(cfg) == "table" then
      if field == "badge" and cfg.badge ~= nil then return true end
      if field == "assists" and type(cfg.assists) == "table" and next(cfg.assists) ~= nil then return true end
    end
  end
  return false
end

-- Each system: `core` (the module it needs: without it the shell hides the system as before), `ready` (it has
-- become useful), `used` (the save already uses it), the hint's text and icon.
local FEATURES = {
  assists = {
    core = function() return ns.TeamConfig ~= nil and ns.Game.setAssist ~= nil end,
    ready = function(p) return cleared(p, "westfall") end,
    used = function(p) return anyConfig(p, "assists") end,
    hint = "New: assists. Lend a creature's active skill to a team slot, at +2 cooldown.",
    icon = "helper",
  },
  badges = {
    core = function() return ns.TeamConfig ~= nil and ns.TeamBadges ~= nil and ns.Game.setTeamBadge ~= nil end,
    ready = function(p)
      for _, key in ipairs(ns.TeamBadgeOrder or {}) do
        if ns.TeamConfig.badgeUnlocked(p, key) then return true end
      end
      return false
    end,
    used = function(p) return anyConfig(p, "badge") end,
    hint = "New: team badges. Each saved team can wear one. Your first is unlocked.",
    icon = "heroic",
  },
  upgrades = {
    core = function() return ns.Game.canLimitBreak ~= nil and ns.Game.canAddPlus ~= nil end,
    ready = function(p) return anyItem(p, "material") end,
    used = function(p)
      local P = ns.Progression
      return anyEntry(p, function(e) return e.limitBreak ~= nil or (P.plusCount and P.plusCount(e) or 0) > 0 end)
    end,
    hint = "New: Upgrades. Materials raise a creature's level cap or add HP, ATK and RCV points.",
    icon = "gold",
  },
  -- #54: awakenings unlock one at a time. Opens with the first Idol of Awakening or the first unlock (a duplicate's).
  -- #82: only while some creature still has one locked. A save from before #54 has every awakening unlocked: the hint
  -- would explain a system with nothing to do, so it waits until a creature with a locked one arrives.
  awaken = {
    core = function() return ns.Awoken ~= nil and ns.Game.awaken ~= nil end,
    ready = function(p)
      if not anyEntry(p, function(e) return not ns.Awoken.full(e) end) then return false end
      return anyItem(p, "awakening") or anyEntry(p, function(e) return (tonumber(e.awoken) or 0) >= 1 end)
    end,
    used = function() return false end,
    hint = "New: awakenings unlock one at a time. Use an Idol of Awakening in Upgrades, or recruit a duplicate.",
    icon = "evolution",
  },
  latents = {
    core = function() return ns.Latent ~= nil and ns.LatentOrder ~= nil end,
    ready = function(p) return anyItem(p, "latent") end,
    used = function(p) return anyEntry(p, function(e) return type(e.latents) == "table" and #e.latents > 0 end) end,
    hint = "New: latent slots. Click the squares under a portrait to fit a token.",
    icon = "chest",
  },
}
-- The order the hints queue in when several open at once (one shows at a time, after the helper hint).
D.FEATURE_ORDER = { "badges", "upgrades", "awaken", "latents", "assists" }

local function flags(p)
  if type(p.tutorial) ~= "table" then p.tutorial = {} end
  return p.tutorial
end

-- Whether a system shows. Opens it (sticky) the first time it is ready or already in use.
function D.featureOpen(name)
  local spec = FEATURES[name]
  if not spec then return true end
  if not spec.core() then return false end
  local p = D.profile()
  if not p then return false end
  local t = flags(p)
  if t["open_" .. name] == true then return true end
  local used = spec.used(p)
  if not (used or spec.ready(p)) then return false end
  t["open_" .. name] = true
  if used then t["hint_" .. name] = true end
  return true
end

-- The first open system whose hint has not been dismissed: { name, text, icon } or nil.
function D.featureHintDue()
  local p = D.profile()
  if not p then return nil end
  for _, name in ipairs(D.FEATURE_ORDER) do
    if D.featureOpen(name) and flags(p)["hint_" .. name] ~= true then
      return { name = name, text = FEATURES[name].hint, icon = Theme.Icon(FEATURES[name].icon) }
    end
  end
  return nil
end

function D.featureHintDone(name)
  local p = D.profile()
  if p and FEATURES[name] then flags(p)["hint_" .. name] = true end
end

-- For the self-check and QA: every system's state in one table.
function D.featureStates()
  local out = {}
  for _, name in ipairs(D.FEATURE_ORDER) do
    local p = D.profile()
    local t = p and type(p.tutorial) == "table" and p.tutorial or {}
    out[name] = { open = D.featureOpen(name), hintSeen = t["hint_" .. name] == true }
  end
  return out
end
