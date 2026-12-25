class_name DeadBody
extends Node3D
## A dead enemy that stays (KillLook.body, made in FighterDeath): it falls limp, and every hit of yours throws blood, makes it jerk and takes
## something off it. After a few it's opened up; the last one is the big splatter, and only a stain is left. Left alone it sinks away.
## Each weapon does its own: a blade slices it where you cut, a shot takes off what it hits, a fist sends it flying until it splats, an
## explosion tears it apart. It hurts nobody, nobody bumps into it. How your hits find it: DeadBodies. How it's made: DeadBodyMaker.

const A_HIT := 10.0          ## damage of a shot that counts as one whole hit (a pistol's); a cut, a punch, a slam and a blast always do
const STUMP: Mesh = preload("res://assets/models/gore/stump.res")
const WOUND: Mesh = preload("res://assets/models/gore/wound.res")
const GUTS: Array[Mesh] = [preload("res://assets/models/gore/gut_1.res"), preload("res://assets/models/gore/gut_2.res")]
const LUMPS: Array[Mesh] = [preload("res://assets/models/gore/lump_1.res"), preload("res://assets/models/gore/lump_2.res"), preload("res://assets/models/gore/lump_3.res")]
const GUT_LINKS := 7
const GORE_WIDE := 0.10      ## half as wide as a stump and a wound are made, metres
const PLAIN := Color(0.17, 0.018, 0.03)   ## the blood of one whose file says nothing about it
const LIES := 0.6            ## slower than this (m/s) it lies still
const DOWN := 3.0            ## it touched the floor and goes slower than this (m/s): it's down, not flying or bouncing any more
const PUNCH_LIFTS := 0.28    ## how much of a punch goes up: it flies over the floor instead of skidding along it
const SPLATS_AGAIN := 0.5    ## seconds: one crash against a wall is one splat, however many of its pieces hit it

var look: DeadBodyLook
var blood_is := PLAIN         ## the colour of its blood
var bleeds := 1.0             ## how much of it every hit throws (0 = it has none)
var dies: KillLook
var who := ""                ## in words, for the recordings
var was_alive := 0           ## the instance id of the enemy it was: the blow that killed that one is no hit on this one
var pieces: Array[DeadPiece] = []
var first: DeadPiece         ## the one all the others hang on (its hips)
var flesh: Material          ## what it's made of: torn ends, guts and lumps too
var born := 0.0              ## Fx.now() when it died
var hits := 0.0              ## your hits on it so far (a weak one is a part of one)
var is_open := false
var is_down := false         ## it has come down and stays there, more or less
var ground := 5.0            ## how far from where it lands a blast or a slam reaches (whoever lands one says it)
var sound: SoundDef          ## what its death sounds like, and how hard it shakes your view (FighterFeel)
var shake := 0.0
var _since := 0.0            # seconds since your last hit
var _hit_from := Vector3.ZERO
var _in_air := 0.0
var _hold := 0.0             # it still stands there, cut through (CleanCutLook.wait)
var _held := false
var _over := false
var _same := 0               # the shot its last hit was of, and how much of a hit that shot has counted for
var _from_same := 0.0
var _splat_wait := 0.0
var _tossed_in := -1         # the step a slam last threw it up in
var _still := 0.0
var _pool_at := Vector3.INF
var _drip := 0.0
var _cuts: Array[DeadCut] = []
var _opens := false          # it's to be opened up as soon as the cuts are done
var _opening: Array = []     # [the thread's task, the piece, [the mesh it made]]
var _spurts: Array = []      # [piece, where, which way (its own space), how many more]
var _after: AfterDeath        # it isn't done yet: that still moves it (AfterDeath; null: it's limp)
var _guts: Array[RigidBody3D] = []


## A dead one in the place of `body` (which is left as it is), going at `speed`. `alive`: how it bled alive (its FighterDef's wounds). Null: there was nothing to make it of.
static func make(body: Node3D, dies_: KillLook, speed: Vector3, alive: WoundLook = null) -> DeadBody:
	var b := DeadBody.new()
	b.name = "DeadBody"
	b.dies = dies_
	b.look = dies_.body
	b.bleeds = b.look.blood
	if alive != null:   # (what it bled alive, it bleeds now)
		b.blood_is = alive.color
		b.bleeds *= float(alive.blood > 0.0)
	b.born = Fx.now()
	b.process_mode = Node.PROCESS_MODE_PAUSABLE
	Fx.world().add_child(b)
	DeadBodyMaker.build(b, body)
	if b.pieces.is_empty():
		b.queue_free()
		return null
	for p in b.pieces:
		p.linear_velocity = speed
	b._hit_from = b.first.middle()
	DeadBodies.add(b)
	return b


