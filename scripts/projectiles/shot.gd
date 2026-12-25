class_name Shot
extends Projectile
## One projectile of an enemy's (docs/projectiles.md), flying by its ShotDef: speeding up or slowing, falling, homing, curving, weaving,
## stopping to aim again, bouncing. A punch or a perfect guard sends it back (unless its def says it can't be), the HUD warns of it, and a
## fight's end clears it. Walls stop it (what's behind them is safe); bodies don't. Volley makes them. (Plain ones can fly by the hundreds
## without a node each: ShotField. What happens to one of those is still said here.)
## It can also be YOURS (fire_yours: a weapon of yours, the Lab's test launcher). Friends online see a copy of those fly (`cosmetic`).
##
## Here is its flight (its speed and turns: ShotFlight). The rest of it, each in its own file: ShotShape (which part of it can hit), ShotLook (what you see), ShotOnYou (an
## enemy's getting to you), ShotOfYours (landing on an enemy), BulletChain (tossed bullets that ignite each other), ShotEnding (its blast,
## its split, what it leaves).

const HOME_UP := 1.2       ## one that comes back flies to this high over the feet of who threw it, metres
const CATCH_REACH := 1.3   ## one that comes back is caught this close (metres) to who threw it
const SLOWEST := 0.01      ## a file's speed counts as at least this: how fast one of yours flies is said as so many times it (fire_yours)
const DRAW_TURN := 140.0   ## one that's still being drawn turns to you no faster than this, degrees a second

static var alive := 0            ## how many of theirs fly now
## At most this many of the enemies' in the air at once (more are simply not fired): keeps a bullet
## storm cheap. Yours aren't counted and always fly.
static var max_alive := 500
static var speed_scale := 1.0    ## every enemy's shot flies this much faster (the Lab's enemy_shot_speed)
static var _ray: PhysicsRayQueryParameters3D   # (one query for every shot: made once, not per shot per tick)
static var _no_skip: Array[RID] = []

# What it is: set by who fires it, before it enters the tree.
var def: ShotDef
var shooter: Node3D           ## who fired it (its target, the death screen's name)
var target: Node3D            ## who it homes on / aims at again
var spawn_at := Vector3.ZERO  ## where it starts
var depth := 0                ## splits of splits: how deep
var aims: VolleyDef           ## (one that's drawn first: ShotDef.draws) how it's aimed as it flies off
var aside := false            ## it goes beside you on purpose, where you'd dash to: not one that's coming at you, and you didn't dodge it when it's past
var swing := 0                ## a cut off a fighter's blade: which of its swings (0 = not one of those)
var glinted := false          ## (such a cut) its moment to parry has been shown
var judged := false           ## (such a cut) it went past you, and its fighter knows

# Yours (fire_yours), and a friend's copy of theirs online (cosmetic): on your side, no warning.
var yours := false
var by_player: Player         ## who fired it: its hits are theirs
var weapon: WeaponDef         ## what it is: tags, conditions, effects, credit (null: just its own file)
var handler: WeaponHandler    ## told when it lands (tell_landed: the holder's landed event)
var action := &"fire"         ## which of your weapon's actions fired it (the rifle's grenade isn't its left mouse)
var moves := -1               ## what you were doing when you fired it (PlayerState flags)
var back_then: RefCounted     ## all of you when you fired it (PlayerState.Frozen: speed, moments, conditions): its effects read this
var head_mult := 1.0          ## its head / weak spot bonus, like a gun's
var speed_k := 1.0            ## its file's speeds times this (enemies' shots: speed_scale)
var damage_k := 1.0           ## its file's damage times this
var toss: TossDef             ## the tossed bullet you hit that became this one (null: it's no such bullet)
var links := 0                ## (that one) how many other bullets in the air it bounced off
var chasing := false          ## (that one) it had something to fly at
var only_shown := false       ## (cosmetic) a copy of an enemy's in a friend's fight that you watch (NetWatch): it does all it does but hit, and it isn't coming at you

var told := false             ## (only_shown) you can shoot it down all the same: the game it's from is told (NetWaves)

