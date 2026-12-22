class_name KitShot
extends Projectile
## One projectile fired by a fight-kit enemy (docs/projectiles.md), flying by its ShotDef:
## speeding up or slowing, falling, homing, curving, weaving, stopping to aim again, bouncing;
## ending in a blast, a split into a new volley, or something left on the floor. It is a
## Projectile, so a punch or a perfect guard sends it back (unless its def says it can't be),
## the HUD warns of it, and a fight's end clears it. Walls stop it (and what's behind them is
## safe); bodies don't.
## It can also be YOURS (fire_yours: a weapon of yours, the Lab's test launcher): then it hits
## what you'd hit with a gun, through the same ray (heads, weak spots, body parts, friends
## online), as your weapon (its words, conditions and effects), with what you were doing when
## you fired it; enemies see it coming; friends online see a copy of it fly (`cosmetic`).

## At most this many of the enemies' in the air at once (more are simply not fired): keeps a bullet
## storm cheap. Yours aren't counted and always fly.
static var max_alive := 500
## Every shot's speed times this (the Lab's enemy_shot_speed).
static var speed_scale := 1.0

static var alive := 0   ## how many of theirs fly now
var _body: ShotBody   ## what it looks like (ShotDef.body_now)
static var _mats := {}     ## colour -> material

var def: ShotDef
var shooter: Node3D          ## who fired it (its target, the death screen's name)
var target: Node3D           ## who it homes on / aims at again
var depth := 0               ## splits of splits: how deep (splits stop at 3)
var spawn_at := Vector3.ZERO  ## where it starts (set before it enters the tree)
var _age := 0.0
var _path := Vector3.ZERO    ## where it would be without its weave
var _bounced := 0
var _paused := false
var _resumed := false
var _ended := false
var swing := 0       ## a cut off a fighter's blade: which of its swings (0 = not one of those)
var glinted := false ## (such a cut) its moment to parry has been shown
var aside := false   ## it goes beside you on purpose, where you'd dash to: not one that's coming at you, and you didn't dodge it when it's past
var aims: VolleyDef  ## (a drawn one: ShotDef.draws) how it's aimed as it flies off
var _drawn := false  # (a drawn one) it's finished, and off
var _judged := false # (such a cut) it went past you, and its fighter knows
var _passed := {}   ## players who dashed through it (it doesn't hit them again)

## Yours (fire_yours), and a friend's copy of theirs online (cosmetic): on your side, no warning.
var yours := false
var by_player: Player        ## (yours) who fired it: its hits are theirs
var weapon: WeaponDef        ## (yours) what it is: tags, conditions, effects, credit (null: just its own file)
var handler: WeaponHandler   ## (yours) told when it lands (tell_landed: the holder's landed event)
var moves := -1              ## (yours) what you were doing when you fired it (PlayerState flags)
var back_then: RefCounted    ## (yours) all of you when you fired it (PlayerState.Frozen: speed, moments, conditions): its effects read this
var action := &"fire"        ## (yours) which of your weapon's actions fired it (the rifle's grenade isn't its left mouse)
var shot_down := false       ## (yours) you shot it in the air: the bigger blast (ShotDef.air_blast_radius)
var head_mult := 1.0         ## (yours) its head / weak spot bonus, like a gun's
var speed_k := 1.0           ## (yours) its file's speeds times this (enemies' shots: the Lab's enemy_shot_speed)
var damage_k := 1.0          ## (yours) its file's damage times this
var _warn_t := 0.0
var coming_back := false     ## (a shot that comes back: ShotDef.returns_after) on its way back to who threw it
var caught := false          ## it came back and was caught (ended quietly)
var _hit_leg: Array = []     ## (a piercing shot) what it hit on this leg (out or back): each only once
var _back_at := 0.0           ## (a shot that comes back) its age when it turned

## A tossed bullet you hit became this one: the file it came from (TossDef.ignites; null: it's no such bullet).
var toss: TossDef
var _trail: ShotTrail
var _slit: CutSlit            ## (a cut that opens the floor: ShotDef.slit) the line it leaves
var links := 0                ## how many other bullets in the air it bounced off

## A boomerang is caught this close (metres) to the one it flies back to.
const CATCH_REACH := 1.3


var _counts := false   # (it's one of the enemies' shots in the air: counted once, also if you send it back)


func _enter_tree() -> void:
	_counts = not yours
	if _counts:
		alive += 1


func _ready() -> void:
	add_to_group("projectiles")
	add_to_group("kit_shots")
	_init_looks()
	radius = def.radius
	life = def.life
	damage = def.damage * damage_k
	if not yours:
		speed_k = speed_scale
	glow_light = false
	global_position = spawn_at
	_path = spawn_at
	if def.look != null:
		var own_look := def.look.instantiate()
		if def is TossDef:
			(own_look as Node3D).scale = Vector3.ONE * (def as TossDef).look_size
		add_child(own_look)
	_ball = MeshInstance3D.new()
	_body = def.body_now()
	_ball.mesh = _body.mesh   # (one mesh per body file, shared by every shot with it)
	_tint(shown_color())
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball.visible = def.look == null
	add_child(_ball)
	for i in _strokes() - 1:
		var b := MeshInstance3D.new()
		b.mesh = _body.mesh
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visible = _ball.visible
		add_child(b)
		_more.append(b)
	_tint(_color)
	if def.draws > 0.0:
		_way_kept = velocity.normalized() if velocity.length() > 0.01 else -global_basis.z
		velocity = Vector3.ZERO
	_shape_look()
	_fit_look()
	if def.trail_time > 0.0:
		_trail = ShotTrail.behind(self, def.trail_time, def.radius * 2.0 * def.trail_width, shown_color())
	if def.glow:   # (the cap is shared with every other shot: Projectile.MAX_LIGHTS)
		_add_light(shown_color(), maxf(2.5, def.radius * 6.0))


func _exit_tree() -> void:
	if _counts:
		alive -= 1
	if is_instance_valid(_slit) and _slit.is_inside_tree() and _slit.state == CutSlit.Is.CUTTING:   # (it got you, or it was stopped: nothing comes of its line)
		_slit.put_out()
	super()   # (its light back to the shared cap)


