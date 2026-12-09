class_name BossBase
extends CharacterBody3D
## Shared boss skeleton: health + phase 2, a LimboAI state machine built in code
## (idle -> recover -> attack -> recover ..., stunned, dead), damage flash,
## death, and stun feedback (dizzy stars, pop word, timer bar in the run UI).
##
## A boss subclass:
##   - adds its attack states in _register_attacks() with _add_state()
##   - weights them in _attack_weights(dist)
##   - can override _damage_mult(), _on_stun_fx(), _on_phase2(), get_hit_capsule()
## Needs children: Visual/Body (MeshInstance3D with a material_override),
## HealthComponent, CollisionShape3D.

signal phase_changed(phase: int)
signal attack_started(attack: StringName)
signal defeated
signal cue(sound: StringName)   ## telegraphs and impacts, for sound (Sfx listens)

@export var boss_name := "BOSS"
@export var active := false:            ## the boss is awake and fighting (the run turns it on when the fight starts)
	set(v):
		var starts := v and not active
		active = v
		if starts and is_inside_tree():
			_fight_rules()

@export_group("Practice")
## Only this attack, over and over, to learn its tell ("off" = the normal mix). The list is this boss's attacks.
@export var practice_attack := 0   ## the boss uses only this attack, over and over, so you can learn its tell ("off" = its normal mix)

@export_group("Body")
@export var max_health := 1800.0:   ## the boss's full health (weapons are tuned for fights between players: a boss's health is set to match)
	set(v):
		max_health = maxf(v, 1.0)
		# Live-tunable from the Lab while the boss is untouched.
		if is_node_ready() and not health.is_dead and health.health >= health.max_health:
			health.max_health = max_health
			health.health = max_health
@export var gravity := 30.0   ## how strongly the boss falls
@export var body_color := Color(0.55, 0.3, 0.95)   ## the colour of the boss's body

@export_group("Rhythm")
@export var recover_time := 1.3         ## seconds the boss pauses between attacks
@export var phase2_at := 0.5            ## phase 2 starts when the boss's health drops to this share (0.5 = half)
@export var phase2_speed := 1.35        ## in phase 2, wind-ups and pauses are this much faster (1.35 = 35% faster)
@export var move_speed := 5.0   ## how fast the boss moves between attacks, in m/s
@export var keep_distance := 13.0       ## between attacks, the boss tries to stay about this many metres from you

@export_group("Stun")
@export var stun_time := 1.8   ## how long a stun lasts, in seconds
@export var stun_stars := true            ## dizzy stars circle a stunned boss's head
@export var stun_pop := true              ## a big word pops up when the boss gets stunned
@export var stun_bar := true              ## a timer under the boss bar shows how much stun is left

## Shown in the run UI while stunned / on the pop word.
var stun_message := "STUNNED — HIT THE WEAK SPOT!"
var stun_word := "STUNNED!"
var stars_height := 5.4
var pop_height := 7.2

@onready var health: HealthComponent = $HealthComponent
@onready var visual: Node3D = $Visual
@onready var body_mesh: MeshInstance3D = $Visual/Body

var phase := 1
var stunned := false
var current_attack: StringName = &""

var _hsm: LimboHSM
var _states := {}
var _attacks: Array[StringName] = []
var _t := 0.0
var _step := 0
var _last_attack: StringName = &""
var _queued: StringName = &""
var _body_mat: StandardMaterial3D
var _squash: Tween
var _stars: Node3D
var _rest_scale := Vector3.ONE   ## Visual's scale in the scene (bosses can be scaled up)
var stationary := false          ## never moves (no gravity, no push-out from overlapping debris) - e.g. MOLTO
## Online, in a fight someone else runs (NetFights): a copy of their boss. It doesn't think;
## it's placed from their updates (net_apply) and your hits on it go to them.
var net_copy := false
var _net_dead := false
## Online: how it looks, sent to (runner) or taken from (copy) the others in the fight.
var look: NetLook


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	health.max_health = max_health
	health.health = max_health
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	_rest_scale = visual.scale
	_body_mat = (body_mesh.material_override as StandardMaterial3D).duplicate()
	_body_mat.albedo_color = body_color
	body_mesh.material_override = _body_mat
	_setup()
	_build_brain()
	net_copy = Net.fights.follower()   # (online) someone else runs this fight: this is a copy of their boss


