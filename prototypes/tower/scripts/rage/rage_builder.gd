class_name RageBuilder
extends RefCounted

# Turns RageTower data into nodes: the shaft walls, the ground floor, the world limits (the
# player's wall bounce only reacts to WorldBoundaryShape2D), every platform and the summit flag.
# The whole tower is built once, up front: ~200 platforms, most of them static (no processing),
# which is cheaper than a sliding window and keeps every mover's timing identical on every climb.
#
# Platform colour tells you what a platform DOES, so it can be read at a glance on stream:
#   green = static, cyan = moving, tan = trapdoor (tilts away after a short stand), gold = ledge
#   (catch floors, chasm safety nets, the summit). The chasm itself is shaded dark.

const BEHAV := preload("res://prototypes/tower/scenes/Chunks/platform_behaviour.gd")
const LIB := preload("res://prototypes/tower/scenes/Chunks/platform_library.tscn")
const WALLS := preload("res://prototypes/tower/scenes/Chunks/chunk_base.tscn")
const SUMMIT_CHUNK := preload("res://prototypes/tower/scenes/Chunks/chunk_summit.tscn")

const WALL_CHUNK_H := 320.0
const COLOR_OF := {
	RageTower.Kind.STATIC: "Green",
	RageTower.Kind.MOVING: "Cyan",
	RageTower.Kind.TILTING: "Tan",
	RageTower.Kind.LEDGE: "Gold",
}
# Floor tiles in the wall tileset (source 1): top face, body, bottom — as the start chunk uses.
const FLOOR_SOURCE := 1
const FLOOR_TOP := Vector2i(14, 0)
const FLOOR_BODY := Vector2i(14, 1)
const FLOOR_BOTTOM := Vector2i(14, 2)
const GOAL_FLAG_LOCAL := Vector2(104.0, -336.0)   # where chunk_summit's Goal draws its flag
# READABILITY (2026-12-01): at 0.5 the chasm barely showed against the wall (screenshots); darker, with a thin
# warm EDGE line down each side so where the drop begins reads at a glance on a stream.
const SHOW_CHASM := false   # the dark strip with red edges up the middle: off for now (owner, 2026-12-19). Looks only.
const CHASM_SHADE := Color(0.0, 0.0, 0.0, 0.7)
const CHASM_EDGE := Color(1.0, 0.45, 0.30, 0.55)
const CHASM_EDGE_W := 1.0
const CHASM_LAYER := -5   # on the back wall, behind the writing (RageHud.WRITING_LAYER), or it would black the words out
# Trapdoors: long enough to aim a careful shot, with a visible + audible tell before the drop.
const TRAPDOOR_DELAY := 2.5
const TRAPDOOR_WARN := 0.6
const TRAPDOOR_CREAK := preload("res://prototypes/tower/assets/sounds/ice-crack.mp3")
# Movers: a faint rail shows the whole patrol, so a jump onto one can be planned before it is taken.
const RAIL_COLOR := Color(0.55, 0.95, 1.0, 0.45)
# Solid scenery: steel crates/pillars/backboards (bounce off their sides, stand on their tops) and
# pale-blue chutes (slide, never stand).
const BLOCK_COLOR := Color(0.42, 0.45, 0.52)
const BLOCK_TOP_COLOR := Color(0.78, 0.82, 0.88)
const CHUTE_COLOR := Color(0.62, 0.80, 0.95)
const RUBBER_COLOR := Color(0.95, 0.35, 0.62)   # rubber: bounces EVERY time
const DRY_COLOR := Color(0.66, 0.60, 0.48)  # dry steps: dead grey-brown grass (refill nothing)
const DRY_TINT := Color(0.78, 0.66, 0.46)   # a dry mover or trapdoor: its own colour, faded
const WET_TINT := Color(0.45, 0.75, 1.7)   # wet steps: a cold blue sheen (slippery)
const WET_FILM := Color(0.7, 0.9, 1.0, 0.9)   # and a glossy film of water along the top
static var WET_MATERIAL := _wet_material()


static func _wet_material() -> PhysicsMaterial:
	var m := PhysicsMaterial.new()
	m.friction = RageTower.WET_FRICTION
	return m


