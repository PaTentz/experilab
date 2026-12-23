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
		LevelEvents.words_changed(self)
## Event: the level event word that starts it.
@export var event := "":
	set(v):
		event = v
		LevelEvents.words_changed(self)
## Always: seconds ahead or behind the others (to stagger a row of them). Stood on and
## Event: seconds it waits after being set off (a falling platform's wobble).
@export_custom(PROPERTY_HINT_RANGE, "0,30,0.05,or_greater,suffix:s") var delay := 0.0
@export_group("")
# The same for every one of them: the Lab (F1) sets these.
@export var moving := true          ## movers move (off: everything stops where it is)
@export_range(0.1, 4.0, 0.05) var speed_scale := 1.0   ## every mover's speed times this (2 = twice as fast, 0.5 = half)

var running := false     ## it's moving (or waiting out its delay)
var t := 0.0             ## seconds into its motion
var spent := false       ## a Once trip that stays at its end is done for good
var pieces_taken := 0    ## level pieces it made its own (tests)
var _base := Transform3D()
var _wait := 0.0
var _line: MeshInstance3D


# The Inspector shows only what its kind and its start use.
func _validate_property(p: Dictionary) -> void:
	var unused := false
	match p["name"]:
		"offset":
			unused = kind != Kind.SLIDE
		"points":
			unused = kind != Kind.PATH
		"axis":
			unused = kind != Kind.SWING and kind != Kind.SPIN
		"angle":
			unused = kind != Kind.SWING
		"time":
			unused = kind == Kind.STILL
		"pause", "smooth", "loop":
			unused = kind != Kind.SLIDE and kind != Kind.PATH
		"return_after":
			unused = (kind != Kind.SLIDE and kind != Kind.PATH) or loop != Loop.ONCE
		"event":
			unused = start != Start.EVENT
	if unused:
		p["usage"] = PROPERTY_USAGE_NO_EDITOR


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if get_child_count() == 0:
		out.append("Nothing moves with it: put level pieces (a Box, a Slab...) or a hazard under it.")
	if kind == Kind.SLIDE and offset.is_zero_approx():
		out.append("It slides nowhere: set Offset, where it goes from where it stands.")
	if kind == Kind.PATH and points.is_empty():
		out.append("It has no path: add the corners it goes through to Points.")
	if start == Start.EVENT:
		if event == "":
			out.append("It waits for a level event but has no word: write the one an Event Zone or an Encounter sends in Event.")
		elif LevelEvents.warn_unsent(self, event) != "":
			out.append(LevelEvents.warn_unsent(self, event))
	return out


## The level event words it waits for (LevelEvents).
func hears() -> PackedStringArray:
	return PackedStringArray([event]) if start == Start.EVENT and event != "" else PackedStringArray()


func _ready() -> void:
	if Engine.is_editor_hint():
		create_shape_owner(self)   # (its shapes come from its pieces, in the game: this stops Godot's warning that it has none)
		child_order_changed.connect(update_configuration_warnings)
		_redraw()
		return
	add_to_group(GROUP)
	LabKnobs.join(self)   # (its knobs in the Lab: lab_section below)
	add_to_group(LevelEvents.GROUP)
	sync_to_physics = true   # (moved in physics: whoever stands on it is carried)
	_base = transform
	take_pieces()
	if start == Start.ALWAYS and kind != Kind.STILL:
		running = true
		t = delay


## The Pieces and Wholes under it become its own shapes and looks; anything else under them stays.
func take_pieces() -> void:
	var inv := global_transform.affine_inverse()
	for w: Whole in find_children("*", "Whole", true, false):
		if not w.taken and Piece.holder_of(w) == self:
			w.add_to(self, inv * w.global_transform, true)
	var mine: Array[Piece] = []
	for p: Piece in find_children("*", "Piece", true, false):
		if Piece.holder_of(p) != self:
			continue
		if not p.is_melted_in():
			p.add_to(self, p.unscaled(inv * p.global_transform))
		pieces_taken += 1
		mine.append(p)
	Piece.clear_away(mine)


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
			var round_at := fmod(at, one + pause)
			return _ease(round_at / one) if round_at < one else 1.0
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
	update_configuration_warnings()
	if _line != null:
		_line.queue_free()
	var pts := PackedVector3Array()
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
	var drawn := EditorView.joined(pts)
	if pts.size() >= 2 and (kind == Kind.SLIDE or kind == Kind.PATH):
		for d: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
			drawn.append(pts[-1] - d * 0.3)
			drawn.append(pts[-1] + d * 0.3)
	_line = EditorView.lines(drawn, Color(1.0, 0.8, 0.2), true)
	add_child(_line, false, Node.INTERNAL_MODE_BACK)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Movers"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in


## The settings that only do something with a switch set: the Lab shows each only then.
func lab_needs() -> Dictionary:
	return {"speed_scale": {"moving": [true]}}
