class_name GuardSpin
extends RefCounted
## The guard's other look (Sword > Guard > Guard Animation: spin). Raising the guard, the hand turns clockwise and takes
## the blade round with it, lets go, the blade finishes the turn on its own and the hand catches it where the guard holds
## it, across your view, thumb by the blade. Lowering it is the same way backwards. Looks only: the guard is up
## the moment you press, wherever the blade is. The Sword asks it for the pose, your arm for where the hand is.
## Everything in camera space, metres.

var normal := false   ## the hand holds it with the thumb by the blade (else: as Hand Grip says)
var to_normal := false   ## which way it goes: up into the guard (true), or back down the same way

var _turning := false
var _len := 0.2   ## seconds the whole way takes
var _k := 0.0   ## how far along the way it is: 0 = down, 1 = in the guard
var _k_from := 0.0   ## ...and where it was as it last set off
var _down := Transform3D()   ## the two ends of the way
var _up := Transform3D()
var _down_now := Transform3D()   ## ...as they are now (the one it goes to may move)
var _up_now := Transform3D()
var _turn := 0.0   ## how far the blade goes round, clockwise on the way up (radians)
var _was_normal := false   ## how the hand holds it at the lower end
var _let_go := 0.5   ## ...where the hand lets go
var _thumb := Vector3.UP   ## where the thumb pointed as it let go
var _settle := 9.0   ## seconds since it was caught
var _leaned := Quaternion.IDENTITY   ## how far it leans besides that turn, and how far the end it goes to has turned meanwhile, a picture ago
var _moved := Quaternion.IDENTITY
var _regrip := 0.0   ## seconds left of a quick change of grip (the turn was cut short)

const CARRY := 2.5   ## the furthest a wrist takes the blade round before it has to let go (radians)
const CAUGHT := 0.9   ## the hand is closed on it again this far through the turn
const REGRIP := 0.07


func turning() -> bool:
	return _turning


## How far along the way up it is: 0 = down, 1 = in the guard.
func done() -> float:
	return _k


## The hand is off the handle, open.
func loose() -> bool:
	return _turning and _k > _let_go and _k < CAUGHT


## Set off from the pose `from` to `to`. up: into the guard. Half way there already, it turns back on the way it came.
func start(from: Transform3D, to: Transform3D, up: bool, time: float) -> void:
	to_normal = up
	_regrip = 0.0
	_moved = Quaternion.IDENTITY
	if _turning:
		_k_from = _k
		_down = _down_now
		_up = _up_now
		return
	_was_normal = normal and up
	_down = from if up else to
	_up = to if up else from
	_turn = way_round(_down.basis.y, _up.basis.y)
	if _turn > TAU - 0.6:   # (all but there: not a whole round)
		_turn -= TAU
	_len = maxf(time * clampf(_turn / 3.8, 0.4, 1.4), 0.01)
	_let_go = 1.0 if _was_normal and _turn <= CARRY else clampf(minf(_turn * 0.55, CARRY) / maxf(_turn, 0.01), 0.1, 0.6)
	_thumb = Vector3.ZERO
	_leaned = Quaternion.IDENTITY
	_k = 0.0 if up else 1.0
	_k_from = _k
	_down_now = _down
	_up_now = _up
	_turning = true


## Something else takes the blade (a slash, a hit): the turn ends, the hand holds it (as_normal: thumb by the blade).
func stop(as_normal: bool) -> void:
	if normal != as_normal:
		_regrip = REGRIP
	normal = as_normal
	to_normal = as_normal
	_turning = false
	_settle = 9.0


## Where the blade is now, on its way to `to`.
func pose(to: Transform3D, delta: float) -> Transform3D:
	_regrip = maxf(_regrip - delta, 0.0)
	_settle += delta
	if _turning:
		_k = move_toward(_k, 1.0 if to_normal else 0.0, delta / _len)
		# The end it goes to may move meanwhile (you speed up, the guard turns to a hit): it gets there all the same.
		var gone := absf(_k - _k_from) / maxf(absf((1.0 if to_normal else 0.0) - _k_from), 0.001)
		if to_normal:
			_up_now = _on_to(_up, to, gone)
		else:
			_down_now = _on_to(_down, to, gone)
		if _k != (1.0 if to_normal else 0.0):
			return _way(_k, _down_now, _up_now)
		if to_normal:
			_turning = false
			_settle = 0.0
			normal = true
		else:
			normal = _was_normal
			stop(false)
	if _settle > 0.3 or not to_normal:
		return to
	# Caught: its weight carries the hand on a little, then it stands still.
	var push := exp(-16.0 * _settle) * sin(26.0 * _settle)
	return Transform3D(Basis(Vector3.BACK, -0.16 * push) * to.basis, to.origin + Vector3(0.01, -0.03, 0.0) * push)