# How it's going.
var age := 0.0                ## seconds since it was fired
var ended_at := Vector3.ZERO   ## where
var ended := false            ## it's over: gone at the end of this tick
var coming_back := false      ## (ShotDef.returns_after) on its way back to who threw it
var caught := false           ## it came back and was caught (ended quietly)
var shot_down := false        ## you shot it in the air: the bigger blast (ShotDef.air_blast_radius)
var passed := {}              ## players who dashed through it (it doesn't hit them again)
var hit_this_leg: Array = []  ## (one that pierces) what it hit on this leg (out or back): each only once
var dead_hit: Array = []      ## dead bodies it went through on this leg (DeadBodies): each only once
var number := 0               ## (an enemy's) which one was fired first (ShotField.next_number)
var shooter_lost := false     ## (it flew with hundreds of others until now: ShotField) who fired it is no longer there
var unlit := false            ## (such a one) it had no light of its own, and gets none
var warn_in := 0.0            ## (yours) seconds until enemies are warned of it again
var way_kept := Vector3.ZERO  ## (one that's drawn first) the way it will fly
var _counts := false          # (it's one of the enemies' in the air: counted once, also if you send it back)
var _path := Vector3.ZERO     # (where it would be without its weave)
var _bounced := 0
var _drawn := false           # (one that's drawn first) it's finished, and off
var _paused := false          # (ShotDef.pause_after) it stopped...
var _resumed := false         # ...and went on
var _dir_kept := Vector3.FORWARD   # (...the way it was going)
var _back_at := 0.0           # (coming back) its age when it turned
var long := 0.0               ## (a long one) how long it is now
var stayed := false           ## (ShotDef.stays) it stuck, or hangs: it only waits now
var stays_on := Vector3.ZERO  ## ...the way what it stuck to faces (zero: it hangs)
var flies_from := 0.0         ## how old it was as it was let go (ShotDef.draws)
var waking := ShotStay.ASLEEP ## ...seconds until it goes off, once somebody came near
var held_by: Variant = null   ## ...what it's stuck to...
var held_at := Vector3.ZERO   ## ...and where on it
var surface := Vector3.ZERO   ## (ShotDef.crawls) the way the floor or wall under it faces (zero: it's in the air)
var circling := -1.0          ## (ShotDef.circles) seconds it has been going round who fired it; below 0: it doesn't
var circle_out := Vector3.ZERO   ## ...the way it was fired (ShotFlight.circle)
var _look: ShotLook
var _trail: ShotTrail
var _slit: CutSlit            # (a cut that opens the floor: ShotDef.slit) the line it leaves


func _enter_tree() -> void:
	_counts = not yours
	if _counts:
		alive += 1
		if number == 0:
			number = ShotField.next_number()


func _ready() -> void:
	add_to_group("projectiles")
	add_to_group("shots")
	_init_looks()
	radius = def.radius
	life = def.life
	damage = def.damage * damage_k
	if not yours and not only_shown:   # (as fast as the real one: it came with it)
		speed_k = speed_scale
	glow_light = false
	global_position = spawn_at
	_path = spawn_at
	long = def.long
	if ShotFlight.starts_round(def, shooter, spawn_at, depth):
		circling = 0.0
		circle_out = ShotFlight.circle_from(velocity, spawn_at, shooter.global_position)
	elif def.crawls:
		velocity = ShotCrawl.launch(velocity)
	if long > 0.0 and way_kept == Vector3.ZERO and velocity.length() > 0.0:   # (one that opens where it is still lies some way)
		way_kept = velocity.normalized()
	if def.look != null:
		var own_look := def.look.instantiate()
		if def is TossDef:
			(own_look as Node3D).scale = Vector3.ONE * (def as TossDef).look_size
		add_child(own_look)
	if def.draws > 0.0:
		if velocity.length() > 0.01 or way_kept == Vector3.ZERO:
			way_kept = velocity.normalized() if velocity.length() > 0.01 else -global_basis.z
		velocity = Vector3.ZERO
	_look = ShotLook.new(self)
	_ball = _look.strokes[0]
	_look.show_drawn()
	_look.fit()
	if def.trail_time > 0.0:
		_trail = ShotTrail.behind(self, def.trail_time, def.radius * 2.0 * def.trail_width, shown_color())
	if def.glow and not unlit:   # (the cap is shared with every other shot: Projectile.MAX_LIGHTS)
		_add_light(shown_color(), maxf(2.5, def.radius * 6.0))


