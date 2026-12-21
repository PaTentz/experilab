class_name Gun
extends WeaponHandler
## Hitscan gun driven by a WeaponStats resource: firing, the learnable recoil pattern,
## spread, reloads, swaps, tracers, casings and bullet holes. How it looks on screen (models,
## bob, sway, kick, flash) is its GunView (the "Model" child, `view`).
## It works every weapon whose WeaponDef is a gun (the rifle, the pump shotgun, the bolt-action
## sniper, the charge rail: in the freezer, off unless its Lab section turns it on); each gun's
## Lab section can take it out of what you carry. Your weapons are held by the Arsenal
## (player.arsenal: the slot in your hands, switching); it tells this when your hands change, and
## `stats` follows: the numbers of the gun in your hands (a stand-in with no aim, no magazine and
## no spread while you hold something it doesn't work, so readers of gun.stats keep working).

signal fired
signal hit_confirmed(result: HitResult)
## Every shot, for debug overlays: the real ray (camera to end point).
signal shot(from: Vector3, to: Vector3, hit_target: bool, hit_world: bool)
signal reload_started
signal reloaded(perfect: bool)
signal reload_cue(sound: String)   ## a step of this gun's reload just happened (WeaponDef.reload_sounds)
signal jammed
signal blast_jumped            ## a shot aimed down launched you
signal air_kicked              ## a shot in the air / on the rope shoved you back
signal kicked_back             ## a second shot (right mouse) threw you the other way: the shotgun's Kickback
signal hot_reloaded(weapon: int)  ## a gun you swapped away empty finished reloading in the background
signal charge_started          ## rail: began holding fire
signal charge_full             ## rail: the charge just topped out
signal charge_ended            ## rail: fired, or the charge was dropped (the hand cannon's charged shot too)
signal overheated             ## the gun in your hands just overheated (WeaponStats heat_shots): it stops for overheat_stop
signal burn_out_started       ## right mouse started a Burn Out (the AR)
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
@export_range(0.0, 3.0) var shot_kick := 1.0     ## how hard every gun kicks in your hands on a shot, times each gun's own (its Kick in your hands). 0 = no gun moves
@export_range(0.0, 3.0) var shot_shake := 1.0    ## how much every shot shakes the screen
@export_range(0.0, 6.0) var shot_zoom := 2.0     ## degrees the heaviest shots punch the view in (medium ones a little, light ones none)
@export_range(0.0, 0.15) var head_freeze := 0.05 ## seconds a head hit freezes the game with the heaviest guns (medium ones shorter, light ones none, so a fast gun never stutters)

@export_group("On the move")
@export var steady_on_the_move := true   ## on: running, jumping and swinging don't spoil your aim. Off: shots spread wider the faster you go, so you stop to shoot well
## on: only guns with a scope (the sniper, the rail) aim on right mouse; on the others it's their second use
## (the shotgun's Kickback), or nothing yet. Off: every gun aims down its sights, as it used to
@export var aim_needs_scope := true:
	set(v):
		aim_needs_scope = v
		WeaponStats.aim_needs_scope = v
@export var shots_push_you := false      ## on: the shotgun also throws you by itself, when you fire it at the floor or in the air (how it used to work). Off: only its Kickback (right mouse) throws you

@export_group("Loadout")
@export_range(0.0, 0.4) var fire_buffer := 0.15   ## a click this many seconds before the gun is ready (mid-switch or between shots) still fires
@export var hot_swap := true            ## switch away from an empty or reloading gun and it reloads in the background; come back early and the reload carries on in your hands
@export var hot_swap_time_mult := 1.0  ## how long a background reload takes compared with a normal one (1 = the same)

var last_boosted := false       ## the last shot was a perfect reload's boosted one (it glows orange; online, friends see it too)
var _close_hits := 0           ## pellets that landed point-blank this shot
var _hot_progress := -1.0      ## reload progress when a switch cancelled it (-1 = wasn't reloading)
const CLICK := 0.001         ## a click always counts on the tick it's made, however short fire_buffer is (0: no early clicks)
var _fire_buffer_t := 0.0
var _second_buffer_t := 0.0
var _acting := &"fire"         ## which of its actions is shooting right now (its hits and events say it)
var _second: WeaponAction      ## the second shot being fired right now (null: a normal one)
var second_charging := false   ## holding right mouse to charge its charged shot (the hand cannon's)
var second_charge := 0.0       ## how far that is, 0..1
const BURNING: ConditionDef = preload("res://resources/conditions/burning.tres")
var charge := 0.0               ## 0..1 while holding fire on a charge gun (HUD and spread read it)
var charging := false
var trigger_held := false   ## code holds the trigger (the weapon test): fires like holding the mouse button
var _thrown := {}                ## slot -> its shot that comes back, while it's out (the boomerang: one at a time)
var _trigger_was := false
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
var _peak := 0.0                ## your fastest recent speed, m/s (its Speed Memory Time)
var _peak_t := 0.0
var _reload_duration := 1.0


## A shot file's knobs that aren't shown for something right mouse fires.
const NOT_FOR_SECOND: Array[String] = ["label", "flags", "push", "lift", "pull", "spin", "accel", "min_speed", "max_speed", "homing", "homing_for", "curve",
	"wave", "wave_rate", "pause_after", "pause_for", "then_aim", "then_speed", "pierce", "returns_after", "out_slow", "return_speed",
	"return_ramp", "split_in_air", "leave", "leave_time"]
## ...and more that do nothing on a tossed bullet, or the burning one it becomes (neither explodes nor bounces).
const NOT_FOR_TOSS: Array[String] = ["bounces", "bounce_keep", "blast_radius", "blast_damage", "self_push", "self_push_up", "self_damage",
	"air_blast_radius", "air_blast_damage", "air_self_push", "air_self_push_up", "air_self_damage"]


func _ready() -> void:
	# Inert when opened on its own in the editor / without a player.
	if stats != null:   # (the scene's: the first slot's gun until the Arsenal says what's in your hands)
		ammo = stats.magazine_size
	view.setup(self)
	set_physics_process(player != null and stats != null)
	set_process(player != null)
	set_process_unhandled_input(player != null)
	event_id = &"gun"   # (its shots go online their own way: Net, one message a shot)
	if player != null:
		_bind_sounds()
		blast_jumped.connect(func() -> void: player.did.emit(&"blast_jump"))
		kicked_back.connect(func() -> void: player.did.emit(&"kickback"))
		reloaded.connect(func(perfect: bool) -> void:
			player.did.emit(&"reloaded")
			if perfect:
				player.did.emit(&"perfect_reload"))
		shots_cleared.connect(func(_n: int) -> void: player.did.emit(&"shots_cleared"))


# ---------------------------------------------------------------- the holder (Arsenal)

## The holder of your weapons (null before the player has one: opened on its own).
func _ars() -> Arsenal:
	return player.arsenal if player != null else null


## The slot in your hands (the Arsenal's).
func _slot() -> int:
	var a := _ars()
	return a.weapon if a != null else 0


## A switch is under way (you can't shoot meanwhile).
func _switching() -> bool:
	var a := _ars()
	return a != null and a.swapping


func works(d: WeaponDef) -> bool:
	return d != null and d.kind == WeaponDef.Kind.GUN


## A gun: carried by its own stats (its Lab section's `in_loadout`).
func carries(d: WeaponDef, slot: int) -> bool:
	return works(d) and stats_of(slot) != null and stats_of(slot).in_loadout


func lab_target(d: WeaponDef) -> Object:
	return stats_of(Weapons.LIST.find(d))


