@icon("res://assets/editor_icons/enemy_part.svg")
class_name Posture
extends Node
## A fighter's posture (docs/boss_kit.md, "Hurting it"): a child named "Posture". Your good play fills
## it (every hit pushes it; parries, slams and weak spots push harder); when it's full the
## fighter breaks: it stops what it was doing and can't act for a moment, and takes extra
## damage - your big window. It drains back down when you leave it alone. No Posture node =
## it never breaks.
## Heavy fighters: a big bar that refills fast. Light ones: a small bar.

signal broke
signal recovered

## How much it takes to break it.
@export var max_posture := 100.0
## Seconds after the last push before it starts draining back down (less = you have to keep
## the pressure on).
@export var drain_delay := 1.5
## How fast it drains back down, per second.
@export var drain_rate := 20.0
## Per tag of your hit: how much harder that pushes posture ("parry": 3 = a parried shot
## pushes three times as hard; "slam": 2).
@export var tag_mults: Dictionary[String, float] = {"parry": 3.0, "slam": 2.0}
## How long it stays broken, seconds.
@export var break_time := 3.0
## Damage it takes while broken, times this.
@export var broken_damage_mult := 1.5
## While it's broken, a melee hit (a cut, a punch) is the finisher: damage times this (instead
## of broken_damage_mult), and it ends the break. 0 = no finisher.
@export var finisher_mult := 3.0
## Seconds the game freezes on the finisher.
@export var finisher_hitstop := 0.14

var value := 0.0
var is_broken := false
var _since := 0.0
var _broken_left := 0.0


## A hit pushes it by `amount` (already times the part's posture_mult). True if it broke now.
func push(amount: float, tags: PackedStringArray) -> bool:
	if is_broken or amount <= 0.0:
		return false
	for t: String in tags:
		if tag_mults.has(t):
			amount *= tag_mults[t]
	value = minf(value + amount, max_posture)
	_since = 0.0
	if value < max_posture:
		return false
	is_broken = true
	_broken_left = break_time
	broke.emit()
	return true


## The break ends now (the finisher landed).
func end_break() -> void:
	if is_broken:
		_broken_left = 0.0
		tick(0.0)


## 0..1 (for a bar).
func ratio() -> float:
	return value / maxf(max_posture, 0.001)


func tick(delta: float) -> void:
	if is_broken:
		_broken_left -= delta
		if _broken_left <= 0.0:
			is_broken = false
			value = 0.0
			recovered.emit()
		return
	_since += delta
	if _since >= drain_delay:
		value = maxf(value - drain_rate * delta, 0.0)