func _exit_tree() -> void:
	if _counts:
		alive -= 1
	if is_instance_valid(_slit) and _slit.is_inside_tree() and _slit.state == CutSlit.Is.CUTTING:   # (it got you, or it was stopped: nothing comes of its line)
		_slit.put_out()
	super()   # (its light back to the shared cap)


# ---------------------------------------------------------------- what others ask it

func on_your_side() -> bool:
	return is_parried or yours or only_shown


func parryable() -> bool:
	return sendable(def)


## Can you send back an enemy's shot of this file?
static func sendable(d: ShotDef) -> bool:
	return d.flags & (HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE) == 0


func blockable() -> bool:
	return def.flags & HitInfo.UNBLOCKABLE == 0


func nearest(at: Vector3) -> Vector3:
	return ShotShape.nearest(self, at)


## Its file's damage times Enemy Damage (the Lab's).
func damage_to_you() -> float:
	return def.damage * Fighter.damage_scale


## The way it flies, or would (one that hangs still).
func way() -> Vector3:
	if velocity.length() > 0.01:
		return velocity.normalized()
	return way_kept if way_kept != Vector3.ZERO else -global_basis.z


## Still being drawn (ShotDef.draws): it hangs there and does nothing.
func drawing() -> bool:
	return def.draws > 0.0 and not _drawn and not is_parried


## Its colour: its own, but an enemy's that you can't send back is always the colour of that (AttackColors).
func shown_color() -> Color:
	return def.color if yours or parryable() else AttackColors.LOOK.only_dodge


## "Killed by": the enemy's name and the projectile's.
func killer() -> String:
	var who: String = shooter.get("title") if shooter != null and is_instance_valid(shooter) and shooter.get("title") != null else ""
	return ("%s %s" % [who.to_lower(), def.title()]).strip_edges()


## What it flies in: what comes of it goes there too.
func place() -> Node:
	return get_parent()


## In this colour, as big as it is now, lying that way if it doesn't move; its light, if it has one, in this colour too and reaching so far.
func looks_like(c: Color, light_reach: float, lies: Vector3) -> void:
	_look.tint(c)
	_look.lie(lies)
	_look.fit()
	if _light != null:
		_light.light_color = c
		_light.omni_range = light_reach


func target_ok() -> bool:
	return target != null and is_instance_valid(target) and target.is_inside_tree()


## The first thing in the air you can shoot (yours, or an enemy's not sent back yet) that a shot from `a` to `b` would hit (ShotDef.shoot_size), or null.
static func shootable_on(tree: SceneTree, a: Vector3, b: Vector3, skip: Shot = null) -> Shot:
	var best: Shot = null
	var best_d := INF
	for n: Node in tree.get_nodes_in_group("shots"):
		var s := n as Shot
		if s == null or s == skip or s.is_parried or (s.cosmetic and not s.told) or s.ended or s.def.shoot_size <= 0.0 or s.age < s.def.shoot_after:
			continue
		var at := Geometry3D.get_closest_point_to_segment(s.global_position, a, b)
		var d := a.distance_squared_to(at)
		if at.distance_to(s.global_position) <= s.def.shoot_size and d < best_d:
			best = s
			best_d = d
	return best


## The nearest tossed bullet of yours in the air that `hits` says yes to (its place, how close counts) ignites: a
## swing, a punch, a blast. One is enough: it goes through the others by itself. `from`: what hits it; a wall between
## and it doesn't. Returns whether one did.
static func ignite_where(tree: SceneTree, from: Vector3, hits: Callable) -> bool:
	var best: Shot = null
	var best_d := INF
	for node: Node in tree.get_nodes_in_group("shots"):
		var s := node as Shot
		if s == null or not s.yours or s.cosmetic or s.ended or not s.def is TossDef or s.age < s.def.shoot_after:
			continue
		var d := s.global_position.distance_to(from)
		if d < best_d and hits.call(s.global_position, s.def.shoot_size) and not Combat.level_between(s.get_world_3d().direct_space_state, from, s.global_position):
			best = s
			best_d = d
	if best != null:
		best.set_off()
	return best != null


