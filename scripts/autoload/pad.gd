extends Node
## Autoload "Pad": playing with a controller (PS5 / Xbox / any SDL gamepad). Adds the gamepad
## bindings to the input actions (two layouts), turns the right stick into look (response
## curve, turn boost, aim assist), and does the buttons that mean different things in
## different moments: Square/X (reload, use, hold: heal), Triangle/Y (tap: last weapon,
## hold: weapon wheel), the D-pad picks, Options (pause), Create/View (recording mark).
## Positions, PS names first:
##   L stick move · R stick look · R2 fire · L2 aim/guard · L1 grapple · Cross jump
##   movement first (default): R1 dash · Circle slide/slam · R3 melee/parry
##   parry first:              R1 melee/parry · Circle dash · R3 slide/slam
##   L3 sprint · Square reload/use (hold: heal) · Triangle last weapon (hold: wheel)
##   D-pad up rifle, right shotgun, left rail, down sword · Options pause · Create mark
##   touchpad Lab · back paddles (Edge / Elite) jump and slide

@export_group("Layout")
@export_enum("movement first", "parry first") var layout := 0:   ## which button does what on a controller. movement first: R1 dash, Circle slide, R3 punch. parry first: R1 punch, Circle dash, R3 slide
	set(v):
		layout = v
		if is_node_ready():
			apply_layout()

@export_group("Look")
@export var turn_speed := 260.0          ## how fast the right stick turns the view left and right at full tilt, in degrees per second
@export var pitch_speed := 190.0         ## how fast the right stick turns the view up and down at full tilt, in degrees per second
@export_range(0.0, 0.4) var deadzone := 0.12   ## how far you must push a stick before it does anything (stops drift)
@export_range(1.0, 3.5) var curve := 2.0  ## how the stick responds: higher = finer control near the middle, same top speed
@export var turn_boost := true           ## holding the right stick all the way sideways speeds turning up, for fast turnarounds
@export var boost_speed := 520.0         ## the turning speed the boost reaches, in degrees per second
@export var boost_delay := 0.12          ## seconds at full tilt before the boost starts
@export var boost_ramp := 0.22           ## seconds the boost takes to reach full speed
@export var invert_y := false   ## pushing the right stick up looks down

@export_group("Aim Assist")
@export var aim_assist := true           ## with a controller only: your aim slows down over an enemy and follows it a little while you move
@export_range(1.0, 15.0) var assist_cone := 6.0   ## how close (degrees) your crosshair must be to an enemy for aim assist to work
@export_range(0.0, 0.9) var assist_slowdown := 0.4   ## how much turning slows over an enemy (0.4 = 40% slower, at dead centre)
@export var assist_pull := 2.5           ## how strongly your aim follows an enemy while you move or look
@export var assist_range := 70.0   ## aim assist only works on enemies within this many metres
@export_range(0.0, 2.0) var assist_rifle := 1.0   ## aim assist strength with the rifle (0 = off, 1 = full)
@export_range(0.0, 2.0) var assist_shotgun := 0.0   ## aim assist strength with the shotgun (off by default: the wide spread is help enough)
@export_range(0.0, 2.0) var assist_rail := 1.0   ## aim assist strength with the rail (0 = off, 1 = full)
@export var grapple_assist_mult := 2.0   ## with a controller, the hook finds things this much further from your crosshair (2 = twice as far)

@export_group("Buttons")
@export var hold_time := 0.28            ## seconds you hold Square (heal, with souls rules) or Triangle (weapon wheel) for the hold action
@export_range(0.05, 1.0) var wheel_time_scale := 0.3   ## game speed while the weapon wheel is open (0.3 = 30% speed)
@export var steer_flick_pad := 22.0      ## how far (degrees) you flick the right stick as you slash to steer the sword's cut (the mouse has its own setting under Sword)

@export_group("Rumble")
@export var rumble := true   ## the controller vibrates on shots, hits and other moments
@export_range(0.0, 2.0) var rumble_strength := 1.0   ## how strong the vibration is

## Pause menu Settings scale these.
var sens_scale := 1.0
var invert_setting := false
var assist_scale := 1.0

