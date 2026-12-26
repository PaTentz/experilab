class_name WholeBody
extends Node3D
## All of him as he's seen from outside: the hunter from head to boots, with bones, in his own colour
## (scenes/player/body/whole_body.tscn). In the game he is ThirdPersonFigure, which is built on this and has the moves: you in
## third person, a friend online. Each frame it's told what he does (State), then it
## stands him: his legs step (WholeLegs), his trunk leans and turns, what he holds goes where that kind of thing is carried
## (CarryPose), and both arms reach for it: the hand closes on the grip and the elbow goes where the wrist stays straight.
## Two steps a frame, so a weapon's own animation can move its parts in between: stand(), then reach().
## Inside Figure everything is in his own space: metres, his feet at the origin, -Z the way he looks, his eyes at EYES.

const EYES := BodyLegs.EYES
const HALF := Vector3(0.0, 1.535, 0.0)       ## the middle between his shoulders, standing straight
const SHOULDER := Vector3(0.142, 0.0, 0.002)   ## from there to his right one
const PELVIS := Vector3(0.0, 0.985, 0.0)
const WAIST := Vector3(0.0, 1.16, 0.0)
const CHEST := Vector3(0.0, 1.30, 0.0)
const NECK := Vector3(0.0, 1.62, 0.0)
const STRIPS := Vector3(0.0, 1.56, 0.11)     ## where the long strips are sewn on his back
const STRIPS_TOP := Vector3(0.0, 1.06, 0.11)   ## ...and where that is in their mesh (player_coat.gdshader moves what's below his waist)
const SHRUG := 0.05                          ## how far a shoulder comes along when the arm is too short
const REACH := (BodyArm.UPPER + BodyArm.FORE) * 0.985
const SLANT := deg_to_rad(28.0)              ## how far slantwise a handle can lie in his fist
const EASE := Vector2(16.0, 26.0)              ## how far (degrees) a hand sits slantwise on a gun's grip, and turned round it, to spare the wrist
const PULL_IN := 0.26                        ## how far (m) he pulls a blade in when a stretched arm would break his wrist
const TRUNK := Vector2(0.155, 0.12)          ## half as wide and half as deep as his chest is: no arm goes through it
const ONE_HAND: CarryPose = preload("res://resources/player/carry/one_hand.tres")

## What he does now, as whoever moves him knows it.
class State:
	var velocity := Vector3.ZERO   ## (in the world, m/s)
	var pitch := 0.0               ## how far up he looks (radians)
	var on_floor := true
	var low := false
	var sliding := false
	var dash := 0.0                ## 0..1
	var wall := 0.0                ## running along a wall: 1 = it's on his right, -1 = on his left
	var lying := false             ## down or dead
	var crawls := false            ## ...and pulling himself along
	var crawl := 0.0               ## where in a pull he is (radians)
	var mantle := false
	var aim := 0.0                 ## 0..1: looking down the sights
	var guard := false
	var drinking := false
	var rope: Variant = null       ## where his hook is, in the world (Vector3), or null
	var act := ""                  ## the move he makes: "swing", "punch", "kick" (a shot)
	var act_t := 9.0               ## seconds into it
	var act_length := 0.25
	var swing: SwordSwing          ## (a slash of the sword) which one

@export_group("Where his hands are")
@export var idle_right := Vector3(0.22, -0.575, -0.02)   ## his right hand with nothing in it, from the middle between his shoulders
@export var idle_left := Vector3(-0.225, -0.565, -0.06)   ## his left hand with the hook's launcher in it
@export var launcher_hip := Vector3(-0.235, 0.93, 0.03)   ## the launcher at his left hip while that hand does something else
@export_range(0.3, 1.5, 0.01) var launcher_size := 0.62   ## how big the launcher is next to the one in your own view
@export var swing_out := Vector3(1.15, 1.0, 1.4)   ## how much further out his sword hand goes in a cut than in his own view (right, up, ahead)
@export_group("His lights")
@export_range(0.0, 20.0, 0.1) var eye_glow := 0.7      ## more and they burn out to white: then you can't tell whose they are
@export_range(0.0, 20.0, 0.1) var light_glow := 0.5
@export_range(0.0, 3.0, 0.01) var inside_glow := 0.12   ## how much light the inside of his coat gives by itself, so his colour shows in the dark
@export_range(0.0, 3.0, 0.01) var edge_glow := 0.12     ## ...and the torn ends of it and his outline, which you see from behind too

var size := 0.93         ## how big he is: his eyes are where the player's are
var legs := WholeLegs.new()
var bend_over := [0.0, 0.0]   ## (right, left) how many degrees each wrist is bent past what a wrist does
var launcher_there := 1.0   ## the launcher is that much of its size: it comes into his hand and goes (ThirdPersonFigure)
var falls_short := [0.0, 0.0]   ## ...and how many metres each hand is off what it holds
var colour := Color.WHITE