# ---------------------------------------------------------------- what others do to it

## You shot it in the air: it goes off right there, bigger (a tossed bullet: it ignites).
func set_off() -> void:
	if ended:
		return
	if def is TossDef:
		BulletChain.ignite(self)
		return
	shot_down = true
	Telemetry.count("grenades_shot" if yours else "shots_shot_down")
	Fx.hitstop(0.05)
	if told:
		Net.waves.say_shot_down(shooter as Fighter if is_instance_valid(shooter) else null, global_position)
	end(global_position, Vector3.ZERO, false)


## Popped (the shotgun's blast): gone on the spot with a small burst. No blast, nothing split or
## left behind, no end sound (the gun plays one pop for all it cleared).
func pop() -> void:
	if ended:
		return
	ended = true
	ended_at = global_position
	puff_popped(global_position, shown_color(), radius)
	queue_free()


static func puff_popped(at: Vector3, color: Color, size: float) -> void:
	Fx.impact(at, color.lightened(0.4), maxf(size * 3.0, 0.6))


## Sent back. One that was hanging still (a waiting shot) goes at its own speed.
func parry(direction: Vector3, speed_mult: float, damage_mult: float, by: Player = null) -> void:
	if velocity.length() < 0.5:
		velocity = direction.normalized() * maxf(def.speed, 8.0)
	_resumed = true
	_drawn = true
	stayed = false
	circling = -1.0
	waking = ShotStay.ASLEEP
	_look.show_drawn()
	if is_instance_valid(_slit):
		_slit.put_out()
	if not is_parried and is_instance_valid(shooter) and shooter is Fighter:
		(shooter as Fighter).habits.answered("parries")
		(shooter as Fighter).cut_parried(swing)
	super.parry(direction, speed_mult, damage_mult, by)
	_look.tint(_mat_parried.albedo_color)


func show_parried(new_velocity: Vector3) -> void:
	super(new_velocity)
	_look.tint(_mat_parried.albedo_color)


## (only_shown) The real one was there and flew that way: this one goes on from there. `back`: they sent it back.
func goes_on_from(at: Vector3, new_velocity: Vector3, back := false) -> void:
	if ended:
		return
	if back:
		_resumed = true
		_drawn = true
		_look.show_drawn()
		if is_instance_valid(_slit):
			_slit.put_out()
		show_parried(new_velocity)
	else:
		if new_velocity.length() > 0.01:
			way_kept = new_velocity.normalized()
		if drawing():
			_lets_go()
		velocity = new_velocity
	global_position = at
	_path = at
	_look.fit()


## Stopped dead by a guard that can't send it back, or its fighter was opened: it's over at once, no blast, nothing comes of it.
func absorb() -> void:
	if ended:
		return
	ended = true
	ended_at = global_position
	super()


func _explode(at: Vector3, size: float) -> void:
	puff_absorbed(at, _look.color, size)
	queue_free()


static func puff_absorbed(at: Vector3, color: Color, size: float) -> void:
	Fx.impact(at, color.lightened(0.3), size * 2.0)


## Turn round and fly back to who threw it (its time is up, it hit a wall, or their weapon called it
## back). Piercing: on the way back it can hit each thing once more.
func come_back() -> void:
	if coming_back or ended:
		return
	coming_back = true
	_back_at = age
	hit_this_leg.clear()
	dead_hit.clear()


## It ends here, on what it hit (`struck`) or in the air, and then it's gone. What comes of it: ShotEnding.
func end(at: Vector3, normal: Vector3, struck: bool) -> void:
	if ended:
		return
	ended = true
	ended_at = at
	if toss != null:
		show_way(at)
	ShotEnding.play(self, at, normal, struck)
	queue_free()


## (A burning bullet) it got to `at`: its trail shows all the way there (it often takes less than a frame).
func show_way(at: Vector3) -> void:
	if _trail != null and is_instance_valid(_trail):
		_trail.show_way(spawn_at, at)


