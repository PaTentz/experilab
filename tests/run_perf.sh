#!/usr/bin/env bash
# Performance check: real frame times in a window (it draws), vsync off. Takes ~1.5 minutes
# (quick: ~0.5). Compare with the numbers in the last run; anything INVALID didn't measure
# what it says (see the reason) and its numbers mean nothing.
# Usage: bash tests/run_perf.sh [quick]      (override Godot with GODOT=/path/to/godot)
#   frames       standing in each level (and, in VERTIGO, every script's cost)
#   door_windows a door's window into its world, up close: on vs off
#   sky          what the sky costs in VERTIGO: full / light / plain / off
# (The old enemies' and bosses' perf scripts - enemy_build, crowd, boss_stress - are in
# legacy/tests/perf/, with the old enemies.)
# All run with --lab-defaults: your saved Lab settings and run recordings are not touched.
GODOT="${GODOT:-/f/GODOT/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1
quick=0; [ "$1" = "quick" ] && quick=1

run() {   # run <timeout s> <resolution> <script> <args...>: prints its result lines
	local t=$1 res=$2 script=$3; shift 3
	out=$(timeout "$t" "$GODOT" --path . --resolution "$res" -s "res://tests/perf/$script" -- --lab-defaults "$@" 2>&1)
	echo "$out" | grep -E "^(FRAMES|BUILD|CROWD|BOSS|PERF)"
	echo "$out" | grep -E "SCRIPT ERROR" | head -3
}

if [ $quick -eq 1 ]; then
	run 60 1920x1080 frames.gd mode=7 frames=600
	run 60 1920x1080 sky.gd frames=200
	run 60 1920x1080 door_windows.gd frames=120
	run 60 1920x1080 frames.gd mode=12 frames=300
else
	for m in 1 7 12 13 14; do run 60 1920x1080 frames.gd mode=$m; done
	run 90 1920x1080 sky.gd frames=400
	run 90 1920x1080 door_windows.gd frames=240
	run 90 1920x1080 frames.gd mode=7 frames=300 scripts=1 | grep -v "^FRAMES mode"
fi
