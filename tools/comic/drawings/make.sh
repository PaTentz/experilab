#!/usr/bin/env bash
# Draws something of the comic again and puts it in the game (docs/comic_look.md). One of these; behind it the pieces, if not all:
#   bash tools/comic/drawings/make.sh blade [chest ...]                      the Blade
#   bash tools/comic/drawings/make.sh headsman|beast|reunion|undertaker|...  another enemy (raw flesh: raw.js; everything else: things.js, what is in things.json)
#   bash tools/comic/drawings/make.sh hands [guard ...]                      your arms, hands and sword, the pistol, the hook, the AR
#   bash tools/comic/drawings/make.sh you [body] [folds]                     all of you, as you are seen in third person
#   bash tools/comic/drawings/make.sh arena [wall] [floor] [brick]           the Blade's drawn hall          bare [floor] [wall]: his other one
#   bash tools/comic/drawings/make.sh place pit_wall|city_stone|...          a wall or a floor
# KEEP=<folder>: what was made stays there to look at, and nothing goes in the game.
cd "$(dirname "$0")/../../.." || exit 1
. tools/godot_path.sh
D=tools/comic/drawings; WHO=$1; shift
T=$(mktemp -d); T=$(cygpath -m "$T" 2>/dev/null || echo "$T")
export OUT="${KEEP:-$T/out}"; mkdir -p "$OUT/enemies" "$OUT/hands" "$OUT/you" "$OUT/places"
noise() { grep -vE "^\s*$|Godot Engine|leaked|_free_rids|still in use|at: |RID alloc|WARNING: [0-9]+ (RID|ObjectDB)|^ERROR: [0-9]+ (RID|resources)|game_helper"; }
flat() { "$GODOT" --headless --audio-driver Dummy --path . -s "res://$D/$1.gd" -- --lab-defaults "out=$T" "${@:2}" 2>&1 | noise; }
case "$WHO" in
	blade) flat unwrap; node $D/draw.js "$T" "$@" ;;
	hands) flat unwrap_hands; node $D/hands.js "$T" "$@" ;;
	you) flat unwrap_body; node $D/body.js "$T" "$@" ;;
	arena) node $D/arena.js "$@" ;;
	bare) node $D/hall.js "$@" ;;
	place) for one in "$@"; do node $D/places.js "$one"; done ;;
	headsman|beast|reunion) flat unwrap_enemy "who=$WHO"; node $D/raw.js "$T" "$WHO" "$@" ;;
	undertaker) flat unwrap_enemy "who=$WHO"; node $D/raw.js "$T" "$WHO" "$@"; flat unwrap_enemy "who=$WHO" things=1; node $D/things.js "$T" "$WHO" "$@" ;;
	*) flat unwrap_enemy "who=$WHO"; node $D/things.js "$T" "$WHO" "$@" ;;
esac
if [ -z "$KEEP" ]; then
	"$GODOT" --headless --audio-driver Dummy --path . -s "res://$D/into_game.gd" -- --lab-defaults "from=$OUT" 2>&1 | noise
	"$GODOT" --headless --audio-driver Dummy --path . --import 2>&1 | grep -E "SHADER ERROR|Parse Error"
fi
rm -r "$T"
