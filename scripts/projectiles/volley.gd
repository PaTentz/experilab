class_name Volley
extends Node
## One volley being fired (docs/projectiles.md): it turns a VolleyDef into projectiles: its
## shape (fan, ring, cone, sphere, line, grid, hoop; gaps, layers), its aim (at you, leading
## you, facing, any way, up; rain: VolleyRain), its repeats (turning each burst: spirals). A fighter's move
## starts one with shoot() on its animation; a projectile's split starts one where it ends.

var def: VolleyDef
var shooter: Node3D          ## who fires it (a Fighter, or null: a split of a dead one's shot)
var muzzle: Node3D           ## where it comes from as it repeats (null: `origin` stays put)
var target: Node3D           ## who it's aimed at
var arena: FightArena        ## for rain on drop spots
var origin := Vector3.ZERO
var forward := Vector3.FORWARD   ## "Facing" with no shooter; a split's way on
var at_point := Vector3.INF  ## it goes there, wherever its target is by now (Fighter: your dash's side)
var depth := 0               ## splits of splits
var side := {}               ## a split of one of yours: whose it is (Shot.side()), empty = an enemy's

var _burst := 0
var _wait := 0.0
var _aim := Vector3.ZERO     # (the first burst's aim, kept when re_aim is off)
var _walled_at := {}         # start point -> a wall between it and the shooter (this burst)
var _rng := RandomNumberGenerator.new()


## Fire `v` from `origin_` (or from `muzzle_` as it moves) at `target_` (or at `at_point_`), in `wait` seconds, and with it what it says goes
## along. Returns the volley (it frees itself when done), or null with no def or no shot.
static func start(v: VolleyDef, shooter_: Node3D, muzzle_: Node3D, target_: Node3D, arena_: FightArena,
		origin_: Vector3, forward_: Vector3, parent: Node, depth_ := 0, side_ := {}, at_point_ := Vector3.INF, wait := 0.0) -> Volley:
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
	vo.name = "Volley"
	parent.add_child(vo)
	vo.add_to_group("volleys")
	if shooter_ is Fighter:
		stop_with(vo.queue_free, shooter_ as Fighter, v.stops_with_move)
	if wait > 0.0:
		vo._wait = wait
	else:
		vo._fire()
	for more: Variant in v.also:
		if more is VolleyDef and more != v:
			start(more, shooter_, muzzle_, target_, arena_, origin_, forward_, parent, depth_, side_, at_point_, wait)
	return vo


## `stops` is called once `f` dies, or (`with_move`) its move is cut short, or it flinches, breaks or changes phase after it.
static func stop_with(stops: Callable, f: Fighter, with_move: bool) -> void:
	if with_move:
		for s: Signal in [f.move_cut, f.flinched, f.posture_broke, f.held]:
			s.connect(stops, CONNECT_ONE_SHOT)
		f.phase_changed.connect(stops.unbind(1), CONNECT_ONE_SHOT)
	f.died.connect(stops, CONNECT_ONE_SHOT)


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_fire()


func _fire() -> void:
	if _burst >= def.repeats:
		queue_free()
		return
	_walled_at.clear()   # (the shooter moved since the last burst)
	if muzzle != null and is_instance_valid(muzzle) and muzzle.is_inside_tree():
		origin = muzzle.global_position
	if def.from_floor:
		origin = _on_the_floor()
	if def.rains():
		VolleyRain.fall(self, _rng)
	else:
		_burst_out()
	if def.shot.fire_sound != null and def.shot.draws <= 0.0 and not def.shot is BeamDef:   # (a drawn one sounds as it flies off: Shot; a beam as it burns)
		Sfx.play_def(def.shot.fire_sound, origin, 1.0, (shooter as Fighter).voice if is_instance_valid(shooter) and shooter is Fighter else 1.0)
	_burst += 1
	_wait = maxf(_wait, -get_physics_process_delta_time()) + def.every   # (what this one came late counts toward the next, or every gap would round up to a whole tick)
	if _burst >= def.repeats:
		queue_free()


# On the floor under where it's fired from (in the air, with none under it: right there).
func _on_the_floor() -> Vector3:
	var at := muzzle.global_position if muzzle != null and is_instance_valid(muzzle) and muzzle.is_inside_tree() else origin
	var hit := Shot.level_on((get_parent() as Node3D).get_world_3d().direct_space_state, at, at + Vector3.DOWN * 12.0)
	return at if hit.is_empty() else (hit["position"] as Vector3) + (hit["normal"] as Vector3) * (def.shot.radius + 0.05)


func target_ok() -> bool:
	return target != null and is_instance_valid(target) and target.is_inside_tree()


# ---------------------------------------------------------------- its aim

