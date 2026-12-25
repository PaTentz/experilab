@tool
class_name MilkTeethRig
extends Node3D
## One of the Milk Teeth: a human molar that runs on its roots. Its crown is two halves that hang on its neck: split open, that's its mouth, and
## the nerve stands up out of it. It breaks along the same crack when it dies. There are thirty of them: it moves few pieces, and works out little.

enum Kind { ANY, UPPER, LOWER, ROTTEN }

const NECK := 0.415          ## how high its neck is, standing (metres)
const WIDE := 0.95           ## each half opens this far (radians)
const MIDDLE := Vector3(0, 0.52, 0)
const LIES_AT := 0.33        ## how high its middle is, lying on its side
const PIECES := {
	Kind.UPPER: {"right": preload("res://assets/models/milk_teeth/upper_r.res"), "left": preload("res://assets/models/milk_teeth/upper_l.res"), "big": 0.98,
		"roots": [preload("res://assets/models/milk_teeth/root.res"), preload("res://assets/models/milk_teeth/root.res"), preload("res://assets/models/milk_teeth/root.res")],
		"hips": [Vector3(0.150, 0, -0.115), Vector3(-0.150, 0, -0.115), Vector3(0, 0, 0.155)]},
	Kind.LOWER: {"right": preload("res://assets/models/milk_teeth/lower_r.res"), "left": preload("res://assets/models/milk_teeth/lower_l.res"), "big": 0.90,
		"roots": [preload("res://assets/models/milk_teeth/root.res"), preload("res://assets/models/milk_teeth/root.res")],
		"hips": [Vector3(0.180, 0, 0), Vector3(-0.180, 0, 0)]},
	Kind.ROTTEN: {"right": preload("res://assets/models/milk_teeth/rotten_r.res"), "left": preload("res://assets/models/milk_teeth/rotten_l.res"), "big": 1.14,
		"roots": [preload("res://assets/models/milk_teeth/root.res"), preload("res://assets/models/milk_teeth/root_bad.res")],
		"hips": [Vector3(0.160, 0, 0), Vector3(-0.160, 0, 0)]},
}

## Which tooth it is. Any = the three kinds in turn, so a crowd has all of them.
@export var kind := Kind.ANY:
	set(v):
		if v == kind:   # (the Lab puts every setting on again as others come and go: it stays the tooth it is)
			return
		kind = v
		if is_node_ready():
			_wear()
@export_group("Pose")
## How far its crown is split open: 0 = shut, 1 = wide open, the nerve stands up out of it.
@export_range(0.0, 1.0) var open := 0.0
## Reared back on its roots: it's about to jump at you.
@export_range(0.0, 1.0) var rear := 0.0
## Tipped over in the air, its open top at you.
@export_range(0.0, 1.0) var dive := 0.0
## It lies on its side, its roots kicking.
@export_range(0.0, 1.0) var down := 0.0
## How far it still has to roll before it lies there, in turns.
@export_range(-4.0, 4.0) var roll := 0.0
## Knocked back for a moment.
@export_range(0.0, 1.0) var stagger := 0.0
@export_group("Running")
## Metres one bound covers when it runs flat out. More = fewer, longer leaps; less = its roots go faster.
@export_range(0.5, 8.0, 0.1) var stride := 2.7
## It runs flat out from this speed on, metres per second. Slower than that it trots, and takes smaller steps.
@export_range(1.0, 30.0, 0.5) var run_at := 11.0
## How high it hops with each bound, metres. More = a bouncier crowd.
@export_range(0.0, 1.0, 0.01) var bounce := 0.17
## How far its mouth flaps open with each bound (0 = it keeps it shut, 1 = wide open every time).
@export_range(0.0, 1.0, 0.01) var flaps := 0.26
## The sound of a tooth hitting a tooth: its mouth clacks shut with every bound.
@export var clack: SoundDef
## How many clacks a second you hear at most, from all of them together. More = a louder rattle, 0 = none.
@export_range(0.0, 60.0, 1.0) var clacks_heard := 20.0
## You hear their clacking from this far, metres.
@export_range(1.0, 100.0, 1.0) var clacks_from := 34.0
@export_group("Dying")
## How far each half falls open as it breaks, in degrees (with your fist or your sword it stays shut: it flies off, or it's cut). More = you see more of the nerve.
@export_range(0.0, 90.0, 1.0) var breaks_open := 38.0

