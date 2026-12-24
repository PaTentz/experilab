class_name ThirdPersonBody
extends Node3D
## You, seen from behind (ThirdPerson): the hunter (ThirdPersonFigure), told each frame what your player does. His feet are free from where you look: he runs
## the way he goes, and turns to the crosshair when he cuts, guards, punches or throws the hook; with a gun in his hand he always does. What hits him or his
## blade throws him that way. With him go the arc his sword leaves (ThirdPersonArc) and what a dash leaves behind (ThirdPersonGhosts).

@export_group("Him")
@export var glow := Color(1.0, 0.045, 0.03)   ## the colour of his eyes, his lights and the inside of his coat
@export_range(0.0, 3.0, 0.05) var light_on_him := 1.0   ## how bright the two small lights are that fall on him alone. More = he stands out of the dark, 0 = he's as dark as the place
@export_range(1.0, 40.0, 0.5) var turn_speed := 14.0   ## how quickly he turns the way he runs. More = at once, less = he swings round
@export_range(1.0, 60.0, 0.5) var aim_turn_speed := 32.0   ## how quickly he turns to the crosshair when he attacks or guards. Less = a cut can start while he still faces away
@export_range(0.0, 3.0, 0.05, "suffix:s") var stays_turned := 0.7   ## how long he stays turned to the crosshair after an attack. More = he keeps facing the fight, less = he's back to running at once
@export_range(0.3, 3.0, 0.05) var snappiness := 1.0   ## how fast he gets into every move. More = sharper (far too much: like a robot), less = heavier, he floats from one into the next
@export_range(0.0, 2.0, 0.05) var looseness := 1.0   ## how much his arms, his sword and his chest swing past where they go before they settle. 0 = he stops dead, more = looser
@export_range(0.0, 3.0, 0.05) var bounce := 1.0   ## how much he goes up and down with his steps when he runs. 0 = he glides, more = every step throws him up
@export_range(0.0, 3.0, 0.05) var flinch := 1.0   ## how far a hit throws him: one that hurts him, one on his guard, a cut that's caught or bounces off a wall. More = he's knocked about, 0 = nothing moves him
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
var aims_at := Vector3.ZERO ## what's under the crosshair (ThirdPersonCamera)
var fell := 0.0             ## (killed in the air) how many metres he has dropped from where your player is held
var knocks := 0             ## (tests) how many times something threw him

const FIGURE: PackedScene = preload("res://scenes/third_person/third_person_figure.tscn")
const DRAG_SPARKS: SparkLook = preload("res://resources/third_person/drag_sparks.tres")
const FLOOR_SEEN := 6.0   ## metres under him he sees the floor coming
const DROPS := 60.0       ## killed in the air: metres he falls at most, with no floor under him
const DROP := 28.0        ## ...and how fast (m/s more each second)
const USUAL_HIT := 25.0   ## damage: an ordinary hit on you (as FightFeel has it)
const FLASH_SIZE := 1.6   ## how much bigger the flash at his barrel is than the one in your own view

var arcs: ThirdPersonArc
var left_behind: ThirdPersonGhosts
var light: ThirdPersonLight

var _state := ThirdPersonFigure.Doing.new()
var _blade_move: BladeAction   ## what your blade was knocked into last
var _parried := false      ## ...by a perfect guard
var _drops_at := 0.0       ## how fast he falls (killed in the air)
var _conditions: ConditionLook   ## he burns, drips, freezes
var _flash: MeshInstance3D       ## the flash at his gun's barrel
var _facing_was := 0.0
var _slow_turn := 0.0
var _drag_wait := 0.0
var _flare := 0.0          ## the edge of his sword flares in a cut
var _models := {}           ## weapon slot -> its model for his hand
var _held_slot := -1
var _off_floor := 0.0
var _hit_ago := 9.0        ## seconds since a hit found him on his feet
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
	_conditions = ConditionLook.new()
	_flash = MeshInstance3D.new()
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
	p.hurt.connect(_on_hurt)
	p.sword.blocked.connect(_on_blocked)
	p.sword.deflected.connect(func(_count: int, perfect: bool) -> void: _on_blocked(perfect))
	p.gun.fired.connect(func() -> void:
		_act("kick")
		if _held() != null and visible:
			_held().fired())
	_conditions.named = false
	_conditions.radius = 0.4
	add_child(_conditions)
	_flash.visible = false
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flash)


