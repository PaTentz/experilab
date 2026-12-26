class_name Gun
extends WeaponHandler
## Works every gun: firing, right mouse's second shot, charging, a bolt, and what aiming does to you. One
## Gun node serves them all: your weapons are held by the Arsenal (player.arsenal), it tells this when your
## hands change, and `inst` and `stats` follow. A new gun is only files (docs/weapons.md "A new gun").
## Its parts, each with one job: GunMagazine (reloading), GunHeat (overheating, Burn Out), GunSpread (how
## far off a shot goes), GunShot (one shot), GunBullets and GunThrows (what leaves it), GunFeel (recoil,
## kick and shake), GunPush (how a shot throws you), GunView (how it looks in your hands), GunHud, GunSounds,
## GunRecording, GunLab (its settings in the Lab).

signal fires                  ## a shot is about to leave the barrel: whoever is seen holding it has it up now
signal fired
## Every bullet: the real way it went (camera to end point).
signal shot(from: Vector3, to: Vector3, hit_target: bool, hit_world: bool)
signal reload_started
signal reloaded(perfect: bool)
signal reload_cue(sound: String)   ## a step of this gun's reload just happened (WeaponDef.reload_sounds)
signal jammed
signal blast_jumped            ## a shot aimed down launched you
signal kicked_back             ## a second shot (right mouse) threw you the other way: the shotgun's Kickback
signal hot_reloaded(weapon: int)  ## a gun you swapped away empty finished reloading in the background
signal charge_started          ## a charge began (the rail's shot, the hand cannon's charged shot)
signal charge_full             ## ... just topped out
signal charge_ended            ## ... fired, or was dropped
signal overheated             ## the gun in your hands just overheated (WeaponStats heat_shots): it stops for overheat_stop
signal bolt_pulled             ## a bolt-action gun: the bolt just came back (the casing flies)
signal shots_cleared(count: int)   ## a shot popped this many enemy shots in front of you (WeaponStats.clear_shots_range: the shotgun)

## A bolt-action gun's cycle, as shares of the time between shots: the bolt comes back here
## (the casing flies), and it's locked again (scoped back in, if you hold aim) by BOLT_DONE.
const BOLT_PULL := 0.36
const BOLT_DONE := 0.68
## Aimed this far (aim_amount) counts as fully aimed: a scope is up, the shot is as steady as it gets.
const SCOPED_AT := 0.95
const CLICK := 0.001         ## a click always counts on the tick it's made, however short fire_buffer is (0: no early clicks)

@export_group("Shot feel")
## The same rules for every gun: each gun's shot_weight (its Feel knob) picks how much of these it gets.
@export_range(0.0, 6.0) var shot_kick := 1.0     ## how hard every gun kicks in your hands on a shot, times each gun's own (its Kick in your hands). 0 = no gun moves
@export_range(0.0, 3.0) var shot_shake := 1.0    ## how much every shot shakes the screen
@export_range(0.0, 6.0) var shot_zoom := 2.0     ## how much the heaviest shots kick your view wider for a moment, in degrees (you see about two thirds of it; medium shots a little, light ones none). 0 = none
@export_range(0.0, 0.15) var head_freeze := 0.05 ## seconds a head hit freezes the game with the heaviest guns (medium ones shorter, light ones none, so a fast gun never stutters)

@export_group("On the move")
@export var steady_on_the_move := true   ## on: running, jumping and swinging don't spoil your aim. Off: shots spread wider the faster you go, so you stop to shoot well
## on: only guns with a scope (the sniper, the rail) can aim on right mouse; on the others it's their own ability
## (the shotgun's Kickback). Off: every gun can aim down its sights; one with an ability does once its Right Mouse is set to aiming
@export var aim_needs_scope := true:
	set(v):
		aim_needs_scope = v
		WeaponStats.aim_needs_scope = v
@export var shots_push_you := false      ## on: a normal shot throws you too, with every gun that has a Blast Jump Speed (at the floor: up) or an Air Push (in the air: back). As they're made, that's only the shotgun. Off: only the shotgun's Kickback (right mouse) does