## Its Lab sections: each gun's stats (WeaponHandler's), then "Loadout" (firing: the gun's own
## knobs) after the first.
func lab_sections() -> Array:
	var out := super()
	if not out.is_empty():
		out.insert(1, ["Loadout", [self], "Weapons", true])
	for e: Array in out:   # (each gun: only the right mouse settings it uses)
		for d: WeaponDef in Weapons.LIST:
			if e[0] == d.lab_section and e.size() == 4:
				e.append(_unused_second(d))
	for d: WeaponDef in Weapons.LIST:   # (how each gun's shots look; what it throws, if it throws something)
		if not works(d) or d.lab_section == "":
			continue
		var thrown_shot: ShotDef = null
		for a: WeaponAction in d.actions:
			if not _throws(a):
				continue
			if a.button == WeaponAction.UseButton.PRIMARY:
				thrown_shot = a.shot
			elif a.shot is TossDef:   # (right mouse: the pistol's tossed bullet, and what it becomes when you hit it)
				out.append([d.lab_section + " tossed bullet", [a.shot], "Weapons", true, NOT_FOR_SECOND + NOT_FOR_TOSS + ["damage", "radius"]])
				if (a.shot as TossDef).ignites != null:
					out.append([d.lab_section + " burning bullet", [(a.shot as TossDef).ignites], "Weapons", true,
						NOT_FOR_SECOND.filter(func(n: String) -> bool: return n != "homing") + NOT_FOR_TOSS + ["gravity", "life", "shoot_size", "shoot_after"]])
			else:   # (right mouse: the rifle's grenade; only the knobs that mean something for it)
				out.append(["%s %s" % [d.lab_section, a.word], [a.shot], "Weapons", true, NOT_FOR_SECOND])
				out.append_array(_explosion_sections("%s %s" % [d.lab_section, a.word], a.shot))
		if thrown_shot != null:   # (its direct damage is the gun's, and what stops it is for enemies' shots: not here)
			out.append([d.lab_section + " shots", [thrown_shot], "Weapons", true, ["damage", "flags"]])
			out.append_array(_explosion_sections(d.lab_section, thrown_shot))
		else:
			out.append([d.lab_section + " shots", [d.streak_now()], "Weapons", false])
	return out


## How what it throws explodes: the looks it has of its own, each with its sparks.
func _explosion_sections(section: String, shot: ShotDef) -> Array:
	var out := []
	for e: Array in [["explosion", shot.explosion], ["air explosion", shot.air_explosion]]:
		var look := e[1] as ExplosionLook
		if look == null:
			continue
		out.append(["%s %s" % [section, e[0]], [look], "Weapons", false])
		if look.sparks != null:
			out.append(["%s %s sparks" % [section, e[0]], [look.sparks], "Weapons", false])
	return out


## The right mouse settings that do nothing on this gun (the Lab leaves them out), whichever of its right mouse uses
## is picked: all of them when right mouse fires nothing (the sniper), the rounds when it costs none, all but the rest
## when it tosses a bullet, the charged shot's and Burn Out's on a gun without them, the pick with only one.
const CHARGED_KNOBS: Array[String] = ["charged_time", "charged_damage", "charged_pierce", "charged_rest"]
const BURN_KNOBS: Array[String] = ["burn_time", "burn_rate", "burn_damage", "burn_builds"]
const SECOND_KNOBS: Array[String] = ["second_rounds", "second_damage", "second_rest", "kick_push", "kick_hop", "kick_hold"]
func _unused_second(d: WeaponDef) -> Array[String]:
	var used := {}
	var uses := 0
	for a: WeaponAction in d.actions:
		if a == null or a.button != WeaponAction.UseButton.SECOND or not (a.delivery == WeaponAction.Delivery.HITSCAN or _throws(a)):
			continue
		uses += 1
		var knobs: Array[String] = SECOND_KNOBS.duplicate()
		if a.trigger == WeaponAction.Trigger.CHARGE:
			knobs = CHARGED_KNOBS
		elif a.id == &"burn_out":
			knobs = BURN_KNOBS
		elif a.cost != WeaponAction.Cost.MAGAZINE:
			knobs.erase("second_rounds")
		if _throws(a) and a.shot is TossDef:   # (one bullet, tossed: what it does is in its own files)
			knobs = ["second_rest"]
		for k in knobs:
			used[k] = true
	var out: Array[String] = []
	for k: String in SECOND_KNOBS + CHARGED_KNOBS + BURN_KNOBS:
		if not used.has(k):
			out.append(k)
	if uses < 2:
		out.append("right_mouse")
	return out


## The HUD's weapon part (WeaponHandler.readout): the ammo, big, and the magazine; while
## reloading, the active-reload bar (its gold zone, where you are) in place of the name; the
## word "perfect" after a perfect reload. No magazine: only the name.
func readout(_d: WeaponDef, hud: Node) -> Dictionary:
	return _with_speed(_ammo_readout(hud))


## With Speed Adds Damage on: its damage from your speed after its name ("x1.4", white to
## gold), while it's above its standing-still damage, as the sword shows its own.
func _with_speed(r: Dictionary) -> Dictionary:
	if stats == null or not stats.momentum or r.has("note"):
		return r
	var m := speed_mult()
	if m > stats.still_mult + 0.05:
		r.note = "x%.1f" % m
		r.note_color = speed_tint(UiStyle.INFO) if m >= 0.99 else Color(0.8, 0.85, 0.95, 0.9)
		r.show = true
	return r


func _ammo_readout(hud: Node) -> Dictionary:
	if not has_magazine():
		return {}
	var flash: float = float(hud.get("perfect_flash")) if hud != null else 0.0
	var on_bar: bool = hud == null or int(hud.get("reload_style")) != 1
	var low := ammo <= stats.magazine_size / 5
	var spare: int = player.ammo.rounds(_slot()) if player != null and player.ammo != null else -1   # (-1: reloads never run out)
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


## A slot's gun numbers: your own copy (the Arsenal's instance); null for weapons it doesn't work.
func stats_of(w: int) -> WeaponStats:
	var a := _ars()
	if a == null:   # (no holder: a gun on its own, the file's numbers)
		var d := Weapons.def(w)
		return d.stats if d != null and works(d) else null
	return a.stats_of(w)


## The weapon this gun is working: the one in your hands (null while you carry nothing).
func def() -> WeaponDef:
	var a := _ars()
	return a.def() if a != null else Weapons.def(0)


## Hands off (down, staggered) or locked (the 3-2-1): a charge in progress is dropped, not fired
## the moment they're back.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED:
		_cancel_charge()


func hold_still(on: bool) -> void:
	super(on)
	if on:
		_cancel_charge()


## (Arsenal) A switch away started: a charge is dropped; a reload stops, the magazine stays as
## it was, and (hot swap) the background reload picks up from where it got to.
func putting_away(slot: int) -> void:
	_cancel_charge()
	_fire_buffer_t = 0.0   # (a click still waiting was for the one going away)
	_second_buffer_t = 0.0
	if reloading:
		_hot_progress = reload_progress
		var inst := _ars().instance(slot)
		inst.tried = reload_tried   # (a jam or a used try stays with the gun)
		inst.jammed = reload_jammed
		reloading = false
		reload_progress = 0.0


## (Arsenal) Changed your mind half-way: it comes back up, its reload carrying on.
func kept(slot: int) -> void:
	if _hot_progress >= 0.0:
		var inst := _ars().instance(slot)
		reloading = true
		reload_progress = _hot_progress
		reload_tried = inst.tried
		reload_jammed = inst.jammed
	_hot_progress = -1.0


## (Arsenal) Your hands changed: the gun's own state goes with the old one (its magazine, its
## cooldown) and comes back with the new one; `stats` follows.
func hands_changed(old: int, w: int) -> void:
	var a := _ars()
	var oi := a.instance(old)
	var ni := a.instance(w)
	oi.ammo = ammo
	var old_stats := stats
	if stats_of(w) != null:   # (a non-gun in your hands: the Gun keeps the last gun's numbers, put away)
		stats = stats_of(w)
	ammo = ni.ammo
	_cancel_charge()
	reloading = false
	reload_progress = 0.0
	_shot_index = 0
	oi.cooldown = _cooldown
	_cooldown = maxf(ni.cooldown, 0.0)   # the new gun's own cooldown, not the one you just put away
	# A bolt gun put away mid-bolt: the bolt picks up where its cooldown says (it cools in the holster).
	_bolt_t = 1.0 / maxf(stats.fire_rate, 0.05) - _cooldown if stats.bolt_action and _cooldown > 0.0 else -1.0
	_hot_swap(old, old_stats, w)
	_cue_i = 0   # (back mid-reload: carries on from the steps not heard yet)
	var dw := def()
	while dw != null and _cue_i < dw.reload_cues.size() and reload_progress > dw.reload_cues[_cue_i]:
		_cue_i += 1
	view.show_weapon(w)


