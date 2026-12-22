@icon("res://assets/editor_icons/enemy_part.svg")
class_name Gaze
extends Node3D
## A fighter's eyes as a light (docs/boss_kit.md): put scenes/enemies/special/gaze.tscn under it, named "Gaze". While it hasn't
## noticed you it looks for you with a wide beam that sweeps the place: only that light finds you (or its ears, up
## close, or your shots). In a fight, a move of its own lights it up: a hit of that move on the shape "Beam" burns
## whoever is in it. It comes on ahead of you, on the way you run, and then follows you, never faster than its own
## speed. Who it catches is seen by every enemy near them.

signal caught(who: Node3D)   ## its light found you, or its beam burnt you

enum Mode { OFF, SEARCH, WARN, BURN }

const BEAM := &"Beam"        ## the hit shape a move's hit names
const CHEST := 0.9           ## it looks at you this high above your feet (metres)
const NEAREST := 6.0         ## nearer than this it turns no faster for it (metres)
const TELLS_AGAIN := 1.0     ## it calls the others again no sooner than this (seconds)
const PATCHES := 64          ## burnt patches at once
const SHOWN := 170.0         ## further than this from your eyes it isn't drawn (metres)

@export_group("Where it is")
## The eye it comes out of (a node under its fighter).
@export var eye: NodePath
## How far it reaches, in metres.
@export_range(5.0, 200.0, 1.0) var reach := 70.0

@export_group("Looking for you")
## Before it has noticed you it sweeps the place with its light, and only that light finds you. Off = no light, it sees you like any enemy.
@export var searches := true
## How wide that light is where it ends, metres from its middle. More = harder to slip past.
@export_range(0.2, 10.0, 0.1) var search_width := 1.9
## How far it swings to each side, in degrees.
@export_range(0.0, 180.0, 1.0) var sweep := 62.0
## Seconds for one swing there and back. Less = it's everywhere; more = you can wait for your moment.
@export_range(1.0, 60.0, 0.5) var sweep_time := 9.0
## How steeply it looks down at the top of its swing, in degrees. Less = it looks further off.
@export_range(-80.0, 90.0, 1.0) var down_least := 12.0
## ...and at the bottom of it. More = it looks nearly straight under itself.
@export_range(-80.0, 90.0, 1.0) var down_most := 48.0

@export_group("Burning you")
## How fast the beam follows you, metres a second where you are. More than you run = you can't leave it behind.
@export_range(0.0, 60.0, 0.5) var chase_speed := 11.5
## It comes on this many seconds ahead of you on the way you run, and comes back to meet you. 0 = right on you.
@export_range(0.0, 3.0, 0.05) var ahead := 0.55
## How wide the beam is, metres from its middle.
@export_range(0.1, 5.0, 0.05) var burn_width := 0.75
## Who it catches is known to every enemy within this many metres of them. 0 = it tells nobody.
@export_range(0.0, 200.0, 1.0) var tells_within := 45.0
## The sound when its light finds you.
@export var found_sound: SoundDef
## The sound of what it burns, again and again where the beam ends.
@export var burning_sound: SoundDef

@export_group("Its look")
## How bright its searching light is. 0 = you don't see it coming.
@export_range(0.0, 4.0, 0.05) var search_light := 0.8
## How bright the thin red rays are that show where it's about to burn. 0 = no warning but its sound and its eyes.
@export_range(0.0, 4.0, 0.05) var warning_light := 0.5
## How bright the burning beam is.
@export_range(0.0, 8.0, 0.05) var burn_light := 1.0
## A thin ray out of every one of its eyes, all meeting where it looks. Off = only the beam in the middle.
@export var eye_rays := true
## What it burns stays hot for a while, then black. Off = no marks.
@export var burn_marks := true
## How long those marks stay, in seconds.
@export_range(0.2, 20.0, 0.1) var marks_stay := 3.5
## Sparks fly where the beam burns. Off = none.
@export var sparks := true

