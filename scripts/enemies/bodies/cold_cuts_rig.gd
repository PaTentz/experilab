@tool
class_name ColdCutsRig
extends Node3D
## Cold Cuts' body. It comes from a place with more directions than ours: what you see is only what of it is in our world now, slices. Each opens out of nothing, first a
## line, then a slab, hangs there and goes again, and another one opens where it goes. A small one can't be hurt: its part is off. Its arm is a row of them toward you, and
## at the end of it a mouth of cut jaws that shuts. Parried, the arm can't get out of our world: all of it stays there, stiff and shaking.

@export_group("Its slices")
## How big a slice has to be before you can hurt it, as a share of its full size. More = only the ones that are all there count.
@export_range(0.05, 1.0, 0.01) var hurt_from := 0.6
## Seconds a slice takes to open. Less = they snap open, more = they well up.
@export_range(0.02, 2.0, 0.01) var opens_in := 0.24
## Seconds a slice takes to shut again.
@export_range(0.02, 2.0, 0.01) var shuts_in := 0.18
## A slice stays at least this long, in seconds.
@export_range(0.1, 20.0, 0.1) var stays_min := 1.4
## ...and at most this long. More = it hangs there more quietly.
@export_range(0.1, 20.0, 0.1) var stays_max := 2.6
## This many slices of its middle may be gone at the same time (it has seven). More = more holes in it, harder to hit.
@export_range(0, 7) var gone_at_once := 2
## How much its slices swell and shrink as it breathes, as a share of their size. 0 = they keep their size while they hang there.
@export_range(0.0, 0.5, 0.01) var breathes := 0.07
## How fast each slice turns as it hangs there, in degrees a second.
@export_range(0.0, 360.0, 1.0) var turns := 20.0

@export_group("On the move")
## How much of its way the slices go along: 1 = they fly with it like one body, 0 = each hangs still in the air and only new ones open ahead.
@export_range(0.0, 1.0, 0.01) var goes_along := 0.84
## A slice shuts when it has fallen this far behind its place, in metres. More = a longer trail of slices.
@export_range(0.2, 6.0, 0.1) var trails := 1.1

@export_group("Its arm")
## Its arm never gets further than this, in metres.
@export_range(1.0, 60.0, 0.5) var reaches := 15.0
## How far its arm bends aside on its way to you, in metres. 0 = a straight row.
@export_range(0.0, 6.0, 0.1) var arm_bends := 1.2
## How wide its mouth stands open before it shuts, in metres on each side. More = you see it better, and it shuts from further off.
@export_range(0.0, 3.0, 0.05) var mouth_opens := 0.7
## This many seconds before it shuts, the mouth stops following you. More = a late step to the side still saves you.
@export_range(0.0, 0.5, 0.01) var lets_go := 0.13
## How hard it shakes while it is stuck in our world, in metres.
@export_range(0.0, 0.5, 0.005) var shakes := 0.035

@export_group("Hurt")
## How far a hit knocks the slice it lands on, in metres.
@export_range(0.0, 2.0, 0.01) var knocked := 0.34
## How many wounds are open on it when it is nearly dead: 0 = none, 1 = all over.
@export_range(0.0, 1.0, 0.01) var wounds := 0.45

@export_group("Pose")
## How much of its arm is here: 0 = none, 1 = all of it, up to the mouth.
@export_range(0.0, 1.0) var arm := 0.0
## How far its mouth is shut.
@export_range(0.0, 1.0) var shut := 0.0
## It can't get out of our world: every slice is big and stiff.
@export_range(0.0, 1.0) var stuck := 0.0
## Something hit it hard: its slices shrink back for a moment.
@export_range(0.0, 1.0) var stagger := 0.0

## Where each slice of its middle hangs (x = to its left as you see it, metres over its feet, z = toward you is minus) and how big it is.
const PLACES := {"Head": [Vector3(-0.28, 3.42, -0.15), 1.10], "Eye": [Vector3(-1.32, 2.55, -0.55), 0.92], "Chest": [Vector3(0.42, 2.48, 0.35), 1.18], "Chop": [Vector3(1.42, 1.62, -0.35), 1.02],
	"Gut": [Vector3(-0.46, 1.60, -0.10), 1.16], "Shank": [Vector3(-1.18, 0.78, 0.45), 1.12], "Ham": [Vector3(0.48, 0.86, 0.20), 1.08]}
