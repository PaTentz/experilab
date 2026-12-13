class_name Gun
extends WeaponHandler
## Hitscan gun driven by a WeaponStats resource: firing, the learnable recoil pattern,
## spread, reloads, swaps, tracers, casings and bullet holes. How it looks on screen (models,
## bob, sway, kick, flash) is its GunView (the "Model" child, `view`).
## The weapons are the Weapons list (WeaponDef files): the rifle, a pump shotgun, a bolt-action
## sniper, the sword, and the charge rail (in the freezer: off unless its Lab section turns it
## on). Each gun's Lab section can take it out of your loadout. The number keys (Weapons.ORDER:
## 1 sword, 2 rifle, 3 shotgun, 4 sniper) or the mouse wheel swap; `stats` is always the one in your
## hands, so everything that reads gun.stats (HUD, aim, recoil) follows the swap. It is also the
## holder of every weapon (the slot in your hands, swapping, the loadout); a weapon it doesn't
## work (the sword) is worked by its own WeaponHandler while this stands down.

signal fired
signal hit_confirmed(result: HitResult)
## Every shot, for debug overlays: the real ray (camera to end point).
signal shot(from: Vector3, to: Vector3, hit_target: bool, hit_world: bool)
signal reload_started
signal reloaded(perfect: bool)
signal reload_cue(sound: String)   ## a step of this gun's reload just happened (WeaponDef.reload_sounds)
signal jammed
signal swapped(weapon: int)   ## the slot now in your hands (Weapons.def(slot) says which weapon)
signal blast_jumped            ## a shot aimed down launched you
signal air_kicked              ## a shot in the air / on the rope shoved you back
signal hot_reloaded(weapon: int)  ## a gun you swapped away empty finished reloading in the background
signal charge_started          ## rail: began holding fire
signal charge_full             ## rail: the charge just topped out
signal charge_ended            ## rail: fired, or the charge was dropped
signal bolt_pulled             ## a bolt-action gun: the bolt just came back (the casing flies)
signal shots_cleared(count: int)   ## a shot popped this many enemy shots in front of you (WeaponStats.clear_shots_range: the shotgun)

## A bolt-action gun's cycle, as shares of the time between shots: the bolt comes back here
## (the casing flies), and it's locked again (scoped back in, if you hold aim) by BOLT_DONE.
const BOLT_PULL := 0.36
const BOLT_DONE := 0.68
## Aimed this far (aim_amount) counts as fully aimed: a scope is up, the shot is as steady as it gets.
const SCOPED_AT := 0.95

@export var stats: WeaponStats

@export_group("Shot feel")
## The same rules for every gun: each gun's shot_weight (its Feel knob) picks how much of these it gets.
@export_range(0.0, 3.0) var shot_kick := 1.0     ## how far every gun jumps back in your hands on a shot
@export_range(0.0, 3.0) var shot_shake := 1.0    ## how much every shot shakes the screen
@export_range(0.0, 6.0) var shot_zoom := 2.0     ## degrees the heaviest shots punch the view in (medium ones a little, light ones none)
@export_range(0.0, 0.15) var head_freeze := 0.05 ## seconds a head hit freezes the game with the heaviest guns (medium ones shorter, light ones none, so a fast gun never stutters)

@export_group("Loadout")
@export var swap_time := 0.3           ## seconds to switch guns (you can't shoot meanwhile)
@export_range(0.0, 0.4) var fire_buffer := 0.15   ## a click this many seconds before the gun is ready (mid-switch or between shots) still fires
@export var hot_swap := true            ## switch away from an empty or reloading gun and it reloads in the background; come back early and the reload carries on in your hands
@export var hot_swap_time_mult := 1.0  ## how long a background reload takes compared with a normal one (1 = the same)