func show_him(on: bool) -> void:
	visible = on
	see_through = 0.0
	if not on and player != null:
		player.slide_sparks.visible = true
		player.gun.view.outside = null
		player.gun.view.flash_light.position = Vector3.ZERO


## (A respawn, switched to) He stands as you look, at once.
func fresh() -> void:
	_start = true
	fell = 0.0
	_drops_at = 0.0
	if him != null:
		him.fresh()
		left_behind.clear()
		arcs.clear()


## As he is now, with no time passing (the menu is open, he's down).
func stand_still() -> void:
	_process(0.0)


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
	if visible and flips and _state.act_t > _state.act_length and not aims_a_gun():   # (his gun stays on what you aim at)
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


## You're hurt: it throws him the way it went, harder the more it took.
func _on_hurt(amount: float) -> void:
	if amount <= 0.0 or player.last_hit_soft or him == null or not visible:   # (a burn ticking doesn't)
		return
	if _state.on_floor:
		_hit_ago = 0.0
	if player.sword.view.action != null and player.sword.view.action != _blade_move:   # (his guard took most of it: that throws him, _watch_blade)
		return
	var hard := clampf(amount / USUAL_HIT, 0.5, 1.7) * flinch
	var from := Basis(Vector3.UP, facing).inverse() * player.last_hurt_from   # (flat, toward what hit you, as he stands)
	if from == Vector3.ZERO:   # (from nowhere: the floor, lava)
		from = Vector3(0.0, 0.0, 0.7)
	him.thrown(Vector3(-from.z * 38.0, -from.x * 34.0, from.x * 30.0) * hard, (-from * 0.14 + Vector3.DOWN * 0.12) * hard)
	him.reels(hard)
	knocks += 1


func _on_blocked(perfect: bool) -> void:
	_parried = _parried or perfect


## Your own blade was just knocked into something else than a cut (SwordView.action): a hit on the guard, a perfect one, a broken one, a cut that an enemy
## caught or a wall threw back. His goes the same way, and it throws all of him.
func _watch_blade() -> void:
	var view := player.sword.view
	var parried := _parried
	_parried = false
	if view.action == _blade_move:
		return
	_blade_move = view.action
	if _blade_move == null or _dives() or not _held() is SwordModel:
		return
	if _cutting():
		arcs.cut_short()
	if _state.act == "swing":
		_state.act_t = maxf(_state.act_t, _state.act_length)
	aims_for = maxf(aims_for, stays_turned)
	knocks += 1
	if parried:   # (he goes into it)
		him.thrown(Vector3(-14.0, 14.0, 3.0) * flinch, Vector3(0.0, -0.03, -0.06) * flinch)
		if flinch > 0.0:
			him.parried()
		return
	var kick := _blade_move.kick   # (how your own view jolts with it)
	if _state.guard and player.sword.guard.broken_left() <= 0.0:   # (his guard holds: it goes down into his legs)
		him.thrown(Vector3(kick.x * 24.0, -kick.y * 20.0, kick.y * 16.0).limit_length(45.0) * flinch, Vector3(-kick.y * 0.05, -0.10 * kick.x, 0.13 * kick.x) * flinch)
		return
	him.thrown(Vector3(kick.x * 15.0, -kick.y * 16.0, kick.y * 13.0).limit_length(50.0) * flinch, Vector3(-kick.y * 0.04, -0.02 * kick.x, 0.07 * kick.x) * flinch)


## The sword's dive, and its landing: he has poses of his own for those.
func _dives() -> bool:
	var swing := player.sword.swing
	return swing.diving or (swing.move == "plunge" and player.sword.since_swing < 0.5)


func _act(kind: String, step := 0, move := "", steer := Vector3.ZERO) -> void:
	if him == null or not visible:
		return
	_state.act = kind
	_state.act_t = 0.0
	_state.act_length = {"swing": 0.26, "punch": 0.24, "kick": 0.14}.get(kind, 0.25)
	_state.swing = him.slash(step, move, steer) if kind == "swing" and _held() is SwordModel else null
	if _state.swing != null:   # (as long as yours, and the way back to rest)
		var yours := player.sword.swing
		_state.swing.length = yours.length
		_state.swing.windup = yours.windup
		_state.swing.heat = yours.heat
		_state.act_length = _state.swing.length + 0.16
		him.cut_starts()
		_state.pitch = player.camera.global_rotation.x
		if arc:
			arcs.start(him, _state.swing, player.sword.glow_color(), player.camera.global_rotation.y, player.sword.st.reach, self)
	aims_for = maxf(aims_for, _state.act_length + stays_turned)


