class_name DoorMover
extends Mover
## A fighter that is a door (docs/boss_kit.md, "Getting around"): it only ever stands in a surface. In a fight it's gone between its
## attacks; for each it comes out of a wall, a floor or a ceiling you're about to pass. Before the fight it stands shut
## in the wall nearest to where it was put.

@export_group("Where it comes out")
## It comes out at least this far beside your way, metres. Less = right next to you.
@export_range(0.0, 10.0, 0.1) var beside_least := 2.0
## ...and at most this far. More = it finds a place more often, but its arm only just gets to you.
@export_range(2.0, 12.0, 0.1) var beside_most := 7.5
## It comes out of floors too (you run over it). Off = never.
@export var in_floors := true
## It comes out of ceilings too. Off = never.
@export var in_ceilings := true
## How much it would rather be in a wall than in a floor or a ceiling, metres further off. 0 = it doesn't care.
@export_range(0.0, 20.0, 0.5) var likes_walls := 2.5
## Seconds it takes to push out of the surface, and to sink back into it.
@export_range(0.02, 2.0, 0.01) var comes_out := 0.22

const WIDE := 1.2       ## half as wide as its frame is (metres, at size 1)
const TALL := 3.6       ## as tall as its frame is
const DEEP := 1.2       ## its frame goes this far into the surface: a hollow no deeper than this is covered
const MIDDLE := 1.6     ## the middle of its opening is this high over its sill
const LOOK := 0.35      ## between attacks it looks for its next place this often (seconds)
const HOME := 30.0      ## before the fight it stands in the nearest wall within this (metres)
const SHARES: Array[float] = [1.0, 1.2, 0.85, 1.4]   ## it looks beside where you'll be then, then a little later, a little sooner... (never much sooner: you'd be past it before it opens)
const SOON: Array[float] = [1.0]
const ENOUGH := 3       ## this many places to choose from are enough, if one of them is good
const APART := 7.0      ## not this near another one's door (metres)

var frame := Transform3D.IDENTITY   ## where it stands: the middle of its sill, its front is -Z, the surface behind it
var at_home := false                ## it's the door it waits in before a fight
var here := false                   ## there is a door now
var out := 0.0                      ## how far it has come out of the surface, 0..1
var _look_in := 0.0
var _found := false


## The middle of its opening.
func middle(k: float) -> Vector3:
	return frame.origin + frame.basis.y * MIDDLE * k


func drive(f: Fighter, _goal: Vector3, _speed: float, delta: float) -> void:
	hold(f, delta)


func hold(f: Fighter, delta: float) -> void:
	f.velocity = Vector3.ZERO
	if f.situation == &"fight" and f.move == null:
		_look_in -= delta
		if out <= 0.0 and _look_in <= 0.0 and f.target != null:
			_look_in = LOOK
			var at := _find(f, f.target, 1.4, SOON)
			_found = not at.is_empty()
			_look_in = 1.0 if _found else LOOK
			if _found:
				frame = at["frame"]
				_stand(f)


func fall(f: Fighter, _delta: float) -> void:
	f.velocity = Vector3.ZERO


func airborne(_f: Fighter) -> bool:
	return false


func distance(f: Fighter, to: Vector3) -> float:
	return f.global_position.distance_to(to)


## There's a place for it, and it's out of sight.
func settled(_f: Fighter) -> bool:
	return _found and out <= 0.0


func leave(_f: Fighter) -> void:
	_found = false
	_look_in = 0.0


## In the surface nothing reaches it.
func lets_hit(_f: Fighter, _hit: HitInfo) -> bool:
	return here and out > 0.5


## Out of a surface you'll pass in `ahead` seconds. False: there's none near your way.
func come(f: Fighter, ahead: float) -> bool:
	if f.strings != null:   # (a friend's game found its place: shows())
		here = true
		out = 0.0
		return true
	var at := _find(f, f.target, ahead) if f.target != null else {}
	if at.is_empty():
		return false
	frame = at["frame"]
	here = true
	out = 0.0
	_stand(f)
	return true


## (Online, for the friends' games: FighterStrings) Where it stands.
func tells() -> Array:
	return [frame, at_home, here]