var stand_in_stats: WeaponStats   ## for weapons the Gun doesn't work (the sword), so everything reading gun.stats keeps working: no aim, no magazine, no spread
var weapon := 0                 ## the slot in your hands (Weapons.def(weapon) is the weapon)
var last_weapon := 0            ## the one before (controller: Triangle / Y swaps back to it)
var last_boosted := false       ## the last shot was a perfect reload's boosted one (it glows orange; online, friends see it too)
var _stats: Array[WeaponStats] = []   ## each slot's stats (weapons it doesn't work: stand_in_stats)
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
var _tried_of: Array[bool] = []   ## (per gun) its active-reload try used, when a swap cut its reload short
var _jammed_of: Array[bool] = []  ## (per gun) its reload jammed, when a swap cut it short (the jam stays)
var _fire_buffer_t := 0.0
var charge := 0.0               ## 0..1 while holding fire on a charge gun (HUD and spread read it)
var charging := false
var trigger_held := false   ## code holds the trigger (the weapon test): fires like holding the mouse button
var blast_jumps_left := 0       ## shotgun jumps left this airtime (refilled on the ground)
var _stance_mult := 1.0         ## live stance spread (eased): crouch shrinks it
var _move_add := 0.0
var _still_t := 0.0   ## 0..1: how settled your hip aim is from standing still (stats.still_settle_time)
var _air_add := 0.0
var _bolt_t := -1.0              ## seconds since a bolt-action shot (-1: the bolt is home)
var _dry_ms := -10000          ## (when the last dry click was)

@onready var view: GunView = $Model   ## how it looks on screen (models, bob, sway, kick, flash)

var _cooldown := 0.0
var _shot_index := 0
var _since_shot := 99.0
## 0 = hip, 1 = fully aimed down sights (camera, player and HUD read this).
var aim_amount := 0.0

# Magazine / reload state (HUD reads these)
var ammo := 0
var reloading := false
var reload_progress := 0.0      ## 0..1 along the reload bar
var _cue_i := 0                  ## the next reload sound to play (WeaponDef.reload_cues)
var reload_tried := false
var reload_jammed := false
var perfect_buff := 0.0         ## seconds of perfect-reload damage boost left
var _reload_duration := 1.0


func _ready() -> void:
	# Inert when opened on its own in the editor / without a player.
	stand_in_stats = WeaponStats.new()   # (its crosshair and aim assist: the weapon's own file says)
	stand_in_stats.ads_enabled = false
	stand_in_stats.magazine_enabled = false
	stand_in_stats.aim_assist = 0.0
	for k: String in ["spread_first", "spread_max", "spread_air", "spread_move"]:
		stand_in_stats.set(k, 0.0)
	for d in Weapons.LIST:   # each slot: its stats (the first gun's can come from the scene), a full magazine
		var s: WeaponStats = d.stats if works(d) else stand_in_stats
		if _stats.is_empty() and stats != null and works(d):
			s = stats
		_stats.append(s)
		_ammo_of.append(s.magazine_size if s != null and works(d) else 0)
		_cool_of.append(0.0)
		_bg_reload.append(0.0)
		_tried_of.append(false)
		_jammed_of.append(false)
		_bg_total.append(1.0)
		if s != null and s != stand_in_stats and not s.loadout_changed.is_connected(_loadout_changed):
			s.loadout_changed.connect(_loadout_changed)
	if stats != null:
		ammo = stats.magazine_size
	view.setup(self)
	set_physics_process(player != null and stats != null)
	set_process(player != null)
	set_process_unhandled_input(player != null)


# ---------------------------------------------------------------- weapon swap

## (The keys, the mouse wheel and the ring that switch weapons are the player's Loadout.)

## The weapon on a number key: 1 = the first, 2 = the second... (-1: none there).
func slot_for_key(keycode: Key) -> int:
	var n := int(keycode) - int(KEY_1) + 1
	if player != null and player.loadout != null:
		return player.loadout.weapon_on_key(n)
	var order := Weapons.ordered()
	return order[n - 1] if n >= 1 and n <= mini(order.size(), 9) else -1


## The number key of a weapon you carry (0: none): the Loadout says.
func key_of(slot: int) -> int:
	return player.loadout.key_of(slot) if player != null and player.loadout != null else Weapons.key_of(slot)


## The weapon in your hands, or the one coming up mid-switch.
func coming() -> int:
	return _swap_to if swapping else weapon


## You carry nothing (a loadout with every slot empty): hands empty, only your punch.
func bare() -> bool:
	return loadout().is_empty()