func _exit_tree() -> void:
	DeadBodies.all.erase(self)
	for c in _cuts:
		c.give_up()
	_cuts.clear()
	for o: Array in _opening:
		WorkerThreadPool.wait_for_task_completion(o[0])
	_opening.clear()


# ---------------------------------------------------------------- its pieces

func new_piece(called: String, at: Transform3D) -> DeadPiece:
	var p := DeadPiece.new()
	p.whole = self
	p.called = called
	p.gravity_scale = look.gravity
	p.contact_monitor = true
	p.max_contacts_reported = 2
	if look.bounce > 0.0:
		p.physics_material_override = PhysicsMaterial.new()
		p.physics_material_override.bounce = look.bounce
	if _held:
		p.freeze = true
	add_child(p)
	p.global_transform = at
	p.reset_physics_interpolation()
	pieces.append(p)
	return p


## `p` hangs on `on` by a loose joint at `pivot` (its own space).
func hang(p: DeadPiece, on: DeadPiece, pivot := Vector3.ZERO) -> void:
	_let_loose(p)
	p.on = on
	p.pivot = pivot
	var j := ConeTwistJoint3D.new()
	add_child(j)
	var along := p.global_basis * (p.box.get_center() - pivot)   # (it twists round the way the piece goes)
	along = along.normalized() if along.length() > 0.01 else p.global_basis.x
	var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	j.global_transform = Transform3D(Basis(along, side, along.cross(side)), p.to_global(pivot))
	j.swing_span = deg_to_rad(DeadBodyMaker.LIMB_BENDS if p.limb else DeadBodyMaker.TRUNK_BENDS)
	j.twist_span = deg_to_rad(DeadBodyMaker.TWISTS)
	j.node_a = j.get_path_to(on)
	j.node_b = j.get_path_to(p)
	p.joint = j


func _let_loose(p: DeadPiece) -> void:
	if p.joint != null and is_instance_valid(p.joint):
		p.joint.node_a = NodePath()
		p.joint.node_b = NodePath()
		p.joint.queue_free()
	p.joint = null
	p.on = null


func rids() -> Array[RID]:
	var out: Array[RID] = []
	for p in pieces:
		out.append(p.get_rid())
	return out


func nearest_piece(at: Vector3) -> DeadPiece:
	var best: DeadPiece = null
	var d := INF
	for p in pieces:
		var far := p.nearest(at).distance_squared_to(at)
		if far < d:
			d = far
			best = p
	return best


## Faster by `v`, spinning by `w`, on top of what it does now (still held: as soon as it's let go).
func push(p: DeadPiece, v: Vector3, w: Vector3) -> void:
	if _held:
		p.go += v
		p.spin += w
		return
	p.sleeping = false
	p.linear_velocity += v
	p.was += v   # (that's no crash: _watch_the_crash)
	p.angular_velocity += w


# ---------------------------------------------------------------- not done yet

## `after` moves it for now: what still hangs together goes where its rig goes. What came off is loose already.
func is_moved_by(after: AfterDeath) -> void:
	_after = after
	for p in first.group():
		p.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		p.freeze = true
		p.last = p.global_position
		p.go = p.linear_velocity


## Every step of it: its pieces to where its rig has them now.
func follows(delta: float) -> void:
	if delta <= 0.0:   # (time stands still: a hit freeze set to 0)
		return
	for p in first.group():
		if is_instance_valid(p.made_of):
			var to := p.made_of.global_transform.orthonormalized()
			p.go = p.go.lerp((to.origin - p.last) / delta, 0.4)
			p.last = to.origin
			p.global_transform = to


## It's over: limp, going on as fast as it went.
func is_let_go() -> void:
	_after = null
	_since = 0.0
	for p in pieces:
		if p.freeze:
			p.freeze = false
			p.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC   # (as every piece: else it can't sink)
			p.linear_velocity = p.go
			p.was = p.go
			p.last = Vector3.INF


