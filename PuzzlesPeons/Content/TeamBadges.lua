local ADDON, ns = ...
ns.TeamBadgeOrder = { "steady_hands", "field_medic", "stalwart_guard", "quick_start" }
ns.TeamBadges = {
  steady_hands = { name="Surveyor's Badge", short="Move", mark="M", text="+1 s move time.", dungeon="elwynn", moveTime=1 },
  field_medic = { name="Mender's Badge", short="RCV", mark="R", text="Team RCV +5%.", dungeon="westfall", rcv=1.05 },
  stalwart_guard = { name="Defender's Badge", short="HP", mark="H", text="Team HP +10%.", dungeon="deadmines", hp=1.1 },
  quick_start = { name="Vanguard's Badge", short="Charge", mark="S", text="+1 Skill Boost. Starting cooldown stays at least 1.", dungeon="shadowfang", skillBoost=1 },
}