var using_pad := false        ## the last thing you touched was a controller (prompts, assist, sword steer)
var device := 0
var wheel_open := false
var wheel_pick := -1          ## weapon under the stick while the wheel is open
var assist_target: Node       ## what the aim assist is on (tests, HUD)
var _player: Node
var _boost_t := 0.0
var _use_t := -1.0            ## Square held for (-1 = up)
var _swap_t := -1.0
var _wheel_stick := Vector2.ZERO

const JOY_ACTIONS := ["move_left", "move_right", "move_forward", "move_back", "look_left", "look_right",
	"look_up", "look_down", "fire", "aim", "grapple", "jump", "slide", "dash", "melee", "sprint", "lab_toggle",
	"pad_use", "pad_swap", "pad_pause", "pad_mark", "weapon_1", "weapon_2", "weapon_3", "weapon_4"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	apply_layout()


## (Re)bind every gamepad event for the current layout; keyboard and mouse stay as they are.
func apply_layout() -> void:
	var b := {
		"move_left": [_axis(JOY_AXIS_LEFT_X, -1.0)], "move_right": [_axis(JOY_AXIS_LEFT_X, 1.0)],
		"move_forward": [_axis(JOY_AXIS_LEFT_Y, -1.0)], "move_back": [_axis(JOY_AXIS_LEFT_Y, 1.0)],
		"look_left": [_axis(JOY_AXIS_RIGHT_X, -1.0)], "look_right": [_axis(JOY_AXIS_RIGHT_X, 1.0)],
		"look_up": [_axis(JOY_AXIS_RIGHT_Y, -1.0)], "look_down": [_axis(JOY_AXIS_RIGHT_Y, 1.0)],
		"fire": [_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], "aim": [_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)],
		"grapple": [_btn(JOY_BUTTON_LEFT_SHOULDER)],
		"jump": [_btn(JOY_BUTTON_A), _btn(JOY_BUTTON_PADDLE1)],
		"sprint": [_btn(JOY_BUTTON_LEFT_STICK)],
		"lab_toggle": [_btn(JOY_BUTTON_TOUCHPAD)],
		"pad_use": [_btn(JOY_BUTTON_X)], "pad_swap": [_btn(JOY_BUTTON_Y)],
		"pad_pause": [_btn(JOY_BUTTON_START)], "pad_mark": [_btn(JOY_BUTTON_BACK)],
		"weapon_1": [_btn(JOY_BUTTON_DPAD_UP)], "weapon_2": [_btn(JOY_BUTTON_DPAD_RIGHT)],
		"weapon_3": [_btn(JOY_BUTTON_DPAD_LEFT)], "weapon_4": [_btn(JOY_BUTTON_DPAD_DOWN)],
	}
	if layout == 1:   # parry first
		b["melee"] = [_btn(JOY_BUTTON_RIGHT_SHOULDER)]
		b["dash"] = [_btn(JOY_BUTTON_B)]
		b["slide"] = [_btn(JOY_BUTTON_RIGHT_STICK), _btn(JOY_BUTTON_PADDLE2)]
	else:             # movement first
		b["dash"] = [_btn(JOY_BUTTON_RIGHT_SHOULDER)]
		b["slide"] = [_btn(JOY_BUTTON_B), _btn(JOY_BUTTON_PADDLE2)]
		b["melee"] = [_btn(JOY_BUTTON_RIGHT_STICK)]
	for action: String in JOY_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for e: InputEvent in InputMap.action_get_events(action):
			if e is InputEventJoypadButton or e is InputEventJoypadMotion:
				InputMap.action_erase_event(action, e)
		for e: InputEvent in b.get(action, []):
			InputMap.action_add_event(action, e)
	for action in ["look_left", "look_right", "look_up", "look_down"]:
		InputMap.action_set_deadzone(action, 0.02)   # the round dead zone is ours (deadzone)


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = -1
	e.axis = axis
	e.axis_value = value
	return e


func _btn(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = button
	return e


# ---------------------------------------------------------------- which device

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4):
		using_pad = true
		device = event.device
	elif event is InputEventKey or event is InputEventMouseButton \
			or (event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 3.0):
		using_pad = false
	if event.is_action_pressed("pad_pause"):
		_toggle_pause()
	elif event.is_action_pressed("pad_mark") and not get_tree().paused:
		Telemetry.mark("pad")