## Subclass hook: build visuals etc. (before the brain exists).
func _setup() -> void:
	pass


## Subclass hook: _add_state(&"name", enter, update) for each attack.
func _register_attacks() -> void:
	pass


## Subclass hook: attack -> weight for this pick.
func _attack_weights(_dist: float) -> Dictionary:
	return {}


# ---------------------------------------------------------------- brain

func _build_brain() -> void:
	_hsm = LimboHSM.new()
	_hsm.name = "Brain"
	_hsm.update_mode = LimboHSM.MANUAL
	add_child(_hsm)
	_add_state(&"idle", _idle_enter, _idle_update)
	_add_state(&"recover", _recover_enter, _recover_update)
	_register_attacks()
	_add_state(&"stunned", _stunned_enter, _stunned_update)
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
	if not id in [&"idle", &"recover", &"stunned", &"dead"]:
		_attacks.append(id)


## Attack names (console autocomplete, tests).
func attack_names() -> Array[StringName]:
	return _attacks


func _go(state: StringName) -> void:
	if stunned:
		stunned = false
		_stun_fx(false)
	_on_leave_state()
	_t = 0.0
	_step = 0
	_hsm.dispatch(state)


## Subclass hook: clean up attack visuals when any state change happens.
func _on_leave_state() -> void:
	pass


func state_name() -> StringName:
	var s := _hsm.get_active_state()
	return StringName(s.name) if s != null else &""


## Force an attack or state (console / tests).
func force_attack(attack: StringName) -> void:
	if _states.has(attack) and not health.is_dead:
		_go(attack)


func _physics_process(delta: float) -> void:
	if look == null and Net.online():   # (online) its look goes to the others in the fight, or comes from the runner
		look = NetLook.new(self, net_copy)
		look.start()
	if net_copy:   # (online) a copy doesn't think: the runner's boss is shown
		_copy_tick(delta)
		return
	_own_begin()
	_tick(delta)
	_own_end()


## Hook: the boss's own frame. The usual one falls, thinks and moves; a boss adds to it
## (super(delta) first) or replaces it. Never runs on a copy (online).
func _tick(delta: float) -> void:
	if health.is_dead:   # collision is off once dead; don't fall through the world
		return
	if stationary:
		_hsm.update(delta)
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	_hsm.update(delta)
	move_and_slide()


## Around anything the boss does by itself (its update, taking a hit): online, its effects
## are mirrored and what it puts in the scene is a part of its look for the others.
func _own_begin() -> void:
	Fx.mirror += 1
	if look != null:
		look.begin()


func _own_end() -> void:
	Fx.mirror -= 1
	if look != null:
		look.end()




func _speed() -> float:
	return phase2_speed if phase == 2 else 1.0


## The fight starts: a boss whose fight has its own rules (souls_rules_fight: no regen, a full
## belt with the usual heals) turns them on for every player on this PC. Each game does its own (a friend's
## copy too), so everyone in the fight plays by them.
func _fight_rules() -> void:
	if get("souls_rules_fight") == true:
		for p: Player in Players.all():
			p.souls_rules = true
			p.items.refill_all()   # (a full belt: the usual heals)


## Who it goes after: the nearest player, online friends in the fight too (their stand-ins
## answer what it asks a player: FriendTarget). Every boss asks this, never Players.nearest.
func _player() -> Node3D:
	return Players.nearest_target(global_position)



func _flat_to_player() -> Vector3:
	var p := _player()
	if p == null:
		return Vector3.ZERO
	var d := p.global_position - global_position
	d.y = 0.0
	return d


func _face(dir: Vector3, delta: float, rate := 5.0) -> void:
	if dir.length_squared() < 0.01:
		return
	var want := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, want, 1.0 - exp(-rate * delta))


func _log(event: String, data := {}) -> void:
	Telemetry.log_event(event, data)


