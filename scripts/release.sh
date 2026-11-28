#!/usr/bin/env bash
# Builds a release zip of the addon.
#
#   scripts/release.sh <version>            for example: scripts/release.sh 1.0.0
#   scripts/release.sh --force <version>    replace a zip of that version that already exists
#
# Steps: runs scripts/test.sh (any failure stops the release), stages the addon with tools/install.sh (so the zip holds
# exactly the files an install copies) into _scratch/release/, writes <version> into the staged PuzzlesPeons.toc, adds
# the repo's LICENSE (the GPL wants its text in every copy; installs leave it out), and zips the staged PuzzlesPeons folder to $PP_RELEASE_DIR/PuzzlesPeons-<version>.zip (default
# ~/Coding/_artifacts/puzzles-peons/releases). It prints the zip's size and file count.
#
# It never tags, commits or pushes, and never edits the repo's own PuzzlesPeons.toc: the version lives in the staged copy.
set -euo pipefail

usage() {
  sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'
  exit 2
}

force=0
version=""
for arg in "$@"; do
  case "$arg" in
    --force|-f) force=1 ;;
    --help|-h) usage ;;
    -*) echo "release.sh: unknown option $arg" >&2; usage ;;
    *) if [ -n "$version" ]; then echo "release.sh: more than one version given" >&2; usage; fi; version="$arg" ;;
  esac
done
[ -n "$version" ] || usage

# A version goes into a file name and a sed replacement: digits first, then letters, digits, dots, plus and minus only.
if ! [[ "$version" =~ ^[0-9][0-9A-Za-z.+-]*$ ]]; then
  echo "release.sh: '$version' is not a version (expected something like 1.0.0 or 1.0.1-beta)." >&2
  exit 2
fi

root="$(cd "$(dirname "$0")/.." && pwd)"
name="PuzzlesPeons"
toc="$root/$name/$name.toc"
out_dir="${PP_RELEASE_DIR:-$HOME/Coding/_artifacts/puzzles-peons/releases}"
zip="$out_dir/$name-$version.zip"

if [ -e "$zip" ] && [ "$force" -ne 1 ]; then
  echo "release.sh: $zip already exists. Pass --force to replace it." >&2
  exit 1
fi

cd "$root"
toc_before="$(git hash-object "$toc")"
commit="$(git rev-parse --short HEAD)"
if [ -n "$(git status --porcelain)" ]; then
  echo "release.sh: warning: the working tree has uncommitted changes; the zip holds them, not commit $commit alone." >&2
fi

mkdir -p "$root/_scratch"
echo "release.sh: running scripts/test.sh"
if ! bash scripts/test.sh >"$root/_scratch/release-test.log" 2>&1; then
  tail -20 "$root/_scratch/release-test.log" >&2
  echo "release.sh: scripts/test.sh failed (full log: _scratch/release-test.log); no zip written." >&2
  exit 1
fi
echo "release.sh: tests pass"

# Stage with install.sh itself. The stage's parent is named AddOns so install.sh takes it for an AddOns folder.
stage_root="$root/_scratch/release/AddOns"
rm -rf "$root/_scratch/release"
mkdir -p "$stage_root"
bash tools/install.sh "$stage_root" >/dev/null
stage="$stage_root/$name"
staged_toc="$stage/$name.toc"
[ -f "$staged_toc" ] || { echo "release.sh: install.sh did not stage $name.toc" >&2; exit 1; }

# The version, in the staged toc only. Exactly one "## Version:" line; keep a CRLF ending if the toc has one.
n="$(grep -c '^## Version:' "$staged_toc" || true)"
[ "$n" -eq 1 ] || { echo "release.sh: expected one '## Version:' line in $name.toc, found $n" >&2; exit 1; }
cr=$'\r'
sed -i -E "s/^## Version:[^${cr}]*/## Version: $version/" "$staged_toc"
tr -d '\r' <"$staged_toc" | grep -Fxq "## Version: $version" || { echo "release.sh: could not write the version into the staged toc" >&2; exit 1; }

if [ "$(git hash-object "$toc")" != "$toc_before" ]; then
  echo "release.sh: the repo's $name.toc changed during the release; stopping." >&2
  exit 1
fi

# The license travels with the zip. Only the release adds it: tools/install.sh copies the addon's own files.
[ -f "$root/LICENSE" ] || { echo "release.sh: no LICENSE at the repo root" >&2; exit 1; }
cp "$root/LICENSE" "$stage/LICENSE"

mkdir -p "$out_dir"
staged_count="$(cd "$stage" && find . -type f | wc -l | tr -d ' ')"

# Python's zipfile: forward-slash entry names under $name/, sorted, no directory entries.
py_path() { if command -v cygpath >/dev/null 2>&1; then cygpath -w "$1"; else printf '%s' "$1"; fi; }
tmp_zip="$zip.partial"
rm -f "$tmp_zip"
python -I - "$(py_path "$stage")" "$(py_path "$tmp_zip")" "$name" <<'PY'
import os, sys, zipfile
stage, out, name = sys.argv[1], sys.argv[2], sys.argv[3]
files = []
for base, _, names in os.walk(stage):
    for n in names:
        full = os.path.join(base, n)
        files.append((os.path.relpath(full, stage).replace(os.sep, '/'), full))
files.sort()
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for rel, full in files:
        z.write(full, name + '/' + rel)
PY
mv -f "$tmp_zip" "$zip"

zip_count="$(python -I -c 'import sys, zipfile; print(len(zipfile.ZipFile(sys.argv[1]).namelist()))' "$(py_path "$zip")")"
if [ "$zip_count" != "$staged_count" ]; then
  echo "release.sh: the zip holds $zip_count files but $staged_count were staged" >&2
  exit 1
fi
bytes="$(wc -c <"$zip" | tr -d ' ')"
size="$(python -I -c 'import sys; print("%.1f MB" % (int(sys.argv[1]) / 1048576.0))' "$bytes")"

echo "release.sh: $name $version from commit $commit"
echo "release.sh: $zip"
echo "release.sh: $size ($bytes bytes), $zip_count files"
echo "release.sh: nothing was tagged or pushed. The staged copy is in _scratch/release/AddOns/$name."