## Hot swap: the gun you put away empty (or mid-reload) reloads in the background; the one
## you raise, if its background reload isn't done, carries on reloading in your hands.
func _hot_swap(old: int, old_stats: WeaponStats, w: int) -> void:
	var progress := _hot_progress
	_hot_progress = -1.0
	var oi := _ars().instance(old)
	var ni := _ars().instance(w)
	if hot_swap and old_stats != null and old_stats.magazine_enabled and works(Weapons.def(old)) and Weapons.def(old).costs_magazine() \
			and oi.ammo < old_stats.magazine_size and (oi.ammo <= 0 or progress >= 0.0) \
			and (player.ammo == null or player.ammo.rounds(old) != 0):
		oi.bg_total = maxf(old_stats.reload_time * hot_swap_time_mult, 0.05)
		oi.bg_reload = oi.bg_total * (1.0 - maxf(progress, 0.0))
	if ni.bg_reload > 0.0:   # (mid-switch, so set the reload up directly: start_reload refuses while switching)
		var left: float = ni.bg_reload / ni.bg_total
		ni.bg_reload = 0.0
		reloading = true
		reload_tried = ni.tried   # (a jam from before the switch stays, slow; a used try stays used)
		reload_jammed = ni.jammed
		_reload_duration = maxf(stats.reload_time, 0.05) * (stats.jam_slowdown if reload_jammed else 1.0)
		reload_progress = 1.0 - left
		reload_started.emit()


## Background reloads of holstered guns tick down; a finished one fills that magazine.
func _tick_hot_reloads(delta: float) -> void:
	var a := _ars()
	if a == null:
		return
	for i in Weapons.count():
		var inst := a.instance(i)
		if inst.bg_reload > 0.0 and i != a.weapon:
			inst.bg_reload -= delta
			if inst.bg_reload <= 0.0:
				inst.bg_reload = 0.0
				inst.tried = false
				inst.jammed = false
				if inst.stats != null:
					inst.ammo = _filled(i, inst.ammo)
					hot_reloaded.emit(i)


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	if player != null and stats != null:
		var pk := Momentum.remember(Vector2(_peak, _peak_t), player.velocity.length(), delta, stats.momentum_memory)
		_peak = pk.x
		_peak_t = pk.y
	if _ars() != null:   # (holstered guns keep cooling)
		for i in Weapons.count():
			_ars().instance(i).cooldown -= delta
			_ars().instance(i).second_cooldown -= delta
			_tick_heat(_ars().instance(i), delta)
	if _switching():   # (clicked during a switch: the new one fires as it comes up, however early you clicked)
		if player.buttons.live():
			if Input.is_action_just_pressed(&"fire"):
				_fire_buffer_t = fire_buffer
			if Input.is_action_just_pressed(&"aim"):
				_second_buffer_t = fire_buffer
	else:
		_fire_buffer_t -= delta
		_second_buffer_t -= delta
	_since_shot += delta
	_tick_bolt(delta)
	perfect_buff = maxf(perfect_buff - delta, 0.0)
	if _since_shot > stats.pattern_reset_time:
		_shot_index = 0
	_tick_reload(delta)
	_tick_hot_reloads(delta)
	_tick_stance(delta)
	if (player.is_on_floor() and player._launch_t <= 0.0) or player.wallrun.active():   # not the frame you blasted off
		blast_jumps_left = stats.blast_jumps_in_air
	if not in_hand():   # another handler works what you hold (the sword): the buttons are its
		if not _switching():
			_fire_buffer_t = 0.0
			_second_buffer_t = 0.0
		return
	var b := player.buttons
	if b.reload_pressed(self):
		press_reload()
	var captured := player.buttons.live()
	var held := (b.held(self, &"fire") and captured) or trigger_held
	if (captured and b.pressed(self, &"fire")) or (trigger_held and not _trigger_was):   # (a click; code holding the trigger counts as one as it starts)
		_fire_buffer_t = maxf(fire_buffer, CLICK)
	_trigger_was = trigger_held
	if captured:   # (a Recall action: calls back what it threw)
		for a: WeaponAction in def().actions if def() != null else []:
			if a != null and a.delivery == WeaponAction.Delivery.RECALL and b.pressed(self, a.id):
				recall(a.id)
		var two := second_shot()
		if two != null and two.trigger == WeaponAction.Trigger.CHARGE:   # (hold to charge, let go to fire)
			tick_second_charge(delta, two, b.held(self, two.id))
		elif two != null and b.pressed(self, two.id):
			press_second()
	if _second_buffer_t > 0.0 and try_second():   # (before left mouse: it gets you out of trouble, so it always answers)
		return
	if _tick_burn_out(delta):   # (a Burn Out fires by itself: left mouse waits)
		return
	var shot := _shot_action()
	if charges():
		tick_charge(delta, held)
	elif held and (shot == null or shot.trigger != WeaponAction.Trigger.PRESS):   # (a press-trigger gun: one shot per click, through the buffer)
		try_fire()
	else:
		tick_fire_buffer()


## The second shot of the gun in your hands, if right mouse has one now (its file's second action,
## when it shoots: the shotgun's Kickback). Null while right mouse aims, or does nothing.
func second_shot() -> WeaponAction:
	var d := def()
	var a := d.second_now(stats) if d != null and in_hand() else null
	return a if a != null and (a.delivery == WeaponAction.Delivery.HITSCAN or _throws(a)) else null


## This action fires something that flies (its `shot` file).
func _throws(a: WeaponAction) -> bool:
	return a != null and a.delivery == WeaponAction.Delivery.PROJECTILE and a.shot != null


## Right mouse clicked: its second shot goes now, or as soon as it can within fire_buffer.
func press_second() -> void:
	_second_buffer_t = maxf(fire_buffer, CLICK)


## How far the second shot has rested: 1 = ready (or there's none).
func second_rested() -> float:
	var a := second_shot()
	var rest := stats.charged_rest if a != null and a.trigger == WeaponAction.Trigger.CHARGE else stats.second_rest
	if a == null or a.id == &"burn_out" or rest <= 0.0:   # (a Burn Out has no rest: its heat is its limit)
		return 1.0
	return 1.0 - clampf(_ars().instance(_slot()).second_cooldown / rest, 0.0, 1.0)


## Fire the second shot if allowed. It has its own rest (stats.second_rest), so it never waits for
## the last normal shot, and it cuts a reload short while there are rounds left. It uses up to
## stats.second_rounds rounds; with fewer left it fires those. Empty: it reloads. One that costs no
## rounds (the rifle's grenade) goes whatever is in the magazine, and leaves a reload alone.
func try_second() -> bool:
	var a := second_shot()
	if a != null and a.trigger == WeaponAction.Trigger.CHARGE:   # (a charged one: holding the button, tick_second_charge)
		return false
	if a != null and a.id == &"burn_out":
		return _start_burn_out()
	if a == null or not player.can_fire() or _switching() or thrown_out() or _ars().instance(_slot()).second_cooldown > 0.0:
		return false
	var rounds := maxi(stats.second_rounds, 1) if a.cost == WeaponAction.Cost.MAGAZINE else 0
	if a.cost == WeaponAction.Cost.MAGAZINE and has_magazine():
		if ammo <= 0:
			if not reloading and stats.auto_reload:
				start_reload()
			return false
		rounds = mini(rounds, ammo)
	_second_buffer_t = 0.0
	_fire_buffer_t = 0.0
	if reloading and rounds > 0:
		reloading = false
		reload_progress = 0.0
	_cancel_charge()
	_ars().instance(_slot()).second_cooldown = stats.second_rest
	if _throws(a) and a.shot is TossDef:   # (left mouse doesn't wait: you may shoot it as soon as it's up)
		_toss(a)
		return true
	_cooldown = 1.0 / stats.fire_rate
	shoot(a, rounds)
	return true


