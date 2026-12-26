@tool
class_name TornSkin
extends Node3D
## Skin stretched over a hole: a ceiling, a floor. Solid while it's whole, and something red shines through it. On its
## event it tears into strips that bend back and hang, and you can go through (docs/level_parts.md).
## Its origin is the middle of the hole; the strips hang down.

const STRIPS := 11
const ACROSS := 8
const ALONG := 16
const OPEN_AT := 0.35      ## this much torn and you can go through

@export_group("Placed")
## How big the hole is: its radius.
@export_range(0.5, 20.0, 0.1, "or_greater", "suffix:m") var radius := 3.4:
	set(v):
		radius = v
		_fit()
## How far it hangs in the middle while it's whole, metres. Below 0 = it swells up instead (a floor).
@export_range(-4.0, 4.0, 0.1, "suffix:m") var bulge := 0.8:
	set(v):
		bulge = v
		_fit()
## It tears when this level event is fired (LevelEvents). A won fight fires "fight_won" in its arena.
@export var tears_with := "fight_won":
	set(v):
		tears_with = v
		LevelEvents.words_changed(self)
## Its look.
@export var look: Material:
	set(v):
		look = v
		if _skin != null:
			_skin.material_override = v
## The sound of it tearing.
@export var sound: SoundDef
## The blood that bursts out.
@export var burst: SparkLook
@export_group("")
# The same for every one of them: the Lab (F1) sets these.
@export var blood := true              ## blood bursts out as it tears, and drips after
@export_range(0.2, 10.0, 0.1) var tear_time := 1.5   ## seconds it takes to tear open

signal opened   ## it starts to tear

var torn := 0.0            ## 0 = whole, 1 = torn open
var open := false
var _skin: MeshInstance3D
var _solid: CollisionShape3D
var _drip := 0.0
var _light: Light3D        # (its light, "Light" in its scene: it comes through as it tears)
var _light_full := 0.0


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if LevelEvents.warn_unsent(self, tears_with) != "" and not _over_a_way_through():
		out.append(LevelEvents.warn_unsent(self, tears_with))
	return out


## The level event words it waits for (LevelEvents).
func hears() -> PackedStringArray:
	return PackedStringArray([tears_with]) if tears_with != "" else PackedStringArray()


# (a WayThrough tears its skin itself, when you come out of it)
func _over_a_way_through() -> bool:
	if owner == null:
		return false
	for n: Node in owner.find_children("*", "Node3D", true, false):
		if n is WayThrough and n.get_node_or_null((n as WayThrough).skin) == self:
			return true
	return false


func _ready() -> void:
	_skin = MeshInstance3D.new()
	_skin.mesh = strips()
	_skin.material_override = look
	_skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_skin, false, Node.INTERNAL_MODE_BACK)
	_light = get_node_or_null("Light") as Light3D
	if _light != null:
		_light_full = _light.light_energy
	if not Engine.is_editor_hint():
		add_to_group(LevelEvents.GROUP)
		LabKnobs.join(self)   # (its knobs in the Lab: lab_section below)
		Sfx.warm(sound)   # (made now, on another thread: made as it tears, the game stood still for 50 to 60 ms)
		var body := StaticBody3D.new()
		body.collision_layer = Layers.SOLID
		body.collision_mask = 0
		_solid = CollisionShape3D.new()
		_solid.shape = CylinderShape3D.new()
		body.add_child(_solid)
		add_child(body)
	_fit()


func on_level_event(word: String) -> void:
	if word == tears_with and word != "":
		tear()


## Tear open now (`at_once`: it already is).
func tear(at_once := false) -> void:
	if open:
		return
	open = true
	opened.emit()
	if at_once:
		torn = 1.0
		_show()
		return
	if sound != null:
		Sfx.play_def(sound, global_position, 1.0)
	if blood and burst != null:
		Fx.spray(burst, global_position, Vector3.DOWN, [])


## Grow shut again.
func heal() -> void:
	open = false


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var want := 1.0 if open else 0.0
	if torn != want:
		torn = move_toward(torn, want, delta / maxf(tear_time, 0.05))
		_show()
	if open and blood and burst != null:
		_drip -= delta
		if _drip <= 0.0:
			_drip = randf_range(0.15, 0.6)
			var way := Vector3.BACK.rotated(Vector3.UP, randf() * TAU)
			Fx.spray(burst, global_position + way * radius * 0.85 + Vector3.DOWN * 1.2, Vector3.DOWN, [], 1.0, 5, 0.15, 0.1)


func _show() -> void:
	if _skin != null:
		_skin.set_instance_shader_parameter(&"torn", torn)
	if _light != null and not Engine.is_editor_hint():
		_light.light_energy = _light_full * torn
		_light.visible = torn > 0.0
	if _solid != null and _solid.disabled != (torn >= OPEN_AT):
		_solid.set_deferred(&"disabled", torn >= OPEN_AT)


func _fit() -> void:
	if _skin == null:
		return
	_skin.set_instance_shader_parameter(&"radius", radius)
	_skin.set_instance_shader_parameter(&"bulge", bulge)
	_skin.custom_aabb = AABB(Vector3(-radius, -radius * 1.2, -radius) * 1.2, Vector3(radius, radius * 1.2, radius) * 2.4)
	if _solid != null:
		var c := _solid.shape as CylinderShape3D
		c.radius = radius + 0.3
		c.height = 0.4
		_solid.position.y = 0.2 if bulge >= 0.0 else -0.2
	_show()


## Its strips, radius 1: UV across (-1..1) and along (0 the middle, 1 the rim), the normal the way out of its strip.
static func strips() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var edges := PackedFloat32Array()
	for i in STRIPS:
		edges.append((i + rng.randf_range(-0.28, 0.28)) * TAU / STRIPS)
	edges.append(edges[0] + TAU)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STRIPS:
		var own := rng.randf()
		var mid := (edges[i] + edges[i + 1]) * 0.5
		var first := i * (ACROSS + 1) * (ALONG + 1)
		for y in ALONG + 1:
			var r := maxf(float(y) / ALONG, 0.004)
			for x in ACROSS + 1:
				var s := float(x) / ACROSS
				var a := lerpf(edges[i], edges[i + 1], s)
				st.set_uv(Vector2(s * 2.0 - 1.0, r))
				st.set_color(Color(own, 0, 0))
				st.set_normal(Vector3(sin(mid), 0, cos(mid)))
				st.add_vertex(Vector3(sin(a) * r, 0, cos(a) * r))
		for y in ALONG:
			for x in ACROSS:
				var p := first + y * (ACROSS + 1) + x
				for q: int in [p, p + ACROSS + 1, p + 1, p + 1, p + ACROSS + 1, p + ACROSS + 2]:
					st.add_index(q)
	return st.commit()


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Torn skin"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
