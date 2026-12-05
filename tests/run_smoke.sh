#!/usr/bin/env bash
# Fast headless checks: the real game boots clean, then the smoke test runs.
# Usage: bash tests/run_smoke.sh      (override Godot with GODOT=/path/to/godot)
GODOT="${GODOT:-/f/GODOT/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1

fail=0
boot=$(timeout 30 "$GODOT" --headless --path . --fixed-fps 60 --quit-after 120 -- --lab-defaults 2>&1)
if echo "$boot" | grep -qE "SCRIPT ERROR|^ERROR"; then
	echo "BOOT FAILED:"; echo "$boot" | grep -A3 -E "SCRIPT ERROR|^ERROR" | head -20; fail=1
else
	echo "PASS  game boots clean"
fi

out=$(timeout 60 "$GODOT" --headless --path . --fixed-fps 60 -s res://tests/smoke_test.gd -- --lab-defaults 2>&1)
code=$?
echo "$out" | grep -E "^(PASS|FAIL|SMOKE)"
errors=$(echo "$out" | grep -cE "SCRIPT ERROR|^ERROR")
if [ "$errors" -gt 0 ]; then
	echo "SCRIPT ERRORS ($errors):"; echo "$out" | grep -A3 -E "SCRIPT ERROR|^ERROR" | head -20; fail=1
fi
[ $code -ne 0 ] && fail=1

[ $fail -eq 0 ] && echo "ALL OK" || { echo "FAILED"; exit 1; }