## Toss one unfired bullet up in front of you (the pistol's right mouse: TossDef). Ahead of where you face, however
## far up or down you look. No flash, no recoil: nothing was fired.
func _toss(a: WeaponAction) -> void:
	var sd := a.shot as TossDef
	if has_magazine():
		ammo = maxi(ammo - 1, 0)
	var ahead := -player.global_basis.z
	var v := ahead * sd.speed + Vector3.UP * sd.toss_up + player.velocity * sd.toss_carry
	var eye := player.camera.global_position
	var from := eye + ahead * 0.6 + Vector3.DOWN * 0.15
	var near := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, from, 1, [player.get_rid()]))
	if not near.is_empty():   # (right up against a wall: it starts at the wall)
		from = (near["position"] as Vector3) - ahead * 0.05
	var k := KitShot.fire_yours(sd, player, def(), from, v, self, null, v.length() / maxf(sd.speed, 0.01),
		(stats.perfect_damage_mult if perfect_buff > 0.0 else 1.0) * speed_mult(), stats.head_mult)
	if k != null:
		k.action = a.id
	view.shot(0.0, shot_kick * 0.3 / maxf(stats.kick_back, 0.001))   # (a thrown shot: 0.3 m back, by the gun's own kick shape)
	tell_used(def(), a.id)


## A click that came a little early (mid-swap, still cooling) fires once the gun is ready.
func tick_fire_buffer() -> void:
	if _fire_buffer_t > 0.0 and not charges() and not _switching() and _cooldown <= 0.0:
		_fire_buffer_t = 0.0
		try_fire()


## Fire if allowed (cooldown, sprint, reload, ammo). Returns true if a shot went off.
func try_fire() -> bool:
	if not _ready_to_fire():
		return false
	# (the gun was ready a little before this step: that bit counts toward the next shot, or every rate would round down to 60 / a whole number)
	_cooldown = 1.0 / stats.fire_rate + (_cooldown if _cooldown > -1.0 / Engine.physics_ticks_per_second else 0.0)
	_fire_buffer_t = 0.0   # (the click that fired this is used up: a quick tap fires one shot, not a second when the gun is ready again)
	shoot()
	return true


func _ready_to_fire() -> bool:
	if _cooldown > 0.0 or not player.can_fire() or reloading or _switching():
		return false
	if _ars() != null and _ars().instance(_slot()).overheat_t > 0.0:   # (overheated: it can't fire till it has cooled)
		return false
	if thrown_out():   # (a boomerang: still out, it can't be thrown again until it's back)
		return false
	if has_magazine() and ammo <= 0:
		if stats.auto_reload:
			start_reload()
		return false
	return true


## Charge guns: holding fire builds the charge, letting go fires it (an early release
## fires a weaker shot). Anything that stops you shooting drops the charge.
func tick_charge(delta: float, held: bool) -> void:
	if charging and (reloading or _switching() or not player.can_fire()):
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
			tell_charging(def(), &"fire")
	elif charging:
		_cooldown = 1.0 / stats.fire_rate
		shoot()   # reads `charge`
		_cancel_charge()


func _cancel_charge() -> void:
	if charging:
		charge_ended.emit()
		tell_released(def(), &"fire")
	charging = false
	charge = 0.0
	_cancel_second_charge()


## Right mouse held on a gun whose second shot charges (the hand cannon's): it charges while held, as soon as it has
## rested (charged_rest); let go at full charge and it fires (a beam through charged_pierce enemies), sooner and it's
## called off. Left mouse keeps working meanwhile.
func tick_second_charge(delta: float, a: WeaponAction, held: bool) -> void:
	if second_charging and (_switching() or not player.can_fire()):
		_cancel_second_charge()
		return
	if not held:
		if second_charging and second_charge >= 1.0:
			_ars().instance(_slot()).second_cooldown = stats.charged_rest
			shoot(a, 0)
		_cancel_second_charge()
		return
	if second_charging:
		var was := second_charge
		second_charge = minf(second_charge + delta / maxf(stats.charged_time, 0.01), 1.0)
		if was < 1.0 and second_charge >= 1.0:
			charge_full.emit()
	elif _ars().instance(_slot()).second_cooldown <= 0.0 and player.can_fire() and not _switching():
		second_charging = true
		second_charge = 0.0
		charge_started.emit()
		tell_charging(def(), a.id)


func _cancel_second_charge() -> void:
	if second_charging:
		charge_ended.emit()
		var a := second_shot()
		tell_released(def(), a.id if a != null else &"charged")
	second_charging = false
	second_charge = 0.0


# ---------------------------------------------------------------- heat (WeaponStats heat_shots: the AR)

## Every gun, in your hands or not: it cools a little after its last bullet; overheated, it cools to cold while it
## can't fire. A Burn Out pours the heat out (only in your hands: putting it away ends it).
func _tick_heat(w: WeaponInstance, delta: float) -> void:
	var s := w.stats
	if s == null or s.heat_shots <= 0:
		w.heat = 0.0
		return
	w.heat_idle += delta
	if w.burn_t > 0.0 and (w.slot != _slot() or not in_hand()):
		w.burn_t = 0.0
		w.heat = 0.0
	if w.overheat_t > 0.0:
		w.overheat_t -= delta
		w.heat = maxf(w.heat - delta / maxf(s.overheat_stop, 0.01), 0.0) if w.overheat_t > 0.0 else 0.0
	elif w.burn_t <= 0.0 and w.heat_idle > s.heat_cools_after:
		w.heat = maxf(w.heat - delta / maxf(s.heat_cool_time, 0.01), 0.0)


## One bullet's heat (not a Burn Out's). Full: it overheats.
func _heat_up() -> void:
	if stats.heat_shots <= 0 or _ars() == null:
		return
	var w := _ars().instance(_slot())
	w.heat_idle = 0.0
	w.heat = minf(w.heat + 1.0 / stats.heat_shots, 1.0)
	if w.heat >= 0.9999:
		w.heat = 1.0
		if stats.overheat_stop > 0.0:
			w.overheat_t = stats.overheat_stop
			overheated.emit()
			tell_used(def(), &"overheat")


## Right mouse on a gun with Burn Out: it pours out all its heat. Not when it's cold, overheated or already burning.
func _start_burn_out() -> bool:
	_second_buffer_t = 0.0
	if stats.heat_shots <= 0 or _ars() == null or not player.can_fire() or _switching():
		return false
	var w := _ars().instance(_slot())
	if w.heat < 0.02 or w.overheat_t > 0.0 or w.burn_t > 0.0:
		return false
	w.burn_from = w.heat
	w.burn_len = maxf(stats.burn_time * w.heat, 0.05)
	w.burn_t = w.burn_len
	if reloading:
		reloading = false
		reload_progress = 0.0
	_cancel_charge()
	burn_out_started.emit()
	return true


## During a Burn Out: it fires by itself, burn_rate times as fast, burning bullets; the heat drains as it goes.
## True while it lasts (left mouse waits).
func _tick_burn_out(delta: float) -> bool:
	if _ars() == null:
		return false
	var w := _ars().instance(_slot())
	if w.burn_t <= 0.0:
		return false
	w.burn_t = maxf(w.burn_t - delta, 0.0)
	w.heat = w.burn_from * w.burn_t / w.burn_len
	if _cooldown <= 0.0 and player.can_fire():
		_cooldown = 1.0 / (stats.fire_rate * maxf(stats.burn_rate, 1.0)) + (_cooldown if _cooldown > -1.0 / Engine.physics_ticks_per_second else 0.0)
		var a := second_shot()
		shoot(a if a != null and a.id == &"burn_out" else null, 0)
	return true