@export_group("Loadout")
@export_range(0.0, 0.4) var fire_buffer := 0.15   ## a click this many seconds before the gun is ready (mid-switch or between shots) still fires
@export var hot_swap := true            ## switch away from an empty or reloading gun and it reloads in the background; come back early and the reload carries on in your hands
@export var hot_swap_time_mult := 1.0  ## how long a background reload takes compared with a normal one (1 = the same)

## The numbers of the gun in your hands: your own copy, the Lab edits it. Holding something else (the
## sword), the last gun's stay.
var stats: WeaponStats
## The same gun as you have it: its rounds, cooldown and heat live here, in your hands or put away.
var inst := WeaponInstance.new(null, -1, null)
var magazine := GunMagazine.new(self)
var spread := GunSpread.new(self)
var last_shot := GunShot.new()   ## the shot leaving now, or the last one
var aim_amount := 0.0            ## 0 = hip, 1 = fully aimed down sights (camera, player and HUD read this)
var charge := 0.0                ## 0..1 while holding fire on a charge gun (HUD and spread read it)
var charging := false
var second_charge := 0.0         ## 0..1 while holding right mouse to charge its charged shot (the hand cannon's)
var second_charging := false
var perfect_buff := 0.0          ## seconds of perfect-reload damage boost left
var blast_jumps_left := 0        ## shotgun jumps left this airtime (refilled on the ground)
var trigger_held := false        ## code holds the trigger (the weapon test): fires like holding the mouse button

var _trigger_was := false
var _fire_buffer_t := 0.0        ## seconds a click on left mouse still waits to fire
var _second_buffer_t := 0.0      ## ... on right mouse
var _bolt_t := -1.0              ## seconds since a bolt-action shot (-1: the bolt is home)
var _peak := 0.0                 ## your fastest recent speed, m/s (its Speed Memory Time)
var _peak_t := 0.0

@onready var view: GunView = $Model   ## how it looks on screen (models, bob, sway, kick, flash)

# What others read of its parts.
var ammo: int:
	get: return inst.ammo
	set(v): inst.ammo = v
var _cooldown: float:
	get: return inst.cooldown
	set(v): inst.cooldown = v
var reloading: bool:
	get: return magazine.reloading
	set(v): magazine.reloading = v
var reload_progress: float:   ## 0..1 along the reload bar
	get: return magazine.progress
	set(v): magazine.progress = v
var last_boosted: bool:       ## the last shot was a perfect reload's boosted one (it glows orange; online, friends see it too)
	get: return last_shot.boosted


func _ready() -> void:
	for d: WeaponDef in Weapons.LIST:   # (until you hold a gun: the first one's file)
		if works(d):
			stats = d.stats
			inst.ammo = stats.magazine_size
			break
	event_id = &"gun"   # (its shots go online their own way: Net, one message a shot)
	view.setup(self)
	set_physics_process(player != null)   # (this scene opened on its own: it only shows)
	set_process(player != null)
	if player != null:
		GunSounds.bind(self)
		blast_jumped.connect(func() -> void: player.did.emit(&"blast_jump"))
		kicked_back.connect(func() -> void: player.did.emit(&"kickback"))
		reloaded.connect(func(perfect: bool) -> void:
			player.did.emit(&"reloaded")
			if perfect:
				player.did.emit(&"perfect_reload"))
		shots_cleared.connect(func(_n: int) -> void: player.did.emit(&"shots_cleared"))


# ---------------------------------------------------------------- your hands (the Arsenal)

func works(d: WeaponDef) -> bool:
	return d != null and d.kind == WeaponDef.Kind.GUN


## A gun: carried by its own stats (its Lab section's `in_loadout`).
func carries(d: WeaponDef, slot: int) -> bool:
	return works(d) and stats_of(slot).in_loadout


## The weapon in your hands (null while you carry nothing). Holding two: the gun of the two.
func def() -> WeaponDef:
	return player.arsenal.def_of(self)


## A slot's gun numbers: your own copy (this scene opened on its own: the file's); null for weapons it doesn't work.
func stats_of(slot: int) -> WeaponStats:
	return player.arsenal.stats_of(slot) if player != null else Weapons.def(slot).stats


## A switch is under way (you can't shoot meanwhile). Holding two: one of the gun's own hand.
func switching() -> bool:
	return player.arsenal.changing(self)