# ---------------------------------------------------------------- idle / recover

func _idle_enter() -> void:
	current_attack = &""
	velocity.x = 0.0
	velocity.z = 0.0


func _idle_update(delta: float) -> void:
	_face(_flat_to_player(), delta, 3.0)
	_idle_anim(Time.get_ticks_msec() / 1000.0)
	if active:
		_go(&"recover")


func _recover_enter() -> void:
	current_attack = &""


func _recover_update(delta: float) -> void:
	_t += delta
	var to := _flat_to_player()
	_face(to, delta)
	# Drift to keep a fighting distance.
	var dist := to.length()
	var move := Vector3.ZERO
	if dist > keep_distance + 3.0:
		move = to.normalized()
	elif dist < keep_distance - 3.0:
		move = -to.normalized()
	velocity.x = move.x * move_speed
	velocity.z = move.z * move_speed
	_idle_anim(_t)
	if not active:
		_go(&"idle")
	elif _t >= recover_time / _speed():
		_idle_anim(-1.0)
		_go(_pick_attack(dist))


## Subclass hook: bob / spin while waiting. t < 0 = reset to rest pose.
func _idle_anim(t: float) -> void:
	visual.position.y = 0.0 if t < 0.0 else absf(sin(t * 6.0)) * 0.2


## The attack being practised, or &"" for the normal mix.
func practice_name() -> StringName:
	return _attacks[practice_attack - 1] if practice_attack >= 1 and practice_attack <= _attacks.size() else &""


## Subclass hook: can this attack start right now? (practice waits until it can)
func _practice_ready(_attack: StringName) -> bool:
	return true


## The Lab shows practice_attack as a list of this boss's own attacks.
func _validate_property(property: Dictionary) -> void:
	if property["name"] == "practice_attack":
		property["hint"] = PROPERTY_HINT_ENUM
		property["hint_string"] = ",".join(PackedStringArray(["off"] + Array(_attacks).map(func(a: StringName) -> String: return String(a))))


func _pick_attack(dist: float) -> StringName:
	if _queued != &"":
		var q := _queued
		_queued = &""
		return q
	var drill := practice_name()
	if drill != &"":
		return drill if _practice_ready(drill) else &"recover"
	var weights := _attack_weights(dist)
	if weights.is_empty():
		return &"recover"
	if _last_attack != &"" and weights.has(_last_attack):
		weights[_last_attack] *= 0.25   # rarely the same twice
	var total := 0.0
	for w: float in weights.values():
		total += w
	var roll := randf() * total
	for k: StringName in weights:
		roll -= weights[k]
		if roll <= 0.0:
			return k
	return weights.keys()[0]


func _begin_attack(attack: StringName) -> void:
	current_attack = attack
	_last_attack = attack
	velocity.x = 0.0
	velocity.z = 0.0
	attack_started.emit(attack)


# ---------------------------------------------------------------- stunned

func _stunned_enter() -> void:
	current_attack = &"stunned"
	stunned = true
	_log("boss_stunned")
	cue.emit(&"stunned")
	_stun_fx(true)


func _stunned_update(delta: float) -> void:
	_t += delta
	visual.rotation.z = sin(_t * 18.0) * 0.12 * (1.0 - _t / stun_time)
	if _stars != null and _stars.visible:
		_stars.rotation.y += delta * 5.0
		for s: Node3D in _stars.get_children():
			s.rotation += Vector3(delta * 4.0, delta * 6.0, delta * 5.0)
	_stun_tick(delta)
	if _t >= stun_time:
		_go(&"recover")


## Subclass hook: per-frame stun visuals (pulsing weak spot...).
func _stun_tick(_delta: float) -> void:
	pass


## 0..1 of the stun still left (0 when not stunned).
func stun_left() -> float:
	if not stunned:
		return 0.0
	return clampf(1.0 - _t / maxf(stun_time, 0.01), 0.0, 1.0)


# ---------------------------------------------------------------- run UI (a boss overrides what it shows)

## [cracks, needed] for shell pips under the boss bar; [] = no shell (SPINDL has one).
func shell_state() -> Array:
	return []


