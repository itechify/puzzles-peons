local T, ns = ...
-- Polish #53: one name per badge (the Team button, the picker and the tab letter all come from it).
T.test("badges have one name each, with distinct first letters for the team tabs", function()
  local letters = {}
  for _, key in ipairs(ns.TeamBadgeOrder) do
    local b = ns.TeamBadges[key]
    T.ok(type(b.name) == "string" and #b.name > 0 and not b.name:find("[\128-\255]"), key .. " has an ASCII name")
    T.eq(b.short, nil); T.eq(b.mark, nil)
    local letter = b.name:sub(1, 1)
    T.ok(not letters[letter], key .. ": the first letter " .. letter .. " is its own")
    letters[letter] = key
  end
end)

T.test("latent tokens carry a short label that fits under an icon", function()
  for _, key in ipairs(ns.LatentOrder) do
    local l = ns.Latents[key]
    T.ok(type(l.short) == "string" and #l.short >= 2 and #l.short <= 9, key .. " short label (" .. tostring(l.short) .. ")")
  end
end)