# Builds everything under `parent`. Returns the platform nodes, index-aligned with `specs` (the
# save stores each one's motion state by that index).
static func build(parent: Node2D, specs: Array) -> Array[PlatformBehaviour]:
	var top_y := -RageTower.summit_row(specs) * RageTower.TILE
	_build_walls(parent, top_y)
	if SHOW_CHASM:
		_build_chasms(parent, specs)
	_build_limits(parent)
	var plats := _build_platforms(parent, specs)
	_build_flag(parent, specs)
	return plats


# Each chasm is shaded darker than the wall, so the danger reads at a glance (on stream too).
static func _build_chasms(parent: Node2D, specs: Array) -> void:
	var wall := CanvasLayer.new()
	wall.name = "Chasms"
	wall.layer = CHASM_LAYER
	wall.follow_viewport_enabled = true   # moves and zooms with the tower
	parent.add_child(wall)
	for span in RageTower.chasm_spans(specs):
		var row0: int = span[0]
		var row1: int = span[1]
		var void_w: float = span[2]
		var shade := ColorRect.new()
		shade.name = "Chasm%d_%d" % [row0, row1]
		shade.color = CHASM_SHADE
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.position = Vector2(RageTower.CENTER_X - void_w * 0.5, -row1 * RageTower.TILE)
		shade.size = Vector2(void_w, (row1 - row0) * RageTower.TILE)
		wall.add_child(shade)
		for ex in [RageTower.CENTER_X - void_w * 0.5, RageTower.CENTER_X + void_w * 0.5 - CHASM_EDGE_W]:
			var edge := ColorRect.new()
			edge.color = CHASM_EDGE
			edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			edge.position = Vector2(ex, -row1 * RageTower.TILE)
			edge.size = Vector2(CHASM_EDGE_W, (row1 - row0) * RageTower.TILE)
			wall.add_child(edge)


static func _build_walls(parent: Node2D, top_y: float) -> void:
	var count := ceili((-top_y + 480.0) / WALL_CHUNK_H)
	for k in count:
		var walls: Node2D = WALLS.instantiate()
		walls.name = "Walls%d" % k
		walls.position = Vector2(0.0, -WALL_CHUNK_H * k)
		parent.add_child(walls)
		if k == 0:
			_lay_floor(walls.get_node("TileMapLayer") as TileMapLayer)


# Three tile rows under y = 0, wall to wall (the tiles carry their own collision).
static func _lay_floor(tiles: TileMapLayer) -> void:
	if tiles == null:
		return
	for col in range(-3, 16):
		tiles.set_cell(Vector2i(col, 0), FLOOR_SOURCE, FLOOR_TOP)
		tiles.set_cell(Vector2i(col, 1), FLOOR_SOURCE, FLOOR_BODY)
		tiles.set_cell(Vector2i(col, 2), FLOOR_SOURCE, FLOOR_BOTTOM)


static func _build_limits(parent: Node2D) -> void:
	for side in [[0.0, Vector2.RIGHT], [RageTower.SHAFT_W, Vector2.LEFT]]:
		var body := StaticBody2D.new()
		body.name = "WorldBoundaryLeft" if side[0] == 0.0 else "WorldBoundaryRight"
		body.position = Vector2(side[0], 0.0)
		var cs := CollisionShape2D.new()
		var shape := WorldBoundaryShape2D.new()
		shape.normal = side[1]
		cs.shape = shape
		body.add_child(cs)
		parent.add_child(body)


const BELT_MARK := Color(0.12, 0.16, 0.10, 0.85)   # dark chevrons on a belt's top, pointing downstream
const SNOW_CAP := Color(0.95, 0.97, 1.0)            # a thick white cap on a snow step
const ROD_POLE := Color(0.85, 0.55, 0.25)           # a lightning rod's copper pole
const BLINK_COLOR := [Color(1.0, 0.45, 0.80), Color(0.45, 0.50, 1.0)]   # blink colour 1 (pink), colour 2 (blue)
const BLINK_GHOST := 0.22                            # a blink step's alpha while it is not there