## A switch away started: a charge is dropped, a reload stops where it is, a click still waiting was for
## the one going away.
func putting_away(_slot: int) -> void:
	_cancel_charge()
	_fire_buffer_t = 0.0
	_second_buffer_t = 0.0
	magazine.put_away()


## Changed your mind half-way: it comes back up, its reload carrying on.
func kept(_slot: int) -> void:
	magazine.kept()


## It's coming up in your other hand now: its reload carries on.
func changed_sides(_slot: int) -> void:
	magazine.kept()


## Your hands changed. A gun: it comes up as you left it, but never sooner ready than a rested one.
func hands_changed(old: int, now: int) -> void:
	_bolt_t = -1.0
	if stats_of(now) != null:
		inst = player.arsenal.instance(now)
		stats = inst.stats
		_cooldown = maxf(_cooldown, 0.0)
		if stats.bolt_action and _cooldown > 0.0:   # (put away mid-bolt: the bolt picks up where its cooldown says)
			_bolt_t = 1.0 / maxf(stats.fire_rate, 0.05) - _cooldown
	_cancel_charge()
	spread.new_gun()
	magazine.hands_changed(old, now)
	view.show_weapon(now)


## Hands off (down, staggered): a charge in progress is dropped, not fired the moment they're back.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED:
		_cancel_charge()


func hold_still(on: bool) -> void:
	super(on)
	if on:
		_cancel_charge()


## Ammo on: you're back with every magazine full.
func on_respawn() -> void:
	if player.ammo.limited():
		refill_magazines()


func refill_magazines() -> void:
	magazine.refill_all()


func hand_hold() -> HandHold:   # (your arm: PlayerBody)
	var m := view.shown()
	return m.get_node_or_null("Hand") as HandHold if m != null else null


func view_squeeze() -> float:
	return view.squeeze


func hide_in_hands() -> void:
	view.visible = false


# ---------------------------------------------------------------- every tick

func _physics_process(delta: float) -> void:
	_tick_clocks(delta)
	if not in_hand():   # another handler works what you hold (the sword): the buttons are its
		if not switching():
			_fire_buffer_t = 0.0
			_second_buffer_t = 0.0
		return
	PartBox.asked()   # (a shot may leave any moment)
	var held := _read_buttons(delta)
	if _second_buffer_t > 0.0 and try_second():   # (before left mouse: it gets you out of trouble, so it always answers)
		return
	if _tick_burn_out(delta):   # (a Burn Out fires by itself: left mouse waits)
		return
	var a := shot_action()
	if charges():
		tick_charge(delta, held)
	elif held and (a == null or a.trigger != WeaponAction.Trigger.PRESS):   # (a press-trigger gun: one shot per click, through the buffer)
		try_fire()
	else:
		tick_fire_buffer()


## Everything that runs whatever is in your hands. The order matters: a shot later this tick reads it all.
func _tick_clocks(delta: float) -> void:
	var peak := Momentum.remember(Vector2(_peak, _peak_t), player.velocity.length(), delta, player.momentum.speed_memory)
	_peak = peak.x
	_peak_t = peak.y
	var holding := in_hand()
	for slot in Weapons.count():   # (a gun put away keeps cooling)
		var w := player.arsenal.instance(slot)
		w.cooldown -= delta
		w.second_cooldown -= delta
		GunHeat.tick(w, delta, holding and w == inst)
	if switching():
		_keep_early_clicks()
	else:
		_fire_buffer_t -= delta
		_second_buffer_t -= delta
	_tick_bolt(delta)
	perfect_buff = maxf(perfect_buff - delta, 0.0)
	magazine.tick(delta)
	magazine.tick_holstered(delta)
	spread.tick(delta)
	if (player.is_on_floor() and not player.just_launched()) or player.wallrun.active():   # not the frame you blasted off
		blast_jumps_left = stats.blast_jumps_in_air


## Clicked during a switch: the gun coming up fires as soon as it's up, however early you clicked.
func _keep_early_clicks() -> void:
	var to := player.arsenal.coming_to(self)
	if to < 0:
		return
	if player.buttons.pressed_early(self, &"fire"):
		_fire_buffer_t = fire_buffer
	var two := Weapons.def(to).second_now(stats_of(to))
	if two != null and player.buttons.pressed_early(self, two.id):
		_second_buffer_t = fire_buffer