const LINE := preload("res://assets/models/cold_cuts/line.res")
const ARMS := ["Arm1", "Arm2", "Arm3", "Arm4"]
const JAWS := ["JawUp", "JawLow", "JawRight", "JawLeft"]   # the last two are a second mouth right behind the first, across it
const JAW_SIZE := 1.28
const SHUT := 0.27          # how far the two halves of a shut mouth go into each other, metres
const OPENS_AT := 0.16      # until then a slice is only a line
const LINE_TILL := 0.42     # ...and this big it has left that line
const STOPS_SHORT := 0.3    # its mouth stops this far before a wall, metres
const JUMPED := 4.0         # it's this far from where it was a tick ago: it was put somewhere else
const SPRING := 190.0       # how a slice that was knocked swings back
const DAMPS := 12.0

class Slab:
	var node: MeshInstance3D
	var part: BodyPart
	var shapes: Array[CollisionShape3D] = []
	var place := Vector3.ZERO   ## where it hangs, seen from its feet
	var full := 1.0             ## its full size
	var size := 1.0             ## ...as it is this time
	var big := 0.0              ## how much of it is here, 0..1
	var comes := false          ## it opens, or it is there; off: it goes
	var left := 0.0             ## seconds until it goes, or, gone, until it opens again
	var at := Vector3.ZERO
	var hangs := Basis()        ## which way its face looks
	var axis := Vector3.UP      ## it turns round this
	var pace := 0.0
	var watches := false        ## its face stays turned to you
	var side := 1.0             ## its face looks past you on this side (the next time on the other)
	var tilt := Vector3.ZERO
	var knock := Vector3.ZERO   ## how a hit turned it, and pushed it, and how fast that goes
	var knock_v := Vector3.ZERO
	var shove := Vector3.ZERO
	var shove_v := Vector3.ZERO
	var hit_on := true
	var shown := -1.0
	var line := false           ## the line it opens out of is to be seen

	func rest() -> bool:
		return knock.length_squared() + knock_v.length_squared() + shove.length_squared() + shove_v.length_squared() < 0.0001

var _f: Fighter
var _middle: Array[Slab] = []
var _arms: Array[Slab] = []
var _jaws: Array[Slab] = []
var _all: Array[Slab] = []
var _by_part := {}
var _t := 0.0
var _was := Vector3.INF
var _to_you := Vector3.FORWARD
var _speed := Vector3.ZERO
var _out := 0.0                # how much of the arm is here, really (stuck, it can't go)
var _shut := 0.0
var _tip := Vector3.ZERO       # where the mouth is
var _bend := Vector3.RIGHT
var _roll := 0.0
var _lean := 0.0
var _lean_v := 0.0
var _flickers := false

static var _dull: ShaderMaterial

@onready var _bite : Node3D = $Bite
@onready var _lines : MultiMeshInstance3D = $Lines


func _ready() -> void:
	_t = randf() * 20.0
	for n: String in PLACES:
		var s := _slab(n, PLACES[n][0], PLACES[n][1])
		s.watches = n == "Eye"
		_middle.append(s)
	for i in ARMS.size():
		_arms.append(_slab(ARMS[i], Vector3.ZERO, lerpf(0.90, 1.35, float(i) / (ARMS.size() - 1))))
	for n: String in JAWS:
		_jaws.append(_slab(n, Vector3.ZERO, JAW_SIZE))
	_all = _middle + _arms + _jaws
	var lines := MultiMesh.new()
	lines.transform_format = MultiMesh.TRANSFORM_3D
	lines.mesh = LINE
	lines.instance_count = _all.size()
	for i in _all.size():
		lines.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	_lines.multimesh = lines
	_lines.set_instance_shader_parameter(&"shine", 2.4)
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	set_process(false)
	for s in _all:   # (none of it is here yet)
		_put(s)
	top_level = true   # (its slices hang in the world, they aren't fastened to it)
	global_transform = Transform3D.IDENTITY
	process_physics_priority = 1   # (after its fighter moved)
	_f = Fighter.over(self)
	if _f != null:
		_f.hit_taken.connect(_on_hit)
		_f.died.connect(_all_here)
		visibility_changed.connect(_heap)


func _slab(n: String, place: Vector3, full: float) -> Slab:
	var s := Slab.new()
	s.node = get_node(n)
	s.place = place
	s.full = full
	s.size = full
	s.side = 1.0 if _all.size() % 2 == 0 else -1.0
	_all.append(s)
	for c in s.node.get_children():
		if c is BodyPart:
			s.part = c
			_by_part[c] = s
			for d in c.get_children():
				if d is CollisionShape3D:
					s.shapes.append(d)
	s.node.set_instance_shader_parameter(&"shift", randf() * 10.0)
	return s


