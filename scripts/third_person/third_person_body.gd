class_name ThirdPersonBody
extends Node3D
## You, seen from behind (ThirdPerson): the hunter (ThirdPersonFigure) or Keres (KeresFigure; "he" in here is the one you play), told each frame what your player does. His feet are free from where you look: he runs
## the way he goes, and turns to the crosshair when he cuts, guards, punches or throws the hook; with only a gun in his hands he always does (with a blade beside it: to shoot). What hits him or his
## blade throws him that way. With him go the arc his sword leaves (ThirdPersonArc) and what a dash leaves behind (ThirdPersonGhosts).

@export_group("Her")
@export var glow := Color(1.0, 0.045, 0.03)   ## (the hunter) the colour of his eyes, his lights and the inside of his coat
@export_range(0.0, 3.0, 0.05) var light_on_him := 1.0   ## how bright the two small lights are that fall on her alone. More = she stands out of the dark, 0 = she's as dark as the place
@export_range(1.0, 40.0, 0.5) var turn_speed := ThirdPersonFacing.TURN_SPEED   ## how quickly she turns the way she runs. More = at once, less = she swings round
@export_range(1.0, 60.0, 0.5) var aim_turn_speed := ThirdPersonFacing.AIM_TURN_SPEED   ## how quickly she turns to the crosshair when she attacks or guards. Less = a cut can start while she still faces away
@export_range(0.0, 3.0, 0.05, "suffix:s") var stays_turned := ThirdPersonFacing.STAYS_TURNED   ## how long she stays turned to the crosshair after an attack. More = she keeps facing the fight, less = she's back to running at once
@export_range(0.3, 3.0, 0.05) var snappiness := 1.0   ## how fast she gets into every move. More = sharper (far too much: like a robot), less = heavier, she floats from one into the next
@export_range(0.0, 2.0, 0.05) var looseness := 1.0   ## how much her arms, her sword and her chest swing past where they go before they settle. 0 = she stops dead, more = looser
@export_range(0.0, 3.0, 0.05) var bounce := 1.0   ## how much she goes up and down with her steps when she runs. 0 = she glides, more = every step throws her up
@export_range(0.0, 3.0, 0.05) var flinch := 1.0   ## how far a hit throws her: one that hurts her, one on her guard, a cut that's caught or bounces off a wall. More = she's knocked about, 0 = nothing moves her
@export var flips := true   ## she turns over in the air when she jumps again in the air, kicks off a wall or lets go of the hook
@export var drag_sparks := true   ## her sword drags along the floor in a slide and throws sparks
@export_group("The arc of her sword")
@export var arc := true   ## a cut leaves an arc in the air
@export_range(0.0, 1.0, 0.05) var arc_reach := 0.7   ## how far out the arc goes: 1 = as far as the cut really hits, 0 = only as far as the blade is long
@export_range(0.05, 0.6, 0.01, "suffix:s") var arc_time := 0.2   ## how long it stays. Less = a flash, more = arcs hang in the air
@export_range(0.0, 1.0, 0.05) var arc_strength := 0.8   ## how strong it is. Less = you see more through it
@export_group("What a dash leaves behind")
@export var ghosts := true   ## a dash leaves dark shapes of her behind, like ink
@export_range(0.5, 6.0, 0.1, "suffix:m") var ghosts_apart := 1.7   ## metres between them. Less = more of them, closer together
@export_range(0.05, 1.0, 0.01, "suffix:s") var ghosts_time := 0.24   ## how long each one stays

var lab_section := "Third person"        ## its section in the Lab (F1), shared with ThirdPersonCamera
var lab_tab := "Camera & controls"       ## the Lab tab that section sits in

static var here: ThirdPersonBody   ## the one in this game: friends online (RemotePlayer) move and look as it's set, too

var player: Player
var him: ThirdPersonFigure
var who: int:              ## who you play (PlayerBody: Camera & controls > Your body)
	get:
		return player.looks.who if player != null else PlayerBody.KERES
	set(v):
		player.looks.who = v
