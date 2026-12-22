class_name Abilities
extends Node
## Your moves (Ability), built from KINDS, run inside the player's physics step: the player
## calls each phase below at its place, and this asks every move in KINDS order.

## Every move, in the order they're asked (online they're known by id, so the order is free).
## The order matters where moves meet: the slide key changes your height before the wall
## probe; jumps go wall kick, then saved jump, then double jump. A new move: put it where its
## hooks belong (usually the end).
const KINDS: Array[Script] = [
	preload("res://scripts/abilities/slam.gd"),
	preload("res://scripts/abilities/dash.gd"),
	preload("res://scripts/abilities/mantle.gd"),
	preload("res://scripts/abilities/slide.gd"),
	preload("res://scripts/abilities/wallrun.gd"),
	preload("res://scripts/abilities/air_jump.gd"),
	preload("res://scripts/abilities/double_jump.gd"),
	preload("res://scripts/abilities/swim.gd"),
	preload("res://scripts/abilities/fist.gd"),     # the fist
	preload("res://scripts/abilities/grapple/grapple.gd"),   # the hook: LAST (after a dash has had its say on the rope; it drives after the dash)
]

var player: Player
var _list: Array[Ability] = []


func _init(p: Player = null) -> void:
	player = p
	for kind in KINDS:   # built now (not in _ready): the player reads them from its own _ready on
		var a: Ability = kind.new()
		a.player = player
		a.name = String(a.id).capitalize().replace(" ", "")
		_list.append(a)
		add_child(a)


## Every move (the Lab, the online hookup).
func all() -> Array[Ability]:
	return _list


func get_ability(id: StringName) -> Ability:
	for a in _list:
		if a.id == id:
			return a
	return null


func tick(delta: float, on_floor: bool) -> void:
	for a in _list:
		a.tick(delta, on_floor)


func frame(delta: float) -> void:
	for a in _list:
		a.frame(delta)


## After your step (the player's last call each physics tick). A move whose hands are off
## (Player._sync_hands switches its processing off) sits it out.
func after_step(delta: float) -> void:
	for a in _list:
		if a.can_process():
			a.after_step(delta)


## Every move of this phase gets its chance to start.
func start(phase: Ability.Phase, on_floor: bool, hvel: Vector3, wish: Vector3) -> void:
	for a in _list:
		if a.phase == phase:
			a.try_start(on_floor, hvel, wish)


## The move moving you right now instead of running (null: none).
func driver() -> Ability:
	for a in _list:
		if a.drives():
			return a
	return null


## The move setting your fall right now (null: none).
func faller() -> Ability:
	for a in _list:
		if a.holds_fall():
			return a
	return null


func before_move(on_floor: bool, hvel: Vector3) -> Vector3:
	for a in _list:
		hvel = a.before_move(on_floor, hvel)
	return hvel


## The first move that takes over ground movement this step (its flat velocity), or null.
func ground(delta: float, hvel: Vector3, wish: Vector3) -> Variant:
	for a in _list:
		var v: Variant = a.ground(delta, hvel, wish)
		if v != null:
			return v
	return null


## The first move that takes over air control this step (its flat velocity), or null.
func air(delta: float, hvel: Vector3, wish: Vector3) -> Variant:
	for a in _list:
		var v: Variant = a.air(delta, hvel, wish)
		if v != null:
			return v
	return null


## The first move that answers a jump press (its flat velocity), or null.
func jump(hvel: Vector3, wish: Vector3) -> Variant:
	for a in _list:
		var v: Variant = a.jump(hvel, wish)
		if v != null:
			return v
	return null


func jumped_off_ground(hvel: Vector3) -> Vector3:
	for a in _list:
		hvel = a.jumped_off_ground(hvel)
	return hvel


func refill_air() -> void:
	for a in _list:
		a.refill_air()


## The move running your whole step right now (null: none).
func step_owner() -> Ability:
	for a in _list:
		if a.owns_step():
			return a
	return null


func untouchable() -> bool:
	for a in _list:
		if a.untouchable():
			return true
	return false


func stops_jumps() -> bool:
	for a in _list:
		if a.stops_jumps():
			return true
	return false


## A move in the way of starting another (but `except`): mid-dash, mid-slam, mid-climb.
func busy(except: Ability = null) -> bool:
	for a in _list:
		if a != except and a.blocks_others():
			return true
	return false


func landed(fall: float) -> void:
	for a in _list:
		a.landed(fall)


## A hit is coming: does a move make it miss?
func evades(hit: HitInfo) -> bool:
	for a in _list:
		if a.evades(hit):
			return true
	return false


## End every move but `keep` (starting one that takes over).
func cancel_others(keep: Ability) -> void:
	for a in _list:
		if a != keep:
			a.cancel()


func cancel_all() -> void:
	cancel_others(null)


func reset_all() -> void:
	for a in _list:
		a.reset()


## Online: a friend's move, shown on their stand-in (Ability.show_remote of its kind). False: no
## move has that id (junk, or a newer game's move).
static func show_remote(id: StringName, kind: String, args: Array, r: Node3D, at: Vector3) -> bool:
	for k in KINDS:
		var a: Ability = k.new()
		if a.id == id:
			a.show_remote(kind, args, r, at)
			a.free()
			return true
		a.free()
	return false
