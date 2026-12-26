class_name HookGear
extends Node3D
## What your hook looks like (Grapple's Chain Hook switch): a launcher that comes up at the bottom left, the chain
## (placed on the graphics card: hook_chain.gdshader) and the claw that bites what it hits. Only the look: where the hook is, how it
## flies and how it pulls is Grapple's. It sits under your camera and is drawn every frame, after the camera moved.
## The parts: scenes/abilities/hook_launcher.tscn, scenes/abilities/hook_claw.tscn (meshes: tools/hook_parts.gd).

const LAUNCHER := preload("res://scenes/abilities/hook_launcher.tscn")
const CLAW := preload("res://scenes/abilities/hook_claw.tscn")
const LINK := preload("res://assets/models/hook/link.res")
const CHAIN := preload("res://assets/materials/fx/hook_chain.tres")

const REST := Vector3(-0.345, -0.275, -0.46)   ## where the launcher is held (its mouth is a hand further on)
const DOWN := Vector3(-0.1, -0.4, 0.12)      ## from there to where it waits, off the screen
const SCALE := 0.58          ## how big the launcher's scene is drawn
const VIEW_FOV := 95.0       ## it's drawn with this field of view, so it never grows or shrinks with yours
const UP_TIME := 0.07        ## seconds to come up
const HANG_TIME := 0.16      ## ...to stay once the claw is back
const DOWN_TIME := 0.2       ## ...and to go down
const NEAR_LINK := 0.038      ## a link's length at your end, metres
const LINK_GROW := 0.025     ## ...and how much longer for each metre further off
const MOST_LINKS := 220
const OPEN := 0.62           ## how far the fingers stand open as it flies (radians)
const BITE := -0.12          ## ...and closed on something
const SHUT_TIME := 0.05

var grapple: Grapple

var launcher: Node3D
var claw: Node3D
var chain: MultiMeshInstance3D
var squeeze := 1.0           ## how much the launcher is stretched for its own field of view this frame
var up := 0.0                ## 0 = the launcher is off the screen, 1 = up
var bites := 0               ## times the claw bit something (tests)

var _drum: Node3D
var _mouth: Node3D
var _smoke: GPUParticles3D
var _grind: GPUParticles3D
var _lights: Array[GeometryInstance3D] = []   ## its lit rings and the slots in its reel (hook_glow.gdshader)
var _power := 0.0            ## how bright they are
var _run := 0.0              ## where the light on the rings is, 0..1
var _ring: Node3D
var _fingers: Array[Node3D] = []
var _solid: Array[GeometryInstance3D] = []   ## everything that fades with the rope
var _skin: ShaderMaterial
var _hang := 0.0
var _kick := Vector2.ZERO    ## how far it's pushed back, and how fast that changes
var _open := 0.0
var _snap := 9.0             ## seconds since the claw shut
var _way := Vector3.FORWARD  ## the way the claw points
var _end := Vector3.ZERO
var _clock := 0.0
var _faded_in := 0.0        ## 0..1: how far the chain and the claw have faded in (Fx.rope_fade_in, rope_fade_out)
var _turned := Vector2.ZERO  ## where the launcher points: up, left


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 50   # (after the camera and everything in your hands)


## Under your camera, for this hook.
static func make(of: Grapple) -> HookGear:
	var g := HookGear.new()
	g.name = "HookGear"
	g.grapple = of
	return g


func _ready() -> void:
	launcher = LAUNCHER.instantiate()
	add_child(launcher)
	WeaponModel.mark_view(launcher)
	_drum = launcher.get_node("Drum")
	_mouth = launcher.get_node("Mouth")
	_smoke = launcher.get_node("Smoke")
	_grind = launcher.get_node("Grind")
	_smoke.visible = false   # (WithThePicture)
	_grind.visible = false
	_lights = [launcher.get_node("Rings"), launcher.get_node("Drum/Light")]
	claw = CLAW.instantiate()
	claw.top_level = true
	add_child(claw)
	_ring = claw.get_node("Body/Ring")
	for f: Node in claw.find_children("Finger", "Node3D", true, false):
		_fingers.append(f as Node3D)
	_skin = CHAIN.duplicate()
	chain = MultiMeshInstance3D.new()
	chain.name = "Chain"
	chain.top_level = true
	chain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chain.material_override = _skin
	chain.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)   # (its links are placed in the shader)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = LINK
	many.instance_count = MOST_LINKS
	for i in MOST_LINKS:
		many.set_instance_transform(i, Transform3D.IDENTITY)
	many.visible_instance_count = 0
	chain.multimesh = many
	add_child(chain)
	for m: Node in claw.find_children("*", "GeometryInstance3D", true, false):
		_solid.append(m as GeometryInstance3D)
	_solid.append(chain)
	grapple.fired.connect(_on_fired)
	grapple.attached.connect(func(_d: float) -> void: _on_bite())
	grapple.missed.connect(func() -> void: _snap = 0.0)
	grapple.parried.connect(func() -> void: _snap = 0.0)
	_show_all(false)


