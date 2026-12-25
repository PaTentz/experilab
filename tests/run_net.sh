#!/usr/bin/env bash
# Online check: real games on this PC (headless, real time), hosts and joiners over 127.0.0.1.
# Every scenario has its own port; three run at once (~1.5 minutes in all; one after another it
# was ~3.5). Each game prints a "NET ..." line (report() in tests/net/net_bots.gd) and quits.
#   together   both walk: each sees the other's figure move
#   duel       both shoot each other: shots are seen, friendly fire lands, damage numbers come back; kills, deaths and the kill feed (with the weapon) reach both
#   items      the joiner throws explosives, drinks heals, dashes and slams: the host sees it all
#   rope       the host's hook catches the joiner: pulls them in, a hook punch staggers them, they break free once, then get flung
#   npcs       the joiner talks to and hits the host's consultant, pops a leprechaun; it all lands on the host
#   party      the host invites the joiner, they say yes: partners shoot each other and nothing lands; the joiner leaves the party: now it does
#   boss       the host goes in to the Blade with its party, dies once, tries again, beats him; the joiner watches that same fight
#   waves      the endless mode with a friend: they go down and get up at the next wave, both go down, the friend asks for another try, then leaves
#   waves_late a late wave with three games, and enemies that keep turning to somebody else: the same ones come and die in all three
#   waves_back the joiner opens the door; the host starts the mode again by itself in the middle of it and is back in the same fight
#   version    a joiner of another version is refused, with the reason, back on the menu
#   host_quit  the host closes its game: the joiner is back on the menu, told why
#   no_host    Join with nobody hosting gives up by itself and says so
# Every game runs over a fake bad connection (BAD below): 150 ms each way (300 ms round trip,
# what SPLICE measured through free playit), +-30 ms jitter, 15% of position updates lost (the same
# ones every run: --net-seed).
# Usage: bash tests/run_net.sh               (override Godot with GODOT=/path/to/godot)
#        bash tests/run_net.sh rope          just one scenario (any name above)
# Runs with --lab-defaults: your saved Lab settings and run recordings are not touched.
# (No --fixed-fps: that runs game time faster than real time, and networking is real time.)
cd "$(dirname "$0")/.." || exit 1
. tests/helpers/common.sh
tmp=$(mktemp -d)
fail=0
BAD="--net-lag=150 --net-jitter=30 --net-loss=0.15 --net-seed=7"   # (seeded: the same luck every run)

game() {   # game <out name> <port> <timeout s> <args...>: runs one game, its output in $tmp/<out name>
	local name=$1 port=$2 t=$3; shift 3
	timeout "$t" "$GODOT" --headless --path . --max-fps 60 -- --lab-defaults --net-port=$port $BAD "$@" > "$tmp/$name" 2>&1
}
listening() {   # listening <out name>: wait (up to 20 s) until that host says it's hosting
	for i in $(seq 1 200); do
		grep -q "^NET LISTENING" "$tmp/$1" 2>/dev/null && return 0
		sleep 0.1
	done
	return 1
}
pair() {   # pair <scenario> <port> <timeout> "<host args>" "<joiner args>": a host, then its joiner once it listens
	local s=$1 port=$2 t=$3
	game "${s}_host" $port $t --host $4 &
	listening "${s}_host"
	game "${s}_joiner" $port $t --join=127.0.0.1 $5
	wait
}
net() { grep -m1 "^NET [^L]" "$tmp/$1"; }
check() {   # check <label> <condition result 0/1> <details>
	if [ "$2" = "0" ]; then echo "PASS  net: $1"; else echo "FAIL  net: $1   $3"; fail=1; fi
}

