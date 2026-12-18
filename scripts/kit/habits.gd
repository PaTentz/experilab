class_name Habits
extends RefCounted
## How you fight a fighter, as it sees it (docs/boss_kit.md, 4): close or far, melee or
## ranged, always moving or standing still, parrying or dodging what it does - never which weapon. A phase that answers habits
## (PhaseDef.answers_habits) makes the moves made for your habit (MoveDef.habit) come more.
## Counted over the last `memory` seconds or so (old play fades out).

const NAMES := ["close", "far", "melee", "ranged", "mobile", "still", "parries", "dodges"]
const SURE := 2.5   ## it has seen you parry or dodge at least this often (faded) before it counts on it

var def: FighterDef      ## its fighter's data: the numbers below come from there when set (the Lab changes them live)
var memory := 20.0      ## seconds it remembers (older play fades)
var close_within := 4.0 ## metres: nearer than this counts as fighting close
var moving_over := 3.0  ## metres per second: faster than this counts as moving
var share := 0.6        ## the stronger side of a pair counts as the habit at this share or more

var _t := {}            ## habit -> faded seconds / hits


## A tick of the fight: where you are and how fast you go.
func watch(dist: float, speed: float, delta: float) -> void:
	_fade(delta)
	_add("close" if dist <= (def.close_within if def != null else close_within) else "far", delta)
	_add("mobile" if speed > (def.moving_over if def != null else moving_over) else "still", delta)


## One of your hits landed on it (its tags say what it was).
func hit_by(tags: PackedStringArray) -> void:
	_add("melee" if tags.has("melee") else "ranged", 1.0)


## You got out of one of its blows: "parries" or "dodges".
func answered(how: String) -> void:
	_add(how, 1.0)


## Your habits right now: the stronger side of each pair, if it's clearly stronger (its share or more).
func current() -> Dictionary:
	var out := {}
	var need := def.habit_share if def != null else share
	for pair: Array in [["close", "far"], ["melee", "ranged"], ["mobile", "still"], ["parries", "dodges"]]:
		var a := float(_t.get(pair[0], 0.0))
		var b := float(_t.get(pair[1], 0.0))
		if a + b <= 0.0 or (pair[0] == "parries" and a + b < SURE):
			continue
		if a / (a + b) >= need:
			out[pair[0]] = true
		elif b / (a + b) >= need:
			out[pair[1]] = true
	return out


func _add(h: String, amount: float) -> void:
	_t[h] = float(_t.get(h, 0.0)) + amount


func _fade(delta: float) -> void:
	var keep := exp(-delta / maxf(def.habit_memory if def != null else memory, 0.1))
	for h: String in _t:
		_t[h] = float(_t[h]) * keep
