class_name Leprechaun
extends CharacterBody3D
## One of the park's leprechauns: scenes/npc/leprechaun.tscn, placed in the park. LeprechaunPark
## runs the crowd. Its name is the node's: its look comes from it (LeprechaunLook), and what it
## remembers of you is saved under it, so a renamed one has never met you.
## Each has a personality:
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

## What it's up to (state).
const AT_SPOT := "act"           ## doing its thing at its spot
const GO_HOME := "go"            ## on its way back there
const FOLLOW := "follow"         ## after you
const KEEP_AWAY := "keep_away"   ## a shy one, backing off
const GRAB := "grab"             ## on your legs
const POPPED := "popped"         ## hit: gone, back in a moment

const HEART := preload("res://scenes/npc/leprechaun_heart.tscn")
const ACT_POSE := {"picnic": "sit", "fish": "fish", "jig": "dance", "swing": "sit", "nap": "lie", "wander": "stand"}

@export_enum("bold", "shy", "grumpy", "drunk") var kind := "bold"   ## how it treats you
## Where it spends its time (one of the park's Spots). None: it wanders round where you put it.
@export var spot: ParkSpot
## What its body is made of in the game (none, or Lab > World > New Park off: the little round man of its Look).
@export var models: ModelPack

var park: LeprechaunPark
var mind := LeprechaunMind.new()
var home: Dictionary = {}       ## its spot, as ParkSpot.as_spot() gives it
var state := AT_SPOT
var noticed := false
var snub_t := 0.0               ## you said no: it leaves you alone this long
var grab_slot := 0              ## its place in the ring round your legs
var talking := false
var held_on: Node3D             ## whose legs it's on (you, or online on the host a friend's stand-in)
var net_hide_until := 0         ## (online, a friend) you popped it: stays hidden this long (msec) though older updates still show it

var _nav := NavPath.new()   ## the way round benches, trees and the pond (flat distances, like the enemies)
var _bark_cd := randf_range(2.0, 8.0)   ## seconds before it may say something again
var _pop_t := 0.0
var _kick_t := 0.0              ## kicked off: no grabbing for a moment
var _wander_t := 0.0
var _wander_to := Vector3.ZERO
var _seated := false
var _still_t := 0.0             ## how long you've been near and slow (it grabs after a moment)
var _zig := 0.0
var _blocked_t := 0.0

@onready var look: LeprechaunLook = $Look
@onready var _bark: SpeechBubble = $Bark
@onready var _col: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	mind.name = name
	mind.kind = kind
	if Look.new_park and models != null:
		look = WildMan.instead_of(look, models)
	look.build(name)
	_bark.position.y = look.top() + 0.08
	set_physics_process(false)   # (until the park opens: join)


## The park opens: what it remembers of you, and straight to its spot.
func join(in_park: LeprechaunPark, slot: int, remembered: Dictionary) -> void:
	park = in_park
	grab_slot = slot
	mind.from_dict(remembered)
	home = spot.as_spot() if spot != null else {"act": "wander", "pos": global_position, "yaw": global_rotation.y}
	if look is WildMan:
		(look as WildMan).on_swing = home["act"] == "swing"
	sit_down()
	set_physics_process(true)


# ---------------------------------------------------------------- brain

