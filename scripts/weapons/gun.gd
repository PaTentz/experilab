class_name Gun
extends Node3D
## Hitscan gun driven by a WeaponStats resource. Viewmodel reacts to movement,
## learnable recoil pattern, muzzle flash, tracers, casings and bullet holes.
## The weapons are the Weapons list (WeaponDef files): the rifle, a pump shotgun, a charge
## rail and the sword (the Lab can turn some off). The number keys (1 = the first slot...) or
## the mouse wheel swap; `stats` is always the one in your hands, so everything that reads
## gun.stats (HUD, aim, recoil) follows the swap. A blade (the sword) is worked by the Sword
## node while this stands down.

signal fired
signal hit_confirmed(result: HitResult)
## Every shot, for debug overlays: the real ray (camera to end point).
signal shot(from: Vector3, to: Vector3, hit_target: bool, hit_world: bool)
signal reload_started
signal reloaded(perfect: bool)
signal jammed
signal swapped(weapon: int)   ## the slot now in your hands (Weapons.def(slot) says which weapon)
signal blast_jumped            ## a shot aimed down launched you
signal air_kicked              ## a shot in the air / on the rope shoved you back
signal hot_reloaded(weapon: int)  ## a gun you swapped away empty finished reloading in the background
signal charge_started          ## rail: began holding fire
signal charge_full             ## rail: the charge just topped out
signal charge_ended            ## rail: fired, or the charge was dropped

@export var stats: WeaponStats
@export var player: Player
@export var rest_position := Vector3(0.32, -0.28, -0.55)   ## where the gun sits on screen normally (looks only)
@export var aim_position := Vector3(0.0, -0.24, -0.66)   ## where the gun sits on screen when aiming down sights (looks only)

@export_group("Loadout")
@export var shotgun_enabled := true:    ## the shotgun is in your loadout (key 2): strong up close
	set(v):
		shotgun_enabled = v
		_loadout_changed()
@export var rail_enabled := true:       ## the rail is in your loadout (key 3): hold to charge, huge single hits at range
	set(v):
		rail_enabled = v
		_loadout_changed()
@export var swap_time := 0.3           ## seconds to switch guns (you can't shoot meanwhile)
@export_range(0.0, 0.4) var fire_buffer := 0.15   ## a click this many seconds before the gun is ready (mid-switch or between shots) still fires
@export var hot_swap := true            ## switch away from an empty or reloading gun and it reloads in the background; come back early and the reload carries on in your hands
@export var hot_swap_time_mult := 1.0  ## how long a background reload takes compared with a normal one (1 = the same)

var blade_stats: WeaponStats   ## a stand-in for blades, so everything reading gun.stats keeps working: no aim, no magazine, the sword crosshair
var weapon := 0                 ## the slot in your hands (Weapons.def(weapon) is the weapon)
var last_weapon := 0            ## the one before (controller: Triangle / Y swaps back to it)
var _stats: Array[WeaponStats] = []   ## each slot's stats (blades: blade_stats)
var swapping := false
var _swap_t := 0.0
var _swap_to := 0
var _swap_pose := 0.0
var _ammo_of: Array[int] = []      ## each gun keeps its own magazine (by slot)
var _cool_of: Array[float] = []    ## each gun keeps its own cooldown (holstered ones keep cooling)
var _bg_reload: Array[float] = []  ## seconds left on each holstered gun's background reload (hot swap)
var _bg_total: Array[float] = []
var _close_hits := 0           ## pellets that landed point-blank this shot
var _hot_progress := -1.0      ## reload progress when a swap cancelled it (-1 = wasn't reloading)
var _fire_buffer_t := 0.0
var charge := 0.0               ## 0..1 while holding fire on a charge gun (HUD and spread read it)
var charging := false
var _rail_parts: Node3D
var _rail_body_mat: StandardMaterial3D
var _coil_mat: StandardMaterial3D
var blast_jumps_left := 0       ## shotgun jumps left this airtime (refilled on the ground)
var _pump := 0.0              ## shotgun forend slide after a shot (1 = fully back)
var _stance_mult := 1.0         ## live stance spread (eased): crouch shrinks it
var _move_add := 0.0
var _air_add := 0.0
var _rifle_parts: Array[Node3D] = []
var _shotgun_parts: Node3D
var _rifle_muzzle_z := 0.0
var _rifle_body_mat: Material
var _shotgun_body_mat: StandardMaterial3D

