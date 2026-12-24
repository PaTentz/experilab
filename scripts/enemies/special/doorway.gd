class_name Doorway
extends Node
## What a fighter that is a door does (docs/boss_kit.md): put it under the fighter, named "Doorway", with a DoorMover and
## a KnockRig. Its move: it knocks from the surface it's about to open in, opens, breathes in so that your way bends to
## it, and its arm sweeps across your way. Run into the open door and it swallows you, bites, and spits you out of
## another one, as fast as you were. Hit the open door with your fist or your blade and it shuts on its own arm.

signal knocked(nth: int)
signal swallowed(who: Node3D, out_of: Transform3D)
signal shut_on_arm

const ARM := &"Arm"     ## the hit shape its move's hit names
const ARM_LAGS := 0.05  ## its forearm goes through you this long after its hand should (seconds): the arm follows its hand, and is drawn before it hits
const FARTHEST := 40.0  ## the other door is never further than this (metres): still the same fight

@export_group("Knocking")
## It chooses where you'll be in this many seconds. Less = it opens right beside you; more = further along your way.
@export_range(0.2, 4.0, 0.05) var ahead := 1.5
## How many times it knocks before it opens.
@export_range(0, 10) var knocks := 3
## Seconds between two knocks.
@export_range(0.05, 2.0, 0.01) var knocks_every := 0.3
## You turned off after its first knock: it knocks on where you're going now instead. Off = it stays where it was.
@export var comes_after := true
@export_group("Its breath")
## How hard the open door draws you in, m/s, when you run (standing still, a quarter of it). You never get slower: it only bends your way. 0 = it doesn't breathe.
@export_range(0.0, 40.0, 0.5) var draws := 5.0
## How far in front of it you feel that, metres.
@export_range(1.0, 60.0, 0.5) var draws_from := 13.0
@export_group("Its arm")
## How far it swings to each side of where you'll be, metres.
@export_range(0.5, 15.0, 0.1) var swings := 4.5
## How high over your feet it comes, metres. Lower = jump it, higher = slide under it.
@export_range(0.1, 3.0, 0.05) var height := 1.3
## Seconds one swing takes.
@export_range(0.05, 3.0, 0.01) var swing_time := 0.42
## How many times it swings before the arm goes back in.
@export_range(0, 6) var swing_count := 2
## Seconds from opening to the first swing...
@export_range(0.0, 3.0, 0.01) var first_swing := 0.22
## ...and from one swing to the next (the door stays open for about 1.8 seconds).
@export_range(0.1, 3.0, 0.01) var swings_every := 0.78
@export_group("Going through")
## You can go through the open door. Off = there's only black, and you bump into it.
@export var swallows := true
## What it bites off you on the way.
@export_range(0.0, 200.0, 1.0, "or_greater") var bite := 10.0
## You come out at least this fast, m/s. Faster than that: exactly as fast as you went in.
@export_range(0.0, 60.0, 0.5) var out_speed := 14.0
## The other door is at least this far away, metres.
@export_range(2.0, 60.0, 0.5) var out_from := 9.0
@export_group("Shutting it")
## Hit by your fist or your blade while it's open, it shuts on its arm and is stuck for this many seconds. 0 = it doesn't.
@export_range(0.0, 15.0, 0.1) var shut_for := 3.2
## What flies when it shuts on its arm. Off (empty) = nothing.
@export var shut_look: BurstLook
@export_group("Sounds")
@export var knock_sound: SoundDef
@export var open_sound: SoundDef
@export var breath_sound: SoundDef
@export var gulp_sound: SoundDef
@export var spit_sound: SoundDef
@export var shut_sound: SoundDef
@export var gone_sound: SoundDef

