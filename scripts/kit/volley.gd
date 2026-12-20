class_name Volley
extends Node
## One volley being fired (docs/projectiles.md): it turns a VolleyDef into projectiles: its
## shape (fan, ring, cone, sphere, line, grid, hoop; gaps, layers), its aim (at you, leading
## you, facing, any way, up, rain), its repeats (turning each burst: spirals). A fighter's move
## starts one with shoot() on its animation; a projectile's split starts one where it ends.

const HOLDS := 1.2           ## something is in the way of the next one of a row: it waits this long at most for it to be gone (it runs on meanwhile), then that one isn't sent

const RAIN_MARK_COLOR := Color(1.0, 0.3, 0.2, 0.55)

var def: VolleyDef
var shooter: Node3D          ## who fires it (a Fighter, or null: a split of a dead one's shot)
var muzzle: Node3D           ## where it comes from as it repeats (null: `origin` stays put)
var target: Node3D           ## who it's aimed at
var arena: FightArena        ## for rain on drop spots
var origin := Vector3.ZERO
var forward := Vector3.FORWARD   ## "Facing" with no shooter; a split's way on
var at_point := Vector3.INF  ## it goes there, wherever its target is by now (Fighter: your dash's side)
var depth := 0               ## splits of splits
var side := {}               ## a split of one of yours: whose it is (KitShot.side()), empty = an enemy's

var _burst := 0
var _wait := 0.0
var _aim := Vector3.ZERO     ## the first burst's aim (kept when re_aim is off)
var _rng := RandomNumberGenerator.new()
var leans := 0.0             ## its shots lean this much more (VolleyDef.leans, from the volley it is a burst of)
var _held := 0.0             # (seconds it has waited with this one)
var _checked := false        # (the row it's one of has looked already)
var _one := -1               # (which of its bursts is one of VolleyDef.one_is)
static var _last_one := {}   # (VolleyDef -> which it was the last time)


## Fire `v` from `origin` (or from `muzzle_` as it moves) at `target_`. Returns the volley
## (it frees itself when done), or null with no def or no shot.
static func start(v: VolleyDef, shooter_: Node3D, muzzle_: Node3D, target_: Node3D, arena_: FightArena,
		origin_: Vector3, forward_: Vector3, parent: Node, depth_ := 0, side_ := {}, at_point_ := Vector3.INF, wait := 0.0, leans_ := 0.0, checked := false) -> Volley:
	if v == null or v.shot == null or parent == null or not parent.is_inside_tree():
		return null
	var vo := Volley.new()
	vo.def = v
	vo.shooter = shooter_
	vo.muzzle = muzzle_
	vo.target = target_
	vo.arena = arena_
	vo.origin = origin_
	vo.forward = forward_.normalized() if forward_.length() > 0.01 else Vector3.FORWARD
	vo.depth = depth_
	vo.side = side_
	vo.at_point = at_point_
	vo.leans = leans_
	vo._checked = checked
	vo.name = "Volley"
	parent.add_child(vo)
	vo.add_to_group("volleys")
	if shooter_ is Fighter:
		var f := shooter_ as Fighter
		if v.stops_with_move:
			for s: Signal in [f.flinched, f.posture_broke, f.phase_changed, f.held]:
				s.connect(vo._cut.unbind(1) if s == f.phase_changed else vo._cut, CONNECT_ONE_SHOT)
		f.died.connect(vo._cut, CONNECT_ONE_SHOT)
	if wait > 0.0:   # (its first one in a moment)
		vo._wait = wait
	else:
		vo._fire()
	for more: Variant in v.also:
		if more is VolleyDef and more != v:
			start(more, shooter_, muzzle_, target_, arena_, origin_, forward_, parent, depth_, side_)
	return vo


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_fire()


## Its move was cut short (a flinch, a break, a phase change) or its shooter died: no more bursts.
func _cut() -> void:
	queue_free()


func _fire() -> void:
	if _burst >= def.repeats:
		queue_free()
		return
	_walled_at.clear()   # (the shooter moved since the last burst)
	if muzzle != null and is_instance_valid(muzzle) and muzzle.is_inside_tree():
		origin = muzzle.global_position
	if _in_the_way():
		return
	var other := _other()
	if other != null:
		start(other, shooter, muzzle, target, arena, origin, forward, get_parent(), depth, side, at_point, 0.0, leans + def.leans * _burst, true)
	elif def.aim >= 5:
		_rain()
	else:
		_burst_out()
	if other == null and def.shot.fire_sound != null and def.shot.draws <= 0.0:   # (a drawn one sounds as it flies off: KitShot)
		Sfx.play_def(def.shot.fire_sound, origin, 1.0, (shooter as Fighter).voice if is_instance_valid(shooter) and shooter is Fighter else 1.0)
	_burst += 1
	_wait = maxf(_wait, -get_physics_process_delta_time()) + def.every   # (what this one came late counts toward the next, or every gap would round up to a whole tick)
	if _burst >= def.repeats:
		queue_free()