# The way this burst goes, before its shape.
func _base_dir() -> Vector3:
	if _burst > 0 and not def.re_aim and _aim != Vector3.ZERO:
		return _aim
	if at_point != Vector3.INF:
		_aim = (at_point - origin).normalized() if (at_point - origin).length() > 0.01 else forward
		return _aim
	var faces := -shooter.global_basis.z if shooter != null and is_instance_valid(shooter) else Vector3.ZERO
	var d := forward
	match def.aim:
		VolleyDef.Aim.AT_YOU:
			if target_ok():
				d = target.global_position + Vector3.UP * def.aim_up - origin
		VolleyDef.Aim.LEAD_YOU:
			if target_ok():
				d = lead(def, origin, target, speed_of(side))
		VolleyDef.Aim.FACING:
			if faces != Vector3.ZERO:
				d = faces
		VolleyDef.Aim.ANY_WAY:
			d = Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
		VolleyDef.Aim.UP:
			d = Vector3.UP
	if def.past_you and faces != Vector3.ZERO and target_ok() and d.dot(faces) <= 0.0:
		d = faces
	if def.level:
		d.y = 0.0
	_aim = d.normalized() if d.length() > 0.01 else Vector3.FORWARD
	return _aim


## Where you'll be when the shot gets there (Foresight), and over it by what a lobbed one falls on the way.
## (Too far for its speed: as far as it gets, thrown half up.) `speed_k`: how fast it flies, times its file's speed.
static func lead(v: VolleyDef, from: Vector3, who: Node3D, speed_k := Shot.speed_scale) -> Vector3:
	var now := who.global_position
	var p := now + Vector3.UP * v.aim_up
	var spd := maxf(v.shot.speed * speed_k, 1.0)
	var at := p
	for i in 3 if v.shot.gravity <= 0.0 else 10:
		var t := from.distance_to(at) / spd
		if v.shot.gravity > 0.0:
			t = minf(t, spd * 1.4 / v.shot.gravity)
		var go := Foresight.at(who, t) - now
		go.y = clampf(go.y, -v.lead_up * t, v.lead_up * t)
		go = Foresight.over_floor(who, now + go) - now
		at = p + go + Vector3.UP * (0.5 * v.shot.gravity * t * t)
	return at - from


# ---------------------------------------------------------------- its shape

# One burst: the shape's projectiles, all layers.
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
			var spd := def.shot.speed * speed_of(side) * slow * (1.0 - _rng.randf() * def.speed_jitter)
			_spawn(origin + (s[0] as Vector3), (s[1] as Vector3) * spd, s[1])


