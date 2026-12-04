local ADDON, ns = ...
-- Battle screen: the input watchdog (#115). In the real client the board once stopped taking input after a helper's
-- active, with no Lua error, and only closing and reopening the window brought it back. The emulator never showed it,
-- so this watches for the states that can leave the board deaf, puts input back the way a close and reopen does, and
-- writes one small record into the save (PuzzlesPeonsDB.inputWatch, through ns.UI.Data.noteInputWatch) so the next
-- client session says which state it was. It is quiet for the player: no message, no sound. /pp check prints the record.
--
-- What it watches, while the battle screen shows a run that is not downed:
--   busy      S.busy with no presentation running (setBusy(false) never came)
--   stalled   a presentation that has not moved on to its next step for STALL seconds
--   input     the view's input off while the battle is idle
--   drag      the view still dragging with the left button up (its OnUpdate missed the release)
--   anim      the view animating (or resolving) while the battle is idle
--   asleep    the view has tweens or timeline actions but no OnUpdate to run them
--   refused:* a press on the board that the view turned away while the battle was idle (the view's reason)
--   noPress   two presses in a row over the board, with the battle idle, that the board never received
--             (the record names the frame under the cursor; record only: a sync cannot move a frame that takes the mouse)
--   hiding    the screen's hiding flag left on while the window shows (only Battle.show clears it, and a presentation's
--             end does not sync while it is on). Since the client's record of 2026-11-28 the screen clears a stale flag
--             itself, a frame after the frame shows again (hiding:shown) or as the next move starts (hiding:present),
--             and ignores an OnHide that comes while the frame shows (staleOnHide). This timer catches whatever is left.
--   fallback  two pickups in a row that the view dropped at once because IsMouseButtonDown said the button was up
--             while the board had just been pressed; the view then trusts OnMouseUp alone (view.noFallback)
-- The ticker runs on a frame of its own, so a stuck view or sequencer cannot stop it, and only while there is something
-- to watch: it sleeps once the battle has been idle and clean for a few seconds.
local BU = ns.BattleUI
local Battle = ns.Screens.battle
local S
BU.onState(function(s) S = s end)

local GRACE = 2       -- seconds a suspect state may last before it counts (a drop or a pulse is far shorter)
local STALL = 12      -- seconds one presentation step may take before the sequencer counts as stalled
local PRESS_WAIT = 0.2 -- seconds after a press starts over the board for the board's own OnMouseDown to have run
local TICK = 0.1

local function now() return GetTime and GetTime() or 0 end

local function bool(b) return b and "1" or "0" end

-- A short description of a frame, for the record: its global name, or its type and size.
local function describe(f)
  if not f then return "none" end
  if type(f) ~= "table" then return type(f) end
  local name = f.GetName and f:GetName()
  if name then return name end
  local t = f.GetObjectType and f:GetObjectType() or "?"
  local w, h = f.GetWidth and f:GetWidth() or 0, f.GetHeight and f:GetHeight() or 0
  return string.format("%s %dx%d", t, math.floor(w + 0.5), math.floor(h + 0.5))
end

local function focusFrame()
  if GetMouseFoci then
    local list = GetMouseFoci()
    return type(list) == "table" and list[1] or nil
  end
  if GetMouseFocus then return GetMouseFocus() end
  return nil
end

-- True when f is the addon window or inside it.
local function ours(f)
  local root = ns.UI and ns.UI.frame
  local depth = 0
  while f and depth < 40 do
    if f == root then return true end
    f = f.GetParent and f:GetParent() or nil
    depth = depth + 1
  end
  return false
end

-- Everything that gates a press, in one line.
local function viewState()
  local v = S.view
  local seq = S.seq
  return string.format("hid=%s busy=%s seq=%s fin=%s in=%s drag=%s res=%s tw=%d tl=%d pd=%d awake=%s upd=%s btn=%s",
    bool(S.hiding), bool(S.busy), bool(seq.running), bool(seq.finishing), bool(v.inputEnabled), bool(v.dragging), bool(v.resolving),
    #v.tweens, #v.timeline, #v.pendingDone, bool(v.awake), bool(v.frame:GetScript("OnUpdate") ~= nil),
    bool(IsMouseButtonDown and IsMouseButtonDown("LeftButton")))
end

local function run()
  local db = ns.db
  return db and db.run
end

-- The battle is on screen with a run to play (not downed). A hide makes the frame invisible at once, so a hiding flag
-- with the frame still visible is a stuck state of its own (watched below), not a reason to look away.
local function watching()
  local s = S
  if not s or not s.frame:IsVisible() or not s.vm then return false end
  local r = run()
  return r ~= nil and not r.downed
end

-- Idle: nothing presenting, so the board should take a press.
local function idle()
  return watching() and not S.busy and not S.seq.running
end

-- Puts input back the way a close and reopen does: the sequencer, a stale drag and every view animation end, then
-- the screen syncs from the saved run. staleDrag: the view's drag is known to be stale (a new press came while it
-- dragged); otherwise a drag ends only when the left button is up (a live drag is never taken from the player).
local function recover(staleDrag)
  local s = S
  local v = s.view
  local seq = s.seq
  -- The window shows, so the screen is not hiding (_presentDone skips its sync while the flag is on).
  if s.hiding and s.frame:IsVisible() then s.hiding = false end
  if seq.running or seq.finishing then
    -- A presentation that will not finish by itself: play the rest instantly (its onDone syncs), or drop it.
    seq.finishing = false
    local ok = pcall(seq.FinishAll, seq)
    if not ok then seq.finishing = false; seq:Clear() end
  end
  if v:IsDragging() then
    if not staleDrag and IsMouseButtonDown and IsMouseButtonDown("LeftButton") then return end
    v:CancelDrag(true)
    Battle._onDragEnd()
  end
  v:FinishAnimations()
  -- The update flag and the script agree again (a view that thinks it is awake with no OnUpdate never wakes).
  if v.awake and v.frame:GetScript("OnUpdate") == nil then v.frame:SetScript("OnUpdate", v._onUpdate) end
  -- The end of a presentation: effects flushed, previews cleared, and the sync from the saved run (setBusy(false)).
  s.plan = nil
  Battle._presentDone()