var _s := State.new()
var _carry: CarryPose = ONE_HAND
var _def: WeaponDef
var _model: WeaponModel
var _path: SwordPath
var _pelvis := Transform3D.IDENTITY
var _waist := Transform3D.IDENTITY
var _chest := Transform3D.IDENTITY
var _chest_in := Transform3D.IDENTITY   ## (the other way: into his chest's space)
var _head := Transform3D.IDENTITY
var _lean := Vector3.ZERO     ## his chest: how far it leans (x: back, z: to his left) and turns (y), radians
var _hips := Vector3.ZERO     ## ...and his hips
var _blow := Vector3.ZERO     ## the wind on his coat
var _aim := 0.0
var _fast := 0.0
var _guard := 0.0
var _hand_at := [Transform3D.IDENTITY, Transform3D.IDENTITY]   ## where each hand holds, last frame (it goes to a new thing, never jumps)
var _hand_from := [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _hand_k := [1.0, 1.0]
var _hand_for := [&"", &""]
var _swivel := [0.0, 0.0]
var _turn := [Vector3.ZERO, Vector3.ZERO]
var _slant := [0.0, 0.0]      ## how far slantwise the handle lies in each hand
var _clock := 0.0
var _fresh := true

@onready var figure: Node3D = $Figure
@onready var bones: Skeleton3D = $Figure/Bones
@onready var tails: GeometryInstance3D = $Figure/Tails
@onready var flaps: Array[GeometryInstance3D] = [$Figure/FlapR, $Figure/FlapL]
@onready var strips: GeometryInstance3D = $Figure/Strips
@onready var hands: Array[Node3D] = [$Figure/HandR, $Figure/HandL]
@onready var held: Node3D = $Figure/Held   ## what he holds hangs here
@onready var launcher: Node3D = $Figure/Launcher


func _ready() -> void:
	figure.scale = Vector3.ONE * size
	for g: GeometryInstance3D in [tails, flaps[0], flaps[1], strips]:
		g.extra_cull_margin = 1.5   # (the shader moves them)
	for n: Node in launcher.find_children("*", "GPUParticles3D", true, false):
		n.free()   # (its smoke is for your own view; and showing one that's never used waits for the picture, 3 to 5 ms at every throw)
	(launcher.get_node("Fist") as Node3D).visible = false   # (its own grey glove: his hand holds it)
	paint(colour)


## His lights, his eyes and the inside of his coat in this colour (on copies: the files stay red).
func paint(c: Color) -> void:
	colour = c
	if not is_node_ready():
		return
	var copies := {}
	for m: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or held.is_ancestor_of(m) or launcher.is_ancestor_of(m):
			continue
		for i in m.mesh.get_surface_count():
			var was := m.mesh.surface_get_material(i)
			if was == null:
				continue
			if not copies.has(was):
				copies[was] = _coloured(was, c)
			if copies[was] != was:
				m.set_surface_override_material(i, copies[was])


func _coloured(m: Material, c: Color) -> Material:
	var file := m.resource_path.get_file()
	if file == "ember.tres" or file == "eyes.tres":
		var glow := m.duplicate() as StandardMaterial3D
		glow.albedo_color = c * 0.1
		glow.emission = c
		glow.emission_energy_multiplier = eye_glow if file == "eyes.tres" else light_glow
		return glow
	if file == "cloth.tres":
		var cloth := m.duplicate() as ShaderMaterial
		var dark := clampf(0.13 / maxf(c.get_luminance(), 0.01), 0.18, 0.55)   # (as dark as his red, whatever the colour)
		cloth.set_shader_parameter(&"lining", Color(c.r * dark, c.g * dark, c.b * dark))
		cloth.set_shader_parameter(&"light", c)
		cloth.set_shader_parameter(&"inside_light", inside_glow)
		cloth.set_shader_parameter(&"edge_light", edge_glow)
		cloth.set_shader_parameter(&"lining_b", Color(c.r * dark * 0.35, c.g * dark * 0.35, c.b * dark * 0.35))
		return cloth
	return m


## What he holds from now on: its file and its model, already under `held` (null: nothing).
func hold(def: WeaponDef, model: WeaponModel) -> void:
	_def = def if model != null else null
	_model = model
	_carry = def.carry_now() if _def != null else ONE_HAND
	_new_in_hand = true
	_path = null
	if _def != null and _def.blade != null:
		_path = SwordPath.new()
		_path.st = _def.blade
		_path.blade_len = (model as SwordModel).length if model is SwordModel else SwordModel.LENGTH


## A slash of the sword he holds, for State.swing: a cut of the combo, or a move's ("dash", "sweep", "grapple").
func slash(step: int, move := "", steer := Vector3.ZERO) -> SwordSwing:
	if _path == null:
		return null
	var s := SwordSwing.new(_path, move, step)
	s.length = _path.st.swing_time
	if move == "" and steer.length() > 0.1:
		s.steered = true
		s.steer = steer
	return s


# ---------------------------------------------------------------- first: how he stands and where the weapon is

func stand(s: State, delta: float) -> void:
	_s = s
	_delta = delta
	_clock += delta
	var going := global_basis.orthonormalized().inverse() * s.velocity / size
	legs.move(going, s, delta)
	_aim = _near(_aim, s.aim, 14.0, delta)
	_fast = _near(_fast, smoothstep(5.0, 14.0, Vector2(going.x, going.z).length()) * (1.0 if s.on_floor or s.wall != 0.0 else 0.4), 8.0, delta)
	_guard = move_toward(_guard, 1.0 if s.guard else 0.0, delta / 0.10) if not _fresh else (1.0 if s.guard else 0.0)
	_trunk(going, delta)
	_coat(going, delta)
	_legs()
	_weapon()


func _near(from: float, to: float, rate: float, delta: float) -> float:
	return to if _fresh else lerpf(from, to, 1.0 - exp(-rate * delta))


func _trunk(going: Vector3, delta: float) -> void:
	var s := _s
	var ahead := clampf(-going.z / 14.0, -1.0, 1.0)
	var across := clampf(going.x / 14.0, -1.0, 1.0)
	var way := Vector3(going.x, 0.0, going.z).normalized()
	var chest := Vector3(-0.05 - 0.26 * ahead, -deg_to_rad(_carry.chest_turn), -0.16 * across)
	var hips := Vector3(-0.02 - 0.12 * ahead, legs.turn, -0.08 * across)
	if s.lying:
		chest = Vector3(0.26, 0.12 * sin(s.crawl), 0.0)
		hips = Vector3(0.0, -0.10 * sin(s.crawl), 0.0)
	elif s.sliding:
		chest = Vector3(0.52, chest.y * 0.6, 0.10)
		hips = Vector3(0.80, legs.turn, 0.12)
	elif s.low:
		chest = Vector3(-0.42, chest.y, chest.z)
		hips = Vector3(-0.30, legs.turn, hips.z)
	elif not s.on_floor and s.wall == 0.0:
		chest.x += 0.08 * clampf(going.y / 9.0, -1.0, 1.0) - 0.06
	if s.dash > 0.02 and not s.lying:   # (all of him goes the way he dashes)
		chest += Vector3(0.38 * way.z, 0.0, -0.38 * way.x) * s.dash
		hips += Vector3(0.26 * way.z, 0.0, -0.26 * way.x) * s.dash
	if s.wall != 0.0:   # (his feet on the wall, the rest of him away from it)
		chest.z += 0.20 * s.wall
		hips.z += 0.42 * s.wall
	if not s.lying:
		chest.x += s.pitch * (0.32 if s.pitch < 0.0 else 0.42)
	if s.act == "swing" and s.act_t < s.act_length and _path != null and s.swing != null:   # his chest goes along with a cut
		var side := _path.plane(s.swing).side.x
		chest.y += lerpf(-0.45, 0.55, smoothstep(0.0, 0.5, s.act_t / s.act_length)) * side * (1.0 - smoothstep(0.6, 1.0, s.act_t / s.act_length))
	elif s.act == "punch" and s.act_t < s.act_length:
		chest.y = maxf(chest.y - 0.55 * sin(PI * clampf(s.act_t / s.act_length, 0.0, 1.0)), minf(chest.y, -0.75))
	if _guard > 0.0 and _path != null:
		chest.y = lerpf(chest.y, 0.25, _guard)
	var k := 1.0 if _fresh else 1.0 - exp(-(26.0 if s.act_t < s.act_length else 13.0) * delta)
	_lean = _lean.lerp(chest, k)
	_hips = _hips.lerp(hips, k)
	var bp := _leaning(_hips)
	var bc := _leaning(_lean)
	_pelvis = Transform3D(bp, legs.hip)
	_waist = Transform3D(bp.slerp(bc, 0.5), _pelvis * (WAIST - PELVIS))
	var breath := sin(_clock * 1.7) * 0.004
	_chest = Transform3D(bc, _waist * (CHEST - WAIST) + Vector3(0.0, breath, 0.0))
	var look := Basis(Vector3.RIGHT, clampf(s.pitch * 0.9, -1.1, 0.62))   # (further up his head would go through his collar; his eyes do the rest)
	if s.lying:
		look = Basis(Vector3.RIGHT, 1.1)   # (his face off the floor, looking ahead)
	elif s.drinking:
		look = look * Basis(Vector3.RIGHT, 0.35)
	_head = Transform3D(bc.slerp(look, 0.97), _chest * (NECK - CHEST))
	_chest_in = _chest.affine_inverse()
	_bone(0, _pelvis, PELVIS)
	_bone(1, _waist, WAIST)
	_bone(2, _chest, CHEST)
	_bone(3, _head, NECK)


## Leaned back by x and to his left by z, seen the way he looks, whichever way (y) the part itself is turned.
static func _leaning(a: Vector3) -> Basis:
	return Basis.from_euler(Vector3(a.x, 0.0, a.z)) * Basis(Vector3.UP, a.y)


## A bone whose part of the mesh was made standing in him, round `made_at`.
func _bone(i: int, at: Transform3D, made_at: Vector3) -> void:
	_put(i, Transform3D(at.basis, at.origin - at.basis * made_at))


func _put(i: int, at: Transform3D) -> void:
	_put_turned(i, at.basis.get_rotation_quaternion())
	bones.set_bone_pose_position(OTHER_BONE[i] if mirrored else i, at.origin * OTHER_SIDE if mirrored else at.origin)


func _put_turned(i: int, q: Quaternion) -> void:
	bones.set_bone_pose_rotation(OTHER_BONE[i] if mirrored else i, other_turn(q) if mirrored else q)


## Where that bone was put, and how it was turned.
func _bone_at(i: int) -> Vector3:
	return bones.get_bone_pose_position(OTHER_BONE[i]) * OTHER_SIDE if mirrored else bones.get_bone_pose_position(i)


func _bone_turned(i: int) -> Quaternion:
	return other_turn(bones.get_bone_pose_rotation(OTHER_BONE[i])) if mirrored else bones.get_bone_pose_rotation(i)


# ---------------------------------------------------------------- turned round left for right

# Everything he does is made for the weapon in his right hand. With it in his left one he does the very same in a mirror (as your own sword does: SwordView):
# this node is turned over, so all that's worked out in his own space comes out the other way round. Only what you see of him is turned back, or his armour,
# his hair and his hands would change sides too: each limb gets the place of the one across from it.
const OTHER_SIDE := Vector3(-1.0, 1.0, 1.0)
const OTHER_BONE: Array[int] = [0, 1, 2, 3, 6, 7, 4, 5, 12, 13, 14, 15, 8, 9, 10, 11]
var mirrored := false       ## his weapon is in his left hand: in here "right" and "left" mean the other one


static func other_turn(q: Quaternion) -> Quaternion:
	return Quaternion(q.x, -q.y, -q.z, q.w)


static func other_place(at: Transform3D) -> Transform3D:
	return MirroredMesh.MIRROR * at * MirroredMesh.MIRROR


## He faces that way (radians, as a yaw).
func turns_to(yaw: float) -> void:
	basis = Basis(Vector3.UP, yaw) * MirroredMesh.MIRROR.basis if mirrored else Basis(Vector3.UP, yaw)


## What whoever moves him says of a side, or of turning (+ = to his left), as he has it in here.
func sided(v: float) -> float:
	return -v if mirrored else v


## His weapon goes to the other hand. He stays as he stands just now, and goes on from there.
func turn_round(on: bool) -> void:
	if on == mirrored:
		return
	mirrored = on
	basis *= MirroredMesh.MIRROR.basis
	bones.transform = MirroredMesh.MIRROR if on else Transform3D.IDENTITY
	_other_way_round()


## All that he remembers of how he stands, the other way round.
func _other_way_round() -> void:
	var turn := Vector3(1.0, -1.0, -1.0)
	_lean *= turn
	_hips *= turn
	_blow *= OTHER_SIDE
	legs.turn = -legs.turn
	legs.hip *= OTHER_SIDE
	_pelvis = other_place(_pelvis)
	_waist = other_place(_waist)
	_chest = other_place(_chest)
	_chest_in = _chest.affine_inverse()
	_head = other_place(_head)
	_hand_at = [other_place(_hand_at[1]), other_place(_hand_at[0])]
	_hand_from = [other_place(_hand_from[1]), other_place(_hand_from[0])]
	_turn = [(_turn[1] as Vector3) * OTHER_SIDE, (_turn[0] as Vector3) * OTHER_SIDE]
	_swivel = [-(_swivel[1] as float), -(_swivel[0] as float)]
	for two: Array in [_hand_k, _hand_for, _slant, bend_over, falls_short]:
		two.reverse()
	_pull = 0.0
	_new_in_hand = true
	held.position = (_hand_at[0] as Transform3D).origin   # (it comes up out of the hand it's in now)


func _coat(going: Vector3, delta: float) -> void:
	var breeze := Vector3(0.05 * sin(_clock * 0.9), 0.0, 0.10 + 0.05 * sin(_clock * 1.3))
	var want := (-going * 0.11).limit_length(2.4) + breeze
	if _s.lying:
		want = Vector3(0.0, 0.0, 0.0)
	_blow = want if _fresh else _blow.lerp(want, 1.0 - exp(-9.0 * delta))
	var hang := Transform3D(Basis(Vector3.UP, legs.turn * 0.5), Vector3.ZERO)
	if _s.lying:   # (it lies along him)
		hang = Transform3D.IDENTITY
	hang.origin = _pelvis.origin - hang.basis * PELVIS
	var floor_at := -hang.origin.y + 0.01 if _s.on_floor and not _s.lying else -1000.0
	var blow := hang.basis.inverse() * _blow
	tails.transform = hang
	tails.set_instance_shader_parameter(&"blow", blow)
	tails.set_instance_shader_parameter(&"ground", floor_at)
	for f in flaps:
		f.transform = hang
		f.set_instance_shader_parameter(&"blow", Vector3(blow.x * 0.15, maxf(blow.y, 0.0) * 0.5, -maxf(blow.y, 0.0) * 0.3))
		f.set_instance_shader_parameter(&"ground", floor_at)
	var up := _chest.basis if _s.lying else Basis(Vector3.UP, _lean.y)
	strips.transform = Transform3D(up, _chest * (STRIPS - CHEST) - up * STRIPS_TOP)
	strips.set_instance_shader_parameter(&"blow", up.inverse() * _blow)
	strips.set_instance_shader_parameter(&"ground", -strips.position.y + 0.01 if _s.on_floor and not _s.lying else -1000.0)


func _legs() -> void:
	var yaw := Basis(Vector3.UP, legs.turn)
	for i in 2:
		var g: float = [1.0, -1.0][i]
		var top := _pelvis * Vector3(g * BodyLegs.HIP_WIDE, 0.0, 0.0)
		var ankle := yaw * ((legs.foot[i] as Vector3) + Vector3(0.0, BodyLegs.ANKLE, 0.0))
		ankle = top + (ankle - top).limit_length(WholeLegs.REACH * 0.995)
		var way := yaw * Vector3(legs.knee.x * (1.0 if i == 0 or _s.lying else 0.0) * (g if _s.lying else 1.0) + g * 0.12, legs.knee.y, legs.knee.z)
		var kn := BodyArm.bent(top, ankle, BodyLegs.THIGH, BodyLegs.SHIN, way)
		var bulge := kn - (top + ankle) * 0.5
		if bulge.length() < 0.01:
			bulge = way
		var b := 8 + i * 4
		_put(b, BodyArm.limb(top, kn, bulge, 1.0))
		_put(b + 1, BodyArm.limb(kn, ankle, bulge, 1.0))
		var foot := yaw * Basis(Vector3.UP, -g * 0.16) * Basis(Vector3.RIGHT, legs.toe[i])
		var leg := (kn - ankle).normalized()
		var off := foot.y.angle_to(leg)
		if off > 0.6:   # (never bent further from the shin than an ankle goes)
			foot = Basis(foot.y.cross(leg).normalized(), off - 0.6) * foot
		_put(b + 2, Transform3D(foot, ankle))
		_put(b + 3, Transform3D(Basis(Quaternion(foot.y, leg)) * foot, ankle))   # (its shaft stays round his shin)
		flaps[i].set_instance_shader_parameter(&"leg", (flaps[i].basis.inverse() * (kn - top)).normalized())


## Where the middle between his shoulders is now.
func _half() -> Vector3:
	return _chest * (HALF - CHEST)


func _look() -> Basis:
	return Basis(Vector3.RIGHT, _s.pitch)


func _weapon() -> void:
	held.visible = _model != null
	if not held.visible:
		return
	if _s.lying:   # flat on the floor in his right hand: a gun on its side pointing ahead, a blade out to his right
		var b := Basis(Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, -1.0, 0.0))
		if not _carry.aims:
			b = Basis(Vector3(0.5, -0.86, 0.0), Vector3(0.86, 0.5, 0.0), Vector3(0.0, 0.0, 1.0))
		held.transform = Transform3D(b, _crawl_at(0))
		return
	if not _carry.aims:
		held.transform = _blade()
		held.position += _pulled_in(held.transform)
		return
	held.transform = _gun()