func _physics_process(delta: float) -> void:
	if talking:   # (you're talking to it: it stands and faces you)
		var you := Players.local()
		if you != null and not NetNpcs.copies():
			_face(you.global_position, delta)
		return
	if NetNpcs.copies():   # (online, a friend) the host's game moves it; its lines come from there too
		return
	_bark_cd -= delta
	snub_t -= delta
	_kick_t -= delta
	match state:
		POPPED:
			_pop_t -= delta
			if _pop_t <= 0.0:
				_come_back()
			return
		GRAB:
			_hold_on()
			return
	var grounds := park.grounds
	if grounds.in_pond(global_position):   # in the pond: climbs out the nearest side, giggling
		global_position = grounds.clamp_in(global_position) * Vector3(1, 0, 1) + Vector3.UP * 0.05
		velocity = Vector3.ZERO
		cue.emit(&"giggle")
	var player := park.target_for(global_position)   # (online on the host: friends too)
	if player == null:
		return
	var to := player.global_position - global_position
	to.y = 0.0
	var d := to.length()
	var player_in := grounds.inside(player.global_position)
	var heat := float(park.maybes())   # whole "maybe"s still warm, so 2 maybes stay 2 until one wears off
	if not noticed and player_in and d < park.notice_range and snub_t <= 0.0:
		noticed = true
		heart()
		if mind.kind != "grumpy" or heat >= 1.0:
			say("b_notice", 0.5)
	elif noticed and (not player_in and d > park.lose_range or d > park.lose_range * 1.6):
		noticed = false
	var wants := noticed and snub_t <= 0.0 and _wants(heat)
	if wants and state in [AT_SPOT, GO_HOME]:
		_leave_spot()
		state = FOLLOW
	elif not wants and (state == FOLLOW or state == KEEP_AWAY and not noticed):   # a shy one backing off goes home on its own (_keep_away)
		state = GO_HOME
	if noticed and mind.kind == "shy" and heat < 1.0 and state in [AT_SPOT, GO_HOME] and d < 6.0:
		_leave_spot()
		state = KEEP_AWAY
	match state:
		FOLLOW:
			_follow(player, d, delta, heat, player_in)
		KEEP_AWAY:
			_keep_away(player, d, delta)
		GO_HOME:
			_go_home(delta)
		_:
			_at_spot(delta, d)
	look.head_turn = _head_toward(player) if d < 12.0 else 0.0
	_maybe_idle_bark(d)


## Does it come after you right now? Bold and drunk ones always; a shy one once you've said
## maybe; a grumpy one once you've said it twice.
func _wants(heat: float) -> bool:
	match mind.kind:
		"shy":
			return heat >= 1.0
		"grumpy":
			return heat >= 2.0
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
		target = park.grounds.gate_point(grab_slot)
	if mind.kind == "drunk":
		_zig += delta * 2.3
		target += Vector3(sin(_zig) * 1.2, 0, cos(_zig * 0.7) * 1.2)
	_walk_to(park.grounds.clamp_in(target), _speed(heat), delta)
	# Close, and you're (nearly) standing still: it grabs on after a moment.
	var slow := park.speed_of(player) < park.still_speed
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
		_walk_to(park.grounds.clamp_in(global_position + away * 3.0), park.bold_speed, delta)
	else:
		_stand(delta)
		_face(player.global_position, delta)
		if _bark_cd <= 0.0 and d < 12.0:
			say("b_follow_shy")
	if d > 12.0:
		state = GO_HOME


func _go_home(delta: float) -> void:
	var at: Vector3 = home.get("exit", home["pos"])
	var flat := at - global_position
	flat.y = 0.0
	if flat.length() < 0.45:
		sit_down()
		return
	_walk_to(at, park.bold_speed * 0.7, delta)


## At its spot doing its thing. Wanderers stroll between random spots near home.
func _at_spot(delta: float, d: float) -> void:
	if home["act"] == "wander":
		_wander_t -= delta
		if _wander_t <= 0.0:
			_wander_t = randf_range(4.0, 9.0)
			var r := Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
			_wander_to = park.grounds.clamp_in(home["pos"] + r)
		if global_position.distance_to(_wander_to) > 0.5:
			_walk_to(_wander_to, park.bold_speed * 0.45, delta)
		else:
			_stand(delta)
		return
	look.pose = ACT_POSE[home["act"]]
	look.move_speed = 0.0
	if d > 20.0 and look.pose != "lie":
		look.head_turn = 0.0


## At its spot, doing its thing.
func sit_down() -> void:
	velocity = Vector3.ZERO
	global_position = home["pos"]
	rotation.y = home["yaw"]
	_seated = home["act"] != "wander"
	state = AT_SPOT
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
	state = GRAB
	grab_slot = slot
	set_solid(false)
	look.pose = "grab"
	_still_t = 0.0
	cue.emit(&"giggle")


