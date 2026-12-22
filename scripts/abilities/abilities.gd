class_name Abilities
extends PlayerPart
## Your moves: the nodes under Abilities in player.tscn (each an Ability). The Player calls the functions below at their place
## in its physics step, and each one asks every move, from the top node to the bottom one.
##
## THE ORDER OF THE NODES IS A RULE OF THE GAME. Where two moves answer the same question, the upper one goes first:
##   starting early (before ledge grabs)   Slam, then Mantle
##   starting late (right before you move)   Dash, then Grapple: the hook asks what the dash did with your rope
##   moving you instead of running   Dash, then Swim, then Grapple: a dash works in water and on the rope
##   before ordinary moving   Slide, then Wallrun: the slide key changes your height before the wall is looked for
##   answering a jump in the air   Wallrun (the wall kick), then AirJump (the saved jump), then DoubleJump
##   after your step   Fist, then Grapple: the hook flies and catches last of all
## The `abilities` checks hold these pairs (tests/smoke/movement.gd).
##
## WHAT ENDS A MOVE. give_way(): you're thrown, or another move starts. stop(): you're knocked out of it.
##                  give_way            stop
##   Slam, Dash     over                over
##   Mantle         the climb goes on   over: you fall
##   Slide          goes on             over: you stay low until there's room to stand
##   Wallrun        the next step decides   over
##   Swim           lets the throw happen for a moment, then you swim again (both)
##   Grapple        the rope stays, but doesn't move you for the rest of this step   lets go, and it's away at once
##   Fist           the punch goes on   over
##   the jumps      nothing to end
## Whoever wants more says it by name: a throw ends a slide and a double jump's own arc (Player.launch), a dash lets go of the
## rope and the wall (Dash.start).
##
## A new move:
##   1. A script that extends Ability: its id, lab_section and phase in _init, its settings as @exports, and the functions it
##      answers. Its settings show up in the Lab by themselves.
##   2. Its node under Abilities in player.tscn, where the order above wants it (above Grapple), with an editor_description.
##   3. Its line in KINDS, at the same place.
##   4. A typed variable on Player next to the others, so everything else can say player.<id>.
##   5. If it shakes or kicks the view: its settings in MoveFeel, and its file in the list of the `movefeel` check
##      (tests/smoke/feel.gd).
##   6. If weapons and effects should know you're in it: a flag in PlayerState (state_flags).
## Its signals are its own (Dash and the others that announce themselves on Player are older); a moment others should hear of
## goes through player.did.

## Every move's script, in the nodes' order: a friend's move is shown online without a player of theirs here (show_remote).
const KINDS: Array[Script] = [
	preload("res://scripts/abilities/slam.gd"),
	preload("res://scripts/abilities/dash.gd"),
	preload("res://scripts/abilities/mantle.gd"),
	preload("res://scripts/abilities/slide.gd"),
	preload("res://scripts/abilities/wallrun.gd"),
	preload("res://scripts/abilities/air_jump.gd"),
	preload("res://scripts/abilities/double_jump.gd"),
	preload("res://scripts/abilities/swim.gd"),
	preload("res://scripts/abilities/fist.gd"),
	preload("res://scripts/abilities/grapple/grapple.gd"),
]

var _list: Array[Ability] = []


func setup() -> void:
	for n in get_children():
		var a := n as Ability
		if a != null:
			a.player = player
			_list.append(a)
	for a in _list:
		a.setup()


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
## (Player.sync_hands switches its processing off) sits it out.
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


## `starting` takes over: every other move makes way.
func make_way_for(starting: Ability) -> void:
	for a in _list:
		if a != starting:
			a.give_way()


## You're thrown: every move makes way.
func make_way() -> void:
	make_way_for(null)


## You're knocked out of whatever you were doing.
func stop_all() -> void:
	for a in _list:
		a.stop()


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
