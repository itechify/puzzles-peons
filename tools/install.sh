#!/usr/bin/env bash
# Copies the addon into a WoW AddOns folder.
#
#   tools/install.sh "<WoW>/_forever_/Interface/AddOns"            install (replaces a previous install)
#   tools/install.sh --dry-run "<path to an AddOns folder>"        list what would be copied, change nothing
#
# Only what the client loads is copied: *.png (source art; the client reads .tga/.blp), documents, editor
# and OS leftovers and test files stay behind. The previous PuzzlesPeons folder is replaced as a whole, so
# files that were removed from the addon do not linger. SavedVariables live under WTF/ and are not touched.
#
# The copy is staged next to the destination and swapped in at the end, so a failed copy never leaves a
# half-installed addon. If the game is running, /reload picks up changed files; a brand-new addon folder or
# a changed .toc needs a client restart.
set -euo pipefail

usage() {
  sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'
  exit 2
}

dry_run=0
target=""
for arg in "$@"; do
  case "$arg" in
    --dry-run|-n) dry_run=1 ;;
    --help|-h) usage ;;
    -*) echo "install.sh: unknown option $arg" >&2; usage ;;
    *) if [ -n "$target" ]; then echo "install.sh: more than one path given" >&2; usage; fi; target="$arg" ;;
  esac
done
[ -n "$target" ] || usage

root="$(cd "$(dirname "$0")/.." && pwd)"
src="$root/PuzzlesPeons"
name="PuzzlesPeons"

[ -f "$src/$name.toc" ] || { echo "install.sh: $src/$name.toc not found" >&2; exit 1; }
[ -d "$target" ] || { echo "install.sh: '$target' is not a folder. Pass the game's Interface/AddOns folder." >&2; exit 1; }

target="$(cd "$target" && pwd)"
dest="$target/$name"

# Refuse to replace a folder that is not a previous install of this addon.
if [ -e "$dest" ] && [ ! -f "$dest/$name.toc" ]; then
  echo "install.sh: '$dest' exists but has no $name.toc; not touching it." >&2
  exit 1
fi
case "$(basename "$target" | tr '[:upper:]' '[:lower:]')" in
  addons) ;;
  *) echo "install.sh: note: '$target' is not named AddOns; installing there anyway." >&2 ;;
esac

# Files the client needs. Everything else is a development file.
list_files() {
  ( cd "$src" && find . -type f \
      ! -name '*.png' ! -name '*.psd' ! -name '*.xcf' ! -name '*.svg' ! -name '*.kra' \
      ! -name '*.md' ! -name '*.txt' ! -name '*.orig' ! -name '*.rej' ! -name '*.bak' ! -name '*.tmp' \
      ! -name '*~' ! -name '.*' ! -name 'Thumbs.db' ! -name 'desktop.ini' \
      ! -name '*_test.lua' ! -name '*.spec.lua' \
      ! -path '*/.git/*' ! -path '*/_scratch/*' ! -path '*/tests/*' ! -path '*/node_modules/*' \
      -print | sed 's|^\./||' | LC_ALL=C sort )
}

files="$(list_files)"
count="$(printf '%s\n' "$files" | grep -c . || true)"

# Every file the TOC loads must be in the list, or the client would stop at the first missing one.
missing=0
while IFS= read -r line; do
  line="${line%$'\r'}"
  case "$line" in ''|'#'*) continue ;; esac
  rel="${line//\\//}"
  rel="${rel%% \[*}"
  if ! printf '%s\n' "$files" | grep -Fxq "$rel"; then
    echo "install.sh: the TOC lists '$rel' but it would not be copied." >&2
    missing=1
  fi
done < "$src/$name.toc"
[ "$missing" -eq 0 ] || exit 1

if [ "$dry_run" -eq 1 ]; then
  printf '%s\n' "$files"
  echo "install.sh: dry run: $count files would be copied to $dest"
  exit 0
fi

stage="$target/.$name.installing.$$"
rm -rf "$stage"
mkdir -p "$stage"
trap 'rm -rf "$stage"' EXIT

printf '%s\n' "$files" | while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  mkdir -p "$stage/$(dirname "$rel")"
  cp "$src/$rel" "$stage/$rel"
done

rm -rf "$dest"
mv "$stage" "$dest"
trap - EXIT

echo "install.sh: copied $count files to $dest"
echo "install.sh: /reload in game (restart the client if this is the first install or the .toc changed), then /pp."
