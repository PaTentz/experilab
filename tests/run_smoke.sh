#!/usr/bin/env bash
# Fast headless checks: the real game boots clean, then the smoke test runs.
# Usage: bash tests/run_smoke.sh               (override Godot with GODOT=/path/to/godot)
#        bash tests/run_smoke.sh --only=argosy,shrike   just those sections (setup always runs)
#        bash tests/run_smoke.sh --times               how long each section took, slowest first
#        bash tests/run_smoke.sh --serial              everything in one process (slower; the old way)
# A full run is split over 4 Godot processes running at once (each does the setup first):
# the three lists below hold the slow sections, the fourth process runs everything else, so a
# new section always runs somewhere. Rebalance with --times when one process gets much slower.
GODOT="${GODOT:-/f/GODOT/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1
SLOW=40      # seconds (75 with --serial): past this the run still passes but says to look at --times
LIMIT=120    # seconds: past this it's stuck, not slow
SHARD_A="park,argosy,sword,duelist,consultant,kitmode"
SHARD_B="vertigo,bosslook,bossfriend,movetrace,foetrials"
SHARD_C="kit,killmoment,murmur"

serial=0
args=()
for a in "$@"; do
	case "$a" in
		--serial) serial=1; SLOW=75 ;;
		--only=*) serial=1; args+=("$a") ;;
		*) args+=("$a") ;;
	esac
done

fail=0
boot=$(timeout 30 "$GODOT" --headless --path . --fixed-fps 60 --quit-after 120 -- --lab-defaults 2>&1)
if echo "$boot" | grep -qE "SCRIPT ERROR|^ERROR"; then
	echo "BOOT FAILED:"; echo "$boot" | grep -A3 -E "SCRIPT ERROR|^ERROR" | head -20; fail=1
else
	echo "PASS  game boots clean"
fi

tmp=$(mktemp -d)
smoke() {   # smoke <out file> <extra args...>: one Godot process, its exit code into <out>.code
	local out=$1; shift
	timeout $LIMIT "$GODOT" --headless --path . --fixed-fps 60 -s res://tests/smoke_test.gd -- --lab-defaults "$@" > "$out" 2>&1
	echo $? > "$out.code"
}

start=$SECONDS
if [ $serial -eq 1 ]; then
	smoke "$tmp/1" "${args[@]}"
	parts=("$tmp/1")
else
	smoke "$tmp/1" --only=$SHARD_A "${args[@]}" &
	smoke "$tmp/2" --only=$SHARD_B --quiet-setup "${args[@]}" &
	smoke "$tmp/3" --only=$SHARD_C --quiet-setup "${args[@]}" &
	smoke "$tmp/4" --skip=$SHARD_A,$SHARD_B,$SHARD_C --quiet-setup "${args[@]}" &
	wait
	parts=("$tmp/1" "$tmp/2" "$tmp/3" "$tmp/4")
fi
took=$((SECONDS - start))

for p in "${parts[@]}"; do
	grep -E "^(PASS|FAIL)" "$p"
done
cat "${parts[@]}" | grep -E "^TIME" | awk '!seen[$NF]++' | sort -k2,2 -n -r   # (setup runs in each: the first one shown)
for p in "${parts[@]}"; do
	errors=$(grep -cE "SCRIPT ERROR|^ERROR" "$p")
	if [ "$errors" -gt 0 ]; then
		echo "SCRIPT ERRORS ($errors):"; grep -A3 -E "SCRIPT ERROR|^ERROR" "$p" | head -20; fail=1
	fi
	code=$(cat "$p.code")
	if [ "$code" -eq 124 ]; then
		echo "TIMED OUT after ${LIMIT} s (stuck somewhere: the last PASS/FAIL line of that process is where)"; fail=1
	elif [ "$code" -ne 0 ]; then
		fail=1
	fi
	if ! grep -q "^SMOKE PASS" "$p"; then fail=1; fi
done
fails=$(cat "${parts[@]}" | grep -c "^FAIL")
[ $fail -eq 0 ] && echo "SMOKE PASS" || echo "SMOKE FAIL ($fails)"
rm -rf "$tmp"
echo "took ${took} s"
[ $took -gt $SLOW ] && echo "SLOW: over ${SLOW} s - run with --times to see which sections grew"

[ $fail -eq 0 ] && echo "ALL OK" || { echo "FAILED"; exit 1; }
