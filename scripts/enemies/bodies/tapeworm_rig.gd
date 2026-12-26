class_name TapewormRig
extends Node3D
## The Tapeworm's body: its head, and behind it a string of flat segments that go where its head went (it keeps a trail of that, a point every
## quarter of a metre). Waves run down it as it flies; at rest it lies rolled up, its head over the middle. It's cut at a segment (Tapeworm): all
## behind that falls limp, a dead body of its own. The scene has it laid out straight: where a segment lies and how big it is, is read from there.

@export_group("Cutting it")
## A blade cuts it through at once. Anything else has to do this much damage to one place of it first (10 = one pistol shot). Less = guns take it
## apart from afar; more = you have to go up to it with the sword.
@export_range(1.0, 200.0, 1.0) var cut_after := 20.0
## A hit on its body that doesn't cut it through costs it this much of what it would cost on its head: 0 = nothing, only the place takes the
## damage; 1 = shooting anywhere at it kills it as fast.
@export_range(0.0, 1.0, 0.05) var body_feels := 0.15
## Cut shorter than this, metres, it dies. More = a cut in its front half is enough; less = you have to get closer to its head.
@export_range(0.5, 25.0, 0.5) var shortest := 7.0
## How fast the part that's cut off flies on as it falls, as a share of how fast it went. 1 = it slides on a long way, 0 = it drops on the spot.
@export_range(0.0, 1.5, 0.05) var cut_flies_on := 0.55
## The sound of it being cut through.
@export var cut_sound: SoundDef

@export_group("How it moves")
## How high over your path the middle of its body is, metres. More = you run under it, less = it drags over the floor.
@export_range(0.3, 4.0, 0.05) var rides_at := 1.15
## How much higher it lifts its head when it has caught up with you, metres. More = it looks down at you, 0 = it stays as low as it flies.
@export_range(0.0, 2.0, 0.05) var rears_up := 0.45
## How high its head is over the floor while it's rolled up, metres.
@export_range(0.5, 6.0, 0.1) var rests_at := 2.7
## How far the waves that run down it go to each side, metres. More = it snakes, less = a stiff strip.
@export_range(0.0, 1.5, 0.01) var wave := 0.42
## The same up and down, as a share of that. More = it goes like a dolphin, 0 = it only snakes from side to side.
@export_range(0.0, 1.5, 0.05) var wave_up := 0.75
## How long one of those waves is, metres. Less = many small ones, more = one long swing.
@export_range(1.0, 20.0, 0.1) var wave_long := 5.2
## How many of them run past one place in a second. More = it's in a hurry, less = it drifts.
@export_range(0.0, 5.0, 0.05) var wave_fast := 1.1
## How far it rolls over to its flat side and back along its length, degrees. More = you see its broad side from everywhere, 0 = always on its edge.
@export_range(0.0, 90.0, 1.0) var roll := 38.0
## You run round and catch up with its own end: its body bends this far aside for you, metres, so you see where you go. More = more room, 0 = you
## run right inside it and it fills your view. (Cross it and it stays where it is.)
@export_range(0.0, 3.0, 0.05) var makes_room := 1.35
## How far its head shoots out at you in the bite, metres, at the most: it stops at your face. More = you have to stay further away from it.
@export_range(0.0, 6.0, 0.1) var bite_far := 1.7

@export_group("Pose")
## Its hooks spread: 0 = closed to a point, 1 = wide open round its throat.
@export_range(0.0, 1.0) var open := 0.0
## Its head drawn back, its neck in an S: the bite is coming.
@export_range(0.0, 1.0) var draw := 0.0
## Its head shot out at you.
@export_range(0.0, 1.0) var bite := 0.0
## It hangs there, its head down, its hooks spread.
@export_range(0.0, 1.0) var down := 0.0
## Its head thrown back and up by your parry.
@export_range(0.0, 1.0) var thrown := 0.0
## A shudder that runs down all of it.
@export_range(0.0, 1.0) var shudder := 0.0

