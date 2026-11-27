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
  -- #87: Tomes of Knowledge, fed in Upgrades. Opens with the first tome held, or with Adventurer Rank 20 (the Scribe, the
  -- bounty prizes and the Quartermaster's first tier all open there), whichever comes first.
  tomes = {
    core = function() return ns.Tomes ~= nil and ns.Game.feedTomes ~= nil end,
    ready = function(p) return anyItem(p, "tome") or ns.Tomes.isOpen(p) end,
    used = function() return false end,
    hint = "New: Tomes of Knowledge. Feed them to any creature in Upgrades, bench included.",
    icon = "chest",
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
D.FEATURE_ORDER = { "badges", "upgrades", "awaken", "latents", "assists", "tomes" }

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

-- 1.0 (#119): has a system opened? The How to play page asks without opening anything (D.featureOpen writes the sticky
-- flags and marks hints seen; Help only reads): the sticky flag, or what would open it now.
function D.featurePeek(name)
  local spec = FEATURES[name]
  if not spec then return true end
  if not spec.core() then return false end
  local p = D.profile()
  if not p then return false end
  if type(p.tutorial) == "table" and p.tutorial["open_" .. name] == true then return true end
  return spec.used(p) == true or spec.ready(p) == true
end

-- 1.0 (#119): what opens each system, in words, for Help's locked blocks. Names come from the content.
local function dungeonName(key)
  local d = ns.Dungeons and ns.Dungeons[key]
  return d and d.name or key
end
function D.featureGate(name)
  if name == "assists" then return "Opens when you clear " .. dungeonName("westfall") .. "." end
  if name == "badges" then
    local first = ns.TeamBadgeOrder and ns.TeamBadges and ns.TeamBadges[ns.TeamBadgeOrder[1]]
    return "Opens when you clear " .. dungeonName(first and first.dungeon or "elwynn") .. "."
  end
  if name == "upgrades" then return "Opens with your first evolution material." end
  if name == "awaken" then return "Opens with your first Idol of Awakening, or a duplicate recruit." end
  if name == "latents" then return "Opens with your first latent token." end
  if name == "tomes" then
    local rank = ns.Tomes and ns.Tomes.OPEN_RANK
    return "Opens with your first Tome" .. (rank and (", or at Adventurer Rank " .. ns.Util.fmtInt(rank)) or "") .. "."
  end
  return nil
end

-- 1.0 (#119): Help's "Show tips again". Clears the one-time hints so each shows once more: the helper hint, the Team
-- systems' hints (hint_<feature>), the Recruit crank, the battle's contextual hints (Battle/Hints.lua keys them by
-- name, and heroic_<modifier>) and the tutorial floor's two (active, target). It keeps what is not a tip:
--   drag            the drag lesson (only "Play the tutorial floor again" resets it)
--   helperBorrowed  a fact about the save (the helper question before a run depends on it)
--   news_caps, finale, away_*, caps_*   pages that must not come back
--   open_*          a system that has opened stays open
--   seen_*          the nav buttons' "new" dots
--   hint_<system>   the "New: the Bounty Board" notices (news, not a tip), for every Onboarding system
-- Returns how many flags it cleared.
local KEEP = { drag = true, helperBorrowed = true, news_caps = true, finale = true }
local KEEP_PREFIX = { "^away_", "^caps_", "^open_", "^seen_" }
function D.tipFlagKept(k)
  if type(k) ~= "string" or KEEP[k] then return true end
  for _, pat in ipairs(KEEP_PREFIX) do if k:find(pat) then return true end end
  local sys = k:match("^hint_(.+)$")
  if sys and ns.Onboarding and ns.Onboarding.SYSTEMS and ns.Onboarding.SYSTEMS[sys] then return true end
  return false
end

function D.resetTips()
  local p = D.profile()
  if not p or type(p.tutorial) ~= "table" then return 0 end
  local defaults = ns.Profile and ns.Profile.new and ns.Profile.new().tutorial or nil
  local n = 0
  local clear = {}
  for k, v in pairs(p.tutorial) do
    if v == true and not D.tipFlagKept(k) then clear[#clear + 1] = k end
  end
  for _, k in ipairs(clear) do
    -- A flag the profile defaults (active, target, helperHint) goes back to false; Profile.repair would refill nil.
    if type(defaults) == "table" and defaults[k] ~= nil then p.tutorial[k] = false else p.tutorial[k] = nil end
    n = n + 1
  end
  return n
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

---------------------------------------------------------------------------------------------------------------- #81
-- The systems a new player meets over the first hour, staged like the ones above (Core/Onboarding.lua has when each
-- one is ready): the Innkeeper's Ledger, Feats, the Bounty Board, the Quartermaster and the daily. The flags are the
-- same kind: tutorial.open_<name> (sticky once ready or in use), tutorial.hint_<name> (its one-time notice was queued)
-- and tutorial.seen_<name> (its screen was visited: the nav button's "new" dot goes out). A save that already uses a
-- system opens it with its notice and dot spent, so a veteran is not greeted by them.

-- The one-time notice when a system opens: a toast beside the window. The Ledger and the daily show themselves (the
-- page, the banner) and Feats arrive with their own Feat alert, so only these two need one.
local SYSTEM_NEWS = {
  bounties = { title = "New: the Bounty Board", text = "Three wanted posters a week, each with a reward. Open Bounties.", icon = "contract" },
  quartermaster = { title = "New: the Quartermaster", text = "Spend Commendations from releases. It is under Recruit.", icon = "gold" },
}

local function onboarding() return ns.Onboarding end

-- Whether a staged system shows. Opens it (sticky) the first time it is ready or already in use. true for a name the
-- core does not stage, or a core without Core/Onboarding.lua.
function D.systemOpen(name)
  local O, db = onboarding(), ns.db
  if not (O and O.SYSTEMS[name]) then return true end
  local p = db and db.profile
  if not p then return false end
  local t = flags(p)
  if t["open_" .. name] == true then return true end
  local used = O.used(name, db)
  if not (used or O.ready(name, db)) then return false end
  t["open_" .. name] = true
  if used or not SYSTEM_NEWS[name] then t["hint_" .. name] = true end
  if used then t["seen_" .. name] = true end
  -- Review finding 15: the first board went up only when the tab was first opened, so play before that counted for
  -- nothing. It goes up the moment the board opens (the same core call the screen makes).
  if name == "bounties" and ns.Bounties and ns.Bounties.board and D.clock then
    local now = D.clock()
    if now then pcall(ns.Bounties.board, db, now) end
  end
  return true
end

-- The gate in words for a locked button: "Opens when you clear Westfall."
function D.systemGate(name)
  local O = onboarding()
  return O and O.gate(name) or nil
end

-- Open, and its screen not visited since: the nav button carries a "new" dot.
function D.systemFresh(name)
  local p = D.profile()
  if not (p and onboarding() and onboarding().SYSTEMS[name]) then return false end
  return D.systemOpen(name) and flags(p)["seen_" .. name] ~= true
end

function D.systemVisited(name)
  local p = D.profile()
  if p and D.systemOpen(name) then flags(p)["seen_" .. name] = true end
end

-- Queues the one-time notice of each system that has just opened (a toast; the core's state is not touched).
function D.systemNews()
  local O, p = onboarding(), D.profile()
  if not (O and p and ns.Toasts and ns.Toasts.AddNews) then return 0 end
  if ns.AwayUI and ns.AwayUI.Due() then return 0 end   -- the away page is about to name them
  local t, n = flags(p), 0
  for _, name in ipairs(O.ORDER) do
    local news = SYSTEM_NEWS[name]
    if news and D.systemOpen(name) and t["hint_" .. name] ~= true then
      t["hint_" .. name] = true
      ns.Toasts.AddNews(news.title, news.text, Theme.Icon(news.icon))
      n = n + 1
    end
  end
  return n
end

-- The away page (UI/Away.lua) has introduced this line's system: its notice and its dot are spent.
local AWAY_SYSTEMS = { bounties = "bounties", feats = "feats", quartermaster = "quartermaster", daily = "daily", ledger = "ledger" }
function D.featureIntroduced(id)
  local name = AWAY_SYSTEMS[id]
  local p = D.profile()
  if not (name and p) then return end
  local t = flags(p)
  t["hint_" .. name] = true
  t["seen_" .. name] = true
end

-- For QA: every staged system's state.
function D.systemStates()
  local out, O, p = {}, onboarding(), D.profile()
  if not (O and p) then return out end
  local t = flags(p)
  for _, name in ipairs(O.ORDER) do
    out[name] = { open = D.systemOpen(name), news = t["hint_" .. name] == true, seen = t["seen_" .. name] == true }
  end
  return out
end
