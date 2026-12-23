#!/usr/bin/env bash
# Do the enemies still fight exactly as they did at the last commit? Four fights against a crowd in VERTIGO, written down with the scripts as
# they are now and as they were, and compared tick by tick (about a minute, no window).
# Usage: bash tests/same_fight.sh           SAME, or from which tick it's another fight, and who is the first to differ
#        bash tests/same_fight.sh time      50 enemies, now and before: how long a tick takes (nothing else busy)
#        bash tests/same_fight.sh new-shots the same with the Lab's New Enemy Shots on now, and how many flew together
#        bash tests/same_fight.sh costs     what each script takes of that, slowest first
# Bodies bumping into each other settle a millionth of a metre apart now and then, and from there it's another fight (the little ones the
# Deepmouth throws do it most): one that parts is run twice more each way. A change of yours parts it at the same tick every time.
cd "$(dirname "$0")/.." || exit 1
. tests/helpers/common.sh
tmp=$(mktemp -d)
mkdir "$tmp/before"
for p in $(git diff HEAD --name-only --diff-filter=M -- 'scripts/*.gd'); do git show "HEAD:$p" > "$tmp/before/${p//\//__}"; done
was=$(cygpath -m "$tmp/before" 2>/dev/null || echo "$tmp/before")
out=$(cygpath -m "$tmp" 2>/dev/null || echo "$tmp")
{ git ls-files --others --exclude-standard -- '*.tres'; git diff HEAD --name-only --diff-filter=A -- '*.tres'; } | sed 's|^|res://|' > "$tmp/new.txt"   # (moves that weren't there: the fight without them)

fight() {   # fight <name> <options...>
	local name=$1; shift
	timeout 90 "$GODOT" --headless --path . --fixed-fps 60 -s res://tests/perf/same_fight.gd -- --lab-defaults "out=$out/$name.txt" "new=$out/new.txt" "$@" > "$tmp/$name.log" 2>&1
	grep -aE "^FIGHT|SCRIPT ERROR" -A1 "$tmp/$name.log" | grep -vE "^--|written down|^WARNING" | head -40
}

if [ "$1" = "time" ]; then
	for i in 1 2; do echo "now:    $(fight now each=5 ticks=800 time=1)"; echo "before: $(fight before each=5 ticks=800 time=1 "old=$was")"; done
	exit
elif [ "$1" = "costs" ]; then
	fight costs each=5 ticks=600 costs=1
	exit
fi

now=""
[ "$1" = "new-shots" ] && now="new_shots=1"
declare -A what=(
	[all_but_the_thrower]="kinds=beast,headsman,hasp,witness,reunion,winch,undertaker,hide,choir seed=7"
	[many_attack_at_once]="kinds=beast,headsman,hasp,undertaker,winch,knock,hide tickets=20 seed=11"
	[bosses_and_the_test_ones]="kinds=blade,bride,groom,gunner_dummy,test_dummy,knock each=1 tickets=20 seed=5"
	[from_far_off]="kinds=witness,reunion,deepmouth,choir,hasp each=3 far=25 tickets=20 seed=3"
)
for k in "${!what[@]}"; do fight "$k.now" ${what[$k]} $now & done; wait
for k in "${!what[@]}"; do fight "$k.before" ${what[$k]} "old=$was" & done; wait

parts() {   # parts <a> <b>: the tick from which the two differ, and who (nothing: they're the same)
	if [ ! -s "$1" ] || [ ! -s "$2" ]; then echo "tick 0, one of the runs stopped before its end"; return; fi
	awk -F' ; ' 'NR == FNR { a[FNR] = $0; n = FNR; next } a[FNR] != $0 { done = 1; split(a[FNR], was, " ; "); for (i = 2; i <= NF; i++) if (was[i] != $i) { split($i, who, "|"); print "tick " $1 ", " who[1]; exit } print "tick " $1; exit } END { if (!done && (n == 0 || FNR != n || NR == FNR)) print "tick 0, one of the runs stopped before its end" }' "$1" "$2" 2>/dev/null
}
tick_of() { echo "$1" | sed "s/^tick \([0-9]*\).*/\1/"; }
fail=0
for k in "${!what[@]}"; do
	if [ ! -s "$tmp/$k.now.txt" ] || [ ! -s "$tmp/$k.before.txt" ] || [ "$(wc -l < "$tmp/$k.now.txt")" != "$(wc -l < "$tmp/$k.before.txt")" ]; then echo "$k: IT DIDN'T RUN TO THE END"; tail -n 5 "$tmp/$k.now.log"; tail -n 5 "$tmp/$k.before.log"; fail=1; continue; fi
	at=$(parts "$tmp/$k.before.txt" "$tmp/$k.now.txt")
	if [ -z "$at" ]; then echo "$k: SAME, $(wc -l < "$tmp/$k.now.txt") ticks${now:+,$(grep -aoE " [0-9]+ shots flew together" "$tmp/$k.now.log")}"; continue; fi
	# (Twice more each way, and the longest that any two went along with each other.)
	for i in 1 2; do fight "$k.now$i" ${what[$k]} $now & fight "$k.before$i" ${what[$k]} "old=$was" & done; wait
	for x in "" 1 2; do for y in "" 1 2; do
		more=$(parts "$tmp/$k.before$x.txt" "$tmp/$k.now$y.txt")
		if [ -z "$more" ]; then at=""; break 2; fi
		[ "$(tick_of "$more")" -gt "$(tick_of "$at")" ] && at=$more
	done; done
	if [ -z "$at" ]; then echo "$k: SAME, in one of three runs each (they part by themselves)"
	else
		own=$(parts "$tmp/$k.before1.txt" "$tmp/$k.before2.txt")
		echo "$k: THE SAME ONLY UP TO $at (the best of three runs each; as it was, two runs of it $([ -n "$own" ] && echo "part from $own" || echo "are the same"))"
		fail=1
	fi
done
end_logs "$tmp" $fail
exit $fail
