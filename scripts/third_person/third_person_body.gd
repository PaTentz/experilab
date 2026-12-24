class_name ThirdPersonBody
extends Node3D
## You, seen from behind (ThirdPerson): the hunter (ThirdPersonFigure), told each frame what your player does. His feet are free from where you look: he runs
## the way he goes, and turns to the crosshair when he cuts, guards, shoots, punches or throws the hook. With him go the arc his sword leaves
## (ThirdPersonArc) and what a dash leaves behind (ThirdPersonGhosts).

@export_group("Him")
@export var glow := Color(1.0, 0.045, 0.03)   ## the colour of his eyes, his lights and the inside of his coat
@export_range(0.0, 3.0, 0.05) var light_on_him := 1.0   ## how bright the two small lights are that fall on him alone. More = he stands out of the dark, 0 = he's as dark as the place
@export_range(1.0, 40.0, 0.5) var turn_speed := 14.0   ## how quickly he turns the way he runs. More = at once, less = he swings round
@export_range(1.0, 60.0, 0.5) var aim_turn_speed := 32.0   ## how quickly he turns to the crosshair when he attacks or guards. Less = a cut can start while he still faces away
@export_range(0.0, 3.0, 0.05, "suffix:s") var stays_turned := 0.7   ## how long he stays turned to the crosshair after an attack. More = he keeps facing the fight, less = he's back to running at once
@export_range(0.3, 3.0, 0.05) var snappiness := 1.0   ## how fast he gets into every move. More = sharper (far too much: like a robot), less = heavier, he floats from one into the next
@export_range(0.0, 2.0, 0.05) var looseness := 1.0   ## how much his arms, his sword and his chest swing past where they go before they settle. 0 = he stops dead, more = looser
@export_range(0.0, 3.0, 0.05) var bounce := 1.0   ## how much he goes up and down with his steps when he runs. 0 = he glides, more = every step throws him up
@export var flips := true   ## he turns over in the air when he jumps again in the air, kicks off a wall or lets go of the hook
@export var drag_sparks := true   ## his sword drags along the floor in a slide and throws sparks
@export_group("The arc of his sword")
@export var arc := true   ## a cut leaves an arc in the air
@export_range(0.0, 1.0, 0.05) var arc_reach := 0.7   ## how far out the arc goes: 1 = as far as the cut really hits, 0 = only as far as the blade is long
@export_range(0.05, 0.6, 0.01, "suffix:s") var arc_time := 0.2   ## how long it stays. Less = a flash, more = arcs hang in the air
@export_range(0.0, 1.0, 0.05) var arc_strength := 0.8   ## how strong it is. Less = you see more through it
@export_group("What a dash leaves behind")
@export var ghosts := true   ## a dash leaves red shapes of him behind
@export_range(0.5, 6.0, 0.1, "suffix:m") var ghosts_apart := 1.7   ## metres between them. Less = more of them, closer together
@export_range(0.05, 1.0, 0.01, "suffix:s") var ghosts_time := 0.24   ## how long each one stays

var lab_section := "Third person"        ## its section in the Lab (F1), shared with ThirdPersonCamera
var lab_tab := "Camera & controls"       ## the Lab tab that section sits in

var player: Player
var him: ThirdPersonFigure
var see_through := 0.0      ## 0..1 (ThirdPersonCamera: it's very near him)
var facing := 0.0           ## the way he faces (radians, as a yaw)
var aims_for := 0.0         ## seconds he stays turned to the crosshair

const FIGURE: PackedScene = preload("res://scenes/third_person/third_person_figure.tscn")
const DRAG_SPARKS: SparkLook = preload("res://resources/third_person/drag_sparks.tres")
const FLOOR_SEEN := 6.0   ## metres under him he sees the floor coming

var arcs: ThirdPersonArc
var left_behind: ThirdPersonGhosts
var light: ThirdPersonLight

var _state := ThirdPersonFigure.Doing.new()
var _facing_was := 0.0
var _slow_turn := 0.0
var _drag_wait := 0.0
var _flare := 0.0          ## the edge of his sword flares in a cut
var _models := {}           ## weapon slot -> its model for his hand
var _held_slot := -1
var _off_floor := 0.0
var _climbs_to := 0.0   ## the way the ledge he climbs is
var _faded: Array[GeometryInstance3D] = []
var _seen := -1.0
var _start := true


