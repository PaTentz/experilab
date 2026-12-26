class_name FallenHands
extends Node3D
## The hands cut off a SHOW OF HANDS: they fly off, fall and lie there, a few still twitching. Run through them and you kick them about. After a while
## they sink into the floor. (Not bodies the physics moves: many of them cost next to nothing.) Each SHOW OF HANDS has one of these, and it goes with its last hand.

const EACH := 44           ## of each kind lie around at most: the oldest one goes for a new one
const FALLS := 26.0        ## how fast they fall, metres per second per second
const LIES_AT := 0.09      ## a hand's middle is this high over the floor it lies on (metres)
const FAR_DOWN := 60.0     ## a floor is looked for this far under them (metres)
const SINKS := 1.4         ## seconds it takes one to sink away
const LOOKS_DOWN := 15     ## every so many ticks one that lies looks whether its floor is still there

enum { GONE, FLIES, LIES, GOES }

var lies_for := 20.0       ## seconds one lies there before it sinks away
var farthest := 60.0       ## metres it flies at most: then it's gone
var longest := 6.0         ## seconds it flies at most
var kick := 1.0            ## how hard you kick them, running through
var twitching := 0.15      ## this many of them go on twitching (0.15 = 15 in 100)...
var twitches_for := 7.0    ## ...for about this many seconds

var _many: Array[Swarm] = []
var _next := PackedInt32Array()      # which place of its kind is taken next
var _is := PackedByteArray()
var _at := PackedVector3Array()
var _go := PackedVector3Array()
var _turn: Array[Basis] = []
var _axis := PackedVector3Array()    # it turns over round this, as fast as this is long
var _from := PackedVector3Array()    # where it flew off
var _floor := PackedFloat32Array()   # the floor under it
var _since := PackedFloat32Array()   # when it began to fly, lie or sink (this node's clock)
var _still := PackedFloat32Array()   # it twitches until then
var _looks := PackedColorArray()     # what its paint is told: which hand it looks like, how much it moves, how dark it is
var _t := 0.0
var _here := 0                       # how many there are


## For these kinds of hands: a mesh and what it's made of, each.
static func make(kinds: Array[Mesh], skins: Array[Material]) -> FallenHands:
	var n := FallenHands.new()
	n.name = "FallenHands"
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	n.process_mode = Node.PROCESS_MODE_PAUSABLE
	for k in kinds.size():
		n._many.append(ShowOfHandsRig.flock(n, kinds[k], skins[k], EACH))
	var all := kinds.size() * EACH
	n._next.resize(kinds.size())
	n._is.resize(all)
	n._at.resize(all)
	n._go.resize(all)
	n._turn.resize(all)
	n._axis.resize(all)
	n._from.resize(all)
	n._floor.resize(all)
	n._since.resize(all)
	n._still.resize(all)
	n._looks.resize(all)
	for i in all:
		n._show(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.DOWN * 5000.0))
	Fx.world().add_child(n)
	return n


## One more: from there, that fast.
func throw(kind: int, from: Transform3D, speed: Vector3, tone: float) -> void:
	var i := kind * EACH + _next[kind]
	_next[kind] = (_next[kind] + 1) % EACH
	_here += int(_is[i] == GONE)
	_from[i] = from.origin
	_turn[i] = from.basis.orthonormalized()
	_still[i] = _t + (twitches_for * randf_range(0.5, 1.5) if randf() < twitching else 0.0)
	_looks[i] = Color(randf(), 1.0, tone, 0.0)
	_many[kind].tell(i % EACH, _looks[i])
	_fly(i, from.origin, speed)
	_show(i, from)
	_many[kind].jump(i % EACH)


func _show(i: int, t: Transform3D) -> void:
	@warning_ignore("integer_division")
	_many[i / EACH].put(i % EACH, t)


func _fly(i: int, at: Vector3, speed: Vector3) -> void:
	_is[i] = FLIES
	_since[i] = _t
	_at[i] = at
	_go[i] = speed
	_axis[i] = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * (4.0 + speed.length())
	_floor[i] = _floor_under(at)
	var flat := Vector3(speed.x, 0.0, speed.z)
	if flat.length() > 1.0 and not Combat.level_hit(get_world_3d().direct_space_state, at, at + flat * 0.9).is_empty():   # (a wall in its way: it drops before it)
		_go[i] = Vector3(-flat.x * 0.15, speed.y, -flat.z * 0.15)


