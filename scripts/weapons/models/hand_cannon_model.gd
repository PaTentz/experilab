class_name HandCannonModel
extends WeaponModel
## The pistol's model: its twelve cells go dark one by one as you shoot (the one under the top strap first, then
## the drum turns it out to your side), come back lit one after another while it's reloaded, and what burns in its
## barrel flares with every shot and sinks as the drum empties. Its screen (if it has one) shows what's left.
## No ammo in the game: every cell stays lit, and the screen shows its pulse instead, jumping with each shot.
## Charging its charged shot (right mouse): the cells and the fire swell brighter and brighter, its prongs creep open.
## Everything that moves is in the scene's animations.

const CELLS := 12

## How bright what burns inside lights its iron ribs. 0 = not at all.
@export_range(0.0, 6.0, 0.1) var glow := 1.6
## How long the fire stays flared up after a shot, seconds.
@export_range(0.02, 1.5, 0.01) var flare_time := 0.28
## What's left of its fire with an empty drum (1 = it never sinks).
@export_range(0.0, 1.0, 0.05) var empty_fire := 0.12
## When in the reload (0 to 1) the fresh cells light up: the first, and the last.
@export var lights_up := Vector2(0.50, 0.80)

@onready var _cells: GeometryInstance3D = %Cells
@onready var _screen: GeometryInstance3D = get_node_or_null(^"%Screen")
@onready var _fires: Array[Node] = find_children("*", "MeshInstance3D").filter(func(n: Node) -> bool: return n.is_in_group(&"burns"))
@onready var _iron: Array[Node] = find_children("*", "MeshInstance3D").filter(func(n: Node) -> bool: return n.is_in_group(&"lit_from_inside"))

var _dark := 0        ## how many cells are dark
var _heat := 0.0      ## 1 as a shot leaves, 0 when the fire is calm again
var _life := 1.0
var _left := CELLS
var _full := CELLS
var _charge := 0.0    ## its charged shot, 0..1 while you hold right mouse
var _opened := false  ## its prongs are open (charging)
@onready var _prongs: Array[Node] = find_children("Claw*", "Node3D", false)


func show_rounds(left: int, full: int) -> void:
	_left = left
	_full = maxi(full, 1)
	_dark = 0 if left < 0 else CELLS - clampi(ceili(float(left) / maxf(full, 1) * CELLS), 0, CELLS)


func fired() -> void:
	super()
	_heat = 1.0


func show_state(delta: float, charge: float, busy: bool) -> void:
	_charge = charge
	super(delta, charge, busy)


func animate(delta: float) -> void:
	super(delta)
	var dark := _dark
	var first := 0 if shot_phase() >= 0.0 else 1   # (the drum is still turning: the one that just went out is at the top)
	if _reload_k >= lights_up.x:
		dark = CELLS - int(CELLS * clampf(inverse_lerp(lights_up.x, lights_up.y, _reload_k), 0.0, 1.0))
		first = 0
	_heat = move_toward(_heat, 0.0, delta / flare_time)
	_life = lerpf(_life, lerpf(empty_fire, 1.0, 1.0 - float(dark) / CELLS), 1.0 - exp(-8.0 * delta))
	_cells.set_instance_shader_parameter(&"dark_from", float(first))
	_cells.set_instance_shader_parameter(&"dark_count", float(dark))
	var c := _charge * _charge
	_cells.set_instance_shader_parameter(&"heat", maxf(_heat * 0.25, c * 1.6))
	for f in _fires:
		(f as GeometryInstance3D).set_instance_shader_parameter(&"life", minf(_life + c, 1.6))
		(f as GeometryInstance3D).set_instance_shader_parameter(&"heat", maxf(_heat * _heat, c * 0.7 + (0.15 * sin(Time.get_ticks_msec() * 0.04) if _charge >= 1.0 else 0.0)))
	if _shot_t < 0.0 and (_charge > 0.0 or _opened):   # (charging: the prongs creep open; a shot's or a reload's animation has them otherwise)
		_opened = _charge > 0.0
		for p in _prongs:
			var bone := p.get_child(0) as Node3D if p.get_child_count() > 0 else null
			if bone != null:
				bone.rotation.x = 0.45 * c
	if _screen != null:   # (reloading: it counts up as the cells light)
		var left := float(_left) if _reload_k < lights_up.x else float(_full) * (CELLS - dark) / CELLS
		_screen.set_instance_shader_parameter(&"number", left)
		_screen.set_instance_shader_parameter(&"share", left / _full if _left >= 0 else _heat)
		_screen.set_instance_shader_parameter(&"heat", maxf(_heat * _heat, c))
	for m in _iron:
		(m as GeometryInstance3D).set_instance_shader_parameter(&"inner_light", glow * (_life + maxf(_heat * _heat, c) * 2.5))