func _init() -> void:
	LabKnobs.join(self)
	process_priority = 70   # (after your weapons, the hook's launcher (50) and your own arms (60): the chain is moved into his hand last)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true


func setup(p: Player) -> void:
	player = p
	him = FIGURE.instantiate() as ThirdPersonFigure
	him.size = p.eye_stand / WholeBody.EYES   # (his eyes where yours are)
	add_child(him)
	him.paint(glow)
	arcs = ThirdPersonArc.new()
	add_child(arcs)
	left_behind = ThirdPersonGhosts.new()
	add_child(left_behind)
	light = ThirdPersonLight.new()
	add_child(light)
	ThirdPersonLight.see(him)
	visible = false
	p.landed.connect(func(fall: float) -> void: him.landed(fall))
	p.slammed.connect(func(_fall: float) -> void: him.slam_landed())
	p.jumped.connect(_on_jump)
	p.mantled.connect(_on_climb)
	for again: Signal in [p.air_jumped, p.double_jumped]:   # (jumping in the air: once over, forward)
		again.connect(func() -> void: _turn_over(Vector3.RIGHT, -1.0, 0.42))
	p.grapple.ended.connect(_on_hook_ended)
	for h: Node in p.event_sources():
		(h as WeaponHandler).net_event.connect(_on_weapon)
	p.fist.punched.connect(func() -> void: _act("punch"))
	p.grapple.fired.connect(func() -> void: aims_for = maxf(aims_for, stays_turned))
	if p.gun != null:
		p.gun.shot.connect(func(_from: Vector3, _to: Vector3, _target: bool, _wall: bool) -> void:
			_act("kick")
			if _held() != null and visible:
				_held().fired())


func show_him(on: bool) -> void:
	visible = on
	see_through = 0.0


## (A respawn, switched to) He stands as you look, at once.
func fresh() -> void:
	_start = true
	if him != null:
		him.fresh()
		left_behind.clear()
		arcs.clear()


## A jump off a wall: he turns over as he goes.
func _on_jump() -> void:
	if not player.is_on_floor() and player.wallrun.last_wall_normal != Vector3.ZERO:
		_turn_over(Vector3.RIGHT, 1.0, 0.5)


## A hand on a ledge: he turns to it.
func _on_climb() -> void:
	var there := player.mantle.edge.origin - player.global_position
	_climbs_to = atan2(-there.x, -there.z)


## Off the chain with speed: once over, forward.
func _on_hook_ended(_why: StringName) -> void:
	if not player.is_on_floor() and player.velocity.length() > 11.0:
		_turn_over(Vector3.RIGHT, -1.0, 0.5)


func _turn_over(axis: Vector3, times: float, seconds: float) -> void:
	if visible and flips and _state.act_t > _state.act_length:
		him.flip(axis, times, seconds)


func _on_weapon(what: String, args: Array) -> void:
	match what:
		"swing":   # (the sword: [step, power, move, steer], what Sword tells friends)
			if String(args[2]) == "plunge":   # (the dive isn't a cut: he comes down blade first)
				_state.dives = true
				return
			_act("swing", int(args[0]), String(args[2]), args[3])
		"move":    # (a swung weapon: [slot, which swing])
			var m := _held() as SwungModel
			if m != null and m.play_look(StringName(String(args[1]))) and not String(args[1]) in ["", "charge"]:
				_act("swing")


func _act(kind: String, step := 0, move := "", steer := Vector3.ZERO) -> void:
	if him == null or not visible:
		return
	_state.act = kind
	_state.act_t = 0.0
	_state.act_length = {"swing": 0.26, "punch": 0.24, "kick": 0.14}.get(kind, 0.25)
	_state.swing = him.slash(step, move, steer) if kind == "swing" and _held() is SwordModel else null
	if _state.swing != null:   # (as long as yours, and the way back to rest)
		_state.act_length = _state.swing.length + 0.16
		him.cut_starts()
		_state.pitch = player.camera.global_rotation.x
		if arc:
			arcs.start(him, _state.swing, player.sword.glow_color(), player.camera.global_rotation.y, player.sword.st.reach, self)
	aims_for = maxf(aims_for, _state.act_length + stays_turned)


