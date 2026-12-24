#!/usr/bin/env bash
# Makes Windbag's skin again (windbag_skin.js, windbag_taut.js): its mesh with its three shapes, and its two drawings. Its colours stay as they are in assets/materials/comic/windbag_skin.tres.
#   bash tools/bodies/windbag_skin.sh
cd "$(dirname "$0")/../.." || exit 1
. tools/godot_path.sh
T=$(mktemp -d); T=$(cygpath -m "$T" 2>/dev/null || echo "$T")
noise() { grep -vE "^\s*$|Godot Engine|leaked|_free_rids|still in use|at: |RID alloc|WARNING: [0-9]+ (RID|ObjectDB)|^ERROR: [0-9]+ (RID|resources)"; }
node tools/comic/make.js shape windbag_skin "$T" || exit 1
"$GODOT" --headless --audio-driver Dummy --path . -s res://tools/comic/flatten.gd -- --lab-defaults "dir=$T" 2>&1 | noise
node tools/comic/make.js ink windbag_skin "$T" || exit 1
node tools/comic/make.js ink windbag_taut "$T" || exit 1
rm -f assets/materials/comic/windbag_taut.tres   # (both drawings are in windbag_skin.tres)
node tools/bodies/windbag_skin.js "$T" || exit 1
"$GODOT" --headless --audio-driver Dummy --path . --import 2>&1 | grep -E "SHADER ERROR|Parse Error|comic/windbag"
"$GODOT" --headless --audio-driver Dummy --path . -s res://tools/bodies/windbag_skin.gd -- --lab-defaults "dir=$T" 2>&1 | noise
rm -r "$T"
