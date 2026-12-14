extends Node
## Autoload "Pad": playing with a controller (PS5 / Xbox / any SDL gamepad). Adds the gamepad
## bindings to the input actions (three layouts), turns the right stick into look (response
## curve, turn boost, aim assist), and does the buttons that mean different things in
## different moments: Square/X (tap: reload or use, hold: the selected consumable),
## Triangle/Y (tap: last weapon, hold: the weapon wheel), Options (pause), Create (mark).
## Built to grow: weapons live on a paged wheel (8 a page, L1/R1 flip pages), throwables
## and consumables each have a use button and a D-pad pair that cycles them.
## Positions, PS names first (standard layout):
##   L stick move · R stick look · R2 fire · L2 aim/guard · L1 grapple · R1 dash · Cross jump
##   Circle throw · R3 punch/parry · L3 slide/slam · Square reload/use (hold: consumable)
##   Triangle last weapon (hold: wheel) · D-pad left/right throwable, up/down consumable
##   Options pause · Create mark · touchpad Lab · back paddles (Edge / Elite) jump and slide
## shooter classic: R1 throw, Circle slide/slam, L3 dash (Call of Duty hands).
## wheel on L1: L1 last weapon (hold: wheel), Triangle grapple; the wheel flips pages with L2/R2.
## Sprint (sprint mode only) has no button: push the left stick all the way forward.

const LAYOUTS := ["standard", "shooter classic", "wheel on L1"]

@export_group("Layout")
@export_enum("standard", "shooter classic", "wheel on L1") var layout := 0:   ## which button does what on a controller. standard: R1 dash, Circle throw, L3 slide. shooter classic: R1 throw, Circle slide, L3 dash. wheel on L1: hold L1 for the weapon wheel, Triangle is the grapple
	set(v):
		layout = clampi(v, 0, LAYOUTS.size() - 1)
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
@export var assist_pull := 2.5           ## how strongly your aim follows an enemy while you move or look. More = it sticks to them (easier, can feel like it aims for you); less = you do the tracking
@export var assist_range := 70.0   ## aim assist only works on enemies within this many metres
## (Each weapon's own aim-assist strength: its WeaponDef; a gun's is in its stats: its Lab section, "aim_assist".)
@export var grapple_assist_mult := 2.0   ## with a controller, the hook finds things this much further from your crosshair (2 = twice as far)

@export_group("Buttons")
@export var hold_time := 0.28            ## seconds you hold Square (heal, with souls rules) or Triangle (weapon wheel) for the hold action
@export_range(0.05, 1.0) var wheel_time_scale := 1.0   ## game speed while the weapon wheel is open (1 = no slow-down: picking a weapon costs real time, so it can't be used as free slow motion in a fight)
@export var auto_sprint_at := 0.92   ## sprint mode on a controller: push the left stick at least this far (and mostly forward) to sprint
@export var steer_flick_pad := 22.0      ## how far (degrees) you flick the right stick as you slash to steer the sword's cut (the mouse has its own setting under Sword)

@export_group("Rumble")
@export var rumble := true   ## the controller vibrates on shots, hits and other moments
@export_range(0.0, 2.0) var rumble_strength := 1.0   ## how strong the vibration is (more = every shot and hit felt harder in your hands; less = a light buzz)

## Pause menu Settings scale these.

var using_pad := false        ## the last thing you touched was a controller (prompts, assist, sword steer)
var device := 0
var wheel_open := false
var wheel_pick := -1          ## weapon under the stick while the wheel is open (-1 = none)
var wheel_page := 0           ## which page of the wheel shows (8 weapons a page)
var assist_target: Node       ## what the aim assist is on (tests, HUD)
var _player: Player
var _boost_t := 0.0
var _use_t := -1.0            ## Square held for (-1 = up)
var _swap_t := -1.0
var _wheel_stick := Vector2.ZERO
var _was_blocked := false     ## a menu (or anything that frees the mouse) was up last physics frame

