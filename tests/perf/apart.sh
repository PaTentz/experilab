#!/usr/bin/env bash
# The picture is drawn on a processor core of its own (Project Settings > Rendering > Driver > Threads > Thread Model: Separate): does the game hold?
# Hidden, about a minute. Run it for a new enemy, boss or effect: it says what stops the game, what asks the renderer something back every
# frame (then both cores wait), and which numbers two cores work on at once (that can end the game).
# ("free_rid can only be called from the render thread" at a restart, from Transition's _swap: Godot's own, seen in 1 run of 15. It says no to it, and a
# little graphics memory isn't given back.)
# Usage: bash tests/perf/apart.sh [modes with +] [seed] [ticks in each] [more for apart.gd: makers=4 ...]     (33+34: the endless mode from wave 18, the new ones; ids: resources/modes)
# (60 pictures a second, one for each tick: Godot only speaks of waiting when it happens in more than 5 pictures in a row.)
cd "$(dirname "$0")/../.." || exit 1
. tests/helpers/common.sh
log=$(mktemp)
powershell -NoProfile -ExecutionPolicy Bypass -File tools/quiet_run.ps1 "$(cygpath -w "$log")" 115 --audio-driver Dummy --path . --render-thread separate \
	--resolution 1920x1080 --fixed-fps 60 -s res://tests/perf/apart.gd -- --lab-defaults "modes=${1:-33+34}" "seed=${2:-1}" "frames=${3:-900}" "${@:4}" > /dev/null 2>&1
grep -a "^APART" "$log"
bad=0
grep -aq "^APART drawn on a core of its own: true" "$log" || { echo "FAIL: it wasn't drawn on a core of its own"; bad=1; }
grep -aq "^APART nobody played" "$log" && bad=1
grep -aq "^APART all done" "$log" || { echo "FAIL: it stopped before the end"; bad=1; }
for what in "SCRIPT ERROR" "can only be called from the render thread" "causing RenderingServer synchronizations on every frame" "p_elem->_root"; do
	n=$(grep -a -c "$what" "$log")
	[ "$n" -gt 0 ] || continue
	bad=1
	echo "FAIL: $n times \"$what\", from:"
	grep -a -A8 "$what" "$log" | grep -a "\[0\]" | sort | uniq -c | sort -rn | head -5
done
if [ $bad -eq 0 ]; then echo "ALL OK"; rm -f "$log"; else echo "all it said: $log"; fi
exit $bad
