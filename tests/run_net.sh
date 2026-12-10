#!/usr/bin/env bash
# Online check: two real games on this PC (headless, real time), one hosting, one joining
# over 127.0.0.1. ~4 minutes. Each game prints a "NET ..." line (Net.report()) and quits.
#   together   both walk: each sees the other's figure move
#   duel       both shoot each other: shots are seen, friendly fire lands, damage numbers come back; kills, deaths and the kill feed (with the weapon) reach both
#   enemies    the host's enemies show on the joiner's screen; the joiner's hits on them land; a stagger (hook punch) reels them on both
#   items      the joiner throws explosives, drinks heals, dashes and slams: the host sees it all
#   rope       the host's hook catches the joiner: pulls them in, a hook punch staggers them, they break free once, then get flung
#   npcs       the joiner talks to and hits the host's consultant, pops a leprechaun; it all lands on the host
#   party      the host invites the joiner, they say yes: partners shoot each other and nothing lands; the joiner leaves the party: now it does
#   boss       (the two party up first: only your party is asked) the host opens BONK's door, the joiner says yes and is pulled in: both fight the host's BONK and win
#   boss_friend_leads  the same with the joiner opening the door: the host is pulled into the joiner's fight
#   down       the joiner goes down in BONK, the host brings them back, both win
#   all_down   the host goes down (BONK runs on), then the joiner dies: lost for both
#   version    a joiner of another version is refused, with the reason, back on the menu
#   host_quit  the host closes its game: the joiner is back on the menu, told why
#   no_host    Join with nobody hosting gives up by itself and says so
#   bosses     (only: `bash tests/run_net.sh bosses [modes]`, ~8 min; T=90 for longer runs) every other boss fought together: pulled in, seen, hits land both ways
# Every game runs over a fake bad connection (BAD below): 150 ms each way (300 ms round trip,
# what SPLICE measured through free playit), +-30 ms jitter, 15% of position updates lost.
# Usage: bash tests/run_net.sh               (override Godot with GODOT=/path/to/godot)
# Runs with --lab-defaults: your saved Lab settings and run recordings are not touched.
# (No --fixed-fps: that runs game time faster than real time, and networking is real time.)
GODOT="${GODOT:-/f/GODOT/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1
tmp=$(mktemp -d)
fail=0
BAD="--net-lag=150 --net-jitter=30 --net-loss=0.15"