# ---------------------------------------------------------------- the scenarios (run)
# (-together: counted from when both are in, so a slow start can't have the host gone before the joiner reports)
run_together()  { pair together  24601 50 "--net-walk --net-report-together=13" "--net-walk --net-report-together=9"; }
run_duel()      { pair duel      24602 50 "--net-duel --net-report-together=24" "--net-duel --net-report-together=20"; }   # (rally heals since 2026-12-14: kills take longer, so report later)
run_party()     { pair party     24603 50 "--net-party-up --net-duel --net-report-together=21" "--net-party-up --net-party-leave=6 --net-duel --net-report-together=17"; }
run_items()     { pair items     24604 50 "--net-report-together=20" "--net-items --net-report-together=16"; }
run_rope()      { pair rope      24605 45 "--net-rope --net-report=32" "--net-rope --net-report=28"; }
run_npcs()      { pair npcs      24606 50 "--net-report-together=16" "--net-npcs --net-report-together=12"; }
run_boss()      { pair boss      24610 100 "--net-party-up --net-boss=29 --net-report=90" "--net-party-up --net-boss=29 --net-report=80"; }   # (each is done after about 35 s)
run_waves()     { pair waves     24611 85 "--net-party-up --net-waves=1" "--net-party-up --net-waves=1"; }
run_waves_late() {
	local w="--net-party-up --net-waves=14 --net-waves-with=2 --net-waves-turns"
	game waves_late_host 24612 85 --host $w &
	listening waves_late_host
	game waves_late_joiner 24612 85 --join=127.0.0.1 $w &
	game waves_late_third 24612 85 --join=127.0.0.1 $w &
	wait
}
run_waves_back() { pair waves_back 24613 85 "--net-party-up --net-waves=10 --net-waves-back=9" "--net-party-up --net-waves=10 --net-waves-opens"; }
run_version()   { pair version   24607 30 "--net-report=12" "--net-version=old --net-report=6"; }
run_host_quit() { pair host_quit 24608 50 "--net-report-together=3" "--net-report-together=9"; }
run_no_host()   { game no_host_joiner 24609 30 --join=127.0.0.1 --net-report=11; }