## The part called that comes off and flies at `v`, spinning by `w`.
func loses(called: String, v: Vector3, w: Vector3) -> void:
	for p in pieces:
		if p.called == called and p.on != null:
			_comes_off(p)
			p.linear_velocity = Vector3.ZERO
			push(p, v, w)
			Sfx.play("squish", p.global_position)
			return


# ---------------------------------------------------------------- your hits

## The hit that killed it: it does to the body what it would do to a dead one, but as the living one's own settings say (Sword kill, Punch kill).
func killed_by(hit: HitInfo) -> void:
	if hit == null or hit.soft:   # (a condition: it only falls)
		return
	var p := nearest_piece(hit.at)
	_hit_from = first.middle()
	if hit.cut != null and dies.cut.enabled:
		_held = true
		_hold = dies.cut.wait
		for q in pieces:
			q.go = q.linear_velocity
			q.freeze = true
		_slice(pieces, _through(hit.cut.plane), hit.cut, hit.from_dir.normalized() * dies.cut.throw_speed + hit.cut.travel * dies.cut.slide_speed, true)
		_bleed(hit.at, hit.cut.travel, 40, 11.0, 0.22)
	elif hit.throws != Vector3.ZERO:
		var how := dies.punch
		if how.enabled:
			_throw(p, hit.throws * how.speed * (how.hook_punch_mult if hit.has("hook punch") else 1.0) + Vector3.UP * how.lift, how.tumble)
		else:
			_throw(p, hit.throws * look.shot_push, 2.0)
		_bleed(hit.at, hit.throws, 30, 9.0, 0.5)
	elif hit.has("explosive"):
		_torn(hit.at, maxf(hit.at.distance_to(first.middle()) + 3.0, 4.0))
	else:
		_shot(p, hit)


## A hit of yours on it now, at `hit.at` on `piece`. `same`: the shot it's part of (0: none), so a blast of pellets counts as one hit.
func take(hit: HitInfo, piece: DeadPiece, same := 0) -> void:
	if _over:
		return
	if _after != null:
		_after.stops()
	_since = 0.0
	_hit_from = first.middle()
	var by_hand := hit.cut != null or hit.throws != Vector3.ZERO or hit.has("slam") or hit.has("explosive")   # (each is a whole hit, however slow the blade)
	var share := 1.0 if by_hand else clampf(hit.amount / A_HIT, 0.0, 1.0)
	if same != 0:
		if same != _same:
			_same = same
			_from_same = 0.0
		share = minf(share, 1.0 - _from_same)
		_from_same += share
	hits += share
	if hits >= look.hits_to_burst - 0.001:
		burst(hit.at, hit.throws if hit.throws != Vector3.ZERO else hit.from_dir)
		return
	if hit.has("slam"):
		_tossed(hit)
	elif hit.cut != null:
		_cut(piece, hit)
	elif hit.throws != Vector3.ZERO:
		_throw(piece, hit.throws * look.punch_speed + Vector3.UP * look.punch_speed * PUNCH_LIFTS, 8.0)
		_bleed(hit.at, hit.throws, 30, 10.0, 0.45)
		Sfx.play("squish", hit.at)
	elif hit.has("explosive"):
		_torn(hit.at, ground)
	else:
		_shot(piece, hit)
	if hits >= look.hits_to_open - 0.001 and not is_open:
		open_up(hit.from_dir)


# A shot: what it hits jerks, bleeds out of both sides and, hurt enough, comes off. A loose one goes to pieces.
func _shot(p: DeadPiece, hit: HitInfo) -> void:
	var way := hit.from_dir.normalized() if hit.from_dir.length() > 0.01 else Vector3.UP
	_bleed(hit.at, way, 24, 12.0, 0.3)
	_bleed(hit.at, -way + Vector3.UP * 0.5, 10, 5.0, 0.4)
	p.hurt += hit.amount
	for q in p.group():
		if q != p:
			push(q, way * look.shot_push * 0.2, Vector3.ZERO)
	push(p, (way + Vector3.UP * 0.25) * look.shot_push, (hit.at - p.middle()).cross(way) * look.shot_push * 1.5)
	if p.hurt >= look.part_off_damage:
		if p.trunk:
			_hole(p, hit.at, -way)
			p.hurt = 0.0
		elif p.on != null:
			_comes_off(p)
			push(p, (way + Vector3.UP * 0.6) * look.shot_push, Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 8.0)
			p.hurt = 0.0
			Sfx.play("squish", hit.at)
		else:
			_to_lumps(p, way)
			Sfx.play("splat", hit.at)


