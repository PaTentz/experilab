class_name ShowOfHandsMover
extends FlyMover
## How the SHOW OF HANDS gets about: it hangs in the air by you, however fast you run, and you can run at it. Its two blows are its own flight: the swat goes
## through where you'll be in the air, the slap comes down on you from above. Its middle is the middle of its palm (ShowOfHandsRig moves the hands by it).

signal slapped   ## it came down flat on the floor
signal shown     ## (online: tells the friends' games so)

@export_group("Hanging by you")
## How far from you the middle of its palm hangs, metres, along the floor. More = you see more of it and have further to go to cut it.
@export_range(1.0, 20.0, 0.1) var stand_off := 8.8
## You run at it: it backs off this fast, metres per second. More = harder to reach with the sword; 0 = it lets you come.
@export_range(0.0, 30.0, 0.5) var backs_off := 4.0
## How fast it comes round to where you look (or run), degrees per second. More = you always have it before you; 0 = it stays on the side it's on.
@export_range(0.0, 360.0, 5.0) var comes_round := 110.0
## You run: it keeps out of your way, a bit to the side, where you see it; this is how fast it goes there, degrees per second. More = you have to turn sharper to run up to it;
## 0 = it hangs right before you, and you run through it.
@export_range(0.0, 360.0, 5.0) var steps_aside := 70.0
## How hard it pulls to its place. More = it's glued to you; less = it swings after you like something heavy.
@export_range(0.5, 20.0, 0.5) var pull := 4.5
## It never flies faster than this between its blows, metres per second. Your dash is faster: that leaves it behind for a moment.
@export_range(5.0, 120.0, 1.0) var fastest := 48.0
## The last few hands hang this much of its height (0.6 = six tenths): a small one comes down to you.
@export_range(0.1, 1.0, 0.05) var small_hangs := 0.6
@export_group("The swat")
## Off the floor for longer than this, you get the swat, seconds. More = short hops are safe.
@export_range(0.0, 3.0, 0.05) var air_for := 0.2
## How far from you it draws back for it, metres. More = you see it coming longer.
@export_range(2.0, 25.0, 0.5) var draws_back := 7.5
## How fast it goes through you, metres per second.
@export_range(10.0, 150.0, 1.0) var swat_speed := 55.0
## It comes leaning to one side by up to this many degrees. 0 = always straight up, 90 = it can come lying on its side.
@export_range(0.0, 90.0, 1.0) var leans := 50.0
## This long before the blow it stops following you, seconds. More = easier to get out of the way. (Both blows.)
@export_range(0.0, 1.0, 0.01) var commits := 0.12
## How hard it brakes after it went through, metres per second per second. More = it's back sooner.
@export_range(20.0, 600.0, 5.0) var brakes := 190.0
@export_group("The slap")
## How high over the floor under you it draws up, metres.
@export_range(2.0, 25.0, 0.5) var slaps_from := 8.5
## How fast it comes down, metres per second.
@export_range(5.0, 150.0, 1.0) var slap_speed := 46.0
@export_group("Knocked apart")
## The cloud of hands sinks to this height over the floor, metres: so you can get at it with the sword.
@export_range(0.5, 10.0, 0.1) var sinks_to := 2.2

const ROUND_IT := 16.0   # round something that's between it goes at least this fast (metres per second)
const GIVES_UP := 2.0    # ...this long one way, then the other (seconds)
const LOOK := 0.12       # it looks for walls this often (seconds)
const POINTS_FROM := 3.0 # it points at you from this much higher (metres, at full size)
const TILT := 1.5        # over you it hangs with the middle of all of it, fingers too: this far along them (metres, at full size)
const FRONT := 28.0      # within this many degrees of where you look it's where you see it: it stays there
const ASIDE := Vector2(5.0, 15.0)    # nearer to your way than that it goes aside; as near as this, degrees, you're coming for it: it stays
const AT_IT := Vector2(0.9, 0.985)   # you run at it: that straight (1 = right at its middle). Else it goes along with you

var blow_way := Vector3.FORWARD   ## the way its blow goes, flat (the slap: the way its fingers point)
var roll := 0.0                   ## how far it leans to the side for this one, radians
var big := 1.0                    ## how big it is now, 1 = all its hands (the rig says)
var points := 0.0                 ## it points at you, 0..1: it hangs higher for that, so you see the finger (the rig says)
var stands_on := 0.0              ## its wrist reaches this far down under its middle now, metres (the rig says)
var _swing := -1                  # the swing it got ready for
var _aim := Vector3.ZERO          # where you'll be
var _go := Vector3.ZERO           # the way of the blow
var _landed := false
var _room := 8.0                  # how far from you there is room for it on its side
var _shut := false                # something of the level is between
var _shut_for := 0.0              # ...for so long
var _side := 1.0                  # it tries to get round that this way (-1: the other)
var _look_in := 0.0