## A gun: out ahead of him, pointing where he looks.
func _gun() -> Transform3D:
	var c := _carry
	var at := c.grip.lerp(c.grip_fast, _fast).lerp(c.grip_aimed, _aim)
	at += Vector3(0.03, 0.02, -0.06) * clampf((_hips.x - 0.1) / 0.7, 0.0, 1.0)   # (leaning back in a slide: further out, his arm stays clear of his chest)
	var look := _look()
	var tilt := 0.0
	if _s.act == "punch" and _s.act_t < _s.act_length:   # it makes way for the fist: back, down, its muzzle up
		var k := sin(PI * pow(clampf(_s.act_t / _s.act_length, 0.0, 1.0), 0.7))
		at += Vector3(0.05, -0.12, 0.14) * k
		tilt = 0.55 * k
	if _s.act == "kick" and _s.act_t < _s.act_length:   # a shot pushes it back and up, then it settles
		var k := 1.0 - _s.act_t / _s.act_length
		at.z += c.kick * k * k
		tilt += deg_to_rad(c.kick_up) * k * k
	var pocket := Vector3(at.x, minf(at.y, 0.0) * 0.6, -0.12 * maxf(-_s.pitch, 0.0))   # (it swings up and down round his shoulder, not through his belly)
	return Transform3D(look * Basis(Vector3.RIGHT, tilt), _half() + pocket + look * (at - Vector3(pocket.x, pocket.y, 0.0)))