# A cut: every piece the blade goes through, as far as it reaches (`ground`), is cut in two.
func _cut(p: DeadPiece, hit: HitInfo) -> void:
	var in_way: Array[DeadPiece] = []
	for q in pieces:
		if q.nearest(hit.at).distance_to(hit.at) <= ground:
			in_way.append(q)
	var knock := (hit.cut.travel * 0.6 + hit.from_dir.normalized() * 0.5 + Vector3.UP * 0.35) * look.cut_push
	if not _slice(in_way, hit.cut.plane, hit.cut, knock, false):
		push(p, knock, hit.cut.travel.cross(hit.cut.plane.normal) * 4.0)
	_bleed(hit.at, hit.cut.travel, 34, 12.0, 0.2)   # (thrown out in a flat fan along the swing)
	_bleed(hit.at, hit.cut.travel + Vector3.UP, 14, 7.0, 0.35)


# All that hangs together with `p` flies off at `v`, turning over.
func _throw(p: DeadPiece, v: Vector3, turns: float) -> void:
	var thrown := p.group()
	var mid := Vector3.ZERO
	for q in thrown:
		mid += q.middle() / thrown.size()
	var side := v.cross(Vector3.UP)
	var w := -(side.normalized() if side.length() > 0.01 else Vector3.RIGHT) * turns
	for q in thrown:
		if not _held:
			q.linear_velocity = Vector3.ZERO
			q.was = Vector3.ZERO
		push(q, v + w.cross(q.middle() - mid) * 0.5, w * 0.5)
	for q in pieces:
		if not thrown.has(q) and q.middle().distance_to(mid) < 1.5:
			push(q, v * randf_range(0.2, 0.5) + Vector3.UP * 2.0, w)


# An explosion at `at`: whatever of it lies within `reach` comes off and flies.
func _torn(at: Vector3, reach: float) -> void:
	for p: DeadPiece in pieces.duplicate():
		var away := p.middle() - at
		var left := 1.0 - clampf(away.length() / maxf(reach, 0.1), 0.0, 1.0)
		if left <= 0.0:
			continue
		if p.on != null:
			_comes_off(p)
		away = away.normalized() if away.length() > 0.05 else Vector3.UP
		push(p, (away + Vector3.UP * 0.5) * look.blast_speed * (0.35 + 0.65 * left) * randf_range(0.8, 1.2), Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 12.0)
		_bleed(p.middle(), away + Vector3.UP * 0.3, 9, 11.0, 0.5)
	Sfx.play("splat", at)


# A slam or a dive beside it: it's thrown up off the floor (a dive's blade goes through it too).
func _tossed(hit: HitInfo) -> void:
	var again := _tossed_in == Engine.get_physics_frames()   # (the slam of the same dive: it's in the air already)
	_tossed_in = Engine.get_physics_frames()
	for p in pieces:
		var d := p.nearest(hit.at).distance_to(hit.at)
		if d <= ground and not again:
			push(p, Vector3.UP * look.slam_speed * lerpf(1.0, 0.5, d / maxf(ground, 0.1)) * randf_range(0.8, 1.2), Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 5.0)
	_bleed(hit.at, Vector3.UP, 36, 9.0, 0.5)
	if hit.cut != null:
		_cut(nearest_piece(hit.at), hit)
	Sfx.play("squish", hit.at)


# The cut moved, if it has to be, so it goes through the body and not past its end (as for a living one: BodyCutter.through).
func _through(plane: Plane) -> Plane:
	var all: Array[MeshInstance3D] = []
	for p in pieces:
		all.append_array(p.skins)
	return BodyCutter.through(all, plane)


# `kills`: the cut that killed it looks and moves as its Sword kill says, any later one as its Dead body says.
func _slice(some: Array[DeadPiece], plane: Plane, cut: BladeCut, knock: Vector3, kills: bool) -> bool:
	var c := DeadCut.start(self, some, plane, cut, knock, kills)
	if c != null:
		_cuts.append(c)
	return c != null


