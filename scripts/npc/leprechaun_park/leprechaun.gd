class_name Leprechaun
extends CharacterBody3D
## One of the park's leprechauns (LeprechaunPark makes and runs them). Knee-high, each one
## looks different (LeprechaunLook), and has a personality (LeprechaunMind.kind):
##   bold    notices you and comes straight for you
##   shy     giggles and keeps away... until the park gets worked up (you said maybe)
##   grumpy  stays put and grumbles... until the park gets really worked up
##   drunk   wobbles after you, zig-zagging
## When you're not around it does its thing at its spot (picnic, fishing, a jig in the
## gazebo, the swings, a nap on a bench). Stand still near the ones following you and they
## grab your legs (the park counts them: enough of them and you're caught). Jump or dash to
## kick one off. Talk to one (E): it says something, you answer no or maybe. Hit one with
## anything: it pops into gold coins and comes back a bit later, giggling.

signal cue(sound: StringName)   ## a sound to play here (Sfx)

const ACT_POSE := {"picnic": "sit", "fish": "fish", "jig": "dance", "swing": "sit", "nap": "lie", "wander": "stand"}

var park: Node                  ## LeprechaunPark
var mind := LeprechaunMind.new()
var look: LeprechaunLook
var home: Dictionary = {}       ## its activity spot {act, pos, yaw, exit}
var state := "act"              ## act, go, follow, keep_away, grab, popped
var noticed := false
var snub_t := 0.0               ## you said no: it leaves you alone this long
var grab_slot := 0
var talking := false
var held_on: Node3D             ## whose legs it's on (you, or online on the host a friend's stand-in)
var net_hide_until := 0         ## (online, a friend) you popped it: stays hidden this long (msec) though older updates still show it

var _nav := NavPath.new()   ## the way round benches, trees and the pond (flat distances, like the enemies)
var _bark: Label3D
var _bark_t := 0.0
var _bark_cd := 0.0
var _pop_t := 0.0
var _kick_t := 0.0              ## kicked off: no grabbing for a moment
var _wander_t := 0.0
var _wander_to := Vector3.ZERO
var _seated := false
var _still_t := 0.0             ## how long you've been near and slow (it grabs after a moment)
var _zig := 0.0
var _blocked_t := 0.0
var _col: CollisionShape3D

const HEIGHT := 0.55

static var _heart_mat: StandardMaterial3D
static var _heart_ball: SphereMesh
static var _heart_tip: CylinderMesh


func _ready() -> void:
	add_to_group("leprechauns")
	add_to_group("interactables")
	add_to_group("hittable")   # punches, cuts, slams and blasts land on it (Combat.hittables)
	collision_layer = Layers.SOLID
	collision_mask = Layers.SOLID
	_col = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.2
	cap.height = HEIGHT
	_col.shape = cap
	_col.position.y = HEIGHT * 0.5
	add_child(_col)
	_bark = Label3D.new()
	_bark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bark.fixed_size = true
	_bark.pixel_size = 0.0028
	_bark.font_size = 30
	_bark.outline_size = 10
	_bark.modulate = Color(1, 1, 1)
	_bark.outline_modulate = Color(0.05, 0.25, 0.1, 0.95)
	_bark.width = 520.0
	_bark.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Speech.style(_bark)   # (compact, only within Speech.RANGE)
	_bark.no_depth_test = true
	_bark.visible = false
	add_child(_bark)
	_bark_cd = randf_range(2.0, 8.0)


## Build its body from a seed (the park keeps seeds stable, so it looks the same each visit).
func dress(seed_value: int) -> void:
	look = LeprechaunLook.new()
	look.build(seed_value)
	add_child(look)
	_bark.position.y = look.top() + 0.35


# ---------------------------------------------------------------- brain