# ---------------------------------------------------------------- a blade: at rest, in a cut, in the guard

const LOW_AHEAD := Vector3(0.55, -0.50, -0.65)   ## back from a cut it comes round low in front of him, never through him
const OVER := Vector3(0.45, 0.75, -0.45)         ## into the guard it comes up over his right side

func _blade() -> Transform3D:
	var c := _carry
	var rest := Transform3D(BladePose.edge_on(c.points.lerp(c.points_fast, _fast), c.edge), _half() + c.grip.lerp(c.grip_fast, _fast) + Vector3(absf(_hips.z) * 0.28, 0.0, 0.0))   # (leaning, his hip comes out: the handle stays clear of it)
	var out := rest
	if _path == null:
		return out
	if _guard > 0.0:
		var g := _his(_path.guard(0))
		var mid := Transform3D(BladePose.edge_on(OVER, Vector3.FORWARD), rest.origin.lerp(g.origin, 0.6))
		out = _by_way_of(rest, mid, g, smoothstep(0.0, 1.0, _guard))
	if _s.act != "swing" or _s.swing == null or _s.act_t >= _s.act_length:
		_swing_from = out
		return out
	var s := _s.swing
	var t := _s.act_t
	s.time = t
	if t < s.cuts_till():
		return _swing_from.interpolate_with(_with_arm(_his(_path.pose(s, s.along()))), smoothstep(0.0, 0.035, t))
	var past := t - s.cuts_till()
	var end := _with_arm(_his(_path.pose(s, 1.0 + _path.follow_through() * (1.0 - exp(-past * 18.0)))))
	_swing_from = end
	var back := Transform3D(BladePose.edge_on(LOW_AHEAD, Vector3(0.0, -0.4, -1.0)), _half() + Vector3(0.24, -0.36, -0.30))
	var k := smoothstep(0.0, 1.0, clampf((past - 0.05) / maxf(_s.act_length - s.cuts_till() - 0.05, 0.05), 0.0, 1.0))
	_swing_from = _by_way_of(end, back, out, k)
	return _swing_from