# It would fly into something before it's at you (Mover.clear_shot: only where its shooter lives among pieces): a row waits for it, a single one isn't sent.
func _in_the_way() -> bool:
	if _checked or def.aim >= 2 or not _target_ok() or not is_instance_valid(shooter) or not shooter is Fighter or (shooter as Fighter).clear_shot(def, origin, at_point):
		_held = 0.0
		return false
	if def.repeats > 1 and _held < HOLDS:
		_held += get_physics_process_delta_time()
		_wait = 0.0
		return true
	_held = 0.0
	_burst += 1
	_wait = def.every
	if _burst >= def.repeats:
		queue_free()
	return true


func _target_ok() -> bool:
	return target != null and is_instance_valid(target) and target.is_inside_tree()


func _target_point() -> Vector3:
	return target.global_position + Vector3.UP * def.aim_up


## The way this burst goes, before its shape (the aim).
func _base_dir() -> Vector3:
	if _burst > 0 and not def.re_aim and _aim != Vector3.ZERO:
		return _aim
	var d := forward
	if at_point != Vector3.INF:
		d = at_point - origin
		_aim = d.normalized() if d.length() > 0.01 else forward
		return _aim
	match def.aim:
		0:   # at you
			if _target_ok():
				d = _target_point() - origin
		1:   # lead you
			if _target_ok():
				d = lead(def, origin, target)
		2:   # facing
			if shooter != null and is_instance_valid(shooter):
				d = -shooter.global_basis.z
		3:   # any way
			d = Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
		4:   # up
			d = Vector3.UP
	if def.past_you and shooter != null and is_instance_valid(shooter) and _target_ok() and d.dot(-shooter.global_basis.z) <= 0.0:
		d = -shooter.global_basis.z
	if def.level:
		d.y = 0.0
	d = d.normalized() if d.length() > 0.01 else Vector3.FORWARD
	_aim = d
	return d


## Where you'll be when the shot gets there (Foresight), and over it by what a lobbed one falls on the way.
## (Too far for its speed: as far as it gets, thrown half up.)
static func lead(v: VolleyDef, from: Vector3, who: Node3D) -> Vector3:
	var now := who.global_position
	var p := now + Vector3.UP * v.aim_up
	var spd := maxf(v.shot.speed * KitShot.speed_scale, 1.0)
	var at := p
	for i in 3 if v.shot.gravity <= 0.0 else 10:
		var t := from.distance_to(at) / spd
		if v.shot.gravity > 0.0:
			t = minf(t, spd * 1.4 / v.shot.gravity)
		var go := Foresight.at(who, t) - now
		go.y = clampf(go.y, -v.lead_up * t, v.lead_up * t)
		at = p + go + Vector3.UP * (0.5 * v.shot.gravity * t * t)
	return at - from


## What this burst is instead of its own shot (VolleyDef.one_is); null = its own.
func _other() -> VolleyDef:
	if not def.one_is.is_empty():
		if _one < 0:
			_one = _rng.randi() % def.repeats
			if def.repeats > 1 and _one == int(_last_one.get(def, -1)):
				_one = (_one + 1 + _rng.randi() % (def.repeats - 1)) % def.repeats
			_last_one[def] = _one
		if _burst == _one:
			return def.one_is[_rng.randi() % def.one_is.size()] as VolleyDef
	return null


## One burst: the shape's projectiles, all layers.
func _burst_out() -> void:
	var f := _base_dir()
	if def.turn != 0.0:
		f = f.rotated(Vector3.UP, deg_to_rad(def.turn * _burst))
	var r := f.cross(Vector3.UP)
	r = r.normalized() if r.length() > 0.01 else Vector3.RIGHT
	var u := r.cross(f).normalized()
	var spots := shape_of(def, f, r, u, _rng)
	for layer in def.layers:
		var slow := 1.0 - def.layer_slow * layer
		for s: Array in spots:
			var spd := def.shot.speed * KitShot.speed_scale * slow * (1.0 - _rng.randf() * def.speed_jitter)
			spawn(def.shot, origin + (s[0] as Vector3), (s[1] as Vector3) * spd)