static var _next := 0        # (the kinds, in turn)
static var _clacks := 0.0    # how many may be heard now, and when that was worked out
static var _clacks_at := 0.0

var speed := 0.0             ## how fast it goes over the floor (evened out)
var phase := 0.0             ## where in its bound it is, 0..1
var is_kind := Kind.UPPER    ## the one it is
var is_broken := false       ## it's dead: its roots hang on its halves, and it stays the tooth it was
var _f: Fighter
var _t := 0.0
var _was := Vector3.INF
var _vel := Vector3.ZERO     # (its fighter's space)
var _heading := 0.0
var _roots: Array[MeshInstance3D] = []
var _hips: Array = []
var _lies := 0.0
var _side := 1.0             # it falls on this side
var _long := 1.0             # stretched (above 1) or squashed
var _was_up := false
var _shut := true            # its mouth has just been shut (for the clack)
var _bit := false            # its teeth met you: shut, whatever its move says
var _gape := 0.0             # how far its mouth is open now
var _sway := Vector2.ZERO    # the nerve hangs behind

@onready var crown: Node3D = $Crown
@onready var right: MeshInstance3D = $Crown/Right
@onready var left: MeshInstance3D = $Crown/Left
@onready var nerve: MeshInstance3D = $Crown/Nerve


func lab_needs() -> Dictionary:
	return {"clacks_from": {"clacks_heard": [LabKnobs.SOME]}}


func _ready() -> void:
	_t = randf() * 10.0
	phase = randf()
	_side = 1.0 if randf() < 0.5 else -1.0
	_wear()
	set_physics_process(not Engine.is_editor_hint())
	set_process(Engine.is_editor_hint())   # (in the editor: the pose, live, as you move the numbers)
	if Engine.is_editor_hint():
		return
	process_physics_priority = 1   # (after its fighter moved)
	_f = Fighter.over(self)
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.set_instance_shader_parameter(&"shift", _t)   # (no two look quite the same)
	if _f != null:
		_f.hit_taken.connect(_on_hit)
		_f.struck.connect(func(_hit: HitInfo) -> void: _bit = true)
		_f.died.connect(_breaks)


func _process(delta: float) -> void:
	pose_now(delta)


func _physics_process(delta: float) -> void:
	if _f != null:   # (far off it moves less often: FighterBody.step)
		delta = _f.body.step(delta)
		if delta <= 0.0:
			return
	pose_now(delta)


# The kind it's set to (any: the next in turn).
func _wear() -> void:
	if kind != Kind.ANY:
		_becomes(kind)
		return
	_becomes((1 + _next % 3) as Kind)
	if not Engine.is_editor_hint():
		_next += 1


# The meshes of that kind, and a size a little its own.
func _becomes(which: Kind) -> void:
	if is_broken:
		return
	is_kind = which
	var of: Dictionary = PIECES[is_kind]
	right.mesh = of["right"]
	left.mesh = of["left"]
	_hips = of["hips"]
	_roots.assign([$Root1, $Root2, $Root3])
	for i in 3:
		_roots[i].visible = i < _hips.size()
		if i < _hips.size():
			_roots[i].mesh = of["roots"][i]
	_roots.resize(_hips.size())
	scale = Vector3.ONE * (of["big"] as float) * (1.0 if Engine.is_editor_hint() else randf_range(0.95, 1.05))


## Which tooth it is, how big, and the side it falls on.
func looks_like() -> Array:
	return [is_kind, snappedf(scale.x, 0.001), _side]


## The same tooth as that one (whatever `kind` is set to here).
func look_like(which: int, big: float, side: float) -> void:
	if is_broken:
		return
	if which != is_kind:
		_becomes(clampi(which, Kind.UPPER, Kind.ROTTEN) as Kind)
	scale = Vector3.ONE * clampf(big, 0.5, 2.0)
	_side = signf(side) if side != 0.0 else 1.0