## From `from` on to `to`, which moves meanwhile, k of it done.
func _on_to(from: Transform3D, to: Transform3D, k: float) -> Transform3D:
	_moved = _same_way(to.basis.orthonormalized() * from.basis.orthonormalized().inverse(), _moved)
	return Transform3D(Basis(Quaternion.IDENTITY.slerpni(_moved, k)) * from.basis, from.origin.lerp(to.origin, k))


## That turn, going round the way it went a picture ago (`was`): about half a turn off, one way there is as short as the other, and it would jump from one to
## the other from picture to picture.
static func _same_way(turn: Basis, was: Quaternion) -> Quaternion:
	var q := turn.orthonormalized().get_rotation_quaternion()
	return -q if q.dot(was) < 0.0 else q


## The way from `down` to `up`, k of it done.
func _way(k: float, down: Transform3D, up: Transform3D) -> Transform3D:
	var whole := Basis(Vector3.BACK, -_turn) * down.basis
	_leaned = _same_way(up.basis * whole.inverse(), _leaned)   # (what the turn alone doesn't give: leaning ahead)
	var rest := Basis(Quaternion.IDENTITY.slerpni(_leaned, smoothstep(0.0, 0.8, k)))
	var free := clampf(inverse_lerp(_let_go, 1.0, k), 0.0, 1.0) if _let_go < 1.0 else 0.0
	return Transform3D((rest * Basis(Vector3.BACK, -_turn * _ease(k)) * down.basis).orthonormalized(),
		down.origin.lerp(up.origin, smoothstep(0.0, 1.0, k)) + Vector3(0.0, 0.05, 0.0) * sin(PI * free))


## Where the hand is, as the HandHold on the handle: `home` is its place there, `blade` the sword as it's drawn,
## `reverse` how you hold it out of the guard. Its thumb side is x.
func hand(home: Transform3D, blade: Transform3D, reverse: bool) -> Transform3D:
	var held := home * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	if not _turning:
		if normal == false and not reverse:
			return home
		var w := _regrip / REGRIP
		return home * Transform3D(Basis(Vector3.UP, PI * (w if normal else 1.0 - w) if reverse else 0.0), Vector3.ZERO)
	var before := held if reverse and not _was_normal else home
	var after := home
	if _k <= _let_go:
		_thumb = (blade.basis * before.basis.x).normalized()
		return before
	if _k >= CAUGHT:
		return after
	if _thumb == Vector3.ZERO:   # (on the way down: where it will take hold again)
		_thumb = (_way(_let_go, _down_now, _up_now).basis * _way(_k, _down_now, _up_now).basis.inverse() * blade.basis * before.basis.x).normalized()
	# Off the handle: it turns back to meet it, a little away from it.
	var f := inverse_lerp(_let_go, CAUGHT, _k)
	var want := (blade.basis * after.basis.x).normalized()
	var way := _toward(_thumb, want, smoothstep(0.0, 1.0, f))
	var grown := blade.basis.y.length()
	var y := (Vector3(0.3, -0.8, 0.5) - way * way.dot(Vector3(0.3, -0.8, 0.5))).normalized()
	var at := Transform3D(Basis(way, y, way.cross(y)).scaled_local(Vector3.ONE * grown),
		blade * home.origin + Vector3(0.05, -0.09, 0.03) * sin(PI * f))
	return blade.affine_inverse() * at


## Leaves as fast as a wrist, then turns at one speed until it's caught.
func _ease(k: float) -> float:
	const A := 0.25
	return (k * k / (2.0 * A) if k < A else k - A * 0.5) / (1.0 - A * 0.5)


## How far round clockwise from one direction to another, as you see them (radians, 0 to a whole round).
static func way_round(from: Vector3, to: Vector3) -> float:
	return fposmod(_clock(to) - _clock(from), TAU)


## The way a direction points on the screen, clockwise from the top (radians).
static func _clock(d: Vector3) -> float:
	return atan2(d.x, d.y)


## From one direction to another, the short way round (opposite ones: over the top of the screen).
static func _toward(a: Vector3, b: Vector3, w: float) -> Vector3:
	if a.dot(b) < -0.98:
		return a.rotated(Vector3.BACK, a.signed_angle_to(b, Vector3.BACK) * w).normalized()
	return a.slerp(b, w).normalized()