func _hold_on() -> void:
	var player: Node3D = held_on if is_instance_valid(held_on) else park.player
	if player == null:
		return
	var a := float(grab_slot) * TAU / 6.0 + 0.4
	var off := Vector3(sin(a), 0, cos(a)) * 0.32
	global_position = player.global_position + off
	rotation.y = atan2(off.x, off.z)   # facing in, at your legs


## Kicked off (you jumped or dashed): flung away, giggling, no grabbing for a moment.
func kicked(from: Vector3) -> void:
	state = FOLLOW
	set_solid(true)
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
	if state == GRAB:
		set_solid(true)
		global_position += Vector3(randf_range(-1, 1), 0.05, randf_range(-1, 1))
	state = GO_HOME
	noticed = false
	_still_t = 0.0


## In the way, and there to talk to (E): not while it's on your legs, or popped.
func set_solid(on: bool) -> void:
	_col.disabled = not on
	_in_group("interactables", on)


## Hits land on it (Combat.hittables): not once it's popped.
func set_hittable(on: bool) -> void:
	_in_group("hittable", on)


func _in_group(group: String, on: bool) -> void:
	if on:
		add_to_group(group)
	else:
		remove_from_group(group)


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


## A puff of gold coins; it's gone for a bit, then it comes back at its own spot.
## by: (online, host) the friend whose hit it was (they showed it already).
func pop(by := 0) -> void:
	if state == POPPED or NetNpcs.copies() and not visible:
		return
	if NetNpcs.copies():   # (online, a friend) it pops now on your screen; the host's game takes it
		pop_fx()
		Net.npcs.to_host("p_pop", [park.leps.find(self)])
		return
	if state == GRAB:
		park.let_go(self)
	_leave_spot()
	pop_fx()
	Net.npcs.to_friends("p_popfx", [park.leps.find(self)], by)
	if randf() < 0.6:
		park.last_words(self)
	state = POPPED
	_pop_t = park.pop_time
	visible = false
	set_solid(false)
	set_hittable(false)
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
	global_position = home.get("exit", home["pos"])
	velocity = Vector3.ZERO
	visible = true
	state = GO_HOME
	set_solid(true)
	set_hittable(true)
	Fx.impact(global_position + Vector3.UP * 0.3, Color(0.4, 1.0, 0.5), 1.2)
	cue.emit(&"giggle")


# ---------------------------------------------------------------- talking (E)

func interact_point() -> Vector3:
	return global_position + Vector3.UP * 0.4


func interact_prompt() -> String:
	return "talk to " + mind.name


func interact(_by: Node = null) -> void:
	if talking or Talk.busy() or park.catching or state in [POPPED, GRAB]:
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
func show_line(text: String, time := 0.0) -> void:
	_bark.say(text, time)


## Where its lines show (Talk puts a conversation there too).
func line_label() -> SpeechBubble:
	return _bark


func hide_line() -> void:
	_bark.hide_line()


func _maybe_idle_bark(d: float) -> void:
	if _bark_cd > 0.0 or d > 13.0 or state != AT_SPOT:
		return
	var c := "b_legend"
	var r := randf()
	if r < 0.3:
		c = "chat"   # with a neighbour, if one's close (else the park says a legend line)
	elif r < 0.65:
		c = {"fish": "b_idle_fish", "nap": "b_idle_nap", "picnic": "b_idle_picnic", "jig": "b_idle_jig", "swing": "b_idle_swing"}.get(home["act"], "b_legend")
	say(c)


## A little heart floats up (it noticed you, or you said maybe).
func heart() -> void:
	Net.npcs.to_friends("p_heart", [park.leps.find(self)])
	var h := HEART.instantiate() as Node3D
	h.position.y = look.top() + 0.12
	h.scale = Vector3.ONE * 0.6
	add_child(h)
	var tw := h.create_tween().set_parallel(true)
	tw.tween_property(h, "position:y", h.position.y + 0.5, 1.2)
	tw.tween_property(h, "scale", Vector3.ONE * 1.1, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(h, "scale", Vector3.ONE * 0.01, 0.3)
	tw.chain().tween_callback(h.queue_free)