@onready var model: Node3D = $Model
@onready var muzzle: Node3D = $Model/Muzzle
@onready var eject_port: Node3D = $Model/Eject
@onready var flash: MeshInstance3D = $Model/Muzzle/Flash
@onready var flash_light: OmniLight3D = $Model/Muzzle/FlashLight

var _cooldown := 0.0
var _kick := 0.0
var _sway := Vector2.ZERO
var _bob_t := 0.0
var _flash_time := 0.0
var _shot_index := 0
var _since_shot := 99.0
var _sprint_pose := 0.0
## 0 = hip, 1 = fully aimed down sights (camera, player and HUD read this).
var aim_amount := 0.0

# Magazine / reload state (HUD reads these)
var ammo := 0
var reloading := false
var reload_progress := 0.0      ## 0..1 along the reload bar
var reload_tried := false
var reload_jammed := false
var perfect_buff := 0.0         ## seconds of perfect-reload damage boost left
var _reload_duration := 1.0
var _reload_pose := 0.0
var mantle_pose := 0.0          ## 0..1: how far the gun is tucked away for a ledge climb


func _ready() -> void:
	model.position = rest_position
	flash.visible = false
	flash_light.visible = false
	# Inert when opened on its own in the editor / without a player.
	blade_stats = WeaponStats.new()
	blade_stats.ads_enabled = false
	blade_stats.magazine_enabled = false
	blade_stats.crosshair = 3
	for k: String in ["spread_first", "spread_max", "spread_air", "spread_move"]:
		blade_stats.set(k, 0.0)
	for d in Weapons.LIST:   # each slot: its stats (the first gun's can come from the scene), a full magazine
		var s: WeaponStats = blade_stats if d.is_blade() else d.stats
		if _stats.is_empty() and stats != null and not d.is_blade():
			s = stats
		_stats.append(s)
		_ammo_of.append(s.magazine_size if s != null and not d.is_blade() else 0)
		_cool_of.append(0.0)
		_bg_reload.append(0.0)
		_bg_total.append(1.0)
	if stats != null:
		ammo = stats.magazine_size
	_build_shotgun_model()
	_build_rail_model()
	set_physics_process(player != null and stats != null)
	set_process(player != null)
	set_process_unhandled_input(player != null)


# ---------------------------------------------------------------- weapon swap

func _unhandled_input(event: InputEvent) -> void:
	var owned := loadout()
	if owned.size() < 2 or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo:
		var slot := slot_for_key(k.physical_keycode)
		if slot >= 0:
			switch_to(slot)
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		var step := 1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
		var at := maxi(owned.find(_swap_to if swapping else weapon), 0)
		switch_to(owned[posmod(at + step, owned.size())])


## The number key for a slot: 1 = the first, 2 = the second... (-1: not a weapon key).
static func slot_for_key(keycode: Key) -> int:
	var slot := int(keycode) - int(KEY_1)
	return slot if slot >= 0 and slot < mini(Weapons.count(), 9) else -1


## The slots you carry right now, in order (each weapon's own say: always / its Lab knob /
## the Sword's on-off). The Sword's "sword only" leaves just the blades.
func loadout() -> Array[int]:
	var sw: Sword = player.sword if player != null else null
	var blades_only: bool = sw != null and sw.enabled and sw.sword_only
	var out: Array[int] = []
	for i in Weapons.count():
		var d := Weapons.def(i)
		if blades_only and not d.is_blade():
			continue
		if d.is_blade():
			if sw != null and sw.enabled:
				out.append(i)
		elif stats_of(i) != null and (d.always or d.loadout_knob == "" or bool(get(d.loadout_knob))):
			out.append(i)
	return out


func stats_of(w: int) -> WeaponStats:
	return _stats[w] if w >= 0 and w < _stats.size() else null


## The weapon in your hands.
func def() -> WeaponDef:
	return Weapons.def(weapon)


## A blade in your hands (the sword): the gun stands down.
func holding_blade() -> bool:
	return Weapons.is_blade(weapon)


