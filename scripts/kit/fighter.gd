class_name Fighter
extends CharacterBody3D
## Every enemy and boss built on the fight kit (docs/boss_kit.md): the root of its scene. Any
## tier, any body. What it is comes from its FighterDef (`def`); its parts are children found
## by name:
##   Shape    the CollisionShape3D of its body (a capsule: where your hits land)
##   Body     what you see (the animations move it)
##   Moves    an AnimationPlayer with one animation per move, named like the move's id
##   Mover    how it gets around (WalkMover...; none = it stands its ground)
##   HitShape nodes anywhere under it: where its moves hit (named; HitDef.shape)
##
## The loop: it notices you, walks to its distance, picks a move (MovePicker). The move's
## animation does the timing: its method track calls tell() (the wind-up starts: its sound),
## strike_on("Shape") / strike_off("Shape") (the hit is live), step(speed) / stop() (it
## moves with the swing), chain() (a follow-up may start here) and recover() (your opening).
## When the animation ends it rests a moment and picks again.
##
## Your hits arrive as one HitInfo (receive_hit), from Combat.strike like every weapon's.

signal move_started(id: StringName)
signal move_ended(id: StringName)
signal struck(hit: HitInfo)   ## one of its hits landed on you (before your dodge or guard: see hit.amount vs what you lost)
signal died

enum Stage { NONE, TELL, STRIKE, RECOVER }

@export var def: FighterDef
## Off: it stands there and does nothing on its own (practice, tests). Moves can still be
## started by hand (force_move).
@export var brain_on := true
## Seconds the body stays after it dies (then it's gone).
@export var corpse_time := 1.0

var health: HealthComponent
var target: Node3D            ## who it fights (you)
var situation := &"idle"      ## idle (hasn't seen you), fight, move (doing one), dead
var phase := 1                ## its phase (PhaseDef comes with the body step)
var move: MoveDef             ## the move it's doing, or null
var stage := Stage.NONE       ## where in that move it is
var rng := RandomNumberGenerator.new()
var cooling := {}             ## move id -> seconds before it may be used again

var _by_id := {}
var _anim: AnimationPlayer
var _mover: Mover
var _shape: CollisionShape3D
var _hit_shapes := {}         ## name -> HitShape
var _live := {}               ## shape name -> HitDef (switched on now)
var _landed := {}             ## shape name -> true once it hit you this time it's on
var _rest := 0.0
var _step := 0.0
var _hsm: LimboHSM
var _states := {}


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("fighters")
	if def == null:
		def = FighterDef.new()
	collision_layer = 1   # bullets, the grapple and the world all see it
	collision_mask = 1
	rng.randomize()
	for m in def.moves:
		if m != null:
			_by_id[m.id] = m
	health = get_node_or_null("HealthComponent") as HealthComponent
	if health == null:
		health = HealthComponent.new()
		health.name = "HealthComponent"
		health.max_health = def.max_health
		add_child(health)
	health.died.connect(func(_crit: bool) -> void: _die())
	_anim = get_node_or_null("Moves") as AnimationPlayer
	if _anim != null:
		_anim.animation_finished.connect(_on_anim_done)
	_mover = get_node_or_null("Mover") as Mover
	_shape = get_node_or_null("Shape") as CollisionShape3D
	for n in find_children("*", "HitShape", true, false):
		_hit_shapes[StringName(n.name)] = n
	_build_brain()


func _build_brain() -> void:
	_hsm = LimboHSM.new()
	_hsm.name = "Brain"
	_hsm.update_mode = LimboHSM.MANUAL
	add_child(_hsm)
	_add_state(&"idle", func() -> void: pass, _idle_update)
	_add_state(&"fight", func() -> void: pass, _fight_update)
	_add_state(&"move", func() -> void: pass, _move_update)
	_add_state(&"dead", func() -> void: velocity = Vector3.ZERO, func(_d: float) -> void: pass)
	for s: StringName in _states:
		_hsm.add_transition(_hsm.ANYSTATE, _states[s], s)
	_hsm.initial_state = _states[&"idle"]
	_hsm.initialize(self)
	_hsm.set_active(true)


func _add_state(id: StringName, on_enter: Callable, on_update: Callable) -> void:
	var s := LimboState.new().named(String(id)).call_on_enter(on_enter).call_on_update(on_update)
	_hsm.add_child(s)
	_states[id] = s


func _go(s: StringName) -> void:
	situation = s
	_hsm.dispatch(s)


