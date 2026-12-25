#!/usr/bin/env bash
# Every check of the game, without a window: the real way in (main menu, PLAY, VERTIGO), the way out, the levels open in the editor, and
# all sections of tests/smoke/. tests/README.md says how to read it and how to add to it.
# Usage: bash tests/run_smoke.sh                      everything (about 3 minutes)
#        bash tests/run_smoke.sh --only=kit,vertigo   just these sections, in one process
#        bash tests/run_smoke.sh --list               which sections there are, and what each checks
#        bash tests/run_smoke.sh --skip=park          all but these
#        bash tests/run_smoke.sh --times              how long each section took, slowest first
#        bash tests/run_smoke.sh --save-times         the same, and the parts are balanced by it from now on (on a quiet PC)
#        bash tests/run_smoke.sh --only=zones --main  on the owner's MAIN preset (the sections about playing always are)
#        bash tests/run_smoke.sh --only=movetrace --record-traces   after a deliberate change to a move: record it anew
#        bash tests/run_smoke.sh --shards=1           everything in one process (slower; finds what one section leaves for the next)
# (another Godot: GODOT=/path/to/godot bash tests/run_smoke.sh)
cd "$(dirname "$0")/.." || exit 1
. tests/helpers/common.sh
SHARDS=4      # Godots side by side, each with its share of the sections (tests/helpers/suite_list.gd). More don't help on 6 cores: they slow each other down.
SLOW=240      # seconds for all of it (about 190 on a quiet PC): past this it still passes, and says so
TIMES=tests/section_times.txt

everything=1
save_times=0
args=()
for a in "$@"; do
	case "$a" in
		--list) "$GODOT" --headless --path . -s res://tests/smoke_test.gd -- --lab-defaults --list 2>&1 | grep -v "^Godot Engine\|^SMOKE BEGINS\|^\[godot_ai\|^$"; exit "${PIPESTATUS[0]}" ;;
		--shards=*) SHARDS=${a#*=} ;;
		--save-times) save_times=1; args+=(--times) ;;
		--only=* | --shard=* | --alone) everything=0; args+=("$a") ;;
		*) args+=("$a") ;;
	esac
done

fail=0
start=$SECONDS
tmp=$(mktemp -d)
sections() {   # sections <name of the part> <options...>: one Godot that runs them
	local part=$1; shift
	watched "$tmp/$part.txt" "$GODOT" --headless --path . --fixed-fps 60 -s res://tests/smoke_test.gd -- --lab-defaults "$@"
}
errors_in() {   # the lines of <file> that are errors, but for the ones known to be harmless
	# THREE LEMONS' symbol shader: see HARMLESS in tests/helpers/error_catcher.gd.
	grep -A3 -E "SCRIPT ERROR|^ERROR" "$1" | grep -vxF 'ERROR: Condition "!actions.custom_samplers.has(function->arguments[j].tex_builtin)" is true. Continuing.'
}

# The real way in: the main menu opens, PLAY, VERTIGO (mode 7), a few seconds there.
watched "$tmp/boot.txt" "$GODOT" --headless --path . --fixed-fps 60 --quit-after 600 -- --lab-defaults --autoplay=7 &

# Closed at the worst moment, the game ends all the same (tests/closing.gd).
CLOSINGS=(read work)
if [ $everything -eq 1 ]; then
	for c in "${CLOSINGS[@]}"; do
		watched "$tmp/closing_$c.txt" "$GODOT" --headless --path . --fixed-fps 60 -s res://tests/closing.gd -- --lab-defaults --close-in=$c &
	done
fi

# The editor: opens tests/editor_check.tscn, which holds VERTIGO, the other levels and the test levels side by side. Catches
# what only breaks in the editor (a script a @tool script calls that isn't @tool itself...). Its "Enemies" node checks every
# enemy's yellow triangle and closes the editor when it's done.
if [ $everything -eq 1 ]; then
	( for try in 1 2; do   # (a second try only when Windows still held an add-on library the editor copies)
		watched "$tmp/editor.txt" "$GODOT" --headless --editor --path . tests/editor_check.tscn
		grep -q "Error copying library" "$tmp/editor.txt" || break
		sleep 2
	done ) &
fi

# Godot's own warnings about our scripts: none is how it should be (tools/warnings.sh).
if [ $everything -eq 1 ]; then
	( bash tools/warnings.sh > "$tmp/warnings.log" 2>&1; echo $? > "$tmp/warnings.code" ) &
fi

parts=()
if [ $everything -eq 1 ]; then
	for i in $(seq 1 "$SHARDS"); do
		parts+=("part$i")
		quiet=(--quiet-setup); [ "$i" -eq 1 ] && quiet=()
		sections "part$i" --shard=$i/$SHARDS "${quiet[@]}" "${args[@]}" &
	done
	wait
	# Time budgets next to other Godots would measure the crowd, not the code.
	parts+=("alone")
	sections alone --alone --quiet-setup "${args[@]}"
else
	parts=("sections")
	sections sections "${args[@]}"
	wait
fi
took=$((SECONDS - start))

# ---------------------------------------------------------------- what came of it

also_failed=0   # what is wrong besides the checks: a process that stopped, the editor...
no() { echo "FAIL  $1"; fail=1; also_failed=$((also_failed + 1)); }
how_it_ended() {   # in words, from its exit code
	case "$1" in
		stuck) echo "it was stuck: not a word for $SILENCE s" ;;
		"stuck at its start") echo "it was stuck at its start: $SILENT_START s and the game wasn't up yet, so no section is to blame" ;;
		*) echo "it stopped by itself (exit $1)" ;;
	esac
}

