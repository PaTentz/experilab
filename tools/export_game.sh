#!/usr/bin/env bash
# Makes the game friends get: an .exe with its files beside it, and all of it in one zip.
#   bash tools/export_game.sh "/f/GODOT/FULL GAMES"
#   bash tools/export_game.sh <a folder> --check             (quicker: no .exe, only EXPERILAB.pck, to look at what would be in it)
# You see no window. The real one needs one, or the shaders aren't made ready and the game stutters the first time each effect shows:
# tools/quiet_run.ps1 gives it a desktop of its own.
# It works on a copy, because an open Godot editor holds on to the add-ons' files. In the copy is what git knows about, as it is on
# the disk now, your MAIN preset too. The build says which commit it is ("+" at the end: there were changes nobody committed).
set -o pipefail
cd "$(dirname "$0")/.." || exit 1
. tools/godot_path.sh; export GODOT   # (quiet_run.ps1 asks for it too)
TO=${1:-}; CHECK=${2:-}
[ -n "$TO" ] && [ -d "$TO" ] || { echo "Say which folder it goes to:  bash tools/export_game.sh <folder that is there>"; exit 1; }
TO=$(cd "$TO" && pwd)
NEW=$(git ls-files -o --exclude-standard -- scripts scenes resources assets dialogue prototypes addons ':(exclude)addons/godot_ai')
[ -z "$NEW" ] || { echo "Not in this build, git doesn't know them yet:"; sed 's/^/  /' <<< "$NEW"; }

export BUILD_COMMIT; BUILD_COMMIT=$(git rev-parse --short=7 HEAD) || exit 1
export BUILD_DIRTY=0; [ -z "$(git status --porcelain --untracked-files=no -- . ':(exclude)addons/godot_ai' ':(exclude,glob)**/~*')" ] || BUILD_DIRTY=1

WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
COPY=$WORK/project; NEW_GAME=$WORK/game; mkdir "$COPY" "$NEW_GAME"
git ls-files -z | while IFS= read -r -d '' f; do [ ! -f "$f" ] || printf '%s\0' "$f"; done | tar c --null -T - | tar x -C "$COPY" || exit 1
# Godot makes a shader ready only if some saved material wears it. The comic's are put on while you play, and a friend's PC then made them
# itself, at the first start of every place. So in the copy each shader gets a material of its own.
mkdir -p "$COPY/resources/made_ready"; n=0
while IFS= read -r f; do
	n=$((n+1)); printf '[gd_resource type="ShaderMaterial" format=3]\n\n[ext_resource type="Shader" path="res://%s" id="1"]\n\n[resource]\nshader = ExtResource("1")\n' "$f" > "$COPY/resources/made_ready/$n.tres"
done < <(cd "$COPY" && grep -rlE '^[[:space:]]*shader_type[[:space:]]+[a-z_]+' --include='*.gdshader' assets scripts scenes resources prototypes)
[ $n -gt 0 ] || { echo "No shaders found to make ready?"; exit 1; }
echo "Reading the project in (a new copy: a minute or two)..."
"$GODOT" --headless --path "$COPY" --import > "$WORK/import.log" 2>&1

echo "Exporting..."
if [ "$CHECK" = "--check" ]; then
	"$GODOT" --headless --path "$COPY" --export-pack EXPERILAB "$(cygpath -m "$NEW_GAME/EXPERILAB.pck")" > "$WORK/export.log" 2>&1
else
	powershell -NoProfile -ExecutionPolicy Bypass -File tools/quiet_run.ps1 "$(cygpath -m "$WORK/export.log")" 1800 \
		--path "$(cygpath -m "$COPY")" --export-release EXPERILAB "$(cygpath -m "$NEW_GAME/EXPERILAB.exe")"
fi
CODE=$?
# (Left out: what Godot says each time while it makes the shaders ready, looking at scenes that aren't in a game, and as it closes.)
grep "ERROR" "$WORK/export.log" | grep -vE '"!is_inside_tree\(\)" is true. Returning: Transform3D|Index p_pass = [0-9] is out of bounds|leaked at exit|still in use at exit' | sort | uniq -c | head -20
[ $CODE = 0 ] && [ -f "$NEW_GAME/EXPERILAB.pck" ] || { tail -20 "$WORK/export.log"; echo "It didn't work (Godot said $CODE). What was in $TO is still there."; exit 1; }

if [ "$CHECK" != "--check" ]; then
	# What works in the project may not work in an exe (Big Mouth and Potluck, 2026-12-25): the new one reads all its scripts, before the last one goes.
	echo "The new game reads all its scripts..."
	timeout 120 "$NEW_GAME/EXPERILAB.exe" --headless --audio-driver Dummy -- --lab-defaults --read-scripts > "$WORK/scripts.log" 2>&1
	if ! grep -qE "^SCRIPTS READ [0-9]{3,}, BROKEN 0 " "$WORK/scripts.log"; then
		grep -A1 "SCRIPT ERROR\|^SCRIPTS READ" "$WORK/scripts.log" | head -20
		echo "Some scripts don't work in the exe. What was in $TO is still there."; exit 1
	fi
	(cd "$NEW_GAME" && powershell -NoProfile -Command "Compress-Archive -Path EXPERILAB.exe, EXPERILAB.pck, *.dll -DestinationPath EXPERILAB.zip") || exit 1
fi
mv -f "$NEW_GAME"/* "$TO"/ || { echo "Couldn't put it in $TO: is the game open?"; exit 1; }
echo "Build $BUILD_COMMIT$([ $BUILD_DIRTY = 1 ] && echo +) is in $TO: $(ls "$TO" | grep '^EXPERILAB\.' | tr '\n' ' ')"
