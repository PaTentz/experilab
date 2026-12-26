@tool
class_name Swarm
extends MultiMesh
## Many small things drawn as one (hands, nails, shots) that are put somewhere each of the game's steps, and glide from there to there in the pictures between
## two steps. Godot can do the gliding, but not while it draws on a processor core of its own, as this game does (Project Settings > Rendering > Driver >
## Threads > Thread Model: Separate; the editor doesn't): it would work on the same numbers from two cores at once. So then it's done here, over there.
## Put them with put() and jump(), tell their paint something with tell(), never with MultiMesh's own set_instance_...(), and hand it to its node with drawn_by().
## (Only a colour of its own is still set with set_instance_color(): that's safe, it just doesn't glide then.)
## Another MultiMesh that changes while it's shown doesn't glide then (Swarm.begins): two cores on the same numbers can end the game.

const NOTHING := Color(0, 0, 0, 0)        ## what a paint hears that was never told anything
const NOWHERE := Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)   ## where one is that was never put anywhere: of no size
const MOST_DUE := 6                       ## steps nobody drew (the window is down): past this all of them are put in their place at once

static var apart := false                 ## the picture is drawn on a core of its own (begins)

static var _gliding: Array[Swarm] = []    # the ones with something on its way

var _by: MultiMeshInstance3D              # what draws it
var _at: Array[Transform3D] = []          # where each was put last
var _step := -1                           # the step these are of:
var _who := PackedInt32Array()            # those put somewhere in it...
var _from: Array[Transform3D] = []        # ...from where...
var _to: Array[Transform3D] = []          # ...to where
var _said := PackedColorArray()           # what the paint of each was told last (empty: none was ever told anything)...
var _said_from := PackedColorArray()      # ...and of those of this step: from what...
var _said_to := PackedColorArray()        # ...to what
var _nth := PackedInt32Array()            # which of these each one is (if it's in there at all)
var _lent := false                        # the other core may be reading them: from now on they stay as they are
var _due: Array = []                      # [who, to where, told what] of steps that are over: that's where they are now
var _all_due := false


## At the game's start: is the picture drawn on a core of its own?
static func begins(tree: SceneTree) -> void:
	apart = not RenderingServer.is_on_render_thread()
	if apart:
		tree.node_added.connect(func(n: Node) -> void:
			if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
				Swarm._not_by_godot((n as MultiMeshInstance3D).multimesh)
				Swarm._not_by_godot.call_deferred((n as MultiMeshInstance3D).multimesh))   # (once more: it isn't done coming in yet)


func _init() -> void:
	if transform_format != MultiMesh.TRANSFORM_3D:   # (read out of a saved scene it is already, and full: Godot says no then)
		transform_format = MultiMesh.TRANSFORM_3D


## Room for this many. What was in there is gone.
func make_room(many: int) -> void:
	instance_count = many
	_at.clear()
	_at.resize(many)
	_at.fill(NOWHERE)
	_nth.clear()
	_nth.resize(many)
	_step = -1
	_who = PackedInt32Array()
	_from = []
	_to = []
	_said = PackedColorArray()
	_said_from = PackedColorArray()
	_said_to = PackedColorArray()
	_due = []
	_all_due = false


## Room for `many` that look like those of `other` (one out of a scene is shared by all that have it).
static func like(other: MultiMesh, many: int) -> Swarm:
	var s := Swarm.new()
	s.use_colors = other.use_colors
	s.use_custom_data = other.use_custom_data
	s.mesh = other.mesh
	s.make_room(many)
	return s


## `node` draws it.
func drawn_by(node: MultiMeshInstance3D) -> void:
	node.multimesh = self
	_by = node
	if apart:
		_not_by_godot(self)


static func _not_by_godot(which: MultiMesh) -> void:
	RenderingServer.multimesh_set_physics_interpolated(which.get_rid(), false)


## The `i`-th goes there in this step.
func put(i: int, where: Transform3D) -> void:
	if not apart:
		set_instance_transform(i, where)
		return
	_to[_place_of(i)] = where
	_at[i] = where


## ...and wasn't anywhere before: it isn't drawn on its way to there.
func put_at_once(i: int, where: Transform3D) -> void:
	put(i, where)
	jump(i)


## The `i`-th is where it was put, without gliding there.
func jump(i: int) -> void:
	if not apart:
		reset_instance_physics_interpolation(i)
		return
	var n := _place_of(i)
	_from[n] = _to[n]
	if not _said.is_empty():
		_said_from[n] = _said_to[n]


func jump_all() -> void:
	if not apart:
		reset_instances_physics_interpolation()
		return
	_from = _to.duplicate()
	_said_from = _said_to.duplicate()


## Where the `i`-th is in a picture `part` of the way from one step to the next (0..1).
func seen_at(i: int, part: float) -> Transform3D:
	var n := _nth[i]
	if _step < 0 or n >= _who.size() or _who[n] != i:
		return _at[i]
	return between(_from[n], _to[n], part, physics_interpolation_quality == INTERP_QUALITY_HIGH)


