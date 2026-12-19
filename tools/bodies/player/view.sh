#!/usr/bin/env bash
# The parts of him you see yourself, made anew into assets/models/player/:  bash tools/bodies/player/view.sh <folder for view.json>
GODOT="${GODOT:-/c/Users/Razonard/Downloads/Godot_v4.8-stable_win64_console.exe}"
cd "$(dirname "$0")/../../.." || exit 1
node tools/bodies/player/view.js "$1" && "$GODOT" --headless --path . -s res://tools/bodies/player/save_view.gd -- --lab-defaults "$1/view.json"
