#!/usr/bin/env bash
# Syntax-checks every addon .lua, flags accidental globals, and runs the Lua 5.1 unit tests.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
"$root/scripts/setup-lua.sh" >/dev/null || exit 1
cd "$root"
if [ -x "_scratch/lua/luac5.1.exe" ]; then luac="_scratch/lua/luac5.1.exe"; else luac="luac5.1"; fi

status=0
allowed='^(PuzzlesPeonsDB|SLASH_PUZZLESPEONS[0-9]+|PuzzlesPeons_[A-Za-z]+|PuzzlesPeonsFrame[A-Za-z]*|BINDING_HEADER_PUZZLESPEONS|BINDING_NAME_PUZZLESPEONS_TOGGLE)$'
while IFS= read -r -d '' f; do
  if ! "$luac" -p "$f"; then status=1; continue; fi
  # SETGLOBAL in the listing = an assignment to a global.
  while read -r name; do
    if ! [[ "$name" =~ $allowed ]]; then echo "accidental global '$name' in $f"; status=1; fi
  done < <("$luac" -l -p "$f" | sed -n 's/.*SETGLOBAL.*; \(.*\)$/\1/p' | tr -d '\r' | sort -u)
done < <(find PuzzlesPeons tests -name '*.lua' -print0)

# Every file in the TOC exists.
while IFS= read -r line; do
  line="${line%$'\r'}"
  [[ -z "$line" || "$line" == \#* ]] && continue
  path="PuzzlesPeons/${line//\\//}"
  path="${path%% \[*}"
  [ -f "$path" ] || { echo "TOC lists missing file: $path"; status=1; }
done < PuzzlesPeons/PuzzlesPeons.toc

# Font rule: player text may use only ASCII plus the middle dot (U+00B7, which other Forever addons render).
if command -v python >/dev/null 2>&1; then
  python -I - <<'PY' || status=1
import glob, sys
bad = []
for f in glob.glob('PuzzlesPeons/**/*.lua', recursive=True):
    for n, line in enumerate(open(f, encoding='utf-8'), 1):
        if any(ord(ch) > 127 and ch != '·' for ch in line):
            bad.append(f'{f}:{n}: non-ASCII character the client font may lack')
if bad: print(chr(10).join(bad))
sys.exit(1 if bad else 0)
PY
fi
"$root/scripts/lua.sh" tests/run.lua tests/*_test.lua || status=1
exit $status