## What you carry right now, in key order. Carrying everything: every weapon that's on
## (weapons_on). A loadout: what's in its slots (and on), in slot order.
func loadout() -> Array[int]:
	var on := weapons_on()
	var lo: Loadout = player.loadout if player != null else null
	if lo == null or lo.carry == Loadout.Carry.EVERYTHING:
		return on
	var out: Array[int] = []
	for id in lo.slot_ids():
		var s := Weapons.slot_of(id)
		if s >= 0 and on.has(s) and not out.has(s):
			out.append(s)
	return out


## Every weapon that's on, in key order (Weapons.ORDER): each one's handler says (a gun's
## own `in_loadout`, the Sword on/off). The Sword's "sword only" leaves just what it works.
func weapons_on() -> Array[int]:
	var sw: Sword = player.sword if player != null else null
	var only_sword: bool = sw != null and sw.enabled and sw.sword_only
	var out: Array[int] = []
	for i in Weapons.ordered():
		var d := Weapons.def(i)
		var h: WeaponHandler = player.handler_of(d) if player != null else (self as WeaponHandler if works(d) else null)
		if h == null or (only_sword and h != sw):
			continue
		if h.carries(d, i):
			out.append(i)
	return out


func works(d: WeaponDef) -> bool:
	return d != null and d.kind == WeaponDef.Kind.GUN


## A gun: in your loadout by its own stats (its Lab section's `in_loadout`).
func carries(d: WeaponDef, slot: int) -> bool:
	return works(d) and stats_of(slot) != null and stats_of(slot).in_loadout


func lab_target(d: WeaponDef) -> Object:
	return stats_of(Weapons.LIST.find(d))


## The HUD's weapon part (WeaponHandler.readout): the ammo, big, and the magazine; while
## reloading, the active-reload bar (its gold zone, where you are) in place of the name; the
## word "perfect" after a perfect reload. No magazine: only the name.
func readout(_d: WeaponDef, hud: Node) -> Dictionary:
	if not stats.magazine_enabled:
		return {}
	var flash: float = float(hud.get("_perfect")) if hud != null else 0.0
	var on_bar: bool = hud == null or int(hud.get("reload_style")) != 1
	var low := ammo <= stats.magazine_size / 5
	var spare: int = player.ammo.rounds(weapon) if player != null and player.ammo != null else -1   # (-1: reloads never run out)
	var r := {
		show = ammo < stats.magazine_size or reloading or flash > 0.0 or (spare >= 0 and spare < stats.magazine_size),
		counts = true,
		big = "%d" % ammo,
		big_color = UiStyle.REWARD if perfect_buff > 0.0 else (UiStyle.DANGER if low else UiStyle.INFO),
		sub = " / %d" % (stats.magazine_size if spare < 0 else spare),   # (ammo on: what's left to reload with)
	}
	if spare == 0 and ammo <= 0 and not reloading:
		r.label = "no ammo"
		r.label_color = UiStyle.DANGER
		return r
	if reloading and on_bar:
		r.bar = -1.0
		if stats.active_reload_enabled and not reload_jammed:
			r.zone = Vector2(stats.perfect_start, stats.perfect_width)
			r.zone_color = Color(UiStyle.REWARD, 0.9 if not reload_tried else 0.3)
		r.marker = clampf(reload_progress, 0.0, 1.0)
		r.marker_color = UiStyle.DANGER if reload_jammed else UiStyle.INFO
		r.label = "jammed" if reload_jammed else "reload: R in the gold"
		r.label_color = UiStyle.DANGER if reload_jammed else UiStyle.HUD_DIM
	elif flash > 0.0:
		r.note = "perfect"
		r.note_color = Color(UiStyle.REWARD, flash)
	return r



