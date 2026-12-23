class_name KillMoment
extends Node
## The moment a big enemy dies (Fx.kill_moment; every boss uses it, anything big can):
## your view turns to it through the slow motion, the HUD fades away, and the end screen
## waits until the moment is over.
## Runs on real time: the slow motion doesn't stretch it.

@export var enabled := true          ## a boss kill plays its moment: your view turns to it, the HUD fades away, the end screen waits
@export var turn_view := true        ## your view turns to the boss as it dies (off: you keep looking where you were)
@export var turn_speed := 6.0        ## how quickly your view swings to it. More = a snap, less = a slow pan
@export var hold_time := 1.4         ## seconds the moment lasts (real time) before the HUD and the end screen come back
@export var hud_fade := 0.25         ## seconds the HUD takes to fade out, and back in

var played := 0                      ## (tests) moments played

var _at := Vector3.ZERO              ## where it was (it shrinks away, the view keeps looking there)
var _start := -100.0                 ## real time it started (seconds)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## `target` just died: play the moment (looking at `at`, else its middle).
func play(target: Node3D, at: Variant = null) -> void:
	if not enabled:
		return
	_at = at if at is Vector3 else (target.global_position + Vector3.UP * 2.0 if target != null else Vector3.ZERO)
	_start = _now()
	played += 1


## Over now, whatever was left of it: the HUD is back, your view is yours (Fx.clear: a restart in the middle of it).
func stop() -> void:
	_start = -100.0


## The moment is on now.
func active() -> bool:
	return enabled and _now() - _start < hold_time


## 0..1: how much the HUD and the end screen show now; they ask it themselves (0 while the moment holds, fading back in after).
func shown() -> float:
	if not enabled:
		return 1.0
	var t := _now() - _start
	var out := clampf(t / maxf(hud_fade, 0.01), 0.0, 1.0)
	var back := clampf((t - hold_time) / maxf(hud_fade, 0.01), 0.0, 1.0)
	return 1.0 - out + back if t < hold_time else back


func _process(_delta: float) -> void:
	if not active() or not turn_view:
		return
	var p := Players.local()
	if p == null or not p.is_inside_tree() or p.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	var dt := minf(get_process_delta_time() / maxf(Engine.time_scale, 0.01), 0.1)   # (real time)
	var d := _at - p.head.global_position
	if d.length() < 1.0:
		return
	var k := 1.0 - exp(-turn_speed * dt)
	var yaw := wrapf(atan2(-d.x, -d.z) - p.rotation.y, -PI, PI)
	var pitch := atan2(d.y, Vector2(d.x, d.z).length()) - p.head.rotation.x
	p.turn(-yaw * k, -pitch * k, false)


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	var out := LabKnobs.all_behind(self, {enabled = [true]})
	out["turn_speed"] = {enabled = [true], turn_view = [true]}
	return out


func _now() -> float:
	return Fx.now()   # (real seconds in the game, frame time in tests)
