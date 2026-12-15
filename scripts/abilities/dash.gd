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

@export_group("Perfect Dodge")
@export var perfect_dodge := true            ## dash into a hit at the last moment: it misses, time slows down, and you get the dash back
@export var perfect_dodge_window := 0.12     ## seconds at the start of a dash that count for a perfect dodge (smaller = harder)
@export var perfect_dodge_slowmo := 0.3      ## game speed during the perfect-dodge slow motion (0.3 = 30% speed)
@export var perfect_dodge_time := 0.7        ## how long the slow motion lasts, in real seconds (it then eases back to normal)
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
var _since := 99.0         ## game seconds since the last dash started (perfect dodge window)
var _refunded := false     ## one refund per dash, however many hits it slips
var _iframes := 0.0


func _init() -> void:
	id = &"dash"
	title = "dash"
	lab_section = "Dash"
	phase = Phase.LATE


func _ready() -> void:
	charges = float(max_charges())


func active() -> bool:
	return _timer > 0.0


## Game seconds since the last ground dash started (a rope dash doesn't count: it's a burst along
## the swing). The perfect dodge and the sword's dash slash read it.
func since_start() -> float:
	return _since


func state_flags() -> int:
	return PlayerState.DASHING if active() else 0


func net_flags() -> int:
	return RemotePlayer.F_DASH if active() else 0


func charges_readout() -> Array:
	return [charges, max_charges()]


func max_charges() -> int:
	return souls_dash_charges if player.souls_rules else dash_charges_max


func recharge_time() -> float:
	return souls_dash_recharge if player.souls_rules else dash_recharge


func tick(delta: float, _on_floor: bool) -> void:
	_iframes = maxf(_iframes - delta, 0.0)
	_since += delta
	charges = minf(charges + delta / recharge_time(), float(max_charges()))


func frame(delta: float) -> void:
	flash = maxf(flash - delta * 4.0, 0.0)


func try_start(_on_floor: bool, hvel: Vector3, wish: Vector3) -> void:
	var pressed := Input.is_action_just_pressed("dash") \
		or (not player.sprint_mode and InputMap.has_action("sprint") and Input.is_action_just_pressed("sprint"))
	if not pressed or charges < 1.0 or active() or player.is_using_item():
		return
	if player.grapple.hauling() and player.grapple.friend_mode != "drag":   # a friend hangs on your rope: the dash throws them instead
		player.grapple.fling()
		flash = 1.0
		return
	if player.grapple.is_pulling() and player.grapple.rope_dash:   # on the rope: a burst along the swing, rope stays on
		charges -= 1.0
		player.grapple.do_rope_dash()
		flash = 1.0
		player.dashed.emit()
		net_event.emit("dash", [])
		return
	start(hvel, wish)


## Dash now (hvel: your flat speed going in; wish: the keys' direction, zero = straight ahead).
func start(hvel: Vector3, wish: Vector3) -> void:
	player.abilities.cancel_others(self)   # (a slam stops)
	player.grapple.release()
	charges -= 1.0
	_timer = dash_time
	pre_dash_speed = hvel.length()
	player.wallrun.stop()
	if wish != Vector3.ZERO:
		_dir = wish
	else:
		var f := -player.global_basis.z
		f.y = 0.0
		_dir = f.normalized()
	flash = 1.0
	_since = 0.0
	_refunded = false
	if untouchable_start or player.souls_rules:
		_iframes = dash_iframes
	player.camera.punch_fov(8.0)
	player.camera.add_trauma(0.25)
	player.dashed.emit()
	net_event.emit("dash", [])


func drives() -> bool:
	return _timer > 0.0


func drive(delta: float, _hvel: Vector3, _wish: Vector3) -> Vector3:
	_timer -= delta
	player.velocity.y = 0.0
	if _timer <= 0.0:
		return _dir * exit_speed()
	return _dir * dash_speed


## The speed a dash leaves you with: what you had before it, or dash_exit_speed.
func exit_speed() -> float:
	return maxf(dash_exit_speed, pre_dash_speed)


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


## Dashed into it at the last moment: no damage, time slows, the dash comes back.
func _perfect_dodge() -> void:
	if perfect_dodge_refund and not _refunded:
		_refunded = true
		charges = minf(charges + 1.0, float(max_charges()))
	Fx.slowmo(perfect_dodge_slowmo, perfect_dodge_time)
	player.camera.punch_fov(-6.0)
	player.dodged.emit()
	player.perfect_dodged.emit()


func cancel() -> void:
	_timer = 0.0


func reset() -> void:
	_since = 99.0
	_timer = 0.0   # a dash in progress doesn't carry over the respawn


func show_remote(kind: String, _args: Array, _r: Node3D, at: Vector3) -> void:
	if kind == "dash":
		Sfx.play("dash", at)