## Pop the enemy shots in front of you (WeaponStats "Clear Shots", the shotgun's job): within
## clear_shots_range of `from`, inside clear_shots_cone of `forward`, not behind a wall. Shots
## on your side and ones that can't be blocked stay. Returns how many it popped.
func clear_shots(from: Vector3, forward: Vector3) -> int:
	var reach := stats.clear_shots_range
	var cos_cone := cos(deg_to_rad(stats.clear_shots_cone))
	var space := get_world_3d().direct_space_state
	var n := 0
	for s: Node in get_tree().get_nodes_in_group("kit_shots"):
		var k := s as KitShot
		if k == null or k.on_your_side() or k.cosmetic or not k.blockable() or k.is_queued_for_deletion():
			continue
		var to := k.global_position - from
		var d := to.length()
		if d > reach + k.radius or (d > 0.01 and forward.dot(to / d) < cos_cone):
			continue
		var q := PhysicsRayQueryParameters3D.create(from, k.global_position, 1)   # (the level only)
		if not space.intersect_ray(q).is_empty():
			continue
		k.pop()
		n += 1
	if n > 0:
		Sfx.play("pop", from + forward * 2.0)
		player.state.mark(&"cleared_shots")
		shots_cleared.emit(n)
	return n


func stats_of(w: int) -> WeaponStats:
	return _stats[w] if w >= 0 and w < _stats.size() else null


## The weapon in your hands (null while you carry nothing: an empty loadout).
func def() -> WeaponDef:
	return null if player != null and player.loadout != null and player.loadout.carry == Loadout.Carry.LOADOUT and bare() else Weapons.def(weapon)


## A weapon was turned off: holding it, you go back to the first one you still carry.
func _loadout_changed() -> void:
	if not is_node_ready():
		return
	var owned := loadout()
	if swapping and not owned.has(_swap_to):   # (mid-swap to it: the swap stops)
		swapping = false
	if not owned.is_empty() and not owned.has(weapon):
		_set_weapon(owned[0])


## Hands locked (countdown, down, staggered): a charge in progress is dropped, not fired
## the moment they're back.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED:
		_cancel_charge()


## Start putting this gun away and raising the other one.
func switch_to(w: int) -> void:
	if not loadout().has(w):
		return
	if w == (_swap_to if swapping else weapon):
		return
	_cancel_charge()
	if reloading:   # cancel the reload: the magazine stays as it was
		_hot_progress = reload_progress   # hot swap: the background reload picks up from here
		_tried_of[weapon] = reload_tried   # (a jam or a used try stays with the gun)
		_jammed_of[weapon] = reload_jammed
		reloading = false
		reload_progress = 0.0
	if swapping and w == weapon:   # changed your mind half-way: just come back up (its reload too)
		swapping = false
		if _hot_progress >= 0.0:
			reloading = true
			reload_progress = _hot_progress
			reload_tried = _tried_of[w]
			reload_jammed = _jammed_of[w]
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
	# A bolt gun put away mid-bolt: the bolt picks up where its cooldown says (it cools in the holster).
	_bolt_t = 1.0 / maxf(stats.fire_rate, 0.05) - _cooldown if stats.bolt_action and _cooldown > 0.0 else -1.0
	_hot_swap(old, old_stats, w)
	_cue_i = 0   # (back mid-reload: carries on from the steps not heard yet)
	var dw := def()
	while dw != null and _cue_i < dw.reload_cues.size() and reload_progress > dw.reload_cues[_cue_i]:
		_cue_i += 1
	view.show_weapon(w)
	swapped.emit(w)


## Hot swap: the gun you put away empty (or mid-reload) reloads in the background; the one
## you raise, if its background reload isn't done, carries on reloading in your hands.
func _hot_swap(old: int, old_stats: WeaponStats, w: int) -> void:
	var progress := _hot_progress
	_hot_progress = -1.0
	if hot_swap and old_stats != null and old_stats.magazine_enabled and works(Weapons.def(old)) \
			and _ammo_of[old] < old_stats.magazine_size and (_ammo_of[old] <= 0 or progress >= 0.0) \
			and (player.ammo == null or player.ammo.rounds(old) != 0):
		_bg_total[old] = maxf(old_stats.reload_time * hot_swap_time_mult, 0.05)
		_bg_reload[old] = _bg_total[old] * (1.0 - maxf(progress, 0.0))
	if _bg_reload[w] > 0.0:   # (mid-swap, so set the reload up directly: start_reload refuses while swapping)
		var left: float = _bg_reload[w] / _bg_total[w]
		_bg_reload[w] = 0.0
		reloading = true
		reload_tried = _tried_of[w]   # (a jam from before the swap stays, slow; a used try stays used)
		reload_jammed = _jammed_of[w]
		_reload_duration = maxf(stats.reload_time, 0.05) * (stats.jam_slowdown if reload_jammed else 1.0)
		reload_progress = 1.0 - left
		reload_started.emit()


