class_name CityLook
extends Node3D
## A piece of VERTIGO that looks like the city (docs/vertigo_look.md): the CityCovers under it give the
## level's plain blocks a new skin, and everything else under it (signs, steam, what floats outside) is
## only there to look at. Lab > World > City look: off = the colored squares again, and none of this.
## The level calls cover() while it builds, before its blocks are drawn.

var _squares: Node3D   ## the same blocks as they were, shown while the city look is off


func _ready() -> void:
	Look.city_look_changed.connect(_show)


## Takes the blocks its covers want out of what the level draws, and draws them both ways.
func cover(level: Greybox) -> void:
	_squares = Node3D.new()
	_squares.name = "Squares"
	level.add_child(_squares)
	var covers := find_children("*", "CityCover", true, false)
	var plain := {}   # material -> SurfaceTool
	var new := {}     # cover -> arrays
	for i: int in level._pending.duplicate():
		var part: Dictionary = level.parts[i]
		var xf: Transform3D = part["xf"]
		var box: Vector3 = part["size"]
		var left: Array[AABB] = []   # what's still drawn as it was
		var taken := false
		for c: CityCover in covers:
			if c.instead_of != null and c.instead_of.look() != part["mat"]:
				continue
			var area := c.area(level)
			if not c.cut:
				if area.has_point(xf.origin):
					_take(c, new, plain, xf, box, part["mat"], float(i))
					taken = true
					break
				continue
			var all := AABB(xf.origin - box * 0.5, box)   # (only unturned blocks are cut)
			if not xf.basis.is_equal_approx(Basis()):
				continue
			var rest: Array[AABB] = left if taken else ([all] as Array[AABB])
			var still: Array[AABB] = []
			for r in rest:
				var inside := r.intersection(area)
				if inside.size.x <= 0.01 or inside.size.y <= 0.01 or inside.size.z <= 0.01:
					still.append(r)
					continue
				taken = true
				_take(c, new, plain, Transform3D(Basis(), inside.get_center()), inside.size, part["mat"], float(i))
				still.append_array(_around(r, inside))
			left = still
		if not taken:
			continue
		level._pending.erase(i)
		for r in left:
			level.look(Piece.box_mesh(r.size), Transform3D(Basis(), r.get_center()), part["mat"])
	for mat: Material in plain:
		_draw(_squares, (plain[mat] as SurfaceTool).commit(), mat, true)
	for c: CityCover in new:
		var mesh := CityCover.mesh_of(new[c])
		var to_mine := global_transform.affine_inverse() * level.global_transform
		_draw(self, mesh, c.material, c.shadows).transform = to_mine
		if c.over != null:
			_draw(self, mesh, c.over, false).transform = to_mine
	_show()


func _take(c: CityCover, new: Dictionary, plain: Dictionary, xf: Transform3D, box: Vector3, mat: Material, chance: float) -> void:
	if not new.has(c):
		new[c] = CityCover.empty()
	c.covered += 1
	CityCover.add_box(new[c], xf, box, fposmod(chance * 0.618, 1.0), c.fine)
	if not plain.has(mat):
		plain[mat] = SurfaceTool.new()
		(plain[mat] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	(plain[mat] as SurfaceTool).append_from(Piece.box_mesh(box), 0, xf)


static func _draw(under: Node3D, mesh: Mesh, mat: Material, shadows: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(mi)
	return mi


## What's left of `all` round the box `hole` (which is inside it): up to six boxes.
static func _around(all: AABB, hole: AABB) -> Array[AABB]:
	var out: Array[AABB] = []
	var rest := all
	for axis in 3:
		var low := hole.position[axis] - rest.position[axis]
		if low > 0.01:
			var b := rest
			b.size[axis] = low
			out.append(b)
		var high := rest.end[axis] - hole.end[axis]
		if high > 0.01:
			var b := rest
			b.position[axis] = hole.end[axis]
			b.size[axis] = high
			out.append(b)
		rest.position[axis] = hole.position[axis]
		rest.size[axis] = hole.size[axis]
	return out


## The Lab's switch.
func _show() -> void:
	visible = Look.city_look
	process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED
	if _squares != null:
		_squares.visible = not visible


func _exit_tree() -> void:
	if Look.city_look_changed.is_connected(_show):
		Look.city_look_changed.disconnect(_show)
