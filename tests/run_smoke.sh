#!/usr/bin/env bash
# Fast headless checks: the real game starts and gets into VERTIGO, then every section of the smoke test runs.
# Usage: bash tests/run_smoke.sh               (override Godot with GODOT=/path/to/godot)
#        bash tests/run_smoke.sh --only=kit,vertigo      just those sections, one after another (names: _sections() in tests/smoke_test.gd)
#        bash tests/run_smoke.sh --times               how long each section took, slowest first
#        bash tests/run_smoke.sh --serial              everything in one process (slower; the old way)
#        bash tests/run_smoke.sh --only=movetrace --record-traces   save the move traces anew (after a deliberate change to a move)
#        bash tests/run_smoke.sh --only=zones --main   any section on the user's MAIN preset, as in an exe (the ones about playing always are: ON_MAIN in tests/smoke_test.gd)
# A full run is split over 4 Godot processes running at once (each loads the game first):
# the three lists below hold the slow sections, the fourth process runs everything else, so a
# new section always runs somewhere: the fourth slowly grows. Rebalance with --times when one process gets
# much slower than the others. Rebalanced 2026-12-22 (yourspeed to the first): each takes 130 to 150 s, the whole run about
# 2 and a half minutes ("yourspeed", in the first, takes 17 to 34 s by luck: leave it room). Not more processes: this PC has
# 6 cores, and the editor and boot checks run alongside; a 5th made every process slower (tried 2026-12-14).
# Then the perf section runs alone (its timings need a quiet machine).
cd "$(dirname "$0")/.." || exit 1
. tools/godot_path.sh
SLOW=170     # seconds, a full run: past this it still passes, but says to look at --times
LIMIT=180    # seconds: past this a process is stuck, not slow (both longer with --serial, where one does everything)
# Four shards side by side, balanced by --times (more didn't help: 2026-12-14, six on 12 threads
# slowed each other to the same wall time, 30 % more work in all). The rest go in the last.
SHARD_A="yourspeed,ttk_a,ttk_b,ttk_c,movetrace,skinlessmode,hasp,pit,haspmode,rawhidemode,run,secondshot"
SHARD_B="park,sound_lab,sword,look,consultant,hazards,liquids,whole,throat,ways,pitwalls,blade,blademode,bladeending,bladehall,bladefall"
SHARD_C="bladeanswers,bladeline,bladeshapes,bladeside,turninground,vertigo,kit,basics_lab,holder,crowd,kitmode,winch,winchmode,mantleset,choir,witness,deepmouth,knockdoor,popups,firerate,basics_guns,foresight,lob"

serial=0   # one process instead of four
args=()
for a in "$@"; do
	case "$a" in
		--serial) serial=1; SLOW=600; LIMIT=900 ;;
		--only=*) serial=1; args+=("$a") ;;
		*) args+=("$a") ;;
	esac
done

# A fresh clone has no .godot folder yet: Godot reads every file once, or nothing finds anything.
if [ ! -f .godot/global_script_class_cache.cfg ]; then
	echo "First time here: Godot imports the project (a few minutes)..."
	"$GODOT" --headless --path . --import > /dev/null 2>&1
fi

fail=0
start=$SECONDS
tmp=$(mktemp -d)
# The real way in, in the background alongside the tests: the main menu opens, PLAY, VERTIGO (mode 7), a few seconds there.
( timeout 90 "$GODOT" --headless --path . --fixed-fps 60 --quit-after 600 -- --lab-defaults --autoplay=7 > "$tmp/boot.txt" 2>&1
  echo $? > "$tmp/boot.code" ) &
boot_pid=$!
smoke() {   # smoke <out file> <extra args...>: one Godot process, its exit code into <out>.code
	local out=$1; shift
	timeout $LIMIT "$GODOT" --headless --path . --fixed-fps 60 -s res://tests/smoke_test.gd -- --lab-defaults "$@" > "$out" 2>&1
	echo $? > "$out.code"
}