## A weapon was turned off: holding it, you go back to the first one you still carry.
func _loadout_changed() -> void:
	if not is_node_ready():
		return
	var owned := loadout()
	if not owned.is_empty() and not owned.has(weapon):
		_set_weapon(owned[0])


## Start putting this gun away and raising the other one.
func switch_to(w: int) -> void:
	if not loadout().has(w):
		return
	_cancel_charge()
	if w == (_swap_to if swapping else weapon):
		return
	if reloading:   # cancel the reload: the magazine stays as it was
		_hot_progress = reload_progress   # hot swap: the background reload picks up from here
		reloading = false
		reload_progress = 0.0
	if swapping and w == weapon:   # changed your mind half-way: just come back up
		swapping = false
		_hot_progress = -1.0
		return
	swapping = true
	_swap_to = w
	_swap_t = 0.0


func _tick_swap(delta: float) -> void:
	if not swapping:
		return
	var before := _swap_t
	_swap_t += delta
	var half := swap_time * 0.5
	if before < half and _swap_t >= half:   # gun is out of view: change it
		_set_weapon(_swap_to)
	if _swap_t >= swap_time:
		swapping = false


## Change the gun in your hands right now (no animation).
func _set_weapon(w: int) -> void:
	if w == weapon or _stats.is_empty():
		return
	var old := weapon
	_ammo_of[weapon] = ammo
	last_weapon = old
	var old_stats := stats
	weapon = w
	stats = stats_of(w)
	ammo = _ammo_of[w]
	_cancel_charge()
	reloading = false
	reload_progress = 0.0
	_shot_index = 0
	_cool_of[old] = _cooldown
	_cooldown = maxf(_cool_of[w], 0.0)   # the new gun's own cooldown, not the one you just put away
	_hot_swap(old, old_stats, w)
	_show_model(w)
	swapped.emit(w)


## Hot swap: the gun you put away empty (or mid-reload) reloads in the background; the one
## you raise, if its background reload isn't done, carries on reloading in your hands.
func _hot_swap(old: int, old_stats: WeaponStats, w: int) -> void:
	var progress := _hot_progress
	_hot_progress = -1.0
	if hot_swap and old_stats != null and old_stats.magazine_enabled and not Weapons.is_blade(old) \
			and _ammo_of[old] < old_stats.magazine_size and (_ammo_of[old] <= 0 or progress >= 0.0):
		_bg_total[old] = maxf(old_stats.reload_time * hot_swap_time_mult, 0.05)
		_bg_reload[old] = _bg_total[old] * (1.0 - maxf(progress, 0.0))
	if _bg_reload[w] > 0.0:   # (mid-swap, so set the reload up directly: start_reload refuses while swapping)
		var left: float = _bg_reload[w] / _bg_total[w]
		_bg_reload[w] = 0.0
		reloading = true
		reload_tried = false
		reload_jammed = false
		_reload_duration = maxf(stats.reload_time, 0.05)
		reload_progress = 1.0 - left
		reload_started.emit()


## Background reloads of holstered guns tick down; a finished one fills that magazine.
func _tick_hot_reloads(delta: float) -> void:
	for i in _bg_reload.size():
		if _bg_reload[i] > 0.0 and i != weapon:
			_bg_reload[i] -= delta
			if _bg_reload[i] <= 0.0:
				_bg_reload[i] = 0.0
				var s := stats_of(i)
				if s != null:
					_ammo_of[i] = s.magazine_size
					hot_reloaded.emit(i)


## The model of the weapon in your hands: each look (WeaponDef.look) is built below; a look
## with no model of its own here shows the rifle's.
func _show_model(w: int) -> void:
	var d := Weapons.def(w)
	if d == null or d.is_blade():   # the whole gun model hides (_process); the Sword draws itself
		return
	var look := d.look if d.look in [&"rifle", &"shotgun", &"rail"] else &"rifle"
	for n in _rifle_parts:
		n.visible = look == &"rifle"
	if _shotgun_parts != null:
		_shotgun_parts.visible = look == &"shotgun"
	if _rail_parts != null:
		_rail_parts.visible = look == &"rail"
	muzzle.position.z = d.muzzle_z if d.muzzle_z != 0.0 else _rifle_muzzle_z
	muzzle.position.y = d.muzzle_y
	var body := model.get_node_or_null("Body") as MeshInstance3D
	if body != null and _shotgun_body_mat != null:
		body.material_override = {&"rifle": _rifle_body_mat, &"shotgun": _shotgun_body_mat, &"rail": _rail_body_mat}[look]