## The heat of the gun in your hands, 0..1 (0: it doesn't heat).
func heat() -> float:
	return _ars().instance(_slot()).heat if _ars() != null else 0.0


## It overheated and can't fire yet.
func overheated_now() -> bool:
	return _ars() != null and _ars().instance(_slot()).overheat_t > 0.0


## A Burn Out is pouring out right now.
func burning_out() -> bool:
	return _ars() != null and _ars().instance(_slot()).burn_t > 0.0


## A bolt-action gun works its bolt after each shot: the casing flies as the bolt comes back.
func _tick_bolt(delta: float) -> void:
	if _bolt_t < 0.0:
		return
	var before := bolt_progress()
	_bolt_t += delta
	var now := bolt_progress()
	if before < BOLT_PULL and now >= BOLT_PULL:
		if stats.drops_casing:
			Fx.casing(view.eject_port.global_position, player.camera.global_basis, player.velocity, view.shown())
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


## Its damage from your speed right now, times its normal damage (its Momentum group: Speed
## Adds Damage; 1 with that off). A shot takes it as it fires.
func speed_mult() -> float:
	if stats == null or not stats.momentum or player == null:
		return 1.0
	return Momentum.mult(maxf(_peak, player.velocity.length()), player.run_speed, stats.still_mult, stats.max_mult, stats.max_mult_speed, stats.top_mult, stats.top_mult_speed)


## 0..1 of the way from running damage to its top-speed damage.
func speed_share() -> float:
	return Momentum.share(speed_mult(), stats.max_mult, stats.top_mult) if stats != null and stats.momentum else 0.0


## The speed lines and its speed number go from `base` to gold as your speed raises its damage.
func speed_tint(base := Color.WHITE) -> Color:
	return base.lerp(Momentum.GOLD, speed_share())


## How much of the full shot this one is: 1 on normal guns, the charge on charge guns.
func shot_power() -> float:
	return lerpf(stats.charge_min, 1.0, charge) if charges() else 1.0


# ---------------------------------------------------------------- reload

## Reload key: starts a reload, or (during one) is your active-reload attempt.
func press_reload() -> void:
	if not has_magazine():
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
	if reloading or _switching() or not has_magazine() or ammo >= stats.magazine_size:
		return
	if player != null and player.ammo != null and player.ammo.rounds(_slot()) == 0:   # (no ammo left to reload with)
		_dry()
		return
	reloading = true
	reload_progress = 0.0
	reload_tried = false
	reload_jammed = false
	_reload_duration = maxf(stats.reload_time, 0.05)
	reload_started.emit()
	if _ars() != null:
		_ars().instance(_slot()).tried = false
		_ars().instance(_slot()).jammed = false
	_cue_i = 0
	_tick_cues()


func _tick_reload(delta: float) -> void:
	if not has_magazine():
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
	player.ammo.ran_dry.emit(_slot())


## Every magazine full again (a respawn with ammo on).
func on_respawn() -> void:
	if player != null and player.ammo != null and player.ammo.limited():   # (ammo on: back with every magazine full)
		refill_magazines()


func hand_hold() -> HandHold:   # (your arm: PlayerBody)
	var m := view.shown() if view != null else null
	return m.get_node_or_null("Hand") as HandHold if m != null else null


func view_squeeze() -> float:
	return view.squeeze


func hide_in_hands() -> void:
	if view != null:
		view.visible = false


func refill_magazines() -> void:
	for i in Weapons.count():
		var inst := _ars().instance(i)
		if inst.stats != null:
			inst.ammo = inst.stats.magazine_size
		inst.bg_reload = 0.0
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
	ammo = _filled(_slot(), ammo)
	if perfect:
		perfect_buff = stats.perfect_buff_time
		player.camera.punch_fov(3.0)
		Fx.shake(0.15)
	reloaded.emit(perfect)


func _process(delta: float) -> void:
	# (No mouse-capture check: the Lab / console pause the game, which stops this.)
	var want_aim := stats != null and stats.can_aim() and player.buttons != null and player.buttons.held(self, &"aim") and not player.sprinting and not reloading and not bolt_unscoped()
	aim_amount = move_toward(aim_amount, 1.0 if want_aim else 0.0, delta / maxf(stats.ads_time if stats != null else 0.1, 0.01))


## One shot. `second`: its second shot (right mouse), with `rounds` rounds at once.
func shoot(second: WeaponAction = null, rounds := 1) -> void:
	_acting = second.id if second != null else &"fire"
	_second = second
	if has_magazine():
		ammo = maxi(ammo - rounds, 0)
	var boosted := perfect_buff > 0.0
	last_boosted = boosted
	var fast := speed_mult()
	var dmg := stats.damage * (stats.perfect_damage_mult if boosted else 1.0) * shot_power() * fast
	var charged := second != null and second.trigger == WeaponAction.Trigger.CHARGE   # (the hand cannon's charged shot)
	var burn := second != null and second.id == &"burn_out"
	if second != null:
		dmg *= stats.charged_damage if charged else (stats.burn_damage if burn else stats.second_damage)
	elif not burning_out():
		_heat_up()
	var full := charges() and charge >= 1.0
	var pierce := stats.charged_pierce if charged else (stats.pierce if full else 0)
	var i := _shot_index
	_shot_index += 1
	_since_shot = 0.0

	var spread := current_spread(i)

	var cam := player.camera
	var origin := cam.global_position
	var b := cam.global_basis
	_close_hits = 0
	var pellets := maxi(stats.pellets, 1) * maxi(rounds, 1)
	var k := dmg / stats.damage if stats.damage > 0.0 else 1.0   # (its file's blast and push, next to a plain shot's)
	var what := second if second != null else _shot_action()
	var flies := _throws(what)
	if flies and second != null:   # (one, straight down your aim, with its file's own damage)
		pellets = 1
		spread = 0.0
		k = stats.second_damage * (stats.perfect_damage_mult if boosted else 1.0) * fast
		dmg = what.shot.damage * k
	for p in pellets:
		# A round cone, evenly filled, for every gun: every shot lands inside the crosshair's
		# spread (a square one went 1.4x wider on the diagonals, and reads wrong on walls).
		var off := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * spread
		var aim_dir := (-b.z + b.x * off.x + b.y * off.y).normalized()
		if flies:
			_fire_projectile(origin, aim_dir, dmg, what, k)
		else:
			_fire_ray(origin, aim_dir, dmg, boosted, pierce)
	if pellets > 1 and not flies:
		_shoot_mine(origin, -b.z)
	if stats.clear_shots_range > 0.0:
		clear_shots(origin, -b.z)
	if stats.bolt_action:   # (the casing waits for the bolt: _tick_bolt)
		_bolt_t = 0.0
	elif not flies and stats.drops_casing:   # (a bow or launcher drops none)
		Fx.casing(view.eject_port.global_position, b, player.velocity, view.shown())

	# Recoil pattern: straight climb for the first shots, then a sideways S-wiggle.
	var climb := stats.recoil_climb if i < stats.recoil_climb_shots else stats.recoil_climb * stats.recoil_late_climb_scale
	climb *= lerpf(1.0, stats.ads_recoil_mult, aim_amount if stats.can_aim() or not stats.ads_enabled else 1.0)   # (a gun that can't aim any more keeps the steadier hands aiming gave it)
	var wiggle := sin(float(i) * 0.7) * stats.recoil_wiggle * clampf((float(i) - 3.0) / 4.0, 0.0, 1.0)
	cam.add_recoil(climb, wiggle)
	# How it feels: one table for every gun, by how heavy its shot is (a charge gun: by the charge).
	var w := 1.0 if second != null and not burn else stats.shot_weight * (lerpf(0.5, 1.0, charge) if charges() else 1.0)   # (a second shot: as heavy as they get; a Burn Out's bullets: as the gun's own)
	cam.add_trauma(feel_shake(w) * shot_shake)
	view.flash_in(def().streak_now())
	view.shot(w, feel_kick(w) / feel_kick(stats.shot_weight) * shot_kick)   # (its own kick, harder for a full charge or a second shot)
	if feel_zoom(w) * shot_zoom > 0.05:
		cam.punch_fov(feel_zoom(w) * shot_zoom)
	if stats.close_hitstop > 0.0 and _close_hits >= stats.close_hitstop_pellets:   # point blank: the meaty one
		Fx.hitstop(stats.close_hitstop)
		cam.punch_fov(3.0)
	if second != null and not burn and not charged:
		_kick_back(-b.z)
	elif shots_push_you and not _blast_jump(-b.z):
		_air_kick(-b.z)
	fired.emit()
	tell_used(def(), _acting)
	_acting = &"fire"
	_second = null