## The words beside the shell pips.
func shell_label() -> String:
	return "SHELL — PARRY TO CRACK"


## A line next to the boss bar; "" = none (GLOOP counts its blobs).
func status_text() -> String:
	return ""


## [posture, max] for the posture bar; [] = no posture (PIQUE has one).
func posture_state() -> Array:
	return []


## Open to a punish right now (shown next to the posture bar).
func is_open() -> bool:
	return false


func _stun_fx(on: bool) -> void:
	if not on:
		visual.rotation.z = 0.0
	if on and stun_stars:
		if _stars == null:
			_build_stars()
		_stars.visible = true
	elif _stars != null:
		_stars.visible = false
	if on and stun_pop:
		pop_word(stun_word)
	_on_stun_fx(on)


## Subclass hook: show / hide the weak spot highlight.
func _on_stun_fx(_on: bool) -> void:
	pass


# ---------------------------------------------------------------- damage

## Body for hit detection: vertical capsule [a, b, radius].
func get_hit_capsule() -> Array:
	var base := global_position
	return [base + Vector3.UP * 1.4, base + Vector3.UP * 3.0, 1.6]


# Every way a boss can be hit comes in here (weapons call these). Online, on a copy the hit
# shows at once and goes to the fight's runner, who takes it the same way; a boss only
# fills the hooks below (_hit, _punch, _hook_punch, _parry_hit).

func take_hit(amount: float, at: Vector3) -> HitResult:
	return _take(&"hit", amount, at, 0)


## A punch or a sword cut.
func take_punch(amount: float, at: Vector3) -> HitResult:
	return _take(&"punch", amount, at, 0)


## A punch on arriving at the end of the grapple.
func take_hook_punch(amount: float, at: Vector3) -> HitResult:
	return _take(&"hook", amount, at, 0)


## A parried shot coming back (extra: 2 for a gold one).
func take_parry_hit(amount: float, at: Vector3, extra := 1) -> HitResult:
	return _take(&"parry", amount, at, extra)


## Who landed the hit being taken now, and with what (online, a friend's hit names them).
var hit_by: Node3D = null
var hit_tool := ""


func _take(kind: StringName, amount: float, at: Vector3, extra: int) -> HitResult:
	if health.is_dead:
		return HitResult.new()
	if net_copy:   # (online) it shows now; the fight's runner takes it
		var r := HitResult.new()
		r.damage = amount * _damage_mult(at, r)
		_on_damaged(r.damage, at, r.crit)
		var how := "slam" if Combat.slamming and kind == &"hit" else String(kind)
		Net.hit_boss(how, amount, at, extra, tool_of(Players.local()))
		return r
	_own_begin()
	var r: HitResult
	match kind:
		&"punch":
			r = _punch(amount, at)
		&"hook":
			r = _hook_punch(amount, at)
		&"parry":
			r = _parry_hit(amount, at, extra)
		_:
			r = _hit(amount, at)
	_own_end()
	return r


## The one hitting it now: a friend (online), else you.
func hitter() -> Node3D:
	return hit_by if hit_by != null else _player()


## What they hit it with ("melee", "rifle"...).
func hitter_tool() -> String:
	return hit_tool if hit_by != null else tool_of(_player())


## Is this the boss, or something of it (ARGOSY's deck), here or a friend's copy of it?
static func part_of_boss(o: Object) -> bool:
	var n := o as Node
	while n != null:
		if n.is_in_group("boss"):
			return true
		n = n.get_parent()
	return false


static func tool_of(p: Node3D) -> String:
	if p == null or p.gun == null:
		return "other"
	var d: WeaponDef = Weapons.def(int(p.gun.weapon))
	return "other" if d == null else ("melee" if d.is_blade() else String(d.id))


func _punch(amount: float, at: Vector3) -> HitResult:
	return take_hit(amount, at)


func _hook_punch(amount: float, at: Vector3) -> HitResult:
	return take_punch(amount, at)


func _parry_hit(amount: float, at: Vector3, _extra := 1) -> HitResult:
	return take_hit(amount, at)


