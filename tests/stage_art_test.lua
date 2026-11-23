local T, ns = ...
-- #60: the stage scenery contract (Content/StageArt.lua). The battle presenter draws each dungeon's layers back to
-- front, tiled across the 400 x 216 stage, scrolled at their speeds; these checks keep the data it reads sound.

local STAGE_W, STAGE_H, FEET = 400, 216, 122

local function pow2(n)
  if type(n) ~= "number" or n < 1 or n ~= math.floor(n) then return false end
  while n > 1 do
    if n % 2 ~= 0 then return false end
    n = n / 2
  end
  return true
end

T.test("stage art: every entry names a real dungeon and well-formed layers", function()
  T.ok(type(ns.StageArt) == "table", "ns.StageArt exists")
  for key, art in pairs(ns.StageArt) do
    T.ok(ns.Dungeons[key] ~= nil, key .. " is a dungeon")
    T.ok(type(art.layers) == "table" and #art.layers >= 1, key .. " has layers")
    for i, L in ipairs(art.layers) do
      local where = key .. " layer " .. i
      T.ok(type(L.tex) == "string" and L.tex:find("^Interface\\AddOns\\PuzzlesPeons\\Media\\Stage\\") ~= nil,
        where .. " texture is in Media\\Stage")
      T.ok(not L.tex:find("%.%a+$"), where .. " texture path has no extension")
      T.ok(pow2(L.width) and pow2(L.height), where .. " is a power-of-two size")
      T.ok(L.width >= STAGE_W, where .. " is at least as wide as the stage")
      T.ok(type(L.y) == "number" and L.y < STAGE_H and L.y + L.height > 0, where .. " overlaps the stage")
      T.ok(type(L.speed) == "number" and L.speed > 0 and L.speed <= 1, where .. " speed in (0, 1]")
    end
  end
end)

T.test("stage art: layers run back to front, the floor moves with the camera under the feet line", function()
  for key, art in pairs(ns.StageArt) do
    local L = art.layers
    for i = 2, #L do T.ok(L[i].speed >= L[i - 1].speed, key .. " layer " .. i .. " is no slower than the one behind") end
    local floor = L[#L]
    T.eq(floor.speed, 1, key .. " floor speed")
    T.ok(floor.y < FEET and floor.y + floor.height >= STAGE_H, key .. " floor spans the feet line to the stage bottom")
    -- Something opaque covers the top of the stage: the first layer starts at the top.
    T.ok(L[1].y <= 0, key .. " back layer starts at the stage top")
  end
end)

T.test("stage art: the Deadmines has its three layers", function()
  local d = ns.StageArt.deadmines
  T.ok(d ~= nil, "deadmines entry")
  T.eq(#d.layers, 3, "far, mid and floor")
end)