## Puts all its pieces where they are now.
func pose_now(delta: float) -> void:
	_t += delta
	_measure(delta)
	var run := clampf(speed / run_at, 0.0, 1.0)
	_lies = down if down > _lies or Engine.is_editor_hint() else move_toward(_lies, down, delta * 4.5)
	var free := 1.0 - maxf(_lies, maxf(dive, rear))   # (how much it runs, and doesn't do something else)
	run *= free
	phase = fposmod(phase + speed / lerpf(stride * 0.45, stride, run) * delta, 1.0)
	var a := phase * TAU
	var two := _hips.size() == 2
	var up := _f != null and _f.in_air()
	_stretch(up, delta)
	# where it looks: the way it runs; at you as it goes for you
	var want := atan2(-_vel.x, -_vel.z) if speed > 2.5 and rear + dive < 0.1 else 0.0
	_heading = lerp_angle(_heading, want, 1.0 - exp(-(10.0 if rear + dive < 0.1 else 26.0) * delta))
	rotation.y = _heading
	# its crown: it hops, leans into it, and rocks
	var hop := bounce * run * (absf(sin(a)) if two else maxf(sin(a), 0.0) * 1.3)
	var idle := (1.0 - clampf(speed * 0.5, 0.0, 1.0)) * free
	var pitch := -0.30 * run + 0.17 * run * cos(a if not two else a * 2.0) + 0.62 * rear - 1.42 * dive + 0.7 * stagger + 0.03 * idle * sin(_t * 2.3)
	var tip := (0.24 * run * sin(a) if two else 0.05 * run * sin(a + 1.0)) + idle * 0.07 * sin(_t * 1.7) + 0.05 * rear * sin(_t * 46.0)
	var turn := (0.16 * run * sin(a) if two else 0.0) + idle * 0.12 * sin(_t * 0.9)
	var whole := Basis(Vector3.RIGHT, -roll * TAU) * Basis(Vector3.BACK, _side * _lies * PI * 0.5)
	var from := Vector3(0, lerpf(MIDDLE.y, LIES_AT, _lies) + absf(sin(roll * PI)) * 0.12, 0) - whole * MIDDLE   # (it turns over round its middle)
	var neck := Vector3(0, NECK + hop - 0.10 * rear + 0.05 * dive + 0.012 * idle * absf(sin(_t * 1.7)), 0.05 * rear)
	var stands := Basis.from_euler(Vector3(pitch, turn, tip))
	var wide := 1.0 / sqrt(_long)
	crown.transform = Transform3D(whole * stands * Basis.from_scale(Vector3(wide, _long, wide)), from + whole * neck)
	_mouth(run, idle, a, delta)
	_kick(a, run, idle, up, two, whole, from, neck, stands)


# Its halves and the nerve between them.
func _mouth(run: float, idle: float, a: float, delta: float) -> void:
	var flap := run * flaps * maxf(sin(a * (2.0 if _hips.size() == 2 else 1.0) + 0.6), 0.0)
	var teeth := idle * 0.10 * maxf(sin(_t * 24.0), 0.0) * (1.0 if sin(_t * 1.1) > 0.35 else 0.0)   # (its teeth chatter now and then)
	if open < 0.05:
		_bit = false
	var gape := maxf(maxf(0.0 if _bit else open, 0.32 * _lies * absf(sin(_t * 9.0))), maxf(flap, teeth))
	_gape = gape
	if gape > 0.07:
		_shut = false
	elif not _shut and gape < 0.02:
		_shut = true
		_clacks_now(0.55 if teeth > flap else 1.0)
	right.rotation.z = -gape * WIDE
	left.rotation.z = gape * WIDE
	var lag := Vector2(_vel.x, _vel.z) * 0.02
	_sway = _sway.lerp(lag.limit_length(0.5), 1.0 - exp(-9.0 * delta))
	var out := smoothstep(0.25, 0.9, gape)
	nerve.transform = Transform3D(Basis.from_euler(Vector3(_sway.y - 0.35 * dive + 0.16 * out * sin(_t * 31.0), 0.0, -_sway.x + 0.22 * out * sin(_t * 23.0))) * Basis.from_scale(Vector3(1.0, 0.55 + 0.70 * out, 1.0)), Vector3(0, 0.06, 0))