## The `i`-th one's paint hears this (INSTANCE_CUSTOM in its shader). It goes over to it within the step, as its place does.
func tell(i: int, what: Color) -> void:
	if not apart:
		set_instance_custom_data(i, what)
		return
	var n := _place_of(i)
	if _said.is_empty():   # (the first one that's told something)
		_said.resize(_at.size())
		_said.fill(NOTHING)
		_said_from.resize(_who.size())
		_said_from.fill(NOTHING)
		_said_to = _said_from.duplicate()
	_said_to[n] = what
	_said[i] = what


## What the `i`-th one's paint has heard in a picture `part` of the way from one step to the next.
func heard_at(i: int, part: float) -> Color:
	var n := _nth[i]
	if _said.is_empty():
		return NOTHING
	if _step < 0 or n >= _who.size() or _who[n] != i:
		return _said[i]
	return _said_from[n].lerp(_said_to[n], part)


# Its place in this step's lists.
func _place_of(i: int) -> int:
	var now := Engine.get_physics_frames()
	if now != _step:
		_next_step(now)
	elif _lent:   # (put between two steps, and they were handed over already. Every list: packed ones are the same one over there too)
		_who = _who.duplicate()
		_from = _from.duplicate()
		_to = _to.duplicate()
		_said_from = _said_from.duplicate()
		_said_to = _said_to.duplicate()
		_lent = false
	var n := _nth[i]
	if n < _who.size() and _who[n] == i:
		return n
	n = _who.size()
	_nth[i] = n
	_who.append(i)
	_from.append(_at[i])
	_to.append(_at[i])
	if not _said.is_empty():
		_said_from.append(_said[i])
		_said_to.append(_said[i])
	return n


func _next_step(now: int) -> void:
	if _step < 0:
		if not _gliding.has(self):
			_gliding.append(self)
		if not RenderingServer.frame_pre_draw.is_connected(Swarm._before_picture):
			RenderingServer.frame_pre_draw.connect(Swarm._before_picture)
	elif _due.size() >= MOST_DUE:
		_all_due = true
		_due = []
	elif not _all_due:
		_due.append([_who, _to, _said_to])
	_step = now
	_who = PackedInt32Array()
	_from = []
	_to = []
	_said_from = PackedColorArray()
	_said_to = PackedColorArray()
	_lent = false


static func _before_picture() -> void:
	var now := Engine.get_physics_frames()
	var now_at := Engine.get_physics_interpolation_fraction()
	for i in range(_gliding.size() - 1, -1, -1):
		if not _gliding[i]._glide(now, now_at if _gliding[i]._does_glide() else 1.0):
			_gliding.remove_at(i)


# Not when its node says it's to be where it's put at once (its Physics Interpolation: Off, or of what it hangs on).
func _does_glide() -> bool:
	return not is_instance_valid(_by) or _by.is_physics_interpolated_and_enabled()


# Handed over for this picture. False: nothing is on its way any more.
func _glide(now: int, part: float) -> bool:
	if _step < 0:   # (made anew meanwhile)
		return false
	var goes_on := now == _step
	if not goes_on:
		_next_step(now)
		_step = -1
	if _all_due:   # (each where it is now; those on their way come after)
		_due = [[PackedInt32Array(range(_at.size())), _at.duplicate(), _said.duplicate()]]
		_all_due = false
	elif _due.size() == 1 and _due[0][0] == _who:   # (the same ones go on: as always)
		_due = []
	RenderingServer.call_on_render_thread(Swarm._put_them.bind(get_rid(), _due, _who, _from, _to, _said_from, _said_to, part, physics_interpolation_quality == INTERP_QUALITY_HIGH))
	_due = []
	_lent = true
	return goes_on


# (On the other core. What it's given stays as it is: see _lent.)
static func _put_them(which: RID, due: Array, who: PackedInt32Array, from: Array[Transform3D], to: Array[Transform3D], said_from: PackedColorArray, said_to: PackedColorArray, part: float, turns: bool) -> void:
	RenderingServer.multimesh_set_physics_interpolated(which, false)
	for d: Array in due:
		var those: PackedInt32Array = d[0]
		var there: Array[Transform3D] = d[1]
		var told: PackedColorArray = d[2]
		for n in those.size():
			RenderingServer.multimesh_instance_set_transform(which, those[n], there[n])
		for n in told.size():
			RenderingServer.multimesh_instance_set_custom_data(which, those[n], told[n])
	for n in who.size():
		RenderingServer.multimesh_instance_set_transform(which, who[n], between(from[n], to[n], part, turns))
	for n in said_to.size():
		RenderingServer.multimesh_instance_set_custom_data(which, who[n], said_from[n].lerp(said_to[n], part))


## Part of the way from `a` to `b`, as Godot does it. `turns`: it stays as big as it is while it turns.
static func between(a: Transform3D, b: Transform3D, part: float, turns := false) -> Transform3D:
	if turns and not is_zero_approx(a.basis.determinant()) and not is_zero_approx(b.basis.determinant()):   # (what has no size has no turn)
		return a.interpolate_with(b, part)
	return Transform3D(a.basis.x.lerp(b.basis.x, part), a.basis.y.lerp(b.basis.y, part), a.basis.z.lerp(b.basis.z, part), a.origin.lerp(b.origin, part))
