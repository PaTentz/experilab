@tool
@icon("res://assets/editor_icons/decor.svg")
class_name LookPart
extends Node3D
## A piece of a look scene (a mesh, a light, an emitter, a label or a holder) that fits the
## thing it ends up on: a hazard (scenes/level_kit/hazards/looks/), a jump pad, a checkpoint, a door, a
## liquid (scenes/level_kit/looks/). Make the scene for a thing 1 x 1 x 1 m with a 1 m radius; these
## say how each piece fits the real one's size and radius (LookPart.make does the fitting).
## The thing finds the pieces it moves or colours by name (each look's docs say which).

enum Shows { ALWAYS, IN_GAME, IN_EDITOR }

## Which of its own axes grow with the thing's size (x with its width, y with its height,
## z with its depth). A block: all three; a floor plate: x and z, never thicker.
@export_flags("x", "y", "z") var stretch_with_size := 0
## Which of its own axes grow with the thing's radius (a saw's disc: across, not thicker).
@export_flags("x", "y", "z") var stretch_with_radius := 0
## Metres added along its own axes after stretching (a door's top bar 0.3 m wider than the
## door: 0.3 on x; a window 0.3 m narrower: -0.3).
@export var stretch_adds := Vector3.ZERO
## Which parts of its position grow with the thing's size (a stripe at 40% of the height stays
## at 40% of any height).
@export_flags("x", "y", "z") var place_with_size := 0
## Its position grows with the thing's radius.
@export var place_with_radius := false
## Metres added to its position after that (a sign 0.75 m over the top of any door: y 1 grown
## with the size, plus 0.75).
@export var place_adds := Vector3.ZERO
## Seen in the game, only while you place it in the editor (a stand-in for what only the
## game shows, like flames), or only in the game (lights, emitters).
@export var shows := Shows.ALWAYS
## A light: its reach is its own plus the thing's widest side (a bigger fire lights more).
@export var reach_adds_size := false

@export_group("Emitter")
## An emitter (GPUParticles3D): this many particles per square metre of floor (x times z of
## the size), between the two numbers below. 0 = it keeps its own count.
@export var emit_per_m2 := 0.0
@export var emit_min := 6     ## (never fewer particles than this)
@export var emit_max := 220   ## (never more particles than this: a huge area stays cheap)
## Its particles fly up faster on a taller thing (fire as high as the hazard is tall).
@export var rise_with_height := false

@export_group("Copies")
## Once: as it is. Ring: copies all around the radius (a saw's teeth), on its own flat plane.
## Grid: copies spread over the thing's floor (spikes).
@export_enum("Once", "Ring", "Grid") var copies := 0
## Ring: copies per metre of radius (more = teeth closer together).
@export var ring_per_m := 14.0
## Ring: never fewer copies than this.
@export var ring_min := 8
## Ring: never more copies than this.
@export var ring_max := 40
## Ring: each copy's extra turn, in radians (tilts the teeth so they rake).
@export var ring_turn := 0.0
## Grid: metres between copies (less = packed tighter).
@export var grid_every := 0.35


## A look scene, made and fitted to a thing `size` big with a `radius`: add the result where
## it goes. Pieces meant for the editor only (or the game only) are already gone.
static func make(scene: PackedScene, size := Vector3.ONE, radius := 1.0) -> Node3D:
	var root: Node3D = scene.instantiate()
	var parts: Array[LookPart] = []
	_parts_in(root, parts)
	var editor := Engine.is_editor_hint()
	for p in parts:
		if (p.shows == Shows.IN_GAME and editor) or (p.shows == Shows.IN_EDITOR and not editor):
			p.get_parent().remove_child(p)
			p.free()
			continue
		p._fit(size, radius)
		if p.copies == 0:
			continue
		var parent := p.get_parent()
		var mine := p.transform
		for xf in p._spots(size, radius):
			var c: Node3D = p.duplicate()
			c.transform = xf * mine
			parent.add_child(c)
		parent.remove_child(p)
		p.free()
	return root


static func _parts_in(n: Node, out: Array[LookPart]) -> void:
	for c in n.get_children():
		_parts_in(c, out)
		if c is LookPart:
			out.append(c)


func _fit(size: Vector3, radius: float) -> void:
	var s := Vector3.ONE
	var at := Vector3.ONE
	for i in 3:
		if stretch_with_size & (1 << i):
			s[i] *= size[i]
		if stretch_with_radius & (1 << i):
			s[i] *= radius
		if place_with_size & (1 << i):
			at[i] *= size[i]
	if place_with_radius:
		at *= radius
	var node: Node3D = self   # (the piece as what it is: a light, an emitter, a mesh)
	if stretch_adds != Vector3.ZERO and node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var own := (node as MeshInstance3D).mesh.get_aabb().size
		for i in 3:
			if own[i] > 0.0001:
				s[i] += stretch_adds[i] / own[i]
	scale *= s
	position = position * at + place_adds
	if node is OmniLight3D and reach_adds_size:
		(node as OmniLight3D).omni_range += maxf(size.x, size.z)
	if node is GPUParticles3D:
		var e := node as GPUParticles3D
		var pm := (e.process_material as ParticleProcessMaterial).duplicate() as ParticleProcessMaterial
		pm.emission_box_extents *= Vector3(size.x, 1.0, size.z)
		if rise_with_height:
			pm.initial_velocity_min *= size.y
			pm.initial_velocity_max *= size.y
		e.process_material = pm
		if emit_per_m2 > 0.0:
			e.amount = clampi(int(size.x * size.z * emit_per_m2), emit_min, emit_max)
		var box := e.visibility_aabb
		e.visibility_aabb = AABB(box.position * size, box.size * size)


## Where its copies go (Ring, Grid), around the thing's middle.
func _spots(size: Vector3, radius: float) -> Array[Transform3D]:
	var spots: Array[Transform3D] = []
	if copies == 1:   # ring
		var n := clampi(int(radius * ring_per_m), ring_min, ring_max)
		for i in n:
			var a := TAU * i / n
			spots.append(Transform3D(Basis(Vector3.BACK, a + ring_turn), Vector3(cos(a), sin(a), 0.0) * radius))
	else:   # grid
		var nx := maxi(int(size.x / grid_every), 1)
		var nz := maxi(int(size.z / grid_every), 1)
		for ix in nx:
			for iz in nz:
				spots.append(Transform3D(Basis(), Vector3(((ix + 0.5) / nx - 0.5) * size.x, 0.0, ((iz + 0.5) / nz - 0.5) * size.z)))
	return spots


## The same, its pieces put straight onto `into` (no holder in between: `into`'s own children,
## found by name). internal: kept out of the scene tree the editor shows (a @tool thing's look).
static func add_to(into: Node, scene: PackedScene, size := Vector3.ONE, radius := 1.0, internal := false) -> void:
	var root := make(scene, size, radius)
	for c in root.get_children():
		root.remove_child(c)
		for o: Node in [c] + c.find_children("*", "", true, false):
			o.owner = null   # (an owner outside the tree costs about 1 ms on every add)
		into.add_child(c, false, Node.INTERNAL_MODE_BACK if internal else Node.INTERNAL_MODE_DISABLED)
	root.free()


## Every mesh under `root` drawn with `shared` gets one copy of it instead, this thing's own
## (a pad that flashes, a door in its own colour), returned to change.
static func own_material(root: Node, shared: Material) -> Material:
	var mine := shared.duplicate()
	for n in root.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).material_override == shared:
			(n as MeshInstance3D).material_override = mine
	return mine