## Is any of it big enough to be hurt?
func can_be_hurt() -> bool:
	return _all.any(func(s: Slab) -> bool: return s.hit_on)


# In the editor: all of it at its place, and the arm as the numbers say.
func _process(_delta: float) -> void:
	for s in _middle:
		s.node.transform = Transform3D(Basis.from_euler(Vector3(0.2, 0.5 * s.side, 0.15) * (0.0 if s.watches else 1.0)).scaled(Vector3.ONE * s.full), s.place)


func _physics_process(delta: float) -> void:
	if _f != null:
		if _f.health.is_dead:
			return
		delta = _f.body.step(delta)
		if delta <= 0.0 or _f.situation == &"held":   # (frozen: just as it hangs there)
			return
	_t += delta
	_where(delta)
	_move_middle(delta)
	_move_arm(delta)
	for i in _all.size():
		_swing_back(_all[i], delta)
		_put(_all[i])
		_line(i, _all[i])
	_flicker()


# ---------------------------------------------------------------- where it is

func _feet() -> Vector3:
	return _f.global_position if _f != null else (get_parent() as Node3D).global_position


func _scale() -> float:
	return _f.size if _f != null else 1.0


func _where(delta: float) -> void:
	var feet := _feet()
	var to := -(get_parent() as Node3D).global_basis.z
	if _f != null and _f.target != null and is_instance_valid(_f.target):
		to = _f.target.global_position - feet
	to.y = 0.0
	if to.length() > 0.3:
		_to_you = to.normalized()
	if _was == Vector3.INF or feet.distance_to(_was) > JUMPED:
		_speed = Vector3.ZERO
		for i in _middle.size():   # (it opens at the new place, one slice after another)
			_middle[i].big = 0.0
			_middle[i].comes = false
			_middle[i].left = i * 0.035
	else:
		_speed = _speed.lerp((feet - _was) / delta, 1.0 - exp(-12.0 * delta))
	_was = feet


func _place(s: Slab) -> Vector3:
	return _feet() + Basis.looking_at(_to_you) * (s.place * _scale() + Vector3(0.0, 0.0, _lean))


# ---------------------------------------------------------------- its middle

func _is_away() -> bool:
	var m := _f.mover as ColdCutsMover if _f != null else null
	return m != null and m.is_away()


func _move_middle(delta: float) -> void:
	# (it draws back as the arm comes, and leans into the blow)
	var want := (0.45 if _shut < 0.5 else -0.55) if _out > 0.05 else 0.0
	_lean_v += ((want - _lean) * 120.0 - _lean_v * 15.0) * delta
	_lean += _lean_v * delta
	var away := _is_away()
	var stiff := stuck > 0.5
	var gone := 0
	for s in _middle:
		gone += int(not s.comes)
	for s in _middle:
		if s.comes or s.big > 0.0:
			_hang(s, delta, stiff)
		s.left -= delta
		if stiff and s.big <= 0.0:
			_opens(s)
		elif s.comes and not stiff and (away or (gone < gone_at_once and (s.left <= 0.0 or s.at.distance_to(_place(s)) > trails * _scale()))):
			s.comes = false
			s.left = shuts_in + randf_range(0.02, 0.25)
			gone += 1
		elif not s.comes and s.left <= 0.0 and s.big <= 0.0 and not away:
			_opens(s)
		s.big = move_toward(s.big, 1.0 if s.comes or stiff else 0.0, delta / maxf(opens_in if s.comes or stiff else shuts_in * (0.6 if away else 1.0), 0.01))


