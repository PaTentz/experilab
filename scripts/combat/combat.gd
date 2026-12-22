class_name Combat
extends RefCounted
## Shared helpers for anything damageable (group "enemies", has take_hit()).
## Enemies can describe their body with get_hit_capsule() -> [a, b, radius];
## without it they get the practice-target capsule.

const DEFAULT_RADIUS := 0.6


static func enemies(tree: SceneTree) -> Array[Node]:
	return tree.get_nodes_in_group("enemies")


## What a punch, cut or slam lands on: the enemies, plus things that only react to being hit
## (group "hittable": the Consultant). Lunges, aim assist and the threat reader stay on enemies.
static func hittables(tree: SceneTree) -> Array[Node]:
	var out := enemies(tree)
	out.append_array(tree.get_nodes_in_group("hittable"))
	return out


## [segment start, segment end, radius] in world space.
static func hit_capsule(enemy: Node) -> Array:
	if enemy.has_method("get_hit_capsule"):
		return enemy.call("get_hit_capsule")
	var base := (enemy as Node3D).global_position
	return [base + Vector3.UP * 0.6, base + Vector3.UP * 1.6, DEFAULT_RADIUS]


## Every shape your hits can land on, each [segment start, segment end, radius]: its body parts where an enemy has them
## (FighterDef.hits_on_parts), otherwise its one capsule.
static func hit_capsules(enemy: Node) -> Array:
	if enemy.has_method("get_hit_capsules"):
		return enemy.call("get_hit_capsules")
	return [hit_capsule(enemy)]


## A shot that finds this flies on through it: the standing shape of an enemy whose hits land on its body parts (only
## they take shots; you still bump into it).
static func shots_pass(collider: Object) -> bool:
	return collider is Fighter and (collider as Fighter).hit_on_parts()


## A body part's shape as [segment start, segment end, radius], grow metres bigger all round: a box becomes the capsule
## along its longest side that holds it, a sphere a ball.
static func shape_capsule(cs: CollisionShape3D, grow := 0.0) -> Array:
	var xf := cs.global_transform
	var s := cs.shape
	var c := xf.origin
	if s is SphereShape3D:
		return [c, c, (s as SphereShape3D).radius * xf.basis.get_scale().x + grow]
	var half := Vector3.ZERO
	if s is BoxShape3D:
		half = (s as BoxShape3D).size * 0.5
	elif s is CapsuleShape3D:
		half = Vector3((s as CapsuleShape3D).radius, (s as CapsuleShape3D).height * 0.5, (s as CapsuleShape3D).radius)
	elif s is CylinderShape3D:
		half = Vector3((s as CylinderShape3D).radius, (s as CylinderShape3D).height * 0.5, (s as CylinderShape3D).radius)
	else:
		return [c, c, 0.3 + grow]
	var axes := [xf.basis.x * half.x, xf.basis.y * half.y, xf.basis.z * half.z]
	var lengths: Array = axes.map(func(v: Vector3) -> float: return v.length())
	var k: int = lengths.find(lengths.max())
	var r := 0.0
	for i in 3:
		if i != k:
			r = maxf(r, lengths[i])
	var along: Vector3 = (axes[k] as Vector3).normalized() * maxf(float(lengths[k]) - r, 0.0)
	return [c - along, c + along, r + grow]


static func center(enemy: Node) -> Vector3:
	var c := hit_capsule(enemy)
	return (c[0] + c[1]) * 0.5


## Where a hit with these `tags` and this `head` bonus hurts it most: its weak spot or head, whole ones only, and
## none on the far side of it seen `from` there (a weak back, from the front). Nothing that hurts more than its body:
## its middle.
static func weak_spot(enemy: Node3D, from: Vector3, tags: PackedStringArray, head: float) -> Vector3:
	var f := enemy as Fighter
	var best := center(enemy)
	var mid := best
	var most := 1.0
	var has_head := false
	if f != null:
		for p in f.parts:
			has_head = has_head or p.crit
			var m := p.mult_for(tags) * (head if p.crit else 1.0)
			var s := p.spot() if not p.is_broken else []
			if m <= most or s.is_empty():
				continue
			var off := ((s[0] as Vector3) - mid) * Vector3(1, 0, 1)
			if off.length() < 0.2 or off.dot((from - mid) * Vector3(1, 0, 1)) > 0.0:
				best = s[0]
				most = m
	var head_from: float = f.def.head_height if f != null and f.def != null else (float(enemy.get("head_height")) if enemy.get("head_height") != null else 0.0)
	if not has_head and head_from > 0.0 and head > most:   # (no head of its own: whatever is above that height)
		var cap := hit_capsule(enemy)
		var top: float = maxf((cap[0] as Vector3).y, (cap[1] as Vector3).y) + float(cap[2])
		if top > enemy.global_position.y + head_from:
			best.y = (top + enemy.global_position.y + head_from) * 0.5
	return best


