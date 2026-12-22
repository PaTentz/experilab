#!/usr/bin/env bash
# Makes the player's body and takes pictures of it, in a window, from the project's folder:
#   bash tools/bodies/player/look.sh <folder, outside the project> [poses: hunt run ready]
# The pictures and the big <pose>.json files go to that folder. The game has only what you see of yourself (view.sh).
OUT="$1"
if [ -z "$OUT" ]; then echo "say which folder"; exit 1; fi
export OUT
mkdir -p "$OUT"
shift
. tools/godot_path.sh
if [ $# -eq 0 ]; then set -- hunt run ready; fi
pids=()
for p in "$@"; do
	node tools/bodies/player/player.js "$p" "$OUT" &
	pids+=($!)
done
for i in "${pids[@]}"; do wait "$i" || exit 1; done
for p in "$@"; do
	POSE="$p" timeout 120 "$GODOT" --path . --resolution 1600x1200 -s res://tools/bodies/player/photo.gd -- --lab-defaults --no-mouse 2>&1 | grep -E "SCRIPT ERROR|Parse|at:"
done
ls "$OUT"