## Your buttons this tick: reload, left mouse (true while it's held), a call-back, right mouse.
func _read_buttons(delta: float) -> bool:
	var b := player.buttons
	if b.reload_pressed(self):
		press_reload()
	var live := b.live()
	var held := (b.held(self, &"fire") and live) or trigger_held
	if (live and b.pressed(self, &"fire")) or (trigger_held and not _trigger_was):   # (a click; code holding the trigger counts as one as it starts)
		_fire_buffer_t = maxf(fire_buffer, CLICK)
	_trigger_was = trigger_held
	if not live:
		return held
	for a: WeaponAction in def().actions:
		if a != null and a.delivery == WeaponAction.Delivery.RECALL and b.pressed(self, a.id):
			recall(a.id)
	var two := second_shot()
	if two != null and two.trigger == WeaponAction.Trigger.CHARGE:   # (hold to charge, let go to fire)
		tick_second_charge(delta, two, b.held(self, two.id))
	elif two != null and b.pressed(self, two.id):
		press_second()
	return held


func _process(delta: float) -> void:
	# (No mouse-capture check: the Lab / console pause the game, which stops this.)
	var want_aim := stats.can_aim() and player.buttons.held(self, &"aim") and not player.sprinting and not reloading and not bolt_unscoped()
	aim_amount = move_toward(aim_amount, 1.0 if want_aim else 0.0, delta / maxf(stats.ads_time, 0.01))


# ---------------------------------------------------------------- left mouse

## The shot of the gun in your hands (its "fire" action); null: its file has none.
func shot_action() -> WeaponAction:
	var d := def()
	return d.action(&"fire") if d != null else null


## A click that came a little early (mid-swap, still cooling) fires once the gun is ready.
func tick_fire_buffer() -> void:
	if _fire_buffer_t > 0.0 and not charges() and not switching() and _cooldown <= 0.0:
		_fire_buffer_t = 0.0
		try_fire()


## Fire if allowed (cooldown, sprint, reload, ammo). Returns true if a shot went off.
func try_fire() -> bool:
	if not _ready_to_fire():
		return false
	_cooldown = _wait_after(stats.fire_rate)
	_fire_buffer_t = 0.0   # (the click that fired this is used up: a quick tap fires one shot, not a second when the gun is ready again)
	shoot()
	return true


func _ready_to_fire() -> bool:
	if _cooldown > 0.0 or not player.can_fire() or reloading or switching() or overheated_now():
		return false
	if thrown_out():   # (a boomerang: still out, it can't be thrown again until it's back)
		return false
	if has_magazine() and ammo <= 0:
		if stats.auto_reload:
			start_reload()
		return false
	return true


## Seconds until the next shot at `rate` shots a second. The gun was ready a little before this tick: that
## bit counts toward the next shot, or every rate would round down to 60 / a whole number.
func _wait_after(rate: float) -> float:
	return 1.0 / rate + (_cooldown if _cooldown > -1.0 / Engine.physics_ticks_per_second else 0.0)


## It charges its shots: its shot's trigger is Charge (its file), with a charge time in its numbers.
func charges() -> bool:
	var a := shot_action()
	return stats.charge_time > 0.0 and (a == null or a.trigger == WeaponAction.Trigger.CHARGE)


## Charge guns: holding fire builds the charge, letting go fires it (an early release
## fires a weaker shot). Anything that stops you shooting drops the charge.
func tick_charge(delta: float, held: bool) -> void:
	if charging and (reloading or switching() or not player.can_fire()):
		_cancel_charge()
	if held:
		if charging:
			charge = _more_charge(charge, delta / stats.charge_time)
		elif _ready_to_fire():
			charging = true
			charge = 0.0
			charge_started.emit()
			tell_charging(def(), &"fire")
	elif charging:
		_cooldown = 1.0 / stats.fire_rate
		shoot()   # reads `charge`
		_cancel_charge()


func _more_charge(have: float, more: float) -> float:
	var now := minf(have + more, 1.0)
	if have < 1.0 and now >= 1.0:
		charge_full.emit()
	return now


## Drops both charges: left mouse's and right mouse's.
func _cancel_charge() -> void:
	if charging:
		charge_ended.emit()
		tell_released(def(), &"fire")
	charging = false
	charge = 0.0
	_cancel_second_charge()