## Every action a controller drives. weapon_1..4 are gone from the D-pad (it cycles items now).
const JOY_ACTIONS := ["move_left", "move_right", "move_forward", "move_back", "look_left", "look_right",
	"look_up", "look_down", "fire", "aim", "grapple", "jump", "slide", "dash", "melee", "sprint", "lab_toggle",
	"pad_use", "pad_swap", "pad_pause", "pad_mark", "throw", "throwable_next", "throwable_prev",
	"item_next", "item_prev", "wheel_page_next", "wheel_page_prev"]
## Buttons that do something in the game: one pressed to close a menu is let go of before the
## game sees it (Circle backs out of the pause menu; it must not throw a grenade as it closes).
const GAME_BUTTONS := ["fire", "aim", "grapple", "jump", "slide", "dash", "melee", "sprint", "throw",
	"pad_use", "pad_swap", "heal", "reload", "interact", "throwable_next", "throwable_prev", "item_next", "item_prev"]
## Keyboard keys for the new actions (the rest live in the project's input map).
const KEYS := {"throw": KEY_G, "throwable_next": KEY_T, "item_next": KEY_Z}
const SLOTS := 8              ## weapons on one page of the wheel
## Wheel slots: 0 = up, then clockwise every 45°. The four weapons sit where the D-pad had them.
const DEFAULT_WHEEL := [0, -1, 1, -1, 3, -1, 4, -1]   # rifle up, shotgun right, sword down, sniper left (the rail, if carried, takes a free one)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -1000   # before the player reads its buttons (see _physics_process)
	for action: String in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		var k := InputEventKey.new()
		k.physical_keycode = KEYS[action]
		InputMap.action_add_event(action, k)
	# Menus: Cross / A confirms, Circle / B goes back. This Godot ships ui_accept / ui_cancel
	# with keys only, so without these a controller could move through menus but never pick
	# or leave anything.
	for pair: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var found := false
		for e: InputEvent in InputMap.action_get_events(pair[0]):
			found = found or (e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == pair[1])
		if not found:
			InputMap.action_add_event(pair[0], _btn(pair[1]))
	apply_layout()


## The buttons of a layout: action -> events. The wheel's page buttons replace whatever
## those buttons do while the wheel is open (`wheel`).
func bindings(which: int, wheel := false) -> Dictionary:
	var b := {
		"move_left": [_axis(JOY_AXIS_LEFT_X, -1.0)], "move_right": [_axis(JOY_AXIS_LEFT_X, 1.0)],
		"move_forward": [_axis(JOY_AXIS_LEFT_Y, -1.0)], "move_back": [_axis(JOY_AXIS_LEFT_Y, 1.0)],
		"look_left": [_axis(JOY_AXIS_RIGHT_X, -1.0)], "look_right": [_axis(JOY_AXIS_RIGHT_X, 1.0)],
		"look_up": [_axis(JOY_AXIS_RIGHT_Y, -1.0)], "look_down": [_axis(JOY_AXIS_RIGHT_Y, 1.0)],
		"fire": [_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], "aim": [_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)],
		"grapple": [_btn(JOY_BUTTON_LEFT_SHOULDER)],
		"dash": [_btn(JOY_BUTTON_RIGHT_SHOULDER)],
		"jump": [_btn(JOY_BUTTON_A), _btn(JOY_BUTTON_PADDLE1)],
		"throw": [_btn(JOY_BUTTON_B)],
		"slide": [_btn(JOY_BUTTON_LEFT_STICK), _btn(JOY_BUTTON_PADDLE2)],
		"melee": [_btn(JOY_BUTTON_RIGHT_STICK)],
		"pad_use": [_btn(JOY_BUTTON_X)], "pad_swap": [_btn(JOY_BUTTON_Y)],
		"throwable_prev": [_btn(JOY_BUTTON_DPAD_LEFT)], "throwable_next": [_btn(JOY_BUTTON_DPAD_RIGHT)],
		"item_prev": [_btn(JOY_BUTTON_DPAD_UP)], "item_next": [_btn(JOY_BUTTON_DPAD_DOWN)],
		"lab_toggle": [_btn(JOY_BUTTON_TOUCHPAD)],
		"pad_pause": [_btn(JOY_BUTTON_START)], "pad_mark": [_btn(JOY_BUTTON_BACK)],
	}
	if which == 1:     # shooter classic: grenade on R1 like Call of Duty, slide on Circle, dash on L3
		b["throw"] = [_btn(JOY_BUTTON_RIGHT_SHOULDER)]
		b["slide"] = [_btn(JOY_BUTTON_B), _btn(JOY_BUTTON_PADDLE2)]
		b["dash"] = [_btn(JOY_BUTTON_LEFT_STICK)]
	elif which == 2:   # wheel on L1: L1 tap = last weapon / hold = wheel (GTA hands), grapple on Triangle
		b["pad_swap"] = [_btn(JOY_BUTTON_LEFT_SHOULDER)]
		b["grapple"] = [_btn(JOY_BUTTON_Y)]
	if wheel:   # the wheel is open: its page buttons stop doing their usual job
		var flip: Array = [b["fire"][0], b["aim"][0]] if which == 2 else [_btn(JOY_BUTTON_RIGHT_SHOULDER), _btn(JOY_BUTTON_LEFT_SHOULDER)]
		for action: String in b:
			b[action] = (b[action] as Array).filter(func(e: InputEvent) -> bool: return not _same(e, flip[0]) and not _same(e, flip[1]))
		b["wheel_page_next"] = [flip[0]]
		b["wheel_page_prev"] = [flip[1]]
	return b