## The shape of one burst, as [offset from the origin, direction] pairs (gaps taken out).
## f = its aim, r = right of it, u = up from it. Static: tests and the editor read it too.
static func shape_of(v: VolleyDef, f: Vector3, r: Vector3, u: Vector3, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var n := maxi(v.count, 1)
	match v.shape:
		1:   # fan
			for i in n:
				var a := 0.0 if n == 1 else deg_to_rad(-v.spread * 0.5 + v.spread * i / float(n - 1))
				out.append([Vector3.ZERO, f.rotated(u, a)])
		2:   # ring
			var flat := Vector3(f.x, 0.0, f.z)
			flat = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
			var side := flat.cross(Vector3.UP).normalized()
			var axis := (Vector3.UP * cos(deg_to_rad(v.tilt)) + side * sin(deg_to_rad(v.tilt))).normalized()
			for i in n:
				out.append([Vector3.ZERO, flat.rotated(axis, TAU * i / float(n))])
		3:   # cone (random inside it)
			var half := deg_to_rad(v.spread * 0.5)
			for i in n:
				var tip := acos(lerpf(1.0, cos(half), rng.randf()))
				var spin := rng.randf() * TAU
				var d := f.rotated(u, tip).rotated(f, spin)
				out.append([Vector3.ZERO, d.normalized()])
		4:   # sphere (evenly every way)
			var golden := PI * (3.0 - sqrt(5.0))
			for i in n:
				var y := 1.0 - 2.0 * (i + 0.5) / float(n)
				var rad := sqrt(maxf(1.0 - y * y, 0.0))
				var th := golden * i
				out.append([Vector3.ZERO, Vector3(cos(th) * rad, y, sin(th) * rad)])
		5:   # line
			for i in n:
				var x := 0.0 if n == 1 else -v.width * 0.5 + v.width * i / float(n - 1)
				out.append([r * x, f])
		6:   # grid (count across, rows high)
			var step := 0.0 if n == 1 else v.width / float(n - 1)
			for row in v.rows:
				for i in n:
					var x := -v.width * 0.5 + step * i if n > 1 else 0.0
					var y := (row - (v.rows - 1) * 0.5) * maxf(step, 0.8)
					out.append([r * x + u * y, f])
		7:   # hoop
			for i in n:
				var a := TAU * i / float(n)
				out.append([(r * cos(a) + u * sin(a)) * v.width * 0.5, f])
		_:   # single
			out.append([Vector3.ZERO, f])
	if v.gaps > 0 and v.shape in [1, 2, 5, 6, 7]:
		out = _cut_gaps(out, v, n, rng)
	return out


## Holes to slip through: `gaps` runs of `gap_width` places taken out (a grid: whole columns).
static func _cut_gaps(out: Array, v: VolleyDef, n: int, rng: RandomNumberGenerator) -> Array:
	var holes := {}
	var wraps := v.shape in [2, 7]   # (a ring and a hoop go round: a gap can cross the start)
	for g in v.gaps:
		var w := mini(v.gap_width, n - 1)
		var at := rng.randi_range(0, n - 1) if wraps else rng.randi_range(0, maxi(n - w, 0))
		for k in w:
			holes[(at + k) % n] = true
	if holes.size() >= n:   # (never all of it: there's always something to dodge)
		return out
	var kept: Array = []
	for i in out.size():
		if not holes.has(i % n):
			kept.append(out[i])
	return kept


## Drops from above: on you (anywhere within width/2 of you) or on the arena's drop spots.
## A mark shows where each lands for warn_time first.
func _rain() -> void:
	var points: Array[Vector3] = []
	if def.aim == 6 and arena != null and is_instance_valid(arena):
		var spots := arena.spots(ArenaSpot.Kind.DROP)
		spots.shuffle()
		for s in spots.slice(0, mini(def.count, spots.size())):
			points.append(s.global_position)
	if points.is_empty():
		var c := target.global_position if _target_ok() else origin
		for i in def.count:
			var a := _rng.randf() * TAU
			var d := sqrt(_rng.randf()) * def.width * 0.5
			points.append(c + Vector3(cos(a) * d, 0.0, sin(a) * d))
	var space := (get_parent() as Node3D).get_world_3d().direct_space_state if get_parent() is Node3D else null
	if space == null:
		return
	for p in points:
		var floor := _floor_under(space, p)
		var top := floor + Vector3.UP * def.rain_height
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(floor + Vector3.UP * 0.3, top, 1))
		if not up.is_empty():   # (indoors: it falls from just under the ceiling)
			top = (up["position"] as Vector3) + Vector3.DOWN * (def.shot.radius + 0.3)
		_drop_later(floor, top)


func _floor_under(space: PhysicsDirectSpaceState3D, p: Vector3) -> Vector3:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 30.0, 1))
	return hit["position"] if not hit.is_empty() else p