## The shape of one burst, as [offset from the origin, direction] pairs (gaps taken out).
## f = its aim, r = right of it, u = up from it.
static func shape_of(v: VolleyDef, f: Vector3, r: Vector3, u: Vector3, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var n := maxi(v.count, 1)
	match v.shape:
		VolleyDef.Shape.FAN:
			for i in n:
				var a := 0.0 if n == 1 else deg_to_rad(-v.spread * 0.5 + v.spread * i / float(n - 1))
				out.append([Vector3.ZERO, f.rotated(u, a)])
		VolleyDef.Shape.RING:
			var flat := Vector3(f.x, 0.0, f.z)
			flat = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
			var beside := flat.cross(Vector3.UP).normalized()
			var axis := (Vector3.UP * cos(deg_to_rad(v.tilt)) + beside * sin(deg_to_rad(v.tilt))).normalized()
			for i in n:
				out.append([Vector3.ZERO, flat.rotated(axis, TAU * i / float(n))])
		VolleyDef.Shape.CONE:   # (at random inside it)
			var half := deg_to_rad(v.spread * 0.5)
			for i in n:
				var tip := acos(lerpf(1.0, cos(half), rng.randf()))
				var spin := rng.randf() * TAU
				var d := f.rotated(u, tip).rotated(f, spin)
				out.append([Vector3.ZERO, d.normalized()])
		VolleyDef.Shape.SPHERE:   # (evenly every way)
			var golden := PI * (3.0 - sqrt(5.0))
			for i in n:
				var y := 1.0 - 2.0 * (i + 0.5) / float(n)
				var rad := sqrt(maxf(1.0 - y * y, 0.0))
				var th := golden * i
				out.append([Vector3.ZERO, Vector3(cos(th) * rad, y, sin(th) * rad)])
		VolleyDef.Shape.LINE:
			for i in n:
				var x := 0.0 if n == 1 else -v.width * 0.5 + v.width * i / float(n - 1)
				out.append([r * x, f])
		VolleyDef.Shape.GRID:   # (count across, rows high)
			var step := 0.0 if n == 1 else v.width / float(n - 1)
			for row in v.rows:
				for i in n:
					var x := -v.width * 0.5 + step * i if n > 1 else 0.0
					var y := (row - (v.rows - 1) * 0.5) * maxf(step, 0.8)
					out.append([r * x + u * y, f])
		VolleyDef.Shape.HOOP:
			for i in n:
				var a := TAU * i / float(n)
				out.append([(r * cos(a) + u * sin(a)) * v.width * 0.5, f])
		_:   # single
			out.append([Vector3.ZERO, f])
	if v.gaps > 0 and v.shape in VolleyDef.WITH_GAPS:
		out = _cut_gaps(out, v, n, rng)
	return out


# Holes to slip through: `gaps` runs of `gap_width` places taken out (a grid: whole columns).
static func _cut_gaps(out: Array, v: VolleyDef, n: int, rng: RandomNumberGenerator) -> Array:
	var holes := {}
	var goes_round := v.shape == VolleyDef.Shape.RING or v.shape == VolleyDef.Shape.HOOP   # (a gap can cross where it starts)
	for g in v.gaps:
		var w := mini(v.gap_width, n - 1)
		var at := rng.randi_range(0, n - 1) if goes_round else rng.randi_range(0, maxi(n - w, 0))
		for k in w:
			holes[(at + k) % n] = true
	if holes.size() >= n:   # (never all of it: there's always something to dodge)
		return out
	var kept: Array = []
	for i in out.size():
		if not holes.has(i % n):
			kept.append(out[i])
	return kept


# ---------------------------------------------------------------- its shots

## How fast the shots of a volley of `whose` side (Volley.side) fly, times their file's speed: yours as fast as the shot they come from,
## an enemy's by Enemy Shot Speed.
static func speed_of(whose: Dictionary) -> float:
	return float(whose.get("speed_k", Shot.speed_scale))


# One projectile, at `at`, going `vel`. None when enemies have too many in the air already (yours always go), or when a wall is between its
# shooter and where it would start (its muzzle is through it). `way`: where it points, also when it doesn't move.
func _spawn(at: Vector3, vel: Vector3, way: Vector3) -> void:
	if side.is_empty() and Shot.alive >= Shot.max_alive:
		return
	var f := shooter as Fighter if depth == 0 and is_instance_valid(shooter) else null
	var theirs := is_instance_valid(shooter) and shooter is Fighter and (shooter as Fighter).strings != null   # (online, a friend's game runs it: here its shots only show)
	if f != null and _walled(f, at):
		return
	var by := shooter if shooter != null and is_instance_valid(shooter) else null
	var who := target if target_ok() else null
	if def.shot is BeamDef:
		if side.is_empty() and not theirs:
			Beam.fire(def, get_parent(), by, muzzle if is_instance_valid(muzzle) else null, who, at, vel if vel.length() > 0.001 else way, depth == 0)
		return
	var swing := f.swing_of(def.shot) if f != null else 0
	if side.is_empty() and swing == 0 and not theirs and ShotField.fire(get_parent(), def.shot, by, who, at, vel, depth, at_point != Vector3.INF):
		return
	var k := Shot.new()
	k.def = def.shot
	k.shooter = by
	k.source = by
	k.target = who
	k.depth = depth
	k.spawn_at = at
	k.velocity = vel
	if def.shot.long > 0.0 and vel.length() < 0.001:
		k.way_kept = way
	k.aims = def
	k.aside = at_point != Vector3.INF
	k.take_side(side)
	if theirs:
		k.cosmetic = true
		k.only_shown = true
		k.told = true
	k.swing = swing
	k.glinted = swing > 0 and f.parry_window.open
	get_parent().add_child(k)


func _walled(f: Fighter, at: Vector3) -> bool:
	if not _walled_at.has(at):   # (a ring's shots mostly start at one point: one ray for them all)
		_walled_at[at] = Combat.level_between(f.get_world_3d().direct_space_state, f.body.chest(), at)
	return _walled_at[at]


# ---------------------------------------------------------------- a fight's end

## A fight is over: the projectiles, volleys still firing, rain marks, what shots left on the
## floor and clouds that `owners` made (an arena's own fighters) go; an enemy's whose shooter is
## gone goes too; yours and other fights' stay. No owners = everything (a new place, tests).
static func clear_all(tree: SceneTree, owners: Array = []) -> void:
	ShotField.clear(owners)
	for g: String in ["shots", "volleys", "volley_marks", "projectiles_left", EnemyThing.GROUP, ConditionCloud.GROUP]:
		for n: Node in tree.get_nodes_in_group(g):
			if owners.is_empty() or _made_by(n, owners):
				if n is CutSlit and not owners.is_empty():   # (the fight is over: nothing comes out of it any more, what was cut stays cut)
					(n as CutSlit).put_out()
				else:
					n.queue_free()


# Was `n` made by one of `owners` (its shooter, its maker), or by an enemy no longer there?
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
