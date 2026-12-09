#!/usr/bin/env bash
# Copy THREE LEMONS (the slot machine) from its own project into EXPERILAB, where the arcade
# cabinet in VERTIGO runs it. Run after changing the slot over there:
#     bash tools/sync_three_lemons.sh [path to the slot's project]   (default: ../newgameproject)
# It lands at the same path as in its own project (res://prototypes/three_lemons/), so its code
# runs unchanged. Its own tests stay behind (EXPERILAB's smoke tests cover the cabinet).
# Then open the editor once, or run: Godot --headless --path . --import
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
src="${1:-$here/../newgameproject}/prototypes/three_lemons"
dst="$here/prototypes/three_lemons"
[ -f "$src/three_lemons.tscn" ] || { echo "no slot machine at $src"; exit 1; }
rm -rf "$dst"
mkdir -p "$dst"
( cd "$src" && find . -path ./tests -prune -o -type f -print ) | while read -r f; do
	mkdir -p "$dst/$(dirname "$f")"
	cp "$src/$f" "$dst/$f"
done
echo "copied $(find "$dst" -type f | wc -l) files from $src"