const STEP := 0.25           # metres between two points of its trail
const KNOWS := 256           # so many points of it
const TOP_SPEED := 9.0       # this fast its waves are as wide as they get
const FACE := 1.25           # its neck comes no nearer to you than this in the bite: its hooks are on you then (metres)
const NECK := 5.0            # so far back (metres) its neck goes along with what its head does

var _f: Fighter
var _body: Node3D
var _segs: Array[MeshInstance3D] = []
var _from := PackedFloat32Array()     # how far behind its head each segment starts, metres (one more: where the last one ends)
var _scale := PackedFloat32Array()
var _long := PackedFloat32Array()     # how long each is as it's made
var _wide := PackedFloat32Array()     # half as wide as each is at its back...
var _widest := 0.0                    # ...and the widest of them
var _hurt := PackedFloat32Array()     # the damage each has taken since it was whole
var _hits: Array[BodyPart] = []       # where your hits land: one for each two segments
var _n := 0                           # segments it still has
var _p := PackedVector3Array()        # where each starts now (world), and the end of the last
var _was := PackedVector3Array()      # ...a tick ago
var _trail := PackedVector3Array()    # where its head was: round and round
var _newest := -1                     # (-1: it has no trail yet)
var _count := 0
var _t := 0.0
var _speed := 0.0
var _neck_was := Vector3.ZERO
var _high := 0.0                      # how high over its feet its neck is now
var _look := Vector3.FORWARD          # the way its head points
var _near := 0.0                      # how much it has eyes for you: 0 = you're far off, 1 = it's right before you
var _aside := 0.0                     # which way it bends for you, to your right or your left, and how much of it (-1..1)
var _reach := 0.0                     # how far its head can shoot out before it has you, metres
var _tick := 0
var _hooks: Array[Node3D] = []
var _hook_rests: Array[Transform3D] = []
var _spread := -1.0

@onready var head: MeshInstance3D = $Head
@onready var stump: MeshInstance3D = $Stump


## (The Lab) What only does something with another setting on.
func lab_needs() -> Dictionary:
	var waves := {"wave": [LabKnobs.SOME]}
	return {"wave_up": waves, "wave_long": waves, "wave_fast": waves}


func _ready() -> void:
	process_physics_priority = 1   # (after its fighter moved)
	_f = Fighter.over(self)
	_body = get_parent() as Node3D
	top_level = true   # (its segments lie where its head was, wherever it is now)
	transform = Transform3D.IDENTITY
	for n in get_children():
		if n is BodyPart:
			_hits.append(n as BodyPart)
		elif String(n.name).begins_with("Seg"):
			var s := n as MeshInstance3D
			_segs.append(s)
			_from.append(s.position.z)
			_scale.append(s.scale.x)
			_wide.append(s.mesh.get_aabb().size.y * 0.5 * s.scale.x)
			_widest = maxf(_widest, _wide[-1])
	_n = _segs.size()
	for i in _n - 1:
		_long.append((_from[i + 1] - _from[i]) / _scale[i])
	_long.append(_segs[-1].mesh.get_aabb().end.z)
	_from.append(_from[-1] + _long[-1] * _scale[-1])
	_hurt.resize(_n)
	_p.resize(_n + 1)
	_was.resize(_n + 1)
	_trail.resize(KNOWS)
	for h in $Head/Crown.get_children():
		_hooks.append(h as Node3D)
		_hook_rests.append((h as Node3D).transform)
	_t = randf() * 20.0
	stump.visible = false
	if _f != null:
		_f.died.connect(_go_limp)


## Rolled up where it is now, its head over the middle: it was only just put there.
func coil_up() -> void:
	var k := _size()
	var at := _body.global_position
	var turned := Basis(Vector3.UP, _body.global_rotation.y)
	_high = rests_at * k
	_count = KNOWS
	_newest = KNOWS - 1
	_look = -turned.z
	var r := 0.9 * k
	var middle := Vector3(-r, 0.0, 0.0)
	var turned_by := 0.0
	for i in KNOWS:   # (from its head back: a spiral, its first turns the higher the nearer to its head)
		var s := i * STEP
		var y := lerpf(rests_at, 0.85, smoothstep(0.0, 9.5 * k, s)) * k
		_trail[KNOWS - 1 - i] = at + turned * (middle + Vector3(cos(turned_by) * r, y, sin(turned_by) * r))
		turned_by += STEP / r
		r += 0.44 * k * STEP / (r * TAU)
	_speed = 0.0
	_neck_was = _trail[_newest]
	_pose_body(0.0)
	_was = _p.duplicate()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if _f != null and _f.situation == &"idle":   # (far off, with nothing to do, it moves less often)
		delta = _f.body.step(delta)
		if delta <= 0.0:
			return
	if _newest < 0:
		coil_up()
	_pose_body(delta)


