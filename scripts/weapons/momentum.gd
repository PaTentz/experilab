class_name Momentum
extends PlayerPart
## Speed into damage: one rule for the sword and every gun (yours: player.momentum; in the Lab, one
## place: Weapons > All weapons: more damage when you move fast). Running or slower is normal damage
## (x1; the sword has its own Standing Still Damage); each step up (x2, x3, x4) has the speed that gives
## it, and between two the damage climbs evenly. The Gun and the Sword ask it as they hit.

const GOLD := Color(1.0, 0.8, 0.18)   ## a gun's colour at the most damage speed gives, like the sword's gold (on the speed lines, its number)

## The faster you move, the harder every weapon hits. Off: always normal damage, and the sword glows, burns and swings as if you were slow: how it looks and how fast it swings go by this damage, not by your speed.
@export var speed_damage := true
## Go this fast (m/s) and you do double damage. Between running and this it climbs evenly. Less = you get it sooner, 0 = no x2 step. It's also where the sword's fire, longer trail and faster swings are at their full and its edge has its x2 Damage Edge Color.
@export_range(0.0, 100.0, 0.5, "or_greater") var x2_speed := 25.0
## Go this fast (m/s) and you do three times the damage. Less = you get it sooner, 0 = no x3 step.
@export_range(0.0, 100.0, 0.5, "or_greater") var x3_speed := 60.0
## Go this fast (m/s) and you do four times the damage. 0 = off: x3 is the most.
@export_range(0.0, 100.0, 0.5, "or_greater") var x4_speed := 0.0
## Seconds your fastest recent speed still counts after you slow down, so you can dash and then hit. 0 = only the speed you have right now.
@export_range(0.0, 2.0, 0.05, "or_greater") var speed_memory := 0.35


## Damage multiplier at `speed` m/s; `still`: standing still, climbing to 1 at running speed.
func mult(speed: float, still := 1.0) -> float:
	if not speed_damage:
		return 1.0
	var run := maxf(player.run_speed, 0.1)
	if speed <= run:
		return lerpf(still, 1.0, speed / run)
	var have := 1.0    # the highest step you've reached, and its speed
	var from := run
	var steps: Array[float] = [x2_speed, x3_speed, x4_speed]
	for i in steps.size():
		if steps[i] > 0.0 and speed >= steps[i]:
			have = i + 2.0
			from = steps[i]
	for i in steps.size():
		if steps[i] > speed and i + 2.0 > have:   # (the next one up: part of the way there)
			return lerpf(have, i + 2.0, clampf((speed - from) / maxf(steps[i] - from, 0.1), 0.0, 1.0))
	return have


## The most damage speed can give: the highest step that's on.
func top() -> float:
	if speed_damage:
		return 4.0 if x4_speed > 0.0 else (3.0 if x3_speed > 0.0 else (2.0 if x2_speed > 0.0 else 1.0))
	return 1.0


## 0..1 of the way from running damage to the most speed can give, for multiplier `m`.
func share(m: float) -> float:
	return clampf((m - 1.0) / maxf(top() - 1.0, 0.01), 0.0, 1.0)


## 0..1 of the way from x1 to x2, and from x2 to the most: the two parts the sword's glow and the curves show.
func heat(m: float) -> float:
	return clampf(m - 1.0, 0.0, 1.0)


func top_heat(m: float) -> float:
	return clampf((m - 2.0) / (top() - 2.0), 0.0, 1.0) if top() > 2.0 else 0.0


## Your fastest recent speed, one frame on: Vector2(peak, seconds since it was set). It holds for `keep` seconds
## after you slow down (dash, then hit), then it's your speed now; `sink` > 0: it sinks to it by that many m/s a second.
static func remember(peak: Vector2, speed: float, delta: float, keep: float, sink := 0.0) -> Vector2:
	if speed >= peak.x:
		return Vector2(speed, 0.0)
	peak.y += delta
	if peak.y > keep:
		if sink <= 0.0:
			return Vector2(speed, 0.0)
		peak.x = move_toward(peak.x, speed, sink * delta)
	return peak


# ---------------------------------------------------------------- in the Lab (LabKnobs)

func _init() -> void:
	lab_section = "Speed damage"
	lab_tab = "Weapons"


## A setting that only works with a switch on shows only then.
func lab_needs() -> Dictionary:
	var out := {}
	for p: String in ["x2_speed", "x3_speed", "x4_speed", "speed_memory"]:
		out[p] = {speed_damage = [true]}
	return out