var see_through := 0.0      ## 0..1 (ThirdPersonCamera: it's very near him)
var turned := ThirdPersonFacing.new()
var facing: float:          ## the way he faces (radians, as a yaw)
	get:
		return turned.yaw
var aims_at := Vector3.ZERO ## what's under the crosshair (ThirdPersonCamera)
var fell := 0.0             ## (killed in the air) how many metres he has dropped from where your player is held
var knocks := 0             ## (tests) how many times something threw him

const FIGURE: PackedScene = preload("res://scenes/third_person/third_person_figure.tscn")
const BODIES: Array[String] = ["res://scenes/third_person/third_person_figure.tscn", "res://scenes/third_person/keres.tscn"]   ## (as `who` counts them)
const DRAG_SPARKS: SparkLook = preload("res://resources/third_person/drag_sparks.tres")
const FLASH_SIZE := 1.6   ## how much bigger the flash at his barrel is than the one in your own view

var arcs: ThirdPersonArc
var left_behind: ThirdPersonGhosts
var light: ThirdPersonLight

var _state := ThirdPersonFigure.Doing.new()
var _blade_move: BladeAction   ## what your blade was knocked into last
var _drops_at := 0.0       ## how fast he falls (killed in the air)
var _conditions: ConditionLook   ## he burns, drips, freezes
var _flash: MeshInstance3D       ## the flash at his gun's barrel
var _drag_wait := 0.0
var _flare := 0.0          ## the edge of his sword flares in a cut
var _models := {}           ## weapon slot -> its model for his hand
var _held_slot := -1
var _models_too := {}       ## the same for his other hand (two weapons at once)
var _too_slot := -1
var _off_floor := 0.0
var _hit_ago := 9.0        ## seconds since a hit found him on his feet
var _faded: Array[GeometryInstance3D] = []
var _seen := -1.0
var _seen_comic := true   ## ...with the comic look on


func _init() -> void:
	LabKnobs.join(self)
	process_physics_priority = 70
	process_priority = 70   # (after your weapons, the hook's launcher (50) and your own arms (60): the chain is moved into his hand last)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true


func _enter_tree() -> void:
	here = self


func _exit_tree() -> void:
	if here == self:
		here = null


func setup(p: Player) -> void:
	player = p
	if not p.looks.became.is_connected(_become):
		p.looks.became.connect(_become)
	_conditions = ConditionLook.new()
	_become()
	arcs = ThirdPersonArc.new()
	add_child(arcs)
	left_behind = ThirdPersonGhosts.new()
	add_child(left_behind)
	light = ThirdPersonLight.new()
	add_child(light)
	_flash = MeshInstance3D.new()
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
	p.grapple.fired.connect(func() -> void: turned.attacks(stays_turned))
	p.hurt.connect(_on_hurt)
	p.gun.fires.connect(_on_fires)
	p.gun.fired.connect(_on_shot)
	_conditions.named = false
	_conditions.radius = 0.4
	add_child(_conditions)
	_flash.name = &"Flash"   # (the comic knows it by that, as the one in your own hands)
	_flash.visible = false
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flash)


## (Lab) That colour is painted on the hunter only (Keres has her own): not there while he's in the freezer.
func lab_leaves_out() -> Array:
	return ["glow"] if PlayerBody.HUNTER_FROZEN else []


func lab_needs() -> Dictionary:
	return {} if PlayerBody.HUNTER_FROZEN else {"glow": {"Your body/who": [PlayerBody.HUNTER]}}


## The body of the one you play (`who`), in the place of the one before.
func _become() -> void:
	if him != null:
		remove_child(him)
		him.queue_free()   # (the weapons in his hand go with him)
		_models.clear()
		_models_too.clear()
		_too_slot = -1
		player.gun.view.outside = null   # (it aimed from the one in his hand)
		_held_slot = -1
		_faded.clear()
		arcs.clear()
		left_behind.forget()
	him = (FIGURE if who == 0 else BackgroundReader.now(BODIES[who]) as PackedScene).instantiate() as ThirdPersonFigure   # (kept: it was read again, 25 ms, in every place)
	him.size = player.eye_stand / WholeBody.EYES   # (his eyes where yours are)
	add_child(him)
	him.paint(glow)
	_conditions.coated = who == 0   # (round her it is a pill she swims in)
	ThirdPersonLight.see(him)


