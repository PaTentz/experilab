class_name RifleModel
extends WeaponModel
## The assault rifle's model, a war engine you hold: a fire in a cage of four rails at the front, and on top an engine
## of four glass cells with the fire inside, each with a pale head that pumps when a bullet leaves, one after another.
## Its heat (the gun's: WeaponStats heat_shots) shows everywhere on it: the cells burn brighter, the four exhaust pipes
## along its sides go red, orange, nearly white, the screen on the engine's back counts the bullets left before it
## overheats. Overheated: the pipes flare, the screen shows nothing left, the heads stop. A Burn Out: the heads blur.
## (The one before it, with the ribs and the lamps, uses the same script: scenes/weapons/models/kept/rifle_hands_ribs.tscn.)
## The lights on the tube underneath: the next grenade is ready. Everything else that moves is in the scene's animations.

const LAMPS := 12
const HEADS := 4
const ORDER := [0, 3, 1, 2]   ## (which head pumps, bullet after bullet: like an engine's firing order)

## How bright the fire is when it's cold (1 = as bright as when it shoots).
@export_range(0.0, 1.0, 0.01) var calm_embers := 0.12
## How brightly it lights the pale plates from the inside as it shoots.
@export_range(0.0, 10.0, 0.1) var rib_light := 1.8
## How far a head jumps up its cylinder when its bullet leaves, in metres.
@export_range(0.0, 0.05, 0.001) var pump := 0.014
## How long a head takes to come back down, in seconds.
@export_range(0.01, 0.5, 0.005) var pump_time := 0.11

@onready var _lamps: GeometryInstance3D = _either(^"%Cells", ^"%Lamps")
@onready var _embers: GeometryInstance3D = _either(^"%Core", ^"%Embers")
@onready var _ribs: GeometryInstance3D = _either(^"%Spine", ^"%Ribs")
@onready var _ready_lights: GeometryInstance3D = %Ready
@onready var _screen: GeometryInstance3D = get_node_or_null(^"%Screen")
@onready var _hot: Array[Node] = find_children("*", "MeshInstance3D").filter(func(n: Node) -> bool: return n.is_in_group(&"gets_hot"))
@onready var _heads: Array[Node3D] = _find_heads()

var heat := 0.0       ## 0 cold, 1 overheated (the gun's)
var _stopped := false
var _burning := false
var _flare := 0.0     ## 1 as a bullet leaves
var _loaded := 1.0    ## the grenade: 1 ready
var _shots := 0
var _pumps: Array[float] = [0.0, 0.0, 0.0, 0.0]   ## each head: 1 as its bullet leaves
var _rests: Array[Vector3] = []
var _shown := Vector3(-1, -1, -1)


func _either(a: NodePath, b: NodePath) -> GeometryInstance3D:   # (the new names, or the ribbed one's)
	var n := get_node_or_null(a)
	return (n if n != null else get_node(b)) as GeometryInstance3D


func _find_heads() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for i in HEADS:
		var h := get_node_or_null("Head%d" % (i + 1)) as Node3D
		if h != null:
			out.append(h)
			_rests.append(h.position)
	return out


func fired() -> void:
	super()
	_flare = 1.0
	if not _heads.is_empty():
		_pumps[ORDER[_shots % HEADS] % _heads.size()] = 1.0
	_shots += 1


func show_second(rested: float) -> void:
	_loaded = rested


func show_heat(h: float, stopped: bool, burning: bool) -> void:
	heat = h
	_stopped = stopped
	_burning = burning


func animate(delta: float) -> void:
	super(delta)
	_flare = move_toward(_flare, 0.0, delta / 0.12)
	var t := Time.get_ticks_msec() * 0.001
	for i in _heads.size():   # (each head: up as its bullet leaves, back down)
		_pumps[i] = move_toward(_pumps[i], 0.0, delta / pump_time)
		var up := pump * (_pumps[i] * _pumps[i] if not _stopped else 0.0)
		if _burning:   # (a Burn Out: they all blur)
			up = pump * (0.5 + 0.5 * sin(t * 90.0 + i * 1.7))
		_heads[i].position = _rests[i] + _heads[i].basis.y * up
	var burn := lerpf(calm_embers, 1.0, maxf(_flare, heat * 0.8))
	if _burning:
		burn = 1.0
	_embers.set_instance_shader_parameter(&"life", burn)
	_embers.set_instance_shader_parameter(&"heat", _flare * 0.6 + (0.5 if _burning else 0.0))
	_ribs.set_instance_shader_parameter(&"inner_light", burn * rib_light)
	_ready_lights.set_instance_shader_parameter(&"life", 1.0 if _loaded >= 1.0 else 0.0)
	_lamps.set_instance_shader_parameter(&"heat", _flare * 0.3 + heat * heat * 0.9 if not _stopped else 0.7 + 0.7 * sin(t * 18.0))   # (overheated: they throb)
	if _heads.is_empty():   # (the ribbed one: its twelve lamps fill one after another)
		var on := ceilf(heat * LAMPS - 0.2)
		_lamps.set_instance_shader_parameter(&"dark_from", on)
		_lamps.set_instance_shader_parameter(&"dark_count", LAMPS - on)
	var pipes := pow(heat, 0.6)
	if _stopped:   # (overheated: the pipes flare white and cool with the gun)
		pipes = minf(1.0, 0.75 + heat * 0.5)
	for m in _hot:
		(m as GeometryInstance3D).set_instance_shader_parameter(&"inner_light", pipes)
	if _screen != null and stats != null and stats.heat_shots > 0:   # (bullets left before it overheats)
		var left := 0.0 if _stopped else ceilf((1.0 - heat) * stats.heat_shots - 0.001)
		var k := Vector3(left, 1.0 - heat, _flare)
		if k != _shown:
			_shown = k
			_screen.set_instance_shader_parameter(&"number", left)
			_screen.set_instance_shader_parameter(&"share", 1.0 - heat)
			_screen.set_instance_shader_parameter(&"heat", _flare * _flare)