var _f: Fighter
var _mover: DoorMover
var _rig: KnockRig
var _arm: HitShape
var _bones: Array[CollisionShape3D] = []
var _arm_part: BodyPart                  # (what your shots find of its arm: a shape for each length)
var _knocked := 0
var _in := 0.0             # (seconds since its move began)
var _opened := -1.0        # (seconds since it opened; under 0: it hasn't)
var _side := Vector3.ZERO  # (which way its arm swings: against your way)
var _through := {}         # (who went through: not again for a moment)
var _is_open := false
var _was_down := false
var _tries := 0
var _nth := -1             # (the swing it's on: 0 = the first since it opened)
var _aim := Vector3.ZERO   # (where that one goes through: where you'll be...)
var _high := 0.0           # (...at a height settled as it starts)
var _swings := false       # (it's swinging now, not feeling about: it hurts)


func _ready() -> void:
	_f = get_parent() as Fighter
	_mover = _f.get_node("Mover") as DoorMover
	_rig = _f.find_child("Rig", true, false) as KnockRig
	_arm = _f.get_node("Arm") as HitShape
	for c in _arm.get_children():
		_bones.append(c as CollisionShape3D)
	_arm_part = _rig.get_node("Arm") as BodyPart
	_f.move_started.connect(_on_move)
	_f.hit_taken.connect(_on_hit)
	_f.knocked_down.connect(func(_t: float) -> void: _on_shut())
	_f.move_ended.connect(func(_id: StringName) -> void: _rig.breath = 0.0)
	process_physics_priority = 1


func is_open() -> bool:
	return _is_open


func _on_move(_id: StringName) -> void:
	_in = 0.0
	_tries = 30
	_opened = -1.0
	_knocked = 0
	_nth = -1
	_rig.tip = Vector3.INF
	_f.parry_window.timed_by = _until_it_swings_through
	if not _mover.come(_f, ahead):
		_f.break_off.call_deferred()


# They aren't going to pass it any more: somewhere else, if there's a better place.
func _come_after() -> void:
	if _f.target == null:
		return
	var left := maxf(ahead - _in, 0.3)
	if (Foresight.at(_f.target, left) + Vector3.UP).distance_to(_mover.middle(_f.size)) > _mover.beside_most + 1.0:
		_mover.come(_f, left)


func _physics_process(delta: float) -> void:
	if _f.health == null or _f.health.is_dead:
		return
	if not _mover.here and _f.situation == &"idle" and _tries < 30 and _f.strings == null:   # (the place may still be coming in round it)
		_tries += 1
		_mover.stand_at_home(_f)
		if _mover.here:
			_tries = 30
	if _f.situation == &"home" and _mover.out <= 0.0 and _f.strings == null:   # (you're gone: it's back where it was)
		_f.global_position = _f.home
		_mover.stand_at_home(_f)
	var busy := _f.move != null
	var down := _f.is_down()
	if down and _f.strings != null:   # (a friend's: you came in while it lies open)
		_mover.here = true
	_mover.push(_wanted(busy, down), delta)
	_rig.pinched = move_toward(_rig.pinched, 1.0 if down else 0.0, delta * 9.0)
	if _was_down and not down:
		_rig.reach = 0.0
		_rig.open = 0.0
		Sfx.play_def(gone_sound, _f.global_position, 1.0, _f.voice)
	_was_down = down
	if busy:
		_in += delta
		if _f.stage == Fighter.Stage.TELL:
			while _knocked < knocks and _in >= 0.05 + _knocked * knocks_every:
				_knocked += 1
				if _knocked == 2 and comes_after:
					_come_after()
				_rig.rattle = 1.0
				Sfx.play_def(knock_sound, _f.global_position, 0.8 + 0.12 * _knocked, _f.voice)
				knocked.emit(_knocked)
		elif _opened < 0.0 and _f.stage == Fighter.Stage.STRIKE:
			_opened = 0.0
			Sfx.play_def(open_sound, _f.global_position, 1.0, _f.voice)
			Sfx.play_def(breath_sound, _f.global_position, 1.0, _f.voice)
		if _opened >= 0.0:
			_opened += delta
	_is_open = busy and _opened >= 0.0 and _rig.open > 0.5
	_rig.breath = 1.0 if _is_open and _f.stage == Fighter.Stage.STRIKE and draws > 0.0 else 0.0
	_show_parts(down)
	_swing()
	if _is_open and _f.strings == null:   # (online, a friend's: it draws and takes them, on their screen)
		for p in Players.all():
			if _rig.breath > 0.0:
				_draw(p)
			if swallows:
				_try_swallow(p)
	_put_arm()


