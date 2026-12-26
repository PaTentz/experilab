class_name SwordHits
extends RefCounted
## What the blade does to what it meets: which bodies a slash cuts and when, the damage, the freeze each cut gives, the
## bright line and the sparks on it, shots cut out of the air, the landing of a dive. The Sword owns one; its slash
## (SwordSwing) says when the blade is cutting and keeps what it has cut.

const CLOSE := 0.4   ## metres: what is this near is always in the arc, whatever its side

var marks_made := 0            ## cut marks drawn so far (tests)
var _sword: Sword


func _init(sword: Sword) -> void:
	_sword = sword


# ---------------------------------------------------------------- the cut

## The part of the world a slash cuts right now, from your eye.
class Reach:
	var eye: Vector3
	var fwd: Vector3           ## where you look
	var right: Vector3
	var look: Vector3          ## the middle of the arc (the slide sweep: where you're heading)
	var metres: float
	var cone: float            ## how far round it goes: the smallest dot of `look` and the way to a thing
	var strip := 0.0           ## an overhead chop only cuts a strip this wide each side of the middle (0: the whole arc)

	## `at`, `dist` from your eye, is in the arc (size: how big it is).
	func covers(at: Vector3, dist: float, size := 0.0) -> bool:
		return dist <= metres + size and (dist <= CLOSE + size or (at - eye).normalized().dot(look) >= cone)

	func in_strip(at: Vector3) -> bool:
		return strip <= 0.0 or absf((at - eye).dot(right)) <= strip


func _reach() -> Reach:
	var st := _sword.st
	var cam := _sword.player.camera
	var r := Reach.new()
	r.eye = cam.global_position
	r.fwd = -cam.global_basis.z
	r.right = cam.global_basis.x
	r.look = r.fwd
	r.metres = st.reach
	r.cone = Combat.cone(st.slash_width)
	if _sword.swing.move == "sweep":   # round your feet, by where you're heading, not where you look
		r.metres += st.sweep_reach_bonus
		r.cone = Combat.cone(st.sweep_width)
		r.look = Vector3(r.fwd.x, 0.0, r.fwd.z).normalized() if absf(r.fwd.y) < 0.99 else -_sword.player.global_basis.z
	elif _sword.swing.is_finisher():
		r.strip = st.finisher_width
	return r


## Cuts what the blade reaches now: every body in the arc, or along a dash cut's path, once per slash; shots in the arc
## bounce off. last: the blade is at the end of its cut and takes whatever is left in the arc. Returns how many are in
## the arc that it hasn't reached yet.
func sweep(last := false) -> int:
	var st := _sword.st
	var swing := _sword.swing
	var dash := swing.dash
	var passing := swing.held_back()   # (mid-dash, the blade drawn: only what your path goes through)
	var plane := _sword.cut_plane()
	# The blade's angle right now in its cut plane: a target is cut as the blade reaches it.
	var blade_at := 0.5 - dash.place() if swing.goes_through() else _sword.path.reached(swing, swing.along())
	if dash != null and not last and blade_at > 0.0 and not passing:
		return 1   # (the draw cut: what's left is cut as the blade crosses the middle)
	var reach := _reach()
	var to_view := _sword.player.camera.global_basis.inverse()
	var hooked := _sword.hooked_enemy() if swing.move == "grapple" else null
	var pending := 0
	for t: Node in Combat.hittables(_sword.get_tree()):
		if swing.cut_already.has(t) or not Combat.can_hurt(t):
			continue
		var at := Combat.closest_point(t, reach.eye)
		var in_arc := not passing and reach.covers(at, Combat.surface_distance(t, reach.eye)) and reach.in_strip(at) \
			and Combat.reaches(reach.eye, t)   # (a wall between: the blade doesn't cut through it)
		if in_arc and not last and dash == null:
			var d := to_view * (Combat.center(t) - reach.eye)
			if blade_at > atan2(d.dot(plane.side), d.dot(plane.ahead)):
				pending += 1
				continue
		var on_path := false
		if dash != null:   # (everything along your path, either side)
			var p := Geometry3D.get_closest_point_to_segment(Combat.center(t), dash.from, reach.eye)
			on_path = Combat.surface_distance(t, p) <= st.dash_slash_width
			if on_path:
				at = Combat.closest_point(t, p)
		if in_arc or on_path:
			swing.cut_already.append(t)
			if not _cut(t, at, hooked != null and t == hooked):
				return 0   # (it caught the blade: the slash is over)
	if DeadBodies.any():
		pending += _cut_dead(reach, plane, blade_at, last, passing)
	_light_shots(reach, passing)
	if st.cuts_shots:
		_cut_shots(reach)
	return pending


