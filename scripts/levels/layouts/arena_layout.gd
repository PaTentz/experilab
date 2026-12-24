@tool
class_name ArenaLayout
extends Node3D
## One way a hall can stand (docs/endless_mode.md): the root of a layout scene. Place Pieces in it where they stand in the hall, and
## EnemySpots where enemies may come in. In the game ArenaLayouts brings it: each thing right under this node is one block, which slides out
## of the floor, a wall or the ceiling by itself, whichever it touches (a Node3D with pieces under it: they move as one, a ramp with what it
## leads to). One that is a LevelMover goes on moving while the layout stands (lifts, ledges that come and go...): its Kind, Offset, Time, Pause
## and Delay count, it always moves. The editor draws the hall's inside as an outline.

## The inside of the hall it stands in, from corner to corner: the blocks come out of its sides.
@export var hall := AABB(Vector3(-36, 0, -36), Vector3(72, 48, 72))


func _ready() -> void:
	if Engine.is_editor_hint():
		_outline()


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	for slot: String in ["ground", "air"]:
		if spots(slot).size() < 4:
			out.append("Only %d places for enemies with the slot \"%s\": put at least 4 EnemySpots in it, better 10." % [spots(slot).size(), slot])
	return out


## Its blocks, ready to come out. (One that moves takes its LevelMover with it: ask once.)
func blocks() -> Array[LayoutBlock]:
	var out: Array[LayoutBlock] = []
	for c in get_children():
		var parts := []
		_gather(c, Transform3D(), parts)
		if parts.is_empty():
			continue
		var mover := c as LevelMover
		if mover != null:   # (only how it moves is needed from here on)
			mover.owner = null
			remove_child(mover)
			for its in mover.get_children():
				its.free()
		out.append(LayoutBlock.of(parts, hall, mover))
	return out


func _gather(n: Node, at: Transform3D, into: Array) -> void:
	if not n is Node3D or n is EnemySpot:
		return
	at = at * (n as Node3D).transform
	if n is Piece:
		for p: Dictionary in (n as Piece).parts():
			p["xf"] = at.orthonormalized() * (p["xf"] as Transform3D)
			into.append(p)
	for c in n.get_children():
		_gather(c, at, into)


## Where enemies of this slot ("ground", "air") may come in, in the layout's space.
func spots(slot: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	for s: EnemySpot in find_children("*", "EnemySpot", true, false):
		if s.slot != slot:
			continue
		var at := s.position
		var up := s.get_parent()
		while up != self and up is Node3D:
			at = (up as Node3D).transform * at
			up = up.get_parent()
		out.append(at)
	return out


# The hall's inside, in the editor only.
func _outline() -> void:
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in 8:
		for bit: int in [1, 2, 4]:
			if i & bit == 0:
				for k: int in [i, i | bit]:
					lines.surface_add_vertex(hall.position + hall.size * Vector3(k & 1, (k >> 1) & 1, (k >> 2) & 1))
	lines.surface_end()
	var shown := MeshInstance3D.new()
	shown.mesh = lines
	add_child(shown, false, Node.INTERNAL_MODE_BACK)
