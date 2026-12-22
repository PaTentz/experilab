class_name GuardSpin
extends RefCounted
## The guard's other look (Sword > Guard > Guard Animation: spin). Raising the guard, the hand turns clockwise and takes
## the blade round with it, lets go, the blade finishes the turn on its own and the hand catches it where the guard holds
## it, across your view, thumb by the blade. Lowering it, the blade goes on round clockwise, back into the hold you had. Looks only: the guard is up
## the moment you press, wherever the blade is. The Sword asks it for the pose, your arm for where the hand is.
## Everything in camera space, metres.

var normal := false   ## the hand holds it with the thumb by the blade (else: as Hand Grip says)
var to_normal := false   ## where the last turn goes: up into the guard (true), or back down

var _t := -1.0   ## seconds into the turn (-1: none)
var _len := 0.2
var _from := Transform3D()
var _turn := 0.0   ## how far the blade goes round, clockwise (radians)
var _was_normal := false   ## how the hand held it as the turn began
var _k := 0.0   ## how far the turn is, 0..1
var _let_go := 0.5   ## ...where the hand lets go
var _thumb := Vector3.UP   ## where the thumb pointed as it let go
var _settle := 9.0   ## seconds since it was caught
var _regrip := 0.0   ## seconds left of a quick change of grip (the turn was cut short)

const CARRY := 2.5   ## the furthest a wrist takes the blade round before it has to let go (radians)
const CAUGHT := 0.9   ## the hand is closed on it again this far through the turn
const REGRIP := 0.07


func turning() -> bool:
	return _t >= 0.0


## The hand is off the handle, open.
func loose() -> bool:
	return _t >= 0.0 and _k > _let_go and _k < CAUGHT


## Start the turn, from the pose `from` to `to`. up: into the guard.
func start(from: Transform3D, to: Transform3D, up: bool, time: float) -> void:
	var off := loose()   # (cut short with the hand off it: it goes for the new hold from there)
	var carried := _turn * _ease(_k) if turning() and not off and _k < CAUGHT else 0.0   # (...or still holding it, its wrist part of the way round)
	_was_normal = normal
	if turning() and _k >= CAUGHT:
		_was_normal = to_normal
		normal = to_normal
	to_normal = up
	_from = from
	_turn = way_round(from.basis.y, to.basis.y)
	if _turn > TAU - 0.6:   # (all but there: not a whole round)
		_turn -= TAU
	_len = maxf(time * clampf(_turn / 3.8, 0.4, 1.4), 0.01)
	if off:
		_let_go = 0.0
	else:
		var wrist := maxf(CARRY - carried, 0.0)
		_let_go = 1.0 if up == normal and _turn <= wrist else clampf(minf(_turn * 0.55, wrist) / maxf(_turn, 0.01), 0.1, 0.6)
		_thumb = Vector3.ZERO
	_t = 0.0
	_k = 0.0
	_regrip = 0.0


## Something else takes the blade (a slash, a hit): the turn ends, the hand holds it (as_normal: thumb by the blade).
func stop(as_normal: bool) -> void:
	if normal != as_normal:
		_regrip = REGRIP
	normal = as_normal
	to_normal = as_normal
	_t = -1.0
	_settle = 9.0


## Where the blade is now, on its way to `to`.
func pose(to: Transform3D, delta: float) -> Transform3D:
	_regrip = maxf(_regrip - delta, 0.0)
	_settle += delta
	if _t >= 0.0:
		_t += delta
		_k = clampf(_t / _len, 0.0, 1.0)
		if _k >= 1.0:
			_t = -1.0
			_settle = 0.0
			normal = to_normal
	if _t < 0.0:
		if _settle > 0.3 or not to_normal:
			return to
		# Caught: its weight carries the hand on a little, then it stands still.
		var push := exp(-16.0 * _settle) * sin(26.0 * _settle)
		return Transform3D(Basis(Vector3.BACK, -0.16 * push) * to.basis, to.origin + Vector3(0.01, -0.03, 0.0) * push)
	var u := _ease(_k)
	var whole := Basis(Vector3.BACK, -_turn) * _from.basis
	var rest := Basis().slerp((to.basis * whole.inverse()).orthonormalized(), smoothstep(0.0, 0.8, _k))   # (what the turn alone doesn't give: leaning ahead)
	var free := clampf(inverse_lerp(_let_go, 1.0, _k), 0.0, 1.0) if _let_go < 1.0 else 0.0
	return Transform3D((rest * Basis(Vector3.BACK, -_turn * u) * _from.basis).orthonormalized(),
		_from.origin.lerp(to.origin, smoothstep(0.0, 1.0, _k)) + Vector3(0.0, 0.05, 0.0) * sin(PI * free))


## Where the hand is, as the HandHold on the handle: `home` is its place there, `blade` the sword as it's drawn,
## `reverse` how you hold it out of the guard. Its thumb side is x.
func hand(home: Transform3D, blade: Transform3D, reverse: bool) -> Transform3D:
	var held := home * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	if _t < 0.0:
		if normal == false and not reverse:
			return home
		var w := _regrip / REGRIP
		return home * Transform3D(Basis(Vector3.UP, PI * (w if normal else 1.0 - w) if reverse else 0.0), Vector3.ZERO)
	var before := held if reverse and not _was_normal else home
	var after := held if reverse and not to_normal else home
	if _k <= _let_go and _let_go > 0.0:
		_thumb = (blade.basis * before.basis.x).normalized()
		return before
	if _k >= CAUGHT:
		return after
	if _thumb == Vector3.ZERO:
		_thumb = (blade.basis * before.basis.x).normalized()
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