## The dead bodies in the slash's way (after the living, and never in their way): each is sliced where the blade goes, once a slash.
## Back: how many are in the arc that it hasn't reached yet.
func _cut_dead(reach: Reach, plane: SwordPath.CutPlane, blade_at: float, last: bool, passing: bool) -> int:
	var swing := _sword.swing
	var dash := swing.dash
	var to_view := _sword.player.camera.global_basis.inverse()
	var space := _sword.get_world_3d().direct_space_state
	var pending := 0
	for b: DeadBody in DeadBodies.all.duplicate():
		if swing.cut_already.any(func(n: Variant) -> bool: return is_instance_valid(n) and ((n as Node) == b or (n as Node).get_instance_id() == b.was_alive)):   # (this slash killed it)
			continue
		var got := DeadBodies.in_reach(b, reach.eye, reach.fwd, reach.metres)
		var piece: DeadPiece = got[0]
		var at: Vector3 = got[1]
		var in_arc := piece != null and not passing and reach.covers(at, at.distance_to(reach.eye)) and reach.in_strip(at) and not Combat.level_between(space, reach.eye, at)
		if in_arc and not last and dash == null:
			var d := to_view * (at - reach.eye)
			if blade_at > atan2(d.dot(plane.side), d.dot(plane.ahead)):
				pending += 1
				continue   # (the blade isn't there yet)
		if not in_arc and dash != null:
			var p := Geometry3D.get_closest_point_to_segment(b.first.middle(), dash.from, reach.eye)
			piece = b.nearest_piece(p)
			at = piece.nearest(p)
			in_arc = at.distance_to(p) <= _sword.st.dash_slash_width
		if not in_arc:
			continue
		swing.cut_already.append(b)
		swing.cut_dead = true
		var hit := HitInfo.make(_damage_of(false), reach.fwd, "sword", 0, PackedStringArray(["melee"]))
		hit.at = at
		hit.cut = blade_cut(at)
		b.ground = _sword.st.reach * 0.5
		DeadBodies.land(piece, hit, _sword.player)
		_sword.player.camera.add_trauma(0.08)
		Sfx.play("sword_hit", at)
	return pending


## One body in the slash's way is cut at `at`. False: it caught your blade on its own.
func _cut(t: Node, at: Vector3, is_strike: bool) -> bool:
	var st := _sword.st
	var swing := _sword.swing
	var dash := swing.dash
	var player := _sword.player
	var blow := Strike.of(_sword.def(), swing.action())   # (a slash lands as a punch: things that answer punches tell it from a bullet)
	blow.cut = blade_cut(at)
	blow.cut.together = dash.together if dash != null else _stands_till_thaw()
	var result := _land(t, &"hook" if is_strike else &"punch", _damage_of(is_strike), at, blow)
	if is_strike:
		player.grapple.consume_hook_punch()
	if result == null:
		return true
	if result.warded:
		swing.hits += 1
		_sword.caught(at)
		return false
	if dash != null and result.killed:
		dash.killed()
	_tell(result)
	var big := swing.is_big()
	if swing.goes_through():
		dash.cut_through(t, at)
		player.camera.add_trauma(0.08)
		Fx.impact(at, _color().lightened(0.3), 0.5)
	elif swing.held_back():   # a quick bite per body as you go through; the big hit lands on the release
		Fx.hitstop(0.025)
		player.camera.add_trauma(0.08)
		Fx.impact(at, _color().lightened(0.3), 1.2)
	else:
		_freeze_on(t, result, big)
		_sparks(at, big)
		swing.biting = st.blade_drag
	_mark(at, player.camera.global_basis * _sword.cut_plane().side, big)
	return true


## A dive landed at your feet: it hits everything round them.
func land_dive(at: Vector3) -> void:
	var st := _sword.st
	var right := _sword.player.camera.global_basis.x
	for t: Node in Combat.hittables(_sword.get_tree()):
		if not Combat.can_hurt(t) or Combat.surface_distance(t, at) > st.plunge_radius or not Combat.reaches(at + Vector3.UP * 0.5, t):
			continue
		var hit_at := Combat.closest_point(t, at + Vector3.UP * 0.8)
		var blow := Strike.of(_sword.def(), &"plunge")
		blow.cut = BladeCut.make(hit_at, right, Vector3.DOWN, _color())   # (point first, straight down)
		blow.cut.together = _stands_till_thaw()
		var result := _land(t, &"punch", _damage_of(false), hit_at, blow)
		if result == null:
			continue
		_tell(result)
		_freeze_on(t, result, true)
		_sparks(hit_at, true)
		_mark(hit_at, right, true)   # (across your view: you look down on it)
	if DeadBodies.any():
		DeadBodies.slammed(at, st.plunge_radius, _damage_of(false), _sword.player, BladeCut.make(at, right, Vector3.DOWN, _color()))
	Shot.ignite_where(_sword.get_tree(), at + Vector3.UP * 0.5, func(p: Vector3, size: float) -> bool: return p.distance_to(at) <= st.plunge_radius + size)
	Fx.shockwave(at + Vector3.UP * 0.05, st.plunge_radius, _color(), Fx.sword_plunge_ring)