func on_your_side() -> bool:
	return is_parried or yours


# Its colour, on its own material or the plain glowing one.
func _tint(c: Color) -> void:
	_color = c
	for b: MeshInstance3D in [_ball] + _more:
		if _body.material != null:
			b.material_override = _body.material
			b.set_instance_shader_parameter(&"colour", c)
		else:
			b.material_override = _mat_for(c)


var _color := Color.WHITE   ## (its colour now: yours once you sent it back)


## Half of a long one, from its middle to one end: across its flight, turned by its slant (zero for the others).
func half_long() -> Vector3:
	if def.long <= 0.0:
		return Vector3.ZERO
	var way := _way()
	return _across(way).rotated(way, deg_to_rad(def.slant)) * def.long * 0.5


# The way it flies, or would (one that hangs still).
func _way() -> Vector3:
	if velocity.length() > 0.01:
		return velocity.normalized()
	return _way_kept if _way_kept != Vector3.ZERO else -global_basis.z

var _way_kept := Vector3.ZERO


static func _across(way: Vector3) -> Vector3:
	var side := way.cross(Vector3.UP)
	return side.normalized() if side.length() > 0.01 else Vector3.RIGHT


const CROSS := [-45.0, -135.0]   ## (a cross) how its two cuts lie, on top of its slant: each is drawn from its upper end down
const RING_PARTS := 24           ## (a ring) it hits as this many straight pieces

# How many cuts it's drawn with.
func _strokes() -> int:
	return CROSS.size() if def.long > 0.0 and def.shape == 1 else 1


# The straight pieces it's made of, from its middle: a start and an end each.
func _pieces() -> PackedVector3Array:
	if def.long <= 0.0:
		return PackedVector3Array()
	var way := _way()
	var half := _across(way).rotated(way, deg_to_rad(def.slant)) * def.long * 0.5
	var out := PackedVector3Array()
	match def.shape:
		1:
			for turn: float in CROSS:
				var h := half.rotated(way, deg_to_rad(turn))
				out.append(-h)
				out.append(h)
		2:
			for i in RING_PARTS:
				out.append(half.rotated(way, TAU * i / RING_PARTS))
				out.append(half.rotated(way, TAU * (i + 1) / RING_PARTS))
		_:
			out.append(-half)
			out.append(half)
	return out


func nearest(at: Vector3) -> Vector3:
	var pieces := _pieces()
	var best := global_position
	var best_d := INF
	for i in range(0, pieces.size(), 2):
		var p := Geometry3D.get_closest_point_to_segment(at, global_position + pieces[i], global_position + pieces[i + 1])
		if p.distance_squared_to(at) < best_d:
			best = p
			best_d = p.distance_squared_to(at)
	return best


# Places along all of it, close enough together that nobody fits between.
func _along() -> PackedVector3Array:
	var pieces := _pieces()
	if pieces.is_empty():
		return PackedVector3Array([Vector3.ZERO])
	var out := PackedVector3Array()
	for i in range(0, pieces.size(), 2):
		var n := ceili(pieces[i].distance_to(pieces[i + 1]) / maxf(radius + 0.25, 0.1)) + 1
		for k in n:
			out.append(pieces[i].lerp(pieces[i + 1], k / float(n - 1)))
	return out


const LOOK_ROUND := 1.6   ## (a long one) it's tested against a body this far along it, both ways from its nearest place...
const LOOK_STEP := 0.2    ## ...in steps of this many metres

# Where along it a hit on a body round `at` (from its middle) can be: only the places near it, or one as wide as a hall would cost a lot.
func _along_near(at: Vector3) -> PackedVector3Array:
	var pieces := _pieces()
	if pieces.is_empty():
		return PackedVector3Array([Vector3.ZERO])
	var out := PackedVector3Array()
	for i in range(0, pieces.size(), 2):
		var a := pieces[i]
		var b := pieces[i + 1]
		var p := Geometry3D.get_closest_point_to_segment(at, a, b)
		if p.distance_to(at) > 4.0 + radius:
			continue
		var l := a.distance_to(b)
		var on := a.distance_to(p)
		var s := maxf(on - LOOK_ROUND, 0.0)
		var e := minf(on + LOOK_ROUND, l)
		var n := maxi(ceili((e - s) / LOOK_STEP), 1)
		for k in n + 1:
			out.append(a.lerp(b, lerpf(s, e, k / float(n)) / l))
	return out


