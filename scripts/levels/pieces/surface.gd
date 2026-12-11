class_name Surface
extends Resource
## What a level piece is made of: one file per kind (res://resources/surfaces/). Every piece
## with this surface looks the same, so changing the file changes all of them at once.
## Only the look for now; what a surface allows (hook, wall-run...) can be added here later.

@export var material: Material   ## how it looks (the grid materials are world-aligned: pieces line up seamlessly)