# ---------------------------------------------------------------- one tick of its flight

func _physics_process(delta: float) -> void:
	if ended:
		return
	age += delta
	if drawing():
		_draw(delta)
		return
	if not is_parried:
		if stayed:
			_wait(delta)
			return
		_grow(delta)
		if circling >= 0.0 and _go_round(delta):
			return
	life -= delta
	if life <= 0.0:
		time_up()
		return
	if def.stays == ShotStay.Kind.HANGS and not is_parried and age - flies_from >= def.hangs_after:
		way_kept = way()
		_stay(global_position, surface, lies_on())
		_look.fit()
		return
	if def.crawls and not is_parried and not coming_back:
		_crawl(delta)
		return
	if not is_parried:
		_steer(delta)
	elif not def.back_straight:
		velocity.y -= def.gravity * delta
	if coming_back and _catch():
		return
	var from := global_position
	_path += velocity * delta
	var to := _path + ShotFlight.weave(def, velocity, age)
	# The level first (walls, floors, ceilings): nothing behind it this tick can be hit.
	var wall := level_hit(from, to)
	if _meets_someone(from, to if wall.is_empty() else wall["position"], wall.is_empty(), delta):
		return
	if not wall.is_empty():
		_meets_level(wall)
		return
	global_position = to
	_look.fit()


## Its time is up: it ends where it is.
func time_up() -> void:
	if is_instance_valid(_slit):
		_slit.land(self, {})
	end(global_position, stays_on, stays_on != Vector3.ZERO)


# It grows as its file says, in width and in length.
func _grow(delta: float) -> void:
	if def.grows != 0.0:
		radius = ShotFlight.grown(def, radius, delta)
	if def.long_grows > 0.0 and long > 0.0 and long < def.long_to:
		long = minf(long + def.long_grows * delta, def.long_to)
		_look.show_drawn()


# Round who fired it (ShotDef.circles). False when that's over: it flies off this very tick.
func _go_round(delta: float) -> bool:
	circling += delta
	var there := ShotFlight.goes_round(shooter)
	if circling >= def.circle_time or not there:
		circling = -1.0
		age = delta
		flies_from = 0.0
		_path = global_position
		velocity = ShotFlight.off_the_circle(def, global_position, shooter.global_position if is_instance_valid(shooter) else spawn_at,
			_aim_point() if there and target_ok() else Vector3.INF, speed_k)
		if def.crawls:
			velocity = ShotCrawl.launch(velocity)
		return false
	var from := global_position
	var to := ShotFlight.circle(def, get_world_3d().direct_space_state, shooter.global_position, circle_out, circling, radius)
	velocity = (to - from) / delta
	_path = to
	if not _meets_someone(from, to, true, delta):
		global_position = to
		_look.fit()
	return true


# Along the floor and up the walls (ShotDef.crawls).
func _crawl(delta: float) -> void:
	if def.returns_after > 0.0 and age >= def.returns_after:
		come_back()
	var from := global_position
	var next := ShotCrawl.step(def, get_world_3d().direct_space_state, from, velocity, surface, radius, age, speed_k, _aim_point() if target_ok() else Vector3.INF, delta)
	velocity = next[1]
	surface = next[2]
	_path = next[0]
	var wall: Dictionary = next[3]
	if _meets_someone(from, _path if wall.is_empty() else wall["position"], wall.is_empty(), delta):
		return
	if not wall.is_empty():
		_meets_level(wall)
		return
	global_position = _path
	_look.fit()


## (One that runs along the floor) what's under it.
func lies_on() -> Node3D:
	if surface == Vector3.ZERO:
		return null
	return level_hit(global_position, global_position - surface * (radius + ShotCrawl.STEP)).get("collider") as Node3D


# It stays where it is from now on (ShotDef.stays), `on` something that faces `normal`, or in the air.
func _stay(at: Vector3, normal: Vector3, on: Node3D) -> void:
	stayed = true
	stays_on = normal
	life = def.stays_for
	velocity = Vector3.ZERO
	global_position = at
	_path = at
	held_by = on
	if on != null:
		held_at = on.global_transform.affine_inverse() * at


