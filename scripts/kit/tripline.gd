class_name Tripline
extends Node3D
## A thread across a way (docs/boss_kit.md): spun between places, it lies loose and glows, then it's pulled tight and cuts
## whoever runs into it, the faster the worse. Any hit of yours cuts it: a shot, a blade, a fist. Its ends stick in
## walls, or on spikes standing in the floor. Whoever spun it may still hold it (Spinner): cut then, they fall.
## It never slows you.

signal was_cut(at: Vector3)          ## you cut it
signal cut_into(who: Node3D)         ## somebody ran into it while it was tight

enum Is { SPAT, LOOSE, TIGHT, GONE }

const SPIKE := preload("res://assets/models/knot/leg4.res")   ## what holds it up where there's no wall
const FADE := 0.45                   ## it's gone this long after it was cut (seconds)
const BOX := 0.26                    ## your shots find it this far off (metres): it's a thread, you're fast
const BODY := 0.25                   ## you're this wide to it, metres

var state := Is.SPAT
var points := PackedVector3Array()   ## its corners; the first one may move (who spun it holds it)
var spikes: Array = []               ## for each corner: INF, or the floor a spike stands on there
var hit: HitDef                      ## what it does to you
var by: Fighter
var flight := 0.16                   ## seconds it takes to get there
var loose_for := 0.55
var width := 0.03
var full_speed := 18.0
var least := 0.3
var light := 1.0
var snaps := true
var tight_sound: SoundDef
var cut_sound: SoundDef
var lasts := -1.0                    ## seconds it stays once nobody holds it (below 0: it's held)

var _t := 0.0
var _bits: Array[MeshInstance3D] = []
var _boxes: Array[CollisionShape3D] = []
var _posts: Array[MeshInstance3D] = []
var _was := {}                       # (player -> where they were)
var _box: TriplineBox
static var _tube: CylinderMesh


func _ready() -> void:
	add_to_group("triplines")
	add_to_group("hittable")          # (blades, fists, slams and blasts land on it: Combat.hittables)
	top_level = true
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _tube == null:
		_tube = CylinderMesh.new()
		_tube.top_radius = 0.5
		_tube.bottom_radius = 0.5
		_tube.height = 1.0
		_tube.radial_segments = 6
		_tube.rings = 18
		_tube.cap_top = false
		_tube.cap_bottom = false
		_tube.material = preload("res://assets/materials/knot/thread.tres")
	_box = TriplineBox.new()
	_box.line = self
	_box.collision_layer = PartBox.LAYER
	_box.collision_mask = 0
	add_child(_box)
	for i in points.size() - 1:
		var m := MeshInstance3D.new()
		m.mesh = _tube
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 4.0
		add_child(m)
		_bits.append(m)
		var c := CollisionShape3D.new()
		c.shape = CapsuleShape3D.new()
		(c.shape as CapsuleShape3D).radius = BOX
		_box.add_child(c)
		_boxes.append(c)
	for i in points.size():
		if i < spikes.size() and spikes[i] != Vector3.INF:
			_posts.append(_spike(spikes[i], points[i]))
	_lay()


