class_name TtkTargets
extends Resource
## The weapon test's targets (docs/boss_kit.md, step 7): how long each weapon may take to kill
## a reference enemy, firing for real (fire rate, reloads, charge, the bolt; body hits, you
## standing still). The smoke test fires every weapon and fails when one falls outside its
## range, or when a weapon has no range yet: a new or changed weapon that would make bosses
## trivial (too fast) or a chore (too slow) shows up before you play it.

## The reference enemy's health (50 pistol shots: tough, so the weapons' times can be told apart).
@export var enemy_health := 500.0
## How far away the guns shoot it from, in metres.
@export var gun_distance := 10.0
## How far away the sword cuts it from, in metres.
@export var sword_distance := 1.6
## A gun tested from its own distance instead (the shotgun is a close-range gun).
@export var distances: Dictionary[StringName, float] = {}
## Weapon id -> (fastest, slowest) seconds it may take. Measured 2026-12-11, then widened;
## change them when you decide a weapon should kill faster or slower.
@export var ranges: Dictionary[StringName, Vector2] = {}
