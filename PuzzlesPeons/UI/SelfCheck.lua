local ADDON, ns = ...
-- /pp check: an in-client self-test for the first session in the real client.
--
--   ns.SelfCheck.Run({ sound = bool })   start (returns false, reason if one is already running)
--   ns.SelfCheck.IsRunning()
--
-- It checks, in small batches driven by C_Timer so nothing hitches:
--   build     GetBuildInfo and the addon's own metadata
--   api       the client APIs the addon relies on exist
--   scale     UI scale, window scale and the board's cell size in physical pixels, cursor maths
--   fonts     GameFontNormal text metrics (one string's width and line height, and a wrapped string's height and
--             line count), to calibrate the emulator's text measurement (docs/EMULATOR.md, "Text metrics")
--   textures  every texture file the addon draws (orb art, shared effects, client textures, icons), with a
--             deliberately missing file as a control, so the report shows whether the signals discriminate
--   models    every display in ns.AssetIds.creatures in a tiny PlayerModel: OnModelLoaded within a timeout,
--             GetModelFileID, and which animations it has (HasAnimation)
--             Evolution rows also identify their content mapping and any documented base-model fallback.
--   sounds    only with `/pp check sound`, and only when game sound and the addon's sound are on:
--             PlaySound / PlaySoundFile report whether each id will play (each is stopped at once)
--   candles   what earning Candles from ordinary play relies on (UI/Earn.lua): the client's clock and reset
--             times, the character's GUID, the chat and info strings the detection matches, and this
--             session's counters (events seen, kills paired, Candles paid, handler errors)
--   memory    the addon's memory (GetAddOnMemoryUsage) and the Lua heap (collectgarbage)
-- It never touches the run, the profile or the window. Every raw value is stored, because nobody has yet
-- verified which signal this client honours. The report is PuzzlesPeonsDB.selfCheck = { build, time, done,
-- sound, results = { <category> = { pass, fail, skip, items = { ... } } } }; it is written as each category
-- finishes, so it survives /reload, and done = true marks a complete run.

local SelfCheck = {}
ns.SelfCheck = SelfCheck

local NAME = "|cffffd100Puzzles & Peons|r"
local TICK = 0.05            -- seconds between batches
local BATCH = 6              -- textures / sounds per batch
local MODEL_POOL = 4         -- models loading at once
local MODEL_TIMEOUT = 3      -- seconds before a model counts as not loaded
local CONTROL_DISPLAY = 999999   -- a creature display id that does not exist (the models control row)
local EXPECTED_INTERFACE = 16001
local ORDER = { "build", "api", "scale", "fonts", "textures", "models", "sounds", "candles", "memory" }
-- What the emulator measures for the fonts probe (docs/EMULATOR.md, "Text metrics"): the client's numbers beside
-- these calibrate it.
local FONT_PROBE = { text = "AVATAR Ty To Wa 1234567890", wrapText = "Hello World again", wrapWidth = 60,
  expected = { width = 184.632, lineHeight = 12, wrapHeight = 36, wrapLines = 3 } }

-- Animations the addon asks for (Models.lua) are listed first in the report.
local USED_ANIMS = { "Stand", "Attack1H", "AttackUnarmed", "Attack2H", "CombatWound", "SpellCastOmni",
  "SpellCastDirected", "BattleRoar", "Death", "Dead", "EmoteCheer", "Stun", "Ready1H" }
-- Sound kits that players hear as real alerts: never played by the check.
local ALERT_KITS = { READY_CHECK = true, RAID_WARNING = true, ALARM_CLOCK_WARNING_3 = true,
  PVP_THROUGH_QUEUE = true, UI_RAID_BOSS_DEFEATED = true }

local running = false
local report, holder
local texturePool, controlTexture, modelPool = {}, nil, nil   -- reused by later runs

local function say(text) if print then print(text) end end

local function after(t, fn)
  if C_Timer and C_Timer.After then
    C_Timer.After(t, fn)
    return true
  end
  return false
end

local function now() return GetTime and GetTime() or 0 end

local function sortedKeys(t)
  local keys = {}
  for k in pairs(t or {}) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  return keys
end

-- pcall that also returns every value as a list.
local function try(fn, ...)
  if type(fn) ~= "function" then return false, "missing" end
  return pcall(fn, ...)
end

local function category(name)
  local c = report.results[name]
  if not c then
    c = { pass = 0, fail = 0, skip = 0, items = {} }
    report.results[name] = c
  end
  return c
end