game() {   # game <name> <timeout s> <args...>: runs one game, its output in $tmp/<name>
	local name=$1 t=$2; shift 2
	timeout "$t" "$GODOT" --headless --path . -- --lab-defaults --net-port=24599 $BAD "$@" > "$tmp/$name" 2>&1
}
net() { grep -m1 "^NET " "$tmp/$1"; }
check() {   # check <label> <condition result 0/1> <details>
	if [ "$2" = "0" ]; then echo "PASS  net: $1"; else echo "FAIL  net: $1   $3"; fail=1; fi
	grep -hE "SCRIPT ERROR" -A2 "$tmp"/* 2>/dev/null | head -6
}

# bosses (only with `bash tests/run_net.sh bosses`, ~8 minutes): every boss but BONK, fought together
if [ "$1" = "bosses" ]; then
	T=${T:-50}   # (seconds each game runs; T=90 for a longer look)
	for m in ${2:-2 3 4 5 8 9 10 11}; do
		t=$T
		[ "$m" = 10 ] && t=$((T + 40))   # (ARGOSY flies a while before its first hit lands)
		game host $t --host --net-party-up --net-boss=$m --net-report=$((t - 8)) &
		sleep 4
		game joiner $t --join=127.0.0.1 --net-party-up --net-boss=$m --net-report=$((t - 12))
		wait
		h=$(net host); j=$(net joiner)
		echo "$j" | grep -q "invites=1 pulled=1" && echo "$j" | grep -qE "boss_seen=[1-9]" && echo "$h" | grep -qE "boss_hits=[1-9]" \
			&& echo "$j" | grep -qE "foe_taken=[1-9]"
		check "boss mode $m together: the joiner is pulled in, sees the host's boss, their hits land there, the boss hurts them" $? "host: $h | joiner: $j"
	done
	rm -rf "$tmp"
	[ $fail -eq 0 ] && echo "NET OK" || echo "NET FAILED"
	exit $fail
fi

# rope (`bash tests/run_net.sh rope` runs just it; the full run does it after items)
rope() {
	game host 45 --host --net-rope --net-report=32 &
	sleep 4
	game joiner 45 --join=127.0.0.1 --net-rope --net-report=28
	wait
	h=$(net host); j=$(net joiner)
	echo "$h" | grep -qE "rope_hauls=([3-9]|[1-9][0-9])" && echo "$h" | grep -qE "rope_cuts=[1-9]" \
		&& echo "$j" | grep -qE "rope_pulled=([3-9]|[1-9][0-9])" && echo "$j" | grep -qE "rope_free=[1-9]" && echo "$j" | grep -qE "rope_flung=[1-9]" && echo "$j" | grep -qE "reeled=[1-9]"
	check "the host's hook catches the joiner (over the bad connection): the joiner's game pulls them in, the host's hook punch staggers them, they break free once (the host's rope lets go), then the host's dash flings them" $? "host: $h | joiner: $j"
}
if [ "$1" = "rope" ]; then
	rope
	rm -rf "$tmp"
	[ $fail = 0 ] && echo "NET OK" || echo "NET FAILED"
	exit $fail
fi

# together
game host 40 --host --net-walk --net-report=17 &
sleep 4
game joiner 40 --join=127.0.0.1 --net-walk --net-report=13
wait
h=$(net host); j=$(net joiner)
echo "$h" | grep -q "state=HOSTING" && echo "$h" | grep -qE 'seen=\{ "[^"]+": ([4-9]|[1-9][0-9]+)' \
	&& echo "$j" | grep -q "state=JOINED" && echo "$j" | grep -qE 'seen=\{ "[^"]+": ([4-9]|[1-9][0-9]+)' && echo "$j" | grep -q "scene=Main" \
	&& echo "$h" | grep -q "lag=150 loss=0.15" && echo "$j" | grep -q "lag=150 loss=0.15" \
	&& hs=$(echo "$h" | grep -oE "sky=[0-9]+") && [ -n "$hs" ] && [ "$hs" = "$(echo "$j" | grep -oE "sky=[0-9]+")" ]
check "host and joiner each see the other walking (in VERTIGO), over the fake bad connection, under the same sky (the host's variation)" $? "host: $h | joiner: $j"

# duel
game host 40 --host --net-duel --net-report=22 &
sleep 4
game joiner 40 --join=127.0.0.1 --net-duel --net-report=18
wait
h=$(net host); j=$(net joiner)
echo "$h" | grep -qE "shown=[1-9]" && echo "$h" | grep -qE " taken=[1-9]" && echo "$h" | grep -qE "hit_numbers=[1-9]" \
	&& echo "$j" | grep -qE "shown=[1-9]" && echo "$j" | grep -qE " taken=[1-9]" && echo "$j" | grep -qE "hit_numbers=[1-9]"
check "both shoot each other: each sees the other's shots, takes their hits and sees damage numbers on the other (friendly fire on)" $? "host: $h | joiner: $j"
# (whoever went down: down a few seconds, looked at the killer, came back 30 m or more from them; the other: "You took out")
fell() { echo "$1" | grep -qE " deaths=[1-9][0-9]* .* respawns=[1-9][0-9]* looked=[1-9][0-9]* took_out=[0-9]+ spot_gap=([3-9][0-9]|[1-9][0-9][0-9]) " && echo "$2" | grep -qE " kills=[1-9][0-9]* .* took_out=[1-9]"; }
echo "$h" | grep -qE "feed=[1-9][0-9]* kill_weapon=assault_rifle " && echo "$j" | grep -qE "feed=[1-9][0-9]* kill_weapon=assault_rifle " && { fell "$h" "$j" || fell "$j" "$h"; }
check "the duel's kill: the host names the killer; both get the kill feed with the weapon (assault rifle); the one who went down looked at the killer and came back 30 m or more from them; the killer got \"You took out\"" $? "host: $h | joiner: $j"

# party (`bash tests/run_net.sh party` runs just it)
party() {
	game host 40 --host --net-party-up --net-duel --net-report=26 &
	sleep 4
	game joiner 40 --join=127.0.0.1 --net-party-up --net-party-leave=6 --net-duel --net-report=22
	wait
	h=$(net host); j=$(net joiner)
	echo "$j" | grep -q "party_invites=1 party_joins=1 party_taken=0 " && echo "$h" | grep -q "party_joins=1 party_taken=0 " \
		&& echo "$h" | grep -q "partners=0" && echo "$j" | grep -q "partners=0" \
		&& echo "$h" | grep -qE " taken=[1-9]" && echo "$j" | grep -qE " taken=[1-9]"
	check "the host invites the joiner, who says yes: as partners they shoot each other and nothing lands; the joiner leaves the party (6 s later): now the shots land, both ways" $? "host: $h | joiner: $j"
}
if [ "$1" = "party" ]; then
	party
	rm -rf "$tmp"
	[ $fail = 0 ] && echo "NET OK" || echo "NET FAILED"
	exit $fail
fi
party

# enemies
game host 45 --host --net-hunt --net-report=22 &
sleep 4
game joiner 45 --join=127.0.0.1 --net-hunt --net-report=18
wait
h=$(net host); j=$(net joiner)
echo "$j" | grep -qE "foes=[1-9]" && echo "$h" | grep -qE "applied=[1-9]" && echo "$j" | grep -qE "fx=[1-9]" && echo "$h" | grep -qE "staggered=[1-9]" && echo "$j" | grep -qE "stagger_seen=[1-9]"
check "the host's enemies show on the joiner's screen (with their effects), the joiner's hits on them land on the host, and a joiner's stagger reels the host's enemy (seen on both)" $? "host: $h | joiner: $j"

# items (`bash tests/run_net.sh items` stops right after it)
items() {
	game host 40 --host --net-report=26 &
	sleep 4
	game joiner 40 --join=127.0.0.1 --net-items --net-report=22
	wait
	h=$(net host); j=$(net joiner)
	echo "$h" | grep -qE "items_shown=([4-9]|[1-9][0-9])" && echo "$h" | grep -qE "drinks_seen=[2-9]" && echo "$h" | grep -qE "abilities_shown=([4-9]|[1-9][0-9])"
	check "the joiner throws explosives, drinks heals, dashes and slams: the host sees the throws and the blasts, sees them drinking, hears the dashes and sees the slams land (the item and ability systems' online paths)" $? "host: $h | joiner: $j"
}
if [ "$1" = "items" ]; then
	items
	rm -rf "$tmp"
	[ $fail = 0 ] && echo "NET OK" || echo "NET FAILED"
	exit $fail
fi
items

# rope
rope

# npcs
game host 45 --host --net-report=20 &
sleep 4
game joiner 45 --join=127.0.0.1 --net-npcs --net-report=16
wait
h=$(net host); j=$(net joiner)
echo "$h" | grep -qE "npc_talks=[1-9]" && echo "$h" | grep -qE "npc_hits=([7-9]|[1-9][0-9])" && echo "$j" | grep -qE "npc_said=[1-9]"
check "the joiner talks to the host's consultant (the talk goes back to the host), hits him and pops a leprechaun there, and sees his lines" $? "host: $h | joiner: $j"

# boss
game host 55 --host --net-party-up --net-boss --net-report=40 &
sleep 4
game joiner 55 --join=127.0.0.1 --net-party-up --net-boss --net-report=36
wait
h=$(net host); j=$(net joiner)
echo "$j" | grep -q "invites=1 pulled=1" && echo "$j" | grep -qE "boss_seen=[1-9]" && echo "$h" | grep -qE "boss_hits=[1-9]" \
	&& echo "$h" | grep -q "won=1" && echo "$j" | grep -q "won=1" && echo "$j" | grep -qE "foe_taken=[1-9]" \
	&& echo "$h" | grep -qE 'seen=\{ "[^"]+": [0-9]' && echo "$j" | grep -qE 'seen=\{ "[^"]+": [0-9]' \
	&& [ "$(echo "$h $j" | grep -oE "finished_by=you" | wc -l)" = 1 ] && [ "$(echo "$h $j" | grep -oE "finished_by=[^ ]+" | wc -l)" = 2 ]
check "the host opens BONK's door: the joiner is asked, says yes, is pulled in; both fight the host's BONK (the joiner's hits land there, BONK hits the joiner), both win; both are told who finished it (it's you on one screen, their name on the other)" $? "host: $h | joiner: $j"

# boss_friend_leads
game host 55 --host --net-party-up --net-boss --net-follow --net-report=40 &
sleep 4
game joiner 55 --join=127.0.0.1 --net-party-up --net-boss --net-lead --net-report=36
wait
h=$(net host); j=$(net joiner)
echo "$h" | grep -q "invites=1 pulled=1" && echo "$h" | grep -qE "boss_seen=[1-9]" && echo "$j" | grep -qE "boss_hits=[1-9]" \
	&& echo "$h" | grep -q "won=1" && echo "$j" | grep -q "won=1" && echo "$h" | grep -qE "foe_taken=[1-9]"
check "the joiner opens BONK's door: the host is asked and pulled in; the joiner's game runs BONK (the host's hits get there, BONK hits the host), both win" $? "host: $h | joiner: $j"

# down
game host 55 --host --net-party-up --net-boss --net-medic --net-report=42 &
sleep 4
game joiner 55 --join=127.0.0.1 --net-party-up --net-boss --net-die=3 --net-report=38
wait
h=$(net host); j=$(net joiner)
echo "$j" | grep -q "downs=1 revives=1" && echo "$h" | grep -q "lost=0" && echo "$j" | grep -q "lost=0" \
	&& echo "$h" | grep -q "won=1" && echo "$j" | grep -q "won=1"
check "in BONK together the joiner goes down (not out), the host stands by them and brings them back; the fight goes on and both win" $? "host: $h | joiner: $j"

# all_down
game host 45 --host --net-party-up --net-boss --net-die=3 --net-report=34 &
sleep 4
game joiner 45 --join=127.0.0.1 --net-party-up --net-boss --net-die=7 --net-report=30
wait
h=$(net host); j=$(net joiner)
echo "$h" | grep -q "downs=1" && echo "$h" | grep -q "lost=1" && echo "$h" | grep -q "lost_all=1" && echo "$j" | grep -q "lost=1" && echo "$h" | grep -q "won=0"
check "the host (who runs BONK) goes down and the fight goes on; then the joiner dies too: lost for both" $? "host: $h | joiner: $j"

# version
game host 30 --host --net-report=12 &
sleep 4
game joiner 30 --join=127.0.0.1 --net-version=old --net-report=6
wait
j=$(net joiner)
echo "$j" | grep -q "state=OFFLINE" && echo "$j" | grep -q "message=The host has version" && echo "$j" | grep -q "scene=MainMenu"
check "another version is refused, told why, stays on the menu" $? "joiner: $j"

# host_quit
game host 30 --host --net-report=6 &
sleep 4
game joiner 30 --join=127.0.0.1 --net-report=12
wait
j=$(net joiner)
echo "$j" | grep -q "state=OFFLINE" && echo "$j" | grep -q "message=The host closed the game." && echo "$j" | grep -q "scene=MainMenu"
check "the host closing (9 s in) sends the joiner back to the menu, told why" $? "joiner: $j"

# no_host
game joiner 30 --join=127.0.0.1 --net-report=11
j=$(net joiner)
echo "$j" | grep -q "state=OFFLINE" && echo "$j" | grep -q "isn't there right now"
check "Join with nobody hosting gives up and says so" $? "joiner: $j"

rm -rf "$tmp"
[ $fail -eq 0 ] && echo "NET OK" || echo "NET FAILED"
exit $fail