## Background reloads of holstered guns tick down; a finished one fills that magazine.
func _tick_hot_reloads(delta: float) -> void:
	for i in _bg_reload.size():
		if _bg_reload[i] > 0.0 and i != weapon:
			_bg_reload[i] -= delta
			if _bg_reload[i] <= 0.0:
				_bg_reload[i] = 0.0
				_tried_of[i] = false
				_jammed_of[i] = false
				var s := stats_of(i)
				if s != null:
					_ammo_of[i] = _filled(i, _ammo_of[i])
					hot_reloaded.emit(i)


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	for i in _cool_of.size():
		_cool_of[i] -= delta
	_fire_buffer_t -= delta
	_since_shot += delta
	_tick_bolt(delta)
	perfect_buff = maxf(perfect_buff - delta, 0.0)
	if _since_shot > stats.pattern_reset_time:
		_shot_index = 0
	_tick_reload(delta)
	_tick_swap(delta)
	_tick_hot_reloads(delta)
	_tick_stance(delta)
	if (player.is_on_floor() and player._launch_t <= 0.0) or player.wallrun.active():   # not the frame you blasted off
		blast_jumps_left = stats.blast_jumps_in_air
	if not in_hand():   # another handler works what you hold (the sword): the buttons are its
		_fire_buffer_t = 0.0
		return
	var b := player.buttons
	if b.reload_pressed(self):
		press_reload()
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var held := (b.fire_held(self) and captured) or trigger_held
	if captured and b.fire_pressed(self):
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
	_fire_buffer_t = 0.0   # (the click that fired this is used up: a quick tap fires one shot, not a second when the gun is ready again)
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


## A bolt-action gun works its bolt after each shot: the casing flies as the bolt comes back.
func _tick_bolt(delta: float) -> void:
	if _bolt_t < 0.0:
		return
	var before := bolt_progress()
	_bolt_t += delta
	var now := bolt_progress()
	if before < BOLT_PULL and now >= BOLT_PULL:
		Fx.casing(view.eject_port.global_position, player.camera.global_basis, player.velocity)
		player.camera.add_trauma(0.08)
		bolt_pulled.emit()
	if now >= 1.0:
		_bolt_t = -1.0


## How far the bolt is through its cycle (0 = just fired, 1 = home); -1 when it's home.
func bolt_progress() -> float:
	if _bolt_t < 0.0 or stats == null:
		return -1.0
	return clampf(_bolt_t * maxf(stats.fire_rate, 0.05), 0.0, 1.0)


## Working the bolt has you out of the scope (stats.bolt_unscopes) until it's locked again.
func bolt_unscoped() -> bool:
	var k := bolt_progress()
	return stats != null and stats.bolt_action and stats.bolt_unscopes and k >= 0.0 and k < BOLT_DONE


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
	if player != null and player.ammo != null and player.ammo.rounds(weapon) == 0:   # (no ammo left to reload with)
		_dry()
		return
	reloading = true
	reload_progress = 0.0
	reload_tried = false
	reload_jammed = false
	_reload_duration = maxf(stats.reload_time, 0.05)
	reload_started.emit()
	_tried_of[weapon] = false
	_jammed_of[weapon] = false
	_cue_i = 0
	_tick_cues()


func _tick_reload(delta: float) -> void:
	if not stats.magazine_enabled:
		ammo = stats.magazine_size
		reloading = false
		return
	ammo = mini(ammo, stats.magazine_size)
	if reloading:
		reload_progress += delta / _reload_duration
		_tick_cues()
		if reload_progress >= 1.0:
			_finish_reload(false)


