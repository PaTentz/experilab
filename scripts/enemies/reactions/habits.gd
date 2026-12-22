class_name Habits
extends RefCounted
## How you fight a fighter, as it sees it (docs/boss_kit.md, "Answering you"): close or far, melee or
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

const DASHES := 5          ## your last dashes to a side: this many count...
const SAME_SIDE := 0.7     ## ...and this share of them to one side is your side
const SIDEWAYS := 0.6      ## a dash counts as to a side when this much of it is (1 = all of it)
var _dashes: Array = []    # [metres to your right (below 0: your left), seconds it took, how long ago]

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


## You dashed: `right` metres to your right as you face it (below 0: your left) of `far` metres in all.
func dashed(right: float, far: float, took: float) -> void:
	if far < 1.0 or absf(right) < far * SIDEWAYS:   # (at it, or away from it: that's no side)
		return
	_dashes.append([right, took, 0.0])
	if _dashes.size() > DASHES:
		_dashes.pop_front()


## The side you always dash to, once it has seen you go there `after` times: how far that takes you (metres to your right, below 0 = your left)
## and how long. Empty = you have none, or it doesn't know.
func dash_side(after: int) -> Array:
	if after <= 0:
		return []
	for way: float in [-1.0, 1.0]:
		var same := _dashes.filter(func(d: Array) -> bool: return signf(d[0]) == way)
		if same.size() >= after and same.size() >= _dashes.size() * SAME_SIDE:
			var far := 0.0
			var time := 0.0
			for d: Array in same:
				far += d[0] / same.size()
				time += d[1] / same.size()
			return [far, time]
	return []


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
	for d: Array in _dashes:
		d[2] += delta
	while not _dashes.is_empty() and _dashes[0][2] > (def.habit_memory if def != null else memory):
		_dashes.pop_front()