func _physics_process(delta: float) -> void:
	if park == null:
		return
	if talking:   # (you're talking to it: it stands and faces you)
		var you := get_tree().get_first_node_in_group("player") as Node3D
		if you != null and not NetNpcs.copies():
			_face(you.global_position, delta)
		return
	if NetNpcs.copies():   # (online, a friend) the host's game moves it; its lines come from there too
		_bark_t -= delta
		if _bark_t <= 0.0 and _bark.visible:
			_bark.visible = false
		return
	_bark_t -= delta
	if _bark_t <= 0.0 and _bark.visible:
		_bark.visible = false
	_bark_cd -= delta
	snub_t -= delta
	_kick_t -= delta
	match state:
		"popped":
			_pop_t -= delta
			if _pop_t <= 0.0:
				_come_back()
			return
		"grab":
			_hold_on(delta)
			return
	if ParkGrounds.in_pond(global_position):   # in the pond: climbs out the nearest side, giggling
		global_position = ParkGrounds.clamp_in(global_position) * Vector3(1, 0, 1) + Vector3.UP * 0.05
		velocity = Vector3.ZERO
		cue.emit(&"giggle")
	var player: Node3D = park.target_for(global_position)   # (online on the host: friends too)
	if player == null:
		return
	var to := player.global_position - global_position
	to.y = 0.0
	var d := to.length()
	var player_in: bool = ParkGrounds.inside(player.global_position)
	var heat := float(park.maybes())   # whole "maybe"s still warm, so 2 maybes stay 2 until one wears off
	if not noticed and player_in and d < park.notice_range and snub_t <= 0.0:
		noticed = true
		_heart()
		if mind.kind != "grumpy" or heat >= 1.0:
			say("b_notice", 0.5)
	elif noticed and (not player_in and d > park.lose_range or d > park.lose_range * 1.6):
		noticed = false
	var wants := noticed and snub_t <= 0.0 and _wants(heat)
	if wants and state in ["act", "go"]:
		_leave_spot()
		state = "follow"
	elif not wants and (state == "follow" or state == "keep_away" and not noticed):   # a shy one backing off goes home on its own (_keep_away)
		state = "go"
	if noticed and mind.kind == "shy" and heat < 1.0 and state in ["act", "go"] and d < 6.0:
		_leave_spot()
		state = "keep_away"
	match state:
		"follow":
			_follow(player, d, delta, heat, player_in)
		"keep_away":
			_keep_away(player, d, delta)
		"go":
			_go_home(delta)
		_:
			_at_spot(delta, d)
	look.head_turn = _head_toward(player) if d < 12.0 else 0.0
	_maybe_idle_bark(d)


## Does it come after you right now? Bold always; shy once you've said maybe; grumpy and
## drunk once the park's properly worked up (drunk wobbles after you anyway, slower).
func _wants(heat: float) -> bool:
	match mind.kind:
		"bold":
			return true
		"shy":
			return heat >= 1.0
		"grumpy":
			return heat >= 2.0
		_:
			return true


func _speed(heat: float) -> float:
	var base := {"bold": park.bold_speed, "shy": park.bold_speed * 0.9, "grumpy": park.bold_speed * 0.75, "drunk": park.bold_speed * 0.7}[mind.kind] as float
	return base * (park.rush_mult if heat >= park.rush_heat else 1.0)


func _follow(player: Node3D, d: float, delta: float, heat: float, player_in: bool) -> void:
	# Each one heads for its own place round your legs, so they surround you.
	var a := float(grab_slot) * 2.39996   # golden angle
	var ring := Vector3(sin(a), 0, cos(a)) * 0.5
	var target := player.global_position + ring
	if not player_in:   # you left the park: they crowd the gate and call after you
		target = ParkGrounds.gate_point(grab_slot)
	if mind.kind == "drunk":
		_zig += delta * 2.3
		target += Vector3(sin(_zig) * 1.2, 0, cos(_zig * 0.7) * 1.2)
	_walk_to(ParkGrounds.clamp_in(target), _speed(heat), delta)
	# Close, and you're (nearly) standing still: it grabs on after a moment.
	var slow: bool = park.speed_of(player) < park.still_speed
	if player_in and d < park.grab_range and slow and _kick_t <= 0.0 and (mind.kind != "shy" or heat >= 2.0):
		_still_t += delta
		if _still_t >= park.grab_delay:
			park.try_grab(self, player)
	else:
		_still_t = maxf(_still_t - delta, 0.0)
	if d < 9.0 and _bark_cd <= 0.0:
		say("b_follow_" + mind.kind)