# One opens: at its place, a little ahead of it when it goes somewhere, its face more or less to you, never as the one beside it.
func _opens(s: Slab) -> void:
	s.comes = true
	s.left = randf_range(stays_min, maxf(stays_max, stays_min))
	s.side = -s.side
	s.size = s.full * randf_range(0.85, 1.15)
	var ahead := _speed * (1.0 - goes_along)
	s.at = _place(s) + ahead.limit_length(trails * 0.8 * _scale()) + Vector3(randf_range(-1, 1), randf_range(-0.7, 0.7), randf_range(-1, 1)) * 0.16 * _scale()
	s.tilt = Vector3(randf_range(-0.45, 0.45), s.side * randf_range(0.25, 0.85) + (PI if randf() < 0.5 else 0.0), randf_range(-0.7, 0.7))
	if s.node.name == &"Head":
		s.tilt.z *= 0.3
	s.hangs = Basis.looking_at(_to_you) * Basis.from_euler(s.tilt)
	s.axis = Vector3(randf_range(-0.4, 0.4), 1.0, randf_range(-0.4, 0.4)).normalized()
	s.pace = deg_to_rad(turns) * (1.0 if randf() < 0.5 else -1.0) * randf_range(0.6, 1.3)
	s.knock = Vector3.ZERO
	s.shove = Vector3.ZERO
	s.shown = -1.0


func _hang(s: Slab, delta: float, stiff: bool) -> void:
	if stiff:
		return
	s.at += _speed * goes_along * delta
	var off := s.at - _place(s)
	s.at = _place(s) + off.limit_length(trails * 1.25 * _scale())
	if s.watches:
		s.hangs = s.hangs.slerp(Basis.looking_at(_eyes_to_you(s)) * Basis.from_euler(Vector3(0, 0, s.tilt.z)), 1.0 - exp(-7.0 * delta)).orthonormalized()
	else:
		s.hangs = s.hangs.rotated(s.axis, s.pace * delta)


func _eyes_to_you(s: Slab) -> Vector3:
	if _f == null or _f.target == null or not is_instance_valid(_f.target):
		return _to_you
	var to := _f.target.global_position + Vector3.UP * 1.5 - s.at
	return to.normalized() if to.length() > 0.5 and absf(to.normalized().y) < 0.95 else _to_you


# ---------------------------------------------------------------- its arm

func _move_arm(delta: float) -> void:
	if stuck > 0.5:
		if _out > 0.3:   # (it was reaching for you: all of the arm stays)
			_out = 1.0
			_shut = lerpf(_shut, 0.30, 1.0 - exp(-14.0 * delta))
	else:
		if arm > 0.0 and _out <= 0.0:
			_reaches()
		_out = arm if arm > _out else move_toward(_out, arm, delta * 5.0)
		_shut = shut if arm > 0.0 else _shut
	if _out <= 0.0 and _arms[0].big <= 0.0 and _jaws[0].big <= 0.0:
		return
	if _out < 0.3 and stuck > 0.5:
		_out = 0.0
	_follow_you(delta)
	var from := _feet() + Vector3.UP * 2.0 * _scale()
	var way := _tip - from
	way = way.normalized() if way.length() > 0.5 else _to_you
	for i in _arms.size():
		var s := _arms[i]
		var t := (i + 1.0) / (_arms.size() + 1.0)
		s.big = clampf((_out * 1.12 - i * 0.15) / 0.24, 0.0, 1.0)
		s.at = _on_arm(from, t)
		s.hangs = Basis.looking_at(_level(_on_arm(from, t + 0.05) - s.at, way)) * Basis.from_euler(s.tilt + Vector3(0, 0, _roll * 0.3 * s.side))
	var open := lerpf(mouth_opens, -SHUT, _shut)
	_roll += delta * 0.8 * (1.0 - _shut)
	var face := Basis.looking_at(_level(way, _to_you)) * Basis(Vector3.BACK, _roll)
	var mouth := _tip + Vector3.UP * 0.55 * (1.0 - _shut) * _scale()   # (wide open it comes from above, clear of the floor)
	var back := -way * 0.42 * _scale()
	for i in _jaws.size():
		var s := _jaws[i]
		s.big = clampf((_out * 1.12 - 0.62) / 0.26, 0.0, 1.0)
		s.hangs = face * Basis(Vector3.BACK, [0.0, PI, PI * 0.5, -PI * 0.5][i] + (0.12 if i % 2 == 0 else -0.12))
		s.at = mouth + s.hangs.y * open * JAW_SIZE * _scale() + way * (0.07 if i % 2 == 0 else -0.07) + (back if i >= 2 else Vector3.ZERO)
	_bite.global_position = _tip


