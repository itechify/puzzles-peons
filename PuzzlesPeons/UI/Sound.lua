local ADDON, ns = ...
-- Sound effects. ns.Sound.Play(key [, n]) plays a short UI sound on the SFX channel.
--
-- Lookup order for a key:
--   1. ns.AssetIds.soundKits[key]  -> PlaySound(kitId, "SFX")
--   2. ns.AssetIds.sounds[key]     -> PlaySoundFile(fileDataID, "SFX")
--   2b. the same two tables under the key's ALIAS names (e.g. swap -> sounds.orbTick)
--   3. a built-in SOUNDKIT fallback (named constants from the client's SoundKitConstants), if present.
-- Values may also be lists; Play(key, n) then picks entry n (clamped), which is how the rising combo
-- chime works: WoW can't change pitch, so combo n plays the n-th chime of a list.
-- Silent no-op when sound is disabled (db.settings.sound == false) or nothing is found.
-- Never map a key to a raid/group alert kit (RAID_WARNING, READY_CHECK, ...): players hear those
-- as real group cues. Enemy attacks use the attacking creature's own voice (Battle.lua) and the
-- team-hit key uses the leader's wound sound, or nothing.

local Sound = {}
ns.Sound = Sound

-- Fallbacks by SOUNDKIT constant name (resolved lazily; missing names are skipped).
local FALLBACK = {
  click = { "IG_MAINMENU_OPTION_CHECKBOX_ON" },
  pickup = { "IG_ABILITY_ICON_DROP" },
  swap = { "IG_MAINMENU_OPTION_CHECKBOX_OFF" },
  drop = { "PUT_DOWN_GEMS" },
  combo = { "UI_70_ARTIFACT_FORGE_TRAIT_FIRST_TRAIT", "UI_70_ARTIFACT_FORGE_TRAIT_RANKUP",
            "UI_70_ARTIFACT_FORGE_TRAIT_GOLD_TRAIT", "UI_70_ARTIFACT_FORGE_TRAIT_FINALRANK" },
  timerWarn = { "UI_BATTLEGROUND_COUNTDOWN_TIMER" },
  timeUp = { "UI_BATTLEGROUND_COUNTDOWN_FINISHED" },
  convert = { "IG_SPELLBOOK_OPEN" },
  active = { "UI_70_ARTIFACT_FORGE_TRAIT_GOLD_TRAIT" },
  hit = { "IG_CHARACTER_INFO_TAB" },
  heal = { "IG_QUEST_LIST_OPEN" },
  victory = { "IG_QUEST_LIST_COMPLETE" },
  defeat = { "IG_SPELLBOOK_CLOSE" },
  feat = { "IG_QUEST_LIST_COMPLETE" },
  coin = { "LOOT_WINDOW_COIN_SOUND" },
  -- #55 Gizzik's Prize-o-Matic: if a new sound below is missing, the nearest one the addon already plays.
  prizeLever = { "IG_CHARACTER_INFO_TAB" },
  prizeWhirr = { "LOOT_WINDOW_COIN_SOUND" },
  prizeLand = { "PUT_DOWN_GEMS" },
  prizePop = { "IG_QUEST_LIST_COMPLETE" },
  prizeFanfare = { "UI_EPICLOOT_TOAST" },
  bossWarn = { "ALARM_CLOCK_WARNING_3" },
}

-- Semantic keys -> candidate keys in ns.AssetIds.sounds / soundKits (first hit wins).
-- A list value of a candidate (e.g. sounds.comboChime = {id1, id2, ...}) is indexed by n.
local ALIAS = {
  swap = { "orbTick", "U_CHAT_SCROLL_BUTTON" },
  pickup = { "IG_CHARACTER_INFO_TAB" },
  drop = { "orbTick" },
  combo = { "comboChime" },
  click = { "U_CHAT_SCROLL_BUTTON" },
  timerWarn = { "ALARM_CLOCK_WARNING_3" },
  victory = { "victory", "UI_RAID_BOSS_DEFEATED" },
  defeat = { "defeat" },
  coin = { "coin", "LOOT_WINDOW_COIN_SOUND" },
  levelUp = { "levelUp" },
  -- A Feat toast: the quest-complete chime. It used the win jingle, which then sounded over the run's own.
  feat = { "questComplete" },
  active = { "UI_EPICLOOT_TOAST" },
  bossDefeated = { "UI_RAID_BOSS_DEFEATED" },
  floorClear = { "IG_QUEST_LIST_COMPLETE", "questComplete" },
  hitFire = { "fireImpact" }, hitFrost = { "frostImpact" }, hitNature = { "natureImpact" },
  hitHoly = { "holyImpact" }, hitShadow = { "shadowImpact" },
  -- #55 Gizzik's Prize-o-Matic (none of these was listened to yet: docs/CLIENT_CHECKS.md). The fanfare is 3-stars only.
  prizeLever = { "leverMetal" },                -- sound/doodad/g_levermetalcustom0.ogg: the crank's clunk
  prizeWhirr = { "UI_BONUS_LOOT_ROLL_START" },  -- the machine runs (the bonus roll's start, a one-shot)
  prizeLand = { "UI_BONUS_LOOT_ROLL_END" },     -- the capsule lands in the tray
  prizePop = { "beholderEggBurst" },            -- sound/doodad/fx_beholderegg_burst01.ogg: the capsule pops
  prizeFanfare = { "UI_LEGENDARY_LOOT_TOAST" }, -- a 3-star steps out
  -- #59 the boss WARNING: the alarm clock kit the move timer already plays at 3 s (verified; docs/CLIENT_CHECKS.md).
  bossWarn = { "ALARM_CLOCK_WARNING_3" },
}

-- Minimum seconds between two plays of the same key (swap ticks during a fast flick).
-- victory and defeat: a run's end asks for its sound from the battle banner and again from the Results screen
-- (and Maraudon's redemption plays the jingle just before the boss falls). The PvP win jingle runs about six
-- seconds, so a second request inside that window would only layer it over itself.
local THROTTLE = { swap = 0.035, hit = 0.05, timerWarn = 0.5, victory = 8, defeat = 8 }
local lastPlayed = {}

local function enabled()
  local db = ns.db
  if db and db.settings and db.settings.sound == false then return false end
  return true
end

local function pick(v, n)
  if type(v) == "table" then
    if #v == 0 then return nil end
    n = n or 1
    if n < 1 then n = 1 end
    if n > #v then n = #v end
    return v[n]
  end
  return v
end

local function now()
  return GetTime and GetTime() or 0
end

-- Keys whose built-in SOUNDKIT list wins over a single asset id: the combo chime rises with n
-- (WoW can't change pitch), which a single file can't do.
local PREFER_FALLBACK = { combo = true }

local function fallback(key, n)
  local names = FALLBACK[key]
  if names and SOUNDKIT then
    local name = pick(names, n)
    local id = name and SOUNDKIT[name]
    if id then return "kit", id end
  end
  return nil
end

-- Resolves a key to ("kit", id) or ("file", id), or nil.
function Sound.Resolve(key, n)
  if PREFER_FALLBACK[key] then
    local kind, id = fallback(key, n)
    if kind then return kind, id end
  end
  local ids = ns.AssetIds
  -- File IDs need PlaySoundFile (not in the generated API docs for this client): skip them if absent.
  local files = PlaySoundFile ~= nil and ids and ids.sounds or nil
  if ids then
    local kit = ids.soundKits and pick(ids.soundKits[key], n)
    if kit then return "kit", kit end
    local file = files and pick(files[key], n)
    if file then return "file", file end
    local alias = ALIAS[key]
    if alias then
      for _, a in ipairs(alias) do
        kit = ids.soundKits and pick(ids.soundKits[a], n)
        if kit then return "kit", kit end
        file = files and pick(files[a], n)
        if file then return "file", file end
      end
    end
  end
  return fallback(key, n)
end

function Sound.Play(key, n)
  if not key or not enabled() then return end
  local gap = THROTTLE[key]
  if gap and GetTime then
    local t = now()
    if lastPlayed[key] and t - lastPlayed[key] < gap then return end
    lastPlayed[key] = t
  end
  local kind, id = Sound.Resolve(key, n)
  if not kind then return end
  if kind == "kit" then
    if PlaySound then pcall(PlaySound, id, "SFX") end
  elseif PlaySoundFile then
    pcall(PlaySoundFile, id, "SFX")
  end
end

-- Rising chime for the n-th combo of a turn.
function Sound.Combo(n)
  Sound.Play("combo", n)
end
