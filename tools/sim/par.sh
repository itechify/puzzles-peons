#!/usr/bin/env bash
# Runs the balance sim (tools/sim/sim.lua) as PAR parallel processes (default 12) and prints the merged table: the same
# rows in the same order with the same numbers as one process, since every row has its own seeds. Every sim knob
# (HEROIC_MULT, DUNGEON_MULT, ENEMY, NOADV, DIAG, ...) passes through. The pooled "medals" and "ranked" summaries need
# every row in one process, so run those filters with sim.lua itself.
# Usage: bash tools/sim/par.sh [runs] [samples] [filter]
set -u
root="$(cd "$(dirname "$0")/../.." && pwd)"
n="${PAR:-12}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
for k in $(seq 1 "$n"); do
  SHARD="$k/$n" bash "$root/scripts/lua.sh" "$root/tools/sim/sim.lua" "$@" > "$tmp/$k.txt" 2> "$tmp/$k.err" &
done
wait
for k in $(seq 1 "$n"); do
  if [ -s "$tmp/$k.err" ]; then cat "$tmp/$k.err" >&2; exit 1; fi
done
# Line ends are plain LF here (a single Windows process writes CRLF): compare with diff --strip-trailing-cr.
head -n 2 "$tmp/1.txt" | tr -d '\r'
cat "$tmp"/*.txt | tr -d '\r' | grep '^@' | sort -s -n -k1.2 | cut -f2-