func _damage_of(is_strike: bool) -> float:
	var st := _sword.st
	var swing := _sword.swing
	return st.cut_damage(swing.power, _sword.move_bonus(swing.move, swing.is_finisher(), is_strike), swing.riposte)


## The blow lands. Clear Freezes: a cut brings its own freeze (_freeze_on), and a dash cut going through has only the one at its end.
func _land(t: Node, kind: StringName, dmg: float, at: Vector3, blow: Strike) -> HitResult:
	blow.no_freeze = _sword.swing.goes_through()
	blow.own_freeze = _sword.st.clear_freezes and _sword.swing.dash == null
	return Combat.strike(t, kind, dmg, at, blow)


## Everyone who listens hears of a hit, always in this order: the crosshair, the style meter, the sword's own (its
## sounds, how many it has cut), the weapon's shared event, the recording.
func _tell(result: HitResult) -> void:
	var swing := _sword.swing
	var player := _sword.player
	swing.hits += 1
	if result.damage > 0.0:
		player.hit_confirmed.emit(result)
		if swing.riposte and not swing.riposte_told:
			swing.riposte_told = true
			player.did.emit(&"riposte")
	_sword.slashed.emit(result)
	_sword.tell_landed(_sword.def(), swing.action(), result)
	Telemetry.log_event("sword_hit", {"move": swing.label(), "step": swing.step, "steer": swing.steered,
		"dmg": snappedf(result.damage, 0.01), "kill": result.killed, "power": snappedf(swing.power, 0.01), "n": swing.hits})


func _is_boss(t: Node) -> bool:
	var f := t as Fighter
	return f != null and f.def != null and f.def.tier >= FighterDef.Tier.MINI_BOSS


## The blade's glow at this slash's speed.
func _color() -> Color:
	return _sword.glow_color(_sword.swing.power)


## The cut this slash makes in what it hits at `at`: along the bright line it draws there (_mark), the flat its blade
## swings in, and which way it goes (it starts on the plane's side and leaves on the other).
func blade_cut(at: Vector3) -> BladeCut:
	var view := _sword.player.camera.global_basis
	var plane := _sword.cut_plane()
	return BladeCut.make(at, view * plane.ahead.cross(plane.side), view * -plane.side, _color())


# ---------------------------------------------------------------- shots

## Your own tossed bullet in the air: a cut ignites it.
func _light_shots(reach: Reach, passing: bool) -> void:
	var dash := _sword.swing.dash
	var width := _sword.st.dash_slash_width
	Shot.ignite_where(_sword.get_tree(), reach.eye, func(p: Vector3, size: float) -> bool:
		if dash != null and Geometry3D.get_closest_point_to_segment(p, dash.from, reach.eye).distance_to(p) <= width + size:
			return true
		return not passing and reach.covers(p, p.distance_to(reach.eye), size))


## Shots in the arc fly back at who you aim at.
func _cut_shots(reach: Reach) -> void:
	var st := _sword.st
	var n := 0
	for shot in Projectile.hostile(_sword.get_tree(), reach.eye, st.reach + 0.5):
		if not shot.parryable():
			continue
		var to := shot.nearest(reach.eye) - reach.eye
		if to.length() < SwordGuard.CLOSE or to.normalized().dot(reach.fwd) >= Combat.cone(st.slash_width):
			shot.parry(_sword.aimed(shot.global_position, reach.fwd), st.deflect_speed_mult, maxf(st.deflect_damage_mult, st.cut_shot_damage), _sword.player)
			n += 1
	if n > 0:
		Fx.hitstop(st.cut_freeze if st.clear_freezes else st.hitstop)
		_sword.deflected.emit(n, false)
		_sword.tell_blocked(_sword.def(), &"slash", false)


# ---------------------------------------------------------------- its freeze, its marks

## What this slash kills now waits on this, until the freeze it's about to get ends (it got it already: it falls at once).
func _stands_till_thaw() -> BladeCut.Together:
	if not _sword.st.clear_freezes:
		return null
	var swing := _sword.swing
	if swing.standing == null or (swing.standing.open and not swing.gave_kill_freeze):
		swing.standing = BladeCut.Together.new()
		Fx.thawed.connect(swing.standing.now)
	return swing.standing


