#!/usr/bin/env bash
# Makes a new enemy that works out of scenes/enemies/_template: its scene, its files, two moves, its way to die. It never writes over a file.
#   bash tools/new_enemy.sh gravedigger "The Gravedigger"
# The first is what its files are called (small letters, _ for a space), the second its name in the game.
# What to do with it then: docs/boss_kit.md, "Make a new enemy".
cd "$(dirname "$0")/.." || exit 1
. tools/godot_path.sh
"$GODOT" --headless --path . -s res://scenes/enemies/_template/make_enemy.gd -- --lab-defaults "$@"