# ---------------------------------------------------------------- coming apart

# `p` comes off what it hangs on, both ends torn.
func _comes_off(p: DeadPiece) -> void:
	var on := p.on
	var at := p.to_global(p.pivot)
	var out := (p.middle() - at).normalized() if p.middle().distance_to(at) > 0.02 else Vector3.UP
	_let_loose(p)
	var wide := minf(p.thick, on.thick * 1.2) * 0.9
	_gore(STUMP, on, at - out * wide * 0.3, out, wide)
	_gore(STUMP, p, at + out * wide * 0.3, -out, wide)
	bleeds_from(on, on.to_local(at), on.global_basis.inverse() * out)
	bleeds_from(p, p.to_local(at), p.global_basis.inverse() * -out)


func _hole(p: DeadPiece, at: Vector3, out: Vector3) -> void:
	at = p.on_skin(at)
	_gore(WOUND, p, at - out * 0.05, out, clampf(p.thick * 0.32, 0.08, 0.2))


# A bit of gore on `p`, facing `out`, `wide` metres from its middle to its edge.
func _gore(mesh: Mesh, p: DeadPiece, at: Vector3, out: Vector3, wide: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = flesh
	p.add_child(m)
	m.global_transform = Transform3D(Basis(EffectStage.facing(out)) * Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3.ONE * wide / GORE_WIDE), at)
	m.set_instance_shader_parameter(&"shift", randf() * 10.0)
	p.extras.append(m)


## It's opened up: its skin gone, its ribs bare, its guts hanging out. (A piece that was cut before opens as the half it is.)
func open_up(way: Vector3) -> void:
	is_open = true
	hits = maxf(hits, look.hits_to_open)
	_opens = true
	var at := first.middle()
	_bleed(at, way + Vector3.UP, 45, 9.0, 0.6)
	Sfx.play("splat", at)


# Its skins make way for the open ones (once no cut is on its way through it: each half opens as the half it is).
func _open_skins() -> void:
	_opens = false
	for p in pieces:
		if not look.opened.has(p.called) or p.skins.is_empty():
			continue
		var mesh := look.opened[p.called]
		if p.cuts.is_empty():
			_opens_as(p, mesh)
		else:
			var points := BodyCutter.points_of(mesh)
			var cuts := p.cuts.duplicate()
			var made := []
			p.cutting = true   # (no blade goes through it for that moment)
			_opening.append([WorkerThreadPool.add_task(func() -> void: made.append(DeadCut.again(points, cuts))), p, made])
	_hang_guts()


# `mesh`: the open one, or what's left of it.
func _opens_as(p: DeadPiece, mesh: Mesh) -> void:
	if mesh == null or mesh.get_surface_count() == 0:
		return
	for s: MeshInstance3D in p.skins.duplicate():
		if s.has_meta(&"inside"):   # (it's hollow now: you see right into it)
			p.skins.erase(s)
			s.queue_free()
	p.skins[0].mesh = mesh
	for s in mesh.get_surface_count():
		p.skins[0].set_surface_override_material(s, flesh)
	PixelLook.paint_as(p.skins[0], look.opened[p.called])
	for e in p.extras:
		if (e as MeshInstance3D).mesh == WOUND:
			e.visible = false


func _hang_guts() -> void:
	var from: DeadPiece = null
	for p in pieces:
		if p.called == look.guts_from:
			from = p
			break
	if from == null:
		return
	var big := from.skins[0].transform.basis.get_scale().x
	var at := from.middle()
	var way := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	var last: RigidBody3D = from
	for i in GUT_LINKS:
		var g := RigidBody3D.new()
		g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		g.collision_layer = Layers.DEBRIS
		g.collision_mask = Layers.SOLID
		g.mass = 1.2
		g.gravity_scale = look.gravity
		g.linear_damp = 0.8
		g.angular_damp = 4.0
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.035 * big
		cap.height = 0.14 * big
		cs.shape = cap
		cs.position.y = -0.065 * big
		g.add_child(cs)
		var m := MeshInstance3D.new()
		m.mesh = GUTS[i % 2]
		m.material_override = flesh
		m.scale = Vector3.ONE * big
		g.add_child(m)
		add_child(g)
		way = way.rotated(Vector3.UP, randf_range(-0.7, 0.7))
		g.global_transform = Transform3D(Basis(EffectStage.facing(-way)), at)
		at += way * 0.13 * big
		g.reset_physics_interpolation()
		var j := PinJoint3D.new()
		add_child(j)
		j.global_position = g.global_position
		j.node_a = j.get_path_to(last)
		j.node_b = j.get_path_to(g)
		g.linear_velocity = from.linear_velocity + way * 3.0 + Vector3.UP * 2.0
		last = g
		_guts.append(g)