func _size() -> float:
	return _body.global_basis.get_scale().x


# Where its head was, `s` metres of its way ago.
func _back(from: Vector3, s: float) -> Vector3:
	var last := _trail[_newest]
	var d := from.distance_to(last)
	if s <= d:
		return from.lerp(last, s / maxf(d, 0.0001))
	var u := minf((s - d) / STEP, _count - 2.0)
	var i := int(u)
	return _trail[posmod(_newest - i, KNOWS)].lerp(_trail[posmod(_newest - i - 1, KNOWS)], u - i)


func _leave_trail(at: Vector3) -> void:
	var last := _trail[_newest]
	var d := at.distance_to(last)
	var way := (at - last) / maxf(d, 0.0001)
	while d >= STEP:
		last += way * STEP
		d -= STEP
		_newest = (_newest + 1) % KNOWS
		_trail[_newest] = last
		_count = mini(_count + 1, KNOWS)
		for i: int in [2, 4]:   # (its corners are rounded off behind it)
			var b := posmod(_newest - i, KNOWS)
			_trail[b] = _trail[b].lerp((_trail[posmod(b - 1, KNOWS)] + _trail[(b + 1) % KNOWS]) * 0.5, 0.6)


func _pose_body(delta: float) -> void:
	_t += delta
	var k := _size()
	var rests := _f != null and _f.situation == &"idle" or _f == null
	_high = lerpf(_high, (rests_at if rests else rides_at + rears_up * _near * (1.0 - down)) * k, 1.0 - exp(-2.2 * delta))
	var feet := _body.global_position
	var neck := feet + Vector3.UP * _high
	if delta > 0.0:
		_speed = lerpf(_speed, neck.distance_to(_neck_was) / delta, 1.0 - exp(-8.0 * delta))
	_neck_was = neck
	_leave_trail(neck)
	_look_at_you(neck, k, delta)
	_place_joints(neck, k, delta)
	_place_head(k)
	_place_segments(k)
	_place_hits(k)
	_spread_hooks(delta)


# Its head points the way it goes; near you, at you.
func _look_at_you(neck: Vector3, k: float, delta: float) -> void:
	var way := neck - _back(neck, 1.0 * k)
	way = way.normalized() if way.length() > 0.05 else -_body.global_basis.z.normalized()
	var want := way
	_near = 0.0
	_reach = bite_far * k
	if _f != null and _f.target != null and is_instance_valid(_f.target) and _f.situation != &"idle":
		var to := _f.target.global_position + Vector3.UP * 1.45 - neck
		_near = 1.0 - smoothstep(6.0, 13.0, to.length())
		_reach = clampf(to.length() - FACE * k, 0.0, _reach)
		if _near > 0.0:
			want = way * (1.0 - _near) + to.normalized() * _near
			want = want.normalized() if want.length() > 0.2 else to.normalized()
	var side := want.cross(Vector3.UP).normalized() if absf(want.y) < 0.98 else Vector3.RIGHT
	want = (want + side * sin(_t * 1.7) * 0.16 + Vector3.UP * sin(_t * 1.1 + 2.0) * 0.10).normalized()   # (it never holds its head still: it smells for you)
	if _look.dot(want) < -0.95:
		_look = (_look + side * 0.3).normalized()
	_look = _look.slerp(want, 1.0 - exp(-11.0 * delta)).normalized() if delta > 0.0 else want