## The mark on the floor now, the drop after warn_time (it falls to arrive as the mark ends).
func _drop_later(floor: Vector3, top: Vector3) -> void:
	var parent := get_parent()
	var shot := def.shot
	var mark := _mark(shot.radius + 0.35 + shot.blast_radius * 0.5)
	mark.set_meta(&"from", shooter)   # (whose: a fight's end clears only its own fighters' marks)
	parent.add_child(mark)
	mark.global_position = floor + Vector3.UP * 0.03
	# The drop waits on the mark: clear the mark (a fight's end) and the drop never comes.
	var who: WeakRef = weakref(shooter) if shooter != null and is_instance_valid(shooter) else null
	var tgt: WeakRef = weakref(target) if _target_ok() else null
	var d := depth
	var s := side
	var fire := func() -> void:
		var holder := mark.get_parent()
		mark.queue_free()
		if holder == null or not holder.is_inside_tree() or (s.is_empty() and KitShot.alive >= KitShot.max_alive):
			return
		var k := KitShot.new()
		k.def = shot
		k.shooter = who.get_ref() as Node3D if who != null else null
		k.target = tgt.get_ref() as Node3D if tgt != null else null
		k.depth = d
		k.spawn_at = top
		k.take_side(s)
		k.velocity = Vector3.DOWN * maxf(shot.speed * KitShot.speed_scale, 1.0)
		holder.add_child(k)
	if def.warn_time <= 0.0:
		fire.call()
		return
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = def.warn_time
	t.autostart = true
	t.timeout.connect(fire)
	mark.add_child(t)


static var _mark_mesh: CylinderMesh

static func _mark(radius: float) -> MeshInstance3D:
	if _mark_mesh == null:
		_mark_mesh = CylinderMesh.new()
		_mark_mesh.top_radius = 1.0
		_mark_mesh.bottom_radius = 1.0
		_mark_mesh.height = 0.02
		_mark_mesh.radial_segments = 24
		var m := StandardMaterial3D.new()
		m.albedo_color = RAIN_MARK_COLOR
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true
		m.emission = Color(RAIN_MARK_COLOR, 1.0)
		_mark_mesh.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = _mark_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(radius, 1.0, radius)
	mi.add_to_group("volley_marks")
	return mi


## Fired against a wall (its muzzle through it): the shot would start behind the wall, so it
## isn't fired.
func _walled(at: Vector3) -> bool:
	var known: Variant = _walled_at.get(at)   # (a ring's shots mostly start at one point: one ray for them all)
	if known != null:
		return known
	var from: Vector3 = (shooter as Fighter)._chest()
	var space := (shooter as Node3D).get_world_3d().direct_space_state
	var walled := Combat.level_between(space, from, at)
	_walled_at[at] = walled
	return walled


var _walled_at := {}   # start point -> a wall between it and the shooter (this burst)


## One projectile, at `at`, going `vel`. Null when enemies have too many in the air already (yours always go).
func spawn(shot: ShotDef, at: Vector3, vel: Vector3) -> KitShot:
	if side.is_empty() and KitShot.alive >= KitShot.max_alive:
		return null
	if depth == 0 and is_instance_valid(shooter) and shooter is Fighter and _walled(at):
		return null
	var k := KitShot.new()
	k.def = shot
	k.shooter = shooter if shooter != null and is_instance_valid(shooter) else null
	k.source = k.shooter
	k.target = target if _target_ok() else null
	k.depth = depth
	k.spawn_at = at
	k.velocity = vel
	k.aims = def
	k.aside = at_point != Vector3.INF
	k.take_side(side)
	k.leans = leans + def.leans * _burst if shot.draws <= 0.0 else 0.0
	if depth == 0 and k.shooter is Fighter:
		k.swing = (k.shooter as Fighter).swing_of(shot)
		k.glinted = k.swing > 0 and (k.shooter as Fighter).glinting()
	get_parent().add_child(k)
	return k


## A fight is over: the projectiles, volleys still firing, rain marks, what shots left on the
## floor and clouds that `owners` made (an arena's own fighters) go; an enemy's whose shooter is
## gone goes too; yours and other fights' stay. No owners = everything (a new place, tests).
static func clear_all(tree: SceneTree, owners: Array = []) -> void:
	for g: String in ["kit_shots", "volleys", "volley_marks", "projectiles_left", ConditionCloud.GROUP]:
		for n: Node in tree.get_nodes_in_group(g):
			if owners.is_empty() or _made_by(n, owners):
				if n is CutSlit and not owners.is_empty():   # (the fight is over: nothing comes out of it any more, what was cut stays cut)
					(n as CutSlit).put_out()
				else:
					n.queue_free()


## Was `n` made by one of `owners` (its shooter, its maker), or by an enemy no longer there?
static func _made_by(n: Node, owners: Array) -> bool:
	if n.get("yours") == true:
		return false
	var who: Variant = n.get_meta(&"from") if n.has_meta(&"from") else null
	if who == null and "shooter" in n:
		who = n.get("shooter")
	if who == null and "by" in n:
		who = n.get("by")
	if who == null or not is_instance_valid(who):   # (a freed one also reads as null: the note it left says there was one)
		return n.has_meta(&"from") or not ("by" in n)   # (a shooter that's gone: an enemy's; a cloud nobody made: left alone)
	return owners.has(who)
