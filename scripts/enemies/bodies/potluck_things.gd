class_name PotluckThings
extends Node3D
## What fell out of the Potlucks: it flies, bounces, lies there and sinks away after a while. Run through it and you kick it about; your blade, your shots, your fist, a
## slam and an explosion send it flying again. Not bodies the physics moves: dozens of them cost next to nothing. There is one of these for all of them; it goes with
## the last thing, or when the dead bodies go (DeadBodies.LEFTOVERS).

enum { BOOT, HAND, FOOT, SKULL, RIBS, GUT, ARM, SCRAP }
const MESHES: Array[Mesh] = [preload("res://assets/models/potluck/boot.res"), preload("res://assets/models/potluck/hand.res"), preload("res://assets/models/potluck/foot.res"), preload("res://assets/models/potluck/skull.res"), preload("res://assets/models/potluck/ribs.res"), preload("res://assets/models/potluck/gut.res"), preload("res://assets/models/potluck/arm.res"), preload("res://assets/models/potluck/scrap.res")]
const LIES_AT: Array[float] = [0.11, 0.07, 0.12, 0.19, 0.16, 0.06, 0.10, 0.03]      # its middle is this high over the floor it lies on (metres)
const TURNED: Array[Vector3] = [Vector3(0, 0, 1.5), Vector3.ZERO, Vector3.ZERO, Vector3(0.25, 0, 0.35), Vector3(-1.45, 0, 0), Vector3.ZERO, Vector3(0, 0, 1.35), Vector3.ZERO]   # ...turned like that
const BOUNCES: Array[float] = [0.35, 0.22, 0.22, 0.45, 0.30, 0.08, 0.20, 0.02]
const SCRAPS_EACH := 3      # so many times more scraps of cloth may lie about than of anything else
const HARD: Array[int] = [BOOT, SKULL, RIBS, ARM]   # these clack where they hit, the others slap
const ROOM := 16            # places for each kind to begin with: more are made when they're needed
const CLEAR := 1.3          # what flies goes round your eyes, this far from them (metres)
const CLEAR_ARM := 2.2      # ...the arm: it's long
const FALLS := 24.0         # metres per second per second
const SINKS := 1.2          # seconds it takes one to sink away
const LOOKS_DOWN := 20      # every so many ticks one that lies looks whether its floor is still there
const FLOP_EVERY := 0.42    # the arm that goes on stabbing at the floor: seconds between two

static var _here: PotluckThings


## One thing.
class Thing:
	var kind := 0
	var place := 0               # where it is among its kind
	var at := Vector3.ZERO
	var goes := Vector3.ZERO
	var turn := Basis.IDENTITY
	var spin := Vector3.ZERO
	var from := Vector3.ZERO     # where it flew off
	var since := 0.0             # seconds it flies, lies or sinks
	var flies := true
	var sinks := false
	var rests := Basis.IDENTITY  # how it lies, when it does
	var flops := 0               # so often it still jerks up
	var rig: Dictionary          # what the Potluck it fell out of says about it (PotluckRig.thing_rules)


var _all: Array[Thing] = []      # the oldest first
var _of: Array[Array] = []       # each kind's own
var _many: Array[MultiMesh] = []
var _you: Player
var _cracks := 0.0               # (a heap of them doesn't clack all at once)


## One more, from there, that fast. `rules`: how long it lies, how far and how long it may fly, how many there may be, how hard you kick it... (PotluckRig.thing_rules).
static func throw(kind: int, from: Vector3, speed: Vector3, rules: Dictionary, flops := 0) -> void:
	if not is_instance_valid(_here) or _here.is_queued_for_deletion():
		_here = PotluckThings.new()
		_here.name = "PotluckThings"
		_here.process_mode = Node.PROCESS_MODE_PAUSABLE
		_here.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		Fx.world().add_child(_here)
	_here._throw(kind, from, speed, rules, flops)


## Everything that lies about or flies now (kinds).
static func lying() -> Array[int]:
	var out: Array[int] = []
	if is_instance_valid(_here):
		for t in _here._all:
			out.append(t.kind)
	return out


func _ready() -> void:
	add_to_group(DeadBodies.LEFTOVERS)
	for mesh in MESHES:
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = mesh
		m.instance_count = ROOM
		m.visible_instance_count = 0
		var n := MultiMeshInstance3D.new()
		n.multimesh = m
		n.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
		add_child(n)
		_many.append(m)
		_of.append([])
	_you = Players.local()
	if _you != null:
		_you.arsenal.used.connect(_used)
		_you.fist.punched.connect(func() -> void: _struck(3.2, 0.55, 15.0))
		_you.slammed.connect(func(_fall_speed: float) -> void: blown(_you.global_position, _you.slam.slam_radius))


