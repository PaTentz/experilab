#!/usr/bin/env bash
# The parts of him you see yourself, made anew into assets/models/player/:  bash tools/bodies/player/view.sh <folder for view.json>
cd "$(dirname "$0")/../../.." || exit 1
. tools/godot_path.sh
node tools/bodies/player/view.js "$1" && "$GODOT" --headless --path . -s res://tools/bodies/player/save_view.gd -- --lab-defaults "$1/view.json"