var _swing_from := Transform3D.IDENTITY   ## where the blade was before this cut


## A pose of the blade from his own view, as he stands here.
func _his(p: BladePose) -> Transform3D:
	var look := _look()
	var st := _path.st
	var hand := p.hand + Vector3(st.view_right, -st.view_down, -st.view_forward)
	var eye := _half() + Vector3(0.0, EYES - HALF.y, -0.03)
	return Transform3D(look * BladePose.edge_on(p.dir, p.edge), eye + look * (hand * swing_out))


## In a cut his whole arm goes with the blade: its hand is low where the blade points down, higher where it points up.
static func _with_arm(at: Transform3D) -> Transform3D:
	var up := at.basis.y.y
	at.origin.y += 0.30 * minf(up, 0.0) + 0.06 * maxf(up, 0.0)
	return at


## From `a` to `b`, curving past `mid`.
static func _by_way_of(a: Transform3D, mid: Transform3D, b: Transform3D, k: float) -> Transform3D:
	return a.interpolate_with(mid, k).interpolate_with(mid.interpolate_with(b, k), k)


## A blade that points where his forearm points can't be held by a stretched arm: his hand comes in toward his shoulder
## until his elbow is bent enough for his wrist.
func _pulled_in(at: Transform3D) -> Vector3:
	var h := _model.friend_hand(false) as HandHold
	if h == null or (_s.act != "swing" and _guard <= 0.0):
		_pull = _near(_pull, 0.0, 12.0, _delta)
		return Vector3.ZERO if _pull < 0.001 else (_shoulder(0) - at.origin).normalized() * _pull
	var along := at.basis.y.normalized()   # (the blade)
	var from := _shoulder(0)
	var to := from - at.origin
	var best := 0.0
	var least := INF
	for n in 8:
		var p := PULL_IN * n / 7.0
		if to.length() - p < 0.16 or p * 1.2 >= least:   # (further in can't be better any more)
			break
		var hand := at.origin + to.normalized() * p
		var cost := p * 1.2 + maxf(hand.distance_to(from) - REACH, 0.0) * 8.0 + maxf(_best_elbow(0, from, hand, _carry.elbow_right, func(e: Vector3) -> float: return _past_fist(e, along)).y, 0.0) * 5.0
		if cost < least:
			least = cost
			best = p
	_pull = _near(_pull, best, _quick(), _delta)
	return to.normalized() * _pull

var _pull := 0.0
var _delta := 0.016


# ---------------------------------------------------------------- then: his hands go to it

func reach(delta: float) -> void:
	_right(delta)
	_left(maxf(delta, _catches_up))
	_catches_up = 0.0
	_fresh = false


func _right(delta: float) -> void:
	var half := _half()
	if _s.lying and not held.visible:
		_crawling(0, delta)
		return
	if held.visible:
		var way := ON_ELBOWS if _s.lying else _carry.elbow_right
		var h := _model.friend_hand(false)
		var at := _in_figure(h.global_transform)
		if h is HandHold:
			var pose := (h as HandHold).pose
			var what := &"held"
			if _path != null and _path.st.hand_grip == BladeStats.HandGrip.REVERSE:
				if _path.st.guard_look == BladeStats.GuardLook.SPIN and _guard > 0.5:   # (that guard is held with the thumb by the blade)
					what = &"guard"
				else:
					at.basis = at.basis * Basis(Vector3.UP, PI)
				if _hand_for[0] != what and _hand_for[0] in [&"held", &"guard"] or _hand_k[0] < 0.7:
					pose = _regrips(pose)   # (it lets go to take it the other way round)
			_arm(0, at, pose, (h as HandHold).turns, way, what, delta)
		else:   # (a model with only a "Grip": its handle runs up and down, his wrist behind it)
			_arm(0, Transform3D(at.basis * GRIP, at.origin), &"round", false, way, &"held", delta)
		if falls_short[0] > 0.0:   # (what he can't reach comes to his hand)
			held.position -= _short_by
		return
	var swing := sin(legs.stride * TAU) * 0.16 * _fast
	_arm(0, Transform3D(HANGING, half + idle_right + Vector3(0.0, 0.0, swing)), &"open", false, Vector3(0.45, -0.3, 1.0), &"idle", delta)

## The shape of his sword hand while it takes the handle the other way round.
func _regrips(_pose: StringName) -> StringName:
	return &"open"


const GRIP := Basis(Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0))
const HANGING := Basis(Vector3(0.0, -0.25, -0.97), Vector3(0.0, 0.97, -0.25), Vector3(1.0, 0.0, 0.0))   ## an arm hanging down: thumb ahead, wrist above the hand


var _catches_up := 0.0        ## seconds his left arm goes on while the game is frozen (ThirdPersonFigure._gets_there)
const FIST_LANDS := 0.045     ## seconds into a punch: his fist is in them
const FIST_THROUGH := 0.17    ## ... it has gone on through them, and comes back