# Where each segment starts: on the trail, plus the waves that run down it, plus what its head does, the less the further back.
func _place_joints(neck: Vector3, k: float, delta: float) -> void:
	for i in _n + 1:
		_was[i] = _p[i]
	var off := _look * (bite * _reach / k - draw * 1.0 - thrown * 1.9) + Vector3.UP * (draw * 0.45 + thrown * 0.8 - down * 0.10)
	off += Vector3(sin(_t * 41.0), sin(_t * 37.0 + 1.0), cos(_t * 44.0)) * 0.10 * shudder
	var first := neck + off * k
	var wide := wave * k * lerpf(0.34, 1.0, clampf(_speed / TOP_SPEED, 0.0, 1.0)) * (1.0 - 0.6 * down) * (1.0 + shudder * 1.4)
	var turns := TAU / (wave_long * k)
	var runs := _t * wave_fast * TAU * (1.0 - 0.5 * down)
	_p[0] = first
	var before := neck
	var you := Vector3.INF
	var right := Vector3.ZERO
	if makes_room > 0.0 and _f != null and _f.target is CharacterBody3D:
		var goes := (_f.target as CharacterBody3D).velocity * Vector3(1, 0, 1)
		if goes.length() > 4.0:
			you = _f.target.global_position + Vector3.UP
			right = goes.normalized().cross(Vector3.UP)
	var nearest := 4.0 * k
	var bends := 0.0
	for i in range(1, _n + 1):
		var s := _from[i] * k
		var on := _back(neck, s)
		var way := before - on
		before = on
		var side := Vector3(-way.z, 0.0, way.x)
		side = side.normalized() if side.length() > 0.02 else Vector3.RIGHT
		var grows := minf(s / (4.5 * k), 1.0)
		on += side * wide * grows * sin(s * turns - runs)
		on.y += wide * wave_up * grows * sin(s * turns * 0.61 - runs * 0.8 + 1.3)
		if right != Vector3.ZERO and s > NECK * k and on.distance_to(you) < 4.0 * k:
			var beside := right.dot(on - you)
			var along := smoothstep(0.7, 0.92, sqrt(maxf(1.0 - pow(right.dot(way.normalized()), 2.0), 0.0)))
			if on.distance_to(you) < nearest:
				nearest = on.distance_to(you)
				var to_right := beside > 0.0 if absf(beside) > 0.5 or is_zero_approx(_aside) else _aside > 0.0
				bends = (1.0 if to_right else -1.0) if along > 0.0 else 0.0
			var room := maxf(makes_room * k - beside * signf(_aside), 0.0) * along * (1.0 - smoothstep(1.6 * k, 4.0 * k, on.distance_to(you)))
			on += right * _aside * room
		if s < NECK * k:
			var near := 1.0 - s / (NECK * k)
			on += off * k * near * near
			on += side * k * draw * 0.75 * sin(s / k * 1.9) * near
			on = on.lerp(first - _look * s, 0.75 * maxf(1.0 - s / (1.9 * k), 0.0) * (1.0 - 0.5 * down))
		if down > 0.0 and s < 8.0 * k:   # (its head hangs from the arch of its neck)
			on.y += down * 1.35 * k * sin(PI * s / (8.0 * k))
		var most := (_from[i] - _from[i - 1]) * k * 1.15   # (its head turned right round pulls the next few along: no segment gets much longer than it is)
		var far := on.distance_to(_p[i - 1])
		_p[i] = on if far <= most else _p[i - 1] + (on - _p[i - 1]) * (most / far)
	_aside = lerpf(_aside, bends, 1.0 - exp(-9.0 * delta))


func _place_head(k: float) -> void:
	var way := _look
	if down > 0.0 or thrown > 0.0:
		var flat := Vector3(_look.x, 0.0, _look.z).normalized()
		var hangs := (flat * 0.55 + Vector3.DOWN * 0.85 + flat.cross(Vector3.UP) * 0.22 * sin(_t * 2.3)).normalized()
		way = way.slerp(hangs, down * (1.0 - thrown)).slerp((flat + Vector3.UP * 1.5).normalized(), thrown * 0.8).normalized()
	var up := Vector3.UP if absf(way.y) < 0.97 else _look.cross(Vector3.RIGHT)
	head.transform = Transform3D(Basis.looking_at(way, up).rotated(way, sin(_t * 0.9) * 0.35 + down * 0.5).scaled(Vector3.ONE * k), _p[0])


