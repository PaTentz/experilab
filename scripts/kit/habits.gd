class_name Habits
extends RefCounted
## How you fight a fighter, as it sees it (docs/boss_kit.md, 4): close or far, melee or
## ranged, always moving or standing still - never which weapon. A phase that answers habits
## (PhaseDef.answers_habits) makes the moves made for your habit (MoveDef.habit) come more.
## Counted over the last `memory` seconds or so (old play fades out).

const NAMES := ["close", "far", "melee", "ranged", "mobile", "still"]

var memory := 20.0      ## seconds it remembers (older play fades)
var close_within := 4.0 ## metres: nearer than this counts as fighting close
var moving_over := 3.0  ## metres per second: faster than this counts as moving

var _t := {}            ## habit -> faded seconds / hits


## A tick of the fight: where you are and how fast you go.
func watch(dist: float, speed: float, delta: float) -> void:
	_fade(delta)
	_add("close" if dist <= close_within else "far", delta)
	_add("mobile" if speed > moving_over else "still", delta)


## One of your hits landed on it (its tags say what it was).
func hit_by(tags: PackedStringArray) -> void:
	_add("melee" if tags.has("melee") else "ranged", 1.0)


## Your habits right now: the stronger side of each pair, if it's clearly stronger (60%+).
func current() -> Dictionary:
	var out := {}
	for pair: Array in [["close", "far"], ["melee", "ranged"], ["mobile", "still"]]:
		var a := float(_t.get(pair[0], 0.0))
		var b := float(_t.get(pair[1], 0.0))
		if a + b <= 0.0:
			continue
		if a / (a + b) >= 0.6:
			out[pair[0]] = true
		elif b / (a + b) >= 0.6:
			out[pair[1]] = true
	return out


func _add(h: String, amount: float) -> void:
	_t[h] = float(_t.get(h, 0.0)) + amount


func _fade(delta: float) -> void:
	var keep := exp(-delta / memory)
	for h: String in _t:
		_t[h] = float(_t[h]) * keep