## Hook: a hit landing (the boss's own rules: armour, weak spots...).
func _hit(amount: float, at: Vector3) -> HitResult:
	var r := HitResult.new()
	if health.is_dead:
		return r
	r.damage = amount * _damage_mult(at, r)
	r.killed = health.take_damage(r.damage, at, r.crit)
	_after_hit(r)
	return r


## Subclass hook: damage multiplier for a hit at a point; set r.crit for weak spots.
func _damage_mult(_at: Vector3, _r: HitResult) -> float:
	return 1.0


func _after_hit(r: HitResult) -> void:
	if not r.killed and phase == 1 and health.health <= health.max_health * phase2_at:
		_enter_phase2()


func _enter_phase2() -> void:
	phase = 2
	body_color = body_color.lerp(Color(1.0, 0.25, 0.35), 0.5)
	_body_mat.albedo_color = body_color
	Fx.shake(0.7)
	Fx.kill_burst(global_position + Vector3.UP * 2.5, Color(1.0, 0.3, 0.4))
	_on_phase2()
	phase_changed.emit(2)


func _on_phase2() -> void:
	pass


func _on_damaged(amount: float, at: Vector3, crit: bool) -> void:
	Fx.damage_number(at, amount, crit, 1.3)
	_body_mat.emission_enabled = true
	_body_mat.emission = Color.WHITE
	_body_mat.emission_energy_multiplier = 0.8
	var tw := create_tween()
	tw.tween_property(_body_mat, "emission_energy_multiplier", 0.0, 0.1)
	if crit:
		_pulse(Vector3(1.12, 0.9, 1.12))


func _on_died(_crit: bool) -> void:
	active = false
	if not net_copy and Net.online() and Net.fights.in_fight():   # (online: everyone sees who landed the last hit)
		var h := hitter()
		var pal: Variant = h.get("friend") if h != null else null
		var who: int = (pal as RemotePlayer).peer_id if pal is RemotePlayer and is_instance_valid(pal) else Net.my_id()
		Net.send_event("boss_kill", [who])
		Net.show_finisher(who)
	_go(&"dead")
	for c in get_children():   # every hitbox (PIQUE has a separate head)
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)
	Fx.hitstop(0.25, 0.05)
	Fx.shake(1.0)
	for i in 5:
		var off := Vector3(randf_range(-1.5, 1.5), randf_range(0.5, 4.0), randf_range(-1.5, 1.5))
		Fx.kill_burst(global_position + off, Color.from_hsv(randf(), 0.7, 1.0))
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(visual, "scale", _rest_scale * 1.5, 0.12)
	tw.tween_property(visual, "scale", _rest_scale * 0.01, 0.25)
	tw.tween_callback(func() -> void: visual.visible = false)
	defeated.emit()


# ---------------------------------------------------------------- visuals

func _pulse(to: Vector3) -> void:
	if _squash != null:
		_squash.kill()
	visual.scale = to * _rest_scale
	_squash = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_squash.tween_property(visual, "scale", _rest_scale, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_stars() -> void:
	_stars = Node3D.new()
	_stars.name = "Stars"
	_stars.position = Vector3(0, stars_height, 0)
	visual.add_child(_stars)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.9, 0.2)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.8, 0.1)
	m.emission_energy_multiplier = 2.0
	var box := BoxMesh.new()
	box.size = Vector3(0.38, 0.38, 0.38)
	for i in 4:
		var star := Node3D.new()   # two crossed cubes = sparkly star
		var a := TAU * i / 4.0
		star.position = Vector3(cos(a), sin(a * 2.0) * 0.15, sin(a)) * 1.5
		for r in [0.0, PI / 4.0]:
			var mi := MeshInstance3D.new()
			mi.mesh = box
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.rotation.z = r
			star.add_child(mi)
		_stars.add_child(star)


## Big billboard word above the boss ("STUNNED!", "ARMORED!").
func pop_word(text: String, color := Color(1.0, 0.9, 0.2)) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 160
	l.outline_size = 32
	l.pixel_size = 0.005
	l.modulate = color
	l.outline_modulate = Color(0.25, 0.05, 0.3)
	l.top_level = true
	add_child(l)
	l.global_position = global_position + Vector3.UP * pop_height
	l.scale = Vector3.ONE * 0.2
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE * 1.25, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector3.ONE, 0.1)
	tw.tween_interval(0.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)


