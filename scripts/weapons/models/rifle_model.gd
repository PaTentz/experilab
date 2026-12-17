class_name RifleModel
extends WeaponModel
## The assault rifle's model (the hand cannon's long sibling): a fire in a cage of four rails, nearly out till you hold
## the trigger. Every bullet makes it hotter: the coils round the fire go red, the twelve cells in its magazine fill
## one after another, the fire burns up and lights the pale plates down its back. It cools as soon as you stop.
## (The one before it, with the ribs and the lamps, uses the same script: scenes/weapons/models/kept/rifle_hands_ribs.tscn.) Only a look: it never stops shooting. The lights on the tube underneath: the next grenade is
## ready. Everything that moves is in the scene's animations.

const LAMPS := 12

## How much hotter one bullet makes it (1 = red hot at once). 0.03 = about 4 seconds of holding the trigger.
@export_range(0.0, 1.0, 0.005) var heat_per_shot := 0.03
## How fast it cools, once it starts: 0.4 = two and a half seconds from red hot to cold.
@export_range(0.05, 3.0, 0.05) var cooling := 0.4
## Seconds after the last bullet before it starts cooling.
@export_range(0.0, 2.0, 0.05) var cools_after := 0.25
## How bright the fire is at rest (1 = as bright as when it shoots).
@export_range(0.0, 1.0, 0.01) var calm_embers := 0.12
## How brightly it lights the pale plates from the inside as it shoots.
@export_range(0.0, 10.0, 0.1) var rib_light := 1.8

@onready var _lamps: GeometryInstance3D = _either(^"%Cells", ^"%Lamps")
@onready var _embers: GeometryInstance3D = _either(^"%Core", ^"%Embers")
@onready var _ribs: GeometryInstance3D = _either(^"%Spine", ^"%Ribs")
@onready var _ready_lights: GeometryInstance3D = %Ready
@onready var _hot: Array[Node] = find_children("*", "MeshInstance3D").filter(func(n: Node) -> bool: return n.is_in_group(&"gets_hot"))

var heat := 0.0       ## 0 cold, 1 red hot
var _since := 99.0    ## seconds since the last bullet
var _flare := 0.0     ## 1 as a bullet leaves
var _loaded := 1.0    ## the grenade: 1 ready
var _shown_heat := -1.0


func _either(a: NodePath, b: NodePath) -> GeometryInstance3D:   # (the new names, or the ribbed one's)
	var n := get_node_or_null(a)
	return (n if n != null else get_node(b)) as GeometryInstance3D


func fired() -> void:
	super()
	heat = minf(heat + heat_per_shot, 1.0)
	_since = 0.0
	_flare = 1.0


func show_second(rested: float) -> void:
	_loaded = rested


func animate(delta: float) -> void:
	super(delta)
	_since += delta
	_flare = move_toward(_flare, 0.0, delta / 0.12)
	if _since > cools_after:
		heat = move_toward(heat, 0.0, cooling * delta)
	var burn := lerpf(calm_embers, 1.0, maxf(_flare, heat * 0.75))
	_embers.set_instance_shader_parameter(&"life", burn)
	_embers.set_instance_shader_parameter(&"heat", _flare * 0.6)
	_ribs.set_instance_shader_parameter(&"inner_light", burn * rib_light)
	_ready_lights.set_instance_shader_parameter(&"life", 1.0 if _loaded >= 1.0 else 0.0)
	if is_equal_approx(heat, _shown_heat):
		return
	_shown_heat = heat
	var on := ceilf(heat * LAMPS - 0.2)
	_lamps.set_instance_shader_parameter(&"dark_from", on)
	_lamps.set_instance_shader_parameter(&"dark_count", LAMPS - on)
	for m in _hot:
		(m as GeometryInstance3D).set_instance_shader_parameter(&"inner_light", pow(heat, 0.6))
