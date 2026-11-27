local T, ns = ...
T.test("all material forms use distinct verified art", function()
  local count, icons, displays = 0, {}, {}
  for key, art in pairs(ns.EvolutionArt) do
    local c = ns.Creatures[key]
    local base = c and ns.Creatures[c.evolvedFrom]
    T.ok(base and ns.Items[base.evolveItem].kind == "material", key)
    T.eq(c.asset, key); T.eq(c.icon, art.icon)
    T.eq(ns.AssetIds.creatures[c.asset], art)
    T.ok(art.display ~= art.baseDisplay or art.fallback, key .. " changed display or reason")
    T.ok(c.icon ~= base.icon, key .. " changed portrait")
    T.ok(not icons[c.icon], key .. " unique portrait")
    T.ok(not displays[art.display], key .. " unique display")
    T.ok(type(art.model) == "string" and art.model:find("%.m2$"))
    T.ok(art.scale > 0)
    icons[c.icon], displays[art.display] = true, true
    count = count + 1
  end
  T.eq(count, 39) -- wave 10: and the Candle Captain; #95: the Shire Marshal; #104: the Tunnel Breaker
end)
T.test("branch skill summaries show effects and retained skill cooldown", function()
  for _, base in ipairs({"timber_wolf", "kobold_miner", "water_elemental"}) do
    local choices = ns.Progression.evolutionChoices(base)
    local leaderTexts = {}
    for _, key in ipairs(choices) do
      local c = ns.Creatures[key]
      local active, leader = ns.Describe.evolutionSkills(key, 1)
      T.eq(active, "Active: " .. ns.Describe.activeEffects(c.active) .. " CD " .. ns.Util.fmtInt(ns.Progression.cdMax(c.active, 1)) .. ".")
      T.eq(leader, "Leader: " .. ns.Describe.leaderEffects(c.leader))
      T.ok(not active:find(c.name, 1, true), "effect text omits redundant skill name")
      T.ok(not active:find("[^%z\1-\127]") and not leader:find("[^%z\1-\127]"), "ASCII")
      leaderTexts[#leaderTexts+1] = leader
    end
    T.ok(leaderTexts[1] ~= leaderTexts[2], base .. " different leader jobs visible")
    local a, b = ns.Describe.evolutionSkills(choices[1]), ns.Describe.evolutionSkills(choices[2])
    T.ok(a ~= b, base .. " different active jobs visible")
  end
end)
