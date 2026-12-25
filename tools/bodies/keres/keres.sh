#!/usr/bin/env bash
# Keres's body and hands, sculpted, drawn and saved.
#   bash tools/bodies/keres/keres.sh              into the game: assets/models/keres/ (keres_body.res, hand_*.res), assets/textures/keres/body.png. Her colours are yours to change in Godot: assets/materials/keres/body.tres
#   bash tools/bodies/keres/keres.sh <folder>     only into that folder, to look at with photo.gd (from=<folder>); the second time only what changed is made again
cd "$(dirname "$0")/../../.." || exit 1
. tools/godot_path.sh
T=${1:-$(mktemp -d)}; mkdir -p "$T"; T=$(cygpath -am "$T" 2>/dev/null || echo "$T"); rm -f "$T/flat.json"
noise() { grep -vE "^\s*$|Godot Engine|leaked|_free_rids|still in use|at: |RID alloc|WARNING: [0-9]+ (RID|ObjectDB)|^ERROR: [0-9]+ (RID|resources)"; }
node tools/bodies/keres/keres.js shape "$T" || exit 1
"$GODOT" --headless --audio-driver Dummy --path . -s res://tools/comic/flatten.gd -- --lab-defaults "dir=$T" 2>&1 | noise
node tools/bodies/keres/keres.js ink "$T" ${1:+try} || exit 1
[ -n "$1" ] || "$GODOT" --headless --audio-driver Dummy --path . --import 2>&1 | grep -E "SHADER ERROR|Parse Error|keres/body"
"$GODOT" --headless --audio-driver Dummy --path . -s res://tools/bodies/keres/save_keres.gd -- --lab-defaults "dir=$T" ${1:+try} 2>&1 | noise
[ -n "$1" ] || rm -r "$T"