## A reload of slot `w` holding `have`: full, or as full as the ammo left allows (Ammo).
func _filled(w: int, have: int) -> int:
	var need := maxi(stats_of(w).magazine_size - have, 0)
	return have + (player.ammo.take(w, need) if player != null and player.ammo != null else need)


## Out of ammo: a dry click (not more than every 0.4 s) and the recordings hear it.
func _dry() -> void:
	if Time.get_ticks_msec() - _dry_ms < 400:
		return
	_dry_ms = Time.get_ticks_msec()
	Sfx.play("dry_click", global_position)
	player.ammo.ran_dry.emit(weapon)


## Every magazine full again (a respawn with ammo on).
func refill_magazines() -> void:
	for i in _ammo_of.size():
		var s := stats_of(i)
		if s != null and works(Weapons.def(i)):
			_ammo_of[i] = s.magazine_size
		_bg_reload[i] = 0.0
	ammo = stats.magazine_size if stats != null else ammo
	reloading = false
	reload_progress = 0.0


func _finish_reload(perfect: bool) -> void:
	var d := def()   # (cut short, a perfect one: its closing sound still plays)
	if d != null and reloading and _cue_i < d.reload_sounds.size():
		reload_cue.emit(d.reload_sounds[d.reload_sounds.size() - 1])
	_cue_i = 999
	reloading = false
	reload_progress = 0.0
	ammo = _filled(weapon, ammo)
	if perfect:
		perfect_buff = stats.perfect_buff_time
		player.camera.punch_fov(3.0)
		Fx.shake(0.15)
	reloaded.emit(perfect)


func _process(delta: float) -> void:
	# (No mouse-capture check: the Lab / console pause the game, which stops this.)
	var want_aim := stats != null and stats.ads_enabled and player.buttons != null and player.buttons.alt_held(self) and not player.sprinting and not reloading and not bolt_unscoped()
	aim_amount = move_toward(aim_amount, 1.0 if want_aim else 0.0, delta / maxf(stats.ads_time if stats != null else 0.1, 0.01))


## How far along the swap is, 0..1 (the view drops one gun and raises the other).
func swap_progress() -> float:
	return clampf(_swap_t / maxf(swap_time, 0.01), 0.0, 1.0)


func shoot() -> void:
	if stats.magazine_enabled:
		ammo = maxi(ammo - 1, 0)
	var boosted := perfect_buff > 0.0
	last_boosted = boosted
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
		# A round cone, evenly filled, for every gun: every shot lands inside the crosshair's
		# spread (a square one went 1.4x wider on the diagonals, and reads wrong on walls).
		var off := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * spread
		_fire_ray(origin, (-b.z + b.x * off.x + b.y * off.y).normalized(), dmg, boosted, pierce)
	if stats.clear_shots_range > 0.0:
		clear_shots(origin, -b.z)
	if stats.bolt_action:   # (the casing waits for the bolt: _tick_bolt)
		_bolt_t = 0.0
	else:
		Fx.casing(view.eject_port.global_position, b, player.velocity)

	# Recoil pattern: straight climb for the first shots, then a sideways S-wiggle.
	var climb := stats.recoil_climb if i < stats.recoil_climb_shots else stats.recoil_climb * stats.recoil_late_climb_scale
	climb *= lerpf(1.0, stats.ads_recoil_mult, aim_amount)
	var wiggle := sin(float(i) * 0.7) * stats.recoil_wiggle * clampf((float(i) - 3.0) / 4.0, 0.0, 1.0)
	cam.add_recoil(climb, wiggle)
	# How it feels: one table for every gun, by how heavy its shot is (a charge gun: by the charge).
	var w := stats.shot_weight * (lerpf(0.5, 1.0, charge) if stats.charge_time > 0.0 else 1.0)
	cam.add_trauma(feel_shake(w) * shot_shake)
	view.shot(w, feel_kick(w) * shot_kick)
	if feel_zoom(w) * shot_zoom > 0.05:
		cam.punch_fov(feel_zoom(w) * shot_zoom)
	if stats.close_hitstop > 0.0 and _close_hits >= stats.close_hitstop_pellets:   # point blank: the meaty one
		Fx.hitstop(stats.close_hitstop)
		cam.punch_fov(3.0)
	if not _blast_jump(-b.z):
		_air_kick(-b.z)
	fired.emit()
	weapon_used.emit(def())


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