# A BLINK step at storm time t: solid (collides, opaque, flickering its last BLINK_WARN s) or a ghost.
# Collision only changes when the state does (set_deferred: safe mid-physics). Shared by RageManager and the climber.
static func set_blink(plat: Node2D, t: float) -> void:
	var ph: int = plat.get_meta(&"blink_phase")
	var solid := RageTower.blink_solid(ph, t)
	var cs := plat.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs != null and cs.disabled == solid:
		cs.set_deferred(&"disabled", not solid)
	var a := 1.0
	if not solid:
		a = BLINK_GHOST
	elif RageTower.blink_left(ph, t) < RageTower.BLINK_WARN:
		a = 1.0 if int(t * 10.0) % 2 == 0 else 0.45
	plat.modulate.a = a


# The platform picture sheet in one colour (light and dark kept). A tint cannot do this: pink over green grass comes
# out dark green, which read as a dry step. Made once per colour, then shared: no shader, no cost while playing.
static var _recoloured: Dictionary = {}
static func _recolour(sprite: Sprite2D, color: Color) -> void:
	if not _recoloured.has(color):
		var img := sprite.texture.get_image()
		if img == null:
			return
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.0:
					var l := c.get_luminance() * 1.35
					var out := color * minf(l, 1.0)
					img.set_pixel(x, y, Color(out.lerp(Color.WHITE, clampf(l - 0.9, 0.0, 0.5)), c.a))
		_recoloured[color] = ImageTexture.create_from_image(img)
	sprite.texture = _recoloured[color]


# One chevron every 8 px along a w-tile step's top face, pointing `dir` (+1 right, -1 left).
static func _belt_marks(w: int, dir: float) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.color = BELT_MARK
	var pts := PackedVector2Array()
	var polys: Array = []
	var half := float(w) * RageTower.TILE * 0.5
	var y0 := -RageTower.PLAT_HALF_H + 0.5   # just under the top edge
	var x := -half + 4.0
	while x <= half - 4.0:
		var i := pts.size()
		pts.append(Vector2(x - 1.5 * dir, y0))
		pts.append(Vector2(x + 1.5 * dir, y0 + 1.5))
		pts.append(Vector2(x - 1.5 * dir, y0 + 3.0))
		pts.append(Vector2(x - 0.5 * dir, y0 + 1.5))
		polys.append(PackedInt32Array([i, i + 1, i + 2, i + 3]))
		x += 8.0
	poly.polygon = pts
	poly.polygons = polys
	return poly