func _wanted(busy: bool, down: bool) -> bool:
	if down:
		return true
	if busy:
		return _rig.open > 0.02 or _f.stage != Fighter.Stage.RECOVER
	return _mover.at_home and (_f.situation == &"idle" or _f.situation == &"home")


# Shots find its sky only while that's open, its boards only in front of it.
func _show_parts(down: bool) -> void:
	for p in _f.parts:
		var on := _mover.here and _mover.out > 0.5
		if p.name == &"Stars":
			on = on and _is_open
		elif p == _arm_part:
			on = on and _rig.reach > 0.5 and _rig.joints[0] != Vector3.INF
			if on:
				_place_arm_part()
		else:
			on = on and not down
		for c in p.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).disabled == on:
				(c as CollisionShape3D).disabled = not on
				p.set_shootable(on)


func _place_arm_part() -> void:
	var boxes := _arm_part.box_shapes()
	for i in mini(_arm_part.get_child_count(), KnockRig.LENGTHS + 2):
		var c := _arm_part.get_child(i) as CollisionShape3D
		if c != null:
			c.global_transform = _along(i)
			if i < boxes.size():
				boxes[i].transform = c.transform


# A capsule's place along its arm's length `i`.
func _along(i: int) -> Transform3D:
	var a := _rig.joints[i]
	var b := _rig.joints[i + 1]
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)).scaled(Vector3.ONE * _f.size), (a + b) * 0.5)


# ---------------------------------------------------------------- its breath

func _draw(p: Player) -> void:
	var to := _mover.middle(_f.size) - (p.global_position + Vector3.UP * 0.9)
	var d := to.length()
	if d > draws_from or d < 0.2 or to.dot(_mover.frame.basis.z) < 0.0:   # (beside it or behind it: nothing)
		return
	if LevelRay.blocked(_f, _f.get_world_3d().direct_space_state, p.global_position + Vector3.UP * 0.9, _mover.middle(_f.size) - _mover.frame.basis.z * 0.5):
		return
	var runs := clampf(p.velocity.length() / maxf(p.run_speed, 1.0), 0.25, 1.0)
	p.draw_in(to / d * draws * runs * smoothstep(draws_from, draws_from * 0.45, d))


# ---------------------------------------------------------------- its arm

# Where its hand goes: across where you'll be, against your way.
func _swing() -> void:
	_swings = false
	if _opened < 0.0 or _f.stage != Fighter.Stage.STRIKE or _f.target == null:
		_rig.tip = Vector3.INF
		return
	var n := -1
	for i in swing_count:
		if _opened >= first_swing + i * swings_every - 0.18:
			n = i
	if n < 0:
		_rig.tip = Vector3.INF
		return
	var t := (_opened - first_swing - n * swings_every) / maxf(swing_time, 0.01)
	if t > 1.35:
		_rig.tip = Vector3.INF
		return
	if t < 0.45:   # (it still follows you: then it's thrown)
		var left := maxf((0.5 - t) * swing_time, 0.0)
		if n != _nth:   # (how high it comes is settled as it starts: jump over it or slide under it then)
			if n > 0:
				_f.strike_again(ARM)
			_nth = n
			_high = Foresight.at(_f.target, left).y + height
		_aim = Foresight.at(_f.target, left)
		_aim.y = _high
		var v: Vector3 = (_f.target as CharacterBody3D).velocity if _f.target is CharacterBody3D else Vector3.ZERO
		var across := v.slide(_mover.frame.basis.z)
		if across.length() < 1.5:
			across = _mover.frame.basis.x
		var s := -across.normalized()
		_side = s if n % 2 == 0 else -s
	var far := _rig.far()
	var mid := _mover.middle(_f.size)
	if mid.distance_to(_aim) > far + 3.0:   # (you're nowhere near: it feels about)
		_rig.tip = Vector3.INF
		return
	var at := _aim - _side * swings * (1.0 - 2.0 * smoothstep(0.0, 1.0, t)) + (_aim - mid).normalized() * 0.7   # (its wrist goes through where you are, not its fingertips)
	at = mid + (at - mid).limit_length(far)
	var off := (at - mid).dot(_mover.frame.basis.z)
	if off > -1.0:
		at -= _mover.frame.basis.z * (off + 1.0)
	_rig.tip = at
	_swings = t > 0.05 and t < 1.15   # (only a swing hurts, not the arm feeling about)


