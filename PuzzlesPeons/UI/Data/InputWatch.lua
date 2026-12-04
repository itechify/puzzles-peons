local ADDON, ns = ...
-- ns.UI.Data: the battle's input watchdog record (#115, UI/Screens/Battle/Watchdog.lua). One small optional table in the
-- save, PuzzlesPeonsDB.inputWatch = { count, first, last = { what, state, events, action, since, at, trail, ... } }: how many
-- times the watchdog put input back, when it first did, and what it found the last time. The battle screen's own heals of
-- a stale hiding flag (rec.heal) keep their own slot, { healCount, healed }, so they never bury a watchdog record.
-- Nothing reads it but /pp check and /pp report.
local UI = ns.UI
local D = UI.Data

function D.noteInputWatch(rec)
  local db = ns.db
  if type(db) ~= "table" or type(rec) ~= "table" then return end
  local w = type(db.inputWatch) == "table" and db.inputWatch or {}
  rec.at = D.now and D.now() or nil
  if rec.heal then
    rec.heal = nil
    w.healCount = (tonumber(w.healCount) or 0) + 1
    w.healed = rec
  else
    w.count = (tonumber(w.count) or 0) + 1
    w.first = w.first or rec.at
    w.last = rec
  end
  db.inputWatch = w
end

-- The record, or nil when neither the watchdog nor the screen ever had to step in. w.last or w.healed may be nil.
function D.inputWatch()
  local db = ns.db
  local w = type(db) == "table" and db.inputWatch or nil
  if type(w) ~= "table" or (type(w.last) ~= "table" and type(w.healed) ~= "table") then return nil end
  return w
end