func _process(delta: float) -> void:
	if not visible or player == null or not is_instance_valid(player):
		return
	_drop(delta)
	global_position = player.get_global_transform_interpolated().origin + Vector3.DOWN * fell
	aims_for = maxf(aims_for - delta, 0.0)
	_hold()
	var in_cut := _time_in_cut(delta)
	_state.act_t += in_cut
	_watch_blade()
	him.snappiness = snappiness
	him.looseness = looseness
	him.bounce = bounce
	_what_he_does(delta)
	_face(delta)
	him.rotation.y = facing
	him.stand(_state, delta)
	var m := _held()
	var by := player.held_handler()
	if m is SwordModel:
		m.show_state(delta, 0.0, false)   # (a friend's sword leaves its own flat arc: here it's ThirdPersonArc)
		_light(m as SwordModel, delta)
	elif m != null and by == player.gun:
		player.gun.view.tell(m, delta)
	elif m != null:
		m.show_state(delta, 0.0, _cutting() or (by != null and by.charging_now()))
	him.reach(delta)
	_barrel()
	_conditions.show_list(player.conditions.shown())
	_chain_in_his_hand()
	arcs.go(delta, in_cut)
	left_behind.go(delta, ghosts and player.is_dashing() and see_through < 0.5, him, self)
	light.follow(global_position + Vector3.UP, get_viewport().get_camera_3d(), light_on_him)
	_drag(delta)
	_fade()


## His cut goes as fast as yours: slowed while yours tears through a body, waiting while yours is still drawn back.
func _time_in_cut(delta: float) -> float:
	var yours := player.sword.swing
	if _state.act != "swing" or _state.swing == null or not yours.on() or not player.can_process():
		return delta
	return 0.0 if yours.held_back() and not yours.goes_through() else delta * (player.sword.st.drag_speed if yours.biting > 0.0 else 1.0)


## Killed in the air your player is held right there (FightArena): he falls on to the floor under it, or away.
func _drop(delta: float) -> void:
	if player.health > 0.0 or player.can_process():
		fell = 0.0
		_drops_at = 0.0
		return
	_drops_at += DROP * delta
	fell = minf(fell + _drops_at * delta, _floor_under(DROPS))


func _floor_under(far: float) -> float:
	var at := player.global_position + Vector3.UP * 0.1
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * far, Layers.SOLID, _not_the_living()))
	return maxf(at.distance_to(hit.position) - 0.1, 0.0) if not hit.is_empty() else far


func _not_the_living() -> Array[RID]:
	var out: Array[RID] = [player.get_rid()]
	for f in Fighters.near(player.global_position, 12.0):
		out.append(f.get_rid())
	return out


## With a gun in his hand: what leaves the barrel leaves his, and it flashes there, with its light.
func _barrel() -> void:
	var yours := player.gun.view
	var m := _held() if visible and player.held_handler() == player.gun else null   # (through a scope: out of your own)
	yours.outside = m
	_flash.visible = m != null and yours.flash.visible and not _state.dead
	if m == null:
		yours.flash_light.position = Vector3.ZERO
		return
	var at := m.muzzle()
	yours.flash_light.global_position = at.global_position
	if _flash.visible:
		_flash.mesh = yours.flash.mesh
		_flash.material_override = yours.flash.material_override
		_flash.transparency = yours.flash.transparency
		_flash.global_transform = Transform3D(at.global_basis.orthonormalized() * yours.flash.basis * Basis.from_scale(Vector3.ONE * FLASH_SIZE), at.global_position)