# Seconds until the swing it's on, or its next one, goes through where you are (FighterParryWindow asks: its animation only opens the door).
func _until_it_swings_through() -> float:
	if swing_count < 1:
		return INF
	var opens_in := _f.time_to(_f.timeline(_f.move.id).winds_until) if _opened < 0.0 else -_opened
	return opens_in + first_swing + maxi(_nth, 0) * swings_every + swing_time * 0.5 + ARM_LAGS


# Are they going for the open door? (Its arm lets them: what's in there bites.)
func _diving(who: CharacterBody3D) -> bool:
	if who == null or not swallows or not _is_open:
		return false
	var to := _mover.middle(_f.size) - (who.global_position + Vector3.UP * 0.9)
	return to.length() < 9.0 and who.velocity.length() > 5.0 and who.velocity.angle_to(to) < 0.35


# Its arm as far as hits go: a capsule along each of its last lengths.
func _put_arm() -> void:
	var on := _swings and _rig.reach > 0.6 and _rig.joints[0] != Vector3.INF and not _f.is_down() and not _diving(_f.target as CharacterBody3D)
	if not on:
		_arm.global_position = _f.global_position
	else:
		_arm.global_position = _rig.joints[5]
	for i in _bones.size():
		var c := _bones[i]
		c.disabled = not on
		if on:
			c.global_transform = _along(i + 3)


# ---------------------------------------------------------------- shutting it

func _on_hit(hit: HitInfo, _r: HitResult) -> void:
	if shut_for > 0.0 and _is_open and _f.strings == null and not hit.soft and hit.has("melee") and not _f.health.is_dead:
		_f.fall_open.call_deferred(shut_for)


func _on_shut() -> void:
	_rig.breath = 0.0
	_rig.rattle = 1.0
	_is_open = false
	_opened = -1.0
	_rig.tip = Vector3.INF
	Sfx.play_def(shut_sound, _f.global_position, 1.0, _f.voice)
	if shut_look != null:
		Fx.kill_burst(_mover.middle(_f.size) - _mover.frame.basis.z * 0.3 - _mover.frame.basis.x * 0.7, Color(0.5, 0.45, 0.6), shut_look)
	shut_on_arm.emit()


# ---------------------------------------------------------------- going through

func _try_swallow(p: Player) -> void:
	if float(_through.get(p, -10.0)) > Fx.now() - 1.2 or p.health <= 0.0 or p.controls_locked:
		return
	var k := _f.size
	var inv := _mover.frame.affine_inverse()
	for h: float in [0.15, 0.9, 1.6]:
		var l := inv * (p.global_position + Vector3.UP * h)
		if absf(l.x) < 0.95 * k and l.y > -0.2 and l.y < 3.1 * k and l.z > -0.75 and l.z < 1.2:
			_swallow(p)
			return


