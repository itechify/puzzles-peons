#!/usr/bin/env bash
# Runs every screenshot set into _scratch/out/<name>/<set>/ (headless Edge/Chrome; the emulator build must exist).
# Usage (repo root): bash tools/qa/shots_all.sh <name>
# Compare two runs (for example before and after a refactor): python -I tools/qa/compare_shots.py _scratch/out/before _scratch/out/after
# Each set is also runnable alone: node tools/qa/shots_<set>.mjs <outDir>
set -uo pipefail
name="${1:?usage: shots_all.sh <name>}"
cd "$(dirname "$0")/../.." || exit 1
node tools/emulator/build.mjs >/dev/null || exit 1
status=0
for set in shots shots_rev2 shots_shell shots_polish shots_battle shots_heroic shots_shadowfang_home shots_shadowfang_battle shots_deeps shots_cavein shots_stress shots_book shots_enemy_rules shots_team shots_active_fx shots_candles shots_leaders shots_hazards shots_hazards2 shots_board7x6 shots_ranked shots_enhanced shots_spend shots_shop shots_evolutions shots_evolution_art shots_evolution_identity shots_helpers shots_upgrades shots_review shots_latents shots_polish53 shots_awaken54 shots_awakenings shots_friend_helpers shots_integration_core shots_lore shots_pace shots_prize shots_stage shots_stages shots_tactics shots_teamsix shots_wave3 shots_veteran shots_dungeons69 shots_daily shots_bounties shots_wave4 shots_zones shots_events shots_wave6 shots_wave8 shots_wailing76 shots_scarlet85; do
  echo "== $set"
  node "tools/qa/$set.mjs" "_scratch/out/$name/$set" 2>&1 | tail -2 || status=1
done
exit $status
