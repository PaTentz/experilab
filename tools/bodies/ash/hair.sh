#!/usr/bin/env bash
# Ash's hair and the cloth at her hips, made anew into assets/models/ash/ (hair.res, sash.res):  bash tools/bodies/ash/hair.sh <folder for the .json files> [hair|sash: only that one]
cd "$(dirname "$0")/../../.." || exit 1
. tools/godot_path.sh
made=()
for n in ${2:-hair sash}; do node "tools/bodies/ash/$n.js" "$1" || exit 1; made+=("$1/$n.json"); done
"$GODOT" --headless --path . -s res://tools/bodies/ash/save_hair.gd -- --lab-defaults "${made[@]}" | grep -E "res://|ERROR"
