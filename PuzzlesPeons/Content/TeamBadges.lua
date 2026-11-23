local ADDON, ns = ...
ns.TeamBadgeOrder = { "steady_hands", "field_medic", "stalwart_guard", "quick_start" }
ns.TeamBadges = {
  -- One name per badge (#53): the Team button, the picker and the saved-team tab's letter all come from `name`.
  steady_hands = { name="Surveyor's Badge", text="+1 s move time.", dungeon="elwynn", moveTime=1 },
  field_medic = { name="Mender's Badge", text="Team RCV +5%.", dungeon="westfall", rcv=1.05 },
  stalwart_guard = { name="Defender's Badge", text="Team HP +10%.", dungeon="deadmines", hp=1.1 },
  quick_start = { name="Vanguard's Badge", text="+1 Skill Boost. Starting cooldown stays at least 1.", dungeon="shadowfang", skillBoost=1 },
}