## Same block style as the rifle: two fat barrels, a wooden pump and stock.
func _build_shotgun_model() -> void:
	_rifle_muzzle_z = muzzle.position.z
	var body := model.get_node_or_null("Body") as MeshInstance3D
	if body != null:   # the big slab you see most: pink on the shotgun, so you know at a glance
		_rifle_body_mat = body.material_override
		_shotgun_body_mat = (_rifle_body_mat as StandardMaterial3D).duplicate() if _rifle_body_mat is StandardMaterial3D else StandardMaterial3D.new()
		_shotgun_body_mat.albedo_color = Color(1.0, 0.32, 0.6)
	for n: String in ["Barrel", "Sight"]:
		var part := model.get_node_or_null(n) as Node3D
		if part != null:
			_rifle_parts.append(part)
	_shotgun_parts = Node3D.new()
	_shotgun_parts.name = "ShotgunParts"
	_shotgun_parts.visible = false
	model.add_child(_shotgun_parts)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.22, 0.22, 0.3)
	steel.roughness = 0.4
	steel.metallic = 0.5
	var wood := StandardMaterial3D.new()   # the pump: same cyan accent as the rifle sight
	wood.albedo_color = Color(0.3, 0.9, 1.0)
	wood.roughness = 0.6
	for x: float in [-0.032, 0.032]:
		_box(_shotgun_parts, Vector3(0.075, 0.075, 0.46), Vector3(x * 1.2, 0.03, -0.42), steel, "Barrel")
	_box(_shotgun_parts, Vector3(0.17, 0.1, 0.2), Vector3(0.0, -0.04, -0.4), wood, "Pump")
	_box(_shotgun_parts, Vector3(0.03, 0.03, 0.03), Vector3(0.0, 0.07, -0.6), steel, "Bead")


## The rail: lime body, two long prongs, glowing coils that fill up as it charges, a scope.
func _build_rail_model() -> void:
	if _shotgun_body_mat != null:
		_rail_body_mat = _shotgun_body_mat.duplicate()
		_rail_body_mat.albedo_color = Color(0.55, 1.0, 0.3)
	_rail_parts = Node3D.new()
	_rail_parts.name = "RailParts"
	_rail_parts.visible = false
	model.add_child(_rail_parts)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.2, 0.2, 0.28)
	steel.roughness = 0.35
	steel.metallic = 0.6
	_coil_mat = StandardMaterial3D.new()
	_coil_mat.albedo_color = Color(0.3, 0.9, 1.0)
	_coil_mat.emission_enabled = true
	_coil_mat.emission = Color(0.3, 0.9, 1.0)
	_coil_mat.emission_energy_multiplier = 0.0
	for x: float in [-0.03, 0.03]:   # twin prongs
		_box(_rail_parts, Vector3(0.025, 0.06, 0.62), Vector3(x, 0.03, -0.55), steel, "Prong")
	for z: float in [-0.36, -0.5, -0.64]:   # coils around the prongs
		_box(_rail_parts, Vector3(0.11, 0.1, 0.035), Vector3(0.0, 0.03, z), _coil_mat, "Coil")
	_box(_rail_parts, Vector3(0.05, 0.05, 0.2), Vector3(0.0, 0.1, -0.22), steel, "Scope")
	_box(_rail_parts, Vector3(0.062, 0.062, 0.02), Vector3(0.0, 0.1, -0.32), _coil_mat, "ScopeLens")


func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material, n: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	mi.name = n
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	for i in _cool_of.size():
		_cool_of[i] -= delta
	_fire_buffer_t -= delta
	_since_shot += delta
	perfect_buff = maxf(perfect_buff - delta, 0.0)
	if _since_shot > stats.pattern_reset_time:
		_shot_index = 0
	_tick_reload(delta)
	_tick_swap(delta)
	_tick_hot_reloads(delta)
	_tick_stance(delta)
	if (player.is_on_floor() and player._launch_t <= 0.0) or player.wallrunning:   # not the frame you blasted off
		blast_jumps_left = stats.blast_jumps_in_air
	if holding_blade():   # the Sword node handles the mouse buttons
		_fire_buffer_t = 0.0
		return
	if InputMap.has_action("reload") and Input.is_action_just_pressed("reload"):
		press_reload()
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var held := Input.is_action_pressed("fire") and captured
	if captured and Input.is_action_just_pressed("fire"):
		_fire_buffer_t = fire_buffer
	if stats.charge_time > 0.0:
		tick_charge(delta, held)
	elif held:
		try_fire()
	else:
		tick_fire_buffer()


