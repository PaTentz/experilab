class_name JackBounces
extends Node
## What makes a dead Jack a pleasure: every piece of him that comes down goes up again, each time a bit lower, turning over, with a boing, blood where it hit, and
## pressed flat for a moment. It ends by itself. How it looks and sounds is set on his rig ("Dead, he bounces"); how much of its speed a piece keeps (Bounce), how it
## falls and how long it lies there is his Dead body's.

const HARD := 2.6            ## slower than this it has bounced out: from there on it only falls (m/s)
const SOFT := 0.045          ## seconds a piece needs to be pressed flat...
const BACK := 0.20           ## ...and to spring back
const MARKS := 7             ## stains each piece leaves
const BIG := 0.3             ## what's this big on a piece, of its biggest thing (its box), hits the floor; the rest goes through it
const ROUND := 0.8           ## ...with a box this big: its corners are air
const SLIDES := 0.85         ## of its speed along the floor a piece keeps this much
const OFF_WALLS := 0.7       ## off a wall it goes up at least this much of its first bounce: it comes back in an arc
const ONCE := 0.06           ## seconds the same floor or wall doesn't count again (a wall just after the floor does)
const TURNS_ON := 0.5        ## how fast its turning dies away in the air (a dead body's is 2.5: it would hang there stiff)
const FINDS := 1.5           ## his dead body is there within this (seconds), or there is none
const UPRIGHT := 0.45        ## bounced out, with one piece this much over another (metres), he stands on his spring as if he lived...
const TIPS := 3.0            ## ...so he tips over, turning this fast (radians a second)...
const TIPS_AFTER := 0.35     ## ...this long after he last came down (seconds)


class Bounced:
	extends RefCounted
	var was := Vector3.INF   ## how fast it went a step ago (INF: not known)
	var ago := 9.0           ## seconds since it last came down...
	var off := Vector3.UP    ## ...on what: which way that faces...
	var pressed := 9.0       ## ...since it was pressed by that...
	var flat := 0.0          ## ...how flat...
	var way := Vector3.UP    ## ...and which way (world)
	var marks := 0
	var tips := 0            ## how often it was tipped over, and still stood
	var room := AABB()       ## the box its dead body gave it: another one, and it has been cut
	var foot := Vector3.ZERO ## where it was pressed (its own space)
	var fresh := true        ## it hasn't come down yet (or it comes back off a wall)
	var most := INF          ## it never goes up faster than the last time


var bounces := 0             ## how often a piece of him came down and went up again
var _id := 0
var _dead: DeadBody
var _pieces := {}            # DeadPiece -> Bounced
var _t := 0.0
var _big := 1.0
var _boing: SoundDef
var _heard := 0.0
var _from := 0.0
var _turns := 0.0
var _squash := 0.0
var _blood := 0.0
var _first := 0.0
var _up := 0.0
var _pull := 0.0
var _parts := 0.0
var _hits := 0.0             # hits on him so far (his dead body counts them)


# `up`, `pull`: how fast he went up in his hop as he died, and how hard that hop was pulled down (0: he was in none).
func _init(rig: JackRig, of: Fighter, up: float, pull: float) -> void:
	_up = up
	_pull = pull
	_id = of.get_instance_id()
	_big = rig.scale.x
	_boing = rig.boing
	_heard = rig.boings_heard
	_from = rig.boings_from
	_turns = rig.turns_over
	_squash = rig.squashes
	_blood = rig.blood_where
	_first = rig.first_bounce
	_parts = rig.parts
	process_physics_priority = 3   # (after his dead body's own step)


func _physics_process(delta: float) -> void:
	if _dead == null:
		_t += delta
		var it := DeadBodies.all.find_custom(func(b: DeadBody) -> bool: return b.was_alive == _id)
		if it >= 0:
			_dead = DeadBodies.all[it]
			reparent.call_deferred(_dead)
			_as_high_as_he_was_going()
		elif _t > FINDS:
			queue_free()
		return
	if _dead.look.bounce <= 0.0:
		return
	var hit_again := _dead.hits > _hits
	_hits = _dead.hits
	for p in _dead.pieces:
		var e: Bounced = _pieces.get(p)
		if e == null:
			e = Bounced.new()
			_pieces[p] = e
			_springy(p, true)
		if p.box != e.room:
			e.room = p.box
			_fits(p)
		e.ago += delta
		e.pressed += delta
		if p.freeze:   # (cut through, it still stands there)
			e.was = Vector3.INF
			continue
		if hit_again and (p.linear_velocity - e.was).length() > 3.0:   # (yours: up it goes again)
			for q in p.group():
				q.linear_velocity.y = maxf(q.linear_velocity.y, _first)
				(_pieces[q] as Bounced).most = INF
			_springy(p, true)
		elif not p.sleeping and e.was != Vector3.INF and p.get_contact_count() > 0:
			var hard := e.was.length()
			if hard <= HARD:
				_springy(p, false)
			elif (e.was - p.linear_velocity).dot(e.was) > hard * HARD * 0.5:
				_comes_down(p, e)
		_press(p, e)
	for p in _dead.pieces:
		if p.on == null and not p.freeze:
			_tips_over(p)
			if not p.sleeping:
				_no_higher(p)
	for p in _dead.pieces:
		if not p.freeze:
			(_pieces[p] as Bounced).was = p.linear_velocity


