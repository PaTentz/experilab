class_name Combat
extends RefCounted
## Every hit of yours goes through here: strike() (a weapon's) and strike_bare() (a punch, a slam, a parried shot) take a
## Strike, add the weapon's effects, put it in the shared language (HitInfo) and land it. The first half answers what
## anything that hits asks about a body: its shape, its middle, its weak spot, is the level in the way. A body is any
## node in the group "enemies" (or "hittable") with a take_hit(); it can describe its shape with
## get_hit_capsule() -> [a, b, radius], without it it gets the practice target's.

const DEFAULT_RADIUS := 0.6

## Your health (100) per 1 damage on an enemy (a pistol shot is 10): what hurts you and enemies alike
## (hazards, lava, burning, enemy shots sent back) is counted in your health, and on an enemy it's
## divided by this (the Lab's shared_hits_on_enemies).
static var your_health_per_damage := 2.0
static var now := Strike.new()   ## the hit landing right now (an empty Strike between hits): what's hit reads it


# ---------------------------------------------------------------- bodies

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
	if enemy is Fighter:
		return (enemy as Fighter).get_hit_capsule()
	if enemy.has_method("get_hit_capsule"):
		return enemy.call("get_hit_capsule")
	var base := (enemy as Node3D).global_position
	return [base + Vector3.UP * 0.6, base + Vector3.UP * 1.6, DEFAULT_RADIUS]


## Every shape your hits can land on, each [segment start, segment end, radius]: its body parts where an enemy has them
## (FighterDef.hits_on_parts), otherwise its one capsule.
static func hit_capsules(enemy: Node) -> Array:
	if enemy is Fighter:
		return (enemy as Fighter).get_hit_capsules()
	if enemy.has_method("get_hit_capsules"):
		return enemy.call("get_hit_capsules")
	return [hit_capsule(enemy)]


## A shot that finds this flies on through it: the standing shape of an enemy whose hits land on its body parts (only
## they take shots; you still bump into it).
static func shots_pass(collider: Object) -> bool:
	return collider is Fighter and (collider as Fighter).hit_on_parts()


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


## What of the enemy's body is nearest to where `eye` looks (-Z), on the side of it you see: where your fist goes in.
static func looked_at(enemy: Node3D, eye: Transform3D) -> Vector3:
	var look := -eye.basis.z.normalized()
	var aim := eye.origin + look * maxf((center(enemy) - eye.origin).dot(look), 0.5)
	var least := INF
	var out := center(enemy)
	for c: Array in hit_capsules(enemy):
		var p := Geometry3D.get_closest_point_to_segment(aim, c[0], c[1])
		var off := p.distance_to(aim) - float(c[2])
		if off < least:
			least = off
			out = p + (aim - p).limit_length(float(c[2]) * 0.7) - look * float(c[2]) * 0.6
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


## "In front of you" for something this many degrees across (a slash, the guard, a punch): the smallest dot of your way and the way to a
## thing that is still in it.
static func cone(degrees_across: float) -> float:
	return cos(deg_to_rad(clampf(degrees_across, 0.0, 360.0) * 0.5))   # (more than all round is still all round)


## Is there level geometry between a and b? (what's in the way of a sight, a hit, a blast)
static func level_between(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, target: Node = null) -> bool:
	return not level_hit(space, a, b, target).is_empty()


## The first piece of the level on the way from a to b ({position, normal, collider...}), {} if there's none. Bodies
## share the level's physics layer: they (enemies, loose things) are flown through. With a `target`, the way ends at it.
static func level_hit(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, target: Node = null) -> Dictionary:
	if a.distance_squared_to(b) < 0.0001:
		return {}
	var q := PhysicsRayQueryParameters3D.create(a, b, Layers.SOLID)
	var skip: Array[RID] = []
	for i in 6:
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return {}
		var c: Object = hit["collider"]
		if target != null and (c == target or (c is Node and target.is_ancestor_of(c))):
			return {}   # (reached the target itself)
		if not (c is CharacterBody3D or c is RigidBody3D):
			return hit
		skip.append(hit["rid"])
	return {}


## Distance from a point to the enemy's surface (negative = inside).
static func surface_distance(enemy: Node, to: Vector3) -> float:
	var best := INF
	for c: Array in hit_capsules(enemy):   # (once: some bodies work theirs out)
		best = minf(best, Geometry3D.get_closest_point_to_segment(to, c[0], c[1]).distance_to(to) - float(c[2]))
	return best


# ---------------------------------------------------------------- dealing a hit

## A number counted in your health, as damage on an enemy.
static func on_enemy(amount: float) -> float:
	return amount / maxf(your_health_per_damage, 0.01)


## Every hit of yours goes through here. `kind`: the way it lands, a HitKind id (resources/hit_kinds/): &"hit"
## (a shot), &"punch" (a punch or a cut), &"hook" (a punch at the end of the grapple), &"parry" (a parried shot),
## &"slam" (a ground slam). `with`: what is hitting (Strike); null = what's armed now. While it lands it is
## Combat.now, its `kind` said. Whatever the target answers to is used (a punch on something that only takes
## hits is a hit).
static func strike(t: Object, kind: StringName, amount: float, at: Vector3, with: Strike = null) -> HitResult:
	var before := now
	var s := with if with != null else now
	var kind_before := s.kind
	s.kind = kind
	now = s
	var lender := s.weapon if s.weapon != null else (_held_def() if s.bare else null)   # (the weapon whose effects it gets)
	var r := _deliver(t, amount, at) if lender == null or lender.effects.is_empty() else _with_effects(lender, t, amount, at)
	s.kind = kind_before
	now = before
	return r