# The nearest the path from a to b, of any part of it, comes to the line c-d; and by which part.
func _near(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> Array:
	var best := INF
	var by := Vector3.ZERO
	for o in _along_near((c + d) * 0.5 - (a + b) * 0.5):
		var far := _seg_dist(a + o, b + o, c, d)
		if far < best:
			best = far
			by = o
	return [best, by]


## Its colour: its own, but an enemy's that you can't send back is always the colour of that (AttackColors).
func shown_color() -> Color:
	return def.color if yours or parryable() else AttackColors.LOOK.only_dodge


func parryable() -> bool:
	return def.flags & (HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE) == 0


func blockable() -> bool:
	return def.flags & HitInfo.UNBLOCKABLE == 0



## Popped (the shotgun's blast): gone on the spot with a small burst. No blast, nothing split or
## left behind, no end sound (the gun plays one pop for all it cleared).
func pop() -> void:
	if _ended:
		return
	_ended = true
	Fx.impact(global_position, shown_color().lightened(0.4), maxf(radius * 3.0, 0.6))
	queue_free()


## The first thing in the air you can shoot (yours, or an enemy's not sent back yet) that a shot from `a` to `b` would hit (ShotDef.shoot_size), or null.
static func shootable_on(tree: SceneTree, a: Vector3, b: Vector3, skip: KitShot = null) -> KitShot:
	var best: KitShot = null
	var best_d := INF
	for n: Node in tree.get_nodes_in_group("kit_shots"):
		var s := n as KitShot
		if s == null or s == skip or s.is_parried or s.cosmetic or s._ended or s.def.shoot_size <= 0.0 or s._age < s.def.shoot_after:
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
	var best: KitShot = null
	var best_d := INF
	for node: Node in tree.get_nodes_in_group("kit_shots"):
		var s := node as KitShot
		if s == null or not s.yours or s.cosmetic or s._ended or not s.def is TossDef or s._age < s.def.shoot_after:
			continue
		var d := s.global_position.distance_to(from)
		if d < best_d and hits.call(s.global_position, s.def.shoot_size) and not Combat.level_between(s.get_world_3d().direct_space_state, from, s.global_position):
			best = s
			best_d = d
	if best != null:
		best.set_off()
	return best != null


## A tossed bullet you hit: it ignites, and flies at the next bullet in the air, else at an enemy (_next_for).
## `links_`: how many it bounced off before this one.
func _ignite(links_ := 0) -> void:
	_ended = true
	queue_free()
	var t := def as TossDef
	if t.ignites == null or not is_instance_valid(by_player):
		return
	var at := global_position
	var next := _next_for(t)
	var way := -by_player.camera.global_basis.z
	if next != null:
		way = (_spot_on(next, t) - at).normalized()
	Telemetry.count("bullets_ignited" if links_ == 0 else "bullets_chained")
	Fx.hitstop(t.hit_freeze if links_ == 0 else t.chain_freeze)
	Fx.impact(at, t.ignites.color.lightened(0.3), 1.6)
	var k := fire_yours(t.ignites, by_player, weapon, at, way, handler, next, 1.0, damage_k * (1.0 + t.chain_damage * links_), head_mult)
	if k != null:
		k.action = action
		k.toss = t
		k.links = links_


## Where an ignited bullet goes from here: the nearest other one in the air; with none, the enemy nearest your
## crosshair. Only what it can see, and null when there's nothing.
func _next_for(t: TossDef) -> Node3D:
	var at := global_position
	var space := get_world_3d().direct_space_state
	var best: Node3D = null
	var best_d := t.chain_range
	for n: Node in get_tree().get_nodes_in_group("kit_shots"):
		var s := n as KitShot
		if s == null or s == self or not s.yours or s.cosmetic or s._ended or not s.def is TossDef:
			continue
		var d := s.global_position.distance_to(at)
		if d < best_d and not Combat.level_between(space, at, s.global_position):
			best = s
			best_d = d
	if best != null:
		return best
	var eye := by_player.camera.global_position
	var look_way := -by_player.camera.global_basis.z
	var best_dot := -2.0
	for e: Node in Combat.enemies(get_tree()):
		if not e is Node3D or not Combat.can_hurt(e):
			continue
		var c := Combat.center(e)
		var dot := (c - eye).normalized().dot(look_way)
		if dot > best_dot and c.distance_to(at) <= t.find_range and not Combat.level_between(space, at, c, e):
			best = e
			best_dot = dot
	return best


## An ignited bullet got to `at`: its trail shows all the way there (it often takes less than a frame).
func _show_way(at: Vector3) -> void:
	if _trail != null and is_instance_valid(_trail):
		_trail.show_way(spawn_at, at)


## Where on it an ignited bullet flies: another bullet, an enemy's weak spot, or its middle.
func _spot_on(n: Node3D, t: TossDef) -> Vector3:
	if n is KitShot:
		return n.global_position
	return Combat.weak_spot(n, global_position, t.ignites.tags, head_mult) if t.weak_aim else Combat.center(n)


## You shot it in the air: it goes off right there, bigger (a tossed bullet: it ignites).
func set_off() -> void:
	if _ended:
		return
	if def is TossDef:
		_ignite()
		return
	shot_down = true
	Telemetry.count("grenades_shot" if yours else "shots_shot_down")
	Fx.hitstop(0.05)
	_end(global_position, Vector3.ZERO, false)


func _blast_radius() -> float:
	return def.air_blast_radius if shot_down else def.blast_radius


func _blast_damage() -> float:
	return def.air_blast_damage if shot_down else def.blast_damage


## Sent back. One that was hanging still (a waiting shot) goes at its own speed.
func parry(direction: Vector3, speed_mult: float, damage_mult: float, by: Player = null) -> void:
	if velocity.length() < 0.5:
		velocity = direction.normalized() * maxf(def.speed, 8.0)
	_resumed = true
	_drawn = true
	_shape_look()
	if is_instance_valid(_slit):
		_slit.put_out()
	if not is_parried and is_instance_valid(shooter) and shooter is Fighter:
		(shooter as Fighter).habits.answered("parries")
		(shooter as Fighter).cut_parried(swing)
	super.parry(direction, speed_mult, damage_mult, by)
	if _body.material != null:
		_tint(_mat_parried.albedo_color)


func show_parried(new_velocity: Vector3) -> void:
	super(new_velocity)
	if _body.material != null:
		_tint(_mat_parried.albedo_color)


func _explode(at: Vector3, size: float) -> void:
	Fx.impact(at, (_mat_parried.albedo_color if is_parried else _color).lightened(0.3), size * 2.0)
	queue_free()


func _physics_process(delta: float) -> void:
	if _ended:
		return
	_age += delta
	if drawing():
		_draw(delta)
		return
	life -= delta
	if life <= 0.0:
		if is_instance_valid(_slit):
			_slit.land(self, {})
		_end(global_position, Vector3.ZERO, false)
		return
	if not is_parried:
		_steer(delta)
	elif not def.back_straight:
		velocity.y -= def.gravity * delta
	if coming_back and _catch():
		return
	var from := global_position
	_path += velocity * delta
	var to := _path + _weave()
	# The level first (walls, floors, ceilings): nothing behind it this tick can be hit.
	var hit := _level_hit(from, to)
	var reach: Vector3 = to if hit.is_empty() else hit["position"]
	if cosmetic:
		pass   # (a friend's copy: their game does the hitting)
	elif is_parried:
		if _hit_enemy(from, reach):
			return
	elif def is TossDef:
		pass   # (it harms nobody until you hit it)
	elif toss != null and target is KitShot:   # (on its way to the next bullet: past everything else)
		var next := target as KitShot
		if not next._ended and _seg_dist(from, reach, next.global_position, next.global_position) <= maxf(next.def.shoot_size, radius):
			_ended = true
			queue_free()
			_show_way(next.global_position)
			next._ignite(links + 1)
			return
	elif yours:
		var other := shootable_on(get_tree(), from, reach, self) if toss == null else null
		if other != null:   # (your arrow hit your grenade)
			other.set_off()
			if not def.pierce:
				_end(other.global_position, Vector3.ZERO, true)
				return
		if _hit_yours(from, reach, hit.is_empty()):
			return
		_warn(delta)
	else:
		if Combat.zones_on:
			for o in _along():
				Combat.zone_sphere(reach + o, radius)
		if swing > 0:
			_watch_you()
		if _hit_player(from, reach):
			return
		if def.slit != null and def.slit.on:
			if _slit == null:
				_slit = CutSlit.of(self)
			_slit.fly(self, reach)
	if not hit.is_empty():
		if _bounced < def.bounces:
			_bounced += 1
			var n: Vector3 = hit["normal"]
			velocity = velocity.bounce(n) * def.bounce_keep
			_path = (hit["position"] as Vector3) + n * (radius + 0.02)
			global_position = _path
			return
		if def.returns_after > 0.0 and not coming_back and not is_parried:   # (a boomerang off a wall: it turns back)
			var wn: Vector3 = hit["normal"]
			velocity = velocity.bounce(wn)
			_path = (hit["position"] as Vector3) + wn * (radius + 0.02)
			global_position = _path
			come_back()
			return
		var piece := hit["collider"] as ArenaPiece   # (breakable cover wears down under fire)
		if piece != null and piece.breakable and not cosmetic and not def is TossDef:
			piece.receive_hit(HitInfo.make(damage if yours else Combat.on_enemy(damage), velocity.normalized(), _killer(), 0, def.tags))   # (theirs: counted in your health)
		if is_instance_valid(_slit):
			_slit.land(self, hit)
		if def.long > 0.0 and not yours:   # (a hall that keeps the cuts)
			WallCuts.mark(self, hit)
		_end(hit["position"], hit["normal"], true)
		return
	global_position = to
	_fit_look()


const DRAWN_BY := 0.7    ## (a drawn one) all of it is there after this share of its time; the rest it hangs, whole
const DRAW_TURN := 140.0 ## ...and it turns to you no faster than this, degrees a second

## Still being drawn (ShotDef.draws): it hangs there and does nothing.
func drawing() -> bool:
	return def.draws > 0.0 and not _drawn and not is_parried


# It hangs where it's cut into the air and turns to where you'll be; then it's off. Whoever draws it is opened or dies: gone.
func _draw(delta: float) -> void:
	var f := shooter as Fighter if is_instance_valid(shooter) else null
	if not yours and (f == null or f.health.is_dead or f.is_down()):
		pop()
		return
	if aims != null and _target_ok():
		var want := Volley.lead(aims, global_position, target)
		if aims.level:
			want.y = 0.0
		var ang := _way_kept.angle_to(want)
		if want.length() > 0.5 and ang > 0.001 and ang < 3.1:
			_way_kept = _way_kept.slerp(want.normalized(), minf(deg_to_rad(DRAW_TURN) * delta / ang, 1.0)).normalized()
	if _age >= def.draws:
		_drawn = true
		_path = global_position
		velocity = _way_kept * def.speed * speed_k
		if def.fire_sound != null:
			Sfx.play_def(def.fire_sound, global_position, 1.0, f.voice if f != null else 1.0)
	_shape_look()
	_fit_look()


# What its shader needs to know: how much of each cut is drawn, and whether it goes round.
func _shape_look() -> void:
	if def.long <= 0.0 or _body.material == null:
		return
	var all: Array = [_ball] + _more
	var done := _age / maxf(def.draws * DRAWN_BY, 0.01) * all.size() if drawing() else INF
	for i in all.size():
		var b := all[i] as MeshInstance3D
		b.set_instance_shader_parameter(&"drawn", clampf(done - i, 0.0, 1.0))
		b.set_instance_shader_parameter(&"ring", _body.size.y * radius * 2.0 / def.long if def.shape == 2 else 0.0)
		b.set_instance_shader_parameter(&"grain", maxf(def.long * (3.0 if def.shape == 2 else 1.0) / 9.0, 1.0))

var _more: Array[MeshInstance3D] = []   # (a cross) its other cut


## Its flight this tick: a pause (then aim again), homing, curving, speed, the fall.
func _steer(delta: float) -> void:
	if def.returns_after > 0.0 and not coming_back:
		if _age >= def.returns_after:
			come_back()
		elif def.out_slow > 0.0 and velocity.length() > 0.01:   # (it slows toward the far end)
			velocity = velocity.normalized() * def.speed * speed_k * (1.0 - def.out_slow * _age / def.returns_after)
			return
	if coming_back:   # (on its way back: straight at them, speeding up; nothing else steers it)
		var home: Variant = _return_point()
		if home != null:
			var want := ((home as Vector3) - global_position).normalized()
			var k := clampf((_age - _back_at) / maxf(def.return_ramp, 0.01), 0.15, 1.0)
			velocity = want * def.speed * speed_k * def.return_speed * k
		return
	if def.pause_after > 0.0 and not _resumed:
		if _age >= def.pause_after and not _paused:
			_paused = true
			_dir_kept = velocity.normalized() if velocity.length() > 0.01 else -global_basis.z
			velocity = Vector3.ZERO
		if _paused and _age >= def.pause_after + def.pause_for:
			_resumed = true
			var dir := _dir_kept
			if def.then_aim and _target_ok():
				dir = (_aim_point() - global_position).normalized()
			velocity = dir * (def.then_speed if def.then_speed > 0.0 else def.speed) * speed_k
		if _paused and not _resumed:
			return
	var spd := velocity.length()
	if spd < 0.001:
		return
	var dir := velocity / spd
	if toss != null and is_instance_valid(by_player):
		if _chasing and (not _target_ok() or (target is KitShot and (target as KitShot)._ended)):   # (that bullet landed, or something else set it off: on to the next)
			target = _next_for(toss)
			if target != null:
				dir = (_aim_point() - global_position).normalized()
		_chasing = target != null
		if target is KitShot:
			dir = (_aim_point() - global_position).normalized()
	if def.homing > 0.0 and _age <= def.homing_for and _target_ok():
		var want := (_aim_point() - global_position).normalized()
		var ang := dir.angle_to(want)
		var step := deg_to_rad(def.homing) * delta
		if ang > 0.0001:
			dir = dir.slerp(want, minf(step / ang, 1.0)).normalized()
	if def.curve != 0.0:
		dir = dir.rotated(Vector3.UP, deg_to_rad(def.curve) * delta)
	spd = clampf(spd + def.accel * speed_k * delta, def.min_speed * speed_k, def.max_speed * speed_k)
	velocity = dir * spd
	velocity.y -= def.gravity * delta



## Turn round and fly back to who threw it (its time is up, it hit a wall, or their weapon called it
## back). Piercing: on the way back it can hit each thing once more.
func come_back() -> void:
	if coming_back or _ended:
		return
	coming_back = true
	_back_at = _age
	_hit_leg.clear()


## Where it flies back to: the eyes of who threw it (a friend's copy: their figure), or null when
## they're gone (then it flies on until its life runs out).
func _return_point() -> Variant:
	if by_player != null and is_instance_valid(by_player) and by_player.is_inside_tree():
		return by_player.camera.global_position + Vector3.DOWN * 0.3
	if shooter != null and is_instance_valid(shooter) and shooter.is_inside_tree():
		return shooter.global_position + Vector3.UP * 1.2
	return null


## Back at them: caught (it ends quietly: no blast, no split, nothing left). True when it was.
func _catch() -> bool:
	var home: Variant = _return_point()
	if home == null or global_position.distance_to(home as Vector3) > CATCH_REACH + velocity.length() / 60.0:
		return false
	caught = true
	_ended = true
	queue_free()
	return true

var _dir_kept := Vector3.FORWARD


## Its weave, sideways to its flight (0 without one).
func _weave() -> Vector3:
	if def.wave <= 0.0 or velocity.length() < 0.01:
		return Vector3.ZERO
	var side := velocity.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	return side * sin(_age * TAU * def.wave_rate) * def.wave


func _target_ok() -> bool:
	return target != null and is_instance_valid(target) and target.is_inside_tree()


var _chasing := false   ## (an ignited bullet) it had something to fly at


func _aim_point() -> Vector3:
	if toss != null:
		return _spot_on(target, toss)
	return target.global_position + Vector3.UP * 0.9


## The level between a and b (not bodies, not its shooter): the ray's hit, or {}.
func _level_hit(a: Vector3, b: Vector3) -> Dictionary:
	if _ray == null:   # (one query for every shot: made once, not per shot per tick)
		_ray = PhysicsRayQueryParameters3D.new()
		_ray.collision_mask = 1
	_ray.from = a
	_ray.to = b
	_ray.exclude = _NO_SKIP
	var space := get_world_3d().direct_space_state
	var skip: Array[RID] = []
	for i in 6:
		var hit := space.intersect_ray(_ray)
		if hit.is_empty() or not (hit["collider"] is CharacterBody3D or hit["collider"] is RigidBody3D):
			return hit
		skip.append(hit["rid"])   # (a body in the way: look past it)
		_ray.exclude = skip
	return {}


static var _ray: PhysicsRayQueryParameters3D
static var _NO_SKIP: Array[RID] = []


func _hit_player(from: Vector3, to: Vector3) -> bool:
	for p: Node3D in Players.targets():
		if _passed.has(p):   # (dodged through it already: it flies on past you)
			continue
		var feet := p.global_position
		var by := Vector3.ZERO   # (which part of a long one)
		if def.long <= 0.0:
			if _seg_dist(from, to, feet + Vector3.UP * 0.45, feet + Vector3.UP * 1.35) >= radius + PLAYER_RADIUS:
				continue
		else:   # (a long one is there to be slid under: it meets you as tall as you are now)
			var tall := _tall(p)
			var near := _near(from, to, feet + Vector3.UP * minf(0.45, tall * 0.5), feet + Vector3.UP * maxf(tall - 0.45, tall * 0.5))
			by = near[1]
			if near[0] >= radius + PLAYER_RADIUS or (by != Vector3.ZERO and Combat.level_between(get_world_3d().direct_space_state, to, to + by, p)):
				continue
		var at := Geometry3D.get_closest_point_to_segment(feet + Vector3.UP * 0.9, from + by, to + by)
		var dir := velocity.normalized() if velocity.length() > 0.01 else (feet - from).normalized()
		var before: float = p.get("health")
		if p.has_method("receive_hit"):
			var h := def.info(def.damage * Fighter.damage_scale, dir, _killer())
			h.at = at
			h.by = shooter if is_instance_valid(shooter) else null
			var his := shooter as Fighter if swing > 0 and is_instance_valid(shooter) else null
			if his != null and his.global_position.distance_to(feet) < OFF_THE_BLADE:
				h.tags = h.tags.duplicate()
				h.tags.append("off the blade")   # (as good as the blade itself: a punch in time, or a moment late, stops the swing)
			var ab: Variant = p.get("abilities")
			if ab != null and ab.evades(h):   # a dash through it: it goes on (a dodge roll through a bullet)
				_passed[p] = true
				continue
			var fist := p.get("melee") as Melee
			if his != null and not h.has("off the blade") and fist != null and fist.sends_back(self):
				return true
			p.call("receive_hit", h)
			if his != null and h.parried:   # (right up against you: your guard met it as it landed)
				parry(-dir, 1.5, 1.0, p as Player)
				sent_well = true
				slash_damage = h.slash_damage
				return true
			if his != null:
				his.cut_landed(swing)
				if not h.met:
					his.rally.missed(swing)
		else:
			p.call("take_hit", def.damage * Fighter.damage_scale, dir, _killer())
			if def.push > 0.0 and p is CharacterBody3D and float(p.get("health")) < before:   # (something that only takes plain hits: shoved here)
				(p as CharacterBody3D).velocity += dir * def.push
		_end(at, Vector3.ZERO, true)
		return true
	return false


const OFF_THE_BLADE := 4.5   ## a swing's cut that gets you with its fighter this close (metres) counts as the swing itself for your fist

# A swing's cut on its way to you: it glints as you can parry it (the blade did, if you were close), and once it's past you
# without touching you, its fighter knows you got out of its way.
func _watch_you() -> void:
	if not _target_ok() or velocity.length() < 0.5:
		return
	var to := target.global_position + Vector3.UP * 0.9 - global_position
	var ahead := to.dot(velocity.normalized())
	if not glinted and Fighter.parry_lead > 0.0 and parryable() and ahead > 0.0:
		var left := maxf(ahead - radius - PLAYER_RADIUS, 0.0) / velocity.length()
		if left <= Fighter.parry_lead:
			glinted = true
			if Fighter.glint_on and shooter is Fighter and nearest(target.global_position + Vector3.UP * 0.9).distance_to(target.global_position + Vector3.UP * 0.9) < ahead + 1.5:
				Fighters.events.glint.emit(shooter as Fighter, self, left)
	if ahead < 0.0 and not _judged and not aside:
		_judged = true
		if is_instance_valid(shooter) and shooter is Fighter:
			(shooter as Fighter).rally.missed(swing)
		if is_instance_valid(shooter) and shooter is Fighter and (shooter as Fighter).global_position.distance_to(target.global_position) < 20.0:
			(shooter as Fighter).habits.answered("dodges")


# How tall they are now: sliding makes you low.
static func _tall(p: Node3D) -> float:
	var shape := p.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var cap := shape.shape as CapsuleShape3D if shape != null else null
	return cap.height if cap != null else 1.8


## Sent back (parried): it hits the enemies, the one who fired it too.
func _hit_enemy(from: Vector3, to: Vector3) -> bool:
	for t: Node in Combat.enemies(get_tree()):
		var cap := Combat.hit_capsule(t)   # (the cheap test first: most are nowhere near)
		var near := _near(from, to, cap[0], cap[1])
		if near[0] < radius + float(cap[2]) and Combat.can_hurt(t):
			var hit_at := Geometry3D.get_closest_point_to_segment(Combat.center(t), from + near[1], to + near[1])
			var parried := Strike.new()
			parried.builds = def.builds.duplicate()
			parried.hit_sparks = Fx.parried_shot_hits
			if sent_well:
				parried.tag("sent well")
			elif is_instance_valid(shooter) and shooter is Fighter:   # (only bounced off your guard: that's no parry)
				(shooter as Fighter).rally.missed(swing)
			var result := Combat.strike_bare(t, &"parry", slash_damage if slash_damage >= 0.0 else Combat.on_enemy(damage), hit_at, 1, parried)   # (its own damage is counted in your health)
			if is_instance_valid(parried_by) and result != null and result.damage > 0.0:
				parried_by.hit_confirmed.emit(result)
			if def.hatches != "" and t == shooter:   # (back where it came from: it hatches in there)
				for c in t.get_children():
					if c is HatchedInside:
						(c as HatchedInside).back_in(parried_by if is_instance_valid(parried_by) else null)
			_end(hit_at, Vector3.ZERO, true)
			return true
	return false


# ---------------------------------------------------------------- yours

## Fire `shot` as yours, from `from` along `dir`: a weapon of yours (or the Lab's test launcher,
## `by`) as `weapon_` (null: just the file). `target_` is what a homing or re-aiming file
## goes for. `speed` / `damage` / `head`: the file's speed and damage times these, and its
## head bonus. Online, friends see a copy fly. Returns it, or null (nobody to fire it).
static func fire_yours(shot: ShotDef, p: Player, weapon_: WeaponDef, from: Vector3, dir: Vector3, by: WeaponHandler = null,
		target_: Node3D = null, speed := 1.0, damage_ := 1.0, head := 1.0) -> KitShot:
	if shot == null or p == null or not p.is_inside_tree():
		return null
	var k := KitShot.new()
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
	k.velocity = dir.normalized() * maxf(shot.speed * speed, 0.5)
	p.get_parent().add_child(k)
	if shot.fire_sound != null:
		Sfx.play_def(shot.fire_sound, from)
	Net.send_event("your_shot", [shot.resource_path, from, k.velocity, speed])
	return k


## A friend's shot of theirs, online: the same file flying the same way, hurting nobody (their
## game does the hitting). It bursts where theirs does, splits the same, leaves nothing.
static func show_theirs(shot: ShotDef, parent: Node, from: Vector3, vel: Vector3, speed: float) -> KitShot:
	if shot == null or parent == null or alive >= max_alive:
		return null
	var k := KitShot.new()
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


## Yours: what's on its path this tick. First the ray a gun's bullet uses (the level, targets,
## body parts with their heads and weak spots, friends online); then a body it only grazes
## with its size (no head bonus for a graze).
func _hit_yours(from: Vector3, to: Vector3, open := true) -> bool:
	if by_player == null or not is_instance_valid(by_player):
		return false
	if from.distance_to(to) > 0.0001:   # (the ray reaches its size ahead, unless a wall stops it there: head-on, the precise hit comes before the graze)
		var q := PhysicsRayQueryParameters3D.create(from, to + (to - from).normalized() * (radius if open else 0.0), 1 | RemotePlayer.FRIEND_LAYER | PartBox.LAYER)
		var skip: Array[RID] = [by_player.get_rid()]
		for i in 8:
			q.exclude = skip
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty():
				break
			var c: Object = hit["collider"]
			if Combat.shots_pass(c):   # (its standing shape: only its body parts take shots)
				skip.append(hit["rid"])
				continue
			if c.has_method("take_hit") and not (c is Node and not Combat.can_hurt(c as Node)):
				if def.pierce:   # (it flies on through: each thing once this leg)
					_pierce(c, hit["position"], true)
					skip.append(hit["rid"])
					continue
				_strike_yours(c, hit["position"], true)
				return true
			if c is CharacterBody3D or c is RigidBody3D:   # (a body that takes no hits: past it)
				skip.append(hit["rid"])
				continue
			break   # the level: _level_hit ends it there
	for t: Node in Combat.enemies(get_tree()):
		if not Combat.can_hurt(t):
			continue
		var cap := Combat.hit_capsule(t)
		if _seg_dist(from, to, cap[0], cap[1]) < radius + float(cap[2]):
			var at := Geometry3D.get_closest_point_to_segment(Combat.center(t), from, to)
			if def.pierce:
				_pierce(t, at, false)
				continue
			_strike_yours(t, at, false)
			return true
	return false


## A piercing shot's hit: it lands (once per thing per leg: a body part and its body count as
## one) and the shot flies on.
func _pierce(t: Object, at: Vector3, precise: bool) -> void:
	var body: Object = WeaponEffect.body_of(t)
	var key: Object = body if body != null else t
	if _hit_leg.has(key):
		return
	_hit_leg.append(key)
	_deal(t, &"hit", damage, at, def.builds, head_mult if precise else 1.0)


## One hit of yours on `t`, as your weapon: its words with the file's, both their conditions,
## what you were doing when you fired, your weapon's effects; the hitmarker is yours.
func _strike_yours(t: Object, at: Vector3, precise: bool) -> void:
	if toss != null and toss.weak_aim and _target_ok() and (t == target or WeaponEffect.body_of(t) == target):
		var f := target as Fighter
		var p := f.part_at(at) if f != null else null
		if p == null or p.kind != BodyPart.Kind.ARMOUR:   # (it lands on the spot it flew at, unless armour caught it)
			t = target
			at = _spot_on(target, toss)
			precise = true
	var r := _deal(t, &"hit", damage, at, def.builds, head_mult if precise else 1.0)
	if toss != null and r != null and r.damage > 0.0 and is_instance_valid(by_player):
		by_player.did.emit(&"ignited")
		for i in links:   # (points for every bullet it bounced off)
			by_player.did.emit(&"bullet_chain")
	_end(at, Vector3.ZERO, true)


## A hit of yours through the one place all hits go, armed as your weapon. Returns its result.
## `direct`: it struck (its push, lift and pull go with it); false = its blast reached (no shove: as before).
func _deal(t: Object, kind: StringName, amount: float, at: Vector3, builds_: Dictionary, head: float, direct := true) -> HitResult:
	var s := Strike.of(weapon, action).head(head)
	for w: String in def.tags:
		if w != "shot":   # ("shot" is how your side reads an enemy's shot)
			s.tag(w)
	for c: Variant in builds_:
		s.builds[c] = float(s.builds.get(c, 0.0)) + float(builds_[c])
	s.moves = moves
	if direct:
		s.push = def.push
		s.lift = def.lift
		s.pull = def.pull
	s.travel = velocity if velocity.length() > 0.01 else Vector3.ZERO
	s.back_then = back_then
	s.hit_sparks = def.air_hit_sparks if shot_down and def.air_hit_sparks != null else def.hit_sparks
	var r := Combat.strike(t, kind, amount, at, 1, s)
	if r != null:
		if r.damage > 0.0 and is_instance_valid(by_player):
			by_player.hit_confirmed.emit(r)
		if handler != null and is_instance_valid(handler):
			handler.tell_landed(weapon, action, r)
	return r


## Yours, in flight: enemies about to be hit see it coming (ThreatReader SHOT), a few times a second.
## One that falls (an arrow, a bomb) is also LOB round where it is; one that blasts, BLAST as far as
## its blast reaches in its last moments (a bomb's fuse running out).
func _warn(delta: float) -> void:
	_warn_t -= delta
	if _warn_t > 0.0:
		return
	_warn_t = 0.1
	var reader := ThreatReader.find(get_tree())
	if reader == null:
		return
	reader.incoming(global_position, velocity, radius)
	if def.gravity > 0.0:
		reader.announce(ThreatReader.LOB, global_position, 3.0, 0.25)
	if def.blast_radius > 0.0 and life < 0.6:
		reader.announce(ThreatReader.BLAST, global_position, def.blast_radius, 0.25)

## "Killed by": the enemy's name and the projectile's.
func _killer() -> String:
	var who: String = shooter.get("title") if shooter != null and is_instance_valid(shooter) and shooter.get("title") != null else ""
	return ("%s %s" % [who.to_lower(), def.title()]).strip_edges()


## It ends here: its blast, its split, what it leaves, its sound; then it's gone. Sent back
## (parried), it's yours: its blast hurts enemies, not you, and it neither splits nor leaves
## anything behind. Yours (fired by you): its blast hurts enemies, its split is yours too, and what
## it leaves never hurts you. A friend's copy: the looks only (what it leaves can't hurt anyone).
func _end(at: Vector3, normal: Vector3, struck: bool) -> void:
	if _ended:
		return
	_ended = true
	if toss != null:
		_show_way(at)
	var space := get_world_3d().direct_space_state
	if _blast_radius() > 0.0:
		if not cosmetic:
			_blast(space, at + normal * 0.1)
		Fx.explosion(at, _blast_radius(), shown_color(), def.air_explosion if shot_down and def.air_explosion != null else def.explosion)
	if not is_parried:
		if def.split != null and depth < 3 and (struck or def.split_in_air):
			var fwd := velocity.normalized() if velocity.length() > 0.01 else Vector3.FORWARD
			if normal != Vector3.ZERO:
				fwd = fwd.bounce(normal) if fwd.dot(normal) < 0.0 else fwd
			Volley.start(def.split, shooter if is_instance_valid(shooter) else null, null, target if _target_ok() else null, null, at + normal * (radius + 0.05), fwd, get_parent(), depth + 1, side())
		if def.leave != "":
			_leave(space, at)
		if def.hatches != "" and struck and not shot_down and not yours and not cosmetic and is_instance_valid(shooter):
			Brood.hatch(def, shooter as Fighter, at, normal, shooter.get_parent())
	if def.end_sound != null:
		Sfx.play_def(def.end_sound, at, 1.3 if shot_down else 1.0, 0.8 if shot_down else 1.0)   # (the bigger one: louder, lower)
	if def.bursts != null:
		Fx.kill_burst(at, shown_color(), def.bursts)
		queue_free()
		return
	Fx.impact(at, shown_color().lightened(0.3), maxf(radius * 4.0, 0.8 if not is_parried else 1.6))
	queue_free()


## Its blast: less toward its edge, stopped by walls. It wears down breakable cover either way.
func _blast(space: PhysicsDirectSpaceState3D, at: Vector3) -> void:
	var tags := def.tags.duplicate()
	if not tags.has("explosive"):
		tags.append("explosive")
	var r := _blast_radius()
	var most := _blast_damage()
	var reached := 0
	var falloff := func(d: float) -> float: return lerpf(1.0, 0.4, clampf(d / r, 0.0, 1.0))
	if yours:
		ignite_where(get_tree(), at, func(p: Vector3, size: float) -> bool: return p.distance_to(at) <= r + size)
		for t: Node in Combat.enemies(get_tree()):
			if not Combat.can_hurt(t) or not Combat.reaches(at, t):
				continue
			var d := Combat.center(t).distance_to(at)
			if d <= r + 1.0:
				reached += 1
				_deal(t, &"hit", most * damage_k * falloff.call(d), Combat.closest_point(t, at), _half_builds(), 1.0, false)
		if is_instance_valid(by_player):   # (it throws you too, if its file says so: a blast jump)
			if shot_down:
				by_player.own_blast(at, r, def.air_self_push, def.air_self_push_up, def.air_self_damage, "your " + def.title())
			else:
				by_player.own_blast(at, r, def.self_push, def.self_push_up, def.self_damage, "your " + def.title())
			if shot_down and reached > 0:
				by_player.did.emit(&"airburst")
	elif is_parried:
		for t: Node in Combat.enemies(get_tree()):
			if not Combat.can_hurt(t) or not Combat.reaches(at, t):
				continue
			var d := Combat.center(t).distance_to(at)
			if d > r + 1.0:
				continue
			var blast := Strike.new()
			blast.builds = _half_builds()
			blast.hit_sparks = Fx.parried_shot_hits
			var result := Combat.strike_bare(t, &"parry", Combat.on_enemy(def.blast_damage * falloff.call(d)), Combat.closest_point(t, at), 1, blast)
			if is_instance_valid(parried_by) and result != null and result.damage > 0.0:
				parried_by.hit_confirmed.emit(result)
	else:
		for p: Node3D in Players.targets():
			var c := p.global_position + Vector3.UP * 0.9
			var d := maxf(c.distance_to(at) - PLAYER_RADIUS, 0.0)
			if d > r or Combat.level_between(space, at, c, p) or not p.has_method("receive_hit"):
				continue
			var dir := (c - at).normalized() if c.distance_to(at) > 0.05 else Vector3.UP
			var h := HitInfo.make(def.blast_damage * Fighter.damage_scale * falloff.call(d), dir, _killer(), def.flags, tags)
			h.at = c
			h.by = shooter if is_instance_valid(shooter) else null
			h.build = _half_builds()
			p.call("receive_hit", h)
	for piece: Node in get_tree().get_nodes_in_group("arena_pieces"):
		var ap := piece as ArenaPiece
		if ap != null and ap.breakable and not ap.is_broken and ap.global_position.distance_to(at) <= r + 1.5 \
				and not Combat.level_between(space, at, ap.global_position, ap):
			var h := HitInfo.make((most if yours else Combat.on_enemy(most)) * falloff.call(ap.global_position.distance_to(at)), Vector3.ZERO, _killer(), 0, tags)
			ap.receive_hit(h)


## What it leaves on the floor under where it ended (a fire patch), for leave_time.
func _leave(space: PhysicsDirectSpaceState3D, at: Vector3) -> void:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.DOWN * 6.0, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var ps := load(def.leave) as PackedScene if ResourceLoader.exists(def.leave) else null
	var n := ps.instantiate() as Node3D if ps != null else null
	if n == null:
		return
	get_parent().add_child(n)
	n.global_position = hit["position"]
	n.add_to_group("projectiles_left")
	if not yours:
		n.set_meta(&"from", shooter)   # (whose: a fight's end clears only its own fighters')
	if yours:   # (yours: it never hurts you; a friend's copy hurts nobody, their game does that)
		if "spare" in n:
			n.set("spare", by_player)
		if "by" in n:
			n.set("by", by_player)
		if cosmetic and "harmless" in n:
			n.set("harmless", true)
	var t := Timer.new()   # (on it: cleared early, its timer goes with it)
	t.one_shot = true
	t.wait_time = def.leave_time
	t.autostart = true
	t.timeout.connect(n.queue_free)
	n.add_child(t)


## The look follows its flight: a bolt points along it.
func _fit_look() -> void:
	if def.spin != 0.0:   # (it turns flat round its up: the look and the disc with it)
		rotation.y = deg_to_rad(def.spin) * _age
	if def is TossDef:
		rotation.x = -deg_to_rad((def as TossDef).tumble) * _age
	_ball.scale = _body.size * (radius * 2.0)
	if _body.along_flight and (velocity.length() > 0.1 or _way_kept != Vector3.ZERO):
		var d := _way()
		var up := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
		if def.long > 0.0:
			_ball.scale.x = def.long
			if def.shape == 2:   # (its shader bends it round)
				_ball.scale.y = def.long
		var size := _ball.scale
		var lies := Basis.looking_at(d, up) * Basis.from_scale(size)
		_ball.global_basis = Basis(d, deg_to_rad(def.slant + (CROSS[0] if not _more.is_empty() else 0.0))) * lies
		for i in _more.size():
			_more[i].global_basis = Basis(d, deg_to_rad(def.slant + CROSS[i + 1])) * lies


static func _mat_for(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if not _mats.has(key):
		_mats[key] = _glow(c)
	return _mats[key]


## Its conditions at half (what its blast gives what it reaches).
func _half_builds() -> Dictionary:
	var out := {}
	for c: Variant in def.builds:
		out[c] = float(def.builds[c]) * 0.5
	return out