# It stays, until its time is up, somebody came near, or what it's stuck to is gone.
func _wait(delta: float) -> void:
	life -= delta
	waking = ShotStay.waking(def, global_position, waking, ShotStay.who_counts(get_tree(), yours) if def.wakes_near > 0.0 and not cosmetic else PackedVector3Array(), life, delta)
	if life <= 0.0 or waking == 0.0 or not ShotStay.holds(held_by):
		time_up()
		return
	var from := global_position
	var to := (held_by as Node3D).global_transform * held_at if held_by != null else from
	if not _meets_someone(from, to, true, delta):
		global_position = to
		_path = to
		_look.fit()


# Who's on its way from `from` to `to` (`open`: no wall ends it there). True when that ended it, or sent it back.
func _meets_someone(from: Vector3, to: Vector3, open: bool, delta: float) -> bool:
	if cosmetic:   # (a friend's copy: their game does the hitting)
		if only_shown and not is_parried:
			_cuts_the_floor(to)
		return false
	if is_parried:
		return ShotOfYours.hit_sent_back(self, from, to)
	if def is TossDef:   # (it harms nobody until you hit it)
		return false
	if toss != null and target is Shot:
		return BulletChain.reaches_next(self, from, to)
	return _meets_enemies(from, to, open, delta) if yours else _meets_you(from, to)


func _meets_enemies(from: Vector3, to: Vector3, open: bool, delta: float) -> bool:
	var other := shootable_on(get_tree(), from, to, self) if toss == null else null
	if other != null:   # (your arrow hit your grenade)
		other.set_off()
		if not def.pierce:
			end(other.global_position, Vector3.ZERO, true)
			return true
	if ShotOfYours.hit(self, from, to, open):
		return true
	ShotOfYours.warn(self, delta)
	return false


func _meets_you(from: Vector3, to: Vector3) -> bool:
	if AttackZones.on:
		for o in ShotShape.along(self):
			AttackZones.sphere(to + o, radius)
	if swing > 0:
		ShotOnYou.watch(self)
	if ShotOnYou.hit(self, from, to):
		return true
	_cuts_the_floor(to)
	return false


# The line it opens in the floor under it (ShotDef.slit), as far as `to`.
func _cuts_the_floor(to: Vector3) -> void:
	if def.slit != null and def.slit.on:
		if _slit == null:
			_slit = CutSlit.of(self)
		_slit.fly(self, to)


# It bounces off it, turns back, or ends on it.
func _meets_level(wall: Dictionary) -> void:
	if _bounced < def.bounces:
		_bounced += 1
		_bounce_off(wall, def.bounce_keep)
		return
	if def.stays != ShotStay.Kind.NO and not is_parried and not coming_back:
		way_kept = way()   # (it keeps pointing the way it went in)
		_stay((wall["position"] as Vector3) + (wall["normal"] as Vector3) * minf(radius, 0.15), wall["normal"], wall["collider"] as Node3D)
		if _look != null:   # (one that flies with hundreds has none: ShotField)
			_look.fit()
		return
	if def.returns_after > 0.0 and not coming_back and not is_parried:   # (a boomerang)
		_bounce_off(wall, 1.0)
		come_back()
		return
	var piece := wall["collider"] as ArenaPiece   # (breakable cover wears down under fire)
	if piece != null and piece.breakable and not cosmetic and not def is TossDef:
		piece.receive_hit(HitInfo.make(damage if yours else Combat.on_enemy(damage), velocity.normalized(), killer(), 0, def.tags))   # (theirs: counted in your health)
	if is_instance_valid(_slit):
		_slit.land(self, wall)
	if def.long > 0.0 and not yours:   # (a hall that keeps the cuts)
		WallCuts.mark(self, wall)
	end(wall["position"], wall["normal"], true)


func _bounce_off(wall: Dictionary, keeps: float) -> void:
	var normal: Vector3 = wall["normal"]
	velocity = velocity.bounce(normal) * keeps
	_path = (wall["position"] as Vector3) + normal * (radius + 0.02)
	global_position = _path