func _physics_process(delta: float) -> void:
	if situation == &"dead":
		return
	if target == null or not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node3D
	for id: StringName in cooling.keys():
		cooling[id] = maxf(float(cooling[id]) - delta, 0.0)
	_hsm.update(delta)
	move_and_slide()
	for s: StringName in _live:
		_check_hit(s)


# ---------------------------------------------------------------- situations

func _idle_update(delta: float) -> void:
	_hold(delta)
	if brain_on and target != null and _dist() <= def.sight_range:
		_go(&"fight")


func _fight_update(delta: float) -> void:
	if not brain_on or target == null:
		_hold(delta)
		return
	_turn_to_target(def.turn_speed, delta)
	var d := _dist()
	if d > def.keep_distance + 0.5:
		_walk(target.global_position, def.walk_speed, delta)
	elif d < def.keep_distance * 0.5:   # much too close: a step back
		_walk(global_position + _flat_to_target() * -2.0, def.walk_speed * 0.6, delta)
	else:
		_hold(delta)
	_rest -= delta
	if _rest <= 0.0 and _target_alive():
		var m := MovePicker.pick(def.moves, &"fight", phase, d, angle_to_target(), cooling, rng)
		if m != null:
			start_move(m)


func _move_update(delta: float) -> void:
	match stage:
		Stage.TELL, Stage.NONE:
			_turn_to_target(move.track_tell if move != null else 0.0, delta)
		Stage.STRIKE:
			_turn_to_target(move.track_strike if move != null else 0.0, delta)
	if _step != 0.0:
		var fwd := -global_basis.z
		velocity.x = fwd.x * _step
		velocity.z = fwd.z * _step
		if _mover != null:
			_mover.fall(self, delta)
	else:
		_hold(delta)


# ---------------------------------------------------------------- moves

## Start a move now (the picker does this; practice and tests can too). False if it has no
## animation or it's dead.
func start_move(m: MoveDef) -> bool:
	if m == null or situation == &"dead" or _anim == null or not _anim.has_animation(m.id):
		return false
	_end_strikes()
	if move != null and move != m:
		move_ended.emit(move.id)
	move = m
	stage = Stage.NONE
	_step = 0.0
	cooling[m.id] = m.cooldown
	if situation != &"move":
		_go(&"move")
	_anim.stop()
	_anim.play(m.id)
	_anim.advance(0.0)   # (its first keys - the wind-up's tell() - fire now, not a tick late)
	move_started.emit(m.id)
	return true


## Start the move with this id (console, tests).
func force_move(id: StringName) -> bool:
	return start_move(_by_id.get(id) as MoveDef)


func move_names() -> Array:
	return _by_id.keys()


# Called by the move animations' method tracks:

## The wind-up starts: its sound, and it tracks you at the move's tell speed.
func tell() -> void:
	stage = Stage.TELL
	if move != null and move.tell_sound != "":
		Sfx.play(move.tell_sound, global_position + Vector3.UP)


## The hit shape `shape` is live: it hits you (once) while you're inside it.
func strike_on(shape: StringName) -> void:
	stage = Stage.STRIKE
	if move == null:
		return
	for h in move.hits:
		if h != null and h.shape == shape:
			_live[shape] = h
			_landed.erase(shape)
			_check_hit(shape)
			return
	push_warning("%s: move %s switches on %s but has no hit for it" % [name, move.id, shape])


func strike_off(shape: StringName) -> void:
	_live.erase(shape)


## It moves forward (negative: back) at `speed` metres per second, with the swing.
func step(speed: float) -> void:
	_step = speed


func stop() -> void:
	_step = 0.0


## The hit is over: your opening. It stops turning and moving.
func recover() -> void:
	stage = Stage.RECOVER
	_step = 0.0
	_end_strikes()


## A follow-up may start right here (the move's followups, at its followup_chance).
func chain() -> void:
	if move == null or move.followups.is_empty() or rng.randf() >= move.followup_chance:
		return
	var next := MovePicker.pick_followup(move, _by_id, rng)
	if next != null:   # (after the animation player is done with this tick: not from inside its own call)
		start_move.call_deferred(next)


func _on_anim_done(anim: StringName) -> void:
	if move == null or anim != move.id or situation == &"dead":
		return
	var done := move.id
	_end_strikes()
	move = null
	stage = Stage.NONE
	_step = 0.0
	_rest = rng.randf_range(def.rest_min, maxf(def.rest_max, def.rest_min))
	_go(&"fight" if brain_on else &"idle")
	move_ended.emit(done)


