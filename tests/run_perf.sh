#!/usr/bin/env bash
# Performance check: real frame times in a window (it draws), vsync off. Takes ~1.5 minutes
# (quick: ~0.5). Run it before and after a change, with nothing else busy, and compare the two.
# Usage: bash tests/run_perf.sh [quick]      (override Godot with GODOT=/path/to/godot)
#   frames       standing in each level (and, in VERTIGO, every script's cost)
#   door_windows a door's window into its world, up close: on vs off
#   sky          what the sky costs in VERTIGO: full / light / plain / off
#   endless      a late wave of the endless mode, you running through it
#   crowd        many kit fighters at once: each physics tick, 30 mixed / 50 shooting / 50 walking
# (The old enemies' and bosses' perf scripts - enemy_build, crowd, boss_stress - are in
# legacy/tests/perf/, with the old enemies.)
# All run with --lab-defaults: your saved Lab settings and run recordings are not touched.
cd "$(dirname "$0")/.." || exit 1
. tests/helpers/common.sh
quick=0; [ "$1" = "quick" ] && quick=1

run() {   # run <timeout s> <resolution> <script> <args...>: prints its result lines
	local t=$1 res=$2 script=$3; shift 3
	out=$(timeout "$t" "$GODOT" --path . --resolution "$res" -s "res://tests/perf/$script" -- --lab-defaults "$@" 2>&1)
	echo "$out" | grep -E "^(FRAMES|CROWD|ENDLESS|PERF)" || echo "NOTHING MEASURED: $script $* (it stopped, or wasn't done in $t s)"
	echo "$out" | grep -A2 -E "SCRIPT ERROR|^ERROR" | head -6
}

if [ $quick -eq 1 ]; then
	run 60 1920x1080 frames.gd mode=7 frames=600
	run 60 1920x1080 sky.gd frames=200
	run 60 1920x1080 door_windows.gd frames=120
	run 60 1920x1080 frames.gd mode=12 frames=300
	run 60 1920x1080 crowd.gd n=30 kind=mix frames=300
else
	for m in 1 7 12 13 14; do run 60 1920x1080 frames.gd mode=$m; done
	run 90 1920x1080 sky.gd frames=400
	run 90 1920x1080 door_windows.gd frames=240
	for k in "n=30 kind=mix" "n=50 kind=gunner" "n=50 kind=dummy"; do run 90 1920x1080 crowd.gd $k; done
	run 90 1920x1080 endless.gd wave=20
	run 90 1920x1080 frames.gd mode=7 frames=300 scripts=1 | grep -v "^FRAMES mode"
fi