## A click that came a little early (mid-swap, still cooling) fires once the gun is ready.
func tick_fire_buffer() -> void:
	if _fire_buffer_t > 0.0 and stats.charge_time <= 0.0 and not swapping and _cooldown <= 0.0:
		_fire_buffer_t = 0.0
		try_fire()


## Fire if allowed (cooldown, sprint, reload, ammo). Returns true if a shot went off.
func try_fire() -> bool:
	if not _ready_to_fire():
		return false
	_cooldown = 1.0 / stats.fire_rate
	shoot()
	return true


func _ready_to_fire() -> bool:
	if _cooldown > 0.0 or not player.can_fire() or reloading or swapping:
		return false
	if stats.magazine_enabled and ammo <= 0:
		if stats.auto_reload:
			start_reload()
		return false
	return true


## Charge guns: holding fire builds the charge, letting go fires it (an early release
## fires a weaker shot). Anything that stops you shooting drops the charge.
func tick_charge(delta: float, held: bool) -> void:
	if charging and (reloading or swapping or not player.can_fire()):
		_cancel_charge()
	if held:
		if charging:
			var was := charge
			charge = minf(charge + delta / stats.charge_time, 1.0)
			if was < 1.0 and charge >= 1.0:
				charge_full.emit()
		elif _ready_to_fire():
			charging = true
			charge = 0.0
			charge_started.emit()
	elif charging:
		_cooldown = 1.0 / stats.fire_rate
		shoot()   # reads `charge`
		_cancel_charge()


func _cancel_charge() -> void:
	if charging:
		charge_ended.emit()
	charging = false
	charge = 0.0


## How much of the full shot this one is: 1 on normal guns, the charge on charge guns.
func shot_power() -> float:
	return lerpf(stats.charge_min, 1.0, charge) if stats.charge_time > 0.0 else 1.0


# ---------------------------------------------------------------- reload

## Reload key: starts a reload, or (during one) is your active-reload attempt.
func press_reload() -> void:
	if not stats.magazine_enabled:
		return
	if not reloading:
		start_reload()
	elif stats.active_reload_enabled and not reload_tried:
		reload_tried = true
		if reload_progress >= stats.perfect_start and reload_progress <= stats.perfect_start + stats.perfect_width:
			_finish_reload(true)
		else:
			reload_jammed = true
			jammed.emit()
			_reload_duration *= stats.jam_slowdown


func start_reload() -> void:
	if reloading or swapping or not stats.magazine_enabled or ammo >= stats.magazine_size:
		return
	reloading = true
	reload_progress = 0.0
	reload_tried = false
	reload_jammed = false
	_reload_duration = maxf(stats.reload_time, 0.05)
	reload_started.emit()


func _tick_reload(delta: float) -> void:
	if not stats.magazine_enabled:
		ammo = stats.magazine_size
		reloading = false
		return
	ammo = mini(ammo, stats.magazine_size)
	if reloading:
		reload_progress += delta / _reload_duration
		if reload_progress >= 1.0:
			_finish_reload(false)


func _finish_reload(perfect: bool) -> void:
	reloading = false
	reload_progress = 0.0
	ammo = stats.magazine_size
	if perfect:
		perfect_buff = stats.perfect_buff_time
		player.camera.punch_fov(3.0)
		Fx.shake(0.15)
	reloaded.emit(perfect)


