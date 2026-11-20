#!/usr/bin/env bash
# Runs the repo's Lua 5.1 interpreter (portable copy in _scratch/lua, or lua5.1 on PATH).
root="$(cd "$(dirname "$0")/.." && pwd)"
if [ -x "$root/_scratch/lua/lua5.1.exe" ]; then exec "$root/_scratch/lua/lua5.1.exe" "$@"; fi
exec lua5.1 "$@"