## Shy and you're near: back off and peek.
func _keep_away(player: Node3D, d: float, delta: float) -> void:
	if d < 7.0:
		var away := global_position - player.global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.1 else Vector3.BACK
		_walk_to(ParkGrounds.clamp_in(global_position + away * 3.0), park.bold_speed, delta)
	else:
		_stand(delta)
		_face(player.global_position, delta)
		if _bark_cd <= 0.0 and d < 12.0:
			say("b_follow_shy")
	if d > 12.0:
		state = "go"


func _go_home(delta: float) -> void:
	var at: Vector3 = home.get("exit", home["pos"])
	var flat := at - global_position
	flat.y = 0.0
	if flat.length() < 0.45:
		_sit_down()
		return
	_walk_to(at, park.bold_speed * 0.7, delta)


## At its spot doing its thing. Wanderers stroll between random spots near home.
func _at_spot(delta: float, d: float) -> void:
	if home["act"] == "wander":
		_wander_t -= delta
		if _wander_t <= 0.0:
			_wander_t = randf_range(4.0, 9.0)
			var r := Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
			_wander_to = ParkGrounds.clamp_in(home["pos"] + r)
		if global_position.distance_to(_wander_to) > 0.5:
			_walk_to(_wander_to, park.bold_speed * 0.45, delta)
		else:
			_stand(delta)
		return
	look.pose = ACT_POSE[home["act"]]
	look.move_speed = 0.0
	if d > 20.0 and look.pose != "lie":
		look.head_turn = 0.0


func _sit_down() -> void:
	velocity = Vector3.ZERO
	global_position = home["pos"]
	rotation.y = home["yaw"]
	_seated = home["act"] != "wander"
	state = "act"
	_wander_t = 0.0
	_wander_to = global_position
	look.pose = ACT_POSE[home["act"]]


## Up from the bench / swing / gazebo floor to the ground beside it.
func _leave_spot() -> void:
	if _seated:
		global_position = home.get("exit", global_position)
		_seated = false
	look.pose = "stand"


func _walk_to(target: Vector3, speed: float, delta: float) -> void:
	var next := _nav.next(self, target, delta) if park.nav_ready() else target
	var dir := next - global_position
	dir.y = 0.0
	var dist := dir.length()
	var want := Vector3.ZERO
	if dist > 0.15:
		want = dir / dist * minf(speed, dist * 6.0)
	velocity.x = move_toward(velocity.x, want.x, 30.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 30.0 * delta)
	_fall(delta)
	# Blocked on a low edge (the gazebo floor, a kerb) while trying to walk: a little hop.
	var got := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if is_on_floor() and want.length() > 0.5 and got < want.length() * 0.25:
		_blocked_t += delta
		if _blocked_t > 0.35:
			_blocked_t = 0.0
			velocity.y = 4.2
	else:
		_blocked_t = 0.0
	move_and_slide()
	var hv := Vector2(velocity.x, velocity.z)
	if hv.length() > 0.3:
		rotation.y = lerp_angle(rotation.y, atan2(-hv.x, -hv.y), 1.0 - exp(-10.0 * delta))
	look.pose = "walk" if hv.length() > 0.3 else "stand"
	look.move_speed = hv.length()


func _stand(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
	_fall(delta)
	move_and_slide()
	look.pose = "stand"
	look.move_speed = 0.0


func _fall(delta: float) -> void:
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= 20.0 * delta


func _face(at: Vector3, delta: float) -> void:
	var to := at - global_position
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-6.0 * delta))


## The head turns toward you (as far as a neck goes), in its own space.
func _head_toward(player: Node3D) -> float:
	var to := player.global_position - global_position
	var yaw := atan2(-to.x, -to.z) - rotation.y
	return clampf(wrapf(yaw, -PI, PI), -1.3, 1.3)