func show_him(on: bool) -> void:
	visible = on
	see_through = 0.0
	if not on and player != null:
		player.slide_sparks.visible = true
		player.gun.view.outside = null
		player.gun.view.flash_light.position = Vector3.ZERO


## (A respawn, switched to) He stands as you look, at once.
func fresh() -> void:
	turned.fresh()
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
	turned.climbs_to = atan2(-there.x, -there.z)


## Off the chain with speed: once over, forward.
func _on_hook_ended(_why: StringName) -> void:
	if not player.is_on_floor() and player.velocity.length() > 11.0:
		_turn_over(Vector3.RIGHT, -1.0, 0.5)


func _turn_over(axis: Vector3, times: float, seconds: float) -> void:
	if visible and flips:
		him.turns_over(axis, times, seconds)


func _on_shot() -> void:
	if _too_slot < 0:   # (out of his other hand: what the blade does goes on)
		_act("kick")
	if not visible:
		return
	him.shot(GunFeel.weight(player.gun, player.gun.last_shot))
	if _gun() != null:
		_gun().fired()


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
	var from := Basis(Vector3.UP, facing).inverse() * player.last_hurt_from
	from.x = him.sided(from.x)
	him.struck(from, ThirdPersonFigure.how_hard(amount) * flinch)
	knocks += 1


## Your own blade was just knocked into something else than a cut (SwordView.action): a hit on the guard, a perfect one, a broken one, a cut that an enemy
## caught or a wall threw back. His goes the same way, and it throws all of him.
func _watch_blade() -> void:
	var view := player.sword.view
	if view.action == _blade_move:
		return
	_blade_move = view.action
	if _blade_move == null or player.sword.dives() or not _held() is SwordModel:
		return
	if _cutting():
		arcs.cut_short()
	if _state.act == "swing":
		_state.act_t = maxf(_state.act_t, _state.act_length)
	turned.attacks(stays_turned)
	knocks += 1
	him.jolted(_blade_move, _state.guard and player.sword.guard.broken_left() <= 0.0, flinch)


func _act(kind: String, step := 0, move := "", steer := Vector3.ZERO) -> void:
	if him == null or not visible:
		return
	var cut := him.slash(step, move, steer) if kind == "swing" and _held() is SwordModel else null
	if cut != null:   # (as long as yours)
		var yours := player.sword.swing
		cut.length = yours.length
		cut.windup = yours.windup
		cut.heat = yours.heat
	_state.begins(kind, cut)
	if cut != null:
		him.cut_starts()
		_state.pitch = player.camera.global_rotation.x
		if arc:
			arcs.start(him, cut, player.sword.glow_color(), player.camera.global_rotation.y, player.sword.st.reach, player.head.position.y, self)
	turned.attacks(_state.act_length + stays_turned)


## Your gun is about to go off. With a blade beside it she may be running any way: she's turned as far as her arm needs to have it on what she shoots at, at
## once, and goes on turning.
func _on_fires() -> void:
	if _too_slot >= 0:
		turned.attacks(stays_turned)
	if not visible:
		return
	if _too_slot >= 0:
		him.end_flip()
	if _too_slot >= 0 and not (player.is_dashing() or _state.mantle or _state.dead or _state.lying):
		var look := _look().x
		turned.comes_within(ThirdPersonFigure.GUN_TURNS, look)
		him.turns_to(facing)
		_state.look = him.sided(angle_difference(facing, look))
	him.has_it_up()


## Your keys as they were when your speed was made, and how fast it grows: read as you see it, in between two steps, they'd push against a speed that hasn't
## heard of them yet.
func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	_state.keys = player.keys_way()
	_state.gains = (speed - _speed) / delta
	_speed = speed

