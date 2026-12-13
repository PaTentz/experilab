class_name Swinger
extends WeaponHandler
## Works every swung weapon (WeaponDef.Kind.SWUNG: the hammer, the whip; docs/weapons.md "Swung
## weapons"), the shared swing handler of weapons_plan 14b 7. A swung weapon is files and a
## scene, no code: its actions list their swings (SwingDef: the hits), its model scene
## (SwungModel) has one animation per swing that turns hit shapes on and off, the way an enemy's
## moves are built (MoveDef + its animation), and its MeleeStats are its Lab section.
## Press: the action's swings in turn (pressed again in time: the next one, a combo). Charge: hold
## (the model's "charge" animation), let go to swing the first one, harder the longer you held.
## A hit lands once per shape each time the shape goes live. A pull that catches something too
## heavy to move pulls you to it instead (MeleeStats.pull_you_speed). The sword keeps its own
## code (the Sword).

## A swing started (slot, the swing's id): friends online play the same animation.
signal swung(slot: int, swing_id: StringName)

enum Stage { NONE, TELL, STRIKE, RECOVER }

## Code holding a button (tests, bots): action id -> true while held.
var held_by_code := {}

var swing: SwingDef          ## the swing playing now (null: none)
var action: WeaponAction     ## whose swing it is
var stage := Stage.NONE
var charging := false
var charge := 0.0            ## 0..1 while charging
var hits_landed := 0         ## (tests, recordings) hits landed since the game started

var _models := {}            # slot -> SwungModel (yours)
var _stats := {}             # slot -> MeleeStats (your own copy: the Lab edits it, upgrades later)
var _shown: SwungModel
var _k := 1.0                # the playing swing's damage scale (a charge let go early: less)
var _live := {}              # shape name -> HitDef while on
var _landed := {}            # shape name -> Array of what it already hit since it went on
var _combo_i := -1           # the last swing's place in its action's list
var _combo_action: WeaponAction
var _last: SwingDef          # the last swing started (its `then` leads on)
var _combo_t := 0.0          # seconds left to press for the next swing of the combo
var _chained := false        # (chain() came: the next press starts the next swing at once)
var _queued: WeaponAction    # a press during a swing, played as it ends (or at chain())
var _code_was := {}          # (held_by_code last tick: a code press counts once as it starts)
var _step := Vector2.ZERO    # the swing's lunge (forward, side; m/s) until step(0)
var _motion := HeldMotion.new()


func works(d: WeaponDef) -> bool:
	return d != null and d.kind == WeaponDef.Kind.SWUNG


func carries(d: WeaponDef, slot: int) -> bool:
	return works(d) and stats_of(slot) != null and stats_of(slot).in_loadout


## Your numbers for the swung weapon in `slot` (null: not one of these).
func stats_of(slot: int) -> MeleeStats:
	if not _stats.has(slot):
		var d := Weapons.def(slot)
		if not works(d) or d.melee == null:
			return null
		_stats[slot] = d.melee.duplicate()
	return _stats[slot]


func lab_target(d: WeaponDef) -> Object:
	return stats_of(Weapons.LIST.find(d))


## The numbers of what's in your hands (null: not a swung weapon).
func held() -> MeleeStats:
	return stats_of(player.arsenal.weapon) if player != null and player.arsenal != null and in_hand() else null


func _ready() -> void:
	for i in Weapons.count():
		var d := Weapons.def(i)
		if not works(d) or d.hands_model == null:
			continue
		var m := d.hands_model.instantiate() as SwungModel
		if m == null:
			push_warning("%s: its hands model isn't a SwungModel" % d.id)
			continue
		m.handler = self
		m.visible = false
		WeaponModel.mark_view(m)
		var mv := m.moves()
		if mv != null:   # (with the physics ticks: the shapes go on and off in step with the hit checks)
			mv.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
			mv.animation_finished.connect(_on_swing_done)
		add_child(m)
		_models[i] = m
	if player != null:
		_motion.attach(player)


func hands_changed(old: int, now: int) -> void:
	if _models.has(old):
		_stop()
	_shown = _models.get(now) as SwungModel
	for i: int in _models:
		(_models[i] as SwungModel).visible = i == now
	_combo_i = -1
	_motion.reset()