func _process(delta: float) -> void:
	if not visible or player == null or not is_instance_valid(player):
		return
	global_position = player.get_global_transform_interpolated().origin
	aims_for = maxf(aims_for - delta, 0.0)
	_state.act_t += delta
	_hold()
	him.snappiness = snappiness
	him.looseness = looseness
	him.bounce = bounce
	_what_he_does(delta)
	_face(delta)
	him.rotation.y = facing
	him.stand(_state, delta)
	var m := _held()
	if m != null:
		var gun := player.gun
		m.show_reload(gun != null and gun.reloading, gun.reload_progress if gun != null else 0.0, delta)
		var by := player.held_handler()
		var sword := m as SwordModel
		m.show_state(delta, 0.0, (_cutting() and sword == null) or (by != null and by.charging_now()))   # (a friend's sword leaves its own flat arc: here it's ThirdPersonArc)
		if sword != null:
			_light(sword, delta)
	him.reach(delta)
	_chain_in_his_hand()
	arcs.go(delta)
	left_behind.go(delta, ghosts and player.is_dashing() and see_through < 0.5, him, self)
	light.follow(global_position + Vector3.UP, get_viewport().get_camera_3d(), light_on_him)
	_drag(delta)
	_fade()


## The fire in his sword, as in your own hands: it smoulders, burns with your speed and flares in a cut.
func _light(sword: SwordModel, delta: float) -> void:
	var yours := player.sword
	_flare = 1.0 if _cutting() else maxf(_flare - delta * 4.0, 0.0)
	var hot := yours.heat()
	var col := yours.glow_color().lerp(Color.WHITE, _flare * 0.35)
	sword.edge.albedo_color = col
	sword.edge.emission = col
	sword.edge.emission_energy_multiplier = 1.4 + hot * 2.5 + _flare * 3.0
	for f in sword.fires:
		f.set_instance_shader_parameter(&"life", lerpf(maxf(yours.st.fire_rest, 0.6), 1.0, maxf(hot, _flare)))
		f.set_instance_shader_parameter(&"heat", maxf(yours.top_heat(), _flare))
	for i in sword.iron:
		i.set_instance_shader_parameter(&"inner_light", yours.st.fire_light * (0.6 + hot + _flare * 1.5))


## The model for his hand of what you hold.
func _hold() -> void:
	var slot := -1 if player.arsenal.bare() else player.arsenal.weapon
	if slot == _held_slot:
		return
	if _held() != null:
		_held().visible = false
	_held_slot = slot
	if slot >= 0 and not _models.has(slot):
		var m := Weapons.def(slot).make_friend_model()
		if m != null:
			him.held.add_child(m)
			ThirdPersonLight.see(m)
		_models[slot] = m
		_faded.clear()
	if _held() != null:
		_held().visible = true
	him.hold(Weapons.def(slot) if slot >= 0 else null, _held())


## What he holds shoots where it points (a gun, a bow), so what stands in its way counts.
func aims_a_gun() -> bool:
	return _held_slot >= 0 and Weapons.def(_held_slot).carry_now().aims


func _held() -> WeaponModel:
	return _models.get(_held_slot) as WeaponModel


func _what_he_does(delta: float) -> void:
	var p := player
	var s := _state
	var by := p.held_handler()
	_off_floor = 0.0 if p.is_on_floor() else _off_floor + delta
	s.velocity = p.velocity
	s.on_floor = _off_floor < 0.05 and not p.mantle.active()   # (a bump in the floor is no jump)
	s.low = p.is_low()
	s.sliding = p.sliding
	s.dash = lerpf(s.dash, 1.0 if p.is_dashing() else 0.0, 1.0 - exp(-24.0 * delta))
	s.wall = -signf(p.wallrun.wall_normal.dot(Basis(Vector3.UP, facing).x)) if p.wallrun.active() else 0.0
	s.dead = p.health <= 0.0
	s.slamming = p.slam.active()
	s.dives = s.dives and s.slamming
	s.pulled = p.grapple.carries_you()
	s.busy = 0.0 if p.velocity.length() > 0.6 or s.act_t < s.act_length or s.guard or s.drinking or s.rope != null else s.busy + delta
	s.lands_in = _lands_in()
	s.mantle = p.mantle.active()
	s.climb = p.mantle.phase_t()
	s.edge = p.mantle.edge
	s.aim = by.aim_amount_now() if by != null else 0.0
	s.guard = by != null and by.guarding_now()
	if s.guard and s.act == "swing":   # (his guard goes up from wherever the blade is on its way back)
		s.act_t = maxf(s.act_t, s.act_length)
	s.drinking = p.items.busy() != null
	s.rope = p.grapple.rope_end() if p.grapple.is_busy() else null