func _floor_under(at: Vector3) -> float:
	var hit := Combat.level_hit(get_world_3d().direct_space_state, at + Vector3.UP * 0.6, at + Vector3.DOWN * FAR_DOWN)
	return float(hit["position"].y) + LIES_AT if not hit.is_empty() else -INF


func _physics_process(delta: float) -> void:
	_t += delta
	if _here == 0:
		if _t > 1.0:
			queue_free()
		return
	var you := Players.local() if kick > 0.0 else null
	var fast := you != null and Vector2(you.velocity.x, you.velocity.z).length() > 3.0
	var feet := you.global_position if you != null else Vector3.ZERO
	for i in _is.size():
		match _is[i]:
			FLIES:
				_falls(i, delta)
			LIES:
				if fast and absf(_at[i].y - feet.y) < 0.7 and Vector2(_at[i].x - feet.x, _at[i].z - feet.z).length_squared() < 0.6:
					_fly(i, _at[i] + Vector3.UP * 0.1, (you.velocity * Vector3(1, 0, 1) * randf_range(0.5, 0.9) + Vector3(randf_range(-2, 2), randf_range(2.5, 5.5), randf_range(-2, 2))) * kick)
				elif (Engine.get_physics_frames() + i) % LOOKS_DOWN == 0 and _floor_under(_at[i]) < _at[i].y - 0.15:   # (what it lay on is gone)
					_fly(i, _at[i], Vector3.ZERO)
				elif _t - _since[i] > lies_for:
					_is[i] = GOES
					_since[i] = _t
				elif _still[i] > 0.0 and _t > _still[i]:
					_still[i] = 0.0
					_wriggle(i, 0.0)
			GOES:
				var gone := (_t - _since[i]) / SINKS
				_show(i, Transform3D(_turn[i], _at[i] + Vector3.DOWN * gone * gone * 0.5))
				if gone >= 1.0:
					_out(i)


func _wriggle(i: int, much: float) -> void:
	_looks[i].g = much
	@warning_ignore("integer_division")
	_many[i / EACH].tell(i % EACH, _looks[i])


func _out(i: int) -> void:
	_is[i] = GONE
	_here -= 1
	_show(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.DOWN * 5000.0))


func _falls(i: int, delta: float) -> void:
	var v := _go[i] + Vector3.DOWN * FALLS * delta
	var p := _at[i] + v * delta
	var w := _axis[i]
	if p.y <= _floor[i] and v.y < 0.0:
		_floor[i] = _floor_under(p + Vector3.UP * 0.3)   # (it may have flown on over an edge)
		if p.y <= _floor[i]:
			p.y = _floor[i]
			if v.y > -4.0:
				_lie(i, p)
				return
			v = Vector3(v.x * 0.45, -v.y * 0.28, v.z * 0.45)
			w *= 0.6
	_go[i] = v
	_at[i] = p
	_axis[i] = w
	_turn[i] = (Basis(w.normalized(), w.length() * delta) * _turn[i]).orthonormalized()
	_show(i, Transform3D(_turn[i], p))
	if _t - _since[i] > longest or p.distance_to(_from[i]) > farthest:
		_out(i)


# It comes to lie: on its palm, or on its back, whichever it was nearer to.
func _lie(i: int, at: Vector3) -> void:
	_is[i] = LIES
	_since[i] = _t
	_at[i] = at
	var up := Vector3.UP if _turn[i].y.y > 0.0 else Vector3.DOWN
	var ahead := _turn[i].z - up * _turn[i].z.dot(up)
	ahead = ahead.normalized() if ahead.length() > 0.1 else Vector3.BACK
	_turn[i] = Basis(up.cross(ahead), up, ahead) * Basis(Vector3.RIGHT, -0.10)
	_show(i, Transform3D(_turn[i], at))
	if _still[i] <= _t:
		_still[i] = 0.0
		_wriggle(i, 0.0)