## A hit that isn't a weapon's own: a punch, a hook punch, a slam landing, a parried shot. It
## keeps its own tags and credit, and the weapon in your hands adds the effects that tick its
## kind (WeaponEffect.on). Otherwise the same as strike().
static func strike_bare(t: Object, kind: StringName, amount: float, at: Vector3, with: Strike = null) -> HitResult:
	var s := (with if with != null else now).copy()
	s.bare = true
	return strike(t, kind, amount, at, s)


## Combat.now lands on `t`: an enemy on the fight kit gets it whole (receive_hit), anything else through the first
## method its kind answers to that it has, else take_hit.
static func _deliver(t: Object, amount: float, at: Vector3) -> HitResult:
	if t.has_method("receive_hit"):
		return t.call("receive_hit", hit_info(now.kind, amount, at))
	for m: String in HitKinds.of(now.kind).answers:
		if t.has_method(m):
			return t.call(m, amount, at)
	return t.call("take_hit", amount, at)


## Combat.now with the effects of a weapon (WeaponDef.effects; `lender`: its own, or the one in your hands for
## a bare hit): each one that applies now (its "when", about you; a thrown or flying thing: what you did when it left
## you) changes the hit, then it lands like any other. Every target gets the damage; enemies on the fight kit get
## the rest too.
static func _with_effects(lender: WeaponDef, t: Object, amount: float, at: Vector3) -> HitResult:
	var p := Players.local()
	var base := now
	var you: Variant = base.back_then if base.back_then != null else (p.state if p != null else null)   # (a projectile: you when it left you)
	var body := WeaponEffect.body_of(t)   # (what it lands on: a weak spot, an opening, its conditions)
	var facts := WeaponEffect.facts_of(t, at)
	var conds: Variant = body.get("conditions") if body != null else null
	var s := base.copy()
	var mult := 1.0
	var words: Array[WeaponEffect] = []
	for e: WeaponEffect in lender.effects:
		if e == null or not e.applies(you, base.kind, base.moves, base.weapon != null, facts, conds):
			continue
		if p != null:
			p.effect_applied.emit(e)   # (recordings count it)
		if e.word != "":
			words.append(e)
		mult *= e.damage_mult
		_add_effect(s, e)
	now = s
	var r := _deliver(t, amount * mult, at)
	now = base
	if r != null and r.damage > 0.0:
		_say_words(words, at)
	return r


## What an effect adds to a hit, besides its damage.
static func _add_effect(s: Strike, e: WeaponEffect) -> void:
	s.posture_mult *= e.posture_mult
	s.crit = s.crit or e.crit
	for w: String in e.add_tags:
		s.tag(w)
	for c: ConditionDef in e.builds:
		s.builds[c] = float(s.builds.get(c, 0.0)) + float(e.builds[c])


static func _say_words(words: Array[WeaponEffect], at: Vector3) -> void:
	if words.is_empty():
		return
	var tree := Engine.get_main_loop() as SceneTree
	var fx: Node = tree.root.get_node_or_null("Fx") if tree != null else null   # (autoloads by name: Combat compiles before them)
	if fx == null:
		return
	for e: WeaponEffect in words:
		fx.call("word", at + Vector3.UP * 0.5, e.word, e.word_color)


## The weapon in your hands (for strike_bare), null if there's no player.
static func _held_def() -> WeaponDef:
	var p := Players.local()
	return p.arsenal.def() if p != null and p.gun != null else null


## Combat.now in the shared language (docs/hits.md): what it is (its tags plus the way it lands: a punch or cut is
## "melee", a slam "slam"...), how hard it pushes posture, where from, who dealt it with what. Enemies built on the
## fight kit get this (receive_hit).
static func hit_info(kind: StringName, amount: float, at: Vector3) -> HitInfo:
	var s := now
	var tags := s.tags.duplicate()
	var more := HitKinds.of(kind).tags.duplicate()   # (the way it lands)
	if s.source != &"":
		more.append(String(s.source))
	for w: String in more:
		if not tags.has(w):
			tags.append(w)
	var p := Players.local()
	var from := Vector3.ZERO
	if p != null:
		from = at - p.global_position
		from = from.normalized() if from.length() > 0.01 else Vector3.ZERO
	if s.travel != Vector3.ZERO:   # (a projectile: the way it flew)
		from = s.travel.normalized()
	var h := HitInfo.make(amount, from, String(s.source) if s.source != &"" else String(kind), 0, tags)
	h.posture = amount * your_health_per_damage * s.posture_mult   # (posture bars count in your health, like shared hits: a pistol shot pushes 20)
	h.at = at
	h.kind = kind
	h.by = p
	h.weapon = s.weapon
	h.action = s.action
	h.head_mult = s.head_mult
	h.build = s.builds.duplicate()
	h.push = s.push
	h.lift = s.lift
	h.pull = s.pull
	h.cut = s.cut
	h.throws = s.throws
	h.hit_sparks = s.hit_sparks if s.hit_sparks != null else (s.weapon.hit_sparks if s.weapon != null else null)
	h.crit = s.crit
	if s.moves >= 0:
		h.moves = s.moves
	elif p != null and p.state != null:
		h.moves = p.state.flags
	if Conditions.test_build != null:   # (the Lab's test: every hit of yours builds it)
		h.build[Conditions.test_build] = float(h.build.get(Conditions.test_build, 0.0)) + Conditions.test_amount
	return h


## (tests, and anything striking without its own Strike) Make `def` the weapon of the hits that
## follow; disarm() when done. Game code hands a Strike to strike() instead.
static func arm(def: WeaponDef, action := &"") -> void:
	now = Strike.of(def, action)


static func disarm() -> void:
	now = Strike.new()
