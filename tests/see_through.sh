#!/usr/bin/env bash
# Do the enemies you see through in third person look as they always do: their paint, their black line, their shadow, no lamp through a wall?
# It draws, so it needs a window (about half a minute). Usage: bash tests/see_through.sh [only=jack,hasp] [mode=34] [out=<file.jpg>]
cd "$(dirname "$0")/.." || exit 1
. tests/helpers/common.sh
out=$(timeout 160 "$GODOT" --audio-driver Dummy --fixed-fps 60 --path . --resolution 1280x720 -s res://tests/perf/see_through.gd -- --lab-defaults --no-mouse "$@" 2>&1)
code=$?
echo "$out" | grep "^SEEN" || echo "NOTHING SEEN: it stopped, or wasn't done in time"
echo "$out" | grep -A2 -E "SCRIPT ERROR|^ERROR" | head -12
exit $code