## One bullet (or one pellet): ray from the eye, damage with distance falloff. A gun with
## bullet drop (stats.drop_start) follows its bent path (shot_path), still all at once.
## `pierce` = how many targets it carries on through (a full rail charge); walls stop it.
func _fire_ray(origin: Vector3, dir: Vector3, dmg: float, boosted: bool, pierce := 0) -> void:
	var path := shot_path(origin, dir, stats)
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = 1 | RemotePlayer.FRIEND_LAYER | PartBox.LAYER   # world + targets + friends online + kit enemies' body parts, not casings
	var skip: Array[RID] = [player.get_rid()]
	var end_point := path[path.size() - 1]
	var hit_target := false
	var hit_world := false
	var done := false
	for seg in path.size() - 1:
		query.from = path[seg]
		query.to = path[seg + 1]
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
				done = true
				break
			var dist := origin.distance_to(end_point)
			var d := dmg * falloff(dist)
			if stats.close_range > 0.0 and dist <= stats.close_range:   # point blank
				d *= stats.close_mult
				_close_hits += 1
			Combat.head_mult = stats.head_mult
			Combat.arm(def())   # (what its hits are: tags + posture, for enemies on the fight kit)
			var result := Combat.strike(collider, &"hit", d, end_point)
			Combat.disarm()
			Combat.head_mult = 1.0
			if result != null and result.crit and feel_head_freeze(stats.shot_weight) * head_freeze > 0.002:   # (a head hit lands hard: heavy guns)
				Fx.hitstop(feel_head_freeze(stats.shot_weight) * head_freeze)
			Fx.impact(end_point, Color(1.0, 0.85, 0.4), 1.5 if stats.pellets <= 1 else 0.8)
			hit_confirmed.emit(result)
			if result != null:
				weapon_landed.emit(def(), result)
			hit_target = true
			if pierce <= 0:
				done = true
				break
			pierce -= 1
			skip.append(hit["rid"])
			if collider.has_method("also_skip"):   # (a body part: not its fighter again either)
				skip.append_array(collider.call("also_skip"))
			elif collider.has_method("shot_skips"):   # (a fighter: not its parts either)
				skip.append_array(collider.call("shot_skips"))
			end_point = path[path.size() - 1]   # carries on until the next thing
		if done:
			break

	shot.emit(origin, end_point, hit_target, hit_world)
	var look := def()
	if look.beam_by_charge:   # the rail: a thick beam in its colour, fading slower
		Fx.tracer(view.muzzle.global_position, end_point, look.shot_color, 1.0 + charge * 3.0, 0.25)
	else:   # a perfect reload's boosted shots glow orange; a dropping shot's tracer bends with it
		draw_tracer(view.muzzle.global_position, end_point, stats, Color(1.0, 0.55, 0.15) if boosted else look.shot_color, look.tracer_width, look.tracer_time)


## Where a shot goes: straight from `origin` along `dir`, then (bullet drop) bending down past
## s.drop_start, as points to cast between. Everything is worked out at once (no travel time).
static func shot_path(origin: Vector3, dir: Vector3, s: WeaponStats) -> PackedVector3Array:
	var pts := PackedVector3Array([origin])
	if s.drop_start <= 0.0 or s.drop_at_200 <= 0.0 or s.drop_start >= s.max_range:
		pts.append(origin + dir * s.max_range)
		return pts
	pts.append(origin + dir * s.drop_start)
	var d := s.drop_start
	while d < s.max_range:
		d = minf(d + 10.0, s.max_range)
		pts.append(origin + dir * d + Vector3.DOWN * s.drop_at(d))
	return pts