func _end_strikes() -> void:
	_live.clear()
	_landed.clear()


func _check_hit(shape: StringName) -> void:
	if _landed.has(shape) or not _hit_shapes.has(shape):
		return
	var hs := _hit_shapes[shape] as HitShape
	hs.show_zone()
	var hd := _live.get(shape) as HitDef
	if hd == null:
		return
	for p: Node3D in hs.players_inside():
		if not p.has_method("receive_hit"):
			continue
		_landed[shape] = true
		var from := p.global_position - global_position
		from.y = 0.0
		from = from.normalized() if from.length() > 0.01 else -global_basis.z
		var h := HitInfo.make(hd.damage, from, "%s %s" % [def.title.to_lower(), move.id], hd.flags, hd.tags)
		h.at = hs.global_position
		var hp_before: float = p.get("health")
		struck.emit(h)
		p.call("receive_hit", h)
		if hd.knockback > 0.0 and float(p.get("health")) < hp_before and p is CharacterBody3D:
			(p as CharacterBody3D).velocity += from * hd.knockback


# ---------------------------------------------------------------- being hit

## Every hit from your side (Combat.strike builds it).
func receive_hit(hit: HitInfo) -> HitResult:
	var r := HitResult.new()
	if health.is_dead:
		return r
	r.crit = def.head_height > 0.0 and hit.at.y - global_position.y > def.head_height and hit.head_mult > 1.0
	r.damage = hit.amount * (hit.head_mult if r.crit else 1.0)
	if situation == &"idle":
		_go(&"fight")   # (it noticed)
	Fx.damage_number(hit.at, r.damage, r.crit)
	r.killed = health.take_damage(r.damage, hit.at, r.crit)
	return r


## The old way in (anything that calls take_hit directly): one plain hit.
func take_hit(amount: float, at: Vector3) -> HitResult:
	return receive_hit(Combat.hit_info(&"hit", amount, at))


## [segment start, segment end, radius]: where your hits land (its Shape capsule).
func get_hit_capsule() -> Array:
	var cap := _shape.shape as CapsuleShape3D if _shape != null else null
	if cap == null:
		return [global_position + Vector3.UP * 0.6, global_position + Vector3.UP * 1.6, 0.6]
	var c := _shape.global_position
	var up := _shape.global_basis.y.normalized()
	var half := maxf(cap.height * 0.5 - cap.radius, 0.0)
	return [c - up * half, c + up * half, cap.radius]


func _die() -> void:
	_end_strikes()
	if _anim != null:
		_anim.stop()
	move = null
	stage = Stage.NONE
	_go(&"dead")
	if _shape != null:
		_shape.set_deferred("disabled", true)
	var body := get_node_or_null("Body") as Node3D
	if body != null:
		body.visible = false
	Fx.kill_burst(Combat.center(self), Color(0.85, 0.3, 0.3))
	died.emit()
	get_tree().create_timer(corpse_time, false).timeout.connect(queue_free)


# ---------------------------------------------------------------- helpers

func _dist() -> float:
	var d := target.global_position - global_position
	d.y = 0.0
	return d.length()


func _flat_to_target() -> Vector3:
	var d := target.global_position - global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else -global_basis.z


## Degrees between where it faces and you (0 = straight ahead, 180 = behind it).
func angle_to_target() -> float:
	if target == null:
		return 180.0
	var fwd := -global_basis.z
	fwd.y = 0.0
	return rad_to_deg(fwd.normalized().angle_to(_flat_to_target()))


func _turn_to_target(deg_per_s: float, delta: float) -> void:
	if target == null or deg_per_s <= 0.0:
		return
	var d := _flat_to_target()
	rotation.y = rotate_toward(rotation.y, atan2(-d.x, -d.z), deg_to_rad(deg_per_s) * delta)


func _walk(goal: Vector3, speed: float, delta: float) -> void:
	if _mover != null:
		_mover.drive(self, goal, speed, delta)
	else:
		_hold(delta)


func _hold(delta: float) -> void:
	if _mover != null:
		_mover.hold(self, delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = 0.0 if is_on_floor() else velocity.y - 24.0 * delta


func _target_alive() -> bool:
	var hp: Variant = target.get("health")
	return not (hp is float and float(hp) <= 0.0)
