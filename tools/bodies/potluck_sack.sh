#!/usr/bin/env bash
# Makes Potluck's sack again (potluck_sack.js): its mesh with its three shapes, its drawing and what presses out from inside. Its colours stay as they are in assets/materials/comic/potluck_sack.tres.
#   bash tools/bodies/potluck_sack.sh
cd "$(dirname "$0")/../.." || exit 1
. tools/godot_path.sh
T=$(mktemp -d); T=$(cygpath -m "$T" 2>/dev/null || echo "$T")
noise() { grep -vE "^\s*$|Godot Engine|leaked|_free_rids|still in use|at: |RID alloc|WARNING: [0-9]+ (RID|ObjectDB)|^ERROR: [0-9]+ (RID|resources)"; }
node tools/bodies/potluck_sack.js "$T" || exit 1
"$GODOT" --headless --audio-driver Dummy --path . --import 2>&1 | grep -E "SHADER ERROR|Parse Error|comic/potluck"
"$GODOT" --headless --audio-driver Dummy --path . -s res://tools/bodies/potluck_sack.gd -- --lab-defaults "dir=$T" 2>&1 | noise
rm -r "$T"