# ---------------------------------------------------------------- what each must show (verdict)
is_together() {
	h=$(net together_host); j=$(net together_joiner)
	echo "$h" | grep -q "state=HOSTING" && echo "$h" | grep -qE 'seen=\{ "[^"]+": ([4-9]|[1-9][0-9]+)' \
		&& echo "$j" | grep -q "state=JOINED" && echo "$j" | grep -qE 'seen=\{ "[^"]+": ([4-9]|[1-9][0-9]+)' && echo "$j" | grep -q "scene=Main" \
		&& echo "$h" | grep -q "lag=150 loss=0.15" && echo "$j" | grep -q "lag=150 loss=0.15" \
		&& hs=$(echo "$h" | grep -oE "sky=[0-9]+") && [ -n "$hs" ] && [ "$hs" = "$(echo "$j" | grep -oE "sky=[0-9]+")" ]
	check "host and joiner each see the other walking (in VERTIGO), over the fake bad connection, under the same sky (the host's variation)" $? "host: $h | joiner: $j"
}
is_duel() {
	h=$(net duel_host); j=$(net duel_joiner)
	echo "$h" | grep -qE "shown=[1-9]" && echo "$h" | grep -qE " taken=[1-9]" && echo "$h" | grep -qE "hit_numbers=[1-9]" \
		&& echo "$j" | grep -qE "shown=[1-9]" && echo "$j" | grep -qE " taken=[1-9]" && echo "$j" | grep -qE "hit_numbers=[1-9]"
	check "both shoot each other: each sees the other's shots, takes their hits and sees damage numbers on the other (friendly fire on)" $? "host: $h | joiner: $j"
	# (whoever went down: down a few seconds, looked at the killer, came back 30 m or more from them; the other: "You took out")
	fell() { echo "$1" | grep -qE " deaths=[1-9][0-9]* .* respawns=[1-9][0-9]* looked=[1-9][0-9]* took_out=[0-9]+ spot_gap=([3-9][0-9]|[1-9][0-9][0-9]) " && echo "$2" | grep -qE " kills=[1-9][0-9]* .* took_out=[1-9]"; }
	echo "$h" | grep -qE "feed=[1-9][0-9]* kill_weapon=assault_rifle " && echo "$j" | grep -qE "feed=[1-9][0-9]* kill_weapon=assault_rifle " && { fell "$h" "$j" || fell "$j" "$h"; }
	check "the duel's kill: the host names the killer; both get the kill feed with the weapon (assault rifle); the one who went down looked at the killer and came back 30 m or more from them; the killer got \"You took out\"" $? "host: $h | joiner: $j"
}
is_party() {
	h=$(net party_host); j=$(net party_joiner)
	echo "$j" | grep -q "party_invites=1 party_joins=1 party_taken=0 " && echo "$h" | grep -q "party_joins=1 party_taken=0 " \
		&& echo "$h" | grep -q "partners=0" && echo "$j" | grep -q "partners=0" \
		&& echo "$h" | grep -qE " taken=[1-9]" && echo "$j" | grep -qE " taken=[1-9]"
	check "the host invites the joiner, who says yes: as partners they shoot each other and nothing lands; the joiner leaves the party (6 s later): now the shots land, both ways" $? "host: $h | joiner: $j"
}
is_items() {
	h=$(net items_host); j=$(net items_joiner)
	echo "$h" | grep -qE "items_shown=([4-9]|[1-9][0-9])" && echo "$h" | grep -qE "drinks_seen=([2-9]|[1-9][0-9])" && echo "$h" | grep -qE "abilities_shown=([4-9]|[1-9][0-9])"
	check "the joiner throws explosives, drinks heals, dashes and slams: the host sees the throws and the blasts, sees them drinking, hears the dashes and sees the slams land (the item and ability systems' online paths)" $? "host: $h | joiner: $j"
}
is_rope() {
	h=$(net rope_host); j=$(net rope_joiner)
	echo "$h" | grep -qE "rope_hauls=([3-9]|[1-9][0-9])" && echo "$h" | grep -qE "rope_cuts=[1-9]" \
		&& echo "$j" | grep -qE "rope_pulled=([3-9]|[1-9][0-9])" && echo "$j" | grep -qE "rope_free=[1-9]" && echo "$j" | grep -qE "rope_flung=[1-9]" && echo "$j" | grep -qE "reeled=[1-9]"
	check "the host's hook catches the joiner (over the bad connection): the joiner's game pulls them in, the host's hook punch staggers them, they break free once (the host's rope lets go), then the host's dash flings them" $? "host: $h | joiner: $j"
}
is_npcs() {
	h=$(net npcs_host); j=$(net npcs_joiner)
	echo "$h" | grep -qE "npc_talks=[1-9]" && echo "$h" | grep -qE "npc_hits=([7-9]|[1-9][0-9])" && echo "$j" | grep -qE "npc_said=[1-9]"
	check "the joiner talks to the host's consultant (the talk goes back to the host), hits him and pops a leprechaun there, and sees his lines" $? "host: $h | joiner: $j"
}
is_boss() {
	h=$(net boss_host); j=$(net boss_joiner)
	echo "$h" | grep -qE "boss_told=[1-9][0-9][0-9]" && echo "$h" | grep -qE " downs=0 " \
		&& echo "$j" | grep -qE "boss_tries=2 boss_copy=true boss_phase=[23] boss_cuts=([3-9]|[1-9][0-9]+) boss_deaths=1 boss_hits=0 boss_hurt=0.0 "
	check "the host goes in to the Blade and the joiner with them, only to watch: the joiner sees him, his cuts, his next phase, the second try and his death; its own shots do nothing to him, and he nothing to it" $? "host: $h | joiner: $j"
}
said() { echo "$1" | grep -oE " $2=[^ ]*" | cut -d= -f2; }   # said <line> <key>: what it says of it
sum() { local k=$1 t=0 n; shift; for x in "$@"; do n=$(said "$x" "$k"); t=$((t + ${n:-0})); done; echo $t; }   # sum <key> <line>...: of all of them
is_waves() {
	h=$(net waves_host); j=$(net waves_joiner)
	[ -n "$(said "$h" came)" ] && [ "$(said "$h" came)" = "$(said "$j" came)" ] \
		&& echo "$h" | grep -qE " hurt_by_theirs=0 .* taken=[1-9][0-9]* .* lost=1 tries=2 .* alone_waves=2 .* best=[^/]*/([3-9]|[1-9][0-9]+)" \
		&& echo "$j" | grep -qE " hurt_by_theirs=0 .* downs=2 up_again=true lost=1 tries=2 " \
		&& for_all "$h" 2 '1\.[5-9]|2\.[0-3]' && said "$h" share | grep -qE ",1:(0\.[7-9]|1\.[01])$"
	check "the endless mode with a friend: the same enemies for both; they go down and are up again at the next wave, their enemies turn to the host meanwhile; both down is lost for both; the friend asks for another try and it starts for both; they leave and the host goes on alone; twice as many enemies while there are two of you, as many as ever alone; the best wave together is kept" $? "host: $h | joiner: $j"
}
same_parts() {   # same_parts <line> <line>: what the parts of the enemies know is the same in both games (of those that both speak of), and there are some
	local n=0 p id; echo "$1" | grep -q " unknown=0 changed=0 " && echo "$2" | grep -q " unknown=0 changed=0 " || return 1
	for p in $(said "$1" parts | tr , ' '); do
		id=${p%%:*}; said "$2" parts | tr , '\n' | grep -q "^$id:" || continue
		said "$2" parts | tr , '\n' | grep -qx "$p" || return 1; n=$((n + 1)); done
	[ $n -gt 0 ]
}
for_all() {   # for_all <line> <how many of you> <what it costs, a pattern>: the first wave's enemies cost as much as that many waves for one
	said "$1" share | grep -qE "^$2:($3)(,|$)"
}
rides_right() {   # rides_right <line>...: friends on lifts were seen on them (and had to be put there: they're seen as they were a moment ago), the lifts where the leader's are
	local x; for x in "$@"; do echo "$x" | grep -qE " rides=[1-9][0-9]+ feet=0\.[0-2][0-9]* put=(0\.[2-9]|[1-9]\.)[0-9]* behind=0\.[01]" || return 1; done
}
is_waves_late() {
	h=$(net waves_late_host); j=$(net waves_late_joiner); t=$(net waves_late_third); WRONG=0
	for k in came died alive; do [ -n "$(said "$h" $k)" ] && [ "$(said "$h" $k)" = "$(said "$j" $k)" ] && [ "$(said "$h" $k)" = "$(said "$t" $k)" ] || WRONG=1; done
	for x in "$h" "$j" "$t"; do echo "$x" | grep -qE " hurt_by_theirs=0 .* hits_told=[1-9][0-9]* hits_taken=[1-9][0-9]* .* kinds=([89]|[12][0-9]) gap=[0-2]\." || WRONG=1; done
	[ $(sum hits_told "$h" "$j" "$t") -ge 30 ] && [ $(sum given "$h" "$j" "$t") -ge 15 ] || WRONG=1   # (who has how many is chance: all of them together)
	same_parts "$h" "$j" && same_parts "$h" "$t" || WRONG=1
	rides_right "$h" "$j" "$t" || WRONG=1
	for_all "$h" 3 '2\.[8-9]|3\.[0-1]' || WRONG=1
	check "a late wave with three of you: the same enemies come, die and are alive in all three games; everyone hits everyone's; they keep turning to somebody else; nobody is hurt by one that's after a friend; each stands where its own game has it, and its parts are as they are there; who rides a lift is seen on it; three times as many enemies as alone" $WRONG "host: $h | joiner: $j | third: $t"
}
is_waves_back() {
	h=$(net waves_back_host); j=$(net waves_back_joiner); WRONG=0
	[ -n "$(said "$h" came)" ] && [ "$(said "$h" alive)" = "$(said "$j" alive)" ] || WRONG=1   # (nobody alive is fine too)
	for id in $(said "$h" died | tr , ' '); do said "$j" died | tr , '\n' | grep -qx "$id" || WRONG=1; done   # (what died while they were away they never saw)
	echo "$h" | grep -qE " back=([1-9]|[1-4][0-9]) .* tries=2 " && echo "$j" | grep -q " tries=1 " || WRONG=1
	same_parts "$h" "$j" && [ "$(said "$h" kept)" -gt 0 ] || WRONG=1   # (said long before they came back)
	rides_right "$h" "$j" || WRONG=1
	for_all "$j" 2 '1\.[8-9]|2\.[0-1]' || WRONG=1   # (they opened it)
	check "the joiner opened the door, the host started the mode again by itself: they're back in the same fight, as hurt as they were, with the same enemies alive, their parts as they are, the lifts where they are for the joiner" $WRONG "host: $h | joiner: $j"
}
is_version() {
	j=$(net version_joiner)
	echo "$j" | grep -q "state=OFFLINE" && echo "$j" | grep -q "message=The host has version" && echo "$j" | grep -q "scene=MainMenu"
	check "another version is refused, told why, stays on the menu" $? "joiner: $j"
}
is_host_quit() {
	j=$(net host_quit_joiner)
	echo "$j" | grep -q "state=OFFLINE" && echo "$j" | grep -q "message=The host closed the game." && echo "$j" | grep -q "scene=MainMenu"
	check "the host closing sends the joiner back to the menu, told why" $? "joiner: $j"
}
is_no_host() {
	j=$(net no_host_joiner)
	echo "$j" | grep -q "state=OFFLINE" && echo "$j" | grep -q "isn't there right now"
	check "Join with nobody hosting gives up and says so" $? "joiner: $j"
}

# (Down + revive, all down: these ran on the old bosses, now in legacy/ (2026-12-13; see legacy/README.md). NetDown is still here, for the
# bosses each of you has for yourself; only tests/smoke/net.gd checks it now.)
ALL="together duel party items rope npcs boss waves waves_late waves_back version host_quit no_host"   # (in this order, three at a time:
BATCH=3                                                                  #  more at once slow each other into timeouts)
want="${1:-$ALL}"
n=0
for s in $want; do
	if ! declare -F "run_$s" > /dev/null; then echo "no such scenario: $s (one of: $ALL)"; exit 1; fi
	"run_$s" &
	n=$((n + 1))
	if [ $((n % BATCH)) -eq 0 ]; then wait; fi
done
wait
for s in $want; do
	"is_$s"
done
if grep -lE "SCRIPT ERROR" "$tmp"/* > /dev/null 2>&1; then
	echo "SCRIPT ERRORS:"; grep -hE "SCRIPT ERROR" -A2 "$tmp"/* | head -12; fail=1
fi
end_logs "$tmp" $fail
[ $fail -eq 0 ] && echo "NET OK" || echo "NET FAILED"
exit $fail