func _on_fired() -> void:
	if not grapple.chain_hook:
		return
	up = maxf(up, 0.35)   # (it's there at once: the hook is out in a tenth of a second)
	_kick = Vector2(0.0, 2.6)
	_open = 0.0
	_snap = 9.0
	_power = 1.6
	_run = 0.0


func _on_bite() -> void:
	if not grapple.chain_hook:
		return
	_snap = 0.0
	_kick.y -= 1.9   # (the chain goes tight: it's tugged forward)
	_power = 1.6
	bites += 1
	var body := grapple.caught
	var at := grapple.bite_point()
	var alive := is_instance_valid(body)
	Fx.hook_bite(at, grapple.bite_out(), body if alive else null, alive and GrappleAim.is_enemy(body))


## The chain and the claw off the screen at once (a respawn: nothing stretches back to where you died).
func vanish() -> void:
	_faded_in = 0.0


func _show_all(on: bool) -> void:
	claw.visible = on
	chain.visible = on


func _process(delta: float) -> void:
	if grapple == null or grapple.player == null:
		return
	var out := grapple.chain_hook and grapple.state != Grapple.IDLE
	if out:
		_faded_in = minf(_faded_in + delta / Fx.rope_fade_in, 1.0) if Fx.rope_fade_in > 0.0 else 1.0
	else:   # (let go: it fades where it was)
		_faded_in = maxf(_faded_in - delta / Fx.rope_fade_out, 0.0) if Fx.rope_fade_out > 0.0 and grapple.chain_hook else 0.0
	var seen := _faded_in > 0.0
	if not seen and up <= 0.0:
		if launcher.visible:
			launcher.visible = false
			for p: GPUParticles3D in [_smoke, _grind]:
				p.emitting = false
				WithThePicture.shows(p, false)
			_show_all(false)
		return
	_clock += delta
	_snap += delta
	_hang = HANG_TIME if out else _hang - delta
	if out:
		up = minf(up + delta / UP_TIME, 1.0)
	elif _hang <= 0.0:
		up = maxf(up - delta / DOWN_TIME, 0.0)
	_show_all(seen)
	if out:
		_end = grapple.seen_end()
	_place_launcher(delta, out)
	if seen:
		_place_claw(delta)
		_place_chain()


func _place_launcher(delta: float, out: bool) -> void:
	launcher.visible = grapple.launcher_size > 0.0 and not grapple.player.arsenal.paired()   # (a weapon in each hand: only the chain)
	WithThePicture.shows(_smoke, launcher.visible)
	WithThePicture.shows(_grind, launcher.visible)
	var cam := grapple.player.camera
	var reeling := out and grapple.state == Grapple.HOOKED and grapple.is_reeling()
	# The kick is a spring.
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 1.0 / 120.0)
		left -= dt
		_kick.y += (-_kick.x * 900.0 - _kick.y * 34.0) * dt
		_kick.x += _kick.y * dt
	# It points at the claw, as far as a hand can turn.
	var want := Vector2(0.06, -0.12)
	if out:
		var to := cam.global_transform.affine_inverse() * _end - REST
		if to.z < -0.5:
			want = Vector2(clampf(atan2(to.y, -to.z), -0.5, 0.6), clampf(atan2(-to.x, -to.z), -0.45, 0.45))
	_turned = _turned.lerp(want, 1.0 - exp(-22.0 * delta))
	var ease_up := 1.0 - pow(1.0 - up, 3.0)
	var rattle := 0.0035 if reeling else 0.0
	var at := REST + DOWN * (1.0 - ease_up) + Vector3(sin(_clock * 97.0) * rattle, sin(_clock * 121.0) * rattle, _kick.x)
	var turn := Basis.from_euler(Vector3(_turned.x + _kick.x * 2.2 - (1.0 - ease_up) * 0.9, _turned.y, 0.18 + sin(_clock * 83.0) * rattle * 4.0))
	var k := tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(VIEW_FOV) * 0.5)
	squeeze = k
	launcher.transform = Transform3D(Basis.from_scale(Vector3(k, k, 1.0)), Vector3.ZERO) * Transform3D(turn.scaled(Vector3.ONE * maxf(SCALE * grapple.launcher_size, 0.01)), at)
	# The drum: pays the chain out, then reels it in (no faster than your eye can follow).
	var spin := 0.0
	if out:
		match grapple.state:
			Grapple.FLYING: spin = -38.0
			Grapple.RETRACTING: spin = 38.0
			Grapple.HOOKED: spin = clampf(grapple.player.velocity.dot((_end - cam.global_position).normalized()) * 0.9, -38.0, 38.0)
	_drum.rotation.x = wrapf(_drum.rotation.x + spin * delta, -PI, PI)
	# Its light runs along the rings with the chain: out as it flies, back to you as it pulls.
	_power = lerpf(_power, 1.0 if reeling else 0.45, 1.0 - exp(-7.0 * delta))
	_run = wrapf(_run - signf(spin) * minf(absf(spin) * 0.14, 4.5) * delta, 0.0, 1.0)
	for l in _lights:
		l.set_instance_shader_parameter(&"power", _power)
		l.set_instance_shader_parameter(&"run", _run)
	_smoke.amount_ratio = clampf(grapple.launcher_smoke, 0.0, 1.0)
	_grind.amount_ratio = _smoke.amount_ratio
	_smoke.emitting = reeling and grapple.launcher_smoke > 0.0
	_grind.emitting = _smoke.emitting


