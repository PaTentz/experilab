class_name Dash
extends Ability
## The dash: a short burst in the direction you hold (straight ahead if none), on the ground
## or in the air. A few charges that come back over time. Dash into a hit at the last moment
## and it misses (a perfect dodge: time slows, the dash comes back). On the grapple rope it's
## a burst along the swing instead (the rope stays on). Souls rules: one slower dash that
## makes you briefly untouchable.

@export_group("Dash")
@export var dash_speed := 26.0   ## how fast a dash moves you, in m/s
@export var dash_time := 0.13   ## how long a dash lasts, in seconds
@export var dash_exit_speed := 15.0   ## the speed you keep when a dash ends, in m/s
@export var dash_charges_max := 2   ## how many dashes you can do in a row before waiting
@export var dash_recharge := 1.2   ## seconds for one dash to come back
@export_range(0.0, 3.0, 0.05, "or_greater", "suffix:s") var dash_cooldown := 0.4   ## after a dash ends, seconds until you can dash again, however many dashes you have left. More = no dashing again and again, each one has to count; 0 = all of them right after each other. With only one dash (Max Dashes 1) you wait for Dash Recharge anyway: then this only counts if it's longer than that
@export_range(0.0, 40.0, 0.5) var dash_add_speed := 8.0   ## a dash is always at least this much faster than you were already going (m/s), so it never slows you down. More = a bigger burst when you're fast, 0 = it only keeps up with you
@export_range(0.0, 1.0, 0.05) var dash_keep := 0.3   ## how much of the dash you keep when it ends: 0 = back to the speed you came with (or dash_exit_speed), 1 = you fly on at full dash_speed. It never takes you past dash_speed, and the ground slows you down again as always
@export_range(0.0, 1.0, 0.05) var dash_keep_rise := 1.0   ## dashing on the way up: how much of that rise you get back when the dash ends. 1 = the jump goes on as if you never stopped, 0 = the dash ends your jump
@export var dash_where_you_look := false   ## in the air, a dash forward goes where you look, up and down too. Off: dashes are always flat
@export var hit_while_dashing := true   ## you can hit while you dash: slash, punch, shoot. Off: a dash is only for moving. It stops a slash you're in the middle of, and a click during the dash comes out when it ends, as a normal slash (so no dash slash). You can still guard
@export var dash_only := false   ## while you dash you can't do anything else until it's done: no hit, guard, aiming, hook, ledge climb, item, reload, weapon switch or E. A guard you hold comes back up when it ends, and a slash, a jump, the hook or an E pressed in the dash comes out then

@export_group("Perfect Dodge")
@export var perfect_dodge := true            ## dash into a hit at the last moment: it misses, the game freezes (or slows down) for a moment, and you get the dash back
@export var perfect_dodge_window := 0.12     ## seconds at the start of a dash that count for a perfect dodge (smaller = harder)
@export var dodge_like_parry := true         ## a perfect dodge feels like a perfect parry: the same freeze, white flash, kick and shake, as set for a parry (Hits & kills > When you parry), and no slow motion (off: slow motion). No ring and no burst of sparks: those are the parry's own
@export var perfect_dodge_slowmo := 0.3      ## game speed during the perfect-dodge slow motion (0.3 = 30% speed)
@export var perfect_dodge_time := 0.7        ## how long the slow motion lasts, in real seconds (it then eases back to normal)
@export_range(0.0, 20.0, 0.5) var perfect_dodge_kick := 6.0     ## how many degrees the view punches in on a perfect dodge. 0 = none
@export var perfect_dodge_refund := true     ## a perfect dodge gives back the dash you used

## Every dash starts with a moment (dash_iframes) where hits pass right through you. Off: only
## the perfect dodge gets you out of a hit (timing is the skill). Souls rules turn it on too.
@export var untouchable_start := false

@export_group("Souls rules")
@export_range(1, 4) var souls_dash_charges := 1   ## with souls rules (Player section): how many dashes you can do in a row
@export var souls_dash_recharge := 1.0  ## with souls rules: seconds for one dash to come back
@export var dash_iframes := 0.2         ## with the untouchable start (or souls rules): seconds at the start of a dash during which hits pass through you (more = more forgiving)