# A new reach: another way round, other tilts.
func _reaches() -> void:
	_tip = _this_side(_aimed())
	var to := (_tip - _feet()).normalized()
	_bend = (to.cross(Vector3.UP).normalized() * (1.0 if randf() < 0.5 else -1.0) + Vector3.UP * randf_range(0.1, 0.8)).normalized()
	_roll = randf_range(-0.35, 0.35)
	for i in _arms.size():
		_arms[i].size = _arms[i].full
		_arms[i].side = 1.0 if i % 2 == 0 else -1.0
		_arms[i].tilt = Vector3(randf_range(-0.35, 0.35), _arms[i].side * randf_range(0.20, 0.60), randf() * TAU)
	for s in _arms + _jaws:
		s.knock = Vector3.ZERO
		s.shove = Vector3.ZERO
		s.shown = -1.0


func _aimed() -> Vector3:
	if _f == null or _f.target == null or not is_instance_valid(_f.target):
		return _feet() + _to_you * 7.0 + Vector3.UP * 1.25
	var from := _feet() + Vector3.UP * 2.0 * _scale()
	return from + (_f.aim.point() + Vector3.UP * 1.25 - from).limit_length(reaches)


func _follow_you(delta: float) -> void:
	if _f == null or (_f.move != null and stuck < 0.5 and _f.stage <= Fighter.Stage.TELL and _f.time_to_blow() > lets_go):
		_tip = _this_side(_tip.lerp(_aimed(), 1.0 - exp(-16.0 * delta)))


# Not through a wall: its arm gets no further than there.
func _this_side(to: Vector3) -> Vector3:
	if _f == null:
		return to
	var from := _feet() + Vector3.UP * 2.0 * _scale()
	var wall := LevelRay.hit(_f, _f.get_world_3d().direct_space_state, from, to)
	return to if wall.is_empty() else (wall["position"] as Vector3) - (to - from).normalized() * STOPS_SHORT


func _on_arm(from: Vector3, t: float) -> Vector3:
	return from.lerp(_tip, t) + _bend * sin(PI * clampf(t, 0.0, 1.0)) * arm_bends * _scale()


static func _level(way: Vector3, instead: Vector3) -> Vector3:
	return way if way.length() > 0.001 and absf(way.normalized().y) < 0.97 else instead


# ---------------------------------------------------------------- how it looks

func _swing_back(s: Slab, delta: float) -> void:
	if s.rest():
		return
	s.knock_v += (-s.knock * SPRING - s.knock_v * DAMPS) * delta
	s.knock += s.knock_v * delta
	s.shove_v += (-s.shove * SPRING - s.shove_v * DAMPS) * delta
	s.shove += s.shove_v * delta


# The line it opens out of, and shuts into: where it comes into our world.
func _line(i: int, s: Slab) -> void:
	var on := s.big > 0.0 and s.big < LINE_TILL
	if not on and not s.line:
		return
	var much := minf(s.big / 0.08, 1.0) * (1.0 - smoothstep(OPENS_AT, LINE_TILL, s.big)) if on else 0.0
	var wide := smoothstep(0.0, OPENS_AT, s.big) * 0.66 * s.size * _scale()
	_lines.multimesh.set_instance_transform(i, Transform3D(s.hangs.scaled_local(Vector3(wide, much, much)), s.at + s.shove))
	if on and not s.line:
		_lines.multimesh.reset_instance_physics_interpolation(i)
	s.line = on


# First a line of it, then it opens: how long, how high, how thick it is.
static func _open(big: float) -> Vector3:
	var o := clampf((big - OPENS_AT) / (1.0 - OPENS_AT), 0.0, 1.0)
	var wide := 1.0 - pow(1.0 - o, 3.0) + sin(o * PI) * 0.10
	return Vector3(lerpf(0.9, wide, smoothstep(0.42, 0.6, big)), maxf(wide, 0.035), lerpf(0.5, 1.0, o))


func _put(s: Slab) -> void:
	var there := s.big > OPENS_AT
	var turned_up := there and not s.node.visible
	s.node.visible = there
	_can_hurt(s, there and s.big * (1.0 - stagger * 0.3) > hurt_from)
	if not there:
		return
	var at := s.at + s.shove
	var hangs := s.hangs
	if not s.rest():
		hangs = Basis(s.knock.normalized(), s.knock.length()) * hangs if s.knock.length() > 0.0001 else hangs
	if stuck > 0.5:   # (it pulls at itself, in jerks, and can't get out)
		var pull := shakes * (0.45 + 0.9 * absf(sin(_t * 5.3 + s.size * 9.0)))
		at += Vector3(sin(_t * 83.0 + s.size * 31.0), sin(_t * 97.0 + s.size * 57.0), sin(_t * 71.0 + s.size * 13.0)) * pull
		hangs = hangs * Basis.from_euler(Vector3(sin(_t * 77.0 + s.size * 20.0), sin(_t * 91.0 + s.size * 40.0), 0.0) * pull * 1.2)
	var full := s.size * _scale() * (1.0 + breathes * sin(_t * 2.6 - s.place.y * 1.6) * (1.0 - stuck))   # (from its feet up)
	s.node.global_transform = Transform3D(hangs.scaled_local(_open(s.big * (1.0 - stagger * 0.3)) * full), at)
	if turned_up:
		s.node.reset_physics_interpolation()
	if not is_equal_approx(s.shown, s.big):   # (the thinner it is, the more its skin shines)
		s.shown = s.big
		s.node.set_instance_shader_parameter(&"shine", lerpf(2.6, 1.0, s.big))