## The freeze for cutting `t`. Clear Freezes: always the same for a cut, always the same longer one for a kill, each once
## a slash, with `t` shaking in it. Off: longer for a big cut and the faster you go.
func _freeze_on(t: Node, r: HitResult, big: bool) -> void:
	var st := _sword.st
	var swing := _sword.swing
	if not st.clear_freezes or swing.dash != null:
		var heavy := big or (swing.riposte and st.riposte_mult > 1.0)
		Fx.hitstop((st.finisher_hitstop if heavy else st.hitstop) * (1.0 + 0.6 * _sword.top_heat(swing.power)))   # (top speed lands heavier)
		return
	var killed := r.killed and not _is_boss(t)   # (a boss's death is its own moment)
	if killed and not swing.gave_kill_freeze:
		Fx.hitstop(st.kill_freeze)
	elif not killed and not swing.gave_cut_freeze and not swing.gave_kill_freeze:
		Fx.hitstop(st.cut_freeze)
	swing.gave_kill_freeze = swing.gave_kill_freeze or killed
	swing.gave_cut_freeze = true
	var f := t as Fighter
	if Fx.freeze_left() <= 0.0:
		if swing.standing != null:
			swing.standing.now()   # (nothing to wait for)
	elif f != null and f.feel != null and not (r.killed and not killed):
		f.feel.shake_frozen(st.kill_shake if killed else st.cut_shake)


## A hit as you feel it: the view jolts along the cut, a flash and sparks where it landed.
func _sparks(at: Vector3, big: bool) -> void:
	var st := _sword.st
	var swing := _sword.swing
	var cam := _sword.player.camera
	if st.hit_kick > 0.0:   # the view jolts along the cut, a touch of shake on top
		var side := _sword.path.plane(swing).side if swing.move != "plunge" else Vector3.UP   # (the view turns it round with the blade: SwordView)
		_sword.view.jolt(Vector3(-side.y * 2.0, side.x * 1.6, side.x * 1.4) * st.hit_kick * (1.5 if big else 1.0))
		cam.add_trauma(0.1 if big else 0.05)
	else:
		cam.add_trauma(0.22 if big else 0.12)
	if big or swing.power >= 1.5:
		cam.punch_fov(2.0 if big else 1.2)
	var col := _color()
	Fx.impact(at, col.lightened(0.3), (1.6 if big else 1.1) * (1.0 + 0.4 * _sword.top_heat(swing.power)))
	if not st.sparks:
		return
	var back := cam.global_basis * _sword.sided(Vector3.LEFT if swing.step % 2 == 0 else Vector3.RIGHT)
	for i in 7:
		var d := (back * 0.8 + Vector3(randf_range(-0.6, 0.6), randf_range(-0.2, 0.9), randf_range(-0.6, 0.6))).normalized()
		Fx.tracer(at, at + d * randf_range(0.35, 0.8) * (1.4 if big else 1.0), Color(1.0, 0.85, 0.45).lerp(col, randf() * 0.6), 0.45, randf_range(0.08, 0.16))


## A bright slash line across what the blade cut, along the cut (world-space axis).
func _mark(at: Vector3, axis: Vector3, big: bool) -> void:
	var st := _sword.st
	if not st.cut_marks or axis.length() < 0.01:
		return
	marks_made += 1
	var eye := _sword.player.camera.global_position
	var dist := at.distance_to(eye)
	# Just in front of the body; smaller when it's in your face, so it never fills the screen.
	var c := at + (eye - at).normalized() * minf(0.3, maxf(dist - 0.9, 0.0))
	var near := clampf((dist - 0.4) / 1.6, 0.25, 1.0)
	var half := axis.normalized() * (0.95 if big else 0.75) * near
	var hot := Color(st.hot_color, Fx.slash_opacity)
	var yours := ComicWorld.Whose.YOURS   # (as your slash)
	if st.clear_freezes and _sword.swing.dash == null:   # a thin burning line across the body (frozen, you have to see what you cut)
		Fx.tracer(c - half, c + half, hot, 1.3 * near, 0.12, yours)
		return
	if _sword.swing.goes_through():   # a thin burning line in the body (you fly right past it)
		c = at + (eye - at).normalized() * 0.06
		Fx.tracer(c - half * 0.8, c + half * 0.8, hot, 0.5 * near, 0.3, yours)
		Fx.tracer(c - half * 0.78, c + half * 0.78, Color(1.0, 0.95, 0.85, Fx.slash_opacity), 0.55 * near, 0.06, yours)
		return
	Fx.tracer(c - half, c + half, Color(_sword.glow_color(), Fx.slash_opacity), (5.0 if big else 4.0) * near, 0.32, yours)
	Fx.tracer(c - half * 0.85, c + half * 0.85, Color(1.0, 1.0, 1.0, Fx.slash_opacity), 1.5 * near, 0.24, yours)
