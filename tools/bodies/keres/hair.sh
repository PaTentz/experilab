#!/usr/bin/env bash
# Keres's hair and the cloth at her hips, made anew into assets/models/keres/ (hair.res, sash.res):  bash tools/bodies/keres/hair.sh <folder for the .json files> [hair|sash: only that one]
cd "$(dirname "$0")/../../.." || exit 1
. tools/godot_path.sh
made=()
for n in ${2:-hair sash}; do node "tools/bodies/keres/$n.js" "$1" || exit 1; made+=("$1/$n.json"); done
"$GODOT" --headless --path . -s res://tools/bodies/keres/save_hair.gd -- --lab-defaults "${made[@]}" | grep -E "res://|ERROR"
