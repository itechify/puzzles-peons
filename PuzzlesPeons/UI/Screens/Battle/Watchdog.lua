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
--             (the record names the frame under the cursor)
-- The ticker runs on a frame of its own, so a stuck view or sequencer cannot stop it.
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
  return string.format("busy=%s seq=%s fin=%s in=%s drag=%s res=%s tw=%d tl=%d pd=%d awake=%s upd=%s btn=%s",
    bool(S.busy), bool(seq.running), bool(seq.finishing), bool(v.inputEnabled), bool(v.dragging), bool(v.resolving),
    #v.tweens, #v.timeline, #v.pendingDone, bool(v.awake), bool(v.frame:GetScript("OnUpdate") ~= nil),
    bool(IsMouseButtonDown and IsMouseButtonDown("LeftButton")))
end

local function run()
  local db = ns.db
  return db and db.run
end

-- The battle is on screen with a run to play (not downed, not mid-hide).
local function watching()
  local s = S
  if not s or s.hiding or not s.frame:IsVisible() or not s.vm then return false end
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
  }
  if extra then for k, v in pairs(extra) do rec[k] = v end end
  local data = ns.UI and ns.UI.Data
  if data and data.noteInputWatch then data.noteInputWatch(rec) end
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

------------------------------------------------------------------------ the ticker

local timers = {}
local press = nil       -- a press seen starting over the board: { presses = view.presses before it, t, focus }
local lastPresses = 0   -- view.presses at the last frame with the button up (the board's OnMouseDown runs before this
                        -- frame's OnUpdate sees the button down, so the count from before the press is kept here)
local missed = 0        -- presses in a row the board never received
local wasDown = false
local seqMark, seqSince = nil, 0
local acc = 0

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

local function watchPress(dt)
  local v = S.view
  local down = IsMouseButtonDown and IsMouseButtonDown("LeftButton") or false
  if down and not wasDown and v.presses == lastPresses and idle() and v.frame:IsVisible() and v.frame:IsMouseOver() then
    local f = focusFrame()
    -- A frame from outside the addon over the board (another window) takes the press on purpose.
    if f == nil or ours(f) then press = { presses = lastPresses, t = 0, focus = f } end
  end
  wasDown = down
  if not down then lastPresses = v.presses end
  if press then
    press.t = press.t + dt
    if press.t >= PRESS_WAIT then
      if v.presses == press.presses and not v:IsDragging() then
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
  end
end

local function check(dt)
  if not watching() then
    resetTimers()
    press, missed = nil, 0
    return
  end
  local s = S
  local v = s.view
  local seq = s.seq
  local alive = seq.running and not seq.finishing
  if hold("busy", s.busy and not alive, dt, GRACE) then return end
  -- A presentation that sits on one step: the step (head) and the time left in it stop changing.
  if s.busy and alive then
    local mark = tostring(seq.head) .. ":" .. tostring(seq.current)
    if mark ~= seqMark then seqMark, seqSince = mark, 0 else seqSince = seqSince + dt end
    if seqSince >= STALL then
      seqMark, seqSince = nil, 0
      trip("stalled")
      return
    end
  else
    seqMark, seqSince = nil, 0
  end
  local quiet = not s.busy and not seq.running
  if hold("input", quiet and not v.inputEnabled, dt, GRACE) then return end
  local canAsk = IsMouseButtonDown ~= nil
  local btn = canAsk and IsMouseButtonDown("LeftButton")
  if hold("drag", canAsk and v.dragging and not btn, dt, GRACE) then return end
  if hold("anim", quiet and not v.dragging and (v:IsAnimating() or v.resolving), dt, GRACE) then return end
  if hold("asleep", v:IsAnimating() and v.frame:GetScript("OnUpdate") == nil, dt, 0.5) then return end
end

-- An error in the watchdog itself goes to the client's handler a few times per session at most, never every frame.
local reported = 0
local function report(err)
  reported = reported + 1
  if reported > 3 then return end
  local h = geterrorhandler and geterrorhandler()
  if h then pcall(h, err) end
end

local function onUpdate(_, elapsed)
  if not S then return end
  local ok, err = pcall(watchPress, elapsed)
  if not ok then report(err) end
  acc = acc + elapsed
  if acc < TICK then return end
  local dt = acc
  acc = 0
  ok, err = pcall(check, dt)
  if not ok then report(err) end
end

-- Built by Battle.create (Screen.lua): a child of the battle frame, so it runs only while the battle shows.
function BU.buildWatch(s)
  local f = CreateFrame("Frame", nil, s.frame)
  f:SetSize(1, 1)
  f:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, 0)
  f:SetScript("OnUpdate", onUpdate)
  s.watch = f
end