static func _build_platforms(parent: Node2D, specs: Array) -> Array[PlatformBehaviour]:
	var out: Array[PlatformBehaviour] = []
	var lib: Node2D = LIB.instantiate()
	var rails := Node2D.new()
	rails.name = "Rails"
	parent.add_child(rails)
	var holder := Node2D.new()
	holder.name = "Platforms"
	parent.add_child(holder)
	for i in specs.size():
		var p: Dictionary = specs[i]
		if p.kind == RageTower.Kind.RING:
			# a sky anchor: a ring in mid-air (rage_anchor.gd), centred where a held knight's box goes
			var ring := RageAnchor.new()
			ring.name = "Anchor%d" % i
			ring.spec_index = i
			ring.catch_r = RageTower.ring_r(p)
			ring.position = RageTower.ring_centre(p)
			ring.add_to_group(&"anchor")
			holder.add_child(ring)
			out.append(null)   # no motion state; the list stays index-aligned
			continue
		for e in p.get("extras", []):
			_build_solid(holder, e.kind, e.pts, e.get("rubber", false))
		if p.kind == RageTower.Kind.BLOCK:
			_build_solid(holder, RageTower.Kind.BLOCK, RageTower.crate_pts(p), p.get("rubber", false))
			out.append(null)   # a crate has no motion state; the list stays index-aligned
			continue
		var tmpl := lib.get_node_or_null("%s/Platform_%s_%d" % [COLOR_OF[p.kind], COLOR_OF[p.kind], p.w])
		if tmpl == null:
			push_error("RageBuilder: no %s platform %d tiles wide" % [COLOR_OF[p.kind], p.w])
			out.append(null)   # keep the list index-aligned with specs
			continue
		if tmpl.get_script() == null:
			tmpl.set_script(BEHAV)
		var plat := tmpl.duplicate() as PlatformBehaviour
		plat.position = Vector2(p.x, -p.row * RageTower.TILE + RageTower.PLAT_HALF_H)
		match p.kind:
			RageTower.Kind.MOVING:
				plat.kind = PlatformBehaviour.Kind.MOVING
				plat.move_horizontal = true
				plat.move_min = p.move_min
				plat.move_max = p.move_max
				plat.move_speed = RageTower.MOVE_SPEED
				plat.ease_ends = true
				_add_rail(rails, p)
			RageTower.Kind.TILTING:
				plat.kind = PlatformBehaviour.Kind.TILTING
				plat.tilt_side = p.tilt_side
				plat.tilt_delay = TRAPDOOR_DELAY
				plat.warn_time = TRAPDOOR_WARN
				plat.warn_sound = TRAPDOOR_CREAK
		# THE DRY FLOOR: gold fills the knight to 3 charges ("fuel"); a dry step refills nothing (a
		# withered tint) and crumbles under a knight with none left (the trapdoor's creak as its tell)
		# THE LEAK: a wet step is slippery (low friction: Godot takes the lower of the two) and shows it — a blue
		# sheen; sticky landing never applies on it (player.gd, knight_twin.gd)
		if p.get("wet", false):
			plat.add_to_group(&"wet")
			if plat is StaticBody2D:
				(plat as StaticBody2D).physics_material_override = WET_MATERIAL
			var wspr := plat.get_node_or_null("Sprite2D") as CanvasItem
			if wspr != null:
				wspr.modulate = WET_TINT
			# a film of water along the top: a tint alone barely showed on green grass (screenshot)
			var film := ColorRect.new()
			film.color = WET_FILM
			film.mouse_filter = Control.MOUSE_FILTER_IGNORE
			film.position = Vector2(-float(p.w) * RageTower.TILE * 0.5, -RageTower.PLAT_HALF_H - 1.0)
			film.size = Vector2(float(p.w) * RageTower.TILE, 3.0)
			plat.add_child(film)
		# CONVEYOR BELT: the surface carries a standing knight (Godot's constant_linear_velocity: no script, no
		# processing). Shown as a row of dark chevrons along the top pointing downstream — one Polygon2D per belt.
		if int(p.get("belt", 0)) != 0 and plat is StaticBody2D:
			(plat as StaticBody2D).constant_linear_velocity = Vector2(float(p.belt), 0.0)
			plat.add_to_group(&"belt")
			plat.add_child(_belt_marks(int(p.w), signf(float(p.belt))))
		# LIGHTNING ROD: a copper pole on the step (RageManager strikes the "rod" group on the storm beat). Its
		# column runs up to the rod's top (the next spec): meta rod_top_y = that step's top, rod_half = half width.
		if p.get("rod", false) and i + 1 < specs.size():
			plat.add_to_group(&"rod")
			plat.set_meta(&"rod_top_y", -float(specs[i + 1].row) * RageTower.TILE)
			plat.set_meta(&"rod_half", float(p.w) * RageTower.TILE * 0.5)
			var pole := Polygon2D.new()
			pole.color = ROD_POLE
			pole.polygon = PackedVector2Array([Vector2(-1, -RageTower.PLAT_HALF_H), Vector2(1, -RageTower.PLAT_HALF_H),
				Vector2(1, -RageTower.PLAT_HALF_H - 10.0), Vector2(0, -RageTower.PLAT_HALF_H - 12.0), Vector2(-1, -RageTower.PLAT_HALF_H - 10.0)])
			plat.add_child(pole)
		# BLINK: tinted by its colour; RageManager (and the climber) switch it with set_blink on the storm beat
		if int(p.get("blink", 0)) != 0:
			plat.add_to_group(&"blink")
			plat.set_meta(&"blink_phase", int(p.blink))
			var bspr := plat.get_node_or_null("Sprite2D") as Sprite2D
			if bspr != null:
				_recolour(bspr, BLINK_COLOR[int(p.blink) - 1])
		# SNOW: a white cap along the top (RageManager reads the group: no weak flings from here)
		if p.get("snow", false):
			plat.add_to_group(&"snow")
			var cap := ColorRect.new()
			cap.color = SNOW_CAP
			cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cap.position = Vector2(-float(p.w) * RageTower.TILE * 0.5, -RageTower.PLAT_HALF_H - 2.0)
			cap.size = Vector2(float(p.w) * RageTower.TILE, 3.0)
			plat.add_child(cap)
		if p.kind == RageTower.Kind.LEDGE:
			plat.add_to_group(&"fuel")
		elif p.get("dry", false):
			plat.add_to_group(&"dry")
			plat.warn_sound = TRAPDOOR_CREAK
			var spr := plat.get_node_or_null("Sprite2D") as Sprite2D
			if spr != null and p.kind == RageTower.Kind.STATIC:
				_recolour(spr, DRY_COLOR)
			elif spr != null:
				spr.modulate = DRY_TINT
		holder.add_child(plat)
		out.append(plat)
	lib.free()
	return out


