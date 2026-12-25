class_name PassingLines
extends CanvasLayer
## Shows what people say over their heads (every SpeechBubble in the place) and keeps the words apart: a bubble never lies on another one, on the
## talk you're in, on your answers, on the E or on the face of someone who talks. One that has no room over its head goes up or aside, and its
## tail still points at who says it. Who spoke first keeps their place. Talk has one of these.

const BOX := preload("res://scenes/ui/bubble.tscn")
const GAP := 5.0        ## this much room between two of them, in pixels
const FURTHEST := 260.0 ## one that would have to go further from its head than this waits until there's room
const FADES := 0.5      ## it fades out over this many metres past where you can still read it
const EDGE := 10.0      ## it stays this far inside the screen
const HEALTH := 100.0   ## ...and this far off the bottom of it
const OFF_SCREEN := 90.0   ## a head this far outside the screen still has its bubble in it
const FACE := 0.45      ## this much of someone under their words stays in sight, in metres
const FACE_MOST := 70.0 ## ...but no more than this, in pixels

var _boxes := {}        ## SpeechBubble -> its BubbleBox
var _aside := {}        ## SpeechBubble -> how far it stands from its place over the head


func _init() -> void:
	layer = UiLayers.WORDS
	process_priority = 82   # (after the camera, the E and the talk: they're where they'll be in this picture)


## Its box on the screen, or null while it isn't shown.
func box_of(bubble: SpeechBubble) -> BubbleBox:
	var box: BubbleBox = _boxes.get(bubble)
	return box if box != null and box.visible else null


func _process(delta: float) -> void:
	for b: Variant in _boxes.keys():
		if not is_instance_valid(b):
			(_boxes[b] as Node).queue_free()
			_boxes.erase(b)
			_aside.erase(b)
	var cam := get_viewport().get_camera_3d()
	var up: Array[SpeechBubble] = []
	for n in get_tree().get_nodes_in_group(SpeechBubble.GROUP):
		var b := n as SpeechBubble
		if cam != null and b.saying() and _reads(b) > 0.0 and not cam.is_position_behind(b.at()):
			up.append(b)
		elif _boxes.has(b):
			(_boxes[b] as BubbleBox).visible = false
			_aside.erase(b)
	up.sort_custom(func(a: SpeechBubble, b: SpeechBubble) -> bool: return a.since < b.since)
	var view := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var taken := Talk.taken()
	for b in up:
		taken.append(_face(b, cam))
	for i in up.size():
		_place(up[i], cam.unproject_position(up[i].at()), view, taken, delta)
		(_boxes[up[i]] as BubbleBox).z_index = up.size() - i   # (one that had to go aside has a long tail: it goes behind the others, not over their words)


## Where the face of who says it is on the screen.
func _face(b: SpeechBubble, cam: Camera3D) -> Rect2:
	var top := cam.unproject_position(b.at())
	var high := minf(top.distance_to(cam.unproject_position(b.at() - cam.global_basis.y * FACE)), FACE_MOST)
	return Rect2(top - Vector2(high * 0.4, 0.0), Vector2(high * 0.8, high))


func _place(b: SpeechBubble, head: Vector2, view: Rect2, taken: Array[Rect2], delta: float) -> void:
	var box: BubbleBox = _boxes.get(b)
	if box == null:
		box = BOX.instantiate()
		add_child(box)
		_boxes[b] = box
	box.fill(b.text, b.who, "", b.words, b.edge)
	if not view.grow(OFF_SCREEN).has_point(head):
		box.visible = false
		return
	var over := Rect2(head - Vector2(box.size.x * 0.5, box.size.y + box.look.tail_length), box.size)
	var free := room_for(over, taken, inside(view.size), _aside.get(b, Vector2.ZERO))
	box.visible = free.is_finite()
	if not box.visible:
		_aside.erase(b)
		return
	var aside: Vector2 = _aside.get(b, free - over.position)
	aside = aside.lerp(free - over.position, 1.0 - exp(-16.0 * delta))
	if not _is_free(Rect2(over.position + aside, box.size), taken):   # (it glides to its new place, but not over anyone's words)
		aside = free - over.position
	_aside[b] = aside
	box.position = over.position + aside
	box.points_at = head
	box.modulate.a = _reads(b)
	taken.append(box.get_rect())


## The part of the screen bubbles stay in (a talk's too): not the bottom of it, where your health is.
static func inside(screen: Vector2) -> Rect2:
	return Rect2(Vector2.ONE * EDGE, screen - Vector2(EDGE * 2.0, EDGE + HEALTH))


## How well you can read it from where you stand: 1 near, 0 too far. (Where YOU are, not the camera: the same from behind him.)
static func _reads(b: SpeechBubble) -> float:
	var me := Players.local()
	if me == null:
		return 1.0
	return clampf(1.0 - (me.head.global_position.distance_to(b.at()) - b.read_from) / FADES, 0.0, 1.0)


static func _is_free(spot: Rect2, taken: Array[Rect2]) -> bool:
	var with_room := spot.grow(GAP - 1.0)
	for t in taken:
		if with_room.intersects(t):
			return false
	return true


## The nearest spot to `want` where a box of its size lies on none of `taken` and inside `view` (where it is if it's free): up or to the side,
## never down over who says it. `was`: how far aside it stands now, so it doesn't jump between two that are as good. Vector2(INF, INF): there's
## none near enough.
static func room_for(want: Rect2, taken: Array[Rect2], view: Rect2, was := Vector2.ZERO) -> Vector2:
	var into := Rect2(want.position.clamp(view.position, (view.end - want.size).max(view.position)), want.size)
	var xs := [into.position.x]
	var ys := [into.position.y]
	for t in taken:
		xs.append_array([t.position.x - want.size.x - GAP, t.end.x + GAP])
		if t.position.y - want.size.y - GAP < into.position.y:
			ys.append(t.position.y - want.size.y - GAP)
	var best := Vector2(INF, INF)
	var least := FURTHEST
	for x: float in xs:
		for y: float in ys:
			var spot := Rect2(Vector2(x, y), want.size)
			var far := spot.position.distance_to(want.position)
			if spot.position.distance_to(want.position + was) < 12.0:
				far -= 25.0
			if far < least and view.encloses(spot) and _is_free(spot, taken):   # (in this order: the last one is the slow one)
				least = far
				best = spot.position
	return best
