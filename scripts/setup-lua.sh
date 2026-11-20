#!/usr/bin/env bash
# Downloads a portable Lua 5.1.5 (the WoW addon Lua dialect) into _scratch/lua for running tests.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
dest="$root/_scratch/lua"
if [ -x "$dest/lua5.1.exe" ] || command -v lua5.1 >/dev/null 2>&1; then echo "Lua 5.1 already available"; exit 0; fi
mkdir -p "$dest"
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*)
    curl -sL -o "$dest/lua51.zip" "https://sourceforge.net/projects/luabinaries/files/5.1.5/Tools%20Executables/lua-5.1.5_Win64_bin.zip/download"
    (cd "$dest" && unzip -o -q lua51.zip && rm lua51.zip) ;;
  *) echo "Install lua5.1 with your package manager (e.g. apt install lua5.1 / brew install lua@5.1)"; exit 1 ;;
esac
"$dest/lua5.1.exe" -v