var _speed := 0.0   ## m/s over the floor, a step ago


func _process(delta: float) -> void:
	if not visible or player == null or not is_instance_valid(player):
		return
	_drop(delta)
	global_position = player.get_global_transform_interpolated().origin + Vector3.DOWN * fell
	turned.aims_for = maxf(turned.aims_for - delta, 0.0)
	_hold()
	var in_cut := _time_in_cut(delta)
	_state.act_t += in_cut
	_watch_blade()
	him.snappiness = snappiness
	him.looseness = looseness
	him.bounce = bounce
	if him is KeresFigure:
		(him as KeresFigure).hand_size = player.looks.hand_size
	_what_he_does(delta)
	_face(delta)
	him.turns_to(facing)
	him.stand(_state, delta)
	var m := _held()
	var by := player.held_handler()
	if m is SwordModel:
		m.show_state(delta, 0.0, false)
		_light(m as SwordModel, delta)
	elif m != null and by != player.gun:
		m.show_state(delta, 0.0, _cutting() or (by != null and by.charging_now()))
	if _gun() != null:
		player.gun.view.tell(_gun(), delta)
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
	_drops_at += ThirdPersonFigure.DROP * delta
	fell = minf(fell + _drops_at * delta, _floor_under())


func _floor_under() -> float:
	return ThirdPersonFigure.floor_under(get_world_3d(), player.global_position, ThirdPersonFigure.DROPS, _not_the_living())


func _not_the_living() -> Array[RID]:
	var out: Array[RID] = [player.get_rid()]
	for f in Fighters.near(player.global_position, 12.0):
		out.append(f.get_rid())
	return out


## With a gun in his hand: what leaves the barrel leaves his, and it flashes there, with its light.
func _barrel() -> void:
	var yours := player.gun.view
	var m := _gun() if visible else null   # (through a scope: out of your own)
	yours.outside = m
	_flash.visible = m != null and yours.flash.visible and not _state.dead
	if m == null:
		yours.flash_light.position = Vector3.ZERO
		return
	var at := m.muzzle()
	yours.flash_light.global_position = at.global_position
	if _flash.visible:
		_flash.mesh = yours.flash.mesh
		if _flash.material_override != yours.flash.material_override:
			_flash.material_override = yours.flash.material_override
			ComicLook.fit(_flash)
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


## The models for his hands of what you hold: one weapon, or two (Keres: a blade and a gun, in the hands you have them in).
func _hold() -> void:
	var ars := player.arsenal
	var slot := -1 if ars.bare() else ars.weapon
	var her := him as KeresFigure
	var two := ars.other if her != null and ars.paired() else -1
	var was := him.mirrored
	him.turn_round(two >= 0 and ars.hand_of(player.held_handler()) == Arsenal.LEFT)
	if him.mirrored != was and not player.sword.swing.on() and not player.sword.dives():   # (yours ended as the weapons changed hands: hers too)
		if _cutting():
			arcs.cut_short()
		if _state.act == "swing":
			_state.act_t = maxf(_state.act_t, _state.act_length)
		_state.dives = false
	if slot != _held_slot:
		if _held() != null:
			_held().visible = false
		_held_slot = slot
		_model_for(slot, _models, him.held)
		him.hold(Weapons.def(slot) if slot >= 0 else null, _held())
	if two != _too_slot:
		if _held_too() != null:
			_held_too().visible = false
		_too_slot = two
		_model_for(two, _models_too, her.held_too if her != null else null)
		if her != null:
			her.hold_too(Weapons.def(two) if two >= 0 else null, _held_too())


func _model_for(slot: int, among: Dictionary, hand: Node3D) -> void:
	if slot >= 0 and not among.has(slot):
		var m := Weapons.def(slot).make_friend_model()
		if m != null:
			hand.add_child(m)
			ThirdPersonLight.see(m)
		among[slot] = m
		_faded.clear()
	if among.get(slot) != null:
		(among[slot] as WeaponModel).visible = true


