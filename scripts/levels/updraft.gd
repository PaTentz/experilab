@tool
class_name Updraft
extends Area3D
## A column of rising air: stand or fly into it and it carries you up to its top, easing
## off near the top so you float out instead of being shot past it. Entering gives your air
## jumps back (refresh_air), so a column is also a way back up after a fall.
## Its base is at its position; it rises `height` metres. Place them in the editor (you see the
## column there); Lab > Updrafts tunes them all.

@export var enabled := true          ## updrafts lift you (off: they're just a glow)
@export var lift_speed := 15.0       ## how fast the column carries you up, in m/s
@export var lift_accel := 70.0       ## how quickly you reach that speed (higher = a sharper kick upward)
@export var ease_top := 3.0          ## over the last this-many metres the lift fades out, so you float off the top
@export var refresh_air := true      ## entering a column gives your air jump and double jump back

@export_group("Placed")
@export_custom(PROPERTY_HINT_RANGE, "1,200,0.5,or_greater,suffix:m") var height := 10.0:   ## how high it carries you, from its base
	set(v):
		height = v
		_preview()
@export_custom(PROPERTY_HINT_RANGE, "0.5,10,0.1,suffix:m") var radius := 1.8:   ## how wide the column is
	set(v):
		radius = v
		_preview()
@export_group("")

var _inside: Array[CharacterBody3D] = []

static var _mat: ShaderMaterial

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 tint: source_color = vec4(0.45, 0.9, 1.0, 1.0);
uniform float speed = 0.9;
varying float h;
void vertex() { h = UV.y; }
void fragment() {
	// bands of air sliding up, brightest in the middle of the column, fading at the top
	float bands = 0.5 + 0.5 * sin((UV.y * 9.0 + TIME * speed * 6.0));
	float edge = pow(1.0 - abs(UV.x * 2.0 - 1.0), 0.6);
	float fade = smoothstep(0.0, 0.08, 1.0 - UV.y) * smoothstep(0.0, 0.05, UV.y);
	ALBEDO = tint.rgb;
	ALPHA = 1.0;
	ALBEDO *= (0.05 + 0.14 * bands) * fade * (0.4 + 0.6 * edge);
}
"""


func _ready() -> void:
	if Engine.is_editor_hint():
		_preview()
		return
	add_to_group("updrafts")
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)
	collision_layer = 0
	collision_mask = 4   # the player
	monitoring = true
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	cs.position = Vector3(0, height * 0.5, 0)
	add_child(cs)
	body_entered.connect(_on_enter)
	body_exited.connect(func(b: Node3D) -> void:
		if b is CharacterBody3D:   # (only those can be in the list: a friend's body, a StaticBody, leaving threw an error each time)
			_inside.erase(b))
	_build_visual()


## In the editor: the column, redrawn as you change it.
func _preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	for c in get_children(true):
		if c.has_meta("preview"):
			c.queue_free()
	var mi := _build_visual()
	mi.set_meta("preview", true)


func _build_visual() -> MeshInstance3D:
	if _mat == null:
		var sh := Shader.new()
		sh.code = SHADER
		_mat = ShaderMaterial.new()
		_mat.shader = sh
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.cap_top = false
	cyl.cap_bottom = false
	cyl.radial_segments = 16
	cyl.rings = 1
	mi.mesh = cyl
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, height * 0.5, 0)
	add_child(mi, false, Node.INTERNAL_MODE_BACK)
	return mi


func _on_enter(body: Node3D) -> void:
	if not body.is_in_group("player") or not body is CharacterBody3D:
		return
	_inside.append(body as CharacterBody3D)
	if enabled and refresh_air and body.has_method("refresh_air"):
		body.call("refresh_air")
	if enabled:
		Sfx.play("vent", global_position + Vector3.UP * minf(height, 3.0), 0.5)


func _physics_process(delta: float) -> void:
	if not enabled or Engine.is_editor_hint():
		return
	for b in _inside:
		if not is_instance_valid(b):
			continue
		var slam: Object = b.get("slam")
		if slam != null and slam.call("active"):
			continue   # a slam goes straight through
		var grapple: Node = b.get("grapple")
		if grapple != null and grapple.has_method("is_pulling") and grapple.call("is_pulling"):
			continue   # on the rope: the rope is in charge
		b.velocity.y = move_toward(b.velocity.y, lift_at(b.global_position.y), lift_accel * delta)


## The upward speed the column pushes toward at this height: full speed, easing to zero
## over the last ease_top metres.
func lift_at(y: float) -> float:
	var left := global_position.y + height * global_basis.get_scale().y - y   # (a scaled column: its top where it shows)
	return lift_speed * clampf(left / maxf(ease_top, 0.01), 0.0, 1.0)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Updrafts"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
