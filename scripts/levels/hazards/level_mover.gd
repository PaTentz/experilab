@tool
class_name LevelMover
extends AnimatableBody3D
## Something in a level that moves (docs/hazards.md): a platform, a door, a swinging arm, a
## spinning beam. Put level pieces (Box, Slab...) and hazards under it: they move with it.
## Its pieces become its own solid shapes (not merged into the level), so it carries you when
## you stand on it, and the hook catches it and rides along.
##
## How it moves (kind):
##   Slide  there and back between where it stands and `offset`
##   Swing  back and forth around `axis` through its origin (put the pivot at the top)
##   Spin   round and round `axis`
##   Path   through `points` in order (constant speed)
##   Still  doesn't move by itself (an AnimationPlayer or an arena event can move it)
## When it starts (start): always, when you stand on it (a falling platform), or on a level
## event (LevelEvents: an EventZone, an arena event).
## In the editor its route is drawn as a thin line. Lab > Movers scales every one's speed.

enum Kind { SLIDE, SWING, SPIN, PATH, STILL }
enum Loop { BACK_AND_FORTH, AROUND, ONCE }
enum Start { ALWAYS, STOOD_ON, EVENT }

const GROUP := "movers"

@export var moving := true          ## movers move (off: everything stops where it is)
@export_range(0.1, 4.0, 0.05) var speed_scale := 1.0   ## every mover's speed times this (2 = twice as fast, 0.5 = half)

@export_group("Placed")
## How it moves (see above).
@export var kind := Kind.SLIDE:
	set(v):
		kind = v
		_redraw()
		notify_property_list_changed()
## Slide: where it goes, from where it stands, in its own directions (turn the mover to turn the route).
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var offset := Vector3(0, 0, 6):
	set(v):
		offset = v
		_redraw()
## Path: the corners it goes through after where it stands, in its own directions.
@export var points: Array[Vector3] = []:
	set(v):
		points = v
		_redraw()
## Swing and Spin: the line it turns around, in its own directions (up = turns flat like a fan).
@export var axis := Vector3.UP:
	set(v):
		axis = v
		_redraw()
## Swing: how far it swings each way, in degrees.
@export_range(1.0, 180.0, 1.0, "suffix:°") var angle := 60.0:
	set(v):
		angle = v
		_redraw()
## Seconds: Slide and Path: one way. Swing: one full swing there and back. Spin: one turn
## (less than 0 turns the other way).
@export_custom(PROPERTY_HINT_RANGE, "-60,60,0.1,or_greater,or_less,suffix:s") var time := 3.0
## Slide and Path: seconds it waits at each end.
@export_custom(PROPERTY_HINT_RANGE, "0,30,0.1,or_greater,suffix:s") var pause := 0.5
## Slide and Path: slows into the ends and speeds out of them (off: steady speed, sharp turns).
@export var smooth := true
## Slide and Path: back and forth, round (a path goes from the last corner to the first; a
## slide snaps back), or once (it stays at the end, or comes back after `return_after`).
@export var loop := Loop.BACK_AND_FORTH:
	set(v):
		loop = v
		_redraw()   # (an Around path draws back to its start)
		notify_property_list_changed()
## Once: seconds at the end before it goes back to the start (0 = it stays). Back at the
## start, it can be set off again.
@export_custom(PROPERTY_HINT_RANGE, "0,60,0.1,or_greater,suffix:s") var return_after := 0.0
## When it starts moving.
@export var start := Start.ALWAYS:
	set(v):
		start = v
		notify_property_list_changed()
## Event: the level event word that starts it.
@export var event := ""
## Always: seconds ahead or behind the others (to stagger a row of them). Stood on and
## Event: seconds it waits after being set off (a falling platform's wobble).
@export_custom(PROPERTY_HINT_RANGE, "0,30,0.05,or_greater,suffix:s") var delay := 0.0
@export_group("")

var running := false     ## it's moving (or waiting out its delay)
var t := 0.0             ## seconds into its motion
var spent := false       ## a Once trip that stays at its end is done for good
var pieces_taken := 0    ## level pieces it made its own (tests)
var _base := Transform3D()
var _wait := 0.0
var _line: MeshInstance3D