func _can_hurt(s: Slab, on: bool) -> void:
	if s.hit_on == on:
		return
	s.hit_on = on
	for c in s.shapes:
		c.disabled = not on
	if s.part != null:
		s.part.set_shootable(on)


# Stuck, its skin flickers.
func _flicker() -> void:
	if stuck > 0.5:
		_flickers = true
		for i in _all.size():
			_all[i].node.set_instance_shader_parameter(&"shine", 0.35 + 1.9 * absf(sin(_t * 31.0 + i * 1.7) * sin(_t * 13.0 + i)))
	elif _flickers:
		_flickers = false
		for s in _all:
			s.shown = -1.0


# ---------------------------------------------------------------- hurt and dead

func _on_hit(hit: HitInfo, result: HitResult) -> void:
	if result == null or result.damage <= 0.0 or _f.health.is_dead:
		return
	var s: Slab = _by_part.get(_f.part_at(hit.at))
	if s == null:
		return
	var way := hit.from_dir.normalized() if hit.from_dir.length() > 0.01 else -_to_you
	s.shove_v += way * knocked * 14.0
	s.knock_v += (hit.at - s.at).cross(way).limit_length(0.6) * knocked * 60.0 + way.cross(Vector3.UP) * knocked * 6.0
	var open := (1.0 - _f.health.health / maxf(_f.health.max_health, 0.01)) * wounds
	for a in _all:
		a.node.set_instance_shader_parameter(&"cuts", open)


# Dead: every slice of it is here at once, full size. (What you see is copied from here: DeadBodyMaker.)
func _all_here() -> void:
	var feet := _feet()
	var k := _scale()
	var loose := 0
	_lines.visible = false
	for s in _all:
		if s.big < 0.3:
			var a := loose * 2.4 + _t
			loose += 1
			s.at = feet + Vector3(cos(a) * randf_range(0.7, 1.5), 0.6 + 0.42 * loose, sin(a) * randf_range(0.7, 1.5)) * k if not s in _middle else _place(s)
			s.hangs = Basis.looking_at(Vector3(cos(a + 1.0), 0.0, sin(a + 1.0))) * Basis.from_euler(Vector3(randf_range(-0.9, 0.9), 0.0, randf() * TAU))
		s.big = 1.0
		s.knock = Vector3.ZERO
		s.shove = Vector3.ZERO
		s.node.visible = true
		s.node.material_override = _gone_out(s.node)
		s.node.global_transform = Transform3D(s.hangs.scaled_local(Vector3.ONE * s.size * k), s.at)
		s.node.reset_physics_interpolation()


# Dead, its skin doesn't shine any more, nor its eyes.
static func _gone_out(m: MeshInstance3D) -> ShaderMaterial:
	if _dull == null:
		_dull = m.mesh.surface_get_material(0).duplicate()
		var none := PackedFloat32Array()
		none.resize(8)
		_dull.set_shader_parameter(&"glow", none)
	return _dull


# Its body lies there now (you don't see the living one any more): its slices never hung together. They fall apart, and on each other.
func _heap() -> void:
	if is_visible_in_tree() or _f == null or not _f.health.is_dead:
		return
	for b in DeadBodies.all:
		if b.was_alive != _f.get_instance_id():
			continue
		for p in b.pieces:
			if p.joint != null:
				p.joint.queue_free()
				p.joint = null
			p.on = null
			p.collision_mask |= Layers.DEAD
			for e: Node3D in p.extras.duplicate():   # (what the killing hit tore off left its stump where it hung: that's in the air, the slices never touched)
				if not p.box.grow(0.15).has_point(e.position):
					p.extras.erase(e)
					e.queue_free()