## What he holds shoots where it points (a gun, a bow), so what stands in its way counts.
func aims_a_gun() -> bool:
	return _too_slot >= 0 or _aims_all_the_time()


## ...and it's the only thing he holds: he faces what he aims at all the time. With a blade beside it he runs the way he goes, and turns to shoot.
func _aims_all_the_time() -> bool:
	return _held() != null and Weapons.def(_held_slot).carry_now().aims


func _held() -> WeaponModel:
	return _models.get(_held_slot) as WeaponModel


func _held_too() -> WeaponModel:
	return _models_too.get(_too_slot) as WeaponModel


## The model of your gun in one of his hands (null: he holds none).
func _gun() -> WeaponModel:
	return _held_too() if _too_slot >= 0 else (_held() if player.held_handler() == player.gun else null)


func _what_he_does(delta: float) -> void:
	var p := player
	var s := _state
	var by := p.held_handler()
	_off_floor = 0.0 if p.is_on_floor() else _off_floor + delta
	s.velocity = p.velocity
	s.strolls = p.walk_speed if p.sprint_mode and not p.sprinting else 0.0
	s.swims = p.swim.swimming() and not s.pulled
	_hit_ago += delta
	var hops := _hit_ago < 0.30 and absf(p.velocity.y) <= p.hurt_knockback * 0.3 + 0.4   # (a hit lifts him a hand's breadth: his feet stay down)
	s.on_floor = _off_floor < (0.30 if hops else 0.05) and not p.mantle.active() and not (s.swims and him.swims_free)   # (a bump in the floor is no jump)
	s.low = p.is_low()
	s.sliding = p.sliding
	s.dash = lerpf(s.dash, 1.0 if p.is_dashing() else 0.0, 1.0 - exp(-24.0 * delta))
	s.wall = him.sided(-signf(p.wallrun.wall_normal.dot(Basis(Vector3.UP, facing).x))) if p.wallrun.active() else 0.0
	s.lying = p.crawling or s.lying and p.health <= 0.0   # (online, down in a fight you're in together: a friend can get you up. All down: he stays lying there)
	s.pulls_along(Vector2(p.velocity.x, p.velocity.z).length(), delta)
	s.dead = p.health <= 0.0 and not s.lying
	if p.health <= 0.0 and not p.can_process():
		s.velocity = Vector3.DOWN * _drops_at if fell < _floor_under() - 0.02 else Vector3.ZERO
		s.on_floor = s.velocity == Vector3.ZERO
	s.slamming = p.slam.active()
	s.dives = s.dives and s.slamming
	s.pulled = p.grapple.carries_you()
	s.busy = 0.0 if p.velocity.length() > 0.6 or s.act_t < s.act_length or (_too_slot >= 0 and turned.aims_for > 0.0) or s.guard or s.drinking or s.rope != null else s.busy + delta
	s.lands_in = ThirdPersonFigure.lands_in(get_world_3d(), p.global_position, -p.velocity.y, [p.get_rid()]) if not p.is_on_floor() else 9.0
	s.mantle = p.mantle.active()
	s.climb = p.mantle.phase_t()
	s.edge = p.mantle.edge
	var shoots := p.gun if _too_slot >= 0 else by
	s.aim = shoots.aim_amount_now() if shoots != null else 0.0
	s.guard = by != null and by.guarding_now()
	var sword := p.sword if by == p.sword else null
	him.swings_as(sword.st if sword != null else null)
	s.guard_at = sword.guard.pose() if sword != null and s.guard else null
	s.broken = clampf(sword.guard.broken_left() / 0.25, 0.0, 1.0) if sword != null else 0.0
	s.blade = sword.view.action_pose() if sword != null and s.broken <= 0.0 and not sword.dives() else null
	s.aims_at = aims_at if aims_a_gun() and not s.dead else null
	s.charges = maxf(p.gun.charge, p.gun.second_charge) if shoots == p.gun else 0.0
	if _too_slot >= 0 and s.charges > 0.0:
		turned.attacks(stays_turned)
	s.changing = p.arsenal.swap_pose_of(by)
	s.changing_too = p.arsenal.swap_pose_of(p.gun) if _too_slot >= 0 else 0.0
	if s.guard and s.act == "swing":   # (his guard goes up from wherever the blade is on its way back)
		s.act_t = maxf(s.act_t, s.act_length)
	s.drinking = p.items.busy() != null
	s.rope = p.grapple.rope_end() if p.grapple.is_busy() else null
	if s.dead or s.lying:   # (your player is held still in the middle of what he did)
		s.lets_go()