func _validate_property(p: Dictionary) -> void:
	var hide := false
	match p["name"]:
		"offset":
			hide = kind != Kind.SLIDE
		"points":
			hide = kind != Kind.PATH
		"axis":
			hide = kind != Kind.SWING and kind != Kind.SPIN
		"angle":
			hide = kind != Kind.SWING
		"time":
			hide = kind == Kind.STILL
		"pause", "smooth", "loop":
			hide = kind != Kind.SLIDE and kind != Kind.PATH
		"return_after":
			hide = (kind != Kind.SLIDE and kind != Kind.PATH) or loop != Loop.ONCE
		"event":
			hide = start != Start.EVENT
	if hide:
		p["usage"] = PROPERTY_USAGE_NO_EDITOR


func _ready() -> void:
	if Engine.is_editor_hint():
		_redraw()
		return
	add_to_group(GROUP)
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)
	add_to_group(LevelEvents.GROUP)
	sync_to_physics = true   # (moved in physics: whoever stands on it is carried)
	_base = transform
	take_pieces()
	if start == Start.ALWAYS and kind != Kind.STILL:
		running = true
		t = delay


## Its pieces (and pieces inside them) become its own shapes and looks; anything else under
## a piece stays, moved up to the mover.
func take_pieces() -> void:
	var inv := global_transform.affine_inverse()
	for w: Whole in find_children("*", "Whole", true, false):
		if w.rider_of() == self:
			_take_whole(w, inv * w.global_transform)
	var mine: Array[Node] = []
	for p: Node in find_children("*", "Piece", true, false):
		if p.has_method("holder") and p.call("holder") == self:
			mine.append(p)
	for p: Node in mine:
		var rel: Transform3D = inv * (p as Node3D).global_transform
		if not rel.basis.get_scale().is_equal_approx(Vector3.ONE):
			push_warning("Piece %s is scaled: set its size instead (the scale is left out)" % p.get_path())
		rel.basis = rel.basis.orthonormalized()
		for part: Dictionary in p.call("parts"):
			var xf: Transform3D = rel * (part["xf"] as Transform3D)
			if part["shape"] != null:
				var cs := CollisionShape3D.new()
				cs.shape = part["shape"]
				cs.transform = xf
				Surface.tag(cs, part.get("surface"))
				add_child(cs)
			if part["mesh"] != null:
				var mi := MeshInstance3D.new()
				mi.mesh = part["mesh"]
				mi.material_override = part["mat"]
				mi.transform = xf
				add_child(mi)
		pieces_taken += 1
	for p: Node in mine:
		for c: Node in p.get_children():
			if not c.has_method("boxes"):
				c.reparent(self)
		p.get_parent().remove_child(p)
		p.queue_free()


# A Whole under it: its baked surface, riding along (its look is laid on it, not on the world).
func _take_whole(w: Whole, rel: Transform3D) -> void:
	if w.baked == null:
		push_warning("Whole %s was never baked: baking it now (press its Bake button)" % w.get_path())
		w.baked = w.bake()
	for i in w.baked.meshes.size():
		var cs := CollisionShape3D.new()
		cs.shape = w.baked.shapes[i]
		cs.transform = rel
		Surface.tag(cs, w.baked.surfaces[i])
		add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = w.baked.meshes[i]
		mi.transform = rel
		mi.material_override = w.baked.surfaces[i].look()
		add_child(mi)
		mi.set_instance_shader_parameter(&"rides", 1.0)
	pieces_taken += w.pieces().size()
	w.get_parent().remove_child(w)
	w.queue_free()


## Set it off (Stood on / Event, or by hand): it starts after its delay. Already going: nothing.
func set_off() -> void:
	if running or spent or kind == Kind.STILL:
		return
	running = true
	t = 0.0
	_wait = delay


func on_level_event(word: String) -> void:
	if start == Start.EVENT and word == event:
		set_off()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not running and start == Start.STOOD_ON and _stood_on():
		set_off()
	if not running or not moving:
		return
	if _wait > 0.0:
		_wait -= delta
		return
	t += delta * speed_scale
	transform = _base * pose(t)
	if loop == Loop.ONCE and (kind == Kind.SLIDE or kind == Kind.PATH) and t >= _once_length():
		running = false
		if return_after > 0.0:   # back at the start: it can go again
			t = 0.0
			transform = _base
		else:   # at the end for good
			spent = true
			transform = _base * pose(_once_length())


## How long a Once trip takes in all (there, plus there-wait-back when it returns).
func _once_length() -> float:
	var one := absf(time)
	return one if return_after <= 0.0 else one * 2.0 + return_after