func _place_segments(k: float) -> void:
	var up := head.basis.y.normalized()
	var rolls := deg_to_rad(roll)
	for i in _n:
		var z := _p[i + 1] - _p[i]
		var long := z.length()
		if long < 0.001:
			continue
		z /= long
		# its edge up: carried on from the segment before it (so it never flips over where it goes straight up or down)
		up = (up - z * up.dot(z)).normalized()
		var upright := Vector3.UP - z * z.y
		up = up.lerp(upright, 0.45 * (1.0 - z.y * z.y)).normalized() if up.dot(upright) > -0.4 else up.rotated(z, 0.5)
		var s := _from[i]
		var turned := up.rotated(z, rolls * minf(s * 0.3, 1.0) * sin(s * 0.8 - _t * 1.5) + shudder * 0.5 * sin(s * 2.1 - _t * 19.0))
		var b := _scale[i] * k * (1.0 if i % 2 == 0 else -1.0)   # (every other one the other way up, so no two beside each other look the same)
		_segs[i].transform = Transform3D(Basis(turned.cross(z) * b, turned * b, z * (long / _long[i])), _p[i])
	if stump.visible:
		var last := _segs[_n - 1].basis.orthonormalized()
		stump.transform = Transform3D(last.scaled_local(Vector3.ONE * _wide[_n - 1] * 1.8 * k), _p[_n])


# Where your hits land: every other one each tick (they're wide enough for what it goes in that time).
func _place_hits(k: float) -> void:
	_tick += 1
	for i in range(_tick % 2 if _speed > 0.1 else 0, _hits.size(), 2 if _speed > 0.1 else 1):
		var a := i * 2
		if a >= _n:
			break
		var b := mini(a + 2, _n)
		var z := (_p[b] - _p[a]).normalized()
		var y := _segs[a].basis.y
		y = (y - z * y.dot(z)).normalized()
		_hits[i].transform = Transform3D(Basis(y.cross(z) * k, y * k, z * k), (_p[a] + _p[b]) * 0.5)


func _spread_hooks(delta: float) -> void:
	var busy := maxf(maxf(open, down * 0.85), shudder * 0.8)
	var want := maxf(busy, 0.13 + 0.10 * sin(_t * 1.9) + (0.12 if _f != null and _f.situation != &"idle" else 0.0))   # (they feel about, open and shut)
	_spread = want if _spread < 0.0 or busy > 0.3 else lerpf(_spread, want, 1.0 - exp(-14.0 * delta))
	for i in _hooks.size():
		var lags := sin(_t * 3.1 + i * 2.4) * 0.07 * (0.4 + _spread)
		_hooks[i].transform = _hook_rests[i] * Transform3D(Basis(Vector3.RIGHT, lerpf(-0.10, 1.75, _spread) + lags), Vector3.ZERO)


# ---------------------------------------------------------------- your hits

## Where its head is (world).
func head_at() -> Vector3:
	return head.global_position - head.global_basis.z * 0.35


## How long it is now, metres (as its scene built it).
func length() -> float:
	return _from[_n]


## How much room it takes over your path, metres: its back with its head lifted, and as far as its waves go up.
func tall() -> float:
	return (rides_at + rears_up + wave * wave_up + _widest) * _size()


## How many segments it still has.
func segments() -> int:
	return _n


## The segment a hit at `at` lands on; -1: its head.
func place_of(at: Vector3) -> int:
	var k := _size()
	var best := head_at().distance_to(at) - 0.45 * k
	var place := -1
	for i in _n:
		var d := Geometry3D.get_closest_point_to_segment(at, _p[i], _p[i + 1]).distance_to(at) - _wide[i] * k * 0.6
		if d < best:
			best = d
			place = i
	return place


## Does this hit on segment `place` cut it through there? (What it does to that place adds up.)
func cuts_through(place: int, hit: HitInfo) -> bool:
	if hit.cut != null and not hit.cut.by_bullet:
		return true
	_hurt[place] += hit.amount
	_segs[place].set_instance_shader_parameter(&"cuts", clampf(_hurt[place] / cut_after, 0.0, 1.0) * 0.6)
	return _hurt[place] >= cut_after