func _place_claw(delta: float) -> void:
	var eye := grapple.player.camera.global_position
	var bitten := grapple.state == Grapple.HOOKED
	var far := _end.distance_to(_mouth.global_position)
	var size := grapple.claw_size * (1.0 if bitten else lerpf(0.07, 1.0, smoothstep(0.0, 9.0, far)))   # (out of the barrel small, big by the time it's there)
	if bitten:
		_way = grapple.bite_way()
	else:
		var along := (_end - _mouth.global_position) if grapple.state == Grapple.RETRACTING or far < 0.5 else grapple.anchor - _end
		if along.length() > 0.2:
			_way = along.normalized()
		elif far < 0.5:
			_way = -grapple.player.camera.global_basis.z
	var shut := clampf(_snap / SHUT_TIME, 0.0, 1.0)
	if grapple.state == Grapple.FLYING:
		_open = minf(_open + delta / 0.05, 1.0)
	elif shut > 0.0:
		_open = 1.0 - shut
	var shake := exp(-_snap * 14.0) * sin(_snap * 90.0) * 0.10 if bitten else 0.0
	for f in _fingers:
		f.rotation.x = lerpf(BITE if bitten else 0.0, OPEN, _open) + shake
	var top := Vector3.UP if absf(_way.y) < 0.97 else (_end - eye).normalized()
	var b := Basis.looking_at(_way, top).rotated(_way, _clock * 16.0 if grapple.state == Grapple.FLYING else 0.0)
	claw.global_transform = Transform3D(b.scaled(Vector3.ONE * maxf(size, 0.01)), _end)


## How many links reach that far: they are laid from the claw back to you, so with too few the chain ends in the air before the launcher.
func _links(length: float) -> int:
	var grow := LINK_GROW * maxf(grapple.chain_size, 0.05)
	var k := NEAR_LINK * maxf(grapple.chain_size, 0.05) / grow
	return mini(ceili(log(k / (length + k)) / log(1.0 - grow)) + 1, MOST_LINKS)


## (Third person) It comes out of a launcher there, out in the world, instead of the one in your own view.
func chain_from(at: Vector3) -> void:
	_skin.set_shader_parameter("from", at)
	_skin.set_shader_parameter("in_front", 1.0)
	chain.multimesh.visible_instance_count = _links(at.distance_to(_ring.global_position))


func _place_chain() -> void:
	var from := _mouth.global_position
	var to := _ring.global_position
	var span := to - from
	var length := span.length()
	if length < 0.1:
		chain.visible = false
	var axis := span / maxf(length, 0.001)
	var across := axis.cross(Vector3.UP)
	across = across.normalized() if across.length_squared() > 1e-4 else Vector3.RIGHT
	var pitch := NEAR_LINK * maxf(grapple.chain_size, 0.05)
	var grow := LINK_GROW * maxf(grapple.chain_size, 0.05)
	chain.multimesh.visible_instance_count = _links(length)
	var slack := grapple.rope_slack()
	var alive := grapple.living_rope
	var flying := grapple.state == Grapple.FLYING
	_skin.set_shader_parameter("from", from)
	_skin.set_shader_parameter("to", to)
	_skin.set_shader_parameter("across", across)
	_skin.set_shader_parameter("near_pitch", pitch)
	_skin.set_shader_parameter("grow", grow)
	_skin.set_shader_parameter("whip", (minf(length * 0.03, 0.5) if flying else 0.25 if grapple.state == Grapple.RETRACTING else 0.0) if alive else 0.0)
	_skin.set_shader_parameter("twang", minf(length * 0.03, 0.35) * pow(clampf(1.0 - _snap / 0.22, 0.0, 1.0), 2.0) if alive and grapple.state == Grapple.HOOKED else 0.0)
	_skin.set_shader_parameter("shiver", (0.012 + 0.02 * grapple.pull.sweet_quality()) * minf(length * 0.12, 1.0) if alive and grapple.state == Grapple.HOOKED else 0.0)
	_skin.set_shader_parameter("sag", slack if alive else 0.0)
	_skin.set_shader_parameter("clock", fmod(_clock, 100.0))
	_skin.set_shader_parameter("in_front", WeaponModel.front())
	var see := 1.0 - Fx.rope_opacity * _faded_in
	for g in _solid:
		g.transparency = see