static func _same(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventJoypadButton and b is InputEventJoypadButton:
		return (a as InputEventJoypadButton).button_index == (b as InputEventJoypadButton).button_index
	if a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		return (a as InputEventJoypadMotion).axis == (b as InputEventJoypadMotion).axis \
			and signf((a as InputEventJoypadMotion).axis_value) == signf((b as InputEventJoypadMotion).axis_value)
	return false


## (Re)bind every gamepad event for the current layout; keyboard and mouse stay as they are.
func apply_layout(wheel := false) -> void:
	var b := bindings(layout, wheel)
	for action: String in JOY_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		var now := InputMap.action_get_events(action).filter(func(e: InputEvent) -> bool: return e is InputEventJoypadButton or e is InputEventJoypadMotion)
		var want: Array = b.get(action, [])
		if now.size() == want.size() and range(now.size()).all(func(i: int) -> bool: return _same(now[i], want[i])):
			continue   # unchanged: touching it would let go of a button you're holding (the wheel's own)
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
	elif event.is_action_pressed("pad_mark") and not Net.is_paused():
		Telemetry.mark("pad")


func _toggle_pause() -> void:
	if Lab.is_open or Lab._console_open or (Pause.in_menu() and not Pause.is_open):
		return
	Pause.set_open(not Pause.is_open)
	get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- every frame

## A menu is up (paused), or something freed the mouse (the Lab, a dialog): the game's
## buttons don't count.
func blocked() -> bool:
	return Net.is_paused() or (Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless")


## Runs before the player each physics frame (priority -1000). The frame a menu closes, every
## game button still held is let go of: the press that closed the menu (Circle = back, Cross =
## confirm) mustn't also throw or jump. Holding it doesn't press it again; you press anew.
func _physics_process(_delta: float) -> void:
	var now := blocked()
	if _was_blocked and not now:
		swallow_buttons()
	_was_blocked = now


func swallow_buttons() -> void:
	for action: String in GAME_BUTTONS:
		if InputMap.has_action(action) and Input.is_action_pressed(action):
			Input.action_release(action)


## Sprint mode on a controller: the left stick pushed (almost) all the way, mostly forward.
func auto_sprint() -> bool:
	if not using_pad:
		return false
	var m := Input.get_vector("move_left", "move_right", "move_forward", "move_back", 0.0)
	return m.length() >= auto_sprint_at and -m.y > absf(m.x)

func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		_bind()
		if _player == null:
			return
	var real := delta / maxf(Engine.time_scale, 0.01)   # look and buttons run on real time (slow-mo, hit-stop)
	if blocked():
		_close_wheel(false)
		_use_t = -1.0
		_swap_t = -1.0
		return
	if _player.controls_locked or _player.stagger_left > 0.0:   # the 3-2-1 or staggered: the stick still looks, the buttons do nothing
		_close_wheel(false)
		_use_t = -1.0
		_swap_t = -1.0
		look(stick(), real)
		return
	_tick_buttons(real)
	if wheel_open:
		_tick_wheel()
	else:
		look(stick(), real)


func _bind() -> void:
	_player = Players.local()
	if _player == null:
		return
	var gun: Gun = _player.gun
	if gun != null:
		gun.fired.connect(func() -> void:
			var w := int(gun.player.arsenal.weapon)
			buzz([0.15, 0.55, 0.7][clampi(w, 0, 2)], [0.0, 0.45, 0.6][clampi(w, 0, 2)], [0.05, 0.12, 0.15][clampi(w, 0, 2)]))
	_player.hurt.connect(func(_a: float) -> void: if not _player.last_hit_soft: buzz(0.4, 0.7, 0.2))
	_player.slammed.connect(func(_f: float) -> void: buzz(0.6, 1.0, 0.25))
	_player.perfect_dodged.connect(func() -> void: buzz(0.8, 0.2, 0.12))
	var hook: Grapple = _player.grapple
	if hook != null:
		hook.attached.connect(func(_d: float) -> void: buzz(0.3, 0.5, 0.1))
	var sw: Sword = _player.sword
	if sw != null:
		sw.slashed.connect(func(_r: HitResult) -> void: buzz(0.5, 0.3, 0.08))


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
	var scale: float = float(p.look_scale())
	var slow := 1.0
	var target := _assist_target() if aim_assist and using_pad else {}
	assist_target = target.get("node")
	if not target.is_empty():
		slow = 1.0 - assist_slowdown * float(target["close"]) * float(target["power"])
	var inv := -1.0 if invert_y else 1.0
	var d := Vector2(deg_to_rad(s.x * yaw_speed), deg_to_rad(s.y * pitch_speed * inv)) * scale * slow * dt
	# Following: while you move or look, close a little of the gap to what's under the assist.
	if not target.is_empty():
		var wish: float = maxf(s.length(), Input.get_vector("move_left", "move_right", "move_forward", "move_back").length())
		var err: Vector2 = target["err"]
		var k := clampf(assist_pull * float(target["close"]) * float(target["power"]) * wish * dt, 0.0, 0.5)
		d += err * k
	if d != Vector2.ZERO:
		p.turn(d.x, d.y)
	return d


## The enemy nearest the crosshair inside the assist cone (in sight): {node, err, close, power} or {}.
func _assist_target() -> Dictionary:
	var gun: Gun = _player.gun
	if gun == null:
		return {}
	var s := gun.stats_of(int(gun.player.arsenal.weapon))   # (the live stats: its Lab section edits these)
	var d := gun.def()
	var power: float = d.assist_power(s) if d != null else (s.aim_assist if s != null else 0.0)   # (each weapon's own file says; a gun's: its stats)
	if power <= 0.0 or (assist_slowdown <= 0.0 and assist_pull <= 0.0):   # (0% in Settings scales both to nothing: off)
		return {}
	var cam: CameraRig = _player.camera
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
	var gun: Gun = _player.gun
	# Square / X: reload or use; held (with a consumable on the belt, e.g. the heal flask) = use it.
	var has_use: bool = _player.items != null and _player.items.current(Item.USE) != null
	if Input.is_action_just_pressed("pad_use") and not Talk.busy():   # (mid-talk it goes on with the talk: Talk)
		_use_t = 0.0
		if not has_use:
			use()
	elif _use_t >= 0.0:
		if Input.is_action_pressed("pad_use"):
			_use_t += dt
			if has_use and _use_t >= hold_time:
				_player.items.use(Item.USE)
				_use_t = -1.0
		else:
			if has_use:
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
				gun.player.arsenal.switch_to(int(gun.player.arsenal.last_weapon))
			_close_wheel(true)
			_swap_t = -1.0
	# D-pad: cycles throwables (left / right) and consumables (up / down): the player's belts.
	for pair: Array in [["throwable_next", Item.THROW, 1], ["throwable_prev", Item.THROW, -1],
			["item_next", Item.USE, 1], ["item_prev", Item.USE, -1]]:
		if Input.is_action_just_pressed(pair[0]) and _player.items != null and not Talk.choosing():   # (answers up: the D-pad picks one)
			_player.items.cycle(pair[1], pair[2])
			buzz(0.15, 0.0, 0.04)


## Square / X: use what's in front of you, else reload.
func use() -> void:
	var it: Interactor = _player.interactor
	if it != null and it.current != null and is_instance_valid(it.current):
		it.current.call("interact", _player)
		return
	var gun: Gun = _player.gun
	if gun != null:
		gun.press_reload()


# ---------------------------------------------------------------- the weapon wheel

## Which weapon sits in each wheel slot (8 a page; -1 = empty). Your own arrangement
## (pause menu > Loadout) if you made one, else DEFAULT_WHEEL; weapons you carry that have no
## slot yet fill the first empty ones, so a new weapon always shows up.
func wheel_slots() -> Array:
	var slots: Array = Settings.get_wheel()
	if slots.is_empty():
		slots = DEFAULT_WHEEL.duplicate()
	var gun: Gun = _player.gun if _player != null and is_instance_valid(_player) else null
	var owned: Array = gun.player.arsenal.loadout() if gun != null else []
	for w: int in owned:
		if not slots.has(w):
			var free := slots.find(-1)
			if free < 0:
				slots.append_array([-1, -1, -1, -1, -1, -1, -1, -1])
				free = slots.find(-1)
			slots[free] = w
	return slots


## How many pages the wheel has right now (pages with nothing you carry don't count).
func wheel_pages() -> int:
	var gun: Gun = _player.gun if _player != null and is_instance_valid(_player) else null
	var owned: Array = gun.player.arsenal.loadout() if gun != null else []
	var slots := wheel_slots()
	var pages := 1
	for i in slots.size():
		if owned.has(slots[i]):
			pages = maxi(pages, i / SLOTS + 1)
	return pages


## The weapon in this slot of the page showing, if you carry it (else -1).
func wheel_weapon(slot: int) -> int:
	var gun: Gun = _player.gun if _player != null and is_instance_valid(_player) else null
	var slots := wheel_slots()
	var i := wheel_page * SLOTS + slot
	if gun == null or i >= slots.size() or not (gun.player.arsenal.loadout() as Array).has(slots[i]):
		return -1
	return slots[i]


func _open_wheel() -> void:
	wheel_open = true
	wheel_pick = -1
	_wheel_stick = Vector2.ZERO
	var gun: Gun = _player.gun
	var slots := wheel_slots()
	var at := slots.find(int(gun.player.arsenal.weapon)) if gun != null else -1
	wheel_page = clampi(at / SLOTS if at >= 0 else 0, 0, wheel_pages() - 1)   # opens on the page you're holding
	for a: String in GAME_BUTTONS:   # whatever the page buttons were doing stops now (not the wheel's own button)
		if a == "pad_swap":
			continue
		if Input.is_action_pressed(a):
			Input.action_release(a)
	apply_layout(true)
	Fx.set_wheel_slow(wheel_time_scale)
	buzz(0.1, 0.0, 0.03)


func _close_wheel(pick: bool) -> void:
	if not wheel_open:
		return
	wheel_open = false
	apply_layout(false)
	Fx.set_wheel_slow(1.0)
	var gun: Gun = _player.gun if _player != null and is_instance_valid(_player) else null
	if pick and wheel_pick >= 0 and gun != null:
		gun.player.arsenal.switch_to(wheel_pick)


## Wheel open: the right stick points at a slot (8 directions), L1 / R1 flip pages
## (L2 / R2 in the wheel-on-L1 layout).
func _tick_wheel() -> void:
	var pages := wheel_pages()
	if pages > 1:
		var flip := int(Input.is_action_just_pressed("wheel_page_next")) - int(Input.is_action_just_pressed("wheel_page_prev"))
		if flip != 0:
			wheel_page = posmod(wheel_page + flip, pages)
			wheel_pick = -1
			_wheel_stick = Vector2.ZERO
			buzz(0.2, 0.0, 0.03)
	var s := Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.0)
	if s.length() > 0.5:
		_wheel_stick = s
		var pick := wheel_weapon(wheel_slot(s))
		if pick != wheel_pick and pick >= 0:
			buzz(0.08, 0.0, 0.02)
		wheel_pick = pick


## The slot a stick direction points at: 0 = up, then clockwise every 45°.
static func wheel_slot(s: Vector2) -> int:
	var a := atan2(s.x, -s.y)   # 0 = up, + = clockwise (screen y is down)
	return posmod(roundi(a / (TAU / SLOTS)), SLOTS)


# ---------------------------------------------------------------- button names

## Is this a PlayStation controller (names: Cross / Circle...) or another (A / B...)?
func is_playstation() -> bool:
	var n := Input.get_joy_name(device).to_lower()
	return n.contains("ps") or n.contains("dualsense") or n.contains("playstation") or n.contains("dualshock")


const PS_NAMES := {JOY_BUTTON_A: "Cross", JOY_BUTTON_B: "Circle", JOY_BUTTON_X: "Square", JOY_BUTTON_Y: "Triangle",
	JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1", JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_START: "Options", JOY_BUTTON_BACK: "Create",
	JOY_BUTTON_TOUCHPAD: "touchpad", JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right"}
const XBOX_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_LEFT_STICK: "LS",
	JOY_BUTTON_RIGHT_STICK: "RS", JOY_BUTTON_START: "Menu", JOY_BUTTON_BACK: "View",
	JOY_BUTTON_TOUCHPAD: "touchpad", JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right"}


## The controller button for an action in a layout ("R1", "Circle"...; Xbox names on other
## pads, or `ps` to force). Paddles aren't named (not every pad has them).
func button_for(action: String, which := -1, ps := -1) -> String:
	var playstation := is_playstation() if ps < 0 else ps == 1
	for e: InputEvent in bindings(layout if which < 0 else which).get(action, []):
		if e is InputEventJoypadButton:
			var bi := (e as InputEventJoypadButton).button_index
			var names: Dictionary = PS_NAMES if playstation else XBOX_NAMES
			if names.has(bi):
				return names[bi]
		elif e is InputEventJoypadMotion:
			var ax := (e as InputEventJoypadMotion).axis
			if ax == JOY_AXIS_TRIGGER_RIGHT:
				return "R2" if playstation else "RT"
			if ax == JOY_AXIS_TRIGGER_LEFT:
				return "L2" if playstation else "LT"
	return ""


## The buttons that flip wheel pages in this layout: [previous, next] ("L1", "R1"...).
func page_buttons() -> Array:
	var b := bindings(layout, true)
	var names := []
	for action: String in ["wheel_page_prev", "wheel_page_next"]:
		var e: InputEvent = b[action][0]
		if e is InputEventJoypadMotion:
			var left := (e as InputEventJoypadMotion).axis == JOY_AXIS_TRIGGER_LEFT
			names.append(("L2" if left else "R2") if is_playstation() else ("LT" if left else "RT"))
		else:
			names.append((PS_NAMES if is_playstation() else XBOX_NAMES)[(e as InputEventJoypadButton).button_index])
	return names


## On-screen name of a pad button for prompts ("square" on PlayStation, "x" elsewhere).
func button_name(action: String) -> String:
	match action:
		"interact":
			return button_for("pad_use").to_lower()
	return action


func _init() -> void:
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Controller"   ## its section in the Lab (F1)
var lab_tab := "Controls"   ## the Lab tab that section sits in
