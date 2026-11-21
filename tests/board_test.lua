local T, ns = ...
local Board, RNG = ns.Board, ns.RNG

local function comboSummary(combos)
  local out = {}
  for _, c in ipairs(combos) do out[#out + 1] = c.type .. ":" .. c.count end
  return out
end

T.test("RNG is the Park-Miller sequence and round-trips through its state", function()
  local r = RNG.new(1)
  T.eq(r:nextRaw(), 16807)
  T.eq(r:nextRaw(), 282475249)
  T.eq(r:nextRaw(), 1622650073)
  local a = RNG.new(12345)
  for _ = 1, 10 do a:float() end
  local b = RNG.new(a.state)
  for _ = 1, 20 do T.eq(a:int(1, 6), b:int(1, 6)) end
end)

T.test("RNG.int covers its range and pickWeighted honours exclusions", function()
  local r = RNG.new(7)
  local seen = {}
  for _ = 1, 500 do
    local v = r:int(1, 6)
    T.ok(v >= 1 and v <= 6)
    seen[v] = true
  end
  for v = 1, 6 do T.ok(seen[v], "value " .. v .. " seen") end
  for _ = 1, 100 do
    local k = r:pickWeighted({ "a", "b", "c" }, { a = 1, b = 1, c = 1 }, { a = true, b = true })
    T.eq(k, "c")
  end
  T.eq(r:pickWeighted({ "a" }, { a = 0 }), nil)
end)

T.test("fill leaves a full board with no matches, deterministically", function()
  for seed = 1, 50 do
    local b = Board.fill(Board.new(6, 5), RNG.new(seed))
    for i = 1, 30 do T.ok(b.cells[i], "cell filled") end
    T.eq(#Board.findCombos(b), 0, "seed " .. seed)
  end
  local a = Board.fill(Board.new(6, 5), RNG.new(99))
  local b = Board.fill(Board.new(6, 5), RNG.new(99))
  T.eq(Board.serialize(a), Board.serialize(b))
end)

T.test("serialize round-trips", function()
  local b = Board.fromRows({ "FINLDH", "HDLNIF", "FFINLB", "......", "LLLLLL" })
  T.eq(Board.serialize(Board.deserialize(Board.serialize(b))), Board.serialize(b))
  T.eq(Board.cr(b, 7), 1)
  T.eq(select(2, Board.cr(b, 7)), 2)
end)

T.test("a horizontal three and a vertical four are separate combos", function()
  local b = Board.fromRows({
    "FFFNIL",
    "NLDHIL",
    "HDNNIH",
    "DHLFIN",
    "LNDHFD",
  })
  T.eq(comboSummary(Board.findCombos(b)), { "fire:3", "frost:4" })
end)

T.test("touching lines of one colour merge into one combo (L shape)", function()
  local b = Board.fromRows({
    "FFFINL",
    "FLDHNL",
    "FDNNIH",
    "DHLFIN",
    "LNDHFD",
  })
  local combos = Board.findCombos(b)
  T.eq(comboSummary(combos), { "fire:5" })
  T.eq(combos[1].lines, 2)
end)

T.test("two stacked rows of three are one combo of six", function()
  local b = Board.fromRows({
    "HHHINL",
    "HHHDNL",
    "FDNNIH",
    "DFLFIN",
    "LNDHFD",
  })
  T.eq(comboSummary(Board.findCombos(b)), { "heal:6" })
end)

T.test("lines touching only diagonally stay separate", function()
  local b = Board.fromRows({
    "FFFINL",
    "NLDFFF",
    "HDNNIH",
    "DHLFIN",
    "LNDHFD",
  })
  T.eq(comboSummary(Board.findCombos(b)), { "fire:3", "fire:3" })
end)

T.test("a same-colour orb next to a match but not in a line is not cleared", function()
  local b = Board.fromRows({
    "IFIDNL",
    "FFFDNH",
    "HIDHIL",
    "NHLFIN",
    "LNDHFD",
  })
  local combos = Board.findCombos(b)
  T.eq(comboSummary(combos), { "fire:3" })
  T.eq(combos[1].cells, { 7, 8, 9 })
end)

T.test("full row and cross shapes are flagged", function()
  local row = Board.fromRows({ "IDNLHI", "LLLLLL", "IDNHIF", "NHIFDN", "DNHIFL" })
  local combos = Board.findCombos(row)
  T.eq(comboSummary(combos), { "holy:6" })
  T.ok(combos[1].fullRow)

  local cross = Board.fromRows({ "IDNLHI", "LNFDHF", "IFFFIH", "NHFIDN", "DNHIFL" })
  combos = Board.findCombos(cross)
  T.eq(comboSummary(combos), { "fire:5" })
  T.ok(combos[1].cross, "cross")
end)

T.test("unmatchable types never match", function()
  local b = Board.fromRows({ "BBBINL", "NLDHNL", "HDNHIH", "DHLFIN", "LNDHFD" })
  T.eq(#Board.findCombos(b, { blight = true }), 0)
  T.eq(comboSummary(Board.findCombos(b)), { "blight:3" })
end)

T.test("applyPath swaps the held orb along the path, diagonals included", function()
  local b = Board.fromRows({ "FINLDH", "HDLNIF", "NLDHIF", "IDNHFL", "LHFIND" })
  -- Pick up the fire at (1,1), move right twice then diagonally down-right.
  local path = { Board.idx(b, 1, 1), Board.idx(b, 2, 1), Board.idx(b, 3, 1), Board.idx(b, 4, 2) }
  T.eq(Board.applyPath(b, path), 3)
  T.eq(Board.toRows(b)[1], "INNLDH")
  T.eq(Board.toRows(b)[2], "HDLFIF")
  T.raises(function() Board.applyPath(b, { 1, 3 }) end, "not adjacent")
end)

T.test("moving back over the same cell undoes the swap", function()
  local b = Board.fromRows({ "FINLDH", "HDLNIF", "NLDHIF", "IDNHFL", "LHFIND" })
  local before = Board.serialize(b)
  Board.applyPath(b, { 1, 2, 1 })
  T.eq(Board.serialize(b), before)
end)

T.test("gravity drops orbs and reports each fall", function()
  local b = Board.fromRows({ "F.....", "I.....", "......", "N.....", "......" })
  local falls = Board.gravity(b)
  T.eq(Board.toRows(b), { "......", "......", "F.....", "I.....", "N....." })
  T.eq(#falls, 3)
  T.eq(falls[1], { from = Board.idx(b, 1, 4), to = Board.idx(b, 1, 5), type = "nature" })
end)

T.test("refill fills holes and reports drop distance per column", function()
  local b = Board.fromRows({ "..FFFF", ".IFFFF", "NIFFFF", "NIFFFF", "NIFFFF" })
  local spawns = Board.refill(b, RNG.new(3))
  T.eq(#spawns, 3)
  T.eq(spawns[1].to, 1)
  T.eq(spawns[1].drop, 2)
  T.eq(spawns[3].to, 2)
  T.eq(spawns[3].drop, 1)
  for i = 1, 30 do T.ok(b.cells[i]) end
end)

T.test("resolve cascades without skyfall", function()
  -- Clearing the fire row lets the frost orbs fall into a vertical line of three.
  local b = Board.fromRows({
    "INLDHN",
    "HDLNIL",
    "IFFFDH",
    "IHNLHN",
    "DLHNDL",
  })
  -- Column 1 reads I,H,I,I,D: no frost line yet. Clear fire in row 3 cols 2-4.
  local res = Board.resolve(b, RNG.new(1), { noSkyfall = true })
  T.eq(comboSummary(res.combos), { "fire:3" })
  T.eq(#res.steps, 1)
  local b2 = Board.fromRows({
    "IDNLHN",
    "HIDNIL",
    "NFFFDH",
    "HINLHN",
    "DILNDL",
  })
  -- After clearing F (row 3, cols 2-4), column 2 drops I,I? col2 = D,I,F,I,I -> D,I fall: rows 3..5 become I? check below.
  local res2 = Board.resolve(b2, RNG.new(1), { noSkyfall = true })
  T.eq(comboSummary(res2.combos), { "fire:3", "frost:3" })
  T.eq(res2.combos[2].step, 2)
  T.eq(#res2.steps, 2)
end)

T.test("resolve with skyfall ends on a board with no matches and is reproducible", function()
  for seed = 1, 30 do
    local start = Board.fromRows({ "FFFIII", "NNNLLL", "DDDHHH", "FFFIII", "NNNLLL" })
    local a = Board.copy(start)
    local resA = Board.resolve(a, RNG.new(seed))
    T.eq(#Board.findCombos(a), 0)
    T.ok(#resA.combos >= 10)
    local b = Board.copy(start)
    local resB = Board.resolve(b, RNG.new(seed))
    T.eq(Board.serialize(a), Board.serialize(b))
    T.eq(#resA.combos, #resB.combos)
    for i = 1, 30 do T.ok(a.cells[i]) end
  end
end)

T.test("convert and convertRandom change only what they say", function()
  local b = Board.fromRows({ "FINLDH", "HDLNIF", "NLDHIF", "IDNHFL", "LHFIND" })
  local changed = Board.convert(b, "fire", "heal")
  T.eq(#changed, 5)
  T.eq(Board.counts(b).fire, nil)
  local r = RNG.new(5)
  local c2 = Board.convertRandom(b, r, 4, "blight")
  T.eq(#c2, 4)
  T.eq(Board.counts(b).blight, 4)
end)