# A SOLID piece of scenery: a crate/pillar/backboard (Kind.BLOCK, group "bank_wall": its vertical
# faces bounce the knight like the shaft walls) or a chute (Kind.SLOPE, group "slope": frictionless,
# never a floor). Static, no processing: just a collision polygon and a flat polygon to draw.
static func _build_solid(holder: Node2D, kind: int, pts: PackedVector2Array, rubber := false) -> void:
	var body := StaticBody2D.new()
	body.name = "Block" if kind == RageTower.Kind.BLOCK else "Chute"
	body.collision_layer = 1
	var cs := CollisionPolygon2D.new()
	cs.polygon = pts
	body.add_child(cs)
	var mat := PhysicsMaterial.new()
	if kind == RageTower.Kind.SLOPE:
		mat.friction = 0.0
		body.add_to_group(&"slope")
	else:
		mat.friction = 1.0
		body.add_to_group(&"bank_wall")
		if rubber:
			body.add_to_group(&"rubber")   # bounces every time (player.gd _is_rubber)
	body.physics_material_override = mat
	var fill := Polygon2D.new()
	fill.polygon = pts
	fill.color = CHUTE_COLOR if kind == RageTower.Kind.SLOPE else (RUBBER_COLOR if rubber else BLOCK_COLOR)
	body.add_child(fill)
	if kind == RageTower.Kind.BLOCK:
		body.add_child(ArcadeLook.paint(pts, fill.color))   # the arcade look's pattern over the flat colour
		# a lighter strip along the top: "you can stand here"
		var top := Polygon2D.new()
		var x0 := pts[0].x
		var x1 := pts[0].x
		var y0 := pts[0].y
		for q in pts:
			x0 = minf(x0, q.x)
			x1 = maxf(x1, q.x)
			y0 = minf(y0, q.y)
		top.polygon = PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y0 + 2.0), Vector2(x0, y0 + 2.0)])
		top.color = BLOCK_TOP_COLOR
		body.add_child(top)
	holder.add_child(body)


static func _add_rail(holder: Node2D, p: Dictionary) -> void:
	var half: float = p.w * RageTower.TILE * 0.5
	var rail := ColorRect.new()
	rail.color = RAIL_COLOR
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.z_index = -1
	rail.position = Vector2(p.move_min - half, -p.row * RageTower.TILE + RageTower.PLAT_HALF_H - 1.0)
	rail.size = Vector2(p.move_max - p.move_min + 2.0 * half, 2.0)
	holder.add_child(rail)


# Borrows the summit chunk's flag (its Goal node and art) and plants it on the summit ledge.
# DECORATION ONLY: goal.gd wins on crossing a height line, which a jump that MISSES the ledge
# also does. The rage manager decides the win itself — standing on the summit ledge.
static func _build_flag(parent: Node2D, specs: Array) -> void:
	var chunk: Node = SUMMIT_CHUNK.instantiate()
	var goal := chunk.get_node("Goal") as Area2D
	chunk.remove_child(goal)
	_clear_owner(goal)
	chunk.free()
	var summit := RageTower.summit_spec(specs)
	var surface_y: float = -summit.row * RageTower.TILE
	# The 16x32 flag stands ON the ledge (its centre 16 px above the surface).
	goal.position = Vector2(summit.x - GOAL_FLAG_LOCAL.x, surface_y - GOAL_FLAG_LOCAL.y - 16.0)
	goal.monitoring = false
	parent.add_child(goal)
	goal.set_physics_process(false)


static func _clear_owner(node: Node) -> void:
	node.owner = null
	for c in node.get_children():
		_clear_owner(c)