## How far his fist has gone on through what it hit (0..1).
static func fist_goes_on(s: State) -> float:
	return 1.0 - pow(1.0 - clampf((s.act_t - FIST_LANDS) / (FIST_THROUGH - FIST_LANDS), 0.0, 1.0), 2.0)


func _left(delta: float) -> void:
	var s := _s
	var half := _half()
	var look := _look()
	var busy := s.act_t < s.act_length
	if s.lying:
		_hang_launcher()
		_crawling(1, delta)
		return
	if s.act == "punch" and busy:   # straight out ahead, the fist turning over as it goes; on through what it hits, across him, and back low
		_hang_launcher()
		var into := 1.0 - pow(1.0 - clampf(s.act_t / FIST_LANDS, 0.0, 1.0), 2.0)
		var on := fist_goes_on(s)
		var back := smoothstep(FIST_THROUGH, s.act_length, s.act_t)
		var fwd := look * Vector3(lerpf(0.10, 0.50, on), -0.12 * on, -1.0).normalized()
		var thumb := Vector3.UP.rotated(fwd, -lerpf(0.1, 1.2, into) - 0.5 * on)
		thumb = (thumb - fwd * thumb.dot(fwd)).normalized()
		var fist := half + look * Vector3(-0.13, -0.16, -0.24).lerp(Vector3(-0.06, 0.0, -0.70), into).lerp(Vector3(0.14, -0.09, -0.64), on).lerp(Vector3(-0.20, -0.32, -0.30), back)
		_arm(1, Transform3D(Basis(thumb, -fwd, thumb.cross(-fwd)), fist), &"fist", false, Vector3(-0.8, -0.6, 0.3), &"punch", delta)
		return
	if s.rope is Vector3:   # the launcher held out at the hook
		var to := (figure.global_transform.affine_inverse() * (s.rope as Vector3)) - (half + Vector3(-0.142, 0.0, 0.0))
		var way := to.normalized() if to.length() > 0.1 else Vector3.FORWARD
		var b := Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.97 else Vector3.BACK)
		_hold_launcher(Transform3D(b, half + Vector3(-0.142, 0.0, 0.0) + way * 0.60 + b.y * -0.03), delta)
		return
	if s.mantle:   # his hand flat on the ledge
		_hang_launcher()
		_arm(1, Transform3D(Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, -0.75, 0.66), Vector3(0.0, 0.66, 0.75)).orthonormalized(), half + Vector3(-0.16, 0.22, -0.40)), &"open", false, Vector3(-0.9, -0.5, 0.0), &"ledge", delta)
		return
	if s.drinking:
		_hang_launcher()
		_arm(1, Transform3D(Basis(Vector3(0.0, -0.35, 0.94).normalized(), Vector3(-0.8, -0.56, -0.21).normalized(), Vector3(0.6, -0.75, -0.28)).orthonormalized(), half + Vector3(-0.05, 0.10, -0.19)), &"round", true, Vector3(-0.8, -0.7, -0.2), &"drink", delta)
		return
	if held.visible:
		var h := _model.friend_hand(true) as HandHold
		if h != null and h.is_visible_in_tree():
			_hang_launcher()
			_arm(1, _in_figure(h.global_transform), h.pose, h.turns, _carry.elbow_left, &"held", delta)
			return
	var swing := -sin(legs.stride * TAU) * 0.17 * _fast if s.on_floor else 0.0
	var at := idle_left + Vector3(-0.05 * _fast, 0.10 * _fast, swing - 0.02)
	_hold_launcher(Transform3D(Basis(Vector3.RIGHT, -0.75 + 0.2 * _fast), half + at), delta)


## Down: one arm after the other pulls him along. Nothing to pull: they lie ahead of him.
func _crawling(i: int, delta: float) -> void:
	var g: float = [1.0, -1.0][i]
	var y := Vector3(g * 0.25, -1.0, 0.10).normalized()
	var x := Vector3(-g, 0.0, 0.0)
	x = (x - y * x.dot(y)).normalized()
	_arm(i, Transform3D(Basis(x, y, x.cross(y)), _crawl_at(i)), &"open", false, ON_ELBOWS * Vector3(g, 1.0, 1.0), &"crawl", delta)


## Where that hand is: on the floor in front of him, one ahead of the other as he pulls himself on.
func _crawl_at(i: int) -> Vector3:
	var g: float = [1.0, -1.0][i]
	var pull := sin(_s.crawl) * g if _s.crawls else 0.0
	var half := _half()
	return Vector3(half.x + g * (0.24 - 0.03 * pull), half.y + 0.26 + 0.13 * pull, FLOOR_LYING)

const ON_ELBOWS := Vector3(1.0, -0.45, -0.35)

const FLOOR_LYING := -0.20   ## where the floor is ahead of him while he lies (whoever moves him lays him down: RemotePlayer)


## (`empty`: it isn't there, only the hand that would hold it, in this shape.)
func _hold_launcher(at: Transform3D, delta: float, empty := &"") -> void:
	var h := launcher.get_node("Hand") as HandHold
	var b := at.basis.scaled_local(Vector3.ONE * launcher_size * launcher_there)
	launcher.transform = Transform3D(b, at.origin - b * h.position)
	var grip := launcher.transform * h.transform
	_arm(1, grip, empty if empty != &"" else h.pose if h.pose != &"gun" else &"round", h.turns, Vector3(-0.45, -0.3, 1.0), &"launcher", delta)
	launcher.position += (_hand_at[1] as Transform3D).origin - grip.origin   # (it's in his hand all the way there)


func _hang_launcher() -> void:
	var b := _pelvis.basis * Basis(Vector3.RIGHT, -PI * 0.5 + 0.15)
	launcher.transform = Transform3D(b.scaled_local(Vector3.ONE * launcher_size * launcher_there), _pelvis * (launcher_hip - PELVIS))


func _in_figure(at: Transform3D) -> Transform3D:
	return (figure.global_transform.affine_inverse() * at).orthonormalized()