# ---------------------------------------------------------------- grabbing your legs

## The park said yes: it's on your legs now.
func start_grab(slot: int) -> void:
	_leave_spot()
	state = "grab"
	grab_slot = slot
	_col.disabled = true
	look.pose = "grab"
	_still_t = 0.0
	cue.emit(&"giggle")
	_usable(false)   # on your legs: no "talk" prompt (it's busy)


func _hold_on(_delta: float) -> void:
	var player: Node3D = held_on if held_on != null and is_instance_valid(held_on) else park.player
	if player == null:
		return
	var a := float(grab_slot) * TAU / 6.0 + 0.4
	var off := Vector3(sin(a), 0, cos(a)) * 0.32
	global_position = player.global_position + off
	rotation.y = atan2(off.x, off.z)   # facing in, at your legs


## Kicked off (you jumped or dashed): flung away, giggling, no grabbing for a moment.
func kicked(from: Vector3) -> void:
	state = "follow"
	_usable(true)
	_col.disabled = false
	_kick_t = park.kick_time
	_still_t = 0.0
	var away := global_position - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else Vector3.BACK
	global_position += away * 0.3 + Vector3.UP * 0.05
	velocity = away * 6.0 + Vector3.UP * 4.0
	look.pose = "walk"
	if randf() < 0.5:
		say("b_shaken", 0.0, true)


## Let go (you got caught, or left): back to its spot.
func release() -> void:
	held_on = null
	if state == "grab":
		_col.disabled = false
		_usable(true)
		global_position += Vector3(randf_range(-1, 1), 0.05, randf_range(-1, 1))
	state = "go"
	noticed = false
	_still_t = 0.0


# ---------------------------------------------------------------- getting hit

func take_hit(_amount: float, _at: Vector3) -> HitResult:
	pop()
	return HitResult.new()


func take_punch(_amount: float, _at: Vector3) -> HitResult:
	pop()
	return HitResult.new()


func take_hook_punch(_amount: float, _at: Vector3) -> HitResult:
	pop()
	return HitResult.new()


func get_hit_capsule() -> Array:
	var base := global_position
	return [base + Vector3.UP * 0.18, base + Vector3.UP * 0.42, 0.22]


## A puff of gold coins; it's gone for a bit, then pops back somewhere in the park.
## by: (online, host) the friend whose hit it was (they showed it already).
func pop(by := 0) -> void:
	if state == "popped" or NetNpcs.copies() and not visible:
		return
	if NetNpcs.copies():   # (online, a friend) it pops now on your screen; the host's game takes it
		pop_fx()
		Net.npcs.to_host("p_pop", [park.leps.find(self)])
		return
	if state == "grab":
		park.let_go(self)
	_leave_spot()
	var at := global_position + Vector3.UP * 0.3
	pop_fx()
	Net.npcs.to_friends("p_popfx", [park.leps.find(self)], by)
	if randf() < 0.6:
		park.bark_text(at, "b_hit_self", mind)
	state = "popped"
	_pop_t = park.pop_time
	visible = false
	remove_from_group("hittable")   # gone: nothing lands on it, no prompt
	_usable(false)
	_col.disabled = true
	noticed = false
	mind.last = "hit"
	park.on_popped(self)


## The puff of gold coins (and gone from sight).
func pop_fx() -> void:
	if NetNpcs.copies():
		net_hide_until = Time.get_ticks_msec() + 1500
	var at := global_position + Vector3.UP * 0.3
	Fx.confetti(at, Fx.leprechaun_gold, [Color(1.0, 0.82, 0.2), Color(1.0, 0.92, 0.45), Color(0.95, 0.7, 0.1)])
	Fx.impact(at, Color(1.0, 0.85, 0.3), 1.6)
	cue.emit(&"coins")
	visible = false