var mode := Mode.OFF
var start := Vector3.ZERO     ## where it comes out, in the world
var way := Vector3.FORWARD    ## which way it goes
var ends := Vector3.ZERO      ## where it ends: a wall, a floor, or as far as it reaches
var meets := Vector3.ZERO     ## where the rays of its eyes meet: on you, or where you would be
var lit := 0.0                ## how much of it is on, 0..1 (it doesn't snap)

var _f: Fighter
var _eye: Node3D
var _t := 0.0
var _told := -100.0
var _clock := 0.0
var _was: Array[Vector3] = [Vector3.ZERO, Vector3.FORWARD, Vector3.ZERO, Vector3.ZERO]   # (a tick ago: start, way, ends, meets)
var _on_wall := Vector3.ZERO   # (the way the wall it ends on faces; zero = it ends in the air)
var _mark_at := Vector3.INF
var _mark := 0
var _sizzle := 0.0
var _cooling := false   # (it burned until a moment ago: what's left of it going out is hot)

@onready var shape: HitShape = $Beam
@onready var _capsule: CollisionShape3D = $Beam/CollisionShape3D
@onready var _tube: MeshInstance3D = $Tube
@onready var _lamp: SpotLight3D = $Lamp
@onready var _spot: Node3D = $Spot
@onready var _glow: OmniLight3D = $Spot/Glow
@onready var _sparks: GPUParticles3D = $Spot/Sparks
@onready var _marks: MultiMeshInstance3D = $Marks


func _ready() -> void:
	top_level = true
	process_physics_priority = 2   # (after its fighter moved and its body turned)
	_f = get_parent() as Fighter
	_eye = get_node_or_null(eye) as Node3D
	_t = randf() * sweep_time
	if _f != null:
		_f.struck.connect(func(_h: HitInfo) -> void:
			if mode == Mode.BURN:
				burnt(_f.target))
	_capsule.shape = _capsule.shape.duplicate()
	var mm := (_marks.multimesh.duplicate() as MultiMesh)
	mm.instance_count = PATCHES
	for i in PATCHES:
		mm.set_instance_custom_data(i, Color(-1000.0, 0.0, 0.0, 0.0))
	_marks.multimesh = mm
	_marks.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
	for n: Node3D in [_tube, _lamp, _spot]:
		n.visible = false
	_sparks.emitting = false


## What it does now.
func mode_now() -> Mode:
	if _f == null or _eye == null or _f.health == null or _f.health.is_dead:
		return Mode.OFF
	if _f.situation == &"idle" or _f.situation == &"home":
		return Mode.SEARCH if searches else Mode.OFF
	if _f.situation == &"move" and _f.move != null and _f.move.hits.any(func(h: HitDef) -> bool: return h != null and h.shape == BEAM):
		if _f.stage == Fighter.Stage.TELL:
			return Mode.WARN
		if _f.stage == Fighter.Stage.STRIKE:
			return Mode.BURN
	return Mode.OFF


## How wide it is now where it ends, metres from its middle.
func width() -> float:
	return (search_width if mode == Mode.SEARCH else burn_width) * (_f.size if _f != null else 1.0)