var charges := 0.0
var flash := 0.0           ## 1.0 right after a dash, fades to 0 (camera, gun, HUD)
var pre_dash_speed := 0.0  ## how fast you were going when it started
var _timer := 0.0
var _dir := Vector3.ZERO
var _speed := 0.0          ## how fast this dash goes
var _rise := 0.0           ## how fast you were going up when it started (dash_keep_rise)
var _pitch := 0.0          ## how far up (+) or down (-) it goes, in radians (dash_where_you_look)
var _since := 99.0         ## game seconds since the last dash started (perfect dodge window)
var _refunded := false     ## one refund per dash, however many hits it slips
var _felt := false         ## ...and it feels like a parry once per dash (dodge_like_parry)
var _iframes := 0.0
var _wait := 0.0           ## game seconds until you may dash again (dash_cooldown, from the end of the last one)


func _init() -> void:
	id = &"dash"
	lab_section = "Dash"
	phase = Phase.LATE


func setup() -> void:
	charges = float(max_charges())


func active() -> bool:
	return _timer > 0.0


## You're dashing and can't hit meanwhile (Hit While Dashing off).
func stops_hits() -> bool:
	return active() and not lets_hit()


func lets_hit() -> bool:
	return hit_while_dashing and not dash_only


## You're dashing and can't do anything else meanwhile (Nothing Else While Dashing).
func stops_all() -> bool:
	return active() and dash_only


## Game seconds since the last ground dash started (a rope dash doesn't count: it's a burst along
## the swing). The perfect dodge and the sword's dash slash read it.
func since_start() -> float:
	return _since


## One dash back at once (a perfect dodge, a kill with the dash slash): you can use it as soon as this one ends.
func give_back() -> void:
	_wait = 0.0
	add_charge()


## One dash back; the wait after the last one goes on (coming off the rope).
func add_charge() -> void:
	charges = minf(charges + 1.0, float(max_charges()))


## In the untouchable first moments of a dash (dash_iframes).
func is_untouchable() -> bool:
	return _iframes > 0.0


## Game seconds this dash still goes on.
func time_left() -> float:
	return maxf(_timer, 0.0)


## What's left of this dash, from where you are (zero: not dashing).
func way_left() -> Vector3:
	return (_dir * cos(_pitch) + Vector3.UP * sin(_pitch)) * _speed * maxf(_timer, 0.0)


func state_flags() -> int:
	return PlayerState.DASHING if active() else 0


func net_flags() -> int:
	return RemotePlayer.F_DASH if active() else 0


## (the third: still waiting for the next one, shown dim)
func charges_readout() -> Array:
	return [charges, max_charges(), waiting()]


## The cooldown after a dash isn't over yet (while it goes on too).
func waiting() -> bool:
	return _wait > 0.0


func max_charges() -> int:
	return souls_dash_charges if player.souls_rules else dash_charges_max


func recharge_time() -> float:
	return souls_dash_recharge if player.souls_rules else dash_recharge


func tick(delta: float, _on_floor: bool) -> void:
	_iframes = maxf(_iframes - delta, 0.0)
	_wait = maxf(_wait - delta, 0.0)
	_since += delta
	charges = minf(charges + delta / recharge_time(), float(max_charges()))


func frame(delta: float) -> void:
	flash = maxf(flash - delta * 4.0, 0.0)


func try_start(_on_floor: bool, hvel: Vector3, wish: Vector3) -> void:
	var pressed := Input.is_action_just_pressed("dash") \
		or (not player.sprint_mode and Input.is_action_just_pressed("sprint"))
	if not pressed or charges < 1.0 or active() or waiting() or player.is_using_item():
		return
	if player.grapple.hauling() and player.grapple.friend_mode != "drag":   # a friend hangs on your rope: the dash throws them instead
		player.grapple.fling()
		flash = 1.0
		return
	if player.grapple.is_pulling() and player.grapple.rope_dash:   # on the rope: a burst along the swing, rope stays on
		charges -= 1.0
		_wait = dash_cooldown
		player.grapple.do_rope_dash()
		flash = 1.0
		player.dashed.emit()
		net_event.emit("dash", [])
		return
	start(hvel, wish)


