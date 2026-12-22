#!/usr/bin/env bash
# Every warning Godot's compiler has about our scripts, one on a line. None is how it should be: then a new one means something.
#   bash tools/warnings.sh
# Which ones there are is in Project Settings > Debug > GDScript. Off on purpose: "signal never used" (ours are sent by their owner's
# parts) and "ternary not compatible" (a value or null is how we say "none"). addons/, prototypes/ and tests/ are left out.
cd "$(dirname "$0")/.." || exit 1
. tools/godot_path.sh
# (-d: only a game with a debugger says them. At a mistake it waits for a word, and "q" ends it; one a second, it reads all there is at once.)
SAID=$({ while echo q; do sleep 1; done; } 2>/dev/null | timeout 300 "$GODOT" -d --headless --path . -s res://tools/warnings.gd -- --lab-defaults 2>&1)
READ=$(grep -o "[0-9]* scripts read" <<< "$SAID")
[ -n "$READ" ] || { grep -A1 -m3 "SCRIPT ERROR" <<< "$SAID"; echo "It stopped before it had read them all. (A new copy of the project: open it in Godot once first.)"; exit 1; }
FOUND=$(awk '/WARNING:/ { said = $0; sub(/.*WARNING: /, "", said); next } /GDScript::reload/ && said { sub(/.*\(res:\/\//, ""); sub(/\).*/, ""); print $0 "  " said } { said = "" }' <<< "$SAID" | sort -u)
[ -z "$FOUND" ] && { echo "No warnings ($READ)."; exit 0; }
echo "$FOUND"; echo "$(wc -l <<< "$FOUND") warnings ($READ)"; exit 1
