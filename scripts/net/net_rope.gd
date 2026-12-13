class_name NetRope
extends Node
## Online, the rope between friends (Net.rope). Your hook catches a friend (FriendRopeBody);
## your grapple decides what it does (Grapple.friend_mode). Two of those move YOU and need
## nothing from them: they're your anchor (swing or zip to them) or they tow you. The other
## three move THEM, so their game does it: you catch them (in the air), yank them (both on the
## ground: a hop, then they fly to you) or drag them (down in a fight: along the ground).
## You tell their game with an event ("rope" [what, who, ...]); it pulls them toward where it
## draws you, until you let go, they reach you, or they jump or dash to break free (then their
## game tells yours to let go). Dash while one hangs on your rope: you fling them.
## Only their own game ever moves them: nothing here pushes someone else's body.

const GRACE := 0.6   ## seconds a pull holds without seeing the puller's rope in their updates (those come late)

var hauler := 0             ## the friend pulling you in on their rope right now (peer id), 0 = none
var kind := ""              ## catch / yank / drag
var pulled := 0             ## (tests) times a friend's rope pulled you
var broke_free := 0         ## (tests) times you broke free
var flung := 0              ## (tests) times a friend flung you
var hauls := 0              ## (tests) times your rope pulled a friend in
var cuts_seen := 0          ## (tests) times a friend broke free of your rope
var _speed := 16.0          ## the puller's numbers (their Lab), sent with the pull
var _drag_speed := 6.0
var _arrive := 1.8
var _t := 0.0               ## seconds on this pull
var _max_t := 3.0
var _no_rope_t := 0.0       ## seconds their updates haven't shown a rope

var _ui: CanvasLayer
var _label: Label


func _ready() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 79
	add_child(_ui)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_CENTER)
	_label.position = Vector2(-320, 140)
	_label.custom_minimum_size = Vector2(640, 0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_label.add_theme_constant_override("outline_size", 6)
	_label.visible = false
	_ui.add_child(_label)


# ---------------------------------------------------------------- your rope on a friend

## Your rope caught `peer` and pulls them in (`how`: catch / yank / drag). Your Lab's numbers go along.
func start_haul(peer: int, how: String) -> void:
	var g := _grapple()
	if g == null:
		return
	hauls += 1
	Net.send_event("rope", ["pull", peer, how, g.friend_pull_speed, g.friend_yank_hop, g.friend_drag_speed, g.friend_arrive, g.friend_haul_time])


## Your rope let go of `peer`.
func stop_haul(peer: int) -> void:
	Net.send_event("rope", ["free", peer])


## Throw `peer` off your rope with velocity `v`.
func fling(peer: int, v: Vector3) -> void:
	Net.send_event("rope", ["fling", peer, v])


# ---------------------------------------------------------------- a friend's rope on you

## A friend's rope is pulling you in right now (and you're up: down, see tick()).
func pulls_you() -> bool:
	return hauler != 0 and _puller() != null


## You jumped or dashed out of it: their game lets go.
func cut() -> void:
	if hauler == 0:
		return
	broke_free += 1
	Net.send_event("rope", ["cut", hauler])
	_clear()


## Your flat speed this frame on their rope (Player calls it; it sets your up-down speed itself).
func pull(p: Player, delta: float, _wish: Vector3) -> Vector3:
	var r := _puller()
	var to := r.global_position + Vector3.UP * 0.5 - p.global_position
	var want := to.normalized() * _speed if to.length() > 0.01 else Vector3.ZERO
	var v := p.velocity.move_toward(want, _speed * 4.0 * delta)   # (a quarter second to full speed: a tug, not a teleport)
	p.velocity.y = v.y
	return Vector3(v.x, 0.0, v.z)


## A rope event from friend `whose`: [what, who, ...]. Only the one it's about does anything.
func on_event(whose: int, args: Array) -> void:
	if args.size() < 2 or not args[0] is String or not args[1] is int:
		return
	for i in range(2, args.size()):   # (only plain values come in a rope event)
		if not (args[i] is String or args[i] is float or args[i] is int or args[i] is Vector3):
			return
	if args[0] == "pull" and (args.size() < 8 or not args[2] is String or args.slice(3, 8).any(func(x: Variant) -> bool: return not (x is float or x is int))):
		return
	var what: String = args[0]
	if what == "cut":   # (they broke free of YOUR rope)
		var g := _grapple()
		if args[1] == Net.my_id() and g != null and g.hooked_friend() != null and g.hooked_friend().peer_id == whose:
			cuts_seen += 1
			g.release()
		return
	if args[1] != Net.my_id():
		return
	var p := Players.local()
	if p == null:
		return
	match what:
		"pull":
			hauler = whose
			kind = args[2]
			_speed = clampf(float(args[3]), 1.0, 60.0)
			_drag_speed = clampf(float(args[5]), 0.5, 30.0)
			_arrive = clampf(float(args[6]), 0.5, 10.0)
			_max_t = clampf(float(args[7]), 0.5, 10.0) + 0.5
			_t = 0.0
			_no_rope_t = 0.0
			pulled += 1
			p.grapple.release()   # (on your own rope: theirs wins)
			if kind == "yank" and not Net.down.down:
				p.launch(Vector3(p.velocity.x, clampf(float(args[4]), 0.0, 30.0), p.velocity.z))   # off your feet
			p.camera.add_trauma(0.2)
		"free":
			if whose == hauler:
				_clear()
		"fling":
			if args.size() < 3 or not args[2] is Vector3 or not (args[2] as Vector3).is_finite():
				return
			_clear()
			if not Net.down.down:
				flung += 1
				p.launch((args[2] as Vector3).limit_length(60.0))
				p.camera.add_trauma(0.35)
				p.camera.punch_fov(8.0)


## Each frame (Net): lets go when it should; drags you while you're down (your body doesn't
## move itself then); shows who has you.
func tick() -> void:
	var p := Players.local()
	if hauler == 0 or p == null:
		_label.visible = false
		return
	var r := _puller()
	var delta := get_process_delta_time()
	_t += delta
	_no_rope_t = 0.0 if r != null and r.rope_point != null else _no_rope_t + delta
	if r == null or _t > _max_t or _no_rope_t > GRACE \
			or r.global_position.distance_to(p.global_position) <= _arrive * 0.8:
		_clear()
		return
	if p.crawling and p.process_mode != Node.PROCESS_MODE_DISABLED:   # down: dragged along the ground (a parked body - paused online, or out - is out of the physics world: no drag, it would only error)
		var to := r.global_position - p.global_position
		to.y = 0.0
		p.velocity = Vector3(to.normalized().x * _drag_speed, -4.0, to.normalized().z * _drag_speed) if to.length() > 0.01 else Vector3.ZERO
		p.move_and_slide()
	_label.text = ("%s is dragging you" % r.shown_name) if Net.down.down \
		else ("%s has you on a rope  -  jump or dash to break free" % r.shown_name)
	_label.visible = true


func _clear() -> void:
	hauler = 0
	kind = ""
	_label.visible = false


func _puller() -> RemotePlayer:
	var r: Variant = Net.remotes.get(hauler)
	return r if r != null and is_instance_valid(r) and (r as RemotePlayer).visible else null


func _grapple() -> Grapple:
	var p := Players.local()
	return p.grapple if p != null else null