## The level between a and b (not bodies, not its shooter): the ray's hit, or {}.
func level_hit(a: Vector3, b: Vector3) -> Dictionary:
	return level_on(get_world_3d().direct_space_state, a, b)


static func level_on(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	if _ray == null:
		_ray = PhysicsRayQueryParameters3D.new()
		_ray.collision_mask = Layers.SOLID
	_ray.from = a
	_ray.to = b
	_ray.exclude = _no_skip
	var skip: Array[RID] = []
	for i in 6:
		var hit := space.intersect_ray(_ray)
		if hit.is_empty() or not (hit["collider"] is CharacterBody3D or hit["collider"] is RigidBody3D):
			return hit
		skip.append(hit["rid"])   # (a body in the way: look past it)
		_ray.exclude = skip
	return {}


# ---------------------------------------------------------------- where it goes

# Still being drawn: it hangs where it's cut into the air and turns to where you'll be; then it's off. Whoever draws it is opened or dies: gone.
func _draw(delta: float) -> void:
	var f := shooter as Fighter if is_instance_valid(shooter) else null
	if not yours and (f == null or f.health.is_dead or f.is_down()):
		pop()
		return
	if aims != null and target_ok():
		var want := Volley.lead(aims, global_position, target, speed_k)
		if aims.level:
			want.y = 0.0
		var ang := way_kept.angle_to(want)
		if want.length() > 0.5 and ang > 0.001 and ang < 3.1:
			way_kept = way_kept.slerp(want.normalized(), minf(deg_to_rad(DRAW_TURN) * delta / ang, 1.0)).normalized()
	if age >= def.draws:
		_lets_go()
	_look.show_drawn()
	_look.fit()


# It's drawn: off it flies.
func _lets_go() -> void:
	_drawn = true
	flies_from = age
	_path = global_position
	velocity = way_kept * def.speed * speed_k
	if def.fire_sound != null:
		var f := shooter as Fighter if is_instance_valid(shooter) else null
		Sfx.play_def(def.fire_sound, global_position, 1.0, f.voice if f != null else 1.0)


# Its velocity this tick.
func _steer(delta: float) -> void:
	if def.returns_after > 0.0 and not coming_back:
		if age >= def.returns_after:
			come_back()
		elif def.out_slow > 0.0 and velocity.length() > 0.01:   # (it slows toward the far end)
			velocity = velocity.normalized() * def.speed * speed_k * (1.0 - def.out_slow * age / def.returns_after)
			return
	if coming_back:
		_fly_back()
		return
	if def.pause_after > 0.0 and not _resumed and _pauses():
		return
	var speed := velocity.length()
	if toss != null and speed >= 0.001:
		velocity = BulletChain.steer(self, velocity / speed) * speed
	velocity = ShotFlight.steer(def, velocity, global_position, age, speed_k, _aim_point() if def.homing > 0.0 and target_ok() else Vector3.INF, delta)


# It stops, hangs there a moment and goes on (ShotDef.pause_after). True while it hangs.
func _pauses() -> bool:
	if age >= def.pause_after and not _paused:
		_paused = true
		_dir_kept = velocity.normalized() if velocity.length() > 0.01 else -global_basis.z
		velocity = Vector3.ZERO
	if _paused and age >= def.pause_after + def.pause_for:
		_resumed = true
		var dir := (_aim_point() - global_position).normalized() if def.then_aim and target_ok() else _dir_kept
		velocity = dir * (def.then_speed if def.then_speed > 0.0 else def.speed) * speed_k
	return _paused and not _resumed


# On its way back: straight at who threw it, speeding up; nothing else steers it.
func _fly_back() -> void:
	var home := _return_point()
	if home == Vector3.INF:
		return
	velocity = ShotFlight.back_home(def, global_position, home, age, _back_at, speed_k)


# Where it flies back to: the eyes of who threw it (a friend's copy: their figure), or INF when
# they're gone (then it flies on until its life runs out).
func _return_point() -> Vector3:
	if by_player != null and is_instance_valid(by_player) and by_player.is_inside_tree():
		return by_player.camera.global_position + Vector3.DOWN * 0.3
	if shooter != null and is_instance_valid(shooter) and shooter.is_inside_tree():
		return shooter.global_position + Vector3.UP * HOME_UP
	return Vector3.INF


# Back at them: caught (it ends quietly: no blast, no split, nothing left). True when it was.
func _catch() -> bool:
	var home := _return_point()
	if home == Vector3.INF or global_position.distance_to(home) > CATCH_REACH + velocity.length() / Engine.physics_ticks_per_second:
		return false
	caught = true
	ended = true
	queue_free()
	return true


func _aim_point() -> Vector3:
	if toss != null:
		return BulletChain.spot_on(self, target, toss)
	return ShotFlight.goal_on(target)


# ---------------------------------------------------------------- yours

## Fire `shot` as yours, from `from` along `dir`: a weapon of yours (or the Lab's test launcher,
## `by`) as `weapon_` (null: just the file). `target_` is what a homing or re-aiming file
## goes for. `speed` / `damage` / `head`: the file's speed and damage times these, and its
## head bonus. Online, friends see a copy fly. Returns it, or null (nobody to fire it).
static func fire_yours(shot: ShotDef, p: Player, weapon_: WeaponDef, from: Vector3, dir: Vector3, by: WeaponHandler = null,
		target_: Node3D = null, speed := 1.0, damage_ := 1.0, head := 1.0) -> Shot:
	if shot == null or p == null or not p.is_inside_tree():
		return null
	var k := Shot.new()
	k.def = shot
	k.yours = true
	k.by_player = p
	k.weapon = weapon_
	k.handler = by
	k.moves = p.state.flags if p.state != null else -1
	k.back_then = p.state.frozen() if p.state != null else null
	k.shooter = p
	k.target = target_
	k.speed_k = speed
	k.damage_k = damage_
	k.head_mult = head
	k.spawn_at = from
	k.velocity = dir.normalized() * maxf(maxf(shot.speed, SLOWEST) * speed, 0.5)   # (a tossed bullet with no Forward Speed still goes up)
	p.get_parent().add_child(k)
	if shot.fire_sound != null:
		Sfx.play_def(shot.fire_sound, from)
	Net.send_event("your_shot", [shot.resource_path, from, k.velocity, speed])
	return k


## A friend's shot of theirs, online: the same file flying the same way, hurting nobody (their
## game does the hitting). It bursts where theirs does, splits the same, leaves nothing.
static func show_theirs(shot: ShotDef, parent: Node, from: Vector3, vel: Vector3, speed: float) -> Shot:
	if shot == null or parent == null or alive >= max_alive:
		return null
	var k := Shot.new()
	k.def = shot
	k.yours = true
	k.cosmetic = true
	k.speed_k = speed
	k.spawn_at = from
	k.velocity = vel
	parent.add_child(k)
	if shot.fire_sound != null:
		Sfx.play_def(shot.fire_sound, from)
	return k


## Whose side it's on and how its hits land, for a split to carry on (Volley.start's `side`).
func side() -> Dictionary:
	if not yours:
		return {}
	return {"by_player": by_player, "weapon": weapon, "handler": handler, "moves": moves, "back_then": back_then, "head_mult": head_mult,
		"speed_k": speed_k, "damage_k": damage_k, "cosmetic": cosmetic, "action": action}


## Take the side another of yours was on (a split of it). Before it enters the tree.
func take_side(s: Dictionary) -> void:
	if s.is_empty():
		return
	yours = true
	var p: Variant = s.get("by_player")
	by_player = p as Player if p != null and is_instance_valid(p) else null
	weapon = s.get("weapon") as WeaponDef
	var h: Variant = s.get("handler")
	handler = h as WeaponHandler if h != null and is_instance_valid(h) else null
	moves = int(s.get("moves", -1))
	back_then = s.get("back_then") as RefCounted
	head_mult = float(s.get("head_mult", 1.0))
	speed_k = float(s.get("speed_k", 1.0))
	damage_k = float(s.get("damage_k", 1.0))
	cosmetic = bool(s.get("cosmetic", false))
	action = StringName(s.get("action", &"fire"))
	if by_player == null and not cosmetic:   # (its shooter is gone: it can't be anyone's hit)
		cosmetic = true