func _process(delta: float) -> void:
	# (No mouse-capture check: the Lab / console pause the game, which stops this.)
	var want_aim := stats != null and stats.ads_enabled and Input.is_action_pressed("aim") and not player.sprinting and not reloading
	aim_amount = move_toward(aim_amount, 1.0 if want_aim else 0.0, delta / maxf(stats.ads_time if stats != null else 0.1, 0.01))
	var steady := 1.0 - aim_amount * 0.85
	_reload_pose = lerpf(_reload_pose, 1.0 if reloading else 0.0, 1.0 - exp(-14.0 * delta))
	# Mantle: the gun drops and rolls away (your hand is on the ledge), back up as you come over.
	var climbing: bool = player.mantling and player.mantle_feel and player.mantle_phase() < 0.7
	mantle_pose = lerpf(mantle_pose, 1.0 if climbing else 0.0, 1.0 - exp(-22.0 * delta))
	# Swap: the gun drops out of view and the other comes up (0 -> 1 at the half-way swap -> 0).
	_swap_pose = 1.0 - absf(2.0 * clampf(_swap_t / maxf(swap_time, 0.01), 0.0, 1.0) - 1.0) if swapping else move_toward(_swap_pose, 0.0, delta * 8.0)
	_pump = maxf(_pump - delta / 0.45, 0.0)
	if _shotgun_parts != null and _shotgun_parts.visible:
		var pump_node := _shotgun_parts.get_node("Pump") as Node3D
		pump_node.position.z = -0.4 + sin(_pump * PI) * 0.1
	if _coil_mat != null and _rail_parts.visible:   # coils fill up as it charges, pulse when full
		var full_pulse := 1.0 + sin(Time.get_ticks_msec() * 0.03) * 0.5 if charge >= 1.0 else 1.0
		_coil_mat.emission_energy_multiplier = charge * 3.0 * full_pulse
	# Scoped guns: fully aimed, the gun gets out of the way and the HUD draws the scope.
	model.visible = not (stats != null and stats.ads_scope and aim_amount >= 0.95) and not holding_blade()
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-18.0 * delta))
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
	_flash_time -= delta
	flash.visible = _flash_time > 0.0
	flash_light.visible = flash.visible

	var on_floor := player.is_on_floor()
	var hspeed := player.get_horizontal_speed()
	var grounded := on_floor and not player.sliding

	# Walk bob
	if grounded:
		_bob_t += delta * hspeed * 1.1
	var bob_amt := clampf(hspeed / player.run_speed, 0.0, 1.5) if grounded else 0.0
	var bob := Vector3(sin(_bob_t) * 0.012, -absf(cos(_bob_t)) * 0.012, 0.0) * bob_amt

	# Airborne float, landing dip, dash pull-back
	var air_off := 0.0 if on_floor else clampf(-player.velocity.y * 0.004, -0.05, 0.06)
	var land := player.camera.land_dip * 0.3
	var dash_back := player.dash_flash * 0.1
	var slide_off := Vector3(-0.06, -0.03, 0.0) if player.sliding else Vector3.ZERO
	var sprint_off := Vector3(-0.08, -0.1, 0.05) if player.sprinting else Vector3.ZERO
	var target := rest_position.lerp(aim_position, aim_amount) + (bob + slide_off + sprint_off + Vector3(_sway.x, _sway.y + air_off - land, 0.0)) * steady + Vector3(0.0, 0.0, _kick * (1.0 - aim_amount * 0.5) + dash_back) + Vector3(0.0, -0.12, 0.05) * _reload_pose + Vector3(0.0, -0.32, 0.08) * _swap_pose + Vector3(0.05 * player.mantle_side, -0.22, 0.1) * mantle_pose
	model.position = model.position.lerp(target, 1.0 - exp(-20.0 * delta))

	# Kick pitches up, lags behind turns, tilts into strafes / slides / wall-runs
	var roll := -Input.get_axis("move_left", "move_right") * 0.06
	if player.sliding:
		roll += 0.25
	if player.sprinting:
		roll += 0.35
	roll += _reload_pose * (0.5 + sin(reload_progress * TAU * 2.0) * 0.1)
	if player.wallrunning:
		roll += -player.wall_normal.dot(player.global_basis.x) * 0.2
	roll += mantle_pose * 0.45 * player.mantle_side
	_sprint_pose = lerpf(_sprint_pose, 1.0 if player.sprinting else 0.0, 1.0 - exp(-12.0 * delta))
	model.rotation.x = _kick * 2.5 + air_off * 1.5 - _sprint_pose * 0.35 - _reload_pose * 0.6 - _swap_pose * 0.9 - mantle_pose * 0.5
	model.rotation.y = lerpf(model.rotation.y, -_sway.x * 2.0, 1.0 - exp(-15.0 * delta))
	model.rotation.z = lerpf(model.rotation.z, roll, 1.0 - exp(-10.0 * delta))