## (The Lab) What a flyer has that this one doesn't use.
func lab_leaves_out() -> Array:
	return ["falls_after_attack", "arrive"]


## (Online, for the friends' games: FighterStrings) Which way its blow goes. And what happens to it once: it slaps the floor.
func tells() -> Array:
	return [blow_way.snappedf(0.01), snappedf(roll, 0.01)]


func shows(what: Array) -> void:
	if NetLink.fits(what, [TYPE_VECTOR3, NetLink.NUMBER]) and (what[0] as Vector3).is_finite() and (what[0] as Vector3).length() > 0.1:
		blow_way = (what[0] as Vector3).normalized()
		roll = float(what[1])


func show_it() -> void:
	slapped.emit()


## It works out where you are every tick.
func keep_going(_f: Fighter, _delta: float) -> bool:
	return false


func drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:
	if f.fighting() and f.target is CharacterBody3D:
		_wait_for_you(f)
		_hang(f, delta)
	else:
		super(f, goal, speed, delta)


func hold(f: Fighter, delta: float) -> void:
	if f.is_down():
		_sink(f, delta)
	elif f.move != null and f.target is CharacterBody3D:
		if _swing != f.swing:
			_swing = f.swing
			_get_ready(f)
		if f.move.id == &"slap":
			_slap(f, delta)
		else:
			_swat(f, delta)
	elif f.fighting() and f.brain_on and f.target is CharacterBody3D:
		_wait_for_you(f)
		_hang(f, delta)
	else:
		super(f, delta)


## The swat is for you in the air, the slap for you on the floor: the other one waits.
func _wait_for_you(f: Fighter) -> void:
	var up := f.target is Player and (f.target as Player).state.air_time > air_for
	var other := &"slap" if up else &"swat"
	f.cooling[other] = maxf(float(f.cooling.get(other, 0.0)), 0.05)


# In its place by you: as fast as you go, round to where you look, never faster away from you than it backs off.
func _hang(f: Fighter, delta: float) -> void:
	var you := f.target as CharacterBody3D
	var v := Vector3(you.velocity.x, 0.0, you.velocity.z)
	var out := f.global_position - you.global_position
	out.y = 0.0
	var far := out.length()
	var looks := v.normalized() if v.length() > 4.0 else -Vector3(you.global_basis.z.x, 0.0, you.global_basis.z.z).normalized()
	out = out / far if far > 0.3 else looks
	_look(f, you, out, delta)
	var at := AirPath.over(f, you.global_position + out * _room, height * lerpf(small_hangs, 1.0, big) + POINTS_FROM * points * big, room)
	var on := way.next(f, at, delta)
	var want: Vector3
	if way.detour:   # (something is between)
		want = (on - f.global_position).normalized() * minf(maxf(v.length() * 1.3, ROUND_IT), fastest)
	elif _shut:   # (and nobody knows a way: round you, this way or that, until it sees you)
		want = v + Vector3.UP.cross(out) * _side * ROUND_IT
		want.y = (at.y - f.global_position.y) * pull
	else:
		var off := out.signed_angle_to(looks, Vector3.UP)
		var by := absf(rad_to_deg(off))
		var turns := comes_round * smoothstep(FRONT, FRONT * 2.0, by)
		if v.length() > 4.0:
			turns -= steps_aside * smoothstep(ASIDE.x, ASIDE.y, by) * (1.0 - smoothstep(FRONT * 0.75, FRONT, by))
		var round_ := signf(off) * deg_to_rad(turns) * far
		var near := (_room - far) * pull
		var at_it := smoothstep(AT_IT.x, AT_IT.y, v.normalized().dot(out)) if v.length() > 1.0 else 1.0
		want = v - out * maxf(v.dot(out), 0.0) * at_it + out * minf(near, lerpf(fastest, backs_off, at_it)) + Vector3.UP.cross(out) * round_
		want.y = (at.y - f.global_position.y) * pull + _bob_speed(f)
		want = want.limit_length(fastest)
	f.velocity = f.velocity.move_toward(want, accel * delta)
	_keep_off(f, delta)