## Which way he faces: to the crosshair while he does something to it, else the way he goes; standing still he stays as he is.
func _face(delta: float) -> void:
	var look := _look()
	_state.faces = him.faces(_state)
	turned.go(delta, _state, look.x, look.y, _aims_all_the_time(), player.is_dashing(), turn_speed, aim_turn_speed)
	_state.look = him.sided(_state.look)
	_state.turning = him.sided(_state.turning)


# Where his eyes go: how far round and how far up (radians).
func _look() -> Vector2:
	var eyes := player.camera.global_rotation
	return Vector2(lerp_angle(player.rotation.y, eyes.y, smoothstep(1.35, 0.9, absf(eyes.x))), eyes.x)   # (looking almost straight down, what's under the crosshair is as much beside him as ahead)


## The way your player looks, for friends online: how far round and how far up (radians). In third person that's to what is under the crosshair, not the way
## the camera behind him looks.
static func look_of(p: Player) -> Vector2:
	if is_instance_valid(here) and here.player == p and here.visible:
		return here._look()
	return Vector2(p.rotation.y, p.head.rotation.x)


func _cutting() -> bool:
	if _state.act != "swing" or _state.act_t >= _state.act_length:
		return false
	return _state.swing == null or _state.act_t <= _state.swing.cuts_till() + 0.04


## Sliding (Keres as she brakes, too), the tip of his sword drags along the floor behind him.
func _drag(delta: float) -> void:
	_drag_wait -= delta
	var sword := _held() as SwordModel
	player.slide_sparks.visible = not drag_sparks or sword == null   # (the ones under your own feet: his sword makes them here)
	if not drag_sparks or not him.drags_blade() or sword == null or _drag_wait > 0.0 or player.velocity.length() < 6.0 or not player.is_on_floor():
		return
	var tip := sword.global_transform * Vector3(0.0, sword.length * 0.97, 0.0)
	if tip.y > global_position.y + him.drags_below:
		return
	_drag_wait = 0.03
	Fx.spray(DRAG_SPARKS, Vector3(tip.x, global_position.y + 0.03, tip.z), -player.velocity.normalized(), [], Fx.effects_opacity)


## The hook's chain starts at the launcher in your first-person view: here it comes out of the one in his left hand (there while he uses it: ThirdPersonFigure).
func _chain_in_his_hand() -> void:
	var gear := player.grapple.gear
	if gear == null or not is_instance_valid(gear.chain) or not gear.chain.visible:
		return
	if _state.dead:   # (he let go of it)
		gear.chain.visible = false
		if is_instance_valid(gear.claw):
			gear.claw.visible = false
		return
	gear.chain_from(him.rope_from())


## Very near the camera he goes see-through, then away.
func _fade() -> void:
	if _faded.is_empty():
		for g: Node in him.find_children("*", "GeometryInstance3D", true, false):
			_faded.append(g as GeometryInstance3D)
		_seen = -1.0
	var comic := ComicLook.on
	if absf(_seen - see_through) < 0.004 and (see_through > 0.0 or _seen == 0.0) and comic == _seen_comic:   # (all the way back to solid always: a rest of it would leave her in the see-through paint)
		return
	_seen = see_through
	_seen_comic = comic
	him.visible = see_through < 0.98
	_conditions.visible = see_through < 0.5
	for g in _faded:
		if is_instance_valid(g):
			g.transparency = see_through
			if him is KeresFigure:
				g.set_instance_shader_parameter(&"fading", see_through if comic else -see_through)   # (paint.gdshaderinc; and the warm inside of her plates would show through her back)