func _toggle_pause() -> void:
	if Lab.is_open or Lab._console_open or (Pause.in_menu() and not Pause.is_open):
		return
	Pause.set_open(not Pause.is_open)
	get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		_bind()
		if _player == null:
			return
	var real := delta / maxf(Engine.time_scale, 0.01)   # look and buttons run on real time (slow-mo, hit-stop)
	if get_tree().paused or (Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless"):
		_close_wheel(false)
		_use_t = -1.0
		_swap_t = -1.0
		return
	_tick_buttons(real)
	if wheel_open:
		_tick_wheel()
	else:
		look(stick(), real)


func _bind() -> void:
	_player = get_tree().get_first_node_in_group("player")
	if _player == null:
		return
	var gun: Node = _player.get("gun")
	if gun != null:
		gun.connect("fired", func() -> void:
			var w := int(gun.get("weapon"))
			buzz([0.15, 0.55, 0.7][clampi(w, 0, 2)], [0.0, 0.45, 0.6][clampi(w, 0, 2)], [0.05, 0.12, 0.15][clampi(w, 0, 2)]))
	_player.connect("hurt", func(_a: float) -> void: buzz(0.4, 0.7, 0.2))
	_player.connect("slammed", func(_f: float) -> void: buzz(0.6, 1.0, 0.25))
	_player.connect("perfect_dodged", func() -> void: buzz(0.8, 0.2, 0.12))
	var hook: Node = _player.get("grapple")
	if hook != null:
		hook.connect("attached", func(_d: float) -> void: buzz(0.3, 0.5, 0.1))
	var sw: Node = _player.get("sword")
	if sw != null:
		sw.connect("slashed", func(_r: HitResult) -> void: buzz(0.5, 0.3, 0.08))


## Rumble (controller only).
func buzz(weak: float, strong: float, time: float) -> void:
	if rumble and using_pad and rumble_strength > 0.0:
		Input.start_joy_vibration(device, clampf(weak * rumble_strength, 0.0, 1.0), clampf(strong * rumble_strength, 0.0, 1.0), time)


## The right stick after the round dead zone and the response curve (length 0..1).
func stick() -> Vector2:
	var s := Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.0)
	return shape(s)


func shape(s: Vector2) -> Vector2:
	var m := s.length()
	if m <= deadzone:
		return Vector2.ZERO
	var k := clampf((m - deadzone) / (1.0 - deadzone), 0.0, 1.0)
	return s / m * pow(k, curve)


## Turn by the stick for `dt` real seconds (plus aim assist). Returns [yaw, pitch] in radians.
func look(s: Vector2, dt: float) -> Vector2:
	var p := _player
	if p == null:
		return Vector2.ZERO
	var full := turn_boost and absf(s.x) > 0.9
	_boost_t = _boost_t + dt if full else 0.0
	var boost := clampf((_boost_t - boost_delay) / maxf(boost_ramp, 0.01), 0.0, 1.0)
	var yaw_speed := lerpf(turn_speed, boost_speed, boost)
	var scale: float = float(p.call("look_scale")) * sens_scale
	var slow := 1.0
	var target := _assist_target() if aim_assist and using_pad else {}
	assist_target = target.get("node")
	if not target.is_empty():
		slow = 1.0 - assist_slowdown * float(target["close"]) * float(target["power"])
	var inv := -1.0 if invert_y != invert_setting else 1.0
	var d := Vector2(deg_to_rad(s.x * yaw_speed), deg_to_rad(s.y * pitch_speed * inv)) * scale * slow * dt
	# Following: while you move or look, close a little of the gap to what's under the assist.
	if not target.is_empty():
		var wish: float = maxf(s.length(), Input.get_vector("move_left", "move_right", "move_forward", "move_back").length())
		var err: Vector2 = target["err"]
		var k := clampf(assist_pull * float(target["close"]) * float(target["power"]) * assist_scale * wish * dt, 0.0, 0.5)
		d += err * k
	if d != Vector2.ZERO:
		p.call("turn", d.x, d.y)
	return d


