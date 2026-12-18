class_name ParryGlint
extends Node3D
## The glint on an enemy's limb as a blow you can parry comes (Melee shows it, Fighter says when):
## a star of light that flares at once, the moment you can parry, holds until the blow lands, then fades. It rides on the limb and shows
## through everything, the same size on screen near or far.

var follow: Node3D        ## the limb it rides on (null: stays where it was)
var lead := 0.2           ## seconds until the blow lands (it holds until then)
var fade := 0.12          ## seconds it fades after
var size := 0.22          ## its size on screen (a share of its height, about)
var color := Color.WHITE

const FLARE := 0.035   ## seconds it takes to be all there (two frames: you see it while there's time to punch)
const HOLDS := 0.7     ## what it settles to after the flare, until the blow lands

var _t := 0.0
var _parts: Array[MeshInstance3D] = []
static var _dot: GradientTexture2D


func _ready() -> void:
	top_level = true
	if _dot == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.25, Color(1, 1, 1, 0.55))
		_dot = GradientTexture2D.new()
		_dot.gradient = g
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(0.5, 0.0)
		_dot.width = 64
		_dot.height = 64
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.fixed_size = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = _dot
	m.albedo_color = color
	m.render_priority = 10
	for s: Vector2 in [Vector2(1.0, 0.09), Vector2(0.09, 1.0), Vector2(0.4, 0.4)]:   # (a long streak each way and a hot middle)
		var q := QuadMesh.new()
		q.size = s * size
		q.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_parts.append(mi)
	_place()
	scale = Vector3.ONE * 0.01


func _process(delta: float) -> void:
	_t += delta
	_place()
	scale = Vector3.ONE * maxf(size_at(_t), 0.01)
	if _t > lead + fade:
		queue_free()


## How big it is `t` seconds after it started (1 = at its biggest).
func size_at(t: float) -> float:
	if t < FLARE:
		return t / FLARE
	if t <= lead:
		return lerpf(1.0, HOLDS, smoothstep(FLARE, FLARE + 0.08, t))
	return HOLDS * (1.0 - clampf((t - maxf(lead, FLARE)) / maxf(fade, 0.01), 0.0, 1.0))


func _place() -> void:
	if follow != null and is_instance_valid(follow) and follow.is_inside_tree():
		global_position = follow.global_position