## A second shot throws you away from where you aim, any way you look (the shotgun's Kickback):
## at least stats.kick_push m/s that way; already going that way, half of it on top. On the ground
## it always takes you off your feet (stats.kick_hop). On the rope you stay on the rope.
func _kick_back(dir: Vector3) -> void:
	if stats.kick_push <= 0.0:
		return
	var away := -dir
	var v := player.velocity
	var along := v.dot(away)
	v += away * (maxf(along + stats.kick_push * 0.5, stats.kick_push) - along)
	if player.is_on_floor():
		v.y = maxf(v.y, stats.kick_hop)
	if player.grapple != null and player.grapple.is_pulling():
		player.velocity = v
	else:
		player.launch(v)
	player.keep_thrown(stats.kick_hold)
	kicked_back.emit()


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


## A gun of many pellets, aimed straight at your own grenade in the air: it goes off even when every
## pellet happened to spread past it.
func _shoot_mine(origin: Vector3, dir: Vector3) -> void:
	var mine := KitShot.shootable_on(get_tree(), origin, origin + dir * stats.max_range)
	if mine == null:
		return
	var q := PhysicsRayQueryParameters3D.create(origin, mine.global_position, 1 | PartBox.LAYER, [player.get_rid()])
	if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		mine.set_off()


## One thing that flies (its shot action's `shot` file: an arrow, a bomb), from just in front of
## your eyes along `dir`. A direct hit does `dmg` (the gun's damage, charge and perfect-reload
## boost included); the file's blast and push scale in the same proportion (a file with no direct
## damage: by `k`). A charge gun (a bow)
## also throws it faster the more it's drawn (stats.charge_min_speed at no draw).
func _fire_projectile(origin: Vector3, dir: Vector3, dmg: float, a: WeaponAction, k := 1.0) -> KitShot:
	var sd := a.shot
	var from := origin + dir * 0.6
	var near := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin, from, 1, [player.get_rid()]))
	if not near.is_empty():   # (right up against a wall: it starts at the wall)
		from = (near["position"] as Vector3) - dir * 0.05
	var speed := a.shot_speed * (lerpf(stats.charge_min_speed, 1.0, charge) if charges() else 1.0)
	if sd.damage > 0.0:
		k = dmg / sd.damage
	var ks := KitShot.fire_yours(sd, player, def(), from, dir, self, null, speed, k, stats.head_mult)
	if ks != null:
		ks.action = _acting
	if ks != null and sd.returns_after > 0.0:   # (it comes back: out until it does)
		_thrown[player.arsenal.weapon] = ks
	return ks


## What the gun in your hands threw that comes back, while it's still out (null: in your hand).
func thrown() -> KitShot:
	var ks: Variant = _thrown.get(player.arsenal.weapon if player != null and player.arsenal != null else -1)
	return ks as KitShot if ks != null and is_instance_valid(ks) and not (ks as KitShot).is_queued_for_deletion() else null


func thrown_out() -> bool:
	return thrown() != null


## Call back what it threw (a Recall action, `action_id`): it turns round now. Friends see it too.
func recall(action_id := &"recall") -> bool:
	var ks := thrown()
	if ks == null or ks.coming_back:
		return false
	ks.come_back()
	tell_used(def(), action_id)
	Net.send_event("recall", [])
	return true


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
		var mine := KitShot.shootable_on(get_tree(), query.from, query.to)   # (your own grenade in the air)
		if mine != null:
			query.to = Geometry3D.get_closest_point_to_segment(mine.global_position, query.from, query.to)
		while true:
			query.exclude = skip
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			if hit.is_empty():
				if mine != null:   # (nothing in front of it: the bullet sets it off and stops there)
					end_point = mine.global_position
					mine.set_off()
					done = true
				break
			var collider: Object = hit["collider"]
			if Combat.shots_pass(collider):   # (its standing shape: only its body parts take shots)
				skip.append(hit["rid"])
				continue
			end_point = hit["position"]
			if not collider.has_method("take_hit") or (collider is Node and not Combat.can_hurt(collider as Node)):   # (the countdown: it glances off)
				Fx.impact(end_point, Color(1.0, 1.0, 0.85, def().streak_now().hit_opacity), def().streak_now().wall_size)
				if not hit["collider"] is RisingWall:   # (it would stand still on a wall that rushes past)
					Fx.bullet_hole(end_point, hit["normal"])
				hit_world = true
				done = true
				break
			var dist := origin.distance_to(end_point)
			var d := dmg * falloff(dist)
			if stats.close_range > 0.0 and dist <= stats.close_range:   # point blank
				d *= stats.close_mult
				_close_hits += 1
			var blow := Strike.of(def(), _acting).head(stats.head_mult)   # (what its hits are: tags, posture, head bonus)
			if _second != null:   # (and what this action's hits build up)
				for c: ConditionDef in _second.builds:
					blow.builds[c] = float(blow.builds.get(c, 0.0)) + _second.builds[c]
				if _second.id == &"burn_out" and stats.burn_builds > 0.0:   # (a Burn Out's bullets burn)
					blow.builds[BURNING] = float(blow.builds.get(BURNING, 0.0)) + stats.burn_builds
			var result := Combat.strike(collider, &"hit", d, end_point, 1, blow)
			if result != null and result.crit and feel_head_freeze(stats.shot_weight) * head_freeze > 0.002:   # (a head hit lands hard: heavy guns)
				Fx.hitstop(feel_head_freeze(stats.shot_weight) * head_freeze)
			Fx.impact(end_point, def().streak_now().hit_look(), def().streak_now().hit_size)
			hit_confirmed.emit(result)
			if result != null:
				tell_landed(def(), _acting, result)
				if player != null:   # (every hit of yours, whatever landed it: the HUD marker, healing, your state, the hook)
					player.hit_confirmed.emit(result)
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
	draw_streak(view.muzzle.global_position, end_point, def(), 1.0 if _second != null and _second.trigger == WeaponAction.Trigger.CHARGE else charge, boosted)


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


## The streak (StreakDef) of a shot of `d` from `from` to where it ended: straight, or bent like the shot
## (bullet drop) over the same distance. `charge`: the rail's; `boosted`: after a perfect reload.
static func draw_streak(from: Vector3, to: Vector3, d: WeaponDef, charge := 0.0, boosted := false) -> void:
	var look := d.streak_now()
	var color := look.boosted_color if boosted else look.color
	var width := look.width * (1.0 + charge * 3.0 if look.by_charge else 1.0)
	var way := PackedVector3Array([from])
	var s := d.stats
	var total := from.distance_to(to)
	var end_drop := s.drop_at(total) if s != null else 0.0
	if end_drop <= 0.0:
		way.append(to)
	else:   # (it sits above the straight line between its ends by drop(d) short of the even share)
		var n := clampi(int(total / 12.0), 3, 24)
		for i in range(1, n + 1):
			var t := float(i) / float(n)
			way.append(from.lerp(to, t) + Vector3.UP * (end_drop * t - s.drop_at(total * t)))
	Fx.streak(way, look, color, width)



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
	if charges():   # charging steadies the shot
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
	if steady_on_the_move:   # (where you point is where it goes, however you move)
		return [stats.spread_crouch_mult if low else 1.0, 0.0, 0.0]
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