# ---------------------------------------------------------------- right mouse: its second shot

## The second shot of the gun in your hands, if right mouse has one now (its file's second action,
## when it shoots: the shotgun's Kickback). Null while right mouse aims, or does nothing.
func second_shot() -> WeaponAction:
	var a := def().second_now(stats) if in_hand() else null
	return a if a != null and a.shoots() else null


## Right mouse clicked: its second shot goes now, or as soon as it can within fire_buffer.
func press_second() -> void:
	_second_buffer_t = maxf(fire_buffer, CLICK)


## How far the second shot has rested: 1 = ready (or there's none).
func second_rested() -> float:
	var a := second_shot()
	if a == null or a.pours_heat:   # (a Burn Out has no rest: its heat is its limit)
		return 1.0
	var rest := stats.charged_rest if a.trigger == WeaponAction.Trigger.CHARGE else stats.second_rest
	return 1.0 - clampf(inst.second_cooldown / rest, 0.0, 1.0) if rest > 0.0 else 1.0


## Fire the second shot if allowed. It has its own rest (stats.second_rest), so it never waits for
## the last normal shot, and it cuts a reload short while there are rounds left. It uses up to
## stats.second_rounds rounds; with fewer left it fires those. Empty: it reloads. One that costs no
## rounds (the rifle's grenade) goes whatever is in the magazine, and leaves a reload alone.
func try_second() -> bool:
	var a := second_shot()
	if a == null or a.trigger == WeaponAction.Trigger.CHARGE:   # (a charged one: holding the button, tick_second_charge)
		return false
	if a.pours_heat:
		return _start_burn_out()
	if not player.can_fire() or switching() or thrown_out() or inst.second_cooldown > 0.0:
		return false
	var rounds := maxi(stats.second_rounds, 1) if a.cost == WeaponAction.Cost.MAGAZINE else 0
	if rounds > 0 and has_magazine():
		if ammo <= 0:
			if not reloading and stats.auto_reload:
				start_reload()
			return false
		rounds = mini(rounds, ammo)
	_second_buffer_t = 0.0
	_fire_buffer_t = 0.0
	if reloading and rounds > 0:
		magazine.stop()
	_cancel_charge()
	inst.second_cooldown = stats.second_rest
	if a.shot is TossDef:   # (left mouse doesn't wait: you may shoot it as soon as it's up)
		if has_magazine():
			ammo = maxi(ammo - 1, 0)
		GunThrows.toss(self, a)
		tell_used(def(), a.id)
		return true
	_cooldown = 1.0 / stats.fire_rate
	shoot(a, rounds)
	return true


## Right mouse held on a gun whose second shot charges (the hand cannon's): it charges while held, as soon as it has
## rested (charged_rest); let go at full charge and it fires (a beam through charged_pierce enemies), sooner and it's
## called off. Left mouse keeps working meanwhile.
func tick_second_charge(delta: float, a: WeaponAction, held: bool) -> void:
	if second_charging and (switching() or not player.can_fire()):
		_cancel_second_charge()
		return
	if not held:
		if second_charging and second_charge >= 1.0:
			inst.second_cooldown = stats.charged_rest
			shoot(a, 0)
		_cancel_second_charge()
		return
	if second_charging:
		second_charge = _more_charge(second_charge, delta / maxf(stats.charged_time, 0.01))
	elif inst.second_cooldown <= 0.0 and player.can_fire() and not switching():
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


## Right mouse on a gun with Burn Out: it pours out all its heat (GunHeat), cutting a reload short.
func _start_burn_out() -> bool:
	_second_buffer_t = 0.0
	if not player.can_fire() or switching() or not GunHeat.start_burn_out(inst):
		return false
	if reloading:
		magazine.stop()
	_cancel_charge()
	return true


## During a Burn Out it fires by itself, burn_rate times as fast, burning bullets. True while it lasts.
func _tick_burn_out(delta: float) -> bool:
	if not GunHeat.tick_burn_out(inst, delta):
		return false
	if _cooldown <= 0.0 and player.can_fire():
		_cooldown = _wait_after(stats.fire_rate * maxf(stats.burn_rate, 1.0))
		var a := second_shot()
		shoot(a if a != null and a.pours_heat else null, 0)
	return true