func _throw(kind: int, from: Vector3, speed: Vector3, rules: Dictionary, flops: int) -> void:
	var t := Thing.new()
	t.kind = kind
	t.rig = rules
	t.turn = Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU)
	t.flops = flops
	var its := _of[kind]
	t.place = its.size()
	its.append(t)
	_all.append(t)
	var m := _many[kind]
	if its.size() > m.instance_count:   # (that empties it: all of them are put in again)
		m.instance_count *= 2
		for old: Thing in its:
			_show(old)
			m.reset_instance_physics_interpolation(old.place)
	m.visible_instance_count = its.size()
	_fly(t, from, speed)
	_show(t)
	m.reset_instance_physics_interpolation(t.place)
	var most: int = t.rig["most"] * (SCRAPS_EACH if kind == SCRAP else 1)
	var too_many: int = its.reduce(func(n: int, o: Thing) -> int: return n + int(not o.sinks), 0) - most
	for old: Thing in _all:
		if too_many <= 0:
			break
		if old.kind == kind and not old.sinks:
			_sink(old)
			too_many -= 1


func _fly(t: Thing, at: Vector3, speed: Vector3) -> void:
	t.at = at
	t.from = at
	t.goes = speed
	t.flies = true
	t.sinks = false
	t.since = 0.0
	t.spin = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * (3.0 + speed.length() * (0.55 if t.kind == ARM else 1.1))


func _show(t: Thing) -> void:
	var b := t.turn
	_many[t.kind].set_instance_transform(t.place, Transform3D(b, t.at - b * _middle(t.kind)))


# (the arm is made from its elbow on, everything else round its middle)
func _middle(kind: int) -> Vector3:
	return Vector3(0, 0, -1.25) if kind == ARM else Vector3.ZERO


func _physics_process(delta: float) -> void:
	if _all.is_empty():
		queue_free()
		return
	_cracks = maxf(_cracks - delta, 0.0)
	var space := get_world_3d().direct_space_state
	var fast := is_instance_valid(_you) and Vector2(_you.velocity.x, _you.velocity.z).length() > 3.0
	for t: Thing in _all.duplicate():
		t.since += delta
		if t.flies:
			_falls(t, delta, space)
		elif t.sinks:
			t.at.y -= delta * 0.35
			if t.since > SINKS:
				_out(t)
				continue
			_show(t)
		else:
			_lies(t, delta, space, fast)


func _falls(t: Thing, delta: float, space: PhysicsDirectSpaceState3D) -> void:
	t.goes.y -= FALLS * delta
	var go := t.goes * delta
	var low := LIES_AT[t.kind]
	var hit := Combat.level_hit(space, t.at, t.at + go + go.normalized() * low)
	t.turn = (Basis(t.spin.normalized(), t.spin.length() * delta) * t.turn).orthonormalized()
	if hit.is_empty():
		t.at += go
		_round_you(t, space)
	else:
		var n: Vector3 = hit["normal"]
		var into := -t.goes.dot(n)
		t.at = (hit["position"] as Vector3) + n * low
		_lands(t, n, into)
		if n.y > 0.6 and into < 5.0:
			_lie(t)
		else:
			t.goes = t.goes.slide(n) * 0.62 + n * into * BOUNCES[t.kind]
			t.spin *= 0.7
	_show(t)
	if t.since > float(t.rig["long"]) or t.at.distance_to(t.from) > float(t.rig["far"]):
		_out(t)


# (Nothing flies right in front of your eyes: it slips past, to the side it's on.)
func _round_you(t: Thing, space: PhysicsDirectSpaceState3D) -> void:
	var cam := get_viewport().get_camera_3d()
	var far := CLEAR_ARM if t.kind == ARM else CLEAR
	if cam == null or t.at.distance_squared_to(cam.global_position) >= far * far:
		return
	var off := t.at - cam.global_position
	var right := cam.global_basis.x
	var side := (right * (1.0 if off.dot(right) >= 0.0 else -1.0) + Vector3.UP * 0.3).normalized()
	var to := t.at + side * (far - off.length())
	if Combat.level_hit(space, t.at, to).is_empty():
		t.at = to
		t.goes += side * maxf(4.0 - t.goes.dot(side), 0.0)


func _lands(t: Thing, n: Vector3, hard: float) -> void:
	if hard < 3.0:
		return
	if t.kind != SCRAP and t.rig["bleeds"] and Bleeding.stays():
		Fx.blood.mark(t.at - n * LIES_AT[t.kind], n, t.goes.slide(n), 0.10 + hard * 0.012, clampf(hard * 0.03, 0.0, 0.5), t.rig["blood"])
	if _cracks > 0.0:
		return
	_cracks = 0.05
	Sfx.play_def(t.rig["clacks"] if HARD.has(t.kind) else t.rig["slaps"], t.at, clampf(hard / 11.0, 0.25, 1.0))