## Dash now (hvel: your flat speed going in; wish: the keys' direction, zero = straight ahead).
func start(hvel: Vector3, wish: Vector3) -> void:
	player.abilities.make_way_for(self)   # (a slam stops)
	if not lets_hit():
		player.break_off()
	player.grapple.release()
	charges -= 1.0
	_timer = dash_time
	_wait = dash_time + dash_cooldown if dash_cooldown > 0.0 else 0.0
	pre_dash_speed = hvel.length()
	player.wallrun.stop()
	if wish != Vector3.ZERO:
		_dir = wish
	else:
		var f := -player.global_basis.z
		f.y = 0.0
		_dir = f.normalized()
	_pitch = _look_pitch(wish)
	var along := maxf(pre_dash_speed, player.velocity.dot(_dir * cos(_pitch) + Vector3.UP * sin(_pitch)))
	_speed = maxf(dash_speed, along + dash_add_speed)
	_rise = 0.0 if player.is_on_floor() else maxf(player.velocity.y, 0.0)
	flash = 1.0
	_since = 0.0
	_refunded = false
	_felt = false
	if untouchable_start or player.souls_rules:
		_iframes = dash_iframes
	player.move_feel.play(&"dash")
	player.dashed.emit()
	net_event.emit("dash", [])


func drives() -> bool:
	return _timer > 0.0


func drive(delta: float, _hvel: Vector3, _wish: Vector3) -> Vector3:
	_timer -= delta
	if _pitch < 0.0 and player.is_on_floor():   # (dashed down into the floor: on along it)
		_pitch = 0.0
	var done := _timer <= 0.0
	var v := exit_speed() if done else _speed
	player.velocity.y = v * sin(_pitch)
	if done and _pitch >= 0.0:
		player.velocity.y = maxf(player.velocity.y, _rise * dash_keep_rise)
	return _dir * v * cos(_pitch)


## The speed a dash leaves you with: what you had before it (or dash_exit_speed), and dash_keep of
## what's missing from there to dash_speed. (Only up to dash_speed: else dash after dash, hopping,
## you'd get faster forever.)
func exit_speed() -> float:
	var base := maxf(dash_exit_speed, pre_dash_speed)
	return base + maxf(dash_speed - base, 0.0) * dash_keep


## How far up or down a dash starting now goes: only in the air, forward (or no keys).
func _look_pitch(wish: Vector3) -> float:
	if not dash_where_you_look or player.is_on_floor() or (wish != Vector3.ZERO and wish.dot(-player.global_basis.z) < 0.5):
		return 0.0
	return player.head.rotation.x


## True in the first moments of a dash, when a hit becomes a perfect dodge.
func in_perfect_window() -> bool:
	return perfect_dodge and _since <= perfect_dodge_window


func evades(hit: HitInfo) -> bool:
	if not hit.can_dodge():   # (the floor, or a move made to be undodgeable: not an attack you can slip)
		return false
	if in_perfect_window():
		_perfect_dodge()
		return true
	if _iframes > 0.0:   # the untouchable start: dodged through it
		player.dodged.emit()
		return true
	return false


## Dashed into it at the last moment: no damage, the game freezes as on a parry (or slows), the dash comes back.
func _perfect_dodge() -> void:
	if perfect_dodge_refund and not _refunded:
		_refunded = true
		give_back()
	if not dodge_like_parry:
		Fx.slowmo(perfect_dodge_slowmo, perfect_dodge_time)
		player.camera.punch_fov(-perfect_dodge_kick)
	elif not _felt:
		_felt = true
		player.fight_feel.right_on_time()
	player.dodged.emit()
	player.perfect_dodged.emit()


func give_way() -> void:
	_timer = 0.0


func reset() -> void:
	_since = 99.0
	_wait = 0.0
	_timer = 0.0   # a dash in progress doesn't carry over the respawn


## The settings that only do something with a switch set: the Lab shows each only then.
func lab_needs() -> Dictionary:
	var slow := {perfect_dodge = [true], dodge_like_parry = [false]}
	var dodge := {perfect_dodge = [true]}
	var souls := {"Player/souls_rules": [true]}
	var usual := {"Player/souls_rules": [false]}   # (Souls rules have their own numbers for these)
	return {"hit_while_dashing": {dash_only = [false]}, "dodge_like_parry": dodge, "perfect_dodge_window": dodge, "perfect_dodge_refund": dodge,
		"perfect_dodge_slowmo": slow, "perfect_dodge_time": slow, "perfect_dodge_kick": slow,
		"dash_charges_max": usual, "dash_recharge": usual, "souls_dash_charges": souls, "souls_dash_recharge": souls,
		"dash_iframes": {LabKnobs.ANY: [{"untouchable_start": [true]}, souls]}}


func show_remote(kind: String, _args: Array, _r: Node3D, at: Vector3) -> void:
	if kind == "dash":
		Sfx.play("dash", at)
