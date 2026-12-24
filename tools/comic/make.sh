#!/usr/bin/env bash
# Makes the meshes, the drawing and the colours of an enemy drawn as a comic, from tools/bodies/<enemy>.js (docs/comic_enemies.md).
#   bash tools/comic/make.sh sidekick            its colours stay as they are in assets/materials/comic/sidekick.tres, if that file is there
#   bash tools/comic/make.sh sidekick paints     its colours are written again too, from the .js
cd "$(dirname "$0")/../.." || exit 1
. tools/godot_path.sh
T=$(mktemp -d); T=$(cygpath -m "$T" 2>/dev/null || echo "$T")
noise() { grep -vE "^\s*$|Godot Engine|leaked|_free_rids|still in use|at: |RID alloc|WARNING: [0-9]+ (RID|ObjectDB)|^ERROR: [0-9]+ (RID|resources)"; }
node tools/comic/make.js shape "$1" "$T" || exit 1
"$GODOT" --headless --audio-driver Dummy --path . -s res://tools/comic/flatten.gd -- --lab-defaults "dir=$T" 2>&1 | noise
node tools/comic/make.js ink "$1" "$T" $2 || exit 1
"$GODOT" --headless --audio-driver Dummy --path . --import 2>&1 | grep -E "SHADER ERROR|Parse Error|comic/$1" 
"$GODOT" --headless --audio-driver Dummy --path . -s res://tools/comic/save.gd -- --lab-defaults "dir=$T" "who=$1" 2>&1 | noise
rm -r "$T"