## How much harder one shot kicks than another, by weight: a light tap 0.06, the heaviest 0.28 (each gun's
## own kick is set for its shot_weight; a charge or a second shot scales it by this).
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


# ---------------------------------------------------------------- what aiming does to you
# (WeaponHandler: the player multiplies every handler's answer; aim_amount fades while put away.)

func fov_mult() -> float:
	return lerpf(1.0, stats.ads_zoom, aim_amount) if stats != null else 1.0


func look_mult() -> float:
	return lerpf(1.0, stats.ads_sens_mult * player.ads_sensitivity, aim_amount) if stats != null and player != null else 1.0


func move_mult() -> float:
	return lerpf(1.0, stats.ads_move_mult, aim_amount) if stats != null else 1.0


func scoped() -> bool:
	return stats != null and stats.ads_scope and aim_amount >= SCOPED_AT


# ---------------------------------------------------------------- its actions (its file says)

## The shot of the gun in your hands (its "fire" action); null: no holder, its numbers decide.
func _shot_action() -> WeaponAction:
	var d := def()
	return d.action(&"fire") if d != null else null


## It charges its shots: its shot's trigger is Charge (its file), with a charge time in its numbers.
func charges() -> bool:
	var a := _shot_action()
	return stats != null and stats.charge_time > 0.0 and (a == null or a.trigger == WeaponAction.Trigger.CHARGE)


## It shoots from a magazine now: its shot costs one (its file) and its numbers have the magazine
## on (the Lab can turn it off: infinite ammo), and the game has ammo at all (Ammo.endless).
func has_magazine() -> bool:
	if player != null and player.ammo != null and player.ammo.endless:
		return false
	var d := def()
	return stats != null and stats.magazine_enabled and (d == null or d.costs_magazine())


## How far a gun reaches: its live max range (its numbers; its file's reach if it sets one).
func reach_of(d: WeaponDef) -> float:
	if d != null and d.reach > 0.0:
		return d.reach
	var s := stats_of(Weapons.LIST.find(d)) if d != null else null
	return s.max_range if s != null else 0.0


# ---------------------------------------------------------------- sounds

## Its own sounds (from _ready): each gun its bang (its WeaponDef's shot_sounds), the charge's
## hum that climbs and the ping when full, the reload (step by step for a gun with its own
## reload sounds; the rest click and beep), a jam.
func _bind_sounds() -> void:
	fired.connect(func() -> void:
		if not (_throws(_second) and _second.shot.fire_sound != null):   # (its own sound plays as it leaves)
			Sfx.play_shot(def(), charge))
	var hum := [""]   # (the one playing, to stop it: the weapon may change mid-charge)
	charge_started.connect(func() -> void:
		var d := def()
		hum[0] = d.charge_sound if d != null else ""
		if hum[0] != "":
			Sfx.play(hum[0], null, 1.0, 0.8 / maxf(stats.charged_time if second_charging else stats.charge_time, 0.05)))
	charge_full.connect(func() -> void:
		var d := def()
		if d != null and d.charge_full_sound != "":
			Sfx.play(d.charge_full_sound))
	charge_ended.connect(func() -> void:
		if hum[0] != "":
			Sfx.stop(hum[0])
		hum[0] = "")
	reload_started.connect(func() -> void:
		if def() == null or def().reload_sounds.is_empty():
			Sfx.play("reload"))
	reload_cue.connect(func(sound: String) -> void: Sfx.play(sound))
	reloaded.connect(func(perfect: bool) -> void:
		if perfect:
			Sfx.play("perfect")
		elif def() == null or def().reload_sounds.is_empty():
			Sfx.play("reloaded"))
	hot_reloaded.connect(func(_w: int) -> void: Sfx.play("reloaded", null, 0.45, 1.15))   # quiet: it happened in the holster
	jammed.connect(func() -> void: Sfx.play("jam"))


# ---------------------------------------------------------------- on the HUD

## With its crosshair: with Speed Adds Damage on, the sword's two curves (their settings are the
## sword's: Lab > Weapons > Sword, Curves) for this gun's speed damage, outside its spread.
func draw_with_crosshair(hud: Hud, c: Vector2, outline: Color, cone: float) -> void:
	if stats == null or not stats.momentum or player == null:
		return
	var sw: Sword = null
	for h: WeaponHandler in player.handlers:
		if h is Sword:
			sw = h
	if sw == null or sw.st == null or not sw.st.curves:
		return
	var m := speed_mult()
	var hv := clampf((m - 1.0) / maxf(stats.max_mult - 1.0, 0.01), 0.0, 1.0)
	var top := clampf((m - stats.max_mult) / (stats.top_mult - stats.max_mult), 0.0, 1.0) if stats.top_mult > stats.max_mult else hv
	var k := sw.curves_at(hv, top, speed_share())
	k.radius = maxf(k.radius, cone + 6.0)
	var white := Color(hud.crosshair_color, hud.crosshair_color.a * hud.crosshair_opacity)
	sw.draw_curves(hud, hud, c, outline, white, Color(speed_tint(hud.crosshair_color), white.a), k, sw.curves_seen(hud, m))


## Over the crosshair: a charge fills a cyan arc clockwise from the top (full = a solid ring);
## working the bolt fills a thin arc (gone = ready to fire).
func draw_over_crosshair(hud: Hud, cv: CanvasItem, c: Vector2, outline: Color, style: int, cone: float) -> void:
	var tiny := style == 2 or style == 4   # (the dot, the small cross)
	if charging:
		var rr := maxf(cone, 6.0) + (6.0 if tiny else 16.0)
		var cyan := hud.charge_color
		cv.draw_arc(c, rr, -PI * 0.5, -PI * 0.5 + TAU * charge, 48, outline, 5.0)
		cv.draw_arc(c, rr, -PI * 0.5, -PI * 0.5 + TAU * charge, 48, cyan if charge < 1.0 else Color.WHITE, 2.5)
	if second_charging:   # (right mouse charging: the same arc, in the HUD's charge colour)
		var rr2 := maxf(cone, 6.0) + (6.0 if tiny else 16.0)
		cv.draw_arc(c, rr2, -PI * 0.5, -PI * 0.5 + TAU * second_charge, 48, outline, 5.0)
		cv.draw_arc(c, rr2, -PI * 0.5, -PI * 0.5 + TAU * second_charge, 48, hud.charge_color if second_charge < 1.0 else Color.WHITE, 2.5)
	_draw_heat(hud, cv, c, outline)
	var rested := second_rested()
	if rested < 1.0 and not second_charging:   # (right mouse resting: a thin ring fills up, and is gone when it's ready)
		var sr := maxf(cone, 6.0) + 16.0
		cv.draw_arc(c, sr, -PI * 0.5, -PI * 0.5 + TAU * rested, 40, Color(1.0, 1.0, 1.0, 0.45), 1.5)
	var bolt := bolt_progress()
	if bolt >= 0.0:
		var br := 9.0 if tiny else maxf(cone, 6.0) + 10.0
		cv.draw_arc(c, br, -PI * 0.5, -PI * 0.5 + TAU * bolt, 32, outline, 4.0)
		cv.draw_arc(c, br, -PI * 0.5, -PI * 0.5 + TAU * bolt, 32, Color(1.0, 0.85, 0.6, 0.85), 1.8)