func putting_away(slot: int) -> void:
	if _models.has(slot):
		_stop()


func _stop() -> void:
	if charging:
		tell_released(player.arsenal.def(), action.id if action != null else &"fire")
	charging = false
	charge = 0.0
	swing = null
	action = null
	stage = Stage.NONE
	_live.clear()
	_landed.clear()
	_queued = null
	_step = Vector2.ZERO
	if _shown != null and _shown.moves() != null:
		_shown.moves().stop()


## Swinging or charging right now.
func busy() -> bool:
	return swing != null or charging


func move_mult() -> float:
	var s := held()
	if s == null:
		return 1.0
	if charging:
		return s.charge_move_mult
	return s.swing_move_mult if swing != null else 1.0


func readout(d: WeaponDef, _hud: Node) -> Dictionary:
	if not works(d):
		return {}
	if charging and in_hand():
		return {"show": true, "label": "charging", "bar": charge, "bar_color": Color(1.0, 0.75, 0.3)}
	return {}


# ---------------------------------------------------------------- every tick

func _physics_process(delta: float) -> void:
	_combo_t -= delta
	if not in_hand() or _shown == null:
		_code_was = held_by_code.duplicate()
		return
	var d := player.arsenal.def()
	var st := held()
	if d == null or st == null:
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	for a: WeaponAction in d.actions:
		if a == null or a.delivery != WeaponAction.Delivery.SWING or a.swings.is_empty():
			continue
		var code: bool = held_by_code.get(a.id, false)
		var down: bool = (captured and player.buttons.held(self, a.id)) or code
		var press: bool = (captured and player.buttons.pressed(self, a.id)) or (code and not _code_was.get(a.id, false))
		match a.trigger:
			WeaponAction.Trigger.PRESS:
				if press:
					_press(a)
			WeaponAction.Trigger.CHARGE:
				_tick_charge(a, down, delta, st)
	_code_was = held_by_code.duplicate()
	for s: StringName in _live.keys():
		_check(s)
	if _step != Vector2.ZERO and player.can_fire():   # (the swing's lunge: along where you look, flat)
		var fwd := -player.global_basis.z
		var right := player.global_basis.x
		var want := fwd * _step.x + right * _step.y
		player.velocity.x = want.x
		player.velocity.z = want.z
	# Its place in your view: where the scene puts it, moved by the shared motion.
	_motion.weight = st.handling_weight
	_motion.tick(delta)
	_shown.position = _motion.offset
	_shown.rotation = _motion.turn


func _process(_delta: float) -> void:
	if _shown != null and in_hand():
		_shown.animate(_delta)


## A press of a press-trigger action: its next swing now, or once the one playing ends.
func _press(a: WeaponAction) -> void:
	if not player.can_fire():
		return
	if swing != null and not _chained:
		_queued = a
		return
	var i := 0
	var in_time := _combo_i >= 0 and (_combo_t > 0.0 or _chained)
	if in_time and _last != null and _last.then != null and a.swings.has(_last.then):   # (this swing leads into another: the uppercut into the overhead)
		i = a.swings.find(_last.then)
	elif in_time and a == _combo_action:
		i = (_combo_i + 1) % a.swings.size()
	_play(a, i, 1.0)


func _tick_charge(a: WeaponAction, down: bool, delta: float, st: MeleeStats) -> void:
	if charging and (not player.can_fire() or action != a):
		_stop()
		return
	if down:
		if charging:
			charge = minf(charge + delta / maxf(st.charge_time, 0.01), 1.0)
		elif swing == null and player.can_fire():
			charging = true
			charge = 0.0
			action = a
			if _shown.moves() != null and _shown.moves().has_animation(&"charge"):
				_shown.moves().play(&"charge")
			tell_charging(player.arsenal.def(), a.id)
	elif charging:
		var k := lerpf(st.charge_min, 1.0, charge)
		charging = false
		charge = 0.0
		tell_released(player.arsenal.def(), a.id)
		_play(a, 0, k)