static func is_alive(enemy: Node) -> bool:
	var h := enemy.get_node_or_null("HealthComponent") as HealthComponent
	return h == null or not h.is_dead


## Can your hit land on it right now? Alive, and not during the run's 3-2-1 countdown.
## Every place that hands out your damage (gun, punch, sword, slam, parried shots) asks this.
static func can_hurt(enemy: Node) -> bool:
	if not is_alive(enemy):
		return false
	return Run.current == null or not Run.current.in_countdown()   # (no group search: every hit of yours asks)


## Closest point on the enemy's body to a point (for punches, explosions): on the middle line of the shape of it that's nearest.
static func closest_point(enemy: Node, to: Vector3) -> Vector3:
	var best := INF
	var out := Vector3.ZERO
	for c: Array in hit_capsules(enemy):
		var p := Geometry3D.get_closest_point_to_segment(to, c[0], c[1])
		var d := p.distance_to(to) - float(c[2])
		if d < best:
			best = d
			out = p
	return out


## Can a hit from `from` (a blast, a slam, a cut, a punch) reach `t`, or is the level in the way
## (a wall, a floor, a ceiling)? Clear to its nearest point or its middle = it reaches; bodies
## (you, enemies) never block. Indoors this keeps hits from going through walls.
static func reaches(from: Vector3, t: Node) -> bool:
	var n := t as Node3D
	if n == null or not n.is_inside_tree():
		return true
	var space := n.get_world_3d().direct_space_state
	for to: Vector3 in [closest_point(t, from), center(t)]:
		if not level_between(space, from, to, n):
			return true
	return false


## The way to send something from `from` (a shot you hit back): toward the enemy nearest the middle of your view (`eye`,
## `forward`), if it is near enough to it (`near`: the smallest dot that still counts, 1 = dead on), else straight ahead.
static func aimed_way(tree: SceneTree, from: Vector3, eye: Vector3, forward: Vector3, near: float) -> Vector3:
	var best := Vector3.ZERO
	for t in enemies(tree):
		if not is_alive(t):
			continue
		var at := center(t)
		var dot := (at - eye).normalized().dot(forward)
		if dot > near:
			near = dot
			best = at
	return (best - from).normalized() if best != Vector3.ZERO else forward


## Is there level geometry (layer 1, not a body) between a and b?
static func level_between(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, target: Node = null) -> bool:
	if a.distance_squared_to(b) < 0.0001:
		return false
	var q := PhysicsRayQueryParameters3D.create(a, b, Layers.SOLID)
	var skip: Array[RID] = []
	for i in 6:
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return false
		var c: Object = hit["collider"]
		if target != null and (c == target or (c is Node and target.is_ancestor_of(c))):
			return false   # (reached the target itself)
		if not (c is CharacterBody3D or c is RigidBody3D):
			return true
		skip.append(hit["rid"])
	return false


## Distance from a point to the enemy's surface (negative = inside).
static func surface_distance(enemy: Node, to: Vector3) -> float:
	var best := INF
	for c: Array in hit_capsules(enemy):   # (once: some bodies work theirs out)
		best = minf(best, Geometry3D.get_closest_point_to_segment(to, c[0], c[1]).distance_to(to) - float(c[2]))
	return best


# ---------------------------------------------------------------- attack zones
## Every check that can hurt the player reports its shape here on the tick it runs,
## for the Lab's hitbox view and attack timeline. Off (the default) = no cost.
## Shapes: {"k": "cyl"/"sphere"/"box", ...}; y values are world heights.

static var zones_on := false
static var _zones: Array = []
static var last_zone_tick := -1   ## physics tick of the newest check (the timeline compares it)


static func _add_zone(z: Dictionary, hold: float) -> void:
	if not zones_on:
		return
	var tick := Engine.get_physics_frames()
	var now := Time.get_ticks_msec()
	if tick != last_zone_tick:   # first check of a new tick: drop the old ones (once, not per check)
		_zones = _zones.filter(func(o: Dictionary) -> bool: return now < int(o["until"]))
	z["tick"] = tick
	last_zone_tick = tick
	z["until"] = now + int(hold * 1000.0)
	_zones.append(z)