## The enemy nearest the crosshair inside the assist cone (in sight): {node, err, close, power} or {}.
func _assist_target() -> Dictionary:
	var gun: Node = _player.get("gun")
	if gun == null:
		return {}
	var w := int(gun.get("weapon"))
	var power: float = [assist_rifle, assist_shotgun, assist_rail, 0.0][clampi(w, 0, 3)] * assist_scale
	if power <= 0.0:
		return {}
	var cam: Camera3D = _player.get("camera")
	var xf := cam.global_transform
	var inv := xf.affine_inverse()
	var cone := deg_to_rad(assist_cone)
	var found := []   # [angle, node, err] inside the cone
	for t: Node in Combat.enemies(get_tree()):
		var local := inv * Combat.center(t)
		if local.z > -0.5 or -local.z > assist_range:
			continue
		var yaw := atan2(local.x, -local.z)
		var pitch := atan2(local.y, -local.z)
		var a := Vector2(yaw, pitch).length()
		if a < cone:
			found.append([a, t, Vector2(yaw, -pitch)])   # turn() wants + = right, + = down
	found.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var space := (_player as Node3D).get_world_3d().direct_space_state
	for f: Array in found:   # nearest the crosshair that you can actually see
		var t: Node = f[1]
		var q := PhysicsRayQueryParameters3D.create(xf.origin, Combat.center(t))
		q.collision_mask = 1
		q.exclude = [(_player as CollisionObject3D).get_rid()]
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty() or hit["collider"] == t or (hit["collider"] as Node).is_ancestor_of(t) or t.is_ancestor_of(hit["collider"]):
			return {"node": t, "err": f[2], "close": 1.0 - float(f[0]) / cone, "power": power}
	return {}


# ---------------------------------------------------------------- context buttons

func _tick_buttons(dt: float) -> void:
	var gun: Node = _player.get("gun")
	# Square / X: reload or use; held (souls rules) = heal.
	var souls: bool = bool(_player.get("souls_rules"))
	if Input.is_action_just_pressed("pad_use"):
		_use_t = 0.0
		if not souls:
			use()
	elif _use_t >= 0.0:
		if Input.is_action_pressed("pad_use"):
			_use_t += dt
			if souls and _use_t >= hold_time:
				_player.call("try_heal")
				_use_t = -1.0
		else:
			if souls:
				use()
			_use_t = -1.0
	# Triangle / Y: tap = back to the last weapon, hold = the wheel.
	if Input.is_action_just_pressed("pad_swap"):
		_swap_t = 0.0
	elif _swap_t >= 0.0:
		if Input.is_action_pressed("pad_swap"):
			_swap_t += dt
			if _swap_t >= hold_time and not wheel_open:
				_open_wheel()
		else:
			if not wheel_open and gun != null:
				gun.call("switch_to", int(gun.get("last_weapon")))
			_close_wheel(true)
			_swap_t = -1.0
	# D-pad: direct picks.
	for i in 4:
		if Input.is_action_just_pressed("weapon_%d" % (i + 1)) and gun != null:
			gun.call("switch_to", i)


## Square / X: use what's in front of you, else reload.
func use() -> void:
	var it: Node = _player.get("interactor")
	if it != null and it.get("current") != null and is_instance_valid(it.get("current")):
		it.get("current").call("interact", _player)
		return
	var gun: Node = _player.get("gun")
	if gun != null:
		gun.call("press_reload")


func _open_wheel() -> void:
	wheel_open = true
	wheel_pick = -1
	_wheel_stick = Vector2.ZERO
	Fx._set_slowmo(wheel_time_scale)


func _close_wheel(pick: bool) -> void:
	if not wheel_open:
		return
	wheel_open = false
	Fx._set_slowmo(1.0)
	var gun: Node = _player.get("gun") if _player != null and is_instance_valid(_player) else null
	if pick and wheel_pick >= 0 and gun != null:
		gun.call("switch_to", wheel_pick)


## The wheel: up rifle, right shotgun, left rail, down sword (same as the D-pad).
func _tick_wheel() -> void:
	Fx._set_slowmo(wheel_time_scale)
	var s := Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.0)
	if s.length() > 0.5:
		_wheel_stick = s
		wheel_pick = wheel_slot(s)


static func wheel_slot(s: Vector2) -> int:
	if absf(s.x) > absf(s.y):
		return 1 if s.x > 0.0 else 2
	return 0 if s.y < 0.0 else 3


## On-screen name of a pad button for prompts ("square" on PlayStation, "x" elsewhere).
func button_name(action: String) -> String:
	var ps := Input.get_joy_name(device).to_lower().contains("ps") or Input.get_joy_name(device).to_lower().contains("dualsense") \
		or Input.get_joy_name(device).to_lower().contains("playstation")
	match action:
		"interact":
			return "square" if ps else "x"
	return action