end

local function note(what, extra)
  local s = S
  local rec = {
    what = what,
    state = viewState(),
    events = s.lastEvents or "",
    action = s.lastAction or "",
    since = s.lastPresentAt and string.format("%.1f", now() - s.lastPresentAt) or nil,
    trail = BU.trailText and BU.trailText() or nil,   -- the screen's last shows and hides, newest first (Screen.lua)
  }
  if extra then for k, v in pairs(extra) do rec[k] = v end end
  local data = ns.UI and ns.UI.Data
  if data and data.noteInputWatch then data.noteInputWatch(rec) end
end
-- Screen.lua and PresentFlow.lua record the stale hiding flags they clear themselves (hiding:shown, hiding:present,
-- staleOnHide) in the same shape, in their own slot (UI/Data/InputWatch.lua).
BU.watchNote = function(what)
  if S then pcall(note, what, { heal = true }) end
end

local function trip(what, extra, staleDrag)
  note(what, extra)
  local ok, err = pcall(recover, staleDrag)
  if not ok then
    -- The record says the recovery itself failed; nothing is shown to the player.
    note(what .. ":recoverFailed", { error = tostring(err) })
  end
end

------------------------------------------------------------------------ the refused press

local retrying = false

-- The view refused a press for its own state. With no presentation running that is never right (a press during one
-- has already skipped it, so a battle still busy here has nothing left to finish): recover and take the press.
function BU.pressRefused(why)
  local seq = S and S.seq
  if retrying or not watching() or (seq.running and not seq.finishing) then return end
  -- A view that never took input (no run) or a downed run turns presses away on purpose; watching() covers both.
  trip("refused:" .. tostring(why), nil, true)
  local v = S.view
  if v.inputEnabled and not v:IsDragging() then
    retrying = true
    local ok, err = pcall(v._beginDrag, v)
    retrying = false
    if not ok then error(err, 0) end
  end
end

------------------------------------------------------------------------ the release fallback

-- The view ends a drag when IsMouseButtonDown says the left button is up (a release outside the client never reaches
-- OnMouseUp). If the client says so while the button is held, every pickup drops at once and the board looks dead.
-- Two such drops in a row, with no swap and within FALLBACK_SPAN seconds, are recorded, and from then on that view
-- trusts OnMouseUp alone: a release it misses is then a stale drag, which the next press recovers (refused:dragging).
local FALLBACK_SPAN = 5
local fallbackAt, fallbackRun = nil, 0

function BU.releaseFallback(view, swaps, heldFor)
  if (swaps or 0) > 0 or (heldFor or 1) > 0.5 then fallbackRun = 0; return end
  local t = now()
  if fallbackAt and t - fallbackAt <= FALLBACK_SPAN then fallbackRun = fallbackRun + 1 else fallbackRun = 1 end
  fallbackAt = t
  if fallbackRun >= 2 and watching() then
    fallbackRun = 0
    view.noFallback = true
    note("fallback", { heldFor = string.format("%.2f", heldFor or 0) })
  end
end

------------------------------------------------------------------------ the ticker

-- The ticker sleeps while the battle is idle and clean (no OnUpdate runs then, like the rest of the window). It wakes
-- on the events every stuck state starts from: setBusy (a presentation begins or ends, Sync.lua), a press on the board
-- (Board.lua) and the client's GLOBAL_MOUSE_DOWN. It goes back to sleep after TAIL clean seconds.
local TAIL = 3

local timers = {}
local press = nil       -- a press seen starting over the board while idle: { at = GetTime(), t, focus }
local missed = 0        -- presses in a row the board never received
local seqMark, seqSince = nil, 0
local acc, clean = 0, 0

-- Counts how long `cond` has held; trips `what` once it has held for `limit` seconds.
local function hold(what, cond, dt, limit)
  if cond then
    timers[what] = (timers[what] or 0) + dt
    if timers[what] >= limit then
      timers[what] = nil
      trip(what)
      return true
    end
  else
    timers[what] = nil
  end
  return false