## Upright cylinder around `at` (only x/z used) between two world heights.
static func zone_cylinder(at: Vector3, r: float, y_low: float, y_high: float, hold := 0.0) -> void:
	if not zones_on:   # (off: no dictionary made; every shot calls this each tick)
		return
	_add_zone({"k": "cyl", "c": Vector3(at.x, y_low, at.z), "r": r, "h": y_high - y_low}, hold)



static func zone_sphere(at: Vector3, r: float, hold := 0.0) -> void:
	if not zones_on:
		return
	_add_zone({"k": "sphere", "c": at, "r": r}, hold)


static func zone_box(center: Vector3, size: Vector3) -> void:
	if not zones_on:
		return
	_add_zone({"k": "box", "c": center, "s": size}, 0.0)


## Zones checked this tick (plus held ones).
static func live_zones() -> Array:
	var tick := Engine.get_physics_frames()
	var now := Time.get_ticks_msec()
	return _zones.filter(func(o: Dictionary) -> bool: return o["tick"] == tick or now < int(o["until"]))



## Your health (100) per 1 damage on an enemy (a pistol shot is 10): what hurts you and enemies alike
## (hazards, lava, burning, enemy shots sent back) is counted in your health, and on an enemy it's
## divided by this (the Lab's shared_hits_on_enemies).
static var your_health_per_damage := 2.0


## A number counted in your health, as damage on an enemy.
static func on_enemy(amount: float) -> float:
	return amount / maxf(your_health_per_damage, 0.01)



static var now := Strike.new()   ## the hit landing right now (an empty Strike between hits): what's hit reads it
static var slamming := false     ## a ground slam is landing on what's being hit right now (strike &"slam")
static var striking := &""       ## the kind of hit landing right now (strike's kind; a slam: &"slam"), "" between hits


## (tests, and anything striking without its own Strike) Make `def` the weapon of the hits that
## follow; disarm() when done. Game code hands a Strike to strike() instead.
static func arm(def: WeaponDef) -> void:
	now = Strike.of(def)


static func disarm() -> void:
	now = Strike.new()


## The hit being dealt, in the shared language (docs/boss_kit.md, 3): what it is (the strike's
## tags plus the way it lands: a punch or cut is "melee", a slam "slam"...), how hard it pushes
## posture, where from. Enemies built on the fight kit get this (receive_hit).
static func hit_info(kind: StringName, amount: float, at: Vector3, extra := 1) -> HitInfo:
	var s := now
	var tags := s.tags.duplicate()
	var more := HitKinds.of(kind).tags.duplicate()   # (the way it lands: HitKind)
	if slamming:
		more.append_array(HitKinds.of(&"slam").tags)
	if s.source != &"":
		more.append(String(s.source))
	for w: String in more:
		if not tags.has(w):
			tags.append(w)
	var from := Vector3.ZERO
	var tree := Engine.get_main_loop() as SceneTree
	var p := tree.get_first_node_in_group("player") as Node3D if tree != null else null
	if p != null:
		from = at - p.global_position
		from = from.normalized() if from.length() > 0.01 else Vector3.ZERO
	if s.travel != Vector3.ZERO:   # (a projectile: the way it flew)
		from = s.travel.normalized()
	var h := HitInfo.make(amount, from, String(s.source) if s.source != &"" else String(kind), 0, tags)
	h.posture = amount * your_health_per_damage * s.posture_mult   # (posture bars count in your health, like shared hits: a pistol shot pushes 20)
	h.at = at
	h.kind = kind
	h.head_mult = s.head_mult
	h.extra = extra
	h.by = p
	h.build = s.builds.duplicate()
	h.push = s.push
	h.lift = s.lift
	h.pull = s.pull
	h.cut = s.cut
	h.throws = s.throws
	h.hit_sparks = s.hit_sparks if s.hit_sparks != null else (s.weapon.hit_sparks if s.weapon != null else null)
	if s.moves >= 0:
		h.moves = s.moves
	elif p is Player and (p as Player).state != null:
		h.moves = (p as Player).state.flags
	if s.crit:
		h.crit = true
	if Conditions.test_build != null:   # (the Lab's test: every hit of yours builds it)
		h.build[Conditions.test_build] = float(h.build.get(Conditions.test_build, 0.0)) + Conditions.test_amount
	return h