func shows(what: Array) -> void:
	if NetLink.fits(what, [TYPE_TRANSFORM3D, TYPE_BOOL, TYPE_BOOL]) and (what[0] as Transform3D).is_finite():
		frame = what[0]
		at_home = what[1]
		if what[2] and at_home:
			here = true
			out = 1.0


## Every tick (Doorway): further out, or back in.
func push(want: bool, delta: float) -> void:
	out = move_toward(out, 1.0 if want else 0.0, delta / maxf(comes_out, 0.01))
	if out <= 0.0 and not want:
		here = false


func _stand(f: Fighter) -> void:
	at_home = false
	f.global_position = middle(f.size) - frame.basis.z * 0.3
	f.velocity = Vector3.ZERO
	f.reset_physics_interpolation()


## Before the fight: shut, in the nearest wall (none near that'll take it: in the floor it was put on).
func stand_at_home(f: Fighter) -> void:
	var space := f.get_world_3d().direct_space_state
	var from := f.global_position + Vector3.UP * 1.5
	var best := HOME
	for i in 24:
		var hit := LevelRay.hit(f, space, from, from + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0) * HOME)
		if hit.is_empty() or from.distance_to(hit["position"]) >= best:
			continue
		var at := frame_on(f, space, hit, Vector3.ZERO, f.size)
		if not at.is_empty():
			best = from.distance_to(hit["position"])
			frame = at["frame"]
			here = true
			out = 1.0
	if not here:
		var down := LevelRay.hit(f, space, from, from + Vector3.DOWN * 6.0)
		var at := {} if down.is_empty() else frame_on(f, space, down, -f.global_basis.z, f.size)
		if not at.is_empty():
			frame = at["frame"]
			here = true
			out = 1.0
	if here:
		_stand(f)
		at_home = true
		f.home = f.global_position


# The best surface beside where `who` will be in `ahead` seconds: {frame}. Empty: none.
func _find(f: Fighter, who: Node3D, ahead: float, shares := SHARES) -> Dictionary:
	var space := f.get_world_3d().direct_space_state
	var way := Foresight.way(f, who)
	var v: Vector3 = (who as CharacterBody3D).velocity if who is CharacterBody3D else Vector3.ZERO
	var eye := who.global_position + Vector3.UP * 1.5
	for share in shares:
		var i := clampf(ahead * share / Foresight.WAY_STEP, 0.0, way.size() - 2.0)
		var p := way[int(i)].lerp(way[int(i) + 1], i - int(i)) + Vector3.UP
		var go := Vector3(v.x, 0.0, v.z)
		var near := beside_least
		if go.length() < 3.0:   # (standing about: in front of their eyes)
			go = FighterSenses.way_of_view(who)
			go.y = 0.0
			p = who.global_position + Vector3.UP
			var ahead_of := LevelRay.hit(f, space, p, p + go.normalized() * 5.5)
			p += go.normalized() * (5.0 if ahead_of.is_empty() else maxf(p.distance_to(ahead_of["position"]) - 0.5, 0.0))
			near = 0.0
		go = go.normalized() if go.length() > 0.05 else Vector3.FORWARD
		var rays: Array[Vector3] = []
		for k in 14:
			rays.append((go.rotated(Vector3.UP, TAU * (k + 0.5) / 14.0) + Vector3.UP * (0.0 if k % 2 == 0 else 0.45)).normalized())
		for k in 5:   # (straight down and up, and a little to the sides)
			var tilt := go.rotated(Vector3.UP, TAU * k / 4.0) * (0.0 if k == 4 else 1.4)
			if in_floors:
				rays.append((Vector3.DOWN + tilt).normalized())
			if in_ceilings:
				rays.append((Vector3.UP + tilt * 0.6).normalized())
		var best := {}
		var least := INF
		var good := 0
		rays = _mixed(rays, f)
		for r in rays:
			var hit := LevelRay.hit(f, space, p, p + r * (beside_most + 2.0))
			if hit.is_empty():
				continue
			var at := frame_on(f, space, hit, go, f.size)
			if at.is_empty():
				continue
			var fr: Transform3D = at["frame"]
			var mid := fr.origin + fr.basis.y * MIDDLE * f.size
			var off := mid.distance_to(p)
			var in_wall := absf(fr.basis.z.y) < 0.6
			if off > beside_most or (in_wall and off < near) or (fr.basis.z.y > 0.6 and not in_ceilings) or (fr.basis.z.y < -0.6 and not in_floors):
				continue
			if _taken(f, mid):
				continue
			var worth := absf(off - 3.5) + f.rng.randf() * 2.5 + (0.0 if in_wall else likes_walls) + maxf(-fr.basis.z.dot(-go), 0.0) * -2.0
			if LevelRay.blocked(f, space, eye, mid - fr.basis.z * 0.8):   # (you can't see it from here)
				worth += 5.0
			if worth < least:
				least = worth
				best = at
			good += 1
			if good >= ENOUGH and least < 3.0:
				break
		if not best.is_empty():
			return best
	return {}