end

local function resetTimers()
  for k in pairs(timers) do timers[k] = nil end
  seqMark, seqSince = nil, 0
end

-- A press that started over the board while idle: did the board's own OnMouseDown run for it? The view stamps
-- lastPressAt there. GLOBAL_MOUSE_DOWN may come before or after it in the same frame, so the stamp is compared by time.
local function checkPress(dt)
  if not press then return end
  press.t = press.t + dt
  if press.t < PRESS_WAIT then return end
  local v = S.view
  local got = v.lastPressAt ~= nil and v.lastPressAt >= press.at - 0.05
  if not got and not v:IsDragging() then
    missed = missed + 1
    if missed >= 2 then
      missed = 0
      trip("noPress", { focus = describe(press.focus) })
    end
  else
    missed = 0
  end
  press = nil
end

-- Returns true while there is still something to watch.
local function check(dt)
  if not watching() then
    resetTimers()
    press, missed = nil, 0
    return false
  end
  local s = S
  local v = s.view
  local seq = s.seq
  checkPress(dt)
  if hold("hiding", s.hiding, dt, GRACE) then return true end
  local alive = seq.running and not seq.finishing
  if hold("busy", s.busy and not alive, dt, GRACE) then return true end
  -- A presentation that sits on one step: the step (head) and the step itself stop changing.
  if s.busy and alive then
    local mark = tostring(seq.head) .. ":" .. tostring(seq.current)
    if mark ~= seqMark then seqMark, seqSince = mark, 0 else seqSince = seqSince + dt end
    if seqSince >= STALL then
      seqMark, seqSince = nil, 0
      trip("stalled")
      return true
    end
  else
    seqMark, seqSince = nil, 0
  end
  local quiet = not s.busy and not seq.running
  if hold("input", quiet and not v.inputEnabled, dt, GRACE) then return true end
  local canAsk = IsMouseButtonDown ~= nil
  local btn = canAsk and IsMouseButtonDown("LeftButton")
  if hold("drag", canAsk and v.dragging and not btn, dt, GRACE) then return true end
  if hold("anim", quiet and not v.dragging and (v:IsAnimating() or v.resolving), dt, GRACE) then return true end
  if hold("asleep", v:IsAnimating() and v.frame:GetScript("OnUpdate") == nil, dt, 0.5) then return true end
  return next(timers) ~= nil or press ~= nil or s.busy or s.hiding or seq.running or v.dragging or v:IsAnimating()
end

-- An error in the watchdog itself goes to the client's handler a few times per session at most, never every frame.
local reported = 0
local function report(err)
  reported = reported + 1
  if reported > 3 then return end
  local h = geterrorhandler and geterrorhandler()
  if h then pcall(h, err) end
end

local function sleep()
  local f = S and S.watch
  if f then f:SetScript("OnUpdate", nil) end
  acc, clean = 0, 0
end

local function onUpdate(_, elapsed)
  if not S then return end
  -- One long frame (a loading hitch) must not count as seconds of a state seen once, as the view clamps its own.
  if elapsed > 0.1 then elapsed = 0.1 end
  acc = acc + elapsed
  if acc < TICK then return end
  local dt = acc
  acc = 0
  local ok, more = pcall(check, dt)
  if not ok then report(more); more = false end
  if more then clean = 0 else clean = clean + dt end
  if clean >= TAIL or not watching() then sleep() end
end

-- Starts the ticker (it stops itself once the battle has been idle and clean for TAIL seconds).
function BU.watchWake()
  local f = S and S.watch
  if not f then return end
  clean = 0
  if not f:GetScript("OnUpdate") then f:SetScript("OnUpdate", onUpdate) end
end

local function onEvent(_, event, button)
  if event ~= "GLOBAL_MOUSE_DOWN" or button ~= "LeftButton" or not S then return end
  local v = S.view
  if not (idle() and v.frame:IsVisible() and v.frame:IsMouseOver()) then return end
  local f = focusFrame()
  -- A frame from outside the addon over the board (another window) takes the press on purpose.
  if f ~= nil and not ours(f) then return end
  press = { at = now(), t = 0, focus = f }
  BU.watchWake()
end

-- Built by Battle.create (Screen.lua): a child of the battle frame, so it runs only while the battle shows.
function BU.buildWatch(s)
  local f = CreateFrame("Frame", nil, s.frame)
  f:SetSize(1, 1)
  f:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, 0)
  f:SetScript("OnEvent", function(...)
    local ok, err = pcall(onEvent, ...)
    if not ok then report(err) end
  end)
  -- GLOBAL_MOUSE_DOWN is in this client (SystemDocumentation); without it only the press-never-arrived check is lost.
  local valid = not (C_EventUtils and C_EventUtils.IsEventValid) or C_EventUtils.IsEventValid("GLOBAL_MOUSE_DOWN")
  if valid then pcall(f.RegisterEvent, f, "GLOBAL_MOUSE_DOWN") end
  s.watch = f
end
