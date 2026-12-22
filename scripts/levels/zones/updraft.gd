@tool
@icon("res://assets/editor_icons/zone.svg")
class_name Updraft
extends Area3D
## A column of rising air: stand or fly into it and it carries you up to its top, easing
## off near the top so you float out instead of being shot past it. Entering gives your air
## jumps back (refresh_air), so a column is also a way back up after a fall.
## Its base is at its position; it rises `height` metres. Place them in the editor (you see the
## column there); Lab > Updrafts tunes them all.

const LOOK := preload("res://assets/materials/updraft.tres")   ## what it looks like with no `look` of its own

@export_group("Placed")
@export_custom(PROPERTY_HINT_RANGE, "1,200,0.5,or_greater,suffix:m") var height := 10.0:   ## how high it carries you, from its base
	set(v):
		height = v
		_preview()
@export_custom(PROPERTY_HINT_RANGE, "0.5,10,0.1,suffix:m") var radius := 1.8:   ## how wide the column is
	set(v):
		radius = v
		_preview()
## It comes on when this level event is fired (LevelEvents; a fight that's won...). Empty = on from the start.
@export var starts_with := "":
	set(v):
		starts_with = v
		LevelEvents.words_changed(self)
## It stops for good when this level event is fired. Empty = never.
@export var stops_with := "":
	set(v):
		stops_with = v
		LevelEvents.words_changed(self)
## It breathes: on for this many seconds, then off for the next number. 0 = always on.
@export_range(0.0, 60.0, 0.5, "suffix:s") var out_for := 0.0:
	set(v):
		out_for = v
		update_configuration_warnings()
@export_range(0.0, 60.0, 0.5, "suffix:s") var in_for := 0.0:   ## (how long it's off between two breaths)
	set(v):
		in_for = v
		update_configuration_warnings()
## What its column looks like. Empty = the plain one.
@export var look: Material
@export_group("")
# The same for every one of them: the Lab (F1) sets these.
@export var enabled := true          ## updrafts lift you (off: they're just a glow)
@export var lift_speed := 15.0       ## how fast the column carries you up, in m/s
@export var lift_accel := 70.0       ## how quickly you reach that speed (higher = a sharper kick upward)
@export var ease_top := 3.0          ## over the last this-many metres the lift fades out, so you float off the top
@export var refresh_air := true      ## entering a column gives your air jump and double jump back

var blowing := true      ## it lifts now (its events and its breathing; `enabled` is the Lab's)
var strength := 1.0      ## how much of its look shows, 0..1
var _called := true      # (its event came, and not the one that ends it)
var _breath := 0.0
var _column: MeshInstance3D
var _inside: Array[CharacterBody3D] = []


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	for word in hears():
		if LevelEvents.warn_unsent(self, word) != "":
			out.append(LevelEvents.warn_unsent(self, word))
	if (out_for > 0.0) != (in_for > 0.0):
		out.append("It only breathes with both numbers set, Out For and In For: like this it's always on.")
	return out


## The level event words it waits for (LevelEvents).
func hears() -> PackedStringArray:
	var out := PackedStringArray()
	for word: String in [starts_with, stops_with]:
		if word != "":
			out.append(word)
	return out


func _ready() -> void:
	if Engine.is_editor_hint():
		create_shape_owner(self)   # (its shape is made in the game: this stops Godot's warning that it has none)
		_preview()
		return
	add_to_group("updrafts")
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)
	collision_layer = 0
	collision_mask = Layers.PLAYER   # the player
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
	_column = _build_visual()
	if starts_with != "" or stops_with != "":
		add_to_group(LevelEvents.GROUP)
	_called = starts_with == ""
	blowing = _called
	strength = 1.0 if blowing else 0.0
	_show()


func on_level_event(word: String) -> void:
	if word == starts_with and word != "":
		_called = true
		_breath = 0.0
	if word == stops_with and word != "":
		_called = false


# Its events, its breathing, and how much of it you see.
func _breathe(delta: float) -> void:
	var now := _called
	if now and out_for > 0.0 and in_for > 0.0:
		_breath = fmod(_breath + delta, out_for + in_for)
		now = _breath < out_for
	if now and not blowing and enabled:
		for b in _inside:
			_entered(b)
	blowing = now
	var want := 1.0 if blowing else 0.0
	if strength != want:
		strength = move_toward(strength, want, delta * 1.6)
		_show()


func _show() -> void:
	if _column != null:
		_column.visible = strength > 0.01
		if look != null:
			_column.set_instance_shader_parameter(&"strength", strength)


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
	mi.material_override = look if look != null else LOOK
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, height * 0.5, 0)
	add_child(mi, false, Node.INTERNAL_MODE_BACK)
	return mi


func _on_enter(body: Node3D) -> void:
	if not body.is_in_group("player") or not body is CharacterBody3D:
		return
	_inside.append(body as CharacterBody3D)
	if blowing:
		_entered(body)


func _entered(body: Node3D) -> void:
	if not is_instance_valid(body):
		return
	if enabled and refresh_air and body.has_method("refresh_air"):
		body.call("refresh_air")
	if enabled:
		Sfx.play("vent", global_position + Vector3.UP * minf(height, 3.0), 0.5)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_breathe(delta)
	if not enabled or not blowing:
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
		if b is Player:
			(b as Player).hold_updraft()   # (the same lift however heavy your jump is)


## The upward speed the column pushes toward at this height: full speed, easing to zero
## over the last ease_top metres.
func lift_at(y: float) -> float:
	var left := global_position.y + height * global_basis.get_scale().y - y   # (a scaled column: its top where it shows)
	return lift_speed * clampf(left / maxf(ease_top, 0.01), 0.0, 1.0)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Updrafts"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
