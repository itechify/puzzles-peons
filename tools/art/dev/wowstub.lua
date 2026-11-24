-- A minimal fake of the WoW UI API, for running the addon's UI code headlessly under Lua 5.1.
-- It is a development fixture for the battle screen (BoardView, Battle, Sequencer, Models), NOT an
-- emulator: it models frames, anchors, scales, visibility, scripts, OnUpdate and timers well enough
-- to drive a drag and a turn presentation. It proves nothing about client fidelity.
--
-- Unknown widget methods do not error; they are recorded in W.unknown so the run can list them for
-- review against the Blizzard API docs.

local W = { frames = {}, unknown = {}, time = 0, timers = {}, cursorX = 0, cursorY = 0, mouseDown = false,
  sounds = {}, hideOrder = "parentFirst" }

local unpack = unpack or table.unpack

------------------------------------------------------------------------ geometry

local function effScale(o)
  local s = 1
  while o do
    s = s * (o._scale or 1)
    o = o._parent
  end
  return s
end

local POINT = {
  TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 },
  LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 }, RIGHT = { 1, 0.5 },
  BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 },
}

-- Screen rect {l, b, r, t} in screen units (what GetCursorPosition returns).
local function rect(o, depth)
  depth = (depth or 0) + 1
  if depth > 60 then error("anchor loop") end
  if o._isRoot then
    local s = effScale(o)
    return { 0, 0, o._w * s, o._h * s }
  end
  local s = effScale(o)
  local w, h = (o._w or 0) * s, (o._h or 0) * s
  local pts = o._points
  if not pts or #pts == 0 then
    return { 0, 0, w, h }
  end
  local l, b, r, t
  for _, p in ipairs(pts) do
    local rel = p.rel or o._parent
    local rr = rel and rect(rel, depth) or { 0, 0, 0, 0 }
    local rp = POINT[p.relPoint] or POINT[p.point]
    local ax = rr[1] + (rr[3] - rr[1]) * rp[1] + p.x * s
    local ay = rr[2] + (rr[4] - rr[2]) * rp[2] + p.y * s
    local mp = POINT[p.point]
    if mp[1] == 0 then l = ax elseif mp[1] == 1 then r = ax else l = l or (ax - w / 2); r = r or (ax + w / 2) end
    if mp[2] == 0 then b = ay elseif mp[2] == 1 then t = ay else b = b or (ay - h / 2); t = t or (ay + h / 2) end
  end
  if l and not r then r = l + w end
  if r and not l then l = r - w end
  if b and not t then t = b + h end
  if t and not b then b = t - h end
  return { l or 0, b or 0, r or w, t or h }
end
W.rect = rect

------------------------------------------------------------------------ objects

local Object = {}
local function method(name, fn) Object[name] = fn end

local mt = {
  __index = function(o, k)
    local f = Object[k]
    if f then return f end
    if type(k) == "string" and k:match("^%u") then
      W.unknown[(o._otype or "?") .. ":" .. k] = true
      return function() return nil end
    end
    return nil
  end,
}