# One loose piece goes to lumps.
func _to_lumps(p: DeadPiece, way: Vector3) -> void:
	for q in pieces:
		if q.on == p:
			_let_loose(q)
	_bleed(p.middle(), way, 30, 9.0, 0.7)
	for i in 3:
		_lump(p.middle(), p.linear_velocity * 0.3 + (way + Vector3(randfn(0, 0.6), randf_range(0.3, 1.0), randfn(0, 0.6))) * look.lump_speed * 0.6, clampf(p.thick * 1.6, 0.2, 0.6))
	pieces.erase(p)
	p.collision_layer = 0   # (gone at the end of this frame: till then nothing hits it)
	p.queue_free()


func _lump(at: Vector3, v: Vector3, wide: float) -> void:
	var rb := RigidBody3D.new()
	rb.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	rb.collision_layer = Layers.DEBRIS
	rb.collision_mask = Layers.SOLID
	rb.gravity_scale = look.gravity
	rb.angular_damp = 1.5
	rb.process_mode = Node.PROCESS_MODE_PAUSABLE   # (it doesn't shrink away while the game is paused)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide, wide * 0.6, wide)
	cs.shape = box
	rb.add_child(cs)
	var m := MeshInstance3D.new()
	m.mesh = LUMPS.pick_random()
	m.material_override = flesh
	m.scale = Vector3.ONE * wide / 0.17
	m.set_instance_shader_parameter(&"shift", randf() * 10.0)
	rb.add_child(m)
	Fx.world().add_child(rb)
	rb.global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), at)
	rb.reset_physics_interpolation()
	rb.linear_velocity = v
	rb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 14.0
	Fx.kills.keep_piece(rb)
	var tw := m.create_tween()
	tw.tween_interval(look.lump_time * randf_range(0.8, 1.2))
	tw.tween_property(m, "scale", Vector3.ONE * 0.01, 0.4).set_ease(Tween.EASE_IN)
	tw.tween_callback(rb.queue_free)


## The last hit: the big splatter. Only a stain is left.
func burst(at: Vector3, way: Vector3) -> void:
	if _over:
		return
	way = way.normalized() if way.length() > 0.01 else Vector3.UP
	var each := ceili(float(look.lumps) / maxi(pieces.size(), 1))
	var left := look.lumps
	for p in pieces:
		var mid := p.middle()
		_bleed(mid, way * 0.6 + Vector3.UP * 0.7, roundi(130.0 / pieces.size()) + 4, 14.0, 0.8, 1.3)
		for i in mini(each, left):
			left -= 1
			_lump(mid, p.linear_velocity * 0.3 + (way * 0.6 + Vector3(randfn(0, 0.7), randf_range(0.4, 1.3), randfn(0, 0.7))) * look.lump_speed, clampf(p.thick * randf_range(1.2, 2.0), 0.2, 0.7))
	var under := _floor_under(first.middle())
	if not under.is_empty() and bleeds > 0.0:
		Fx.blood.splash(under["position"], under["normal"], look.splash_size, blood_is, under["collider"])
	FighterFeel.heard(at, sound, shake)
	Sfx.play("splat", at)
	_ends("burst")
	queue_free()


## It has come to rest on something.
func is_still() -> bool:
	return _still > 0.1


