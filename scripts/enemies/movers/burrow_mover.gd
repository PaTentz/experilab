class_name BurrowMover
extends WalkMover
## A fighter that goes under the floor (docs/boss_kit.md, 4) and only comes out to attack. Down there
## nothing hits it or stops at it, but something that shakes the floor (a slam, an explosion) pulls it
## out. On another floor than you, it comes up through yours after a while.

@export var dug_out := 3.0       ## a slam or an explosion on it pulls it out: it lies open this many seconds
@export var dug_sound: SoundDef  ## the sound of that
@export var changes_floor := 1.4 ## you stand on a floor it isn't on for this many seconds: it comes to it. Less = no floor is safe; more = a longer rest up there
@export var comes_up_at := 7.0   ## ...about this far from you, metres. More = more time to see it

const OTHER_FLOOR := 0.9         ## this much higher or lower than it stands is another floor (metres)
const WAYS := 12

signal came_up(from: Vector3)    ## it left one floor and is under another now

var _away := 0.0
var _out := true   ## (as built: the first tick puts it under)


func _physics_process(_delta: float) -> void:
	var f := get_parent() as Fighter
	if f == null or f.health == null or f.health.is_dead:
		return
	var now := is_out(f)
	if now == _out:
		return
	_out = now
	f.collision_layer = Layers.SOLID if now else 0
	for p in f.parts:
		p.set_shootable(now)


## Out of the floor: from when its attack hits until that's over, or pulled out.
func is_out(f: Fighter) -> bool:
	return f.is_down() or (f.move != null and f.move.is_attack() and f.stage >= Fighter.Stage.STRIKE)


func lets_hit(f: CharacterBody3D, hit: HitInfo) -> bool:
	var who := f as Fighter
	if is_out(who):
		return true
	if hit.soft or not (hit.has("slam") or hit.has("explosive")):
		return false
	Sfx.play_def(dug_sound, f.global_position + Vector3.UP)
	who.fall_open(dug_out)
	return true


func drive(f: CharacterBody3D, goal: Vector3, speed: float, delta: float) -> void:
	_watch_floor(f as Fighter, delta)
	super.drive(f, goal, speed, delta)


func keep_going(f: CharacterBody3D, delta: float) -> bool:
	if not super.keep_going(f, delta):
		return false
	_watch_floor(f as Fighter, delta)
	return true


func hold(f: CharacterBody3D, delta: float) -> void:
	if (f as Fighter).move == null:
		_watch_floor(f as Fighter, delta)
	super.hold(f, delta)


func walks() -> bool:   # (it comes up through your floor instead)
	return false


func airborne(_f: CharacterBody3D) -> bool:
	return false


func _watch_floor(f: Fighter, delta: float) -> void:
	var who := f.target as CharacterBody3D
	if who == null or not who.is_on_floor():
		return
	if absf(who.global_position.y - f.global_position.y) < OTHER_FLOOR:
		_away = 0.0
		return
	_away += delta
	if _away < changes_floor:
		return
	_away = changes_floor * 0.5   # (nowhere to come up: it looks again soon)
	var at := _spot_on_floor(f, who)
	if at != Vector3.INF:
		var from := f.global_position
		f.global_position = at
		f.velocity = Vector3.ZERO
		f.reset_physics_interpolation()
		_away = 0.0
		came_up.emit(from)


# The furthest place round you (up to comes_up_at) on the floor you stand on.
func _spot_on_floor(f: Fighter, who: Node3D) -> Vector3:
	var space := f.get_world_3d().direct_space_state
	var at := who.global_position
	for far: float in [comes_up_at, comes_up_at * 0.6, comes_up_at * 0.3]:
		var first := f.rng.randi() % WAYS
		for i in WAYS:
			var p := at + Vector3.FORWARD.rotated(Vector3.UP, TAU * (first + i) / WAYS) * far
			var hit := FighterLeaps.level_hit(f, space, p + Vector3.UP * 1.0, p + Vector3.DOWN * 0.6)
			if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7 or FighterLeaps.hits_level(f, space, at + Vector3.UP * 0.8, p + Vector3.UP * 0.8):
				continue
			return hit["position"] + Vector3.UP * 0.02
	return Vector3.INF