# Begun at another one each time, so that stopping early isn't always the same side.
static func _mixed(rays: Array[Vector3], f: Fighter) -> Array[Vector3]:
	var first := f.rng.randi() % rays.size()
	return rays.slice(first) + rays.slice(0, first)


static func _taken(f: Fighter, at: Vector3) -> bool:
	for o in Fighters.near(at, APART):
		if o != f and o.mover is DoorMover and (o.mover as DoorMover).here:
			return true
	return false


## A door of size `k` in the surface `hit` found: {frame}. On a wall it stands on the floor if that's near,
## in a floor or a ceiling it lies along `go`. Empty: the surface is too small, too crooked, or moves.
static func frame_on(f: Fighter, space: PhysicsDirectSpaceState3D, hit: Dictionary, go: Vector3, k: float) -> Dictionary:
	var stands: bool = hit["collider"] is LayoutBlock and (hit["collider"] as LayoutBlock).stands()   # (a block of the endless hall, while it stands still)
	if not hit["collider"] is StaticBody3D or (hit["collider"] is AnimatableBody3D and not stands):
		return {}
	var n: Vector3 = hit["normal"]
	var at: Vector3 = hit["position"]
	var up := Vector3.UP
	if absf(n.y) < 0.55:
		n = Vector3(n.x, 0.0, n.z).normalized()   # (it stands straight, however the wall leans)
		var foot := at + n * 0.8
		var down := LevelRay.hit(f, space, foot, foot + Vector3.DOWN * 6.0 * k)
		var sill := at - up * MIDDLE * k
		if not down.is_empty() and (down["normal"] as Vector3).y > 0.6:
			var on_floor := at - up * ((at.y - (down["position"] as Vector3).y) / maxf(up.y, 0.1))
			if on_floor.y > sill.y or (on_floor + up * MIDDLE * k).distance_to(at) < 3.5:
				sill = on_floor
		at = sill
	elif absf(n.y) > 0.8:
		up = go.slide(n)
		if up.length() < 0.1:
			up = Vector3.FORWARD.slide(n)
		up = up.normalized()
		at -= up * MIDDLE * k
	else:
		return {}
	var b := Basis(up.cross(-n), up, -n)
	var nearest := INF
	for c: Vector2 in [Vector2(-WIDE, 0.3), Vector2(WIDE, 0.3), Vector2(-WIDE, 2.0), Vector2(WIDE, 2.0), Vector2(0.0, TALL), Vector2(-WIDE, TALL - 0.4), Vector2(WIDE, TALL - 0.4)]:
		var q := at + b.x * c.x * k + up * c.y * k + n * 1.2
		var h := LevelRay.hit(f, space, q, q - n * (1.2 + DEEP * k))
		if h.is_empty() or (h["normal"] as Vector3).dot(n) < 0.5:
			return {}
		var d := q.distance_to(h["position"]) - 1.2
		if d < -0.5 or (nearest < INF and d - nearest > DEEP * k):
			return {}
		nearest = minf(nearest, d)
	at += n * (0.14 * k + maxf(-nearest, 0.0))   # (its sky in front of the furthest bump)
	var mid := at + up * MIDDLE * k
	if LevelRay.blocked(f, space, mid + n * 0.5, mid + n * 4.0):   # (something right in front of it)
		return {}
	return {"frame": Transform3D(b, at)}