## Fire one enemy projectile.
func shoot(from: Vector3, vel: Vector3, damage: float, radius := 0.35, light := true, gold := false) -> Projectile:
	var proj := Projectile.new()
	proj.gold = gold
	proj.velocity = vel
	proj.damage = damage
	proj.radius = radius
	proj.source = self
	proj.glow_light = light
	proj.label = "%s %s" % [boss_name.to_lower(), current_attack] if current_attack != &"" else "boss volley"
	cue.emit(&"boss_shot")
	get_tree().current_scene.add_child(proj)
	proj.global_position = from
	return proj


# ---------------------------------------------------------------- online (a fight together)
# The fight's runner (who opened the door) sends how the boss is, 20 times a second
# (net_state: where, health, phase, stun) and how it looks (NetLook: every part, made
# by itself, no code per boss); everyone else in the fight shows a copy (net_apply). A boss
# may add numbers only it has that aren't looks (net_extra / net_show).

const NET_BASE := 9   ## numbers every boss sends


## (runner) [x, y, z, facing, health 0..1, phase, stunned, dead, stun left] + net_extra().
func net_state() -> PackedFloat32Array:
	var at := global_position
	var out := PackedFloat32Array([at.x, at.y, at.z, rotation.y, health.health / maxf(health.max_health, 1.0), float(phase),
		1.0 if stunned else 0.0, 1.0 if health.is_dead else 0.0, stun_left()])
	out.append_array(net_extra())
	return out


## Override: numbers only this boss has that aren't how it looks.
func net_extra() -> PackedFloat32Array:
	return PackedFloat32Array()


## Override: take those numbers on the copy.
func net_show(_extra: PackedFloat32Array) -> void:
	pass


## (copy) The runner's boss, as a NetTracks frame: [clock, where, facing, 0, the rest of net_state].
func net_apply(f: Array) -> void:
	if f.size() < NET_BASE:
		return
	global_position = f[1]
	rotation.y = float(f[2])
	var r := f.slice(4)   # health onwards
	if r[3] > 0.5:
		if not _net_dead:   # beaten: it goes like it does for the runner (and the fight is won here too)
			_net_dead = true
			health.health = 0.0
			health.is_dead = true
			health.died.emit(false)
		return
	health.health = clampf(float(r[0]), 0.0, 1.0) * health.max_health
	if int(r[1]) >= 2 and phase < int(r[1]):
		phase = int(r[1])
		Fx.shake(0.7)
		Fx.kill_burst(global_position + Vector3.UP * 2.5, Color(1.0, 0.3, 0.4))
		phase_changed.emit(phase)
	var s: bool = r[2] > 0.5
	if s != stunned:
		stunned = s
		current_attack = &"stunned" if s else &""
		if s:
			cue.emit(&"stunned")
			if stun_pop:   # (the stars and highlights are parts of its look: they come with it)
				pop_word(stun_word)
	if stunned:
		_t = (1.0 - clampf(float(r[4]), 0.0, 1.0)) * stun_time   # (the stun bar)
	if r.size() > NET_BASE - 4:
		net_show(PackedFloat32Array(r.slice(NET_BASE - 4)))


## (copy) Each frame: the look eases toward the runner's.
func _copy_tick(delta: float) -> void:
	if look != null:
		look.tick(delta)



## A hit on someone (you, or online on the runner's game a friend's stand-in): the
## damage, and a shove that only lands if the hit does.
static func hurt(p: Node3D, damage: float, dir: Vector3, what: String, shove := Vector3.ZERO) -> void:
	if p is Player:
		(p as Player).take_hit(damage, dir, what)
		(p as Player).velocity += shove
	elif p != null and p.has_method("take_hit_and_launch"):
		p.call("take_hit_and_launch", damage, dir, what, shove)
	elif p != null:
		p.call("take_hit", damage, dir, what)
