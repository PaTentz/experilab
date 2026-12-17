class_name RifleModel
extends WeaponModel
## The assault rifle's model, a war engine you hold: a fire in a cage of four rails at the front, and on top an engine
## of four glass cylinders with the fire inside, each with a pale head: with every bullet one plunges into the block and
## comes back up, one after another, like pistons.
## Its heat (the gun's: WeaponStats heat_shots) shows everywhere on it: the cells burn brighter, the four exhaust pipes
## along its sides go red, orange, nearly white, the screen on the engine's back counts the bullets left before it
## overheats. Overheated: the pipes flare, the screen shows nothing left, the pistons stop. A Burn Out: they blur.
## (The one before it, with the ribs and the lamps, uses the same script: scenes/weapons/models/kept/rifle_hands_ribs.tscn.)
## The lights on the tube underneath: the next grenade is ready. Everything else that moves is in the scene's animations.

const LAMPS := 12
const PISTONS := 4
const ORDER := [0, 3, 1, 2]   ## (which piston plunges, bullet after bullet: like an engine's firing order)

## How bright the fire is when it's cold (1 = as bright as when it shoots).
@export_range(0.0, 1.0, 0.01) var calm_embers := 0.12
## How brightly it lights the pale plates from the inside as it shoots.
@export_range(0.0, 10.0, 0.1) var rib_light := 1.8
## How deep a cylinder plunges into the block when its bullet leaves, in metres (its glass is about 0.084 long).
@export_range(0.0, 0.1, 0.001) var pump := 0.04
## How long it takes to come back up, in seconds. More = slower, heavier pistons.
@export_range(0.01, 0.5, 0.005) var pump_time := 0.15

@onready var _glass: Array[Node] = find_children("*", "MeshInstance3D").filter(func(n: Node) -> bool: return n.is_in_group(&"engine_glass"))
@onready var _lamps: GeometryInstance3D = get_node_or_null(^"%Lamps")   # (the ribbed one's)
@onready var _embers: GeometryInstance3D = _either(^"%Core", ^"%Embers")
@onready var _ribs: GeometryInstance3D = _either(^"%Spine", ^"%Ribs")
@onready var _ready_lights: GeometryInstance3D = %Ready
@onready var _screen: GeometryInstance3D = get_node_or_null(^"%Screen")
@onready var _hot: Array[Node] = find_children("*", "MeshInstance3D").filter(func(n: Node) -> bool: return n.is_in_group(&"gets_hot"))
@onready var _heads: Array[Node3D] = _find_pistons()   ## (the cylinders, each with its head)

var heat := 0.0       ## 0 cold, 1 overheated (the gun's)
var _stopped := false
var _burning := false
var _flare := 0.0     ## 1 as a bullet leaves
var _loaded := 1.0    ## the grenade: 1 ready
var _shots := 0
var _pumps: Array[float] = [0.0, 0.0, 0.0, 0.0]   ## each cylinder: 1 as its bullet leaves
var _rests: Array[Vector3] = []
var _shown := Vector3(-1, -1, -1)


func _either(a: NodePath, b: NodePath) -> GeometryInstance3D:   # (the new names, or the ribbed one's)
	var n := get_node_or_null(a)
	return (n if n != null else get_node(b)) as GeometryInstance3D


func _find_pistons() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for i in PISTONS:
		var h := get_node_or_null("Cyl%d" % (i + 1)) as Node3D
		if h != null:
			out.append(h)
			_rests.append(h.position)
	return out


func fired() -> void:
	super()
	_flare = 1.0
	if not _heads.is_empty():
		_pumps[ORDER[_shots % PISTONS] % _heads.size()] = 1.0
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
	for i in _heads.size():   # (each cylinder: into the block as its bullet leaves, back up)
		_pumps[i] = move_toward(_pumps[i], 0.0, delta / pump_time)
		var down := pump * (_pumps[i] * _pumps[i] if not _stopped else 0.0)
		if _burning:   # (a Burn Out: they all blur)
			down = pump * (0.5 + 0.5 * sin(t * 90.0 + i * 1.7))
		_heads[i].position = _rests[i] - _heads[i].basis.y * down
	var burn := lerpf(calm_embers, 1.0, maxf(_flare, heat * 0.8))
	if _burning:
		burn = 1.0
	_embers.set_instance_shader_parameter(&"life", burn)
	_embers.set_instance_shader_parameter(&"heat", _flare * 0.6 + (0.5 if _burning else 0.0))
	_ribs.set_instance_shader_parameter(&"inner_light", burn * rib_light)
	_ready_lights.set_instance_shader_parameter(&"life", 1.0 if _loaded >= 1.0 else 0.0)
	var glow := _flare * 0.3 + heat * heat * 0.9 if not _stopped else 0.7 + 0.7 * sin(t * 18.0)   # (overheated: they throb)
	for g in _glass:
		(g as GeometryInstance3D).set_instance_shader_parameter(&"heat", glow)
	if _lamps != null:   # (the ribbed one: its twelve lamps fill one after another)
		var on := ceilf(heat * LAMPS - 0.2)
		_lamps.set_instance_shader_parameter(&"dark_from", on)
		_lamps.set_instance_shader_parameter(&"dark_count", LAMPS - on)
		_lamps.set_instance_shader_parameter(&"heat", glow)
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