func add_sway(rel: Vector2) -> void:
	_sway = (_sway + Vector2(-rel.x, rel.y) * 0.0005).limit_length(0.07)


func shoot() -> void:
	if stats.magazine_enabled:
		ammo = maxi(ammo - 1, 0)
	var boosted := perfect_buff > 0.0
	var dmg := stats.damage * (stats.perfect_damage_mult if boosted else 1.0) * shot_power()
	var full := stats.charge_time > 0.0 and charge >= 1.0
	var pierce := stats.pierce if full else 0
	var i := _shot_index
	_shot_index += 1
	_since_shot = 0.0

	var spread := current_spread(i)

	var cam := player.camera
	var origin := cam.global_position
	var b := cam.global_basis
	_close_hits = 0
	var pellets := maxi(stats.pellets, 1)
	for p in pellets:
		var off := Vector2(randf_range(-spread, spread), randf_range(-spread, spread))
		if pellets > 1:   # a round cone, evenly filled (a square one reads wrong on walls)
			off = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * spread
		_fire_ray(origin, (-b.z + b.x * off.x + b.y * off.y).normalized(), dmg, boosted, pierce)
	Fx.casing(eject_port.global_position, b, player.velocity)
	if pellets > 1:
		_pump = 1.0

	# Recoil pattern: straight climb for the first shots, then a sideways S-wiggle.
	var climb := stats.recoil_climb if i < stats.recoil_climb_shots else stats.recoil_climb * stats.recoil_late_climb_scale
	climb *= lerpf(1.0, stats.ads_recoil_mult, aim_amount)
	var wiggle := sin(float(i) * 0.7) * stats.recoil_wiggle * clampf((float(i) - 3.0) / 4.0, 0.0, 1.0)
	cam.add_recoil(climb, wiggle)
	cam.add_trauma(stats.shake_per_shot)

	var big := stats.pellets > 1 or stats.charge_time > 0.0   # shotgun and rail kick harder and flash wider
	_kick = (0.2 if big else 0.09) * (lerpf(0.5, 1.0, charge) if stats.charge_time > 0.0 else 1.0)
	_flash_time = 0.07 if big else 0.045
	if full:
		player.camera.punch_fov(2.0)
	flash.rotation.z = randf() * TAU
	flash.scale = Vector3(randf_range(0.8, 1.3), randf_range(0.8, 1.3), randf_range(1.8, 2.8)) * (1.25 if big else 1.0)
	if stats.close_hitstop > 0.0 and _close_hits >= stats.close_hitstop_pellets:   # point blank: the meaty one
		Fx.hitstop(stats.close_hitstop)
		cam.punch_fov(3.0)
	if not _blast_jump(-b.z):
		_air_kick(-b.z)
	fired.emit()


## Look down and fire: the blast throws you up (and away from where you aimed).
## Straight down = pure lift; an angled shot also shoves you sideways. Limited per airtime.
func _blast_jump(dir: Vector3) -> bool:
	if stats.blast_jump <= 0.0 or blast_jumps_left <= 0:
		return false
	var down := -dir.y
	var need := sin(deg_to_rad(stats.blast_jump_angle))
	if down < need:
		return false
	var lift := stats.blast_jump * lerpf(0.7, 1.0, inverse_lerp(need, 1.0, down))
	var v := player.velocity
	v.y = maxf(v.y + lift * 0.5, lift)   # catches a fall; on top of a jump it adds half
	v += Vector3(-dir.x, 0.0, -dir.z) * stats.blast_jump * stats.blast_jump_push
	player.launch(v)
	blast_jumps_left -= 1
	blast_jumped.emit()
	return true


## In the air or on the rope, a blast shoves you back (away from where you aimed): steer a
## swing, stop a fall toward an enemy, kick off sideways. Never upward: that's the blast jump.
func _air_kick(dir: Vector3) -> void:
	if stats.air_kick <= 0.0:
		return
	var hooked: bool = player.grapple != null and player.grapple.is_pulling()
	if player.is_on_floor() and not hooked:
		return
	player.velocity += Vector3(-dir.x, minf(-dir.y, 0.0), -dir.z) * stats.air_kick
	air_kicked.emit()