# ---------------------------------------------------------------- one shot

## One shot. `second`: its second shot (right mouse), with `rounds` rounds at once.
func shoot(second: WeaponAction = null, rounds := 1) -> void:
	if has_magazine():
		ammo = maxi(ammo - rounds, 0)
	var s := GunShot.of(self, second, rounds)
	last_shot = s
	if second == null and not burning_out() and GunHeat.add_bullet(inst):
		overheated.emit()
		tell_used(def(), &"overheat")
	fires.emit()
	var i := spread.next_shot()
	if not (second != null and s.throws()):   # (a thrown second shot goes straight down your aim)
		s.spread = current_spread(i)
	var eye := player.camera.global_transform
	let_go(s, eye)
	if stats.clear_shots_range > 0.0:
		GunBullets.clear_shots(self, eye.origin, -eye.basis.z)
	if stats.bolt_action:   # (the casing waits for the bolt: _tick_bolt)
		_bolt_t = 0.0
	elif not s.throws():   # (a bow or launcher drops none)
		_drop_casing()
	GunFeel.recoil(self, i)
	GunFeel.play(self, s)
	if s.second and not s.burns() and not s.charged():
		GunPush.kick_back(self, -eye.basis.z)
	elif shots_push_you and not GunPush.blast_jump(self, -eye.basis.z):
		GunPush.air_kick(self, -eye.basis.z)
	fired.emit()
	tell_used(def(), s.id)


## Its bullets, or what it throws, leave from your eyes. Each goes somewhere in a round cone, evenly
## filled, as wide as the crosshair shows.
func let_go(s: GunShot, eye: Transform3D) -> void:
	var b := eye.basis
	for p in s.pellets:
		var off := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * s.spread
		var dir := (-b.z + b.x * off.x + b.y * off.y).normalized()
		if s.throws():
			GunThrows.throw_shot(self, dir, s)
		else:
			GunBullets.fire(self, eye.origin, dir, s)
	if s.pellets > 1 and not s.throws():
		GunBullets.shoot_mine(self, eye.origin, -b.z)


func _drop_casing() -> void:
	if stats.drops_casing:
		var held_so := player.camera.global_basis
		if in_left() and view.barrel() == null:   # (out of its other side: it's drawn as in a mirror. Seen from behind it's the same gun in either hand)
			held_so = held_so * Basis(Vector3.UP, PI)
		Fx.casing(view.shells_from(), held_so, player.velocity, view.shown())


# ---------------------------------------------------------------- the boomerang: what's still out

## What the gun in your hands threw that comes back, while it's still out (null: in your hand).
func thrown() -> Shot:
	return inst.thrown if in_hand() and is_instance_valid(inst.thrown) and not inst.thrown.is_queued_for_deletion() else null


func thrown_out() -> bool:
	return thrown() != null


## Call back what it threw (a Recall action, `action_id`): it turns round now. Friends see it too.
func recall(action_id := &"recall") -> bool:
	var out := thrown()
	if out == null or out.coming_back:
		return false
	out.come_back()
	tell_used(def(), action_id)
	Net.send_event("recall", [])
	return true


# ---------------------------------------------------------------- the bolt

## A bolt-action gun works its bolt after each shot: the casing flies as the bolt comes back.
func _tick_bolt(delta: float) -> void:
	if _bolt_t < 0.0:
		return
	var before := bolt_progress()
	_bolt_t += delta
	var now := bolt_progress()
	if before < BOLT_PULL and now >= BOLT_PULL:
		_drop_casing()
		player.camera.add_trauma(0.08)
		bolt_pulled.emit()
	if now >= 1.0:
		_bolt_t = -1.0


## How far the bolt is through its cycle (0 = just fired, 1 = home); -1 when it's home.
func bolt_progress() -> float:
	return clampf(_bolt_t * maxf(stats.fire_rate, 0.05), 0.0, 1.0) if _bolt_t >= 0.0 else -1.0


## Working the bolt has you out of the scope (stats.bolt_unscopes) until it's locked again.
func bolt_unscoped() -> bool:
	var k := bolt_progress()
	return stats.bolt_action and stats.bolt_unscopes and k >= 0.0 and k < BOLT_DONE