# It comes to lie as it lies best, its nose where it was.
func _lie(t: Thing) -> void:
	t.flies = false
	t.since = 0.0
	var ahead := t.turn.z * Vector3(1, 0, 1)
	t.rests = Basis(Vector3.UP, atan2(ahead.x, ahead.z)) * Basis.from_euler(TURNED[t.kind])


func _lies(t: Thing, delta: float, space: PhysicsDirectSpaceState3D, fast: bool) -> void:
	if t.since < 0.35:
		t.turn = Basis(t.turn.get_rotation_quaternion().slerp(t.rests.get_rotation_quaternion(), 1.0 - exp(-16.0 * delta)))
		_show(t)
	var kick: float = t.rig["kick"]
	if fast and kick > 0.0 and absf(t.at.y - _you.global_position.y) < 0.7 and Vector2(t.at.x - _you.global_position.x, t.at.z - _you.global_position.z).length_squared() < 0.6:
		_fly(t, t.at + Vector3.UP * 0.1, (_you.velocity * Vector3(1, 0, 1) * randf_range(0.6, 1.0) + Vector3(randf_range(-2, 2), randf_range(3.0, 6.0), randf_range(-2, 2))) * kick)
	elif t.flops > 0 and t.since > FLOP_EVERY:
		t.flops -= 1
		_fly(t, t.at + Vector3.UP * 0.04, Vector3(randf_range(-1.2, 1.2), randf_range(2.6, 4.2), randf_range(-1.2, 1.2)))
		t.spin = Vector3(0, randf_range(-5, 5), 0) + t.rests.x.cross(Vector3.UP) * randf_range(-4, 4)
	elif t.since > float(t.rig["lies"]):
		_sink(t)
	elif (Engine.get_physics_frames() + t.place) % LOOKS_DOWN == 0 and Combat.level_hit(space, t.at + Vector3.UP * 0.1, t.at + Vector3.DOWN * (LIES_AT[t.kind] + 0.25)).is_empty():
		_fly(t, t.at, Vector3.ZERO)   # (what it lay on is gone)


func _sink(t: Thing) -> void:
	t.flies = false
	t.sinks = true
	t.since = 0.0


# (the last of its kind takes its place)
func _out(t: Thing) -> void:
	var its := _of[t.kind]
	var last: Thing = its.pop_back()
	if last != t:
		its[t.place] = last
		last.place = t.place
		_show(last)
		_many[t.kind].reset_instance_physics_interpolation(last.place)
	_many[t.kind].visible_instance_count = its.size()
	_all.erase(t)


# ---------------------------------------------------------------- your hits on them

func _used(d: WeaponDef, _action: StringName) -> void:
	if d.is_melee():
		_struck(3.6, 0.35, 13.0)
	else:
		_struck(60.0, -1.0, 11.0)


# What's in front of you that near is struck: within a wide cone (`wide`: how much of one, as the cosine of its half angle), or, below 0, right where you aim.
func _struck(reach: float, wide: float, speed: float) -> void:
	if not is_instance_valid(_you):
		return
	var eye := _you.camera.global_position
	var fwd := -_you.camera.global_basis.z
	var space := get_world_3d().direct_space_state
	for t in _all:
		var to := t.at - eye
		var ahead := to.dot(fwd)
		var on := to.length() < 0.9 or ahead > to.length() * wide if wide >= 0.0 else ahead > 0.0 and to.distance_to(fwd * ahead) < 0.38
		if not t.rig["hits"] or to.length() > reach or not on or not Combat.level_hit(space, eye, t.at + Vector3.UP * 0.1).is_empty():
			continue
		_fly(t, t.at + Vector3.UP * 0.1, fwd * Vector3(1, 0.4, 1) * speed * randf_range(0.7, 1.1) + Vector3(randf_range(-2, 2), randf_range(4.0, 7.0), randf_range(-2, 2)))
		if t.rig["bleeds"]:
			Fx.bleed(t.at, fwd + Vector3.UP * 0.6, 8, 6.0, t.rig["blood"], 0.5)
		Sfx.play_def(t.rig["slaps"], t.at, 0.9)


## An explosion there, or a slam of yours (DeadBodies.LEFTOVERS): what lies in it is thrown up and away.
func blown(at: Vector3, radius: float) -> void:
	var space := get_world_3d().direct_space_state
	for t in _all:
		var away := t.at - at
		if not t.rig["hits"] or away.length() > radius or (t.flies and t.since < 0.1) or not Combat.level_hit(space, at + Vector3.UP * 0.2, t.at + Vector3.UP * 0.1).is_empty():
			continue
		var left := lerpf(1.0, ShotEnding.BLAST_EDGE, away.length() / maxf(radius, 0.1))
		var flat := (away * Vector3(1, 0, 1)).normalized()
		_fly(t, t.at + Vector3.UP * 0.1, (flat * randf_range(6.0, 11.0) + Vector3.UP * randf_range(7.0, 11.0)) * left)