## One bullet (or one pellet): ray from the eye, damage with distance falloff.
## `pierce` = how many targets it carries on through (a full rail charge); walls stop it.
func _fire_ray(origin: Vector3, dir: Vector3, dmg: float, boosted: bool, pierce := 0) -> void:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * stats.max_range)
	query.collision_mask = 1 | RemotePlayer.FRIEND_LAYER   # world + targets + friends online, not casings
	var skip: Array[RID] = [player.get_rid()]
	var end_point := origin + dir * stats.max_range
	var hit_target := false
	var hit_world := false
	while true:
		query.exclude = skip
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			break
		end_point = hit["position"]
		var collider: Object = hit["collider"]
		if not collider.has_method("take_hit") or (collider is Node and not Combat.can_hurt(collider as Node)):   # (the countdown: it glances off)
			Fx.impact(end_point)
			Fx.bullet_hole(end_point, hit["normal"])
			hit_world = true
			break
		var dist := origin.distance_to(end_point)
		var d := dmg * falloff(dist)
		if stats.close_range > 0.0 and dist <= stats.close_range:   # point blank
			d *= stats.close_mult
			_close_hits += 1
		var result := Combat.strike(collider, &"hit", d, end_point)
		Fx.impact(end_point, Color(1.0, 0.85, 0.4), 1.5 if stats.pellets <= 1 else 0.8)
		hit_confirmed.emit(result)
		hit_target = true
		if pierce <= 0:
			break
		pierce -= 1
		skip.append(hit["rid"])
		end_point = origin + dir * stats.max_range   # carries on until the next thing

	shot.emit(origin, end_point, hit_target, hit_world)
	if stats.charge_time > 0.0:   # rail: a thick beam, cyan, fading slower
		Fx.tracer(muzzle.global_position, end_point, Color(0.4, 0.95, 1.0), 1.0 + charge * 3.0, 0.25)
	else:
		Fx.tracer(muzzle.global_position, end_point, Color(1.0, 0.55, 0.15) if boosted else Color(1.0, 0.92, 0.45))


## Damage multiplier at this distance (1 = full).
func falloff(dist: float) -> float:
	if stats.falloff_start <= 0.0 or stats.falloff_end <= stats.falloff_start:
		return 1.0
	var t := clampf((dist - stats.falloff_start) / (stats.falloff_end - stats.falloff_start), 0.0, 1.0)
	return lerpf(1.0, stats.falloff_min_mult, t)


## How far off-centre a bullet can go for shot number i of a spray (tangent units:
## 0.08 = 8 cm sideways per metre). The HUD draws the shotgun's crosshair from this.
func current_spread(i := -1) -> float:
	if i < 0:
		i = _shot_index if _since_shot <= stats.pattern_reset_time else 0
	var spread := lerpf(stats.spread_first, stats.spread_max, clampf(float(i) / float(maxi(stats.spread_ramp_shots, 1)), 0.0, 1.0))
	spread = spread * _stance_mult + _move_add + _air_add
	if stats.charge_time > 0.0:   # charging steadies the shot
		spread *= lerpf(1.0, stats.charge_spread_mult, charge)
	return spread * lerpf(1.0, stats.ads_spread_mult, aim_amount)


## Where your stance pulls the spread to right now: [multiplier, moving extra, airborne extra].
func stance_target() -> Array:
	if player == null:
		return [1.0, 0.0, 0.0]
	var run := maxf(player.run_speed, 0.1)
	var moving := clampf(player.get_horizontal_speed() / run, 0.0, 1.5)
	var low: bool = player.crouching and not player.sliding
	var air := not player.is_on_floor()
	return [stats.spread_crouch_mult if low else 1.0, stats.spread_move * moving, stats.spread_air if air else 0.0]


## Ease the stance spread toward where it wants to be (the crosshair breathes with it).
func _tick_stance(delta: float) -> void:
	var want := stance_target()
	var k := 1.0 - exp(-stats.spread_recover * delta)
	_stance_mult = lerpf(_stance_mult, want[0], k)
	_move_add = lerpf(_move_add, want[1], k)
	_air_add = lerpf(_air_add, want[2], k)