## An arm (0 right, 1 left) to a grip (his own space; x = thumb side, y = toward the wrist) with the hand in `pose`.
## `turns`: the hand may turn round x. `way`: where the elbow would like to be. `what`: what he does with it; when that
## changes the hand goes there, it doesn't jump.
func _arm(i: int, grip: Transform3D, pose: StringName, turns: bool, way: Vector3, what: StringName, delta: float) -> void:
	var takes_round := stays_on and i == 0 and what in [&"held", &"guard"]
	if _hand_for[i] != what:
		if takes_round and not _new_in_hand and _hand_for[i] in [&"held", &"guard"]:
			_other_way = wrapf(_other_way + PI, -PI, PI)
		_hand_for[i] = what
		_hand_from[i] = _hand_at[i]
		_hand_k[i] = 1.0 if _fresh else 0.0
	if i == 0:
		if _new_in_hand or _fresh:   # (another weapon, or he was put here: he has it the right way round)
			_other_way = 0.0
		_new_in_hand = false
	_hand_k[i] = minf(_hand_k[i] + delta / (0.05 if what == &"punch" else 0.12), 1.0)
	var hand := _shown_hand(i, pose)
	var left := i == 1
	var from := _shoulder(i)
	var x := grip.basis.x.normalized()
	var y := (grip.basis.y - x * grip.basis.y.dot(x)).normalized()
	var slant := 0.0
	var eases := not turns and what == &"held" and pose == &"round"
	if turns:   # his hand goes round the handle until his wrist is behind it, seen from his elbow
		var was: Vector3 = _turn[i] - x * (_turn[i] as Vector3).dot(x)
		var back: float = (hand.get_node("Grip") as Node3D).position.length()
		var wrist_at := grip.origin + (was.normalized() if was.length() > 0.05 else y) * back
		var found := _best_elbow(i, from, wrist_at, way, func(e: Vector3) -> float: return _past_fist(e, x), _swivel[i])
		_swivel[i] = found.x if _fresh else lerpf(_swivel[i], found.x, 1.0 - exp(-_quick() * delta))
		var to := _elbow_at(from, wrist_at, way, _swivel[i]) - wrist_at
		var flat := to - x * to.dot(x)
		var sure := clampf(flat.length() / maxf(to.length(), 0.001) * 3.0, 0.0, 1.0)   # (the handle points at the elbow: any way round would do, so it stays as it was)
		y = flat.normalized() if flat.length() > 0.001 else y
		if was.length() > 0.05 and was.normalized().dot(y) > -0.999 and not _fresh:
			y = was.normalized().slerp(y, (1.0 - exp(-maxf(_quick(), 60.0) * delta)) * sure)
		y = (y - x * y.dot(x)).normalized()
		_turn[i] = y
		slant = atan2(to.dot(x), to.dot(y))
		slant = signf(slant) * clampf(absf(slant) - deg_to_rad(BodyArm.SIDEWAYS) * 0.6, 0.0, SLANT)   # (what his wrist does by itself needs no slant)
		_slant[i] = _near(_slant[i], slant, maxf(_quick(), 40.0), delta)
		var z := x.cross(y)
		x = x.rotated(z, -_slant[i])
		y = y.rotated(z, -_slant[i])
	elif eases:   # his hand sits on the grip a little turned and slanted toward his elbow
		var straight := Basis(x, y, x.cross(y))
		var wrist_at := grip.origin + y * (hand.get_node("Grip") as Node3D).position.length()
		var found := _best_elbow(i, from, wrist_at, way, func(e: Vector3) -> float: return _past_wrist(e, straight, EASE), _swivel[i])
		_swivel[i] = found.x if _fresh else lerpf(_swivel[i], found.x, 1.0 - exp(-_quick() * delta))
		var to := (_elbow_at(from, wrist_at, way, _swivel[i]) - wrist_at) * straight
		var up := clampf(atan2(to.x, maxf(to.y, 0.0)) * EASE.x / (EASE.x + BodyArm.SIDEWAYS), -deg_to_rad(EASE.x), deg_to_rad(EASE.x))
		var over := clampf(atan2(to.z, maxf(to.y, 0.0)) * EASE.y / (EASE.y + BodyArm.FORWARD), -deg_to_rad(EASE.y), deg_to_rad(EASE.y))
		var eased := straight * Basis(Vector3.RIGHT, over) * Basis(Vector3.BACK, -up)
		x = eased.x
		y = eased.y
	var hx := -x if left else x
	var at := Transform3D(Basis(hx, y, hx.cross(y)), grip.origin)
	if takes_round and _other_way != 0.0:   # (it turns round on the handle, never off it)
		_other_way = move_toward(_other_way, 0.0, PI * delta / 0.12)
		at.basis *= Basis(Vector3.UP, PI * smoothstep(0.0, PI, absf(_other_way)) * signf(_other_way))
	elif _hand_k[i] < 1.0:
		at = (_hand_from[i] as Transform3D).interpolate_with(at, smoothstep(0.0, 1.0, _hand_k[i]))
	if takes_round:
		at.origin = grip.origin
	at = _settled(i, at, what, delta)
	_hand_at[i] = at
	var wrist := at.origin - at.basis * (hand.get_node("Grip") as Node3D).position
	# The shoulder comes along a little; what's still too far the hand doesn't reach.
	var far := wrist.distance_to(from)
	if far > REACH:
		from += (wrist - from) / far * minf(far - REACH, SHRUG)
	far = wrist.distance_to(from)
	_short_by = Vector3.ZERO
	if far > REACH:
		var to := from + (wrist - from) / far * REACH
		_short_by = wrist - to
		wrist = to
	falls_short[i] = _short_by.length()
	hand.transform = Transform3D(at.basis, wrist)
	var el: Vector3
	if turns or eases:
		el = _elbow_at(from, wrist, way, _swivel[i])
	else:
		var there := at.basis
		var found := _best_elbow(i, from, wrist, way, func(e: Vector3) -> float: return _past_wrist(e, there), _swivel[i])
		_swivel[i] = found.x if _fresh else lerpf(_swivel[i], found.x, 1.0 - exp(-_quick() * delta))
		el = _elbow_at(from, wrist, way, _swivel[i])
	bend_over[i] = rad_to_deg(maxf(_past_wrist(el - wrist, at.basis), 0.0))
	var bend := el - (wrist + from) * 0.5
	if bend.length() < 0.01:
		bend = way
	_put(4 + i * 2, BodyArm.limb(from, el, bend, 1.0))
	_put(5 + i * 2, BodyArm.limb(el, wrist, at.basis.z, 1.0))


## Where a hand goes, before his arm goes after it (KeresFigure: no hand turns over in one picture).
func _settled(_i: int, at: Transform3D, _what: StringName, _seconds: float) -> Transform3D:
	return at