func _swallow(p: Player) -> void:
	_through[p] = Fx.now()
	var went := p.velocity
	var fast := maxf(went.length(), out_speed)
	Sfx.play_def(gulp_sound, _f.global_position, 1.0, _f.voice)
	_rig.rattle = 1.0
	var to := _way_out(p)
	if bite > 0.0:
		var h := HitInfo.make(bite * Fighter.damage_scale, _mover.frame.basis.z, "%s swallows you" % _f.title.to_lower(), HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE)
		h.at = p.global_position + Vector3.UP
		h.by = _f
		p.receive_hit(h)
		if p.health <= 0.0:
			return
	var same := to.is_empty()
	var out: Transform3D = _mover.frame if same else to["frame"]
	var n := -out.basis.z
	var v := n * fast
	if absf(n.y) < 0.5:
		v = n * fast + Vector3.UP * 2.0
		v = v.normalized() * fast
	# You keep looking the way you went, turned as much as your way was.
	var flat_in := Vector3(went.x, 0.0, went.z)
	var flat_out := Vector3(v.x, 0.0, v.z)
	if flat_out.length() > 1.0:
		if flat_in.length() > 2.0:
			p.rotate_y(flat_in.signed_angle_to(flat_out, Vector3.UP))
		else:
			p.rotate_y((-p.global_basis.z).signed_angle_to(flat_out, Vector3.UP))
	var k := _f.size
	var at := out.origin + out.basis.y * (0.1 if absf(n.y) < 0.5 else DoorMover.MIDDLE * k) + n * 0.9
	if n.y < -0.5:   # (out of a ceiling: your head first)
		at += Vector3.DOWN * 1.8
	p.grapple.release()
	p.global_position = at
	p.launch(v)
	p.keep_thrown(0.35)
	p.refresh_air()
	p.reset_physics_interpolation()
	p.camera.add_trauma(0.35)
	if not same:
		_other_door(out)
	Sfx.play_def(spit_sound, at, 1.0, _f.voice)
	swallowed.emit(p, out)


# Another surface you can fly out of: room in front of it, something under you, best with your way going on.
func _way_out(p: Player) -> Dictionary:
	var space := _f.get_world_3d().direct_space_state
	var mine := _mover.middle(_f.size)
	var v := p.velocity
	var go := Vector3(v.x, 0.0, v.z)
	go = go.normalized() if go.length() > 0.5 else -p.global_basis.z
	var froms: Array[Vector3] = [mine - _mover.frame.basis.z * 2.5]
	var up := LevelRay.hit(_f, space, froms[0], froms[0] + Vector3.UP * 7.0)
	froms.append(froms[0] + Vector3.UP * (5.0 if up.is_empty() else maxf((up["position"] as Vector3).y - froms[0].y - 2.0, 0.0)))
	var best := {}
	var least := INF
	for from in froms:
		for i in 20:
			var r := go.rotated(Vector3.UP, TAU * i / 20.0)
			var hit := LevelRay.hit(_f, space, from, from + r * 60.0)
			if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.4:
				continue
			var at := DoorMover.frame_on(_f, space, hit, go, _f.size)
			if at.is_empty():
				continue
			var fr: Transform3D = at["frame"]
			var mid := fr.origin + fr.basis.y * DoorMover.MIDDLE * _f.size
			var n := -fr.basis.z
			var d := mid.distance_to(mine)
			if d < out_from or d > FARTHEST or LevelRay.blocked(_f, space, mid + n, mid + n * 12.0):
				continue
			if not LevelRay.blocked(_f, space, mid + n * 7.0, mid + n * 7.0 + Vector3.DOWN * 25.0):   # (nothing to land on)
				continue
			var worth := absf(d - 22.0) * 0.4 - n.dot(go) * 6.0
			if worth < least:
				least = worth
				best = at
	return best


# The door you come out of: there for a moment, then it's only wall again.
func _other_door(at: Transform3D) -> void:
	var body := (BackgroundReader.here(_f.get_node("Body").scene_file_path) as PackedScene).instantiate() as Node3D
	var r := body.get_node("Rig") as KnockRig
	r.frame = Transform3D(at.basis.scaled(Vector3.ONE * _f.size), at.origin)
	r.out = 1.0
	r.open = 1.0
	r.dust = false
	for n in body.find_children("*", "Area3D", true, false):   # (only to look at)
		n.free()
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Fx.world().add_child(body)
	var tw := body.create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(r, "open", 0.0, 0.22).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: Sfx.play_def(gone_sound, at.origin, 0.8, 1.1))
	tw.tween_property(r, "out", 0.0, 0.35).set_delay(0.25)
	tw.tween_callback(body.queue_free)


## Settings of its own inside it (Fighter.lab_parts).
func lab_parts() -> Array:
	return Fighter.burst_parts(shut_look, "shut look", "shut look sparks")