## A tracer from `from` to where the shot ended: straight, or bent like the shot (bullet drop)
## over the same distance. Friends' games draw your shots with this too (from the end point).
static func draw_tracer(from: Vector3, to: Vector3, s: WeaponStats, color: Color, width: float, life: float) -> void:
	var total := from.distance_to(to)
	var end_drop := s.drop_at(total) if s != null else 0.0
	if end_drop <= 0.0:
		Fx.tracer(from, to, color, width, life)
		return
	# The path sits above the straight line between its ends by drop(d) short of the even share.
	var n := clampi(int(total / 12.0), 3, 24)
	var last := from
	for i in range(1, n + 1):
		var t := float(i) / float(n)
		var p := from.lerp(to, t) + Vector3.UP * (end_drop * t - s.drop_at(total * t))
		Fx.tracer(last, p, color, width, life)
		last = p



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
	spread *= _stance_mult * still_mult()
	var run := _move_add
	var air := _air_add
	if stats.charge_time > 0.0:   # charging steadies the shot
		var steady := lerpf(1.0, stats.charge_spread_mult, charge)
		spread *= steady
		run *= steady
		air *= steady
	var ads := lerpf(1.0, stats.ads_spread_mult, clampf(aim_amount / SCOPED_AT, 0.0, 1.0))   # (fully steady the moment you're in)
	return spread * ads + run * lerpf(ads, 1.0, stats.ads_keeps_run) + air * lerpf(ads, 1.0, stats.ads_keeps_air)


## Where your stance pulls the spread to right now: [multiplier, moving extra, airborne extra].
func stance_target() -> Array:
	if player == null or player.state == null:
		return [1.0, 0.0, 0.0]
	var s := player.state   # (your state: worked out at the end of your step, just before this)
	var run := maxf(player.run_speed, 0.1)
	var moving := clampf(s.flat_speed / run, 0.0, 1.5)
	var low := s.is_on(PlayerState.CROUCHED)
	var air := s.is_on(PlayerState.AIR)
	return [stats.spread_crouch_mult if low else 1.0, stats.spread_move * moving, stats.spread_air if air else 0.0]


## Ease the stance spread toward where it wants to be (the crosshair breathes with it).
func _tick_stance(delta: float) -> void:
	var want := stance_target()
	var k := 1.0 - exp(-stats.spread_recover * delta)
	_stance_mult = lerpf(_stance_mult, want[0], k)
	_move_add = lerpf(_move_add, want[1], k)
	_air_add = lerpf(_air_add, want[2], k)
	# Standing still steadies the hip shot, building up over still_settle_time; moving loses it fast.
	var still: bool = player != null and player.state != null and player.state.is_on(PlayerState.STILL)   # (on the ground, not sliding, under the state's still_speed)
	var settle := maxf(stats.still_settle_time, 0.01)
	_still_t = clampf(_still_t + (delta / settle if still else -4.0 * delta / settle), 0.0, 1.0)


## How much standing still tightens the hip spread right now (1 = not at all).
func still_mult() -> float:
	var low: bool = player != null and player.state != null and player.state.is_on(PlayerState.CROUCHED)
	return lerpf(1.0, stats.spread_still_crouch_mult if low else stats.spread_still_mult, _still_t)


# ---------------------------------------------------------------- shot feel
## One table for every gun: how heavy a shot is (WeaponStats.shot_weight, 0..1) sets how it
## feels. The Shot feel knobs above scale the whole table.

## How far the gun jumps back in your hands (metres): a light tap 0.06, the heaviest 0.28.
static func feel_kick(w: float) -> float:
	return 0.06 + 0.22 * w


## Screen shake: a light tap 0.08, the heaviest 0.55.
static func feel_shake(w: float) -> float:
	return 0.08 + 0.47 * w


## Share of the zoom punch: none for light shots, from medium up to all of it for the heaviest.
static func feel_zoom(w: float) -> float:
	return smoothstep(0.5, 1.0, w)


## Share of the head-hit freeze: none for light (fast) guns, all of it for the heaviest.
static func feel_head_freeze(w: float) -> float:
	return smoothstep(0.3, 1.0, w)


## The reload's sounds whose moment has come (each gun's own, WeaponDef.reload_cues).
func _tick_cues() -> void:
	var d := def()
	if d == null:
		return
	var n := mini(d.reload_sounds.size(), d.reload_cues.size())
	while _cue_i < n and reload_progress >= d.reload_cues[_cue_i]:
		reload_cue.emit(d.reload_sounds[_cue_i])
		_cue_i += 1
