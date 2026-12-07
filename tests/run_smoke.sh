#!/usr/bin/env bash
# Fast headless checks: the real game boots clean, then the smoke test runs.
# Usage: bash tests/run_smoke.sh               (override Godot with GODOT=/path/to/godot)
#        bash tests/run_smoke.sh --only=argosy,shrike   just those sections (setup always runs)
#        bash tests/run_smoke.sh --times               how long each section took, slowest first
GODOT="${GODOT:-/f/GODOT/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1
SLOW=50      # seconds: past this the run still passes but says to look at --times
LIMIT=120    # seconds: past this it's stuck, not slow

fail=0
boot=$(timeout 30 "$GODOT" --headless --path . --fixed-fps 60 --quit-after 120 -- --lab-defaults 2>&1)
if echo "$boot" | grep -qE "SCRIPT ERROR|^ERROR"; then
	echo "BOOT FAILED:"; echo "$boot" | grep -A3 -E "SCRIPT ERROR|^ERROR" | head -20; fail=1
else
	echo "PASS  game boots clean"
fi

start=$SECONDS
out=$(timeout $LIMIT "$GODOT" --headless --path . --fixed-fps 60 -s res://tests/smoke_test.gd -- --lab-defaults "$@" 2>&1)
code=$?
took=$((SECONDS - start))
echo "$out" | grep -E "^(PASS|FAIL|SMOKE|TIME)"
errors=$(echo "$out" | grep -cE "SCRIPT ERROR|^ERROR")
if [ "$errors" -gt 0 ]; then
	echo "SCRIPT ERRORS ($errors):"; echo "$out" | grep -A3 -E "SCRIPT ERROR|^ERROR" | head -20; fail=1
fi
if [ $code -eq 124 ]; then
	echo "TIMED OUT after ${LIMIT} s (stuck somewhere: the last PASS/FAIL line above is where)"; fail=1
elif [ $code -ne 0 ]; then
	fail=1
fi
echo "took ${took} s"
[ $took -gt $SLOW ] && echo "SLOW: over ${SLOW} s - run with --times to see which sections grew"

[ $fail -eq 0 ] && echo "ALL OK" || { echo "FAILED"; exit 1; }