func _physics_process(delta: float) -> void:
	if _eye == null:
		return
	_clock += delta
	_was = [start, way, ends, meets]
	var before := mode
	mode = mode_now()
	if mode != Mode.OFF:
		_cooling = mode == Mode.BURN
	lit = move_toward(lit, 0.0 if mode == Mode.OFF else 1.0, delta * 5.0)
	if mode == Mode.OFF and lit <= 0.0:
		meets = _f.target.global_position + Vector3.UP * CHEST if _f != null and _f.target != null and is_instance_valid(_f.target) else meets
		return
	_t += delta
	start = _eye.global_position
	var who := _f.target
	var to := _wanted(who)
	match mode:
		Mode.SEARCH:
			way = way.slerp(to, 1.0 - exp(-3.0 * delta)).normalized() if way.dot(to) > -0.95 else to
		Mode.WARN:
			way = to if before != Mode.WARN else (way.slerp(to, 1.0 - exp(-12.0 * delta)).normalized() if way.dot(to) > -0.95 else to)
		Mode.BURN:
			var far := maxf(start.distance_to(_chest(who)), NEAREST) if who != null else reach
			way = turned(way, to, chase_speed * _f.pace() * delta / far)
	var hit := LevelRay.hit(_f, get_world_3d().direct_space_state, start, start + way * reach)
	ends = start + way * reach if hit.is_empty() else hit["position"]
	_on_wall = Vector3.ZERO if hit.is_empty() else hit["normal"]
	var long := start.distance_to(ends)
	if mode == Mode.SEARCH or who == null:
		meets = ends
	else:   # (they come together as far off as you are)
		var off := clampf(start.distance_to(_chest(who)), 1.0, maxf(long, 1.0))
		var was_off := start.distance_to(_was[3])
		meets = start + way * minf(move_toward(was_off, off, delta * 60.0) if before == mode else off, maxf(long, 1.0))
	_put_shape(long)
	if before != mode and (before == Mode.OFF or mode == Mode.WARN):   # (it wasn't there: nothing to glide from)
		_was = [start, way, ends, meets]
	if mode == Mode.SEARCH:
		_look_for(who)
	elif mode == Mode.BURN:
		_burn_place(delta)


# Which way it wants to look.
func _wanted(who: Node3D) -> Vector3:
	if mode == Mode.SEARCH or who == null or not is_instance_valid(who):
		var b := _f.global_basis.orthonormalized()
		var swing := TAU * _t / maxf(sweep_time, 0.1)
		var side := sin(swing) * deg_to_rad(sweep)
		var down := deg_to_rad(lerpf(down_least, down_most, 0.5 + 0.5 * sin(swing * 0.618 + 1.0)))
		return (-b.z * cos(down) + Vector3.DOWN * sin(down)).rotated(Vector3.UP, side).normalized()
	var at := _chest(who)
	if mode == Mode.WARN and ahead > 0.0:   # (where you'll be a moment after it comes on: run on and you run into it)
		at = Foresight.over_floor(who, Foresight.at(who, _f.acts_in() + ahead)) + Vector3.UP * CHEST
	return (at - start).normalized() if at.distance_to(start) > 0.1 else way


func _chest(who: Node3D) -> Vector3:
	return who.global_position + Vector3.UP * CHEST


## `from` turned toward `to` by at most `most` radians.
static func turned(from: Vector3, to: Vector3, most: float) -> Vector3:
	var a := from.angle_to(to)
	if a <= most or a < 0.0001:
		return to
	var axis := from.cross(to)
	axis = axis.normalized() if axis.length() > 0.0001 else Vector3.UP
	return from.rotated(axis, most).normalized()


func _put_shape(long: float) -> void:
	var c := _capsule.shape as CapsuleShape3D
	var r := width()
	c.radius = r
	c.height = maxf(long, r * 2.0)
	shape.global_position = start
	_capsule.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, way)) if way.y > -0.9999 else Basis(Vector3.RIGHT, PI), start + way * long * 0.5)


# Looking for you: is anyone in its light?
func _look_for(who: Node3D) -> void:
	if who == null or _f.situation != &"idle" or not _f.brain_on or who.global_position.distance_to(start) > reach + 3.0 or not _f.target_alive():
		return
	for p: Node3D in shape.players_inside():
		if _f.sees(p):
			Sfx.play_def(found_sound, start, 1.0, _f.voice)
			_f.notice()
			tell_others(p)
			caught.emit(p)
			return


## Every enemy near `who` knows where they are now.
func tell_others(who: Node3D) -> void:
	if tells_within <= 0.0 or who == null:
		return
	_told = _clock
	for o in Fighters.near(who.global_position, tells_within):
		if o != _f:
			o.notice_if_idle()