func _come_back() -> void:
	var spot: Dictionary = park.respawn_spot(self)
	global_position = spot.get("exit", spot["pos"])
	velocity = Vector3.ZERO
	visible = true
	_col.disabled = false
	state = "go"
	add_to_group("hittable")
	_usable(true)
	Fx.impact(global_position + Vector3.UP * 0.3, Color(0.4, 1.0, 0.5), 1.2)
	cue.emit(&"giggle")


# ---------------------------------------------------------------- talking (E)

func interact_point() -> Vector3:
	return global_position + Vector3.UP * 0.4


func interact_prompt() -> String:
	return "talk"


func interact(_by: Node = null) -> void:
	if talking or Talk.busy() or state in ["popped", "grab"]:
		return
	park.talk_to(self)


# ---------------------------------------------------------------- lines over its head

## A bark from a cue (if it's been quiet long enough, or forced). gap: extra quiet after.
func say(cue_name: String, extra_gap := 0.0, force := false) -> void:
	if not force and _bark_cd > 0.0:
		return
	_bark_cd = park.bark_every * randf_range(0.8, 1.4) + extra_gap
	park.bark(self, cue_name, force)


## Show a line (the park fetched it).
func show_line(text: String, time: float) -> void:
	_bark.text = text
	_bark.visible = true
	_bark_t = maxf(time, Speech.read_time(text))   # (long enough to read)


## Where its lines show (Talk puts a conversation there too).
func line_label() -> Label3D:
	return _bark


func hide_line() -> void:
	_bark.visible = false


func _maybe_idle_bark(d: float) -> void:
	if _bark_cd > 0.0 or d > 13.0 or state != "act":
		return
	var c := "b_legend"
	var r := randf()
	if r < 0.3:
		c = "chat"   # with a neighbour, if one's close (else the park says a legend line)
	elif r < 0.65:
		c = {"fish": "b_idle_fish", "nap": "b_idle_nap", "picnic": "b_idle_picnic", "jig": "b_idle_jig", "swing": "b_idle_swing"}.get(home["act"], "b_legend")
	say(c)


## A little heart floats up (it noticed you, or you said maybe).
func _heart() -> void:
	if park != null:
		Net.npcs.to_friends("p_heart", [park.leps.find(self)])
	var h := Node3D.new()
	add_child(h)
	h.position = Vector3(0, look.top() + 0.12, 0)
	_make_heart_parts()
	var mat := _heart_mat
	for side: float in [-1.0, 1.0]:
		var s := MeshInstance3D.new()
		s.mesh = _heart_ball
		s.material_override = mat
		s.position = Vector3(side * 0.045, 0.02, 0)
		h.add_child(s)
	var tip := MeshInstance3D.new()
	tip.mesh = _heart_tip
	tip.material_override = mat
	tip.position = Vector3(0, -0.035, 0)
	tip.rotation.z = PI
	h.add_child(tip)
	h.scale = Vector3.ONE * 0.6
	var tw := h.create_tween().set_parallel(true)
	tw.tween_property(h, "position:y", h.position.y + 0.5, 1.2)
	tw.tween_property(h, "scale", Vector3.ONE * 1.1, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(h, "scale", Vector3.ONE * 0.01, 0.3)
	tw.chain().tween_callback(h.queue_free)


## The heart's parts, made once and shared by all of them.
static func _make_heart_parts() -> void:
	if _heart_mat != null:
		return
	_heart_mat = StandardMaterial3D.new()
	_heart_mat.albedo_color = Color(1.0, 0.35, 0.6)
	_heart_mat.emission_enabled = true
	_heart_mat.emission = Color(1.0, 0.3, 0.55)
	_heart_mat.emission_energy_multiplier = 0.6
	_heart_ball = SphereMesh.new()
	_heart_ball.radius = 0.06
	_heart_ball.height = 0.12
	_heart_tip = CylinderMesh.new()
	_heart_tip.top_radius = 0.0
	_heart_tip.bottom_radius = 0.1
	_heart_tip.height = 0.1


func heart() -> void:
	_heart()


## In or out of the things E can use (not while it's gone or hanging on your legs).
func _usable(on: bool) -> void:
	if on:
		add_to_group("interactables")
	else:
		remove_from_group("interactables")