## Where it is (relative to where it stands) `at` seconds into its motion.
func pose(at: float) -> Transform3D:
	var one := maxf(absf(time), 0.01)
	match kind:
		Kind.SLIDE:
			return Transform3D(Basis(), offset * _progress(at, one))
		Kind.PATH:
			return Transform3D(Basis(), _along_path(_progress(at, one)))
		Kind.SWING:
			var ax := axis.normalized() if axis.length() > 0.001 else Vector3.UP
			return Transform3D(Basis(ax, deg_to_rad(angle) * sin(TAU * at / one)), Vector3.ZERO)
		Kind.SPIN:
			var ax := axis.normalized() if axis.length() > 0.001 else Vector3.UP
			return Transform3D(Basis(ax, TAU * at / time if absf(time) > 0.01 else 0.0), Vector3.ZERO)
	return Transform3D()


## Slide and Path: how far along (0 = start, 1 = end) at `at` seconds, with the waits and the loop.
func _progress(at: float, one: float) -> float:
	match loop:
		Loop.ONCE:
			if at <= one:
				return _ease(at / one)
			if return_after <= 0.0 or at <= one + return_after:
				return 1.0
			return 1.0 - _ease(clampf((at - one - return_after) / one, 0.0, 1.0))
		Loop.AROUND:
			var u := fmod(at, one + pause)
			return _ease(u / one) if u < one else 1.0
	var cycle := 2.0 * (one + pause)
	var u := fmod(at, cycle)
	if u < one:
		return _ease(u / one)
	if u < one + pause:
		return 1.0
	if u < 2.0 * one + pause:
		return 1.0 - _ease((u - one - pause) / one)
	return 0.0


func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x) if smooth else x


## A point `f` of the way along the path (start, the corners, and back to the start when it
## goes round), at steady speed.
func _along_path(f: float) -> Vector3:
	var pts: Array[Vector3] = [Vector3.ZERO]
	pts.append_array(points)
	if loop == Loop.AROUND and pts.size() > 1:
		pts.append(Vector3.ZERO)
	if pts.size() < 2:
		return Vector3.ZERO
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	if total <= 0.0:
		return Vector3.ZERO
	var want := clampf(f, 0.0, 1.0) * total
	for i in pts.size() - 1:
		var leg := pts[i].distance_to(pts[i + 1])
		if want <= leg or i == pts.size() - 2:
			return pts[i].lerp(pts[i + 1], clampf(want / maxf(leg, 0.001), 0.0, 1.0))
		want -= leg
	return pts[-1]


## Is a player standing on it?
func _stood_on() -> bool:
	for p: Player in Players.all():
		if not p.is_on_floor():
			continue
		for i in p.get_slide_collision_count():
			if p.get_slide_collision(i).get_collider() == self:
				return true
	return false


## In the editor: its route as a thin line (and where it ends up, as a small cross).
func _redraw() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _line == null:
		_line = MeshInstance3D.new()
		add_child(_line, false, Node.INTERNAL_MODE_BACK)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.8, 0.2)
		m.no_depth_test = true
		_line.material_override = m

	var im := ImmediateMesh.new()
	var pts: Array[Vector3] = []
	match kind:
		Kind.SLIDE:
			pts = [Vector3.ZERO, offset]
		Kind.PATH:
			pts = [Vector3.ZERO]
			pts.append_array(points)
			if loop == Loop.AROUND:
				pts.append(Vector3.ZERO)
		Kind.SWING, Kind.SPIN:
			var ax := axis.normalized() if axis.length() > 0.001 else Vector3.UP
			var arm := ax.cross(Vector3.FORWARD if absf(ax.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized() * 2.0
			if kind == Kind.SWING:   # (the pivot's arm hangs down when it can)
				var down := Vector3.DOWN - ax * ax.dot(Vector3.DOWN)
				if down.length() > 0.1:
					arm = down.normalized() * 2.0
			var a := deg_to_rad(angle) if kind == Kind.SWING else PI
			for i in 33:
				pts.append(Basis(ax, lerpf(-a, a, i / 32.0)) * arm)
	if pts.size() >= 2:
		im.surface_begin(Mesh.PRIMITIVE_LINES)
		for i in pts.size() - 1:
			im.surface_add_vertex(pts[i])
			im.surface_add_vertex(pts[i + 1])
		if kind == Kind.SLIDE or kind == Kind.PATH:
			var e: Vector3 = pts[-1]
			for d: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
				im.surface_add_vertex(e - d * 0.3)
				im.surface_add_vertex(e + d * 0.3)
		im.surface_end()
	_line.mesh = im


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Movers"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