func _spike(foot: Vector3, top: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = SPIKE
	add_child(m)
	m.set_meta("foot", foot)
	m.set_meta("top", top)
	m.visible = false
	return m


func _physics_process(delta: float) -> void:
	_t += delta
	if not is_instance_valid(by) or by.situation == &"dead":
		if state != Is.GONE:
			go()
	match state:
		Is.SPAT:
			if _t >= flight:
				state = Is.LOOSE
				_t = 0.0
		Is.LOOSE:
			if _t >= loose_for:
				state = Is.TIGHT
				_t = 0.0
				Sfx.play_def(tight_sound, _middle())
		Is.TIGHT:
			_catch()
			if lasts >= 0.0:
				lasts -= delta
				if lasts <= 0.0:
					go()
		Is.GONE:
			if _t >= FADE:
				queue_free()
	_lay()


## It comes loose and fades: nothing was cut.
func go() -> void:
	if state == Is.GONE:
		return
	state = Is.GONE
	_t = 0.0
	_box.collision_layer = 0
	remove_from_group("hittable")


## You cut it at `at`.
func cut(at: Vector3) -> void:
	if state == Is.GONE:
		return
	go()
	Sfx.play_def(cut_sound, at)
	Fx.impact(at, Color(0.8, 1.0, 0.88), 1.0)
	was_cut.emit(at)


func tight() -> bool:
	return state == Is.TIGHT


## For what lands on it (Combat.hit_capsule): the length of it nearest to you.
func get_hit_capsule() -> Array:
	var p := Players.nearest_target(points[points.size() / 2])
	var eye := p.global_position + Vector3.UP * 1.5 if p != null else points[0]
	var best := [points[0], points[1], 0.1]
	var d := INF
	for i in points.size() - 1:
		var e := Geometry3D.get_closest_point_to_segment(eye, points[i], points[i + 1]).distance_squared_to(eye)
		if e < d:
			d = e
			best = [points[i], points[i + 1], 0.1]
	return best


func receive_hit(h: HitInfo) -> HitResult:
	cut(h.at)
	return HitResult.new()


func take_hit(_amount: float, at: Vector3) -> HitResult:
	cut(at)
	return HitResult.new()


func _middle() -> Vector3:
	return (points[points.size() - 1] + points[points.size() - 2]) * 0.5


# Who runs into it: between where they were a tick ago and where they are, however fast.
func _catch() -> void:
	for p: Node3D in get_tree().get_nodes_in_group("player"):
		if not p.has_method("receive_hit"):
			continue
		var now := p.global_position
		var was: Vector3 = _was.get(p, now)
		_was[p] = now
		if was.distance_to(now) > 6.0:   # (put somewhere else)
			was = now
		var tall := 1.8
		if p is Player:
			tall = (p as Player).slide_height if (p as Player).is_low() else (p as Player).stand_height
		var steps := ceili(was.distance_to(now) / 0.2) + 1
		for s in steps:
			var at := was.lerp(now, float(s + 1) / steps)
			var feet := at + Vector3.UP * BODY
			var head := at + Vector3.UP * maxf(tall - BODY, BODY + 0.05)
			for i in points.size() - 1:
				var c := Geometry3D.get_closest_points_between_segments(feet, head, points[i], points[i + 1])
				if c[0].distance_to(c[1]) <= BODY + width:
					_cuts(p, c[1])
					return


func _cuts(p: Node3D, at: Vector3) -> void:
	var v := (p as CharacterBody3D).velocity if p is CharacterBody3D else Vector3.ZERO
	var k := clampf(v.length() / maxf(full_speed, 0.1), clampf(least, 0.0, 1.0), 1.0)
	var way := Vector3(v.x, 0.0, v.z)
	way = way.normalized() if way.length() > 0.5 else (p.global_position - at).slide(Vector3.UP).normalized()
	var h := hit.info(hit.damage * k * Fighter.damage_scale, way, "%s %s" % [by.title.to_lower(), "thread"])
	h.at = at
	h.by = by
	var before: float = p.get("health")
	by.struck.emit(h)
	p.call("receive_hit", h)
	var lost := before - float(p.get("health"))
	if by.feel != null and lost > 0.0:
		by.feel.hit_you(lost)
	cut_into.emit(p)
	if h.parried:   # (a perfect guard cuts it)
		cut(at)
	elif snaps and lost > 0.0:   # (dashed through it: it's still there)
		Sfx.play_def(cut_sound, at, 0.7, 1.3)
		go()
	else:
		_was.erase(p)


# Every length of it where it is now.
func _lay() -> void:
	var loose := 1.0
	var shake := 0.0
	var shown := light
	match state:
		Is.LOOSE:   # (the last moment it comes up off the floor)
			var up := clampf((_t / maxf(loose_for, 0.01) - 0.78) / 0.22, 0.0, 1.0)
			loose = 1.0 - up * up
			shown *= 0.75 + 0.25 * sin(_t * 26.0)
		Is.TIGHT:
			loose = 0.0
			shake = 0.10 * exp(-_t * 7.0)
			shown *= 1.0 if lasts < 0.0 or lasts > 1.0 else 0.3 + 0.7 * lasts
		Is.GONE:
			loose = minf(_t * 3.0, 1.0)
			shown *= 1.0 - _t / FADE
	var total := 0.0
	for i in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	var there := total * (clampf(_t / maxf(flight, 0.01), 0.0, 1.0) if state == Is.SPAT else 1.0)
	for i in _bits.size():
		var a := points[i]
		var b := points[i + 1]
		var d := b - a
		var l := maxf(d.length(), 0.05)
		var y := d / l
		var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
		_bits[i].global_transform = Transform3D(Basis(x * 0.2, -y * l, x.cross(-y) * 0.2), (a + b) * 0.5)
		_bits[i].set_instance_shader_parameter(&"radius", width)
		_bits[i].set_instance_shader_parameter(&"sag", loose * minf(_low(i), l * 0.25))
		_bits[i].set_instance_shader_parameter(&"shake", shake + (0.015 if state == Is.TIGHT else 0.0))
		_bits[i].set_instance_shader_parameter(&"tight", 1.0 if state == Is.TIGHT else 0.0)
		_bits[i].set_instance_shader_parameter(&"shown", maxf(shown, 0.0))
		_bits[i].set_instance_shader_parameter(&"from_end", clampf(there / l, 0.0, 1.0))
		_bits[i].visible = there > 0.0
		there -= l
		var c := _boxes[i]
		(c.shape as CapsuleShape3D).height = l + BOX * 2.0
		c.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	for m in _posts:
		var top: Vector3 = m.get_meta("top")
		var foot: Vector3 = m.get_meta("foot")
		m.visible = state != Is.SPAT
		var melt := 1.0 - (_t / FADE if state == Is.GONE else 0.0)
		KnotRig._bone(m, foot - Vector3.UP * 0.1, foot.lerp(top, melt) + Vector3.UP * 0.12 * melt, Vector3.FORWARD, 1.0)


# How far the `i`th length hangs through, loose: nearly to the floor where it lies across your way.
func _low(i: int) -> float:
	return 0.98 * maxf(minf(points[i].y, points[i + 1].y) - float(get_meta("floor", -INF)), 0.0) if i == points.size() - 2 else points[i].distance_to(points[i + 1]) * 0.14