## Left alone long enough (or there are too many): it sinks into its own blood.
func sink() -> void:
	if _over:
		return
	if _after != null:
		_after.stops()
	if _in_air > 0.0:   # (one too many while all of them still fly: it can't sink up there)
		burst(first.middle(), first.linear_velocity)
		return
	var under := _floor_under(first.middle())
	if under.is_empty():   # (nothing to sink into: it's falling)
		_ends("fell")
		queue_free()
		return
	_ends("sank")
	_held = false   # (and whatever cut was on its way through it comes too late)
	for c in _cuts:
		c.give_up()
	_cuts.clear()
	var deep := 0.5
	var all: Array[RigidBody3D] = _guts.duplicate()
	all.append_array(pieces)
	for p in all:
		var here := _floor_under(p.global_position)
		var y: float = here["position"].y if not here.is_empty() else p.global_position.y - 1.0
		if p is DeadPiece:
			var b := p.global_transform * (p as DeadPiece).box
			deep = maxf(deep, b.end.y - y + 0.1)
		p.freeze = true
		p.collision_layer = 0
		p.collision_mask = 0
		p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # (moved every drawn frame from here)
		for m in p.get_children():
			if m is MeshInstance3D:   # (a thin floor: it isn't seen coming out below)
				(m as MeshInstance3D).set_instance_shader_parameter(&"floor_y", y - 0.02)
	var tw := create_tween()
	tw.tween_property(self, "position:y", position.y - deep, look.sink_time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(queue_free)


func _ends(how: String) -> void:
	_over = true
	DeadBodies.all.erase(self)
	Telemetry.log_event("dead_body", {"who": who, "hits": snappedf(hits, 0.1), "end": how, "open": is_open, "secs": snappedf(Fx.now() - born, 0.1)})


# ---------------------------------------------------------------- blood

# Out of it at `at`: more with every hit.
func _bleed(at: Vector3, way: Vector3, count: int, how_fast: float, wide: float, big := 1.0) -> void:
	Fx.bleed(at, way, roundi(count * bleeds * (1.0 + look.more_each_hit * hits)), how_fast, blood_is, wide, big)


## It goes on spurting out of `p` at `at` along `way` (its own space) for a moment.
func bleeds_from(p: DeadPiece, at: Vector3, way: Vector3) -> void:
	_bleed(p.to_global(at), p.global_basis * way, 8, 6.0, 0.35)
	_spurts.append([p, at, way, 5])


func _spurt() -> void:
	var left := []
	for s: Array in _spurts:
		if not is_instance_valid(s[0]) or (s[0] as Node).is_queued_for_deletion():
			continue
		var p: DeadPiece = s[0]
		Fx.bleed(p.to_global(s[1]), p.global_basis * (s[2] as Vector3) + Vector3.UP * 0.3, roundi(4 * bleeds), 2.0 + s[3], blood_is, 0.25)
		if _after == null:   # (still on its feet it goes on spurting)
			s[3] -= 1
		if s[3] > 0:
			left.append(s)
	_spurts = left


func _floor_under(at: Vector3, far := 3.0) -> Dictionary:
	return Combat.level_hit(get_world_3d().direct_space_state, at + Vector3.UP * 0.3, at + Vector3.DOWN * far)


# ---------------------------------------------------------------- every step

func _physics_process(delta: float) -> void:
	if _over or is_queued_for_deletion():   # (it sinks; or a restart: it bleeds no more)
		return
	_put_in_place()
	if _held:
		_hold -= delta
		if _hold > 0.0 or not _cuts.is_empty():
			return
		_held = false
		for p in pieces:
			p.freeze = false
			p.linear_velocity = p.go
			p.was = p.go
			p.angular_velocity = p.spin
	_since += delta
	_splat_wait -= delta
	_drip -= delta
	if _drip <= 0.0:
		_drip = 0.09
		_spurt()
		for p in pieces:   # (what flies leaves a trail)
			if not p.sleeping and p.linear_velocity.length() > 9.0:
				Fx.bleed(p.middle(), p.linear_velocity * 0.4, roundi(1.5 * bleeds), p.linear_velocity.length() * 0.5, blood_is, 0.3)
	_watch_the_crash()
	if _over:
		return
	_keep_out()   # (after: how fast it went in tells the crash)
	_watch_the_fall(delta)
	if _after != null:
		_since = 0.0
	elif _since >= look.stay_time and not _over:
		sink()


func _put_in_place() -> void:
	for c: DeadCut in _cuts.duplicate():
		if c.is_ready() and c.go_on():
			_cuts.erase(c)
	if _opens and _cuts.is_empty():
		_open_skins()
	for o: Array in _opening.duplicate():
		if WorkerThreadPool.is_task_completed(o[0]):
			WorkerThreadPool.wait_for_task_completion(o[0])
			_opening.erase(o)
			if is_instance_valid(o[1]) and not (o[1] as Node).is_queued_for_deletion() and not (o[2] as Array).is_empty():
				(o[1] as DeadPiece).cutting = false
				_opens_as(o[1], o[2][0])


# A piece that got pushed into a floor or a wall (a hard fall, the joints, a block that slides away under it) is put back on the side it came from.
func _keep_out() -> void:
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = Layers.SOLID
	for p in pieces:
		if p.sleeping or p.freeze:
			continue
		var now := p.middle()
		if p.last != Vector3.INF and not p.last.is_equal_approx(now):
			ray.from = p.last
			ray.to = now
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty():
				var n: Vector3 = hit["normal"]
				p.global_position += (hit["position"] as Vector3) + n * p.thick * 0.5 - now
				if p.linear_velocity.dot(n) < 0.0:
					p.linear_velocity = p.linear_velocity.slide(n)
				now = p.middle()
		p.last = now


# Hard against a wall or the floor: the trunk splats there (that opens it, or bursts it once it's open); a loose piece leaves a mark.
func _watch_the_crash() -> void:
	var hard: DeadPiece = null
	for p in pieces:
		if p.sleeping or p.freeze:
			p.was = Vector3.ZERO
			continue
		var was := p.was
		p.was = p.linear_velocity
		if was.length() < look.splat_at or (was - p.linear_velocity).dot(was.normalized()) < look.splat_at or p.get_contact_count() == 0:
			continue
		if p.trunk:
			if hard == null and _splat_wait <= 0.0:
				hard = p
				hard.crashed = was
		elif p.on == null and p.marked < 3:
			p.marked += 1
			_mark_the_wall(p, was, 0.35)
	if hard != null:
		_splat_wait = SPLATS_AGAIN
		_since = 0.0
		var out := _mark_the_wall(hard, hard.crashed, 0.8)
		if is_open:
			burst(hard.middle(), out)
		else:
			open_up(out)


# The stain where it hit (someone alive: only the blood that flies); back: which way off that wall.
func _mark_the_wall(p: DeadPiece, was: Vector3, share: float) -> Vector3:
	var way := was.normalized()
	var hit := Combat.level_hit(get_world_3d().direct_space_state, p.middle() - way * 0.6, p.middle() + way * 2.5)
	var n: Vector3 = hit.get("normal", -way)
	var at: Vector3 = hit.get("position", p.middle())
	if not hit.is_empty() and bleeds > 0.0:
		Fx.blood.splash(at, n, look.splash_size * share, blood_is, hit["collider"])
	_bleed(at + n * 0.25, n + Vector3.UP * 0.2, roundi(50 * share), 9.0, 0.7, 1.2)
	Sfx.play("squish", at)
	return n


# It lies still: its blood runs out under it. It falls with nothing under it, or is too far off: it bursts there.
func _watch_the_fall(delta: float) -> void:
	if _after != null:
		_hit_from = first.middle()
		return
	var touches := false
	var fastest := 0.0
	for p in pieces:
		p.tips_over()
		if p.trunk:
			touches = touches or p.sleeping or p.get_contact_count() > 0
			fastest = maxf(fastest, p.linear_velocity.length())
	_in_air = 0.0 if touches else _in_air + delta
	is_down = (touches or is_down) and fastest < DOWN
	if _in_air >= look.longest_fall or first.global_position.distance_to(_hit_from) >= look.farthest:
		burst(first.middle(), first.linear_velocity)
		return
	_still = _still + delta if touches and fastest < LIES else 0.0
	if look.flies_out and is_still():   # (there may be too many of them, and this one has come to rest: now one may go)
		DeadBodies.thin_out()
		if _over:
			return
	if _still > 0.35 and look.pool_size > 0.0 and bleeds > 0.0 and _pool_at.distance_to(first.global_position) > 1.6:
		var under := _floor_under(first.middle())
		if not under.is_empty():
			var again := _pool_at != Vector3.INF
			_pool_at = first.global_position
			Fx.blood.pool(under["position"], look.pool_size * (0.7 if again else 1.0), 6.0, blood_is, under["collider"])
