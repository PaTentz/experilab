class_name HookRope
extends Node
## The hook's plain look (Chain Hook off): a yellow rope and an orange ball. It flies out in a wave, snaps tight with a twang,
## shivers while it pulls you and sags when slack. Grapple draws it once a step; the chain and the claw are HookGear's.
## Its settings are the Grapple's (Lab: Movement > Grapple hook) and Fx's (how rope lines fade).

## The rope's and the ball's look, the same for everyone (friends' ropes too): edit the files.
const MATERIAL := preload("res://assets/materials/fx/rope.tres")
const BALL := preload("res://scenes/abilities/old_hook_ball.tscn")
const BENDS := 28   ## pieces the living rope is made of

var line: MeshInstance3D
var ball: MeshInstance3D
var ribbon: ImmediateMesh   ## the rope itself, facing the camera, rebuilt every step (it bends)
var since_taut := 9.0   ## seconds since the rope went taut (the twang)
var _hook: Grapple
var _seen := 0.0   ## how far the rope has faded in, 0..1
var _end := Vector3.ZERO   ## where its far end is drawn (the last place, while it fades out)
var _flight := 0.0   ## how far the hook had to fly (the wave settles as it gets there)
var _time := 0.0


static func make(hook: Grapple) -> HookRope:
	var r := HookRope.new()
	r.name = "HookRope"
	r._hook = hook
	r.ribbon = ImmediateMesh.new()
	r.line = MeshInstance3D.new()
	r.line.mesh = r.ribbon
	r.line.material_override = MATERIAL
	r.line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.ball = BALL.instantiate() as MeshInstance3D
	for part: MeshInstance3D in [r.line, r.ball]:
		part.top_level = true
		part.visible = false
		r.add_child(part)
	return r


## The hook set off for something this many metres away.
func thrown(metres: float) -> void:
	_flight = maxf(metres, 0.1)


## It caught, or something pulled hard on it.
func twang() -> void:
	since_taut = 0.0


## Off the screen at once, also when nobody draws it any more (a respawn, your hands off): nothing fades out.
func vanish() -> void:
	_seen = 0.0
	line.visible = false
	ball.visible = false


func draw(delta: float) -> void:
	_time += delta
	since_taut += delta
	line.visible = false
	ball.visible = false
	if _hook.chain_hook:
		_seen = 0.0
		return
	if not _fade(delta):
		return
	line.transparency = 1.0 - Fx.rope_opacity * _hook.rope_color.a * _seen
	ball.transparency = line.transparency
	ball.visible = true
	var from := _hook.hand()
	if _end.distance_to(from) < 0.01:
		return
	line.visible = true
	ball.global_position = _end
	line.global_transform = Transform3D.IDENTITY
	_bend(from)


## In while the hook is out, out where it was when you let go. False: nothing left to see.
func _fade(delta: float) -> bool:
	if _hook.is_busy():
		_seen = minf(_seen + delta / Fx.rope_fade_in, 1.0) if Fx.rope_fade_in > 0.0 else 1.0
		_end = _hook.rope_end()
		return true
	_seen = maxf(_seen - delta / Fx.rope_fade_out, 0.0) if Fx.rope_fade_out > 0.0 else 0.0
	return _seen > 0.0


## Builds the ribbon from your hand to the hook, bent as the moment asks: the wave of a hook in flight, the twang of a catch,
## the shiver of a pull (tighter near the sweet spot), the sag of a slack swing.
func _bend(from: Vector3) -> void:
	var living := _hook.living_rope
	var reeling := _hook.state == Grapple.HOOKED and _hook.is_reeling()
	var wave := 0.0
	var twanging := 0.0
	var sag := 0.0
	var sweet := 0.0
	if living:
		sweet = _hook.pull.sweet_quality()
		match _hook.state:
			Grapple.FLYING:
				wave = 0.18 * (0.3 + 0.7 * clampf(_end.distance_to(_hook.anchor) / maxf(_flight, 0.1), 0.0, 1.0))
			Grapple.RETRACTING:
				wave = 0.12
			Grapple.HOOKED:
				var k := clampf(1.0 - since_taut / 0.18, 0.0, 1.0)
				twanging = 0.12 * k * k
				sag = _hook.rope_slack()
	var cam := _hook.player.camera.global_position
	var span := _end - from
	var axis := span / span.length()
	var across := axis.cross(cam - (from + span * 0.5))   # sideways on screen
	across = across.normalized() if across.length_squared() > 1e-6 else Vector3.RIGHT
	var width := 0.018 if reeling else 0.028
	var n := BENDS if living else 1
	ribbon.clear_surfaces()
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var prev := from
	for i in n + 1:
		var t := float(i) / n
		var p := from + span * t
		if living and i > 0 and i < n:
			var env := sin(PI * t)
			p += across * (wave * env * sin(t * TAU * 2.0 - _time * 30.0))
			p += across * (twanging * env * sin(3.0 * PI * t + _time * 60.0))
			if reeling:
				p += across * (0.008 * env * sin(_time * 90.0 + t * 40.0))
			p += across * (0.02 * sweet * env * sin(_time * 120.0 + t * 55.0))
			p += Vector3.DOWN * (sag * 4.0 * t * (1.0 - t))
		var tangent := (p - prev) if i > 0 else axis
		prev = p
		var side := tangent.cross(cam - p)
		side = side.normalized() * width * 0.5 if side.length_squared() > 1e-8 else across * width * 0.5
		ribbon.surface_add_vertex(p - side)
		ribbon.surface_add_vertex(p + side)
	ribbon.surface_end()
