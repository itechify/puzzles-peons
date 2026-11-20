local ADDON, ns = ...
-- Timed presentation steps, driven by one OnUpdate on a private frame that exists only while running.
--
--   local seq = ns.Sequencer.new(owner)
--   seq:Add(fn, duration [, finish])  -- fn(instant) runs when the step starts; then wait `duration` s.
--                                     -- finish() (optional) is called if FinishAll interrupts this
--                                     -- step after it started (e.g. snap an animation to its end).
--   seq:Wait(t)                       -- a pause
--   seq:AddAsync(fn [, finish])       -- fn(done, instant): the step ends when done() is called
--   seq:Run(onDone)                   -- start (or continue) running; onDone fires once when the queue empties
--   seq:FinishAll()                   -- finish the current step, run every remaining step with instant=true
--   seq:Clear()                       -- drop every queued step without running it (onDone is not called)
--   seq:IsRunning()
--
-- Re-entrancy: steps may call Add, FinishAll or Clear from inside fn. FinishAll from inside a step
-- finishes the rest of the queue instantly; onDone still fires exactly once.
-- Errors: a step that throws while the sequencer advances is reported once through
-- geterrorhandler(); the queue is dropped and onDone still fires (so the owner can re-sync).

local Sequencer = {}
ns.Sequencer = Sequencer

local Seq = {}
Seq.__index = Seq

function Sequencer.new(owner)
  local s = setmetatable({ owner = owner, queue = {}, head = 1, running = false, speed = 1 }, Seq)
  s.driver = CreateFrame("Frame", nil, owner)
  s.driver:Hide()
  s.driver:SetScript("OnUpdate", function(_, elapsed) s:_tick(elapsed) end)
  -- A hidden owner (or parent) stops OnUpdate; nothing else to do because the step state is kept.
  return s
end

function Seq:Add(fn, duration, finish)
  self.queue[#self.queue + 1] = { fn = fn, duration = duration or 0, finish = finish }
  return self
end

function Seq:Wait(t)
  return self:Add(nil, t)
end

function Seq:AddAsync(fn, finish)
  self.queue[#self.queue + 1] = { fn = fn, async = true, finish = finish }
  return self
end

function Seq:IsRunning() return self.running end

-- Speed multiplier for durations (1 = normal, 0.5 = twice as fast).
function Seq:SetSpeed(k) self.speed = k or 1 end

function Seq:_startStep(step, instant)
  self.current = step
  step.started = true
  if step.async then
    step.waiting = true
    if step.fn then
      step.fn(function() step.waiting = false end, instant)
    else
      step.waiting = false
    end
    self.remaining = 0
  else
    if step.fn then step.fn(instant) end
    self.remaining = (step.duration or 0) * self.speed
  end
end

function Seq:_advance()
  -- Start steps until one needs time.
  while self.running and not self.finishing do
    local step = self.current
    if step then
      if step.async and step.waiting then return end
      if not step.async and (self.remaining or 0) > 0 then return end
      self.current = nil
    end
    local nextStep = self.queue[self.head]
    if not nextStep then
      self:_done()
      return
    end
    self.queue[self.head] = nil
    self.head = self.head + 1
    self:_startStep(nextStep, false)
  end
end

local reported = 0
local function report(err)
  reported = reported + 1
  if reported > 3 then return end
  local h = geterrorhandler and geterrorhandler()
  if h then pcall(h, err) end
end

-- Runs _advance protected. On error: report, drop the queue, fire onDone once, stop ticking.
function Seq:_safeAdvance()
  local ok, err = pcall(self._advance, self)
  if ok then return end
  report(err)
  local cb = self.onDone
  self.finishing = false
  self:Clear()
  if cb then
    local ok2, err2 = pcall(cb)
    if not ok2 then report(err2) end
  end
end

function Seq:_tick(elapsed)
  if not self.running then self.driver:Hide() return end
  local step = self.current
  if step and not step.async then
    self.remaining = (self.remaining or 0) - elapsed
  end
  self:_safeAdvance()
end

function Seq:_done()
  self.running = false
  self.current = nil
  self.queue, self.head = {}, 1
  self.driver:Hide()
  local cb = self.onDone
  self.onDone = nil
  if cb then cb() end
end

function Seq:Run(onDone)
  if onDone then self.onDone = onDone end
  if self.running then return self end
  self.running = true
  self.driver:Show()
  self:_safeAdvance()
  return self
end

function Seq:FinishAll()
  if self.finishing then return end
  self.finishing = true
  local step = self.current
  self.current = nil
  if step and step.finish then step.finish() end
  if step and step.async then step.waiting = false end
  -- Steps queued while finishing (by instant fns) are run too.
  while true do
    local nextStep = self.queue[self.head]
    if not nextStep then break end
    self.queue[self.head] = nil
    self.head = self.head + 1
    if nextStep.fn then
      if nextStep.async then
        nextStep.fn(function() end, true)
      else
        nextStep.fn(true)
      end
    end
  end
  self.finishing = false
  self.running = false
  self.queue, self.head = {}, 1
  self.driver:Hide()
  local cb = self.onDone
  self.onDone = nil
  if cb then cb() end
end

function Seq:Clear()
  self.queue, self.head = {}, 1
  self.current = nil
  self.running = false
  self.onDone = nil
  self.driver:Hide()
end