## Its beam burnt you (Fighter.struck).
func burnt(who: Node3D) -> void:
	if _clock - _told >= TELLS_AGAIN:
		tell_others(who)
	caught.emit(who)


# What the beam does to the place: marks, and the sound of it.
func _burn_place(delta: float) -> void:
	_sizzle -= delta
	if _sizzle <= 0.0:
		_sizzle = 0.28
		Sfx.play_def(burning_sound, ends, 1.0, randf_range(0.85, 1.15))
	if not burn_marks or _on_wall == Vector3.ZERO or (_mark_at != Vector3.INF and _mark_at.distance_to(ends) < burn_width * 0.55):
		return
	_mark_at = ends
	var side := _on_wall.cross(Vector3.UP if absf(_on_wall.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := Basis(side, _on_wall.cross(side), _on_wall).rotated(_on_wall, randf() * TAU).scaled(Vector3.ONE * burn_width * randf_range(2.6, 3.4))
	_marks.multimesh.set_instance_transform(_mark, Transform3D(b, ends + _on_wall * (0.03 + 0.0004 * _mark)))
	_marks.multimesh.set_instance_custom_data(_mark, Color(_clock, randf(), 0.0, 0.0))
	_mark = (_mark + 1) % PATCHES


func _process(_delta: float) -> void:
	_marks.set_instance_shader_parameter(&"now", _clock)
	_marks.set_instance_shader_parameter(&"stays", marks_stay)
	_marks.set_instance_shader_parameter(&"fade", Fx.effects_opacity)
	var cam := get_viewport().get_camera_3d()
	var on := lit > 0.0 and cam != null and cam.global_position.distance_to(start) < SHOWN
	_tube.visible = on
	_lamp.visible = on
	_spot.visible = on and mode != Mode.SEARCH
	_sparks.emitting = on and mode == Mode.BURN and sparks and _on_wall != Vector3.ZERO
	if not on:
		return
	var k := Engine.get_physics_interpolation_fraction()
	var a := _was[0].lerp(start, k)
	var b := _was[2].lerp(ends, k)
	var long := maxf(a.distance_to(b), 0.1)
	var dir := (b - a) / long
	var burning := mode == Mode.BURN
	var turn := Basis(Quaternion(Vector3.UP, dir)) if dir.y > -0.9999 else Basis(Vector3.RIGHT, PI)
	var w := width() * (0.25 if mode == Mode.WARN else 1.0)
	_tube.global_transform = Transform3D(turn.scaled_local(Vector3(w, long, w)), (a + b) * 0.5)
	_tube.set_instance_shader_parameter(&"power", lit * (burn_light * randf_range(0.85, 1.15) if burning else (search_light if mode == Mode.SEARCH else 0.0)))
	_tube.set_instance_shader_parameter(&"heat", 1.0 if burning else 0.0)
	_tube.set_instance_shader_parameter(&"narrow", 0.22 if mode == Mode.SEARCH else 0.7)
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	_lamp.global_transform = Transform3D(Basis.looking_at(dir, up), a)
	_lamp.spot_range = long + 2.5
	_lamp.spot_angle = clampf(rad_to_deg(atan2(w * (1.5 if mode == Mode.SEARCH else 3.0), long)), 1.5, 60.0)
	_lamp.light_energy = lit * (search_light * 18.0 if mode == Mode.SEARCH else (burn_light * 12.0 if burning else 0.0))
	_spot.global_position = b - dir * 0.15
	_glow.light_energy = lit * burn_light * randf_range(2.6, 3.8) if burning else 0.0


## Where the rays of its eyes meet, as you see it this frame, how bright they are and how hot (its body draws them).
func rays() -> Array:
	var k := Engine.get_physics_interpolation_fraction()
	var bright := 0.0
	if eye_rays and lit > 0.0 and mode != Mode.SEARCH:
		bright = lit * (burn_light if mode == Mode.BURN else warning_light)
	return [_was[3].lerp(meets, k), bright, 1.0 if mode == Mode.BURN or _cooling else 0.0]