boot=$(cat "$tmp/boot.txt.code")
if [ -n "$(errors_in "$tmp/boot.txt" | grep -E "SCRIPT ERROR|^ERROR")" ]; then
	no "the game starts with errors:"; errors_in "$tmp/boot.txt" | head -20
elif [ "$boot" != 0 ]; then
	no "the game starts, but $(how_it_ended "$boot")"
elif ! grep -q "^autoplay: mode 7 " "$tmp/boot.txt"; then
	no "the game starts, but PLAY didn't get to VERTIGO"
else
	echo "PASS  the game starts: main menu, PLAY, VERTIGO"
fi

for part in "${parts[@]}"; do
	out=$tmp/$part.txt
	grep -E "^(PASS|FAIL|STOPPED|      in the section)" "$out"
	code=$(cat "$out.code")
	[ "$code" = 0 ] || fail=1
	if ! grep -qE "^(SMOKE (PASS|FAIL)|STOPPED)" "$out"; then
		no "$part: $(how_it_ended "$code"). The last thing it said:"; grep -v "^$" "$out" | tail -4
	fi
	# (Errors while the sections run fail them there. These came before the first one or after the last.)
	outside=$(errors_in <(sed '/^SMOKE BEGINS/,/^SMOKE \(PASS\|FAIL\)/d' "$out"))
	if [ -n "$(echo "$outside" | grep -E "SCRIPT ERROR|^ERROR")" ] && ! grep -q "^STOPPED" "$out"; then
		no "$part: errors as it started or closed:"; echo "$outside" | head -20
	fi
done
for part in "${parts[@]}"; do cat "$tmp/$part.txt"; done > "$tmp/all.txt"
grep "^TIME" "$tmp/all.txt" | awk '!seen[$NF]++' | sort -k2,2 -n -r   # (the start runs in each: the first one shown)

if [ $everything -eq 1 ]; then
	for c in "${CLOSINGS[@]}"; do
		code=$(cat "$tmp/closing_$c.txt.code")
		if [ "$code" != 0 ]; then
			no "closing the game ($c): $(how_it_ended "$code")"
		elif ! grep -q "^CLOSING .*: true" "$tmp/closing_$c.txt"; then
			no "closing the game ($c): it wasn't closed at that moment, so nothing was checked"
		elif [ -n "$(errors_in "$tmp/closing_$c.txt" | grep -E "SCRIPT ERROR|^ERROR")" ]; then
			no "closing the game ($c): with errors:"; errors_in "$tmp/closing_$c.txt" | head -20
		else
			echo "PASS  closing the game ends it, at a bad moment too: $(sed -n 's/^CLOSING  \(.*\): true.*/\1/p' "$tmp/closing_$c.txt")"
		fi
	done
	if [ "$(cat "$tmp/warnings.code")" = 0 ]; then
		echo "PASS  warnings: Godot has none about our scripts"
	else
		no "warnings: Godot has some about our scripts:"; head -20 "$tmp/warnings.log"
	fi
	ed=$tmp/editor.txt
	code=$(cat "$ed.code")
	# Godot 4.8 leaves one tab and its icon behind at exit for any add-on with a tab of its own, here the Dialogue one.
	# Exactly that one leftover is let through, and what the editor bridge (godot_ai) says about itself.
	said=$(grep -E "SCRIPT ERROR|^ERROR" "$ed" | grep -vE "^ERROR: 1 RID allocations of type .*DummyTexture.* leaked at exit|^ERROR: 1 resources still in use at exit|godot_ai|mcp")
	if grep -q "Error copying library" "$ed"; then
		echo "SKIPPED  editor: the project is open in another Godot editor, which holds its add-ons; close it to run this check"
	elif [ -n "$said" ]; then
		no "editor: it opens the levels with errors:"; echo "$said" | sort | uniq -c | head -8
	elif [ "$code" != 0 ]; then
		no "editor: it didn't finish opening the levels, $(how_it_ended "$code")"
	elif ! grep -q "^EDITOR ENEMIES" "$ed"; then
		no "editor: tests/editor_check.tscn never opened, so nothing in it was checked"
	else
		echo "PASS  editor: VERTIGO and the test levels open clean in the editor, and the enemies' yellow triangles tell the truth"
	fi
fi

if [ $save_times -eq 1 ] && [ $fail -eq 0 ]; then
	# Keeps the comment and the order; a new section goes to the end.
	awk 'FNR == NR { if ($1 == "TIME" && $4 != "setup") t[$4] = $2 / 1000; next }
		/^#/ || NF < 2 { print; next }
		{ printf "%s %.1f\n", $1, ($1 in t) ? t[$1] : $2; delete t[$1] }
		END { for (s in t) printf "%s %.1f\n", s, t[s] }' "$tmp/all.txt" $TIMES > "$tmp/times" && cp "$tmp/times" $TIMES
	echo "saved: $TIMES"
fi
echo "$(grep -c "^PASS" "$tmp/all.txt") checks passed, $(($(grep -c "^FAIL" "$tmp/all.txt") + also_failed)) failed"
end_logs "$tmp" $fail
echo "took ${took} s"
[ $everything -eq 1 ] && [ $took -gt $SLOW ] && echo "SLOW: over ${SLOW} s. A busy PC, or run with --times to see which sections grew"
[ $fail -eq 0 ] && echo "ALL OK" || { echo "FAILED"; exit 1; }
