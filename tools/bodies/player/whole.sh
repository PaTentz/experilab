#!/usr/bin/env bash
# All of him as others see him, made anew into assets/models/player/ (whole_body, coat_strips):  bash tools/bodies/player/whole.sh <folder for whole.json>
cd "$(dirname "$0")/../../.." || exit 1
. tools/godot_path.sh
node tools/bodies/player/whole.js "$1" && "$GODOT" --headless --path . -s res://tools/bodies/player/save_whole.gd -- --lab-defaults "$1/whole.json"
