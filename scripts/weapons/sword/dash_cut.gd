class_name DashCut
extends RefCounted
## What is special about a slash done in a dash (SwordSwing.dash): until the dash ends its swing waits (`drawn`).
## Two ways (Dash Slash Style): the blade goes through with you, sweeping across your view and cutting each enemy as you
## reach it, time slowing for a group, then a flick that throws the blood off; or it is held back till the dash ends and
## everything your path went through is cut at once.

const SLOW_AHEAD := 3.5         ## metres before the first one that time slows
const SLOW_AFTER := 0.18        ## real seconds it stays slow after the last one
const FLICK_TIME := 0.07        ## game seconds the flick takes
const LONGEST := 0.3            ## game seconds the blade waits at most, however long the dash
const BLOOD: Array[Color] = [Color(0.5, 0.01, 0.03), Color(0.25, 0.0, 0.02)]   ## what's on the blade if a body brings no colours of its own

var from := Vector3.ZERO        ## where your path starts (your eye)
var through := false            ## the blade goes through with you
var drawn := false              ## the dash is still on: the blade hasn't come free
var slow := false               ## its slow motion is on
var together: BladeCut.Together ## what it killed in slow motion, waiting to come apart

var _sword: Sword
var _across := 0.0              ## how far across the blade is (0..1)
var _length := 0.15             ## game seconds the dash still had when you clicked
var _biting := 0.0              ## the blade catching in a body: it lags, then tears free
var _froze := false             ## its one freeze is done
var _gave_back := false         ## it already gave the dash back (Dash Back On Kill)
var _blood: Array[Color] = []   ## the colours of what it cut
var _last_cut := 0.0            ## real time it last cut something


func _init(sword: Sword) -> void:
	_sword = sword
	var dash := sword.player.dash
	from = sword.player.camera.global_position
	drawn = sword.player.is_dashing()
	through = sword.st.dash_style == BladeStats.DashStyle.THROUGH
	_length = maxf(dash.time_left(), 0.02)


## A tick while the dash is still on: your path cuts. False: the blade is free, the swing goes on by itself.
func wait(delta: float) -> bool:
	if not drawn:
		return false
	return _go_through(delta) if through else _hold_back()


func _go_through(delta: float) -> bool:
	_biting -= delta
	_across = move_toward(_across, clampf(_sword.since_swing / _length, 0.0, 1.0), delta / _length * (0.25 if _biting > 0.0 else 3.0))
	if _dash_on() and not _slowed_enough():
		_sword.hits.sweep()
		return true
	drawn = false
	if _sword.swing.hits > 0:
		_jolt()
	end_slow()
	freeze()
	return false


func _hold_back() -> bool:
	if _dash_on():
		if _sword.st.dash_cuts_each:
			_sword.hits.sweep()   # (cuts each body as your path passes it)
		return true
	drawn = false
	_sword.swing.from = _sword.path.drawn_back()
	if _sword.swing.hits > 0:   # the release: one big hit for everything you went through
		Fx.hitstop(minf(0.05 + 0.025 * _sword.swing.hits, 0.16))
		_jolt()
	return false


func _dash_on() -> bool:
	return _sword.player.is_dashing() and _sword.since_swing < LONGEST


func _jolt() -> void:
	_sword.player.camera.add_trauma(minf(0.15 + 0.08 * _sword.swing.hits, 0.5))
	_sword.view.jolt(Vector3(0.0, -1.8, -3.0) * _sword.st.hit_kick)


## Where the blade is on its way through, as SwordPath.dash() counts: 0..1 across your view, 1..2 the flick.
func place() -> float:
	if drawn:
		return _across
	var swing := _sword.swing
	var till := swing.cuts_till()
	if swing.time < till:
		return lerpf(_across, 1.0, swing.time / maxf(till, 0.001))
	return 1.0 + clampf((swing.time - till) / FLICK_TIME, 0.0, 1.0)


## It cut a body on its way through: the blade lags in it, its blood is on the blade and in the air.
func cut_through(t: Node, at: Vector3) -> void:
	_last_cut = Fx.now()
	_biting = _sword.st.blade_drag * 0.5
	var f := t as Fighter
	if f != null and f.feel != null and not f.feel.death_bits.is_empty():
		_blood.assign(f.feel.death_bits)
	if _sword.st.dash_blood:
		# (in slow motion it spurts up hard, or you'd be past it before it left the body)
		var back := (from - _sword.player.camera.global_position).normalized()
		Fx.hit_bits(at, back * (0.5 if slow else 1.0) + Vector3.UP * (0.9 if slow else 0.35), 30, 45.0 if slow else 16.0, _blade_blood())


## A kill gives the dash back, once (Dash Back On Kill).
func killed() -> void:
	if _sword.st.dash_kill_refund and not _gave_back:
		_gave_back = true
		_sword.player.dash.give_back()


## The one freeze of a cut that goes through with you, as it ends.
func freeze() -> void:
	if through and not _froze and _sword.swing.hits > 0:
		_froze = true
		Fx.hitstop(_sword.st.dash_end_freeze)


## The flick at its end throws off what's on the blade.
func throw_blood() -> void:
	var hits := _sword.swing.hits
	if not _sword.st.dash_blood or hits == 0:
		return
	var cam := _sword.player.camera.global_transform
	var way := _sword.sided(Vector3(-_sword.path.starts_on(SwordPath.Cut.DASH), -0.35, -0.5))
	Fx.hit_bits(cam * _sword.view.along_blade(0.8), (cam.basis * way).normalized(), 10 + 8 * mini(hits, 5), 9.0, _blade_blood())


func _blade_blood() -> Array[Color]:
	return _blood if not _blood.is_empty() else BLOOD


## The slow motion through a group: on just before the first one if enough of them are in your way, over a moment after
## the last. True: it just ended (the flick comes now).
func _slowed_enough() -> bool:
	var st := _sword.st
	if not st.dash_slow:
		return false
	var eye := _sword.player.camera.global_position
	var end := eye + _sword.player.dash.way_left()
	var ahead := 0
	var nearest := INF
	for t: Node in Combat.enemies(_sword.get_tree()):
		if _sword.swing.cut_already.has(t) or not Combat.can_hurt(t):
			continue
		var p := Geometry3D.get_closest_point_to_segment(Combat.center(t), eye, end)
		if Combat.surface_distance(t, p) <= st.dash_slash_width and Combat.reaches(eye, t):
			ahead += 1
			nearest = minf(nearest, Combat.surface_distance(t, eye))
	if slow:
		return not Fx.slow_held() or (ahead == 0 and Fx.now() - _last_cut >= SLOW_AFTER)
	var hits := _sword.swing.hits
	if ahead + hits >= st.dash_slow_from and (hits > 0 or nearest <= SLOW_AHEAD):
		slow = true
		_last_cut = Fx.now()
		together = BladeCut.Together.new() if st.dash_together else null
		Fx.hold_slow(st.dash_slow_speed, st.dash_slow_time)
	return false


## Time back to full speed, and everything it killed comes apart (nothing slowed: nothing happens).
func end_slow() -> void:
	if not slow:
		return
	slow = false
	Fx.end_slow()
	if together != null:
		together.now()
	together = null