# ---------------------------------------------------------------- the magazine

## Reload key: starts a reload, or (during one) is your active-reload attempt.
func press_reload() -> void:
	magazine.press()


func start_reload() -> void:
	magazine.start()


## It shoots from a magazine now: its shot costs one (its file) and its numbers have the magazine
## on (the Lab can turn it off: infinite ammo), and the game has ammo at all (Ammo.endless).
func has_magazine() -> bool:
	if player.ammo.endless:
		return false
	var d := def()
	return stats.magazine_enabled and (d == null or d.costs_magazine())


# ---------------------------------------------------------------- how strong it is now

## Its damage from your speed right now, times its normal damage (Momentum: the same for every
## weapon). A shot takes it as it fires.
func speed_mult() -> float:
	return player.momentum.mult(maxf(_peak, player.velocity.length()))


## The speed lines and its speed number go from `base` to gold as your speed raises its damage.
func speed_tint(base := Color.WHITE) -> Color:
	return base.lerp(Momentum.GOLD, player.momentum.share(speed_mult()))


## How much of the full shot this one is: 1 on normal guns, the charge on charge guns.
func shot_power() -> float:
	return lerpf(stats.charge_min, 1.0, charge) if charges() else 1.0


## How far off-centre a bullet can go for shot number i of a spray (the next one: -1).
func current_spread(i := -1) -> float:
	return spread.now(i)


## The heat of the gun in your hands, 0..1 (0: it doesn't heat).
func heat() -> float:
	return inst.heat if in_hand() else 0.0


## It overheated and can't fire yet.
func overheated_now() -> bool:
	return in_hand() and inst.overheat_t > 0.0


## A Burn Out is pouring out right now.
func burning_out() -> bool:
	return in_hand() and inst.burn_t > 0.0


# ---------------------------------------------------------------- what others ask every weapon (WeaponHandler)
# (What aiming does to you: the player multiplies every handler's answer; aim_amount fades while put away.)

func fov_mult() -> float:
	return lerpf(1.0, stats.ads_zoom, aim_amount)


func look_mult() -> float:
	return lerpf(1.0, stats.ads_sens_mult * player.ads_sensitivity, aim_amount)


func move_mult() -> float:
	return lerpf(1.0, stats.ads_move_mult, aim_amount)


func scoped() -> bool:
	return stats.ads_scope and aim_amount >= SCOPED_AT


## How far a gun reaches: its live max range (its numbers; its file's reach if it sets one).
func reach_of(d: WeaponDef) -> float:
	if d.reach > 0.0:
		return d.reach
	var s := stats_of(Weapons.LIST.find(d))
	return s.max_range if s != null else 0.0


func aim_amount_now() -> float:
	return aim_amount


func charging_now() -> bool:
	return charging


func reloading_now() -> bool:
	return reloading


func reloads() -> bool:
	return has_magazine()


func count() -> int:
	return ammo


# ---------------------------------------------------------------- on the HUD (GunHud)

func readout(_d: WeaponDef, hud: Hud) -> Dictionary:
	return GunHud.readout(self, hud)


func draw_with_crosshair(hud: Hud, cv: CanvasItem, c: Vector2, outline: Color, cone: float) -> void:
	GunHud.draw_curves(self, hud, cv, c, outline, cone)


func draw_over_crosshair(hud: Hud, cv: CanvasItem, c: Vector2, outline: Color, style: int, cone: float) -> void:
	GunHud.draw_over_crosshair(self, hud, cv, c, outline, style, cone)


func draw_meter(hud: Hud, cv: CanvasItem, c: Vector2, outline: Color) -> void:
	GunHud.draw_meter(self, hud, cv, c, outline)


# ---------------------------------------------------------------- the Lab, the recordings

func lab_target(d: WeaponDef) -> Object:
	return stats_of(Weapons.LIST.find(d))


## Nothing reloads while ammo is endless.
func lab_needs() -> Dictionary:
	return {"hot_swap": {"Ammo/endless": [false]}, "hot_swap_time_mult": {"Ammo/endless": [false], "hot_swap": [true]}}


func lab_sections() -> Array:
	return GunLab.sections(self, super())


## (Telemetry calls this on your own player only.)
func bind_telemetry() -> void:
	GunRecording.bind(self)