-- ok: true = pass, false = fail, nil = skipped. item: plain data stored in the report.
local function record(name, ok, item)
  local c = category(name)
  if ok == true then c.pass = c.pass + 1
  elseif ok == false then c.fail = c.fail + 1
  else c.skip = c.skip + 1 end
  item.ok = ok
  c.items[#c.items + 1] = item
end

local function db()
  return ns.db or PuzzlesPeonsDB
end

-- Runs fn after t seconds, protected: an error is recorded in the category and the category ends, so the
-- check always reaches its summary.
local function later(name, done, t, fn)
  local function guarded()
    local ok, err = pcall(fn)
    if not ok then
      record(name, false, { what = "the check itself failed", error = tostring(err) })
      done()
    end
  end
  if not after(t, guarded) then done() end
end

---------------------------------------------------------------------------------------------------
-- Categories. Each is function(done): it calls done() when finished (possibly much later).
---------------------------------------------------------------------------------------------------

local steps = {}

function steps.build(done)
  local ok, version, build, date, toc = try(GetBuildInfo)
  record("build", ok and toc == EXPECTED_INTERFACE or false, { what = "GetBuildInfo", version = ok and version or nil,
    build = ok and build or nil, date = ok and date or nil, interface = ok and toc or nil, expected = EXPECTED_INTERFACE })
  report.build = ok and (tostring(version) .. "." .. tostring(build)) or "unknown"
  local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local mok, addonVersion = try(getMeta, ADDON, "Version")
  record("build", mok and addonVersion ~= nil, { what = "addon version", value = mok and addonVersion or nil })
  record("build", ns.db ~= nil and not ns.loadError, { what = "saved game loaded", error = ns.loadError })
  done()
end

function steps.api(done)
  local function has(path)
    local cur = _G
    for part in path:gmatch("[^%.]+") do
      if type(cur) ~= "table" then return false end
      cur = cur[part]
    end
    return cur ~= nil, type(cur)
  end
  local REQUIRED = { "CreateFrame", "C_Timer.After", "C_Timer.NewTimer", "GetCursorPosition", "IsMouseButtonDown",
    "GetTime", "UISpecialFrames", "InCombatLockdown", "PlaySound", "StopSound", "GetBuildInfo", "geterrorhandler",
    "Settings.RegisterCanvasLayoutCategory", "Settings.RegisterAddOnCategory", "C_EventUtils.IsEventValid",
    "UIParent", "GameTooltip", "SlashCmdList" }
  -- Optional: the addon works without them (it checks first), but the report says which exist.
  local OPTIONAL = { "PlaySoundFile", "C_Sound.PlaySound", "C_AddOns.GetAddOnMetadata", "GetPhysicalScreenSize",
    "UpdateAddOnMemoryUsage", "GetAddOnMemoryUsage", "C_AddOnProfiler", "Settings.OpenToCategory",
    "GetServerTime", "C_DateAndTime.GetSecondsUntilWeeklyReset", "C_DateAndTime.GetSecondsUntilDailyReset",
    "UnitGUID", "UnitLevel", "IsInInstance", "IsLoggedIn",
    -- Guild helpers (#39): without these the helper panel stays hidden and nothing is sent.
    "C_ChatInfo.RegisterAddonMessagePrefix", "C_ChatInfo.SendAddonMessage", "C_ChatInfo.IsAddonMessagePrefixRegistered",
    "C_ChatInfo.InChatMessagingLockdown", "UnitFullName", "UnitName", "GetNormalizedRealmName", "issecretvalue",
    "C_FriendList.GetNumFriends", "C_FriendList.GetFriendInfoByIndex", "C_FriendList.ShowFriends",
    "RegionalUniqueNamesEnabled", "Menu.ModifyMenu", "UnitPopupSharedUtil.GetFullPlayerName" }
  for _, path in ipairs(REQUIRED) do
    local ok, kind = has(path)
    record("api", ok, { what = path, type = kind, required = true })
  end
  for _, path in ipairs(OPTIONAL) do
    local ok, kind = has(path)
    record("api", ok and true or nil, { what = path, type = kind, required = false })
  end
  local listed = false
  if type(UISpecialFrames) == "table" then
    for _, n in ipairs(UISpecialFrames) do if n == "PuzzlesPeonsFrame" then listed = true end end
  end
  -- #123: while a panel is up the window's slot holds the Esc catcher, which counts as listed.
  if ns.UI and ns.UI.EscListed then listed = ns.UI.EscListed() end
  record("api", listed, { what = "PuzzlesPeonsFrame in UISpecialFrames (Esc closes it)" })
  if C_EventUtils and C_EventUtils.IsEventValid then
    for _, ev in ipairs({ "ADDON_LOADED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_LOGIN", "CHAT_MSG_ADDON" }) do
      local ok, valid = try(C_EventUtils.IsEventValid, ev)
      local item = { what = "event " .. ev }
      if ok then item.valid = valid else item.error = tostring(valid) end
      record("api", ok and valid == true, item)
    end
    -- The world events Candles are earned from (UI/Earn.lua). One the client does not have only switches
    -- that source off, so it is listed as skipped, not failed.
    for _, ev in ipairs({ "PLAYER_LOGIN", "PARTY_KILL", "CHAT_MSG_COMBAT_XP_GAIN", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP",
                          "UI_INFO_MESSAGE", "ENCOUNTER_START", "ENCOUNTER_END", "BOSS_KILL", "PVP_MATCH_COMPLETE",
                          "FRIENDLIST_UPDATE" }) do
      local ok, valid = try(C_EventUtils.IsEventValid, ev)
      local item = { what = "event " .. ev, required = false }
      if ok then item.valid = valid else item.error = tostring(valid) end
      record("api", (ok and valid == true) and true or nil, item)
    end
  end
  -- Guild helpers (#39): is our prefix registered (HelperNet does it at PLAYER_LOGIN), and what did the client
  -- answer to our sends so far? Nothing is sent by the check itself.
  local Net = ns.HelperNet
  if Net and ns.Helpers then
    local item = { what = "addon message prefix registered", prefix = ns.Helpers.PREFIX }
    local c = C_ChatInfo
    local okReg, reg = try(c and c.IsAddonMessagePrefixRegistered, ns.Helpers.PREFIX)
    item.isRegistered = okReg and reg or nil
    local st = Net.Status()
    item.registerResult = Net._state().registerResult
    item.lastSendResult, item.lastSendResultName = st.lastResult, st.resultName
    item.lastWhisperResult = st.lastWhisperResult
    if st.lastWhisperResult ~= nil then item.lastWhisperResultName = Net.ResultName(st.lastWhisperResult) end
    item.sent, item.received, item.me = st.sent, st.received, st.me
    item.dropped = st.dropped
    item.lastError = st.lastError
    if not st.available then record("api", nil, item)
    else record("api", okReg and reg == true, item) end
    local friends, count = Net.ReadWowFriends()
    local readable = 0
    for _ in pairs(friends or {}) do readable = readable + 1 end
    record("api", friends and (count == 0 or readable > 0), {
      what = "WoW friends list", count = count, readable = readable, required = false,
    })
  end
  -- #93: the Ranking Tournament's own prefix (UI/TournamentNet.lua registers it at PLAYER_LOGIN), its week, and what the
  -- client answered to its sends. Nothing is sent by the check itself.
  local TNet = ns.TournamentNet
  if TNet and ns.Tournament then
    local item = { what = "tournament prefix registered", prefix = TNet.PREFIX }
    local okReg, reg = try(C_ChatInfo and C_ChatInfo.IsAddonMessagePrefixRegistered, TNet.PREFIX)
    item.isRegistered = okReg and reg or nil
    local st = TNet.Status()
    item.registerResult, item.week = st.registerResult, st.week
    item.lastSendResult, item.lastWhisperResult = st.lastResult, st.lastWhisperResult
    if st.lastResult ~= nil and ns.HelperNet then item.lastSendResultName = ns.HelperNet.ResultName(st.lastResult) end
    item.sent, item.received, item.dropped, item.pending, item.lastError = st.sent, st.received, st.dropped, st.pending,
      st.lastError
    if not st.available then record("api", nil, item)
    else record("api", okReg and reg == true, item) end
  end
  done()
end

function steps.scale(done)
  local UI = ns.UI or {}
  local item = { what = "scale" }
  local ok, es = try(UIParent.GetEffectiveScale, UIParent)
  item.uiParentScale = ok and es or nil
  local wok, w = try(UIParent.GetWidth, UIParent)
  local hok, h = try(UIParent.GetHeight, UIParent)
  item.uiParentWidth, item.uiParentHeight = wok and w or nil, hok and h or nil
  local pok, pw, ph = try(GetPhysicalScreenSize)
  item.physicalWidth, item.physicalHeight = pok and pw or nil, pok and ph or nil
  local sok, s = try(UI.GetScale)
  item.windowScale = sok and s or nil
  local mok, m = try(UI.MinScale)
  item.minScale = mok and m or nil
  local frame = UI.frame
  local fok, fes = try(frame and frame.GetEffectiveScale, frame)
  item.windowEffectiveScale = fok and fes or nil
  -- One unit at effective scale 1 is (physical height / 768) pixels.
  if item.windowEffectiveScale and item.physicalHeight then
    item.cellPx = 64 * item.windowEffectiveScale * item.physicalHeight / 768
  end
  local cok, cx, cy = try(GetCursorPosition)
  if cok and cx and es and es > 0 then
    item.cursorX, item.cursorY = cx, cy
    item.cursorUiX, item.cursorUiY = cx / es, cy / es
  end
  local okScale = item.uiParentScale ~= nil and item.uiParentScale > 0 and item.windowScale ~= nil
    and item.minScale ~= nil and item.windowScale >= item.minScale - 0.001
  record("scale", okScale, item)
  if item.cellPx then
    record("scale", item.cellPx >= 35.5, { what = "board cell size in pixels at the current window scale", px = item.cellPx })
  end
  done()
end

-- Textures: SetTexture's return, GetTextureFileID, GetTextureFilePath and IsObjectLoaded for each file.
local function texturePaths()
  local list, seen = {}, {}
  local function add(kind, path, evolution)
    if type(path) == "string" and path ~= "" then
      local entry = seen[path:lower()]
      if not entry then
        entry = { kind = kind, path = path }
        seen[path:lower()] = entry
        list[#list + 1] = entry
      end
      if evolution then
        entry.evolutions = entry.evolutions or {}
        entry.evolutions[#entry.evolutions + 1] = evolution
      end
    end
  end
  local OA = ns.OrbArt
  for _, t in ipairs(sortedKeys(OA and OA.CUSTOM)) do add("orb", OA.Media(t)) end
  for _, n in ipairs({ "badge", "bar", "cell", "chevron", "cloud", "dropshadow", "flash", "glow", "lock", "plus", "pointer",
                       "portrait_ring", "ring", "spark", "spinner", "stage", "tape", "water" }) do
    if OA then add("effect", OA.Media(n)) end
  end
  -- #55: every layer of Gizzik's Prize-o-Matic (Recruit > Draw).
  local RU = ns.RecruitUI
  for _, n in ipairs(RU and RU.LAYERS or {}) do add("prize", RU.Tex(n)) end
  local ids = ns.AssetIds or {}
  for _, k in ipairs(sortedKeys(ids.textures)) do add("client", ids.textures[k]) end
  for _, k in ipairs(sortedKeys(ids.icons)) do add("icon", ids.icons[k]) end
  for _, t in ipairs(sortedKeys(ns.Orbs and ns.Orbs.info)) do add("orbIcon", ns.Orbs.info[t].icon) end
  -- What the player actually sees: portraits of every creature and enemy, item icons, the shell's own icons.
  for _, k in ipairs(sortedKeys(ns.Creatures)) do
    add("creatureIcon", ns.Creatures[k].icon, ns.EvolutionArt[k] and k or nil)
  end
  for _, k in ipairs(sortedKeys(ns.Enemies)) do add("enemyIcon", ns.Enemies[k].icon) end
  for _, k in ipairs(sortedKeys(ns.Items)) do add("itemIcon", type(ns.Items[k]) == "table" and ns.Items[k].icon) end
  -- Every other client path in content and theme tables (skill, action, supply, medal, dungeon and backdrop art).
  -- Recursive over plain tables only (frames are skipped), sorted for a stable report.
  local function walk(kind, t, seen, depth)
    if type(t) ~= "table" or seen[t] or depth > 6 or t.GetObjectType then return end
    seen[t] = true
    for _, k in ipairs(sortedKeys(t)) do
      local v = t[k]
      if type(v) == "string" then
        local low = v:lower()
        if low:find("^interface\\", 1, false) and not low:find("interface\\addons\\", 1, true) then add(kind, v) end
      elseif type(v) == "table" then
        walk(kind, v, seen, depth + 1)
      end
    end
  end
  local seenTables = {}
  -- Wave 10: and the holidays' banner emblems and gifts (#73, #94).
  for _, name in ipairs({ "Actives", "Leaders", "EnemyActions", "Supplies", "Items", "Dungeons", "Creatures", "Enemies",
                          "Orbs", "Theme", "MedalIcons", "EventDefs" }) do
    walk("content", ns[name], seenTables, 0)
  end
  if ns.UI and ns.UI.Data then walk("content", ns.UI.Data, seenTables, 0) end
  add("uiIcon", "Interface\\Icons\\INV_Sword_04") -- the battle screen's generic attack icon (a local constant)
  add("uiIcon", "Interface\\Icons\\INV_Misc_Map_01") -- wave 10: the Zones header's icon (UI/Data/Zones.lua's ZONE_ICON)
  local Theme = ns.Theme or {}
  for _, k in ipairs(sortedKeys(Theme.ICON_FALLBACK)) do add("uiIcon", Theme.ICON_FALLBACK[k]) end
  for _, k in ipairs(sortedKeys(Theme.TEXTURE_FALLBACK)) do add("uiTexture", Theme.TEXTURE_FALLBACK[k]) end
  return list
end

-- (Explicit ifs: `ok and v or nil` would turn a false v into nil.)
local function probeTexture(tex, path)
  local item = { path = path }
  local ok, set = try(tex.SetTexture, tex, path)
  if ok then item.setOk = set else item.error = tostring(set) end
  local idOk, id = try(tex.GetTextureFileID, tex)
  if idOk then item.fileID = id end
  local pOk, p = try(tex.GetTextureFilePath, tex)
  if pOk then item.filePath = p end
  local lOk, loaded = try(tex.IsObjectLoaded, tex)
  if lOk then item.loaded = loaded end
  return item
end

-- A file counts as found when SetTexture said true, or (if it returns nothing) the client knows a file
-- for it. The control row shows whether these signals tell a missing file apart.
local function textureFound(item)
  if item.error then return false end
  if item.setOk ~= nil then return item.setOk == true end
  if item.fileID ~= nil then return item.fileID ~= 0 end
  return nil
end

function steps.textures(done)
  local list = texturePaths()
  local textures = texturePool
  controlTexture = controlTexture or holder:CreateTexture(nil, "ARTWORK")
  local control = probeTexture(controlTexture,
    "Interface\\AddOns\\" .. ADDON .. "\\Media\\Orbs\\__selfcheck_missing__")
  local controlFound = textureFound(control)
  control.what = "control: a file that does not exist"
  local items = {}
  local i = 0
  -- Textures load asynchronously: IsObjectLoaded is sampled again once every file has been set.
  local function resample()
    for k, item in ipairs(items) do
      local ok, loaded = try(textures[k].IsObjectLoaded, textures[k])
      if ok then item.loadedLater = loaded end
    end
    local ok, loaded = try(controlTexture.IsObjectLoaded, controlTexture)
    if ok then control.loadedLater = loaded end
    done()
  end
  local function batch()
    for _ = 1, BATCH do
      i = i + 1
      local entry = list[i]
      if not entry then
        -- The control passes when the check can tell a missing file apart.
        local discriminates = controlFound == false
        record("textures", discriminates and true or nil, control)
        category("textures").discriminates = discriminates
        later("textures", done, 0.5, resample)
        return
      end
      textures[i] = textures[i] or holder:CreateTexture(nil, "ARTWORK")
      local item = probeTexture(textures[i], entry.path)
      item.kind = entry.kind
      item.evolutions = entry.evolutions
      items[i] = item
      record("textures", textureFound(item), item)
    end
    later("textures", done, TICK, batch)
  end
  batch()
end

-- Models: a small pool of tiny PlayerModels; each display gets OnModelLoaded or MODEL_TIMEOUT seconds.
function steps.models(done)
  local list = {}
  local creatures = ns.AssetIds and ns.AssetIds.creatures or {}
  for _, k in ipairs(sortedKeys(creatures)) do
    if type(creatures[k]) == "table" and creatures[k].display then
      local art, form = ns.EvolutionArt[k], ns.Creatures[k]
      list[#list + 1] = { key = k, display = creatures[k].display,
        evolution = art ~= nil, mapping = not art or (form and form.asset == k and form.icon == art.icon) or false,
        fallback = art and art.fallback }
    end
  end
  -- Control: a display that does not exist. It passes when the check reports it as not loaded.
  list[#list + 1] = { key = "control: display " .. CONTROL_DISPLAY .. " does not exist", display = CONTROL_DISPLAY,
    control = true }
  local animIds = ns.AssetIds and ns.AssetIds.anims or {}
  local animNames = {}
  for _, n in ipairs(USED_ANIMS) do if animIds[n] then animNames[#animNames + 1] = n end end
  for _, n in ipairs(sortedKeys(animIds)) do
    local used = false
    for _, u in ipairs(USED_ANIMS) do if u == n then used = true end end
    if not used then animNames[#animNames + 1] = n end
  end

  if not modelPool then
    modelPool = {}
    for _ = 1, MODEL_POOL do
      local ok, m = pcall(CreateFrame, "PlayerModel", nil, holder)
      if ok and m then
        m:SetSize(2, 2)
        m:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, 0)
        local slot = { model = m, key = nil }
        if m.HasScript and m:HasScript("OnModelLoaded") then
          m:SetScript("OnModelLoaded", function() if slot.key then slot.loaded = true end end)
        end
        modelPool[#modelPool + 1] = slot
      end
    end
  end
  local pool = modelPool
  for _, slot in ipairs(pool) do
    slot.key, slot.loaded = nil, false
    pcall(slot.model.Show, slot.model)
  end
  if #pool == 0 then
    record("models", false, { what = "CreateFrame(\"PlayerModel\")", error = "could not create a model frame" })
    done()
    return
  end

  local function finish(slot)
    local m = slot.model
    local entry = slot.entry
    local item = { key = entry.key, display = entry.display, evolution = entry.evolution,
      mapping = entry.mapping, fallback = entry.fallback, loaded = slot.loaded and true or false,
      seconds = math.floor((now() - slot.started) * 100 + 0.5) / 100 }
    local ok, fileID = try(m.GetModelFileID, m)
    if ok then item.fileID = fileID end
    local dok, displayInfo = try(m.GetDisplayInfo, m)
    if dok then item.displayInfo = displayInfo end
    local has, lacks = {}, {}
    if m.HasAnimation then
      for _, n in ipairs(animNames) do
        local aok, yes = pcall(m.HasAnimation, m, animIds[n])
        if aok and yes then has[#has + 1] = n else lacks[#lacks + 1] = n end
      end
      item.anims = table.concat(has, " ")
      item.lacksUsed = {}
      for _, n in ipairs(USED_ANIMS) do
        for _, l in ipairs(lacks) do if l == n then item.lacksUsed[#item.lacksUsed + 1] = n end end
      end
      item.lacksUsed = table.concat(item.lacksUsed, " ")
    end
    local found = item.loaded or (item.fileID ~= nil and item.fileID ~= 0)
    if entry.control then
      item.control = true
      category("models").discriminates = not found
      record("models", (not found) and true or nil, item)
    else
      record("models", found and entry.mapping ~= false, item)
    end
    slot.key, slot.entry, slot.loaded = nil, nil, false
    pcall(m.ClearModel, m)
  end

  local i = 0
  local function tick()
    local busy = false
    for _, slot in ipairs(pool) do
      if slot.key then
        if slot.loaded or now() - slot.started >= MODEL_TIMEOUT then
          local ok, err = pcall(finish, slot)
          if not ok then
            record("models", false, { key = slot.key, error = tostring(err) })
            slot.key, slot.entry = nil, nil
          end
        else
          busy = true
        end
      end
      if not slot.key and list[i + 1] then
        i = i + 1
        local entry = list[i]
        slot.key, slot.entry, slot.loaded, slot.started = entry.key, entry, false, now()
        local ok, err = pcall(slot.model.SetDisplayInfo, slot.model, entry.display)
        if not ok then
          -- An error for the control display is the client saying it does not exist: a pass.
          record("models", entry.control and true or false, { key = entry.key, display = entry.display,
            control = entry.control, evolution = entry.evolution, mapping = entry.mapping,
            fallback = entry.fallback, error = tostring(err) })
          slot.key, slot.entry = nil, nil
        else
          busy = true
        end
      end
    end
    if busy or list[i + 1] then
      later("models", done, 0.1, tick)
    else
      for _, slot in ipairs(pool) do pcall(slot.model.Hide, slot.model) end
      done()
    end
  end
  tick()
end

-- Sounds: only on request, only when they would be audible anyway.
local function cvar(name)
  local get = (C_CVar and C_CVar.GetCVar) or GetCVar
  local ok, v = try(get, name)
  return ok and v or nil
end

function steps.sounds(done)
  if not report.sound then
    record("sounds", nil, { what = "not requested (type /pp check sound)" })
    done()
    return
  end
  local settings = db() and db().settings or {}
  if settings.sound == false or cvar("Sound_EnableAllSound") == "0" or cvar("Sound_EnableSFX") == "0" then
    record("sounds", nil, { what = "skipped: sound is off (game sound effects or the addon's Sound setting)" })
    say(NAME .. ": sound check skipped because sound is off.")
    done()
    return
  end
  local list = {}
  local ids = ns.AssetIds or {}
  for _, k in ipairs(sortedKeys(ids.soundKits)) do
    local v = ids.soundKits[k]
    if type(v) == "table" then
      for n, id in ipairs(v) do list[#list + 1] = { kind = "kit", key = k .. "#" .. n, id = id, alert = ALERT_KITS[k] } end
    else
      list[#list + 1] = { kind = "kit", key = k, id = v, alert = ALERT_KITS[k] }
    end
  end
  for _, k in ipairs(sortedKeys(ids.sounds)) do
    local v = ids.sounds[k]
    if type(v) == "table" then
      for n, id in ipairs(v) do list[#list + 1] = { kind = "file", key = k .. "#" .. n, id = id } end
    else
      list[#list + 1] = { kind = "file", key = k, id = v }
    end
  end
  local i = 0
  local function batch()
    for _ = 1, 2 do
      i = i + 1
      local s = list[i]
      if not s then
        done()
        return
      end
      local item = { kind = s.kind, key = s.key, id = s.id }
      if s.alert then
        item.what = "not played: players hear it as a real alert"
        record("sounds", nil, item)
      else
        local fn = s.kind == "kit" and PlaySound or PlaySoundFile
        if not fn then
          -- A missing PlaySound is a failure; a missing PlaySoundFile only means file ids can't be checked.
          item.what = s.kind == "kit" and "PlaySound is missing" or "PlaySoundFile is missing"
          local ok = nil
          if s.kind == "kit" then ok = false end
          record("sounds", ok, item)
        else
          local ok, willPlay, handle = try(fn, s.id, "SFX")
          if ok then item.willPlay = willPlay else item.error = tostring(willPlay) end
          if ok and handle and StopSound then pcall(StopSound, handle) end
          record("sounds", ok and willPlay == true, item)
        end
      end
    end
    later("sounds", done, TICK, batch)
  end
  batch()
end

local fontProbe   -- one FontString, reused by later runs

function steps.fonts(done)
  if not fontProbe then
    fontProbe = holder:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    fontProbe:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, 0)
  end
  local fs = fontProbe
  fs:SetAlpha(0)
  fs:Hide()
  fs:SetFontObject("GameFontNormal")
  fs:SetWidth(0)
  fs:SetText(FONT_PROBE.text)
  local wok, width = try(fs.GetStringWidth, fs)
  local lok, lineHeight = try(fs.GetLineHeight, fs)
  local e = FONT_PROBE.expected
  record("fonts", wok and type(width) == "number", { what = "GameFontNormal width and line height", text = FONT_PROBE.text,
    width = wok and width or nil, lineHeight = lok and lineHeight or nil, expectedWidth = e.width, expectedLineHeight = e.lineHeight })
  if fs.SetWordWrap then fs:SetWordWrap(true) end
  fs:SetWidth(FONT_PROBE.wrapWidth)
  fs:SetText(FONT_PROBE.wrapText)
  local hok, height = try(fs.GetStringHeight, fs)
  local nok, lines = try(fs.GetNumLines, fs)
  record("fonts", hok and type(height) == "number", { what = "wrapped at " .. FONT_PROBE.wrapWidth .. " px", text = FONT_PROBE.wrapText,
    height = hok and height or nil, lines = nok and lines or nil, expectedHeight = e.wrapHeight, expectedLines = e.wrapLines })
  fs:SetText("")
  done()
end

-- Candles from ordinary play: nothing here can be checked offline, so every raw value is stored.
function steps.candles(done)
  local function value(fn, ...)
    local ok, v = try(fn, ...)
    if not ok then return nil end
    if issecretvalue and issecretvalue(v) then return "(secret)" end
    return v
  end
  local t = value(GetServerTime)
  record("candles", type(t) == "number" and t > 0, { what = "GetServerTime", value = t })
  local dt = C_DateAndTime or {}
  local week = value(dt.GetSecondsUntilWeeklyReset)
  local day = value(dt.GetSecondsUntilDailyReset)
  -- Missing or odd reset times are not a failure: the core falls back to fixed UTC resets.
  record("candles", (type(week) == "number" and week > 0 and week <= 604800) and true or nil,
    { what = "seconds until the weekly reset", value = week })
  record("candles", (type(day) == "number" and day > 0 and day <= 86400) and true or nil,
    { what = "seconds until the daily reset", value = day })
  local guid = value(UnitGUID, "player")
  record("candles", type(guid) == "string" and guid:find("^Player%-") ~= nil, { what = "UnitGUID(\"player\")", value = guid })
  record("candles", type(value(UnitLevel, "player")) == "number", { what = "UnitLevel(\"player\")", value = value(UnitLevel, "player") })
  local ok, inside, kind = try(IsInInstance)
  record("candles", ok and true or false, { what = "IsInInstance", inside = ok and inside or nil, kind = ok and kind or nil })
  record("candles", issecretvalue ~= nil and true or nil, { what = "issecretvalue exists (payload values are checked with it)" })
  -- The client strings the detection builds its patterns from (its own English is the fallback).
  for _, name in ipairs({ "COMBATLOG_XPGAIN_FIRSTPERSON", "ERR_ZONE_EXPLORED", "ERR_ZONE_EXPLORED_XP" }) do
    local text = _G[name]
    record("candles", type(text) == "string" and true or nil, { what = "client string " .. name, value = text })
  end
  local earn = ns.Earn
  local item = { what = "this session: world events seen and Candles paid" }
  for k, v in pairs(earn and earn.stats or {}) do item[k] = v end
  record("candles", earn ~= nil and (earn.stats.errors or 0) == 0 and (earn.stats.registered or 0) > 0, item)
  local data = ns.UI and ns.UI.Data
  if data and data.currency then
    local cok, info = try(data.currency)
    record("candles", cok and type(info) == "table", { what = "balance and meter",
      balance = cok and info.balance or nil, meter = cok and info.meter or nil, error = (not cok) and tostring(info) or nil })
  end
  done()
end

function steps.memory(done)
  local item = { what = "memory" }
  if UpdateAddOnMemoryUsage then pcall(UpdateAddOnMemoryUsage) end
  if GetAddOnMemoryUsage then
    local ok, kb = try(GetAddOnMemoryUsage, ADDON)
    if ok then item.addonKB = kb end
  end
  local ok, total = try(collectgarbage, "count")
  if ok then item.luaHeapKB = total end
  record("memory", item.addonKB ~= nil or item.luaHeapKB ~= nil, item)
  done()
end

---------------------------------------------------------------------------------------------------
-- Driver
---------------------------------------------------------------------------------------------------

-- plain: no colour codes (the problem report's text box shows them as typed).
local function summaryLine(name, rep, plain)
  rep = rep or report
  local c = type(rep) == "table" and type(rep.results) == "table" and rep.results[name] or nil
  if type(c) ~= "table" then return nil end
  local text = string.format("  %s: %d ok", name, tonumber(c.pass) or 0)
  if (tonumber(c.fail) or 0) > 0 then
    text = text .. string.format(plain and ", %d failed" or ", |cffff5555%d failed|r", c.fail)
  end
  if (tonumber(c.skip) or 0) > 0 then text = text .. string.format(", %d skipped", c.skip) end
  if name == "fonts" and type(c.items) == "table" then
    -- The numbers themselves, beside the emulator's, so the first in-client run can calibrate it.
    local a, b = type(c.items[1]) == "table" and c.items[1] or {}, type(c.items[2]) == "table" and c.items[2] or {}
    local function n(v)
      if type(v) ~= "number" then return "?" end
      if v == math.floor(v) then return string.format("%d", v) end
      return string.format("%.1f", v)
    end
    text = text .. string.format(" (width %s, emulator %s; line %s, %s; wrapped %s px / %s lines, %s / %s)",
      n(a.width), n(a.expectedWidth), n(a.lineHeight), n(a.expectedLineHeight), n(b.height), n(b.lines),
      n(b.expectedHeight), n(b.expectedLines))
  end
  if (name == "textures" or name == "models") and c.discriminates == false then
    text = text .. " (the missing control was not flagged, so these results prove little)"
  end
  return text
end

-- #121: a saved report's per-category lines for the problem report, without colour codes. Each failed check adds one
-- line naming it (what failed, and its error when it has one), at most `maxFails` (default 8) in all.
function SelfCheck.SummaryLines(rep, maxFails)
  local out = {}
  if type(rep) ~= "table" or type(rep.results) ~= "table" then return out end
  local fails, limit = 0, maxFails or 8
  for _, name in ipairs(ORDER) do
    local line = summaryLine(name, rep, true)
    if line then out[#out + 1] = line end
    local c = rep.results[name]
    for _, item in ipairs(type(c) == "table" and type(c.items) == "table" and c.items or {}) do
      if type(item) == "table" and item.ok == false and fails < limit then
        fails = fails + 1
        local err = item.error ~= nil and (": " .. tostring(item.error)) or ""
        out[#out + 1] = "    failed: " .. tostring(item.what or "?") .. err
      end
    end
  end
  return out
end

local function finishAll()
  running = false
  report.done = true
  report.finished = time and time() or nil
  if holder then holder:Hide() end
  say(NAME .. " self-check finished (" .. tostring(report.build) .. "):")
  for _, name in ipairs(ORDER) do
    local line = summaryLine(name)
    if line then say(line) end
  end
  -- #115: what the battle's input watchdog found, if it ever had to give the board its input back.
  local data = ns.UI and ns.UI.Data
  local watch = data and data.inputWatch and data.inputWatch()
  local last = watch and type(watch.last) == "table" and watch.last or nil
  if last then
    say(string.format("  board input: restored %d time(s), last %s after %s", tonumber(watch.count) or 0,
      tostring(last.what), (last.events ~= nil and last.events ~= "") and last.events or "no events"))
    say("  " .. tostring(last.state))
  end
  local healed = watch and type(watch.healed) == "table" and watch.healed or nil
  if healed then
    say(string.format("  battle screen: a stale hiding flag cleared %d time(s), last %s", tonumber(watch.healCount) or 0,
      tostring(healed.what)))
  end
  say(NAME .. ": the full report is saved. It is now safe to /reload or log out.")
  say(NAME .. ": to send this report, type|cffffd100/pp report|r and copy the text.")
end

local function runCategory(k)
  local name = ORDER[k]
  if not name then
    local ok, err = pcall(finishAll)
    if not ok then
      running = false
      report.error = tostring(err)
    end
    return
  end
  local called = false
  local function done()
    if called then return end
    called = true
    if not after(TICK, function() runCategory(k + 1) end) then runCategory(k + 1) end
  end
  local ok, err = pcall(steps[name], done)
  if not ok then
    record(name, false, { what = "the check itself failed", error = tostring(err) })
    done()
  end
end

function SelfCheck.IsRunning() return running end

function SelfCheck.Run(opts)
  if running then return false, "running" end
  -- Without a loaded game (ns.loadError) the report still goes into the saved table, beside the data as read.
  -- #121: saved data that is not a table at all is never replaced; the report then lives for this session only.
  if db() == nil then PuzzlesPeonsDB = {} end
  local saved = type(db()) == "table" and db() or {}
  opts = opts or {}
  running = true
  if not holder then
    -- A 2 x 2 frame in the bottom-left corner: shown (a hidden model may never load) but out of the way.
    holder = CreateFrame("Frame", nil, UIParent)
    holder:SetSize(2, 2)
    holder:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
    holder:SetFrameStrata("BACKGROUND")
  end
  holder:Show()
  report = { build = "unknown", time = time and time() or nil, done = false, sound = opts.sound and true or false,
    results = {} }
  saved.selfCheck = report
  say(NAME .. ": running the self-check" .. (report.sound and " (with sounds)" or "") ..
    ". It takes a few seconds; keep playing if you like.")
  local ok, err = pcall(runCategory, 1)
  if not ok then
    running = false
    report.error = tostring(err)
    say(NAME .. ": the self-check stopped: " .. tostring(err))
  end
  return true
end