## Seconds till he's down, falling as he does now (9: not soon).
func _lands_in() -> float:
	var down := -player.velocity.y
	if down < 1.0 or player.is_on_floor():
		return 9.0
	var at := player.global_position + Vector3.UP * 0.1
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * FLOOR_SEEN, Layers.SOLID, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return at.distance_to(hit.position) / down if not hit.is_empty() else 9.0


## Which way he faces: to the crosshair while he does something to it, else the way he goes; standing still he stays as he is.
func _face(delta: float) -> void:
	var eyes := player.camera.global_rotation
	var look := lerp_angle(player.rotation.y, eyes.y, smoothstep(1.35, 0.9, absf(eyes.x)))   # (looking almost straight down, what's under the crosshair is as much beside him as ahead)
	var aims := aims_for > 0.0 or _state.guard or _state.aim > 0.1 or _state.rope != null or _state.drinking
	var to := facing
	var flat := Vector2(player.velocity.x, player.velocity.z)
	var cuts := _state.act == "swing" and _state.act_t < _state.act_length
	var quick := aim_turn_speed if aims else turn_speed
	if _state.mantle:   # (to the ledge he climbs)
		to = _climbs_to
		quick = maxf(quick, 45.0)
	elif player.is_dashing() and flat.length() > 1.0 and not cuts and not _state.guard:   # (all of him goes the way he dashes)
		to = atan2(-flat.x, -flat.y)
		quick = maxf(quick, 45.0)
	elif aims:
		to = look
		quick = maxf(quick, 60.0) if cuts else quick
	elif flat.length() > 1.0:
		to = atan2(-flat.x, -flat.y)
	if _start:
		_start = false
		to = look
		facing = look
	facing = lerp_angle(facing, to, 1.0 - exp(-quick * delta))
	_slow_turn = lerpf(_slow_turn, angle_difference(_facing_was, facing) / maxf(delta, 0.001), 1.0 - exp(-14.0 * delta)) if delta > 0.0 else _slow_turn
	_facing_was = facing
	_state.turning = _slow_turn
	_state.look = angle_difference(facing, look)
	_state.pitch = player.camera.global_rotation.x * (1.0 if cuts else maxf(cos(_state.look), 0.0))   # (turned away he doesn't look up or down with you)


func _cutting() -> bool:
	if _state.act != "swing" or _state.act_t >= _state.act_length:
		return false
	return _state.swing == null or _state.act_t <= _state.swing.cuts_till() + 0.04


## Sliding, the tip of his sword drags along the floor behind him.
func _drag(delta: float) -> void:
	_drag_wait -= delta
	var sword := _held() as SwordModel
	if not drag_sparks or not _state.sliding or sword == null or _drag_wait > 0.0 or player.velocity.length() < 6.0 or not player.is_on_floor():
		return
	var tip := sword.global_transform * Vector3(0.0, sword.length * 0.97, 0.0)
	if tip.y > global_position.y + 0.22:
		return
	_drag_wait = 0.03
	Fx.spray(DRAG_SPARKS, Vector3(tip.x, global_position.y + 0.03, tip.z), -player.velocity.normalized(), [], Fx.effects_opacity)


## The hook's chain starts at the launcher in your first-person view: here it comes out of the one in his left hand.
func _chain_in_his_hand() -> void:
	var gear := player.grapple.gear
	if gear == null or not is_instance_valid(gear.chain) or not gear.chain.visible:
		return
	var skin := gear.chain.material_override as ShaderMaterial
	skin.set_shader_parameter("from", him.rope_from())
	skin.set_shader_parameter("in_front", 1.0)


## Very near the camera he goes see-through, then away.
func _fade() -> void:
	if _faded.is_empty():
		for g: Node in him.find_children("*", "GeometryInstance3D", true, false):
			_faded.append(g as GeometryInstance3D)
		_seen = -1.0
	if absf(_seen - see_through) < 0.004:
		return
	_seen = see_through
	him.visible = see_through < 0.98
	for g in _faded:
		if is_instance_valid(g):
			g.transparency = see_through