# How much room there is on its side of you, and whether something of the level is between (a few times a second).
func _look(f: Fighter, you: Node3D, out: Vector3, delta: float) -> void:
	_look_in -= delta
	if _shut:
		_shut_for += delta
	if _look_in > 0.0:
		return
	_look_in = LOOK
	var eye := you.global_position + Vector3.UP * 1.4
	_shut = not AirPath.Way.clear(f, f.global_position + Vector3.UP * ShowOfHandsRig.MIDDLE, eye)
	if not _shut:
		_shut_for = 0.0
	elif _shut_for > GIVES_UP:   # (no way round on this side: the other one)
		_shut_for = 0.0
		_side = -_side
	var wall := LevelRay.hit(f, f.get_world_3d().direct_space_state, eye, eye + out * (stand_off + berth))
	_room = stand_off if wall.is_empty() else clampf(eye.distance_to(wall["position"]) - berth, 1.5, stand_off)


func _get_ready(f: Fighter) -> void:
	_landed = false
	var side := 1.0 if f.rng.randf() < 0.5 else -1.0
	blow_way = f.flat_to_target()
	roll = 0.0
	if f.move.id != &"slap":
		blow_way = blow_way.rotated(Vector3.UP, side * f.rng.randf_range(0.0, 0.5))
		roll = side * deg_to_rad(leans) * f.rng.randf_range(0.3, 1.0)
	_aim = f.target.global_position


# Drawn back flat, then straight through where you'll be.
func _swat(f: Fighter, delta: float) -> void:
	match f.stage:
		Fighter.Stage.STRIKE:
			f.velocity = _go
		Fighter.Stage.RECOVER:
			f.velocity = f.velocity.move_toward(Vector3.ZERO, brakes * delta)
		_:
			var left := f.time_to_blow()
			var follows := left > commits
			if follows:
				_aim = Foresight.at(f.target, left + draws_back / swat_speed) + Vector3.UP * 0.6
				_aim.y = maxf(_aim.y, _floor_under(f, _aim) + 2.6 * big)
			_go_to(f, _aim - blow_way * (draws_back + (0.0 if follows else 1.5)), follows, delta)
			_go = (_aim - f.global_position).normalized() * swat_speed


# Up over you, then down on you; there it lies until the move is over.
func _slap(f: Fighter, delta: float) -> void:
	match f.stage:
		Fighter.Stage.STRIKE:
			f.velocity = Vector3.ZERO if _landed else Vector3.DOWN * slap_speed
			if f.is_on_floor() and not _landed:
				_landed = true
				_aim.y = f.global_position.y
				slapped.emit()
				shown.emit()
		Fighter.Stage.RECOVER:
			f.velocity = Vector3.UP * clampf((_aim.y + maxf(stands_on - ShowOfHandsRig.MIDDLE, 0.0) - f.global_position.y) * 14.0, 0.0, 14.0) if _landed \
				else f.velocity.move_toward(Vector3.ZERO, brakes * delta)   # (it gets up on its wrist)
		_:
			var left := f.time_to_blow()
			var follows := left > commits
			if follows:
				_aim = Foresight.at(f.target, left + slaps_from / slap_speed)
				_aim.y = maxf(_floor_under(f, _aim), _aim.y - 3.0)   # (over an edge it doesn't go down after you)
			_go_to(f, AirPath.over(f, _aim, slaps_from + (0.0 if follows else 0.8), room) - blow_way * TILT * big, follows, delta)


# Fast to a place that goes along with you (`follows`), or stands still.
func _go_to(f: Fighter, at: Vector3, follows: bool, delta: float) -> void:
	var v := (f.target as CharacterBody3D).velocity if follows else Vector3.ZERO
	var want := (Vector3(v.x, 0.0, v.z) + (at - f.global_position) * pull * 2.0).limit_length(fastest * 1.4)
	f.velocity = f.velocity.move_toward(want, accel * 2.5 * delta)


# A cloud of hands: it stops, and sinks to where you can get at it.
func _sink(f: Fighter, delta: float) -> void:
	var down := _floor_under(f, f.global_position) + sinks_to - f.global_position.y
	f.velocity = f.velocity.move_toward(Vector3.UP * clampf(down * 4.0, -14.0, 6.0), 70.0 * delta)


# The floor under a place (none near: far below).
func _floor_under(f: Fighter, at: Vector3) -> float:
	var hit := LevelRay.hit(f, f.get_world_3d().direct_space_state, at + Vector3.UP * 0.5, at + Vector3.DOWN * 40.0)
	return at.y - 40.0 if hit.is_empty() else float(hit["position"].y)


## Knocked apart it still flies: it never lies on the floor.
func fall(_f: Fighter, _delta: float) -> void:
	pass


func airborne(_f: Fighter) -> bool:
	return false