## The fire in his sword, as in your own hands (SwordView): it smoulders, burns with your speed, flashes at a perfect guard, and its cells are your guard. On
## top of that it flares in a cut, and never goes quite dark: he's further away.
func _light(sword: SwordModel, delta: float) -> void:
	var yours := player.sword
	yours.view.shine_on(sword)
	_flare = 1.0 if _cutting() else maxf(_flare - delta * 4.0, 0.0)
	sword.edge.emission = sword.edge.emission.lerp(Color.WHITE, _flare * 0.35)
	sword.edge.emission_energy_multiplier += 0.6 + _flare * 3.0
	for f in sword.fires:
		f.set_instance_shader_parameter(&"life", lerpf(maxf(yours.st.fire_rest, 0.6), 1.0, maxf(yours.heat(), _flare)))
		if _flare > 0.0:
			f.set_instance_shader_parameter(&"heat", maxf(yours.top_heat(), _flare))
	for i in sword.iron:
		i.set_instance_shader_parameter(&"inner_light", yours.st.fire_light * (0.6 + yours.heat() + _flare * 1.5))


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
	return _held() != null and Weapons.def(_held_slot).carry_now().aims


func _held() -> WeaponModel:
	return _models.get(_held_slot) as WeaponModel


func _what_he_does(delta: float) -> void:
	var p := player
	var s := _state
	var by := p.held_handler()
	_off_floor = 0.0 if p.is_on_floor() else _off_floor + delta
	s.velocity = p.velocity
	_hit_ago += delta
	var hops := _hit_ago < 0.30 and absf(p.velocity.y) <= p.hurt_knockback * 0.3 + 0.4   # (a hit lifts him a hand's breadth: his feet stay down)
	s.on_floor = _off_floor < (0.30 if hops else 0.05) and not p.mantle.active()   # (a bump in the floor is no jump)
	s.low = p.is_low()
	s.sliding = p.sliding
	s.dash = lerpf(s.dash, 1.0 if p.is_dashing() else 0.0, 1.0 - exp(-24.0 * delta))
	s.wall = -signf(p.wallrun.wall_normal.dot(Basis(Vector3.UP, facing).x)) if p.wallrun.active() else 0.0
	s.dead = p.health <= 0.0
	if s.dead and not p.can_process():
		s.velocity = Vector3.DOWN * _drops_at if fell < _floor_under(DROPS) - 0.02 else Vector3.ZERO
		s.on_floor = s.velocity == Vector3.ZERO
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
	var sword := p.sword if by == p.sword else null
	him.swings_as(sword.st if sword != null else null)
	s.guard_at = sword.guard.pose() if sword != null and s.guard else null
	s.broken = clampf(sword.guard.broken_left() / 0.25, 0.0, 1.0) if sword != null else 0.0
	s.blade = sword.view.action_pose() if sword != null and s.broken <= 0.0 and not _dives() else null
	s.aims_at = aims_at if aims_a_gun() and not s.dead else null
	s.changing = p.arsenal.swap_pose()
	if s.guard and s.act == "swing":   # (his guard goes up from wherever the blade is on its way back)
		s.act_t = maxf(s.act_t, s.act_length)
	s.drinking = p.items.busy() != null
	s.rope = p.grapple.rope_end() if p.grapple.is_busy() else null
	if s.dead:   # (your player is held still in the middle of what he did: he is out of it)
		s.sliding = false
		s.low = false
		s.pulled = false
		s.slamming = false
		s.dives = false
		s.mantle = false
		s.drinking = false
		s.guard = false
		s.guard_at = null
		s.aim = 0.0
		s.wall = 0.0
		s.dash = 0.0
		s.changing = 0.0
		s.broken = 0.0
		s.blade = null
		s.rope = null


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
	var aims := aims_for > 0.0 or aims_a_gun() or _state.guard or _state.aim > 0.1 or _state.rope != null or _state.drinking
	var to := facing
	var flat := Vector2(player.velocity.x, player.velocity.z)
	var cuts := _state.act == "swing" and _state.act_t < _state.act_length
	var quick := aim_turn_speed if aims else turn_speed
	if _state.dead:
		pass
	elif _state.mantle:   # (to the ledge he climbs)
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
	player.slide_sparks.visible = not drag_sparks or sword == null   # (the ones under your own feet: his sword makes them here)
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
	if _state.dead:   # (he let go of it)
		gear.chain.visible = false
		if is_instance_valid(gear.claw):
			gear.claw.visible = false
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
	_conditions.visible = see_through < 0.5
	for g in _faded:
		if is_instance_valid(g):
			g.transparency = see_through