local function new(otype, parent, name)
  local o = setmetatable({ _otype = otype, _parent = parent, _shown = true, _alpha = 1, _scale = 1,
    _w = 0, _h = 0, _points = {}, _scripts = {}, _children = {}, _regions = {}, _level = 0, _name = name }, mt)
  if parent then
    o._level = (parent._level or 0) + 1
    table.insert(parent._children, o)
  end
  W.frames[#W.frames + 1] = o
  return o
end

method("GetObjectType", function(o) return o._otype end)
method("GetName", function(o) return o._name end)
method("SetSize", function(o, w, h) o._w, o._h = w, h end)
method("SetWidth", function(o, w) o._w = w end)
method("SetHeight", function(o, h) o._h = h end)
method("GetWidth", function(o) local r = rect(o); return (r[3] - r[1]) / effScale(o) end)
method("GetHeight", function(o) local r = rect(o); return (r[4] - r[2]) / effScale(o) end)
method("GetSize", function(o) return o:GetWidth(), o:GetHeight() end)
method("SetPoint", function(o, point, rel, relPoint, x, y)
  if type(rel) == "number" then rel, relPoint, x, y = nil, nil, rel, relPoint end
  if type(relPoint) == "number" then relPoint, x, y = nil, relPoint, x end
  if type(rel) == "string" then rel = _G[rel] end
  local p = { point = point, rel = rel, relPoint = relPoint or point, x = x or 0, y = y or 0 }
  for k, q in ipairs(o._points) do
    if q.point == point then o._points[k] = p return end
  end
  table.insert(o._points, p)
end)
method("ClearAllPoints", function(o) o._points = {} end)
method("SetAllPoints", function(o, rel)
  rel = rel or o._parent
  o._points = { { point = "TOPLEFT", rel = rel, relPoint = "TOPLEFT", x = 0, y = 0 },
    { point = "BOTTOMRIGHT", rel = rel, relPoint = "BOTTOMRIGHT", x = 0, y = 0 } }
end)
method("GetNumPoints", function(o) return #o._points end)
method("GetPoint", function(o, i)
  local p = o._points[i or 1]
  if p then return p.point, p.rel, p.relPoint, p.x, p.y end
end)
method("GetLeft", function(o) if #o._points == 0 and not o._isRoot then return nil end return rect(o)[1] / effScale(o) end)
method("GetBottom", function(o) if #o._points == 0 and not o._isRoot then return nil end return rect(o)[2] / effScale(o) end)
method("GetRight", function(o) return rect(o)[3] / effScale(o) end)
method("GetTop", function(o) if #o._points == 0 and not o._isRoot then return nil end return rect(o)[4] / effScale(o) end)
method("GetCenter", function(o) local r = rect(o); local s = effScale(o); return (r[1] + r[3]) / 2 / s, (r[2] + r[4]) / 2 / s end)
method("SetScale", function(o, s) o._scale = s end)
method("GetScale", function(o) return o._scale end)
method("GetEffectiveScale", function(o) return effScale(o) end)
method("SetAlpha", function(o, a) o._alpha = a end)
method("GetAlpha", function(o) return o._alpha end)

local function visible(o)
  while o do
    if not o._shown then return false end
    o = o._parent
  end
  return true
end

local function fireTree(o, script, wasVisible)
  -- Fires OnShow/OnHide on o and on descendants whose visibility changed.
  local order = W.hideOrder
  local function fire(x)
    local fn = x._scripts[script]
    if fn then fn(x) end
  end
  local function walk(x)
    if order == "parentFirst" then fire(x) end
    for _, c in ipairs(x._children) do
      if c._shown then walk(c) end
    end
    if order ~= "parentFirst" then fire(x) end
  end
  walk(o)
end

method("Show", function(o)
  if o._shown then return end
  local before = visible(o)
  o._shown = true
  if not before and visible(o) then fireTree(o, "OnShow") end
end)
method("Hide", function(o)
  if not o._shown then return end
  local before = visible(o)
  o._shown = false
  if before then
    -- Fire OnHide with the frame still considered hidden.
    fireTree(o, "OnHide")
  end
end)
method("SetShown", function(o, b) if b then o:Show() else o:Hide() end end)
method("IsShown", function(o) return o._shown end)
method("IsVisible", function(o) return visible(o) end)
method("SetScript", function(o, name, fn) o._scripts[name] = fn end)
method("GetScript", function(o, name) return o._scripts[name] end)
method("HookScript", function(o, name, fn)
  local old = o._scripts[name]
  o._scripts[name] = function(...) if old then old(...) end fn(...) end
end)
method("HasScript", function(o, name)
  if name == "OnModelLoaded" then return o._otype == "PlayerModel" end
  return true
end)
method("SetParent", function(o, p)
  local old = o._parent
  if old then
    for k, c in ipairs(old._children) do if c == o then table.remove(old._children, k) break end end
  end
  o._parent = p
  if p then table.insert(p._children, o) end
end)
method("GetParent", function(o) return o._parent end)
method("SetFrameLevel", function(o, l) o._level = l end)
method("GetFrameLevel", function(o) return o._level end)
method("SetFrameStrata", function(o, s) o._strata = s end)
method("GetFrameStrata", function(o) while o do if o._strata then return o._strata end o = o._parent end return "MEDIUM" end)
method("Raise", function() end)
method("EnableMouse", function(o, b) o._mouse = b end)
method("IsMouseEnabled", function(o) return o._mouse end)
method("RegisterForClicks", function() end)
method("RegisterForDrag", function() end)
method("SetClipsChildren", function(o, b) o._clips = b end)
method("SetMovable", function() end)
method("SetResizable", function() end)
method("SetClampedToScreen", function() end)
method("SetToplevel", function() end)
method("SetUserPlaced", function() end)
method("SetDontSavePosition", function() end)
method("SetHitRectInsets", function() end)
method("RegisterEvent", function(o, e) o._events = o._events or {}; o._events[e] = true end)
method("UnregisterEvent", function(o, e) if o._events then o._events[e] = nil end end)
method("IsEventRegistered", function(o, e) return o._events and o._events[e] end)
method("StartMoving", function() end)
method("StopMovingOrSizing", function() end)
method("SetEnabled", function(o, b) o._enabled = b end)
method("Enable", function(o) o._enabled = true end)
method("Disable", function(o) o._enabled = false end)
method("IsEnabled", function(o) return o._enabled ~= false end)
method("Click", function(o, btn) local fn = o._scripts.OnClick; if fn then fn(o, btn or "LeftButton") end end)
method("GetChildren", function(o) return unpack(o._children) end)
method("SetBackdrop", function() end)
method("SetBackdropColor", function() end)
method("SetBackdropBorderColor", function() end)
method("ApplyBackdrop", function() end)

-- Regions
local function region(o, otype, layer, sub)
  local r = new(otype, o)
  r._layer = layer
  r._sub = sub or 0
  r._isRegion = true
  table.insert(o._regions, r)
  return r
end
method("CreateTexture", function(o, name, layer, template, sub) return region(o, "Texture", layer, sub) end)
method("CreateMaskTexture", function(o) return region(o, "MaskTexture") end)
method("CreateFontString", function(o, name, layer, template) local r = region(o, "FontString", layer); r._text = ""; return r end)
method("CreateLine", function(o) return region(o, "Line") end)
method("SetTexture", function(o, t) o._texture = t; return true end)
method("GetTexture", function(o) return o._texture end)
method("SetColorTexture", function(o, r, g, b, a) o._texture = "color"; o._color = { r, g, b, a } end)
method("SetTexCoord", function(o, ...) o._texcoord = { ... } end)
method("SetVertexColor", function(o, r, g, b, a) o._vc = { r, g, b, a } end)
method("GetVertexColor", function(o) local c = o._vc or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] or 1 end)
method("SetBlendMode", function(o, m) o._blend = m end)
method("SetDrawLayer", function(o, l, sub) o._layer = l; if sub then o._sub = sub end end)
method("SetRotation", function(o, r) o._rot = r end)
method("SetDesaturated", function(o, b) o._desat = b end)
method("SetMask", function(o, m) o._mask = m end)
method("AddMaskTexture", function() end)
method("RemoveMaskTexture", function() end)
method("SetAtlas", function(o, a) o._texture = a; return true end)
method("SetHorizTile", function() end)
method("SetVertTile", function() end)
method("SetGradient", function() end)
method("SetSnapToPixelGrid", function() end)
method("SetTexelSnappingBias", function() end)
-- FontStrings
method("SetFont", function(o, f, s, fl) o._font = { f, s, fl }; return true end)
method("SetFontObject", function(o, f) o._fontObject = f end)
method("GetFont", function(o) local f = o._font or { "Fonts\\FRIZQT__.TTF", 12, "" }; return f[1], f[2], f[3] end)
method("SetText", function(o, t)
  if t ~= nil and type(t) ~= "string" and type(t) ~= "number" then error("SetText with " .. type(t), 2) end
  o._text = t and tostring(t) or ""
end)
method("SetFormattedText", function(o, fmt, ...) o._text = string.format(fmt, ...) end)
method("GetText", function(o) return o._text end)
method("SetTextColor", function(o, r, g, b, a) o._tc = { r, g, b, a } end)
method("SetJustifyH", function() end)
method("SetJustifyV", function() end)
method("SetWordWrap", function() end)
method("SetNonSpaceWrap", function() end)
method("SetMaxLines", function() end)
method("SetSpacing", function() end)
method("SetShadowOffset", function() end)
method("SetShadowColor", function() end)
method("GetStringWidth", function(o) return #(o._text or "") * 6 end)
method("GetStringHeight", function() return 12 end)
method("GetUnboundedStringWidth", function(o) return #(o._text or "") * 6 end)
method("SetIndentedWordWrap", function() end)
-- Animation groups
method("CreateAnimationGroup", function(o) local g = new("AnimationGroup", nil); g._target = o; return g end)
method("CreateAnimation", function(o, kind) return new("Animation", nil) end)
method("Play", function(o) o._playing = true end)
method("Stop", function(o) o._playing = false end)
method("IsPlaying", function(o) return o._playing end)
method("SetLooping", function() end)
method("SetDuration", function() end)
method("SetFromAlpha", function() end)
method("SetToAlpha", function() end)
method("SetStartDelay", function() end)
method("SetOrder", function() end)
method("SetSmoothing", function() end)
method("SetScaleFrom", function() end)
method("SetScaleTo", function() end)
method("SetOffset", function() end)
method("SetOrigin", function() end)
method("SetChildKey", function() end)
method("SetTarget", function() end)
method("SetToFinalAlpha", function() end)
-- Models
method("SetDisplayInfo", function(o, id)
  o._display = id
  o._fileId = (id and id > 0) and (100000 + id) or 0
  -- Loads asynchronously: fire OnModelLoaded on the next tick, unless the id is a known-bad one.
  if id ~= W.badDisplay then
    table.insert(W.timers, { at = W.time + 0.05, fn = function()
      local fn = o._scripts.OnModelLoaded
      if fn then fn(o) end
    end })
  else
    o._fileId = 0
  end
end)
method("GetModelFileID", function(o) return o._fileId end)
method("ClearModel", function(o) o._display = nil; o._fileId = nil end)
method("SetPortraitZoom", function() end)
method("SetCamDistanceScale", function() end)
method("SetPosition", function() end)
method("SetFacing", function(o, f) o._facing = f end)
method("SetAnimation", function(o, a) o._anim = a end)
method("HasAnimation", function(o, a) return true end)
method("SetModelAlpha", function(o, a) o._modelAlpha = a end)
method("SetKeepModelOnHide", function() end)
method("SetRotation", function(o, r) o._rot = r end)
-- Tooltip
method("SetOwner", function(o, owner) o._owner = owner end)
method("AddLine", function() end)
method("AddDoubleLine", function() end)
method("ClearLines", function() end)
method("NumLines", function() return 0 end)

------------------------------------------------------------------------ globals

function W.install(screenW, screenH, uiScale)
  local root = new("Frame", nil, "UIParent")
  root._isRoot = true
  root._scale = uiScale or 1
  root._w, root._h = screenW / (uiScale or 1), screenH / (uiScale or 1)
  _G.UIParent = root
  _G.CreateFrame = function(otype, name, parent, template)
    local o = new(otype or "Frame", parent or nil, name)
    if name then _G[name] = o end
    if otype == "GameTooltip" then o._shown = false end
    return o
  end
  _G.GameTooltip = _G.CreateFrame("GameTooltip", "GameTooltip", root)
  _G.GameTooltip._shown = false
  _G.UISpecialFrames = {}
  _G.SlashCmdList = {}
  _G.GetCursorPosition = function() return W.cursorX, W.cursorY end
  _G.IsMouseButtonDown = function(b) return W.mouseDown end
  _G.GetTime = function() return W.time end
  _G.time = function() return 1700000000 + math.floor(W.time) end
  _G.C_Timer = { After = function(t, fn) table.insert(W.timers, { at = W.time + t, fn = fn }) end }
  _G.PlaySound = function(id, ch) table.insert(W.sounds, { "kit", id }); return true end
  _G.PlaySoundFile = function(id, ch) table.insert(W.sounds, { "file", id }); return true end
  _G.SOUNDKIT = { IG_MAINMENU_OPTION_CHECKBOX_ON = 856, IG_MAINMENU_OPTION_CHECKBOX_OFF = 857, PUT_DOWN_GEMS = 1204 }
  _G.geterrorhandler = function() return function(e) print("ERRORHANDLER: " .. tostring(e)) end end
  _G.C_AddOns = { GetAddOnMetadata = function() return "0.1.0" end }
  _G.C_EventUtils = { IsEventValid = function() return true end }
  _G.Settings = nil
  _G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
  return root
end

-- Advances time: timers, then OnUpdate on every visible frame.
function W.tick(dt)
  W.time = W.time + dt
  local due = {}
  local keep = {}
  for _, t in ipairs(W.timers) do
    if t.at <= W.time then due[#due + 1] = t else keep[#keep + 1] = t end
  end
  W.timers = keep
  table.sort(due, function(a, b) return a.at < b.at end)
  for _, t in ipairs(due) do t.fn() end
  local list = {}
  for _, f in ipairs(W.frames) do
    if f._scripts.OnUpdate and visible(f) then list[#list + 1] = f end
  end
  for _, f in ipairs(list) do
    local fn = f._scripts.OnUpdate
    if fn and visible(f) then fn(f, dt) end
  end
end

function W.run(seconds, dt)
  dt = dt or (1 / 60)
  local n = math.floor(seconds / dt + 0.5)
  for _ = 1, n do W.tick(dt) end
end

-- Number of frames with an OnUpdate script that would run now.
function W.activeUpdates()
  local n, names = 0, {}
  for _, f in ipairs(W.frames) do
    if f._scripts.OnUpdate and visible(f) then
      n = n + 1
      names[#names + 1] = f._otype .. (f._name and ("(" .. f._name .. ")") or "")
    end
  end
  return n, names
end

function W.fire(event, ...)
  for _, f in ipairs(W.frames) do
    if f._events and f._events[event] and f._scripts.OnEvent then f._scripts.OnEvent(f, event, ...) end
  end
end

-- Moves the cursor to the screen position of a point in a frame's own coordinates (x right, y down
-- from its top-left).
function W.cursorAt(frame, x, y)
  local r = rect(frame)
  local s = effScale(frame)
  W.cursorX = r[1] + x * s
  W.cursorY = r[4] - y * s
end

------------------------------------------------------------------------ snapshot dump
-- Writes every visible region as a TSV line for tools/art/dev/render.py.
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, TOOLTIP = 8 }

local function effAlpha(o)
  local a = 1
  while o do a = a * (o._alpha or 1); o = o._parent end
  return a
end

local function clipRect(o)
  local c
  local p = o._parent
  while p do
    if p._clips then
      local r = rect(p)
      if not c then c = { r[1], r[2], r[3], r[4] } else
        c = { math.max(c[1], r[1]), math.max(c[2], r[2]), math.min(c[3], r[3]), math.min(c[4], r[4]) }
      end
    end
    p = p._parent
  end
  return c
end

local function strataOf(o)
  while o do
    if o._strata then return o._strata end
    o = o._parent
  end
  return "MEDIUM"
end

function W.dump(path)
  local out = assert(io.open(path, "w"))
  for _, o in ipairs(W.frames) do
    if o._isRegion and visible(o) then
      local parent = o._parent
      local r = rect(o)
      local a = effAlpha(o)
      local kind, what = nil, nil
      local vc = o._vc or { 1, 1, 1, 1 }
      local cr, cg, cb, ca = vc[1] or 1, vc[2] or 1, vc[3] or 1, (vc[4] or 1)
      if o._otype == "Texture" and o._texture then
        if o._texture == "color" then
          kind = "color"
          local c = o._color
          cr, cg, cb, ca = c[1] * cr, c[2] * cg, c[3] * cb, (c[4] or 1) * ca
          what = "-"
        else
          kind, what = "tex", o._texture
        end
      elseif o._otype == "FontString" and o._text and o._text ~= "" then
        kind, what = "text", (o._text:gsub("\n", " / "):gsub("\t", " "))
        local tc = o._tc or { 1, 1, 1, 1 }
        cr, cg, cb, ca = tc[1] or 1, tc[2] or 1, tc[3] or 1, tc[4] or 1
      end
      if kind and a * ca > 0.01 then
        local c = clipRect(o) or { -1e9, -1e9, 1e9, 1e9 }
        local tcd = o._texcoord or { 0, 1, 0, 1 }
        local font = o._font or { "", 12, "" }
        local es = effScale(o)
        local cells = {
          STRATA[strataOf(parent)] or 3, parent and parent._level or 0, LAYER[o._layer or "ARTWORK"] or 3, o._sub or 0,
          string.format("%.2f", r[1]), string.format("%.2f", r[2]), string.format("%.2f", r[3]), string.format("%.2f", r[4]),
          kind, what, string.format("%.3f", cr), string.format("%.3f", cg), string.format("%.3f", cb),
          string.format("%.3f", a * ca), o._blend or "BLEND", string.format("%.3f", o._rot or 0),
          table.concat(tcd, ","), string.format("%.2f", (font[2] or 12) * es), o._desat and "1" or "0",
          string.format("%.2f,%.2f,%.2f,%.2f", c[1], c[2], c[3], c[4]),
        }
        for k = 1, #cells do cells[k] = tostring(cells[k]) end
        out:write(table.concat(cells, "\t") .. "\n")
      end
    end
  end
  out:close()
end

-- Opens a dungeon's stages for a tool that starts the dungeon's own run (#64): a fresh profile begins every dungeon at
-- its first stage, so Game.startRun(db, key, seed) answers "stageLocked". Clears the lead-up stages (Stages.markCleared,
-- nothing granted), so the same call plays the main stage, the dungeon as it was. ns is the loaded addon namespace.
function W.openDungeon(ns, db, key)
  local d = db.profile.dungeons
  d[key] = d[key] or { clears = 0 }
  ns.Stages.markCleared(d[key], key)
end

return W