# A dead body falls slower than he hops: at the speed of his hop it would fly up under the roof.
func _as_high_as_he_was_going() -> void:
	var g := _dead.look.gravity * 9.8
	if _pull <= g:
		return
	var less := Vector3.UP * _up * (1.0 - sqrt(g / _pull))
	for p in _dead.pieces:
		p.linear_velocity -= less
		p.go -= less


# Its dead body gives it one box round all of it, and that's mostly air: it would bounce on that. A box for each big thing on it instead (his chest, his head, his spring);
# his arms go through the floor.
func _fits(p: DeadPiece) -> void:
	var sizes := p.skins.map(func(s: MeshInstance3D) -> float: return s.get_aabb().get_volume())
	var most: float = sizes.max() if not sizes.is_empty() else 0.0
	if most <= 0.0:
		return
	for c in p.get_children():
		if c is CollisionShape3D:
			c.free()
	for i in p.skins.size():
		if sizes[i] < most * BIG:
			continue
		var s := p.skins[i]
		var box := BoxShape3D.new()
		box.size = (s.get_aabb().size * s.transform.basis.get_scale() * ROUND).max(Vector3.ONE * 0.1)
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.transform = Transform3D(s.transform.basis.orthonormalized(), s.transform * s.get_aabb().get_center())
		p.add_child(shape)


# It hit the floor or a wall, going at e.was: off that again, with all that hangs on it.
func _comes_down(p: DeadPiece, e: Bounced) -> void:
	var out := (p.linear_velocity - e.was).normalized()   # (it was stopped that way)
	var at := p.middle()
	var met := Combat.level_hit(p.get_world_3d().direct_space_state, at + out * 0.3, at - out * 2.5)
	var n: Vector3 = met.get("normal", Vector3.UP)
	if e.ago < ONCE and n.dot(e.off) > 0.6:
		return
	var floors := n.y > 0.6
	var together := p.group()
	var into := -_went(together, false).dot(n)
	if into < HARD and not (floors and e.fresh):
		for q in together:
			_springy(q, false)
		return
	bounces += 1
	into = maxf(into, 0.0)
	var up := maxf(into * _dead.look.bounce, _first if floors and e.fresh else 0.0) if floors else into * sqrt(_dead.look.bounce)   # (a wall takes less)
	var aside := _away(p) * _parts if floors and e.fresh and together.size() < _dead.pieces.size() else Vector3.ZERO
	for q in together:
		var o: Bounced = _pieces.get(q)
		if o == null or o.was == Vector3.INF:
			continue
		o.ago = 0.0
		o.off = n
		o.fresh = not floors
		q.linear_velocity = o.was.slide(n) * SLIDES + n * up + aside
		if not floors:
			q.linear_velocity.y = maxf(q.linear_velocity.y, _first * OFF_WALLS)
		o.most = q.linear_velocity.y if floors else INF
		_springy(q, true)
		q.was = q.linear_velocity   # (that's no crash: DeadBody)
		var over := n.cross(q.linear_velocity)
		over = over.normalized() if over.length() > 0.5 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
		q.angular_velocity = (over + Vector3(randfn(0.0, 0.3), randfn(0.0, 0.3), randfn(0.0, 0.3))) * _turns * TAU * randf_range(0.7, 1.2) * clampf(up / 6.0, 0.2, 1.0)
	e.pressed = 0.0
	e.flat = _squash * clampf(into / 9.0, 0.25, 1.0)
	e.way = n
	e.foot = p.global_transform.affine_inverse() * (met.get("position", at - n * 0.4) as Vector3)
	JackRig.rings(_boing, at, clampf(into / 9.0, 0.3, 1.0), (1.35 - clampf(into / 30.0, 0.0, 0.4)) / _big, _heard, _from)
	if met.is_empty() or _dead.look.blood <= 0.0:
		return
	Fx.bleed((met["position"] as Vector3) + n * 0.12, n, roundi(16 * _dead.look.blood * clampf(into / 9.0, 0.3, 1.5)), 3.0 + into * 0.5, _dead.look.blood_color, 0.8)
	if e.marks < MARKS and _blood > 0.0:
		e.marks += 1
		Fx.blood.splash(met["position"], n, _blood * clampf(into / 9.0, 0.35, 1.4), _dead.look.blood_color, met["collider"])