## Every weapon hits through here: kind is a HitKind id (resources/hit_kinds/): &"hit" (a shot),
## &"punch" (a punch or a cut), &"hook" (a punch at the end of the grapple), &"parry" (a parried
## shot; extra = its strength), &"slam" (a ground slam landing: a hit, with `slamming` true meanwhile).
## `with`: what is hitting (Strike); null = what's armed now. While it lands it is Combat.now.
## Whatever the target answers to is used (a punch on something that only takes hits is a hit).
static func strike(t: Object, kind: StringName, amount: float, at: Vector3, extra := 1, with: Strike = null) -> HitResult:
	var was := now
	if with != null:
		now = with
	var r := _land(t, kind, amount, at, extra, false)
	now = was
	return r


## A hit that isn't a weapon's own: a punch, a hook punch, a slam landing, a parried shot. It
## keeps its own tags and credit, and the weapon in your hands adds the effects that tick its
## kind (WeaponEffect.on). Otherwise the same as strike().
static func strike_bare(t: Object, kind: StringName, amount: float, at: Vector3, extra := 1, with: Strike = null) -> HitResult:
	var s := (with if with != null else now).copy()
	s.bare = true
	return strike(t, kind, amount, at, extra, s)


static func _land(t: Object, kind: StringName, amount: float, at: Vector3, extra: int, effects_done: bool) -> HitResult:
	if not effects_done:
		var fx := now.weapon if now.weapon != null else (_held_def() if now.bare else null)
		if fx != null and not fx.effects.is_empty():
			return _strike_with_effects(fx, now.weapon != null, t, kind, amount, at, extra)
	if kind == &"slam":   # a hit that knows it's a slam (Combat.slamming: what it lands on can ask)
		slamming = true
		var rs := _land(t, &"hit", amount, at, extra, true)
		slamming = false
		return rs
	var was := striking
	striking = &"slam" if slamming else kind
	var r: HitResult
	if t.has_method("receive_hit"):   # an enemy on the fight kit: one hit, in the shared language
		r = t.call("receive_hit", hit_info(kind, amount, at, extra))
	else:   # (anything else: the first method the kind answers to that it has, else take_hit)
		var how := &"take_hit"
		for m: String in HitKinds.of(kind).answers:
			if t.has_method(m):
				how = StringName(m)
				break
		r = t.call(how, amount, at)
	striking = was
	return r


## A hit of a weapon with effects (WeaponDef.effects): each one that applies now (its "when",
## about you; a thrown or flying thing: what you did when it left you) changes the hit, then it
## lands like any other. Every target gets the damage; enemies on the fight kit get the rest too.
static func _strike_with_effects(fx: WeaponDef, own: bool, t: Object, kind: StringName, amount: float, at: Vector3, extra: int) -> HitResult:
	var tree := Engine.get_main_loop() as SceneTree
	var p := tree.get_first_node_in_group("player") as Player if tree != null else null
	var base := now
	var st: Variant = base.back_then if base.back_then != null else (p.state if p != null else null)   # (a projectile: you when it left you)
	var s := base.copy()
	var mult := 1.0
	var pm := 1.0
	var body := WeaponEffect.body_of(t)   # (what it lands on: a weak spot, an opening, its conditions)
	var facts := WeaponEffect.facts_of(t, at)
	var conds: Variant = body.get("conditions") if body != null else null
	var words: Array[WeaponEffect] = []
	for e: WeaponEffect in fx.effects:
		if e == null or not e.applies(st, striking_kind(kind), base.moves, own, facts, conds):
			continue
		if p != null:
			p.effect_applied.emit(e)   # (recordings count it)
		if e.word != "":
			words.append(e)
		mult *= e.damage_mult
		pm *= e.posture_mult
		s.crit = s.crit or e.crit
		for w: String in e.add_tags:
			s.tag(w)
		for c: ConditionDef in e.builds:
			s.builds[c] = float(s.builds.get(c, 0.0)) + float(e.builds[c])
	s.posture_mult *= pm
	now = s
	var r := _land(t, kind, amount * mult, at, extra, true)
	now = base
	var fx_node: Node = tree.root.get_node_or_null("Fx") if tree != null else null   # (autoloads by name: Combat compiles before them)
	if r != null and r.damage > 0.0 and fx_node != null:
		for e: WeaponEffect in words:
			fx_node.call("word", at + Vector3.UP * 0.5, e.word, e.word_color)
	return r


## The kind an effect sees: a slam landing counts as a slam, whatever carries it.
static func striking_kind(kind: StringName) -> StringName:
	return &"slam" if slamming else kind


## The weapon in your hands (for strike_bare), null if there's no player.
static func _held_def() -> WeaponDef:
	var tree := Engine.get_main_loop() as SceneTree
	var p := tree.get_first_node_in_group("player") as Player if tree != null else null
	return p.arsenal.def() if p != null and p.gun != null else null