var _short_by := Vector3.ZERO
var stays_on := false         ## his sword hand never leaves the handle: taking it the other way round, it goes round on it (KeresFigure)
var _other_way := 0.0         ## ...how far (radians) it still has to go round
var _new_in_hand := true      ## he has just been given what he holds


func _shoulder(i: int) -> Vector3:
	return _chest * (HALF - CHEST + SHOULDER * Vector3(1.0 if i == 0 else -1.0, 1.0, 1.0))


func _shown_hand(i: int, pose: StringName) -> Node3D:
	var now: Node3D = _shown[i][1]
	if now != null and _shown[i][0] == pose:
		return now
	var out: Node3D
	for h: Node3D in hands[i].get_children():
		h.visible = StringName(String(h.name).to_snake_case()) == pose
		if h.visible:
			out = h
	if out == null:
		out = hands[i].get_child(0)
		out.visible = true
	_shown[i] = [pose, out]
	return out

var _shown := [[&"", null], [&"", null]]   ## for each hand, the shape it's in now: [its name, it]


## How fast his elbows move to a better place (a cut is over in a blink).
func _quick() -> float:
	return 150.0 if _s.act_t < _s.act_length else 22.0


const CLOSER: Array[float] = [-0.26, 0.26, -0.13, 0.13]


## The elbow: round the line from the shoulder to the wrist, `swivel` radians from the side `way` asks for.
static func _elbow_at(from: Vector3, wrist: Vector3, way: Vector3, swivel: float) -> Vector3:
	var along := wrist - from
	var d := clampf(along.length(), 0.001, (BodyArm.UPPER + BodyArm.FORE) * 0.999)
	var w := along.normalized()
	var side := (way - w * way.dot(w)).normalized()
	var c := clampf((BodyArm.UPPER * BodyArm.UPPER + d * d - BodyArm.FORE * BodyArm.FORE) / (2.0 * BodyArm.UPPER * d), -1.0, 1.0)
	return from + w * BodyArm.UPPER * c + side.rotated(w, swivel) * BodyArm.UPPER * sqrt(1.0 - c * c)


## Where round that line the elbow does best: as near `way` as it can be with the wrist bent no further than a wrist goes.
## `past` tells how far (radians) a way from the wrist to the elbow is past that. Returns [swivel, past].
func _best_elbow(i: int, from: Vector3, wrist: Vector3, way: Vector3, past: Callable, was := 0.0) -> Vector2:
	var best := Vector2.ZERO
	var least := INF
	var straight := _elbow_cost(i, from, wrist, way, past, was, 0.0)   # (most of the time that's it, and what is further round than it's worth needs no look)
	var straight_over := _over
	for n in 13:   # (all the way round in big steps, then close by the best of those)
		var a: float = (n - 4) * 0.52 if n < 9 else best.x + CLOSER[n - 9]
		if a * a * 0.12 + absf(a - was) * 0.02 > minf(least, straight):
			continue
		var cost := straight if n == 4 else _elbow_cost(i, from, wrist, way, past, was, a)
		if cost < least:
			least = cost
			best = Vector2(a, straight_over if n == 4 else _over)
	return best

var _over := 0.0   ## (_elbow_cost) how far past what his wrist bends that was


## How bad an elbow `a` round that line is (0 = as good as it gets).
func _elbow_cost(i: int, from: Vector3, wrist: Vector3, way: Vector3, past: Callable, was: float, a: float) -> float:
	var el := _elbow_at(from, wrist, way, a)
	_over = past.call(el - wrist)
	return maxf(_over, 0.0) * 9.0 + maxf(_over - 0.1, 0.0) * 40.0 + a * a * 0.12 + absf(a - was) * 0.02 + arm_in_body(i, from, el, wrist) * 80.0 \
			+ maxf(el.y - (from.y + wrist.y) * 0.5 - 0.02, 0.0) * 12.0   # (an elbow hangs: held up high it looks like a puppet's)


## How deep (m) an arm bent at `el` goes through his chest and belly, or its elbow over to his other side.
func arm_in_body(i: int, from: Vector3, el: Vector3, wrist: Vector3) -> float:
	var deep := 0.0
	for p: Vector3 in [el, el.lerp(wrist, 0.5), from.lerp(el, 0.65)]:
		var q := _chest_in * p
		if q.y > 0.26 or q.y < -0.36:
			continue
		deep = maxf(deep, (1.0 - Vector2(q.x / TRUNK.x, q.z / TRUNK.y).length()) * TRUNK.y)
	var across := -(_chest_in * el).x * (1.0 if i == 0 else -1.0)
	return deep + maxf(across, 0.0) * 0.15


## The same for a hand that may go round a handle running along `x`: only a forearm in line with the handle is too much.
static func _past_fist(to: Vector3, x: Vector3) -> float:
	return asin(clampf(absf(to.normalized().dot(x)), 0.0, 1.0)) - deg_to_rad(BodyArm.SIDEWAYS) - SLANT


## How far the way from the wrist to the elbow is past what the wrist of `hand` bends (radians; below 0: it isn't).
## `more` degrees sideways and forward, where the hand gives too.
static func _past_wrist(to: Vector3, hand: Basis, more := Vector2.ZERO) -> float:
	to = to.normalized()
	var off := Vector2(to.dot(hand.x), to.dot(hand.z))
	if off.length() < 0.001:
		return -1.0 if to.dot(hand.y) > 0.0 else PI
	var o := off.normalized()
	var most := 1.0 / sqrt(pow(o.x / deg_to_rad(BodyArm.SIDEWAYS + more.x), 2.0) + pow(o.y / deg_to_rad(BodyArm.FORWARD + more.y), 2.0))
	return acos(clampf(to.dot(hand.y), -1.0, 1.0)) - most


# ---------------------------------------------------------------- where things are, for whoever moves him

## The middle of his head, in the world.
func head_at() -> Vector3:
	return figure.global_transform * (_head * Vector3(0.0, 0.12, -0.01))


## Where his rope leaves the launcher, in the world.
func rope_from() -> Vector3:
	return (launcher.get_node("Mouth") as Node3D).global_position


## Where a hand is (0 right, 1 left), in the world: the middle of what it closes on.
func hand_at(i: int) -> Vector3:
	return figure.global_transform * (_hand_at[i] as Transform3D).origin