# The editor: one headless editor opens tests/editor_check.tscn, which holds VERTIGO and the
# test levels side by side (pieces of every kind, the park, lava, the parts, hazards, zones,
# water, rooms), in the background while the game tests run. Catches what only breaks in the
# editor (a script a @tool script calls that isn't @tool itself...). A new level to check goes
# into that scene. Its "Enemies" node checks every enemy's yellow triangle there, and closes the editor when it's done
# (a fixed number of frames could be over before the scene was even open). Not with --only.
edit_check=0
if [ $serial -eq 0 ] || [ ${#args[@]} -eq 0 ]; then
	edit_check=1
	( for try in 1 2; do   # (a second try only when Windows still held an add-on library the editor copies)
		timeout 90 "$GODOT" --headless --editor --path . tests/editor_check.tscn > "$tmp/ed_levels.txt" 2>&1
		echo $? > "$tmp/ed_code"
		grep -q "Error copying library" "$tmp/ed_levels.txt" || break
		sleep 2
	done ) &
	edit_pid=$!
fi

if [ $serial -eq 1 ]; then
	smoke "$tmp/1" "${args[@]}"
	parts=("$tmp/1")
else
	smoke "$tmp/1" --only=$SHARD_A "${args[@]}" &
	smoke "$tmp/2" --only=$SHARD_B --quiet-setup "${args[@]}" &
	smoke "$tmp/3" --only=$SHARD_C --quiet-setup "${args[@]}" &
	smoke "$tmp/4" --skip=$SHARD_A,$SHARD_B,$SHARD_C,perf --quiet-setup "${args[@]}" &
	wait
	if [ $edit_check -eq 1 ]; then wait $edit_pid 2>/dev/null; fi
	# The perf budgets (how long a load frame, the Lab, the hook's aim search take) run last, by
	# themselves: timed next to other Godots they measure the crowd, not the code.
	smoke "$tmp/5" --only=perf --quiet-setup "${args[@]}"
	parts=("$tmp/1" "$tmp/2" "$tmp/3" "$tmp/4" "$tmp/5")
fi
if [ $edit_check -eq 1 ]; then wait $edit_pid 2>/dev/null; fi   # (the plain wait above may already have reaped it)
wait $boot_pid 2>/dev/null
# (THREE LEMONS' symbol shader hands its TEXTURE to a function. Without a screen, Godot 4.8 grumbles about
# that each time it's compiled; in a window it doesn't, and the symbols look right, 2026-12-18. Only exactly that line is let through.)
sed -i '/^ERROR: Condition "!actions.custom_samplers.has(function->arguments\[j\].tex_builtin)" is true. Continuing.$/d' "$tmp/boot.txt" "${parts[@]}"
if grep -qE "SCRIPT ERROR|^ERROR" "$tmp/boot.txt"; then
	echo "FAIL  the game starts with errors:"; grep -A3 -E "SCRIPT ERROR|^ERROR" "$tmp/boot.txt" | head -20; fail=1
elif [ "$(cat "$tmp/boot.code")" != "0" ]; then
	echo "FAIL  the game starts, but didn't end by itself (exit $(cat "$tmp/boot.code"), 124 = stuck)"; fail=1
elif ! grep -q "^autoplay: mode 7 " "$tmp/boot.txt"; then
	echo "FAIL  the game starts, but PLAY didn't get to VERTIGO"; fail=1
else
	echo "PASS  the game starts: main menu, PLAY, VERTIGO"
fi
took=$((SECONDS - start))

for p in "${parts[@]}"; do
	grep -E "^(PASS|FAIL|STOPPED)" "$p"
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
if [ $edit_check -eq 1 ]; then
	ed_fail=0
	# The project open in another editor: that one holds the add-on libraries, so nothing here can be judged.
	ed_held=0
	grep -q "Error copying library" "$tmp/ed_levels.txt" && ed_held=1
	for e in "$tmp"/ed_*.txt; do
		[ $ed_held -eq 1 ] && break
		# (Godot 4.8 leaves one tab and its icon behind at exit for any add-on with its own tab, here the
		# Dialogue one; an empty add-on does it too, 2026-12-15. Only exactly that one leftover is let through.)
		sed -i -E "/^ERROR: 1 RID allocations of type .*DummyTexture.* leaked at exit/d; /^ERROR: 1 resources still in use at exit/d" "$e"
		n=$(grep -E "SCRIPT ERROR|^ERROR" "$e" | grep -vc "godot_ai\|mcp")
		if [ "$n" -gt 0 ]; then
			echo "FAIL  editor: $(basename "$e" .txt | sed s/^ed_//) opens with $n errors:"; grep -E "SCRIPT ERROR|^ERROR" "$e" | grep -v "godot_ai\|mcp" | sort | uniq -c | head -5; ed_fail=1; fail=1
		fi
	done
	if [ $ed_held -eq 0 ] && [ "$(cat "$tmp/ed_code" 2>/dev/null)" != "0" ]; then
		echo "FAIL  editor: it didn't finish opening the levels (exit $(cat "$tmp/ed_code" 2>/dev/null), 124 = timed out)"; ed_fail=1; fail=1
	fi
	if [ $ed_held -eq 0 ] && ! grep -q "^EDITOR ENEMIES" "$tmp/ed_levels.txt"; then
		echo "FAIL  editor: tests/editor_check.tscn never opened, so nothing in it was checked"; ed_fail=1; fail=1
	fi
	[ $ed_held -eq 1 ] && echo "SKIPPED  editor: the project is open in another Godot editor, which holds its add-ons; close it to run this check"
	[ $ed_held -eq 0 ] && [ $ed_fail -eq 0 ] && echo "PASS  editor: VERTIGO and the test levels open clean in the editor, and the enemies' yellow triangles tell the truth"
fi
fails=$(cat "${parts[@]}" | grep -c "^FAIL")
[ $fail -eq 0 ] && echo "SMOKE PASS" || echo "SMOKE FAIL ($fails)"
if [ $fail -eq 0 ]; then rm -rf "$tmp"; else echo "everything the processes said: $(cygpath -w "$tmp" 2>/dev/null || echo "$tmp")"; fi
echo "took ${took} s"
[ $took -gt $SLOW ] && echo "SLOW: over ${SLOW} s - run with --times to see which sections grew"

[ $fail -eq 0 ] && echo "ALL OK" || { echo "FAILED"; exit 1; }