## A gun that heats: an arc under the crosshair, on the ring (Lab > HUD & screen > Heat arc).
func _draw_heat(hud: Hud, cv: CanvasItem, c: Vector2, _outline: Color) -> void:
	if stats.heat_shots <= 0 or not hud.heat_arc or _ars() == null:
		return
	var w := _ars().instance(_slot())
	if w.heat <= 0.001 and w.overheat_t <= 0.0:
		return
	var r := hud.ring_r() + (hud.ring_thickness + hud.heat_arc_gap if hud.heat_arc_gap > 0.0 else 0.0)
	var span := deg_to_rad(hud.heat_arc_span)
	var a0 := PI * 0.5 + span * 0.5   # (its left end: it fills to the right)
	var th := hud.ring_thickness
	var t := Time.get_ticks_msec() * 0.001
	var col := hud.heat_color.lerp(hud.heat_full_color, smoothstep(0.55, 1.0, w.heat))
	var fill := w.heat
	if w.overheat_t > 0.0:
		col = hud.overheat_color
		col.a *= 0.55 + 0.45 * sin(t * 18.0)
		fill = 1.0
	elif w.heat > 0.8 and w.burn_t <= 0.0:   # (nearly overheated: it flickers)
		col.a *= 0.65 + 0.35 * sin(t * 30.0)
	if hud.ring_edge > 0.0:
		cv.draw_arc(c, r, a0, a0 - span, 32, hud.crosshair_edge_color, th + hud.ring_edge * 2.0)
	cv.draw_arc(c, r, a0, a0 - span, 32, hud.ring_empty_color, th)
	cv.draw_arc(c, r, a0, a0 - span * fill, 32, col, th)


## Its meters: the active reload as a ring round the crosshair (the HUD's reload_style 1/2: a
## thin track, the sweet spot as a glowing arc, a bright dot sweeping clockwise from the top;
## over the sweet spot it lights up, a jam turns it red, a perfect reload bursts an orange ring
## outwards), and a small ammo count by the crosshair once the magazine runs low.
func draw_meter(hud: Hud, cv: CanvasItem, c: Vector2, outline: Color) -> void:
	if not has_magazine():
		return
	if hud.reload_style != 0:
		_draw_reload_ring(hud, cv, c, outline)
	if hud.centre_free and not player.crawling:
		_draw_low_ammo(hud, cv, c)


func _draw_reload_ring(hud: Hud, cv: CanvasItem, c: Vector2, outline: Color) -> void:
	var r := hud.reload_ring_radius
	var top := -PI * 0.5
	if reloading:
		var t := clampf(reload_progress, 0.0, 1.0)
		var appear := clampf(t * 8.0, 0.0, 1.0)   # eases in over the first bit of the reload
		var ang := top + TAU * t
		var jam := reload_jammed
		var head_col := Color(1.0, 0.3, 0.35) if jam else Color(1, 1, 1)
		# Track.
		cv.draw_arc(c, r, 0.0, TAU, 72, Color(outline, 0.55 * appear), 5.0, true)
		cv.draw_arc(c, r, 0.0, TAU, 72, Color(1.0, 0.3, 0.35, 0.5 * appear) if jam else Color(1, 1, 1, 0.14 * appear), 2.0, true)
		# Sweet spot: thick orange arc with rounded ends; bright while the dot is in it.
		if stats.active_reload_enabled and not jam:
			var a0 := top + TAU * stats.perfect_start
			var a1 := a0 + TAU * stats.perfect_width
			var inside := t >= stats.perfect_start and t <= stats.perfect_start + stats.perfect_width
			var alpha := (0.3 if reload_tried else (1.0 if inside else 0.8)) * appear
			var zone_col := Color(hud.reload_sweet_color, alpha * hud.reload_sweet_color.a)
			var w := 7.0 if inside and not reload_tried else 5.0
			cv.draw_arc(c, r, a0, a1, 24, Color(outline, alpha), w + 3.0, true)
			cv.draw_arc(c, r, a0, a1, 24, zone_col, w, true)
			for a: float in [a0, a1]:
				UiStyle.dot(cv, c + Vector2(cos(a), sin(a)) * r, w * 0.5, zone_col)
		# Progress: a thin bright trail behind the dot.
		cv.draw_arc(c, r, top, ang, 72, Color(head_col, 0.45 * appear), 2.0, true)
		var head := c + Vector2(cos(ang), sin(ang)) * r
		UiStyle.dot(cv, head, 5.0, Color(outline, appear))
		UiStyle.dot(cv, head, 3.5, Color(head_col, appear))
	elif hud.perfect_flash > 0.0:
		var k := 1.0 - hud.perfect_flash   # 0 -> 1 as it fades
		cv.draw_arc(c, r + k * 26.0, 0.0, TAU, 72, Color(hud.reload_sweet_color, hud.perfect_flash * hud.reload_sweet_color.a), 2.0 + 5.0 * hud.perfect_flash, true)
		var word := "perfect"
		var font := hud.get_theme_default_font()
		var ww := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var at := c + Vector2(-ww * 0.5, -r - 14.0 - k * 10.0)
		cv.draw_string_outline(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(outline, hud.perfect_flash))
		cv.draw_string(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(hud.reload_sweet_color.lightened(0.12), hud.perfect_flash * hud.reload_sweet_color.a))


## (Not while reloading: the reload ring is there then.)
func _draw_low_ammo(hud: Hud, cv: CanvasItem, c: Vector2) -> void:
	if hud.low_ammo_at <= 0.0 or not in_hand() or not has_magazine() or reloading:
		return
	if float(ammo) > float(stats.magazine_size) * hud.low_ammo_at:
		return
	var col := UiStyle.DANGER if ammo <= maxi(stats.magazine_size / 10, 1) else UiStyle.USE
	var t := "%d" % ammo if ammo > 0 else "reload"
	UiStyle.hud_text(cv, c + Vector2(hud.ring_r() * 0.55, hud.ring_r() * 0.95), t, UiStyle.HUD_SMALL, col, hud.get_theme_default_font())


func reloads() -> bool:
	return has_magazine()


func count() -> int:
	return ammo


## Its own counters in the run recording (Telemetry calls this on your own player only).
func bind_telemetry() -> void:
	fired.connect(func() -> void:
		Telemetry.count("shots")
		Telemetry.count("shots_" + Telemetry.gun_name(int(player.arsenal.weapon)))
		var b := Telemetry.burst_for(int(player.arsenal.weapon))
		b["shots"] += 1
		if _acting != &"fire":
			b["second"] = int(b.get("second", 0)) + 1
		if aim_amount > 0.5:
			b["aimed"] = int(b.get("aimed", 0)) + 1
		b["t"] = Telemetry.now())
	shots_cleared.connect(func(n: int) -> void: Telemetry.count("shots_cleared", n))
	# What landed, from the holder: a bullet, and also a flying shot (arrow, bomb, boomerang) and its
	# blast, which the gun's own hit signal never saw (they all read 0 damage before, 2026-12-13).
	# Credited to the weapon that fired it, even after a switch.
	player.arsenal.landed.connect(func(d: WeaponDef, _a: StringName, r: HitResult) -> void:
		if d == null or r == null or d.kind != WeaponDef.Kind.GUN:
			return
		var b := Telemetry.burst_for(Weapons.slot_of(d.id))
		b["hits"] += 1
		b["dmg"] += r.damage
		if r.killed:
			b["kills"] += 1
		Telemetry.count("gun_hits")
		Telemetry.count("gun_dmg", r.damage)
		if r.crit:
			Telemetry.count("gun_crits"))
	hot_reloaded.connect(func(w: int) -> void: Telemetry.log_event("hot_reload", {"w": Telemetry.gun_name(w)}))
	shot.connect(func(a: Vector3, b: Vector3, hit_target: bool, hit_world: bool) -> void:
		if hit_target:
			var bu := Telemetry.burst_for(int(player.arsenal.weapon))
			bu["dist"].append(a.distance_to(b))
			Telemetry.note("impact_target")
		elif hit_world:
			Telemetry.note("impact_world"))
	reload_started.connect(func() -> void: Telemetry.note("reload_start"))
	charge_started.connect(func() -> void: Telemetry.note("rail_charge"))
	reloaded.connect(func(perfect: bool) -> void:
		Telemetry.count("reloads")
		if perfect:
			Telemetry.count("perfect_reloads"))


func aim_amount_now() -> float:
	return aim_amount


func charging_now() -> bool:
	return charging


func reloading_now() -> bool:
	return reloading