# How fast all that goes now (or went, a step ago), as one: a spring that whips round goes faster at its end, and would throw him higher than he fell.
func _went(together: Array[DeadPiece], now: bool) -> Vector3:
	var all := Vector3.ZERO
	var heavy := 0.0
	for q in together:
		var o: Bounced = _pieces.get(q)
		if o != null and (now or o.was != Vector3.INF):
			all += (q.linear_velocity if now else o.was) * q.mass
			heavy += q.mass
	return all / maxf(heavy, 0.01)


# What turns fast and comes down on its end is thrown up by that too: no higher than the last time.
func _no_higher(p: DeadPiece) -> void:
	var most := (_pieces[p] as Bounced).most
	if most == INF:
		return
	var together := p.group()
	var up := _went(together, true).y
	if up > most:
		for q in together:
			q.linear_velocity.y -= up - most
	elif up > 0.0 and _went(together, false).y < 0.0:
		(_pieces[p] as Bounced).most = up


# He came down on the end of his spring and stands there, dead: over he goes, the way he leans.
func _tips_over(p: DeadPiece) -> void:
	var together := p.group()
	if together.size() < 2 or together.any(func(q: DeadPiece) -> bool: return q.freeze or (_pieces[q] as Bounced).ago < TIPS_AFTER) \
			or absf(_went(together, true).y) > 0.5 or not together.any(func(q: DeadPiece) -> bool: return q.get_contact_count() > 0 or q.sleeping):
		return
	var low := p
	var top := p
	for q in together:
		low = q if q.middle().y < low.middle().y else low
		top = q if q.middle().y > top.middle().y else top
	if top.middle().y - low.middle().y < UPRIGHT:
		return
	var lean := top.middle() - low.middle()
	lean.y = 0.0
	if lean.length() < 0.05:
		lean = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	var e: Bounced = _pieces[p]
	var turn := Vector3.UP.cross(lean.normalized()) * TIPS * (1.0 + e.tips * 0.6)   # (he still stands: harder)
	e.tips += 1
	for q in together:
		(_pieces[q] as Bounced).ago = 0.0
		_springy(q, false)
		q.sleeping = false
		q.angular_velocity = turn
		q.linear_velocity = turn.cross(q.middle() - low.middle())


# Which way the rest of him isn't (along the floor).
func _away(p: DeadPiece) -> Vector3:
	var middle := Vector3.ZERO
	for q in _dead.pieces:
		middle += q.middle() / _dead.pieces.size()
	var way := p.middle() - middle
	way.y = 0.0
	return way.normalized() if way.length() > 0.15 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)


# It bounces, or it has bounced out and comes to rest.
func _springy(p: DeadPiece, yes: bool) -> void:
	if yes == (p.angular_damp == TURNS_ON):
		return
	p.angular_damp = TURNS_ON if yes else 2.5
	p.physics_material_override.bounce = _dead.look.bounce if yes else 0.1


# Pressed flat against what it hit, then long, then as it was.
func _press(p: DeadPiece, e: Bounced) -> void:
	if e.pressed > SOFT + BACK * 4.0 or e.flat <= 0.0 or p.cutting:   # (a blade goes through it: it's cut as it is, not pressed)
		return
	var k := e.pressed / SOFT if e.pressed < SOFT else cos((e.pressed - SOFT) / BACK * PI) * exp(-(e.pressed - SOFT) / BACK * 1.3)
	var tall := 1.0 - e.flat * k if e.pressed < SOFT + BACK * 3.9 else 1.0
	var n := (p.global_basis.inverse() * e.way).normalized()
	var wide := 1.0 / sqrt(tall)
	var made := Basis(Vector3(wide, 0, 0) + n * n.x * (tall - wide), Vector3(0, wide, 0) + n * n.y * (tall - wide), Vector3(0, 0, wide) + n * n.z * (tall - wide))
	var how := Transform3D(made, e.foot - made * e.foot)
	for s in p.skins:
		if not p.rest.has(s):
			p.rest[s] = s.transform
		s.transform = how * (p.rest[s] as Transform3D)