## The health a hit of `amount` on segment `place` costs it, of the `health` it has: cut through, as much of it as it loses of its length.
func costs(cut: bool, place: int, amount: float, health: float) -> float:
	if not cut:
		return amount * body_feels
	if _from[place] <= shortest:
		return health * 2.0 + 1.0
	return health * clampf((_from[_n] - _from[place]) / maxf(_from[_n] - shortest, 0.1), 0.0, 0.98)


## All of it from segment `place` on comes off and falls: a dead body of its own, flying on a little.
func let_go(place: int, hit: HitInfo) -> void:
	place = maxi(place, 1)
	if place >= _n:
		return
	var off := Node3D.new()
	add_child(off)
	var ones: Array[MeshInstance3D] = []
	for i in range(place, _n):
		var m := MeshInstance3D.new()
		m.name = _segs[i].name
		m.mesh = _segs[i].mesh
		m.transform = _segs[i].transform
		off.add_child(m)
		ones.append(m)
		_segs[i].visible = false
	_hang_together(off, null, ones)
	var dead := DeadBody.make(off, _f.feel.kill_look(), Vector3.ZERO, _f.def.wounds)
	off.queue_free()
	var step := maxf(get_physics_process_delta_time(), 0.001)
	if dead != null:
		dead.who = _f.title.to_lower()
		dead.was_alive = _f.get_instance_id()
		dead.sound = _f.feel.death_sound
		dead.shake = _f.feel.death_shake
		for i in dead.pieces.size():
			var j := mini(place + i, _p.size() - 1)
			dead.pieces[i].linear_velocity = ((_p[j] - _was[j]) / step).limit_length(40.0) * cut_flies_on + Vector3.UP * 1.5
		dead.push(dead.first, hit.from_dir.normalized() * 5.0 + Vector3.UP * 2.0, Vector3.ZERO)
		var end := stump.duplicate() as MeshInstance3D
		end.visible = true
		dead.first.add_child(end)
		end.global_transform = Transform3D(_segs[place].global_basis.orthonormalized().rotated(_segs[place].global_basis.y.normalized(), PI).scaled_local(Vector3.ONE * _wide[place] * 1.8 * _size()), _p[place])
		dead.first.extras.append(end)
		dead.bleeds_from(dead.first, Vector3.ZERO, Vector3.FORWARD)
	_f.bleed(_p[place], (_p[place] - _p[place + 1]).normalized(), 34, 9.0, 0.45)
	Sfx.play_def(cut_sound, _p[place])
	_n = place
	_from.resize(_n + 1)
	_p.resize(_n + 1)
	_was.resize(_n + 1)
	for i in _hits.size():
		if i * 2 >= _n:
			_f.parts.erase(_hits[i])
			_hits[i].queue_free()
	_hits.resize(mini(_hits.size(), ceili(_n * 0.5)))
	stump.visible = true
	_place_segments(_size())
	stump.reset_physics_interpolation()


# It died: what's left of it hangs together, piece by piece, as it falls (DeadBodyMaker).
func _go_limp() -> void:
	set_physics_process(false)
	if stump.visible:
		stump.reparent(_segs[_n - 1])
	_hang_together(self, head, _segs.slice(0, _n))


# Each of these gets a shape of its own and hangs on the one before it, the first on `on`.
func _hang_together(under: Node3D, on: MeshInstance3D, ones: Array[MeshInstance3D]) -> void:
	var string := FleshRig.new()
	string.process_mode = Node.PROCESS_MODE_DISABLED
	for i in ones.size():
		var m := ones[i]
		var box := m.mesh.get_aabb()
		var part := BodyPart.new()
		part.shootable = false
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(maxf(box.size.x * 0.7, 0.1), box.size.y * 0.94, box.size.z * 0.90)
		cs.shape = shape
		cs.position = box.get_center()
		part.add_child(cs)
		m.add_child(part)
		var before := on if i == 0 else ones[i - 1]
		if before != null:
			var l := FleshRig.Limb.new()
			l.upper = m
			l.root = before
			string.limbs.append(l)
	under.add_child(string)