# Its roots: they swing from its neck, kick in the air, and trail as it jumps.
func _kick(a: float, run: float, idle: float, up: bool, two: bool, whole: Basis, from: Vector3, neck: Vector3, stands: Basis) -> void:
	for i in _roots.size():
		var hip: Vector3 = _hips[i]
		var beat := a + (PI * i if two else (0.35 * i if i < 2 else 2.5))
		var swing := 0.95 * run * sin(beat)
		var short := 1.0 - 0.26 * run * maxf(cos(beat), 0.0)   # (drawn up as it comes forward)
		if up and _lies < 0.5:
			swing = lerpf(swing, -0.75 + 0.35 * i, 0.7)
		swing += rear * (0.45 if i < 2 else -0.5) - dive * (0.9 + 0.25 * sin(_t * 20.0 + i * 2.0)) - stagger * 0.5
		swing = lerpf(swing, 0.75 * sin(_t * 17.0 + i * 2.2), _lies)
		short -= 0.10 * idle * maxf(sin(_t * 1.7 + PI * i), 0.0)
		short -= 0.17 * _gape   # (out of its open mouth)
		var splay := signf(hip.x) * (0.10 + 0.16 * rear)
		var at := neck + stands * (hip - Vector3(0, 0.075 * _gape, 0)) * Vector3(1, 0.7, 1)
		_roots[i].transform = Transform3D(whole * Basis.from_euler(Vector3(swing, 0.0, splay)) * Basis.from_scale(Vector3(1.0, short, 1.0)), from + whole * at)


# Long as it flies, flat as it lands.
func _stretch(up: bool, delta: float) -> void:
	var want := 1.0
	if up and _lies < 0.5:
		want = clampf(1.0 + absf(_f.velocity.y) * 0.022, 1.0, 1.18) if _f.flight == null else 1.14
	elif _was_up:
		_long = 0.74
	_was_up = up
	want = lerpf(want, 0.86, rear)
	_long = lerpf(_long, want, 1.0 - exp(-13.0 * delta))


# How fast it goes, from where it was (whatever moved it).
func _measure(delta: float) -> void:
	var p := get_parent() as Node3D
	if delta <= 0.0 or p == null or Engine.is_editor_hint():
		return
	var at := global_position
	if _was == Vector3.INF or at.distance_squared_to(_was) > 16.0:   # (put somewhere else)
		_was = at
	var v := p.global_basis.inverse() * ((at - _was) / delta)
	_was = at
	v.y = 0.0
	_vel = _vel.lerp(v, 1.0 - exp(-16.0 * delta))
	speed = _vel.length()


# One more clack, if there's room for it among all of theirs, and you're near enough.
func _clacks_now(loud: float) -> void:
	if clack == null or clacks_heard <= 0.0:
		return
	var now := Fx.now()
	_clacks = minf(_clacks + maxf(now - _clacks_at, 0.0) * clacks_heard, 2.0)
	_clacks_at = now
	var cam := get_viewport().get_camera_3d()
	if _clacks < 1.0 or cam == null or cam.global_position.distance_to(global_position) > clacks_from:
		return
	_clacks -= 1.0
	Sfx.play_def(clack, global_position, loud, randf_range(0.78, 1.32) / scale.x)


# ---------------------------------------------------------------- dying

# It dies: from here on it's a dead body (made of its pieces as they are now). It cracks in half, the nerve hanging out. Each half keeps the roots under it.
func _breaks() -> void:
	is_broken = true
	set_physics_process(false)
	for i in _roots.size():
		_roots[i].reparent(left if _hips[i].x < 0.0 else right)
	_falls_open(deg_to_rad(breaks_open))


# Your fist sends it off whole, and your sword cuts it: it doesn't crack.
func _on_hit(hit: HitInfo, result: HitResult) -> void:
	if result.killed and (hit.throws != Vector3.ZERO or hit.cut != null):
		_falls_open(0.0)


func _falls_open(far: float) -> void:
	crown.basis = crown.basis.orthonormalized()
	right.rotation.z = -far
	left.rotation.z = far
	nerve.transform = Transform3D(Basis(Vector3.BACK, 0.25 * _side) * Basis.from_scale(Vector3(1.0, 1.1 if far > 0.0 else 0.55, 1.0)), Vector3(0, 0.06, 0))
