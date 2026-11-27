local ADDON, ns = ...
-- ns.UI.Data: the battle's input watchdog record (#115, UI/Screens/Battle/Watchdog.lua). One small optional table in the
-- save, PuzzlesPeonsDB.inputWatch = { count, first, last = { what, state, events, action, since, at, ... } }: how many
-- times the watchdog put input back, when it first did, and what it found the last time. Nothing reads it but /pp check.
local UI = ns.UI
local D = UI.Data

function D.noteInputWatch(rec)
  local db = ns.db
  if type(db) ~= "table" or type(rec) ~= "table" then return end
  local w = type(db.inputWatch) == "table" and db.inputWatch or {}
  w.count = (tonumber(w.count) or 0) + 1
  rec.at = D.now and D.now() or nil
  w.first = w.first or rec.at
  w.last = rec
  db.inputWatch = w
end

-- The record, or nil when the watchdog never had to step in.
function D.inputWatch()
  local db = ns.db
  local w = type(db) == "table" and db.inputWatch or nil
  if type(w) ~= "table" or type(w.last) ~= "table" then return nil end
  return w
end