func _play(a: WeaponAction, i: int, k: float) -> void:
	var s: SwingDef = a.swings[i]
	var mv := _shown.moves()
	if s == null or mv == null or not mv.has_animation(s.id):
		push_warning("swing %s: no animation of that name in the model" % (s.id if s != null else &"-"))
		return
	swing = s
	action = a
	_k = k
	_last = s
	stage = Stage.NONE
	_live.clear()
	_landed.clear()
	_chained = false
	_queued = null
	_step = Vector2.ZERO
	_combo_action = a
	_combo_i = i
	mv.stop()
	mv.speed_scale = held().speed
	mv.play(s.id)
	mv.advance(0.0)   # (its first keys fire now, not a tick late)
	tell_used(player.arsenal.def(), a.id)
	swung.emit(player.arsenal.weapon, s.id)


func _on_swing_done(anim: StringName) -> void:
	if swing == null or anim != swing.id:
		return
	swing = null
	stage = Stage.NONE
	_live.clear()
	_landed.clear()
	_step = Vector2.ZERO
	_combo_t = held().combo_window if held() != null else 0.0
	var q := _queued
	_queued = null
	if q != null and in_hand():
		_press(q)


# ---------------------------------------------------------------- the animation calls these

func tell() -> void:
	stage = Stage.TELL


func strike_on(s: StringName) -> void:
	if swing == null:
		return
	var h := swing.hit_for(s)
	if h == null:
		push_warning("swing %s switches on %s but has no hit for it" % [swing.id, s])
		return
	if stage != Stage.STRIKE:
		Sfx.play(swing.sound, player.global_position + Vector3.UP)
	stage = Stage.STRIKE
	_live[s] = h
	_landed[s] = []
	_check(s)


func strike_off(s: StringName) -> void:
	_live.erase(s)


func step(forward: float, side := 0.0) -> void:
	_step = Vector2(forward, side)


## From here a press goes straight on to the next swing (a queued one starts now).
func chain() -> void:
	_chained = true
	if _queued != null:
		var q := _queued
		_queued = null
		_press(q)


func recover() -> void:
	stage = Stage.RECOVER
	_live.clear()
	_step = Vector2.ZERO


# ---------------------------------------------------------------- landing hits

func _check(s: StringName) -> void:
	var hs := _shown.shape(s) if _shown != null else null
	var h := _live.get(s) as HitDef
	if hs == null or h == null:
		return
	hs.show_zone()
	var eye := player.camera.global_position
	for t: Node in Combat.hittables(get_tree()):
		if (_landed[s] as Array).has(t) or not Combat.can_hurt(t):
			continue
		if not hs.touches_capsule(Combat.hit_capsule(t)) or not Combat.reaches(eye, t):
			continue
		(_landed[s] as Array).append(t)
		_land(t, h, hs)


func _land(t: Node, h: HitDef, hs: HitShape) -> void:
	var d := player.arsenal.def()
	var st := held()
	var at := Combat.closest_point(t, hs.global_position)
	Combat.arm(d)
	for tag: String in h.tags:   # (the swing's own words on top of the weapon's)
		if not Combat.hit_tags.has(tag):
			Combat.hit_tags.append(tag)
	for c: ConditionDef in h.builds:
		Combat.builds[c] = float(Combat.builds.get(c, 0.0)) + h.builds[c] * _k
	Combat.push = h.push * _k
	Combat.lift = h.lift * _k
	Combat.pull = h.pull
	var r := Combat.strike(t, &"punch", h.damage * st.damage_mult * _k, at)
	Combat.disarm()
	if r == null:
		return
	hits_landed += 1
	if r.damage > 0.0:
		player.hit_confirmed.emit(r)
	tell_landed(d, action.id if action != null else &"fire", r)
	Fx.impact(at, Color(1.0, 0.8, 0.5), 1.0)
	if swing != null and swing.hitstop > 0.0:
		Fx.hitstop(swing.hitstop)
	if r.too_heavy and h.pull > 0.0 and st.pull_you_speed > 0.0:   # (too heavy to come: you go to it)
		var to := (Combat.center(t) - player.global_position)
		var flat := Vector3(to.x, 0.0, to.z).normalized()
		player.velocity = (flat * (1.0 - st.pull_you_up) + Vector3.UP * st.pull_you_up).normalized() * st.pull_you_speed
